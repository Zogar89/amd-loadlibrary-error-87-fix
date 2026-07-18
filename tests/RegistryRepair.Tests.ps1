$ErrorActionPreference = 'Stop'
. "$PSScriptRoot\..\scripts\RegistryRepair.Core.ps1"

function Assert-Equal($Actual, $Expected, [string]$Message) {
    if (($Actual | ConvertTo-Json -Compress) -ne ($Expected | ConvertTo-Json -Compress)) {
        throw "$Message`nExpected: $($Expected | ConvertTo-Json -Compress)`nActual: $($Actual | ConvertTo-Json -Compress)"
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

Write-Output 'REGISTRY_CORE_TESTS_OK'
