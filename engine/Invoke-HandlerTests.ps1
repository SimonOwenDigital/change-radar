#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the handler switching cases (tests/handlers/handlers.json) against engine/ChangeRadar.Handlers.psm1. Exit code 1 on any failure.
#>
[CmdletBinding()]
param([string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'handlers' 'handlers.json'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Handlers.psm1') -Force
$d = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 10
$rows = foreach ($c in $d.cases) {
    $installed = if ($c.PSObject.Properties['installed']) { @($c.installed) } else { @($d.installed) }
    $flowsOn = if ($c.PSObject.Properties['state']) { @($c.state.flowsOn) } else { @() }
    $subsOn = if ($c.PSObject.Properties['state']) { @($c.state.subscriptionsEnabled) } else { @() }
    $inst = @($installed | ForEach-Object { [pscustomobject]@{ flow = $_.flow; on = ($flowsOn -contains ($_.flow -replace '^Change Radar handler: ', '')) -or [bool]$_.on } })
    $subs = @($d.subscriptions | ForEach-Object { [pscustomobject]@{ name = $_.name; handler = $_.handler; enabled = ($subsOn -contains $_.name) -or [bool]$_.enabled } })
    $got = Get-HandlerPlan -Installed $inst -Subscriptions $subs -On @($c.on) -Off @($c.off)
    $ok = "$($got.error)" -eq "$($c.expected.error)" -and ((@($got.steps) -join '|') -eq (@($c.expected.steps) -join '|'))
    [pscustomobject]@{ Case = $c.id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = $(if ($got.error) { $got.error } else { @($got.steps) -join '; ' }) }
}
# The 'Create a Planner task' handler (ADR 0042 item 1): tests/handlers/planner.json.
$p = Get-Content -Raw (Join-Path (Split-Path $Path) 'planner.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
function Row($id, $ok, $got) { [pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got" } }
function Has($o, [string]$name) { $null -ne $o -and $null -ne $o.PSObject.Properties[$name] }
$rows = @($rows) + @(
    foreach ($c in $p.plan.cases) { $g = Get-PlannerPlan $c.value; $e = $c.expected; Row $c.id ($g.configured -eq $e.configured -and $g.groupId -ceq $e.groupId -and $g.planId -ceq $e.planId -and $g.bucketId -ceq $e.bucketId) "$($g.configured) $($g.groupId)/$($g.planId)/$($g.bucketId)" }
    foreach ($c in $p.step.cases) { $g = Get-PlannerStep -Configured $c.configured -AssigneeId $c.assigneeId -TaskId $c.taskId; Row $c.id ($g -ceq $c.expected) $g }
    foreach ($c in $p.task.cases) {
        $signal = [pscustomobject]@{ id = $c.signal.id; externalId = $c.signal.externalId; url = $c.signal.url; title = $(if (Has $c.signal 'titleRepeat') { $c.signal.titleRepeat.text * $c.signal.titleRepeat.times } else { $c.signal.title }) }
        $g = Get-PlannerTask -Signal $signal -Assessment $c.assessment -Reviewed $c.reviewed -Current $c.current -Previous $c.previous -AppUrl $p.task.appUrl; $e = $c.expected
        $ok = $g.dueDateTime -ceq $e.dueDateTime -and $g.assign -ceq $e.assign -and $g.unassign -ceq $e.unassign -and (-not (Has $e 'title') -or $g.title -ceq $e.title) -and
            (-not (Has $e 'titleLength') -or $g.title.Length -eq $e.titleLength) -and (-not (Has $e 'description') -or $g.description -ceq $e.description)
        Row $c.id $ok $(if ($ok) { '' } else { "$($g.title) | $($g.dueDateTime) | $($g.assign) | $($g.unassign) | $($g.description)" })
    }
    foreach ($c in $p.line.cases) { $g = Get-PlannerLine -HandlerOn $c.handlerOn -TaskId $c.taskId -Assigned $c.assigned; Row $c.id ($g.side -ceq $c.expected.side -and $g.dialog -ceq $c.expected.dialog) "$($g.side) | $($g.dialog)" }
)
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$(@($rows).Count - $failed) passed, $failed failed, $(@($rows).Count) cases"
if ($failed) { exit 1 }
