$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backup = Join-Path $env:USERPROFILE ('.config\backups\windows-settings-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $backup | Out-Null

function Install-ConfigFile($source, $dest) {
  if (Test-Path $dest) { Copy-Item $dest $backup -Force }
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
  Copy-Item (Join-Path $root $source) $dest -Force
}

# komorebi nightly: trae el slide entre workspaces que usa komorebi.json (la 0.1.41 no lo conoce)
$startKomorebi = Join-Path $root 'scripts\start-komorebi.ps1'
& $startKomorebi -Install

# Arranque automatico de komorebi con esa version
$lnk = Join-Path ([Environment]::GetFolderPath('Startup')) 'komorebi.lnk'
if (Test-Path $lnk) { Copy-Item $lnk $backup -Force }
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut($lnk)
$shortcut.TargetPath = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$shortcut.Arguments = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$startKomorebi`""
$shortcut.WindowStyle = 7
$shortcut.Save()

Install-ConfigFile 'komorebi.json'     (Join-Path $env:USERPROFILE 'komorebi.json')
Install-ConfigFile 'applications.json' (Join-Path $env:USERPROFILE 'applications.json')
Install-ConfigFile 'whkdrc'            (Join-Path $env:USERPROFILE '.config\whkdrc')
Install-ConfigFile 'yasb\config.yaml'  (Join-Path $env:USERPROFILE '.config\yasb\config.yaml')
Install-ConfigFile 'yasb\styles.css'   (Join-Path $env:USERPROFILE '.config\yasb\styles.css')

# --- Terminal: pokefetch (pokemon + fastfetch al abrir Windows PowerShell) ---
Install-ConfigFile 'terminal\pokefetch.ps1'   (Join-Path $env:USERPROFILE '.local\bin\pokefetch.ps1')
Install-ConfigFile 'terminal\fastfetch.jsonc' (Join-Path $env:USERPROFILE '.config\fastfetch\config.jsonc')
Install-ConfigFile 'terminal\Microsoft.PowerShell_profile.ps1' (Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'WindowsPowerShell\Microsoft.PowerShell_profile.ps1')

# Sin esto Windows no carga el perfil (la politica por defecto es Restricted)
if ((Get-ExecutionPolicy -Scope CurrentUser) -in 'Undefined', 'Restricted') {
  # Si install.ps1 corre con -ExecutionPolicy Bypass, avisa que el scope Process la pisa: se aplica igual
  try { Set-ExecutionPolicy -Scope CurrentUser RemoteSigned -Force } catch [System.Security.SecurityException] { }
}

# Arte de los pokemon (solo texto ANSI, no se ejecuta nada)
$art = Join-Path $env:USERPROFILE '.local\share\pokemon-colorscripts'
if (-not (Test-Path $art)) {
  git clone --depth 1 --quiet https://gitlab.com/phoneybadger/pokemon-colorscripts.git $art
}

# Windows Terminal: fuente Nerd Font en todos los perfiles (iconos de fastfetch)
$wt = Join-Path $env:LOCALAPPDATA 'Packages\Microsoft.WindowsTerminal_8wekyb3d8bbwe\LocalState\settings.json'
if (Test-Path $wt) {
  Copy-Item $wt $backup -Force
  $cfg = Get-Content $wt -Raw | ConvertFrom-Json
  $defaults = $cfg.profiles.defaults
  if (-not $defaults.font) { $defaults | Add-Member -NotePropertyName font -NotePropertyValue ([pscustomobject]@{}) }
  $defaults.font | Add-Member -NotePropertyName face -NotePropertyValue 'JetBrainsMono NF' -Force
  [IO.File]::WriteAllText($wt, ($cfg | ConvertTo-Json -Depth 32))
}

# --- Atajos con Win (Super) ---
# Snap apagado: libera Win+flechas para komorebi (SPI_SETWINARRANGING lo aplica sin cerrar sesion)
Set-ItemProperty 'HKCU:\Control Panel\Desktop' WindowArrangementActive '0'
Add-Type -Namespace WindowsSettings -Name Native -MemberDefinition '[DllImport("user32.dll")] public static extern bool SystemParametersInfo(uint a, uint b, System.IntPtr c, uint d);'
[WindowsSettings.Native]::SystemParametersInfo(0x0083, 0, [IntPtr]::Zero, 3) | Out-Null

# NoWinKeys apaga los atajos Win+tecla de Explorer. La clave Policies solo se escribe como administrador
# (con la misma cuenta: un admin distinto la escribiria en su propio HKCU).
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
if ($isAdmin) {
  $policies = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Policies\Explorer'
  if (-not (Test-Path $policies)) { New-Item -Path $policies -Force | Out-Null }
  New-ItemProperty -Path $policies -Name NoWinKeys -Value 1 -PropertyType DWord -Force | Out-Null
} else {
  Write-Warning 'NoWinKeys no aplicado: correr install.ps1 como administrador para apagar los atajos Win de Explorer'
}

# Flow Launcher: su atajo propio es Alt+Space y abre al instante. Windows reserva Win+Space y Flow no puede
# registrarlo: whkd lo toma de respaldo, relanzando Flow (tarda ~1,4 s).
# Se cierra forzado: al cerrarse normal, Flow guarda encima la config que tiene en memoria.
$flow = Join-Path $env:APPDATA 'FlowLauncher\Settings\Settings.json'
if (Test-Path $flow) {
  $flowRunning = [bool](Get-Process Flow.Launcher -ErrorAction SilentlyContinue)
  if ($flowRunning) { Stop-Process -Name Flow.Launcher -Force; Start-Sleep -Seconds 2 }
  Copy-Item $flow $backup -Force
  $text = [regex]::Replace([IO.File]::ReadAllText($flow), '"Hotkey":\s*"[^"]*"', '"Hotkey": "Alt + Space"')
  [IO.File]::WriteAllText($flow, $text, (New-Object Text.UTF8Encoding $false))
  if ($flowRunning) { Start-Process (Join-Path $env:LOCALAPPDATA 'FlowLauncher\Flow.Launcher.exe') }
}

# Zona horaria: Buenos Aires
Set-TimeZone -Id 'Argentina Standard Time'

Write-Host "Configuracion instalada. Backup: $backup" -ForegroundColor Green
Write-Host "Reiniciar: komorebic stop --whkd --masir; .\scripts\start-komorebi.ps1; yasbc reload"
if ($isAdmin) { Write-Host "NoWinKeys aplicado: reiniciar Explorer (taskkill /f /im explorer.exe; start explorer)" }
