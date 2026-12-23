#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the cases for the date a notice gives in its text (tests/dates/text-dates.json; ADR 0041) against
    engine/ChangeRadar.Text.psm1 (the rule and the line that shows both dates) and engine/ChangeRadar.Radar.psm1 (where a
    notice is placed). Exit code 1 on any failure.
#>
[CmdletBinding()]
param([string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'dates' 'text-dates.json'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Text.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Radar.psm1') -Force
$t = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 10 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Opt($o, [string]$name, $default = $null) { if ($o.PSObject.Properties[$name]) { $o.$name } else { $default } }
function Day([string]$s) { [datetime]::ParseExact($s, 'yyyy-MM-dd', $null) }
foreach ($c in $t.dates) {
    $g = Get-TextDate -Text $c.text -KeyDate $c.keyDate -Today (Day (Opt $c 'today' $t.today)) -Source (Opt $c 'source' 'graph_mc')
    Add-Row $c.id ("$($g.textDate)" -ceq "$($c.textDate)" -and "$($g.sentence)" -ceq "$($c.sentence)") "$($g.textDate) | $($g.sentence)" (Opt $c 'note')
}
foreach ($c in $t.placement) {
    $today = Day (Opt $c 'today' $t.today)
    $p = Get-PlacementDate $c.keyDate $c.actionRequired $c.textDate $today; $b = Get-TimeBucket $p $today
    Add-Row $c.id ("$p" -ceq "$($c.placementDate)" -and $b -ceq $c.bucket) "$p $b" (Opt $c 'note')
}
foreach ($c in $t.lines.cases) { $g = Format-TextDateLine $c.keyDate $c.actionRequired $c.textDate; Add-Row $c.id ($g -ceq $c.expected) $g (Opt $c 'note') }
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
