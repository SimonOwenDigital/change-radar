#Requires -Version 7.0
<#
.SYNOPSIS
    Makes the load test's copy of the estate flow from the generated one (ADR 0040, section 7). Touches no environment.
.DESCRIPTION
    Reads solutions/design/flows/CollectEstate.json and writes CollectEstateLoadTest.json beside this script. Everything that
    reads, compares, saves and marks is kept as it is. What changes:
    - the five inventory queries become made-up answers, worked out in expressions (see MadeUpEstate.psm1);
    - every list of assets is limited to this test's own synthetic rows, and new rows are synthetic, under 'load-test';
    - it has its own run name and settings, so the real flow never takes a test run for its own last good run;
    - it never starts by itself, and needs no Power Platform admin connection.
    Every edit must find exactly what it expects, or nothing is written. The copy is never part of a solution or a release.
.PARAMETER Check
    Writes nothing. Exits with 1 if the file isn't what this script would make now.
#>
[CmdletBinding()]
param(
    [string]$FlowPath = (Join-Path $PSScriptRoot '..' '..' '..' 'solutions' 'design' 'flows' 'CollectEstate.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' '..' '..' 'solutions' 'design' 'schema.json'),
    [string]$OutPath = (Join-Path $PSScriptRoot 'CollectEstateLoadTest.json'),
    [switch]$Check
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1') -Force
$facts = Get-LoadTestFacts
$flow = Get-Content -Raw $FlowPath -Encoding utf8 | ConvertFrom-Json -Depth 100 -AsHashtable -DateKind String
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$synthetic = [int]"$($schema.publisher.optionValuePrefix)0000" + [array]::IndexOf(@($schema.choices.assetsource), 'synthetic')
$definition = $flow.properties.definition

# Where each action is: its name, and the block it sits in.
$blocks = @{}
function Add-Block($actions) {
    foreach ($k in @($actions.Keys)) {
        $blocks[$k] = $actions
        if ($actions[$k]['actions']) { Add-Block $actions[$k]['actions'] }
        if ($actions[$k]['else'] -and $actions[$k]['else']['actions']) { Add-Block $actions[$k]['else']['actions'] }
    }
}
Add-Block $definition.actions
function Get-Action([string]$name) { if (-not $blocks.ContainsKey($name)) { throw "The estate flow has no action '$name'." }; $blocks[$name][$name] }
function Get-Parameters([string]$name) { (Get-Action $name).inputs.parameters }
# Replaces text in one parameter, which must hold it exactly as often as expected (text cut to a length is written three times).
function Edit-Parameter([string]$name, [string]$key, [string]$find, [string]$replace, [int]$times = 1) {
    $p = Get-Parameters $name; $n = ([regex]::Matches($p[$key], [regex]::Escape($find))).Count
    if ($n -ne $times) { throw "$name, ${key}: expected '$find' $times time(s), found it $n." }
    $p[$key] = $p[$key].Replace($find, $replace)
}
function After([string]$name) { [ordered]@{ $name = @('Succeeded') } }
function Add-Before([string]$name, $new) {
    # The new actions take over what '$name' waited for; they are a chain, and '$name' then waits for the last.
    $b = $blocks[$name]; $first = @($new.Keys)[0]; $new[$first]['runAfter'] = $b[$name]['runAfter']
    foreach ($k in $new.Keys) { if ($blocks.ContainsKey($k)) { throw "'$k' is there already." }; $b[$k] = $new[$k]; $blocks[$k] = $b }
    $b[$name]['runAfter'] = After @($new.Keys)[-1]
}

# ---------- the made-up inventory ----------
$night = "outputs('Night')"; $letters = '0123456789abcdefx'
$inPart = "div(item(), 17)"
$isThere = "and(less(item(), int($night['items'])), less(mod($inPart, 100), sub(100, int($night['gone']))))"
$isChanged = "less(mod($inPart, 100), int($night['changed']))"
$envNumber = "div(item(), 500)"; $envId = "concat('$($facts.Prefix)env-', formatNumber($envNumber, '0000'))"
$itemName = "concat(substring('$letters', mod(item(), 17), 1), '0000000-0000-4000-8000-00000', formatNumber(item(), '0000000'))"
$kind = "outputs('Made_up_kinds')[mod(item(), 10)]"
$properties = "$kind['properties']"
foreach ($p in @(
        @('environmentId', $envId), @('displayName', "concat($kind['label'], ' ', string(item()), if($isChanged, ' (changed)', ''))"),
        @('ownerId', "concat('made-up-owner-', formatNumber(mod(item(), 400), '0000'))"), @('lastModifiedAt', "if($isChanged, '2026-12-02T09:00:00Z', '2026-12-01T09:00:00Z')"))) { $properties = "setProperty($properties, '$($p[0])', $($p[1]))" }
$madeUpItem = [ordered]@{
    name = "@$itemName"; type = "@$kind['type']"; sortKey = "@concat($envId, '|', $itemName)"
    environmentName = "@concat('Load test environment ', formatNumber($envNumber, '0000'))"
    environmentType = "@createArray('Production', 'Sandbox', 'Developer')[mod($envNumber, 3)]"
    environmentManaged = "@if(equals(mod($envNumber, 2), 0), 'true', 'false')"
    properties = "@if(and(equals(item(), 0), greater(int($night['operations']), 0)), setProperty($properties, 'powerPlatformConnectors', outputs('Large_connectors')), $properties)"
}
# Replaces an inventory query with: the numbers asked for, those that are there tonight, their details, and an answer in
# the connector's own shape under the query's own name, so that nothing after it changes.
function Set-MadeUpAnswer([string]$query, $numbers, [string]$works = '') {
    $chain = [ordered]@{
        "Made_up_numbers_$query" = [ordered]@{ type = 'Select'; runAfter = @{}; inputs = $numbers }
        "Made_up_there_$query" = [ordered]@{ type = 'Query'; runAfter = (After "Made_up_numbers_$query"); inputs = [ordered]@{ from = "@body('Made_up_numbers_$query')"; where = "@$isThere" } }
        "Made_up_items_$query" = [ordered]@{ type = 'Select'; runAfter = (After "Made_up_there_$query"); inputs = [ordered]@{ from = "@body('Made_up_there_$query')"; select = $madeUpItem } }
    }
    $answer = [ordered]@{ body = [ordered]@{ data = "@body('Made_up_items_$query')"; skipToken = '' } }
    if ($works) { $answer['works'] = $works }
    if ((Get-Action $query).inputs.host.operationId -ne 'QueryResources') { throw "$query isn't an inventory query." }
    $blocks[$query][$query] = [ordered]@{ type = 'Compose'; runAfter = (Get-Action $query)['runAfter']; inputs = $answer }
    Add-Before $query $chain
}
# A page: what follows the last item read, whose number ends its key. int() of text that isn't a number is what fails a cut read.
$part = "items('Parts')"; $partNumber = "if(equals($part, 'other'), 16, indexOf('0123456789abcdef', $part))"
$from = "if(empty(variables('Last')), 0, add(div(int(substring(variables('Last'), sub(length(variables('Last')), 7), 7)), 17), 1))"
$left = "max(0, min(1000, sub(div(add(sub(int($night['items']), $partNumber), 16), 17), $from)))"
Set-MadeUpAnswer 'Query_page' ([ordered]@{ from = "@take(range($from, 1000), $left)"; select = "@add($partNumber, mul(17, item()))" }) "@int(if(and(equals($part, $night['cutPart']), greaterOrEquals($from, int($night['cutAfter']))), 'cut short on purpose', '1'))"
# By key: each key is quoted, and ends with the item's number.
foreach ($q in @('Read_batch', 'Batch_keys'), @('Ask_1', 'Keys_1'), @('Ask_2', 'Keys_2')) { Set-MadeUpAnswer $q[0] ([ordered]@{ from = "@body('$($q[1])')"; select = "@int(substring(item(), sub(length(item()), 8), 7))" }) }

# The separate count, worked out without making the items: whole hundreds, then what's left of the last one.
$count = "div(add(sub(int($night['items']), item()), 16), 17)"
$thereCount = "sub($count, add(mul(div($count, 100), int($night['gone'])), max(0, sub(mod($count, 100), sub(100, int($night['gone']))))))"
if ((Get-Action 'Count_parts').inputs.host.operationId -ne 'QueryResources') { throw "Count_parts isn't an inventory query." }
$blocks['Count_parts']['Count_parts'] = [ordered]@{ type = 'Compose'; runAfter = (Get-Action 'Count_parts')['runAfter']; inputs = [ordered]@{ body = [ordered]@{ data = "@body('Made_up_counts')"; skipToken = '' } } }
Add-Before 'Count_parts' ([ordered]@{
        Config_night = [ordered]@{ type = 'Query'; runAfter = @{}; inputs = [ordered]@{ from = "@body('List_config')?['value']"; where = "@equals(item()?['crdr_key'], '$($facts.NightKey)')" } }
        Night = [ordered]@{ type = 'Compose'; runAfter = (After 'Config_night'); inputs = "@json(first(body('Config_night'))['crdr_value'])" }   # no setting, no run
        Made_up_kinds = [ordered]@{ type = 'Compose'; runAfter = (After 'Night'); inputs = @(Get-Content -Raw (Join-Path $PSScriptRoot 'made-up-kinds.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -AsHashtable) }
        Large_operations = [ordered]@{ type = 'Select'; runAfter = (After 'Made_up_kinds'); inputs = [ordered]@{ from = "@take(range(0, 100000), int($night['operations']))"; select = [ordered]@{ operationId = "@concat('MadeUpOperation', formatNumber(item(), '000000'))"; connectionProvider = 'Maker' } } }
        Large_connectors = [ordered]@{ type = 'Compose'; runAfter = (After 'Large_operations'); inputs = @([ordered]@{ connectorId = 'shared_made_up_large'; operations = "@body('Large_operations')" }) }
        Made_up_counts = [ordered]@{ type = 'Select'; runAfter = (After 'Large_connectors'); inputs = [ordered]@{ from = '@range(0, 17)'; select = [ordered]@{ part = "@if(equals(item(), 16), 'other', substring('$letters', item(), 1))"; n = "@$thereCount" } } }
    })

# ---------- only this test's rows ----------
$mine = "crdr_source eq $synthetic and startswith(crdr_sourceid,'$($facts.Prefix)')"; $mineInText = $mine.Replace("'", "''")
$stored = (Get-Parameters 'Stored')['$filter']
$liveScope = [regex]::Match($stored, "^@concat\('((?:[^']|'')*) and ', if\(")
if (-not $liveScope.Success -or $liveScope.Groups[1].Value -notmatch '^crdr_source ne \d+ and ') { throw "The filter of 'Stored' isn't as expected: $stored" }
Edit-Parameter 'Stored' '$filter' $liveScope.Groups[1].Value $mineInText
foreach ($n in 'Find_asset', 'Gone_row') { Edit-Parameter $n '$filter' "@concat('crdr_sourceid eq " "@concat('$mineInText and crdr_sourceid eq " }
Edit-Parameter 'Never_listed' '$filter' "crdr_source ne $synthetic" $mine
$create = Get-Parameters 'Create_asset'; $create['item/crdr_source'] = $synthetic; $create['item/crdr_syntheticorg'] = $facts.Organisation
(Get-Action 'Model_change_raise_payload').inputs['estate'] = 'synthetic'

# ---------- its own runs, settings and start ----------
foreach ($n in 'Last_complete', 'Before_upgrade') { Edit-Parameter $n '$filter' "'estate-inventory'" "'$($facts.Collector)'" }
Edit-Parameter 'Record_run' 'item/crdr_name' "'estate-inventory '" "'$($facts.Collector) '" 3
(Get-Parameters 'Record_run')['item/crdr_collector'] = $facts.Collector
foreach ($s in @('Config_max_changes', 'estate_max_changes_per_run', $facts.MaxKey), @('Config_gone_percent', 'estate_gone_limit_percent', $facts.PercentKey)) {
    $i = (Get-Action $s[0]).inputs; if (-not $i.where.Contains("'$($s[1])'")) { throw "$($s[0]) doesn't read $($s[1])." }; $i.where = $i.where.Replace("'$($s[1])'", "'$($s[2])'")
}
# A recurrence has to repeat, so this one first comes round in 2060. Invoke-LoadTestNight.ps1 starts each run.
$definition.triggers.Recurrence = [ordered]@{ type = 'Recurrence'; recurrence = [ordered]@{ frequency = 'Month'; interval = 12; startTime = '2060-01-01T00:00:00Z'; timeZone = 'UTC' } }
$definition.description = 'Change Radar load test (ADR 0040, section 7). Development environment only, never part of a release: a copy of the estate flow that reads made-up items and writes only synthetic rows under ''load-test''. Remove it with setup/dev/load-test/Remove-LoadTest.ps1.'
$flow.properties.connectionReferences.Remove('shared_powerplatformadminv2')

$text = ($flow | ConvertTo-Json -Depth 100) -replace "`r`n", "`n"
foreach ($bad in 'QueryResources', 'estate-inventory', 'crdr_powerplatformadmin', "crdr_source ne ") { if ($text.Contains($bad)) { throw "The copy still holds '$bad'." } }
$text += "`n"
if ($Check) {
    $now = if (Test-Path $OutPath) { (Get-Content -Raw $OutPath -Encoding utf8) -replace "`r`n", "`n" } else { '' }
    if ($now -cne $text) { Write-Host 'CollectEstateLoadTest.json is out of date. Run New-LoadTestFlow.ps1.'; exit 1 }
    Write-Host 'CollectEstateLoadTest.json is up to date.'; return
}
[IO.File]::WriteAllText([IO.Path]::GetFullPath($OutPath), $text, [Text.UTF8Encoding]::new($false))
Write-Host "wrote $([IO.Path]::GetFullPath($OutPath))"
