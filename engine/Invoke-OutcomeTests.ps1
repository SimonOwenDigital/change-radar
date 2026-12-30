#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the outcome view cases (tests/outcomes/outcomes.json) against engine/ChangeRadar.Outcomes.psm1 and the seed files
    seed/outcome-rules.csv and seed/capability-map.csv (ADR 0031, release plan 0.5.0). Exit code 1 on any failure.
#>
[CmdletBinding()]
param(
    [string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'outcomes' 'outcomes.json'),
    [string]$RulesPath = (Join-Path $PSScriptRoot '..' 'seed' 'outcome-rules.csv'),
    [string]$MapPath = (Join-Path $PSScriptRoot '..' 'seed' 'capability-map.csv'),
    [string]$ThemesPath = (Join-Path $PSScriptRoot '..' 'seed' 'themes.csv'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Outcomes.psm1') -Force
$t = Get-Content -Raw $CasesPath | ConvertFrom-Json -Depth 20
$today = [datetime]::ParseExact($t.today, 'yyyy-MM-dd', $null)
$rules = Read-OutcomeRules $RulesPath
$map = Read-CapabilityMap $MapPath
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Note($c) { if ($c.PSObject.Properties['note']) { $c.note } }
function Same($a, $b) { (@($a) -join '|') -ceq (@($b) -join '|') }

foreach ($c in $t.membership) { $g = @(Get-SignalOutcome $c.signal $rules $map); Add-Row $c.id (Same $g $c.expected) ($g -join ',') (Note $c) }
foreach ($c in $t.placement) { $g = Get-OverviewSector $c.signal $rules $map; Add-Row $c.id ("$g" -ceq "$($c.expected)") $g (Note $c) }
foreach ($c in $t.force) { $g = Get-SignalForce $c.signal; Add-Row $c.id ($g -ceq $c.expected) $g (Note $c) }
foreach ($c in $t.capabilities) { $g = @(Get-CapabilityNeed $c.signal $map); Add-Row $c.id (Same $g $c.expected) ($g -join ',') (Note $c) }
foreach ($c in $t.capabilityKinds) { $g = ($map | Where-Object capability -ceq $c.capability | Select-Object -First 1).kind; Add-Row $c.id ("$g" -ceq $c.expected) $g '' }
foreach ($c in $t.riskArea) { $g = Get-RiskArea $c.signal; Add-Row $c.id ($g -ceq $c.expected) $g (Note $c) }
foreach ($c in $t.audienceGroup) { $g = Get-AudienceGroup $c.signal; Add-Row $c.id ($g -ceq $c.expected) $g (Note $c) }
foreach ($c in $t.windows) { $g = Test-InOutcomeWindow $c.signal $c.range $today; Add-Row $c.id ($g -eq $c.expected) $g (Note $c) }
foreach ($c in $t.workingDays) { $g = Get-WorkingDays ([datetime]::ParseExact($c.from, 'yyyy-MM-dd', $null)) $today; Add-Row $c.id ($g -eq $c.expected) $g (Note $c) }
foreach ($c in $t.triage) {
    $g = Get-TriageStatus @($c.exposures) $c.targets $today
    foreach ($k in 'toReview', 'oldestWaiting', 'breach', 'criticalWaiting', 'criticalBreach', 'criticalToReview') { Add-Row "$($c.id).$k" ("$($g.$k)" -ceq "$($c.expected.$k)") $g.$k (Note $c) }
}
if (-not @($t.criticalTile).Count) { throw 'no criticalTile cases in outcomes.json' }
foreach ($c in $t.criticalTile) {
    $g = Get-CriticalTile $c.triage ([int]$c.target)
    foreach ($k in 'value', 'sub', 'warn') { Add-Row "$($c.id).$k" ("$($g.$k)" -ceq "$($c.expected.$k)") $g.$k (Note $c) }
}
foreach ($c in $t.keepRunning) {
    $g = Get-KeepRunningItems @($c.signals) $today
    foreach ($k in 'actionDue', 'incidents') { $v = @($g.$k | ForEach-Object id); Add-Row "$($c.id).$k" (Same $v $c.expected.$k) ($v -join ',') (Note $c) }
}
foreach ($c in $t.personas) {
    $g = Get-PersonaDefaults $c.persona
    foreach ($k in 'lead', 'part', 'lands', 'time', 'rail', 'costFirst') { Add-Row "$($c.id).$k" (Same $g.$k $c.expected.$k) (@($g.$k) -join ',') (Note $c) }
}
$cr = $t.configRows
foreach ($c in $cr.toRow) {
    $g = ConvertTo-OutcomeConfigRow $c.row $c.file
    foreach ($k in 'key', 'value', 'description') { Add-Row "$($c.id).$k" ($g.$k -ceq $c.expected.$k) $g.$k '' }
}
foreach ($c in $cr.fromRows) {
    $g = ConvertFrom-OutcomeConfig @($c.rows)
    Add-Row "$($c.id).rules" (Same @($g.rules | ForEach-Object id) $c.expected.rules) (@($g.rules | ForEach-Object id) -join ',') (Note $c)
    Add-Row "$($c.id).map" (Same @($g.map | ForEach-Object id) $c.expected.map) (@($g.map | ForEach-Object id) -join ',') (Note $c)
    Add-Row "$($c.id).problems" (Same @($g.problems | ForEach-Object key) $c.expected.problems) (@($g.problems | ForEach-Object key) -join ',') (Note $c)
}
$back = ConvertFrom-OutcomeConfig @(@($rules | ForEach-Object { ConvertTo-OutcomeConfigRow $_ 'outcome-rules' }) + @($map | ForEach-Object { ConvertTo-OutcomeConfigRow $_ 'capability-map' }))
$fields = { param($set, $names) @($set | ForEach-Object { $r = $_; ($names | ForEach-Object { "$($r.$_)" }) -join '¦' }) -join "`n" }
$rf = 'id', 'outcome', 'use', 'theme', 'nature', 'impacttype', 'audience', 'flag'; $mf = 'id', 'capability', 'kind', 'theme', 'nature', 'audience', 'module'
$ok = ((& $fields $back.rules $rf) -ceq (& $fields ($rules | Sort-Object id) $rf)) -and ((& $fields $back.map $mf) -ceq (& $fields ($map | Sort-Object id) $mf)) -and -not @($back.problems).Count
Add-Row $cr.roundTrip.id $ok "$(@($back.rules).Count) rules, $(@($back.map).Count) map rows, $(@($back.problems).Count) problems" $cr.roundTrip.note
foreach ($c in $t.triageTargets) {
    $cfg = @{}; foreach ($p in $c.config.PSObject.Properties) { $cfg[$p.Name] = $p.Value }
    $g = Get-TriageTargets $cfg
    Add-Row $c.id ($g.days -eq $c.expected.days -and $g.critical -eq $c.expected.critical) "$($g.days)/$($g.critical)" (Note $c)
}
foreach ($c in $t.agenda.bins) {
    $g = Get-AgendaBins $c.range $today
    $got = "$($g.granularity)/$(@($g.bins).Count)/$(@($g.bins)[0].ToString('yyyy-MM-dd'))/$(@($g.bins)[-1].ToString('yyyy-MM-dd'))"
    Add-Row $c.id ($got -ceq "$($c.expected.granularity)/$($c.expected.count)/$($c.expected.first)/$($c.expected.last)") $got (Note $c)
}
foreach ($c in $t.agenda.itemBin) {
    $g = (Get-AgendaItemBin ([datetime]::ParseExact($c.keyDate, 'yyyy-MM-dd', $null)) $c.range $today).ToString('yyyy-MM-dd')
    Add-Row $c.id ($g -ceq $c.expected) $g (Note $c)
}
$themes = @(Import-Csv $ThemesPath | ForEach-Object theme)
$schema = Get-Content -Raw $SchemaPath | ConvertFrom-Json -Depth 50
$problems = Test-OutcomeSeed $rules $map $themes $schema
foreach ($c in $t.seed) { $p = @($problems | Where-Object check -eq $c.check | ForEach-Object problem); Add-Row $c.id ($p.Count -eq 0) ($p -join '; ') $c.check }

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
