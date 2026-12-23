#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the generated assess flow (solutions/design/flows/AssessSignals.json) against the engine's cases for 'who acts'
    (tests/assessment/who-acts.json; ADR 0042 item 2) and 'nothing is affected any more'
    (tests/assessment/nothing-affected.json; ADR 0043), and the rating card of the Teams and email handlers
    (NotifyTeams.json, NotifyEmail.json) against the same 'who acts' labels and the 'Reviewed by' cases
    (tests/decisions/review.json; ADR 0042 item 3). Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs evaluates the flow's own expressions, with made-up results for the actions they read, so these
    cases check the flow itself, not a copy of its logic. Nothing is read from or written to any environment. What it
    can't show is whether Microsoft's connectors accept the design, or what the prompt returns: that takes a run in the
    development environment.
.PARAMETER FlowsDir
    Another folder holding AssessSignals.json, NotifyTeams.json and NotifyEmail.json, for example copies broken on purpose
    to show that these tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowsDir = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows'),
    [string]$CasesDir = (Join-Path $PSScriptRoot '..' 'tests' 'assessment'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Assessment.psm1') -Force
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
$json = [ChangeRadar.FlowTests.J]
$flowText = Get-Content -Raw (Join-Path $FlowsDir 'AssessSignals.json') -Encoding utf8
$definition = $json::Parse($flowText)['properties']['definition']
$design = $flowText | ConvertFrom-Json -Depth 100 -AsHashtable
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$who = Get-Content -Raw (Join-Path $CasesDir 'who-acts.json') -Encoding utf8 | ConvertFrom-Json -Depth 20
$none = Get-Content -Raw (Join-Path $CasesDir 'nothing-affected.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Opt($o, [string]$name, $default = $null) { if ($o.PSObject.Properties[$name]) { $o.$name } else { $default } }
function Get-Opt([string]$choice, [string]$value) { [long]("$($schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($schema.choices.$choice), $value) }
# An action anywhere in the flow, and the names of the blocks it sits in.
function Find-Action($actions, [string]$name, [string[]]$path = @()) {
    foreach ($k in $actions.Keys) {
        if ($k -eq $name) { return @{ action = $actions[$k]; path = $path } }
        $a = $actions[$k]
        if ($a -isnot [Collections.IDictionary]) { continue }
        if ($a['actions']) { $f = Find-Action $a['actions'] $name ($path + $k); if ($f) { return $f } }
        if ($a['else'] -and $a['else']['actions']) { $f = Find-Action $a['else']['actions'] $name ($path + "$k/else"); if ($f) { return $f } }
    }
}
$top = $design.properties.definition.actions
function Get-Action([string]$name) { $f = Find-Action $top $name; if (-not $f) { throw "The flow has no action '$name'." }; $f }
function Get-Value([string]$expression, [hashtable]$given) {
    $g = [Collections.Generic.Dictionary[string, object]]::new()
    # Parsed here, not in a function: a function's output would unwrap a list of one and drop an empty one.
    foreach ($k in $given.Keys) { $g[$k] = $json::Parse((ConvertTo-Json -InputObject $given[$k] -Depth 20 -Compress)) }
    [ChangeRadar.FlowTests.FlowRunner]::new($definition, [ChangeRadar.FlowTests.World]::new(), '2026-12-22T06:30:00Z').Evaluate($expression, $g)
}
function Try-Value([string]$expression, [hashtable]$given) { try { Get-Value $expression $given } catch { "ERROR: $($_.Exception.Message)" } }

# ---------- who acts: the estate assessment (Prompt_fields) and the signal's own rating (Save_rating) ----------
$estateExpr = (Get-Action 'Prompt_fields').action.inputs.whoacts
$signalExpr = (Get-Action 'Save_rating').action.inputs.parameters['item/crdr_whoacts']
foreach ($c in $who.normalise.cases) {
    $answer = if (Opt $c 'absent' $false) { @{ rationale = 'made-up' } } else { @{ rationale = 'made-up'; whoActs = $c.answer } }
    $e = Try-Value "$estateExpr" @{ Answer = $answer }; $s = Try-Value "$signalExpr" @{ Rate_answer = $answer }
    Add-Row "flow-$($c.id)" ("$e" -ceq $c.expected -and "$s" -ceq $c.expected -and (ConvertTo-WhoActs $(if (Opt $c 'absent' $false) { $null } else { , $c.answer })) -ceq $c.expected) "estate '$e', signal '$s'" (Opt $c 'note' '')
}
foreach ($w in 'Create_assessment', 'Update_assessed') {
    $v = (Get-Action $w).action.inputs.parameters['item/crdr_whoacts']
    Add-Row "flow-who-$w" ("$v" -ceq "@outputs('Prompt_fields')?['whoacts']") "$v" 'the assessment is given who acts when it is made and when it is rated again'
}
$valid = ConvertTo-Json -InputObject (Get-Action 'Valid').action.expression -Depth 20 -Compress
Add-Row 'flow-who-not-required' (-not $valid.Contains('whoActs')) $(if ($valid.Contains('whoActs')) { 'Valid reads whoActs' } else { 'Valid does not read whoActs' }) "a prompt that hasn't been changed yet still rates: who acts is then not known"

# ---------- nothing affected: when the branch is taken ----------
$exposed = Get-Action 'Exposed_or_cleared'; $had = Get-Action 'Had_assessment'; $was = Get-Action 'Was_affected'
$inPlace = ($had.path -join '>') -ceq (($exposed.path + 'Exposed_or_cleared/else') -join '>') -and ($was.path -join '>') -ceq (($had.path + 'Had_assessment') -join '>')
Add-Row 'flow-applies-place' $inPlace ($was.path -join ' > ') 'Was_affected sits where nothing counts now and there is an assessment'
foreach ($c in $none.applies.cases) {
    $src = @(for ($i = 0; $i -lt $c.countedNow; $i++) { @{ signal = 's1'; source = 1 } })
    $existing = @(if ($null -ne $c.previousAffected) { @{ crdr_assessmentid = 'a1'; crdr_affectedcount = $c.previousAffected } })
    $given = @{ Src_rows = $src; Existing = $existing }
    $got = try {
        $nothingCounts = (Get-Value "$($exposed.action.expression.equals[0])" $given) -eq $exposed.action.expression.equals[1]   # the If is 'something counts'
        $hasAssessment = (Get-Value "$($had.action.expression.equals[0])" $given) -eq $had.action.expression.equals[1]
        (-not $nothingCounts) -and $hasAssessment -and ([long](Get-Value "$($was.action.expression.greater[0])" $given) -gt [long]$was.action.expression.greater[1])
    }
    catch { "ERROR: $($_.Exception.Message)" }
    Add-Row "flow-$($c.id)" ("$got" -ceq "$($c.expected)" -and (Test-NothingAffected -PreviousAffected $c.previousAffected -CountedNow $c.countedNow) -eq $c.expected) $got (Opt $c 'note' '')
}

# ---------- nothing affected: the texts ----------
$texts = (Get-Action 'Nothing_texts').action.inputs
foreach ($c in $none.texts.cases) {
    $last = { param($status) $r = @($c.closed | Where-Object status -eq $status | Sort-Object { [datetimeoffset]::Parse($_.closedOn, [Globalization.CultureInfo]::InvariantCulture) } | Select-Object -Last 1); @{ value = @($r | ForEach-Object { @{ crdr_exposureid = 'e1'; modifiedon = $_.closedOn } }) } }
    $given = @{ Last_dismissed = (& $last 'dismissed'); Last_unmatched = (& $last 'unmatched') }
    $g = [ordered]@{}; foreach ($k in 'summary', 'rationale', 'action') { $g[$k] = Try-Value "$($texts[$k])" $given }
    $ok = $g.summary -ceq $c.expected.summary -and $g.rationale -ceq $c.expected.rationale -and $g.action -ceq $c.expected.action
    Add-Row "flow-$($c.id)" $ok $(if ($ok) { '' } else { "$($g.summary) | $($g.rationale) | $($g.action)" }) (Opt $c 'note' '')
}
# The two lists ask for the newest closed exposure of each kind, for this signal and estate.
foreach ($p in @(@{ name = 'Last_dismissed'; status = 'dismissed' }, @{ name = 'Last_unmatched'; status = 'unmatched' })) {
    $q = (Get-Action $p.name).action.inputs.parameters
    $ok = $q['entityName'] -ceq 'crdr_exposures' -and $q['$orderby'] -ceq 'modifiedon desc' -and "$($q['$top'])" -eq '1' -and "$($q['$filter'])".Contains("crdr_status eq $(Get-Opt 'exposurestatus' $p.status)')") -and "$($q['$filter'])".Contains('_crdr_signal_value eq ') -and "$($q['$filter'])".Contains('crdr_source eq ')
    Add-Row "flow-closed-$($p.status)" $ok "$($q['$filter'])" "the newest $($p.status) exposure of this signal in this estate"
}

# ---------- nothing affected: what is written ----------
$write = (Get-Action 'Nothing_affected').action.inputs.parameters
$expected = [ordered]@{
    'item/crdr_exposuresummary'   = "@outputs('Nothing_texts')?['summary']"
    'item/crdr_rationale'         = "@outputs('Nothing_texts')?['rationale']"
    'item/crdr_recommendedaction' = "@outputs('Nothing_texts')?['action']"
    'item/crdr_model'             = (Get-FixedTextModel)
    'item/crdr_earlierimpact'     = "@body('Earlier')?['crdr_estateimpact']"
    'item/crdr_earliersummary'    = "@body('Earlier')?['crdr_exposuresummary']"
    'item/crdr_earlierrationale'  = "@body('Earlier')?['crdr_rationale']"
    'item/crdr_earlieraction'     = "@body('Earlier')?['crdr_recommendedaction']"
    'item/crdr_earlierassessedon' = "@body('Earlier')?['crdr_assessedon']"
    'item/crdr_estateimpact'      = "$(Get-Opt 'impact' 'none')"
    'item/crdr_affectedcount'     = '0'
}
foreach ($k in $expected.Keys) { Add-Row "flow-write-$($k.Substring(10))" ("$($write[$k])" -ceq $expected[$k]) "$($write[$k])" 'ADR 0043: the fixed texts, the earlier ones kept, rated None with 0 affected' }
# The prompt's 'who acts' must not outlive the prompt's texts (the mock-up's fixed-text item shows none). The key must be there: a missing key also reads as ''.
Add-Row 'flow-write-whoacts' ((@($write.Keys) -contains 'item/crdr_whoacts') -and "$($write['item/crdr_whoacts'])" -ceq '') $(if (@($write.Keys) -contains 'item/crdr_whoacts') { "'$($write['item/crdr_whoacts'])'" } else { 'not written' }) 'ADR 0043: fixed text carries no who acts from the earlier prompt'
$override = @($write.Keys | Where-Object { $_ -match 'override|overridden' })
Add-Row 'flow-write-override' ($override.Count -eq 0) $(if ($override) { $override -join ', ' } else { 'no override column written' }) 'ADR 0043 decision 4: an override still wins'
$branch = ConvertTo-Json -InputObject $was.action.actions -Depth 30 -Compress
Add-Row 'flow-no-prompt' (-not $branch.Contains('aibuilderpredict')) $(if ($branch.Contains('aibuilderpredict')) { 'the branch calls a prompt' } else { 'no prompt call' }) 'ADR 0043 decision 1: without calling the AI'
$earlierSelect = "$((Get-Action 'Earlier').action.inputs.parameters['$select'])"
$missing = @('crdr_estateimpact', 'crdr_exposuresummary', 'crdr_rationale', 'crdr_recommendedaction', 'crdr_assessedon' | Where-Object { $earlierSelect.Split(',') -notcontains $_ })
Add-Row 'flow-earlier-read' ($missing.Count -eq 0) $(if ($missing) { "not read: $($missing -join ', ')" } else { $earlierSelect }) 'the earlier texts are read before they are replaced'
$listSelect = "$((Get-Action 'Assessments').action.inputs.parameters['$select'])"
Add-Row 'flow-affected-read' ($listSelect.Split(',') -contains 'crdr_affectedcount') $listSelect 'Was_affected needs the affected count from the last assessment'
# The plain clear (already at nothing affected) writes no text, so the fixed texts and the earlier ones stay.
$clear = (Get-Action 'Clear').action.inputs.parameters
$textKeys = @($clear.Keys | Where-Object { $_ -match 'summary|rationale|action$|model|earlier' -and $_ -ne 'item/crdr_actionbonus' })
Add-Row 'flow-clear-no-text' ($textKeys.Count -eq 0) $(if ($textKeys) { $textKeys -join ', ' } else { 'no text written' }) 'applies-03: already at nothing affected, the texts are left as they are'

# ---------- the rating card (Teams and email): who acts, and whether a person has reviewed it ----------
$review = Get-Content -Raw (Join-Path $CasesDir '..' 'decisions' 'review.json') -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Decisions.psm1') -Force
foreach ($flow in 'NotifyTeams', 'NotifyEmail') {
    $cardText = Get-Content -Raw (Join-Path $FlowsDir "$flow.json") -Encoding utf8
    $definition = $json::Parse($cardText)['properties']['definition']
    $top = ($cardText | ConvertFrom-Json -Depth 100 -AsHashtable).properties.definition.actions
    $fields = (Get-Action 'Fields').action.inputs
    $noRows = @{ value = @() }
    foreach ($c in $who.labels.cases) {
        $given = @{ Type = 'assessment.rated'; Assessment_rows = @{ value = @(@{ crdr_assessmentid = 'a1'; crdr_whoacts = $c.code; crdr_model = 'made-up prompt' }) }; Review_exposure = $noRows; Review_rating = $noRows }
        $g = Try-Value "$($fields['whoActs'])" $given
        Add-Row "$flow-$($c.id)" ("$g" -ceq $c.expected) "'$g'" ''
    }
    $otherGiven = @{ Type = 'incident.opened'; Assessment_rows = $noRows; Review_exposure = $noRows; Review_rating = $noRows }
    $other = "$(Try-Value "$($fields['whoActs'])" $otherGiven)|$(Try-Value "$($fields['reviewed'])" $otherGiven)"
    Add-Row "$flow-other-cards" ("$other" -ceq '|') "'$other'" 'only rating cards say who acts and whether a person has reviewed it'
    foreach ($c in $review.cases) {
        $mine = @($c.decisions | Where-Object source -eq $c.source | Sort-Object { [datetimeoffset]::Parse($_.createdOn, [Globalization.CultureInfo]::InvariantCulture) })
        $newest = { param([string[]]$kinds) $r = @($mine | Where-Object { $kinds -contains $_.kind } | Select-Object -Last 1)
            @{ value = @($r | ForEach-Object { @{ crdr_kind = (Get-Opt 'decisionkind' $_.kind); crdr_tovalue = (Opt $_ 'to'); crdr_reason = $(if (Opt $_ 'reason') { Get-Opt 'decisionreason' $_.reason } else { $null }); createdon = $_.createdOn; createdby = @{ fullname = $_.by } } }) } }
        $fixed = [bool](Opt $c 'fixedText' $false)
        $given = @{ Type = 'assessment.rated'; Assessment_rows = @{ value = @(@{ crdr_assessmentid = 'a1'; crdr_whoacts = 'admins'; crdr_model = $(if ($fixed) { Get-FixedTextModel } else { 'made-up prompt' }) }) }
            Review_exposure = (& $newest 'exposure_confirmed', 'exposure_dismissed', 'exposure_reopened'); Review_rating = (& $newest 'rating_overridden', 'override_removed') }
        $g = Try-Value "$($fields['reviewed'])" $given
        $engine = (Get-ReviewState -Decisions @($c.decisions) -Source $c.source -FixedText:$fixed).text
        Add-Row "$flow-$($c.id)" ("$g" -ceq $c.expected.text -and $engine -ceq $c.expected.text) $g (Opt $c 'note' '')
    }
    foreach ($p in @(@{ name = 'Review_exposure'; kinds = 'exposure_confirmed', 'exposure_dismissed', 'exposure_reopened' }, @{ name = 'Review_rating'; kinds = 'rating_overridden', 'override_removed' })) {
        $q = (Get-Action $p.name).action.inputs.parameters; $filter = "$($q['$filter'])"
        $kindsAsked = @([regex]::Matches($filter, 'crdr_kind eq (\d+)') | ForEach-Object { [long]$_.Groups[1].Value } | Sort-Object)
        $ok = $q['entityName'] -ceq 'crdr_decisions' -and $q['$orderby'] -ceq 'createdon desc' -and "$($q['$top'])" -eq '1' -and $filter.Contains("crdr_source eq $(Get-Opt 'assetsource' 'live') ") -and $filter.Contains('_crdr_signal_value eq ') -and
            (($kindsAsked -join ',') -ceq ((@($p.kinds | ForEach-Object { Get-Opt 'decisionkind' $_ }) | Sort-Object) -join ','))
        Add-Row "$flow-$($p.name)" $ok $filter 'the newest such decision for this signal, in the live estate only'
    }
}

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
