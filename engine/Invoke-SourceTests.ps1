#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the cases for 'say when a source stops' (tests/sources/sources.json; ADR 0039) against
    engine/ChangeRadar.Sources.psm1. Exit code 1 on any failure.
.DESCRIPTION
    The same cases are run through the generated Check sources flow by engine/Invoke-SourceFlowTests.ps1.
#>
[CmdletBinding()]
param([string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'sources' 'sources.json'), [string[]]$Only = @())
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # -File passes 'a,b' as one value
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Sources.psm1') -Force
. (Join-Path $PSScriptRoot 'SourceCaseTimeline.ps1')
$t = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Opt($o, [string]$name, $default = $null) { if ($o.PSObject.Properties[$name]) { $o.$name } else { $default } }

foreach ($c in $t.verdicts.cases) { $g = Get-RunVerdict $c.name $c.gaps; $good = Test-GoodRun $c.name $c.gaps; Add-Row $c.id ($g -ceq $c.expected -and $good -eq ($c.expected -in 'good', 'redirected')) "$g, good: $good" (Opt $c 'note') }
foreach ($c in $t.expected.cases) {
    $g = @(Get-ExpectedSources -DetailEnvironments $c.detail -Feeds @($c.feeds)); $keys = @($g | ForEach-Object key) -join ', '
    $ok = $keys -ceq (@($c.expected) -join ', ')
    if ($ok -and $c.PSObject.Properties['polled']) { $ok = (@($g | Where-Object polled | ForEach-Object key) -join ', ') -ceq (@($c.polled) -join ', ') }
    Add-Row $c.id $ok $keys (Opt $c 'note')
}
foreach ($c in $t.checks.cases) {
    if ($Only -and $c.id -notin $Only) { continue }
    $day0 = Opt $c 'day0' $t.day0; $limits = Opt $c 'limits'
    $feeds = [Collections.Generic.List[object]]::new(); foreach ($f in @(Opt $c 'feeds' @())) { $feeds.Add([pscustomobject]@{ key = $f.key; name = $f.name; active = $true }) }
    $detail = if (Opt $c 'detail' $false) { 'https://example.invalid' } else { '' }
    $runs = [Collections.Generic.List[object]]::new(); $state = @(); $bad = [Collections.Generic.List[string]]::new(); $checks = 0
    try {
        foreach ($h in Get-SourceTimeline $c $t) {
            switch ($h.kind) {
                'run' { $runs.Add([pscustomobject]@{ collector = $h.collector; name = $h.name; gaps = $h.gaps; startedOn = $h.startedOn }) }
                'set' {
                    if ($h.set.PSObject.Properties['feedOn']) { $feeds.Add([pscustomobject]@{ key = $h.set.feedOn.key; name = $h.set.feedOn.name; active = $true }) }
                    if ($h.set.PSObject.Properties['feedOff']) { foreach ($f in $feeds) { if ($f.key -eq $h.set.feedOff) { $f.active = $false } } }
                    if ($h.set.PSObject.Properties['detail']) { $detail = if ($h.set.detail) { 'https://example.invalid' } else { '' } }
                }
                'check' {
                    $checks++
                    $expected = @(Get-ExpectedSources -DetailEnvironments $detail -Feeds $feeds.ToArray())
                    foreach ($s in $expected) { if ($s.key -notin $c.under) { $runs.Add([pscustomobject]@{ collector = $s.key; name = "$($s.key): fetched 1, in scope 1, new or changed 0"; gaps = ''; startedOn = $h.at.AddMinutes(-1) }) } }
                    $p = @{ Now = $h.at; Expected = $expected; Runs = $runs.ToArray(); Rows = $state }
                    if ($limits) { if ($limits.PSObject.Properties['stopped']) { $p.StoppedHours = $limits.stopped }; if ($limits.PSObject.Properties['polled']) { $p.PolledHours = $limits.polled } }
                    $r = Invoke-SourceCheck @p; $state = @($r.rows)
                    # The event as it is written (Get-StoppedEvent): at most 20 sources listed, and the count of all that read nothing.
                    $ev = if ($r.event) { $pl = (Get-StoppedEvent -Rows $state -Reason $r.event.reason).payload; [pscustomobject]@{ reason = $pl.reason; sources = @($pl.sources); readNothingCount = $pl.readNothingCount } } else { $null }
                    foreach ($x in @(Compare-SourceCheck $h.expect $state $ev $day0 (Get-StoppedLine -Rows $state -Now $h.at))) { $bad.Add("$(Format-CaseTime $h.at $day0): $x") }
                }
            }
        }
    } catch { $bad.Add("stopped: $($_.Exception.Message)") }
    Add-Row $c.id ($bad.Count -eq 0) $(if ($bad.Count) { $bad -join '; ' } else { "$checks checks" }) $c.name
}
foreach ($c in $t.lines.cases) {
    try {
        $g = Get-StoppedLine -Rows @($c.rows) -Now ([datetimeoffset]::Parse($c.now, [Globalization.CultureInfo]::InvariantCulture).UtcDateTime); $e = $c.expected
        $ok = $g.kind -ceq $e.kind -and $g.lead -ceq $e.lead -and $g.text -ceq $e.text
        # The table as the page shows it: the third cell is 'shown' (the latest error, led by 'Read nothing: ' for a run that read nothing).
        $table = @($g.sources | ForEach-Object { "$($_.name)|$(Format-SourceDay $_.lastGoodRun -Time)|$($_.shown)" }) -join ' ; '
        if ($e.PSObject.Properties['table']) { $ok = $ok -and $table -ceq (@($e.table | ForEach-Object { $_ -join '|' }) -join ' ; ') }
        if ($e.PSObject.Properties['column']) { $ok = $ok -and $g.column -ceq $e.column }
        Add-Row $c.id $ok "$($g.kind): $($g.lead) $($g.text) [$($g.column): $table]" (Opt $c 'note')
    } catch { Add-Row $c.id $false "stopped: $($_.Exception.Message)" (Opt $c 'note') }
}
if (-not @($t.readNothing.cases).Count) { throw "No 'readNothing' cases." }
foreach ($c in $t.readNothing.cases) {
    try { $g = Test-ReadNothing (Get-CaseLatestError $c); Add-Row $c.id ($g -is [bool] -and $g -eq $c.expected) "$g" (Opt $c 'note') }
    catch { Add-Row $c.id $false "stopped: $($_.Exception.Message)" (Opt $c 'note') }
}
foreach ($c in $t.events.cases) {
    $g = Get-StoppedEvent -Rows @($c.rows) -Reason $c.reason
    $got = "$($g.name) $($g.payload | ConvertTo-Json -Depth 6 -Compress)"; $want = "$($c.expected.name) $($c.expected.payload | ConvertTo-Json -Depth 6 -Compress)"
    Add-Row $c.id ($got -ceq $want) $got (Opt $c 'note')
}
foreach ($c in $t.inText) { $g = Get-SourceInText $c.source $c.name; $n = (@(Get-SourceCatalogue) | Where-Object key -eq $c.source | Select-Object -First 1)?.name; Add-Row "intext-$($c.id)" ($g -ceq $c.expected -and (-not $n -or $n -ceq $c.name)) "$g ($n)" (Opt $c 'note') }
foreach ($c in $t.names.cases) { $g = Join-SourceNames @($c.names); Add-Row $c.id ($g -ceq $c.expected) $g '' }
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
