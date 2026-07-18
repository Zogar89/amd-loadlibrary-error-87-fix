[CmdletBinding()]
param(
    [Parameter(Mandatory = $true)]
    [string]$BackupDirectory,

    [switch]$Apply
)

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version 2.0

function Assert-RunningAsAdministrator {
    $identity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $principal = New-Object Security.Principal.WindowsPrincipal($identity)
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
        throw 'Apply mode requires an elevated Windows PowerShell session.'
    }
}

function Import-RegistryBackup {
    param([string]$Path)

    & "$env:SystemRoot\System32\reg.exe" import $Path | Out-Null
    if ($LASTEXITCODE -ne 0) {
        throw "Registry import failed for $([IO.Path]::GetFileName($Path))."
    }
}

function Assert-AmdManifestPath {
    param(
        [string]$Path,
        [string]$ExpectedName
    )

    $driverStore = [IO.Path]::GetFullPath((Join-Path $env:SystemRoot 'System32\DriverStore\FileRepository')).TrimEnd('\')
    $resolved = [IO.Path]::GetFullPath($Path)
    if (-not $resolved.StartsWith($driverStore + '\', [StringComparison]::OrdinalIgnoreCase) -or
        [IO.Path]::GetFileName($resolved) -ine $ExpectedName) {
        throw "The backup manifest contains an unsafe $ExpectedName path."
    }
}

$tmpRoot = [IO.Path]::GetFullPath('C:\tmp').TrimEnd('\')
$resolvedBackup = [IO.Path]::GetFullPath($BackupDirectory).TrimEnd('\')
$backupParent = Split-Path -Parent $resolvedBackup
$backupLeaf = Split-Path -Leaf $resolvedBackup
if ($backupParent -ine $tmpRoot -or $backupLeaf -notlike 'amd-registration-backup-*') {
    throw 'BackupDirectory must be a timestamped amd-registration-backup-* directory directly under C:\tmp.'
}
if (-not (Test-Path -LiteralPath $resolvedBackup -PathType Container)) {
    throw 'The backup directory does not exist.'
}

$requiredFiles = @(
    'co-device-installers.reg',
    'display-class.reg',
    'vulkan-64.reg',
    'vulkan-32.reg',
    'backup-manifest.json'
)
foreach ($fileName in $requiredFiles) {
    if (-not (Test-Path -LiteralPath (Join-Path $resolvedBackup $fileName) -PathType Leaf)) {
        throw "Required backup file is missing: $fileName"
    }
}

$manifest = Get-Content -LiteralPath (Join-Path $resolvedBackup 'backup-manifest.json') -Raw | ConvertFrom-Json
if ([int]$manifest.SchemaVersion -ne 1) {
    throw 'Unsupported backup manifest schema.'
}
if ([string]$manifest.AmdDisplayKeyNative -notmatch '^HKLM\\SYSTEM\\CurrentControlSet\\Control\\Class\\\{4d36e968-e325-11ce-bfc1-08002be10318\}\\\d{4}$') {
    throw 'The backup manifest contains an unsafe display-class key.'
}
Assert-AmdManifestPath -Path ([string]$manifest.RegisteredManifest64) -ExpectedName 'amd-vulkan64.json'
Assert-AmdManifestPath -Path ([string]$manifest.RegisteredManifest32) -ExpectedName 'amd-vulkan32.json'

$displayProviderKey = 'Registry::HKEY_LOCAL_MACHINE\' + ([string]$manifest.AmdDisplayKeyNative).Substring(5)
$vulkan64Key = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\Khronos\Vulkan\Drivers'
$vulkan32Key = 'Registry::HKEY_LOCAL_MACHINE\SOFTWARE\WOW6432Node\Khronos\Vulkan\Drivers'

Write-Output 'AMD registration rollback plan'
Write-Output "Mode: $(if ($Apply) { 'APPLY' } else { 'PREVIEW (no changes)' })"
Write-Output 'Validated backup files: co-installer, display class, Vulkan 64-bit, Vulkan 32-bit, and manifest'
Write-Output 'Rollback will remove only registrations added by the repair before importing the saved registry state.'

if (-not $Apply) {
    Write-Output 'ROLLBACK_PREVIEW_OK'
    exit 0
}

Assert-RunningAsAdministrator

if (-not [bool]$manifest.OpenGL64PropertyExisted) {
    Remove-ItemProperty -LiteralPath $displayProviderKey -Name 'OpenGLVendorName' -ErrorAction SilentlyContinue
}
if (-not [bool]$manifest.OpenGL32PropertyExisted) {
    Remove-ItemProperty -LiteralPath $displayProviderKey -Name 'OpenGLVendorNameWow' -ErrorAction SilentlyContinue
}

Remove-ItemProperty -LiteralPath $vulkan64Key -Name ([string]$manifest.RegisteredManifest64) -ErrorAction SilentlyContinue
Remove-ItemProperty -LiteralPath $vulkan32Key -Name ([string]$manifest.RegisteredManifest32) -ErrorAction SilentlyContinue

Import-RegistryBackup -Path (Join-Path $resolvedBackup 'co-device-installers.reg')
Import-RegistryBackup -Path (Join-Path $resolvedBackup 'display-class.reg')
if ([bool]$manifest.Vulkan64KeyExisted) {
    Import-RegistryBackup -Path (Join-Path $resolvedBackup 'vulkan-64.reg')
}
if ([bool]$manifest.Vulkan32KeyExisted) {
    Import-RegistryBackup -Path (Join-Path $resolvedBackup 'vulkan-32.reg')
}

Write-Output 'ROLLBACK_OK'
