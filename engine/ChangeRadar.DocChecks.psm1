#Requires -Version 7.0
<#
.SYNOPSIS
    Release documentation checks (ADR 0034): the facts the documents may state, read from the unpacked solutions; retired
    terms in shipped files; and counts in shipped text that disagree with the solutions. tests/docs/cases.json is the
    contract. Read-only: reads files in the repository.
#>
Set-StrictMode -Version Latest

# Counts and names read from the unpacked solutions, never typed.
function Get-SolutionFacts([string]$Repo) {
    $core = Join-Path $Repo 'solutions/ChangeRadarCore/src'
    $handlers = Join-Path $Repo 'solutions/ChangeRadarHandlers/src'
    [pscustomobject]@{
        tables = @(Get-ChildItem (Join-Path $core 'Entities') -Directory | Where-Object Name -like 'crdr_*').Count
        coreFlows = @(Get-ChildItem (Join-Path $core 'Workflows') -Filter *.json).Count
        handlerFlows = @(Get-ChildItem (Join-Path $handlers 'Workflows') -Filter *.json).Count
        roles = @(Get-ChildItem (Join-Path $core 'Roles') -Filter *.xml).Count
        roleNames = @(Get-ChildItem (Join-Path $core 'Roles') -Filter *.xml | ForEach-Object BaseName | Sort-Object)
    }
}

# What ships: every document in the docs pack (tools/docbuild/documents.csv), the README and the diagram source.
function Get-ShippedDocFile([string]$Repo) {
    $paths = @(Import-Csv (Join-Path $Repo 'tools/docbuild/documents.csv') | ForEach-Object {
        $p = "docs/$($_.source).md"
        if (-not (Test-Path (Join-Path $Repo $p))) { $p = "$($_.source).md" }
        $p
    }) + @('README.md', 'tools/diagrams/figures.py')
    foreach ($p in ($paths | Sort-Object -Unique)) {
        $full = Join-Path $Repo $p
        if (Test-Path $full) { [pscustomobject]@{ file = $p; text = (Get-Content -Raw $full) } }
    }
}

# A retired term, as a phrase with case ignored, in any shipped file its allowedIn (path prefixes, ';'-separated in the
# CSV, or an array in the cases) doesn't cover.
function Find-RetiredTerm($Files, $Terms) {
    $(foreach ($f in $Files) {
        foreach ($t in $Terms) {
            $allowed = @(if ($t.allowedIn -is [array]) { $t.allowedIn } else { "$($t.allowedIn)".Split(';') }) | Where-Object { "$_".Trim() }
            if (@($allowed | Where-Object { $f.file.StartsWith("$_".Trim()) }).Count) { continue }
            if ($f.text -match ('(?i)(?<![\w-])' + [regex]::Escape($t.term) + '(?![\w-])')) { "$($f.file): $($t.term)" }
        }
    }) | Sort-Object
}

# A count of security roles, roles or tables that disagrees with the solution. 'a table of' carries no count.
function Test-DocCount([string]$Text, $Facts) {
    foreach ($m in [regex]::Matches($Text, '(?<![\w.])(\d+) (security roles|roles|Dataverse tables|tables)\b')) {
        $n = [int]$m.Groups[1].Value; $what = $m.Groups[2].Value
        $want = if ($what -match 'roles') { $Facts.roles } else { $Facts.tables }
        if ($n -ne $want) { "$n $what (the solution has $want)" }
    }
}

# Each diagram's SVG and PNG, by SHA-256 (the PNG is $null when missing).
function Get-DiagramHash([string]$Dir) {
    $out = @{}
    foreach ($svg in Get-ChildItem $Dir -Filter *.svg) {
        $png = Join-Path $Dir ($svg.BaseName + '.png')
        $out[$svg.BaseName] = @{ svg = (Get-FileHash $svg.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
            png = $(if (Test-Path $png) { (Get-FileHash $png -Algorithm SHA256).Hash.ToLowerInvariant() } else { $null }) }
    }
    $out
}

# A diagram whose PNG wasn't rendered from its current SVG, against the record render.ps1 writes (docs/diagrams/rendered.json).
function Test-RenderedDiagram($Files, $Manifest) {
    $get = { param($o, $k) if ($null -eq $o) { $null } elseif ($o -is [System.Collections.IDictionary]) { $o[$k] } else { $p = $o.PSObject.Properties[$k]; if ($p) { $p.Value } else { $null } } }
    $names = if ($Files -is [System.Collections.IDictionary]) { @($Files.Keys) } else { @($Files.PSObject.Properties.Name) }
    foreach ($n in ($names | Sort-Object)) {
        $f = & $get $Files $n; $m = & $get $Manifest $n
        if (-not (& $get $f 'png')) { "${n}: no PNG" }
        elseif (-not $m) { "${n}: never rendered" }
        elseif ((& $get $f 'svg') -ne (& $get $m 'svg')) { "${n}: the SVG changed since its PNG was rendered" }
        elseif ((& $get $f 'png') -ne (& $get $m 'png')) { "${n}: the PNG isn't the one rendered" }
    }
}

Export-ModuleMember -Function Get-SolutionFacts, Get-ShippedDocFile, Find-RetiredTerm, Test-DocCount, Get-DiagramHash, Test-RenderedDiagram
