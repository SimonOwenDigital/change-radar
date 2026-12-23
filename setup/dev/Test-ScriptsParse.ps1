#Requires -Version 7.0
<#
.SYNOPSIS
    Parses the repository's PowerShell files and lists any that don't parse. Changes nothing and connects to nothing.
.DESCRIPTION
    Run it before the first deploy from a branch, and before asking for a review: a script that doesn't parse fails
    only when it is run, which for a deploy script is at the deploy (#122, 22 December 2026).
    It reads every .ps1 and .psm1 file that git tracks, or that is new and not ignored. With -Since, it reads only the
    files that differ from that commit or branch.
    Exit code 1 if any file fails to parse or can't be found, or if no file was read.
.PARAMETER Since
    A commit or branch to compare with, for example origin/main: only files changed since it are read.
.PARAMETER Root
    The repository's folder. Defaults to the one this script is in.
.EXAMPLE
    ./setup/dev/Test-ScriptsParse.ps1
.EXAMPLE
    ./setup/dev/Test-ScriptsParse.ps1 -Since origin/main
#>
[CmdletBinding()]
param(
    [string]$Since,
    [string]$Root = (Join-Path $PSScriptRoot '..' '..')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$Root = (Resolve-Path $Root).Path
# core.quotePath=false: git otherwise writes a name with accented letters in an escaped form that isn't the file's path.
$listed = [Collections.Generic.List[string]]::new()
if ($Since) {
    git -C $Root rev-parse --verify --quiet "$Since^{commit}" | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "'$Since' isn't a commit or branch git knows here." }
    $changed = @(git -C $Root -c core.quotePath=false diff --name-only --diff-filter=d $Since --)
    if ($LASTEXITCODE -ne 0) { throw 'git could not list the changed files.' }
    $listed.AddRange([string[]]$changed)
    $new = @(git -C $Root -c core.quotePath=false ls-files --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw 'git could not list the new files.' }
    $listed.AddRange([string[]]$new)
} else {
    $all = @(git -C $Root -c core.quotePath=false ls-files --cached --others --exclude-standard)
    if ($LASTEXITCODE -ne 0) { throw 'git could not list the files.' }
    $listed.AddRange([string[]]$all)
}
$files = @($listed | Where-Object { $_ -match '\.(ps1|psm1)$' } | Sort-Object -Unique)
$bad = 0; $missing = 0
foreach ($file in $files) {
    $full = Join-Path $Root $file
    # A file git still tracks but that has been deleted here, or a name this script couldn't follow.
    if (-not (Test-Path -LiteralPath $full)) { $missing++; "MISSING  $file"; continue }
    $tokens = $null; $errors = $null
    [void][Management.Automation.Language.Parser]::ParseFile($full, [ref]$tokens, [ref]$errors)
    if ($errors) {
        $bad++
        foreach ($e in $errors) { "FAIL  ${file}:$($e.Extent.StartLineNumber):$($e.Extent.StartColumnNumber): $($e.Message)" }
    }
}
"$($files.Count - $bad - $missing) parsed, $bad failed, $missing not found, $($files.Count) PowerShell files$(if ($Since) { " that differ from $Since" })"
if ($bad -or $missing -or (-not $Since -and $files.Count -eq 0)) { exit 1 }
