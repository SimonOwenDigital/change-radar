#Requires -Version 7.0
<#
    Change Radar reference engine: readable text from a collected summary (HTML for Message Center and blog items).
    Plain string steps only, no XML or regex, so the Readable summary flow can run exactly the same steps in WDL and
    malformed HTML can't make it fail. Cases: tests/text/readable.json.
#>
Set-StrictMode -Version Latest

# Each step is (find, replace), applied in order with ordinal, case-sensitive replacement, as WDL replace() does.
$script:BlockBreaks = @('</p>', '</li>', '</div>', '</tr>', '</h1>', '</h2>', '</h3>', '</h4>', '</h5>', '</h6>', '<br />', '<br/>', '<br>')
$script:Entities = [ordered]@{ '&nbsp;' = ' '; '&lt;' = '<'; '&gt;' = '>'; '&quot;' = '"'; '&#39;' = "'"; '&rsquo;' = [string][char]0x2019; '&lsquo;' = [string][char]0x2018
    '&ldquo;' = [string][char]0x201C; '&rdquo;' = [string][char]0x201D; '&mdash;' = [string][char]0x2014; '&ndash;' = [string][char]0x2013; '&hellip;' = [string][char]0x2026
    # Numeric forms WordPress feeds use (the Power Platform blog, 2026-11-22). The flow takes this table from Get-ReadableEntities.
    '&#160;' = ' '; '&#8216;' = [string][char]0x2018; '&#8217;' = [string][char]0x2019; '&#8220;' = [string][char]0x201C; '&#8221;' = [string][char]0x201D
    '&#8211;' = [string][char]0x2013; '&#8212;' = [string][char]0x2014; '&#8230;' = [string][char]0x2026
    '&#038;' = '&'; '&amp;' = '&' }

function Get-ReadableEntities { <# The entity table, in decoding order (ampersands last), for the readable summary flow. #> $script:Entities }

function ConvertTo-ReadableText {
    param([AllowEmptyString()][AllowNull()][string]$Html)
    $s = "$Html"
    $s = $s.Replace("`r", ' ').Replace("`n", ' ')
    # A style block's contents go with its tags (ADR 0041): everything from '<style' up to the next '</style>'. One that
    # never closes keeps its contents, so a stray tag can't lose the rest of a notice.
    $blocks = $s.Split('<style')
    $s = $blocks[0] + (($blocks | Select-Object -Skip 1 | ForEach-Object { $i = $_.IndexOf('</style>'); if ($i -ge 0) { $_.Substring($i + 8) } else { '<style' + $_ } }) -join '')
    foreach ($b in $script:BlockBreaks) { $s = $s.Replace($b, "`n") }
    $s = $s.Replace('<li>', [string][char]0x2022 + ' ')
    # Remove the remaining tags: everything from '<' up to the next '>'.
    $parts = $s.Split('<')
    $s = $parts[0] + (($parts | Select-Object -Skip 1 | ForEach-Object { $i = $_.IndexOf('>'); if ($i -ge 0) { $_.Substring($i + 1) } else { '<' + $_ } }) -join '')
    foreach ($k in $script:Entities.Keys) { $s = $s.Replace($k, $script:Entities[$k]) }
    foreach ($n in 1..4) { $s = $s.Replace('  ', ' ') }
    foreach ($n in 1..2) { $s = $s.Replace(" `n", "`n").Replace("`n ", "`n") }
    foreach ($n in 1..3) { $s = $s.Replace("`n`n`n", "`n`n") }
    $s.Trim()
}

# ---------- The date a notice gives in its text (ADR 0041). Cases: tests/dates/text-dates.json ----------
# Written so that a flow can run the same steps with no pattern matching: every day in the allowed range is written out as
# Microsoft writes it ('March 9, 2027') and the ones the text contains are kept.
$script:EndingWords = @('retire', 'retiring', 'deprecat', 'no longer', 'end of support', 'end of availability', 'stop working', 'will stop', 'be removed', 'be deleted', 'be disabled', 'be turned off', 'unavailable')
$script:ActByWords = @('before', 'prior to', 'until')
$script:SkipWords = @('rollout', 'roll out', 'rolls out', 'rolled out', 'rolling out', 'general availability', 'public preview', 'complete by', 'no longer need')
$script:TextDateDays = 1095
$script:Bullet = [string][char]0x2022
$script:Invariant = [Globalization.CultureInfo]::InvariantCulture

function Get-TextDateWords { <# The three word lists, for the flows and the page's parity check. #> [pscustomobject]@{ ending = $script:EndingWords; actBy = $script:ActByWords; skip = $script:SkipWords; days = $script:TextDateDays } }
function ConvertTo-TextDay($d) { if (-not $d) { return $null }; if ($d -is [datetime]) { return $d.ToUniversalTime().Date }; [datetimeoffset]::Parse("$d", $script:Invariant, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime.Date }

function Get-TextSentences {
    <# One sentence at a time: a sentence ends at a full stop and a space, or at a line break; a leading bullet is dropped. #>
    param([AllowNull()][AllowEmptyString()][string]$Text)
    foreach ($p in "$Text".Replace("`r", '').Replace('. ', ".`n").Split("`n")) {
        $s = $p.Trim(); if ($s.StartsWith($script:Bullet, [StringComparison]::Ordinal)) { $s = $s.Substring(1).Trim() }
        if ($s) { $s }
    }
}

function Get-TextDate {
    <# The date a Message Center notice gives only in its text, and the first sentence that counts for it; both $null when
       there is none. A date counts when it is written in full, is later than the key date and at most 1,095 days after
       today, and its sentence holds an ending word or has 'before', 'prior to' or 'until' directly in front of it, and no
       word to skip. Of the dates that count: the next one still to come (today included), or the last when all have passed. #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Text, $KeyDate, [datetime]$Today = [datetime]::UtcNow.Date, [string]$Source = 'graph_mc')
    $none = [pscustomobject]@{ textDate = $null; sentence = $null }
    $key = ConvertTo-TextDay $KeyDate
    if ($Source -ne 'graph_mc' -or -not $Text -or -not $key) { return $none }
    $count = [int]$Today.Date.AddDays($script:TextDateDays).Subtract($key).TotalDays
    if ($count -lt 1) { return $none }
    $sentences = @(Get-TextSentences $Text | Where-Object { $low = $_.ToLowerInvariant(); -not @($script:SkipWords | Where-Object { $low.Contains($_) }) })
    $counted = foreach ($i in 1..$count) {
        $day = $key.AddDays($i); $written = $day.ToString('MMMM d, yyyy', $script:Invariant)
        if (-not $Text.Contains($written, [StringComparison]::Ordinal)) { continue }
        $in = $written.ToLowerInvariant()
        $first = $sentences | Where-Object {
            $low = $_.ToLowerInvariant()
            $_.Contains($written, [StringComparison]::Ordinal) -and (@($script:EndingWords | Where-Object { $low.Contains($_) }) -or @($script:ActByWords | Where-Object { $low.Contains("$_ $in") }))
        } | Select-Object -First 1
        if ($first) { [pscustomobject]@{ day = $day; sentence = $first } }
    }
    $counted = @($counted); if (-not $counted) { return $none }
    $pick = @($counted | Where-Object { $_.day -ge $Today.Date }) | Select-Object -First 1
    if (-not $pick) { $pick = $counted[-1] }
    [pscustomobject]@{ textDate = $pick.day.ToString('yyyy-MM-dd'); sentence = $pick.sentence }
}

function Format-TextDateLine {
    <# The line that shows both dates and says where the second came from (ADR 0041, decision 4); '' with no date in the text.
       Nothing calls the second date a deadline. #>
    param($KeyDate, $ActionRequired, $TextDate)
    $key = ConvertTo-TextDay $KeyDate; $text = ConvertTo-TextDay $TextDate
    if (-not $key -or -not $text) { return '' }
    $show = { param($d) $d.ToString('d MMMM yyyy', $script:Invariant) }
    if ($ActionRequired) { "Action required by $(& $show $key). The text also gives $(& $show $text)." } else { "Published $(& $show $key). The text gives $(& $show $text)." }
}

Export-ModuleMember -Function ConvertTo-ReadableText, Get-ReadableEntities, Get-TextDate, Get-TextSentences, Get-TextDateWords, Format-TextDateLine
