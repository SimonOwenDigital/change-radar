#Requires -Version 7.0
<#
    Change Radar reference engine: say when a source stops (ADR 0039). Which sources are expected to run, whether a
    collection run was a good one, what one check of the sources leaves in crdr_sourcestatus and whether it raises
    collection.stopped, and the line the Radar page shows above "Needs you". Pure functions: no Dataverse, no clock (the
    time of the check is passed in). The Check sources flow, setup/Test-Install.ps1 and the Radar page must agree.
    Cases: tests/sources/sources.json.
#>
Set-StrictMode -Version Latest

$script:Invariant = [Globalization.CultureInfo]::InvariantCulture
# Everything setup/Test-Install.ps1 expects to run (ADR 0039, decision 2). Polled sources run many times a day; the rest
# run once, in the morning. 'inText' is the name inside a sentence.
$script:Fixed = @(
    [pscustomobject]@{ key = 'service-health'; name = 'Service health'; inText = 'service health'; polled = $true }
    [pscustomobject]@{ key = 'message-center'; name = 'Message Center'; inText = 'Message Center'; polled = $true }
    [pscustomobject]@{ key = 'roadmap'; name = 'Roadmap'; inText = 'the roadmap'; polled = $false }
    [pscustomobject]@{ key = 'estate-inventory'; name = 'Estate inventory'; inText = 'the estate inventory'; polled = $false }
    [pscustomobject]@{ key = 'horizons'; name = 'Horizons'; inText = 'horizons'; polled = $false }
    [pscustomobject]@{ key = 'fingerprint'; name = 'Fingerprinting'; inText = 'fingerprinting'; polled = $false }
    [pscustomobject]@{ key = 'match'; name = 'Matching'; inText = 'matching'; polled = $false }
    [pscustomobject]@{ key = 'assess'; name = 'Rating'; inText = 'rating'; polled = $false }
)
$script:Detail = [pscustomobject]@{ key = 'dataverse-detail'; name = 'Dataverse detail'; inText = 'Dataverse detail'; polled = $false }
$script:ScopeStates = @('failed', 'timedout', 'cancelled', 'aborted', 'skipped', 'not run')
$script:NoRun = 'No run was recorded.'
$script:ReadNothingLead = 'Read nothing: '   # leads the table's cell for a source whose latest run succeeded but read nothing (ADR 0044)
$script:PausedHours = 8          # the checks themselves have paused: every count starts again (decision 4)
$script:RemindHours = 7 * 24 - 1 # 7 days after the last event, less an hour so that the same check a week later sends it
$script:JudgedFromHour = 10      # daily sources are judged once the morning's runs have finished (decision 4)

function Get-Prop($o, [string]$name) { if ($null -eq $o) { return $null }; if ($o -is [Collections.IDictionary]) { return $o[$name] }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $null } }
function ConvertTo-Utc($d) { if (-not $d) { return $null }; if ($d -is [datetime]) { return $d.ToUniversalTime() }; [datetimeoffset]::Parse("$d", $script:Invariant, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime }
function Format-Utc($d) { $u = ConvertTo-Utc $d; if ($u) { $u.ToString('yyyy-MM-ddTHH:mm:ssZ', $script:Invariant) } else { $null } }

function Get-SourceCatalogue { <# The fixed sources and Dataverse detail, with their names, for the flow generator and the page's parity check. #> @($script:Fixed) + $script:Detail }
function Get-SourceCheckConstants { [pscustomobject]@{ pausedHours = $script:PausedHours; remindHours = $script:RemindHours; judgedFromHour = $script:JudgedFromHour; noRun = $script:NoRun; scopeStates = $script:ScopeStates } }

function Get-ExpectedSources {
    <# The sources expected to run: the fixed ones, Dataverse detail when detail_environments is set, and each feed that is
       switched on, as 'feed:<key>'. Feeds: objects with key, name and active. #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$DetailEnvironments, [object[]]$Feeds = @())
    $out = [Collections.Generic.List[object]]::new(); foreach ($f in $script:Fixed) { $out.Add($f) }
    if ("$DetailEnvironments".Trim()) { $out.Add($script:Detail) }
    foreach ($f in @($Feeds | Where-Object { $_ -and (Get-Prop $_ 'active') })) {
        $key = "$(Get-Prop $f 'key')"; $name = "$(Get-Prop $f 'name')"; if (-not $name) { $name = $key }
        $out.Add([pscustomobject]@{ key = "feed:$key"; name = $name; inText = $name; polled = $false })
    }
    $out.ToArray()
}

function Get-RunVerdict {
    <# What a collection run's name and gaps say about it, by the rule setup/Test-Install.ps1 reports with. Case is ignored,
       as Dataverse ignores it. good; redirected (a feed that followed a redirect: it still works); incomplete (an estate run
       that saved what changed but marked nothing as gone, ADR 0040); failed; collect-failed; shape-changed (the run
       succeeds but reads nothing). #>
    param([AllowNull()][AllowEmptyString()][string]$Name, [AllowNull()][AllowEmptyString()][string]$Gaps)
    $n = "$Name".ToLowerInvariant(); $g = "$Gaps".ToLowerInvariant()
    if ($n.StartsWith('incomplete ')) { return 'incomplete' }
    if ($n.Contains('failed')) { return 'failed' }
    foreach ($s in $script:ScopeStates) { if ($g.Contains("collect $s") -or $g.Contains("collect scope: $s")) { return 'collect-failed' } }
    if ($g.Contains('page shape changed')) { return 'shape-changed' }
    if ($g.Contains('address redirects to')) { return 'redirected' }
    'good'
}
function Test-GoodRun([AllowNull()][AllowEmptyString()][string]$Name, [AllowNull()][AllowEmptyString()][string]$Gaps) { (Get-RunVerdict $Name $Gaps) -in 'good', 'redirected' }

function Test-ReadNothing {
    <# Whether a stopped source's latest run succeeded but read nothing, that is, no row in scope (ADR 0044; 0.6.1), judged from its stored latest
       error (crdr_latesterror): the run's name, then ' | ' and its gaps when it has any. Three things must all hold.
       1. The verdict read back from that text is 'shape-changed': the name ends at the first ' | ', and the rest are the
          gaps. So a run that failed as well, or was incomplete, is not one that read nothing; nor is 'No run was recorded.'.
       2. The name says 'in scope 0,'. Every feed collector names its run 'feed <key> <time>: in scope <n>, new or changed
          <m>' (or '...: unchanged', a run that writes no gap), and only the feed collectors write a 'page shape changed'
          gap. A page can be partly read (ADR 0044, items 1 and 5: a table without its column or its heading date is not
          read, other matching tables are). Where the other tables gave a row in scope, the run says 'in scope 1' or more,
          it did not read nothing, and it is shown as before 0.6.1. Where they gave none, it says 'in scope 0,' and is
          marked, though rows were read: the count is of rows in scope. A name with no count is not taken as having read
          nothing either: the rule never says 'read nothing' of a run that read a row in scope.
       3. The text, as stored (before it is lower-cased), is shorter than the 4,000 characters the row stores. A text that fills them may have been cut, and what
          was cut may have said the run failed (the collectors write 'collect Failed' last).
       The source status row has no column for this, so it is worked out from the row's whole text by the Check sources
       flow, the Radar page and this function alike, and the event carries the answer: the card never looks for it in text
       cut to 300. #>
    param([AllowNull()][AllowEmptyString()][string]$LatestError)
    $t = "$LatestError"; $i = $t.IndexOf(' | ', [StringComparison]::Ordinal)
    if ($i -lt 0 -or $t.Length -ge 4000) { return $false }
    $name = $t.Substring(0, $i)
    if (-not $name.ToLowerInvariant().Contains('in scope 0,')) { return $false }
    (Get-RunVerdict $name $t.Substring($i + 3)) -eq 'shape-changed'
}

function Invoke-SourceCheck {
    <# One check of the sources (ADR 0039, decisions 3 to 6).
       Expected: from Get-ExpectedSources. Runs: collection runs with collector, name, gaps and startedOn. Rows: the
       crdr_sourcestatus rows as the last check left them (source, name, state, firstWatched, lastGoodRun, latestError,
       stoppedOn, lastReported, lastChecked).
       Returns rows (one for each expected source), removed (the sources no longer expected) and event ($null, or the
       stopped sources and why it is raised: 'new' or 'reminder'). #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][datetime]$Now, [object[]]$Expected = @(), [object[]]$Runs = @(), [object[]]$Rows = @(), [int]$StoppedHours = 48, [int]$PolledHours = 6)
    $now = $Now.ToUniversalTime()
    $from = $now.AddHours(-([Math]::Max($StoppedHours, $PolledHours) + 24))   # how far back runs are read
    $recent = @($Runs | Where-Object { (ConvertTo-Utc (Get-Prop $_ 'startedOn')) -ge $from } | Sort-Object { ConvertTo-Utc (Get-Prop $_ 'startedOn') } -Descending)
    $checked = @($Rows | ForEach-Object { ConvertTo-Utc (Get-Prop $_ 'lastChecked') } | Where-Object { $_ } | Sort-Object -Descending)
    $paused = $checked.Count -gt 0 -and $now.Subtract($checked[0]).TotalHours -gt $script:PausedHours
    $out = foreach ($s in $Expected) {
        $row = $Rows | Where-Object { "$(Get-Prop $_ 'source')" -eq $s.key } | Select-Object -First 1
        $mine = @($recent | Where-Object { "$(Get-Prop $_ 'collector')" -eq $s.key })
        $good = $mine | Where-Object { Test-GoodRun (Get-Prop $_ 'name') (Get-Prop $_ 'gaps') } | Select-Object -First 1
        $lastGood = @(@((ConvertTo-Utc (Get-Prop $row 'lastGoodRun')), $(if ($good) { ConvertTo-Utc (Get-Prop $good 'startedOn') })) | Where-Object { $_ } | Sort-Object -Descending) | Select-Object -First 1
        $watched = if ($row -and -not $paused) { ConvertTo-Utc (Get-Prop $row 'firstWatched') } else { $now }
        $start = if ($lastGood -and $lastGood -gt $watched) { $lastGood } else { $watched }
        $was = [bool]($row -and -not $paused -and "$(Get-Prop $row 'state')" -eq 'stopped')
        $over = $now.Subtract($start).TotalHours -ge $(if ($s.polled) { $PolledHours } else { $StoppedHours })
        $stopped = $over -and ($s.polled -or $was -or $now.Hour -ge $script:JudgedFromHour)
        $bad = $mine | Where-Object { -not (Test-GoodRun (Get-Prop $_ 'name') (Get-Prop $_ 'gaps')) -and (-not $lastGood -or (ConvertTo-Utc (Get-Prop $_ 'startedOn')) -gt $lastGood) } | Select-Object -First 1
        $problem = if (-not $stopped) { $null } elseif ($bad) { $g = "$(Get-Prop $bad 'gaps')".Trim(); $t = if ($g) { "$(Get-Prop $bad 'name') | $g" } else { "$(Get-Prop $bad 'name')" }; if ($t.Length -gt 4000) { $t.Substring(0, 4000) } else { $t } } else { $script:NoRun }
        [pscustomobject]@{ source = $s.key; name = $s.name; state = $(if ($stopped) { 'stopped' } else { 'working' }); firstWatched = (Format-Utc $watched); lastGoodRun = (Format-Utc $lastGood)
            latestError = $problem; stoppedOn = $(if (-not $stopped) { $null } elseif ($was) { Format-Utc (Get-Prop $row 'stoppedOn') } else { Format-Utc $now })
            lastReported = $(if ($stopped -and $was) { Format-Utc (Get-Prop $row 'lastReported') } else { $null }); lastChecked = (Format-Utc $now); newly = ($stopped -and -not $was) }
    }
    $out = @($out); $down = @($out | Where-Object state -eq 'stopped')
    $reason = $null
    if (@($down | Where-Object newly)) { $reason = 'new' }
    elseif ($down) {
        $last = @($down | ForEach-Object { ConvertTo-Utc $_.lastReported } | Where-Object { $_ } | Sort-Object -Descending) | Select-Object -First 1
        if (-not $last -or $now.Subtract($last).TotalHours -ge $script:RemindHours) { $reason = 'reminder' }
    }
    if ($reason) { foreach ($r in $down) { $r.lastReported = Format-Utc $now } }
    $event = if ($reason) { [pscustomobject]@{ reason = $reason; sources = @($down | ForEach-Object { [pscustomobject]@{ source = $_.source; name = $_.name; lastGoodRun = $_.lastGoodRun; latestError = $_.latestError; readNothing = (Test-ReadNothing $_.latestError) } }) } } else { $null }
    $keys = @($Expected | ForEach-Object key)
    [pscustomobject]@{ rows = @($out | Select-Object source, name, state, firstWatched, lastGoodRun, latestError, stoppedOn, lastReported, lastChecked)
        removed = @($Rows | ForEach-Object { "$(Get-Prop $_ 'source')" } | Where-Object { $_ -notin $keys }); event = $event }
}

# ---------- what people read ----------
function Get-SourceInText([string]$Key, [string]$Name) {
    $f = @(Get-SourceCatalogue) | Where-Object key -eq $Key | Select-Object -First 1
    if ($f) { $f.inText } else { $Name }
}
function Join-SourceNames {
    <# 'A', 'A and B', 'A, B and C'; past three, the first three 'and N more'. #>
    param([string[]]$Names = @())
    $n = @($Names | Where-Object { $_ })
    if ($n.Count -gt 3) { return "$($n[0]), $($n[1]), $($n[2]) and $($n.Count - 3) more" }
    if ($n.Count -le 1) { return "$($n -join '')" }
    "$(($n | Select-Object -SkipLast 1) -join ', ') and $($n[-1])"
}
function Format-SourceDay($d, [switch]$Time) {
    <# 'Sunday 20 December', and with -Time 'Sunday 20 December, 05:00'. UTC. #>
    $u = ConvertTo-Utc $d; if (-not $u) { return '' }
    $u.ToString($(if ($Time) { 'dddd d MMMM, HH:mm' } else { 'dddd d MMMM' }), $script:Invariant)
}

function Get-StoppedSources {
    <# The stopped rows as the page lists them, with the time each has been without a good run since (its last good run
       or, if later or there is none, when it was first watched). The order is by name in lower case, then by key,
       character by character (ordinal), so that the flow, the page and this function order names in plain letters the same
       way (each lower-cases with its own function, which can differ for a few characters outside them): a tab joins
       the two, which sorts before a space, so 'Learn' comes before 'Learn blog'.
       readNothing: the latest run succeeded but read nothing (Test-ReadNothing; ADR 0044). shown: what the page's table
       and setup/Test-Install.ps1 show for it, the latest error, led by 'Read nothing: ' for such a run. #>
    param([object[]]$Rows = @())
    $list = [object[]]@($Rows | Where-Object { "$(Get-Prop $_ 'state')" -eq 'stopped' } | ForEach-Object {
            $g = ConvertTo-Utc (Get-Prop $_ 'lastGoodRun'); $w = ConvertTo-Utc (Get-Prop $_ 'firstWatched')
            $e = "$(Get-Prop $_ 'latestError')"; $rn = Test-ReadNothing $e
            [pscustomobject]@{ source = "$(Get-Prop $_ 'source')"; name = "$(Get-Prop $_ 'name')"; lastGoodRun = (Format-Utc $g); latestError = $e
                since = (Format-Utc $(if ($g -and (-not $w -or $g -gt $w)) { $g } else { $w })); readNothing = $rn; shown = $(if ($rn) { "$($script:ReadNothingLead)$e" } else { $e }) }
        })
    $byKey = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
    foreach ($s in $list) { $byKey[$s.name.ToLowerInvariant() + "`t" + $s.source] = $s }
    $keys = [string[]]@($byKey.Keys)
    [Array]::Sort($keys, [StringComparer]::Ordinal)
    foreach ($k in $keys) { $byKey[$k] }
}

function Get-StoppedLine {
    <# The line above "Needs you" on Keep running (ADR 0039, decision 8; mock-up 0.6, sections 1 and 5).
       kind 'unchecked': the newest check is more than 8 hours old, and the line says that instead.
       kind 'stopped': lead '2 sources have stopped:', text 'Message Center and service health, since Sunday 20 December.'
       kind 'none': nothing to say (also before the first check has ever run).
       From 0.6.1 (ADR 0044), when a stopped source's latest run succeeded but read nothing, the text says so after the
       day: 'Its latest run read nothing.' (the only one), 'Their latest runs read nothing.' (all of several) or
       'N of them ran but read nothing.' (a mix). column is the heading of the table's third column: 'Latest run' when
       any read nothing, otherwise 'Latest error' as before. readNothing counts them. #>
    [CmdletBinding()]
    param([object[]]$Rows = @(), [Parameter(Mandatory)][datetime]$Now)
    $now = $Now.ToUniversalTime()
    $checked = @($Rows | ForEach-Object { ConvertTo-Utc (Get-Prop $_ 'lastChecked') } | Where-Object { $_ } | Sort-Object -Descending)
    if ($checked.Count -and $now.Subtract($checked[0]).TotalHours -gt $script:PausedHours) {
        $h = [int][Math]::Floor($now.Subtract($checked[0]).TotalHours)
        return [pscustomobject]@{ kind = 'unchecked'; lead = ''; text = "Change Radar hasn't checked its sources for $h hours."; hours = $h; sources = @(); column = ''; readNothing = 0 }
    }
    $down = @(Get-StoppedSources $Rows)
    if (-not $down) { return [pscustomobject]@{ kind = 'none'; lead = ''; text = ''; hours = 0; sources = @(); column = ''; readNothing = 0 } }
    $since = @($down | ForEach-Object { ConvertTo-Utc $_.since } | Where-Object { $_ } | Sort-Object) | Select-Object -First 1
    $lead = if ($down.Count -eq 1) { '1 source has stopped:' } else { "$($down.Count) sources have stopped:" }
    $names = Join-SourceNames @($down | ForEach-Object { Get-SourceInText $_.source $_.name })
    $rn = @($down | Where-Object readNothing).Count
    $said = if ($rn -eq 0) { '' } elseif ($rn -lt $down.Count) { " $rn of them ran but read nothing." } elseif ($rn -eq 1) { ' Its latest run read nothing.' } else { ' Their latest runs read nothing.' }
    [pscustomobject]@{ kind = 'stopped'; lead = $lead; text = "$names, since $(Format-SourceDay $since).$said"; hours = 0; sources = $down
        column = $(if ($rn) { 'Latest run' } else { 'Latest error' }); readNothing = $rn }
}

function Get-StoppedEvent {
    <# What the collection.stopped event carries (ADR 0039, decisions 5 and 6): one event for every stopped source, so one
       card. The first 20 sources in name order, each with its last good run and its latest error (first 300 characters);
       'more' counts the rest. The handlers make the card from this alone: there is no signal.
       From 0.6.1 (ADR 0044) each source also carries readNothing, whether its latest run succeeded but read nothing,
       judged from the whole stored text before it is cut to 300; readNothingCount counts them among every stopped source,
       not only the 20 listed, so the card's action line can suit all of them. #>
    [CmdletBinding()]
    param([object[]]$Rows = @(), [Parameter(Mandatory)][ValidateSet('new', 'reminder')][string]$Reason)
    $down = @(Get-StoppedSources $Rows)
    $since = @($down | ForEach-Object { ConvertTo-Utc $_.since } | Where-Object { $_ } | Sort-Object) | Select-Object -First 1
    $names = Join-SourceNames @($down | ForEach-Object { Get-SourceInText $_.source $_.name })
    [pscustomobject]@{ name = "collection.stopped | $Reason | $names"
        payload = [pscustomobject]@{ reason = $Reason; count = $down.Count; names = $names; since = (Format-SourceDay $since)
            sources = @($down | Select-Object -First 20 | ForEach-Object { $e = "$($_.latestError)"
                    [pscustomobject]@{ source = $_.source; name = $_.name; lastGoodRun = $_.lastGoodRun; lastGood = (Format-SourceDay $_.lastGoodRun -Time); latestError = $(if ($e.Length -gt 300) { $e.Substring(0, 300) } else { $e }); readNothing = [bool]$_.readNothing } })
            more = [Math]::Max(0, $down.Count - 20); readNothingCount = @($down | Where-Object readNothing).Count } }
}

Export-ModuleMember -Function Test-ReadNothing, Get-StoppedEvent, Get-SourceCatalogue, Get-SourceCheckConstants, Get-ExpectedSources, Get-RunVerdict, Test-GoodRun, Invoke-SourceCheck, Get-SourceInText, Join-SourceNames, Format-SourceDay, Get-StoppedSources, Get-StoppedLine
