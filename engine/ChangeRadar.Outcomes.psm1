#Requires -Version 7.0
<#
.SYNOPSIS
    Outcome views (ADR 0031, release plan 0.5.0): which outcomes a signal belongs to, where it sits on the Overview, push
    or pull, capability needs, risk area, audience group, time windows, the triage target and persona defaults.
.DESCRIPTION
    Pure functions: no Dataverse, no clock (today is passed in). Signals use the schema's choice names (nature,
    impactType) and theme names. The Radar page mirrors these functions; tests/outcomes/outcomes.json is the contract
    for both. Rules come from seed/outcome-rules.csv and seed/capability-map.csv, which admins can edit.
#>
Set-StrictMode -Version Latest

$script:Outcomes = @('run', 'obl', 'val', 'cap', 'ado', 'est')          # the canonical order (rail, after lead and part)
$script:PlaceOrder = @('est', 'run', 'obl', 'cap', 'ado', 'val')        # Overview placement: the first that matches
$script:Personas = [ordered]@{
    admin = @{ lead = @('run'); part = @('obl', 'est'); lands = 'run'; time = 'now'; costFirst = $false }
    coe   = @{ lead = @('val', 'cap', 'ado'); part = @('run', 'est'); lands = 'home'; time = '90'; costFirst = $false }
    gov   = @{ lead = @('obl'); part = @('run'); lands = 'obl'; time = '90'; costFirst = $false }
    arch  = @{ lead = @('cap', 'est'); part = @('obl', 'val'); lands = 'home'; time = '12'; costFirst = $false }
    spon  = @{ lead = @('val', 'ado'); part = @('cap'); lands = 'val'; time = '12'; costFirst = $false }
    fin   = @{ lead = @('val'); part = @('cap', 'est'); lands = 'val'; time = '12'; costFirst = $true }
}
$script:Spans = @{ now = 14; '90' = 90; '12' = 365 }

function Get-Field($o, [string]$name) {
    if ($null -eq $o) { return $null }
    if ($o -is [System.Collections.IDictionary]) { return $o[$name] }
    $p = $o.PSObject.Properties[$name]
    if ($p) { $p.Value } else { $null }
}
function ConvertTo-Day($value) {
    if ($null -eq $value -or "$value" -eq '') { return $null }
    if ($value -is [datetime]) { return $value.Date }
    [datetime]::ParseExact("$value".Substring(0, 10), 'yyyy-MM-dd', $null)
}

function Test-IsIncident($Signal) { (Get-Field $Signal 'nature') -eq 'incident' -or (Get-Field $Signal 'theme') -eq 'Service incidents' }
# Only a service health issue (source graph_health) can be resolved: the service health flow stores the horizon future for a
# resolved issue and now for one that isn't (ADR 0007 and its addendum of 28 December 2026). No horizon: not known to be resolved.
function Test-IsServiceHealth($Signal) { (Get-Field $Signal 'source') -eq 'graph_health' }
function Test-IsResolved($Signal) { (Test-IsServiceHealth $Signal) -and (Get-Field $Signal 'horizon') -eq 'future' }

function Read-OutcomeRules([string]$Path) { @(Import-Csv $Path) }
function Read-CapabilityMap([string]$Path) { @(Import-Csv $Path) }

# One cell: alternatives separated by |; a leading ! means none of them. Exact, or a case-insensitive substring for audience.
function Test-Cell([string]$cell, $value, [switch]$Substring) {
    $cell = "$cell".Trim()
    if (-not $cell) { return $true }
    $negate = $cell.StartsWith('!')
    $alts = @($cell.TrimStart('!').Split('|') | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $v = "$value"
    $hit = [bool]($alts | Where-Object { if ($Substring) { $v.IndexOf($_, [StringComparison]::OrdinalIgnoreCase) -ge 0 } else { $v -ceq $_ } })
    if ($negate) { -not $hit } else { $hit }
}
function Test-Flag([string]$flag, $Signal) {
    switch ("$flag".Trim()) {
        '' { $true }
        'incident' { Test-IsIncident $Signal }
        'action' { [bool](Get-Field $Signal 'actionRequired') }
        'exposure' { [int](Get-Field $Signal 'liveExposures') -gt 0 }
        default { $false }
    }
}
function Test-Row($Row, $Signal) {
    (Test-Cell (Get-Field $Row 'theme') (Get-Field $Signal 'theme')) -and
    (Test-Cell (Get-Field $Row 'nature') (Get-Field $Signal 'nature')) -and
    (Test-Cell (Get-Field $Row 'impacttype') (Get-Field $Signal 'impactType')) -and
    (Test-Cell (Get-Field $Row 'audience') (Get-Field $Signal 'audience') -Substring) -and
    (Test-Flag (Get-Field $Row 'flag') $Signal)
}

function Get-CapabilityNeed($Signal, $Map) {
    $seen = [Collections.Generic.List[string]]::new()
    foreach ($r in $Map) { if (-not $seen.Contains($r.capability) -and (Test-Row $r $Signal)) { $seen.Add($r.capability) } }
    $seen.ToArray()
}

function Get-SignalOutcome($Signal, $Rules, $Map) {
    $out = foreach ($o in $script:Outcomes) {
        $hit = if ($o -eq 'cap') { @(Get-CapabilityNeed $Signal $Map).Count -gt 0 }
               else { [bool]($Rules | Where-Object { $_.outcome -eq $o -and $_.use -eq 'both' -and (Test-Row $_ $Signal) }) }
        if ($hit) { $o }
    }
    @($out | Sort-Object)
}

function Get-OverviewSector($Signal, $Rules, $Map) {
    foreach ($o in $script:PlaceOrder) {
        if ($Rules | Where-Object { $_.outcome -eq $o -and (Test-Row $_ $Signal) }) { return $o }
    }
    $null
}

function Get-SignalForce($Signal) {
    $nature = Get-Field $Signal 'nature'; $it = Get-Field $Signal 'impactType'
    if ($it -eq 'risk' -or (Get-Field $Signal 'actionRequired') -or $nature -in 'breaking', 'deprecation', 'incident', 'regulatory', 'licensing') { return 'push' }
    if ($it -in 'opportunity', 'risk_and_opportunity' -or $nature -eq 'new_capability') { return 'pull' }
    'push'
}

function Get-RiskArea($Signal) {
    $aud = "$(Get-Field $Signal 'audience')"; $theme = "$(Get-Field $Signal 'theme')"; $title = "$(Get-Field $Signal 'title')"; $prod = "$(Get-Field $Signal 'products')"
    if ($aud -match '(?i)security') { return 'Security' }
    if ($aud -match '(?i)privacy|compliance|data protection' -or $title -match '(?i)\b(data|privacy|retention|residency)\b') { return 'Data and privacy' }
    if ($theme -match 'AI models|Agents|Copilot' -or $prod -match 'Copilot|AI Builder') { return 'AI' }
    if ($theme -eq 'Governance and controls') { return 'Governance controls' }
    'Other'
}

function Get-AudienceGroup($Signal) {
    $aud = "$(Get-Field $Signal 'audience')"; $theme = "$(Get-Field $Signal 'theme')"
    if ($aud -match '(?i)end users' -or $theme -eq 'Copilot for end users') { return 'End users' }
    if ($aud -match '(?i)maker|builder' -or $theme -eq 'Maker experience') { return 'Makers' }
    'Admins and others'
}

function Get-OutcomePlacementDay($Signal, [datetime]$Today) {
    <# ADR 0041, decision 5, as engine Get-PlacementDate: Microsoft's action date until it passes, then the date in the
       text if there is one, otherwise the key date. #>
    $key = ConvertTo-Day (Get-Field $Signal 'keyDate'); $text = ConvertTo-Day (Get-Field $Signal 'textDate')
    if ($null -eq $text -or ((Get-Field $Signal 'actionRequired') -and $null -ne $key -and $key -ge $Today.Date)) { $key } else { $text }
}

function Test-InOutcomeWindow($Signal, [string]$Range, [datetime]$Today, [switch]$ByKeyDate) {
    # The outcome lists and their time range use the placement date; "Needs you" and "Action due" stay on the key date
    # (-ByKeyDate; ADR 0041, decision 6). A service health issue is in every window while it isn't resolved, whatever its age,
    # and in none once it is (ADR 0007's addendum of 28 December 2026; release plan 0.7, row 1). Any other incident is in from
    # 14 days ago onwards, as before.
    if ((Test-IsIncident $Signal) -and (Test-IsServiceHealth $Signal)) { return -not (Test-IsResolved $Signal) }
    $day = if ($ByKeyDate) { ConvertTo-Day (Get-Field $Signal 'keyDate') } else { Get-OutcomePlacementDay $Signal $Today }
    if ($null -eq $day) { return $false }
    $n = ($day - $Today.Date).Days
    if (Test-IsIncident $Signal) { return $n -ge -14 }
    $n -ge 0 -and $n -le $script:Spans[$Range]
}

function Get-WorkingDays([datetime]$From, [datetime]$Today) {
    $n = 0
    for ($d = $From.Date.AddDays(1); $d -le $Today.Date; $d = $d.AddDays(1)) { if ($d.DayOfWeek -notin 'Saturday', 'Sunday') { $n++ } }
    $n
}

function Get-TriageStatus($Exposures, $Targets, [datetime]$Today) {
    $open = @($Exposures | Where-Object { (Get-Field $_ 'status') -eq 'new' -and (Get-Field $_ 'source') -eq 'live' })
    $oldestOf = { param($set) if ($set.Count) { Get-WorkingDays (@($set | ForEach-Object { ConvertTo-Day (Get-Field $_ 'createdOn') } | Sort-Object)[0]) $Today } else { $null } }
    $all = & $oldestOf $open
    $critical = @($open | Where-Object { (Get-Field $_ 'rating') -eq 'critical' })
    $crit = & $oldestOf $critical
    [pscustomobject]@{
        toReview = $open.Count
        oldestWaiting = $all
        breach = ($null -ne $all -and $all -gt [int](Get-Field $Targets 'days'))
        criticalWaiting = $crit
        criticalBreach = ($null -ne $crit -and $crit -gt [int](Get-Field $Targets 'critical'))
        criticalToReview = $critical.Count
    }
}

# The Critical waiting tile (release plan 0.7, row 1): the number of Critical exposures waiting, and the oldest one's working
# days against the Critical target, red past it.
function Get-CriticalTile($Triage, [int]$Target) {
    $days = Get-Field $Triage 'criticalWaiting'
    if ($null -eq $days) { return [pscustomobject]@{ value = 0; sub = 'no Critical exposure waiting'; warn = $false } }
    [pscustomobject]@{
        value = [int](Get-Field $Triage 'criticalToReview')
        sub = "oldest $days working day$(if ($days -eq 1) { '' } else { 's' }) · target $Target"
        warn = [bool](Get-Field $Triage 'criticalBreach')
    }
}

function Get-KeepRunningItems($Signals, [datetime]$Today) {
    [pscustomobject]@{
        actionDue = @($Signals | Where-Object { (Get-Field $_ 'actionRequired') -and -not (Test-IsIncident $_) -and (Test-InOutcomeWindow $_ 'now' $Today -ByKeyDate) })
        incidents = @($Signals | Where-Object { (Test-IsIncident $_) -and (Test-InOutcomeWindow $_ 'now' $Today) })
    }
}

function Get-PersonaDefaults([string]$Persona) {
    $p = if ($Persona -and $script:Personas.Contains($Persona)) { $script:Personas[$Persona] } else { $script:Personas['admin'] }
    $rest = @($script:Outcomes | Where-Object { $_ -notin $p.lead -and $_ -notin $p.part })
    [pscustomobject]@{ lead = $p.lead; part = $p.part; lands = $p.lands; time = $p.time; rail = @($p.lead + $p.part + $rest); costFirst = $p.costFirst }
}

function Test-OutcomeSeed($Rules, $Map, [string[]]$Themes, $Schema) {
    $natures = @($Schema.choices.nature); $types = @($Schema.choices.impacttype)
    $bad = { param($cell, $allowed) @("$cell".TrimStart('!').Split('|') | ForEach-Object { $_.Trim() } | Where-Object { $_ -and $_ -cnotin $allowed }) }
    $problem = { param($check, $text) [pscustomobject]@{ check = $check; problem = $text } }
    foreach ($r in $Rules) {
        if ($r.outcome -notin $script:Outcomes) { & $problem 'outcomeRulesValid' "$($r.id): unknown outcome '$($r.outcome)'" }
        if ($r.use -notin 'both', 'place') { & $problem 'outcomeRulesValid' "$($r.id): use '$($r.use)' isn't both or place" }
        foreach ($v in & $bad $r.theme $Themes) { & $problem 'outcomeRulesValid' "$($r.id): theme '$v' isn't in seed/themes.csv" }
        foreach ($v in & $bad $r.nature $natures) { & $problem 'outcomeRulesValid' "$($r.id): nature '$v' isn't a schema choice" }
        foreach ($v in & $bad $r.impacttype $types) { & $problem 'outcomeRulesValid' "$($r.id): impact type '$v' isn't a schema choice" }
        if ("$($r.flag)".Trim() -and $r.flag -notin 'incident', 'action', 'exposure') { & $problem 'outcomeRulesValid' "$($r.id): flag '$($r.flag)' isn't incident, action or exposure" }
        if (-not ("$($r.theme)$($r.nature)$($r.impacttype)$($r.audience)$($r.flag)".Trim())) { & $problem 'outcomeRulesValid' "$($r.id): no condition" }
        if ($r.outcome -eq 'cap' -and $r.use -eq 'both') { & $problem 'capabilityFromMap' "$($r.id): Capability membership comes from the capability map, so cap rows are place only" }
    }
    foreach ($m in $Map) {
        if ($m.kind -notin 'benefit', 'cope') { & $problem 'capabilityMapValid' "$($m.id): kind '$($m.kind)' isn't benefit or cope" }
        foreach ($v in & $bad $m.theme $Themes) { & $problem 'capabilityMapValid' "$($m.id): theme '$v' isn't in seed/themes.csv" }
        foreach ($v in & $bad $m.nature $natures) { & $problem 'capabilityMapValid' "$($m.id): nature '$v' isn't a schema choice" }
        if (-not ("$($m.theme)$($m.nature)$($m.audience)".Trim())) { & $problem 'capabilityMapValid' "$($m.id): no condition" }
        if ("$($m.module)".Trim()) { & $problem 'noModulesInPublicMap' "$($m.id): module '$($m.module)' in the public seed" }
    }
    foreach ($g in ($Map | Group-Object capability)) {
        if (@($g.Group.kind | Sort-Object -Unique).Count -gt 1) { & $problem 'capabilityMapValid' "$($g.Name): rows disagree on kind" }
    }
}

# The seed files reach Dataverse as one crdr_config row each (key outcome_rule.<id> or capability_map.<id>), so admins edit
# a rule in the app and the page reads them with the other settings. No new table.
$script:ConfigShape = @{
    'outcome-rules'  = @{ prefix = 'outcome_rule.'; fields = @('outcome', 'use', 'theme', 'nature', 'impacttype', 'audience', 'flag'); required = @('outcome', 'use') }
    'capability-map' = @{ prefix = 'capability_map.'; fields = @('capability', 'kind', 'theme', 'nature', 'audience', 'module'); required = @('capability', 'kind') }
}
function ConvertTo-OutcomeConfigRow($Row, [ValidateSet('outcome-rules', 'capability-map')][string]$File) {
    $shape = $script:ConfigShape[$File]
    $o = [ordered]@{}; foreach ($f in $shape.fields) { $o[$f] = "$(Get-Field $Row $f)" }
    [pscustomobject]@{ key = "$($shape.prefix)$(Get-Field $Row 'id')"; value = ($o | ConvertTo-Json -Compress); description = "$(Get-Field $Row 'description')" }
}
function ConvertFrom-OutcomeConfig($Rows) {
    $rules = [Collections.Generic.List[object]]::new(); $map = [Collections.Generic.List[object]]::new(); $problems = [Collections.Generic.List[object]]::new()
    foreach ($r in @($Rows | Sort-Object { "$(Get-Field $_ 'key')" })) {
        $key = "$(Get-Field $r 'key')"
        $file = if ($key.StartsWith('outcome_rule.')) { 'outcome-rules' } elseif ($key.StartsWith('capability_map.')) { 'capability-map' } else { continue }
        $shape = $script:ConfigShape[$file]
        $v = try { "$(Get-Field $r 'value')" | ConvertFrom-Json -ErrorAction Stop } catch { $null }
        if ($null -eq $v -or @($shape.required | Where-Object { -not "$(Get-Field $v $_)".Trim() }).Count) { $problems.Add([pscustomobject]@{ key = $key; problem = 'not a valid rule' }); continue }
        $o = [ordered]@{ id = $key.Substring($shape.prefix.Length) }
        foreach ($f in $shape.fields) { $o[$f] = "$(Get-Field $v $f)" }
        $o['description'] = "$(Get-Field $r 'description')"
        if ($file -eq 'outcome-rules') { $rules.Add([pscustomobject]$o) } else { $map.Add([pscustomobject]$o) }
    }
    [pscustomobject]@{ rules = $rules.ToArray(); map = $map.ToArray(); problems = $problems.ToArray() }
}

# triage_target_days (default 2) and triage_target_days_critical (default 1), in working days: a whole number, 0 or more.
function Get-TriageTargets($Config) {
    $read = { param($name, $default) $s = "$(Get-Field $Config $name)".Trim(); if ($s -match '^\d+$') { [int]$s } else { $default } }
    [pscustomobject]@{ days = & $read 'triage_target_days' 2; critical = & $read 'triage_target_days_critical' 1 }
}

# Chart + agenda (ADR 0029 M3): Now and 90 days in weeks (Monday starts), 12 months in months, from today's bin to the bin
# of the range's last day. An item dated before today (an incident) goes in the first bin.
function Get-AgendaBin([datetime]$Day, [string]$Granularity) {
    $d = $Day.Date
    if ($Granularity -eq 'month') { return [datetime]::new($d.Year, $d.Month, 1) }
    $d.AddDays(-(([int]$d.DayOfWeek + 6) % 7))
}
function Get-AgendaBins([string]$Range, [datetime]$Today) {
    $g = if ($Range -eq '12') { 'month' } else { 'week' }
    $first = Get-AgendaBin $Today $g; $last = Get-AgendaBin $Today.Date.AddDays($script:Spans[$Range]) $g
    $bins = [Collections.Generic.List[datetime]]::new()
    for ($b = $first; $b -le $last; $b = $(if ($g -eq 'month') { $b.AddMonths(1) } else { $b.AddDays(7) })) { $bins.Add($b) }
    [pscustomobject]@{ granularity = $g; bins = $bins.ToArray() }
}
function Get-AgendaItemBin([datetime]$KeyDate, [string]$Range, [datetime]$Today) {
    $g = if ($Range -eq '12') { 'month' } else { 'week' }
    $first = Get-AgendaBin $Today $g; $b = Get-AgendaBin $KeyDate $g
    if ($b -lt $first) { $first } else { $b }
}

Export-ModuleMember -Function Get-AgendaBins, Get-AgendaItemBin, Read-OutcomeRules, Read-CapabilityMap, Get-SignalOutcome, Get-OverviewSector, Get-SignalForce,
    Get-CapabilityNeed, Get-RiskArea, Get-AudienceGroup, Test-InOutcomeWindow, Get-WorkingDays, Get-TriageStatus, Get-CriticalTile,
    Get-KeepRunningItems, Get-PersonaDefaults, Test-OutcomeSeed, ConvertTo-OutcomeConfigRow, ConvertFrom-OutcomeConfig,
    Get-TriageTargets
