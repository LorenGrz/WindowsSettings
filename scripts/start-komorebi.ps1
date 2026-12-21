<#
  Arranca komorebi (con whkd y masir) usando el nightly si esta instalado.

  El slide entre workspaces solo existe en el nightly: la 0.1.41 no conoce la
  animacion `workspace` de komorebi.json. El nightly vive en
  %LOCALAPPDATA%\komorebi-nightly\bin y va primero en el PATH, que heredan komorebi
  y whkd: asi los atajos usan el komorebic de la misma version.

  -Install baja el nightly oficial y verifica su checksum (no pisa uno ya instalado).
#>
param([switch]$Install)

$ErrorActionPreference = 'Stop'
$nightly = Join-Path $env:LOCALAPPDATA 'komorebi-nightly'
$bin = Join-Path $nightly 'bin'

if ($Install) {
  if (Test-Path (Join-Path $bin 'komorebi.exe')) { Write-Host "komorebi nightly ya instalado: $bin"; exit 0 }
  $ProgressPreference = 'SilentlyContinue'
  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
  $url = 'https://github.com/LGUG2Z/komorebi/releases/download/nightly'
  $name = 'komorebi-nightly-x86_64-pc-windows-msvc.zip'
  New-Item -ItemType Directory -Force -Path $nightly | Out-Null
  $zip = Join-Path $nightly $name
  $sums = Join-Path $nightly 'checksums.txt'
  Invoke-WebRequest "$url/$name" -OutFile $zip -UseBasicParsing
  Invoke-WebRequest "$url/checksums.txt" -OutFile $sums -UseBasicParsing
  $line = Get-Content $sums | Where-Object { $_ -match "\s\*?$([regex]::Escape($name))$" } | Select-Object -First 1
  if (-not $line -or (Get-FileHash $zip -Algorithm SHA256).Hash -ne ($line -split '\s+')[0]) {
    Remove-Item $zip
    throw 'komorebi nightly: el checksum no coincide'
  }
  Expand-Archive $zip $bin -Force
  Write-Host "komorebi nightly instalado: $bin"
  exit 0
}

if (Test-Path (Join-Path $bin 'komorebi.exe')) { $env:PATH = "$bin;$env:PATH" }
komorebic start --whkd --masir
