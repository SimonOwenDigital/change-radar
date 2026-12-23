#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the generated Readable summary and Recompute horizons flows in memory on the cases for the date a notice gives in
    its text (tests/dates/text-dates.json, 'dates'; ADR 0041) and on the readable text cases (tests/text/readable.json).
    Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs runs the designs against a made-up signal table, so these cases check the flows themselves, not a
    copy of their logic.
      summary-<id>   the Readable summary flow, given the case's text as a notice's summary: the date and the sentence it
                     writes (crdr_textdate, crdr_textdatesource) must be what the case expects.
      horizon-<id>   the Recompute horizons flow, given the same notice with a stored date that has passed: it must leave
                     the date and the sentence the case expects.
      readable-<id>  the Readable summary flow on each readable text case: crdr_summarytext must be the expected text.
    Nothing is read from or written to any environment. What it can't show is whether Power Automate accepts the design or
    what the rule costs there: that takes a run in the development environment.
.PARAMETER SummaryFlowPath
    Another copy of the Readable summary flow, for example one broken on purpose to show that these tests fail.
.PARAMETER HorizonFlowPath
    Another copy of the Recompute horizons flow, for the same purpose.
#>
[CmdletBinding()]
param(
    [string]$SummaryFlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'ReadableSummary.json'),
    [string]$HorizonFlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'RecomputeHorizons.json'),
    [string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'dates' 'text-dates.json'),
    [string]$ReadablePath = (Join-Path $PSScriptRoot '..' 'tests' 'text' 'readable.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
$json = [ChangeRadar.FlowTests.J]
$summaryFlow = $json::Parse((Get-Content -Raw $SummaryFlowPath -Encoding utf8))['properties']['definition']
$horizonFlow = $json::Parse((Get-Content -Raw $HorizonFlowPath -Encoding utf8))['properties']['definition']
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$t = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 10 -DateKind String
$rd = Get-Content -Raw $ReadablePath -Encoding utf8 | ConvertFrom-Json -Depth 10
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Opt($o, [string]$name, $default = $null) { if ($o.PSObject.Properties[$name]) { $o.$name } else { $default } }
function ConvertTo-Obj($o) { $json::Parse(($o | ConvertTo-Json -Depth 20 -Compress)) }
function Get-Opt([string]$choice, [string]$value) { [long]("$($schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($schema.choices.$choice), $value) }
function New-World {
    $w = [ChangeRadar.FlowTests.World]::new()
    foreach ($name in 'signal', 'config', 'collectionrun') {
        $tb = $schema.tables | Where-Object name -eq $name
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $tb.columns) { $cols["crdr_$($c.name)"] = $(if ($c.PSObject.Properties['maxLength']) { $c.maxLength } else { 0 }) }
        $w.Columns["crdr_${name}s"] = $cols
    }
    $w
}
# A case's text as a notice's summary: each line a paragraph, with the characters HTML reserves written as entities.
function ConvertTo-Summary([string]$text) { (@($text.Replace("`r", '').Split("`n") | ForEach-Object { '<p>' + $_.Replace('&', '&amp;').Replace('<', '&lt;').Replace('>', '&gt;') + '</p>' }) -join '') }
function Invoke-Flow($definition, $w, [string]$today, $trigger) {
    $run = [ChangeRadar.FlowTests.FlowRunner]::new($definition, $w, "${today}T06:00:00Z"); if ($trigger) { $run.TriggerBody = $trigger }
    $run.Run()
    if ($run.RunStatus -ne 'Succeeded' -or $run.Errors.Count) { throw "the run $($run.RunStatus). $($run.Errors -join '; ')" }
}

foreach ($c in $t.dates) {
    $today = Opt $c 'today' $t.today; $source = Get-Opt 'signalsource' (Opt $c 'source' 'graph_mc')
    $want = "$($c.textDate) | $($c.sentence)"
    # 1. the Readable summary flow
    try {
        $w = New-World
        $signal = @{ crdr_signalid = 'sig-1'; crdr_source = $source; crdr_summary = (ConvertTo-Summary "$($c.text)"); crdr_keydate = $c.keyDate; crdr_actionrequired = [bool](Opt $c 'actionRequired' $false) }
        $w.Table('crdr_signals').Add((ConvertTo-Obj $signal))
        Invoke-Flow $summaryFlow $w $today (ConvertTo-Obj $signal)
        $r = $w.Table('crdr_signals')[0]; $got = "$($r['crdr_textdate']) | $($r['crdr_textdatesource'])"
        Add-Row "summary-$($c.id)" ($got -ceq $want) $got (Opt $c 'note')
    } catch { Add-Row "summary-$($c.id)" $false "stopped: $($_.Exception.Message)" (Opt $c 'note') }
    # 2. the Recompute horizons flow, for a Message Center notice whose stored date has passed
    if ((Opt $c 'source' 'graph_mc') -ne 'graph_mc' -or -not $c.keyDate) { continue }
    try {
        $w = New-World
        $w.Table('crdr_signals').Add((ConvertTo-Obj @{ crdr_signalid = 'sig-1'; crdr_source = $source; crdr_summarytext = "$($c.text)"; crdr_keydate = $c.keyDate; crdr_actionrequired = [bool](Opt $c 'actionRequired' $false)
                    crdr_datelabel = 'Published'; crdr_horizon = (Get-Opt 'horizon' 'future'); crdr_textdate = '2000-01-02'; crdr_textdatesource = 'An old sentence.' }))
        Invoke-Flow $horizonFlow $w $today $null
        $r = $w.Table('crdr_signals')[0]; $got = "$($r['crdr_textdate']) | $($r['crdr_textdatesource'])"
        Add-Row "horizon-$($c.id)" ($got -ceq $want) $got (Opt $c 'note')
    } catch { Add-Row "horizon-$($c.id)" $false "stopped: $($_.Exception.Message)" (Opt $c 'note') }
}
foreach ($c in $rd.cases) {
    try {
        $w = New-World
        $signal = @{ crdr_signalid = 'sig-1'; crdr_source = (Get-Opt 'signalsource' 'rss'); crdr_summary = $c.html; crdr_keydate = $null }
        $w.Table('crdr_signals').Add((ConvertTo-Obj $signal))
        Invoke-Flow $summaryFlow $w $t.today (ConvertTo-Obj $signal)
        $got = "$($w.Table('crdr_signals')[0]['crdr_summarytext'])"
        Add-Row "readable-$($c.id)" ($got -ceq $c.expected) $(if ($got -ceq $c.expected) { '' } else { $got }) (Opt $c 'note')
    } catch { Add-Row "readable-$($c.id)" $false "stopped: $($_.Exception.Message)" (Opt $c 'note') }
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
