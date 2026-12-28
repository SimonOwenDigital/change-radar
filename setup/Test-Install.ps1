#Requires -Version 7.0
<#
.SYNOPSIS
    Checks a Change Radar install in one read-only run (install.md step 9; ADR 0022). Writes nothing.
.DESCRIPTION
    Run it after the first night's collection. Each check reports PASS, WARN or FAIL with what to do about it:
      solution     ChangeRadarCore is installed (managed in a real install)
      flows        every core flow is on
      handlers     each handler installed (ChangeRadarHandlers), on or off, with its flow and subscriptions agreeing;
                   no runs left queued for a handler that isn't on (ADR 0023)
      connections  every connection reference is bound (Teams, Outlook and Planner only while a handler that uses them is
                   on; Ask Change Radar's own is reported for information)
      variables    the three environment variables have values; the Planner plan (crdr_plannerplan) fails only
                   when it is not set while the Create-Planner-Task handler is on (ADR 0042)
      settings     every seed setting exists; an alert destination and app_url are set; credit caps aren't 0
      seed data    vocabulary, rules and subscriptions are loaded; at least one feed is on
      collection   each collector ran successfully within -Hours (default 36), with its access tier; warns about an
                   INCOMPLETE estate run, rating without the night's matching, items the estate inventory couldn't
                   save, and a number waiting that has grown every night for a week (ADR 0040)
      sources      the Check sources flow has run and hasn't paused, and no source has stopped (ADR 0039)
      signals      signals and accepted fingerprints exist
      reader       the reader's application user exists, is enabled and holds only Change Radar Reader; that role
                   reads every Change Radar table but the decision log (ADR 0033) and has no unmanaged layer over it
                   (install test finding 6)
      roles        Change Radar User, Change Radar Admin and Change Radar Viewer exist; Viewer reads every table and
                   changes none; no Change Radar role can change or delete a decision (ADR 0033)
      decisions    every exposure's status agrees with its newest decision in the decision log (ADR 0033)
      auditing     the decision log and exposure status are set to be audited; whether the environment's own auditing
                   is on, and for how long it keeps its log, for information (ADR 0033)
      alerts       no run of a handler that's on failed in the last 7 days since the alert settings were last changed
      status       demo data and catch-up, for information
    Exit code 1 if anything FAILs. Runs as the signed-in user (Connect-AzAccount) with System Administrator or
    Change Radar Admin plus read on solutions, flows and users.
.EXAMPLE
    ./setup/Test-Install.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>'
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    [Parameter(Mandatory)][string]$ExpectedEnvironmentName,
    [string]$SolutionUniqueName = 'ChangeRadarCore',
    [ValidateRange(1, 720)][int]$Hours = 36
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$root = Join-Path $PSScriptRoot '..'
Import-Module (Join-Path $root 'engine' 'ChangeRadar.Config.psm1') -Force
Import-Module (Join-Path $root 'engine' 'ChangeRadar.Handlers.psm1') -Force
Import-Module (Join-Path $root 'engine' 'ChangeRadar.Decisions.psm1') -Force
Import-Module (Join-Path $root 'engine' 'ChangeRadar.Estate.psm1') -Force
Import-Module Az.Accounts -ErrorAction Stop
$EnvironmentUrl = $EnvironmentUrl.TrimEnd('/'); $dv = "$EnvironmentUrl/api/data/v9.2"
function Get-Hdr { @{ Authorization = "Bearer $(ConvertFrom-SecureString (Get-AzAccessToken -ResourceUrl $EnvironmentUrl -AsSecureString).Token -AsPlainText)"; Accept = 'application/json'; 'OData-Version' = '4.0'; Prefer = 'odata.maxpagesize=5000,odata.include-annotations="OData.Community.Display.V1.FormattedValue"' } }
$hdr = Get-Hdr
function Get-All([string]$Query) {
    $out = [Collections.Generic.List[object]]::new(); $next = "$dv/$Query"
    while ($next) { $r = Invoke-RestMethod -Headers $hdr -Uri $next; foreach ($v in $r.value) { $out.Add($v) }; $next = $r.PSObject.Properties['@odata.nextLink']?.Value }
    $out.ToArray()
}
$fv = '@OData.Community.Display.V1.FormattedValue'
$org = Invoke-RestMethod -Headers $hdr -Uri "$dv/RetrieveCurrentOrganization(AccessType=Microsoft.Dynamics.CRM.EndpointAccessType'Default')"
if ($org.Detail.FriendlyName -ne $ExpectedEnvironmentName) { throw "Environment is '$($org.Detail.FriendlyName)', expected '$ExpectedEnvironmentName'." }

$results = [Collections.Generic.List[object]]::new()
function Add-Check([string]$Area, [string]$Check, [ValidateSet('PASS', 'WARN', 'FAIL', 'INFO')][string]$Result, [string]$Detail, [string]$Fix = '') {
    $results.Add([pscustomobject]@{ Result = $Result; Area = $Area; Check = $Check; Detail = $Detail; Fix = $Fix })
}
$schema = Get-Content -Raw (Join-Path $root 'solutions' 'design' 'schema.json') | ConvertFrom-Json
$tables = @($schema.tables.name | ForEach-Object { "crdr_$_" })
$since = [datetime]::UtcNow.AddHours(-$Hours)

# Solution
$sol = @(Get-All "solutions?`$select=solutionid,uniquename,version,ismanaged&`$filter=uniquename eq '$SolutionUniqueName'")
if (-not $sol) { Add-Check 'solution' $SolutionUniqueName 'FAIL' 'not installed' 'Import it (install.md step 3).'; $results | Format-Table -AutoSize -Wrap | Out-String -Width 220; exit 1 }
$sol = $sol[0]
Add-Check 'solution' $SolutionUniqueName $(if ($sol.ismanaged) { 'PASS' } else { 'INFO' }) "version $($sol.version), $(if ($sol.ismanaged) { 'managed' } else { 'unmanaged (a dev environment)' })"

# Flows (Core): every one on. Handler flows (ADR 0023) are checked under handlers, whichever solution holds them.
$flowIds = @((Get-All "solutioncomponents?`$select=objectid&`$filter=_solutionid_value eq $($sol.solutionid) and componenttype eq 29") | ForEach-Object objectid)
$flows = @(Get-All "workflows?`$select=workflowid,name,statecode&`$filter=category eq 5" | Where-Object { $flowIds -contains $_.workflowid -and -not (Get-HandlerName $_.name) })
$off = @($flows | Where-Object { $_.statecode -ne 1 })
if ($off) { Add-Check 'flows' 'switched on' 'FAIL' "$($off.Count) of $($flows.Count) off: $(($off.name) -join '; ')" 'Turn them on (Power Automate, Solutions, ChangeRadarCore), after the connections are bound.' }
else { Add-Check 'flows' 'switched on' 'PASS' "$(@($flows | Where-Object statecode -eq 1).Count) of $($flows.Count) on" }

# Handlers (ADR 0023): installed, on or off, and whole (flow and subscriptions agree)
$hFlows = @(Get-All "workflows?`$select=workflowid,name,statecode&`$filter=startswith(name,'Change Radar handler: ') and category eq 5")
$hSubs = @(Get-All 'crdr_subscriptions?$select=crdr_name,crdr_handler,crdr_enabled')
$handlersOn = @()
if (-not $hFlows) { Add-Check 'handlers' 'installed' 'INFO' 'none: no alerts are sent' 'Import ChangeRadarHandlers, then setup/Set-Handlers.ps1 -On Notify-Teams,Digest-Weekly (install.md step 6).' }
foreach ($hf in $hFlows | Sort-Object name) {
    $n = Get-HandlerName $hf.name; $mine = @($hSubs | Where-Object { "$($_.crdr_handler)" -ieq $n }); $en = @($mine | Where-Object crdr_enabled).Count
    $flowOn = $hf.statecode -eq 1
    if ($flowOn) { $handlersOn += $n }
    $state = "flow $(if ($flowOn) { 'on' } else { 'off' }), subscriptions $en of $($mine.Count) enabled"
    if ($flowOn -and $mine.Count -and -not $en) { Add-Check 'handlers' $n 'WARN' "$($state): on, but nothing is routed to it" "setup/Set-Handlers.ps1 -On $n" }
    elseif (-not $flowOn -and $en) { Add-Check 'handlers' $n 'WARN' "$($state): events are queued for it but nothing runs" "setup/Set-Handlers.ps1 -On $n, or -Off $n" }
    else { Add-Check 'handlers' $n $(if ($flowOn) { 'PASS' } else { 'INFO' }) $state }
}
# Runs queued over a day for a handler that isn't running (digests legitimately hold runs until their day, while on).
$stale = @(Get-All "crdr_handlerruns?`$select=crdr_name&`$filter=crdr_outcome eq $([int]"$($schema.publisher.optionValuePrefix)0003") and createdon lt $([datetime]::UtcNow.AddDays(-1).ToString('yyyy-MM-ddTHH:mm:ssZ'))") | Where-Object { $handlersOn -notcontains (($_.crdr_name -split ' \| ')[0]) }
if ($stale) { Add-Check 'handlers' 'queued runs' 'WARN' "$($stale.Count) queued over a day for handlers that aren't on: $((@($stale | ForEach-Object { ($_.crdr_name -split ' \| ')[0] }) | Sort-Object -Unique) -join ', ')" 'Turn the handler on, or off with setup/Set-Handlers.ps1 -Off (which disables its subscriptions).' }

# Connection references: Teams and Outlook matter only while a handler that uses them is on
$refs = @(Get-All "connectionreferences?`$select=connectionreferencelogicalname,connectionid&`$filter=startswith(connectionreferencelogicalname,'crdr_')")
$needs = @{ crdr_teams = @('Notify-Teams', 'Digest-Weekly'); crdr_outlook = @('Notify-Email', 'Digest-Email'); crdr_planner = @('Create-Planner-Task') }
foreach ($r in $refs) {
    $users = @($needs[$r.connectionreferencelogicalname] | Where-Object { $_ -and $handlersOn -contains $_ })
    $optional = $needs.ContainsKey($r.connectionreferencelogicalname) -and -not $users
    if ($r.connectionid) { Add-Check 'connections' $r.connectionreferencelogicalname 'PASS' 'bound' }
    elseif ($optional) { Add-Check 'connections' $r.connectionreferencelogicalname 'INFO' "not bound; needed only for $($needs[$r.connectionreferencelogicalname] -join ' and ')" }
    # Ask Change Radar's own reference: its Dataverse tool runs as the person asking (mode Invoker in the agent's source;
    # docs/governance/permissions-and-data.md), and the solution imports without a connection for it, so an empty one
    # isn't a failed install. That the agent answers with it empty hasn't been shown yet (install test run 7, finding 7).
    elseif ($r.connectionreferencelogicalname -like 'crdr_AskChangeRadar.*') { Add-Check 'connections' $r.connectionreferencelogicalname 'INFO' 'not bound; Ask Change Radar''s Dataverse tool runs as the person asking. Not yet shown in a clean install: ask it a question to check' }
    else { Add-Check 'connections' $r.connectionreferencelogicalname 'FAIL' "not bound$(if ($users) { "; $($users -join ', ') on" })" 'Create the connection and set it on the reference (install.md step 3.1).' }
}

# Environment variables
foreach ($d in @(Get-All "environmentvariabledefinitions?`$select=schemaname,defaultvalue&`$filter=startswith(schemaname,'crdr_')&`$expand=environmentvariabledefinition_environmentvariablevalue(`$select=value)")) {
    $val = @($d.environmentvariabledefinition_environmentvariablevalue | Where-Object { $_.value })
    # ADR 0042: the Planner plan ships with the default 'not set', which names no plan, and matters only while the
    # Create-Planner-Task handler is on. Its value must be '<group id>/<plan id>', with '/<bucket id>' after it for
    # one bucket.
    if ($d.schemaname -eq 'crdr_plannerplan') {
        $plan = Get-PlannerPlan "$(if ($val) { $val[0].value } else { $d.defaultvalue })"; $plannerOn = $handlersOn -contains 'Create-Planner-Task'
        if ($plan.configured) { Add-Check 'variables' $d.schemaname 'PASS' 'names a group and a plan' }
        elseif ($plannerOn) { Add-Check 'variables' $d.schemaname 'FAIL' 'Create-Planner-Task is on, but no plan is set: it makes no task and its runs fail' 'Set crdr_plannerplan to <group id>/<plan id> (permissions and data, section on handlers), or turn the handler off with setup/Set-Handlers.ps1 -Off Create-Planner-Task.' }
        else { Add-Check 'variables' $d.schemaname 'INFO' 'not set; needed only for Create-Planner-Task' }
        continue
    }
    if ($val -or $d.defaultvalue) { Add-Check 'variables' $d.schemaname 'PASS' 'has a value' }
    else { Add-Check 'variables' $d.schemaname 'FAIL' 'no value' 'Set it in deploymentSettings.json and re-import, or in the solution (install.md step 3.2).' }
}

# Settings
$cfg = @{}; $alertSetAt = [datetime]::MinValue
foreach ($c in (Get-All 'crdr_configs?$select=crdr_key,crdr_value,modifiedon')) {
    $cfg[$c.crdr_key] = "$($c.crdr_value)"
    if ($c.crdr_key -in 'alert_recipient', 'alert_destinations' -and $c.crdr_value -and ([datetime]$c.modifiedon).ToUniversalTime() -gt $alertSetAt) { $alertSetAt = ([datetime]$c.modifiedon).ToUniversalTime() }
}
$seedKeys = @(Import-Csv (Join-Path $root 'seed' 'config.csv') | ForEach-Object key)
$missing = @($seedKeys | Where-Object { -not $cfg.ContainsKey($_) })
if ($missing) { Add-Check 'settings' 'all present' 'WARN' "missing: $($missing -join ', ') (the flows use the seed default)" 'Run setup/Import-Config.ps1 -Apply.' }
else { Add-Check 'settings' 'all present' 'PASS' "$($seedKeys.Count) settings" }
if ($cfg['alert_recipient'] -or $cfg['alert_destinations']) { Add-Check 'settings' 'alert destination' 'PASS' 'set (value not shown)' }
elseif (-not $handlersOn) { Add-Check 'settings' 'alert destination' 'INFO' 'not set; not needed until a handler is on (ADR 0023)' }
else { Add-Check 'settings' 'alert destination' 'FAIL' "neither alert_recipient nor alert_destinations is set, and $($handlersOn -join ', ') on: alerts fail" 'setup/Import-Config.ps1 -AlertRecipient or -AlertDestinations.' }
if ($cfg['app_url']) { Add-Check 'settings' 'app_url' 'PASS' 'set' } else { Add-Check 'settings' 'app_url' 'WARN' 'not set: card links won''t open the app' 'Run setup/Import-Config.ps1 -Apply (it works it out).' }
$zeroCaps = @('fingerprint_max_per_run', 'rating_max_per_run', 'assessment_max_per_run' | Where-Object { $cfg.ContainsKey($_) -and $cfg[$_].Trim() -in '0', '' })
if ($zeroCaps) { Add-Check 'settings' 'credit caps' 'WARN' "no cap: $($zeroCaps -join ', ')" 'Set a cap unless you mean it (requirements.md 3.1).' }
else { Add-Check 'settings' 'credit caps' 'PASS' "fingerprint $($cfg['fingerprint_max_per_run']), rating $($cfg['rating_max_per_run']), assessment $(if ($cfg.ContainsKey('assessment_max_per_run')) { $cfg['assessment_max_per_run'] } else { 'seed default' })" }

# Seed data
$vocab = @(Get-All 'crdr_facetvalues?$select=crdr_facetvalueid&$filter=crdr_active eq true').Count
$rules = @(Get-All 'crdr_rules?$select=crdr_ruleid&$filter=crdr_active eq true').Count
$subs = @(Get-All 'crdr_subscriptions?$select=crdr_subscriptionid').Count   # loaded; enabled per handler is checked under handlers (ADR 0023)
$feeds = @(Get-All 'crdr_feeds?$select=crdr_key,crdr_active')
$feedsOn = @($feeds | Where-Object crdr_active)
foreach ($x in @(@('vocabulary', $vocab), @('rules', $rules), @('subscriptions', $subs))) {
    if ($x[1]) { Add-Check 'seed data' $x[0] 'PASS' "$($x[1]) $(if ($x[0] -eq 'subscriptions') { 'loaded' } else { 'active' })" } else { Add-Check 'seed data' $x[0] 'FAIL' 'none' 'Run setup/Import-MatchingData.ps1 -Apply (install.md step 5).' }
}
if ($feedsOn) { Add-Check 'seed data' 'feeds' 'PASS' "$($feedsOn.Count) of $($feeds.Count) on" }
elseif ($feeds) { Add-Check 'seed data' 'feeds' 'WARN' "$($feeds.Count) loaded, none on: no feed signals" 'Switch on the ones you want (Operations, Feeds) or re-run setup/Import-Feeds.ps1 -UseSeedActive.' }
else { Add-Check 'seed data' 'feeds' 'WARN' 'none loaded' 'Run setup/Import-Feeds.ps1 -Apply.' }

# Collection runs
$runs = @(Get-All "crdr_collectionruns?`$select=crdr_name,crdr_collector,crdr_accesstier,crdr_gaps,createdon&`$filter=createdon ge $($since.ToString('yyyy-MM-ddTHH:mm:ssZ'))&`$orderby=createdon desc")
$expected = @('service-health', 'message-center', 'roadmap', 'estate-inventory', 'horizons', 'fingerprint', 'match', 'assess')
if ($cfg['detail_environments']) { $expected += 'dataverse-detail' }
$expected += @($feedsOn | ForEach-Object { "feed:$($_.crdr_key)" })
foreach ($c in $expected) {
    $last = @($runs | Where-Object crdr_collector -eq $c) | Select-Object -First 1
    if (-not $last) { Add-Check 'collection' $c $(if ($c -like 'feed:*') { 'WARN' } else { 'FAIL' }) "no run in the last $Hours hours" 'Check the flow''s run history (Power Automate); a first run happens at the scheduled time.' }
    elseif ($last.crdr_name -match '^INCOMPLETE ') { Add-Check 'collection' $c 'WARN' "$($last.crdr_name)" 'What changed was saved, but nothing was marked as gone. Usually right again the next night; if not, read the run''s Gaps (ADR 0040). If the name gives the safety limit, it repeats until someone acts: see troubleshooting.md, section 3.' }
    elseif ($last.crdr_name -match 'FAILED') { Add-Check 'collection' $c 'FAIL' "$($last.crdr_name)" 'Open the flow''s last run in Power Automate to see the failing step.' }
    elseif ("$($last.crdr_gaps)" -match 'collect (scope: )?(Failed|TimedOut|Cancelled|Aborted|Skipped|not run)') { Add-Check 'collection' $c 'FAIL' "$($last.crdr_name): $($last.crdr_gaps)" 'See Collection in troubleshooting.md.' }
    elseif ($c -eq 'assess' -and "$($last.crdr_gaps)" -match '^Rated without tonight''s matching') { Add-Check 'collection' $c 'WARN' "$($last.crdr_name): rated without the night's matching" 'Rating waited two hours and found no match run for the day, so new exposures are rated a night late. Matching is off, didn''t start, or ran for longer than two hours (a failed match run still records itself, and shows under match). Check the match flow''s last run in Power Automate (ADR 0040).' }
    elseif ("$($last.crdr_gaps)" -match 'page shape changed') { Add-Check 'collection' $c 'WARN' "$($last.crdr_gaps)" 'Open the page: if it moved or changed layout, fix the address or the profile (troubleshooting.md).' }
    elseif ("$($last.crdr_gaps)" -match 'address redirects to') { Add-Check 'collection' $c 'WARN' "$($last.crdr_gaps)" 'Put the new address in seed/feeds.csv and run setup/Import-Feeds.ps1 (troubleshooting.md).' }
    else { Add-Check 'collection' $c 'PASS' ("{0:yyyy-MM-dd HH:mm}, tier {1}" -f ([datetime]$last.createdon).ToUniversalTime(), $last."crdr_accesstier$fv") }
}

# Stopped sources (ADR 0039): what the Check sources flow last recorded, as the Radar page shows it above "Needs you".
# The engine's Get-StoppedLine decides, as it does for the page (ADR 0039, Consequences): which sources have stopped, in
# which order, and whether the checks themselves have paused. Only reading the table is inside the try, so that a fault in
# the engine isn't reported as a table that couldn't be read.
Import-Module (Join-Path $root 'engine' 'ChangeRadar.Sources.psm1') -Force
$status = $null
try { $status = @(Get-All 'crdr_sourcestatuses?$select=crdr_name,crdr_source,crdr_stopped,crdr_firstwatched,crdr_lastgoodrun,crdr_latesterror,crdr_lastchecked') }
catch { Add-Check 'sources' 'check sources' 'WARN' "the source status table couldn't be read: $($_.Exception.Message)" 'It arrives with 0.6: upgrade the solution, then run this again.' }
if ($null -ne $status) {
    $newest = @($status | Where-Object crdr_lastchecked | ForEach-Object { ([datetime]$_.crdr_lastchecked).ToUniversalTime() } | Sort-Object -Descending) | Select-Object -First 1
    $line = Get-StoppedLine -Now ([datetime]::UtcNow) -Rows @($status | ForEach-Object { @{ source = $_.crdr_source; name = $_.crdr_name; state = $(if ($_.crdr_stopped -eq $true) { 'stopped' } else { 'working' })
                firstWatched = $_.crdr_firstwatched; lastGoodRun = $_.crdr_lastgoodrun; latestError = $_.crdr_latesterror; lastChecked = $_.crdr_lastchecked } })
    if (-not $newest) { Add-Check 'sources' 'check sources' 'WARN' 'no check has run yet' 'The Check sources flow runs every 4 hours (02:00, 06:00 and so on, UTC). If this stays, check that the flow is on.' }
    elseif ($line.kind -eq 'unchecked') { Add-Check 'sources' 'check sources' 'FAIL' $line.text 'Switch the Check sources flow on, or open its run history in Power Automate to see the failing step.' }
    elseif ($line.kind -eq 'none') { Add-Check 'sources' 'check sources' 'PASS' ("{0} sources, none stopped; last checked {1:yyyy-MM-dd HH:mm}" -f $status.Count, $newest) }
    foreach ($s in @($line.sources)) {
        $good = if ($s.lastGoodRun) { 'last good run {0:yyyy-MM-dd HH:mm}' -f ([datetime]$s.lastGoodRun).ToUniversalTime() } else { 'no good run seen' }
        # ADR 0044 (0.6.1): a source whose latest run succeeded but read nothing (the engine's readNothing: no row in scope) has no failing step. A page read in part that gave a row in scope is listed as a latest error, as before.
        if ($s.readNothing) { Add-Check 'sources' "$($s.name)" 'FAIL' "stopped: $good. Latest run read nothing: $($s.latestError)" 'The run didn''t fail, so there''s no failing step to find: compare the page the feed reads with the feed''s profile (troubleshooting.md).' }
        else { Add-Check 'sources' "$($s.name)" 'FAIL' "stopped: $good. Latest error: $($s.latestError)" 'Open the flow''s run history in Power Automate to find the failing step (troubleshooting.md).' }
    }
}

# The estate at scale (ADR 0040): items that couldn't be saved last night, and a number waiting that keeps growing.
# One night is the newest run of each UTC day that didn't fail and whose name ends with its counts.
$estateRuns = @(Get-All "crdr_collectionruns?`$select=crdr_name,createdon&`$filter=crdr_collector eq 'estate-inventory' and createdon ge $([datetime]::UtcNow.AddDays(-9).ToString('yyyy-MM-ddTHH:mm:ssZ'))&`$orderby=createdon desc")
$estateNights = [ordered]@{}
foreach ($r in $estateRuns) {
    $ec = Get-EstateRunCounts $r.crdr_name; $day = ([datetime]$r.createdon).ToUniversalTime().ToString('yyyy-MM-dd')
    if ($ec.outcome -ne 'failed' -and $null -ne $ec.waiting -and -not $estateNights.Contains($day)) { $estateNights[$day] = $ec }
}
if ($estateNights.Count) {
    $newest = @($estateNights.Values)[0]
    if ($newest.notSaved -gt 0) { Add-Check 'collection' 'estate-inventory saves' 'WARN' "$($newest.notSaved) item(s) couldn't be saved in the last run; $($newest.saved) were" 'They are tried again the next night. If the number stays, open the flow''s last run in Power Automate to see the failing step (ADR 0040).' }
    else { Add-Check 'collection' 'estate-inventory saves' 'PASS' "none failed in the last run ($($newest.saved) saved)" }
    $waiting = @($estateNights.Values | ForEach-Object { [int]$_.waiting }); [array]::Reverse($waiting)   # oldest first
    if (Test-EstateWaitingGrowing $waiting) { Add-Check 'collection' 'estate-inventory waiting' 'WARN' "the number of items waiting has grown every night for a week: $($waiting[-8]) to $($waiting[-1])" 'More items change each night than estate_max_changes_per_run lets one night save. Raise it if your licence allows (requirements.md), or the Radar page stays behind.' }
    elseif ($newest.waiting -gt 0) { Add-Check 'collection' 'estate-inventory waiting' 'INFO' "$($newest.waiting) item(s) wait for a later night: the estate is still loading (estate_max_changes_per_run)" }
    else { Add-Check 'collection' 'estate-inventory waiting' 'PASS' 'nothing waiting' }
}

# Signals and fingerprints
$sig = @(Get-All 'crdr_signals?$select=crdr_signalid&$filter=statecode eq 0').Count
$fps = @(Get-All "crdr_signalfingerprints?`$select=crdr_signalfingerprintid&`$filter=crdr_status eq $([int]"$($schema.publisher.optionValuePrefix)0000")").Count
if ($sig) { Add-Check 'signals' 'signals' 'PASS' "$sig active" } else { Add-Check 'signals' 'signals' 'FAIL' 'none' 'The collectors haven''t written anything: check their runs.' }
if ($fps) { Add-Check 'signals' 'accepted fingerprints' 'PASS' "$fps" } else { Add-Check 'signals' 'accepted fingerprints' 'WARN' 'none yet' 'Expected after the first fingerprint run; check its run and the AI Builder or Copilot Credit capacity.' }

# Reader identity and roles
$roleRows = @(Get-All "roles?`$select=roleid,name,solutionid&`$filter=startswith(name,'Change Radar')")
$reader = $roleRows | Where-Object name -eq 'Change Radar Reader' | Select-Object -First 1
if (-not $reader) { Add-Check 'reader' 'Change Radar Reader role' 'FAIL' 'missing' 'It ships in ChangeRadarCore: re-import the solution.' }
else {
    $rp = @((Get-All "roles($($reader.roleid))/roleprivileges_association?`$select=name") | ForEach-Object name)
    # Every table but the decision log, which the reader must not read (ADR 0033 section 2).
    $readerTables = @($tables | Where-Object { $_ -ne 'crdr_decision' })
    $noRead = @($readerTables | Where-Object { $t = $_; @($rp | Where-Object { $_ -ieq "prvRead$t" }).Count -eq 0 })
    if ($noRead) { Add-Check 'reader' 'role reads every table' 'FAIL' "no read on $($noRead -join ', ')" 'Re-import a solution built after install test finding 6.' } else { Add-Check 'reader' 'role reads every table' 'PASS' "$($readerTables.Count) tables (all but the decision log)" }
    if (@($rp | Where-Object { $_ -ieq 'prvReadcrdr_decision' }).Count) { Add-Check 'reader' 'no access to the decision log' 'FAIL' 'the Reader role can read the decision log' 'Take the read privilege on Decision off the Change Radar Reader role (ADR 0033).' } else { Add-Check 'reader' 'no access to the decision log' 'PASS' 'none' }
    if ($sol.ismanaged -and $reader.solutionid -ne $sol.solutionid) { Add-Check 'reader' 'no unmanaged layer' 'WARN' 'the role has an unmanaged layer: later updates of it won''t apply' "Remove it: GET $dv/RemoveActiveCustomizations(SolutionComponentName='Role',ComponentId=$($reader.roleid))" }
    elseif ($sol.ismanaged) { Add-Check 'reader' 'no unmanaged layer' 'PASS' 'role as the solution ships it' }
    $users = @((Get-All "roles($($reader.roleid))/systemuserroles_association?`$select=fullname,applicationid,isdisabled") | Where-Object applicationid)
    if (-not $users) { Add-Check 'reader' 'application user' 'FAIL' 'no application user holds the Reader role' 'Run setup/New-ReaderIdentity.ps1 -Apply (install.md step 4).' }
    foreach ($u in $users) {
        $other = @((Get-All "systemusers($($u.systemuserid))/systemuserroles_association?`$select=name") | ForEach-Object name | Where-Object { $_ -ne 'Change Radar Reader' })
        if ($u.isdisabled) { Add-Check 'reader' 'application user' 'FAIL' "$($u.fullname) is disabled" 'Enable it (Power Platform admin centre, Application users).' }
        elseif ($other) { Add-Check 'reader' 'application user' 'WARN' "$($u.fullname) also holds: $($other -join ', ')" 'The reader should hold only Change Radar Reader (read-only).' }
        else { Add-Check 'reader' 'application user' 'PASS' "$($u.fullname): enabled, Reader role only" }
    }
}
foreach ($n in 'Change Radar User', 'Change Radar Admin', 'Change Radar Viewer') {
    if ($roleRows | Where-Object name -eq $n) { Add-Check 'roles' $n 'PASS' 'present' } else { Add-Check 'roles' $n 'FAIL' 'missing' 'It ships in ChangeRadarCore: re-import the solution.' }
}
# Change Radar Viewer (ADR 0033) reads every table and changes nothing.
$viewer = $roleRows | Where-Object name -eq 'Change Radar Viewer' | Select-Object -First 1
if ($viewer) {
    $vp = @((Get-All "roles($($viewer.roleid))/roleprivileges_association?`$select=name") | ForEach-Object name)
    $noRead = @($tables | Where-Object { $vp -notcontains "prvRead$_" })   # -notcontains ignores case
    $writes = @($vp | Where-Object { $_ -match '^prv(Write|Create|Delete|Append|AppendTo|Assign|Share)crdr_' })
    if ($noRead -or $writes) { Add-Check 'roles' 'Viewer is read only' 'FAIL' "$(if ($noRead) { "no read on $($noRead -join ', ')" }) $(if ($writes) { "holds $($writes -join ', ')" })".Trim() 'Re-import the solution; the Viewer role must read every table and change none.' }
    else { Add-Check 'roles' 'Viewer is read only' 'PASS' "reads $($tables.Count) tables, changes none" }
}

# The decision log (ADR 0033). Append-only by privilege: User and Admin create rows, and no Change Radar role changes or
# deletes them. The page writes a decision row, then the status; an exposure whose newest decision disagrees with its
# status means the second write failed, or the status was changed outside the page.
$optBase = [int]"$($schema.publisher.optionValuePrefix)0000"
$decisionPrivs = @{}
foreach ($r in @($roleRows | Where-Object { $_.name -in 'Change Radar User', 'Change Radar Admin', 'Change Radar Viewer', 'Change Radar Reader' })) {
    $decisionPrivs[$r.name] = @((Get-All "roles($($r.roleid))/roleprivileges_association?`$select=name") | ForEach-Object name | Where-Object { $_ -match '^prv[A-Za-z]+crdr_decision$' })
}
$canChange = @($decisionPrivs.Keys | Where-Object { @($decisionPrivs[$_] | Where-Object { $_ -match '^prv(Write|Delete)' }).Count } | Sort-Object)
$cantCreate = @('Change Radar User', 'Change Radar Admin' | Where-Object { $decisionPrivs.ContainsKey($_) -and @($decisionPrivs[$_] | Where-Object { $_ -match '^prvCreate' }).Count -eq 0 })
if ($canChange) { Add-Check 'roles' 'decision log is append-only' 'FAIL' "can change or delete a decision: $($canChange -join ', ')" 'Take write and delete on Decision off the role (ADR 0033: nobody holds them), or re-import the solution.' }
elseif ($cantCreate) { Add-Check 'roles' 'decision log is append-only' 'FAIL' "can't record a decision: $($cantCreate -join ', ')" 'Re-import the solution: User and Admin create decisions.' }
else { Add-Check 'roles' 'decision log is append-only' 'PASS' 'User and Admin create decisions; no Change Radar role changes or deletes one' }

$kinds = @($schema.choices.decisionkind); $statuses = @($schema.choices.exposurestatus)
$decisionRows = @(Get-All 'crdr_decisions?$select=crdr_kind,createdon,_crdr_exposure_value&$filter=_crdr_exposure_value ne null') |
    ForEach-Object { [pscustomobject]@{ kind = $kinds[[int]$_.crdr_kind - $optBase]; exposure = $_._crdr_exposure_value; createdOn = $_.createdon } }
if (-not $decisionRows) { Add-Check 'decisions' 'status agrees with the log' 'PASS' 'no exposure decisions yet' }
else {
    $decided = @($decisionRows | ForEach-Object exposure | Sort-Object -Unique)
    $exposureRows = @(Get-All 'crdr_exposures?$select=crdr_exposureid,crdr_name,crdr_status') | Where-Object { $decided -contains $_.crdr_exposureid }
    $names = @{}; foreach ($e in $exposureRows) { $names[$e.crdr_exposureid] = $e.crdr_name }
    $wrong = @(Get-DecisionMismatches -Exposures @($exposureRows | ForEach-Object { [pscustomobject]@{ id = $_.crdr_exposureid; status = $statuses[[int]$_.crdr_status - $optBase] } }) -Decisions $decisionRows)
    if ($wrong) {
        $shown = @($wrong | Select-Object -First 5 | ForEach-Object { "$($names[$_.exposure]) is $($_.status), last decided $($_.decided)" })
        Add-Check 'decisions' 'status agrees with the log' 'WARN' "$($wrong.Count) exposure(s) disagree: $($shown -join '; ')$(if ($wrong.Count -gt 5) { '; ...' })" 'Review each again on the Radar page (Keep running, Needs you, or Reopen under Obligations), so the status and the log agree.'
    }
    else { Add-Check 'decisions' 'status agrees with the log' 'PASS' "$($decided.Count) decided exposure(s)" }
}

# Auditing (ADR 0033 section 3): the second line behind the decision log. The solution sets what is audited; whether
# anything is recorded is the environment's own setting, reported for information.
try {
    $auditTable = Invoke-RestMethod -Headers $hdr -Uri "$dv/EntityDefinitions(LogicalName='crdr_decision')?`$select=IsAuditEnabled"
    $auditExposure = Invoke-RestMethod -Headers $hdr -Uri "$dv/EntityDefinitions(LogicalName='crdr_exposure')?`$select=IsAuditEnabled&`$expand=Attributes(`$select=LogicalName,IsAuditEnabled;`$filter=LogicalName eq 'crdr_status')"
    $off = @()
    if (-not $auditTable.IsAuditEnabled.Value) { $off += 'the decision log' }
    if (-not $auditExposure.IsAuditEnabled.Value -or -not @($auditExposure.Attributes)[0].IsAuditEnabled.Value) { $off += 'exposure status' }
    if ($off) { Add-Check 'auditing' 'tables set to be audited' 'WARN' "not set to be audited: $($off -join ', ')" 'Re-import the solution, or turn auditing on for the table and column (ADR 0033).' }
    else { Add-Check 'auditing' 'tables set to be audited' 'PASS' 'the decision log and exposure status' }
}
catch { Add-Check 'auditing' 'tables set to be audited' 'WARN' 'could not be read' 'Check that the solution has the Decision table (0.6.0 or later).' }
try {
    $orgAudit = (Invoke-RestMethod -Headers $hdr -Uri "$dv/organizations?`$select=isauditenabled,auditretentionperiodv2").value[0]
    $keeps = if ([int]$orgAudit.auditretentionperiodv2 -eq -1) { 'kept for ever' } else { "kept $($orgAudit.auditretentionperiodv2) days" }
    Add-Check 'auditing' 'environment auditing' 'INFO' $(if ($orgAudit.isauditenabled) { "on, $keeps" } else { 'off: the decision log is still the evidence, but a change made outside the Radar page is not recorded' })
}
catch { Add-Check 'auditing' 'environment auditing' 'INFO' 'could not be read with this sign-in' }

# Alert handlers
# Failures before the alert settings were last changed are history (install test: 64 failed before a destination was set).
$alertFrom = @([datetime]::UtcNow.AddDays(-7), $alertSetAt) | Sort-Object | Select-Object -Last 1
$failedRuns = @(Get-All "crdr_handlerruns?`$select=crdr_name,createdon&`$filter=crdr_outcome eq $([int]"$($schema.publisher.optionValuePrefix)0002") and createdon ge $($alertFrom.ToString('yyyy-MM-ddTHH:mm:ssZ'))")
foreach ($n in $handlersOn) {
    $failed = @($failedRuns | Where-Object { $_.crdr_name -like "$n |*" })
    if ($failed) { Add-Check 'alerts' $n 'FAIL' "$($failed.Count) failed since $($alertFrom.ToString('yyyy-MM-dd HH:mm')), latest: $($failed[0].crdr_name)" 'Check alert_destinations and the connection; the handler run row says why.' }
    else { Add-Check 'alerts' $n 'PASS' "no failures since $($alertFrom.ToString('yyyy-MM-dd HH:mm')) UTC" }
}

# Status
Add-Check 'status' 'demo data' 'INFO' $(if (Test-DemoDataOn $cfg['demo_data']) { 'ON: demo exposures and ratings are included (never in production)' } else { 'off' })
$today = [datetime]::UtcNow.ToString('yyyy-MM-dd'); $cc = 0; [void][int]::TryParse("$($cfg['catchup_max_per_run'])", [ref]$cc)
$catch = if ($cfg.ContainsKey('catchup_until') -and $cc -gt 1 -and (Get-EffectiveCap -Cap 1 -CatchupCap $cc -Until $cfg['catchup_until'] -Today $today) -gt 1) { "on until $($cfg['catchup_until']) (caps raised to $cc)" } else { 'not active' }
Add-Check 'status' 'catch-up' 'INFO' $catch

$results | Format-Table Result, Area, Check, Detail, Fix -AutoSize -Wrap | Out-String -Width 240
$fail = @($results | Where-Object Result -eq 'FAIL').Count; $warn = @($results | Where-Object Result -eq 'WARN').Count
"$($org.Detail.FriendlyName): $(@($results | Where-Object Result -eq 'PASS').Count) pass, $warn warn, $fail fail."
if ($fail) { exit 1 }
