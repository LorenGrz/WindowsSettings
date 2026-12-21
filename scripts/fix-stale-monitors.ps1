<#
  Reinicia komorebi cuando sus monitores quedan desfasados de los de Windows y
  devuelve cada ventana a su workspace.

  A veces, al enchufar el HDMI, komorebi queda con datos viejos (los dos monitores
  como DISPLAY1 en 0,0) y Win+flechas deja de cruzar de monitor. Cada 5 s compara
  nombre y posicion de cada monitor con los de Windows; si no coinciden en dos
  chequeos seguidos, reinicia komorebi. Si komorebi resolvio el cambio solo, no
  toca nada: cada reinicio manda todas las ventanas al workspace 1.

  Si komorebi esta detenido o pausado no hace nada: nunca lo arranca por su cuenta.

  -SelfTest corre los asserts de la comparacion; -ForceRestart reinicia y restaura
  una vez (para probar la restauracion sin desenchufar el cable).
#>
param([switch]$SelfTest, [switch]$ForceRestart)

$ErrorActionPreference = 'Continue'

# Reiniciar con la misma version que start-komorebi.ps1 (el nightly, si esta instalado)
$nightlyBin = Join-Path $env:LOCALAPPDATA 'komorebi-nightly\bin'
if (Test-Path (Join-Path $nightlyBin 'komorebi.exe')) { $env:PATH = "$nightlyBin;$env:PATH" }

Add-Type @'
using System; using System.Collections.Generic; using System.Runtime.InteropServices;
public static class Displays {
  [StructLayout(LayoutKind.Sequential)] struct RECT { public int Left, Top, Right, Bottom; }
  [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
  struct MONITORINFOEX { public int cbSize; public RECT rcMonitor; public RECT rcWork; public uint dwFlags;
    [MarshalAs(UnmanagedType.ByValTStr, SizeConst = 32)] public string szDevice; }
  delegate bool MonitorEnumProc(IntPtr h, IntPtr hdc, IntPtr r, IntPtr d);
  [DllImport("user32.dll")] static extern bool EnumDisplayMonitors(IntPtr hdc, IntPtr clip, MonitorEnumProc cb, IntPtr d);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern bool GetMonitorInfo(IntPtr h, ref MONITORINFOEX mi);
  [DllImport("user32.dll")] public static extern bool SetProcessDpiAwarenessContext(IntPtr v);
  // "DISPLAY2|0|-1080" por monitor, en coordenadas fisicas
  public static List<string> List() {
    var result = new List<string>();
    EnumDisplayMonitors(IntPtr.Zero, IntPtr.Zero, (h, hdc, r, d) => {
      var mi = new MONITORINFOEX(); mi.cbSize = Marshal.SizeOf(typeof(MONITORINFOEX));
      if (GetMonitorInfo(h, ref mi)) result.Add(mi.szDevice.Replace(@"\\.\", "") + "|" + mi.rcMonitor.Left + "|" + mi.rcMonitor.Top);
      return true;
    }, IntPtr.Zero);
    return result;
  }
}
'@
# Per-monitor v2: coordenadas fisicas, las mismas que usa komorebi (la notebook escala al 125%)
[void][Displays]::SetProcessDpiAwarenessContext([IntPtr]::new(-4))

function Test-StateMatches($monitors, [string[]]$screens) {
  $komorebi = @($monitors | ForEach-Object { "$($_.name)|$($_.size.left)|$($_.size.top)" })
  if ($komorebi.Count -ne $screens.Count) { return $false }
  foreach ($s in $screens) { if ($komorebi -notcontains $s) { return $false } }
  return $true
}

function Get-State {
  $json = komorebic state 2>$null
  if ($LASTEXITCODE -ne 0 -or -not $json) { return $null }
  try { return ($json | Out-String | ConvertFrom-Json) } catch { return $null }
}

# Ventanas tileadas: titulo -> device_id del monitor + indice de workspace
function Get-Placements($state) {
  foreach ($m in $state.monitors.elements) {
    $wsIndex = 0
    foreach ($ws in $m.workspaces.elements) {
      foreach ($c in $ws.containers.elements) {
        foreach ($w in $c.windows.elements) {
          if ($w.title) { [pscustomobject]@{ Title = $w.title; Device = $m.device_id; Workspace = $wsIndex } }
        }
      }
      $wsIndex++
    }
  }
}

function Restart-Komorebi($state) {
  $placements = @(Get-Placements $state)
  komorebic stop --whkd --masir *>$null
  Start-Sleep -Seconds 2
  komorebic start --whkd --masir *>$null

  $new = $null
  for ($i = 0; $i -lt 30 -and -not $new; $i++) { Start-Sleep -Seconds 1; $new = Get-State }
  if (-not $new) { return }
  Start-Sleep -Seconds 2   # que komorebi termine de tomar las ventanas abiertas

  $deviceIndex = @{}
  $i = 0
  foreach ($m in $new.monitors.elements) { $deviceIndex[$m.device_id] = $i; $i++ }

  # shortcut: restaura por titulo; dos ventanas con el mismo titulo caen en el mismo workspace y las
  # flotantes, monocle o maximizadas quedan en el workspace 1. Si molesta, restaurar por hwnd.
  foreach ($p in $placements) {
    if (-not $deviceIndex.ContainsKey($p.Device)) { continue }   # monitor desconectado: queda donde lo puso komorebi
    komorebic workspace-rule title $p.Title $deviceIndex[$p.Device] $p.Workspace *>$null
  }
  komorebic enforce-workspace-rules *>$null
  # komorebi.json no define reglas propias: borrar todas solo borra las temporales
  komorebic clear-all-workspace-rules *>$null
}

if ($SelfTest) {
  $good = @([pscustomobject]@{ name = 'DISPLAY1'; size = @{ left = 0; top = 0 } },
            [pscustomobject]@{ name = 'DISPLAY2'; size = @{ left = 0; top = -1080 } })
  $stale = @([pscustomobject]@{ name = 'DISPLAY1'; size = @{ left = 0; top = 0 } },
             [pscustomobject]@{ name = 'DISPLAY1'; size = @{ left = 0; top = 0 } })
  $screens = @('DISPLAY1|0|0', 'DISPLAY2|0|-1080')
  if (-not (Test-StateMatches $good $screens)) { throw 'estado correcto marcado como desfasado' }
  if (Test-StateMatches $stale $screens) { throw 'estado viejo marcado como correcto' }
  if (Test-StateMatches $good @('DISPLAY1|0|0')) { throw 'monitor desconectado no detectado' }
  Write-Host 'SelfTest OK'
  Write-Host "Ahora: $([Displays]::List() -join ', ')"
  exit 0
}

if ($ForceRestart) {
  $state = Get-State
  if ($state) { Restart-Komorebi $state }
  exit 0
}

$misses = 0
while ($true) {
  Start-Sleep -Seconds 5
  $state = Get-State
  if (-not $state -or $state.is_paused) { $misses = 0; continue }
  if (Test-StateMatches $state.monitors.elements ([string[]][Displays]::List())) { $misses = 0; continue }
  # Dos chequeos seguidos: no actuar en medio de la transicion del HDMI
  if (++$misses -lt 2) { continue }
  $misses = 0
  Restart-Komorebi $state
}
