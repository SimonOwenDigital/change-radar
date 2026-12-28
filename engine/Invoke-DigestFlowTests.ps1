#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the generated Digest-Weekly and Digest-Email flows (solutions/design/flows/DigestWeekly.json, DigestEmail.json) in
    memory on the digest cases: every line of tests/events/labels.json, and the "Needs you" lines and whole digests of
    tests/events/digest-lines.json (ADR 0042, "The digest laid out as the mock-up draws it": which changes are listed,
    their order, and each line's mark, rating, title, who acts, review and assignment). Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs runs each flow from its first step to the card or the email it would send, against made-up
    tables: queued handler runs with their events, exposures with their signals, assessments and the decision log. So
    these cases check the flows' own steps, not a copy of their logic, and each block is also compared with the
    engine's (Get-DigestNeeds, Format-DigestNeedsBlock).
    No destination is set, so the flows send nothing and mark no run; nothing is read from or written to any
    environment. What this can't show is whether Dataverse accepts the reads as written (the expand on the exposure,
    the decision log with the person's name), whether sort() orders as the runner does, or how Teams and Outlook show
    the text: that takes a run in the development environment.
.PARAMETER FlowsDir
    Another folder holding DigestWeekly.json and DigestEmail.json, for example copies broken on purpose to show that these
    tests fail.
#>
[CmdletBinding()]
param(
    [string]$FlowsDir = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows'),
    [string]$Dir = (Join-Path $PSScriptRoot '..' 'tests' 'events'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Events.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Assessment.psm1') -Force   # Get-FixedTextModel
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
$json = [ChangeRadar.FlowTests.J]
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$cases = Get-Content -Raw (Join-Path $Dir 'digest-lines.json') -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
$labels = Get-Content -Raw (Join-Path $Dir 'labels.json') -Encoding utf8 | ConvertFrom-Json -Depth 20
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Opt($o, [string]$name, $default = $null) { if ($null -ne $o -and $o.PSObject.Properties[$name]) { $o.$name } else { $default } }
function ConvertTo-Obj($o) { $json::Parse((ConvertTo-Json -InputObject $o -Depth 20 -Compress)) }
function Get-Opt([string]$choice, [string]$value) { $i = [array]::IndexOf(@($schema.choices.$choice), $value); if ($i -lt 0) { throw "Choice '$choice' has no value '$value'." }; [long]("$($schema.publisher.optionValuePrefix)0000") + $i }
function Get-OptOrNull([string]$choice, $value) { if ($value) { Get-Opt $choice "$value" } else { $null } }
function ConvertTo-Html([string]$s) { $s.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;').Replace('"', '&quot;') }
$nl = "`n"; $today = $cases.today; $todayDate = [datetime]::ParseExact($today, 'yyyy-MM-dd', $null)
$words = Get-DigestNeedsWords
$sets = @{ config = 'crdr_configs'; subscription = 'crdr_subscriptions'; handlerrun = 'crdr_handlerruns'; exposure = 'crdr_exposures'; assessment = 'crdr_assessments'; decision = 'crdr_decisions' }
$headings = [ordered]@{ 'watch.matched' = 'Added to your watch list'; 'watch.updated' = 'Watched items updated'; 'signal.new' = 'New signals'; 'signal.changed' = 'Changed signals'; 'exposure.found' = 'Newly exposed assets'
    'asset.modelchanged' = 'Model changes'; 'regulatory.new' = 'Regulatory change, for awareness' }
$flows = [ordered]@{
    'Digest-Weekly' = @{ file = 'DigestWeekly.json'; email = $false; as = 'teams' }
    'Digest-Email'  = @{ file = 'DigestEmail.json'; email = $true; as = 'html' }
}
foreach ($f in $flows.Values) {
    $text = Get-Content -Raw (Join-Path $FlowsDir $f.file) -Encoding utf8
    $f.definition = $json::Parse($text)['properties']['definition']
    $f.design = ($text | ConvertFrom-Json -Depth 100 -AsHashtable).properties.definition.actions
}

# $handler is the digest being run. $subs are a case's subscription rows ('own' is this digest, 'other' the other one);
# with none given the digest's own switch is on: its subscription to ratings, enabled.
function New-World([string]$handler, $subs = $null) {
    $w = [ChangeRadar.FlowTests.World]::new()
    foreach ($name in $sets.Keys) {
        $tb = @($schema.tables | Where-Object name -eq $name); if ($tb.Count -ne 1) { throw "The schema has no table '$name'." }
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $tb[0].columns) { $cols["crdr_$($c.name)"] = 0 }
        $cols['createdon'] = 0   # Dataverse's own column, which the flows read and sort by
        $w.Columns[$sets[$name]] = $cols
    }
    $w.Table('crdr_configs').Add((ConvertTo-Obj @{ crdr_configid = $w.NewId(); crdr_key = 'app_url'; crdr_value = 'https://example.invalid/main.aspx?appid=made-up' }))
    $other = @($flows.Keys | Where-Object { $_ -ne $handler })[0]
    if ($null -eq $subs) { $subs = @([pscustomobject]@{ handler = 'own'; eventType = $cases.switch.eventType; enabled = $true }) }
    foreach ($s in @($subs)) {
        $h = if ($s.handler -eq 'own') { $handler } elseif ($s.handler -eq 'other') { $other } else { throw "A case's subscription names '$($s.handler)'." }
        $w.Table('crdr_subscriptions').Add((ConvertTo-Obj @{ crdr_subscriptionid = $w.NewId(); crdr_name = "made-up subscription: $($s.eventType) to $h"; crdr_handler = $h; crdr_eventtype = (Get-Opt 'eventtype' $s.eventType); crdr_enabled = [bool]$s.enabled; crdr_writes = $false }))
    }
    $w
}
# One queued run of $handler for an event, by its name.
function Add-Run($w, [string]$handler, [string]$name, [string]$outcome = 'queued') {
    $type = ($name -split ' \| ')[0]
    $w.Table('crdr_handlerruns').Add((ConvertTo-Obj @{ crdr_handlerrunid = $w.NewId(); crdr_name = "$handler | $name"; crdr_outcome = (Get-Opt 'handleroutcome' $outcome)
                crdr_event = @{ crdr_eventtype = (Get-Opt 'eventtype' $type); crdr_name = $name } }))
}
# A line case as the engine takes it (Get-DigestNeeds).
function ConvertTo-Change($c) {
    $ch = $c.change
    [pscustomobject]@{
        signal = $ch.signal; title = (Opt $ch 'title'); reference = (Opt $ch 'reference'); keyDate = (Opt $ch 'keyDate'); genericImpact = (Opt $ch 'genericImpact'); whoActs = (Opt $ch 'whoActs'); inactive = [bool](Opt $ch 'inactive' $false)
        exposures = @($c.exposures | ForEach-Object { if ($_ -is [string]) { [pscustomobject]@{ status = $_; source = 'live' } } else { $_ } })
        assessment = (Opt $c 'assessment'); assessments = @(Opt $c 'assessments' @())
        decisions = @($c.decisions | Where-Object { -not $_.PSObject.Properties['signal'] -or $_.signal -eq $ch.signal })
    }
}
# A line case's rows: its exposures, each with its signal (and whether the signal is active); its rating in the live
# estate when the case gives one, or its ratings, in the case's order, when it gives several; always one in the demo
# estate, which the flows must not find; and its decisions.
function Add-ChangeRows($w, $c) {
    $ch = $c.change
    $signal = @{ statecode = $(if (Opt $ch 'inactive' $false) { 1 } else { 0 }); crdr_title = (Opt $ch 'title'); crdr_externalid = (Opt $ch 'reference'); crdr_keydate = (Opt $ch 'keyDate'); crdr_genericimpact = (Get-OptOrNull 'impact' (Opt $ch 'genericImpact')); crdr_whoacts = (Opt $ch 'whoActs') }
    foreach ($e in @($c.exposures)) {
        $status = if ($e -is [string]) { $e } else { $e.status }; $source = if ($e -is [string]) { 'live' } else { $e.source }
        $w.Table('crdr_exposures').Add((ConvertTo-Obj @{ crdr_exposureid = $w.NewId(); _crdr_signal_value = $ch.signal; crdr_status = (Get-Opt 'exposurestatus' $status); crdr_source = (Get-Opt 'assetsource' $source); crdr_signal = $signal }))
    }
    # Exposures that are not open never count, whatever their estate.
    foreach ($status in 'dismissed', 'unmatched') { $w.Table('crdr_exposures').Add((ConvertTo-Obj @{ crdr_exposureid = $w.NewId(); _crdr_signal_value = $ch.signal; crdr_status = (Get-Opt 'exposurestatus' $status); crdr_source = (Get-Opt 'assetsource' 'live'); crdr_signal = $signal })) }
    $w.Table('crdr_assessments').Add((ConvertTo-Obj @{ crdr_assessmentid = $w.NewId(); _crdr_signal_value = $ch.signal; crdr_source = (Get-Opt 'assetsource' 'synthetic'); crdr_estateimpact = (Get-Opt 'impact' 'critical'); crdr_overrideimpact = $null; crdr_whoacts = 'end_users'; crdr_model = 'made-up prompt' }))
    foreach ($a in @(@(Opt $c 'assessment') + @(Opt $c 'assessments' @()) | Where-Object { $_ })) {
        $w.Table('crdr_assessments').Add((ConvertTo-Obj @{ crdr_assessmentid = $w.NewId(); _crdr_signal_value = $ch.signal; crdr_source = (Get-Opt 'assetsource' 'live'); crdr_assessedon = (Opt $a 'assessedOn')
                    crdr_estateimpact = (Get-OptOrNull 'impact' (Opt $a 'estateImpact')); crdr_overrideimpact = (Get-OptOrNull 'impact' (Opt $a 'overrideImpact')); crdr_whoacts = "$(Opt $a 'whoActs')"
                    crdr_model = $(if (Opt $a 'fixedText' $false) { Get-FixedTextModel } else { 'made-up prompt' }) }))
    }
    foreach ($d in @($c.decisions)) {
        $w.Table('crdr_decisions').Add((ConvertTo-Obj @{ crdr_decisionid = $w.NewId(); _crdr_signal_value = (Opt $d 'signal' $ch.signal); crdr_kind = (Get-Opt 'decisionkind' $d.kind); crdr_source = (Get-Opt 'assetsource' $d.source)
                    createdon = $d.createdOn; createdby = @{ fullname = (Opt $d 'by' '') }; crdr_tovalue = (Opt $d 'to'); crdr_reason = (Get-OptOrNull 'decisionreason' (Opt $d 'reason'))
                    crdr_assigneeid = (Opt $d 'assigneeId'); crdr_assigneename = (Opt $d 'assigneeName'); crdr_dueby = (Opt $d 'dueBy') }))
    }
}
function Get-Line([string]$id) { $line = @($cases.lines | Where-Object id -eq $id); if ($line.Count -ne 1) { throw "No line case '$id'." }; $line[0] }
function Invoke-Digest($flow, $w) {
    $run = [ChangeRadar.FlowTests.FlowRunner]::new($flow.definition, $w, "${today}T08:00:00Z"); $run.Run()
    $text = $run.Action('Digest_text'); $sent = $run.Action($(if ($flow.email) { 'Digest_html' } else { 'Digest_card' }))
    [pscustomobject]@{ run = $run; status = $run.RunStatus; text = $(if ($text) { "$($text.Outputs)" } else { '' }); sent = $(if ($sent -and $sent.Outputs) { $json::Text($sent.Outputs) } else { '' }); errors = @($run.Errors) }
}
# The detail Mark_included would write (crdr_detail), from the flow's own expression after a run, given a delivery's words.
function Get-Detail($flow, $run, [string]$delivery) {
    $expr = $flow.design['If_anything']['actions']['If_delivered']['actions']['Each_included']['actions']['Mark_included']['inputs']['parameters']['item/crdr_detail']
    $given = [Collections.Generic.Dictionary[string, object]]::new(); $given['Delivery'] = (ConvertTo-Obj @{ sent = 1; ok = $true; text = $delivery })
    $run.Evaluate($expr, $given)
}
# What one of the week's blocks holds for one line, as each flow writes it.
function Format-Block($flow, [string]$type, [string[]]$lines, [int]$count, [string]$note = '') {
    if ($flow.email) { "<p><strong>$($headings[$type]) ($count)</strong><br>$((@($lines | ForEach-Object { ConvertTo-Html $_ })) -join '<br>')$(if ($note) { "<br><em>$note</em>" })</p>" }
    else { "**$($headings[$type]) ($count)**$nl$($lines -join $nl)$(if ($note) { "${nl}_${note}_" })$nl$nl" }
}

foreach ($handler in $flows.Keys) {
    $flow = $flows[$handler]; $tag = $handler
    # ---------- every line of the week's blocks (tests/events/labels.json), as the flow writes it ----------
    foreach ($c in $labels.digestLine) {
        try {
            $w = New-World $handler; Add-Run $w $handler $c.eventName
            $r = Invoke-Digest $flow $w
            $type = ($c.eventName -split ' \| ')[0]
            # A rating queued for the digest has no block of its own: Needs you replaced 'New or changed ratings'.
            $want = if ($type -eq 'assessment.rated') { if ($c.expected -cne '') { throw 'The case expects a line for a rating.' }; '' } else { Format-Block $flow $type @("- $($c.expected)") 1 (Get-DigestSectionNote $type) }
            Add-Row "$tag-$($c.id)" ($r.status -ceq 'Succeeded' -and $r.text -ceq $want -and -not $r.errors) $(if ($r.text -ceq $want) { $r.status } else { $r.text }) $(if ($type -eq 'assessment.rated') { 'a queued rating adds no block' } else { "a line of the week's blocks is as it was" })
        } catch { Add-Row "$tag-$($c.id)" $false "stopped: $($_.Exception.Message)" '' }
    }
    # ---------- one change: listed or not, and its line ----------
    foreach ($c in $cases.lines) {
        try {
            $w = New-World $handler; Add-ChangeRows $w $c
            $r = Invoke-Digest $flow $w
            $engine = @(Get-DigestNeeds -Changes @(ConvertTo-Change $c) -Today $todayDate)
            $want = Format-DigestNeedsBlock -Needs $engine -As $flow.as
            $problems = @()
            if ($null -eq $c.expected) { if ($engine.Count) { $problems += "the engine lists it: $($engine[0].text)" }; if ($r.text -cne '') { $problems += "the digest's text: '$($r.text)'" } }
            else {
                if ($engine.Count -ne 1 -or $engine[0].text -cne $c.expected) { $problems += "the engine: $(@($engine | ForEach-Object text) -join ' / ')" }
                $mine = Opt $c $(if ($flow.email) { 'email' } else { 'teams' })
                if ($null -ne $mine -and $engine.Count -eq 1 -and $engine[0].($flow.as) -cne $mine) { $problems += "the engine's $($flow.as) line: $($engine[0].($flow.as))" }
                if ($r.text -cne $want) { $problems += "the digest's text: '$($r.text)'" }
            }
            if ($r.status -cne 'Succeeded') { $problems += "the run $($r.status)" }
            if ($r.errors) { $problems += $r.errors -join '; ' }
            if ($w.Writes) { $problems += "$($w.Writes) writes" }
            Add-Row "$tag-$($c.id)" (-not $problems) $(if ($problems) { $problems -join ' || ' } else { $r.status }) $c.note
        } catch { Add-Row "$tag-$($c.id)" $false "stopped: $($_.Exception.Message)" $c.note }
    }
    # ---------- whole digests ----------
    foreach ($c in $cases.digests.cases) {
        try {
            $w = New-World $handler (Opt $c 'subscriptions')
            # Runs the digest must leave out: one already included, and one queued for the other handler.
            Add-Run $w $handler 'signal.new | MC0000001 | Already included last week' 'succeeded'
            Add-Run $w $(if ($flow.email) { 'Digest-Weekly' } else { 'Digest-Email' }) 'signal.new | MC0000002 | Queued for the other digest'
            foreach ($id in @($c.changes)) { Add-ChangeRows $w (Get-Line $id) }
            foreach ($e in @($c.events)) { Add-Run $w $handler $e }
            $fail = Opt $c 'fail'; if ($fail) { [void]$w.FailedActions.Add($fail) }
            $r = Invoke-Digest $flow $w
            if (Opt $c 'runFails' $false) {
                # The run must fail, at the step named, with nothing read for Needs you and no digest text made.
                $problems = @()
                if ($r.status -ceq 'Succeeded') { $problems += 'the run succeeded' }
                if (-not @($r.errors | Where-Object { $_.StartsWith("${fail}:") })) { $problems += "$fail did not fail" }
                $made = @('Needs_exposures', 'Needs_assessments', 'Needs_assigned', 'Needs_decisions', 'Digest_text' | Where-Object { $s = $r.run.Action($_); $null -ne $s -and $s.Status -cne 'Skipped' })
                if ($made) { $problems += "ran: $($made -join ', ')" }
                if ($w.Writes) { $problems += "$($w.Writes) writes" }
                Add-Row "$tag-$($c.id)" (-not $problems) $(if ($problems) { $problems -join ' || ' } else { $r.status }) $c.note
                continue
            }
            $want = if ($flow.email) { Opt $c 'email' } else { @($c.teams) -join $nl }
            if ($null -eq $want) { continue }   # a case with no email text is for the card only
            $problems = @()
            if ($r.text -cne $want) { $problems += "the digest's text: '$($r.text)'" }
            if ($r.status -cne 'Succeeded') { $problems += "the run $($r.status)" }
            # Whether the four reads were made: none with the switch off, so a step made to fail there never runs.
            $read = Opt $c 'needsRead' $true
            $made = @('Needs_exposures', 'Needs_assessments', 'Needs_assigned', 'Needs_decisions' | Where-Object { $s = $r.run.Action($_); $null -ne $s -and $s.Status -cne 'Skipped' })
            if (-not $read -and $made) { $problems += "read with the switch off: $($made -join ', ')" }
            if ($read -and -not $fail -and $made.Count -ne 4) { $problems += "reads made: $($made -join ', ')" }
            if ($null -eq $r.run.Action('Needs_switch')) { $problems += 'the switch was not read' }
            if ($fail -and $read -and -not @($r.errors | Where-Object { $_.StartsWith("${fail}:") })) { $problems += "$fail did not fail" }
            if ((-not $fail -or -not $read) -and $r.errors) { $problems += $r.errors -join '; ' }
            if ($w.Writes) { $problems += "$($w.Writes) writes with no destination" }
            # The card's text block, or the email's body, carries the same text.
            $sentText = if (-not $r.sent) { '' } elseif ($flow.email) { "$($r.run.Action('Digest_html').Outputs)" } else { "$(@($r.run.Action('Digest_card').Outputs['body'])[2]['text'])" }
            if ($want -and -not $sentText.Contains($want)) { $problems += 'the card or email does not carry the text' }
            # The order, before the cut to ten, is the engine's and the case's; and the block is the engine's.
            $order = Opt $c 'order'
            if ($null -ne $order) {
                $engine = @(Get-DigestNeeds -Changes @($c.changes | ForEach-Object { ConvertTo-Change (Get-Line $_) }) -Today $todayDate)
                $sorted = @($r.run.Action('Needs_sorted').Outputs | ForEach-Object { "$($_['signal'])" })
                $wantOrder = @($order | ForEach-Object { (Get-Line $_).change.signal })
                if (($sorted -join ',') -cne ($wantOrder -join ',')) { $problems += "order: $($sorted -join ',')" }
                if ((@($engine | ForEach-Object signal) -join ',') -cne ($wantOrder -join ',')) { $problems += "the engine's order: $(@($engine | ForEach-Object signal) -join ',')" }
                $block = "$($r.run.Action('Needs_block').Outputs)"
                if ($block -cne (Format-DigestNeedsBlock -Needs $engine -As $flow.as)) { $problems += "the block is not the engine's: $block" }
            }
            $n = Opt $c 'shownSignals'
            if ($n) { $asked = @($r.run.Action('Needs_signal_filters').Outputs); if ($asked.Count -ne $n) { $problems += "reviews asked for $($asked.Count) changes" } }
            Add-Row "$tag-$($c.id)" (-not $problems) $(if ($problems) { $problems -join ' || ' } else { $r.status }) $c.note
            # What Mark_included would write to each included run once the digest is delivered. No destination is set, so
            # the step doesn't run here: its own expression is worked out on this run's results, with a made-up delivery.
            $d = $cases.digests.detail; $says = [bool](Opt $c 'detailMissing' $false)
            $got = "$(Get-Detail $flow $r.run $d.delivery)"; $wantDetail = if ($says) { $d.withMissing } else { $d.whole }
            Add-Row "$tag-$($c.id)-detail" ($got -ceq $wantDetail) $got $(if ($says) { "the run's detail says Needs you could not be read" } else { "the run's detail says nothing about Needs you" })
            if ($says) {
                # A delivery text long enough to fill the column: the detail is cut to 4,000 characters and still says it.
                $long = "$(Get-Detail $flow $r.run ('x' * 5000))"
                Add-Row "$tag-$($c.id)-detail-long" ($long.Length -eq 4000 -and $long.StartsWith("Included in the digest of $today. $($d.missing)x")) "$($long.Length) characters: $($long.Substring(0, [Math]::Min(120, $long.Length)))" 'a long delivery text is cut, not the words about Needs you'
            }
        } catch { Add-Row "$tag-$($c.id)" $false "stopped: $($_.Exception.Message)" $c.note }
    }
    # Nothing queued and nothing open: nothing is worked out for sending.
    try {
        $w = New-World $handler; $r = Invoke-Digest $flow $w
        Add-Row "$tag-digest-empty" ($r.status -ceq 'Succeeded' -and $r.text -ceq '' -and -not $r.errors -and $w.Writes -eq 0) "$($r.status) '$($r.text)'" 'nothing queued and nothing open: an empty text, and the run succeeds'
    } catch { Add-Row "$tag-digest-empty" $false "stopped: $($_.Exception.Message)" '' }

    # ---------- the design's shape: what the cases above can't see ----------
    $top = $flow.design
    function Find-Step($actions, [string]$name) {
        foreach ($k in $actions.Keys) {
            if ($k -eq $name) { return $actions[$k] }
            $a = $actions[$k]; if ($a -isnot [Collections.IDictionary]) { continue }
            if ($a['actions']) { $f = Find-Step $a['actions'] $name; if ($f) { return $f } }
            if ($a['else'] -and $a['else']['actions']) { $f = Find-Step $a['else']['actions'] $name; if ($f) { return $f } }
        }
    }
    function Get-Steps($actions) { foreach ($k in $actions.Keys) { $a = $actions[$k]; [pscustomobject]@{ name = $k; step = $a }; if ($a -is [Collections.IDictionary]) { if ($a['actions']) { Get-Steps $a['actions'] }; if ($a['else'] -and $a['else']['actions']) { Get-Steps $a['else']['actions'] } } } }
    $live = Get-Opt 'assetsource' 'live'
    $reads = @(
        @{ name = 'Needs_exposures'; table = 'crdr_exposures'; filter = "crdr_source eq $live and (crdr_status eq $(Get-Opt 'exposurestatus' 'new') or crdr_status eq $(Get-Opt 'exposurestatus' 'confirmed'))"; columns = 'crdr_status', '_crdr_signal_value' }
        @{ name = 'Needs_assessments'; table = 'crdr_assessments'; filter = "crdr_source eq $live"; columns = '_crdr_signal_value', 'crdr_estateimpact', 'crdr_overrideimpact', 'crdr_whoacts', 'crdr_model', 'crdr_assessedon' }
        @{ name = 'Needs_assigned'; table = 'crdr_decisions'; filter = "crdr_source eq $live and crdr_kind eq $(Get-Opt 'decisionkind' 'assigned')"; columns = 'crdr_assigneeid', 'crdr_assigneename', 'crdr_dueby', 'createdon', '_crdr_signal_value' }
        @{ name = 'Needs_decisions'; table = 'crdr_decisions'; filter = "@concat('crdr_source eq $live and ("; columns = 'crdr_kind', 'createdon', '_crdr_signal_value' })
    foreach ($p in $reads) {
        $step = Find-Step $top $p.name; $q = ${step}?.inputs?.parameters; $filter = "$(${q}?['$filter'])"
        $ok = $q -and $q['entityName'] -ceq $p.table -and $(if ($p.name -eq 'Needs_decisions') { $filter.StartsWith($p.filter) } else { $filter -ceq $p.filter }) -and -not $q.Contains('$top') -and "$($step['runtimeConfiguration']?['paginationPolicy']?['minimumItemCount'])" -ceq '100000'
        Add-Row "$tag-shape-$($p.name)-live" $ok $filter 'read for the live estate only, paged to 100,000 rows, with no row limit of its own'
        $missing = @($p.columns | Where-Object { "$(${q}?['$select'])".Split(',') -notcontains $_ })
        Add-Row "$tag-shape-$($p.name)-columns" ($q -and -not $missing) $(if ($missing) { "not read: $($missing -join ', ')" } else { $q['$select'] }) 'the columns the block needs'
    }
    foreach ($name in 'Needs_assigned', 'Needs_decisions') {
        $q = (Find-Step $top $name)?.inputs?.parameters
        Add-Row "$tag-shape-$name-newest-first" ($q -and $q['$orderby'] -ceq 'createdon desc') "$(${q}?['$orderby'])" 'newest first: the first row found for a change is its newest'
    }
    $q = (Find-Step $top 'Needs_decisions')?.inputs?.parameters
    Add-Row "$tag-shape-decisions-who" ($q -and $q['$expand'] -ceq 'createdby($select=fullname)') "$(${q}?['$expand'])" 'with who recorded each row'
    $kinds = @('exposure_confirmed', 'exposure_dismissed', 'exposure_reopened', 'rating_overridden', 'override_removed' | ForEach-Object { "crdr_kind eq $(Get-Opt 'decisionkind' $_)" }) -join ' or '
    Add-Row "$tag-shape-decisions-kinds" ("$(${q}?['$filter'])".EndsWith(") and ($kinds)')")) "$(${q}?['$filter'])" 'the five kinds of decision a review is read from, and no other'
    $expand = "$((Find-Step $top 'Needs_exposures')?.inputs?.parameters?['$expand'])"
    Add-Row "$tag-shape-exposure-signal" ($expand -ceq 'crdr_signal($select=crdr_title,crdr_externalid,crdr_keydate,crdr_genericimpact,crdr_whoacts,statecode)') $expand 'each exposure comes with its signal: title, reference, key date, generic rating, who acts and whether it is active'
    $active = Find-Step $top 'Needs_active'; $uses = @('Needs_exposure_keys', 'Needs_new' | ForEach-Object { "$((Find-Step $top $_)?.inputs?.from)" }) + "$((Find-Step $top 'Needs_rows')?.inputs?.select?.s)"
    Add-Row "$tag-shape-active-signals" ($active -and "$($active.inputs.from)" -ceq "@body('Needs_exposures')?['value']" -and "$($active.inputs.where)" -ceq "@equals(item()?['crdr_signal']?['statecode'], 0)" -and -not @($uses | Where-Object { $_.Contains("body('Needs_exposures')") -or -not $_.Contains("body('Needs_active')") })) "$(${active}?.inputs?.where)" 'only exposures of an active signal are used, as the page reads active signals only; nothing reads the unfiltered rows'
    $q = (Find-Step $top 'Needs_assessments')?.inputs?.parameters
    Add-Row "$tag-shape-Needs_assessments-newest-first" ($q -and $q['$orderby'] -ceq 'crdr_assessedon desc') "$(${q}?['$orderby'])" 'newest first by the time assessed: with two ratings for a change, the first found is the one the page shows'
    $expand = "$((Find-Step $top 'Queued')?.inputs?.parameters?['$expand'])"
    Add-Row "$tag-shape-event" ($expand -ceq 'crdr_event($select=crdr_eventtype,crdr_name)') $expand "each run's event comes with its type and its name, and nothing else"
    $sorted = "$((Find-Step $top 'Needs_sorted')?.inputs)"; $shown = "$((Find-Step $top 'Needs_shown')?.inputs)"
    Add-Row "$tag-shape-ten-shown" ($sorted -ceq "@sort(body('Needs_ranked'), 'key')" -and $shown -ceq "@take(outputs('Needs_sorted'), 10)") "$sorted; $shown" 'sorted by the key, and ten lines at most are worked out'
    $needs = Find-Step $top 'Needs'
    $inside = @(Get-Steps $needs['actions'])
    Add-Row "$tag-shape-no-loop" ($needs['type'] -ceq 'If' -and -not @($inside | Where-Object { $_.step['type'] -in 'Foreach', 'Until' }) -and @($inside | Where-Object { $_.step['type'] -eq 'OpenApiConnection' }).Count -eq 4) "$(@($inside | Where-Object { $_.step['type'] -eq 'OpenApiConnection' } | ForEach-Object name) -join ', ')" 'Needs you is one scope with four reads and no loop'
    # The switch: this digest's own subscription to ratings, enabled; read from the subscriptions table; and every Needs
    # step, the four reads among them, runs only inside the condition on it.
    $sw = Find-Step $top 'Needs_switch'; $q = ${sw}?.inputs?.parameters
    $wantFilter = "crdr_handler eq '$handler' and crdr_eventtype eq $(Get-Opt 'eventtype' $cases.switch.eventType) and crdr_enabled eq true"
    Add-Row "$tag-shape-switch" ($q -and $q['entityName'] -ceq 'crdr_subscriptions' -and "$($q['$filter'])" -ceq $wantFilter -and $top.Contains('Needs_switch')) "$(${q}?['$filter'])" "the switch is this digest's own subscription to ratings, enabled"
    $cond = ($needs['expression'] | ConvertTo-Json -Compress -Depth 5); $outside = @(Get-Steps $top | Where-Object { $_.name -like 'Needs_*' -and $_.name -notin 'Needs_switch', 'Needs_block' -and -not $needs['actions'].Contains($_.name) })
    Add-Row "$tag-shape-switch-guards" ($cond -ceq '{"equals":["@empty(body(''Needs_switch'')?[''value''])",false]}' -and $needs['runAfter'].Contains('Needs_switch') -and $needs['actions'].Count -gt 20 -and -not $outside -and -not $needs['else']['actions'].Count) $cond 'every Needs step runs only when the switch is on; with it off nothing is read'
    # Needs_block, and the handler runs' detail, must not read a step inside the condition: with the switch off those
    # steps never ran, and what Power Automate gives for such a step is not something the tests can show. They read the
    # condition's own status and a variable that starts empty and is set by the last step inside the condition.
    $blockText = "$((Find-Step $top 'Needs_block')?.inputs)"; $detailText = "$((Find-Step $top 'Mark_included')?.inputs?.parameters?['item/crdr_detail'])"
    $inner = @($needs['actions'].Keys); $read = @($inner | Where-Object { $blockText.Contains("'$_'") -or $detailText.Contains("'$_'") })
    $init = Find-Step $top 'Init_needs'; $set = $needs['actions']['Set_needs']; $v = @(${init}?.inputs?.variables)[0]
    $last = @($inner | Where-Object { $n = $_; -not @($inner | Where-Object { $needs['actions'][$_]['runAfter'].Contains($n) }) })
    Add-Row "$tag-shape-block-reads-no-inner-step" (-not $read -and $blockText.Contains("variables('needs')") -and $blockText.Contains("actions('Needs')?['status']") -and $top.Contains('Init_needs') -and "$(${v}?['name'])" -ceq 'needs' -and "$(${v}?['type'])" -ceq 'string' -and "$(${v}?['value'])" -ceq '' -and $set -and $set['type'] -ceq 'SetVariable' -and "$($set['inputs']['value'])" -ceq "@outputs('Needs_text')" -and ($last -join ',') -ceq 'Set_needs') $(if ($read) { "reads: $($read -join ', ')" } else { $blockText.Substring(0, [Math]::Min(90, $blockText.Length)) }) "the block reads the condition's status and a variable, never a step inside the condition"
    $after = (Find-Step $top 'Needs_block')?.runAfter?['Needs']
    Add-Row "$tag-shape-goes-anyway" ($after -and ((@($after) | Sort-Object) -join ',') -ceq 'Failed,Succeeded,TimedOut') "$(@($after) -join ', ')" 'the digest goes on when Needs you fails or times out; not when it was skipped, which means an earlier step failed'
    Add-Row "$tag-shape-no-ratings-block" (-not (Find-Step $top 'Rows_assessment_rated') -and -not "$((Find-Step $top 'Digest_text')?.inputs)".Contains('New or changed ratings')) '' "the 'New or changed ratings' block has gone"
    Add-Row "$tag-shape-needs-first" ("$((Find-Step $top 'Digest_text')?.inputs)".StartsWith("@concat(outputs('Needs_block'), ")) "$((Find-Step $top 'Digest_text')?.inputs)".Substring(0, 40) 'Needs you is the first block'
    # The only thing the digest writes in Dataverse is its own handler runs' outcome.
    $writes = @(Get-Steps $top | Where-Object { $_.step -is [Collections.IDictionary] -and $_.step['type'] -eq 'OpenApiConnection' -and $_.step['inputs']['host']['connectionName'] -eq 'shared_commondataserviceforapps' -and $_.step['inputs']['host']['operationId'] -ne 'ListRecords' } |
            ForEach-Object { "$($_.name): $($_.step['inputs']['host']['operationId']) $($_.step['inputs']['parameters']['entityName'])" })
    Add-Row "$tag-shape-writes" (($writes -join '; ') -ceq 'Mark_included: UpdateRecord crdr_handlerruns') ($writes -join '; ') 'reads its switch and, with it on, the exposures, the ratings and the decision log; writes only its own handler runs'
    $block = "$((Find-Step $top 'Needs_block')?.inputs)"
    $detail = "$((Find-Step $top 'Mark_included')?.inputs?.parameters?['item/crdr_detail'])"; $dm = $cases.digests.detail.missing.Replace("'", "''")
    Add-Row "$tag-shape-detail" ($detail.Contains($dm) -and $detail.IndexOf($dm) -lt $detail.IndexOf("outputs('Delivery')?['text']") -and $detail.Contains(', 0, 4000)') -and $words.missingDetail -ceq $cases.digests.detail.missing -and $cases.digests.detail.missing.Length -lt 200) $(if ($detail.Contains($dm)) { 'the words are in the detail, before the delivery, cut to 4,000' } else { 'no words about Needs you' }) "the detail's words are the engine's, come before the delivery's, and the whole is cut to the column's length (schema: detail, 4,000)"
    Add-Row "$tag-shape-missing-note" ($block.Contains($cases.digests.missingNote) -and $words.missingNote -ceq $cases.digests.missingNote) $(if ($block.Contains($cases.digests.missingNote)) { 'the note is in the block step' } else { 'no note' }) "the note's words are the engine's"
}

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
