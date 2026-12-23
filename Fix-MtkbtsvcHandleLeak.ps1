<#
.SYNOPSIS
    Stops the event handle leak in MediaTek's Bluetooth service, MTKBTSVC.
.DESCRIPTION
    Check      Default. Compares version and SHA-256 with the supported file, shows the handle count. Changes nothing.
               Exit code 1 means: this file is not supported.
    Build      Writes the patched file to -OutputFolder. Does not touch the service.
    Install    Puts a patched copy in Program Files, points the service at it and marks the service description.
               The original file stays as it is.
    Uninstall  Restores the original path and description.
#>
param(
    [ValidateSet('Check', 'Build', 'Install', 'Uninstall')][string]$Action = 'Check',
    [string]$OutputFolder = '.\patched'
)

# Each edit: file offset, bytes that must be there, bytes to write. The README explains every one.
$Services = @(
    @{
        Name = 'MTKBTSVC'; File = 'mtkbtsvc.exe'; FileVersion = '1.0.0.2'; CopyFolder = $false
        Before = '75D6F6BD28C23137B5D960DEF5578069578526344A351118639D4DE377FE5C75'
        After  = 'A064293E610D6F781334FFC25F8882B59D91430CD86D45785534BAD20C7EB3A0'
        Edits = @(
            , @(0x00097C, '0F 48 89 74 24 20 FF', '47 18 E9 87 00 00 00')
        )
    }
)

$Version = '0.1.0'
$Source = 'https://github.com/logunovFGP/mtkbtsvc-handle-leak-fix'
$InstallRoot = Join-Path $env:ProgramFiles 'MtkbtsvcHandleLeakFix'

$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

function Get-ServiceCommand($Name) {
    $service = Get-CimInstance Win32_Service -Filter "Name='$Name'"
    if (-not $service) { throw "Service $Name does not exist on this computer. Nothing was changed." }
    $service.PathName
}

function Set-ServiceCommand($Name, $Command) {
    $result = Get-CimInstance Win32_Service -Filter "Name='$Name'" | Invoke-CimMethod -MethodName Change -Arguments @{ PathName = $Command }
    if ($result.ReturnValue -ne 0) { throw "Windows refused to change the path of $Name (code $($result.ReturnValue))." }
}

function Get-ServiceDescription($Name) {
    (Get-Item "HKLM:\SYSTEM\CurrentControlSet\Services\$Name").GetValue('Description', $null, 'DoNotExpandEnvironmentNames')
}

function Set-ServiceDescription($Name, $Text) {
    $key = "HKLM:\SYSTEM\CurrentControlSet\Services\$Name"
    if ($null -eq $Text) { Remove-ItemProperty $key -Name Description -ErrorAction SilentlyContinue }
    else { Set-ItemProperty $key -Name Description -Value $Text }
}

function Get-ServiceHandleCount($Name) {
    $processId = (Get-CimInstance Win32_Service -Filter "Name='$Name'").ProcessId
    if ($processId) { (Get-Process -Id $processId).HandleCount } else { 'not running' }
}

function Restart-AndConfirm($Name) {
    Restart-Service $Name -Force
    Start-Sleep -Seconds 3
    if ((Get-Service $Name).Status -ne 'Running') { throw "$Name did not stay running." }
}

function Get-Sha256([byte[]]$Bytes) {
    $sha = [Security.Cryptography.SHA256]::Create()
    try { [BitConverter]::ToString($sha.ComputeHash($Bytes)).Replace('-', '') } finally { $sha.Dispose() }
}

function ConvertFrom-Hex($Text) { , [byte[]]($Text -split ' ' | ForEach-Object { [Convert]::ToByte($_, 16) }) }

# The only way to a patched file. Refuses any file except the exact one the patch was written for.
function Get-PatchedBytes($Service, $Path) {
    $bytes = [IO.File]::ReadAllBytes($Path)
    $hash = Get-Sha256 $bytes
    if ($hash -ne $Service.Before) {
        throw "NOT SUPPORTED: $Path has SHA-256 $hash, this patch is only for $($Service.Before) (version $($Service.FileVersion)). Nothing was changed."
    }
    foreach ($edit in $Service.Edits) {
        $offset, $old, $new = $edit[0], (ConvertFrom-Hex $edit[1]), (ConvertFrom-Hex $edit[2])
        for ($i = 0; $i -lt $old.Length; $i++) {
            if ($bytes[$offset + $i] -ne $old[$i]) { throw ('Unexpected byte at 0x{0:X}.' -f ($offset + $i)) }
            $bytes[$offset + $i] = $new[$i]
        }
    }
    if ((Get-Sha256 $bytes) -ne $Service.After) { throw "The patched copy of $Path has a wrong checksum. Nothing was changed." }
    , $bytes
}

function Get-Report($Service) {
    $path = (Get-ServiceCommand $Service.Name).Trim('"')
    $hash = Get-Sha256 ([IO.File]::ReadAllBytes($path))
    $verdict = switch ($hash) {
        $Service.Before { 'SUPPORTED, not patched' }
        $Service.After { 'PATCHED' }
        default { 'NOT SUPPORTED, do not patch' }
    }
    [pscustomobject]@{
        Service = $Service.Name; Verdict = $verdict; Handles = Get-ServiceHandleCount $Service.Name; Path = $path
        FileVersion = (Get-Item $path).VersionInfo.FileVersion; ExpectedVersion = $Service.FileVersion
        Sha256 = $hash; ExpectedSha256 = $Service.Before; PatchedSha256 = $Service.After
        Signature = (Get-AuthenticodeSignature $path).Status; Description = Get-ServiceDescription $Service.Name
    }
}

function Install-Patch($Service) {
    $command = Get-ServiceCommand $Service.Name
    $original = $command.Trim('"')
    $folder = Join-Path $InstallRoot $Service.Name
    $target = Join-Path $folder $Service.File
    if ($original -eq $target) { Write-Host "$($Service.Name): already installed."; return }
    $bytes = Get-PatchedBytes $Service $original
    $description = Get-ServiceDescription $Service.Name

    New-Item -ItemType Directory -Force $folder | Out-Null
    if ($Service.CopyFolder) { Copy-Item (Join-Path (Split-Path $original) '*') $folder -Recurse -Force }
    [IO.File]::WriteAllBytes($target, $bytes)
    [pscustomobject]@{
        Patch = $Source; PatchVersion = $Version; Service = $Service.Name; FileVersion = $Service.FileVersion
        OriginalSha256 = $Service.Before; PatchedSha256 = $Service.After
        OriginalCommand = $command; OriginalDescription = $description
    } | ConvertTo-Json | Set-Content (Join-Path $folder 'patch-info.json') -Encoding UTF8
    try {
        # The quotes matter: an unquoted path with spaces lets another program start in the service's place.
        Set-ServiceCommand $Service.Name "`"$target`""
        Set-ServiceDescription $Service.Name "PATCHED, not the vendor's original file: handle leak fix v$Version. Source and rollback: $Source"
        Restart-AndConfirm $Service.Name
    } catch {
        Set-ServiceCommand $Service.Name $command
        Set-ServiceDescription $Service.Name $description
        Start-Service $Service.Name -ErrorAction Continue
        throw
    }
    Write-Host "$($Service.Name): now runs the patched copy, $target"
}

function Uninstall-Patch($Service) {
    $folder = Join-Path $InstallRoot $Service.Name
    $record = Join-Path $folder 'patch-info.json'
    if (-not (Test-Path $record)) { Write-Host "$($Service.Name): not installed."; return }
    $info = Get-Content $record -Raw -Encoding UTF8 | ConvertFrom-Json
    if (-not (Test-Path $info.OriginalCommand.Trim('"'))) { throw "The original file is gone: $($info.OriginalCommand). Reinstall the vendor's driver." }
    Set-ServiceCommand $Service.Name $info.OriginalCommand
    Set-ServiceDescription $Service.Name $info.OriginalDescription
    Restart-AndConfirm $Service.Name
    Write-Host "$($Service.Name): original restored. You can delete $folder."
}

if ($Action -in 'Install', 'Uninstall') {
    $principal = [Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()
    if (-not $principal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) { throw "$Action needs an elevated PowerShell window." }
}

switch ($Action) {
    'Check' {
        $reports = @($Services | ForEach-Object { Get-Report $_ })
        $reports
        if ($reports.Verdict -like 'NOT*') { exit 1 }
    }
    'Build' {
        New-Item -ItemType Directory -Force $OutputFolder | Out-Null
        foreach ($service in $Services) {
            $file = Join-Path (Resolve-Path $OutputFolder) $service.File
            [IO.File]::WriteAllBytes($file, (Get-PatchedBytes $service (Get-ServiceCommand $service.Name).Trim('"')))
            Write-Host "Written: $file"
        }
    }
    'Install' {
        # Check every file before the first change, so an unsupported one stops everything.
        foreach ($service in $Services) {
            $path = (Get-ServiceCommand $service.Name).Trim('"')
            if ((Get-Sha256 ([IO.File]::ReadAllBytes($path))) -ne $service.After) { Get-PatchedBytes $service $path | Out-Null }
        }
        $Services | ForEach-Object { Install-Patch $_ }
    }
    'Uninstall' { $Services | ForEach-Object { Uninstall-Patch $_ } }
}
