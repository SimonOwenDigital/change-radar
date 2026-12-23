#Requires -Version 7.0
<#
.SYNOPSIS
    Switching handlers on and off (ADR 0023). Pure functions; setup/Set-Handlers.ps1 feeds them the environment's state.
    Cases: tests/handlers/handlers.json (run engine/Invoke-HandlerTests.ps1).
#>
Set-StrictMode -Version Latest

$script:FlowPrefix = 'Change Radar handler: '

function Get-HandlerName([string]$FlowName) {
    <# 'Change Radar handler: Notify-Teams' -> 'Notify-Teams'; anything else -> $null. #>
    if ($FlowName.StartsWith($script:FlowPrefix, [StringComparison]::OrdinalIgnoreCase)) { $FlowName.Substring($script:FlowPrefix.Length) } else { $null }
}

function Get-HandlerPlan {
    <# Installed: objects with flow (name) and on (bool). Subscriptions: objects with name, handler and enabled.
       Returns error (or $null) and steps: 'flow <handler> on|off', then 'subscription <name> enable|disable'. #>
    param([object[]]$Installed = @(), [object[]]$Subscriptions = @(), [string[]]$On = @(), [string[]]$Off = @())
    $flows = @{}
    foreach ($f in @($Installed)) { $n = Get-HandlerName $f.flow; if ($n) { $flows[$n.ToLowerInvariant()] = [pscustomobject]@{ Name = $n; On = [bool]$f.on } } }
    $known = @{}
    foreach ($v in $flows.Values) { $known[$v.Name.ToLowerInvariant()] = $v.Name }
    foreach ($s in @($Subscriptions)) { if (-not $known.ContainsKey("$($s.handler)".ToLowerInvariant())) { $known["$($s.handler)".ToLowerInvariant()] = "$($s.handler)" } }
    $fail = { param($m) [pscustomobject]@{ error = $m; steps = @() } }
    $installedList = (@($flows.Values | ForEach-Object Name) | Sort-Object) -join ', '

    $want = [ordered]@{}
    foreach ($pair in @(@($On, $true), @($Off, $false))) {
        foreach ($raw in @($pair[0] | Where-Object { $_ })) {
            $k = $raw.Trim().ToLowerInvariant()
            if (-not $known.ContainsKey($k)) { return (& $fail "unknown handler: $($raw.Trim()) (installed: $installedList)") }
            if ($want.Contains($k) -and $want[$k] -ne $pair[1]) { return (& $fail "both on and off: $($known[$k])") }
            if (-not $flows.ContainsKey($k)) { return (& $fail "not installed: $($known[$k]) (import ChangeRadarHandlers first)") }
            $want[$k] = $pair[1]
        }
    }
    $flowSteps = foreach ($k in $want.Keys) { $f = $flows[$k]; if ($f.On -ne $want[$k]) { [pscustomobject]@{ Sort = $f.Name; Text = "flow $($f.Name) $(if ($want[$k]) { 'on' } else { 'off' })" } } }
    $subSteps = foreach ($s in @($Subscriptions)) {
        $k = "$($s.handler)".ToLowerInvariant()
        if ($want.Contains($k) -and [bool]$s.enabled -ne $want[$k]) { [pscustomobject]@{ Sort = $s.name; Text = "subscription $($s.name) $(if ($want[$k]) { 'enable' } else { 'disable' })" } }
    }
    [pscustomobject]@{ error = $null; steps = @(@($flowSteps | Sort-Object Sort | ForEach-Object Text) + @($subSteps | Sort-Object Sort | ForEach-Object Text)) }
}

# ---------- The 'Create a Planner task' handler (ADR 0042 item 1): tests/handlers/planner.json ----------
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Assessment.psm1')
$script:PlannerHandler = 'Create a Planner task'
function Get-PlannerProp($o, [string]$name) { if ($null -eq $o) { return $null }; if ($o -is [Collections.IDictionary]) { return $o[$name] }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $null } }

function Get-PlannerPlan {
    <# The plan the handler writes to, from the environment variable crdr_plannerplan: '<group id>/<plan id>', with
       '/<bucket id>' after it when tasks go to one bucket. Not configured unless both the group and the plan are given. #>
    param([AllowNull()][AllowEmptyString()][string]$Value)
    $parts = @("$Value".Split('/') | ForEach-Object { $_.Trim() })
    $group = $parts[0]; $plan = if ($parts.Count -gt 1) { $parts[1] } else { '' }; $bucket = if ($parts.Count -gt 2) { $parts[2] } else { '' }
    [pscustomobject]@{ configured = [bool]($group -and $plan); groupId = $group; planId = $plan; bucketId = $bucket }
}

function Get-PlannerStep {
    <# What the handler does for one 'assigned' decision: not_configured (nothing written; the run says why), nobody
       (no person and no task: nothing to make), create, or update. Never a second task, and never a delete. #>
    param([bool]$Configured, [AllowNull()][AllowEmptyString()][string]$AssigneeId, [AllowNull()][AllowEmptyString()][string]$TaskId)
    if (-not $Configured) { return 'not_configured' }
    if ($TaskId) { return 'update' }
    if ($AssigneeId) { 'create' } else { 'nobody' }
}

function Get-PlannerTask {
    <#
    .SYNOPSIS
        What the task carries: title (at most 255 characters), description, dueDateTime (the due day at 12:00 UTC, or
        ''), assign (the current assignee's Entra object id, or '') and unassign (the assignee before, when different).
    .PARAMETER Assessment
        The live estate's rating: effectiveImpact, affectedCount, rationale, recommendedAction, whoActs (codes) and
        fixedText; $null when the change has none.
    .PARAMETER Reviewed
        The 'Reviewed by' line as the cards show it (Get-ReviewState, or the fixed-text label).
    #>
    param([Parameter(Mandatory)]$Signal, $Assessment, [string]$Reviewed = '', $Current, $Previous, [Parameter(Mandatory)][string]$AppUrl)
    $title = "$(Get-PlannerProp $Signal 'externalId'): $(Get-PlannerProp $Signal 'title')"; if ($title.Length -gt 255) { $title = $title.Substring(0, 255) }
    $blocks = [Collections.Generic.List[string]]::new()
    if ($Assessment) {
        $action = "$(Get-PlannerProp $Assessment 'recommendedAction')".Trim(); $why = "$(Get-PlannerProp $Assessment 'rationale')".Trim()
        if ($action) { $blocks.Add($action) }
        if ($why) { $blocks.Add("Why: $why") }
        $impact = "$(Get-PlannerProp $Assessment 'effectiveImpact')"; $who = Format-WhoActs "$(Get-PlannerProp $Assessment 'whoActs')"
        # An empty rating gives 'Rated  for your estate', as the flow's own expression does.
        $shown = if ($impact) { $impact.Substring(0, 1).ToUpperInvariant() + $impact.Substring(1) } else { '' }
        $lines = @("Rated $shown for your estate, $([int](Get-PlannerProp $Assessment 'affectedCount')) affected.$(if ($who) { " Who acts: $who." })")
        if ($Reviewed) { $lines += $Reviewed }
        if (-not (Get-PlannerProp $Assessment 'fixedText')) { $lines += "The action and the reason were written by AI from your estate's facts." }
        $blocks.Add($lines -join "`n")
    }
    $links = @("Open in Change Radar: $AppUrl&pagetype=entityrecord&etn=crdr_signal&id=$(Get-PlannerProp $Signal 'id')")
    if ("$(Get-PlannerProp $Signal 'url')") { $links += "Source: $(Get-PlannerProp $Signal 'url')" }
    $blocks.Add($links -join "`n")
    $blocks.Add("Made by Change Radar's `"$script:PlannerHandler`" handler. Change who it is assigned to, or its date, in Change Radar: this task follows.")
    $now = "$(Get-PlannerProp $Current 'assigneeId')"; $was = "$(Get-PlannerProp $Previous 'assigneeId')"; $due = "$(Get-PlannerProp $Current 'dueBy')"
    [pscustomobject]@{ title = $title; description = ($blocks -join "`n`n")
        dueDateTime = $(if ($due) { "$($due.Substring(0, 10))T12:00:00Z" } else { '' })
        assign = $now; unassign = $(if ($was -and $was -ine $now) { $was } else { '' }) }
}

function Get-PlannerLine {
    <# What the Radar page says about Planner: 'side' beside an assigned item, 'dialog' in the review dialog. HandlerOn is
       whether the handler's subscription is enabled; $null when the page couldn't read it, and then it says nothing. #>
    param([AllowNull()]$HandlerOn, [AllowNull()][AllowEmptyString()][string]$TaskId, [bool]$Assigned)
    $name = "the `"$script:PlannerHandler`" handler"
    $side = if ($TaskId) { if ($false -eq $HandlerOn) { 'Task made; the handler is now off, so it is no longer updated' } else { 'Task made' } }
    elseif ($null -eq $HandlerOn -or -not $Assigned) { '' }
    elseif ($HandlerOn) { 'No task yet' } else { 'No task: the handler is off' }
    $dialog = if ($null -eq $HandlerOn) { '' }
    elseif (-not $HandlerOn) { if ($TaskId) { "Planner: this change has a task, but $name is off, so the task is no longer updated. An Admin can switch it on." } else { "Planner: $name is off in this install, so no task is made. An Admin can switch it on." } }
    elseif ($TaskId) { 'Planner: this change has a task. Changing the person or the date updates it.' }
    else { "Planner: a task is made for the person you assign, in your organisation's plan." }
    [pscustomobject]@{ side = $side; dialog = $dialog }
}

Export-ModuleMember -Function Get-HandlerName, Get-HandlerPlan, Get-PlannerPlan, Get-PlannerStep, Get-PlannerTask, Get-PlannerLine
