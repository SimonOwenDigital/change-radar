#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the load test's copy of the estate flow in memory (ADR 0040, section 7), before it goes anywhere near an environment.
    Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs runs the copy (setup/dev/load-test/CollectEstateLoadTest.json) and the real flow on the same made-up
    items. The copy must leave the same rows and the same counts, the rows the engine says it should, and every other row as
    it was. It can't show that Power Automate accepts the design, or how long a run takes: the load test itself does.
.PARAMETER FlowPath
    Another copy, for example one broken on purpose to show that these tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowPath = (Join-Path $PSScriptRoot '..' 'setup' 'dev' 'load-test' 'CollectEstateLoadTest.json'),
    [string]$RealPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'CollectEstate.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [string[]]$Only = @()
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Matching.psm1') -Force
$loadTest = Join-Path $PSScriptRoot '..' 'setup' 'dev' 'load-test'
Import-Module (Join-Path $loadTest 'MadeUpEstate.psm1') -Force
$facts = Get-LoadTestFacts; $context = Import-MatchingContext; $Only = @($Only -split ',' | Where-Object { $_ })   # pwsh -File passes a list as one text
$json = [ChangeRadar.FlowTests.J]
$copyFlow = $json::Parse((Get-Content -Raw $FlowPath -Encoding utf8))['properties']['definition']
$realFlow = $json::Parse((Get-Content -Raw $RealPath -Encoding utf8))['properties']['definition']
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$rows = [Collections.Generic.List[object]]::new()
function ConvertTo-Obj($o) { $json::Parse(($o | ConvertTo-Json -Depth 20 -Compress)) }
function Get-Opt([string]$choice, [string]$value) { [long]("$($schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($schema.choices.$choice), $value) }
function Night([int]$n) { ([datetime]'2026-12-31').AddDays($n).ToString('yyyy-MM-dd') + 'T04:00:00Z' }
function Same([string]$what, $expected, $got) { if ("$expected" -cne "$got") { "${what}: expected '$expected', got '$got'" } }
function Test-Case([string]$id, [string]$name, [scriptblock]$block) {
    if ($Only -and $id -notin $Only) { return }
    $bad = @(try { & $block } catch { "stopped: $($_.Exception.InnerException ? $_.Exception.InnerException.Message : $_.Exception.Message)" })
    $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($bad) { 'FAIL' } else { 'PASS' }); Got = $(if ($bad) { @($bad | Select-Object -First 4) -join '; ' } else { 'as expected' }); Note = $name })
}

# ---------- made-up tables ----------
function New-World {
    $w = [ChangeRadar.FlowTests.World]::new()
    foreach ($t in $schema.tables) {
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $t.columns) { $cols["crdr_$($c.name)"] = $(if ($c.PSObject.Properties['maxLength']) { $c.maxLength } else { 0 }) }
        $w.Columns["crdr_$(if ($t.name.EndsWith('y')) { $t.name.Substring(0, $t.name.Length - 1) + 'ies' } else { $t.name + 's' })"] = $cols
    }
    foreach ($m in (Import-Csv (Join-Path $PSScriptRoot '..' 'seed' 'vocabulary.csv') -Encoding utf8 | Where-Object facet -eq 'model')) { $w.Table('crdr_facetvalues').Add((ConvertTo-Obj @{ crdr_value = $m.value; crdr_aliases = $m.aliases; crdr_facet = (Get-Opt 'facet' 'model'); crdr_active = $true })) }
    $w
}
function Set-Config($w, [string]$key, $value) { [void]$w.Table('crdr_configs').RemoveAll({ param($r) $r['crdr_key'] -eq $key }); $w.Table('crdr_configs').Add((ConvertTo-Obj @{ crdr_configid = $w.NewId(); crdr_key = $key; crdr_value = "$value" })) }
function Read-Run($w, $r) {
    $run = $w.Table('crdr_collectionruns')[-1]; $name = "$($run['crdr_name'])"; $n = @{}
    foreach ($m in [regex]::Matches("$($run['crdr_gaps'])", '(read|not saved|saved|waiting|back|gone|gone waiting|not cleared|not marked) (\d+)(?=[,.])')) { $n[$m.Groups[1].Value] = [int]$m.Groups[2].Value }
    [pscustomobject]@{ name = $name; counts = ($n.Keys | Sort-Object | ForEach-Object { "$_ $($n[$_])" }) -join ', '; n = $n; actions = $r.ActionsRun; run = $r; gaps = "$($run['crdr_gaps'])"
        status = $(if ($name.StartsWith('INCOMPLETE ')) { 'incomplete' } elseif ($name -match ': FAILED: ') { 'failed' } elseif ($name -match ': complete, ') { 'complete' } else { "unclear: $name" }) }
}
function Invoke-Copy($w, $night, [int]$day) {
    Set-Config $w $facts.NightKey ($night | ConvertTo-Json -Compress)
    $r = [ChangeRadar.FlowTests.FlowRunner]::new($copyFlow, $w, (Night $day)); $r.Run(); Read-Run $w $r
}
# The real flow leaves out any row whose id starts 'synthetic/', so here its items' ids start 'plain/' instead.
function Invoke-Real($w, $night, [int]$day) {
    $w.Inventory = [Collections.Generic.List[ChangeRadar.FlowTests.Obj]]::new(); $w.FailedParts.Clear()
    foreach ($i in @(Get-MadeUpItems $night)) { $i.properties.environmentId = $i.properties.environmentId.Replace($facts.Prefix, 'plain/'); $w.Inventory.Add((ConvertTo-Obj $i)) }
    for ($n = 0; $n -lt $night.items; $n += 500) { $e = Get-MadeUpEnvironment $n; $w.Environments[$e.id.Replace($facts.Prefix, 'plain/')] = ConvertTo-Obj @{ environmentName = $e.name; environmentType = $e.type; environmentManaged = $e.managed } }
    if ($night.cutPart) { [void]$w.FailedParts.Add($night.cutPart) }
    $r = [ChangeRadar.FlowTests.FlowRunner]::new($realFlow, $w, (Night $day)); $r.Run(); Read-Run $w $r
}
# Every asset with its facets, as text, without row ids and what the copy is meant to write differently.
function Get-Snapshot($w) {
    $facets = @{}; foreach ($f in $w.Table('crdr_assetfingerprints')) { $facets["$($f['_crdr_asset_value'])"] += @("$($f['crdr_facet'])|$($f['crdr_name'])|$($f['crdr_value'])|$($f['crdr_evidence'])") }
    @(foreach ($a in $w.Table('crdr_assets')) { ((@($a.Keys | Where-Object { $_ -notin 'crdr_assetid', 'crdr_source', 'crdr_syntheticorg' } | Sort-Object | ForEach-Object { "$_=$($a[$_])" }) + @($facets["$($a['crdr_assetid'])"] | Sort-Object)) -join "`n").Replace('plain/', $facts.Prefix) }) | Sort-Object
}
function Get-Rows($w) {
    $facets = @{}; foreach ($f in $w.Table('crdr_assetfingerprints')) { $facets["$($f['_crdr_asset_value'])"] += @("$($f['crdr_name'])") }
    $o = [ordered]@{}; foreach ($a in $w.Table('crdr_assets')) { if ("$($a['crdr_sourceid'])".StartsWith($facts.Prefix)) { $o["$($a['crdr_sourceid'])"] = [pscustomobject]@{ name = $a['crdr_name']; type = $a['crdr_resourcetype']; changed = $a['crdr_lastmodified']; copied = [bool]$a['crdr_collectedkey']; gone = [bool]$a['crdr_gonesince']; facets = @($facets["$($a['crdr_assetid'])"]) } } }
    $o
}

Test-Case 'load-01' 'the committed copy is what its script makes from today''s estate flow' {
    $out = & (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $loadTest 'New-LoadTestFlow.ps1') -Check 2>&1; if ($LASTEXITCODE) { "$out" }
}
Test-Case 'load-02' 'six nights on the same 1,900 items: the copy and the real flow leave the same rows, facets and counts' {
    $real = New-World; $copy = New-World; Set-Config $real 'estate_max_changes_per_run' 0; Set-Config $copy $facts.MaxKey 0; $day = 0; $script:extra = @()
    foreach ($c in @('first load', 1900, 0, 0, ''), @('nothing changed', 1900, 0, 0, ''), @('1% changed', 1900, 1, 0, ''), @('1% gone', 1900, 1, 1, ''), @('back', 1900, 1, 0, ''), @('cut short', 1900, 2, 1, 'a')) {
        $day++; $night = New-MadeUpNight -Items $c[1] -Changed $c[2] -Gone $c[3] -CutPart $c[4]
        $a = Invoke-Real $real $night $day; $b = Invoke-Copy $copy $night $day
        Same "$($c[0]): status" $a.status $b.status; Same "$($c[0]): counts" $a.counts $b.counts
        $x = Get-Snapshot $real; $y = Get-Snapshot $copy; $diff = @(Compare-Object $x $y); if ($diff) { "$($c[0]): $($diff.Count) rows differ, such as $($diff[0].InputObject.Substring(0, 200))" }
        $script:extra += "$($c[0]) ($($a.status), $($a.counts)): real $($a.actions) actions, copy $($b.actions)"
        if ($c[0] -eq 'first load' -and $x.Count -ne 1900) { "first load: $($x.Count) rows" }
    }
    $synthetic = @($copy.Table('crdr_assets') | Where-Object { $_['crdr_source'] -ne (Get-Opt 'assetsource' 'synthetic') -or $_['crdr_syntheticorg'] -ne $facts.Organisation -or -not "$($_['crdr_sourceid'])".StartsWith($facts.Prefix) }).Count
    Same 'rows not labelled as the load test''s own' 0 $synthetic
}
Test-Case 'load-03' 'the rows are what the engine says, night by night, with a limit that leaves some waiting' {
    $w = New-World; Set-Config $w $facts.MaxKey 900; $day = 0
    foreach ($c in @(1900, 0, 0), @(1900, 0, 0), @(1900, 0, 0), @(1900, 3, 0), @(1900, 3, 2)) {
        $day++; $night = New-MadeUpNight -Items $c[0] -Changed $c[1] -Gone $c[2]; $r = Invoke-Copy $w $night $day
        $k = Compare-MadeUpRows -Rows (Get-Rows $w) -Night $night -Context $context -Waiting ($r.n['waiting'] + $r.n['not saved']) -GoneWaiting $r.n['gone waiting']
        foreach ($p in @($k.problems | Select-Object -First 2)) { "night ${day}: $p" }
        if ($day -le 3) { Same "night ${day}: saved, waiting" @('900, 1000', '900, 100', '100, 0')[$day - 1] "$($r.n['saved']), $($r.n['waiting'])" }
    }
    if ($k.gone -lt 20) { "only $($k.gone) marked as gone on the last night" }
}
Test-Case 'load-04' 'every row that isn''t the load test''s own is left exactly as it was, whatever the night' {
    $w = New-World; $item = Get-MadeUpItem 5 (New-MadeUpNight -Items 10); $other = 'env-1|' + $item.name + '|'; $n = 0
    foreach ($s in 'live', 'fixture', 'synthetic') { foreach ($t in 'microsoft.powerapps/canvasapps', 'microsoft.powerplatform/environmentgroups/rules') { foreach ($g in $null, '2026-12-02T04:00:00Z') {
                $n++; $id = $(if ($s -eq 'synthetic') { "synthetic/elsewhere/$n|$other" } else { "env-$n|$($item.name)|" })
                $w.Table('crdr_assets').Add((ConvertTo-Obj ([ordered]@{ crdr_assetid = $w.NewId(); crdr_sourceid = $id; crdr_resourcetype = $t; crdr_source = (Get-Opt 'assetsource' $s); crdr_collectedkey = $null; crdr_lastseen = '2026-11-01T04:00:00Z'; crdr_gonesince = $g }))) } } }
    # A live row, however unlikely, whose own id starts as the load test's do; and a synthetic one that only looks similar.
    foreach ($x in @("$($facts.Prefix)env-0000|live|", 'live'), @('synthetic/load-tests/env-0000|x|', 'synthetic')) { $w.Table('crdr_assets').Add((ConvertTo-Obj ([ordered]@{ crdr_assetid = $w.NewId(); crdr_sourceid = $x[0]; crdr_resourcetype = 'microsoft.powerapps/canvasapps'; crdr_source = (Get-Opt 'assetsource' $x[1]); crdr_collectedkey = $null; crdr_lastseen = $null; crdr_gonesince = $null }))) }
    foreach ($k in 'estate_max_changes_per_run', 'estate_gone_limit_percent') { Set-Config $w $k 7 }
    $before = @($w.Table('crdr_assets') | ForEach-Object { $json::Text($_) }); $day = 0
    foreach ($night in (New-MadeUpNight -Items 600), (New-MadeUpNight -Items 600 -Changed 5), (New-MadeUpNight -Items 600 -Gone 5), (New-MadeUpNight -Items 600 -CutPart 'other'), (New-MadeUpNight -Items 0)) { $day++; [void](Invoke-Copy $w $night $day) }
    $after = @($w.Table('crdr_assets') | ForEach-Object { $json::Text($_) }); Same 'rows before' 14 $before.Count
    foreach ($b in $before) { if ($b -cnotin $after) { "changed or removed: $b" } }
    Same 'events raised' 0 $w.Table('crdr_events').Count
    Same 'runs not named as the load test''s' 0 @($w.Table('crdr_collectionruns') | Where-Object { $_['crdr_collector'] -ne $facts.Collector -or "$($_['crdr_name'])" -match 'estate-inventory' }).Count
}
Test-Case 'load-05' 'the real flow takes no notice of the load test''s rows or runs' {
    $alone = New-World; $beside = New-World; [void](Invoke-Copy $beside (New-MadeUpNight -Items 600) 1); $before = @($beside.Table('crdr_assets') | ForEach-Object { $json::Text($_) })
    foreach ($w in $alone, $beside) {
        $w.Environments['env-1'] = ConvertTo-Obj @{ environmentName = 'Made-up environment'; environmentType = 'Production'; environmentManaged = 'true' }
        foreach ($i in 1..40) { $w.Inventory.Add((ConvertTo-Obj ([ordered]@{ name = '{0:x}{1:00000}' -f ($i % 16), $i; type = 'microsoft.powerapps/canvasapps'; properties = @{ environmentId = 'env-1'; displayName = "App $i" } }))) }
        $r1 = [ChangeRadar.FlowTests.FlowRunner]::new($realFlow, $w, (Night 2)); $r1.Run(); $w.Inventory.RemoveAt(39); $r2 = [ChangeRadar.FlowTests.FlowRunner]::new($realFlow, $w, (Night 3)); $r2.Run()
        $run = Read-Run $w $r2; Same 'status, gone' 'complete, 1' "$($run.status), $($run.n['gone'])"
    }
    $after = @($beside.Table('crdr_assets') | ForEach-Object { $json::Text($_) }); foreach ($b in $before) { if ($b -cnotin $after) { "the real flow changed: $b"; break } }
    $live = { param($w) (@($w.Table('crdr_assets') | Where-Object { "$($_['crdr_sourceid'])".StartsWith('env-1|') } | ForEach-Object { "$($_['crdr_sourceid']) $($_['crdr_gonesince']) $($_['crdr_lastseen'])" }) | Sort-Object) -join "`n" }
    Same 'the real rows' (& $live $alone) (& $live $beside)
}
Test-Case 'load-06' 'only the actions meant to differ do' {
    $changed = 'Query_page', 'Read_batch', 'Ask_1', 'Ask_2', 'Count_parts', 'Stored', 'Find_asset', 'Create_asset', 'Gone_row', 'Never_listed', 'Last_complete', 'Before_upgrade', 'Config_max_changes', 'Config_gone_percent', 'Model_change_raise_payload', 'Record_run'
    function Get-All($actions, [hashtable]$into) { foreach ($k in $actions.Keys) { $a = $actions[$k]; $own = $a.Copy(); foreach ($b in $a['actions'], $(if ($a['else']) { $a['else']['actions'] })) { if ($b) { Get-All $b $into } }; $own['actions'] = $null; $own['else'] = $null; $into[$k] = $own } }
    function Get-Text($a) { $o = @($a.Keys | Sort-Object | ForEach-Object { $v = $a[$_]; if ($v -is [ChangeRadar.FlowTests.Obj]) { "$_={$(Get-Text $v)}" } else { "$_=$($json::Text($v))" } }); $o -join ';' }
    $was = @{}; $is = @{}; Get-All $realFlow['actions'] $was; Get-All $copyFlow['actions'] $is
    foreach ($k in $was.Keys) { if (-not $is.ContainsKey($k)) { "$k is missing" } elseif (($k -in $changed) -eq ((Get-Text $was[$k]) -ceq (Get-Text $is[$k]))) { "$k $(if ($k -in $changed) { 'should differ and doesn''t' } else { 'differs' })" } }
    foreach ($k in $is.Keys) { if (-not $was.ContainsKey($k) -and $k -notmatch '^(Made_up_|Large_|Night$|Config_night$)') { "$k was added" } }
    if ($was.Count -lt 100) { "only $($was.Count) actions read" }
}
Test-Case 'load-07' 'a part cut short after its first page: what was read is compared, nothing is marked, and the run says so' {
    $w = New-World; Set-Config $w $facts.MaxKey 60; [void](Invoke-Copy $w (New-MadeUpNight -Items 20000) 1); $r = Invoke-Copy $w (New-MadeUpNight -Items 20000 -Gone 2 -CutPart '3' -CutAfter 900) 2
    Same 'status, gone' 'incomplete, 0' "$($r.status), $($r.n['gone'])"; if ($r.name -notmatch 'parts not read to the end: 3\b') { $r.name }
    Same 'read' (@(foreach ($i in 0..19999) { if ((Test-MadeUpThere $i (New-MadeUpNight -Items 20000 -Gone 2)) -and -not ($i % 17 -eq 3 -and [Math]::Floor($i / 17) -ge 1000)) { $i } }).Count) $r.n['read']
}
Test-Case 'load-08' '20,000 items, more than a page in each part: all are read, and the separate count agrees' {
    foreach ($gone in 0, 1, 37) { $w = New-World; Set-Config $w $facts.MaxKey 20; $night = New-MadeUpNight -Items 20000 -Gone $gone; $r = Invoke-Copy $w $night 1; $want = @(foreach ($i in 0..19999) { if (Test-MadeUpThere $i $night) { $i } }).Count
        Same "$gone% gone: status, read, counted" "complete, $want, $want" "$($r.status), $($r.n['read']), $($r.run.Variable('Counted'))" }
}
Test-Case 'load-09' 'one item with 2,000 operations is saved like any other, and is a change when it goes back' {
    $w = New-World; $night = New-MadeUpNight -Items 100 -Operations 2000; $r = Invoke-Copy $w $night 1; Same 'status, saved' 'complete, 100' "$($r.status), $($r.n['saved'])"
    foreach ($p in (Compare-MadeUpRows -Rows (Get-Rows $w) -Night $night -Context $context).problems) { $p }
    $long = @($w.Table('crdr_assets') | ForEach-Object { "$($_['crdr_collectedkey'])".Length } | Sort-Object)[-1]; if ($long -le 131072) { "its copy has only $long characters" }
    $night = New-MadeUpNight -Items 100; $r = Invoke-Copy $w $night 2; Same 'saved the next night' 1 $r.n['saved']; foreach ($p in (Compare-MadeUpRows -Rows (Get-Rows $w) -Night $night -Context $context).problems) { $p }
}
Test-Case 'load-10' 'without its setting the copy does nothing, and fails' {
    $w = New-World; $r = [ChangeRadar.FlowTests.FlowRunner]::new($copyFlow, $w, (Night 1)); $r.Run(); $run = Read-Run $w $r; Same 'status, rows' 'failed, 0' "$($run.status), $($w.Table('crdr_assets').Count)"
}
Test-Case 'load-11' 'it needs no admin connection, won''t start by itself, and nests no deeper than Power Automate allows (8)' {
    $f = Get-Content -Raw $FlowPath -Encoding utf8 | ConvertFrom-Json -Depth 100 -AsHashtable -DateKind String
    Same 'connections' 'shared_commondataserviceforapps' ($f.properties.connectionReferences.Keys -join ', '); Same 'first start' '2060-01-01T00:00:00Z' $f.properties.definition.triggers.Recurrence.recurrence.startTime
    function Get-Depth($a) { $deep = 0; foreach ($k in $a.Keys) { foreach ($b in @($a[$k]['actions'], $(if ($a[$k]['else']) { $a[$k]['else']['actions'] }))) { if ($b -and $b.Count) { $deep = [Math]::Max($deep, (Get-Depth $b)) } } }; $deep + 1 }
    $g = (Get-Depth $f.properties.definition.actions) - 1; if ($g -gt 8) { "nested $g deep" }
}
Test-Case 'load-13' 'every read of assets is limited to the load test''s own rows, and every new one is labelled' {
    $synthetic = Get-Opt 'assetsource' 'synthetic'; $mine = "crdr_source eq $synthetic and startswith(crdr_sourceid,'$($facts.Prefix)')"; $script:reads = 0; $script:creates = 0
    function Find-Calls($actions) {
        foreach ($k in $actions.Keys) {
            $a = $actions[$k]
            if ($a['type'] -eq 'OpenApiConnection') {
                $p = $a['inputs']['parameters']; $op = $a['inputs']['host']['operationId']; $f = "$($p['$filter'])".Replace("''", "'")
                if ($op -eq 'ListRecords' -and $p['entityName'] -eq 'crdr_assets') { $script:reads++; if (-not ($f.StartsWith($mine + ' and ') -or $f.StartsWith("@concat('$mine and "))) { "$k isn't limited to the load test's rows: $f" } }
                if ($op -eq 'CreateRecord' -and $p['entityName'] -eq 'crdr_assets') { $script:creates++; if ($p['item/crdr_source'] -ne $synthetic -or $p['item/crdr_syntheticorg'] -ne $facts.Organisation) { "$k doesn't label its row" } }
            }
            foreach ($b in $a['actions'], $(if ($a['else']) { $a['else']['actions'] })) { if ($b) { Find-Calls $b } }
        }
    }
    Find-Calls $copyFlow['actions']; Same 'reads and creates of assets found' '4, 1' "$script:reads, $script:creates"
}
Test-Case 'load-12' 'the check of the rows itself notices a wrong one' {
    $w = New-World; $night = New-MadeUpNight -Items 60; [void](Invoke-Copy $w $night 1); $first = { $o = Get-Rows $w; $o[@($o.Keys)[5]] }
    foreach ($c in @('facet', { param($r) $r.facets = @($r.facets | Select-Object -Skip 1) }), @('type', { param($r) $r.type = 'x' }), @('gone', { param($r) $r.gone = $true }), @('copy', { param($r) $r.copied = $false }), @('date', { param($r) $r.changed = 'x' }), @('name', { param($r) $r.name = 'x' })) {
        $o = Get-Rows $w; & $c[1] $o[@($o.Keys)[5]]; if (-not (Compare-MadeUpRows -Rows $o -Night $night -Context $context).problems) { "a wrong $($c[0]) isn't noticed" } }
    $o = Get-Rows $w; $o.Remove(@($o.Keys)[5]); if (-not (Compare-MadeUpRows -Rows $o -Night $night -Context $context).problems) { 'a missing row isn''t noticed' }
    $o = Get-Rows $w; $o["$($facts.Prefix)env-0000|x|"] = [pscustomobject]@{ gone = $false }; if (-not (Compare-MadeUpRows -Rows $o -Night $night -Context $context).problems) { 'an extra row isn''t noticed' }
}
Test-Case 'load-14' 'removal: only the load test''s own rows may be deleted' {
    $s = Get-Opt 'assetsource' 'synthetic'; $good = Get-MadeUpSourceId (Get-MadeUpItem 99999 (New-MadeUpNight -Items 100000))
    $row = { param($id, $source, $org) [pscustomobject]@{ crdr_sourceid = $id; crdr_source = $source; crdr_syntheticorg = $org } }
    foreach ($n in 0, 16, 99999) { if (-not (Test-LoadTestOwn (& $row (Get-MadeUpSourceId (Get-MadeUpItem $n (New-MadeUpNight -Items 100000))) $s $facts.Organisation) $s)) { "item $n isn't taken for its own" } }
    foreach ($b in @('a live row', $good, (Get-Opt 'assetsource' 'live'), $facts.Organisation), @('another organisation', $good, $s, 'elsewhere'), @('no organisation', $good, $s, $null), @('another id', "$($facts.Prefix)env-0000|live|", $s, $facts.Organisation), @('an id with more after it', "$good`n", $s, $facts.Organisation), @('a prefix in the middle', "x$good", $s, $facts.Organisation)) { if (Test-LoadTestOwn (& $row $b[1] $b[2] $b[3]) $s) { "$($b[0]) would be deleted" } }
    if (Test-LoadTestOwn $null $s) { 'a row with no item would be deleted' }
}
Test-Case 'load-15' 'reading a run''s row: failed and incomplete runs aren''t taken for complete ones; a solution that ships is noticed' {
    $w = New-World; foreach ($c in @('complete', (New-MadeUpNight -Items 100)), @('incomplete', (New-MadeUpNight -Items 100 -CutPart 'a'))) { $r = Invoke-Copy $w $c[1] 1; $x = Read-LoadTestRun $r.name $r.gaps; Same 'status' $c[0] $x.status; Same 'left for another night' $(if ($c[0] -eq 'complete') { '0, 0' } else { '-1, -1' }) "$($x.waiting), $($x.goneWaiting)" }
    $w = New-World; $r = [ChangeRadar.FlowTests.FlowRunner]::new($copyFlow, $w, (Night 1)); $r.Run(); $r = Read-Run $w $r; Same 'status' 'failed' (Read-LoadTestRun $r.name $r.gaps).status
    $w = New-World; Set-Config $w $facts.MaxKey 30; $r = Invoke-Copy $w (New-MadeUpNight -Items 100) 1; Same 'waiting' 70 (Read-LoadTestRun $r.name $r.gaps).waiting
    Same 'solutions that ship' 'ChangeRadarCore, ChangeRadarHandlers, ChangeRadarAsk' ((Get-ShippedSolutions 'Active', 'ChangeRadarCore', 'Default', 'ChangeRadarHandlers', 'ChangeRadarAsk') -join ', ')
}
Test-Case 'load-16' 'the rows Add-LoadTestRows.ps1 writes: the ones the flow saved agree with them, and with the rest added, a night with nothing changed saves nothing' {
    Import-Module (Join-Path $loadTest 'LoadTestMemory.psm1') -Force
    # Saved copies are compared as text, so the runner must write text as Power Automate does (seen in pp-lab, 18 December 2026).
    Same 'text as Power Automate writes it' '{"a":"say \"hi\" <&> it''s"}' ($json::Text($json::Parse('{"a":"say \"hi\" <&> it''s"}')))
    $w = New-LoadTestWorld; Set-Config $w $facts.MaxKey 300; $night = New-MadeUpNight -Items 2000; $r = Invoke-Copy $w $night 1
    Same 'first night: status, saved, waiting' 'complete, 300, 1700' "$($r.status), $($r.n['saved']), $($r.n['waiting'])"
    $want = Get-LoadTestFirstLoadRows -Items 2000 -FlowPath $FlowPath; $nav = 'crdr_asset_assetfingerprint_asset'
    $columns = @(($schema.tables | Where-Object name -eq 'asset').columns.name | ForEach-Object { "crdr_$_" })
    $facets = @{}; foreach ($f in $w.Table('crdr_assetfingerprints')) { $facets["$($f['_crdr_asset_value'])"] += @("$($f['crdr_facet'])|$($f['crdr_name'])|$($f['crdr_value'])|$($f['crdr_evidence'])") }
    $saved = @{}; $differ = 0
    foreach ($a in $w.Table('crdr_assets')) {
        $id = "$($a['crdr_sourceid'])"; $saved[$id] = $true; $row = [ordered]@{}; foreach ($c in $columns) { $row[$c] = $a[$c] }
        $p = @(Compare-LoadTestRow -Id $id -Body $want[$id] -Row $row -Facets @($facets["$($a['crdr_assetid'])"] | Where-Object { $_ })); if ($p) { $differ++; if ($differ -le 2) { $p[0] } }
    }
    Same 'saved rows that differ from the worked-out ones' 0 $differ
    # As Dataverse gives a row back: the yes-or-no columns nobody writes come back false, and that agrees; a changed column doesn't.
    $a = $w.Table('crdr_assets')[0]; $id = "$($a['crdr_sourceid'])"; $row = [ordered]@{}; foreach ($c in $columns) { $row[$c] = $a[$c] }
    $fs = @($facets["$($a['crdr_assetid'])"] | Where-Object { $_ }); $row['crdr_managed'] = $false; $row['crdr_microsoftsystem'] = $false
    $p = @(Compare-LoadTestRow -Id $id -Body $want[$id] -Row $row -Facets $fs); if ($p) { "Dataverse's false default taken for a difference: $($p[0])" }
    $row['crdr_managed'] = $true; if (-not @(Compare-LoadTestRow -Id $id -Body $want[$id] -Row $row -Facets $fs)) { 'true in a yes-or-no column nobody writes isn''t noticed' }; $row['crdr_managed'] = $false
    $row['crdr_name'] = 'x'; if (-not @(Compare-LoadTestRow -Id $id -Body $want[$id] -Row $row -Facets $fs)) { 'a changed name isn''t noticed' }
    $row['crdr_name'] = $a['crdr_name']; if (-not @(Compare-LoadTestRow -Id $id -Body $want[$id] -Row $row -Facets @($fs | Select-Object -Skip 1))) { 'a missing facet isn''t noticed' }
    foreach ($id in $want.Keys) {
        if ($saved.ContainsKey($id)) { continue }
        $b = $json::Parse($want[$id]); $a = [ChangeRadar.FlowTests.Obj]::new(); $a['crdr_assetid'] = $w.NewId(); foreach ($k in $b.Keys) { if ($k -ne $nav) { $a[$k] = $b[$k] } }; $w.Table('crdr_assets').Add($a)
        foreach ($f in $b[$nav]) { $x = $f.Copy(); $x['crdr_assetfingerprintid'] = $w.NewId(); $x['_crdr_asset_value'] = $a['crdr_assetid']; $w.Table('crdr_assetfingerprints').Add($x) }
    }
    $r = Invoke-Copy $w $night 2; Same 'next night: status, saved, waiting' 'complete, 0, 0' "$($r.status), $($r.n['saved']), $($r.n['waiting'])"
    $c = Compare-MadeUpRows -Rows (Get-Rows $w) -Night $night -Context $context; foreach ($p in $c.problems) { $p }; Same 'rows right' 2000 $c.right
}
Test-Case 'load-17' 'removal: the rows are split into small requests, each row once and in order' {
    $ids = { param($n) @(for ($i = 0; $i -lt $n; $i++) { "id-$i" }) }
    $sizes = { param($n, $size) (@(Split-LoadTestRemoval -Ids (& $ids $n) -Size $size) | ForEach-Object { $_.Count }) -join ' ' }
    foreach ($c in @(0, 20, ''), @(1, 20, '1'), @(19, 20, '19'), @(20, 20, '20'), @(21, 20, '20 1'), @(45, 20, '20 20 5'), @(5, 1, '1 1 1 1 1'), @(7, 100, '7')) { Same "$($c[0]) rows in requests of $($c[1])" $c[2] (& $sizes $c[0] $c[1]) }
    $r = @(Split-LoadTestRemoval -Ids (& $ids 45) -Size 20)
    Same 'one row is still a list' 'True' (@(Split-LoadTestRemoval -Ids (& $ids 1) -Size 20)[0] -is [array])
    Same 'the third request' 'id-40 id-41 id-42 id-43 id-44' ($r[2] -join ' '); Same 'every row once, in order' ((& $ids 45) -join ' ') (@($r | ForEach-Object { $_ }) -join ' ')
    foreach ($bad in 0, -1) { $threw = $false; try { [void](Split-LoadTestRemoval -Ids (& $ids 3) -Size $bad) } catch { $threw = $true }; if (-not $threw) { "requests of $bad rows aren't refused" } }
    # The removal that needed three runs had 10,000 items, 100 to a request (ADR 0040, 22 December 2026).
    $f = Get-LoadTestRemovalFacts; $r = @(Split-LoadTestRemoval -Ids (& $ids 10000) -Size $f.RequestSize)
    Same 'rows to a round, rows to a request, requests at once, seconds to wait for one, rounds with nothing gone before stopping, seconds to wait after a round that left rows' '600, 20, 6, 120, 5, 10' "$($f.RoundSize), $($f.RequestSize), $($f.AtOnce), $($f.TimeoutSec), $($f.IdleLimit), $($f.LeftWaitSec)"
    Same 'a round with every request stuck: minutes at most' 10 ($f.RoundSize / $f.RequestSize / $f.AtOnce * $f.TimeoutSec / 60)
    Same '10,000 rows: requests, largest, rows in all' '500, 20, 10000' "$($r.Count), $(($r | ForEach-Object { $_.Count } | Measure-Object -Maximum).Maximum), $(($r | ForEach-Object { $_.Count } | Measure-Object -Sum).Sum)"
}
Test-Case 'load-18' 'removal: reading a request''s answer: deleted, gone already, and left for another try' {
    $part = { param($status, $body = '') "--batchresponse_1`r`nContent-Type: application/http`r`nContent-Transfer-Encoding: binary`r`n`r`nHTTP/1.1 $status`r`nOData-Version: 4.0`r`n`r`n$body`r`n" }
    $read = { param($text, $sent) $a = Read-LoadTestRemovalAnswer -Text $text -Sent $sent; "$($a.deleted), $($a.goneAlready), $($a.left)" }
    $missing = '{"error":{"code":"0x80040217","message":"crdr_asset With Id = 00000000-0000-4000-8000-000000000001 Does Not Exist"}}'
    Same 'all deleted' '3, 0, 0' (& $read ((1..3 | ForEach-Object { & $part '204 No Content' }) -join '') 3)
    # Gone already: an earlier request that was given up on had deleted it after all. That isn't a failure.
    Same 'two deleted, one gone already, one refused' '2, 1, 1' (& $read ((& $part '204 No Content') + (& $part '404 Not Found' $missing) + (& $part '204 No Content') + (& $part '429 Too Many Requests' '{"error":{"code":"0x80072322"}}')) 4)
    # A 404 without Dataverse's "does not exist" code isn't a row that has gone: counted as progress, one that came back
    # every round would keep the removal going for ever.
    Same 'a 404 that isn''t "does not exist" is left' '1, 0, 2' (& $read ((& $part '404 Not Found' '{"error":{"code":"0x80060888","message":"Resource not found for the segment"}}') + (& $part '204 No Content') + (& $part '404 Not Found')) 3)
    Same 'the code belongs to its own part only' '0, 1, 1' (& $read ((& $part '404 Not Found') + (& $part '404 Not Found' $missing)) 2)
    Same 'an answer that stops early' '1, 0, 19' (& $read (& $part '204 No Content') 20)
    Same 'no answer at all' '0, 0, 20' (& $read '' 20); Same 'no answer at all (nothing)' '0, 0, 20' (& $read $null 20)
    Same 'a status inside an error''s text isn''t counted' '0, 0, 1' (& $read (& $part '500 Internal Server Error' '{"error":{"message":"expected HTTP/1.1 204 No Content"}}') 1)
    Same 'more answers than rows sent never makes "left" negative' '2, 0, 0' (& $read ((1..2 | ForEach-Object { & $part '204 No Content' }) -join '') 1)
}
Test-Case 'load-19' 'removal: a round where nothing goes is tried again after a wait, and only five in a row stop it' {
    $step = { param($progress, $idle) $s = Get-LoadTestRemovalStep -Progress $progress -Idle $idle; "$($s.idle), $($s.waitSec), $($s.stop)" }
    foreach ($c in @(40, 0, '0, 0, False'), @(1, 4, '0, 0, False'), @(0, 0, '1, 60, False'), @(0, 1, '2, 120, False'), @(0, 2, '3, 180, False'), @(0, 3, '4, 240, False'), @(0, 4, '5, 0, True'), @(0, 9, '10, 0, True')) { Same "$($c[0]) gone after $($c[1]) round(s) with nothing" $c[2] (& $step $c[0] $c[1]) }
    $left = { param($progress, $idle, $n) $s = Get-LoadTestRemovalStep -Progress $progress -Idle $idle -Left $n; "$($s.idle), $($s.waitSec), $($s.stop)" }
    Same 'some gone, some left: a short wait' '0, 10, False' (& $left 40 2 20); Same 'all gone: no wait' '0, 0, False' (& $left 40 2 0); Same 'none gone, some left: the growing wait' '1, 60, False' (& $left 0 0 20)
}
Test-Case 'load-20' 'removal: the script uses the checked pieces, and still checks each row and the environment' {
    $text = Get-Content -Raw (Join-Path $loadTest 'Remove-LoadTest.ps1') -Encoding utf8
    foreach ($need in 'Connect-LoadTest \$EnvironmentUrl', 'Split-LoadTestRemoval -Ids \$ids -Size \$removal\.RequestSize', 'Select-Object -First \$removal\.RoundSize', 'Read-LoadTestRemovalAnswer', 'Get-LoadTestRemovalStep', '-TimeoutSec \(\$using:removal\)\.TimeoutSec', '-ThrottleLimit \$removal\.AtOnce', 'if \(-not \$Apply\) \{[^}]*return \}') { if ($text -notmatch $need) { "the script has no '$need'" } }
    Same 'rows checked before they''re counted or deleted' 2 ([regex]::Matches($text, 'foreach \(\$x in \$r\) \{ Assert-Own \(& \$k\.asset \$x\) \}').Count)
    if ($text -match '\$i \+= 100|-TimeoutSec 600') { 'the old request size or wait is still there' }
    if ($text -match '-MaximumRetryCount|-RetryIntervalSec') { 'a request retries by itself, so it can outlast the wait the round counts on' }
    # Order, not only presence: each round's rows are checked before any is sent, the round looks for demo data and matching
    # first, and nothing is changed before the -Apply guard.
    $at = { param($s, $from = 0) $text.IndexOf($s, $from, [StringComparison]::Ordinal) }
    $loop = & $at 'while ($true) {'; $check = & $at 'foreach ($x in $r) { Assert-Own (& $k.asset $x) }' $loop; $split = & $at 'Split-LoadTestRemoval -Ids' $loop; $send = & $at '-Method POST' $loop; $look = & $at '$obstacle = Get-Obstacle; if ($obstacle) { throw' $loop
    if ($loop -lt 0 -or $check -lt 0 -or $split -lt 0 -or $send -lt 0 -or $look -lt 0) { 'the round''s loop, check, split, send or look for an obstacle wasn''t found' }
    elseif (-not ($look -lt $check -and $check -lt $split -and $split -lt $send)) { 'a round doesn''t look for an obstacle, check its rows, split them and send them in that order' }
    $guard = [regex]::Match($text, 'if \(-not \$Apply\) \{[^}]*return \}').Index
    foreach ($write in "'PATCH'", "'DELETE'", '-Method POST') { $first = & $at $write; if ($first -lt 0) { "the script has no $write" } elseif ($first -lt $guard) { "$write comes before the -Apply guard" } }
}

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
if (Get-Variable extra -Scope Script -ErrorAction Ignore) { 'What each night cost, for the 1,900 items (the copy''s extra actions make up its items):'; $script:extra | ForEach-Object { "  $_" } }
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
