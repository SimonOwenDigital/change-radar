#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the radar home cases (tests/radar/radar.json) against engine/ChangeRadar.Radar.psm1. Exit code 1 on any failure.
#>
[CmdletBinding()]
param([string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'radar' 'radar.json'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Radar.psm1') -Force
$t = Get-Content -Raw $CasesPath | ConvertFrom-Json -Depth 20
$today = [datetime]::ParseExact($t.today, 'yyyy-MM-dd', $null)
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Note($c) { if ($c.PSObject.Properties['note']) { $c.note } }
foreach ($c in $t.buckets) { $g = Get-TimeBucket $c.keyDate $today; Add-Row $c.id ($g -eq $c.expected) $g (Note $c) }
foreach ($c in $t.impact) { $g = Get-ItemImpact $c.signal $c.live; Add-Row $c.id ($g.impact -eq $c.expected.impact -and $g.basis -eq $c.expected.basis) "$($g.impact)/$($g.basis)" (Note $c) }
foreach ($c in $t.timeline) { $g = Get-TimelineRow $c.signal $today; Add-Row $c.id ($g -eq $c.expected) $g (Note $c) }
$s = Get-RadarSummary @($t.summary.signals) $today; $e = $t.summary.expected
foreach ($f in 'regulatory', 'incidentsActive','actionRequired', 'highImpact', 'retiring', 'futureRoadmap', 'headline') { Add-Row "summary-$f" ("$($s.$f)" -ceq "$($e.$f)") $s.$f '' }
Add-Row 'summary-next' ($s.nextDeadline.id -eq $e.nextDeadline.id -and $s.nextDeadline.keyDate -eq $e.nextDeadline.keyDate) "$($s.nextDeadline.id) $($s.nextDeadline.keyDate)" ''
foreach ($c in $t.patternWindow) { $g = Test-InPatternWindow $c.keyDate $today -ShowOlder:([bool]$c.showOlder); Add-Row $c.id ($g -eq $c.expected) $g (Note $c) }
foreach ($c in $t.regulatory.cases) { $g = @(Get-RegulatoryItems @($t.regulatory.signals) $today -ShowOlder:([bool]$c.showOlder) -Jurisdiction $c.jurisdiction -TimeFrame "$($c.PSObject.Properties['timeFrame'] ? $c.timeFrame : '')" -Sector "$($c.PSObject.Properties['sector'] ? $c.sector : '')") -join ','; Add-Row $c.id ($g -ceq (@($c.expected) -join ',')) $g (Note $c) }
foreach ($c in @($t.PSObject.Properties['sectorLabels'] ? $t.sectorLabels : @())) { $g = Format-SectorLabel $c.code; Add-Row $c.id ($g -ceq $c.expected) $g '' }
foreach ($c in @($t.PSObject.Properties['sameDocument'] ? $t.sameDocument.cases : @())) {
    $g = Get-SameDocument @($c.signals)
    $got = (@($g.Keys | Sort-Object) | ForEach-Object { "$_=$(@($g[$_]) -join '+')" }) -join ';'
    $want = (@($c.expected.PSObject.Properties | ForEach-Object Name | Sort-Object) | ForEach-Object { "$_=$(@($c.expected.$_) -join '+')" }) -join ';'
    Add-Row $c.id ($got -ceq $want) $got (Note $c)
}
foreach ($c in @($t.PSObject.Properties['placement'] ? $t.placement.cases : @())) {
    # ADR 0041: where one notice is placed, whether it counts as retiring, and the next deadline, which stays on the key date.
    $p = Get-SignalPlacementDate $c.signal $today; $s1 = Get-RadarSummary @($c.signal) $today
    $got = "$p $(Get-TimeBucket $p $today) retiring $($s1.retiring) next $($s1.nextDeadline ? $s1.nextDeadline.keyDate : '')"
    Add-Row $c.id ($got -ceq "$($c.expected.placementDate) $($c.expected.bucket) retiring $($c.expected.retiring) next $($c.expected.nextDeadline)") $got (Note $c)
}
# The estate at scale, as people see it (ADR 0040). These sections must have cases: a suite that tests nothing must not pass.
if (-not @($t.estateLoading.cases).Count -or -not @($t.assetPresence.cases).Count) { throw "No cases in 'estateLoading' or 'assetPresence'." }
foreach ($c in $t.estateLoading.cases) {
    $g = Get-EstateLoading @($c.runs)
    $got = if ($null -eq $g) { 'null' } else { "$($g.waiting)|$($g.read)|$($g.text)" }
    $want = if ($null -eq $c.expected) { 'null' } else { "$($c.expected.waiting)|$($c.expected.read)|$($c.expected.text)" }
    Add-Row $c.id ($got -ceq $want) $got (Note $c)
}
foreach ($c in $t.assetPresence.cases) { $g = Format-AssetPresence $c.asset; Add-Row $c.id ($g.text -ceq $c.expected.text -and $g.counted -eq $c.expected.counted) "$($g.text) / counted $($g.counted)" (Note $c) }
foreach ($c in $t.headlines) { $g = Format-RadarHeadline $c.counts.actionRequired $c.counts.highImpact $c.next; Add-Row $c.id ($g -ceq $c.expected) $g '' }
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
