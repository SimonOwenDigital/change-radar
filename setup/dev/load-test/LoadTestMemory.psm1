# The load test's flow run in memory (engine/FlowRunner.cs), to work out the rows a first load leaves. Add-LoadTestRows.ps1
# writes those rows straight into the environment, so the nights after a first load can be tested without spending a night's
# flow actions on each 1,000 items (ADR 0040, section 7). engine/Invoke-LoadTestFlowTests.ps1 checks it.
Set-StrictMode -Version Latest
$script:Root = Join-Path $PSScriptRoot '..' '..' '..'
if (-not ('ChangeRadar.FlowTests.FlowRunner' -as [type])) { Add-Type -TypeDefinition (Get-Content -Raw (Join-Path $script:Root 'engine' 'FlowRunner.cs')) }
Import-Module (Join-Path $PSScriptRoot 'MadeUpEstate.psm1')
$script:J = [ChangeRadar.FlowTests.J]
$script:Schema = Get-Content -Raw (Join-Path $script:Root 'solutions' 'design' 'schema.json') -Encoding utf8 | ConvertFrom-Json -Depth 50
$script:FacetNav = 'crdr_asset_assetfingerprint_asset'   # the asset's list of facets, for creating both in one request

function Get-LoadTestOption([string]$Choice, [string]$Value) { [long]("$($script:Schema.publisher.optionValuePrefix)0000") + [array]::IndexOf(@($script:Schema.choices.$Choice), $Value) }

function New-LoadTestWorld {
    <# Empty tables as the schema has them, with the model names the facets use. As engine/Invoke-LoadTestFlowTests.ps1 makes them. #>
    $w = [ChangeRadar.FlowTests.World]::new()
    foreach ($t in $script:Schema.tables) {
        $cols = [Collections.Generic.Dictionary[string, long]]::new()
        foreach ($c in $t.columns) { $cols["crdr_$($c.name)"] = $(if ($c.PSObject.Properties['maxLength']) { $c.maxLength } else { 0 }) }
        $w.Columns["crdr_$(if ($t.name.EndsWith('y')) { $t.name.Substring(0, $t.name.Length - 1) + 'ies' } else { $t.name + 's' })"] = $cols
    }
    foreach ($m in (Import-Csv (Join-Path $script:Root 'seed' 'vocabulary.csv') -Encoding utf8 | Where-Object facet -eq 'model')) {
        $w.Table('crdr_facetvalues').Add($script:J::Parse((@{ crdr_value = $m.value; crdr_aliases = $m.aliases; crdr_facet = (Get-LoadTestOption 'facet' 'model'); crdr_active = $true } | ConvertTo-Json -Compress)))
    }
    $w
}

function Invoke-LoadTestNightInMemory {
    <# Runs the test flow once in memory on the world given, as the night given. MaxChanges 0 means no limit. Returns the runner. #>
    param([Parameter(Mandatory)]$World, [Parameter(Mandatory)]$Night, [int]$MaxChanges = 0, [string]$When = '2026-12-31T04:00:00Z',
        [string]$FlowPath = (Join-Path $PSScriptRoot 'CollectEstateLoadTest.json'))
    $facts = Get-LoadTestFacts; $flow = $script:J::Parse((Get-Content -Raw $FlowPath -Encoding utf8))['properties']['definition']
    foreach ($c in @($facts.NightKey, ($Night | ConvertTo-Json -Compress)), @($facts.MaxKey, "$MaxChanges")) {
        [void]$World.Table('crdr_configs').RemoveAll({ param($r) $r['crdr_key'] -eq $c[0] })
        $World.Table('crdr_configs').Add($script:J::Parse((@{ crdr_configid = $World.NewId(); crdr_key = $c[0]; crdr_value = $c[1] } | ConvertTo-Json -Compress)))
    }
    $r = [ChangeRadar.FlowTests.FlowRunner]::new($flow, $World, $When); $r.Run(); $r
}

function Get-LoadTestFirstLoadRows {
    <# The asset rows a complete first load of this many items leaves, each as the JSON body that creates it with its facets in
       one request: source id -> body. Row ids, and the empty columns, are left for Dataverse. #>
    param([Parameter(Mandatory)][ValidateRange(1, 100000)][int]$Items, [string]$FlowPath = (Join-Path $PSScriptRoot 'CollectEstateLoadTest.json'))
    $w = New-LoadTestWorld; $r = Invoke-LoadTestNightInMemory -World $w -Night (New-MadeUpNight -Items $Items) -FlowPath $FlowPath
    if ($r.RunStatus -ne 'Succeeded' -or "$($w.Table('crdr_collectionruns')[-1]['crdr_name'])" -notmatch ': complete, ') { throw "The first load in memory didn't end complete: $($r.RunStatus) $($w.Table('crdr_collectionruns')[-1]['crdr_name'])" }
    $facets = @{}
    foreach ($f in $w.Table('crdr_assetfingerprints')) {
        $o = [ChangeRadar.FlowTests.Obj]::new(); foreach ($k in $f.Keys) { if ($k.StartsWith('crdr_') -and $k -ne 'crdr_assetfingerprintid' -and $null -ne $f[$k]) { $o[$k] = $f[$k] } }
        $facets["$($f['_crdr_asset_value'])"] += @($script:J::Text($o))
    }
    $out = [ordered]@{}
    foreach ($a in $w.Table('crdr_assets')) {
        $o = [ChangeRadar.FlowTests.Obj]::new(); foreach ($k in $a.Keys) { if ($k.StartsWith('crdr_') -and $k -ne 'crdr_assetid' -and $null -ne $a[$k]) { $o[$k] = $a[$k] } }
        $text = $script:J::Text($o)
        $out["$($a['crdr_sourceid'])"] = $text.Substring(0, $text.Length - 1) + ",`"$script:FacetNav`":[" + (@($facets["$($a['crdr_assetid'])"]) -join ',') + ']}'
    }
    if ($out.Count -ne $Items) { throw "The first load in memory left $($out.Count) rows, not $Items." }
    # The runner writes text as Power Automate does only for printable ASCII, the only kind seen live (engine/FlowRunner.cs).
    # Checked as written out, so an escape such as \n or \u001F, which stands for one, is refused too.
    foreach ($id in $out.Keys) { if ($out[$id] -cmatch '[^\x20-\x7e]|\\[^"\\]') { throw "$id has a character outside printable ASCII, which the runner may not write as Power Automate does." } }
    $out
}

function Compare-LoadTestRow {
    <# Does a saved row agree with the body worked out for it? Row: column -> value as stored, for every asset column.
       Facets: 'facet|name|value|evidence' for each of its facets. Returns what differs. #>
    param([Parameter(Mandatory)][string]$Id, [Parameter(Mandatory)][string]$Body, [Parameter(Mandatory)][System.Collections.IDictionary]$Row, [string[]]$Facets = @())
    $w = $Body | ConvertFrom-Json -AsHashtable -DateKind String
    $yesNo = @(($script:Schema.tables | Where-Object name -eq 'asset').columns | Where-Object type -eq 'bool' | ForEach-Object { "crdr_$($_.name)" })
    foreach ($c in $Row.Keys) {
        $mine = if ($w.ContainsKey($c)) { "$($w[$c])" } else { '' }; $theirs = if ($null -ne $Row[$c]) { "$($Row[$c])" } else { '' }
        # A yes-or-no column that neither writes takes Dataverse's default, the same for both.
        if (-not $w.ContainsKey($c) -and $c -in $yesNo -and $theirs -eq 'False') { $theirs = '' }
        if ($mine -cne $theirs) { "$Id ${c}: saved '$($theirs.Substring(0, [Math]::Min(80, $theirs.Length)))', worked out '$($mine.Substring(0, [Math]::Min(80, $mine.Length)))'" }
    }
    $mineF = @($w[$script:FacetNav] | ForEach-Object { "$($_['crdr_facet'])|$($_['crdr_name'])|$($_['crdr_value'])|$($_['crdr_evidence'])" } | Sort-Object -CaseSensitive) -join "`n"
    if ($mineF -cne (@($Facets | Sort-Object -CaseSensitive) -join "`n")) { "$Id has other facets than worked out" }
}

Export-ModuleMember -Function New-LoadTestWorld, Invoke-LoadTestNightInMemory, Get-LoadTestFirstLoadRows, Get-LoadTestOption, Compare-LoadTestRow
