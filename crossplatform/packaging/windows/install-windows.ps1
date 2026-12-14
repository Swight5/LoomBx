# LoomBx 1.0.0 — Windows Local Installer (No Admin Required)
# Installs LoomBx.exe to %LOCALAPPDATA%\LoomBx and creates Start Menu, Desktop, and Explorer SendTo shortcuts.

$ErrorActionPreference = "Stop"
$ScriptDir = Split-Path -Parent $MyInvocation.MyCommand.Path
$InstallDir = Join-Path $env:LOCALAPPDATA "LoomBx"

Write-Host "==> Installing LoomBx (100% Local) to $InstallDir ..." -ForegroundColor Cyan
New-Item -ItemType Directory -Force -Path $InstallDir | Out-Null
Copy-Item -Force (Join-Path $ScriptDir "LoomBx.exe") (Join-Path $InstallDir "LoomBx.exe")
if (Test-Path (Join-Path $ScriptDir "LoomBx.ico")) {
    Copy-Item -Force (Join-Path $ScriptDir "LoomBx.ico") (Join-Path $InstallDir "LoomBx.ico")
}

$ExePath = Join-Path $InstallDir "LoomBx.exe"
$IconPath = Join-Path $InstallDir "LoomBx.ico"
$WshShell = New-Object -ComObject WScript.Shell

# Start Menu Shortcut
$StartMenu = Join-Path $env:APPDATA "Microsoft\Windows\Start Menu\Programs\LoomBx.lnk"
$sc = $WshShell.CreateShortcut($StartMenu)
$sc.TargetPath = $ExePath
$sc.WorkingDirectory = $InstallDir
if (Test-Path $IconPath) { $sc.IconLocation = $IconPath }
$sc.Description = "LoomBx — Local Radial Utility & Dynamic Desktop Suite"
$sc.Save()

# Desktop Shortcut
$DesktopLink = Join-Path ([Environment]::GetFolderPath("Desktop")) "LoomBx.lnk"
$dsc = $WshShell.CreateShortcut($DesktopLink)
$dsc.TargetPath = $ExePath
$dsc.WorkingDirectory = $InstallDir
if (Test-Path $IconPath) { $dsc.IconLocation = $IconPath }
$dsc.Description = "LoomBx — Local Radial Utility & Dynamic Desktop Suite"
$dsc.Save()

# Explorer "Send To" Shortcut
$SendToLink = Join-Path $env:APPDATA "Microsoft\Windows\SendTo\LoomBx.lnk"
$stsc = $WshShell.CreateShortcut($SendToLink)
$stsc.TargetPath = $ExePath
$stsc.WorkingDirectory = $InstallDir
if (Test-Path $IconPath) { $stsc.IconLocation = $IconPath }
$stsc.Save()

Write-Host "==> LoomBx installed successfully! Launch it from your Start Menu or Desktop." -ForegroundColor Green
