#Requires -Version 7.0
<#
.SYNOPSIS
    Works out the card fields the generated Notify-Teams flow would make, and the email the generated Notify-Email flow would
    make, in memory, for the stopped-sources cards (ADR 0039) and the cards that show a date from a notice's text (ADR 0041):
    tests/events/card.json cases 'card-src-*' and 'card-td-*', tests/events/destinations.json cases 'mail-src-*' and
    'mail-td-*'. Exit code 1 on any failure.
.DESCRIPTION
    engine/FlowRunner.cs evaluates the flows' own expressions (the Source_lines and Source_names steps, each field of the
    Fields step, and Email_html), given what the earlier steps would have read: the event, its payload, the signal, the
    assessment and the asset names. So these cases check the designs, not a copy of their logic. The other card types are
    compared with the engine live, by setup/dev/Test-EventParity.ps1. The card fields are worked out from Notify-Teams;
    three more cases ('email-same-*') check that Notify-Email holds the same three steps, since its email is made from
    them. Nothing is read from or written to any environment, and nothing is sent.
.PARAMETER TeamsFlowPath
    Another copy of the Notify-Teams flow, for example one broken on purpose to show that these tests fail.
.PARAMETER EmailFlowPath
    Another copy of the Notify-Email flow, for the same purpose.
#>
[CmdletBinding()]
param(
    [string]$TeamsFlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'NotifyTeams.json'),
    [string]$EmailFlowPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows' 'NotifyEmail.json'),
    [string]$Dir = (Join-Path $PSScriptRoot '..' 'tests' 'events'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $PSScriptRoot 'FlowRunner.cs')) }
$json = [ChangeRadar.FlowTests.J]
$teams = Get-Content -Raw $TeamsFlowPath -Encoding utf8 | ConvertFrom-Json -Depth 100 -AsHashtable
$email = Get-Content -Raw $EmailFlowPath -Encoding utf8 | ConvertFrom-Json -Depth 100 -AsHashtable
$schema = Get-Content -Raw $SchemaPath -Encoding utf8 | ConvertFrom-Json -Depth 50
$k = Get-Content -Raw (Join-Path $Dir 'card.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$ds = Get-Content -Raw (Join-Path $Dir 'destinations.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Has($o, [string]$name) { $null -ne $o -and $null -ne $o.PSObject.Properties[$name] }
function ConvertTo-Obj($o) { $json::Parse((ConvertTo-Json -InputObject $o -Depth 20 -Compress)) }
function Get-Opt([string]$choice, $value) { if (-not $value) { return $null }; [long]("$($schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($schema.choices.$choice), "$value") }
function New-Runner { [ChangeRadar.FlowTests.FlowRunner]::new($json::Parse('{"actions":{}}'), [ChangeRadar.FlowTests.World]::new(), '2026-12-22T06:00:00Z') }
function New-Given { [Collections.Generic.Dictionary[string, object]]::new() }
function Rows($list) { ConvertTo-Obj @{ body = @{ value = @($list) } } }
$fields = $teams.properties.definition.actions.Fields.inputs
$lines = $teams.properties.definition.actions.Source_lines.inputs; $names = $teams.properties.definition.actions.Source_names.inputs
$emailHtml = $email.properties.definition.actions.Email_html.inputs

foreach ($c in @($k.cases | Where-Object { $_.id -like 'card-src-*' -or $_.id -like 'card-td-*' })) {
    try {
        $s = $c.signal; $a = if (Has $c 'assessment') { $c.assessment } else { $null }
        $g = New-Given
        $g['Type'] = "$($c.event.type)"; $g['Payload'] = ConvertTo-Obj $c.event
        $g['Config_app'] = $json::Parse((ConvertTo-Json -InputObject @(@{ crdr_value = $k.appUrl }) -Compress))
        $g['Event'] = ConvertTo-Obj @{ body = @{ _crdr_signal_value = $(if ($s) { $s.id }); _crdr_assessment_value = $(if ($a) { $a.id }) } }
        $g['Signal'] = Rows $(if ($s) { @{ crdr_externalid = $s.externalId; crdr_title = $s.title; crdr_products = $(if (Has $s 'products') { $s.products }); crdr_keydate = $s.keyDate; crdr_url = $s.url; crdr_jurisdiction = $null
                    crdr_datelabel = $null; crdr_actionrequired = $(if (Has $s 'actionRequired') { [bool]$s.actionRequired }); crdr_textdate = $(if (Has $s 'textDate') { $s.textDate }); crdr_feed = $null } })
        $g['Assessment_rows'] = Rows $(if ($a) { @{ crdr_assessmentid = $a.id; crdr_estateimpact = (Get-Opt 'impact' $a.estateImpact); crdr_overrideimpact = (Get-Opt 'impact' $a.overrideImpact); crdr_affectedcount = $a.affectedCount; crdr_recommendedaction = $a.recommendedAction } })
        $assets = if (Has $c 'assets') { @($c.assets | Sort-Object { $_.ToLowerInvariant() }) } else { @() }
        $g['Asset_names'] = $json::Parse((ConvertTo-Json -InputObject @($assets) -Compress)); $g['Caller_names'] = $json::Parse('[]')
        $run = New-Runner
        # The two steps that read the payload's sources, as the flow runs them.
        $from = $run.Evaluate($lines.from, $g)
        $g['Source_lines'] = [Collections.Generic.List[object]]@($from | ForEach-Object { $run.SelectOne($lines.select, $_, $g) })
        $g['Source_names'] = [Collections.Generic.List[object]]@($from | ForEach-Object { $run.SelectOne($names.select, $_, $g) })
        $want = $c.expected; $problems = @()
        foreach ($f in 'heading', 'why', 'more', 'keyDate', 'action', 'textLine') { $v = $run.Evaluate($fields[$f], $g); if ("$v" -cne "$($want.$f)") { $problems += "${f}: '$v'" } }
        $got = @($run.Evaluate($fields['assets'], $g)) -join '|'; if ($got -cne (@($want.assets) -join '|')) { $problems += "assets: $got" }
        foreach ($l in 'app', 'source') { $v = $run.Evaluate($fields['links'][$l], $g); $w = $want.links.$l.Replace('{appUrl}', $k.appUrl); if ("$v" -cne $w) { $problems += "link ${l}: $v" } }
        Add-Row $c.id (-not $problems) ($problems -join '; ') $c.note
    } catch { Add-Row $c.id $false "stopped: $($_.Exception.Message)" $c.note }
}
foreach ($c in @($ds.email.cases | Where-Object { $_.id -like 'mail-src-*' -or $_.id -like 'mail-td-*' })) {
    try {
        $card = $c.card | ConvertTo-Json -Depth 10 | ConvertFrom-Json -Depth 10; $card.links.app = $card.links.app.Replace('{appUrl}', $ds.email.appUrl)
        $g = New-Given; $g['Type'] = "$($c.type)"; $g['Fields'] = ConvertTo-Obj $card
        $html = (New-Runner).Evaluate($emailHtml, $g)
        $wantHtml = $c.expected.html.Replace('{appUrl}', [Net.WebUtility]::HtmlEncode($ds.email.appUrl))
        Add-Row $c.id ("$html" -ceq $wantHtml) $(if ("$html" -ceq $wantHtml) { '' } else { $html }) $null
    } catch { Add-Row $c.id $false "stopped: $($_.Exception.Message)" $null }
}
# The card cases above work the fields out from Notify-Teams. Notify-Email makes its email from the same three steps, so
# they must be the same in both designs: otherwise an email could differ from the card with every case passing.
foreach ($step in 'Source_lines', 'Source_names', 'Fields') {
    $a = $teams.properties.definition.actions[$step] | ConvertTo-Json -Depth 50 -Compress; $b = $email.properties.definition.actions[$step] | ConvertTo-Json -Depth 50 -Compress
    Add-Row "email-same-$step" ($a -and $a -ceq $b) $(if ($a -ceq $b) { '' } else { "Notify-Email's $step step differs from Notify-Teams'" }) 'the email is made from the same card fields as the Teams card'
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed -or -not $rows.Count) { exit 1 }
