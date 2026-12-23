#Requires -Version 7.0
<#
.SYNOPSIS
    Checks the generated flow designs (solutions/design/flows) against tests/flows/flows.json: start times of the nightly
    chain, the inventory types left out, the environment capabilities given to prompts, the values that decide what
    is read or deleted, and which loops really run side by side. Exit code 1 on any failure.
.DESCRIPTION
    Reads the designs as text and JSON; it runs no flow. What the flows write is checked live by
    setup/dev/Test-EstateParity.ps1 and setup/dev/Test-ExposureParity.ps1.
#>
[CmdletBinding()]
param(
    [string]$Path = (Join-Path $PSScriptRoot '..' 'tests' 'flows' 'flows.json'),
    [string]$FlowsDir = (Join-Path $PSScriptRoot '..' 'solutions' 'design' 'flows'),
    [string]$InventoryQuery = (Join-Path $PSScriptRoot '..' 'queries' 'inventory.ps1'),
    [string]$SignaturesPath = (Join-Path $PSScriptRoot '..' 'seed' 'asset-signatures.json')
)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$d = Get-Content -Raw $Path -Encoding utf8 | ConvertFrom-Json -Depth 20
$rows = [Collections.Generic.List[object]]::new()
function Add-Row($id, $ok, $got, $note) { $rows.Add([pscustomobject]@{ Case = $id; Result = $(if ($ok) { 'PASS' } else { 'FAIL' }); Got = $got; Note = $note }) }
function Read-Flow([string]$Name) { (Get-Content -Raw (Join-Path $FlowsDir "$Name.json") -Encoding utf8 | ConvertFrom-Json -Depth 100).properties.definition }
function Find-Action($Actions, [string]$Name) {
    foreach ($a in $Actions.PSObject.Properties) {
        if ($a.Name -eq $Name) { return $a.Value }
        if ($a.Value.PSObject.Properties['actions']) { $f = Find-Action $a.Value.actions $Name; if ($f) { return $f } }
        if ($a.Value.PSObject.Properties['else'] -and $a.Value.else.PSObject.Properties['actions']) { $f = Find-Action $a.Value.else.actions $Name; if ($f) { return $f } }
    }
}

foreach ($c in $d.schedules.cases) {
    $r = (Read-Flow $c.flow).triggers.Recurrence.recurrence
    $minutes = @(if ($r.schedule.PSObject.Properties['minutes']) { $r.schedule.minutes })
    $got = (@($r.schedule.hours) | ForEach-Object { $h = $_; if ($minutes) { $minutes | ForEach-Object { '{0:00}:{1:00}' -f [int]$h, [int]$_ } } else { '{0:00}:any minute' -f [int]$h } }) -join ', '
    Add-Row $c.id ($got -ceq $c.expected) $got $c.flow
}

# A flow that waits for the flow before it (ADR 0040, section 7): the wait is the flow's first step and nothing starts
# beside it; it looks for the other flow's run row since midnight UTC, pauses only while there is none, has a time
# limit that its tries can reach, pauses when the look-up itself fails too, and the flow goes on whether the row was
# found or not. The loop's and the pause's conditions are compared whole, so a changed one fails here.
if (-not @($d.waits.cases).Count) { throw "No cases in 'waits'." }
foreach ($c in $d.waits.cases) {
    $def = Read-Flow $c.flow; $bad = [Collections.Generic.List[string]]::new()
    $roots = @($def.actions.PSObject.Properties | Where-Object { -not @($_.Value.runAfter.PSObject.Properties).Count } | ForEach-Object Name)
    if (($roots -join ',') -cne $c.loop) { $bad.Add("the flow starts with '$($roots -join ', ')'") }
    $w = $def.actions.PSObject.Properties[$c.loop]?.Value
    if (-not $w -or $w.type -ne 'Until') { $bad.Add("no Until named $($c.loop)") }
    else {
        if ("$($w.limit.timeout)" -cne $c.timeout) { $bad.Add("time limit '$($w.limit.timeout)'") }
        $inner = @($w.actions.PSObject.Properties)
        $look = @($inner | Where-Object { $_.Value.type -eq 'OpenApiConnection' -and $_.Value.inputs.parameters.entityName -eq 'crdr_collectionruns' })
        if ($look.Count -ne 1) { $bad.Add("$($look.Count) look-ups of run rows") }
        else {
            $filter = "$($look[0].Value.inputs.parameters.'$filter')"
            if (-not $filter.Contains("crdr_collector eq '$($c.collector)'")) { $bad.Add("the look-up isn't for '$($c.collector)'") }
            if (-not $filter.Contains("crdr_startedon ge @{startOfDay(utcNow())}")) { $bad.Add("the look-up isn't limited to today") }
            $value = "body('$($look[0].Name)')?['value']"
            if ("$($w.expression)" -cne "@greater(length(coalesce($value, json('[]'))), 0)") { $bad.Add("the loop doesn't end when the look-up finds a row") }
            $ifs = @($inner | Where-Object { $_.Value.type -eq 'If' -and @($_.Value.actions.PSObject.Properties | Where-Object { $_.Value.type -eq 'Wait' }).Count })
            if ($ifs.Count -eq 1) {
                $eq = @($ifs[0].Value.expression.equals)
                if ($eq.Count -ne 2 -or "$($eq[0])" -cne "@empty($value)" -or $eq[1] -isnot [bool] -or -not $eq[1]) { $bad.Add("the pause isn't only for a look-up that found nothing") }
                $after = @(if ($ifs[0].Value.runAfter.PSObject.Properties[$look[0].Name]) { $ifs[0].Value.runAfter.($look[0].Name) })
                foreach ($s in 'Succeeded', 'Failed', 'TimedOut') { if ($after -notcontains $s) { $bad.Add("no pause when the look-up is $s") } }
            }
            $limit = try { [Xml.XmlConvert]::ToTimeSpan("$($w.limit.timeout)") } catch { [timespan]::Zero }
            $unit = @{ Minute = 60; Hour = 3600; Second = 1 }["$(($c.every -split ' ')[1])"]
            if (-not $unit -or ([double]$w.limit.count * [double]($c.every -split ' ')[0] * $unit) -lt $limit.TotalSeconds) { $bad.Add("$($w.limit.count) tries of $($c.every) end before the time limit") }
            $pause =@($inner | ForEach-Object { $_; if ($_.Value.PSObject.Properties['actions']) { $_.Value.actions.PSObject.Properties } } | Where-Object { $_.Value.type -eq 'Wait' })
            if ($pause.Count -ne 1) { $bad.Add("$($pause.Count) pauses") }
            elseif ("$($pause[0].Value.inputs.interval.count) $($pause[0].Value.inputs.interval.unit)" -cne $c.every) { $bad.Add("pauses $($pause[0].Value.inputs.interval.count) $($pause[0].Value.inputs.interval.unit)") }
            elseif (@($inner | Where-Object { $_.Value.type -eq 'Wait' }).Count) { $bad.Add('pauses even when the row is there') }
        }
    }
    $next = $def.actions.PSObject.Properties[$c.then]?.Value
    $states = @(if ($next -and $next.runAfter.PSObject.Properties[$c.loop]) { $next.runAfter.($c.loop) })
    foreach ($s in 'Succeeded', 'Failed', 'TimedOut') { if ($states -notcontains $s) { $bad.Add("$($c.then) doesn't run when the wait is $s") } }
    Add-Row $c.id (-not $bad.Count) $(if ($bad.Count) { $bad -join '; ' } else { "waits for $($c.collector), then goes on" }) "$($c.flow) $($c.loop)"
}

$clauses = (Find-Action (Read-Flow 'CollectEstate').actions 'Query_page').inputs.parameters.'body/Clauses'
$inFlow = @(($clauses | Where-Object { $_.PSObject.Properties['Operator'] -and $_.Operator -eq '!in~' }).Values | ForEach-Object { $_.Trim("'") })
$line = @(Get-Content $InventoryQuery | Where-Object { $_ -match '^\$excluded = ' })
if ($line.Count -ne 1) { throw "Expected one `$excluded line in $InventoryQuery, found $($line.Count)." }
$inQuery = @([regex]::Matches($line[0], "'(microsoft\.[^']+)'") | ForEach-Object { $_.Groups[1].Value })
foreach ($c in $d.inventoryTypes.cases) {
    $got = "flow $($inFlow -contains $c.type), query $($inQuery -contains $c.type)"
    Add-Row $c.id ($got -ceq "flow $($c.excluded), query $($c.excluded)") $got $c.type
}
$diff = @(Compare-Object @($inFlow | Where-Object { $_ -ne 'microsoft.powerplatform/environments' }) $inQuery | ForEach-Object InputObject)
Add-Row 'inv-same' ($diff.Count -eq 0) $(if ($diff) { "differ on $($diff -join ', ')" } else { 'same list' }) 'the flow and the query leave out the same types'

foreach ($c in $d.promptCapabilities.cases) {
    # The whole fact: this condition, then this capability and nothing between them.
    $text = "$((Find-Action (Read-Flow $c.flow).actions $c.action).inputs)"
    $fact = "if($($c.condition), createArray(addProperty(addProperty(json('{""facet"":""capability""}'), 'value', '$($c.capability)')"
    $hit = $text.Contains($fact)
    Add-Row $c.id $hit $(if ($hit) { "condition as expected in $($c.action)" } else { "missing or different in $($c.action)" }) $c.capability
}
foreach ($c in $d.exactValues.cases) {
    $v = Find-Action (Read-Flow $c.flow).actions $c.action
    foreach ($part in $c.at.Split('.')) { $v = if ($null -eq $v) { $null } elseif ($part -match '^\d+$') { @($v)[[int]$part] } else { $v.PSObject.Properties[$part]?.Value } }
    $ok = "$v" -ceq $c.expected
    Add-Row $c.id $ok $(if ($ok) { 'as expected' } else { "$v" }) "$($c.action) $($c.at)"
}
$inSeed = @((Get-Content -Raw $SignaturesPath | ConvertFrom-Json -Depth 20).environmentCapabilities.capability)
$untested = @($inSeed | Where-Object { @($d.promptCapabilities.cases.capability) -notcontains $_ })
Add-Row 'pcap-all' ($untested.Count -eq 0) $(if ($untested) { "no case for $($untested -join ', ')" } else { 'every seeded capability has a case' }) 'seed/asset-signatures.json environmentCapabilities'

# Microsoft runs a loop inside another loop one item at a time, whatever its setting says, so a setting there does nothing.
# In a loop that does run side by side, adding to a variable is safe, but setting or reading one isn't.
function Find-Loops($Actions, [string]$Outer, [string]$Flow) {
    foreach ($a in $Actions.PSObject.Properties) {
        if ($a.Value.type -eq 'Switch') { throw "$Flow has a Switch ($($a.Name)). Teach Find-Loops to look inside one." }
        $isLoop = $a.Value.type -eq 'Foreach'
        $atOnce = if ($isLoop -and $a.Value.PSObject.Properties['runtimeConfiguration']) { [int]$a.Value.runtimeConfiguration.concurrency.repetitions } else { 1 }
        if ($isLoop) { [pscustomobject]@{ flow = $Flow; loop = $a.Name; outer = $Outer; atOnce = $atOnce; actions = $a.Value.actions } }
        $inner = if ($a.Value.type -in 'Foreach', 'Until' -and -not $Outer) { $a.Name } else { $Outer }
        if ($a.Value.PSObject.Properties['actions']) { Find-Loops $a.Value.actions $inner $Flow }
        if ($a.Value.PSObject.Properties['else'] -and $a.Value.else.PSObject.Properties['actions']) { Find-Loops $a.Value.else.actions $inner $Flow }
    }
}
$loops = @(Get-ChildItem $FlowsDir -Filter '*.json' | ForEach-Object { Find-Loops (Read-Flow $_.BaseName).actions '' $_.BaseName })
$inert = @($loops | Where-Object { $_.outer -and $_.atOnce -gt 1 } | ForEach-Object { "$($_.flow) $($_.loop)" })
$known = @($d.parallelLoops.knownInert | ForEach-Object { "$($_.flow) $($_.loop)" })
$new = @($inert | Where-Object { $_ -notin $known }); $old = @($known | Where-Object { $_ -notin $inert })
Add-Row 'par-inner' (-not $new) $(if ($new) { "has no effect: $($new -join ', ')" } else { 'none but those listed' }) 'no loop inside another is set to run side by side'
Add-Row 'par-known' (-not $old) $(if ($old) { "no longer so: $($old -join ', ')" } else { 'the list is right' }) 'the listed ones are still as listed'
foreach ($c in $d.parallelLoops.cases) {
    $l = @($loops | Where-Object { $_.flow -eq $c.flow -and $_.loop -eq $c.loop })
    $got = if ($l.Count -ne 1) { "found $($l.Count) times" } elseif ($l[0].outer) { "inside $($l[0].outer)" } else { "$($l[0].atOnce) at once" }
    Add-Row $c.id ($got -ceq "$($c.atOnce) at once") $got "$($c.flow) $($c.loop)"
}
$unsafe = @($loops | Where-Object { -not $_.outer -and $_.atOnce -gt 1 } | ForEach-Object { $text = $_.actions | ConvertTo-Json -Depth 100 -Compress; if ($text -match '"type":"SetVariable"|variables\(') { "$($_.flow) $($_.loop)" } })
Add-Row 'par-vars' (-not $unsafe) $(if ($unsafe) { "sets or reads a variable: $($unsafe -join ', ')" } else { 'none' }) 'a loop that runs side by side only adds to variables'

# A step may read only steps that run before it. Every step named in body('X'), outputs('X'), actions('X') or
# result('X') must be one of: a step reached by following runAfter back from the reader, inside its own block; a step
# inside one of those; or a step the block that holds the reader could itself read. Two changes that each add steps
# after the same step can otherwise merge into two side-by-side branches, one of which reads the other (#122's merge,
# 22 Dec 2026). Blocks are a flow's top level, a scope's, a loop's or a condition's steps, and a switch's cases.
# Function and step names are matched without regard to case, and a read of a name that is no step fails.
# Not checked: a read built from a variable or a parameter, and the trigger. Allowed here, though Power Automate may
# refuse it: a read, from outside, of a step that sits inside more than one loop.
$readCount = 0; $stepCount = 0; $flowCount = 0
function Get-Blocks($step) {
    if ($step -isnot [Collections.IDictionary]) { return }
    if ($step['actions']) { , $step['actions'] }
    if ($step['else'] -is [Collections.IDictionary] -and $step['else']['actions']) { , $step['else']['actions'] }
    if ($step['default'] -is [Collections.IDictionary] -and $step['default']['actions']) { , $step['default']['actions'] }
    if ($step['cases'] -is [Collections.IDictionary]) { foreach ($c in $step['cases'].Values) { if ($c['actions']) { , $c['actions'] } } }
}
function Get-Inside($step) { foreach ($b in @(Get-Blocks $step)) { foreach ($k in $b.Keys) { $k; Get-Inside $b[$k] } } }
function Test-Block($block, [string[]]$inherited, [string]$flow, $names) {
    $before = @{}
    function Get-Before([string]$name) {
        if ($before.ContainsKey($name)) { return $before[$name] }
        $before[$name] = @()   # guards against a loop in runAfter
        $set = [Collections.Generic.HashSet[string]]::new()
        if (-not $block.Contains($name)) { throw "${flow}: a step runs after '$name', which isn't beside it." }
        $after = $block[$name]['runAfter']
        foreach ($p in @($after ? $after.Keys : @())) { [void]$set.Add($p); foreach ($q in (Get-Before $p)) { [void]$set.Add($q) } }
        $before[$name] = @($set); return $before[$name]
    }
    foreach ($name in $block.Keys) {
        $script:stepCount++
        $step = $block[$name]
        $ok = [Collections.Generic.HashSet[string]]::new([string[]]@($inherited), [StringComparer]::OrdinalIgnoreCase)
        foreach ($p in @(Get-Before $name)) { [void]$ok.Add($p); foreach ($q in @(Get-Inside $block[$p])) { [void]$ok.Add($q) } }
        # The step's own text, without the steps it holds: those are checked in their own block.
        $own = [ordered]@{}; foreach ($k in $step.Keys) { if ($k -cnotin 'actions', 'else', 'default', 'cases') { $own[$k] = $step[$k] } }
        $text = $own | ConvertTo-Json -Depth 100 -Compress
        $read = [regex]::Matches($text, "(?:body|outputs|actions|result)\('([^']+)'\)", 'IgnoreCase') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
        # An Until loop tests its condition after its steps have run, so the condition may read them.
        $untilSteps = "$($step['type'])" -eq 'Until' ? @(Get-Inside $step) : @()
        foreach ($r in $read) {
            if ($r -eq $name) { continue }
            $script:readCount++
            if (-not $names.Contains($r)) { "${flow}: $name reads $r, which is no step"; continue }
            if (-not $ok.Contains($r) -and $untilSteps -notcontains $r) { "${flow}: $name reads $r" }
        }
        foreach ($b in @(Get-Blocks $step)) { Test-Block $b @($ok) $flow $names }
    }
}
$unreached = foreach ($file in Get-ChildItem $FlowsDir -Filter '*.json' | Sort-Object Name) {
    $top = (Get-Content -Raw $file.FullName -Encoding utf8 | ConvertFrom-Json -AsHashtable -Depth 100).properties.definition.actions
    if (-not $top) { continue }
    $flowCount++
    $names = [Collections.Generic.HashSet[string]]::new([string[]]@(foreach ($k in $top.Keys) { $k; Get-Inside $top[$k] }), [StringComparer]::OrdinalIgnoreCase)
    Test-Block $top @() $file.BaseName $names
}
$checked = "$readCount reads in $stepCount steps of $flowCount flows"
Add-Row 'order-reads' ($readCount -gt 0 -and -not $unreached) $(if ($unreached) { "not run before: $(@($unreached) -join '; ')" } else { "none; $checked" }) 'a step reads only steps that run before it'

$rows | Format-Table -AutoSize -Wrap | Out-String -Width 200
$failed = @($rows | Where-Object Result -eq 'FAIL').Count
"$($rows.Count - $failed) passed, $failed failed, $($rows.Count) cases"
if ($failed) { exit 1 }
