$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\scripts\RegistryRepair.Core.ps1"

function Assert-Equal($Actual, $Expected, [string]$Message) {
    if (($Actual | ConvertTo-Json -Compress) -ne ($Expected | ConvertTo-Json -Compress)) {
        throw "$Message`nExpected: $($Expected | ConvertTo-Json -Compress)`nActual: $($Actual | ConvertTo-Json -Compress)"
    }
}

function Assert-True([bool]$Condition, [string]$Message) {
    if (-not $Condition) {
        throw $Message
    }
}

$stale = 'nvdispco6445671.dll,NvDspFixCoInstall'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale) -DllExists:$false -NvidiaPresent:$false
Assert-Equal $plan.Safe $true 'A missing NVIDIA DLL with no NVIDIA adapter should be removable.'
Assert-Equal @($plan.RemainingEntries) @() 'The sole stale entry should leave an empty list.'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale, 'Other.dll,Entry') -DllExists:$false -NvidiaPresent:$false
Assert-Equal @($plan.RemainingEntries) @('Other.dll,Entry') 'Unrelated co-installers must be preserved.'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale) -DllExists:$false -NvidiaPresent:$true
Assert-Equal $plan.Safe $false 'A present NVIDIA adapter must block removal.'

$plan = Get-StaleNvidiaCoInstallerPlan -Entries @($stale) -DllExists:$true -NvidiaPresent:$false
Assert-Equal $plan.Safe $false 'An existing NVIDIA co-installer DLL must block automatic removal.'

$state = Test-AmdRegistrationState -State ([pscustomobject]@{
    OpenGL64 = $true; OpenGL32 = $true; Vulkan64 = $true; Vulkan32 = $true
})
Assert-Equal $state.Healthy $true 'Complete OpenGL and Vulkan registration should be healthy.'

$state = Test-AmdRegistrationState -State ([pscustomobject]@{
    OpenGL64 = $true; OpenGL32 = $false; Vulkan64 = $true; Vulkan32 = $false
})
Assert-Equal $state.Healthy $false 'An incomplete registration must not be reported as healthy.'
Assert-Equal $state.OpenGLHealthy $false 'Both OpenGL registrations are required.'
Assert-Equal $state.VulkanHealthy $false 'Both Vulkan registrations are required.'

$publicScripts = @(
    'diagnose-amd-registration.ps1',
    'repair-amd-registration.ps1',
    'rollback-amd-registration.ps1'
)

foreach ($fileName in $publicScripts) {
    $scriptPath = Join-Path "$PSScriptRoot\..\scripts" $fileName
    $source = Get-Content -LiteralPath $scriptPath -Raw
    [void][scriptblock]::Create($source)
}

$repairSource = Get-Content -LiteralPath "$PSScriptRoot\..\scripts\repair-amd-registration.ps1" -Raw
Assert-True ($repairSource -match '(?is)param\s*\(.*\[switch\]\s*\$Apply') 'The repair script must declare an Apply switch.'

$diagnosisSource = Get-Content -LiteralPath "$PSScriptRoot\..\scripts\diagnose-amd-registration.ps1" -Raw
$forbiddenDiagnosisWrites = '(?i)New-ItemProperty|Set-ItemProperty|Remove-ItemProperty|reg(?:\.exe)?\s+(?:add|delete)'
Assert-True ($diagnosisSource -notmatch $forbiddenDiagnosisWrites) 'The diagnosis script must remain read-only.'

Write-Output 'REGISTRY_CORE_TESTS_OK'
