$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $MyInvocation.MyCommand.Path
$backup = Join-Path $env:USERPROFILE ('.config\komorebi-backup-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
New-Item -ItemType Directory -Force -Path $backup | Out-Null
foreach ($target in @('komorebi.json','komorebi.bar.json','komorebi.bar.1.json')) {
  $dest = Join-Path $env:USERPROFILE $target
  if (Test-Path $dest) { Copy-Item $dest $backup }
  Copy-Item (Join-Path $root $target) $dest -Force
}
$whkdDest = Join-Path $env:USERPROFILE '.config\whkdrc'
if (Test-Path $whkdDest) { Copy-Item $whkdDest $backup }
Copy-Item (Join-Path $root 'whkdrc') $whkdDest -Force
Write-Host "Configuración instalada. Backup: $backup" -ForegroundColor Green