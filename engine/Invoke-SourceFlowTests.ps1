#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the generated Check sources flow (solutions/design/flows/CheckSources.json) in memory on the cases for 'say when a
    source stops' (tests/sources/sources.json, 'checks' and 'readNothing'; ADR 0039, ADR 0044). Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs runs the design against made-up tables, so these cases check the flow itself, not a copy of its
    logic. Each case is the same timeline engine/Invoke-SourceTests.ps1 gives the engine (engine/SourceCaseTimeline.ps1).
    After every check, the flow's crdr_sourcestatus rows must be what the case expects and, field by field, what the
    engine's Invoke-SourceCheck leaves; an event's name and payload must be what the engine's Get-StoppedEvent gives.
    The 'readNothing' cases (cases 'flow-rn-*' here) run the flow's own expression for whether a source's latest run read
    nothing, and compare it with the case and with the engine's Test-ReadNothing.
    Nothing is read from or written to any environment. What it can't show is whether Microsoft's connectors accept the
    design: that takes a run in the development environment.
.PARAMETER FlowPath
    Another copy of the flow, for example one broken on purpose to show that these tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'CheckSources.json'),
    [string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'sources' 'sources.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [string[]]$Only = @()
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # -File passes 'a,b' as one value
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Sources.psm1') -Force
. (Join-Path $PSScriptRoot 'SourceCaseTimeline.ps1')
$json = [ChangeRadar.FlowTests.J]
$definition = $json::Parse((Get-Content -Raw $FlowPath -Encoding utf8))['properties']['definition']
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$t = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Opt($o, [string]$name, $default = $null) { if ($o.PSObject.Properties[$name]) { $o.$name } else { $default } }
function ConvertTo-Obj($o) { $json::Parse(($o | ConvertTo-Json -Depth 20 -Compress)) }
function Format-Iso([datetime]$d) { $d.ToUniversalTime().ToString('yyyy-MM-ddTHH:mm:ssZ', [Globalization.CultureInfo]::InvariantCulture) }
$sets = @{ config = 'crdr_configs'; feed = 'crdr_feeds'; collectionrun = 'crdr_collectionruns'; sourcestatus = 'crdr_sourcestatuses'; event = 'crdr_events' }

function New-World {
    $w = [ChangeRadar.FlowTests.World]::new()
    foreach ($tb in $schema.tables | Where-Object { $sets.ContainsKey($_.name) }) {
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $tb.columns) { $cols["crdr_$($c.name)"] = $(if ($c.PSObject.Properties['maxLength']) { $c.maxLength } else { 0 }) }
        $w.Columns[$sets[$tb.name]] = $cols
    }
    $w
}
function Get-FlowRows($w) {
    @($w.Table('crdr_sourcestatuses') | ForEach-Object {
            [pscustomobject]@{ source = $_['crdr_source']; name = $_['crdr_name']; state = $(if ($_['crdr_stopped'] -eq $true) { 'stopped' } else { 'working' }); firstWatched = $_['crdr_firstwatched']; lastGoodRun = $_['crdr_lastgoodrun']
                latestError = $_['crdr_latesterror']; stoppedOn = $_['crdr_stoppedon']; lastReported = $_['crdr_lastreported']; lastChecked = $_['crdr_lastchecked'] } })
}
$fields = 'name', 'state', 'firstWatched', 'lastGoodRun', 'latestError', 'stoppedOn', 'lastReported', 'lastChecked'

foreach ($c in $t.checks.cases) {
    if ($Only -and $c.id -notin $Only) { continue }
    $day0 = Opt $c 'day0' $t.day0; $limits = Opt $c 'limits'
    $w = New-World
    $p = @{}
    if ($limits) {
        if ($limits.PSObject.Properties['stopped']) { $p.StoppedHours = $limits.stopped; $w.Table('crdr_configs').Add((ConvertTo-Obj @{ crdr_key = 'source_stopped_hours'; crdr_value = "$($limits.stopped)" })) }
        if ($limits.PSObject.Properties['polled']) { $p.PolledHours = $limits.polled; $w.Table('crdr_configs').Add((ConvertTo-Obj @{ crdr_key = 'source_stopped_hours_polled'; crdr_value = "$($limits.polled)" })) }
    }
    $detailRow = ConvertTo-Obj @{ crdr_key = 'detail_environments'; crdr_value = $(if (Opt $c 'detail' $false) { 'https://example.invalid' } else { '' }) }; $w.Table('crdr_configs').Add($detailRow)
    $feeds = [Collections.Generic.List[object]]::new()
    $addFeed = { param($f) $feeds.Add([pscustomobject]@{ key = $f.key; name = $f.name; active = $true }); $w.Table('crdr_feeds').Add((ConvertTo-Obj @{ crdr_key = $f.key; crdr_name = $f.name; crdr_active = $true })) }
    foreach ($f in @(Opt $c 'feeds' @())) { & $addFeed $f }
    $runs = [Collections.Generic.List[object]]::new(); $state = @(); $bad = [Collections.Generic.List[string]]::new(); $checks = 0
    $addRun = { param($collector, $name, $gaps, [datetime]$started)
        $runs.Add([pscustomobject]@{ collector = $collector; name = $name; gaps = $gaps; startedOn = $started })
        $w.Table('crdr_collectionruns').Add((ConvertTo-Obj @{ crdr_collector = $collector; crdr_name = $name; crdr_gaps = $gaps; crdr_startedon = (Format-Iso $started) })) }
    try {
        foreach ($h in Get-SourceTimeline $c $t) {
            switch ($h.kind) {
                'run' { & $addRun $h.collector $h.name $h.gaps $h.startedOn }
                'set' {
                    if ($h.set.PSObject.Properties['feedOn']) { & $addFeed $h.set.feedOn }
                    if ($h.set.PSObject.Properties['feedOff']) {
                        foreach ($f in $feeds) { if ($f.key -eq $h.set.feedOff) { $f.active = $false } }
                        foreach ($r in $w.Table('crdr_feeds')) { if ($r['crdr_key'] -eq $h.set.feedOff) { $r['crdr_active'] = $false } }
                    }
                    if ($h.set.PSObject.Properties['detail']) { $detailRow['crdr_value'] = $(if ($h.set.detail) { 'https://example.invalid' } else { '' }) }
                }
                'check' {
                    $checks++
                    $expected = @(Get-ExpectedSources -DetailEnvironments $detailRow['crdr_value'] -Feeds $feeds.ToArray())
                    foreach ($s in $expected) { if ($s.key -notin $c.under) { & $addRun $s.key "$($s.key): fetched 1, in scope 1, new or changed 0" '' $h.at.AddMinutes(-1) } }
                    $at = Format-CaseTime $h.at $day0
                    # the engine, on the same things
                    $r = Invoke-SourceCheck -Now $h.at -Expected $expected -Runs $runs.ToArray() -Rows $state @p; $state = @($r.rows)
                    # the flow
                    $eventsBefore = $w.Table('crdr_events').Count
                    $run = [ChangeRadar.FlowTests.FlowRunner]::new($definition, $w, (Format-Iso $h.at)); $run.Run()
                    if ($run.RunStatus -ne 'Succeeded' -or $run.Errors.Count) { $bad.Add("${at}: the run $($run.RunStatus). $($run.Errors -join '; ')"); continue }
                    $got = @(Get-FlowRows $w)
                    $new = @($w.Table('crdr_events') | Select-Object -Skip $eventsBefore)
                    if ($new.Count -gt 1) { $bad.Add("${at}: $($new.Count) events") }
                    $raised = $null
                    if ($new.Count) {
                        $payload = $new[0]['crdr_payloadjson'] | ConvertFrom-Json -Depth 10 -DateKind String
                        $raised = [pscustomobject]@{ reason = $payload.reason; sources = @($payload.sources); readNothingCount = $payload.readNothingCount }
                        if (-not $r.event) { $bad.Add("${at}: an event ($($payload.reason)) the engine doesn't raise"); continue }
                        $want = Get-StoppedEvent -Rows $state -Reason $r.event.reason
                        if ($new[0]['crdr_name'] -cne $want.name) { $bad.Add("${at}: event name '$($new[0]['crdr_name'])', the engine gives '$($want.name)'") }
                        $a = $payload | ConvertTo-Json -Depth 6 -Compress; $b = $want.payload | ConvertTo-Json -Depth 6 -Compress
                        if ($a -cne $b) { $bad.Add("${at}: event payload $a, the engine gives $b") }
                    }
                    foreach ($x in @(Compare-SourceCheck $h.expect $got $raised $day0 (Get-StoppedLine -Rows $got -Now $h.at))) { $bad.Add("${at}: $x") }
                    # field by field against the engine's rows
                    if ((@($got | ForEach-Object source | Sort-Object) -join ',') -cne (@($state | ForEach-Object source | Sort-Object) -join ',')) { $bad.Add("${at}: rows for '$(@($got | ForEach-Object source | Sort-Object) -join ',')', the engine has '$(@($state | ForEach-Object source | Sort-Object) -join ',')'"); continue }
                    foreach ($e in $state) {
                        $g = $got | Where-Object source -eq $e.source | Select-Object -First 1
                        foreach ($f in $fields) { if ("$($g.$f)" -cne "$($e.$f)") { $bad.Add("${at}: $($e.source) ${f} '$($g.$f)', the engine gives '$($e.$f)'") } }
                    }
                }
            }
        }
    } catch { $bad.Add("stopped: $($_.Exception.Message)") }
    Add-Row $c.id ($bad.Count -eq 0) $(if ($bad.Count) { ($bad | Select-Object -First 6) -join '; ' } else { "$checks checks" }) $c.name
}
# ADR 0044 (0.6.1): whether a stopped source's latest run read nothing, by the flow's own expression (the 'readNothing' field
# of its Down step) on each 'readNothing' case, beside the engine's Test-ReadNothing. The event carries this answer.
if (-not $Only) {
    if (-not @($t.readNothing.cases).Count) { throw "No 'readNothing' cases." }
    $downSelect = $definition['actions']['Down']['inputs']['select']
    foreach ($c in $t.readNothing.cases) {
        try {
            $run = [ChangeRadar.FlowTests.FlowRunner]::new($json::Parse('{"actions":{}}'), [ChangeRadar.FlowTests.World]::new(), '2026-12-22T06:00:00Z')
            $g = $run.SelectOne([string]$downSelect['readNothing'], (ConvertTo-Obj @{ crdr_latesterror = (Get-CaseLatestError $c); crdr_name = 'x'; crdr_source = 'feed:X' }), [Collections.Generic.Dictionary[string, object]]::new())
            $e = Test-ReadNothing (Get-CaseLatestError $c)
            Add-Row "flow-$($c.id)" ($g -is [bool] -and $g -eq $c.expected -and $g -eq $e) "$g (the engine: $e)" (Opt $c 'note')
        } catch { Add-Row "flow-$($c.id)" $false "stopped: $($_.Exception.Message)" (Opt $c 'note') }
    }
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
