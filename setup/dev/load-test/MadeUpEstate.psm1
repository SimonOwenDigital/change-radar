# The made-up estate of the load test (ADR 0040, section 7), worked out in PowerShell. The test flow works the same items out
# for itself in expressions (New-LoadTestFlow.ps1), so each checks the other. Only the ten kinds of item are shared
# (made-up-kinds.json). No item, owner or environment is real.
#
# Item n (0, 1, 2 ...) is in part n mod 17 (0 to 9, a to f, then 'other') and is number j = n div 17 of that part. Its
# environment is n div 500 and its kind is n mod 10. A night is made from percentages of each part: the first 'changed' of
# every hundred have changed, and the last 'gone' of every hundred aren't there.
Set-StrictMode -Version Latest
$script:Prefix = 'synthetic/load-test/'
$script:Organisation = 'load-test'
$script:Collector = 'estate-load-test'
$script:Kinds = @(Get-Content -Raw (Join-Path $PSScriptRoot 'made-up-kinds.json') -Encoding utf8 | ConvertFrom-Json -Depth 20 -DateKind String)
$script:PartNames = @('0123456789abcdef'.ToCharArray() | ForEach-Object { "$_" }) + 'other'

function Get-LoadTestFacts { [pscustomobject]@{ Prefix = $script:Prefix; Organisation = $script:Organisation; Collector = $script:Collector; FlowName = 'Change Radar load test: collect made-up estate'; NightKey = 'loadtest_night'; MaxKey = 'loadtest_max_changes_per_run'; PercentKey = 'loadtest_gone_limit_percent' } }

function New-MadeUpNight {
    <# One night's settings, checked. CutPart names a part whose read fails once CutAfter of its items have been read.
       Operations gives item 0 that many connector operations, to see what a very large item does. #>
    param([ValidateRange(0, 100000)][int]$Items, [ValidateRange(0, 100)][int]$Changed = 0, [ValidateRange(0, 100)][int]$Gone = 0, [string]$CutPart = '', [ValidateRange(0, 100000)][int]$CutAfter = 0, [ValidateRange(0, 100000)][int]$Operations = 0)
    if ($CutPart -and $CutPart -cnotin $script:PartNames) { throw "There's no part '$CutPart'. Parts: $($script:PartNames -join ', ')." }
    if ($Changed + $Gone -gt 100) { throw 'Changed and Gone come to more than 100%.' }
    [pscustomobject][ordered]@{ items = $Items; changed = $Changed; gone = $Gone; cutPart = $CutPart; cutAfter = $CutAfter; operations = $Operations }
}
function Test-MadeUpThere([int]$Number, $Night) { ($Number -ge 0) -and ($Number -lt $Night.items) -and ([Math]::Floor($Number / 17) % 100 -lt 100 - $Night.gone) }

function Get-MadeUpEnvironment([int]$Number) {
    $e = [int][Math]::Floor($Number / 500)
    [pscustomobject]@{ id = '{0}env-{1:0000}' -f $script:Prefix, $e; name = 'Load test environment {0:0000}' -f $e; type = @('Production', 'Sandbox', 'Developer')[$e % 3]; managed = $(if ($e % 2) { 'false' } else { 'true' }) }
}
function Get-MadeUpItem {
    <# Item n as the inventory would give it on that night, before its environment's details are joined on. #>
    param([int]$Number, $Night)
    $kind = $script:Kinds[$Number % 10]; $changed = [Math]::Floor($Number / 17) % 100 -lt $Night.changed
    $p = [ordered]@{
        environmentId = (Get-MadeUpEnvironment $Number).id
        displayName = "$($kind.label) $Number$(if ($changed) { ' (changed)' })"
        ownerId = 'made-up-owner-{0:0000}' -f ($Number % 400)
        lastModifiedAt = $(if ($changed) { '2026-12-02T09:00:00Z' } else { '2026-12-01T09:00:00Z' })
    }
    foreach ($x in $kind.properties.PSObject.Properties) { $p[$x.Name] = $x.Value }
    if ($Number -eq 0 -and $Night.operations) {
        $p['powerPlatformConnectors'] = @([pscustomobject]@{ connectorId = 'shared_made_up_large'; operations = @(foreach ($o in 0..($Night.operations - 1)) { [pscustomobject]@{ operationId = 'MadeUpOperation{0:000000}' -f $o; connectionProvider = 'Maker' } }) })
    }
    $letter = '0123456789abcdefx'[$Number % 17]
    [pscustomobject][ordered]@{ name = '{0}0000000-0000-4000-8000-00000{1:0000000}' -f $letter, $Number; type = $kind.type; properties = [pscustomobject]$p }
}
function Get-MadeUpSourceId($Item) { "$($Item.properties.environmentId)|$($Item.name)|" }
function Get-MadeUpItems($Night) { if ($Night.items) { foreach ($n in 0..($Night.items - 1)) { if (Test-MadeUpThere $n $Night) { Get-MadeUpItem $n $Night } } } }

# What the engine says an item's facets are. They depend only on its kind and environment, so each mix is worked out once.
function Get-MadeUpFacets([int]$Number, $Night, $Context, [hashtable]$Known) {
    $e = Get-MadeUpEnvironment $Number; $key = "$($Number % 10)|$($e.type)|$($e.managed)|$($Number -eq 0 -and $Night.operations)"
    if (-not $Known.ContainsKey($key)) {
        $estate = [pscustomobject]@{ meta = [pscustomobject]@{ source = 'synthetic'; syntheticOrg = $script:Organisation }; inventory = @(Get-MadeUpItem $Number $Night)
            environments = @([pscustomobject]@{ name = $e.id; properties = [pscustomobject]@{ environmentType = $e.type; isManaged = ($e.managed -eq 'true') } }) }
        $Known[$key] = @((Get-AssetFingerprints -Estate $estate -Context $Context).facets | ForEach-Object { "$($_.facet): $($_.value)" } | Sort-Object -Unique -CaseSensitive)
    }
    , $Known[$key]
}
function Compare-MadeUpRows {
    <# Checks stored rows against what that night should have left, with the engine's facets (engine/ChangeRadar.Matching.psm1,
       which the caller imports). Rows: source id -> name, type, changed (its last-modified date), copied, gone and facets.
       Waiting and GoneWaiting are the numbers the run said it left for another night: no more and no fewer may be undone.
       -1 means the run can't say, as when it was cut short; the numbers are then only reported. #>
    param([Parameter(Mandatory)][System.Collections.IDictionary]$Rows, [Parameter(Mandatory)]$Night, [Parameter(Mandatory)]$Context, [int]$Waiting = 0, [int]$GoneWaiting = 0)
    $problems = [Collections.Generic.List[string]]::new(); $known = @{}; $seen = [Collections.Generic.HashSet[string]]::new(); $right = 0; $undone = 0; $gone = 0; $goneUndone = 0
    for ($n = 0; $n -lt $Night.items; $n++) {
        if (-not (Test-MadeUpThere $n $Night)) { continue }
        $item = Get-MadeUpItem $n $Night; $id = Get-MadeUpSourceId $item; [void]$seen.Add($id); $row = $Rows[$id]
        if ($null -eq $row) { $undone++; continue }
        if ($row.gone) { $problems.Add("$id is there, but marked as gone") }
        # Not saved as it is tonight: a change still waiting, or a save that failed part way.
        if ($row.name -cne $item.properties.displayName -or -not $row.copied) { $undone++; continue }
        $want = (Get-MadeUpFacets $n $Night $Context $known) -join '; '; $has = @($row.facets | Sort-Object -CaseSensitive) -join '; '
        if ($row.type -cne $item.type) { $problems.Add("$id has type $($row.type), not $($item.type)") }
        elseif ($row.changed -cne $item.properties.lastModifiedAt) { $problems.Add("$id was last modified $($row.changed), not $($item.properties.lastModifiedAt)") }
        elseif ($want -cne $has) { $problems.Add("$id has facets [$has], the engine says [$want]") }
        else { $right++ }
    }
    foreach ($id in $Rows.Keys) { if (-not $seen.Contains($id)) { if ($Rows[$id].gone) { $gone++ } else { $goneUndone++ } } }
    if ($Waiting -ge 0 -and $undone -ne $Waiting) { $problems.Add("$undone item(s) not saved as they are tonight; the run said $Waiting were waiting or not saved") }
    if ($GoneWaiting -ge 0 -and $goneUndone -ne $GoneWaiting) { $problems.Add("$goneUndone item(s) no longer there but not marked; the run said $GoneWaiting") }
    [pscustomobject]@{ right = $right; undone = $undone; gone = $gone; goneUndone = $goneUndone; problems = $problems.ToArray() }
}

function Test-LoadTestOwn($Asset, [int]$SyntheticValue) {
    <# Is this asset row the load test's own? Nothing is deleted unless the answer is yes. #>
    $null -ne $Asset -and $Asset.crdr_source -eq $SyntheticValue -and $Asset.crdr_syntheticorg -ceq $script:Organisation -and
        $Asset.crdr_sourceid -cmatch ('\A' + [regex]::Escape($script:Prefix) + 'env-[0-9]{4}\|[0-9a-fx]0000000-0000-4000-8000-[0-9]{12}\|\z')
}
# How Remove-LoadTest.ps1 sends its deletes. With 100 rows to a request and ten minutes' wait, a removal of 10,000 items
# needed three runs: twice, one request outlasted the wait and stopped the run (ADR 0040, 22 December 2026). When nothing
# held it up, 2,000 items went in about a minute, so a request of 20 should take about a second, and two minutes is long
# enough to call one stuck. A stuck request then holds up 20 rows, not 100, and 10,000 items take 500 requests. A round reads
# what's left and sends 600 of it, so that even a round in which every request is stuck ends within about ten minutes.
# That holds only because a request is sent once: the script asks Invoke-WebRequest for no retries of its own, and the next
# round is the retry. A round that left rows behind is followed by a short wait, so a refused request isn't sent again at once.
function Get-LoadTestRemovalFacts { [pscustomobject]@{ RoundSize = 600; RequestSize = 20; AtOnce = 6; TimeoutSec = 120; IdleLimit = 5; IdleWaitSec = 60; LeftWaitSec = 10 } }
function Split-LoadTestRemoval([string[]]$Ids = @(), [int]$Size) {
    <# The rows of one round as requests of at most Size rows: each row once, in the order given. #>
    if ($Size -lt 1) { throw "A request can't hold $Size rows." }
    if ($null -eq $Ids) { return }   # no rows: no requests
    for ($i = 0; $i -lt $Ids.Count; $i += $Size) { , @($Ids[$i..([Math]::Min($i + $Size, $Ids.Count) - 1)]) }
}
function Read-LoadTestRemovalAnswer([string]$Text, [int]$Sent) {
    <# What one request's answer says of the rows sent: deleted (204), gone already (404 with Dataverse's "does not exist"
       code, 0x80040217: an earlier request that was given up on had deleted it after all), and left for another try (anything
       else, any other 404, or no answer). Only a line that starts with a status is counted, so one quoted inside an error's
       text isn't. A 404 without that code never counts as progress: one that came back every round would otherwise keep the
       removal going for ever. #>
    $deleted = 0; $goneAlready = 0; $found = [regex]::Matches("$Text", '(?m)^HTTP/1\.1 (\d{3})\b')
    for ($i = 0; $i -lt $found.Count; $i++) {
        $end = if ($i + 1 -lt $found.Count) { $found[$i + 1].Index } else { "$Text".Length }
        switch ($found[$i].Groups[1].Value) {
            '204' { $deleted++ }
            '404' { if ("$Text".Substring($found[$i].Index, $end - $found[$i].Index).Contains('"0x80040217"')) { $goneAlready++ } }
        }
    }
    [pscustomobject]@{ deleted = $deleted; goneAlready = $goneAlready; left = [Math]::Max(0, $Sent - $deleted - $goneAlready) }
}
function Get-LoadTestRemovalStep([int]$Progress, [int]$Idle, [int]$Left = 0) {
    <# What to do after a round. Progress is the rows it found deleted or gone already; Left is the rows it sent that didn't
       go; Idle is the rounds in a row before it in which nothing went. A round in which some went and some didn't is followed
       by a short wait. A round with nothing gone is tried again after a wait that grows; IdleLimit of them in a row stop the
       removal, as something other than a slow request is then wrong. #>
    $f = Get-LoadTestRemovalFacts
    if ($Progress -gt 0) { return [pscustomobject]@{ idle = 0; waitSec = $(if ($Left -gt 0) { $f.LeftWaitSec } else { 0 }); stop = $false } }
    $idle = $Idle + 1; $stop = $idle -ge $f.IdleLimit
    [pscustomobject]@{ idle = $idle; waitSec = $(if ($stop) { 0 } else { $f.IdleWaitSec * $idle }); stop = $stop }
}
function Get-ShippedSolutions([string[]]$Names) { @($Names | Where-Object { $_ -like 'ChangeRadar*' }) }   # every solution a release holds is named so
function Read-LoadTestRun([string]$Name, [string]$Details) {
    <# What a run's row says. The two numbers left for another night are -1 when the run wasn't complete, as it can't know. #>
    $status = if ($Name -match ': FAILED: ') { 'failed' } elseif ($Name.StartsWith('INCOMPLETE ')) { 'incomplete' } elseif ($Name -match ': complete, ') { 'complete' } else { throw "Can't tell how this run ended: $Name" }
    $number = { param($what) if ($Details -match "(?:^|, |\. )$what (\d+)") { [int]$Matches[1] } else { throw "The run's row doesn't give '$what'." } }
    [pscustomobject]@{ status = $status
        waiting = $(if ($status -eq 'complete') { (& $number 'waiting') + (& $number 'not saved') } else { -1 })
        goneWaiting = $(if ($status -eq 'complete') { (& $number 'gone waiting') + (& $number 'not marked') } else { -1 }) }
}

Export-ModuleMember -Function Test-LoadTestOwn, Get-LoadTestRemovalFacts, Split-LoadTestRemoval, Read-LoadTestRemovalAnswer, Get-LoadTestRemovalStep, Get-ShippedSolutions, Read-LoadTestRun, Compare-MadeUpRows, Get-LoadTestFacts, New-MadeUpNight, Test-MadeUpThere, Get-MadeUpEnvironment, Get-MadeUpItem, Get-MadeUpItems, Get-MadeUpSourceId
