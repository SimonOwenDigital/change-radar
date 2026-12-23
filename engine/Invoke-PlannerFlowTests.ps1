#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the generated 'Create a Planner task' handler (solutions/design/flows/CreatePlannerTask.json) and the flow that
    raises decision.assigned (RaiseDecisionEvents.json) against tests/handlers/planner.json (ADR 0042 item 1).
    Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs evaluates the flows' own expressions, with made-up results for the actions they read, so these
    cases check the flows themselves, not a copy of their logic. The rest are checks of the design's shape: what can
    make a task, in what order, and that nothing deletes one. Nothing is read from or written to any environment, and
    no Planner call is made. What it can't show is whether Microsoft's Planner connector accepts the calls: that takes a
    run in the development environment.
.PARAMETER FlowsDir
    Another folder holding the two flows, for example copies broken on purpose to show that these tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowsDir = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows'),
    [string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'handlers' 'planner.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [string]$SubscriptionsPath = (Join-Path $PSScriptRoot '..' 'seed' 'subscriptions.csv')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Handlers.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Assessment.psm1') -Force
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
$json = [ChangeRadar.FlowTests.J]
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$p = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Has($o, [string]$name) { $null -ne $o -and $null -ne $o.PSObject.Properties[$name] }
function Opt($o, [string]$name, $default = $null) { if (Has $o $name) { $o.$name } else { $default } }
function Get-Opt([string]$choice, [string]$value) { [long]("$($schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($schema.choices.$choice), $value) }
function Read-Design([string]$name) { $text = Get-Content -Raw (Join-Path $FlowsDir "$name.json") -Encoding utf8; @{ parsed = $json::Parse($text)['properties']['definition']; flow = ($text | ConvertFrom-Json -Depth 100 -AsHashtable).properties } }
# Every action in a flow, with the names of the blocks it sits in.
function Get-Actions($actions, [string[]]$path = @()) {
    foreach ($k in $actions.Keys) {
        $a = $actions[$k]; [pscustomobject]@{ name = $k; action = $a; path = $path }
        if ($a -isnot [Collections.IDictionary]) { continue }
        if ($a['actions']) { Get-Actions $a['actions'] ($path + $k) }
        if ($a['else'] -and $a['else']['actions']) { Get-Actions $a['else']['actions'] ($path + "$k/else") }
    }
}
$handler = Read-Design 'CreatePlannerTask'
$all = @(Get-Actions $handler.flow.definition.actions)
function Get-Action([string]$name) { $f = @($all | Where-Object name -eq $name); if ($f.Count -ne 1) { throw "The handler has $($f.Count) actions named '$name'." }; $f[0] }
function Get-Value([string]$expression, [hashtable]$given) {
    $g = [Collections.Generic.Dictionary[string, object]]::new()
    # Parsed here, not in a function: a function's output would unwrap a list of one and drop an empty one.
    foreach ($k in $given.Keys) { $g[$k] = $json::Parse((ConvertTo-Json -InputObject $given[$k] -Depth 20 -Compress)) }
    [ChangeRadar.FlowTests.FlowRunner]::new($handler.parsed, [ChangeRadar.FlowTests.World]::new(), '2026-12-22T09:00:00Z').Evaluate($expression, $g)
}
# The runner has no decodeUriComponent(); the flows use it only for a line break, which json() gives the runner instead.
function Try-Value([string]$expression, [hashtable]$given) { try { Get-Value $expression.Replace("decodeUriComponent('%0A')", 'json(''"\n"'')') $given } catch { "ERROR: $($_.Exception.Message)" } }

# ---------- the plan, from the environment variable ----------
# The runner has no environment variables, so the one call that reads it is replaced by the case's value; the rest of
# the expression is the flow's own.
$planVar = @($handler.flow.definition.parameters.Keys | Where-Object { $_ -like '*(crdr_plannerplan)' })
Add-Row 'flow-plan-variable' ($planVar.Count -eq 1 -and $handler.flow.definition.parameters[$planVar[0]].metadata.schemaName -ceq 'crdr_plannerplan' -and "$($handler.flow.definition.parameters[$planVar[0]].defaultValue)" -eq '') ($planVar -join ', ') 'the plan comes from the environment variable crdr_plannerplan; the flow gives it no default of its own (the variable''s own default, ''not set'', names no plan)'

# ---------- the Planner actions' parameter names ----------
# What the Planner connector itself defines for each operation, read from its definition in the development environment
# on 23 December 2026 (the connector's swagger: a path parameter keeps its name, a body property is 'body/<name>').
# CreateTask_V3 takes the group id in its body: sent at the top level, the flow can't be saved ("The API operation does
# not contain a definition for parameter 'groupId'").
$plannerOps = @{
    CreateTask_V3        = @{ required = @('body/groupId', 'body/planId', 'body/title'); allowed = @('body/groupId', 'body/planId', 'body/title', 'body/bucketId', 'body/startDateTime', 'body/dueDateTime', 'body/assignments', 'body/appliedCategories') }
    UpdateTask_V2        = @{ required = @('id'); allowed = @('id', 'body/title', 'body/dueDateTime', 'body/startDateTime', 'body/percentComplete', 'body/assignments', 'body/unassignedUsers') }
    UpdateTaskDetails_V2 = @{ required = @('id'); allowed = @('id', 'body/description', 'body/references', 'body/checklist') }
}
$plannerCalls = @($all | Where-Object { $_.action -is [Collections.IDictionary] -and $_.action['inputs'] -is [Collections.IDictionary] -and $_.action['inputs']['host'] -is [Collections.IDictionary] -and $_.action['inputs']['host']['connectionName'] -eq 'shared_planner' })
Add-Row 'flow-planner-calls' ($plannerCalls.Count -eq 4) "$($plannerCalls.Count) Planner actions" 'the handler has its four Planner actions, so the checks below look at all of them'
foreach ($c in $plannerCalls) {
    $op = "$($c.action['inputs']['host']['operationId'])"; $names = @($c.action['inputs']['parameters'].Keys)
    if (-not $plannerOps.ContainsKey($op)) { Add-Row "flow-planner-names-$($c.name)" $false $op 'an operation whose parameter names haven''t been read from the connector'; continue }
    $extra = @($names | Where-Object { $_ -cnotin $plannerOps[$op].allowed }); $missing = @($plannerOps[$op].required | Where-Object { $_ -cnotin $names })
    Add-Row "flow-planner-names-$($c.name)" (-not $extra -and -not $missing) "$op$(if ($extra) { "; not defined: $($extra -join ', ')" })$(if ($missing) { "; missing: $($missing -join ', ')" })" 'every parameter is one the connector defines for the operation, and the required ones are there'
}
$planInputs = (Get-Action 'Plan').action.inputs
$readVar = "parameters('$($planVar[0])')"
foreach ($c in $p.plan.cases) {
    $g = [ordered]@{}
    foreach ($k in 'configured', 'groupId', 'planId', 'bucketId') {
        $expr = "$($planInputs[$k])"
        $g[$k] = if (-not $expr.Contains($readVar)) { "ERROR: doesn't read $readVar" } else { Try-Value $expr.Replace($readVar, "'$($c.value.Replace("'", "''"))'") @{} }
    }
    $e = $c.expected
    Add-Row "flow-$($c.id)" ("$($g.configured)" -ceq "$($e.configured)" -and "$($g.groupId)" -ceq $e.groupId -and "$($g.planId)" -ceq $e.planId -and "$($g.bucketId)" -ceq $e.bucketId) "$($g.configured) $($g.groupId)/$($g.planId)/$($g.bucketId)" (Opt $c 'note' '')
}

# ---------- what one run does, and what the task carries ----------
$task = (Get-Action 'Task').action.inputs
$noRows = @{ value = @() }
foreach ($c in $p.step.cases) {
    $given = @{ Plan = @{ configured = $c.configured; groupId = 'g'; planId = 'p'; bucketId = '' }; Event = @{ _crdr_signal_value = 's1' }; Signal = @{ crdr_externalid = 'MC1'; crdr_title = 'Made-up'; crdr_plannertaskid = $c.taskId }
        Assigned_rows = @{ value = @(@{ crdr_assigneeid = $c.assigneeId; crdr_assigneename = 'Made-up person'; createdon = '2026-12-20T10:00:00Z' }) }
        Assessment_rows = $noRows; Review_exposure = $noRows; Review_rating = $noRows; Config_app = $noRows }
    $g = Try-Value "$($task['step'])" $given
    Add-Row "flow-$($c.id)" ("$g" -ceq $c.expected -and (Get-PlannerStep -Configured $c.configured -AssigneeId $c.assigneeId -TaskId $c.taskId) -ceq $c.expected) $g (Opt $c 'note' '')
}
foreach ($c in $p.task.cases) {
    $title = if (Has $c.signal 'titleRepeat') { $c.signal.titleRepeat.text * $c.signal.titleRepeat.times } else { $c.signal.title }
    $assessment = if ($c.assessment) { @(@{ crdr_assessmentid = 'a1'; crdr_estateimpact = (Get-Opt 'impact' $c.assessment.effectiveImpact); crdr_overrideimpact = $null; crdr_affectedcount = $c.assessment.affectedCount
                crdr_rationale = $c.assessment.rationale; crdr_recommendedaction = $c.assessment.recommendedAction; crdr_whoacts = $c.assessment.whoActs; crdr_model = $(if ($c.assessment.fixedText) { Get-FixedTextModel } else { 'made-up prompt' }) }) } else { @() }
    # The cases that give a 'Reviewed by' line give the mock-up's: confirmed by Priya Shah on 18 December 2026.
    $confirmed = if ($c.reviewed -like 'Reviewed by Priya Shah*') { @(@{ crdr_kind = (Get-Opt 'decisionkind' 'exposure_confirmed'); createdon = '2026-12-18T10:00:00Z'; createdby = @{ fullname = 'Priya Shah' } }) } else { @() }
    $assigned = @(@($c.current, $c.previous) | Where-Object { $_ } | ForEach-Object { @{ crdr_assigneeid = $_.assigneeId; crdr_assigneename = $_.assigneeName; crdr_dueby = $_.dueBy; createdon = '2026-12-20T10:00:00Z' } })
    $given = @{ Plan = @{ configured = $true; groupId = 'g'; planId = 'p'; bucketId = '' }; Event = @{ _crdr_signal_value = $c.signal.id }
        Signal = @{ crdr_externalid = $c.signal.externalId; crdr_title = $title; crdr_url = $c.signal.url; crdr_plannertaskid = '' }
        Assigned_rows = @{ value = $assigned }; Assessment_rows = @{ value = @($assessment) }; Review_exposure = @{ value = @($confirmed) }; Review_rating = $noRows
        Config_app = @{ value = @(@{ crdr_key = 'app_url'; crdr_value = $p.task.appUrl }) } }
    $g = [ordered]@{}; foreach ($k in 'title', 'description', 'dueDateTime', 'assign', 'unassign') { $g[$k] = "$(Try-Value "$($task[$k])" $given)" }
    $e = $c.expected
    $ok = $g.dueDateTime -ceq $e.dueDateTime -and $g.assign -ceq $e.assign -and $g.unassign -ceq $e.unassign -and (-not (Has $e 'title') -or $g.title -ceq $e.title) -and
        (-not (Has $e 'titleLength') -or $g.title.Length -eq $e.titleLength) -and (-not (Has $e 'description') -or $g.description -ceq $e.description)
    Add-Row "flow-$($c.id)" $ok $(if ($ok) { '' } else { "$($g.title) | $($g.dueDateTime) | $($g.assign) | $($g.unassign) | $($g.description)" }) (Opt $c 'note' '')
}

# ---------- the design's shape: one task, never a second, never a delete ----------
$planner = @($all | Where-Object { $_.action -is [Collections.IDictionary] -and $_.action['inputs'] -is [Collections.IDictionary] -and $_.action.inputs['host'] -and $_.action.inputs.host.connectionName -ceq 'shared_planner' })
$ops = @($planner | ForEach-Object { "$($_.name)=$($_.action.inputs.host.operationId)" })
Add-Row 'flow-calls' (($ops -join ',') -ceq 'Create_task=CreateTask_V3,Describe_new_task=UpdateTaskDetails_V2,Update_task=UpdateTask_V2,Describe_task=UpdateTaskDetails_V2') ($ops -join ', ') 'the only Planner calls: make a task, update a task, write its description'
$deletes = @($all | Where-Object { $_.action -is [Collections.IDictionary] -and $_.action['inputs'] -is [Collections.IDictionary] -and $_.action.inputs['host'] -and "$($_.action.inputs.host.operationId)" -match 'Delete' })
Add-Row 'flow-no-delete' ($deletes.Count -eq 0) $(if ($deletes) { $deletes.name -join ', ' } else { 'nothing deletes' }) 'ADR 0042: it never deletes a task (nor any row)'
$create = Get-Action 'Create_task'; $ifCreate = Get-Action 'If_create'; $ifUpdate = Get-Action 'If_update'
$createGate = ($create.path -join '>') -ceq 'Handle>If_create' -and "$($ifCreate.action.expression.equals[0])" -ceq "@outputs('Task')?['step']" -and "$($ifCreate.action.expression.equals[1])" -ceq 'create'
Add-Row 'flow-create-gate' $createGate ($create.path -join ' > ') "a task is made only when the step is 'create': no task yet, and someone assigned"
$updateGate = ((Get-Action 'Update_task').path -join '>') -ceq 'Handle>If_update' -and "$($ifUpdate.action.expression.equals[1])" -ceq 'update' -and "$((Get-Action 'Update_task').action.inputs.parameters['id'])" -ceq "@string(coalesce(body('Signal')?['crdr_plannertaskid'], ''))"
Add-Row 'flow-update-gate' $updateGate "$((Get-Action 'Update_task').action.inputs.parameters['id'])" 'a reassignment updates the task whose id is kept on the signal'
$save = Get-Action 'Save_task_id'; $describe = Get-Action 'Describe_new_task'
$order = @($save.action.runAfter.Keys) -join ',' ; $after = @($describe.action.runAfter.Keys) -join ','
Add-Row 'flow-save-first' ($order -ceq 'Create_task' -and $after -ceq 'Save_task_id' -and "$($save.action.inputs.parameters['item/crdr_plannertaskid'])" -ceq "@body('Create_task')?['id']" -and $save.action.inputs.parameters['entityName'] -ceq 'crdr_signals') "Save_task_id after $order; Describe_new_task after $after" "the task's id is saved before anything else can fail, so a failed run never leads to a second task"
$trigger = @($handler.flow.definition.triggers.Values)[0]
$runs = $trigger['runtimeConfiguration']?['concurrency']?['runs']
Add-Row 'flow-one-at-a-time' ("$runs" -eq '1') "runs = $runs" "two assignments made together can't both make a task"
Add-Row 'flow-trigger' ($trigger.inputs.parameters['subscriptionRequest/entityname'] -ceq 'crdr_handlerrun' -and $trigger.inputs.parameters['subscriptionRequest/filterexpression'] -ceq "startswith(crdr_name,'Create-Planner-Task |')") "$($trigger.inputs.parameters['subscriptionRequest/filterexpression'])" 'runs only for its own queued handler runs'
Add-Row 'flow-connection' ($handler.flow.connectionReferences['shared_planner'].connection.connectionReferenceLogicalName -ceq 'crdr_planner') "$($handler.flow.connectionReferences['shared_planner']?.connection?.connectionReferenceLogicalName)" 'as the account behind the crdr_planner connection reference'
$mark = (Get-Action 'Mark_run').action.inputs.parameters
$outcome = { param($step) Try-Value "$($mark['item/crdr_outcome'])" @{ Task = @{ step = $step } } }
Add-Row 'flow-not-configured-fails' ("$(& $outcome 'not_configured')" -eq "$(Get-Opt 'handleroutcome' 'failed')" -and "$(& $outcome 'nobody')" -eq "$(Get-Opt 'handleroutcome' 'succeeded')" -and "$(& $outcome 'create')" -eq "$(Get-Opt 'handleroutcome' 'succeeded')") "not_configured -> $(& $outcome 'not_configured')" 'switched on without a plan: the handler run says Failed and why; nobody assigned is not a fault'
# ---------- what a failed run says ----------
# Mark_failed's detail, worked out by the flow's own expression for each way a run can fail. The expected texts are
# written out here by hand. The runner has no result(), so the flow's read of it is replaced by a value the case gives;
# a step that didn't run (or didn't succeed) is left out of what the case gives. So these cases prove what the message
# says once it has an error text, and not that result() supplies one: Microsoft Learn says result() lists every
# top-level step of the scope, so its first item may be a step that succeeded (ADR 0042, "not proven").
$failedStep = Get-Action 'Mark_failed'
$failedDetail = "$($failedStep.action.inputs.parameters['item/crdr_detail'])"
$scopeError = "first(result('Handle'))?['error']?['message']"
$errorReads = ($failedDetail.Length - $failedDetail.Replace($scopeError, '').Length) / $scopeError.Length
$failedAfter = $failedStep.action.runAfter
Add-Row 'flow-failed-when' ($failedStep.path.Count -eq 0 -and @($failedAfter.Keys).Count -eq 1 -and (@($failedAfter['Handle']) -join ',') -ceq 'Failed,TimedOut' -and "$($failedStep.action.inputs.parameters['item/crdr_outcome'])" -eq "$(Get-Opt 'handleroutcome' 'failed')" -and $errorReads -ge 1) "after Handle: $(@($failedAfter['Handle']) -join ', '); reads the scope's error $errorReads time(s)" 'a run that fails or times out is marked Failed, and its detail reads the scope''s results'
$savedNote = ' The task was made; no second one will be.'
$unsavedNote = " The task was made in Planner (id TASK-1) but its id could not be saved. Put that id in Planner task on the signal's form, or the next assignment makes a second task."
$failures = @(
    @{ id = 'nothing-made'; error = 'The plan was not found.'; given = @{}; expected = 'Failed: The plan was not found.'; note = 'failed before a task was made: the error alone' }
    @{ id = 'no-error-text'; error = $null; given = @{}; expected = 'Failed: see the flow run'; note = 'no error text to show' }
    @{ id = 'made-and-saved'; error = 'The description was refused.'; given = @{ Create_task = @{ body = @{ id = 'TASK-1' } }; Save_task_id = @{ body = @{} } }; expected = "Failed: The description was refused.$savedNote"; note = 'the task was made and its id saved: says no second task will be made' }
    @{ id = 'made-not-saved'; error = 'The signal could not be updated.'; given = @{ Create_task = @{ body = @{ id = 'TASK-1' } } }; expected = "Failed: The signal could not be updated.$unsavedNote"; note = "the task was made but its id wasn't saved: gives the id and says what to do" }
    @{ id = 'long-error'; error = ('x' * 5000); given = @{}; expected = ('Failed: ' + ('x' * 3992)); note = 'cut to the 4,000 characters the column holds' }
)
foreach ($f in $failures) {
    $given = @{ HandleError = $f.error }; foreach ($k in $f.given.Keys) { $given[$k] = $f.given[$k] }
    $replaced = $failedDetail.Replace($scopeError, "outputs('HandleError')")
    $got = "$(Try-Value $replaced $given)"
    Add-Row "flow-failed-$($f.id)" ($errorReads -ge 1 -and -not $replaced.Contains('result(') -and $got -ceq $f.expected) $(if ($got -ceq $f.expected) { '' } elseif ($got.Length -gt 300) { "$($got.Length) characters: $($got.Substring(0, 300))" } else { $got }) $f.note
}

$live = "crdr_source eq $(Get-Opt 'assetsource' 'live') "
$assignedFilter = "$((Get-Action 'Assigned_rows').action.inputs.parameters['$filter'])"
Add-Row 'flow-newest-assignment' ($assignedFilter.Contains($live) -and $assignedFilter.Contains("crdr_kind eq $(Get-Opt 'decisionkind' 'assigned')") -and (Get-Action 'Assigned_rows').action.inputs.parameters['$orderby'] -ceq 'createdon desc' -and "$((Get-Action 'Assigned_rows').action.inputs.parameters['$top'])" -eq '2') $assignedFilter 'reads the newest assignment in the live estate, and the one before it'

# ---------- the event ----------
$raise = Read-Design 'RaiseDecisionEvents'
$rt = @($raise.flow.definition.triggers.Values)[0].inputs.parameters
Add-Row 'raise-trigger' ($rt['subscriptionRequest/entityname'] -ceq 'crdr_decision' -and "$($rt['subscriptionRequest/message'])" -eq '1' -and $rt['subscriptionRequest/filterexpression'] -ceq "crdr_kind eq $(Get-Opt 'decisionkind' 'assigned')") "$($rt['subscriptionRequest/filterexpression'])" "raised when an 'assigned' decision is added, and for no other kind"
$event = $raise.flow.definition.actions['Raise_assigned'].inputs.parameters
Add-Row 'raise-type' ("$($event['item/crdr_eventtype'])" -eq "$(Get-Opt 'eventtype' 'decision.assigned')" -and $event['entityName'] -ceq 'crdr_events') "$($event['item/crdr_eventtype'])" 'one decision.assigned event'
$estate = "$($raise.flow.definition.actions['Raise_assigned_payload'].inputs['estate'])"
$estateOf = { param($source) $handler2 = [ChangeRadar.FlowTests.FlowRunner]::new($raise.parsed, [ChangeRadar.FlowTests.World]::new(), '2026-12-22T09:00:00Z'); try { $handler2.Evaluate($estate.Replace("triggerOutputs()?['body/crdr_source']", "$(Get-Opt 'assetsource' $source)"), [Collections.Generic.Dictionary[string, object]]::new()) } catch { "ERROR: $($_.Exception.Message)" } }
Add-Row 'raise-estate' ($estate.Contains("triggerOutputs()?['body/crdr_source']") -and "$(& $estateOf 'live')" -ceq 'live' -and "$(& $estateOf 'synthetic')" -ceq 'synthetic') "live -> $(& $estateOf 'live'); synthetic -> $(& $estateOf 'synthetic')" "the payload names the estate, so the dispatcher queues nothing for demo data"

# ---------- the seed: ships disabled, and says it writes ----------
$sub = @(Import-Csv $SubscriptionsPath | Where-Object handler -eq 'Create-Planner-Task')
Add-Row 'seed-subscription' ($sub.Count -eq 1 -and $sub[0].event_type -ceq 'decision.assigned' -and $sub[0].enabled -ceq 'false' -and $sub[0].writes -ceq 'true') $(if ($sub.Count -eq 1) { "$($sub[0].event_type), enabled $($sub[0].enabled), writes $($sub[0].writes)" } else { "$($sub.Count) rows" }) 'CLAUDE.md: a handler that writes outside Change Radar ships disabled'

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
