#Requires -Version 7.0
<#
.SYNOPSIS
    Runs one night of the load test in pp-lab (ADR 0040, section 7). Shows its plan and changes nothing unless given -Apply.
.DESCRIPTION
    -Apply writes to the development environment, and a first load writes the items themselves: Simon is asked before that.
    It puts the test flow there if it's missing or out of date, writes the night's settings, starts the run, waits for it and
    prints what the run said. It stops if the flows that use AI are on, or if demo data is on without -ForMatching.
.PARAMETER Items
    How many items the made-up tenant has tonight. The other settings are explained in MadeUpEstate.psm1 (New-MadeUpNight).
.PARAMETER ShowLast
    Only says how the last run ended and how long it took, for one that outlasted -TimeoutMinutes. Changes nothing.
.PARAMETER MaxChanges
    The most items to save in the night, as estate_max_changes_per_run does for the real flow. 0 means no limit. It starts at
    1,000, as that setting does, so a night can't spend more of the day's flow actions than a real one by mistake.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    [int]$Items = -1,
    [int]$Changed = 0, [int]$Gone = 0, [string]$CutPart = '', [int]$CutAfter = 0, [int]$Operations = 0,
    [int]$MaxChanges = 1000,
    [int]$TimeoutMinutes = 60,
    [switch]$ForMatching,
    [switch]$ShowLast,
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'LoadTestEnvironment.psm1') -Force
$facts = Get-LoadTestFacts
function Show-Run($run) {
    $from = ([datetime]$run.properties.startTime).ToUniversalTime()
    if ($run.properties.status -in 'Running', 'Waiting') { "Run $($run.name) is still going, since $($from.ToString('yyyy-MM-dd HH:mm')) UTC."; return }
    $took = ([datetime]$run.properties.endTime).ToUniversalTime() - $from
    "Run $($run.name): $($run.properties.status) in $([Math]::Floor($took.TotalMinutes)) min $($took.Seconds) s"
    $row = @((Invoke-LoadTestDv "crdr_collectionruns?`$select=crdr_name,crdr_gaps,crdr_startedon&`$filter=crdr_collector eq '$($facts.Collector)'&`$orderby=crdr_startedon desc&`$top=1").value)
    if (-not $row.Count -or ([datetime]$row[0].crdr_startedon).ToUniversalTime() -lt $from.AddMinutes(-2)) { throw 'The run left no row of its own.' }
    $row[0].crdr_name; $row[0].crdr_gaps
}
if ($ShowLast) {
    $environmentId = Connect-LoadTest $EnvironmentUrl; $flow = Get-LoadTestFlow $facts.FlowName; if ($flow.Count -ne 1) { throw 'The test flow isn''t there.' }
    $last = @(Get-LoadTestRuns $environmentId $flow[0].workflowid) | Select-Object -First 1; if (-not $last) { throw 'It has never run.' }; Show-Run $last; return
}
if ($Items -lt 0) { throw 'Give -Items.' }
$night = New-MadeUpNight -Items $Items -Changed $Changed -Gone $Gone -CutPart $CutPart -CutAfter $CutAfter -Operations $Operations
if ($MaxChanges -lt 0) { throw 'MaxChanges can''t be less than 0.' }
& (Get-Process -Id $PID).Path -NoProfile -File (Join-Path $PSScriptRoot 'New-LoadTestFlow.ps1') -Check; if ($LASTEXITCODE) { throw 'The test flow is out of date.' }
$environmentId = Connect-LoadTest $EnvironmentUrl

function Get-Compact([string]$json) { $json | ConvertFrom-Json -Depth 100 -DateKind String | ConvertTo-Json -Depth 100 -Compress }
$clientData = Get-Compact (Get-Content -Raw (Join-Path $PSScriptRoot 'CollectEstateLoadTest.json') -Encoding utf8)
$description = ($clientData | ConvertFrom-Json -Depth 100).properties.definition.description
$flow = Get-LoadTestFlow $facts.FlowName; if ($flow.Count -gt 1) { throw "There are $($flow.Count) flows named '$($facts.FlowName)'." }
$stored = (Invoke-LoadTestDv "crdr_assets?`$select=crdr_assetid&`$filter=startswith(crdr_sourceid,'$($facts.Prefix)')&`$top=1").value.Count
$flowPlan = if (-not $flow.Count) { 'create it' } elseif ((Get-Compact $flow[0].clientdata) -cne $clientData) { 'update it' } else { 'up to date' }
$ai = @(Get-AiFlowStates | Where-Object on); $demo = Test-DemoDataIsOn
"PLAN (pp-lab)"
"  Test flow:  $flowPlan"
"  Night:      $($night | ConvertTo-Json -Compress), at most $(if ($MaxChanges) { "$MaxChanges saves" } else { 'any number of saves' })"
"  Rows now:   $(if ($stored) { 'this test has rows already' } else { 'none from this test' })"
$stop = @(
    if ($ai) { "these flows use AI and are on: $($ai.name -join ', '). Switch them off with Set-AiFlows.ps1" }
    if ($demo -and -not $ForMatching) { 'demo data is on, so the nightly matching flow would match these items. Switch demo_data off, or use -ForMatching' }
    if ($flow.Count -and @(Get-LoadTestRuns $environmentId $flow[0].workflowid | Where-Object { $_.properties.status -in 'Running', 'Waiting' }).Count) { 'the test flow is running already' }
)
if ($stop) { "  Can't run:  $($stop -join '; ')." }
if (-not $Apply) { 'Plan only. Nothing was changed.'; return }
if ($stop) { throw "Not started: $($stop -join '; ')." }

if ($flowPlan -ne 'up to date') {
    if ($flow.Count) {
        $id = $flow[0].workflowid
        if ($flow[0].statecode -eq 1) { [void](Invoke-LoadTestDv "workflows($id)" 'PATCH' @{ statecode = 0; statuscode = 1 }) }
        [void](Invoke-LoadTestDv "workflows($id)" 'PATCH' @{ clientdata = $clientData; description = $description })
    } else { $id = (Invoke-LoadTestDv 'workflows' 'POST' @{ name = $facts.FlowName; category = 5; type = 1; primaryentity = 'none'; clientdata = $clientData; description = $description }).workflowid }
} else { $id = $flow[0].workflowid }
# An environment can put new components in a preferred solution. This flow must never reach a release.
$parts = Get-LoadTestRows "solutioncomponents?`$select=solutioncomponentid&`$expand=solutionid(`$select=uniquename)&`$filter=objectid eq $id"; $in = Get-ShippedSolutions @($parts | ForEach-Object { $_.solutionid.uniquename })
if ($in) { [void](Invoke-LoadTestDv "workflows($id)" 'PATCH' @{ statecode = 0; statuscode = 1 }); throw "The test flow is in $($in -join ', '), which ships. It's switched off. Take it out of there before going on." }
foreach ($c in @($facts.NightKey, ($night | ConvertTo-Json -Compress)), @($facts.MaxKey, "$MaxChanges")) { [void](Invoke-LoadTestDv "crdr_configs(crdr_key='$($c[0])')" 'PATCH' @{ crdr_value = $c[1]; crdr_description = 'Load test (ADR 0040, section 7). Remove-LoadTest.ps1 takes it away.' }) }
[void](Invoke-LoadTestDv "workflows($id)" 'PATCH' @{ statecode = 1; statuscode = 2 })

$before = @(Get-LoadTestRuns $environmentId $id | ForEach-Object name); Start-LoadTestRun $environmentId $id
$run = $null; $deadline = (Get-Date).AddMinutes($TimeoutMinutes)
while ((Get-Date) -lt $deadline) {
    Start-Sleep 15; $run = @(Get-LoadTestRuns $environmentId $id | Where-Object { $_.name -notin $before }) | Select-Object -First 1
    if ($run -and $run.properties.status -notin 'Running', 'Waiting') { break }
}
if (-not $run) { throw 'The run did not appear.' }
if ($run.properties.status -in 'Running', 'Waiting') { Show-Run $run; 'Ask again later with -ShowLast.'; exit 2 }
Show-Run $run
'Check the rows next with Test-LoadTestRows.ps1.'
