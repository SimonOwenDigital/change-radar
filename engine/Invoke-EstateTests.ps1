#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the estate cases (tests/estate/estate.json) against engine/ChangeRadar.Estate.psm1 (ADR 0040). Exit code 1 on
    any failure. The 'nights' cases run several nights in a row on one stored list, all in memory.
#>
[CmdletBinding()]
param([string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'estate' 'estate.json'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Estate.psm1') -Force
$d = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = $got; Note = $note }) }
function Has($o, [string]$name) { $null -ne $o.PSObject.Properties[$name] }
function Opt($o, [string]$name, $default = $null) { if (Has $o $name) { $o.$name } else { $default } }
# A suite that tests nothing must not pass: every section needs cases, and a misspelt key is an error, not ignored.
function Assert-Keys($o, [string]$where, [string[]]$known) { foreach ($k in $o.PSObject.Properties.Name) { if ($k -cnotin $known) { throw "Unknown key '$k' in $where." } } }
$sections = [ordered]@{
    parts = 'name', 'expected'; owned = 'asset', 'expected'; read = 'groups', 'notRead', 'stored', 'complete'; selection = 'new', 'changed', 'limit', 'expected'; rotation = 'count', 'take', 'day', 'expected'
    goneLimit = 'missing', 'stored', 'percent', 'trips'; failedSaves = 'failed', 'tried', 'expected'; exposureStatus = 'current', 'matches', 'system', 'expected'
    runCounts = 'name', 'expected'; waitingGrowing = 'waiting', 'expected'
}
Assert-Keys $d 'the file' (@('description', 'copy', 'nights') + $sections.Keys)
foreach ($s in $sections.Keys) { if (-not @($d.$s).Count) { throw "No cases in '$s'." }; foreach ($c in $d.$s) { Assert-Keys $c "$s $($c.id)" (@('id', 'note') + $sections[$s]) } }
if (-not @($d.copy.cases).Count -or -not @($d.nights.cases).Count) { throw "No cases in 'copy' or 'nights'." }
Assert-Keys $d.copy 'copy' 'about', 'base', 'cases'; Assert-Keys $d.nights 'nights' 'about', 'cases'
foreach ($c in $d.copy.cases) { Assert-Keys $c $c.id 'id', 'note', 'path', 'value', 'rules', 'model', 'same' }
foreach ($c in $d.nights.cases) {
    Assert-Keys $c $c.id 'id', 'note', 'name', 'stored', 'extra', 'fresh', 'upgrade', 'nights', 'check', 'rows', 'gone', 'goneOn'
    if (-not @($c.nights).Count) { throw "$($c.id) has no nights." }
    foreach ($n in $c.nights) { Assert-Keys $n $c.id 'tenant', 'missed', 'repeats', 'partsNotRead', 'foundFirst', 'foundSecond', 'fails', 'failCount', 'limit', 'percent', 'expect' }
    if ((Has $c 'check') -and -not @($c.check).Count) { throw "$($c.id) has an empty check." }
    foreach ($k in @(Opt $c 'check' @())) {
        Assert-Keys $k "$($c.id) check" 'item', 'id', 'copy', 'goneSince', 'lastSeen'
        if (-not ((Has $k 'copy') -or (Has $k 'goneSince') -or (Has $k 'lastSeen'))) { throw "A check in $($c.id) compares nothing." }
    }
    foreach ($k in @(Opt $c 'extra' @())) { Assert-Keys $k "$($c.id) extra" 'id', 'type', 'source', 'copy', 'lastSeen' }
    foreach ($k in @($c.stored)) { if ($k) { Assert-Keys $k "$($c.id) stored" 'range', 'copy', 'goneSince', 'lastSeen' } }
    if (-not ((Has $c 'check') -or (Has $c 'rows') -or (Has $c 'gone') -or @($c.nights | Where-Object { @($_.expect.PSObject.Properties).Count }).Count)) { throw "$($c.id) checks nothing." }
}

foreach ($c in $d.parts) { $g = Get-EstatePart $c.name; Add-Row $c.id ($g -ceq $c.expected) $g (Opt $c 'note') }
foreach ($c in $d.owned) { $g = Test-InventoryAsset $c.asset; Add-Row $c.id ($g -eq $c.expected) "$g" (Opt $c 'note') }
# What a run's name says (the install test and the Radar page read it), and whether the number waiting keeps growing.
foreach ($c in $d.runCounts) {
    $g = Get-EstateRunCounts $c.name; $fields = 'outcome', 'read', 'saved', 'notSaved', 'waiting', 'back', 'gone', 'goneWaiting'
    Assert-Keys $c.expected "$($c.id) expected" $fields
    $show = { param($o) ($fields | ForEach-Object { "$_=$(if ($null -eq $o.$_) { 'null' } else { $o.$_ })" }) -join ' ' }
    Add-Row $c.id ((& $show $g) -ceq (& $show $c.expected)) (& $show $g) (Opt $c 'note')
}
foreach ($c in $d.waitingGrowing) { $g = Test-EstateWaitingGrowing @($c.waiting); Add-Row $c.id ($g -eq $c.expected) "$g" (Opt $c 'note') }

$baseJson = $d.copy.base | ConvertTo-Json -Depth 20
$baseCopy = Get-CollectedCopy -Item $d.copy.base -RulesVersion 'r1' -ModelId ''
foreach ($c in $d.copy.cases) {
    $item = $baseJson | ConvertFrom-Json -Depth 20 -DateKind String
    if (Has $c 'path') {
        $steps = $c.path -split '\.'; $at = $item
        foreach ($s in @($steps | Select-Object -SkipLast 1)) { $at = $at.$s }
        $at | Add-Member -NotePropertyName $steps[-1] -NotePropertyValue $c.value -Force
    }
    $copy = Get-CollectedCopy -Item $item -RulesVersion (Opt $c 'rules' 'r1') -ModelId (Opt $c 'model' '')
    # Every copy starts with the item's own id, so two items can never share one (ADR 0040, "Comparing").
    $g = $copy -ceq $baseCopy
    Add-Row $c.id (($g -eq $c.same) -and $copy.StartsWith('env-1|a1b2|')) "same: $g" (Opt $c 'note')
}
foreach ($c in $d.read) {
    $counted = if ($null -eq $c.groups) { $null } else { @{} }; $read = @{}
    if ($null -ne $c.groups) { foreach ($p in $c.groups.PSObject.Properties) { $counted[$p.Name] = $p.Value[0]; $read[$p.Name] = $p.Value[1] } }
    $g = Get-ReadProblem -Counted $counted -Read $read -PartsNotRead @(Opt $c 'notRead' @()) -Stored $c.stored
    Add-Row $c.id (($g -eq '') -eq $c.complete) $(if ($g) { $g } else { 'complete' }) (Opt $c 'note')
}
foreach ($c in $d.selection) { $g = Get-SaveSplit -New $c.new -Changed $c.changed -Limit $c.limit; Add-Row $c.id (($g.new -eq $c.expected[0]) -and ($g.changed -eq $c.expected[1])) "$($g.new), $($g.changed)" (Opt $c 'note') }
foreach ($c in $d.rotation) {
    $list = @(if ($c.count) { 0..($c.count - 1) })
    $g = (@(Select-Rotated -List $list -Take $c.take -Day $c.day) -join ','); Add-Row $c.id ($g -eq (@($c.expected) -join ',')) $g (Opt $c 'note')
}
foreach ($c in $d.goneLimit) { $g = Test-GoneLimit -Missing $c.missing -Stored $c.stored -Percent $c.percent; Add-Row $c.id ($g -eq $c.trips) "trips: $g" (Opt $c 'note') }
foreach ($c in $d.failedSaves) { $g = Test-TooManyFailedSaves -Failed $c.failed -Tried $c.tried; Add-Row $c.id ($g -eq $c.expected) "$g" (Opt $c 'note') }
foreach ($c in $d.exposureStatus) {
    $g = Get-ExposureStatus -Current $c.current -Matches $c.matches -MicrosoftSystem ([bool](Opt $c 'system' $false))
    Add-Row $c.id ("$g" -ceq "$($c.expected)") "$g" (Opt $c 'note')
}

# ---------- whole nights ----------
$d0 = '2026-12-31T04:00:00Z'
function Night([int]$n) { ([datetime]'2026-12-31').AddDays($n).ToString('yyyy-MM-dd') + 'T04:00:00Z' }
function Item-Id([int]$n) { 'env-1|{0:x}{1:00000}|' -f ($n % 16), $n }
function Name-Date($v) { if ($v -is [string] -and $v -match '^D0$') { $d0 } elseif ($v -is [string] -and $v -match '^N(\d+)$') { Night ([int]$Matches[1]) } else { $v } }
function Ids($night, [string]$name) { if (Has $night $name) { foreach ($r in $night.$name) { if ($null -ne $r) { foreach ($n in $r[0]..$r[1]) { Item-Id $n } } } } }
foreach ($c in $d.nights.cases) {
    $assets = [Collections.Generic.List[object]]::new()
    foreach ($s in $c.stored) { foreach ($n in $s.range[0]..$s.range[1]) {
            $assets.Add([pscustomobject]@{ id = (Item-Id $n); type = 'microsoft.powerapps/canvasapps'; source = 'live'; copy = (Opt $s 'copy' $(if (Has $s 'copy') { $null } else { 'v1' })); lastSeen = (Name-Date (Opt $s 'lastSeen')); goneSince = (Opt $s 'goneSince') }) } }
    foreach ($x in @(Opt $c 'extra' @())) { $assets.Add([pscustomobject]@{ id = $x.id; type = $x.type; source = $x.source; copy = (Opt $x 'copy'); lastSeen = (Opt $x 'lastSeen'); goneSince = $null }) }
    $state = [pscustomobject]@{ assets = $assets.ToArray()
        lastCompleteRun = $(if ((Opt $c 'fresh' $false) -or (Opt $c 'upgrade' $false)) { $null } else { $d0 })
        upgradeBaseline = $(if (Opt $c 'upgrade' $false) { $d0 } else { $null }) }
    $bad = [Collections.Generic.List[string]]::new(); $i = 0
    foreach ($night in $c.nights) {
        $i++
        $there = [ordered]@{}; foreach ($r in $night.tenant) { foreach ($n in $r[0]..$r[1]) { $there[(Item-Id $n)] = $r[2] } }
        $notRead = @(Opt $night 'partsNotRead' @()); $missed = @(Ids $night 'missed')
        $counted = @{}; foreach ($id in $there.Keys) { $counted[$id.Split('|')[1].Substring(0, 1)]++ }
        $items = @($there.Keys | Where-Object { $_ -notin $missed -and $_.Split('|')[1].Substring(0, 1) -notin $notRead } | ForEach-Object { [pscustomobject]@{ id = $_; copy = $there[$_] } })
        $items += @(Ids $night 'repeats' | ForEach-Object { [pscustomobject]@{ id = $_; copy = $there[$_] } })
        $first = @($there.Keys); if (Has $night 'foundFirst') { $first = $night.foundFirst }
        $second = @($there.Keys); if (Has $night 'foundSecond') { $second = $night.foundSecond }
        $fails = @{}; if (Has $night 'fails') { foreach ($p in $night.fails.PSObject.Properties) { $fails[(Item-Id ([int]$p.Name))] = $p.Value } }
        $a = @{ State = $state; Start = (Night $i); Items = $items; Counted = $counted; PartsNotRead = $notRead; FoundFirst = $first; FoundSecond = $second; Fails = $fails; FailFirst = [int](Opt $night 'failCount' 0) }
        if (Has $night 'limit') { $a.Limit = $night.limit }; if (Has $night 'percent') { $a.GonePercent = $night.percent }
        $run = Invoke-EstateNight @a
        $state = $run.state
        foreach ($p in $night.expect.PSObject.Properties) { if ("$($run.result.($p.Name))" -cne "$($p.Value)") { $bad.Add("night $i $($p.Name): expected $($p.Value), got $($run.result.($p.Name)) $($run.result.reason)") } }
    }
    foreach ($k in @(Opt $c 'check' @())) {
        $id = if (Has $k 'id') { $k.id } else { Item-Id $k.item }
        $found = @($state.assets | Where-Object id -eq $id)
        if ($found.Count -ne 1) { $bad.Add("$id`: $($found.Count) rows"); continue }
        foreach ($f in 'copy', 'goneSince', 'lastSeen') { if ((Has $k $f) -and "$($found[0].$f)" -cne "$(Name-Date $k.$f)") { $bad.Add("$id $f`: expected '$(Name-Date $k.$f)', got '$($found[0].$f)'") } }
    }
    if ((Has $c 'rows') -and $state.assets.Count -ne $c.rows) { $bad.Add("rows: expected $($c.rows), got $($state.assets.Count)") }
    if (Has $c 'gone') { $g = @($state.assets | Where-Object { $_.goneSince }).Count; if ($g -ne $c.gone) { $bad.Add("gone: expected $($c.gone), got $g") } }
    if (Has $c 'goneOn') {
        $by = @{}; foreach ($a in $state.assets) { if ($a.goneSince) { $by["$($a.goneSince)|$($a.lastSeen)"]++ } }
        foreach ($p in $c.goneOn.PSObject.Properties) { $k = @($p.Name.Split('|') | ForEach-Object { Name-Date $_ }) -join '|'; if ([int]$by[$k] -ne $p.Value) { $bad.Add("gone on $($p.Name): expected $($p.Value), got $([int]$by[$k])") } }
    }
    Add-Row $c.id ($bad.Count -eq 0) $(if ($bad.Count) { $bad -join '; ' } else { "$i night(s)" }) $c.name
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
