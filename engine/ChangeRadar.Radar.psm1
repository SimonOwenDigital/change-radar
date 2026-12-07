#Requires -Version 7.0
<#
    Reference implementation of the radar home page logic (ADR 0012): time-to-land buckets, the impact shown for an
    item, its timeline row, and the headline and tile counts. Pure functions; the generative page must agree.
#>
Set-StrictMode -Version Latest

$script:High = @('high', 'critical')
$script:Retiring = @('deprecation', 'breaking')

function Get-Prop($o, [string]$name) { if ($null -eq $o) { return $null }; if ($o -is [hashtable]) { return $o[$name] }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $null } }
# Date-only strings (e.g. a Dataverse date-only key date) are UTC days, never local time.
function ConvertTo-UtcDay($d) { if (-not $d) { return $null }; if ($d -is [datetime]) { return $d.ToUniversalTime().Date }; [datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime.Date }
function Get-DaysToLand($KeyDate, [datetime]$Today) { $kd = ConvertTo-UtcDay $KeyDate; if (-not $kd) { return $null }; [int]$kd.Subtract($Today.Date).TotalDays }

function Get-TimeBucket {
    <# landed (past), next30 (0-30 days), m1to3 (31-91), m3to6 (92-183), later (184 or more), nodate (no key date). #>
    param($KeyDate, [datetime]$Today = [datetime]::UtcNow.Date)
    $d = Get-DaysToLand $KeyDate $Today
    if ($null -eq $d) { 'nodate' } elseif ($d -lt 0) { 'landed' } elseif ($d -le 30) { 'next30' } elseif ($d -le 91) { 'm1to3' } elseif ($d -le 183) { 'm3to6' } else { 'later' }
}

function Get-ItemImpact {
    <# Live override, else live estate rating (when the estate still has exposure), else the signal's generic rating. #>
    param($Signal, $Live)
    $ov = Get-Prop $Live 'overrideImpact'; $est = Get-Prop $Live 'estateImpact'; $gen = Get-Prop $Signal 'genericImpact'
    if ($ov) { [pscustomobject]@{ impact = "$ov"; basis = 'override' } }
    elseif ($est -and $est -ne 'none') { [pscustomobject]@{ impact = "$est"; basis = 'estate' } }
    elseif ($gen) { [pscustomobject]@{ impact = "$gen"; basis = 'generic' } }
    else { [pscustomobject]@{ impact = 'unrated'; basis = 'none' } }
}

function Get-TimelineRow {
    <# shipped, retiring, imminent, future; 'none' for incidents (they stay in the Now tile) and regulatory signals (their own section, ADR 0028). #>
    param($Signal, [datetime]$Today = [datetime]::UtcNow.Date)
    if ((Get-Prop $Signal 'source') -eq 'graph_health' -or (Test-RegulatorySignal $Signal)) { return 'none' }
    $d = Get-DaysToLand (Get-Prop $Signal 'keyDate') $Today
    $launched = (Get-Prop $Signal 'source') -eq 'roadmap' -and "$(Get-Prop $Signal 'dateLabel')" -like 'Launched*'
    if ($launched -or ($null -ne $d -and $d -lt 0 -and -not (Get-Prop $Signal 'actionRequired'))) { return 'shipped' }
    if ($script:Retiring -contains "$(Get-Prop $Signal 'nature')") { return 'retiring' }
    if (@('now', 'imminent') -contains "$(Get-Prop $Signal 'horizon')") { return 'imminent' }
    'future'
}

function Format-RadarHeadline {
    param([int]$ActionRequired, [int]$HighImpact, $Next)
    $a = if ($ActionRequired -eq 0) { 'No items need action' } elseif ($ActionRequired -eq 1) { '1 item needs action' } else { "$ActionRequired items need action" }
    $h = if ($HighImpact -eq 0) { 'none are rated high impact' } elseif ($HighImpact -eq 1) { '1 is rated high impact' } else { "$HighImpact are rated high impact" }
    $n = if ($Next) { "The next deadline is $(Get-Prop $Next 'keyDate'): $(Get-Prop $Next 'title')." } else { 'No upcoming deadline.' }
    "$a, and $h. $n"
}

function Get-RadarSummary {
    <# Tile counts and headline over active signals (each may carry a 'live' assessment). Regulatory signals are counted
       only in 'regulatory': they are unrated and say nothing about the estate (ADR 0028). #>
    param([object[]]$Signals = @(), [datetime]$Today = [datetime]::UtcNow.Date)
    $regulatory = @($Signals | Where-Object { Test-RegulatorySignal $_ }).Count
    $items = @($Signals | Where-Object { (Get-Prop $_ 'source') -ne 'graph_health' -and -not (Test-RegulatorySignal $_) })
    $incidents = @($Signals | Where-Object { (Get-Prop $_ 'source') -eq 'graph_health' -and (Get-Prop $_ 'horizon') -eq 'now' }).Count
    $action = @($items | Where-Object { Get-Prop $_ 'actionRequired' })
    $high = @($items | Where-Object { $script:High -contains (Get-ItemImpact $_ (Get-Prop $_ 'live')).impact }).Count
    $retiring = @($items | Where-Object {
            $script:Retiring -contains "$(Get-Prop $_ 'nature')" -and ((Get-Prop $_ 'actionRequired') -or ($null -eq ($d = Get-DaysToLand (Get-Prop $_ 'keyDate') $Today)) -or $d -ge 0) }).Count
    $future = @($items | Where-Object { (Get-Prop $_ 'source') -eq 'roadmap' -and (Get-Prop $_ 'horizon') -eq 'future' }).Count
    $next = @($action | Where-Object { ($d = Get-DaysToLand (Get-Prop $_ 'keyDate') $Today) -ne $null -and $d -ge 0 } |
            Sort-Object { ConvertTo-UtcDay (Get-Prop $_ 'keyDate') }, { Get-Prop $_ 'title' }) | Select-Object -First 1
    $nextOut = if ($next) { [pscustomobject]@{ id = (Get-Prop $next 'id'); keyDate = (ConvertTo-UtcDay (Get-Prop $next 'keyDate')).ToString('yyyy-MM-dd'); title = (Get-Prop $next 'title') } } else { $null }
    [pscustomobject]@{ regulatory = $regulatory; incidentsActive = $incidents; actionRequired = $action.Count; highImpact = $high; retiring = $retiring; futureRoadmap = $future; nextDeadline = $nextOut
        headline = (Format-RadarHeadline $action.Count $high $nextOut) }
}

function Test-InPatternWindow {
    <# Patterns (ADR 0012 addendum, 2026-11-22): key date on or after today minus 90 UTC days, or no key date; everything with -ShowOlder. #>
    param($KeyDate, [datetime]$Today = [datetime]::UtcNow.Date, [switch]$ShowOlder)
    if ($ShowOlder) { return $true }
    $d = Get-DaysToLand $KeyDate $Today
    $null -eq $d -or $d -ge -90
}

function Test-RegulatorySignal($Signal) { "$(Get-Prop $Signal 'nature')" -eq 'regulatory' }

function Test-InRegulatoryTimeFrame {
    <# Time frame on the Regulatory change section (Simon, 2026-12-01): next30, next90, next365 keep items dated today to
       today plus N UTC days; past keeps items dated before today. Any of them leaves undated items out. Empty or unknown
       filters nothing. The date is the item's own (applies from, published or the feed's date), so the labels never say
       "applies" (claim limits). #>
    param($KeyDate, [datetime]$Today = [datetime]::UtcNow.Date, [string]$TimeFrame = '')
    $days = @{ next30 = 30; next90 = 90; next365 = 365 }
    if (-not $TimeFrame -or -not ($days.ContainsKey($TimeFrame) -or $TimeFrame -ceq 'past')) { return $true }
    $d = Get-DaysToLand $KeyDate $Today
    if ($null -eq $d) { return $false }
    if ($TimeFrame -ceq 'past') { return $d -lt 0 }
    $d -ge 0 -and $d -le $days[$TimeFrame]
}

function Test-InRegulatorySector {
    <# Sector filter on the Regulatory change section (Simon, 2026-12-02): a signal tagged with the sector, or with no
       sector at all (a horizontal row, or a feed item), which applies to every sector. Empty filters nothing. #>
    param([string]$Sectors, [string]$Sector = '')
    if (-not $Sector) { return $true }
    $codes = @("$Sectors" -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $codes.Count -eq 0 -or $codes -ccontains $Sector
}

function Format-SectorLabel {
    <# A register sector code as a label: 'life-sciences' reads 'Life sciences'. Made from the code, so a new register
       sector needs no change here. #>
    param([string]$Code)
    $s = "$Code".Trim() -replace '-', ' '
    if (-not $s) { return '' }
    $s.Substring(0, 1).ToUpperInvariant() + $s.Substring(1)
}

function Get-RegulatoryItems {
    <# The Regulatory change section (ADR 0028): regulatory signals in the patterns window (or all with -ShowOlder), one
       jurisdiction when given, the time frame when given, and the sector when given; newest key date first, then title,
       no date last. #>
    param([object[]]$Signals = @(), [datetime]$Today = [datetime]::UtcNow.Date, [switch]$ShowOlder, [string]$Jurisdiction = '', [string]$TimeFrame = '', [string]$Sector = '')
    $list = @($Signals | Where-Object {
            (Test-RegulatorySignal $_) -and (Test-InPatternWindow (Get-Prop $_ 'keyDate') $Today -ShowOlder:$ShowOlder) -and
            (-not $Jurisdiction -or "$(Get-Prop $_ 'jurisdiction')" -ceq $Jurisdiction) -and (Test-InRegulatoryTimeFrame (Get-Prop $_ 'keyDate') $Today $TimeFrame) -and
            (Test-InRegulatorySector "$(Get-Prop $_ 'sectors')" $Sector) })
    $dated = @($list | Where-Object { Get-Prop $_ 'keyDate' } | Sort-Object @{ Expression = { ConvertTo-UtcDay (Get-Prop $_ 'keyDate') }; Descending = $true }, @{ Expression = { "$(Get-Prop $_ 'title')" } })
    $undated = @($list | Where-Object { -not (Get-Prop $_ 'keyDate') } | Sort-Object { "$(Get-Prop $_ 'title')" })
    @($dated + $undated | ForEach-Object { Get-Prop $_ 'id' })
}

# The same document from a feed and from the EYW register (ADR 0029 M2, backlog B4; Simon 2026-12-01: keep both, and make
# clear they're the same item from different sources): their links name the same CELEX number, and the register row
# (id starting REG-) is a whole document (id ending -DOC). Returns a hashtable: signal id -> partner ids, sorted.
function Get-SameDocument($Signals) {
    $celex = { param($u) $m = [regex]::Match("$u", '(?i)CELEX(?::|%3A)([0-9A-Z()]+)'); if ($m.Success) { $m.Groups[1].Value.ToUpperInvariant() } else { $null } }
    $docs = @{}
    foreach ($s in $Signals) { $id = "$($s.id)"; if ($id.StartsWith('REG-') -and $id.EndsWith('-DOC')) { $c = & $celex $s.url; if ($c) { $docs[$c] = @($docs[$c]) + $id | Where-Object { $_ } } } }
    $out = @{}
    foreach ($s in $Signals) {
        $id = "$($s.id)"
        if ($id.StartsWith('REG-')) { continue }
        $c = & $celex $s.url
        if (-not $c -or -not $docs.ContainsKey($c)) { continue }
        foreach ($r in $docs[$c]) {
            $out[$id] = @(@($out[$id]) + $r | Where-Object { $_ } | Sort-Object -Unique)
            $out[$r] = @(@($out[$r]) + $id | Where-Object { $_ } | Sort-Object -Unique)
        }
    }
    $out
}

Export-ModuleMember -Function Get-SameDocument, Get-TimeBucket, Get-ItemImpact, Get-TimelineRow, Format-RadarHeadline, Get-RadarSummary, Test-InPatternWindow, Test-InRegulatoryTimeFrame, Test-InRegulatorySector, Format-SectorLabel, Get-RegulatoryItems
