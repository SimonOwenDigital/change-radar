#Requires -Version 7.0
<#
.SYNOPSIS
    Runs the feed adapter cases (tests/feeds/cases.json) against engine/ChangeRadar.Feeds.psm1, using the feed rows in
    seed/feeds.csv and their profiles in seed/feed-profiles/, and the address cases (tests/feeds/redirects.json, ADR 0038).
    Exit code 1 on any failure.
#>
[CmdletBinding()]
param(
    [string]$CasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'feeds' 'cases.json'),
    [string]$RedirectCasesPath = (Join-Path $PSScriptRoot '..' 'tests' 'feeds' 'redirects.json'),
    [string]$SeedDir = (Join-Path $PSScriptRoot '..' 'seed')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot 'ChangeRadar.Feeds.psm1') -Force

$spec = Get-Content -Raw $CasesPath -Encoding utf8 | ConvertFrom-Json -Depth 30 -DateKind String
$feeds = @{}; Import-Csv (Join-Path $SeedDir 'feeds.csv') -Encoding utf8 | ForEach-Object { $feeds[$_.key] = $_ }
$today = [datetime]::ParseExact($spec.today, 'yyyy-MM-dd', $null)
$casesDir = Split-Path $CasesPath
$rows = [Collections.Generic.List[object]]::new()

foreach ($c in $spec.cases) {
    # A case can give its own day ('today', yyyy-MM-dd), for a date that depends on it; otherwise the file's.
    $caseToday = if ($c.PSObject.Properties['today']) { [datetime]::ParseExact($c.today, 'yyyy-MM-dd', $null) } else { $today }
    $feed = $feeds[$c.feed]
    $profile = Get-Content -Raw (Join-Path $SeedDir 'feed-profiles' $feed.profile) -Encoding utf8 | ConvertFrom-Json -Depth 20
    if ($profile.PSObject.Properties['queryFile']) {
        # As the seed loader does: a profile's query file is inlined into the profile as 'query' (ADR 0028).
        $profile | Add-Member -NotePropertyName query -NotePropertyValue (Get-FeedQuery (Join-Path $SeedDir 'feed-queries' $profile.queryFile)) -Force
    }
    if ($c.PSObject.Properties['profile']) { $profile = $c.profile }   # a case's own profile, for a shape no seeded feed has
    $content = Get-Content -Raw (Join-Path $casesDir $c.sample) -Encoding utf8
    $opts = @{}; $last = $null; $more = @{}
    # lastMarker and lastInScope are what the feed's row holds before the run (ADR 0044: the stored in-scope count).
    if ($c.PSObject.Properties['options']) { foreach ($p in $c.options.PSObject.Properties) { if ($p.Name -eq 'lastMarker') { $last = $p.Value } elseif ($p.Name -eq 'lastInScope') { $more.LastInScope = $p.Value } else { $opts[$p.Name] = $p.Value } } }
    $problems = [Collections.Generic.List[string]]::new()
    $x = $c.expect
    try { $r = Invoke-FeedAdapter -Content $content -Feed $feed -FeedProfile $profile -Today $caseToday -Config $spec.config -LastMarker $last -Options $opts @more }
    catch { $rows.Add([pscustomobject]@{ Case = $c.id; Result = 'FAIL'; Detail = "stopped: $($_.Exception.Message)"; Note = $c.note }); continue }
    if ($r.signals.Count -ne $x.count) { $problems.Add("count $($r.signals.Count), expected $($x.count)") }
    # inScope: the count the run leaves to be stored; null when the run leaves the stored count alone.
    if ($x.PSObject.Properties['inScope']) {
        if (-not $r.PSObject.Properties['inScope']) { $problems.Add('the run gives no in-scope count to store') }
        elseif ("$($r.inScope)" -cne "$($x.inScope)" -or ($null -eq $r.inScope) -ne ($null -eq $x.inScope)) { $problems.Add("in-scope count to store '$($r.inScope)', expected '$($x.inScope)'") }
    }
    if ((@($r.gaps) -join ' | ') -cne (@($x.gaps) -join ' | ')) { $problems.Add("gaps: $(@($r.gaps) -join ' | ')") }
    if ($x.PSObject.Properties['marker'] -and "$($r.marker)" -cne $x.marker) { $problems.Add("marker '$($r.marker)'") }
    if ($x.PSObject.Properties['status'] -and $r.status -ne $x.status) { $problems.Add("status $($r.status)") }
    if ($x.PSObject.Properties['signals']) {
        foreach ($s in $x.signals.PSObject.Properties) {
            $got = @($r.signals | Where-Object externalid -ceq $s.Name) | Select-Object -First 1
            if (-not $got) { $problems.Add("missing $($s.Name)"); continue }
            foreach ($f in $s.Value.PSObject.Properties) {
                if ($f.Name -eq 'summaryStartsWith') { if (-not "$($got.summary)".StartsWith($f.Value)) { $problems.Add("$($s.Name) summary '$("$($got.summary)".Substring(0, [math]::Min(80, "$($got.summary)".Length)))'") }; continue }
                if ("$($got.($f.Name))" -cne "$($f.Value)") { $problems.Add("$($s.Name) $($f.Name) '$($got.($f.Name))'") }
            }
        }
    }
    if ($x.PSObject.Properties['urlStartsWith'] -or $x.PSObject.Properties['urlContains']) {
        $u = Get-FeedRequestUrl -Feed $feed -FeedProfile $profile -Today $today
        if ($x.PSObject.Properties['urlStartsWith'] -and -not $u.StartsWith($x.urlStartsWith)) { $problems.Add("url starts '$($u.Substring(0, [math]::Min(120, $u.Length)))'") }
        if ($x.PSObject.Properties['urlContains']) { foreach ($part in $x.urlContains) { if (-not $u.Contains($part)) { $problems.Add("url lacks '$part'") } } }
    }
    if ($x.PSObject.Properties['absent']) { foreach ($a in $x.absent) { if (@($r.signals | Where-Object externalid -ceq $a).Count) { $problems.Add("unexpected $a") } } }
    $rows.Add([pscustomobject]@{ Case = $c.id; Result = $(if ($problems.Count) { 'FAIL' } else { 'PASS' }); Detail = ($problems -join '; '); Note = $c.note })
}
foreach ($c in (Get-Content -Raw $RedirectCasesPath -Encoding utf8 | ConvertFrom-Json -Depth 10).cases) {
    $responses = $c.responses
    $r = Resolve-FeedAddress -Url $c.url -Look { param($u) $p = @($responses.PSObject.Properties | Where-Object Name -ceq $u) | Select-Object -First 1; if ($p) { $p.Value } }
    $problems = @(foreach ($f in 'address', 'note') { if ($r.$f -cne $c.expect.$f) { "$f '$($r.$f)'" } })
    $rows.Add([pscustomobject]@{ Case = $c.id; Result = $(if ($problems.Count) { 'FAIL' } else { 'PASS' }); Detail = ($problems -join '; '); Note = $c.note })
}
$rows | Format-Table -AutoSize -Wrap | Out-String -Width 220
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
