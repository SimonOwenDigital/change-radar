#Requires -Version 7.0
<#
.SYNOPSIS
    Copies the public part of this repository into a checkout of the public one (ADR 0026). Maintainers only.
.DESCRIPTION
    Plans by default: lists what would be held back, and checks every public file, inside and out, for identifiers,
    links to files that aren't public, and the tenant's own ids. -Apply also replaces the contents of -Target, commits
    there and tags v<version>. It never pushes: it prints the commands, for a person to run.

    The ids to look for are read from the signed-in Azure CLI and pac (tenant, subscription, user, reader app, Key Vault
    names, environments). They are passed in memory, and never printed or stored. If any can't be read, it refuses.
    Text inside images can't be checked: look at new screenshots yourself.
.EXAMPLE
    pwsh -File setup/dev/Publish-Public.ps1 -Version 0.3.0
    pwsh -File setup/dev/Publish-Public.ps1 -Version 0.3.0 -Target C:/Dev/change-radar-public -Apply
    pwsh -File setup/dev/Publish-Public.ps1 -Version 0.3.0 -Assets
    pwsh -File setup/dev/Publish-Public.ps1 -Version 0.5.0 -Target C:/Dev/change-radar-public -Apply -DocsCorrection
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory)][ValidatePattern('^\d+\.\d+\.\d+$')][string]$Version,
    [string]$Target,
    [string]$ReaderAppName = 'crdr-reader',
    [switch]$Assets,
    [switch]$Apply,
    # Documents corrected after a release (ADR 0034): the release is already tagged; commit the corrected public files
    # on top, and leave the tag on the release's own commit, which names the solutions that shipped.
    [switch]$DocsCorrection
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$repo = (Resolve-Path (Join-Path $PSScriptRoot '..' '..')).Path
if ($Apply -and -not $Target) { throw '-Apply needs -Target, a checkout of the public repository.' }

# Forbidden values
$forbid = [System.Collections.Generic.List[string]]::new()
function Add-Forbidden([string]$What, $Values) {
    $kept = @($Values | Where-Object { $_ -and "$_".Length -ge 5 })
    if (-not $kept) { throw "Can't read the $What to check for (az login, and pac auth)." }
    $kept | ForEach-Object { $forbid.Add("$_") }
}
$account = az account show -o json | ConvertFrom-Json
Add-Forbidden 'account' @($account.tenantId, $account.id, $account.user.name)
Add-Forbidden 'user id' @(az ad signed-in-user show --query id -o tsv)
Add-Forbidden 'reader app id' @(az ad app list --filter "displayName eq '$ReaderAppName'" --query '[].[appId,id]' -o tsv | ForEach-Object { $_ -split '\s+' })
Add-Forbidden 'Key Vault names' @(az keyvault list --query '[].name' -o tsv)
$envs = @(pac env list --json | ConvertFrom-Json)
Add-Forbidden 'environments' @($envs | ForEach-Object { $_.OrganizationId; $_.EnvironmentIdentifier; ([uri]$_.EnvironmentUrl).Host; $_.UniqueName })
$env:CRDR_FORBID = $forbid -join "`n"

try {
    $python = @('run', '--no-project', '--python', '3.13', '--with', 'pypdf==7.1.1', 'python')
    $publish = Join-Path $repo 'tools' 'publish' 'publish.py'
    if ($Assets) {
        $out = Join-Path $repo 'out' 'release' $Version
        $files = @(Get-ChildItem $out -File | Where-Object Name -notlike '*-DRAFT.zip')
        if (-not $files) { throw "No release files in $out." }
        uv @python $publish --files @($files.FullName)
        if ($LASTEXITCODE) { throw 'The release files were refused.' }
        return
    }
    uv @python (Join-Path $repo 'tools' 'publish' 'test_publish.py') | Select-Object -Last 1
    if ($LASTEXITCODE) { throw 'The publish tests fail.' }
    $cmd = @($publish, '--repo', $repo, '--allow', (Join-Path $repo 'tools' 'publish' 'public-paths.txt'), '--require-link', 'empoweryour.world')
    if ($Apply) {
        $tagged = [bool](git -C $Target tag --list "v$Version")
        if ($tagged -and -not $DocsCorrection) { throw "Refusing: v$Version is already tagged in the target. For corrected documents, add -DocsCorrection." }
        if ($DocsCorrection -and -not $tagged) { throw "Refusing: -DocsCorrection needs v$Version already tagged in the target." }
        $cmd += '--target', $Target
    } else { $cmd += '--show-held' }
    uv @python @cmd
    if ($LASTEXITCODE) { throw 'Refused. Nothing was published.' }
} finally { $env:CRDR_FORBID = $null }

if (-not $Apply) { Write-Host 'Plan only. Re-run with -Target and -Apply.'; return }
git -C $Target add -A
if ($DocsCorrection) {
    git -C $Target commit -q -m "Change Radar ${Version}: documents corrected"
    if ($LASTEXITCODE) { throw 'Nothing to commit in the target, or the commit failed.' }
    Write-Host "Committed the corrected documents in the target; v$Version stays on the release commit. Look through it, then, by a person:"
    Write-Host "  git -C $Target push origin HEAD:main"
    return
}
git -C $Target commit -q -m "Change Radar $Version"
if ($LASTEXITCODE) { throw 'Nothing to commit in the target, or the commit failed.' }
git -C $Target tag "v$Version"
Write-Host "Committed and tagged v$Version in the target. Look through it, then, by a person:"
Write-Host "  git -C $Target push origin main v$Version"
