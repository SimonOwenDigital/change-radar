#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the generated estate flow (solutions/design/flows/CollectEstate.json) in memory on the engine's whole-night cases
    (tests/estate/estate.json, 'nights') and on faults the engine doesn't model (ADR 0040). Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs runs the design against made-up tables and a made-up inventory, so these cases check the flow
    itself, not a copy of its logic. Nothing is read from or written to any environment. What it can't show is whether
    Microsoft's connectors accept the design: that takes a run in the development environment.
.PARAMETER FlowPath
    Another copy of the flow, for example one broken on purpose to show that these tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'CollectEstate.json'),
    [string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'estate' 'estate.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [string[]]$Only = @()
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
$json = [ChangeRadar.FlowTests.J]
$definition = $json::Parse((Get-Content -Raw $FlowPath -Encoding utf8))['properties']['definition']
$design = Get-Content -Raw $FlowPath -Encoding utf8 | ConvertFrom-Json -Depth 100 -AsHashtable
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$d = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = $got; Note = $note }) }
function Has($o, [string]$name) { $null -ne $o.PSObject.Properties[$name] }
function Opt($o, [string]$name, $default = $null) { if (Has $o $name) { $o.$name } else { $default } }
function ConvertTo-Obj($o) { $json::Parse(($o | ConvertTo-Json -Depth 20 -Compress)) }
function Get-Opt([string]$choice, [string]$value) { [long]("$($schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($schema.choices.$choice), $value) }
$synthetic = Get-Opt 'assetsource' 'synthetic'

# The expression that makes the saved copy, taken from the flow.
function Find-Action($actions, [string]$name) {
    foreach ($k in $actions.Keys) {
        if ($k -eq $name) { return $actions[$k] }
        foreach ($b in @($actions[$k]['actions'], $(if ($actions[$k]['else']) { $actions[$k]['else']['actions'] }))) { if ($b) { $f = Find-Action $b $name; if ($f) { return $f } } }
    }
}
$top = $design.properties.definition.actions
$copySelect = (Find-Action $top 'Page_copies').inputs.select
$modelXml = (Find-Action $top 'Model_xml').inputs
$modelRows = (Find-Action $top 'Model_rows').inputs.select
$models = @(@{ crdr_value = 'gpt-a'; crdr_aliases = 'model-a' }, @{ crdr_value = 'gpt-b'; crdr_aliases = 'model-b|model b' })

# ---------- made-up tables and inventory ----------
function New-World {
    $w = [ChangeRadar.FlowTests.World]::new(); $w.PageSize = 40
    foreach ($t in $schema.tables) {
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $t.columns) { $cols["crdr_$($c.name)"] = $(if ($c.PSObject.Properties['maxLength']) { $c.maxLength } else { 0 }) }
        $w.Columns["crdr_$(if ($t.name.EndsWith('y')) { $t.name.Substring(0, $t.name.Length - 1) + 'ies' } else { $t.name + 's' })"] = $cols
    }
    $w.Environments['env-1'] = ConvertTo-Obj @{ environmentName = 'Made-up environment'; environmentType = 'Production'; environmentManaged = 'true' }
    foreach ($m in $models) { $w.Table('crdr_facetvalues').Add((ConvertTo-Obj ($m + @{ crdr_facet = (Get-Opt 'facet' 'model'); crdr_active = $true }))) }
    $w
}
function Add-Run($w, [string]$name, [string]$on, [string]$collector = 'estate-inventory') { $w.Table('crdr_collectionruns').Add((ConvertTo-Obj @{ crdr_collectionrunid = $w.NewId(); crdr_name = $name; crdr_collector = $collector; crdr_startedon = $on })) }
function Set-Config($w, [string]$key, $value) { [void]$w.Table('crdr_configs').RemoveAll({ param($r) $r['crdr_key'] -eq $key }); $w.Table('crdr_configs').Add((ConvertTo-Obj @{ crdr_configid = $w.NewId(); crdr_key = $key; crdr_value = "$value" })) }
function New-Item2([string]$id, [string]$version, [hashtable]$more = @{}, [string]$type = 'microsoft.powerapps/canvasapps') {
    $p = $id.Split('|'); ConvertTo-Obj ([ordered]@{ name = $p[1]; type = $type; properties = ([ordered]@{ environmentId = $p[0]; displayName = $version } + $more) })
}
$copyRunner = [ChangeRadar.FlowTests.FlowRunner]::new($definition, (New-World), '2026-12-31T04:00:00Z'); $copies = @{}
function Get-Copy($item, [switch]$AsIs) {
    $key = $json::Text($item); if ($copies.ContainsKey($key)) { return $copies[$key] }
    $asRead = $item.Copy(); if (-not $AsIs) { $asRead['environmentName'] = 'Made-up environment'; $asRead['environmentType'] = 'Production'; $asRead['environmentManaged'] = 'true' }
    $given = [Collections.Generic.Dictionary[string, object]]::new()
    $given['Model_rows'] = [Collections.Generic.List[object]]@($models | ForEach-Object { $copyRunner.SelectOne($modelRows, (ConvertTo-Obj $_), $given) })
    $given['Model_xml'] = $copyRunner.Evaluate($modelXml, $given)
    $copies[$key] = $copyRunner.SelectOne($copySelect, $asRead, $given); $copies[$key]
}
function Add-Asset($w, [string]$id, [string]$type = 'microsoft.powerapps/canvasapps', [string]$source = 'live', $copy = $null, $lastSeen = $null, $goneSince = $null) {
    $w.Table('crdr_assets').Add((ConvertTo-Obj ([ordered]@{ crdr_assetid = $w.NewId(); crdr_sourceid = $id; crdr_resourcetype = $type; crdr_source = (Get-Opt 'assetsource' $source); crdr_collectedkey = $copy; crdr_lastseen = $lastSeen; crdr_gonesince = $goneSince })))
}
function Set-Faults($w) {
    $w.Missed.Clear(); $w.Repeated.Clear(); $w.FailedParts.Clear(); $w.FailedActions.Clear(); $w.FailedOnce.Clear(); $w.FailSave.Clear(); $w.FailDates.Clear(); $w.Finds.Clear(); $w.Asked.Clear()
    $w.FailFirst = 0; $w.FailPartAfterPages = 0; $w.TextErrors = $false; $w.CutShort.Clear()
}
# One night. What the run says about itself is read from the row it writes, so that is checked too.
function Invoke-Night($w, [string]$start) {
    $r = [ChangeRadar.FlowTests.FlowRunner]::new($definition, $w, $start); $w.Writes = 0
    $r.Run()
    $run = $w.Table('crdr_collectionruns')[-1]; $name = "$($run['crdr_name'])"; $gaps = "$($run['crdr_gaps'])"
    if ($run['crdr_startedon'] -ne $start) { throw "The run wrote no row. $(@($r.Errors | Select-Object -First 3) -join ' | ') Status $($r.RunStatus)" }
    $n = @{}; foreach ($m in [regex]::Matches($gaps, '(read|not saved|saved|waiting|back|gone|gone waiting|not cleared|not marked) (\d+)(?=[,.])')) { $n[$m.Groups[1].Value] = [int]$m.Groups[2].Value }
    $status = if ($name.StartsWith('INCOMPLETE ')) { 'incomplete' } elseif ($name -match ': FAILED: ') { 'failed' } elseif ($name -match ': complete, ') { 'complete' } else { "unclear: $name" }
    if (($r.RunStatus -eq 'Failed') -ne ($status -eq 'failed')) { $status = "row says $status, run $($r.RunStatus)" }
    [pscustomobject]@{ status = $status; reason = "$name | $gaps"; new = $r.Variable('New').Count; changed = $r.Variable('Changed').Count; saved = $n['saved']; failed = $n['not saved']; back = $n['back']; marked = $n['gone']; waiting = $n['waiting']
        waitingGone = $n['gone waiting']; notCleared = $n['not cleared']; notMarked = $n['not marked']; actions = $r.ActionsRun; writes = $w.Writes; errors = @($r.Errors) }
}
function Night([int]$n) { ([datetime]'2026-12-31').AddDays($n).ToString('yyyy-MM-dd') + 'T04:00:00Z' }
function Item-Id([int]$n) { 'env-1|{0:x}{1:00000}|' -f ($n % 16), $n }
function Ids($night, [string]$name) { if (Has $night $name) { foreach ($r in $night.$name) { if ($null -ne $r) { foreach ($n in $r[0]..$r[1]) { Item-Id $n } } } } }
$d0 = '2026-12-31T04:00:00Z'
function Name-Date($v) { if ($v -is [string] -and $v -match '^D0$') { $d0 } elseif ($v -is [string] -and $v -match '^N(\d+)$') { Night ([int]$Matches[1]) } else { $v } }
function Rows-Of($w, [string]$id) { @($w.Table('crdr_assets') | Where-Object { "$($_['crdr_sourceid'])" -eq $id }) }

# ---------- the saved copy ----------
$baseJson = $d.copy.base | ConvertTo-Json -Depth 20
foreach ($c in $d.copy.cases) {
    if (($Only -and $c.id -notin $Only) -or (Has $c 'rules')) { continue }   # the flow's version of the rules is fixed when it's generated
    $item = $baseJson | ConvertFrom-Json -Depth 20 -DateKind String
    $path = if (Has $c 'model') { 'properties.model' } else { Opt $c 'path' }; $value = 'model-a'; if (Has $c 'value') { $value = $c.value }   # not from an if: that would unroll a one-item list
    if ($path) {
        $steps = $path -split '\.'; $at = $item; foreach ($s in @($steps | Select-Object -SkipLast 1)) { $at = $at.$s }
        $at | Add-Member -NotePropertyName $steps[-1] -NotePropertyValue $value -Force
    }
    $copy = Get-Copy (ConvertTo-Obj $item) -AsIs; $g = $copy -ceq (Get-Copy (ConvertTo-Obj ($baseJson | ConvertFrom-Json -Depth 20 -DateKind String)) -AsIs)
    Add-Row $c.id (($g -eq $c.same) -and $copy.StartsWith('env-1|a1b2|')) "same: $g" (Opt $c 'note')
}

# ---------- the engine's nights ----------
foreach ($c in $d.nights.cases) {
    if ($Only -and $c.id -notin $Only) { continue }
    $w = New-World
    foreach ($s in $c.stored) { foreach ($n in $s.range[0]..$s.range[1]) {
            $id = Item-Id $n; $v = if (Has $s 'copy') { $s.copy } else { 'v1' }
            Add-Asset $w $id -copy $(if ($v) { Get-Copy (New-Item2 $id $v) } else { $null }) -lastSeen (Name-Date (Opt $s 'lastSeen')) -goneSince (Opt $s 'goneSince') } }
    foreach ($x in @(Opt $c 'extra' @())) { $v = Opt $x 'copy'; Add-Asset $w $x.id $x.type $x.source $(if ($v) { Get-Copy (New-Item2 $x.id.ToLowerInvariant() $v) } else { $null }) (Opt $x 'lastSeen') }
    # Runs that must not be taken for a good one, then the good one the case starts from.
    Add-Run $w 'match 2026-12-31 05:00: complete, assets written 3' '2026-12-31T05:00:00Z' 'match'
    Add-Run $w 'INCOMPLETE estate-inventory 2026-12-31 06:00: parts not read to the end: f. read 3' '2026-12-31T06:00:00Z'
    Add-Run $w 'estate-inventory 2026-12-31 07:00: resources 3, FAILED: assets written not confirmed' '2026-12-31T07:00:00Z'
    if (Opt $c 'upgrade' $false) { Add-Run $w 'estate-inventory 2026-12-30 04:00: resources 9, assets written 9' '2026-12-30T04:00:00Z'; Add-Run $w 'estate-inventory 2026-12-31 04:00: resources 9, assets written 9' $d0 }
    elseif (-not (Opt $c 'fresh' $false)) { Add-Run $w 'estate-inventory 2026-12-30 04:00: complete, read 9' '2026-12-30T04:00:00Z'; Add-Run $w 'estate-inventory 2026-12-31 04:00: complete, read 9' $d0 }
    $bad = [Collections.Generic.List[string]]::new(); $i = 0
    try {
        foreach ($night in $c.nights) {
            $i++; Set-Faults $w
            $there = [ordered]@{}; foreach ($r in $night.tenant) { foreach ($n in $r[0]..$r[1]) { $there[(Item-Id $n)] = $r[2] } }
            $w.Inventory = [Collections.Generic.List[ChangeRadar.FlowTests.Obj]]::new(); foreach ($id in $there.Keys) { $w.Inventory.Add((New-Item2 $id $there[$id])) }
            foreach ($id in @(Ids $night 'missed')) { [void]$w.Missed.Add($id) }; foreach ($id in @(Ids $night 'repeats')) { [void]$w.Repeated.Add($id) }
            foreach ($p in @(Opt $night 'partsNotRead' @())) { [void]$w.FailedParts.Add($p) }
            foreach ($l in @('foundFirst', 'Ask_1'), @('foundSecond', 'Ask_2')) { if (Has $night $l[0]) { if ($null -eq $night.($l[0])) { [void]$w.FailedActions.Add($l[1]) } else { $w.Finds[$l[1]] = [Collections.Generic.HashSet[string]]::new([string[]]@($night.($l[0]))) } } }
            if (Has $night 'fails') { foreach ($p in $night.fails.PSObject.Properties) { $w.FailSave[(Item-Id ([int]$p.Name))] = $p.Value } }
            $w.FailFirst = [int](Opt $night 'failCount' 0)
            if ($w.FailFirst) { $w.GetType().GetField('firstWrites', 'NonPublic,Instance').SetValue($w, 0) }
            Set-Config $w 'estate_max_changes_per_run' (Opt $night 'limit' 1000); Set-Config $w 'estate_gone_limit_percent' (Opt $night 'percent' 20)
            $run = Invoke-Night $w (Night $i)
            foreach ($p in $night.expect.PSObject.Properties) { if ("$($run.($p.Name))" -cne "$($p.Value)") { $bad.Add("night $i $($p.Name): expected $($p.Value), got $($run.($p.Name)) [$($run.reason)] $($run.errors | Select-Object -First 2)") } }
        }
        foreach ($k in @(Opt $c 'check' @())) {
            $id = if (Has $k 'id') { $k.id } else { Item-Id $k.item }
            $found = @(Rows-Of $w $id); if ($found.Count -ne 1) { $bad.Add("$id`: $($found.Count) rows"); continue }
            if ((Has $k 'copy') -and "$($found[0]['crdr_collectedkey'])" -cne (Get-Copy (New-Item2 $id $k.copy))) { $bad.Add("$id has the wrong copy") }
            foreach ($f in @('goneSince', 'crdr_gonesince'), @('lastSeen', 'crdr_lastseen')) { if ((Has $k $f[0]) -and "$($found[0][$f[1]])" -cne "$(Name-Date $k.($f[0]))") { $bad.Add("$id $($f[0]): expected '$(Name-Date $k.($f[0]))', got '$($found[0][$f[1]])'") } }
        }
        $assets = $w.Table('crdr_assets')
        if ((Has $c 'rows') -and $assets.Count -ne $c.rows) { $bad.Add("rows: expected $($c.rows), got $($assets.Count)") }
        if (Has $c 'gone') { $g = @($assets | Where-Object { $_['crdr_gonesince'] }).Count; if ($g -ne $c.gone) { $bad.Add("gone: expected $($c.gone), got $g") } }
        if (Has $c 'goneOn') {
            $by = @{}; foreach ($a in $assets) { if ($a['crdr_gonesince']) { $by["$($a['crdr_gonesince'])|$($a['crdr_lastseen'])"]++ } }
            foreach ($p in $c.goneOn.PSObject.Properties) { $k = @($p.Name.Split('|') | ForEach-Object { Name-Date $_ }) -join '|'; if ([int]$by[$k] -ne $p.Value) { $bad.Add("gone on $($p.Name): expected $($p.Value), got $([int]$by[$k])") } }
        }
    } catch { $bad.Add("night $i stopped: $($_.Exception.InnerException ? $_.Exception.InnerException.Message : $_.Exception.Message)") }
    Add-Row $c.id ($bad.Count -eq 0) $(if ($bad.Count) { $bad -join '; ' } else { "$i night(s)" }) $c.name
}

# ---------- what only the flow can get wrong ----------
# Each block returns the problems it found; none means it passed.
function Test-Case([string]$id, [string]$name, [scriptblock]$block) {
    if ($Only -and $id -notin $Only) { return }
    $bad = @(try { & $block } catch { "stopped: $($_.Exception.InnerException ? $_.Exception.InnerException.Message : $_.Exception.Message)" })
    Add-Row $id ($bad.Count -eq 0) $(if ($bad) { $bad -join '; ' } else { 'as expected' }) $name
}
function Same([string]$what, $expected, $got) { if ("$expected" -cne "$got") { "${what}: expected '$expected', got '$got'" } }
function New-Estate([int]$stored, [int]$there = $stored) {
    $w = New-World; Add-Run $w 'estate-inventory 2026-12-31 04:00: complete, read 9' $d0
    if ($stored) { foreach ($n in 1..$stored) { $id = Item-Id $n; Add-Asset $w $id -copy (Get-Copy (New-Item2 $id 'v1')) } }
    if ($there) { foreach ($n in 1..$there) { $w.Inventory.Add((New-Item2 (Item-Id $n) 'v1')) } }
    $w
}
Test-Case 'flow-01' 'a night with nothing changed costs the same, and writes only its run, whatever the size' {
    $small = New-Estate 64; $small.PageSize = 1000; $large = New-Estate 1600; $large.PageSize = 1000
    $a = Invoke-Night $small (Night 1); $b = Invoke-Night $large (Night 1)
    Same 'actions for 1,600 items' $a.actions $b.actions; Same 'writes' '1, 1' "$($a.writes), $($b.writes)"
}
Test-Case 'flow-02' 'a part that fails on a later page: what was read is compared, the rest is not taken for gone' {
    $w = New-Estate 320; $w.PageSize = 5; [void]$w.FailedParts.Add('3'); $w.FailPartAfterPages = 2
    $r = Invoke-Night $w (Night 1); Same 'status' 'incomplete' $r.status; Same 'marked' 0 $r.marked; Same 'saved' 0 $r.saved
    if ($r.reason -notmatch 'parts not read to the end: 3\b') { "doesn't name the part: $($r.reason)" }
}
Test-Case 'flow-03' 'nothing could be read at all: the run fails' {
    $w = New-Estate 20; [void]$w.FailedActions.Add('Query_page'); $r = Invoke-Night $w (Night 1); Same 'status' 'failed' $r.status; Same 'marked' 0 $r.marked
    if ($r.reason -notmatch 'Query_page was made to fail') { "doesn't give the error: $($r.reason)" }
}
Test-Case 'flow-04' 'the separate count fails: incomplete, changes still saved, nothing marked' {
    $w = New-Estate 20 19; $w.Inventory.Add((New-Item2 (Item-Id 30) 'v1')); [void]$w.FailedActions.Add('Count_parts')
    $r = Invoke-Night $w (Night 1); Same 'status' 'incomplete' $r.status; Same 'saved' 1 $r.saved; Same 'marked' 0 $r.marked
}
Test-Case 'flow-05' 'clearing a returned item''s dates fails: the run goes on, and it is cleared the next night' {
    $w = New-Estate 20 21; $id = Item-Id 21; Add-Asset $w $id -copy (Get-Copy (New-Item2 $id 'v1')) -lastSeen '2026-12-01T04:00:00Z' -goneSince '2026-12-02T04:00:00Z'; [void]$w.FailDates.Add($id)
    $r = Invoke-Night $w (Night 1); Same 'status' 'complete' $r.status; Same 'back, not cleared' '0, 1' "$($r.back), $($r.notCleared)"
    Set-Faults $w; $r = Invoke-Night $w (Night 2); Same 'back the next night' 1 $r.back; Same 'gone since' '' @(Rows-Of $w $id)[0]['crdr_gonesince']
}
Test-Case 'flow-06' 'marking an item fails: the others are marked, and it is marked the next night' {
    $w = New-Estate 50 47; [void]$w.FailDates.Add((Item-Id 49)); $r = Invoke-Night $w (Night 1)
    Same 'status' 'complete' $r.status; Same 'marked, not marked' '2, 1' "$($r.marked), $($r.notMarked)"; Same 'left alone' '' @(Rows-Of $w (Item-Id 49))[0]['crdr_gonesince']
    Set-Faults $w; $r = Invoke-Night $w (Night 2); Same 'marked the next night' 1 $r.marked
}
Test-Case 'flow-07' 'the two look-ups are at least ten minutes apart' {
    $w = New-Estate 50 49; [void](Invoke-Night $w (Night 1)); $at = @($w.Asked | Where-Object { $_.Item1 -like 'Ask_*' })
    Same 'look-ups' 2 $at.Count; if ($at.Count -eq 2 -and ($at[1].Item2 - $at[0].Item2).TotalMinutes -lt 10) { 'too close together' }
}
Test-Case 'flow-08' 'reading the items to save fails: they count as failed, and are saved the next night' {
    $w = New-Estate 100 103; [void]$w.FailedActions.Add('Read_batch'); $r = Invoke-Night $w (Night 1); Same 'status, saved, failed' 'complete, 0, 3' "$($r.status), $($r.saved), $($r.failed)"
    Set-Faults $w; $r = Invoke-Night $w (Night 2); Same 'saved the next night' 3 $r.saved
}
Test-Case 'flow-09' 'a copy too long for its column counts as a failed save, is never cut short, and the rest are saved' {
    $w = New-Estate 20 22; $w.Columns['crdr_assets']['crdr_collectedkey'] = 5000; $w.Inventory[21] = New-Item2 (Item-Id 22) 'v1' @{ ownerId = 'x' * 6000 }; $w.Columns['crdr_assets']['crdr_ownerobjectid'] = 0
    $r = Invoke-Night $w (Night 1); Same 'saved, failed' '1, 1' "$($r.saved), $($r.failed)"; Same 'its copy' '' @(Rows-Of $w (Item-Id 22))[0]['crdr_collectedkey']
}
Test-Case 'flow-10' 'names outside 0 to 9 and a to f are read, saved, then marked, and not taken for another part' {
    $w = New-Estate 40; foreach ($n in 'zebra', 'Yak', '_x') { $w.Inventory.Add((New-Item2 "env-1|$n|" 'v1')) }
    $r = Invoke-Night $w (Night 1); Same 'status, saved' 'complete, 3' "$($r.status), $($r.saved)"; $r = Invoke-Night $w (Night 2); Same 'unchanged' '0, 0' "$($r.new), $($r.changed)"
    $w.Inventory.RemoveAt($w.Inventory.Count - 1); $r = Invoke-Night $w (Night 3); Same 'marked' 1 $r.marked
}
Test-Case 'flow-11' 'the same name in two environments: only the one that changed is saved' {
    $w = New-Estate 20; $id = 'env-2|' + (Item-Id 5).Split('|')[1] + '|'; $w.Inventory.Add((New-Item2 $id 'v1'))
    $r = Invoke-Night $w (Night 1); Same 'new, changed, saved' '1, 0, 1' "$($r.new), $($r.changed), $($r.saved)"; $r = Invoke-Night $w (Night 2); Same 'the next night' '0, 0' "$($r.new), $($r.changed)"
}
Test-Case 'flow-12' 'a limit of 0 means no limit, for saving and for marking' {
    $w = New-Estate 200 180; foreach ($n in 301..1400) { $w.Inventory.Add((New-Item2 (Item-Id $n) 'v1')) }; Set-Config $w 'estate_max_changes_per_run' 0
    $r = Invoke-Night $w (Night 1); Same 'saved, waiting, marked' '1100, 0, 20' "$($r.saved), $($r.waiting), $($r.marked)"
}
Test-Case 'flow-13' 'a half-written item keeps its row, loses no facet the next night and gains no second one' {
    $w = New-Estate 0 0; $id = 'env-1|a1|'; $more = @{ powerPlatformConnectors = @(@{ connectorId = 'shared_x'; operations = @(@{ connectionProvider = 'Maker' }) }) }
    $w.Inventory.Add((New-Item2 $id 'v1' $more 'microsoft.powerautomate/cloudflows')); $w.FailSave[$id] = 'partway'; $r = Invoke-Night $w (Night 1); Same 'failed' 1 $r.failed
    $once = @($w.Table('crdr_assetfingerprints') | ForEach-Object { $_['crdr_name'] } | Sort-Object); Set-Faults $w; $r = Invoke-Night $w (Night 2); Same 'saved' 1 $r.saved
    $twice = @($w.Table('crdr_assetfingerprints') | ForEach-Object { $_['crdr_name'] } | Sort-Object); Same 'facets' ($once -join '; ') ($twice -join '; ')
    foreach ($f in 'connector: shared_x', 'auth_mode: maker') { if ($f -notin $twice) { "no facet '$f' in $($twice -join '; ')" } }
    $w.Inventory[0] = New-Item2 $id 'v1' @{} 'microsoft.powerautomate/cloudflows'; $r = Invoke-Night $w (Night 3); if (@($w.Table('crdr_assetfingerprints') | Where-Object { $_['crdr_name'] -eq 'connector: shared_x' })) { 'a facet that no longer holds was kept' }
}
Test-Case 'flow-14' 'a known model replaced by another raises one event, and not again' {
    $w = New-Estate 0 0; $id = 'env-1|b2|'; $w.Inventory.Add((New-Item2 $id 'v1' @{ model = 'Model-A' } 'microsoft.copilotstudio/agents')); [void](Invoke-Night $w (Night 1)); Same 'events at first' 0 $w.Table('crdr_events').Count
    $w.Inventory[0] = New-Item2 $id 'v1' @{ model = 'model b' } 'microsoft.copilotstudio/agents'; $r = Invoke-Night $w (Night 2); Same 'changed' 1 $r.changed; Same 'events' 1 $w.Table('crdr_events').Count
    [void](Invoke-Night $w (Night 3)); Same 'events the night after' 1 $w.Table('crdr_events').Count
}
Test-Case 'flow-15' 'rows of a type that is never an asset are removed; synthetic ones are not' {
    $w = New-Estate 20; Add-Asset $w 'env-1|c1|' 'microsoft.powerplatform/environmentgroups/rules'; Add-Asset $w 'synthetic/x|env-1|c2|' 'microsoft.powerplatform/environmentgroups/rules' 'synthetic'
    $r = Invoke-Night $w (Night 1); Same 'status, marked' 'complete, 0' "$($r.status), $($r.marked)"; Same 'rows' 21 $w.Table('crdr_assets').Count; Same 'synthetic row' 1 @(Rows-Of $w 'synthetic/x|env-1|c2|').Count
}
Test-Case 'flow-16' 'Dataverse can''t be read: the run fails' {
    $w = New-Estate 20; [void]$w.FailedActions.Add('Stored'); $r = Invoke-Night $w (Night 1); Same 'status' 'failed' $r.status
}
Test-Case 'flow-17' 'nothing nested deeper than Power Automate allows (8)' {
    function Get-Depth($a) { $deep = 0; foreach ($k in $a.Keys) { foreach ($b in @($a[$k]['actions'], $(if ($a[$k]['else']) { $a[$k]['else']['actions'] }))) { if ($b -and $b.Count) { $deep = [Math]::Max($deep, (Get-Depth $b)) } } }; $deep + 1 }
    $g = (Get-Depth $top) - 1; if ($g -gt 8) { "nested $g deep" }
}
Test-Case 'flow-18' 'a fifth of the limit, rounded up, is kept for changed items, and what either kind doesn''t need goes to the other' {
    foreach ($c in @(50, 20, 10, 8, 2), @(50, 1, 10, 9, 1), @(3, 50, 10, 3, 7), @(10, 10, 3, 2, 1)) {
        $w = New-Estate 100 (100 + $c[0]); foreach ($n in 1..$c[1]) { $w.Inventory[$n - 1] = New-Item2 (Item-Id $n) 'v2' }
        Set-Config $w 'estate_max_changes_per_run' $c[2]; $r = Invoke-Night $w (Night 1); $new = $w.Table('crdr_assets').Count - 100
        Same "new, changed saved of $($c[0]), $($c[1]) with a limit of $($c[2])" "$($c[3]), $($c[4])" "$new, $($r.saved - $new)"; Same 'waiting' ($c[0] + $c[1] - $c[2]) $r.waiting
    }
}
Test-Case 'flow-19' 'a part read as empty that the count finds three items in: incomplete, though the total is within the tolerance' {
    $w = New-Estate 48; foreach ($n in 3, 19, 35) { [void]$w.Missed.Add((Item-Id $n)) }
    $r = Invoke-Night $w (Night 1); Same 'status, marked' 'incomplete, 0' "$($r.status), $($r.marked)"; if ($r.reason -notmatch 'parts read as empty: 3\b') { "doesn't name the part: $($r.reason)" }
}
Test-Case 'flow-20' 'the separate count fails in a tenant with three items: incomplete, though 3 is within the tolerance of 0' {
    $w = New-Estate 3; [void]$w.FailedActions.Add('Count_parts'); $r = Invoke-Night $w (Night 1); Same 'status' 'incomplete' $r.status
}
Test-Case 'flow-21' 'names with a | or a quote: known again, saved when they change, and marked only when they really go' {
    $w = New-Estate 40; $w.PageSize = 1; $odd = 'env-1|a1|b2|', "env-1|c3'd|", 'env-1|z\|a|', "env-1|_'|"
    foreach ($id in $odd) { $p = $id.Substring(6).TrimEnd('|'); $w.Inventory.Add((New-Item2 'env-1|x|' 'v1')); $w.Inventory[-1]['name'] = $p; Add-Asset $w $id }
    $r = Invoke-Night $w (Night 1); Same 'status, saved, waiting, marked' 'complete, 4, 0, 0' "$($r.status), $($r.saved), $($r.waiting), $($r.marked)"; Same 'rows' 44 $w.Table('crdr_assets').Count
    $r = Invoke-Night $w (Night 2); Same 'the next night: waiting, marked' '0, 0' "$($r.waiting), $($r.marked)"
    $w.Inventory.RemoveRange(40, 2); $r = Invoke-Night $w (Night 3); Same 'marked' 2 $r.marked; foreach ($id in $odd[0, 1]) { if (-not @(Rows-Of $w $id)[0]['crdr_gonesince']) { "$id isn't marked" } }
    foreach ($id in $odd[2, 3]) { if (@(Rows-Of $w $id)[0]['crdr_gonesince']) { "$id is marked" } }
    $back = $w.Inventory[40]; $w.Inventory.RemoveAt(40); [void](Invoke-Night $w (Night 4)); if (-not @(Rows-Of $w $odd[2])[0]['crdr_gonesince']) { "$($odd[2]) isn't marked" }
    $w.Inventory.Add($back); [void](Invoke-Night $w (Night 5)); Same "$($odd[2]) is back: gone since" '' @(Rows-Of $w $odd[2])[0]['crdr_gonesince']
}
Test-Case 'flow-22' 'one name in 1,100 environments: an item the read misses is found by the look-ups, and one that changes is saved' {
    $w = New-Estate 0 0; $w.PageSize = 1000; foreach ($n in 1..1100) { $id = 'env-{0:0000}|a1|' -f $n; $w.Environments[$id.Split('|')[0]] = $w.Environments['env-1']; $w.Inventory.Add((New-Item2 $id 'v1')); Add-Asset $w $id -copy (Get-Copy (New-Item2 $id 'v1')) }
    foreach ($n in 1, 600, 1050) { [void]$w.Missed.Add(('env-{0:0000}|a1|' -f $n)) }; foreach ($n in 1, 601, 1099) { $w.Inventory[$n] = New-Item2 ('env-{0:0000}|a1|' -f ($n + 1)) 'v2' }
    $r = Invoke-Night $w (Night 1); Same 'status, saved, waiting, marked' 'complete, 3, 0, 0' "$($r.status), $($r.saved), $($r.waiting), $($r.marked)"
}
Test-Case 'flow-23' 'a failed call that answers in plain text: the page isn''t asked for again and again, and the run goes on' {
    $w = New-Estate 40 38; $w.TextErrors = $true; [void]$w.FailedParts.Add('3'); $r = Invoke-Night $w (Night 1); Same 'a page: status' 'incomplete' $r.status; Same 'times asked' 32 @($w.Asked | Where-Object Item1 -eq 'Query_page').Count
    foreach ($c in @('Ask_1', 'incomplete'), @('Read_batch', 'complete')) { $w = New-Estate 40 38; $w.Inventory.Add((New-Item2 (Item-Id 60) 'v1')); $w.TextErrors = $true; [void]$w.FailedActions.Add($c[0]); $r = Invoke-Night $w (Night 1); Same "$($c[0]): status" $c[1] $r.status }
}
Test-Case 'flow-24' 'the run''s name: ''failed'' only in a failed run, as Test-Install.ps1 and Dataverse ignore case' {
    $r = Invoke-Night (New-Estate 20 21) (Night 1); $name = $r.reason.Split(' | ')[0]; Same 'status' 'complete' $r.status; if ($name -match 'failed|incomplete') { "a complete run's name: $name" }
    $w = New-Estate 100 103; [void]$w.FailedActions.Add('Read_batch'); $r = Invoke-Night $w (Night 1); $name = $r.reason.Split(' | ')[0]; Same 'status, not saved' 'complete, 3' "$($r.status), $($r.failed)"; if ($name -match 'failed') { "a complete run with failed saves: $name" }
}
Test-Case 'flow-25' 'a look-up or a batch answered only in part: nothing is marked, and the batch isn''t half saved' {
    foreach ($ask in 'Ask_1', 'Ask_2') { $w = New-Estate 40 38; [void]$w.CutShort.Add($ask); $r = Invoke-Night $w (Night 1); Same "$ask`: status, marked" 'incomplete, 0' "$($r.status), $($r.marked)" }
    $w = New-Estate 40 44; [void]$w.CutShort.Add('Read_batch'); $r = Invoke-Night $w (Night 1); Same 'status, saved, not saved' 'complete, 0, 4' "$($r.status), $($r.saved), $($r.failed)"
    Set-Faults $w; $r = Invoke-Night $w (Night 2); Same 'saved the next night' 4 $r.saved
}
Test-Case 'flow-26' 'one batch can''t be read: the other batches are saved, only its items count as failed, and they are saved the next night' {
    $w = New-Estate 40 100; [void]$w.FailedOnce.Add('Read_batch'); $r = Invoke-Night $w (Night 1); Same 'batches answered' 2 @($w.Asked | Where-Object Item1 -eq 'Read_batch').Count
    Same 'status, saved, not saved' 'failed, 35, 25' "$($r.status), $($r.saved), $($r.failed)"; $r = Invoke-Night $w (Night 2); Same 'the next night' 'complete, 25, 0' "$($r.status), $($r.saved), $($r.failed)"
}

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
