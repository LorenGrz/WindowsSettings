<#
  Win+Shift+H: abre mis apps de siempre, cada una en su monitor y workspace.

  Si una app ya esta abierta no abre otra: la lleva a su lugar. Sin el Samsung,
  sus apps van a la notebook, al mismo numero de workspace. Si komorebi no
  responde, no hace nada.

  Docker Desktop y OpenVPN quedan minimizados y sin gestionar por komorebi: el ultimo workspace de
  la notebook, donde se los minimiza, queda vacio.

  La lista es fija: si cambia el setup, se edita $layout.
  -SelfTest corre los asserts de busqueda de ventana, de monitor y de regla.
#>
param([switch]$SelfTest)

$ErrorActionPreference = 'Continue'
# komorebic escribe UTF-8 y la consola del atajo arranca en IBM437: sin esto un titulo con punto medio o acentos no coincide
[Console]::OutputEncoding = [Text.Encoding]::UTF8

$notebook = 'BOE0B14'
$samsung = 'SAM7705'

# Workspace en base 0 (el 0 es el "1" de la barra). Match: exe exacto, texto que contiene el titulo
# (con los dos, tienen que coincidir ambos), o Spare: cualquier ventana de ese exe que no sea de otra
# entrada por titulo. WhatsApp, Jira y los PRs son webapps: ventanas de Chrome con --app, sin pestanas.
$layout = @(
  @{ Device = $notebook; Workspace = 0; Exe = 'Slack.exe';          Launch = { Start-Process slack: } }
  @{ Device = $notebook; Workspace = 1; Exe = 'chrome.exe'; Title = 'WhatsApp';
     Launch = { Start-Process chrome '--app=https://web.whatsapp.com/' } }
  @{ Device = $notebook; Workspace = 1; Exe = 'Spotify.exe';        Launch = { Start-Process spotify: } }
  @{ Device = $samsung;  Workspace = 0; Exe = 'chrome.exe'; Title = 'Jira';
     Launch = { Start-Process chrome '--app=https://reinoceramicos.atlassian.net/jira/software/projects/CX/boards/402/backlog' } }
  @{ Device = $samsung;  Workspace = 1; Exe = 'chrome.exe'; Title = 'cx-reino-backend';
     Launch = { Start-Process chrome '--app=https://github.com/reinoceramicos/cx-reino-backend/pulls' } }
  @{ Device = $samsung;  Workspace = 1; Exe = 'chrome.exe'; Title = 'cx-reino-frontend';
     Launch = { Start-Process chrome '--app=https://github.com/reinoceramicos/cx-reino-frontend/pulls' } }
  @{ Device = $samsung;  Workspace = 2; Spare = 'chrome.exe';
     Launch = { Start-Process chrome '--new-window' } }
  @{ Device = $notebook; Workspace = 2; Exe = 'Orca.exe';
     Launch = { Start-Process "$env:LOCALAPPDATA\Programs\orca\Orca.exe" } }
  # Minimize: van al ultimo workspace de la notebook y ahi se minimizan; si el proceso ya corre
  # (minimizada o en la bandeja) no se vuelve a lanzar, porque lanzarla de nuevo la muestra
  @{ Device = $notebook; Workspace = 9; Exe = 'Docker Desktop.exe'; Minimize = $true;
     Launch = { Start-Process "$env:LOCALAPPDATA\Programs\DockerDesktop\Docker Desktop.exe" } }
  @{ Device = $notebook; Workspace = 9; Exe = 'OpenVPNConnect.exe'; Minimize = $true;
     Launch = { Start-Process "$env:ProgramFiles\OpenVPN Connect\OpenVPNConnect.exe" } }
)

function Get-State {
  $json = komorebic state 2>$null
  if ($LASTEXITCODE -ne 0 -or -not $json) { return $null }
  try { return ($json | Out-String | ConvertFrom-Json) } catch { return $null }
}

function Get-WorkspaceWindows($ws) {
  foreach ($c in $ws.containers.elements) { foreach ($w in $c.windows.elements) { $w } }
  foreach ($w in $ws.floating_windows.elements) { $w }
  if ($ws.monocle_container) { foreach ($w in $ws.monocle_container.windows.elements) { $w } }
  if ($ws.maximized_window) { $ws.maximized_window }
}

# Todas las ventanas gestionadas, en cualquier monitor y workspace
function Get-StateWindows($state) {
  foreach ($m in $state.monitors.elements) {
    foreach ($ws in $m.workspaces.elements) { Get-WorkspaceWindows $ws }
  }
}

# La ventana ya esta en el monitor y workspace de su entrada
function Test-Placed($state, $entry, $w) {
  $target = Get-MonitorIndex $state $entry.Device
  $mi = 0
  foreach ($m in $state.monitors.elements) {
    $wi = 0
    foreach ($ws in $m.workspaces.elements) {
      foreach ($x in (Get-WorkspaceWindows $ws)) {
        if ($x.hwnd -eq $w.hwnd) { return ($mi -eq $target -and $wi -eq $entry.Workspace) }
      }
      $wi++
    }
    $mi++
  }
  return $false
}

# Exe y/o titulo de la entrada: con los dos, tienen que coincidir ambos. El titulo, sin mayusculas:
# sin titulo de pagina Chrome titula la ventana app con el dominio (web.whatsapp.com)
function Test-Match($entry, $w) {
  if (-not $entry.Exe -and -not $entry.Title) { return $false }
  if ($entry.Exe -and $w.exe -ne $entry.Exe) { return $false }
  if ($entry.Title -and -not ($w.title -and $w.title.IndexOf($entry.Title, [StringComparison]::OrdinalIgnoreCase) -ge 0)) { return $false }
  return $true
}

function Find-Window($windows, $entry) {
  foreach ($w in $windows) {
    if (Test-Match $entry $w) { return $w }
    if ($entry.Spare -and $w.exe -eq $entry.Spare -and -not (Test-Claimed $w)) { return $w }
  }
  return $null
}

# La ventana es de alguna entrada por titulo (WhatsApp, Jira, PRs): un Spare no la toma
function Test-Claimed($w) {
  foreach ($e in $layout) { if ($e.Title -and (Test-Match $e $w)) { return $true } }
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

# Regla temporal: por titulo exacto cuando la entrada es de Chrome (Title o Spare: comparten exe, y
# una regla por chrome.exe arrastra todas sus ventanas al mismo workspace); si no, por exe (el titulo
# de Spotify cambia con cada tema)
function Get-RuleTarget($entry, $w) {
  if ($entry.Title -or $entry.Spare) { return 'title', $w.title }
  return 'exe', $w.exe
}

# komorebi solo tilea el workspace visible de cada monitor: una ventana mandada a un workspace oculto
# conserva el tamano que traia y salta a su lugar recien al entrar ahi. El plan entra una vez a cada
# workspace tocado (menos el visible) y devuelve cada monitor al suyo; el monitor con foco va ultimo,
# asi el foco termina donde estaba.
function Get-VisitPlan($state, $touched) {
  $focusedMonitor = [int]$state.monitors.focused
  $count = @($state.monitors.elements).Count
  $order = @(0..($count - 1) | Where-Object { $_ -ne $focusedMonitor }) + $focusedMonitor
  $plan = @()
  foreach ($mi in $order) {
    $current = [int]$state.monitors.elements[$mi].workspaces.focused
    $visits = @($touched | Where-Object { $_.Monitor -eq $mi -and $_.Workspace -ne $current } |
      ForEach-Object { [int]$_.Workspace } | Sort-Object -Unique)
    # Sin visitas se saltea, salvo el monitor con foco cuando otro lo saco: hay que devolverselo
    $returnFocus = $mi -eq $focusedMonitor -and $plan.Count -gt 0
    if (-not $visits.Count -and -not $returnFocus) { continue }
    foreach ($wi in $visits) { $plan += [pscustomobject]@{ Monitor = $mi; Workspace = $wi } }
    $plan += [pscustomobject]@{ Monitor = $mi; Workspace = $current }
  }
  $plan
}

function Test-Running($entry) {
  [bool](Get-Process -Name ([IO.Path]::GetFileNameWithoutExtension($entry.Exe)) -ErrorAction SilentlyContinue)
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
  # Spare: por exe la regla arrastraba todas las ventanas de Chrome a su workspace
  if ((Get-RuleTarget @{ Spare = 'chrome.exe' } $spare) -join '|' -ne "title|$($spare.title)") { throw 'regla de Spare por exe: moveria todo Chrome' }
  if (-not (Test-Running @{ Exe = 'powershell.exe' }) -or (Test-Running @{ Exe = 'no-existe-xyz.exe' })) { throw 'Test-Running mal' }
  # Exe + titulo: una terminal que nombra WhatsApp no es la webapp, y la regla va por titulo (no mueve todo Chrome)
  $wa = @{ Exe = 'chrome.exe'; Title = 'WhatsApp' }
  $term = [pscustomobject]@{ exe = 'WindowsTerminal.exe'; title = 'WhatsApp app vs WhatsApp Web' }
  $web = [pscustomobject]@{ exe = 'chrome.exe'; title = '(3) WhatsApp' }
  if (Find-Window @($term) $wa) { throw 'tomo una terminal como WhatsApp' }
  if ((Find-Window @($term, $web) $wa) -ne $web) { throw 'no encontro la webapp de WhatsApp' }
  # Sin titulo de pagina, Chrome titula la ventana app con el dominio
  $domain = [pscustomobject]@{ exe = 'chrome.exe'; title = 'web.whatsapp.com' }
  if ((Find-Window @($domain) $wa) -ne $domain) { throw 'no encontro la webapp titulada con el dominio' }
  if ((Get-RuleTarget $wa $web) -join '|' -ne 'title|(3) WhatsApp') { throw 'regla de webapp por exe: moveria todo Chrome' }
  # Jira en el workspace 0 de la notebook no esta en su lugar; en el 0 del Samsung si
  $jira = @{ Device = $samsung; Workspace = 0; Exe = 'chrome.exe'; Title = 'Jira' }
  $jw = [pscustomobject]@{ hwnd = 42; exe = 'chrome.exe'; title = 'CX - Backlog - Jira' }
  $wsWith = { param($ws) @{ containers = @{ elements = @(@{ windows = @{ elements = $ws } }) } } }
  $onNotebook = [pscustomobject]@{ monitors = @{ elements = @(
    @{ device = $notebook; workspaces = @{ elements = @((& $wsWith @($jw))) } },
    @{ device = $samsung; workspaces = @{ elements = @((& $wsWith @())) } }) } }
  $onSamsung = [pscustomobject]@{ monitors = @{ elements = @(
    @{ device = $notebook; workspaces = @{ elements = @((& $wsWith @())) } },
    @{ device = $samsung; workspaces = @{ elements = @((& $wsWith @($jw))) } }) } }
  if (Test-Placed $onNotebook $jira $jw) { throw 'Jira en la notebook paso por ubicada' }
  if (-not (Test-Placed $onSamsung $jira $jw)) { throw 'Jira en el Samsung no paso por ubicada' }
  # Visitas: el monitor con foco va ultimo y cada monitor vuelve a su workspace; el visible no se visita
  $two = [pscustomobject]@{ monitors = [pscustomobject]@{ focused = 0; elements = @(
    [pscustomobject]@{ workspaces = [pscustomobject]@{ focused = 3 } },
    [pscustomobject]@{ workspaces = [pscustomobject]@{ focused = 0 } }) } }
  $touched = @(
    [pscustomobject]@{ Monitor = 0; Workspace = 2 }, [pscustomobject]@{ Monitor = 1; Workspace = 1 },
    [pscustomobject]@{ Monitor = 0; Workspace = 1 }, [pscustomobject]@{ Monitor = 0; Workspace = 2 },
    [pscustomobject]@{ Monitor = 0; Workspace = 3 })
  $plan = (Get-VisitPlan $two $touched | ForEach-Object { "$($_.Monitor)/$($_.Workspace)" }) -join ' '
  if ($plan -ne '1/1 1/0 0/1 0/2 0/3') { throw "plan de visitas mal: $plan" }
  # Solo el otro monitor tocado: igual termina devolviendo el foco al monitor que lo tenia
  $plan = (Get-VisitPlan $two @([pscustomobject]@{ Monitor = 1; Workspace = 2 }) | ForEach-Object { "$($_.Monitor)/$($_.Workspace)" }) -join ' '
  if ($plan -ne '1/2 1/0 0/3') { throw "plan sin volver al monitor con foco: $plan" }
  if (@(Get-VisitPlan $two @([pscustomobject]@{ Monitor = 0; Workspace = 3 })).Count -ne 0) { throw 'visito el workspace visible' }
  $layout = @($wa)
  if (-not (Test-Claimed $web) -or (Test-Claimed $term)) { throw 'Test-Claimed no exige exe y titulo' }
  Write-Host 'SelfTest OK'
  exit 0
}

$state = Get-State
if (-not $state) { exit 0 }

$windows = @(Get-StateWindows $state)
$touched = @()   # monitor y workspace adonde se mando cada ventana: despues se visitan para tilearlos
# Las que se esperan: todas menos las Minimize que ya corren sin ventana gestionada
$expected = @()
foreach ($entry in $layout) {
  if (-not (Find-Window $windows $entry)) {
    if ($entry.Minimize -and (Test-Running $entry)) { continue }
    & $entry.Launch
  }
  $expected += $entry
}

# Esperar a que komorebi tome las que se abrieron (hasta 30 s)
for ($i = 0; $i -lt 30; $i++) {
  $state = Get-State
  $windows = @(Get-StateWindows $state)
  if (-not ($expected | Where-Object { -not (Find-Window $windows $_) })) { break }
  Start-Sleep -Seconds 1
}
# Ubicar y verificar: la regla de Chrome va por titulo exacto, y si el titulo cambia antes de que
# komorebi la aplique (Jira lo cambia al cargar) la ventana no se mueve. Tambien el Samsung puede no
# estar registrado todavia recien arrancado Windows. Cada pasada relee el estado (titulos y monitores)
# y solo vuelve a ubicar las que no quedaron en su lugar; las que no aparecieron quedan donde estan.
for ($pass = 0; $pass -lt 4; $pass++) {
  Start-Sleep -Seconds 2   # que los titulos de Chrome terminen de cargar y komorebi termine de mover
  $state = Get-State
  if (-not $state) { break }
  $windows = @(Get-StateWindows $state)
  $misplaced = 0
  foreach ($entry in $layout) {
    $w = Find-Window $windows $entry
    if (-not $w -or (Test-Placed $state $entry $w)) { continue }
    $kind, $id = Get-RuleTarget $entry $w
    $monitor = Get-MonitorIndex $state $entry.Device
    komorebic workspace-rule $kind $id $monitor $entry.Workspace *>$null
    $touched += [pscustomobject]@{ Monitor = $monitor; Workspace = $entry.Workspace }
    $misplaced++
  }
  if ($misplaced -eq 0) { break }
  komorebic enforce-workspace-rules *>$null
  # komorebi.json no define reglas propias: borrar todas solo borra las temporales
  komorebic clear-all-workspace-rules *>$null
}

Add-Type -Namespace OpenLayout -Name Win32 -MemberDefinition @'
[StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
[DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
[DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
[DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
'@

# Minimizar con su workspace visible: ahi komorebi suelta la ventana. Minimizada en uno oculto la sigue
# gestionando, y al entrar o salir de ese workspace el foco salta al otro monitor. Si ya estaba
# minimizada se restaura antes: sin el cambio, komorebi no se entera
function Hide-Windows($targets) {
  $handles = @($targets | Where-Object { $_ } | ForEach-Object { [IntPtr][long]$_.Hwnd })
  if (-not $handles.Count) { return }
  # 4 = SW_SHOWNOACTIVATE, 7 = SW_SHOWMINNOACTIVE: ninguno de los dos toma el foco
  foreach ($h in $handles) { [OpenLayout.Win32]::ShowWindow($h, 4) | Out-Null }
  Start-Sleep -Seconds 1   # que komorebi las tome antes de minimizarlas
  foreach ($h in $handles) { [OpenLayout.Win32]::ShowWindow($h, 7) | Out-Null }
  Start-Sleep -Seconds 1   # que las suelte antes de cambiar de workspace
}

# Tilear de una los workspaces ocultos adonde fueron ventanas (ver Get-VisitPlan): sin esto se
# reacomodan recien cuando entras a cada uno. Se ve un parpadeo corto mientras los recorre.
$state = Get-State
$toMinimize = @()
if ($state) {
  $windows = @(Get-StateWindows $state)
  # Solo las que komorebi todavia gestiona: las ya soltadas no estan en el estado
  $toMinimize = @(foreach ($entry in ($layout | Where-Object { $_.Minimize })) {
    $w = Find-Window $windows $entry
    if ($w) { [pscustomobject]@{ Hwnd = $w.hwnd; Monitor = (Get-MonitorIndex $state $entry.Device); Workspace = $entry.Workspace } }
  })
}
$plan = if ($state) { @(Get-VisitPlan $state (@($touched) + $toMinimize)) } else { @() }
if ($plan -or $toMinimize) {
  # mouse_follows_focus lleva el cursor a cada workspace visitado: se devuelve adonde estaba.
  # Per-monitor DPI aware (-4): con la notebook escalada, sin esto la posicion leida no es la real
  [OpenLayout.Win32]::SetProcessDpiAwarenessContext([IntPtr]-4) | Out-Null
  $cursor = New-Object OpenLayout.Win32+POINT
  $hasCursor = [OpenLayout.Win32]::GetCursorPos([ref]$cursor)
  # Las que ya estan en el workspace visible no tienen visita en el plan
  Hide-Windows ($toMinimize | Where-Object { $_.Workspace -eq [int]$state.monitors.elements[$_.Monitor].workspaces.focused })
  foreach ($step in $plan) {
    komorebic focus-monitor-workspace $step.Monitor $step.Workspace *>$null
    Start-Sleep -Milliseconds 400   # el slide dura 200 ms y al terminar enfoca su ventana: sin esperar, le saca el foco al paso siguiente
    Hide-Windows ($toMinimize | Where-Object { $_.Monitor -eq $step.Monitor -and $_.Workspace -eq $step.Workspace -and
      $_.Workspace -ne [int]$state.monitors.elements[$_.Monitor].workspaces.focused })
  }
  if ($hasCursor) { [OpenLayout.Win32]::SetCursorPos($cursor.X, $cursor.Y) | Out-Null }
}
