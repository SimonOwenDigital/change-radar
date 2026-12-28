#Requires -Version 7.0
<#
.SYNOPSIS
    Builds the document diagrams: runs figures.py (SVG), then renders each SVG to a 2x PNG with Microsoft Edge headless,
    which uses the same Segoe UI fonts as Word. Word embeds the SVG and uses the PNG as its fallback.
.PARAMETER EdgeTimeoutSeconds
    The longest the script waits for one figure's PNG, in seconds (60 by default). An Edge still running then is stopped.
.PARAMETER Edge
    The program to run in place of the installed Microsoft Edge: the full path of an executable or a .cmd file.
    For tests of the time limit; leave it out for a real build.
.EXAMPLE
    pwsh -File tools/diagrams/render.ps1
#>
[CmdletBinding()]
param([string]$OutDir = (Join-Path $PSScriptRoot '..' '..' 'docs' 'diagrams'), [int]$Scale = 2, [int]$EdgeTimeoutSeconds = 60, [string]$Edge)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$OutDir = (Resolve-Path $OutDir).Path
uv run --no-project --python 3.13 (Join-Path $PSScriptRoot 'figures.py') $OutDir
if ($LASTEXITCODE) { throw 'figures.py failed.' }
$edgeExe = if ($Edge) { $Edge } else { @('C:\Program Files (x86)\Microsoft\Edge\Application\msedge.exe', 'C:\Program Files\Microsoft\Edge\Application\msedge.exe') | Where-Object { Test-Path $_ } | Select-Object -First 1 }
if (-not $edgeExe) { throw 'Microsoft Edge not found.' }
$tmp = Join-Path ([IO.Path]::GetTempPath()) ('crdr-diagrams-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory $tmp | Out-Null
foreach ($svg in Get-ChildItem $OutDir -Filter *.svg) {
    $text = [IO.File]::ReadAllText($svg.FullName)
    if ($text -notmatch 'width="(\d+)" height="(\d+)"') { throw "No size in $($svg.Name)." }
    $w = [int]$Matches[1]; $h = [int]$Matches[2]
    $html = Join-Path $tmp ($svg.BaseName + '.html')
    [IO.File]::WriteAllText($html, "<!doctype html><html><head><meta charset='utf-8'><style>html,body{margin:0;padding:0;background:#fff;overflow:hidden}</style></head><body>$text</body></html>")
    $png = Join-Path $OutDir ($svg.BaseName + '.png')
    # The old PNG goes first, so an Edge that returns early can't leave it in place (7 December 2026: one did).
    Remove-Item $png -ErrorAction SilentlyContinue
    # Edge is started as its own process and given a time limit: on 23 December 2026 one wrote its PNG and never exited,
    # and the build waited on it for 10 minutes until it was stopped by hand.
    $edgeArgs = @('--headless=new', '--disable-gpu', '--hide-scrollbars', '--no-first-run', "--force-device-scale-factor=$Scale", "--window-size=$w,$h", "`"--screenshot=$png`"", ('"file:///' + ($html -replace '\\', '/') + '"'))
    # Its output goes to pipes that are read and dropped, not to files: an Edge child can hold a file open after it ends.
    $start = [System.Diagnostics.ProcessStartInfo]::new($edgeExe, ($edgeArgs -join ' '))
    $start.UseShellExecute = $false; $start.CreateNoWindow = $true; $start.RedirectStandardOutput = $true; $start.RedirectStandardError = $true
    $proc = [System.Diagnostics.Process]::Start($start)
    try {
        $proc.BeginOutputReadLine(); $proc.BeginErrorReadLine()
        $last = -1; $stable = 0; $deadline = (Get-Date).AddSeconds($EdgeTimeoutSeconds)
        while ((Get-Date) -lt $deadline) {
            Start-Sleep -Milliseconds 250
            $size = if (Test-Path $png) { (Get-Item $png).Length } else { 0 }
            if ($size -gt 0 -and $size -eq $last) { $stable++ } else { $stable = 0 }
            $last = $size
            # Done when Edge has exited and the PNG has stopped growing, or the PNG has been unchanged for 5 seconds.
            if (($proc.HasExited -and $stable -ge 1) -or $stable -ge 20) { break }
        }
    }
    finally {
        # Whatever happened above, no Edge is left running. Only the Edge this script started, and what it started.
        if (-not $proc.HasExited) {
            # It can exit between the check and the stop; that is not a failure.
            try { $proc.Kill($true); $null = $proc.WaitForExit(5000) } catch { Write-Verbose "Stopping Edge: $($_.Exception.Message)" }
            Write-Host ("{0,-34} stopped an Edge that had not exited" -f $svg.Name)
        }
        $proc.Dispose()
    }
    if (-not (Test-Path $png) -or (Get-Item $png).Length -eq 0) { throw "Rendering $($svg.Name) failed." }
    Write-Host ("{0,-34} {1}x{2} -> {3}" -f $svg.Name, $w, $h, (Split-Path $png -Leaf))
}
Remove-Item $tmp -Recurse -Force
# The record engine/Invoke-DocTests.ps1 checks: each PNG rendered from its current SVG (ADR 0034).
Import-Module (Join-Path $PSScriptRoot '..' '..' 'engine' 'ChangeRadar.DocChecks.psm1') -Force
$record = [ordered]@{}
$hashes = Get-DiagramHash $OutDir
foreach ($k in ($hashes.Keys | Sort-Object)) { $record[$k] = [ordered]@{ svg = $hashes[$k].svg; png = $hashes[$k].png } }
$record | ConvertTo-Json | Set-Content -Encoding utf8 (Join-Path $OutDir 'rendered.json')
Write-Host "Recorded $($record.Count) diagrams in rendered.json."
