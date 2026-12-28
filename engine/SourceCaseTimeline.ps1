#Requires -Version 7.0
<#
    Shared by engine/Invoke-SourceTests.ps1 and engine/Invoke-SourceFlowTests.ps1: turns one 'checks' case of
    tests/sources/sources.json into the things that happen, in time order, so the engine and the generated flow are given
    exactly the same runs, switches and checks. Dot-source it; it defines functions only.
#>
function ConvertTo-CaseTime([string]$Text, [string]$Day0) {
    if ($Text -notmatch '^D(\d+) (\d\d):(\d\d)$') { throw "Bad time '$Text'." }
    [datetime]::SpecifyKind([datetime]::ParseExact($Day0, 'yyyy-MM-dd', $null), 'Utc').AddDays([int]$Matches[1]).AddHours([int]$Matches[2]).AddMinutes([int]$Matches[3])
}
function Get-CaseRunText($Spec, [string]$Result, [string]$Key, [datetime]$Started) {
    $t = $Spec.runTexts.$Result; if (-not $t) { throw "No run text for '$Result'." }
    $at = $Started.ToString('yyyy-MM-dd HH:mm')
    [pscustomobject]@{ name = $t.name.Replace('{key}', $Key).Replace('{at}', $at); gaps = $t.gaps }
}
function Get-CaseLatestError($Case) {
    <# A 'readNothing' case's stored text. 'padTo' fills it on the right with 'x' to that many characters, for a text that
       reaches the 4,000 the row stores without the case file holding one. #>
    $e = $Case.latestError
    if ($null -ne $Case.PSObject.Properties['padTo']) { return "$e".PadRight([int]$Case.padTo, 'x') }
    $e
}
function Get-SourceTimeline($Case, $Spec) {
    <# Returns the case's happenings in time order. kind 'run' (collector, name, gaps, startedOn), 'set' (feedOn, feedOff or
       detail), 'check' (expect, or $null when the step list doesn't mention that slot). A run or a switch at the same time
       as a check comes first. #>
    $has = { param($o, $n) $null -ne $o.PSObject.Properties[$n] }
    $day0 = if (& $has $Case 'day0') { $Case.day0 } else { $Spec.day0 }
    $out = [Collections.Generic.List[object]]::new(); $expects = @{}; $pauses = [Collections.Generic.List[object]]::new(); $times = [Collections.Generic.List[datetime]]::new()
    foreach ($s in $Case.steps) {
        $at = ConvertTo-CaseTime $s.at $day0; $times.Add($at)
        if (& $has $s 'run') {
            $started = if (& $has $s 'started') { ConvertTo-CaseTime $s.started $day0 } else { $at }; $text = Get-CaseRunText $Spec $s.result $s.run $started
            $out.Add([pscustomobject]@{ at = $at; order = 0; kind = 'run'; collector = $s.run; name = $text.name; gaps = $text.gaps; startedOn = $started; set = $null; expect = $null })
        } elseif (& $has $s 'set') { $out.Add([pscustomobject]@{ at = $at; order = 0; kind = 'set'; collector = $null; name = $null; gaps = $null; startedOn = $null; set = $s.set; expect = $null }) }
        elseif (& $has $s 'pause') { $until = ConvertTo-CaseTime $s.pause $day0; $pauses.Add(@($at, $until)); $times.Add($until) }
        elseif (& $has $s 'expect') { if ($at.Hour % 4 -ne 2 -or $at.Minute) { throw "$($Case.id): an 'expect' at $($s.at) isn't a check time." }; $expects[$at] = $s.expect }
        else { throw "$($Case.id): a step at $($s.at) does nothing." }
    }
    $first = ($times | Sort-Object)[0]; $last = ($times | Sort-Object)[-1]
    $slot = $first.Date.AddHours(2); while ($slot -lt $first) { $slot = $slot.AddHours(4) }
    for (; $slot -le $last; $slot = $slot.AddHours(4)) {
        if (@($pauses | Where-Object { $slot -ge $_[0] -and $slot -lt $_[1] })) { if ($expects.ContainsKey($slot)) { throw "$($Case.id): an 'expect' inside a pause." }; continue }
        $out.Add([pscustomobject]@{ at = $slot; order = 1; kind = 'check'; collector = $null; name = $null; gaps = $null; startedOn = $null; set = $null; expect = $expects[$slot] })
    }
    $missed = @($expects.Keys | Where-Object { $k = $_; -not @($out | Where-Object { $_.kind -eq 'check' -and $_.at -eq $k }) })
    if ($missed) { throw "$($Case.id): no check runs at $($missed -join ', ')." }
    @($out | Sort-Object at, order)
}
function Format-CaseTime($Value, [string]$Day0) {
    <# A stored time back as 'D<n> HH:mm', for comparing with what a case expects. #>
    if (-not $Value) { return $null }
    $u = if ($Value -is [datetime]) { $Value.ToUniversalTime() } else { [datetimeoffset]::Parse("$Value", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime }
    $d0 = [datetime]::SpecifyKind([datetime]::ParseExact($Day0, 'yyyy-MM-dd', $null), 'Utc')
    'D{0} {1:HH:mm}' -f [int][Math]::Floor($u.Subtract($d0).TotalDays), $u
}
function Compare-SourceCheck($Expect, $Rows, $Event, [string]$Day0, $Line) {
    <# The problems with one check, given what it left: rows (source, state, lastGoodRun, latestError), the event raised
       ($null, or reason and sources, each source with readNothing) and the page's line. None means it is as the case expects. #>
    $has = { param($o, $n) $null -ne $o -and $null -ne $o.PSObject.Properties[$n] }
    if ($null -eq $Expect) { if ($Event) { "an event ($($Event.reason)) that no step expects" }; return }
    $down = @($Rows | Where-Object state -eq 'stopped' | ForEach-Object source | Sort-Object) -join ', '
    if ($down -cne (@($Expect.stopped | Sort-Object) -join ', ')) { "stopped: expected '$(@($Expect.stopped | Sort-Object) -join ', ')', got '$down'" }
    $reason = if ($Event) { "$($Event.reason)" } else { '' }
    if ($reason -cne "$($Expect.event)") { "event: expected '$($Expect.event)', got '$reason'" }
    if ($Event) {
        $want = if (& $has $Expect 'listed') { @($Expect.listed) } else { @($Expect.stopped) }
        $listed = @($Event.sources | ForEach-Object source | Sort-Object) -join ', '
        if ($listed -cne (@($want | Sort-Object) -join ', ')) { "the event lists '$listed'" }
        # ADR 0044 (0.6.1): which of the listed sources the event marks as having run but read nothing.
        if (& $has $Expect 'readNothing') {
            $marked = @($Event.sources | Where-Object { (& $has $_ 'readNothing') -and $_.readNothing -eq $true } | ForEach-Object source | Sort-Object) -join ', '
            if ($marked -cne (@($Expect.readNothing | Sort-Object) -join ', ')) { "the event marks as read nothing '$marked', expected '$(@($Expect.readNothing | Sort-Object) -join ', ')'" }
        }
        # How many of all the stopped sources read nothing, listed or not.
        if (& $has $Expect 'readNothingCount') {
            $n = if (& $has $Event 'readNothingCount') { "$($Event.readNothingCount)" } else { 'none' }
            if ($n -cne "$($Expect.readNothingCount)") { "the event counts $n that read nothing, expected $($Expect.readNothingCount)" }
        }
    }
    if (& $has $Expect 'rows') { if (@($Rows).Count -ne $Expect.rows) { "rows: expected $($Expect.rows), got $(@($Rows).Count)" } }
    foreach ($f in 'lastGoodRun', 'error', 'errorHas') {
        if (-not (& $has $Expect $f)) { continue }
        foreach ($p in $Expect.$f.PSObject.Properties) {
            $row = $Rows | Where-Object source -eq $p.Name | Select-Object -First 1
            if (-not $row) { "no row for $($p.Name)"; continue }
            if ($f -eq 'lastGoodRun') { $g = Format-CaseTime $row.lastGoodRun $Day0; if ("$g" -cne "$($p.Value)") { "$($p.Name) last good run: expected '$($p.Value)', got '$g'" } }
            elseif ($f -eq 'error') { if ("$($row.latestError)" -cne "$($p.Value)") { "$($p.Name) latest error: expected '$($p.Value)', got '$($row.latestError)'" } }
            elseif (-not "$($row.latestError)".Contains("$($p.Value)")) { "$($p.Name) latest error has no '$($p.Value)': '$($row.latestError)'" }
        }
    }
    if ((& $has $Expect 'line') -and $Line) { foreach ($k in 'kind', 'lead', 'text') { if ("$($Line.$k)" -cne "$($Expect.line.$k)") { "line $k`: expected '$($Expect.line.$k)', got '$($Line.$k)'" } } }
}
