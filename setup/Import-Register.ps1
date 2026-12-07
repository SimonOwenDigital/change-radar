#Requires -Version 7.0
<#
.SYNOPSIS
    Loads the EYW regulatory register snapshot (seed/regulatory-register.json) as unrated regulatory signals. Plans by
    default; -Apply to change.
.DESCRIPTION
    ADR 0028 option C. The snapshot is a tagged, reviewed cut of eyw-regulatory-register, shipped with the release.
    The release ships the cross-sector edition: rows that apply to every sector, with no sector packs (Simon,
    2026-12-06). A full edition, with the sector packs, comes with EYW's live register subscription; load it with
    -SnapshotPath. The reader refuses a cross-sector file that carries a sector row.
    Each row becomes one signal through engine ConvertFrom-RegisterRow, upserted by its alternate key (source feed,
    external id REG-<provision_id>), as the signed-in user (Az.Accounts), only in the environment named
    -ExpectedEnvironmentName.

    Writes crdr_signal, and a 'created' crdr_signalversion row for each new signal (as the collectors do), so a new
    register row raises regulatory.new for the digest's Regulatory change block (ADR 0028 step 8). Updates raise nothing.
    Never deletes: a register signal that isn't in this snapshot is reported, not removed. Regulatory signals are never
    fingerprinted or rated, so loading costs no credits. Cards come only from the daily date check, 14 and 3 days before
    a provision applies, and only if those subscriptions are on.
    Run it at install and after each upgrade; it is safe to re-run.
.EXAMPLE
    ./Import-Register.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>'
    ./Import-Register.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -Apply
    ./Import-Register.ps1 -EnvironmentUrl https://<org>.crm.dynamics.com -ExpectedEnvironmentName '<name>' -SnapshotPath <full edition file> -Apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][string]$EnvironmentUrl,
    [Parameter(Mandatory)][string]$ExpectedEnvironmentName,
    [string]$SnapshotPath = (Join-Path $PSScriptRoot '..' 'seed' 'regulatory-register.json'),
    [string]$SchemaPath = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'schema.json'),
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..' 'seed' 'config.csv'),
    [switch]$Apply
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$EnvironmentUrl = $EnvironmentUrl.TrimEnd('/')
$dv = "$EnvironmentUrl/api/data/v9.2"
Import-Module Az.Accounts -ErrorAction Stop
Import-Module (Join-Path $PSScriptRoot '..' 'engine' 'ChangeRadar.Register.psm1') -Force
function Invoke-Dv([string]$Path, [string]$Method = 'GET', $Body) {
    $h = @{ Authorization = "Bearer $(ConvertFrom-SecureString (Get-AzAccessToken -ResourceUrl $EnvironmentUrl -AsSecureString).Token -AsPlainText)"; Accept = 'application/json'; 'OData-Version' = '4.0' }
    $p = @{ Method = $Method; Uri = "$dv/$Path"; Headers = $h }
    if ($null -ne $Body) { $p.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 5)); $p.ContentType = 'application/json; charset=utf-8' }
    Invoke-RestMethod @p
}
$org = Invoke-Dv "RetrieveCurrentOrganization(AccessType=Microsoft.Dynamics.CRM.EndpointAccessType'Default')"
if ($org.Detail.FriendlyName -ne $ExpectedEnvironmentName) { throw "Refusing: environment is '$($org.Detail.FriendlyName)', expected '$ExpectedEnvironmentName'." }

$snapshot = Read-RegisterSnapshot -Json (Get-Content -Raw $SnapshotPath -Encoding utf8)
$schema = Get-Content -Raw $SchemaPath | ConvertFrom-Json -Depth 50
$base = [int]"$($schema.publisher.optionValuePrefix)0000"
function Get-Opt([string]$choice, [string]$value) { $i = [array]::IndexOf(@($schema.choices.$choice), $value); if ($i -lt 0) { throw "'$value' is not a $choice choice." }; $base + $i }
$config = @{}; Import-Csv $ConfigPath | ForEach-Object { $config[$_.key] = $_.value }
foreach ($r in @((Invoke-Dv 'crdr_configs?$select=crdr_key,crdr_value').value)) { $config[$r.crdr_key] = $r.crdr_value }
$today = [datetime]::UtcNow.Date
$src = Get-Opt 'signalsource' 'feed'

$plan = foreach ($row in $snapshot.rows) {
    $s = ConvertFrom-RegisterRow -Row $row -Today $today -Config $config
    $key = "crdr_signals(crdr_source=$src,crdr_externalid='$($s.externalid)')"
    $existing = try { Invoke-Dv "$key`?`$select=crdr_signalid" } catch { $null }
    $body = [ordered]@{
        crdr_title = $s.title; crdr_summary = $s.summary; crdr_keydate = $s.keydate; crdr_datelabel = $s.datelabel
        crdr_horizon = (Get-Opt 'horizon' $s.horizon); crdr_actionrequired = $s.actionrequired; crdr_nature = (Get-Opt 'nature' $s.nature)
        crdr_jurisdiction = $s.jurisdiction; crdr_sectors = $s.sectors; crdr_url = $s.url; crdr_products = $s.products; crdr_lastchanged = $s.lastchanged
    }
    if (-not $existing) { $body.crdr_firstseen = [datetime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ') }
    [pscustomobject]@{ Action = $(if ($existing) { 'update' } else { 'create' }); Id = $s.externalid; DateLabel = $s.datelabel; KeyDate = $s.keydate; Key = $key; Body = $body
        Snapshot = ($row | ConvertTo-Json -Depth 10 -Compress); LastChanged = $s.lastchanged }
}
$inSnapshot = @($plan | ForEach-Object Id)
$stored = @((Invoke-Dv "crdr_signals?`$select=crdr_externalid&`$filter=crdr_source eq $src and startswith(crdr_externalid,'REG-')").value | ForEach-Object crdr_externalid)
$notInSnapshot = @($stored | Where-Object { $inSnapshot -notcontains $_ })

"PLAN ($ExpectedEnvironmentName): register $($snapshot.tag), $($snapshot.edition) edition, cut $($snapshot.cut_on), $(@($plan).Count) rows"
$plan | Format-Table Action, Id, KeyDate, DateLabel -AutoSize | Out-String -Width 200
if ($notInSnapshot.Count) { "Not in this snapshot (left as they are, never deleted): $($notInSnapshot -join ', ')" }
if (-not $Apply) { 'Plan only. Nothing was changed. Re-run with -Apply.'; return }
foreach ($p in $plan) {
    Invoke-Dv $p.Key 'PATCH' $p.Body | Out-Null
    if ($p.Action -eq 'create') {
        # As the collectors do: a 'created' version row, which triggers the raise signal events flow (regulatory.new,
        # ADR 0028 step 8, derive-reg-03). Updates write none: a change to a regulatory signal raises no event.
        $id = (Invoke-Dv "$($p.Key)?`$select=crdr_signalid").crdr_signalid
        $at = [datetime]::UtcNow.ToString('yyyy-MM-ddTHH:mm:ssZ')
        Invoke-Dv 'crdr_signalversions' 'POST' @{ crdr_name = "$($p.Id) $at"; 'crdr_signal@odata.bind' = "/crdr_signals($id)"
            crdr_snapshotjson = $p.Snapshot; crdr_capturedon = $at; crdr_changedfields = 'created' } | Out-Null
    }
    "$($p.Action) $($p.Id)"
}
"Done: $(@($plan).Count) signal(s) from $($snapshot.tag)."
