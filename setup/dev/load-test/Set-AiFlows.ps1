#Requires -Version 7.0
<#
.SYNOPSIS
    Switches pp-lab's two flows that use AI (fingerprints and ratings) off for the load test, and on again afterwards
    (ADR 0040, section 7). Shows its plan and changes nothing unless given -Apply.
.DESCRIPTION
    It won't switch them on while the load test's items are there and demo data is on, as they would then rate made-up items.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$EnvironmentUrl, [Parameter(Mandatory)][ValidateSet('On', 'Off')][string]$State, [switch]$Apply)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'LoadTestEnvironment.psm1') -Force
$facts = Get-LoadTestFacts; [void](Connect-LoadTest $EnvironmentUrl)
$flows = @(Get-AiFlowStates); $todo = @($flows | Where-Object { $_.on -ne ($State -eq 'On') })
'PLAN (pp-lab)'; foreach ($f in $flows) { "  $($f.name): $(if ($f.on) { 'on' } else { 'off' })$(if ($f -in $todo) { ", to be switched $($State.ToLowerInvariant())" })" }
if ($State -eq 'On' -and (Test-DemoDataIsOn) -and (Invoke-LoadTestDv "crdr_assets?`$select=crdr_assetid&`$filter=startswith(crdr_sourceid,'$($facts.Prefix)')&`$top=1").value.Count) { throw 'The load test''s items are still there and demo data is on. Remove them, or switch demo_data off, first.' }
if (-not $Apply) { 'Plan only. Nothing was changed.'; return }
foreach ($f in $todo) { [void](Invoke-LoadTestDv "workflows($($f.id))" 'PATCH' $(if ($State -eq 'On') { @{ statecode = 1; statuscode = 2 } } else { @{ statecode = 0; statuscode = 1 } })) }
foreach ($f in Get-AiFlowStates) { "  now $($f.name): $(if ($f.on) { 'on' } else { 'off' })"; if ($f.on -ne ($State -eq 'On')) { throw "$($f.name) didn't switch." } }
