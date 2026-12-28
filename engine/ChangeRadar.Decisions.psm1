#Requires -Version 7.0
<#
    Reference implementation of the decision log and the review dialog (ADR 0033; ADR 0042 item 1, the 'assigned'
    decision). Pure functions over plain objects: no tenant access, no clock. The Radar page's copy (between ENGINE:BEGIN
    and ENGINE:END in solutions/design/pages/radar-home/radar-home.tsx) must agree; both run tests/decisions/decisions.json.
#>
Set-StrictMode -Version Latest

$script:KindLabels = [ordered]@{ exposure_confirmed = 'Confirmed'; exposure_dismissed = 'Dismissed'; exposure_reopened = 'Reopened'; rating_overridden = 'Rating changed'; override_removed = 'Override removed'; assigned = 'Assigned' }
$script:ReasonLabels = [ordered]@{ not_in_use = 'Not in use'; sandbox_only = 'Sandbox only'; already_handled = 'Already handled'; owner_accepts_risk = 'Owner accepts the risk'; rating_too_high = 'Rating too high'; rating_too_low = 'Rating too low'; other = 'Other' }
$script:DismissReasons = 'not_in_use', 'sandbox_only', 'already_handled', 'owner_accepts_risk', 'other'
$script:RatingReasons = 'rating_too_high', 'rating_too_low', 'other'
$script:Ratings = 'critical', 'high', 'medium', 'low', 'none'
$script:StatusLabels = @{ new = 'New'; confirmed = 'Confirmed'; dismissed = 'Dismissed'; unmatched = 'No longer matches'; system = 'System' }
$script:StatusByKind = @{ exposure_confirmed = 'confirmed'; exposure_dismissed = 'dismissed'; exposure_reopened = 'new' }
$script:NoteMax = 2000
$script:NameMax = 400

function Get-Prop($o, [string]$name) { if ($null -eq $o) { return $null }; if ($o -is [Collections.IDictionary]) { return $o[$name] }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $null } }
function ConvertTo-Label([string]$code) { if (-not $code) { return '' }; $code.Substring(0, 1).ToUpperInvariant() + $code.Substring(1) }
function ConvertTo-UtcDay($d) {
    if (-not $d) { return $null }
    if ($d -is [datetime]) { return $d.ToUniversalTime().Date }
    [datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime.Date
}
function Format-LongDate($d) { $day = ConvertTo-UtcDay $d; if (-not $day) { return '' }; $day.ToString('d MMMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('en-GB')) }
function Test-DayText([string]$text) { $out = [datetime]::MinValue; [datetime]::TryParseExact($text, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::None, [ref]$out) }
function Get-Time($d) { if ($d -is [datetime]) { return $d.ToUniversalTime() }; [datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime }

function Get-DecisionKindLabel([string]$Kind) { if ($script:KindLabels.Contains($Kind)) { $script:KindLabels[$Kind] } else { $Kind } }
function Get-DecisionReasonLabel([string]$Reason) { if ($Reason -and $script:ReasonLabels.Contains($Reason)) { $script:ReasonLabels[$Reason] } else { "$Reason" } }

function Get-DecisionReasons {
    <# The reason codes the dialog offers for a kind of review: dismiss, override or remove_override. Confirming takes none. #>
    param([string]$Kind)
    switch ($Kind) { 'dismiss' { $script:DismissReasons } 'override' { $script:RatingReasons } 'remove_override' { $script:RatingReasons } default { @() } }
}

function Get-RatingChoices {
    <# The ratings offered as a new rating: every rating but the one shown now. #>
    param([string]$Current)
    @($script:Ratings | Where-Object { $_ -ne "$Current".ToLowerInvariant() })
}

function Format-Assignment {
    <# 'Lee Okafor, due 15 January 2027', 'Lee Okafor', 'Nobody, due 1 February 2027' or 'Nobody': the from and to of an assigned decision. #>
    param($Assignment)
    $name = "$(Get-Prop $Assignment 'assigneeName')".Trim(); $due = Get-Prop $Assignment 'dueBy'
    $who = if ($name) { $name } else { 'Nobody' }
    if ($due) { "$who, due $(Format-LongDate $due)" } else { $who }
}

function Test-SameAssignment($a, $b) {
    $ida = "$(Get-Prop $a 'assigneeId')".ToLowerInvariant(); $idb = "$(Get-Prop $b 'assigneeId')".ToLowerInvariant()
    $da = if (Get-Prop $a 'dueBy') { (ConvertTo-UtcDay (Get-Prop $a 'dueBy')).ToString('yyyy-MM-dd') } else { '' }
    $db = if (Get-Prop $b 'dueBy') { (ConvertTo-UtcDay (Get-Prop $b 'dueBy')).ToString('yyyy-MM-dd') } else { '' }
    $ida -eq $idb -and $da -eq $db
}

function Test-ReviewInput {
    <#
    .SYNOPSIS
        What the review dialog refuses: '' when the review can be recorded, otherwise the message to show.
    .PARAMETER Review
        kind (confirm | dismiss | override | remove_override), reason, note (or noteLength), newRating, assigneeId,
        assigneeName, dueBy (yyyy-MM-dd).
    .PARAMETER Context
        newExposures, openExposures (in the estate shown), rating (the rating shown), hasAssessment, overrideSet,
        assignment (the current one, or null).
    #>
    param($Review, $Context)
    $kind = "$(Get-Prop $Review 'kind')"; $reason = "$(Get-Prop $Review 'reason')"; $note = "$(Get-Prop $Review 'note')".Trim()
    $length = if ($null -ne (Get-Prop $Review 'noteLength')) { [int](Get-Prop $Review 'noteLength') } else { $note.Length }
    if ($kind -in 'dismiss', 'override', 'remove_override') {
        if ($kind -ne 'dismiss' -and -not (Get-Prop $Context 'hasAssessment')) { return 'This change has no rating for your estate yet, so there is no rating to change.' }
        if ($kind -eq 'remove_override' -and -not (Get-Prop $Context 'overrideSet')) { return "This rating hasn't been changed by a person, so there is nothing to remove." }
        if ($kind -eq 'dismiss' -and [int](Get-Prop $Context 'openExposures') -eq 0) { return 'Nothing here is waiting or confirmed, so there is nothing to dismiss.' }
        if (-not $reason -or (Get-DecisionReasons $kind) -notcontains $reason) { return 'Choose a reason.' }
        if ($reason -eq 'other' -and $length -eq 0) { return 'Add a note to say why, as the reason is Other.' }
        if ($kind -eq 'override') {
            $new = "$(Get-Prop $Review 'newRating')".ToLowerInvariant()
            if (-not $new -or (Get-RatingChoices "$(Get-Prop $Context 'rating')") -notcontains $new) { return 'Choose a new rating.' }
        }
    } elseif ($kind -eq 'confirm') {
        $name = "$(Get-Prop $Review 'assigneeName')".Trim(); $id = "$(Get-Prop $Review 'assigneeId')".Trim(); $due = "$(Get-Prop $Review 'dueBy')".Trim()
        if ($name -and -not $id) { return 'Choose the person from the list, or clear the name.' }
        if ($due -and -not (Test-DayText $due)) { return 'Give the due date as a date.' }
        $wanted = @{ assigneeId = $id; dueBy = $due }
        if ([int](Get-Prop $Context 'newExposures') -eq 0 -and (Test-SameAssignment $wanted (Get-Prop $Context 'assignment'))) { return "Nothing is waiting to be confirmed, and the assignment hasn't changed." }
    } elseif ($kind -ne 'reopen') { return 'Choose a decision.' }
    if ($length -gt $script:NoteMax) { return "The note can hold $($script:NoteMax.ToString('N0', [Globalization.CultureInfo]::InvariantCulture)) characters; this one has $($length.ToString('N0', [Globalization.CultureInfo]::InvariantCulture))." }
    ''
}

function Get-ReviewPlan {
    <#
    .SYNOPSIS
        What one review writes: the decision rows first, then the current state (ADR 0033 section 1). Returns error
        ('' or the message), decisions and updates; a refused review writes nothing.
    .PARAMETER Signal
        id, title.
    .PARAMETER Exposures
        The change's exposures: id, label (the asset's name, or the setting), status, source.
    .PARAMETER Assessment
        The change's assessment in the estate shown, or null: id, estateImpact, overrideImpact.
    .PARAMETER Assignment
        The current assignment in the estate shown, or null: assigneeId, assigneeName, dueBy.
    #>
    param([Parameter(Mandatory)]$Signal, [object[]]$Exposures = @(), $Assessment, [Parameter(Mandatory)][string]$Source, [Parameter(Mandatory)]$Review, $Assignment)
    $mine = @($Exposures | Where-Object { $_ -and "$(Get-Prop $_ 'source')" -eq $Source })
    $new = @($mine | Where-Object { "$(Get-Prop $_ 'status')" -eq 'new' })
    $open = @($mine | Where-Object { @('new', 'confirmed') -contains "$(Get-Prop $_ 'status')" })
    $override = "$(Get-Prop $Assessment 'overrideImpact')"; $estate = "$(Get-Prop $Assessment 'estateImpact')"
    $rating = if ($override) { $override } else { $estate }
    $kind = "$(Get-Prop $Review 'kind')"
    $context = @{ newExposures = $new.Count; openExposures = $open.Count; rating = $rating; hasAssessment = [bool]$Assessment; overrideSet = [bool]$override; assignment = $Assignment }
    $fail = { param($m) [pscustomobject]@{ error = $m; decisions = @(); updates = @() } }
    $problem = Test-ReviewInput $Review $context
    if ($problem) { return (& $fail $problem) }
    $title = "$(Get-Prop $Signal 'title')"; $note = "$(Get-Prop $Review 'note')".Trim(); if (-not $note) { $note = $null }
    $reason = if ($kind -eq 'confirm' -or $kind -eq 'reopen') { $null } else { "$(Get-Prop $Review 'reason')" }
    $cut = { param($s) if ($s.Length -gt $script:NameMax) { $s.Substring(0, $script:NameMax) } else { $s } }
    $row = { param($k, $exposure, $assessment, $record, $from, $to)
        $name = if ($record) { "$(Get-DecisionKindLabel $k): $record · $title" } else { "$(Get-DecisionKindLabel $k): $title" }
        [ordered]@{ kind = $k; signal = (Get-Prop $Signal 'id'); exposure = $exposure; assessment = $assessment; name = (& $cut $name); from = $from; to = $to; reason = $reason; note = $note; source = $Source } }
    $decisions = [Collections.Generic.List[object]]::new(); $updates = [Collections.Generic.List[object]]::new()
    $setStatus = { param($e, $k)
        $to = $script:StatusByKind[$k]
        $decisions.Add((& $row $k (Get-Prop $e 'id') $null "$(Get-Prop $e 'label')" $script:StatusLabels["$(Get-Prop $e 'status')"] $script:StatusLabels[$to]))
        $updates.Add([ordered]@{ table = 'exposure'; id = (Get-Prop $e 'id'); status = $to }) }
    switch ($kind) {
        'confirm' {
            foreach ($e in $new) { & $setStatus $e 'exposure_confirmed' }
            $id = "$(Get-Prop $Review 'assigneeId')".Trim(); $name = "$(Get-Prop $Review 'assigneeName')".Trim(); $due = "$(Get-Prop $Review 'dueBy')".Trim()
            $wanted = [ordered]@{ assigneeId = $(if ($id) { $id } else { $null }); assigneeName = $(if ($id) { $name } else { $null }); dueBy = $(if ($due) { $due } else { $null }) }
            if (-not (Test-SameAssignment $wanted $Assignment)) {
                $d = & $row 'assigned' $null (Get-Prop $Assessment 'id') '' (Format-Assignment $Assignment) (Format-Assignment $wanted)
                foreach ($k in $wanted.Keys) { $d[$k] = $wanted[$k] }
                $decisions.Add($d)
            }
        }
        'dismiss' { foreach ($e in $open) { & $setStatus $e 'exposure_dismissed' } }
        'reopen' {
            $e = @($mine | Where-Object { "$(Get-Prop $_ 'id')" -eq "$(Get-Prop $Review 'exposureId')" -and "$(Get-Prop $_ 'status')" -eq 'dismissed' })
            if (-not $e) { return (& $fail 'Only a dismissed item can be reopened.') }
            & $setStatus $e[0] 'exposure_reopened'
        }
        'override' {
            $to = "$(Get-Prop $Review 'newRating')".ToLowerInvariant()
            $decisions.Add((& $row 'rating_overridden' $null (Get-Prop $Assessment 'id') '' (ConvertTo-Label $rating) (ConvertTo-Label $to)))
            $updates.Add([ordered]@{ table = 'assessment'; id = (Get-Prop $Assessment 'id'); overrideImpact = $to; overrideReason = "$(Get-DecisionReasonLabel $reason)$(if ($note) { ": $note" })" })
        }
        'remove_override' {
            $decisions.Add((& $row 'override_removed' $null (Get-Prop $Assessment 'id') '' (ConvertTo-Label $override) (ConvertTo-Label $estate)))
            $updates.Add([ordered]@{ table = 'assessment'; id = (Get-Prop $Assessment 'id'); overrideImpact = $null; overrideReason = $null })
        }
    }
    [pscustomobject]@{ error = ''; decisions = $decisions.ToArray(); updates = $updates.ToArray() }
}

function Get-CurrentAssignment {
    <# The newest 'assigned' decision in the estate shown, as assigneeId, assigneeName and dueBy; $null when there is none,
       or when it names nobody and no date. Decisions: kind, source, createdOn, assigneeId, assigneeName, dueBy. #>
    param([object[]]$Decisions = @(), [Parameter(Mandatory)][string]$Source)
    $last = @($Decisions | Where-Object { $_ -and "$(Get-Prop $_ 'kind')" -eq 'assigned' -and "$(Get-Prop $_ 'source')" -eq $Source } | Sort-Object { Get-Time (Get-Prop $_ 'createdOn') } | Select-Object -Last 1)
    if (-not $last) { return $null }
    $id = Get-Prop $last[0] 'assigneeId'; $due = Get-Prop $last[0] 'dueBy'
    if (-not $id -and -not $due) { return $null }
    [pscustomobject]@{ assigneeId = $(if ($id) { "$id" } else { $null }); assigneeName = $(if ($id) { "$(Get-Prop $last[0] 'assigneeName')" } else { $null }); dueBy = $(if ($due) { (ConvertTo-UtcDay $due).ToString('yyyy-MM-dd') } else { $null }) }
}

function Test-Overdue {
    <# Overdue: the due day is before today. #>
    param($DueBy, [datetime]$Today = [datetime]::UtcNow.Date)
    if (-not $DueBy) { return $false }
    (ConvertTo-UtcDay $DueBy) -lt $Today.Date
}

function Get-AssignmentView {
    <# What the page shows beside an item: assigned, assigneeId, text ('Nobody yet', the name, with '(you)' for the person
       signed in), due ('–', the date, with ': overdue') and overdue. #>
    param([object[]]$Decisions = @(), [Parameter(Mandatory)][string]$Source, [datetime]$Today = [datetime]::UtcNow.Date, [string]$Me = '')
    $a = Get-CurrentAssignment -Decisions $Decisions -Source $Source
    if (-not $a) { return [pscustomobject]@{ assigned = $false; assigneeId = $null; text = 'Nobody yet'; due = '–'; overdue = $false } }
    $late = Test-Overdue $a.dueBy $Today
    $text = if ($a.assigneeId) { "$($a.assigneeName)$(if ($Me -and $a.assigneeId -ieq $Me) { ' (you)' })" } else { 'Nobody yet' }
    $due = if ($a.dueBy) { "$(Format-LongDate $a.dueBy)$(if ($late) { ': overdue' })" } else { '–' }
    [pscustomobject]@{ assigned = $true; assigneeId = $a.assigneeId; text = $text; due = $due; overdue = $late }
}

function Format-DigestAssignment {
    <# The weekly digest's words for a change's current assignment in the estate shown (ADR 0042 item 1; the mock-up,
       section 4): 'Assigned to Sam Taylor', then ', due 15 January 2027' or, once the due day has passed, ', overdue'.
       A date with no person reads 'Nobody yet, due 1 February 2027'. '' when nothing is assigned. The same rules as the
       page's (Get-CurrentAssignment, Test-Overdue); the digest flows' Line_parts step must agree. Not used on fixed text
       (Get-DigestNeeds). #>
    param([object[]]$Decisions = @(), [Parameter(Mandatory)][string]$Source, [datetime]$Today = [datetime]::UtcNow.Date)
    $a = Get-CurrentAssignment -Decisions $Decisions -Source $Source
    if (-not $a) { return '' }
    $who = if (-not $a.assigneeId) { 'Nobody yet' } elseif ("$($a.assigneeName)".Trim()) { "Assigned to $("$($a.assigneeName)".Trim())" } else { 'Assigned' }
    if (-not $a.dueBy) { return $who }
    if (Test-Overdue $a.dueBy $Today) { "$who, overdue" } else { "$who, due $(Format-LongDate $a.dueBy)" }
}

function Format-WaitingLine {
    <# The 'Waiting for you' line (after its bold lead) and its link; both empty when nothing is assigned to you. #>
    param([int]$Mine, [int]$Late)
    if ($Mine -le 0) { return [pscustomobject]@{ text = ''; link = '' } }
    $what = if ($Mine -eq 1) { '1 change is assigned to you' } else { "$Mine changes are assigned to you" }
    $lateWords = if ($Late -le 0) { '' } elseif ($Mine -eq 1) { ', and it is overdue' } else { ", and $Late $(if ($Late -eq 1) { 'is' } else { 'are' }) overdue" }
    [pscustomobject]@{ text = "$what$lateWords."; link = $(if ($Mine -eq 1) { 'Show it' } else { 'Show them' }) }
}

function Get-DecisionMismatches {
    <# Exposures whose newest confirm, dismiss or reopen decision disagrees with their status (install test, ADR 0033
       section 1). Only New, Confirmed and Dismissed are a person's statuses; an exposure with no such decision is skipped. #>
    param([object[]]$Exposures = @(), [object[]]$Decisions = @())
    $latest = @{}
    foreach ($d in @($Decisions | Where-Object { $_ -and $script:StatusByKind.ContainsKey("$(Get-Prop $_ 'kind')") -and (Get-Prop $_ 'exposure') } | Sort-Object { Get-Time (Get-Prop $_ 'createdOn') })) { $latest["$(Get-Prop $d 'exposure')"] = $script:StatusByKind["$(Get-Prop $d 'kind')"] }
    @(foreach ($e in @($Exposures | Where-Object { $_ })) {
            $id = "$(Get-Prop $e 'id')"; $status = "$(Get-Prop $e 'status')"
            if ($latest.ContainsKey($id) -and @('new', 'confirmed', 'dismissed') -contains $status -and $latest[$id] -ne $status) { [pscustomobject]@{ exposure = $id; status = $status; decided = $latest[$id] } }
        })
}

function Select-RecentDecisions {
    <# The decisions the Obligations view lists: the estate shown, one kind when given, the last Days days when given
       (today counts, so do the Days before it), newest first. Returns ids. #>
    param([object[]]$Decisions = @(), [Parameter(Mandatory)][string]$Source, [string]$Kind = '', [int]$Days = 0, [datetime]$Today = [datetime]::UtcNow.Date)
    $from = $Today.Date.AddDays(-$Days)
    @($Decisions | Where-Object { $_ -and "$(Get-Prop $_ 'source')" -eq $Source -and (-not $Kind -or "$(Get-Prop $_ 'kind')" -eq $Kind) -and ($Days -le 0 -or (Get-Time (Get-Prop $_ 'createdOn')) -ge $from) } |
            Sort-Object @{ Expression = { Get-Time (Get-Prop $_ 'createdOn') }; Descending = $true } | ForEach-Object { Get-Prop $_ 'id' })
}

function Get-ReviewState {
    <#
    .SYNOPSIS
        Whether a person has reviewed a change, from its decisions in the estate shown (ADR 0042 item 3): state
        (not_reviewed, reviewed, dismissed or fixed), text (the page and the card), short and day (the digest, which
        writes them as 'short, day': Get-DigestNeeds) and earlier.
    .DESCRIPTION
        The newest of two things shows: the latest confirm or dismiss (a reopen puts the change back to waiting), and
        the latest rating change (taking the changed rating off again cancels it). An assignment is not a review.
        FixedText (ADR 0043, proposed): the texts are Change Radar's own, so the line says so, and the review that was
        showing is given as 'earlier', for the earlier assessment.
        day is the day of the decision that shows, in UTC, written as text writes it ('18 December 2026'); '' when
        nobody has reviewed the change, and on fixed text.
        Decisions: kind, source, createdOn, by (who recorded it), to (the new rating's label), reason (code).
    #>
    param([object[]]$Decisions = @(), [Parameter(Mandatory)][string]$Source, [switch]$FixedText)
    $exposure = $null; $rating = $null
    foreach ($x in @($Decisions | Where-Object { $_ -and "$(Get-Prop $_ 'source')" -eq $Source } | Sort-Object { Get-Time (Get-Prop $_ 'createdOn') })) {
        switch ("$(Get-Prop $x 'kind')") {
            'exposure_confirmed' { $exposure = $x }
            'exposure_dismissed' { $exposure = $x }
            'exposure_reopened' { $exposure = $null }
            'rating_overridden' { $rating = $x }
            'override_removed' { $rating = $null }
        }
    }
    $last = if ($exposure -and $rating) { if ((Get-Time (Get-Prop $rating 'createdOn')) -gt (Get-Time (Get-Prop $exposure 'createdOn'))) { $rating } else { $exposure } } elseif ($rating) { $rating } else { $exposure }
    $state = 'not_reviewed'; $text = "Not yet reviewed: written by AI from your estate's facts"; $short = 'Not yet reviewed'; $day = ''
    if ($last) {
        $by = "$(Get-Prop $last 'by')".Trim(); $day = Format-LongDate (Get-Prop $last 'createdOn')
        $reason = Get-DecisionReasonLabel "$(Get-Prop $last 'reason')"; $why = if ($reason) { " ($reason)" } else { '' }
        if ("$(Get-Prop $last 'kind')" -eq 'exposure_dismissed') {
            $state = 'dismissed'; $short = if ($by) { "Dismissed by $by" } else { 'Dismissed' }; $text = "$short, $day$why"
        }
        else {
            $state = 'reviewed'; $short = if ($by) { "Reviewed by $by" } else { 'Reviewed' }
            $what = if ("$(Get-Prop $last 'kind')" -eq 'rating_overridden') { "rating changed to $(Get-Prop $last 'to')$why" } else { 'confirmed' }
            $text = "$short, $($day): $what"
        }
    }
    if ($FixedText) { return [pscustomobject]@{ state = 'fixed'; text = 'Fixed text from Change Radar, not AI'; short = ''; day = ''; earlier = $(if ($last) { $text } else { '' }) } }
    [pscustomobject]@{ state = $state; text = $text; short = $short; day = $day; earlier = '' }
}

Export-ModuleMember -Function Get-ReviewState, Get-DecisionKindLabel, Get-DecisionReasonLabel, Get-DecisionReasons, Get-RatingChoices, Format-Assignment, Test-ReviewInput, Get-ReviewPlan, Get-CurrentAssignment, Test-Overdue, Get-AssignmentView, Format-DigestAssignment, Format-WaitingLine, Get-DecisionMismatches, Select-RecentDecisions, Format-LongDate
