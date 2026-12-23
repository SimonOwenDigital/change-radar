# What the load test's scripts share: the connection, and the guard that keeps them in the development environment.
Set-StrictMode -Version Latest
$script:OnlyEnvironment = 'pp-lab'   # not a parameter, on purpose: this test belongs nowhere else (ADR 0040, section 7)
$script:Url = $null
$script:AiFlows = 'Change Radar: fingerprint signals', 'Change Radar: assess signals'

function Get-LoadTestToken([string]$Resource = $script:Url) { ConvertFrom-SecureString (Get-AzAccessToken -ResourceUrl $Resource -AsSecureString).Token -AsPlainText }
function Invoke-LoadTestDv([string]$Path, [string]$Method = 'GET', $Body) {
    # Dates stay as the text Dataverse gives.
    $p = @{ Method = $Method; Uri = $(if ($Path -like 'https://*') { $Path } else { "$script:Url/api/data/v9.2/$Path" }); MaximumRetryCount = 5; RetryIntervalSec = 5
        Headers = @{ Authorization = "Bearer $(Get-LoadTestToken)"; Accept = 'application/json'; 'OData-Version' = '4.0'; Prefer = 'return=representation,odata.maxpagesize=5000' } }
    if ($null -ne $Body) { $p.Body = [Text.Encoding]::UTF8.GetBytes(($Body | ConvertTo-Json -Depth 30 -Compress)); $p.ContentType = 'application/json; charset=utf-8' }
    $r = Invoke-WebRequest @p
    if ($r.Content) { $r.Content | ConvertFrom-Json -Depth 50 -DateKind String }
}
function Get-LoadTestRows([string]$Path, [int]$Pages = [int]::MaxValue) {
    $rows = [Collections.Generic.List[object]]::new(); $next = $Path
    while ($next -and $Pages-- -gt 0) { $r = Invoke-LoadTestDv $next; $rows.AddRange(@($r.value)); $next = if ($r.PSObject.Properties['@odata.nextLink']) { $r.'@odata.nextLink' } else { $null } }
    , $rows.ToArray()
}
function Connect-LoadTest([string]$EnvironmentUrl) {
    Import-Module Az.Accounts -ErrorAction Stop
    $script:Url = $EnvironmentUrl.TrimEnd('/')
    $org = Invoke-LoadTestDv "RetrieveCurrentOrganization(AccessType=Microsoft.Dynamics.CRM.EndpointAccessType'Default')"
    if ($org.Detail.FriendlyName -cne $script:OnlyEnvironment) { $script:Url = $null; throw "Refusing: this environment is '$($org.Detail.FriendlyName)'. The load test runs only in '$script:OnlyEnvironment'." }
    $org.Detail.EnvironmentId
}
function Get-LoadTestFlow([string]$Name) { , (Get-LoadTestRows "workflows?`$select=workflowid,name,statecode,clientdata&`$filter=name eq '$Name' and category eq 5") }
function Get-LoadTestRuns([string]$EnvironmentId, [string]$WorkflowId) {
    $h = @{ Authorization = "Bearer $(Get-LoadTestToken 'https://service.flow.microsoft.com/')" }
    @((Invoke-RestMethod "https://api.flow.microsoft.com/providers/Microsoft.ProcessSimple/environments/$EnvironmentId/flows/$WorkflowId/runs?api-version=2016-11-01&`$top=20" -Headers $h -MaximumRetryCount 5 -RetryIntervalSec 5).value)
}
function Start-LoadTestRun([string]$EnvironmentId, [string]$WorkflowId) {
    $h = @{ Authorization = "Bearer $(Get-LoadTestToken 'https://service.flow.microsoft.com/')" }
    Invoke-RestMethod -Method POST "https://api.flow.microsoft.com/providers/Microsoft.ProcessSimple/environments/$EnvironmentId/flows/$WorkflowId/triggers/Recurrence/run?api-version=2016-11-01" -Headers $h | Out-Null
}
function Get-AiFlowStates { foreach ($n in $script:AiFlows) { $f = Get-LoadTestFlow $n; if ($f.Count -ne 1) { throw "Expected one flow named '$n', found $($f.Count)." }; [pscustomobject]@{ name = $n; id = $f[0].workflowid; on = $f[0].statecode -eq 1 } } }
function Test-LoadTestFlowRunning([string]$EnvironmentId, [string]$Name) { $f = Get-LoadTestFlow $Name; if (-not $f.Count) { throw "There's no flow named '$Name', so whether it's running can't be told." }; @(foreach ($x in $f) { Get-LoadTestRuns $EnvironmentId $x.workflowid | Where-Object { $_.properties.status -in 'Running', 'Waiting' } }).Count -gt 0 }
# As the flows read it (ADR 0022): no row means on.
function Test-DemoDataIsOn { $v = (Get-LoadTestRows "crdr_configs?`$select=crdr_value&`$filter=crdr_key eq 'demo_data'"); -not ($v.Count -and "$($v[0].crdr_value)".Trim().ToLowerInvariant() -in 'off', 'false', 'no', '0') }

Export-ModuleMember -Function Connect-LoadTest, Invoke-LoadTestDv, Get-LoadTestRows, Get-LoadTestToken, Get-LoadTestFlow, Get-LoadTestRuns, Start-LoadTestRun, Get-AiFlowStates, Test-LoadTestFlowRunning, Test-DemoDataIsOn
