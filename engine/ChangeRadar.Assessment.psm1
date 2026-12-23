#Requires -Version 7.0
<#
    Reference implementation of the estate impact score (spec §6, ADR 0010). Pure functions over plain objects:
    no tenant access. The "assess signals" flow must produce the same ratings (checked by a parity script).
#>
Set-StrictMode -Version Latest

$script:ImpactLevels = @('none', 'low', 'medium', 'high', 'critical')
$script:CountedStatuses = @('new', 'confirmed')

# Dates are compared as UTC calendar days, as the flow does (startOfDay on UTC timestamps).
# Date-only strings (e.g. a Dataverse date-only key date) are UTC days, never local time.
function ConvertTo-UtcDay($d) { if ($d -is [datetime]) { if ($d.Kind -eq 'Local') { return $d.ToUniversalTime().Date }; return $d.Date }; [datetimeoffset]::Parse("$d", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime.Date }

function ConvertTo-ImpactValue([string]$Impact) {
    $i = [array]::IndexOf($script:ImpactLevels, "$Impact".ToLowerInvariant())
    if ($i -lt 0) { throw "Unknown impact '$Impact'. Expected one of: $($script:ImpactLevels -join ', ')." }
    $i
}

function Get-EstateImpact {
    <#
    .SYNOPSIS
        Rates one signal per source from its exposures. Returns one result per source that has any exposure rows.
    .PARAMETER Signal
        id, genericImpact (none..critical), actionRequired (bool), keyDate (date string or null).
    .PARAMETER Exposures
        source, kind (asset | setting), assetId or settingKey, environmentType (asset only; null = unknown), status.
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]$Signal,
        [object[]]$Exposures = @(),
        [datetime]$Today = [datetime]::UtcNow.Date,
        [int]$EstateImpactMax = 4,
        [int]$ActionWindowDays = 30
    )
    $generic = ConvertTo-ImpactValue $Signal.genericImpact
    $actionBonus = $false
    if ($Signal.actionRequired -and $Signal.keyDate) {
        $days = (ConvertTo-UtcDay $Signal.keyDate).Subtract($Today.Date).TotalDays
        $actionBonus = $days -le $ActionWindowDays   # overdue (negative) counts too
    }
    foreach ($group in @($Exposures | Where-Object { $_ }) | Group-Object source | Sort-Object Name) {
        $counted = @($group.Group | Where-Object { $script:CountedStatuses -contains "$($_.status)".ToLowerInvariant() })
        $assets = @($counted | Where-Object kind -eq 'asset' | Group-Object assetId | ForEach-Object { $_.Group[0] })
        $settings = @($counted | Where-Object kind -eq 'setting' | Group-Object settingKey | ForEach-Object { $_.Group[0] })
        $affected = $assets.Count + $settings.Count
        $unknown = @($assets | Where-Object { -not $_.environmentType }).Count
        $production = [bool](@($assets | Where-Object { "$($_.environmentType)".ToLowerInvariant() -eq 'production' }).Count)
        if ($affected -eq 0) {
            $score = 0; $prodOut = $false; $actOut = $false
        } else {
            $score = $generic + [int]$production + [int]$actionBonus
            $score = [math]::Max(1, [math]::Min($EstateImpactMax, $score))
            $prodOut = $production; $actOut = $actionBonus
        }
        [pscustomobject]@{
            signalId                = $Signal.id
            source                  = $group.Name
            genericImpact           = $script:ImpactLevels[$generic]
            estateImpact            = $script:ImpactLevels[$score]
            affectedCount           = $affected
            unknownEnvironmentCount = $unknown
            productionBonus         = $prodOut
            actionBonus             = $actOut
        }
    }
}

function Get-ExposureSummary {
    <#
    .SYNOPSIS
        The text the assessment prompt receives about one signal's exposures in one source (ADR 0010 decision 2).
        Facets and counts only: asset, environment and owner names are never included, whatever the input carries.
    .PARAMETER Exposures
        One source's exposures: kind, assetId, resourceType (inventory type), environmentType (null = unknown),
        settingKey, group, status. Only New and Confirmed count.
    .PARAMETER Groups
        Accepted fingerprint groups: group, facets ("facet: value" strings, in display order).
    #>
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)][string]$Source,
        [Parameter(Mandatory)]$Signal,
        [object[]]$Exposures = @(),
        [object[]]$Groups = @(),
        [hashtable]$ResourceTypeMap = @{},
        [datetime]$Today = [datetime]::UtcNow.Date
    )
    $envOrder = 'production', 'sandbox', 'developer', 'default', 'trial'
    $counted = @($Exposures | Where-Object { $_ -and $script:CountedStatuses -contains "$($_.status)".ToLowerInvariant() })
    $assets = @($counted | Where-Object kind -eq 'asset' | Group-Object assetId | ForEach-Object { $_.Group[0] })
    $settings = @($counted | Where-Object kind -eq 'setting' | ForEach-Object settingKey | Sort-Object -Unique)
    $plural = { param($n, $word) "$n $word$(if ($n -ne 1) { 's' })" }
    $lines = [Collections.Generic.List[string]]::new()
    $lines.Add("Estate: $Source")
    $parts = @(); if ($assets.Count) { $parts += & $plural $assets.Count 'asset' }; if ($settings.Count) { $parts += & $plural $settings.Count 'tenant setting' }
    $lines.Add("Affected: $(if ($parts) { $parts -join ', ' } else { 'none' })")
    $byType = $assets | Group-Object { $t = "$($_.resourceType)".ToLowerInvariant(); if ($ResourceTypeMap.ContainsKey($t)) { $ResourceTypeMap[$t] } else { $t } } |
        Sort-Object @{ Expression = 'Count'; Descending = $true }, Name
    foreach ($t in $byType) {
        $envs = foreach ($e in $envOrder) { $n = @($t.Group | Where-Object { "$($_.environmentType)".ToLowerInvariant() -eq $e }).Count; if ($n) { "$e $n" } }
        $unknown = @($t.Group | Where-Object { -not $_.environmentType -or $envOrder -notcontains "$($_.environmentType)".ToLowerInvariant() }).Count
        if ($unknown) { $envs = @($envs) + "environment unknown $unknown" }
        $lines.Add("- $($t.Name): $($t.Count) ($(@($envs) -join ', '))")
    }
    $usedGroups = @($counted | ForEach-Object group | Sort-Object -Unique)
    $matched = foreach ($g in @($Groups | Where-Object { $usedGroups -contains $_.group } | Sort-Object group)) { "group $($g.group) ($(@($g.facets) -join ' + '))" }
    if ($matched) { $lines.Add("Matched on: $(@($matched) -join '; ')") }
    if ($settings.Count) { $lines.Add("Tenant settings not in place: $($settings -join ', ')") }
    $action = if (-not $Signal.actionRequired) { 'no' }
    elseif (-not $Signal.keyDate) { 'yes, no date given' }
    else {
        $d = ConvertTo-UtcDay $Signal.keyDate; $days = [int]$d.Subtract($Today.Date).TotalDays
        # No day count: the summary must only change when the inputs do, because the flow uses it to decide whether
        # to call the prompt again (ADR 0010).
        if ($days -lt 0) { "yes, overdue since $($d.ToString('yyyy-MM-dd'))" } else { "yes, by $($d.ToString('yyyy-MM-dd'))" }
    }
    $lines.Add("Action required: $action")
    $lines -join "`n"
}

# Rule themes (ADR 0012 addendum, 2026-11-22): seed/theme-rules.csv rows, checked against seed/themes.csv at load.
function Import-ThemeRules {
    [CmdletBinding()]
    param([Parameter(Mandatory)][object[]]$Rules, [Parameter(Mandatory)][string[]]$Themes, [string[]]$Natures = @())
    foreach ($r in $Rules) {
        # Optional nature (ADR 0013 step 5): checked against the schema's nature choice when -Natures is given.
        $n = if ($r.PSObject.Properties['nature']) { "$($r.nature)" } else { '' }
        if ($n -and $Natures.Count -and $Natures -cnotcontains $n) { throw "Theme rule for $($r.match) '$($r.value)' names nature '$n', which is not a nature choice." }
        if (@('source', 'feed') -cnotcontains $r.match) { throw "Theme rule match '$($r.match)' is not 'source' or 'feed'." }
        if ($Themes -cnotcontains $r.theme) { throw "Theme rule for $($r.match) '$($r.value)' names '$($r.theme)', which is not in themes.csv." }
    }
    , @($Rules)
}

function Get-RuleTheme {
    <#
    .SYNOPSIS
        The rule theme for a signal (source label, feedKey or null), or $null when no rule matches. First match wins.
    #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Signal, [object[]]$Rules = @())
    foreach ($r in $Rules) {
        if ($r.match -ceq 'source' -and "$($Signal.source)" -ceq $r.value) { return $r.theme }
        if ($r.match -ceq 'feed' -and $Signal.feedKey -and "$($Signal.feedKey)" -ceq $r.value) { return $r.theme }
    }
    $null
}

function Get-RuleNature {
    <# The rule nature for a signal (ADR 0013 step 5), or $null: the first rule that matches decides, and an empty nature means none. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Signal, [object[]]$Rules = @())
    foreach ($r in $Rules) {
        $hit = ($r.match -ceq 'source' -and "$($Signal.source)" -ceq $r.value) -or ($r.match -ceq 'feed' -and $Signal.feedKey -and "$($Signal.feedKey)" -ceq $r.value)
        if ($hit) { $n = if ($r.PSObject.Properties['nature']) { "$($r.nature)" } else { '' }; if ($n) { return $n } else { return $null } }
    }
    $null
}

# ---------- Who acts (ADR 0042 item 2) ----------
$script:WhoActsLabels = [ordered]@{ makers = 'Makers'; admins = 'Admins'; end_users = 'End users' }
# What each code is found by in the prompt's answer, once lowercased with spaces and hyphens turned to underscores.
$script:WhoActsMarks = [ordered]@{ makers = 'maker'; admins = 'admin'; end_users = 'end_user' }

function ConvertTo-WhoActs {
    <#
    .SYNOPSIS
        The stored 'who acts' value for what the rating prompt returned in whoActs: codes in one fixed order joined by
        ';' (makers;admins;end_users), 'none' when the prompt says nobody needs to act (an empty list, 'none' or
        'no action'), and '' when it didn't say or named only groups Change Radar doesn't know. The assess flow's
        Who_acts expression must agree (engine/Invoke-AssessFlowTests.ps1).
    .PARAMETER Answer
        The whoActs value: a list, text, or $null when the field is absent.
    #>
    [CmdletBinding()]
    param($Answer)
    if ($null -eq $Answer) { return '' }
    $flat = if ($Answer -is [string]) { $Answer } else { ConvertTo-Json -InputObject @($Answer) -Compress }
    $flat = $flat.ToLowerInvariant().Replace(' ', '_').Replace('-', '_')
    $codes = @($script:WhoActsMarks.Keys | Where-Object { $flat.Contains($script:WhoActsMarks[$_]) })
    if ($codes.Count) { return $codes -join ';' }
    if ($flat -eq '[]' -or $flat.Contains('none') -or $flat.Contains('no_action')) { return 'none' }
    ''
}

function Format-WhoActs {
    <# 'Makers, Admins', 'No action', or '' when nothing is known: what the card, the page and the digest show. #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Code)
    if (-not $Code) { return '' }
    if ($Code -eq 'none') { return 'No action' }
    $parts = $Code.Split(';')
    @($script:WhoActsLabels.Keys | Where-Object { $parts -contains $_ } | ForEach-Object { $script:WhoActsLabels[$_] }) -join ', '
}

function Test-WhoActs {
    <# Whether an item shows under the page's 'Who acts' filter: '' is Everyone; a group shows only the items that name it. #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Code, [AllowEmptyString()][string]$Filter = '')
    if (-not $Filter) { return $true }
    if (-not $Code) { return $false }
    $Code.Split(';') -contains $Filter
}

# ---------- Nothing is affected any more (ADR 0043) ----------
$script:FixedTextModel = 'Change Radar: nothing affected'

function Get-FixedTextModel { <# What crdr_model holds when the texts are Change Radar's own (ADR 0043), not a prompt's. #> $script:FixedTextModel }

function Test-NothingAffected {
    <# ADR 0043 decision 1: the fixed texts are written when nothing counts now and something did at the last assessment.
       PreviousAffected is the assessment's affected count before this run; $null when there is no assessment yet. #>
    [CmdletBinding()]
    param([AllowNull()]$PreviousAffected, [int]$CountedNow)
    $null -ne $PreviousAffected -and [int]$PreviousAffected -gt 0 -and $CountedNow -eq 0
}

function Get-NothingAffectedTexts {
    <#
    .SYNOPSIS
        The fixed summary, rationale and action for a signal with no counted exposures left (ADR 0043 decisions 1 to 3).
        No AI call. The assess flow's Nothing_texts expressions must agree (engine/Invoke-AssessFlowTests.ps1).
    .PARAMETER Closed
        The signal's exposures in the estate being assessed that no longer count: status ('dismissed' or 'unmatched')
        and closedOn (when the row was last changed, UTC). The summary's date is the latest of them.
    #>
    [CmdletBinding()]
    param([object[]]$Closed = @())
    $rows = @($Closed | Where-Object { $_ -and $_.status -in 'dismissed', 'unmatched' })
    $dismissed = @($rows | Where-Object status -eq 'dismissed').Count
    $unmatched = $rows.Count - $dismissed
    $what = if ($dismissed) { 'counts as affected now' } else { 'is affected now' }
    $summary = "Nothing in your estate $what."
    if ($rows.Count) {
        $last = ($rows | ForEach-Object { if ($_.closedOn -is [datetime]) { $_.closedOn.ToUniversalTime() } else { [datetimeoffset]::Parse("$($_.closedOn)", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime } } | Sort-Object | Select-Object -Last 1)
        $day = $last.ToString('d MMMM yyyy', [Globalization.CultureInfo]::GetCultureInfo('en-GB'))
        $summary += if ($dismissed -and $unmatched) { " The last affected items were dismissed or stopped matching; the last on $day." }
        elseif ($dismissed) { " The last affected item was dismissed on $day." }
        else { " The last affected item stopped matching on $day." }
    }
    [pscustomobject]@{ summary = $summary; rationale = "Rated None because nothing in your estate $what."; action = 'No action needed now.' }
}

function Get-FixedTextView {
    <# What the page says about an assessment whose texts are Change Radar's own: fixedText, its label, and the note
       shown when a person's changed rating still stands (ADR 0043 decision 4). #>
    [CmdletBinding()]
    param([AllowNull()][AllowEmptyString()][string]$Model, [AllowNull()][AllowEmptyString()][string]$OverrideImpact)
    if ("$Model" -cne $script:FixedTextModel) { return [pscustomobject]@{ fixedText = $false; label = ''; overrideNote = '' } }
    $note = if ($OverrideImpact) { "A person changed this rating to $($OverrideImpact.Substring(0, 1).ToUpperInvariant() + $OverrideImpact.Substring(1)), and that still stands. The rules now give None, because nothing in your estate is affected now." } else { '' }
    [pscustomobject]@{ fixedText = $true; label = 'Fixed text from Change Radar, not AI'; overrideNote = $note }
}

Export-ModuleMember -Function ConvertTo-ImpactValue, Get-EstateImpact, Get-ExposureSummary, Import-ThemeRules, Get-RuleTheme, Get-RuleNature, ConvertTo-WhoActs, Format-WhoActs, Test-WhoActs, Get-FixedTextModel, Test-NothingAffected, Get-NothingAffectedTexts, Get-FixedTextView
