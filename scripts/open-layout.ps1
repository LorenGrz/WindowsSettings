<#
  Win+Shift+H: abre mis apps de siempre, cada una en su monitor y workspace.

  Si una app ya esta abierta no abre otra: la lleva a su lugar. Sin el Samsung,
  sus apps van a la notebook, al mismo numero de workspace. Si komorebi no
  responde, no hace nada.

  La lista es fija: si cambia el setup, se edita $layout.
  -SelfTest corre los asserts de busqueda de ventana, de monitor y de regla.
#>
param([switch]$SelfTest)

$ErrorActionPreference = 'Continue'
# komorebic escribe UTF-8 y la consola del atajo arranca en IBM437: sin esto un titulo con punto medio o acentos no coincide
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$notebook = 'BOE0B14'
$samsung = 'SAM7705'

# Workspace en base 0 (el 0 es el "1" de la barra). Match: exe exacto, texto que contiene el titulo,
# o Spare: cualquier ventana de ese exe que no sea de otra entrada por titulo.
$layout = @(
  @{ Device = $notebook; Workspace = 0; Exe = 'Slack.exe';          Launch = { Start-Process slack: } }
  @{ Device = $notebook; Workspace = 1; Exe = 'WhatsApp.Root.exe';  Launch = { Start-Process whatsapp: } }
  @{ Device = $notebook; Workspace = 1; Exe = 'Spotify.exe';        Launch = { Start-Process spotify: } }
  @{ Device = $samsung;  Workspace = 0; Title = 'Jira';
     Launch = { Start-Process chrome '--new-window https://reinoceramicos.atlassian.net/jira/software/projects/CX/boards/402/backlog' } }
  @{ Device = $samsung;  Workspace = 1; Title = 'cx-reino-backend';
     Launch = { Start-Process chrome '--new-window https://github.com/reinoceramicos/cx-reino-backend/pulls' } }
  @{ Device = $samsung;  Workspace = 1; Title = 'cx-reino-frontend';
     Launch = { Start-Process chrome '--new-window https://github.com/reinoceramicos/cx-reino-frontend/pulls' } }
  @{ Device = $samsung;  Workspace = 2; Spare = 'chrome.exe';
     Launch = { Start-Process chrome '--new-window' } }
  @{ Device = $notebook; Workspace = 2; Exe = 'Orca.exe';
     Launch = { Start-Process "$env:LOCALAPPDATA\Programs\orca\Orca.exe" } }
  @{ Device = $samsung;  Workspace = 9; Exe = 'Docker Desktop.exe';
     Launch = { Start-Process "$env:LOCALAPPDATA\Programs\DockerDesktop\Docker Desktop.exe" } }
)

function Get-State {
  $json = komorebic state 2>$null
  if ($LASTEXITCODE -ne 0 -or -not $json) { return $null }
  try { return ($json | Out-String | ConvertFrom-Json) } catch { return $null }
}

# Todas las ventanas gestionadas, en cualquier monitor y workspace
function Get-StateWindows($state) {
  foreach ($m in $state.monitors.elements) {
    foreach ($ws in $m.workspaces.elements) {
      foreach ($c in $ws.containers.elements) { foreach ($w in $c.windows.elements) { $w } }
      foreach ($w in $ws.floating_windows.elements) { $w }
      if ($ws.monocle_container) { foreach ($w in $ws.monocle_container.windows.elements) { $w } }
      if ($ws.maximized_window) { $ws.maximized_window }
    }
  }
}

function Find-Window($windows, $entry) {
  foreach ($w in $windows) {
    if ($entry.Exe -and $w.exe -eq $entry.Exe) { return $w }
    if ($entry.Title -and $w.title -and $w.title.Contains($entry.Title)) { return $w }
    if ($entry.Spare -and $w.exe -eq $entry.Spare -and -not (Test-Claimed $w)) { return $w }
  }
  return $null
}

# La ventana es de alguna entrada por titulo (Jira, PRs): un Spare no la toma
function Test-Claimed($w) {
  foreach ($e in $layout) { if ($e.Title -and $w.title -and $w.title.Contains($e.Title)) { return $true } }
  return $false
}

# Indice de komorebi del monitor de la entrada; si no esta conectado, la notebook
function Get-MonitorIndex($state, [string]$device) {
  $fallback = 0
  $i = 0
  foreach ($m in $state.monitors.elements) {
    if ($m.device -eq $device) { return $i }
    if ($m.device -eq $notebook) { $fallback = $i }
    $i++
  }
  return $fallback
}

# Regla temporal: por exe cuando la entrada lo tiene (el titulo de Spotify cambia con cada tema);
# las de Chrome, por titulo exacto, porque comparten exe
function Get-RuleTarget($entry, $w) {
  if ($entry.Exe) { return 'exe', $w.exe }
  return 'title', $w.title
}

if ($SelfTest) {
  $windows = @(
    [pscustomobject]@{ exe = 'chrome.exe'; title = 'Pull requests · reinoceramicos/cx-reino-backend - Google Chrome' },
    [pscustomobject]@{ exe = 'Slack.exe'; title = 'jacqui (DM) - Slack' })
  if ((Find-Window $windows @{ Exe = 'Slack.exe' }).exe -ne 'Slack.exe') { throw 'no encontro por exe' }
  if (-not (Find-Window $windows @{ Title = 'cx-reino-backend' })) { throw 'no encontro por titulo' }
  if (Find-Window $windows @{ Title = 'cx-reino-frontend' }) { throw 'encontro una ventana que no existe' }
  if (Find-Window $windows @{ Spare = 'chrome.exe' }) { throw 'Spare tomo la ventana de PRs' }
  $spare = [pscustomobject]@{ exe = 'chrome.exe'; title = 'New Tab - Google Chrome' }
  if ((Find-Window ($windows + $spare) @{ Spare = 'chrome.exe' }) -ne $spare) { throw 'Spare no encontro el Chrome libre' }
  $both = [pscustomobject]@{ monitors = @{ elements = @(@{ device = $notebook }, @{ device = $samsung }) } }
  $only = [pscustomobject]@{ monitors = @{ elements = @(@{ device = $notebook }) } }
  if ((Get-MonitorIndex $both $samsung) -ne 1) { throw 'monitor del Samsung mal' }
  if ((Get-MonitorIndex $only $samsung) -ne 0) { throw 'sin Samsung no cae en la notebook' }
  if ((Get-RuleTarget @{ Exe = 'Slack.exe' } $windows[1]) -join '|' -ne 'exe|Slack.exe') { throw 'regla por exe mal' }
  if ((Get-RuleTarget @{ Title = 'cx-reino-backend' } $windows[0]) -join '|' -ne "title|$($windows[0].title)") { throw 'regla por titulo mal' }
  Write-Host 'SelfTest OK'
  exit 0
}

$state = Get-State
if (-not $state) { exit 0 }

$windows = @(Get-StateWindows $state)
foreach ($entry in $layout) {
  if (-not (Find-Window $windows $entry)) { & $entry.Launch }
}

# Esperar a que komorebi tome las que se abrieron (hasta 30 s)
for ($i = 0; $i -lt 30; $i++) {
  $state = Get-State
  $windows = @(Get-StateWindows $state)
  if (-not ($layout | Where-Object { -not (Find-Window $windows $_) })) { break }
  Start-Sleep -Seconds 1
}
Start-Sleep -Seconds 2   # que los titulos de Chrome terminen de cargar
$state = Get-State
$windows = @(Get-StateWindows $state)

foreach ($entry in $layout) {
  $w = Find-Window $windows $entry
  if (-not $w) { continue }   # no aparecio a tiempo: queda donde la puso komorebi
  $kind, $id = Get-RuleTarget $entry $w
  komorebic workspace-rule $kind $id (Get-MonitorIndex $state $entry.Device) $entry.Workspace *>$null
}
komorebic enforce-workspace-rules *>$null
# komorebi.json no define reglas propias: borrar todas solo borra las temporales
komorebic clear-all-workspace-rules *>$null
