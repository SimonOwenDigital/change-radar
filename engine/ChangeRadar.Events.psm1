#Requires -Version 7.0
<#
    Reference implementation of events, dispatch and the Notify-Teams card (spec §7, §12; ADR 0011). Pure functions over
    plain objects: no tenant access. The event, dispatcher and handler flows must behave the same (checked by parity).
#>
Set-StrictMode -Version Latest
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Text.psm1')   # Format-TextDateLine (ADR 0041)
# The digest's "Needs you" lines (ADR 0042) use the page's and the cards' own rules: Format-WhoActs, Get-ReviewState (its short
# form and its day), Get-CurrentAssignment, Test-Overdue, Format-DigestAssignment and, for the rating shown, Get-ItemImpact.
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Assessment.psm1')
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Decisions.psm1')
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Radar.psm1')

$script:Levels = @('none', 'low', 'medium', 'high', 'critical')
$script:OpenStatuses = @('new', 'confirmed')
# The fields collectors track in crdr_signalversion.crdr_changedfields (wording-only changes aren't events, ADR 0011).
$script:SignalKeyFields = @('title', 'keyDate', 'dateLabel', 'actionRequired')
# ADR 0028 claim limit 1: on every regulatory card, digest block and email. Simon approves any change to it.
$script:RegulatoryClaim = 'Regulatory change for awareness. This is not legal advice and does not say whether a law applies to you.'
$script:RegisterSuffix = ' · EYW register'

function Get-Prop($o, [string]$name) { if ($null -eq $o) { return $null }; if ($o -is [hashtable]) { return $o[$name] }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $null } }
# Date-only strings (e.g. a Dataverse date-only key date) are UTC days, never local time.
function ConvertTo-UtcDay($d) { if (-not $d) { return $null }; if ($d -is [datetime]) { return $d.ToUniversalTime().Date }; [datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime.Date }
function Get-EffectiveImpact($estate, $override) { if ($override) { "$override".ToLowerInvariant() } elseif ($estate) { "$estate".ToLowerInvariant() } else { 'none' } }
function Format-Impact([string]$i) { if (-not $i) { return '' }; $i.Substring(0, 1).ToUpperInvariant() + $i.Substring(1) }

function Get-RecordEvents {
    <# Events raised by one create (Before = $null) or update of a signal, exposure or assessment. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][ValidateSet('signal', 'exposure', 'assessment', 'asset')][string]$Table, $Before, [Parameter(Mandatory)]$After)
    $events = [Collections.Generic.List[string]]::new()
    switch ($Table) {
        'signal' {
            # ADR 0028 step 8: a new regulatory signal raises regulatory.new only (never signal.new, so existing subscriptions
            # never receive it); a change raises nothing (dates are regulatory.date, from the daily check).
            if ((Get-Prop $After 'nature') -eq 'regulatory') { if ($null -eq $Before) { $events.Add('regulatory.new') }; break }
            $health = (Get-Prop $After 'source') -eq 'graph_health'
            # A new incident that is already over (horizon future: restored, review published) is not an opening
            # (install test: the first night collects the last month's incidents, most of them over).
            if ($null -eq $Before) { $events.Add('signal.new'); if ($health -and (Get-Prop $After 'horizon') -ne 'future') { $events.Add('incident.opened') }; break }
            $changed = @($script:SignalKeyFields | Where-Object { "$(Get-Prop $Before $_)" -ne "$(Get-Prop $After $_)" })
            if ($changed) { $events.Add('signal.changed') }
            if ($health -and (Get-Prop $Before 'horizon') -ne 'future' -and (Get-Prop $After 'horizon') -eq 'future') { $events.Add('incident.resolved') }
        }
        'exposure' {
            $now = Get-Prop $After 'status'
            if ($null -eq $Before) { if ($script:OpenStatuses -contains $now) { $events.Add('exposure.found') }; break }
            if ((Get-Prop $Before 'status') -eq 'unmatched' -and $now -eq 'new') { $events.Add('exposure.found') }
        }
        'asset' {
            # ADR 0013: a silent model move. Only a known model replaced by a different known model; a first model or
            # one that is now unknown is not a move.
            $was = "$(Get-Prop $Before 'model')"; $now = "$(Get-Prop $After 'model')"
            if ($null -ne $Before -and $was -and $now -and $was -cne $now) { $events.Add('asset.modelchanged') }
        }
        'assessment' {
            if ($null -eq $Before) { $events.Add('assessment.rated'); break }
            if ("$(Get-Prop $Before 'estateImpact')" -ne "$(Get-Prop $After 'estateImpact')" -or "$(Get-Prop $Before 'overrideImpact')" -ne "$(Get-Prop $After 'overrideImpact')") { $events.Add('assessment.rated') }
        }
    }
    $events.ToArray()
}

function Test-DeadlineApproaching {
    <# deadline.approaching: action required, key date exactly 14 or 3 UTC days from today, at least one open live exposure. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Signal, [int]$OpenLiveExposures, [datetime]$Today = [datetime]::UtcNow.Date, [int[]]$Days = @(14, 3))
    if (-not (Get-Prop $Signal 'actionRequired') -or $OpenLiveExposures -lt 1 -or (Get-Prop $Signal 'nature') -eq 'regulatory') { return $false }
    $kd = ConvertTo-UtcDay (Get-Prop $Signal 'keyDate'); if (-not $kd) { return $false }
    $Days -contains [int]$kd.Subtract($Today.Date).TotalDays
}

function Test-RegulatoryDate {
    <# regulatory.date (ADR 0028 step 8): a pending register provision, known by the label only the register reader writes
       ('Applies from · EYW register', engine ConvertFrom-RegisterRow), whose applies-from date is exactly 14 or 3 UTC days
       from today. No exposures: it is for awareness. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Signal, [datetime]$Today = [datetime]::UtcNow.Date, [int[]]$Days = @(14, 3))
    if ((Get-Prop $Signal 'nature') -ne 'regulatory' -or "$(Get-Prop $Signal 'dateLabel')" -cne "Applies from$($script:RegisterSuffix)") { return $false }
    $kd = ConvertTo-UtcDay (Get-Prop $Signal 'keyDate'); if (-not $kd) { return $false }
    $Days -contains [int]$kd.Subtract($Today.Date).TotalDays
}

function Format-RegulatoryDate([string]$Label, $KeyDate) {
    <# A regulatory signal's date label with its date written out: a register row's 'Applies from · EYW register' reads
       'Applies from 2 December 2026 · EYW register'; a feed item's 'EUR-Lex · published' reads 'EUR-Lex · published 12 November 2026'. #>
    $kd = ConvertTo-UtcDay $KeyDate; if (-not $kd) { return $Label }
    $d = $kd.ToString('d MMMM yyyy', [Globalization.CultureInfo]::InvariantCulture)
    if ($Label.EndsWith($script:RegisterSuffix)) { return "$($Label.Substring(0, $Label.Length - $script:RegisterSuffix.Length).Replace(' ·', '')) $d$($script:RegisterSuffix)" }
    "$Label $d"
}

function Get-DigestSectionNote([string]$Type) {
    <# The line under a digest block: the claim-limits line for the Regulatory change block (ADR 0028), otherwise none. #>
    if ($Type -like 'regulatory.*') { $script:RegulatoryClaim } else { '' }
}

function Get-EventHandlers {
    <# Handlers an event is dispatched to: enabled subscriptions for its type whose filters pass. Handlers that post
       outside Change Radar receive live events only (signal events have no estate and count as live). #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Event, [object[]]$Subscriptions = @())
    $estate = Get-Prop $Event 'estate'; $isLive = (-not $estate) -or $estate -eq 'live'
    $effective = Get-EffectiveImpact (Get-Prop $Event 'estateImpact') (Get-Prop $Event 'overrideImpact')
    $out = foreach ($s in $Subscriptions) {
        if (-not (Get-Prop $s 'enabled') -or (Get-Prop $s 'eventType') -ne (Get-Prop $Event 'type')) { continue }
        if ((Get-Prop $s 'postsOutside') -and -not $isLive) { continue }
        $min = Get-Prop $s 'filterMinImpact'
        if ($min -and [array]::IndexOf($script:Levels, $effective) -lt [array]::IndexOf($script:Levels, "$min".ToLowerInvariant())) { continue }
        Get-Prop $s 'handler'
    }
    @($out | Sort-Object -Unique)
}

function Get-AssetLabel {
    <# A Copilot-created flow's generated name, OAI_<guid>_<Name>_..., reads as '<Name> (created by Copilot)'. Any other name is unchanged. #>
    param([string]$Name)
    if ($Name -cmatch '^OAI_[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}(?:_(.*))?$') {
        $first = if ($Matches[1]) { ($Matches[1] -split '_')[0] } else { '' }
        if ($first) { return "$first (created by Copilot)" } else { return 'Flow created by Copilot' }
    }
    $Name
}

function Format-DigestLine {
    <# One digest line from an event name 'type | part | ...': the parts after the type joined by ' · '. Exposures show the
       asset label. A rating ('assessment.rated') has no line, and gives '': from 0.6.1 the digest's "Needs you" block
       (Get-DigestNeeds), read from the tables, took the place of 'New or changed ratings', and a rating queued for the
       digest adds nothing of its own. #>
    param([string]$EventName)
    $parts = @($EventName -split ' \| ')
    $type = $parts[0]; $rest = @($parts | Select-Object -Skip 1)
    if ($type -eq 'assessment.rated') { return '' }
    if ($type -eq 'exposure.found' -and $rest.Count -ge 2) { $rest[1] = Get-AssetLabel $rest[1] }
    if ($type -eq 'asset.modelchanged' -and $rest.Count -ge 3) { return "$(Get-AssetLabel $rest[0]) · moved from $($rest[1]) to $($rest[2])" }
    # ADR 0015: 'watch.matched | ext | title | watch' and 'watch.updated | ext | title | what changed'.
    if ($type -eq 'watch.matched' -and $rest.Count -ge 3) { return "$($rest[0]) · $($rest[1]) · watch: $($rest[2])" }
    if ($type -eq 'watch.updated' -and $rest.Count -ge 3) { return "$($rest[0]) · $($rest[1]) · changed: $($rest[2])" }
    $rest -join ' · '
}

# The weekly digest's "Needs you" (ADR 0042, "The digest laid out as the mock-up draws it"; the mock-up, section 4).
# The marks: one warm hue, light to dark, as the page's rating edges (ADR 0029); Critical and High share the red one,
# and the word beside it tells them apart. The labels and the order of the ratings are the page's for Needs you
# (RATING_LABEL and RATING_RANK in radar-home.tsx).
$script:NeedsHeading = 'Needs you'
$script:NeedsMarks = @{ critical = '🔴'; high = '🔴'; medium = '🟠'; low = '🟡'; none = '⚪'; unrated = '⚪' }
$script:NeedsLabels = @{ critical = 'Critical'; high = 'High'; medium = 'Medium'; low = 'Low'; none = 'No impact'; unrated = 'Not rated' }
$script:NeedsRank = @{ critical = 0; high = 1; medium = 2; low = 3; none = 4; unrated = 5 }
$script:NeedsShown = 10
# The mock-up's colours for 'Not yet reviewed' and 'overdue' (its --amber and --red), in the email only.
$script:NeedsAmber = '#8a5d00'; $script:NeedsRed = '#b10e1c'

function Get-DigestNeedsWords {
    <# The fixed words of the digest's "Needs you" block, for the flows' generator and the tests: heading, marks,
       labels, how many lines show, missingNote (the block's line when Needs you could not be read: no change is listed
       then, and nothing says 'Not yet reviewed' unread) and missingDetail (the words the digest flows add to each
       included handler run's detail, crdr_detail, before the delivery's words, in that case; they end with a space). #>
    [pscustomobject]@{
        heading = $script:NeedsHeading; marks = $script:NeedsMarks.Clone(); labels = $script:NeedsLabels.Clone(); rank = $script:NeedsRank.Clone(); shown = $script:NeedsShown
        amber = $script:NeedsAmber; red = $script:NeedsRed
        missingNote = 'Needs you is missing this week: Change Radar could not read it.'
        missingDetail = 'Needs you could not be read. '
    }
}

function ConvertTo-DigestHtml([string]$s) { $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;') }

function Get-DigestNeeds {
    <#
    .SYNOPSIS
        The changes the weekly digest lists under "Needs you", in the order shown, each with its line (ADR 0042, "The
        digest laid out as the mock-up draws it"; Simon, 24 December 2026: "everything that still needs someone, as
        recommended").
    .DESCRIPTION
        Which changes: the page's own rule for a change in Needs you, in the live estate only. A change is listed when
        it has an exposure waiting for review (status New; the page's newExposures > 0 in outcomeNeeds), or when it is
        assigned to someone and still has something open (New or Confirmed; the page's assignedToMe, for anyone, not
        only the person signed in). Nothing is added for being an incident or for having an action date, as the page
        adds them: those are sent as they happen. A change whose signal has been deactivated ('inactive') is never
        listed: the page reads active signals only. The page's rule has no engine function of its own (Test-RadarPageParity.mjs runs the
        page's text); the parity script runs the page's outcomeNeeds on these cases too.
        The order: the most serious rating first (the page's RATING_RANK), then the earliest key date, a change with no
        key date before those with one (as the page sorts them), then the change's id, so the order is always the same.
        The rating is the one the page shows (Get-ItemImpact): a person's rating, else the estate's unless it is None,
        else the signal's generic rating, else 'Not rated'.
        The line, as the mock-up draws it: the mark and the rating, the title, who acts, the review, the assignment.
          - The title; with none, the reference; with neither, 'No title'.
          - Who acts (Format-WhoActs): the estate rating's, or the signal's own when the live estate has no rating.
          - The review (Get-ReviewState's short form and its day, ADR 0042 decision 3), only where the live estate has
            a rating; on fixed text (ADR 0043) 'Fixed text from Change Radar, not AI' in its place, with no who acts
            and no assignment.
          - The assignment (Format-DigestAssignment).
        A part with nothing to say is left out. The digest flows' Needs steps must agree
        (engine/Invoke-DigestFlowTests.ps1).
    .PARAMETER Changes
        One object for each change: signal (its id), title, reference, keyDate, genericImpact, whoActs (the signal's own
        codes), inactive ($true when the signal has been deactivated), exposures (status and source of each), assessment (the
        live estate's rating, or $null: estateImpact, overrideImpact, whoActs, fixedText), or assessments (more than
        one, each also with assessedOn: the newest counts, as the page's latestFor; of two with the same time, or with
        none, the first as they are given here, where the page takes the first in its own read and the flow the first
        Dataverse returns: each one's own read, a known difference), and decisions (the change's rows of the decision log: kind, source,
        createdOn, by, assigneeId, assigneeName, dueBy).
    .OUTPUTS
        For each change listed, in order: signal, rating, text (the plain line), teams (as the card writes it) and html
        (as the email writes it).
    #>
    [CmdletBinding()]
    param([object[]]$Changes = @(), [datetime]$Today = [datetime]::UtcNow.Date)
    $found = foreach ($c in @($Changes | Where-Object { $_ })) {
        if (Get-Prop $c 'inactive') { continue }
        $decisions = @(Get-Prop $c 'decisions' | Where-Object { $_ })
        $open = @(Get-Prop $c 'exposures' | Where-Object { $_ -and "$(Get-Prop $_ 'source')" -eq 'live' -and $script:OpenStatuses -contains "$(Get-Prop $_ 'status')" })
        if (-not $open.Count) { continue }
        $waiting = @($open | Where-Object { "$(Get-Prop $_ 'status')" -eq 'new' }).Count -gt 0
        $assignment = Get-CurrentAssignment -Decisions $decisions -Source 'live'
        if (-not $waiting -and -not ($assignment -and $assignment.assigneeId)) { continue }

        $a = Get-Prop $c 'assessment'
        $several = @(Get-Prop $c 'assessments' | Where-Object { $_ })
        if ($several.Count) {
            $when = { param($x) $v = Get-Prop $x 'assessedOn'; if ($v -is [datetime]) { $v.ToUniversalTime() } elseif ($v) { [datetimeoffset]::Parse("$v", [Globalization.CultureInfo]::InvariantCulture).UtcDateTime } else { [datetime]::MinValue } }
            $a = $several[0]; foreach ($x in $several) { if ((& $when $x) -gt (& $when $a)) { $a = $x } }
        }
        $rating = "$((Get-ItemImpact $c $a).impact)".ToLowerInvariant(); if (-not $script:NeedsRank.ContainsKey($rating)) { $rating = 'unrated' }
        $fixed = [bool](Get-Prop $a 'fixedText')
        $title = "$(Get-Prop $c 'title')".Trim(); if (-not $title) { $title = "$(Get-Prop $c 'reference')".Trim() }; if (-not $title) { $title = 'No title' }
        $who = if ($fixed) { '' } elseif ($null -ne $a) { Format-WhoActs "$(Get-Prop $a 'whoActs')" } else { Format-WhoActs "$(Get-Prop $c 'whoActs')" }
        $review = ''
        if ($null -ne $a) {
            $r = Get-ReviewState -Decisions $decisions -Source 'live' -FixedText:$fixed
            $review = if ($r.state -eq 'fixed') { $r.text } elseif ($r.day) { "$($r.short), $($r.day)" } else { $r.short }
        }
        $assigned = if ($fixed) { '' } else { Format-DigestAssignment -Decisions $decisions -Source 'live' -Today $Today }
        $late = [bool]($assigned -and $assignment -and $assignment.dueBy -and (Test-Overdue $assignment.dueBy $Today))
        $assignedLead = if ($late) { $assigned.Substring(0, $assigned.Length - ', overdue'.Length) } else { $assigned }
        $mark = $script:NeedsMarks[$rating]; $label = $script:NeedsLabels[$rating]; $notYet = $review -ceq 'Not yet reviewed'

        $text = @("${mark} ${label}: $title", $who, $review, $assigned | Where-Object { $_ }) -join ' · '
        $teams = @(
            "${mark} **${label}:** $title"
            $who
            $(if ($notYet) { "**$review**" } else { $review })
            $(if ($late) { "$assignedLead, **overdue**" } else { $assigned })
        )
        $html = @(
            "<span aria-hidden=`"true`">${mark}</span> <strong>$(ConvertTo-DigestHtml $label):</strong> $(ConvertTo-DigestHtml $title)"
            (ConvertTo-DigestHtml $who)
            $(if ($notYet) { "<strong style=`"color:$($script:NeedsAmber)`">$(ConvertTo-DigestHtml $review)</strong>" } else { ConvertTo-DigestHtml $review })
            $(if ($late) { "$(ConvertTo-DigestHtml $assignedLead), <strong style=`"color:$($script:NeedsRed)`">overdue</strong>" } else { ConvertTo-DigestHtml $assigned })
        )
        $day = ConvertTo-UtcDay (Get-Prop $c 'keyDate')
        $id = "$(Get-Prop $c 'signal')".ToLowerInvariant()
        [pscustomobject]@{
            signal = $id; rating = $rating; text = $text
            teams = @($teams | Where-Object { $_ }) -join ' · '; html = @($html | Where-Object { $_ }) -join ' · '
            key = "$($script:NeedsRank[$rating])|$(if ($day) { $day.ToString('yyyy-MM-dd') } else { '0000-00-00' })|$($id.Replace('-', ''))"
        }
    }
    $found = @($found); if (-not $found.Count) { return @() }
    $sorted = [Collections.Generic.List[object]]::new(); foreach ($f in $found) { $sorted.Add($f) }
    $sorted.Sort([Comparison[object]] { param($x, $y) [string]::CompareOrdinal($x.key, $y.key) })
    @($sorted | Select-Object signal, rating, text, teams, html)
}

function Test-DigestNeedsOn {
    <# Whether a digest shows "Needs you" at all (ADR 0042, addendum of 24 December 2026): Simon's "as recommended"
       (24 December 2026, relayed) to option (a), which read: "make them the switch for Needs you, so the block appears
       only where an admin has turned it on". The switch for a digest is its own subscription to ratings: a row for that handler and the event type
       assessment.rated ('Ratings in the digest' for Digest-Weekly, 'Ratings in the email digest' for Digest-Email in
       seed/subscriptions.csv) that is enabled. Not its name: an admin may have renamed the row. With the switch off
       the flows make none of the Needs reads (their Needs_switch step; engine/Invoke-DigestFlowTests.ps1).
       Subscriptions: handler, eventType, enabled. #>
    param([object[]]$Subscriptions = @(), [Parameter(Mandatory)][string]$Handler)
    foreach ($s in @($Subscriptions | Where-Object { $_ })) {
        if ("$(Get-Prop $s 'handler')" -eq $Handler -and "$(Get-Prop $s 'eventType')" -eq 'assessment.rated' -and [bool](Get-Prop $s 'enabled')) { return $true }
    }
    $false
}

function Format-DigestNeedsBlock {
    <# The digest's "Needs you" block from Get-DigestNeeds' list, as the card ('teams') or the email ('html') writes it:
       the heading with how many changes need someone, the first ten lines, then 'and N more'. '' when nothing needs
       anyone: the block is left out, as every empty block is. -Missing gives the block when Needs you could not be
       read: the heading with no count, and the line that says so. #>
    [CmdletBinding()]
    param([object[]]$Needs = @(), [Parameter(Mandatory)][ValidateSet('teams', 'html')][string]$As, [switch]$Missing)
    $w = Get-DigestNeedsWords; $nl = "`n"
    if ($Missing) {
        if ($As -eq 'html') { return "<p><strong>$($w.heading)</strong><br><em>$($w.missingNote)</em></p>" }
        return "**$($w.heading)**$nl${nl}_$($w.missingNote)_$nl$nl"
    }
    $all = @($Needs | Where-Object { $_ }); if (-not $all.Count) { return '' }
    $lines = @($all | Select-Object -First $w.shown | ForEach-Object { $_.$As })
    if ($all.Count -gt $w.shown) { $lines += "and $($all.Count - $w.shown) more" }
    if ($As -eq 'html') { return "<p><strong>$($w.heading) ($($all.Count))</strong><br>$($lines -join '<br>')</p>" }
    "**$($w.heading) ($($all.Count))**$nl$nl$($lines -join "$nl$nl")$nl$nl"
}

function Get-AlertCard {
    <# Notify-Teams card fields for an incident, rating or deadline event (spec §7). Assets: up to 5 names, sorted
       case-insensitively, then '+N more'. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Event, $Signal, $Assessment, [string[]]$Assets = @(), [Parameter(Mandatory)][string]$AppUrl)
    $type = Get-Prop $Event 'type'
    if ($type -eq 'asset.modelchanged') {
        # ADR 0013: the asset is the subject; there is no signal.
        # ADR 0017: a prompt's callers (flow names in the payload) follow it, sorted; still one card.
        $name = Get-AssetLabel (Get-Prop $Event 'assetName'); $to = Get-Prop $Event 'toModel'
        $callers = @(@(Get-Prop $Event 'callers') | Where-Object { $_ } | ForEach-Object { Get-AssetLabel $_ } | Sort-Object { $_.ToLowerInvariant() })
        $n = $callers.Count
        $all = @(@($name) + $callers | Select-Object -Unique)   # as the handler's union(): an exact repeat is shown once
        $why = "The $(Get-Prop $Event 'assetType') $name in $(Get-Prop $Event 'environmentName') moved from $(Get-Prop $Event 'fromModel') to $to without anyone editing it. Its answers may differ."
        if ($n -eq 1) { $why += ' 1 flow calls it, so its results may change too.' } elseif ($n -gt 1) { $why += " $n flows call it, so their results may change too." }
        $action = if ($n -eq 0) { 'Re-test it with your usual questions and check its answers before people notice a change.' }
                  else { "Re-test it and the $(if ($n -eq 1) { 'flow that calls' } else { 'flows that call' }) it with your usual inputs, and check the results before people notice a change." }
        return [pscustomobject]@{ heading = "Model changed: $name now uses $to"
            why = $why
            assets = @($all | Select-Object -First 5); more = [math]::Max(0, $all.Count - 5); keyDate = ''; action = $action; textLine = ''
            links = [pscustomobject]@{ app = "$AppUrl&pagetype=entityrecord&etn=crdr_asset&id=$(Get-Prop $Event 'assetId')"; source = '' } }
    }
    if ($type -eq 'collection.stopped') {
        # ADR 0039, decisions 5 and 6: one card for every stopped source, made from the event alone (Get-StoppedEvent in
        # ChangeRadar.Sources.psm1). Five sources are described; the Keep running page lists them all.
        # ADR 0044 (0.6.1): a source whose latest run succeeded but read nothing is marked by the event (readNothing on
        # the source, readNothingCount among all the stopped sources). Its line says 'Latest run read nothing:' where it
        # said 'Latest error:', and the action line doesn't send anyone to look for a failing step in a run that didn't
        # fail. The card goes by the event's marks, never by the text, which is cut to 300 characters; an event written
        # before 0.6.1 has no marks and gives the card as it was.
        $count = [int](Get-Prop $Event 'count'); $names = "$(Get-Prop $Event 'names')"
        $heading = if ((Get-Prop $Event 'reason') -eq 'reminder') { "Still stopped: $names" } elseif ($count -eq 1) { "1 source has stopped: $names" } else { "$count sources have stopped: $names" }
        $first = @(@(Get-Prop $Event 'sources') | Where-Object { $_ } | Select-Object -First 5)
        $each = @($first | ForEach-Object { $g = "$(Get-Prop $_ 'lastGood')"; "$(Get-Prop $_ 'name'): $(if ($g) { "last good run $g" } else { 'no good run seen' }). $(if ((Get-Prop $_ 'readNothing') -eq $true) { 'Latest run read nothing:' } else { 'Latest error:' }) $(Get-Prop $_ 'latestError')" })
        $rn = Get-Prop $Event 'readNothingCount'; $rn = if ($null -eq $rn) { 0 } else { [int]$rn }
        # One feed that read nothing, or several: the words for what to compare suit the number.
        $compare = if ($rn -eq 1) { "compare the page the feed reads with the feed's profile." } else { 'compare the page each feed reads with its profile.' }
        $then = if ($rn -le 0) { "Then open the flow's run history in Power Automate to find the failing step." }
                elseif ($rn -ge $count) { "A run that read nothing didn't fail, so there's no failing step to find: $compare" }
                else { "Where the latest run read nothing, it didn't fail: $compare For the others, open the flow's run history in Power Automate to find the failing step." }
        return [pscustomobject]@{ heading = $heading
            why = (@("No good run since $(Get-Prop $Event 'since'). A source that has stopped looks the same as a quiet week: no new changes.") + $each) -join ' '
            assets = @($first | ForEach-Object { "$(Get-Prop $_ 'name')" }); more = [math]::Max(0, $count - 5); keyDate = ''
            action = "Open Keep running in Change Radar to see which, and why. $then"
            textLine = ''; links = [pscustomobject]@{ app = $AppUrl; source = '' } }
    }
    if ($null -eq $Signal) { throw "Event type '$type' needs a signal." }
    $title = Get-Prop $Signal 'title'; $ext = Get-Prop $Signal 'externalId'
    $kd = ConvertTo-UtcDay (Get-Prop $Signal 'keyDate'); $keyDate = if ($kd) { $kd.ToString('yyyy-MM-dd') } else { '' }
    $sorted = @($Assets | Where-Object { $_ } | ForEach-Object { Get-AssetLabel $_ } | Sort-Object { $_.ToLowerInvariant() })
    $shown = @($sorted | Select-Object -First 5); $more = [math]::Max(0, $sorted.Count - 5)
    $count = if ($Assessment -and $null -ne (Get-Prop $Assessment 'affectedCount')) { [int](Get-Prop $Assessment 'affectedCount') } else { $sorted.Count }
    $recordLink = { param($etn, $id) "$AppUrl&pagetype=entityrecord&etn=$etn&id=$id" }
    $signalLink = & $recordLink 'crdr_signal' (Get-Prop $Signal 'id')
    switch ($type) {
        'incident.opened' {
            $heading = "Incident: $title"; $why = "Service incident affecting $(Get-Prop $Signal 'products') ($ext)."
            $action = 'Follow the incident in the Microsoft 365 admin centre and tell affected users.'; $app = $signalLink
        }
        'incident.resolved' {
            $heading = "Resolved: $title"; $why = "Service incident affecting $(Get-Prop $Signal 'products') ($ext) is resolved."
            $action = 'No action needed. Check the post-incident report in the admin centre if users were affected.'; $app = $signalLink
        }
        'assessment.rated' {
            $estate = Get-Prop $Assessment 'estateImpact'; $override = Get-Prop $Assessment 'overrideImpact'
            $effective = Get-EffectiveImpact $estate $override
            $heading = "$(Format-Impact $effective) for your estate: $title"
            $why = "$ext affects $count of your assets$(if ($override) { " (rated $(Format-Impact $override) by override; estate rating $(Format-Impact $estate))" })."
            $action = "$(Get-Prop $Assessment 'recommendedAction')"; $app = & $recordLink 'crdr_assessment' (Get-Prop $Assessment 'id')
        }
        'deadline.approaching' {
            $heading = "Action due in $(Get-Prop $Event 'daysLeft') days: $title"
            $why = "$ext requires action by $keyDate and affects $count of your assets."
            $action = if ($Assessment -and (Get-Prop $Assessment 'recommendedAction')) { "$(Get-Prop $Assessment 'recommendedAction')" } else { 'Open the signal and check the affected assets.' }
            $app = $signalLink
        }
        # ADR 0015: the watch list. The signal's open live exposures, if any, are listed as on other cards.
        'watch.matched' {
            $heading = "On your watch list: $title"
            $why = "$ext matches your watch $([char]0x201C)$(Get-Prop $Event 'watchName')$([char]0x201D). Changes to it will be sent too."
            $action = 'Read it in Change Radar. To stop following it, switch Watched off on the signal.'; $app = $signalLink
        }
        'watch.updated' {
            $heading = "Watched item updated: $title"; $why = "$ext changed: $(Get-Prop $Event 'changes')."
            $action = 'Open it in Change Radar to see what changed.'; $app = $signalLink
        }
        # ADR 0028 step 8: regulatory change, for awareness. Lead with the date label, name the instrument (in the title) and
        # jurisdiction, link the primary source. Never 'action required', 'you must', 'applies to you' or 'affected', and no
        # assets: Change Radar does not say whether a law applies to anyone. The footer carries the claim-limits line.
        { $_ -in 'regulatory.date', 'regulatory.new' } {
            $dated = Format-RegulatoryDate "$(Get-Prop $Signal 'dateLabel')" (Get-Prop $Signal 'keyDate')
            $jur = "$(Get-Prop $Signal 'jurisdiction')"; $jurText = if ($jur) { " Jurisdiction: $jur." } else { '' }
            if ($type -eq 'regulatory.date') {
                $heading = "$dated · in $(Get-Prop $Event 'daysLeft') days"
                $why = "$(if ($title.EndsWith('.')) { $title.Substring(0, $title.Length - 1) } else { $title }).$jurText"
            } else {
                $heading = "Regulatory change: $title"; $why = "$dated.$jurText"
            }
            $action = 'Read it at its primary source.'; $app = $signalLink; $shown = @(); $more = 0
        }
        default { throw "No card for event type '$type'." }
    }
    # ADR 0013 step 5: a model retirement's feed profile says what Microsoft does (migrationNote); rating and deadline cards say it too.
    $note = "$(Get-Prop $Signal 'migrationNote')"
    if ($note -and $type -in 'assessment.rated', 'deadline.approaching') { $why = "$why $note" }
    # ADR 0041, decision 4: a notice whose text gives a later date than its key date shows both, on rating, deadline and watch
    # list cards. The deadline itself stays on the key date.
    $textLine = if ($type -in 'assessment.rated', 'deadline.approaching', 'watch.matched', 'watch.updated') { Format-TextDateLine -KeyDate (Get-Prop $Signal 'keyDate') -ActionRequired (Get-Prop $Signal 'actionRequired') -TextDate (Get-Prop $Signal 'textDate') } else { '' }
    [pscustomobject]@{ heading = $heading; why = $why; assets = $shown; more = $more; keyDate = $keyDate; action = $action; textLine = $textLine
        links = [pscustomobject]@{ app = $app; source = "$(Get-Prop $Signal 'url')" } }
}

function Get-AlertDestinations {
    <# ADR 0011 addendum: where alerts go. alert_destinations is 'kind:value' entries separated by ';' (chat:<upn>,
       channel:<team id>/<channel id>, email:<address>); alert_recipient, if set, is one more chat: entry. Repeats are kept
       once (first wins). A bad entry comes back as kind 'invalid' with a reason, so the others are still sent. #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Destinations, [AllowNull()][AllowEmptyString()][string]$Recipient)
    # Rules a flow expression can check too (no regular expressions in WDL): one '@' with text before it; a domain
    # containing '.' that neither starts nor ends with '.'; no space or tab.
    $isAddress = { param($v)
        $parts = $v.Split('@'); $dom = $parts[-1]
        $parts.Count -eq 2 -and $parts[0].Length -gt 0 -and $dom.Contains('.') -and -not $dom.StartsWith('.') -and -not $dom.EndsWith('.') -and -not $v.Contains(' ') -and -not $v.Contains("`t") }
    # A GUID's shape: 36 characters, '-' at 8, 13, 18 and 23, five parts.
    $isGuid = { param($t) $t.Length -eq 36 -and $t[8] -eq '-' -and $t[13] -eq '-' -and $t[18] -eq '-' -and $t[23] -eq '-' -and $t.Split('-').Count -eq 5 }
    $entries = @("$Destinations".Split(';') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    if ("$Recipient".Trim()) { $entries += "chat:$("$Recipient".Trim())" }
    $seen = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal); $out = [Collections.Generic.List[object]]::new()
    foreach ($e in $entries) {
        $bad = { param($reason) [pscustomobject]@{ kind = 'invalid'; entry = $e; reason = $reason; address = $null; teamId = $null; channelId = $null } }
        $i = $e.IndexOf(':')
        if ($i -lt 0) { $out.Add((& $bad 'no kind: start with chat:, channel: or email:')); continue }
        $kind = $e.Substring(0, $i).Trim().ToLowerInvariant(); $v = $e.Substring($i + 1).Trim()
        $d = switch ($kind) {
            { $_ -in 'chat', 'email' } {
                if (& $isAddress $v) { [pscustomobject]@{ kind = $kind; entry = $e; reason = $null; address = $v.ToLowerInvariant(); teamId = $null; channelId = $null } }
                else { & $bad 'not an email address' }
            }
            'channel' {
                $j = $v.IndexOf('/')
                if ($j -lt 0) { & $bad 'use channel:<team id>/<channel id>' }
                else {
                    $team = $v.Substring(0, $j).Trim(); $ch = $v.Substring($j + 1).Trim()
                    if (-not (& $isGuid $team)) { & $bad 'team id is not a GUID' }
                    elseif (-not $ch.StartsWith('19:') -or $ch.Length -le 3 -or $ch.Contains(' ')) { & $bad 'channel id should start with 19:' }
                    else { [pscustomobject]@{ kind = 'channel'; entry = $e; reason = $null; address = $null; teamId = $team.ToLowerInvariant(); channelId = $ch } }
                }
            }
            default { & $bad "unknown kind '$kind': use chat:, channel: or email:" }
        }
        $key = switch ($d.kind) { 'channel' { "channel:$($d.teamId)/$($d.channelId)" } 'invalid' { "invalid:$e" } default { "$($d.kind):$($d.address)" } }
        if (-not $seen.Add($key)) { continue }
        $out.Add($d)
    }
    $out.ToArray()
}

function ConvertTo-HtmlText([AllowNull()][string]$s) {
    # As the handler's replace() chain: & first, then < > and ".
    "$s".Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;')
}

function Get-AlertFooter([string]$Type) {
    if ($Type -eq 'assessment.rated') { 'Rating: generic impact (LLM) plus production and action-date bonuses. The action is written by an LLM: check it before acting.' }
    elseif ($Type -like 'regulatory.*') { $script:RegulatoryClaim } else { 'From Change Radar.' }
}

function Get-AlertActionTitle([string]$Type) {
    <# The heading over a card's action. A regulatory card has a next step, never a recommended action (ADR 0028). #>
    if ($Type -like 'regulatory.*') { 'Next step' } else { 'Recommended action' }
}

function Get-AlertEmail {
    <# ADR 0011 addendum: a card (Get-AlertCard fields) as an HTML email for an email: destination. Subject is the heading. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Card, [Parameter(Mandatory)][string]$Type)
    $h = { param($x) ConvertTo-HtmlText $x }
    $assets = @(@(Get-Prop $Card 'assets') | Where-Object { $_ })
    $more = [int](Get-Prop $Card 'more')
    $kd = "$(Get-Prop $Card 'keyDate')"; if (-not $kd) { $kd = 'none' }
    $facts = "Key date: $(& $h $kd)"
    $textLine = "$(Get-Prop $Card 'textLine')"; if ($textLine) { $facts += "<br>$(& $h $textLine)" }
    if ($assets.Count) { $facts += "<br>Affected: $(& $h ($assets -join ', '))$(if ($more -gt 0) { " and $more more" })" }
    $links = Get-Prop $Card 'links'
    $linkHtml = "<a href=`"$(& $h (Get-Prop $links 'app'))`">Open in Change Radar</a>"
    $src = "$(Get-Prop $links 'source')"; if ($src) { $linkHtml += " · <a href=`"$(& $h $src)`">Open source</a>" }
    $html = "<p><strong>$(& $h (Get-Prop $Card 'heading'))</strong></p><p>$(& $h (Get-Prop $Card 'why'))</p><p>$facts</p>" +
            "<p><strong>$(Get-AlertActionTitle $Type)</strong><br>$(& $h (Get-Prop $Card 'action'))</p><p>$linkHtml</p>" +
            "<p style=`"color:#666666;font-size:small`">$(& $h (Get-AlertFooter $Type))</p>"
    [pscustomobject]@{ subject = "$(Get-Prop $Card 'heading')"; html = $html }
}

Export-ModuleMember -Function Get-RecordEvents, Test-DeadlineApproaching, Test-RegulatoryDate, Format-RegulatoryDate, Get-DigestSectionNote, Get-AlertActionTitle, Get-EventHandlers, Get-AlertCard, Get-EffectiveImpact, Get-AssetLabel, Format-DigestLine, Get-DigestNeeds, Test-DigestNeedsOn, Format-DigestNeedsBlock, Get-DigestNeedsWords, Get-AlertDestinations, Get-AlertEmail, Get-AlertFooter
