#Requires -Version 7.0
<#
    Reference engine for the EYW regulatory register reader (ADR 0028 option C). One register row (core columns of
    eyw-regulatory-register schema.md) becomes one unrated regulatory signal. Extension columns (rs_ and any other
    column it doesn't know) are ignored. Pure function; cases in tests/register/cases.json.
#>
Set-StrictMode -Version Latest

function Get-Prop($o, [string]$name, $default = $null) { if ($null -eq $o) { return $default }; if ($o -is [hashtable]) { if ($o.ContainsKey($name)) { return $o[$name] }; return $default }; $p = $o.PSObject.Properties[$name]; if ($p) { $p.Value } else { $default } }

# On an amended row, applies_from is when the amended text took effect (register schema.md; reg-row-13).
$script:Labels = @{ pending = 'Applies from'; in_force = 'Applies since'; amended = 'Amended text applies since'; repealed = 'Repealed' }
# Non-binding documents (register schema.md, 2026-12-01): a DOC row whose title starts with a non-binding prefix, such as
# "Guidance (non-binding):", "Harmonised standard (voluntary):" or "Code of practice (voluntary):". Its applies_from is the
# publication date. A DOC row without such a prefix is a binding instrument recorded as a whole, dated when it took effect,
# and takes the law labels (reg-row-17, 18, 20, 21). Guidance is not
# law, so its labels never say "applies" (claim limit 2).
$script:NonBindingPrefix = '^[A-Z][a-z]+(?: [a-z]+){0,3} \((?:non-binding|voluntary)\):'
$script:GuidanceLabels = @{ pending = 'Publication expected'; in_force = 'Published'; amended = 'Revised'; repealed = 'Withdrawn' }

# Garbled text (snap-05 to 10): UTF-8 bytes decoded with a single-byte code page, so "§" arrives as "┬º" (850) or "Â§"
# (1252). A value is garbled when writing it back in one of those code pages is lossless and gives valid multi-byte
# UTF-8. Correct text fails that test: a lone "é" or "§" isn't valid UTF-8, and "–" isn't in 850 or 437.
$script:StrictUtf8 = [Text.UTF8Encoding]::new($false, $true)
$script:LegacyPages = foreach ($cp in 850, 437, 1252) { [Text.Encoding]::GetEncoding($cp, [Text.EncoderFallback]::ExceptionFallback, [Text.DecoderFallback]::ExceptionFallback) }
function Test-GarbledText([string]$Text) {
    if ($Text -notmatch '[^\x00-\x7F]') { return $false }
    foreach ($enc in $script:LegacyPages) {
        try { $bytes = $enc.GetBytes($Text) } catch [Text.EncoderFallbackException] { continue }
        try { $fixed = $script:StrictUtf8.GetString($bytes) } catch [ArgumentException] { continue }
        if ($fixed -ne $Text) { return $true }
    }
    $false
}

function Read-RegisterSnapshot {
    <# Reads a register snapshot file (register schema.md, Snapshots): { register, edition, tag, cut_on, rows }. Only a
       tagged, reviewed cut of eyw-regulatory-register is accepted. Editions (Simon, 2026-12-06, J15 option b): 'full'
       (or no edition key, as in every earlier snapshot) may carry sector rows; 'cross-sector', what a public release
       ships, carries none (snap-11 to 15). A row with an empty sectors list is cross-sector. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Json)
    $s = $Json | ConvertFrom-Json -Depth 20 -DateKind String
    if ("$(Get-Prop $s 'register')" -cne 'eyw-regulatory-register') { throw "Not a snapshot of eyw-regulatory-register: '$(Get-Prop $s 'register')'" }
    $edition = "$(Get-Prop $s 'edition' 'full')"
    if (@('full', 'cross-sector') -cnotcontains $edition) { throw "Edition '$edition' isn't full or cross-sector" }
    $tag = "$(Get-Prop $s 'tag')"
    if ($tag -cnotmatch '^snapshot-\d{4}-\d{2}-\d{2}(\.\d+)?$') { throw "Tag '$tag' isn't snapshot-YYYY-MM-DD or snapshot-YYYY-MM-DD.N" }
    $rows = @(Get-Prop $s 'rows' @())
    if ($rows.Count -eq 0) { throw 'The snapshot has no rows' }
    foreach ($r in $rows) {
        foreach ($p in @($r.PSObject.Properties)) {
            foreach ($v in @($p.Value)) {
                if ($v -is [string] -and (Test-GarbledText $v)) { throw "$(Get-Prop $r 'provision_id'): $($p.Name) looks garbled (UTF-8 text read with the wrong code page): '$v'" }
            }
        }
        $sectors = @(@(Get-Prop $r 'sectors' @()) | Where-Object { "$_".Trim() })
        if ($edition -ceq 'cross-sector' -and $sectors.Count) { throw "$(Get-Prop $r 'provision_id'): a cross-sector edition carries no sector rows, but this row has sectors '$($sectors -join ',')'" }
    }
    [pscustomobject]@{ edition = $edition; tag = $tag; cut_on = "$(Get-Prop $s 'cut_on')"; rows = $rows }
}

function ConvertFrom-RegisterRow {
    <# Returns the signal fields the collectors write. Throws when a required column is missing (claim limit 3: no row
       is shown without its primary source). #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Row, [datetime]$Today = [datetime]::UtcNow.Date, $Config = @{})
    $id = "$(Get-Prop $Row 'provision_id')".Trim()
    if (-not $id) { throw 'provision_id is required' }
    foreach ($col in 'instrument', 'article', 'jurisdiction', 'title', 'status', 'source_url', 'as_at') {
        if (-not "$(Get-Prop $Row $col)".Trim()) { throw "${id}: $col is required" }
    }
    $status = "$(Get-Prop $Row 'status')".Trim()
    if (-not $script:Labels.ContainsKey($status)) { throw "${id}: status '$status' is not one of pending, in_force, amended, repealed" }
    $applies = "$(Get-Prop $Row 'applies_from')".Trim()
    $date = $null
    if ($applies) { $date = [datetime]::ParseExact($applies, 'yyyy-MM-dd', [Globalization.CultureInfo]::InvariantCulture) }
    # Only a pending provision is upcoming: its applies-from date sets Now (within horizon_now_days, or past) or Imminent.
    $horizon = 'future'
    if ($status -eq 'pending' -and $date) {
        $days = ($date - $Today.Date).TotalDays
        if ($days -le [int](Get-Prop $Config 'horizon_now_days' 14)) { $horizon = 'now' } elseif ($days -le [int](Get-Prop $Config 'horizon_imminent_days' 90)) { $horizon = 'imminent' }
    }
    $guidance = $id.EndsWith('-DOC') -and ("$(Get-Prop $Row 'title')".Trim() -cmatch $script:NonBindingPrefix)
    # Pending guidance with no date is published but not yet in effect (reg-row-22); with a date it is still to be published.
    $label = if ($guidance -and $status -eq 'pending' -and -not $date) { 'Published; start date not yet set' } elseif ($guidance) { $script:GuidanceLabels[$status] } elseif ($status -eq 'pending' -and -not $date) { 'Applies from a date not yet fixed' } else { $script:Labels[$status] }
    # Sectors (register schema.md, Sectors): optional array of codes. None means a horizontal row, which applies to every
    # sector. Carried across sorted and comma-separated for the Sector filter (reg-row-24 to 27; Simon, 2026-12-02).
    $sectorList = [Collections.Generic.List[string]]::new()
    foreach ($v in @(Get-Prop $Row 'sectors' @())) {
        $code = "$v".Trim()
        if (-not $code) { continue }
        if ($code -cnotmatch '^[a-z]+(?:-[a-z]+)*$') { throw "${id}: sector '$code' isn't a register sector code (lower-case words joined by hyphens)" }
        if (-not $sectorList.Contains($code)) { $sectorList.Add($code) }
    }
    $sectorList.Sort([StringComparer]::Ordinal)
    $note = "$(Get-Prop $Row 'change_note')".Trim()
    # A guidance row's title already names the document and starts "Guidance (non-binding):" (reg-row-11, 12).
    # crdr_signal.crdr_title holds 400 characters; the full title stays in the register (reg-row-10).
    $title = if ($guidance) { "$(Get-Prop $Row 'title')".Trim() } elseif ($id.EndsWith('-DOC')) { "$(Get-Prop $Row 'instrument'): $(Get-Prop $Row 'title')" } else { "$(Get-Prop $Row 'article'), $(Get-Prop $Row 'instrument'): $(Get-Prop $Row 'title')" }
    if ($title.Length -gt 400) { $title = $title.Substring(0, 399).TrimEnd() + '…' }
    [pscustomobject]@{
        externalid     = "REG-$id"
        title          = $title
        summary        = (@($note, "Register entry as at $(Get-Prop $Row 'as_at').") | Where-Object { $_ }) -join ' '
        keydate        = $(if ($date) { $date.ToString('yyyy-MM-dd') } else { $null })
        datelabel      = "$label · EYW register"
        horizon        = $horizon
        actionrequired = $false   # claim limit 2: Change Radar never says a law requires action of you
        nature         = 'regulatory'
        jurisdiction   = "$(Get-Prop $Row 'jurisdiction')".Trim()
        sectors        = ($sectorList -join ',')
        source         = 'feed'
        products       = ''
        url            = "$(Get-Prop $Row 'source_url')".Trim()
        lastchanged    = "$(Get-Prop $Row 'last_changed')".Trim()
    }
}

Export-ModuleMember -Function ConvertFrom-RegisterRow, Read-RegisterSnapshot
