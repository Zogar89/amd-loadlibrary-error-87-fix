Set-StrictMode -Version 2.0

$script:StaleNvidiaCoInstaller = 'nvdispco6445671.dll,NvDspFixCoInstall'

function Get-StaleNvidiaCoInstallerPlan {
    [CmdletBinding()]
    param(
        [AllowEmptyCollection()]
        [string[]]$Entries = @(),

        [bool]$DllExists,

        [bool]$NvidiaPresent
    )

    $originalEntries = @($Entries | Where-Object { $null -ne $_ })
    $staleEntries = @($originalEntries | Where-Object { $_ -ceq $script:StaleNvidiaCoInstaller })
    $remainingEntries = @($originalEntries | Where-Object { $_ -cne $script:StaleNvidiaCoInstaller })

    $safe = $false
    $reason = 'The exact stale NVIDIA display-class co-installer entry was not found.'

    if ($NvidiaPresent) {
        $reason = 'A present NVIDIA display adapter blocks automatic co-installer removal.'
    }
    elseif ($DllExists) {
        $reason = 'The referenced NVIDIA co-installer DLL still exists, so automatic removal is blocked.'
    }
    elseif ($staleEntries.Count -gt 0) {
        $safe = $true
        $reason = 'The exact stale NVIDIA co-installer entry is present, its DLL is absent, and no NVIDIA adapter is present.'
    }

    [pscustomobject]@{
        Safe             = $safe
        Reason           = $reason
        OriginalEntries  = [string[]]$originalEntries
        RemainingEntries = [string[]]$remainingEntries
    }
}

function Test-AmdRegistrationState {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory = $true)]
        [object]$State
    )

    $openGLHealthy = [bool]$State.OpenGL64 -and [bool]$State.OpenGL32
    $vulkanHealthy = [bool]$State.Vulkan64 -and [bool]$State.Vulkan32
    $problems = @()

    if (-not [bool]$State.OpenGL64) { $problems += 'The 64-bit AMD OpenGL vendor registration is missing.' }
    if (-not [bool]$State.OpenGL32) { $problems += 'The 32-bit AMD OpenGL vendor registration is missing.' }
    if (-not [bool]$State.Vulkan64) { $problems += 'The 64-bit AMD Vulkan ICD registration is missing.' }
    if (-not [bool]$State.Vulkan32) { $problems += 'The 32-bit AMD Vulkan ICD registration is missing.' }

    [pscustomobject]@{
        Healthy       = $openGLHealthy -and $vulkanHealthy
        OpenGLHealthy = $openGLHealthy
        VulkanHealthy = $vulkanHealthy
        Problems      = [string[]]$problems
    }
}
