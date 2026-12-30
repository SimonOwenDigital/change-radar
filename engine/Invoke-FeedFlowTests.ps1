#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the generated Learn tables flow (solutions/design/flows/CollectLearnTables.json) in memory on the model
    lifecycle cases (tests/feeds/cases.json, the cases of a learnpage_tables feed; ADR 0013, ADR 0044). Exit code 1 on
    any failure.
.DESCRIPTION
    engine/FlowRunner.cs runs the design against made-up tables and the case's saved page, so these cases check the flow
    itself, not a copy of its logic. For each case the flow's one collection run, its feed row and its signals must be
    what the case expects and, field by field, what the engine's Invoke-FeedAdapter gives for the same page, profile,
    marker and stored count (engine/Invoke-FeedTests.ps1 runs the same cases on the engine alone):
      - the run's gaps, in order, and the 'unmapped model' gaps as a set;
      - the signals: the same external ids, and each one's title, summary, key date, horizon, action required, date
        label, products, address and last changed;
      - the rule fingerprints of each signal the run creates;
      - the feed's marker and its stored in-scope count (crdr_lastinscope) after the run.
    A case's 'flow' block adds what only the flow has: rows it already holds ('held'), and which rows the run then
    creates, updates or leaves untouched; or 'fails', for a page the flow can't read at all.
    Nothing is read from or written to any environment. What it can't show is whether Microsoft's connectors and
    expression functions accept the design: that takes a run in the development environment.
.PARAMETER FlowPath
    Another copy of the flow, for example one broken on purpose to show that these tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'CollectLearnTables.json'),
    [string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'feeds' 'cases.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [string]$SeedDir = (Join-Path $PSScriptRoot '..' 'seed'),
    [string[]]$Only = @()
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Only = @($Only | ForEach-Object { $_ -split ',' } | Where-Object { $_ })   # -File passes 'a,b' as one value
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Matching.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Feeds.psm1') -Force
$json = [ChangeRadar.FlowTests.J]
$definition = $json::Parse((Get-Content -Raw $FlowPath -Encoding utf8))['properties']['definition']
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$spec = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
$casesDir = Split-Path $CasesPath
$feeds = @{}; Import-Csv (Join-Path $SeedDir 'feeds.csv') -Encoding utf8 | ForEach-Object { $feeds[$_.key] = $_ }
$map = Import-ModelMap -SeedDir $SeedDir
$today = [datetime]::ParseExact($spec.today, 'yyyy-MM-dd', $null)
$base = [int]"$($schema.publisher.optionValuePrefix)0000"
function Get-Opt([string]$choice, [string]$value) { $i = [array]::IndexOf(@($schema.choices.$choice), $value); if ($i -lt 0) { throw "Choice '$choice' has no value '$value'." }; [long]($base + $i) }
function Get-Label([string]$choice, $value) { if ($null -eq $value) { return $null }; @($schema.choices.$choice)[[int]$value - $base] }
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function ConvertTo-Obj($o) { $json::Parse(($o | ConvertTo-Json -Depth 30 -Compress)) }
function Get-Day($v) { if ($null -eq $v -or "$v" -eq '') { '' } else { "$v".Substring(0, 10) } }
function Get-Instant($v) { if ($null -eq $v -or "$v" -eq '') { '' } else { [datetimeoffset]::Parse("$v", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime.ToString('yyyy-MM-ddTHH:mm:ssZ') } }
$sets = @{ config = 'crdr_configs'; feed = 'crdr_feeds'; collectionrun = 'crdr_collectionruns'; signal = 'crdr_signals'; signalversion = 'crdr_signalversions'; signalfingerprint = 'crdr_signalfingerprints'; facetvalue = 'crdr_facetvalues' }
foreach ($name in $sets.Keys) { if (@($schema.tables | Where-Object name -eq $name).Count -ne 1) { throw "The schema has no table '$name'." } }

function New-World {
    $w = [ChangeRadar.FlowTests.World]::new()
    foreach ($tb in $schema.tables | Where-Object { $sets.ContainsKey($_.name) }) {
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $tb.columns) { $cols["crdr_$($c.name)"] = $(if ($c.PSObject.Properties['maxLength']) { $c.maxLength } else { 0 }) }
        $w.Columns[$sets[$tb.name]] = $cols
    }
    foreach ($p in $spec.config.PSObject.Properties) { $w.Table('crdr_configs').Add((ConvertTo-Obj @{ crdr_key = $p.Name; crdr_value = "$($p.Value)" })) }
    foreach ($v in (Import-Csv (Join-Path $SeedDir 'vocabulary.csv') -Encoding utf8 | Where-Object facet -eq 'model')) {
        $aliases = if ($v.PSObject.Properties['aliases'] -and $v.aliases) { $v.aliases } else { $null }
        $w.Table('crdr_facetvalues').Add((ConvertTo-Obj ([ordered]@{ crdr_facet = (Get-Opt 'facet' 'model'); crdr_value = $v.value; crdr_aliases = $aliases; crdr_active = $true })))
    }
    $w
}

$cases = @($spec.cases | Where-Object { $feeds[$_.feed].kind -eq 'learnpage_tables' })
if (-not $cases.Count) { throw 'No learnpage_tables case in the cases file.' }
foreach ($c in $cases) {
    if ($Only -and $c.id -notin $Only) { continue }
    $bad = [Collections.Generic.List[string]]::new()
    try {
        $feed = $feeds[$c.feed]
        $profile = if ($c.PSObject.Properties['profile']) { $c.profile } else { Get-Content -Raw (Join-Path $SeedDir 'feed-profiles' $feed.profile) -Encoding utf8 | ConvertFrom-Json -Depth 20 }
        $last = $null; $stored = $null; $opts = @{}
        if ($c.PSObject.Properties['options']) {
            foreach ($p in $c.options.PSObject.Properties) {
                if ($p.Name -eq 'lastMarker') { $last = $p.Value } elseif ($p.Name -eq 'lastInScope') { $stored = $p.Value }
                elseif ($p.Name -eq 'retiredWithinDays') { $opts[$p.Name] = $p.Value; $profile | Add-Member -NotePropertyName retiredWithinDays -NotePropertyValue $p.Value -Force }   # the flow reads it from the profile
                else { throw "Option '$($p.Name)' isn't one the flow has." }
            }
        }
        $flowOnly = if ($c.PSObject.Properties['flow']) { $c.flow } else { $null }
        $has = { param($n) $flowOnly -and $flowOnly.PSObject.Properties[$n] }
        $content = Get-Content -Raw (Join-Path $casesDir $c.sample) -Encoding utf8
        # the engine, on the same page, profile, marker and stored count, with the seed's model vocabulary
        $more = @{}; if ($null -ne $stored) { $more.LastInScope = $stored }
        # A case can give its own day ('today', yyyy-MM-dd), as engine/Invoke-FeedTests.ps1 reads it; otherwise the file's.
        $caseDay = if ($c.PSObject.Properties['today']) { "$($c.today)" } else { "$($spec.today)" }
        $caseToday = [datetime]::ParseExact($caseDay, 'yyyy-MM-dd', $null)
        $e = Invoke-FeedAdapter -Content $content -Feed $feed -FeedProfile $profile -Today $caseToday -Config $spec.config -LastMarker $last -Options $opts -ModelMap $map @more
        # the flow
        $w = New-World
        $feedRow = ConvertTo-Obj ([ordered]@{ crdr_feedid = $w.NewId(); crdr_key = $feed.key; crdr_name = $feed.name; crdr_kind = (Get-Opt 'feedkind' $feed.kind); crdr_url = $feed.url; crdr_products = $feed.products
                crdr_profile = ($profile | ConvertTo-Json -Depth 20 -Compress); crdr_active = $true; crdr_lastmarker = $last })
        if ($null -ne $stored) { $feedRow['crdr_lastinscope'] = [long]$stored }   # no stored count: the row has none until a run writes one
        $w.Table('crdr_feeds').Add($feedRow); $feedId = $feedRow['crdr_feedid']
        # another kind's feed and a switched-off tables feed, which the flow must leave alone
        $w.Table('crdr_feeds').Add((ConvertTo-Obj ([ordered]@{ crdr_feedid = $w.NewId(); crdr_key = 'OTHER-KIND'; crdr_name = 'Another kind'; crdr_kind = (Get-Opt 'feedkind' 'rss'); crdr_url = 'https://example.invalid/rss'; crdr_active = $true; crdr_lastmarker = 'm' })))
        $w.Table('crdr_feeds').Add((ConvertTo-Obj ([ordered]@{ crdr_feedid = $w.NewId(); crdr_key = 'OFF'; crdr_name = 'Switched off'; crdr_kind = (Get-Opt 'feedkind' 'learnpage_tables'); crdr_url = 'https://example.invalid/off'; crdr_active = $false; crdr_lastmarker = 'm'; crdr_lastinscope = [long]4 })))
        $w.Pages[$feed.url] = $content
        $held = @(if (& $has 'held') { $flowOnly.held })
        foreach ($h in $held) {
            $w.Table('crdr_signals').Add((ConvertTo-Obj ([ordered]@{ crdr_signalid = $w.NewId(); crdr_externalid = $h.externalid; crdr_source = (Get-Opt 'signalsource' 'feed'); _crdr_feed_value = $feedId
                        crdr_title = 'held'; crdr_summary = 'held'; crdr_keydate = $h.keydate; crdr_lastchanged = $h.lastchanged; crdr_horizon = (Get-Opt 'horizon' 'future'); crdr_datelabel = 'held'; crdr_actionrequired = $true })))
        }
        $run = [ChangeRadar.FlowTests.FlowRunner]::new($definition, $w, "${caseDay}T05:15:00Z"); $run.Run()
        $mine = @($w.Table('crdr_collectionruns'))
        $after = @($w.Table('crdr_feeds') | Where-Object { $_['crdr_key'] -ceq $feed.key })
        if ($mine.Count -ne 1) { throw "$($mine.Count) collection runs, expected one" }
        if ($after.Count -ne 1 -or -not $after[0]['crdr_lastcheckedon']) { throw "the feed's row wasn't written by the run" }
        if ($mine[0]['crdr_collector'] -cne "feed:$($feed.key)") { $bad.Add("the run is for '$($mine[0]['crdr_collector'])'") }
        foreach ($o in @($w.Table('crdr_feeds') | Where-Object { $_['crdr_key'] -cin 'OTHER-KIND', 'OFF' })) { if ($o['crdr_lastmarker'] -cne 'm' -or $o.Has('crdr_lastcheckedon')) { $bad.Add("feed $($o['crdr_key']) was touched") } }
        $gaps = "$($mine[0]['crdr_gaps'])"
        if (& $has 'fails') {
            # A page the flow can't read: the run fails, says so in its gaps, and leaves the marker and the stored count.
            if ($run.RunStatus -ne 'Failed') { $bad.Add("the run $($run.RunStatus), expected Failed") }
            if (-not $gaps.Contains('collect Failed')) { $bad.Add("gaps: $gaps") }
            # ... and for the reason the case gives: the step that failed and a word of its error (flow.failsAt, flow.failsWith)
            $why = @($run.Errors) -join '; '
            foreach ($n in 'failsAt', 'failsWith') { if (-not (& $has $n)) { $bad.Add("the case doesn't say $n") } elseif (-not $why.Contains("$($flowOnly.$n)")) { $bad.Add("the run's errors don't name '$($flowOnly.$n)': $why") } }
            if ("$($after[0]['crdr_lastmarker'])" -cne "$last") { $bad.Add("marker '$($after[0]['crdr_lastmarker'])'") }
            if ("$($after[0]['crdr_lastinscope'])" -cne "$stored") { $bad.Add("stored count '$($after[0]['crdr_lastinscope'])'") }
            if ($w.Table('crdr_signals').Count -ne $held.Count) { $bad.Add('a signal was written') }
            Add-Row $c.id (-not $bad.Count) $(if ($bad.Count) { $bad -join '; ' } else { 'the run fails and keeps the marker and the count' }) $c.note
            continue
        }
        if ($run.RunStatus -ne 'Succeeded' -or $run.Errors.Count) { throw "the run $($run.RunStatus). $($run.Errors -join '; ')" }
        $x = $c.expect
        # gaps: the page's own, in order, as the case gives them; unmapped models as a set, as the engine gives them
        $all = @(if ($gaps) { $gaps -split '; ' })
        $own = @($all | Where-Object { $_ -notlike "unmapped model '*" }); $unmapped = @($all | Where-Object { $_ -like "unmapped model '*" } | Sort-Object -Unique)
        if (($own -join ' | ') -cne (@($x.gaps) -join ' | ')) { $bad.Add("gaps: $($own -join ' | ')") }
        if (($own -join ' | ') -cne (@($e.gaps | Where-Object { $_ -notlike "unmapped model '*" }) -join ' | ')) { $bad.Add("gaps differ from the engine's: $(@($e.gaps) -join ' | ')") }
        # signals
        $stored2 = @($w.Table('crdr_signals'))
        $byId = @{}; foreach ($s in $stored2) { if ($byId.ContainsKey($s['crdr_externalid'])) { $bad.Add("two rows for $($s['crdr_externalid'])") }; $byId[$s['crdr_externalid']] = $s }
        $heldIds = @($held | ForEach-Object externalid)
        $wantIds = @(@($e.signals | ForEach-Object externalid) + $heldIds | Sort-Object -Unique)
        if ((@($byId.Keys | Sort-Object) -join ',') -cne ($wantIds -join ',')) { $bad.Add("signals '$(@($byId.Keys | Sort-Object) -join ',')', the engine gives '$($wantIds -join ',')'") }
        if ($e.signals.Count -ne $x.count) { $bad.Add("the engine gives $($e.signals.Count) signals, the case $($x.count)") }
        $untouched = @(if (& $has 'untouched') { $flowOnly.untouched })
        foreach ($g in $e.signals) {
            $s = $byId[$g.externalid]; if (-not $s -or $g.externalid -cin $untouched) { continue }
            $checks = [ordered]@{ title = @($g.title, $s['crdr_title']); summary = @($g.summary, $s['crdr_summary']); keydate = @((Get-Day $g.keydate), (Get-Day $s['crdr_keydate']))
                horizon = @($g.horizon, (Get-Label 'horizon' $s['crdr_horizon'])); actionrequired = @([bool]$g.actionrequired, $s['crdr_actionrequired']); datelabel = @($g.datelabel, $s['crdr_datelabel'])
                products = @($g.products, $s['crdr_products']); url = @($g.url, $s['crdr_url']); lastchanged = @((Get-Instant $g.lastchanged), (Get-Instant $s['crdr_lastchanged'])) }
            foreach ($k in $checks.Keys) { if ("$($checks[$k][0])" -cne "$($checks[$k][1])") { $bad.Add("$($g.externalid) ${k} '$($checks[$k][1])', the engine gives '$($checks[$k][0])'") } }
        }
        # what the run created, updated and left: every row it wrote has one version row
        $versions = @($w.Table('crdr_signalversions'))
        $created = @($stored2 | Where-Object { $_['crdr_externalid'] -cnotin $heldIds } | ForEach-Object { $_['crdr_externalid'] } | Sort-Object)
        foreach ($s in $stored2) {
            $v = @($versions | Where-Object { $_['_crdr_signal_value'] -ceq $s['crdr_signalid'] }); $id = $s['crdr_externalid']
            if ($id -cin $created) { if ($v.Count -ne 1 -or $v[0]['crdr_changedfields'] -cne 'created') { $bad.Add("$id has $($v.Count) version rows, expected one 'created'") } }
            elseif ($id -cin $untouched) { if ($v.Count -or $s['crdr_title'] -cne 'held') { $bad.Add("$id was rewritten") } }
            elseif (& $has 'updated') { if ($id -cin @($flowOnly.updated)) { if ($v.Count -ne 1 -or -not "$($v[0]['crdr_changedfields'])".Contains('key date')) { $bad.Add("$id has $($v.Count) version rows, expected one that names the key date") } } else { $bad.Add("$id is held but the case doesn't say what becomes of it") } }
        }
        if (& $has 'created') { if (($created -join ',') -cne (@($flowOnly.created | Sort-Object) -join ',')) { $bad.Add("created '$($created -join ',')'") } }
        foreach ($id in $untouched) { if (-not $byId.ContainsKey($id)) { $bad.Add("$id, which should be left alone, isn't there") } }
        # unmapped models and rule fingerprints, for the rows the run created (the flow writes both only on create)
        $wantUnmapped = @($e.gaps | Where-Object { $_ -like "unmapped model '*" } | Sort-Object -Unique)
        if (-not $heldIds.Count -and ($unmapped -join ' | ') -cne ($wantUnmapped -join ' | ')) { $bad.Add("unmapped '$($unmapped -join ' | ')', the engine gives '$($wantUnmapped -join ' | ')'") }
        $idOf = @{}; foreach ($s in $stored2) { $idOf[$s['crdr_signalid']] = $s['crdr_externalid'] }
        $fp = @($w.Table('crdr_signalfingerprints') | ForEach-Object { "$($idOf[$_['_crdr_signal_value']])|$($_['crdr_group'])|$(Get-Label 'facet' $_['crdr_facet'])|$($_['crdr_value'])" } | Sort-Object)
        $wantFp = @($e.fingerprints | Where-Object { $_.externalid -cin $created } | ForEach-Object { "$($_.externalid)|$($_.group)|$($_.facet)|$($_.value)" } | Sort-Object)
        if (($fp -join ' ; ') -cne ($wantFp -join ' ; ')) { $bad.Add("fingerprints '$($fp -join ' ; ')', the engine gives '$($wantFp -join ' ; ')'") }
        # the feed's row after the run
        $wantMarker = if ($x.PSObject.Properties['marker']) { $x.marker } else { "$($e.marker)" }
        if ("$($e.marker)" -cne "$wantMarker") { $bad.Add("the engine's marker is '$($e.marker)', the case's '$wantMarker'") }
        if ("$($after[0]['crdr_lastmarker'])" -cne "$wantMarker") { $bad.Add("marker '$($after[0]['crdr_lastmarker'])', expected '$wantMarker'") }
        $wantCount = if ($null -eq $e.inScope) { $stored } else { $e.inScope }
        $gotCount = $after[0]['crdr_lastinscope']
        if (-not $after[0].Has('crdr_lastinscope')) { $bad.Add('the run never wrote the stored count') }
        elseif ("$gotCount" -cne "$wantCount" -or ($null -eq $gotCount) -ne ($null -eq $wantCount)) { $bad.Add("stored count '$gotCount', expected '$wantCount'") }
        if ($x.PSObject.Properties['inScope'] -and ("$($e.inScope)" -cne "$($x.inScope)" -or ($null -eq $e.inScope) -ne ($null -eq $x.inScope))) { $bad.Add("the engine's count to store is '$($e.inScope)', the case's '$($x.inScope)'") }
        # the run's name: 'unchanged', or how many rows were in scope
        $name = "$($mine[0]['crdr_name'])"
        if ($e.status -eq 'unchanged') { if (-not $name.EndsWith(': unchanged')) { $bad.Add("run name '$name'") } }
        elseif (-not $name.Contains(": in scope $($e.signals.Count), new or changed ")) { $bad.Add("run name '$name'") }
    } catch { $bad.Add("stopped: $($_.Exception.Message)") }
    Add-Row $c.id ($bad.Count -eq 0) $(if ($bad.Count) { ($bad | Select-Object -First 6) -join '; ' } else { 'as the case and the engine' }) $c.note
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 260
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
