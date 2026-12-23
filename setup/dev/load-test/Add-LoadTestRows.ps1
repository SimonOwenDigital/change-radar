#Requires -Version 7.0
<#
.SYNOPSIS
    Writes the rest of a first load's rows straight into pp-lab, so the nights after it can be tested (ADR 0040, section 7).
    Shows its plan and changes nothing unless given -Apply.
.DESCRIPTION
    A first load of 10,000 items with the usual limit saves 1,000 a night, so the nights after it would need nine more nights
    of the flow's actions first. This script works out in memory the rows a complete first load leaves (LoadTestMemory.psm1),
    and writes the missing ones with their facets, one request for each item, as the test's own synthetic rows. It uses no
    flow actions, only Dataverse requests: about one for each item written.

    It runs only after a complete first load of the same number of items, with nothing changed, gone, cut or made large, and
    first compares every row that night saved with its own, column by column and facet by facet. If any differ it stops,
    because then the rows it would write might not be what the flow would have written. The next night, with nothing changed,
    should then save nothing: that checks the written rows too.

    -Apply writes to the development environment: Simon is asked before that, as for a first load.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    # Requests at once. Dataverse allows a user 6,000 requests and 1,200 seconds of their running time in five minutes on each
    # web server, shared with every flow that runs as that user; each request here creates an item and about six facets.
    [ValidateRange(1, 6)][int]$Parallel = 4,
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'LoadTestEnvironment.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'LoadTestMemory.psm1') -Force
$facts = Get-LoadTestFacts; $environmentId = Connect-LoadTest $EnvironmentUrl

# The night the rows must follow.
$setting = Get-LoadTestRows "crdr_configs?`$select=crdr_value&`$filter=crdr_key eq '$($facts.NightKey)'"; if ($setting.Count -ne 1) { throw 'No night has been run, so there is no first load to finish.' }
$s = $setting[0].crdr_value | ConvertFrom-Json
if ($s.changed -or $s.gone -or $s.cutPart -or $s.operations -or $s.items -lt 1) { throw "The last night wasn't a plain first load ($($setting[0].crdr_value)). Only one of those can be finished this way." }
$run = @((Invoke-LoadTestDv "crdr_collectionruns?`$select=crdr_name,crdr_gaps&`$filter=crdr_collector eq '$($facts.Collector)'&`$orderby=crdr_startedon desc&`$top=1").value)
if (-not $run.Count) { throw 'No run has finished.' }
$said = Read-LoadTestRun $run[0].crdr_name $run[0].crdr_gaps
if ($said.status -ne 'complete') { throw "The last run wasn't complete: $($run[0].crdr_name)." }
$items = [int]$s.items
# The run must be this setting's: it read every item, and what it saved and left waiting comes to all of them (checked below).
if ($run[0].crdr_gaps -notmatch "(?:^|, |\. )read $items(?=[,.])") { throw "The last run didn't read $items items, so it wasn't the night set now: $($run[0].crdr_name)." }

# What a complete first load leaves, and what is there now.
$want = Get-LoadTestFirstLoadRows -Items $items
$assetTable = (Get-Content -Raw (Join-Path $PSScriptRoot '..' '..' '..' 'solutions' 'design' 'schema.json') -Encoding utf8 | ConvertFrom-Json -Depth 50).tables | Where-Object name -eq 'asset'
$assetColumns = @($assetTable.columns.name | ForEach-Object { "crdr_$_" })
$there = @{}; foreach ($a in (Get-LoadTestRows "crdr_assets?`$select=crdr_assetid,$($assetColumns -join ',')&`$filter=startswith(crdr_sourceid,'$($facts.Prefix)')")) { $there[$a.crdr_sourceid] = $a }
$facetsThere = @{}; foreach ($f in (Get-LoadTestRows "crdr_assetfingerprints?`$select=crdr_name,crdr_facet,crdr_value,crdr_evidence,_crdr_asset_value&`$filter=startswith(crdr_asset/crdr_sourceid,'$($facts.Prefix)')")) { $facetsThere[$f._crdr_asset_value] += @("$($f.crdr_facet)|$($f.crdr_name)|$($f.crdr_value)|$($f.crdr_evidence)") }

# Every row the flow saved must be the one worked out here, or nothing is written.
$problems = [Collections.Generic.List[string]]::new()
foreach ($id in $there.Keys) {
    if (-not $want.Contains($id)) { $problems.Add("$id isn't one of the first load's items"); continue }
    $row = [ordered]@{}; foreach ($c in $assetColumns) { $row[$c] = $there[$id].$c }
    foreach ($p in (Compare-LoadTestRow -Id $id -Body $want[$id] -Row $row -Facets @($facetsThere[$there[$id].crdr_assetid] | Where-Object { $_ }))) { $problems.Add($p) }
}
$badRows = @($problems | ForEach-Object { ($_ -split ' ')[0] } | Sort-Object -Unique).Count
$missing = @($want.Keys | Where-Object { -not $there.ContainsKey($_) })
# Every row written must be the test's own, or the removal would stop at it.
$synthetic = Get-LoadTestOption 'assetsource' 'synthetic'; $facetCount = 0; $notOwn = 0
foreach ($id in $missing) {
    $b = $want[$id] | ConvertFrom-Json -AsHashtable; $facetCount += @($b['crdr_asset_assetfingerprint_asset']).Count
    if ($b['crdr_sourceid'] -cne $id -or -not (Test-LoadTestOwn ([pscustomobject]@{ crdr_sourceid = $b['crdr_sourceid']; crdr_source = $b['crdr_source']; crdr_syntheticorg = $b['crdr_syntheticorg'] }) $synthetic)) { $notOwn++ }
}

$ai = @(Get-AiFlowStates | Where-Object on); $demo = Test-DemoDataIsOn; $flow = Get-LoadTestFlow $facts.FlowName
$stop = @(
    if ($problems.Count) { "$badRows saved row(s) differ from what this script works out, such as: $($problems[0])" }
    if (-not $there.Count) { 'the flow saved no rows, so there is nothing to compare with' }
    if ($missing.Count -ne $said.waiting -or $there.Count + $said.waiting -ne $items) { "the last run left $($said.waiting) waiting and $($there.Count) rows are there, which isn't the $items items set, with $($missing.Count) to write" }
    if ($notOwn) { "$notOwn row(s) to write wouldn't be labelled as the load test's own" }
    if ($ai) { "these flows use AI and are on: $($ai.name -join ', ')" }
    if ($demo) { 'demo data is on, so the nightly matching flow would match these items' }
    if ($flow.Count -and @(Get-LoadTestRuns $environmentId $flow[0].workflowid | Where-Object { $_.properties.status -in 'Running', 'Waiting' }).Count) { 'the test flow is running' }
)
'PLAN (pp-lab)'
"  First load:  $items items; the flow saved $($there.Count), and $($there.Count - $badRows) of those agree with this script"
"  To write:    $($missing.Count) items with $facetCount facets, in about $($missing.Count) requests"
if ($stop) { "  Can't write: $($stop -join '; ')." }
if (-not $Apply) { 'Plan only. Nothing was changed.'; return }
if ($stop) { throw "Not written: $($stop -join '; ')." }
if (-not $missing.Count) { 'Nothing to write.'; return }

$url = "$($EnvironmentUrl.TrimEnd('/'))/api/data/v9.2/crdr_assets"; $started = Get-Date; $written = 0; $failed = [Collections.Generic.List[string]]::new()
# The first item goes alone, so a request Dataverse refuses stops the script at once. Then 1,000 at a time.
$starts = @(0) + @(for ($i = 1; $i -lt $missing.Count; $i += 1000) { $i })
foreach ($i in $starts) {
    $last = if ($i -eq 0) { 0 } else { [Math]::Min($i + 999, $missing.Count - 1) }
    $token = Get-LoadTestToken   # fresh for each part, so it can't run out part way
    $part = @($missing[$i..$last] | ForEach-Object { [pscustomobject]@{ id = $_; body = $want[$_] } })
    $results = $part | ForEach-Object -ThrottleLimit $Parallel -Parallel {
        $item = $_; $h = @{ Authorization = "Bearer $($using:token)"; Accept = 'application/json'; 'OData-Version' = '4.0'; Prefer = 'return=minimal' }
        # Only throttling (429) and the server's own faults are tried again, waiting as long as Dataverse asks. Anything else fails at once.
        for ($try = 1; ; $try++) {
            $why = $null; $again = $false
            try {
                $r = Invoke-WebRequest -Method POST -Uri $using:url -Headers $h -Body ([Text.Encoding]::UTF8.GetBytes($item.body)) -ContentType 'application/json; charset=utf-8' -SkipHttpErrorCheck -TimeoutSec 120
                if ($r.StatusCode -lt 300) { ''; break }
                $why = "$($r.StatusCode) $($r.Content)"; $again = $r.StatusCode -eq 429 -or $r.StatusCode -ge 500
                $wait = 15; $asked = 0; if ($r.Headers['Retry-After'] -and [int]::TryParse("$(@($r.Headers['Retry-After'])[0])", [ref]$asked)) { $wait = $asked }
            } catch { $why = $_.Exception.Message; $again = $true; $wait = 15 }
            if (-not $again -or $try -ge 8) { "$($item.id): $why"; break }
            Start-Sleep -Seconds ([Math]::Min([Math]::Max($wait, 1), 300))
        }
    }
    foreach ($x in $results) { if ($x) { $failed.Add($x) } else { $written++ } }
    "  $written written, $($failed.Count) failed, after $([int]((Get-Date) - $started).TotalSeconds) s"
    if ($failed.Count) { break }
}
if ($failed.Count) { "FAILED ($($failed.Count)), such as: $($failed[0])"; 'Run it again to write the rest; rows already there are checked, not written twice.'; exit 1 }
"Wrote $written items in $([int]((Get-Date) - $started).TotalSeconds) s. Run the next night, with nothing changed: it should save nothing."
