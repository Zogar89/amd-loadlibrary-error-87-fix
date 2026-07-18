[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

. "$PSScriptRoot\RegistryRepair.Core.ps1"

$script:DisplayClass = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}'
$script:CoInstallerKey = 'Registry::HKEY_LOCAL_MACHINE\SYSTEM\CurrentControlSet\Control\CoDeviceInstallers'
$script:DisplayClassGuid = '{4D36E968-E325-11CE-BFC1-08002BE10318}'
$script:Vulkan64Key = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Khronos\Vulkan\Drivers'
$script:Vulkan32Key = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Khronos\Vulkan\Drivers'
$script:NvidiaCoInstallerDll = Join-Path $env:SystemRoot 'System32\nvdispco6445671.dll'

function Get-PresentDisplayAdapterState {
    $names = @()

    if (Get-Command -Name Get-PnpDevice -ErrorAction SilentlyContinue) {
        try {
            $names = @(Get-PnpDevice -Class Display -PresentOnly -ErrorAction Stop | ForEach-Object { $_.FriendlyName })
        }
        catch {
            $names = @()
        }
    }

    if ($names.Count -eq 0) {
        try {
            $names = @(Get-CimInstance -ClassName Win32_VideoController -ErrorAction Stop | ForEach-Object { $_.Name })
        }
        catch {
            $names = @()
        }
    }

    if ($names.Count -eq 0 -and (Test-Path -LiteralPath $script:DisplayClass)) {
        $names = @(foreach ($key in Get-ChildItem -LiteralPath $script:DisplayClass -ErrorAction SilentlyContinue) {
            if ($key.PSChildName -notmatch '^\d{4}$') { continue }
            $properties = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
            if ($null -eq $properties) { continue }
            foreach ($propertyName in @('ProviderName', 'DriverDesc', 'MatchingDeviceId')) {
                $property = $properties.PSObject.Properties[$propertyName]
                if ($null -ne $property -and $property.Value) { [string]$property.Value }
            }
        })
    }

    [pscustomobject]@{
        AmdPresent    = @($names | Where-Object { $_ -match '(?i)AMD|Advanced Micro Devices|Radeon' }).Count -gt 0
        NvidiaPresent = @($names | Where-Object { $_ -match '(?i)NVIDIA|GeForce|Quadro' }).Count -gt 0
    }
}

function Get-AmdDisplayClassEntry {
    if (-not (Test-Path -LiteralPath $script:DisplayClass)) {
        return $null
    }

    $candidates = foreach ($key in Get-ChildItem -LiteralPath $script:DisplayClass -ErrorAction SilentlyContinue) {
        if ($key.PSChildName -notmatch '^\d{4}$') { continue }

        $properties = Get-ItemProperty -LiteralPath $key.PSPath -ErrorAction SilentlyContinue
        if ($null -eq $properties) { continue }

        $providerProperty = $properties.PSObject.Properties['ProviderName']
        $descriptionProperty = $properties.PSObject.Properties['DriverDesc']
        $matchingIdProperty = $properties.PSObject.Properties['MatchingDeviceId']
        $provider = if ($null -ne $providerProperty) { [string]$providerProperty.Value } else { '' }
        $description = if ($null -ne $descriptionProperty) { [string]$descriptionProperty.Value } else { '' }
        $matchingId = if ($null -ne $matchingIdProperty) { [string]$matchingIdProperty.Value } else { '' }
        if ($provider -match '(?i)Advanced Micro Devices|AMD' -or
            $description -match '(?i)AMD|Radeon' -or
            $matchingId -match '(?i)VEN_1002') {
            [pscustomobject]@{
                Key = $key
                Properties = $properties
            }
        }
    }

    @($candidates | Sort-Object { [int]$_.Key.PSChildName }) | Select-Object -First 1
}

function Get-CoInstallerEntries {
    if (-not (Test-Path -LiteralPath $script:CoInstallerKey)) {
        return @()
    }

    $properties = Get-ItemProperty -LiteralPath $script:CoInstallerKey -ErrorAction SilentlyContinue
    if ($null -eq $properties) { return @() }

    $property = $properties.PSObject.Properties[$script:DisplayClassGuid]
    if ($null -eq $property) { return @() }

    @($property.Value | Where-Object { $null -ne $_ -and [string]$_ -ne '' })
}

function Test-RegistryFileList {
    param(
        [object]$Properties,
        [string]$PropertyName
    )

    if ($null -eq $Properties) { return $false }
    $property = $Properties.PSObject.Properties[$PropertyName]
    if ($null -eq $property) { return $false }

    $paths = @($property.Value | Where-Object { $_ })
    if ($paths.Count -eq 0) { return $false }
    @($paths | Where-Object { Test-Path -LiteralPath ([string]$_) -PathType Leaf }).Count -gt 0
}

function Test-VulkanIcdRegistration {
    param(
        [string]$RegistryPath,
        [string]$ManifestName
    )

    if (-not (Test-Path -LiteralPath $RegistryPath)) { return $false }
    $properties = Get-ItemProperty -LiteralPath $RegistryPath -ErrorAction SilentlyContinue
    if ($null -eq $properties) { return $false }

    foreach ($property in $properties.PSObject.Properties) {
        if ($property.Name -like 'PS*') { continue }
        if ([IO.Path]::GetFileName([string]$property.Name) -ine $ManifestName) { continue }
        if ([int]$property.Value -eq 0 -and (Test-Path -LiteralPath ([string]$property.Name) -PathType Leaf)) {
            return $true
        }
    }

    $false
}

function Find-AmdVulkanManifestPair {
    $driverStore = Join-Path $env:SystemRoot 'System32\DriverStore\FileRepository'
    if (-not (Test-Path -LiteralPath $driverStore)) { return $null }

    $pairs = foreach ($manifest64 in Get-ChildItem -LiteralPath $driverStore -Filter 'amd-vulkan64.json' -File -Recurse -ErrorAction SilentlyContinue) {
        $directory = $manifest64.Directory.FullName
        $manifest32 = Join-Path $directory 'amd-vulkan32.json'
        $library64 = Join-Path $directory 'amdvlk64.dll'
        $library32 = Join-Path $directory 'amdvlk32.dll'

        if ((Test-Path -LiteralPath $manifest32 -PathType Leaf) -and
            (Test-Path -LiteralPath $library64 -PathType Leaf) -and
            (Test-Path -LiteralPath $library32 -PathType Leaf)) {
            [pscustomobject]@{
                Manifest64 = $manifest64.FullName
                Manifest32 = $manifest32
                LastWriteTimeUtc = $manifest64.LastWriteTimeUtc
            }
        }
    }

    @($pairs | Sort-Object LastWriteTimeUtc -Descending) | Select-Object -First 1
}

function Get-AmdRegistrationSnapshot {
    $adapterState = Get-PresentDisplayAdapterState
    $amdEntry = Get-AmdDisplayClassEntry
    $coInstallerEntries = @(Get-CoInstallerEntries)
    $manifestPair = Find-AmdVulkanManifestPair

    $amdProperties = if ($null -ne $amdEntry) { $amdEntry.Properties } else { $null }
    $openGL64Property = if ($null -ne $amdProperties) { $amdProperties.PSObject.Properties['OpenGLVendorName'] } else { $null }
    $openGL32Property = if ($null -ne $amdProperties) { $amdProperties.PSObject.Properties['OpenGLVendorNameWow'] } else { $null }

    $openGL64 = Test-RegistryFileList -Properties $amdProperties -PropertyName 'OpenGLVendorName'
    $openGL32 = Test-RegistryFileList -Properties $amdProperties -PropertyName 'OpenGLVendorNameWow'
    $vulkan64 = Test-VulkanIcdRegistration -RegistryPath $script:Vulkan64Key -ManifestName 'amd-vulkan64.json'
    $vulkan32 = Test-VulkanIcdRegistration -RegistryPath $script:Vulkan32Key -ManifestName 'amd-vulkan32.json'
    $health = Test-AmdRegistrationState -State ([pscustomobject]@{
        OpenGL64 = $openGL64
        OpenGL32 = $openGL32
        Vulkan64 = $vulkan64
        Vulkan32 = $vulkan32
    })

    [pscustomobject]@{
        AmdPresent                 = $adapterState.AmdPresent
        NvidiaPresent              = $adapterState.NvidiaPresent
        AmdDisplayKeyPresent       = $null -ne $amdEntry
        AmdDisplayKeyPath          = if ($null -ne $amdEntry) { $amdEntry.Key.PSPath } else { $null }
        AmdDisplayKeyNative        = if ($null -ne $amdEntry) { "HKLM\SYSTEM\CurrentControlSet\Control\Class\{4d36e968-e325-11ce-bfc1-08002be10318}\$($amdEntry.Key.PSChildName)" } else { $null }
        CoInstallerEntries         = [string[]]$coInstallerEntries
        StaleNvidiaCoInstaller     = @($coInstallerEntries | Where-Object { $_ -ceq $script:StaleNvidiaCoInstaller }).Count -gt 0
        NvidiaCoInstallerDllExists = Test-Path -LiteralPath $script:NvidiaCoInstallerDll -PathType Leaf
        OpenGL64PropertyExisted    = $null -ne $openGL64Property
        OpenGL32PropertyExisted    = $null -ne $openGL32Property
        OpenGL64                   = $openGL64
        OpenGL32                   = $openGL32
        Vulkan64                   = $vulkan64
        Vulkan32                   = $vulkan32
        Vulkan64KeyExisted         = Test-Path -LiteralPath $script:Vulkan64Key
        Vulkan32KeyExisted         = Test-Path -LiteralPath $script:Vulkan32Key
        Manifest64Discovered       = $null -ne $manifestPair
        Manifest32Discovered       = $null -ne $manifestPair
        Manifest64Path             = if ($null -ne $manifestPair) { $manifestPair.Manifest64 } else { $null }
        Manifest32Path             = if ($null -ne $manifestPair) { $manifestPair.Manifest32 } else { $null }
        Health                     = $health
    }
}

function Get-AmdDiagnosisExitCode {
    param([object]$Snapshot)

    if (-not $Snapshot.AmdPresent -or -not $Snapshot.AmdDisplayKeyPresent -or $Snapshot.NvidiaPresent) {
        return 3
    }
    if ($Snapshot.StaleNvidiaCoInstaller -or -not $Snapshot.Health.Healthy) {
        return 2
    }
    0
}

if ($MyInvocation.InvocationName -ne '.') {
    $snapshot = Get-AmdRegistrationSnapshot
    $exitCode = Get-AmdDiagnosisExitCode -Snapshot $snapshot
    $nextAction = if ($exitCode -eq 0) {
        'No registry repair is indicated.'
    }
    elseif ($exitCode -eq 2) {
        'Review the repair preview, then run it elevated with -Apply if its safety checks pass.'
    }
    else {
        'Automatic repair is unsupported or unsafe on this display-adapter configuration.'
    }

    [pscustomobject]@{
        AmdDisplayAdapterPresent       = $snapshot.AmdPresent
        NvidiaDisplayAdapterPresent    = $snapshot.NvidiaPresent
        AmdDisplayClassKeyPresent      = $snapshot.AmdDisplayKeyPresent
        StaleNvidiaCoInstallerPresent  = $snapshot.StaleNvidiaCoInstaller
        ReferencedNvidiaDllPresent     = $snapshot.NvidiaCoInstallerDllExists
        OpenGLVendorNameHealthy        = $snapshot.OpenGL64
        OpenGLVendorNameWowHealthy     = $snapshot.OpenGL32
        Vulkan64IcdHealthy             = $snapshot.Vulkan64
        Vulkan32IcdHealthy             = $snapshot.Vulkan32
        AmdVulkan64ManifestDiscovered  = $snapshot.Manifest64Discovered
        AmdVulkan32ManifestDiscovered  = $snapshot.Manifest32Discovered
        ReferencedNvidiaDll            = '%SystemRoot%\System32\nvdispco6445671.dll'
        DriverStorePaths               = 'Redacted; discovery is dynamic.'
        SuggestedAction                = $nextAction
    } | Format-List

    exit $exitCode
}
