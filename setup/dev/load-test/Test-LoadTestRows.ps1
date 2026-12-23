#Requires -Version 7.0
<#
.SYNOPSIS
    Checks every row the load test's last night left in pp-lab against the engine's answers (ADR 0040, section 7). Read-only.
    Exit code 1 if anything is wrong.
.DESCRIPTION
    Works the night's items out again in PowerShell from the setting the run used, and compares each with its row and its
    facets: its name, type, modified date and facets, that it has a saved copy, and whether it's marked as gone. It doesn't check
    owners, environment details, evidence or the dates themselves; the tests in memory do. What the run said it left for another
    night must be undone, and nothing else.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$EnvironmentUrl)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..' '..' '..' 'engine' 'ChangeRadar.Matching.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'LoadTestEnvironment.psm1') -Force
$facts = Get-LoadTestFacts; [void](Connect-LoadTest $EnvironmentUrl)
$setting = Get-LoadTestRows "crdr_configs?`$select=crdr_value&`$filter=crdr_key eq '$($facts.NightKey)'"; if ($setting.Count -ne 1) { throw 'No night has been run.' }
$s = $setting[0].crdr_value | ConvertFrom-Json
$night = New-MadeUpNight -Items $s.items -Changed $s.changed -Gone $s.gone -CutPart $s.cutPart -CutAfter $s.cutAfter -Operations $s.operations
$run = @((Invoke-LoadTestDv "crdr_collectionruns?`$select=crdr_name,crdr_gaps&`$filter=crdr_collector eq '$($facts.Collector)'&`$orderby=crdr_startedon desc&`$top=1").value); if (-not $run.Count) { throw 'No run has finished.' }
"Last run: $($run[0].crdr_name)"
$said = Read-LoadTestRun $run[0].crdr_name $run[0].crdr_gaps; $complete = $said.status -eq 'complete'
if ($said.status -eq 'failed') { 'The run failed, so there is nothing to check.'; exit 1 }

$facets = @{}
foreach ($f in (Get-LoadTestRows "crdr_assetfingerprints?`$select=crdr_name,_crdr_asset_value&`$filter=startswith(crdr_asset/crdr_sourceid,'$($facts.Prefix)')")) { if (-not $facets.ContainsKey($f._crdr_asset_value)) { $facets[$f._crdr_asset_value] = [Collections.Generic.List[string]]::new() }; $facets[$f._crdr_asset_value].Add($f.crdr_name) }
# The saved copies are long, so only which rows have none is asked for.
$noCopy = [Collections.Generic.HashSet[string]]::new(); foreach ($a in (Get-LoadTestRows "crdr_assets?`$select=crdr_assetid&`$filter=startswith(crdr_sourceid,'$($facts.Prefix)') and crdr_collectedkey eq null")) { [void]$noCopy.Add($a.crdr_assetid) }
$rows = @{}; $wrongLabel = 0
$synthetic = [array]::IndexOf(@((Get-Content -Raw (Join-Path $PSScriptRoot '..' '..' '..' 'solutions' 'design' 'schema.json') | ConvertFrom-Json -Depth 50).choices.assetsource), 'synthetic')
foreach ($a in (Get-LoadTestRows "crdr_assets?`$select=crdr_assetid,crdr_sourceid,crdr_name,crdr_resourcetype,crdr_lastmodified,crdr_gonesince,crdr_source,crdr_syntheticorg&`$filter=startswith(crdr_sourceid,'$($facts.Prefix)')")) {
    if ($rows.ContainsKey($a.crdr_sourceid)) { throw "Two rows for $($a.crdr_sourceid)." }
    if (($a.crdr_source % 10000) -ne $synthetic -or $a.crdr_syntheticorg -cne $facts.Organisation) { $wrongLabel++ }
    $rows[$a.crdr_sourceid] = [pscustomobject]@{ name = $a.crdr_name; type = $a.crdr_resourcetype; changed = $a.crdr_lastmodified; copied = -not $noCopy.Contains($a.crdr_assetid); gone = [bool]$a.crdr_gonesince; facets = @($facets[$a.crdr_assetid]) }
}
$c = Compare-MadeUpRows -Rows $rows -Night $night -Context (Import-MatchingContext) -Waiting $said.waiting -GoneWaiting $said.goneWaiting
"$($rows.Count) rows: $($c.right) right, $($c.undone) not saved as they are tonight, $($c.gone) marked as gone, $($c.goneUndone) no longer there but not marked$(if (-not $complete) { ' (the run wasn''t complete, so the two counts of what''s undone aren''t checked)' })"
$problems = @($c.problems) + @(if ($wrongLabel) { "$wrongLabel row(s) aren't labelled synthetic under '$($facts.Organisation)'" })
if ($problems) { "WRONG ($($problems.Count)):"; $problems | Select-Object -First 20 | ForEach-Object { "  $_" }; exit 1 }
if ($complete) { 'Every row agrees with the engine.' } else { 'No problem found, but the run wasn''t complete, and a wrong row can be among those counted as not saved: judge the counts above by hand.' }
