#Requires -Version 7.0
<#
    Change Radar reference engine: the estate at scale (ADR 0040). What one night of the estate flow saves, marks as
    gone and leaves for later, and whether the run was complete. Pure functions over lists in memory: the flow must do
    the same, and this is what it's checked against. Cases: tests/estate/estate.json.
#>
Set-StrictMode -Version Latest

$script:PromptType = 'microsoft.aibuilder/prompts'
# Types the estate flow leaves out of its query (New-CollectorFlows.ps1, $excludedTypes).
$script:LeftOutTypes = @('microsoft.powerplatformconnector/connectors', 'microsoft.powerplatformusage/usagerecords', 'microsoft.powerplatform/environments',
    'microsoft.powerplatform/environmentgroups', 'microsoft.powerplatform/environmentgroups/rules')

function Get-Prop($o, [string]$name) { if ($null -eq $o) { return $null }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $null } }

function Get-EstatePart {
    <# The part an item is read in: the first character of its name, 0 to 9 or a to f, or 'other'. #>
    param([AllowEmptyString()][AllowNull()][string]$Name)
    $c = if ($Name) { $Name.Substring(0, 1).ToLowerInvariant() } else { '' }
    if ($c -and '0123456789abcdef'.Contains($c)) { $c } else { 'other' }
}

function Test-InventoryAsset {
    <# True for a stored asset the estate flow finds, fixtures it relabelled included. Prompts come from the Dataverse
       detail flow. Estates loaded by script have ids starting 'synthetic/' or 'fixture/' (Import-Estate.ps1). #>
    param([Parameter(Mandatory)]$Asset)
    if ($Asset.source -eq 'synthetic' -or $Asset.type -eq $script:PromptType -or $script:LeftOutTypes -contains $Asset.type) { return $false }
    -not ($Asset.id -match '^(synthetic|fixture)/')
}

function Get-Unordered($Value) {
    # The inventory returns the same connectors, and the properties inside them, in a different order from one read to the
    # next (seen in pp-lab, 16 December 2026). So nested values are cut at their commas and brackets and sorted.
    if ($null -eq $Value) { return '' }
    $parts = [string[]]((ConvertTo-Json -InputObject $Value -Depth 20 -Compress) -replace '[{}\[\]]', ',' -split ','); [Array]::Sort($parts, [StringComparer]::Ordinal); $parts -join ','
}

function Get-CollectedCopy {
    <# The copy saved with an asset (crdr_collectedkey): its id in lower case, the version of the rules, the mapped model,
       then every inventory value that its row or a facet is made from. Equal copies mean there is nothing to do. The
       flow's text needn't be the same as this one, but the same changes must change it. #>
    param([Parameter(Mandatory)]$Item, [string]$RulesVersion, [AllowEmptyString()][AllowNull()][string]$ModelId)
    $p = Get-Prop $Item 'properties'
    $envId = "$(Get-Prop $p 'environmentId')".ToLowerInvariant()
    $values = [ordered]@{
        type = Get-Prop $Item 'type'; envname = Get-Prop $Item 'environmentName'; envtype = Get-Prop $Item 'environmentType'; envmanaged = Get-Prop $Item 'environmentManaged'
    }
    foreach ($n in 'displayName', 'ownerId', 'lastModifiedAt', 'appModuleId', 'workflowEntityId', 'createdIn', 'harness', 'orchestration') { $values[$n] = Get-Prop $p $n }
    foreach ($n in 'channels', 'trigger', 'powerPlatformConnectors') { $values[$n] = Get-Unordered (Get-Prop $p $n) }
    $counts = Get-Prop $p 'componentsCounts'
    $values['knowledge'] = Get-Prop $counts 'knowledge'; $values['knowledgeByType'] = Get-Unordered (Get-Prop $counts 'knowledgeByType')
    "$envId|$("$($Item.name)".ToLowerInvariant())|$RulesVersion|$ModelId|" + (ConvertTo-Json -InputObject $values -Depth 20 -Compress)
}

function Get-ReadProblem {
    <# '' when the inventory was read completely, otherwise why not (ADR 0040, section 6). Counted: the separate count of
       the whole inventory, by part; $null when it failed. Read: different items read, by part. #>
    param([AllowNull()][hashtable]$Counted, [hashtable]$Read = @{}, [string[]]$PartsNotRead = @(), [int]$Stored)
    if ($PartsNotRead.Count) { return "parts not read to the end: $($PartsNotRead -join ', ')" }
    if ($null -eq $Counted) { return "the inventory's own count didn't work" }
    $total = 0; foreach ($v in $Counted.Values) { $total += $v }
    $got = 0; foreach ($v in $Read.Values) { $got += $v }
    if ($got -eq 0 -and $Stored -gt 0) { return 'the inventory returned nothing' }
    # A whole part that came back empty could fall inside the tolerance, so it's checked by itself. One item alone in its
    # part is let through: in a small tenant that is only one item out, and it's looked up twice before it's marked.
    $empty = @($Counted.Keys | Where-Object { $Counted[$_] -gt 1 -and -not ($Read[$_] -gt 0) } | Sort-Object)
    if ($empty) { return "parts read as empty: $($empty -join ', ')" }
    $off = [Math]::Abs($total - $got)
    if ($off -gt 5 -and $off * 100 -gt $total) { return "read $got items, the inventory counts $total" }
    ''
}

function Get-SortedIds {
    <# Ids in ordinal order of their lower-case form, so each night's starting point is fixed. The flow goes part by part, then by id,
       so under a limit it can choose other items than the engine on the same night; every item still gets its turn. Ids
       are the same item when they differ only by case, here and in Dataverse's key; the flow must lower-case them too. #>
    param([AllowEmptyCollection()][string[]]$Ids = @())
    $keys = [string[]]@($Ids | ForEach-Object { $_.ToLowerInvariant() }); $sorted = [string[]]@($Ids)
    [Array]::Sort($keys, $sorted, [StringComparer]::Ordinal)
    $sorted
}

function Get-SaveSplit {
    <# How many new and changed items one night saves (estate_max_changes_per_run). At least a fifth, rounded up, is kept
       for changed items; what either kind doesn't need goes to the other. Limit 0 or less = no limit. #>
    param([int]$New, [int]$Changed, [int]$Limit)
    if ($Limit -le 0) { return [pscustomobject]@{ new = $New; changed = $Changed } }
    $kept = [int][Math]::Floor(($Limit + 4) / 5)
    $c = [Math]::Min($Changed, [Math]::Max($kept, $Limit - $New))
    [pscustomobject]@{ new = [Math]::Min($New, $Limit - $c); changed = $c }
}

function Select-Rotated {
    <# Take items from the list, starting one night's worth further on each day and wrapping round, so the same items
       aren't always last. #>
    param([AllowEmptyCollection()][object[]]$List = @(), [int]$Take, [int]$Day)
    if ($Take -le 0 -or $List.Count -eq 0) { return }
    if ($Take -ge $List.Count) { return $List }
    $from = [int](([long]$Day * $Take) % $List.Count)
    foreach ($i in 0..($Take - 1)) { $List[($from + $i) % $List.Count] }
}

function Test-GoneLimit {
    <# The safety limit: true when more than Percent of the stored items, and more than 20 of them, look gone. #>
    param([int]$Missing, [int]$Stored, [int]$Percent = 20)
    $Missing -gt 20 -and ([long]$Missing * 100) -gt ([long]$Stored * $Percent)
}

function Test-TooManyFailedSaves {
    <# True when more than 10% of the night's saves failed, and more than 5: the run is FAILED. #>
    param([int]$Failed, [int]$Tried)
    $Failed -gt 5 -and ([long]$Failed * 10) -gt $Tried
}

function Get-EstateRunCounts {
    <# What an estate run's name says (ADR 0040): its outcome and the night's counts. The flow ends the name with
       'read R, saved S, not saved F, waiting W, back B, gone G, gone waiting GW' (New-CollectorFlows.ps1), and only that
       ending is read: a reason earlier in the name can also say 'read 9252 items'. A name with no such ending (0.5.1's
       wording, or one cut at 200 characters) gives $null for every count. Outcome: complete, incomplete, failed, or
       unknown for a name from before 0.6. #>
    param([AllowEmptyString()][AllowNull()][string]$Name)
    $n = "$Name"
    $outcome = if ($n.StartsWith('INCOMPLETE ', [StringComparison]::Ordinal)) { 'incomplete' } elseif ($n.Contains(': FAILED: ')) { 'failed' } elseif ($n.Contains(': complete, ')) { 'complete' } else { 'unknown' }
    $m = [regex]::Match($n, 'read (\d+), saved (\d+), not saved (\d+), waiting (\d+), back (\d+), gone (\d+), gone waiting (\d+)$')
    $v = { param($i) if ($m.Success) { [int]$m.Groups[$i].Value } else { $null } }
    [pscustomobject]@{ outcome = $outcome; read = (& $v 1); saved = (& $v 2); notSaved = (& $v 3); waiting = (& $v 4); back = (& $v 5); gone = (& $v 6); goneWaiting = (& $v 7) }
}

function Test-EstateWaitingGrowing {
    <# True when the number of items waiting has grown for a week (ADR 0040, section 3): in the last eight nights'
       counts, oldest first, each is more than the night before. Fewer than eight nights can't show a week. #>
    param([AllowEmptyCollection()][int[]]$Waiting = @())
    if ($Waiting.Count -lt 8) { return $false }
    $last = @($Waiting | Select-Object -Last 8)
    for ($i = 1; $i -lt 8; $i++) { if ($last[$i] -le $last[$i - 1]) { return $false } }
    $true
}

function Get-ExposureStatus {
    <# An exposure's status after matching (ADR 0009, ADR 0040 section 5), as the match flow sets it. An asset that has
       gone doesn't match. Something Microsoft ships is always 'system' while it matches, even if it was dismissed, as in
       the flow. One exception isn't here: when a signal has no accepted fingerprint left, the flow's sweep closes only new
       and confirmed exposures, not system ones. Current $null = no exposure yet. 'dismissed' is only ever set by a person. #>
    param([AllowNull()][string]$Current, [bool]$Matches, [bool]$MicrosoftSystem)
    if (-not $Matches) { if (-not $Current) { return $null }; if ($Current -eq 'dismissed') { return 'dismissed' }; return 'unmatched' }
    if ($MicrosoftSystem) { return 'system' }
    if (-not $Current -or $Current -in 'unmatched', 'system') { return 'new' }
    $Current
}

function Invoke-EstateNight {
    <# One night of the estate flow on a stored list. Returns the result and the stored list afterwards; State is not changed.
         State            assets (id, type, source, copy, lastSeen, goneSince), lastCompleteRun, upgradeBaseline (the
                          start of the last good run before 0.6; $null on a new install)
         Items            what the read returned (id, copy), repeats included
         Counted          the inventory's own count, by part
         FoundFirst,
         FoundSecond      ids found by each look-up of the missing items; $null = the look-up failed
         Fails, FailFirst saves that fail, for the tests: id = 'before' or 'partway', or the first n tried #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$State, [Parameter(Mandatory)][string]$Start, [AllowEmptyCollection()][object[]]$Items = @(), [AllowNull()][hashtable]$Counted,
        [string[]]$PartsNotRead = @(), [AllowNull()]$FoundFirst, [AllowNull()]$FoundSecond, [int]$Limit = 1000, [int]$GonePercent = 20, [hashtable]$Fails = @{}, [int]$FailFirst = 0)
    $assets = [Collections.Generic.List[object]]::new(); foreach ($a in $State.assets) { $assets.Add(($a | Select-Object *)) }
    $mine = @{}; foreach ($a in $assets) { if (Test-InventoryAsset $a) { $mine[$a.id] = $a } }
    $day = ([datetimeoffset]::Parse($Start, [Globalization.CultureInfo]::InvariantCulture).UtcDateTime - [datetime]'2000-01-01').Days

    # Read: repeats out first, then different items counted by part.
    $seen = [ordered]@{}; $read = @{}
    foreach ($i in $Items) { if (-not $seen.Contains($i.id)) { $seen[$i.id] = $i; $read[(Get-EstatePart $i.id.Split('|')[-2])]++ } }
    $problem = Get-ReadProblem -Counted $Counted -Read $read -PartsNotRead $PartsNotRead -Stored $mine.Count

    # Items that are back: seen tonight, so cleared whatever else happens, and outside the limit. After an upgrade, that
    # includes an item that was already missing (last seen before the last good run) and has returned.
    $old = { param($a) $State.upgradeBaseline -and $a.lastSeen -and [string]::CompareOrdinal($a.lastSeen, $State.upgradeBaseline) -lt 0 }
    $back = @($mine.Values | Where-Object { $seen.Contains($_.id) -and ($_.goneSince -or (& $old $_)) })
    foreach ($a in $back) { $a.goneSince = $null; $a.lastSeen = $null }

    # What the safety limit is a share of: the items stored before tonight's saves, or a first load would weaken it.
    $there = @($mine.Values | Where-Object { -not $_.goneSince })

    # Compare, then save up to the limit.
    $new = @(Get-SortedIds @($seen.Keys | Where-Object { -not $mine.ContainsKey($_) }))
    $changed = @(Get-SortedIds @($seen.Keys | Where-Object { $mine.ContainsKey($_) -and $mine[$_].copy -cne $seen[$_].copy }))
    $split = Get-SaveSplit -New $new.Count -Changed $changed.Count -Limit $Limit
    $toSave = @(Select-Rotated -List $new -Take $split.new -Day $day) + @(Select-Rotated -List $changed -Take $split.changed -Day $day)
    $saved = 0; $failed = 0
    foreach ($id in $toSave) {
        $how = if (($saved + $failed) -lt $FailFirst) { 'before' } else { $Fails[$id] }
        if ($how -eq 'before') { $failed++; continue }
        $row = $mine[$id]
        if (-not $row) { $row = [pscustomobject]@{ id = $id; type = 'unknown'; source = 'live'; copy = $null; lastSeen = $null; goneSince = $null }; $assets.Add($row); $mine[$id] = $row }
        # The first write empties the copy and the last one fills it. Otherwise an item that failed part way and then
        # changed back would match its old copy, and its half-written row would stay.
        $row.copy = $null; $row.lastSeen = $null
        if ($how -eq 'partway') { $failed++; continue }
        $row.copy = $seen[$id].copy; $saved++
    }
    $tooMany = Test-TooManyFailedSaves -Failed $failed -Tried $toSave.Count

    # Gone: only after a complete read, and never in a failed run. Items already missing before an upgrade are marked but
    # don't count towards the safety limit.
    $marked = 0; $waitingGone = 0
    if (-not $problem -and -not $tooMany) {
        $missing = @(Get-SortedIds @($there | Where-Object { -not $seen.Contains($_.id) } | ForEach-Object id) | ForEach-Object { $mine[$_] })
        $already = @{}; foreach ($a in $missing) { if (& $old $a) { $already[$a.id] = $true } }
        $countedMissing = @($missing | Where-Object { -not $already.ContainsKey($_.id) }).Count
        if (Test-GoneLimit -Missing $countedMissing -Stored ($there.Count - $already.Count) -Percent $GonePercent) {
            $problem = "$countedMissing of $($there.Count - $already.Count) items look gone, over the $GonePercent% safety limit"
        } elseif ($missing.Count) {
            $take = if ($Limit -le 0) { $missing.Count } else { [Math]::Min($Limit, $missing.Count) }
            if ($null -eq $FoundFirst -or $null -eq $FoundSecond) { $problem = 'a look-up of missing items didn''t work' }
            else {
                $found = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
                foreach ($id in @($FoundFirst) + @($FoundSecond)) { if ($id) { [void]$found.Add($id) } }
                foreach ($a in @(Select-Rotated -List $missing -Take $take -Day $day)) {
                    if ($found.Contains($a.id)) { continue }
                    $last = if ($State.lastCompleteRun) { $State.lastCompleteRun } else { $State.upgradeBaseline }
                    if ($last -and -not $already.ContainsKey($a.id)) { $a.lastSeen = $last }
                    $a.goneSince = $Start; $marked++
                }
                $waitingGone = $missing.Count - $take
            }
        }
    }
    $status = if ($tooMany) { 'failed' } elseif ($problem) { 'incomplete' } else { 'complete' }
    [pscustomobject]@{
        result = [pscustomobject]@{ status = $status; reason = $(if ($tooMany) { "$failed of $($toSave.Count) saves failed" } else { $problem }); new = $new.Count; changed = $changed.Count
            saved = $saved; failed = $failed; back = $back.Count; marked = $marked; waiting = $new.Count + $changed.Count - $toSave.Count; waitingGone = $waitingGone }
        state  = [pscustomobject]@{ assets = $assets.ToArray(); lastCompleteRun = $(if ($status -eq 'complete') { $Start } else { $State.lastCompleteRun }); upgradeBaseline = $State.upgradeBaseline }
    }
}

Export-ModuleMember -Function Get-EstatePart, Test-InventoryAsset, Get-CollectedCopy, Get-ReadProblem, Get-SaveSplit, Select-Rotated, Test-GoneLimit, Test-TooManyFailedSaves, Get-ExposureStatus, Invoke-EstateNight, Get-EstateRunCounts, Test-EstateWaitingGrowing
