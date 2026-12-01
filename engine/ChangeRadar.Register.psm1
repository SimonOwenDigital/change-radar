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

function Read-RegisterSnapshot {
    <# Reads a register snapshot file (register schema.md, Snapshots): { register, tag, cut_on, rows }. Only a tagged,
       reviewed cut of eyw-regulatory-register is accepted. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][string]$Json)
    $s = $Json | ConvertFrom-Json -Depth 20 -DateKind String
    if ("$(Get-Prop $s 'register')" -cne 'eyw-regulatory-register') { throw "Not a snapshot of eyw-regulatory-register: '$(Get-Prop $s 'register')'" }
    $tag = "$(Get-Prop $s 'tag')"
    if ($tag -cnotmatch '^snapshot-\d{4}-\d{2}-\d{2}(\.\d+)?$') { throw "Tag '$tag' isn't snapshot-YYYY-MM-DD or snapshot-YYYY-MM-DD.N" }
    $rows = @(Get-Prop $s 'rows' @())
    if ($rows.Count -eq 0) { throw 'The snapshot has no rows' }
    [pscustomobject]@{ tag = $tag; cut_on = "$(Get-Prop $s 'cut_on')"; rows = $rows }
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
    $label = if ($guidance) { $script:GuidanceLabels[$status] } elseif ($status -eq 'pending' -and -not $date) { 'Applies from a date not yet fixed' } else { $script:Labels[$status] }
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
        source         = 'feed'
        products       = ''
        url            = "$(Get-Prop $Row 'source_url')".Trim()
        lastchanged    = "$(Get-Prop $Row 'last_changed')".Trim()
    }
}

Export-ModuleMember -Function ConvertFrom-RegisterRow, Read-RegisterSnapshot
