#Requires -Version 7.0
<#
.SYNOPSIS
    Takes the load test out of pp-lab: its rows, its settings, its run rows and its flow (ADR 0040, section 7). Shows its plan
    and changes nothing unless given -Apply.
.DESCRIPTION
    Deletes events and exposures on the test's items first, as those outlive an item, then the items (their facets go with
    them). Each row is checked again here before it's deleted: synthetic, under 'load-test', with the test's own kind of id. One
    that fails is never deleted, and stops the script. Safe to run again if it's interrupted. It won't start while matching is
    running or demo data is on: matching could then add an exposure just before its item goes, and nothing could find it again.

    The rows go in rounds, so that one slow request can't stop the run (MadeUpEstate.psm1, Get-LoadTestRemovalFacts, gives the
    numbers and why). A round reads what's left, checks it, and sends up to 600 of it, 20 rows to a request and six requests
    at once. A request is sent once, and one that fails, or doesn't answer within two minutes, is left: the next round reads
    what's left again and so tries its rows again. A slow or refused request never stops the script; five rounds in a row in
    which nothing goes do. So do the checks it always made: a row that isn't the test's own, a read that fails, and demo
    data or matching starting part-way (looked for before every round).
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$EnvironmentUrl, [switch]$Apply)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'LoadTestEnvironment.psm1') -Force
$facts = Get-LoadTestFacts; $environmentId = Connect-LoadTest $EnvironmentUrl
$schema = Get-Content -Raw (Join-Path $PSScriptRoot '..' '..' '..' 'solutions' 'design' 'schema.json') | ConvertFrom-Json -Depth 50
$synthetic = [int]"$($schema.publisher.optionValuePrefix)0000" + [array]::IndexOf(@($schema.choices.assetsource), 'synthetic')
$url = $EnvironmentUrl.TrimEnd('/')

# Each kind of row, read with the asset it belongs to, so every one can be checked here.
$own = 'crdr_sourceid,crdr_source,crdr_syntheticorg'
$kinds = @(
    [pscustomobject]@{ what = 'events on its exposures'; set = 'crdr_events'; key = 'crdr_eventid'; asset = { param($r) $r.crdr_exposure.crdr_asset }
        query = "crdr_events?`$select=crdr_eventid&`$expand=crdr_exposure(`$select=crdr_exposureid;`$expand=crdr_asset(`$select=$own))&`$filter=startswith(crdr_exposure/crdr_asset/crdr_sourceid,'$($facts.Prefix)')" }
    [pscustomobject]@{ what = 'events on its items'; set = 'crdr_events'; key = 'crdr_eventid'; asset = { param($r) $r.crdr_asset }
        query = "crdr_events?`$select=crdr_eventid&`$expand=crdr_asset(`$select=$own)&`$filter=startswith(crdr_asset/crdr_sourceid,'$($facts.Prefix)')" }
    [pscustomobject]@{ what = 'exposures of its items'; set = 'crdr_exposures'; key = 'crdr_exposureid'; asset = { param($r) $r.crdr_asset }
        query = "crdr_exposures?`$select=crdr_exposureid&`$expand=crdr_asset(`$select=$own)&`$filter=startswith(crdr_asset/crdr_sourceid,'$($facts.Prefix)')" }
    [pscustomobject]@{ what = 'items, with their facets'; set = 'crdr_assets'; key = 'crdr_assetid'; asset = { param($r) $r }
        query = "crdr_assets?`$select=crdr_assetid,$own&`$filter=startswith(crdr_sourceid,'$($facts.Prefix)')" }
)
function Assert-Own($asset) {
    if (-not (Test-LoadTestOwn $asset $synthetic)) { throw "Stopping: a row that isn't the load test's own matched ($($asset.crdr_sourceid))." }
}
$flow = Get-LoadTestFlow $facts.FlowName
$configs = Get-LoadTestRows "crdr_configs?`$select=crdr_configid,crdr_key&`$filter=crdr_key eq '$($facts.NightKey)' or crdr_key eq '$($facts.MaxKey)' or crdr_key eq '$($facts.PercentKey)'"
$runRows = Get-LoadTestRows "crdr_collectionruns?`$select=crdr_collectionrunid&`$filter=crdr_collector eq '$($facts.Collector)'"
'PLAN (pp-lab): delete'
foreach ($k in $kinds) { $r = Get-LoadTestRows $k.query; foreach ($x in $r) { Assert-Own (& $k.asset $x) }; "  $($r.Count) $($k.what)" }
"  $($configs.Count) setting(s), $($runRows.Count) run row(s), $($flow.Count) flow(s)"
foreach ($f in $flow) { if (@(Get-LoadTestRuns $environmentId $f.workflowid | Where-Object { $_.properties.status -in 'Running', 'Waiting' }).Count) { throw 'The test flow is still running and would write its rows again. Wait for it, or cancel the run.' } }
function Get-Obstacle { if (Test-DemoDataIsOn) { 'demo data is on' } elseif (Test-LoadTestFlowRunning $environmentId 'Change Radar: match exposures') { 'matching is running' } }
$obstacle = Get-Obstacle; if ($obstacle) { "  Can't remove yet: $obstacle. Switch demo_data off and wait for matching to end." }
if (-not $Apply) { 'Plan only. Nothing was changed.'; return }
if ($obstacle) { throw "Not started: $obstacle." }

$removal = Get-LoadTestRemovalFacts
# The flow first, so nothing can write while the rows go.
foreach ($f in $flow) { if ($f.statecode -eq 1) { [void](Invoke-LoadTestDv "workflows($($f.workflowid))" 'PATCH' @{ statecode = 0; statuscode = 1 }) }; [void](Invoke-LoadTestDv "workflows($($f.workflowid))" 'DELETE') }
foreach ($k in $kinds) {
    $done = 0; $idle = 0
    while ($true) {
        $obstacle = Get-Obstacle; if ($obstacle) { throw "Stopped at the $($k.what): $obstacle. Run this again once that has ended." }
        # A round: read what's left, check all of it, and send part of it in small requests. A request that fails or doesn't
        # answer in time doesn't stop the run: the next round reads what's left again, so its rows are simply tried again.
        $r = Get-LoadTestRows $k.query 1; if (-not $r.Count) { break }
        foreach ($x in $r) { Assert-Own (& $k.asset $x) }
        $ids = @($r | Select-Object -First $removal.RoundSize | ForEach-Object { $_.($k.key) }); $token = Get-LoadTestToken
        $requests = @(Split-LoadTestRemoval -Ids $ids -Size $removal.RequestSize)
        $answers = @($requests | ForEach-Object -ThrottleLimit $removal.AtOnce -Parallel {
                $sent = @($_); $mark = "batch_$([guid]::NewGuid())"
                $body = (@(foreach ($id in $sent) { "--$mark`r`nContent-Type: application/http`r`nContent-Transfer-Encoding: binary`r`n`r`nDELETE $($using:url)/api/data/v9.2/$(($using:k).set)($id) HTTP/1.1`r`n`r`n" }) -join '') + "--$mark--`r`n"
                try {
                    $answer = Invoke-WebRequest -Method POST -Uri "$($using:url)/api/data/v9.2/`$batch" -Body $body -ContentType "multipart/mixed; boundary=$mark" -TimeoutSec ($using:removal).TimeoutSec -Headers @{ Authorization = "Bearer $($using:token)"; 'OData-Version' = '4.0'; Prefer = 'odata.continue-on-error' }
                    [pscustomobject]@{ sent = $sent.Count; text = $(if ($answer.Content -is [byte[]]) { [Text.Encoding]::UTF8.GetString($answer.Content) } else { "$($answer.Content)" }); failure = '' }
                } catch { [pscustomobject]@{ sent = $sent.Count; text = ''; failure = "$($_.Exception.Message)" } }
            })
        $gone = 0; $left = 0
        foreach ($a in $answers) { $n = Read-LoadTestRemovalAnswer -Text $a.text -Sent $a.sent; $gone += $n.deleted + $n.goneAlready; $left += $n.left }
        $failures = @($answers | Where-Object failure); $done += $gone
        Write-Host "  $done $($k.what) gone$(if ($left) { "; $left left for another try$(if ($failures) { " ($($failures.Count) request(s) failed or didn't answer within $($removal.TimeoutSec) seconds)" })" })"
        $step = Get-LoadTestRemovalStep -Progress $gone -Idle $idle -Left $left; $idle = $step.idle
        if ($step.stop) { throw "$($ids.Count) or more of the $($k.what) can't be deleted: nothing went in $idle rounds in a row.$(if ($failures) { " The last failure: $($failures[-1].failure)" }) Running this again is safe: it deletes only what it still finds." }
        if ($step.waitSec) { Start-Sleep $step.waitSec }
    }
}
foreach ($c in $configs) { [void](Invoke-LoadTestDv "crdr_configs($($c.crdr_configid))" 'DELETE') }
foreach ($c in $runRows) { [void](Invoke-LoadTestDv "crdr_collectionruns($($c.crdr_collectionrunid))" 'DELETE') }
$lost = Get-LoadTestRows "crdr_exposures?`$select=crdr_exposureid&`$filter=crdr_source eq $synthetic and _crdr_asset_value eq null and _crdr_tenantsetting_value eq null"
if ($lost.Count) { Write-Warning "$($lost.Count) synthetic exposure(s) have neither an item nor a setting. This script can't tell whose they are, so it left them. Look at them before switching the AI flows on." }
'Removed. If matching was measured, run the matching flow once more to settle the counts, then switch demo_data back and the AI flows on (Set-AiFlows.ps1).'
