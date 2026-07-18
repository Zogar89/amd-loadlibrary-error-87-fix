[CmdletBinding()]
param(
    [switch]$Apply,

    [string]$BackupRoot = 'C:\tmp'
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

. "$PSScriptRoot\RegistryRepair.Core.ps1"
. "$PSScriptRoot\diagnose-amd-registration.ps1"

function Assert-RunningAsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Apply mode requires an elevated Windows PowerShell session.'
    }
}

function Resolve-SafeBackupRoot {
    param([string]$Path)

    $allowedRoot = [IO.Path]::GetFullPath('C:\tmp').TrimEnd('\')
    $resolved = [IO.Path]::GetFullPath($Path).TrimEnd('\')
    if ($resolved -ine $allowedRoot -and -not $resolved.StartsWith($allowedRoot + '\', [StringComparison]::OrdinalIgnoreCase)) {
        throw 'BackupRoot must be C:\tmp or a directory below it.'
    }
    $resolved
}

function Resolve-AmdOpenGlFiles {
    $openGL64 = Join-Path $env:SystemRoot 'System32\atio6axx.dll'
    $openGL32 = Join-Path $env:SystemRoot 'SysWOW64\atioglxx.dll'

    if (-not (Test-Path -LiteralPath $openGL64 -PathType Leaf)) {
        throw 'The installed 64-bit AMD OpenGL library was not found under %SystemRoot%\System32.'
    }
    if (-not (Test-Path -LiteralPath $openGL32 -PathType Leaf)) {
        throw 'The installed 32-bit AMD OpenGL library was not found under %SystemRoot%\SysWOW64.'
    }

    [pscustomobject]@{
        OpenGL64 = $openGL64
        OpenGL32 = $openGL32
    }
}

function Export-RegistryKeyOrPlaceholder {
    param(
        [string]$NativeKey,
        [string]$ProviderKey,
        [string]$Destination
    )

    if (Test-Path -LiteralPath $ProviderKey) {
        & "$env:SystemRoot\System32\reg.exe" export $NativeKey $Destination /y | Out-Null
        if ($LASTEXITCODE -ne 0) {
            throw "Registry export failed for $NativeKey."
        }
    }
    else {
        [IO.File]::WriteAllText($Destination, "Windows Registry Editor Version 5.00`r`n", [Text.Encoding]::Unicode)
    }
}

$snapshot = Get-AmdRegistrationSnapshot
if (-not $snapshot.AmdPresent -or -not $snapshot.AmdDisplayKeyPresent) {
    throw 'No present AMD display adapter with a matching display-class key was found.'
}
if ($snapshot.NvidiaPresent) {
    throw 'A present NVIDIA display adapter was detected. Automatic repair is intentionally blocked.'
}

$cleanupPlan = Get-StaleNvidiaCoInstallerPlan `
    -Entries @($snapshot.CoInstallerEntries) `
    -DllExists:$snapshot.NvidiaCoInstallerDllExists `
    -NvidiaPresent:$snapshot.NvidiaPresent

if ($snapshot.StaleNvidiaCoInstaller -and -not $cleanupPlan.Safe) {
    throw $cleanupPlan.Reason
}

$openGlFiles = Resolve-AmdOpenGlFiles
if (-not $snapshot.Manifest64Discovered -or -not $snapshot.Manifest32Discovered) {
    throw 'A complete AMD Vulkan manifest pair with both ICD libraries was not found in DriverStore.'
}

Write-Output 'AMD registration repair plan'
Write-Output "Mode: $(if ($Apply) { 'APPLY' } else { 'PREVIEW (no changes)' })"
Write-Output "Stale NVIDIA co-installer: $(if ($snapshot.StaleNvidiaCoInstaller) { 'remove exact orphaned entry' } else { 'not present; no co-installer change' })"
Write-Output 'AMD OpenGL registration: ensure 64-bit and 32-bit vendor values point to installed system libraries'
Write-Output 'AMD Vulkan registration: ensure 64-bit and 32-bit ICD values point to the discovered current manifest pair'
Write-Output 'Plug and Play: request a non-destructive device scan'

if (-not $Apply) {
    Write-Output 'PREVIEW_OK'
    exit 0
}

Assert-RunningAsAdministrator
$safeBackupRoot = Resolve-SafeBackupRoot -Path $BackupRoot
if (-not (Test-Path -LiteralPath $safeBackupRoot)) {
    New-Item -ItemType Directory -Path $safeBackupRoot -Force | Out-Null
}

$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss-fff'
$backupDirectory = Join-Path $safeBackupRoot "amd-registration-backup-$timestamp"
New-Item -ItemType Directory -Path $backupDirectory | Out-Null

$coInstallerNative = 'HKLM\SYSTEM\CurrentControlSet\Control\CoDeviceInstallers'
$vulkan64Native = 'HKLM\SOFTWARE\Khronos\Vulkan\Drivers'
$vulkan32Native = 'HKLM\SOFTWARE\WOW6432Node\Khronos\Vulkan\Drivers'

try {
    Export-RegistryKeyOrPlaceholder -NativeKey $coInstallerNative -ProviderKey $script:CoInstallerKey -Destination (Join-Path $backupDirectory 'co-device-installers.reg')
    Export-RegistryKeyOrPlaceholder -NativeKey $snapshot.AmdDisplayKeyNative -ProviderKey $snapshot.AmdDisplayKeyPath -Destination (Join-Path $backupDirectory 'display-class.reg')
    Export-RegistryKeyOrPlaceholder -NativeKey $vulkan64Native -ProviderKey $script:Vulkan64Key -Destination (Join-Path $backupDirectory 'vulkan-64.reg')
    Export-RegistryKeyOrPlaceholder -NativeKey $vulkan32Native -ProviderKey $script:Vulkan32Key -Destination (Join-Path $backupDirectory 'vulkan-32.reg')

    $backupManifest = [ordered]@{
        SchemaVersion             = 1
        AmdDisplayKeyNative       = $snapshot.AmdDisplayKeyNative
        AmdDisplayKeyProvider     = $snapshot.AmdDisplayKeyPath
        OpenGL64PropertyExisted   = $snapshot.OpenGL64PropertyExisted
        OpenGL32PropertyExisted   = $snapshot.OpenGL32PropertyExisted
        Vulkan64KeyExisted        = $snapshot.Vulkan64KeyExisted
        Vulkan32KeyExisted        = $snapshot.Vulkan32KeyExisted
        RegisteredManifest64      = $snapshot.Manifest64Path
        RegisteredManifest32      = $snapshot.Manifest32Path
    }
    $manifestJson = $backupManifest | ConvertTo-Json -Depth 3
    [IO.File]::WriteAllText((Join-Path $backupDirectory 'backup-manifest.json'), $manifestJson, (New-Object Text.UTF8Encoding($false)))

    if ($snapshot.StaleNvidiaCoInstaller) {
        if (@($cleanupPlan.RemainingEntries).Count -eq 0) {
            Remove-ItemProperty -LiteralPath $script:CoInstallerKey -Name $script:DisplayClassGuid
        }
        else {
            New-ItemProperty -LiteralPath $script:CoInstallerKey -Name $script:DisplayClassGuid -PropertyType MultiString -Value @($cleanupPlan.RemainingEntries) -Force | Out-Null
        }
    }

    New-ItemProperty -LiteralPath $snapshot.AmdDisplayKeyPath -Name 'OpenGLVendorName' -PropertyType MultiString -Value @($openGlFiles.OpenGL64, $openGlFiles.OpenGL64) -Force | Out-Null
    New-ItemProperty -LiteralPath $snapshot.AmdDisplayKeyPath -Name 'OpenGLVendorNameWow' -PropertyType MultiString -Value @($openGlFiles.OpenGL32, $openGlFiles.OpenGL32) -Force | Out-Null

    New-Item -Path $script:Vulkan64Key -Force | Out-Null
    New-Item -Path $script:Vulkan32Key -Force | Out-Null
    New-ItemProperty -LiteralPath $script:Vulkan64Key -Name $snapshot.Manifest64Path -PropertyType DWord -Value 0 -Force | Out-Null
    New-ItemProperty -LiteralPath $script:Vulkan32Key -Name $snapshot.Manifest32Path -PropertyType DWord -Value 0 -Force | Out-Null

    & "$env:SystemRoot\System32\pnputil.exe" /scan-devices | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw 'The Plug and Play device scan failed.'
    }

    $after = Get-AmdRegistrationSnapshot
    if ($after.StaleNvidiaCoInstaller) {
        throw 'Post-repair verification found the stale NVIDIA co-installer entry.'
    }
    if (-not $after.Health.Healthy) {
        throw "Post-repair registration verification failed: $($after.Health.Problems -join ' ')"
    }

    Write-Output 'REPAIR_OK'
    Write-Output "BackupDirectory=$backupDirectory"
}
catch {
    Write-Warning "Repair did not complete. Registry backups are available at: $backupDirectory"
    throw
}
