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

Write-Host "Configuracion instalada. Backup: $backup" -ForegroundColor Green
Write-Host "Reiniciar: komorebic stop --whkd --masir; komorebic start --whkd --masir; yasbc reload"
