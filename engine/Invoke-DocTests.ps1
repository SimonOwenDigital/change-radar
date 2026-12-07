#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the release documentation checks (tests/docs/cases.json, ADR 0034) against engine/ChangeRadar.DocChecks.psm1,
    then checks the real shipped documents, README and diagram source. Exit code 1 on any failure. New-Release.ps1 runs
    it with every other suite, so a release with retired terms or wrong counts in its documents can't be built.
#>
[CmdletBinding()]
param(
    [string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'docs' 'cases.json'),
    [string]$TermsPath = (Join-Path $PSScriptRoot '..' 'tests' 'docs' 'retired-terms.csv'),
    [string]$Repo = (Join-Path $PSScriptRoot '..')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.DocChecks.psm1') -Force
$t = Get-Content -Raw $CasesPath | ConvertFrom-Json -Depth 20
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = "$got"; Note = $note }) }
function Note($c) { if ($c.PSObject.Properties['note']) { $c.note } }
function Same($a, $b) { (@($a) -join '|') -ceq (@($b) -join '|') }

$facts = Get-SolutionFacts $Repo
foreach ($k in 'tables', 'coreFlows', 'handlerFlows', 'roles', 'roleNames') {
    Add-Row "facts.$k" (Same $facts.$k $t.facts.expected.$k) (@($facts.$k) -join ',') $t.facts.note
}
foreach ($c in $t.retired.cases) {
    $g = @(Find-RetiredTerm @([pscustomobject]@{ file = $c.file; text = $c.text }) @($t.retired.terms))
    Add-Row $c.id (Same $g $c.expected) ($g -join '; ') (Note $c)
}
foreach ($c in $t.counts.cases) {
    $g = @(Test-DocCount $c.text $t.counts.facts)
    Add-Row $c.id (Same $g $c.expected) ($g -join '; ') (Note $c)
}
foreach ($c in $t.rendered.cases) {
    $g = @(Test-RenderedDiagram $c.files $c.manifest)
    Add-Row $c.id (Same $g $c.expected) ($g -join '; ') ''
}
# The real check.
$stale = @(Test-RenderedDiagram (Get-DiagramHash (Join-Path $Repo 'docs/diagrams')) (Get-Content -Raw (Join-Path $Repo 'docs/diagrams/rendered.json') -ErrorAction SilentlyContinue | ConvertFrom-Json -AsHashtable))
$files = Get-ShippedDocFile $Repo
$terms = @(Import-Csv $TermsPath)
$hits = @(Find-RetiredTerm $files $terms)
# The release notes keep each release's own counts as history, so they're left out of the count check.
$counts = @($files | Where-Object file -ne 'docs/releases.md' | ForEach-Object { $f = $_; Test-DocCount $f.text $facts | ForEach-Object { "$($f.file): $_" } })
Add-Row 'shipped.retired' ($hits.Count -eq $t.shipped.expected.retiredHits) "$($files.Count) files; $($hits -join '; ')" 'retired terms in shipped documents, README and diagrams'
Add-Row 'shipped.diagrams' ($stale.Count -eq $t.shipped.expected.staleDiagrams) "$($stale -join '; ')" 'every PNG rendered from its current SVG'
Add-Row 'shipped.counts' ($counts.Count -eq $t.shipped.expected.countProblems) "$($counts -join '; ')" 'counts in shipped documents, README and diagrams'

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
