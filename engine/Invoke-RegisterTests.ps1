#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the register row cases (tests/register/cases.json) against engine/ChangeRadar.Register.psm1. Exit code 1 on any failure.
#>
[CmdletBinding()]
param([string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'register' 'cases.json'))
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Register.psm1') -Force
$spec = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String
$today = [datetime]::ParseExact($spec.today, 'yyyy-MM-dd', $null)
$rows = [Collections.Generic.List[object]]::new()
foreach ($c in $spec.cases) {
    $problems = [Collections.Generic.List[string]]::new()
    $s = $null; $err = $null
    try { $s = ConvertFrom-RegisterRow -Row $c.row -Today $today -Config $spec.config } catch { $err = $_.Exception.Message }
    if ($c.PSObject.Properties['expectError']) {
        if ($err -cne $c.expectError) { $problems.Add("error '$err'") }
    } elseif ($err) {
        $problems.Add("error '$err'")
    } else {
        foreach ($f in $c.expected.PSObject.Properties) { if ("$($s.($f.Name))" -cne "$($f.Value)") { $problems.Add("$($f.Name) '$($s.($f.Name))'") } }
    }
    $rows.Add([pscustomobject]@{ Case = $c.id; Result = $(if ($problems.Count) { 'FAIL' } else { 'PASS' }); Detail = ($problems -join '; ') })
}
foreach ($c in @($spec.PSObject.Properties['snapshots'] ? $spec.snapshots : @())) {
    $problems = [Collections.Generic.List[string]]::new()
    $s = $null; $err = $null
    try { $s = Read-RegisterSnapshot -Json $c.json } catch { $err = $_.Exception.Message }
    if ($c.PSObject.Properties['expectError']) { if ($err -cne $c.expectError) { $problems.Add("error '$err'") } }
    elseif ($err) { $problems.Add("error '$err'") }
    else {
        if ($s.tag -cne $c.expected.tag) { $problems.Add("tag '$($s.tag)'") }
        if ($s.cut_on -cne $c.expected.cut_on) { $problems.Add("cut_on '$($s.cut_on)'") }
        if (@($s.rows).Count -ne $c.expected.rows) { $problems.Add("rows $(@($s.rows).Count)") }
        if ($c.expected.PSObject.Properties['edition'] -and $s.edition -cne $c.expected.edition) { $problems.Add("edition '$($s.edition)'") }
    }
    $rows.Add([pscustomobject]@{ Case = $c.id; Result = $(if ($problems.Count) { 'FAIL' } else { 'PASS' }); Detail = ($problems -join '; ') })
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
