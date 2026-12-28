#Requires -Version 7.0
<#
.SYNOPSIS
    Loads the generic feeds (ADR 0014) into crdr_feed. Plans by default; -Apply to change.
.DESCRIPTION
    Upserts crdr_feed from seed/feeds.csv, with each row's profile JSON from seed/feed-profiles/ (key: crdr_key), as
    the signed-in user (Az.Accounts), only in the environment named -ExpectedEnvironmentName.
    A new feed is created switched OFF, so nothing is collected or spent until you choose; -UseSeedActive creates new
    feeds with the seed's 'active' column instead (the feeds the project recommends). An existing feed's 'active' is an installer choice and is never changed, except
    for the keys passed with -Activate or -Deactivate. Never deletes; a feed no longer in the seed is reported only.
    When a Learn page feed's profile changes, its stored marker (crdr_lastmarker) is cleared, so its next run reads the
    page again with the new profile even if the page hasn't changed. Other kinds keep their marker. The collector
    still skips a row it already holds for the same date (the page's date for a Learn tables feed, the section's own
    date for a Learn sections feed), so a profile change that only words a row differently shows once that date changes.
    -Activate and -Deactivate take keys separated by commas, as a list or as one string (pwsh -File passes one string;
    install test Run 3). A key that isn't in the seed, or is in both, is refused before anything changes.
    Two switches change what a Learn tables feed remembers (ADR 0044), and nothing else about it:
    -AcceptEmptyPage <keys> accepts that a page now has nothing in scope: it sets the feed's stored count
    (crdr_lastinscope) to 0, so its next run, reading nothing, is good and no longer reported as stopped. It takes keys
    as -Activate does. A key that isn't a Learn tables feed already in the environment is refused before anything
    changes; a feed whose count is already empty or 0 is left alone.
    -ClearTableMarkers clears the marker of every Learn tables feed in the environment that has one, the feeds not in
    the seed included, so each one's next run reads its page and stores its count. Run it once after upgrading to
    0.6.1: a feed's next run writes its marker again, so running the switch on a later day has every page read once
    more. It accepts nothing: each page is still judged against the feed's stored count.
.EXAMPLE
    ./Import-Feeds.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>'
    ./Import-Feeds.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -Apply -Activate ML-CSM
    pwsh -File ./Import-Feeds.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -Apply -Activate EU-AIA,UK-DUAA
    ./Import-Feeds.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -ClearTableMarkers -Apply
    ./Import-Feeds.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -AcceptEmptyPage ML-CSM -Apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    [Parameter(Mandatory)][string]$ExpectedEnvironmentName,
    [string[]]$Activate = @(),
    [string[]]$Deactivate = @(),
    [switch]$UseSeedActive,     # new feeds take the seed's 'active' column instead of starting off
    [string[]]$AcceptEmptyPage = @(),   # ADR 0044 item 3: these Learn tables feeds' stored count becomes 0
    [switch]$ClearTableMarkers,         # ADR 0044 item 2: every Learn tables feed's marker is cleared, once on upgrade
    [string]$FeedsPath = (Join-Path $PSScriptRoot '..' 'seed' 'feeds.csv'),
    [string]$ProfileDir = (Join-Path $PSScriptRoot '..' 'seed' 'feed-profiles'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$EnvironmentUrl = $EnvironmentUrl.TrimEnd('/')
$dv = "$EnvironmentUrl/api/data/v9.2"
Import-Module Az.Accounts -ErrorAction Stop
Import-Module (Join-Path $PSScriptRoot '..' 'engine' 'ChangeRadar.Feeds.psm1') -Force   # Get-FeedQuery (ADR 0028)
Import-Module (Join-Path $PSScriptRoot '..' 'engine' 'ChangeRadar.Config.psm1') -Force  # ConvertTo-KeyList, Get-FeedStateSteps
$Activate = @(ConvertTo-KeyList -Value $Activate)
$Deactivate = @(ConvertTo-KeyList -Value $Deactivate)
$AcceptEmptyPage = @(ConvertTo-KeyList -Value $AcceptEmptyPage)
$seedFeedKeys = @(Import-Csv $FeedsPath -Encoding utf8 | ForEach-Object key)
$unknown = @(@($Activate) + @($Deactivate) | Where-Object { $seedFeedKeys -cnotcontains $_ })
if ($unknown) { throw "Not a feed in the seed: $($unknown -join ', '). Nothing changed." }
$both = @($Activate | Where-Object { $Deactivate -ccontains $_ })
if ($both) { throw "Both -Activate and -Deactivate: $($both -join ', '). Nothing changed." }
function Invoke-Dv([string]$Path, [string]$Method = 'GET', $Body) {
    $h = @{ Authorization = "Bearer $(ConvertFrom-SecureString (Get-AzAccessToken -ResourceUrl $EnvironmentUrl -AsSecureString).Token -AsPlainText)"; Accept = 'application/json'; 'OData-Version' = '4.0' }
    $p = @{ Method = $Method; Uri = "$dv/$Path"; Headers = $h }
    if ($null -ne $Body) { $p.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 5)); $p.ContentType = 'application/json; charset=utf-8' }
    Invoke-RestMethod @p
}
$org = Invoke-Dv "RetrieveCurrentOrganization(AccessType=Microsoft.Dynamics.CRM.EndpointAccessType'Default')"
if ($org.Detail.FriendlyName -ne $ExpectedEnvironmentName) { throw "Refusing: environment is '$($org.Detail.FriendlyName)', expected '$ExpectedEnvironmentName'." }

$schema = Get-Content -Raw $SchemaPath | ConvertFrom-Json -Depth 50
$base = [int]"$($schema.publisher.optionValuePrefix)0000"
function Get-Opt([string]$choice, [string]$value) { $i = [array]::IndexOf(@($schema.choices.$choice), $value); if ($i -lt 0) { throw "'$value' is not a $choice choice." }; $base + $i }

$cols = 'crdr_feedid,crdr_key,crdr_name,crdr_kind,crdr_url,crdr_products,crdr_horizonrule,crdr_profile,crdr_active,crdr_description,crdr_unrated,crdr_lastmarker'
# The stored count (ADR 0044) is read only when it is asked about, so the rest of this script still runs against an
# environment whose solution is older than the column.
if ($AcceptEmptyPage) { $cols += ',crdr_lastinscope' }
$current = @{}; foreach ($r in @((Invoke-Dv "crdr_feeds?`$select=$cols").value)) { $current[$r.crdr_key] = $r }
# ADR 0044: what -AcceptEmptyPage and -ClearTableMarkers would change, worked out (and refused) before any step is planned.
$stateSteps = @()
if ($AcceptEmptyPage -or $ClearTableMarkers) {
    $kindNames = @($schema.choices.feedkind)
    $held = @(foreach ($r in $current.Values) {
        $i = [int]$r.crdr_kind - $base
        [pscustomobject]@{ key = $r.crdr_key; kind = $(if ($i -ge 0 -and $i -lt $kindNames.Count) { $kindNames[$i] } else { '' }); lastMarker = $r.crdr_lastmarker
            lastInScope = $(if ($r.PSObject.Properties['crdr_lastinscope']) { $r.crdr_lastinscope }) }
    })
    $stateSteps = @(Get-FeedStateSteps -Feeds $held -AcceptEmptyPage $AcceptEmptyPage -ClearTableMarkers:$ClearTableMarkers)
}
$steps = [Collections.Generic.List[object]]::new()
$seedKeys = @()
foreach ($f in Import-Csv $FeedsPath -Encoding utf8) {
    $seedKeys += $f.key
    $profileObj = Get-Content -Raw (Join-Path $ProfileDir $f.profile) -Encoding utf8 | ConvertFrom-Json -Depth 20
    # ADR 0028: a profile's queryFile (seed/feed-queries) is inlined as 'query', so the collector needs no file access.
    if ($profileObj.PSObject.Properties['queryFile']) { $profileObj | Add-Member -NotePropertyName query -NotePropertyValue (Get-FeedQuery (Join-Path $ProfileDir '..' 'feed-queries' $profileObj.queryFile)) -Force }
    $profile = $profileObj | ConvertTo-Json -Depth 20 -Compress
    $want = [ordered]@{ crdr_key = $f.key; crdr_name = $f.name; crdr_kind = (Get-Opt 'feedkind' $f.kind); crdr_url = $f.url; crdr_products = $f.products
        crdr_horizonrule = (Get-Opt 'horizonrule' $f.horizon_rule); crdr_profile = $profile; crdr_description = $f.description
        # ADR 0018/0019: signals from an unrated feed are never fingerprinted or rated.
        crdr_unrated = ($f.PSObject.Properties['unrated'] -and $f.unrated -eq 'true') }
    $cur = $current[$f.key]
    $active = if ($Activate -contains $f.key) { $true } elseif ($Deactivate -contains $f.key) { $false } elseif ($cur) { [bool]$cur.crdr_active } else { [bool]($UseSeedActive -and $f.active -eq 'true') }
    if (-not $cur) { $steps.Add([pscustomobject]@{ Key = $f.key; Status = 'create'; Path = 'crdr_feeds'; Method = 'POST'; Body = ($want + @{ crdr_active = $active }) }); continue }
    $diff = @($want.Keys | Where-Object { "$($cur.$_)" -ne "$($want[$_])" })
    if ([bool]$cur.crdr_active -ne $active) { $diff += 'crdr_active' }
    if ($diff) {
        $body = $want + @{ crdr_active = $active }
        # A changed profile reads the page differently, so a Learn page feed's marker is cleared and its next run reads
        # the page again, even if the page hasn't changed since the last one (install test run 7, finding 4). Only the
        # Learn page kinds: for web page sections and licensing guides an empty marker means a silent first run, and
        # an RSS feed's marker guards against stale copies.
        $again = $diff -contains 'crdr_profile' -and $f.kind -like 'learnpage_*'
        if ($again) { $body['crdr_lastmarker'] = $null }
        $steps.Add([pscustomobject]@{ Key = $f.key; Status = 'update'; Path = "crdr_feeds($($cur.crdr_feedid))"; Method = 'PATCH'; Body = $body; Detail = (($diff -join ', ') + $(if ($again) { ' (its page is read again on the next run)' })) })
    }
    else { $steps.Add([pscustomobject]@{ Key = $f.key; Status = 'exists'; Path = $null; Method = $null; Body = $null }) }
}
foreach ($k in $current.Keys) { if ($seedKeys -notcontains $k) { $steps.Add([pscustomobject]@{ Key = $k; Status = 'not in seed (left alone)'; Path = $null; Method = $null; Body = $null }) } }
# ADR 0044: each is its own step, after the feed's own, and changes only the marker or the stored count.
foreach ($s in $stateSteps) {
    $changes = $s.Body.Count -gt 0
    $steps.Add([pscustomobject]@{ Key = $s.Key; Status = $(if ($changes) { 'update' } else { 'exists' }); Path = $(if ($changes) { "crdr_feeds($($current[$s.Key].crdr_feedid))" }); Method = $(if ($changes) { 'PATCH' })
            Body = $(if ($changes) { $s.Body }); Detail = $s.Detail })
}

"PLAN ($ExpectedEnvironmentName)"
$steps | ForEach-Object {
    $note = @()
    if ($null -ne $_.Body -and $_.Body.Contains('crdr_active')) { $note += "active=$($_.Body['crdr_active'])" }
    if ($_.PSObject.Properties['Detail'] -and $_.Detail) { $note += $(if ($null -ne $_.Body -and $_.Body.Contains('crdr_active')) { "changes: $($_.Detail)" } else { $_.Detail }) }
    "  {0,-26} {1,-8} {2}" -f $_.Status, $_.Key, ($note -join '; ')
}
if (-not $Apply) { 'Plan only. Nothing was changed. Re-run with -Apply.'; return }
$i = 0
foreach ($s in @($steps | Where-Object Status -in 'create', 'update')) { $i++; Invoke-Dv $s.Path $s.Method $s.Body | Out-Null }
"Done: $i change(s)."
