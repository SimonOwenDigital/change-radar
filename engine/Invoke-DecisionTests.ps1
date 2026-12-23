#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the decision log and review dialog cases (tests/decisions/decisions.json) against
    engine/ChangeRadar.Decisions.psm1. Exit code 1 on any failure.
#>
[CmdletBinding()]
param([string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'decisions' 'decisions.json'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Decisions.psm1') -Force
$d = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
$today = [datetime]::ParseExact($d.today, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Has($o, [string]$name) { $null -ne $o -and $null -ne $o.PSObject.Properties[$name] }
function Opt($o, [string]$name, $default = $null) { if (Has $o $name) { $o.$name } else { $default } }
function Note($c) { Opt $c 'note' '' }
function Json($o) { ConvertTo-Json -InputObject $o -Depth 10 -Compress }

foreach ($c in $d.reasons.cases) { $g = @(Get-DecisionReasons $c.kind | ForEach-Object { Get-DecisionReasonLabel $_ }); Add-Row $c.id ((Json $g) -ceq (Json @($c.expected))) ($g -join ', ') (Note $c) }
foreach ($c in $d.ratingChoices.cases) { $g = @(Get-RatingChoices $c.current); Add-Row $c.id ((Json $g) -ceq (Json @($c.expected))) ($g -join ', ') (Note $c) }
foreach ($c in $d.validate.cases) { $g = Test-ReviewInput $c.review $c.context; Add-Row $c.id ($g -ceq $c.expected) $g (Note $c) }

foreach ($c in $d.plan.cases) {
    $signal = if (Has $c 'signal') { [pscustomobject]@{ id = $c.signal.id; title = $(if (Has $c.signal 'titleRepeat') { $c.signal.titleRepeat.text * $c.signal.titleRepeat.times } else { $c.signal.title }) } } else { $d.plan.signal }
    $exposures = if (Has $c 'exposures') { @($c.exposures) } else { @($d.plan.exposures) }
    $assessment = if (Has $c 'assessment') { $c.assessment } else { $d.plan.assessment }
    $g = Get-ReviewPlan -Signal $signal -Exposures $exposures -Assessment $assessment -Source $c.source -Review $c.review -Assignment (Opt $c 'assignment')
    if (Has $c.expected 'nameLength') {
        $got = "$(@($g.decisions).Count) decision(s), name of $($g.decisions[0].name.Length)"
        Add-Row $c.id (@($g.decisions).Count -eq $c.expected.decisionCount -and $g.decisions[0].name.Length -eq $c.expected.nameLength) $got (Note $c); continue
    }
    # Each expected decision lists what it checks; an assignment's three fields are checked only where the case gives them.
    $shape = { param($x, $like) $o = [ordered]@{}; foreach ($p in $like.PSObject.Properties.Name) { $o[$p] = $x[$p] }; $o }
    $want = @($c.expected.decisions); $have = @($g.decisions)
    $ok = "$($g.error)" -ceq "$(Opt $c.expected 'error' '')" -and $have.Count -eq $want.Count
    if ($ok) { for ($i = 0; $i -lt $want.Count; $i++) { if ((Json (& $shape $have[$i] $want[$i])) -cne (Json $want[$i])) { $ok = $false } } }
    if ($ok -and (Json @($g.updates)) -cne (Json @($c.expected.updates))) { $ok = $false }
    Add-Row $c.id $ok $(if ($ok) { "$($have.Count) decision(s), $(@($g.updates).Count) update(s)" } else { "error '$($g.error)'; decisions $(Json $have); updates $(Json @($g.updates))" }) (Note $c)
}

foreach ($c in $d.assignment.cases) {
    $g = Get-AssignmentView -Decisions @($c.decisions) -Source $c.source -Today $today -Me "$(Opt $c 'me' '')"
    $e = $c.expected
    $ok = $g.assigned -eq $e.assigned -and $g.text -ceq $e.text -and $g.due -ceq $e.due -and $g.overdue -eq $e.overdue -and (-not (Has $e 'assigneeId') -or "$($g.assigneeId)" -ceq "$($e.assigneeId)")
    Add-Row $c.id $ok "$($g.text) | $($g.due)" (Note $c)
}
foreach ($c in $d.waiting.cases) { $g = Format-WaitingLine -Mine $c.mine -Late $c.late; Add-Row $c.id ($g.text -ceq $c.expected.text -and $g.link -ceq $c.expected.link) "$($g.text) [$($g.link)]" '' }
foreach ($c in $d.mismatches.cases) { $g = @(Get-DecisionMismatches -Exposures @($c.exposures) -Decisions @($c.decisions)); Add-Row $c.id ((Json $g) -ceq (Json @($c.expected))) (Json $g) (Note $c) }
foreach ($c in $d.recent.cases) { $g = @(Select-RecentDecisions -Decisions @($d.recent.decisions) -Source $c.source -Kind $c.kind -Days $c.days -Today $today); Add-Row $c.id (($g -join ',') -ceq (@($c.expected) -join ',')) ($g -join ',') (Note $c) }
foreach ($p in $d.labels.kinds.PSObject.Properties) { $g = Get-DecisionKindLabel $p.Name; Add-Row "kind-$($p.Name)" ($g -ceq $p.Value) $g '' }
foreach ($p in $d.labels.reasons.PSObject.Properties) { $g = Get-DecisionReasonLabel $p.Name; Add-Row "reason-$($p.Name)" ($g -ceq $p.Value) $g '' }

# 'Reviewed by' and 'Not yet reviewed' (ADR 0042 item 3): tests/decisions/review.json.
$r = Get-Content -Raw (Join-Path (Split-Path $Path) 'review.json') -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
foreach ($c in $r.cases) {
    $g = Get-ReviewState -Decisions @($c.decisions) -Source $c.source -FixedText:([bool](Opt $c 'fixedText' $false)); $e = $c.expected
    Add-Row $c.id ($g.state -ceq $e.state -and $g.text -ceq $e.text -and $g.short -ceq $e.short -and $g.earlier -ceq "$(Opt $e 'earlier' '')") "$($g.state): $($g.text)$(if ($g.earlier) { " [$($g.earlier)]" })" (Note $c)
}

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
