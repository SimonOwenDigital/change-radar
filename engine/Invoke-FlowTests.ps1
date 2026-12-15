#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the generated flow designs (solutions/design/flows) against tests/flows/flows.json: start times of the nightly
    chain, the inventory types left out, the environment capabilities given to prompts, and the values that decide what
    is read or deleted. Exit code 1 on any failure.
.DESCRIPTION
    Reads the designs as text and JSON; it runs no flow. What the flows write is checked live by
    setup/dev/Test-EstateParity.ps1 and setup/dev/Test-ExposureParity.ps1.
#>
[CmdletBinding()]
param(
    [string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'flows' 'flows.json'),
    [string]$FlowsDir = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows'),
    [string]$InventoryQuery = (Join-Path $PSScriptRoot '..' 'queries' 'inventory.ps1'),
    [string]$SignaturesPath = (Join-Path $PSScriptRoot '..' 'seed' 'asset-signatures.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$d = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 20
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = $got; Note = $note }) }
function Read-Flow([string]$Name) { (Get-Content -Raw (Join-Path $FlowsDir "$Name.json") -Encoding utf8 | ConvertFrom-Json -Depth 100).properties.definition }
function Find-Action($Actions, [string]$Name) {
    foreach ($a in $Actions.PSObject.Properties) {
        if ($a.Name -eq $Name) { return $a.Value }
        if ($a.Value.PSObject.Properties['actions']) { $f = Find-Action $a.Value.actions $Name; if ($f) { return $f } }
        if ($a.Value.PSObject.Properties['else'] -and $a.Value.else.PSObject.Properties['actions']) { $f = Find-Action $a.Value.else.actions $Name; if ($f) { return $f } }
    }
}

foreach ($c in $d.schedules.cases) {
    $r = (Read-Flow $c.flow).triggers.Recurrence.recurrence
    $minutes = @(if ($r.schedule.PSObject.Properties['minutes']) { $r.schedule.minutes })
    $got = (@($r.schedule.hours) | ForEach-Object { $h = $_; if ($minutes) { $minutes | ForEach-Object { '{0:00}:{1:00}' -f [int]$h, [int]$_ } } else { '{0:00}:any minute' -f [int]$h } }) -join ', '
    Add-Row $c.id ($got -ceq $c.expected) $got $c.flow
}

$clauses = (Find-Action (Read-Flow 'CollectEstate').actions 'Query_page').inputs.parameters.'body/Clauses'
$inFlow = @(($clauses | Where-Object { $_.PSObject.Properties['Operator'] -and $_.Operator -eq '!in~' }).Values | ForEach-Object { $_.Trim("'") })
$line = @(Get-Content $InventoryQuery | Where-Object { $_ -match '^\$excluded = ' })
if ($line.Count -ne 1) { throw "Expected one `$excluded line in $InventoryQuery, found $($line.Count)." }
$inQuery = @([regex]::Matches($line[0], "'(microsoft\.[^']+)'") | ForEach-Object { $_.Groups[1].Value })
foreach ($c in $d.inventoryTypes.cases) {
    $got = "flow $($inFlow -contains $c.type), query $($inQuery -contains $c.type)"
    Add-Row $c.id ($got -ceq "flow $($c.excluded), query $($c.excluded)") $got $c.type
}
$diff = @(Compare-Object @($inFlow | Where-Object { $_ -ne 'microsoft.powerplatform/environments' }) $inQuery | ForEach-Object InputObject)
Add-Row 'inv-same' ($diff.Count -eq 0) $(if ($diff) { "differ on $($diff -join ', ')" } else { 'same list' }) 'the flow and the query leave out the same types'

foreach ($c in $d.promptCapabilities.cases) {
    # The whole fact: this condition, then this capability and nothing between them.
    $text = "$((Find-Action (Read-Flow $c.flow).actions $c.action).inputs)"
    $fact = "if($($c.condition), createArray(addProperty(addProperty(json('{""facet"":""capability""}'), 'value', '$($c.capability)')"
    $hit = $text.Contains($fact)
    Add-Row $c.id $hit $(if ($hit) { "condition as expected in $($c.action)" } else { "missing or different in $($c.action)" }) $c.capability
}
foreach ($c in $d.exactValues.cases) {
    $v = Find-Action (Read-Flow $c.flow).actions $c.action
    foreach ($part in $c.at.Split('.')) { $v = if ($null -eq $v) { $null } elseif ($part -match '^\d+$') { @($v)[[int]$part] } else { $v.PSObject.Properties[$part]?.Value } }
    $ok = "$v" -ceq $c.expected
    Add-Row $c.id $ok $(if ($ok) { 'as expected' } else { "$v" }) "$($c.action) $($c.at)"
}
$inSeed = @((Get-Content -Raw $SignaturesPath | ConvertFrom-Json -Depth 20).environmentCapabilities.capability)
$untested = @($inSeed | Where-Object { @($d.promptCapabilities.cases.capability) -notcontains $_ })
Add-Row 'pcap-all' ($untested.Count -eq 0) $(if ($untested) { "no case for $($untested -join ', ')" } else { 'every seeded capability has a case' }) 'seed/asset-signatures.json environmentCapabilities'

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 200
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
