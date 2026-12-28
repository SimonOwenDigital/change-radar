#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the event, dispatch and card cases (tests/events/*.json) against engine/ChangeRadar.Events.psm1. Exit code 1 on any failure.
#>
[CmdletBinding()]
param([string]$Dir = (Join-Path $PSScriptRoot '..' 'tests' 'events'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Events.psm1') -Force
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = $got; Note = $note }) }

$d = Get-Content -Raw (Join-Path $Dir 'derive.json') | ConvertFrom-Json -Depth 20
foreach ($c in $d.cases) {
    $got = @(Get-RecordEvents -Table $c.table -Before $c.before -After $c.after)
    Add-Row $c.id ((($got | Sort-Object) -join ',') -eq ((@($c.expected) | Sort-Object) -join ',')) ($got -join ',') $c.note
}
$today = [datetime]::ParseExact($d.today, 'yyyy-MM-dd', $null)
foreach ($c in $d.deadline.cases) {
    $got = Test-DeadlineApproaching -Signal $c.signal -OpenLiveExposures $c.openLiveExposures -Today $today
    Add-Row $c.id ($got -eq $c.expected) "$got" $c.note
}
foreach ($c in $d.regulatoryDate.cases) {
    $got = Test-RegulatoryDate -Signal $c.signal -Today $today
    Add-Row $c.id ($got -eq $c.expected) "$got" $c.note
}
$p = Get-Content -Raw (Join-Path $Dir 'dispatch.json') | ConvertFrom-Json -Depth 20
foreach ($c in $p.cases) {
    $got = @(Get-EventHandlers -Event $c.event -Subscriptions @($p.subscriptions))
    Add-Row $c.id (($got -join ',') -eq ((@($c.expected) | Sort-Object) -join ',')) ($got -join ',') $(if ($c.PSObject.Properties['note']) { $c.note })
}
$k = Get-Content -Raw (Join-Path $Dir 'card.json') | ConvertFrom-Json -Depth 20
foreach ($c in $k.cases) {
    $a = if ($c.PSObject.Properties['assessment']) { $c.assessment } else { $null }
    $assets = if ($c.PSObject.Properties['assets']) { @($c.assets) } else { @() }
    $card = Get-AlertCard -Event $c.event -Signal $c.signal -Assessment $a -Assets $assets -AppUrl $k.appUrl
    $want = $c.expected; $problems = @()
    foreach ($f in 'heading', 'why', 'more', 'keyDate', 'action') { if ("$($card.$f)" -cne "$($want.$f)") { $problems += "${f}: '$($card.$f)'" } }
    if ((@($card.assets) -join '|') -cne (@($want.assets) -join '|')) { $problems += "assets: $(@($card.assets) -join '|')" }
    if ($want.PSObject.Properties['textLine'] -and "$($card.textLine)" -cne "$($want.textLine)") { $problems += "textLine: '$($card.textLine)'" }
    if ($want.PSObject.Properties['footer'] -and (Get-AlertFooter $c.event.type) -cne $want.footer) { $problems += "footer: '$(Get-AlertFooter $c.event.type)'" }
    # ADR 0028: a regulatory card never says it requires anything of the reader (the footer's claim-limits line may say 'applies to you').
    if ("$($c.event.type)".StartsWith('regulatory.')) {
        foreach ($w in @($k.regulatoryForbidden)) { foreach ($f in 'heading', 'why', 'action') { if ("$($card.$f)".ToLowerInvariant().Contains($w)) { $problems += "$f says '$w'" } } }
    }
    foreach ($l in 'app', 'source') { $w = $want.links.$l.Replace('{appUrl}', $k.appUrl); if ($card.links.$l -cne $w) { $problems += "link ${l}: $($card.links.$l)" } }
    Add-Row $c.id (-not $problems) ($problems -join '; ') $c.note
}
$lb = Get-Content -Raw (Join-Path $Dir 'labels.json') -Encoding utf8 | ConvertFrom-Json -Depth 20
foreach ($c in $lb.assetLabel) { $got = Get-AssetLabel $c.name; Add-Row $c.id ($got -ceq $c.expected) $got $(if ($c.PSObject.Properties['note']) { $c.note }) }
foreach ($c in $lb.digestLine) { $got = Format-DigestLine $c.eventName; Add-Row $c.id ($got -ceq $c.expected) $got $null }
foreach ($c in $lb.digestSectionNote) { $got = Get-DigestSectionNote $c.type; Add-Row $c.id ($got -ceq $c.expected) $got $(if ($c.PSObject.Properties['note']) { $c.note }) }
# The weekly digest's "Needs you" (ADR 0042, "The digest laid out as the mock-up draws it"): which changes are listed, each
# line as plain text, on the card and in the email, their order, and the block. A decision that names another change's
# signal isn't this change's.
$dl = Get-Content -Raw (Join-Path $Dir 'digest-lines.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$dlToday = [datetime]::ParseExact($dl.today, 'yyyy-MM-dd', $null)
function ConvertTo-DigestChange($c) {
    $ch = $c.change; $get = { param($n) if ($ch.PSObject.Properties[$n]) { $ch.$n } else { $null } }
    [pscustomobject]@{
        signal = $ch.signal; title = (& $get 'title'); reference = (& $get 'reference'); keyDate = (& $get 'keyDate'); genericImpact = (& $get 'genericImpact'); whoActs = (& $get 'whoActs'); inactive = [bool](& $get 'inactive')
        exposures = @($c.exposures | ForEach-Object { if ($_ -is [string]) { [pscustomobject]@{ status = $_; source = 'live' } } else { $_ } })
        assessment = $(if ($c.PSObject.Properties['assessment']) { $c.assessment } else { $null })
        assessments = $(if ($c.PSObject.Properties['assessments']) { @($c.assessments) } else { @() })
        decisions = @($c.decisions | Where-Object { -not $_.PSObject.Properties['signal'] -or $_.signal -eq $ch.signal })
    }
}
$dw = Get-DigestNeedsWords
foreach ($c in $dl.lines) {
    $got = @(Get-DigestNeeds -Changes @(ConvertTo-DigestChange $c) -Today $dlToday)
    $problems = @()
    if ($null -eq $c.expected) { if ($got.Count) { $problems += "listed: $($got[0].text)" } }
    elseif ($got.Count -ne 1) { $problems += 'not listed' }
    else {
        if ($got[0].text -cne $c.expected) { $problems += $got[0].text }
        if ($c.PSObject.Properties['teams'] -and $got[0].teams -cne $c.teams) { $problems += "teams: $($got[0].teams)" }
        if ($c.PSObject.Properties['email'] -and $got[0].html -cne $c.email) { $problems += "email: $($got[0].html)" }
        # The three forms say the same: the card's and the email's, with their markup taken off, are the plain line.
        $plainTeams = $got[0].teams.Replace('**', '')
        $plainHtml = [Net.WebUtility]::HtmlDecode(($got[0].html -replace '<[^>]+>', ''))
        if ($plainTeams -cne $got[0].text) { $problems += "the card's line says something else: $plainTeams" }
        if ($plainHtml -cne $got[0].text) { $problems += "the email's line says something else: $plainHtml" }
    }
    Add-Row $c.id (-not $problems) ($problems -join ' || ') $c.note
}
foreach ($c in $dl.digests.cases) {
    if (-not $c.PSObject.Properties['order']) { continue }   # a case with a step made to fail is for the flows
    $changes = @($c.changes | ForEach-Object { $id = $_; $line = @($dl.lines | Where-Object id -eq $id)[0]; if (-not $line) { throw "No line case '$id'." }; ConvertTo-DigestChange $line })
    $needs = @(Get-DigestNeeds -Changes $changes -Today $dlToday)
    $bySignal = @{}; foreach ($l in $dl.lines) { $bySignal[$l.change.signal] = $l.id }
    $order = @($needs | ForEach-Object { $bySignal[$_.signal] }) -join ', '
    Add-Row "$($c.id)-order" ($order -ceq (@($c.order) -join ', ')) $order $c.note
    # The block alone: the digest's text up to the first of the other blocks.
    $teams = @($c.teams) -join "`n"; $next = [regex]::Match($teams, '(?m)^\*\*(?!Needs you)')
    $wantTeams = if ($next.Success) { $teams.Substring(0, $next.Index) } else { $teams }
    $gotTeams = Format-DigestNeedsBlock -Needs $needs -As teams
    Add-Row "$($c.id)-block-teams" ($gotTeams -ceq $wantTeams) $(if ($gotTeams -ceq $wantTeams) { '' } else { $gotTeams }) 'the block as the card writes it'
    if ($c.PSObject.Properties['email']) {
        $wantHtml = if ($c.email.StartsWith("<p><strong>$($dw.heading)")) { $c.email.Substring(0, $c.email.IndexOf('</p>') + 4) } else { '' }
        $gotHtml = Format-DigestNeedsBlock -Needs $needs -As html
        Add-Row "$($c.id)-block-email" ($gotHtml -ceq $wantHtml) $(if ($gotHtml -ceq $wantHtml) { '' } else { $gotHtml }) 'the block as the email writes it'
    }
}
# The switch: which subscription rows turn a digest's Needs you on.
foreach ($c in $dl.switch.cases) { $got = Test-DigestNeedsOn -Subscriptions @($c.subscriptions) -Handler $c.handler; Add-Row $c.id ($got -eq $c.expected) "$got" $null }
$missingTeams = @(@($dl.digests.cases | Where-Object id -eq 'digest-all-07')[0].teams) -join "`n"
Add-Row 'dline-missing-block' ((Format-DigestNeedsBlock -As teams -Missing) -ceq $missingTeams -and (Format-DigestNeedsBlock -As html -Missing) -ceq @($dl.digests.cases | Where-Object id -eq 'digest-all-07')[0].email) (Format-DigestNeedsBlock -As teams -Missing) 'the block when Needs you could not be read'
Add-Row 'dline-missing-detail' ($dw.missingDetail -ceq $dl.digests.detail.missing -and $dl.digests.detail.withMissing -ceq $dl.digests.detail.whole.Replace('. Sent', ". $($dw.missingDetail.TrimEnd()) Sent")) $dw.missingDetail "the words added to a handler run's detail when Needs you could not be read"
Add-Row 'dline-missing-note' ($dw.missingNote -ceq $dl.digests.missingNote) $dw.missingNote 'the line in the block when Needs you could not be read'
Add-Row 'dline-words' ($dw.heading -ceq $dl.heading -and -not @($dl.marks.PSObject.Properties | Where-Object { $dw.marks[$_.Name] -cne $_.Value }) -and -not @($dl.ratingLabels.PSObject.Properties | Where-Object { $dw.labels[$_.Name] -cne $_.Value }) -and $dw.marks.Count -eq 6 -and $dw.labels.Count -eq 6) "$($dw.heading); $(@($dw.marks.Keys | Sort-Object | ForEach-Object { "$_ $($dw.marks[$_]) $($dw.labels[$_])" }) -join ', ')" 'the heading, the marks and the rating labels are the cases'
$ds = Get-Content -Raw (Join-Path $Dir 'destinations.json') -Encoding utf8 | ConvertFrom-Json -Depth 20
foreach ($c in $ds.parse) {
    $got = @(Get-AlertDestinations -Destinations $c.destinations -Recipient $c.recipient | ForEach-Object {
        $x = $_
        switch ($x.kind) { 'channel' { "channel:$($x.teamId)/$($x.channelId)" } 'invalid' { "invalid:$($x.entry) ($($x.reason))" } default { "$($x.kind):$($x.address)" } } })
    Add-Row $c.id (($got -join ' ; ') -ceq (@($c.expected) -join ' ; ')) ($got -join ' ; ') $(if ($c.PSObject.Properties['note']) { $c.note })
}
foreach ($c in $ds.email.cases) {
    $card = $c.card; $card.links.app = $card.links.app.Replace('{appUrl}', $ds.email.appUrl)
    $mail = Get-AlertEmail -Card $card -Type $c.type
    $wantHtml = $c.expected.html.Replace('{appUrl}', [Net.WebUtility]::HtmlEncode($ds.email.appUrl))
    $problems = @()
    if ($mail.subject -cne $c.expected.subject) { $problems += "subject: $($mail.subject)" }
    if ($mail.html -cne $wantHtml) { $problems += "html: $($mail.html)" }
    Add-Row $c.id (-not $problems) ($problems -join '; ') $null
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
