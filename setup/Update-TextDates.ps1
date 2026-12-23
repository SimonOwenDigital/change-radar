#Requires -Version 7.0
<#
.SYNOPSIS
    After an upgrade to 0.6.0: has Change Radar work out, for the Message Center notices it already holds, the date each
    one gives only in its text (ADR 0041).
.DESCRIPTION
    From 0.6.0 the Readable summary flow stores the date a notice gives in its text ("starting in January 2027") beside
    Microsoft's own action date, and the Radar page and the alerts place the notice by it. The flow works it out when a
    notice arrives or its text or key date changes, so the notices collected before the upgrade have none until
    Microsoft next changes them. This script fills them in once.

    Plans by default; -Apply writes. For every active Message Center notice it compares the stored text date and
    sentence with what the engine finds in the stored readable summary, and lists the notices that differ. With -Apply
    it writes each such notice's key date again with the value it already has, up to -Max notices a run. That changes
    nothing in the notice, but it starts the Readable summary flow, which stores the date. The script itself never
    writes the text date, so what is stored is always the flow's work. A notice with no key date can't be started this
    way: it is listed and left until Microsoft next changes it.

    The flow must be on, and takes a few minutes. Run the script again without -Apply to see what is left. It uses no AI
    prompt, and in the development environment the fill raised no alert events (ADR 0041). It is safe to run again: a
    notice that already matches is left alone.

    Runs as the signed-in user (Connect-AzAccount), who needs write access to crdr_signal.
.EXAMPLE
    ./setup/Update-TextDates.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>'
    ./setup/Update-TextDates.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -Apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    [Parameter(Mandatory)][string]$ExpectedEnvironmentName,
    [ValidateRange(1, 5000)][int]$Max = 500,
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$EnvironmentUrl = $EnvironmentUrl.TrimEnd('/'); $dv = "$EnvironmentUrl/api/data/v9.2"
Import-Module Az.Accounts -ErrorAction Stop
Import-Module (Join-Path $PSScriptRoot '..' 'engine' 'ChangeRadar.Text.psm1') -Force   # Get-TextDate
function Get-Header { @{ Authorization = "Bearer $(ConvertFrom-SecureString (Get-AzAccessToken -ResourceUrl $EnvironmentUrl -AsSecureString).Token -AsPlainText)"; Accept = 'application/json'; 'OData-Version' = '4.0'; Prefer = 'odata.maxpagesize=500' } }
function Get-All([string]$Path) { $rows = [Collections.Generic.List[object]]::new(); $r = Invoke-RestMethod -Headers (Get-Header) -Uri "$dv/$Path"; while ($true) { $rows.AddRange(@($r.value)); if (-not $r.PSObject.Properties['@odata.nextLink']) { break }; $r = Invoke-RestMethod -Headers (Get-Header) -Uri $r.'@odata.nextLink' }; $rows.ToArray() }
$org = Invoke-RestMethod -Headers (Get-Header) -Uri "$dv/RetrieveCurrentOrganization(AccessType=Microsoft.Dynamics.CRM.EndpointAccessType'Default')"
if ($org.Detail.FriendlyName -ne $ExpectedEnvironmentName) { throw "Environment is '$($org.Detail.FriendlyName)', expected '$ExpectedEnvironmentName'. Nothing changed." }

$schema = Get-Content -Raw $SchemaPath | ConvertFrom-Json -Depth 50
$messageCenter = [int]"$($schema.publisher.optionValuePrefix)0000" + [array]::IndexOf(@($schema.choices.signalsource), 'graph_mc')
$today = [datetime]::UtcNow.Date
$day = { param($d) if ($d) { ([datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal)).UtcDateTime.ToString('yyyy-MM-dd') } else { '' } }
try { $signals = @(Get-All "crdr_signals?`$select=crdr_signalid,crdr_externalid,crdr_keydate,crdr_summarytext,crdr_textdate,crdr_textdatesource&`$filter=statecode eq 0 and crdr_source eq $messageCenter") }
catch { throw "Could not read the notices with their text dates: is ChangeRadarCore 0.6.0 or later imported? Nothing changed. ($($_.Exception.Message))" }

$match = 0; $withDate = 0; $differing = [Collections.Generic.List[object]]::new()
foreach ($s in $signals) {
    $want = Get-TextDate -Text "$($s.crdr_summarytext)".Replace("`r`n", "`n") -KeyDate $s.crdr_keydate -Today $today
    $wantDay = & $day $want.textDate; $haveDay = & $day $s.crdr_textdate
    $wantSentence = "$($want.sentence)"; if ($wantSentence.Length -gt 4000) { $wantSentence = $wantSentence.Substring(0, 4000) }
    if ($wantDay) { $withDate++ }
    if ($wantDay -ceq $haveDay -and $wantSentence -ceq "$($s.crdr_textdatesource)") { $match++ }
    else { $differing.Add([pscustomobject]@{ id = $s.crdr_signalid; key = $s.crdr_keydate; line = "$($s.crdr_externalid): the text gives '$wantDay', stored '$haveDay'$(if ($wantDay -ceq $haveDay) { ' (the sentence differs)' })" }) }
}
$canStart = @($differing | Where-Object key); $noKey = @($differing | Where-Object { -not $_.key })
"Message Center notices: $($signals.Count). A date in the text: $withDate. Already stored as the engine finds them: $match. To fill: $($differing.Count)."
$canStart | Select-Object -First 10 | ForEach-Object { "  FILL $($_.line)" }
if ($canStart.Count -gt 10) { "  ... and $($canStart.Count - 10) more" }
$noKey | ForEach-Object { "  LEFT $($_.line): no key date to write again; it is filled when Microsoft next changes the notice" }
if (-not $differing.Count) { 'Nothing to fill.'; exit 0 }
if (-not $canStart.Count) { 'Nothing this script can start: every notice listed has no key date. Nothing changed.'; exit 0 }
if (-not $Apply) { "Plan only: run again with -Apply to start the Readable summary flow for $([Math]::Min($canStart.Count, $Max)) notice(s). Nothing changed."; exit 0 }

$n = 0
foreach ($e in @($canStart | Select-Object -First $Max)) {
    Invoke-RestMethod -Method Patch -Headers ((Get-Header) + @{ 'If-Match' = '*' }) -Uri "$dv/crdr_signals($($e.id))" -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes((@{ crdr_keydate = $e.key } | ConvertTo-Json))) | Out-Null; $n++
}
"Started the Readable summary flow for $n notice(s), by writing each one's key date again unchanged.$(if ($canStart.Count -gt $n) { " $($canStart.Count - $n) more are left: run this again with -Apply." })"
"Run this again without -Apply in a few minutes: it should then list nothing marked FILL$(if ($noKey.Count) { '; the notices marked LEFT stay' })."
