$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backup = Join-Path $env:USERPROFILE ('.config\backups\windows-settings-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $backup | Out-Null

function Install-ConfigFile($source, $dest) {
  if (Test-Path $dest) { Copy-Item $dest $backup -Force }
  New-Item -ItemType Directory -Force -Path (Split-Path -Parent $dest) | Out-Null
  Copy-Item (Join-Path $root $source) $dest -Force
}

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

Write-Host "Configuracion instalada. Backup: $backup" -ForegroundColor Green
Write-Host "Reiniciar: komorebic stop --whkd --masir; komorebic start --whkd --masir; yasbc reload"
