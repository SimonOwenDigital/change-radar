#Requires -Version 7.0
<#
.SYNOPSIS
    Configuration switches shared by flows and the Radar page. Pure functions; the flows and the page mirror them.
#>
Set-StrictMode -Version Latest

function Test-DemoDataOn {
    <# demo_data (ADR 0022): 'off', 'false', 'no' or '0' (any case, trimmed) switch demo data off; anything else, or no
       value, leaves it on, so an install from before the switch behaves as it did. #>
    param([AllowNull()][AllowEmptyString()][string]$Value)
    $v = "$Value".Trim().ToLowerInvariant()
    -not ($v -in 'off', 'false', 'no', '0')
}

function Get-EstateShown {
    <# Which estate the Radar page shows (Simon 2026-11-24): 'synthetic' (the demo organisation) while demo data is on,
       'live' while it's off. One estate at a time, so live and synthetic ratings are never mixed. #>
    param([AllowNull()][AllowEmptyString()][string]$Value, [bool]$Loaded = $true)
    # With no demo data loaded the live estate is shown whatever the setting, never an empty demo one.
    if ($Loaded -and (Test-DemoDataOn $Value)) { 'synthetic' } else { 'live' }
}

function Get-DemoDataValue {
    <# The value the Radar page's demo data switch writes to demo_data (Simon 2026-11-24): 'on' or 'off'. #>
    param([bool]$On)
    if ($On) { 'on' } else { 'off' }
}

function Get-AssessmentStep {
    <# assessment_max_per_run (install test finding 15): what the assess flow does with one exposed signal and source.
       'prompt' under the cap; 'defer' at the cap (nothing written, so it is prompted on a later run); 'rescore' when no
       prompt is needed (no call, never capped). Max 0 or less = no cap. #>
    param([bool]$NeedsPrompt, [int]$Prompted, [int]$Max)
    if (-not $NeedsPrompt) { return 'rescore' }
    if ($Max -gt 0 -and $Prompted -ge $Max) { return 'defer' }
    'prompt'
}

function Get-EffectiveCap {
    <# Catch-up (install test finding 14): before catchup_until ('yyyy-MM-dd', textual comparison as in the flows), a
       per-run cap is raised to catchup_max_per_run. Anything not of that form is ignored. Never lowers a cap; 0 (no cap)
       stays 0; CatchupCap 0 or less = no catch-up. Today is the UTC date as 'yyyy-MM-dd'. #>
    param([int]$Cap, [int]$CatchupCap, [AllowNull()][AllowEmptyString()][string]$Until, [string]$Today)
    # The same textual checks the flows make (they can't test digits): ten characters, '20' first, dashes at 4 and 7,
    # after today and before today + 120 days. The bound stops a malformed value meaning catch-up forever.
    $u = "$Until".Trim()
    $limit = ([datetime]::ParseExact($Today, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture)).AddDays(120).ToString('yyyy-MM-dd')
    $shape = $u.Length -eq 10 -and $u.StartsWith('20') -and $u[4] -eq '-' -and $u[7] -eq '-'
    $active = $CatchupCap -gt 0 -and $Cap -gt 0 -and $shape -and [string]::CompareOrdinal($Today, $u) -lt 0 -and [string]::CompareOrdinal($u, $limit) -lt 0
    if ($active) { [Math]::Max($Cap, $CatchupCap) } else { $Cap }
}

function Get-SeedStep {
    # What the matching data importer does with one row: create, exists, keep, update or deactivate. A plain run only
    # adds what is missing; changing or deactivating an existing row needs -Reset (Import-MatchingData -UpdateToSeed).
    param([bool]$InSeed, [bool]$Exists, [bool]$Same, [bool]$Active, [bool]$Reset)
    if (-not $Exists) { return 'create' }
    if ($InSeed) { if ($Same) { return 'exists' }; return $(if ($Reset) { 'update' } else { 'keep' }) }
    if (-not $Active) { return 'exists' }
    if ($Reset) { 'deactivate' } else { 'keep' }
}

function ConvertTo-KeyList {
    <# Import-Feeds -Activate / -Deactivate (install test Run 3, 2026-12-01): through pwsh -File a list arrives as one
       string, so each value is split on commas, trimmed, empty parts dropped and repeated keys counted once, in the
       order given. Cases keys-01 to keys-06. #>
    param([string[]]$Value = @())
    $seen = [Collections.Generic.List[string]]::new()
    foreach ($v in @($Value)) {
        foreach ($k in "$v" -split ',') {
            $k = $k.Trim()
            if ($k -and -not $seen.Contains($k)) { $seen.Add($k) }
        }
    }
    $seen.ToArray()
}

function Test-FeedUserAgent {
    <# Import-Config -FeedUserAgent (install test Run 3, 2026-12-01): the User-Agent every feed collector sends. It must
       name you and give a contact, a web address or an email address (legislation.gov.uk fair use), on one line of at
       most 200 characters. Returns the reason it is refused, or '' when it is fine. Cases ua-01 to ua-08. #>
    param([string]$Value)
    $v = "$Value"
    if (-not $v.Trim()) { return 'empty' }
    if ($v -match '[\r\n]') { return 'more than one line' }
    if ($v.Length -gt 200) { return 'too long' }
    if ($v -notmatch 'https?://\S+' -and $v -notmatch '[^\s@]+@[^\s@]+\.[^\s@]+') { return 'no contact' }
    ''
}
function Get-FeedStateSteps {
    <# Import-Feeds -AcceptEmptyPage and -ClearTableMarkers (ADR 0044, items 3 and 2). Given the feeds an environment
       holds (key, kind by name, lastMarker, lastInScope), says what each switch would change, and changes nothing.
       - AcceptEmptyPage: each key must be a Learn tables feed the environment holds, or the whole call is refused.
         A stored count of 1 or more becomes 0; an empty or 0 count is already accepted and is left alone.
       - ClearTableMarkers: every Learn tables feed with a marker loses it, so its next run reads the page and stores
         its count. A feed with no marker is left alone, so a second run plans nothing. Other kinds are never touched:
         for them an empty marker means something else (a silent first run, or no guard against stale copies).
       Cases fst-01 to fst-09. #>
    param([object[]]$Feeds = @(), [string[]]$AcceptEmptyPage = @(), [switch]$ClearTableMarkers)
    $tables = @($Feeds | Where-Object { "$($_.kind)" -ceq 'learnpage_tables' })
    $tableKeys = @($tables | ForEach-Object { "$($_.key)" })
    $bad = @($AcceptEmptyPage | Where-Object { $tableKeys -cnotcontains $_ })
    if ($bad) { throw "Not a Learn tables feed in this environment: $($bad -join ', '). Nothing changed." }
    foreach ($f in $tables) {
        $body = [ordered]@{}; $detail = [Collections.Generic.List[string]]::new()
        if ($AcceptEmptyPage -ccontains "$($f.key)") {
            $stored = 0; if ("$($f.lastInScope)" -match '^\d+$') { $stored = [int]"$($f.lastInScope)" }
            if ($stored -ge 1) { $body['crdr_lastinscope'] = 0; $detail.Add("empty page accepted (stored count $stored to 0)") }
            else { $detail.Add('empty page already accepted (stored count is empty or 0)') }
        }
        if ($ClearTableMarkers -and "$($f.lastMarker)" -ne '') { $body['crdr_lastmarker'] = $null; $detail.Add('marker cleared (its page is read again on the next run)') }
        if ($detail.Count) { [pscustomobject]@{ Key = "$($f.key)"; Body = $body; Detail = ($detail -join '; ') } }
    }
}

Export-ModuleMember -Function Test-DemoDataOn, Get-EstateShown, Get-DemoDataValue, Get-AssessmentStep, Get-EffectiveCap, Get-SeedStep, ConvertTo-KeyList, Test-FeedUserAgent, Get-FeedStateSteps
