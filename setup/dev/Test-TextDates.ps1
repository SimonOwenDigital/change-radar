#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the date each Message Center notice gives only in its text (crdr_textdate and its sentence, ADR 0041) against
    engine Get-TextDate; with -Fill, makes the Readable summary flow work it out for notices that differ.
.DESCRIPTION
    Read-only by default: for every active Message Center signal, compares the stored text date and sentence with the
    engine's, from the stored readable summary and key date, and reports matches and differences. Exits 1 on any difference.

    -Fill is the one-off fill of existing notices (ADR 0041): for each notice that differs, up to -Max of them, it writes
    the notice's key date again with the value it already has. That changes nothing, but it starts the Readable summary
    flow, which writes the text date. The script itself never writes crdr_textdate, so what is stored is always the flow's
    work. Run it again without -Fill a few minutes later to see the result. Only in the environment named
    -ExpectedEnvironmentName.
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    [string]$ExpectedEnvironmentName = 'pp-lab',
    [switch]$Fill,
    [ValidateRange(1, 5000)][int]$Max = 50
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$EnvironmentUrl = $EnvironmentUrl.TrimEnd('/')
$dv = "$EnvironmentUrl/api/data/v9.2"
Import-Module Az.Accounts -ErrorAction Stop
Import-Module (Join-Path $PSScriptRoot '..' '..' 'engine' 'ChangeRadar.Text.psm1') -Force
function Get-AuthHeader { @{ Authorization = "Bearer $(ConvertFrom-SecureString (Get-AzAccessToken -ResourceUrl $EnvironmentUrl -AsSecureString).Token -AsPlainText)"; Accept = 'application/json'; 'OData-Version' = '4.0'; Prefer = 'odata.maxpagesize=500' } }
function Get-All([string]$Path) { $rows = [Collections.Generic.List[object]]::new(); $r = Invoke-RestMethod -Headers (Get-AuthHeader) -Uri "$dv/$Path"; while ($true) { $rows.AddRange(@($r.value)); if (-not $r.PSObject.Properties['@odata.nextLink']) { break }; $r = Invoke-RestMethod -Headers (Get-AuthHeader) -Uri $r.'@odata.nextLink' }; $rows.ToArray() }
$org = Invoke-RestMethod -Headers (Get-AuthHeader) -Uri "$dv/RetrieveCurrentOrganization(AccessType=Microsoft.Dynamics.CRM.EndpointAccessType'Default')"
if ($org.Detail.FriendlyName -ne $ExpectedEnvironmentName) { throw "Environment is '$($org.Detail.FriendlyName)', expected '$ExpectedEnvironmentName'." }

$schema = Get-Content -Raw (Join-Path $PSScriptRoot '..' '..' 'solutions' 'design' 'schema.json') | ConvertFrom-Json -Depth 50
$messageCenter = [int]"$($schema.publisher.optionValuePrefix)0000" + [array]::IndexOf(@($schema.choices.signalsource), 'graph_mc')
$today = [datetime]::UtcNow.Date
$day = { param($d) if ($d) { ([datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal)).UtcDateTime.ToString('yyyy-MM-dd') } else { '' } }
$signals = @(Get-All "crdr_signals?`$select=crdr_signalid,crdr_externalid,crdr_keydate,crdr_summarytext,crdr_textdate,crdr_textdatesource&`$filter=statecode eq 0 and crdr_source eq $messageCenter")
$match = 0; $withDate = 0; $differing = [Collections.Generic.List[object]]::new()
foreach ($s in $signals) {
    $want = Get-TextDate -Text "$($s.crdr_summarytext)".Replace("`r`n", "`n") -KeyDate $s.crdr_keydate -Today $today
    $wantDay = & $day $want.textDate; $haveDay = & $day $s.crdr_textdate
    $wantSentence = "$($want.sentence)"; if ($wantSentence.Length -gt 4000) { $wantSentence = $wantSentence.Substring(0, 4000) }
    if ($wantDay) { $withDate++ }
    if ($wantDay -ceq $haveDay -and $wantSentence -ceq "$($s.crdr_textdatesource)") { $match++ }
    else { $differing.Add([pscustomobject]@{ id = $s.crdr_signalid; key = $s.crdr_keydate; line = "$($s.crdr_externalid): engine '$wantDay', stored '$haveDay'$(if ($wantDay -ceq $haveDay) { ' (the sentence differs)' })" }) }
}
"Message Center signals: $($signals.Count); the engine finds a date in the text of $withDate; stored values match the engine: $match; differ: $($differing.Count)"
$differing | Select-Object -First 10 | ForEach-Object { "  DIFF $($_.line)" }
if ($Fill -and $differing.Count) {
    $n = 0
    foreach ($e in @($differing | Where-Object key | Select-Object -First $Max)) {
        Invoke-RestMethod -Method Patch -Headers ((Get-AuthHeader) + @{ 'If-Match' = '*' }) -Uri "$dv/crdr_signals($($e.id))" -ContentType 'application/json; charset=utf-8' -Body ([Text.Encoding]::UTF8.GetBytes((@{ crdr_keydate = $e.key } | ConvertTo-Json))) | Out-Null; $n++
    }
    "Started the Readable summary flow for $n notice(s), by writing each one's key date again unchanged. Run this again without -Fill in a few minutes."; exit 0
}
if ($differing.Count) { exit 1 }
