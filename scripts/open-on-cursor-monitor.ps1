<#
  Abre las ventanas nuevas en el monitor donde esta el mouse.

  komorebi deja cada ventana nueva en el monitor donde Windows la crea (ultima
  posicion guardada de la app o el monitor principal). Este script se suscribe a
  los eventos de komorebi por named pipe y, cuando aparece una ventana nueva
  gestionada en otro monitor, la mueve con `komorebic move-to-monitor`.

  Se reconecta solo si komorebi se reinicia.
#>
param([string]$PipeName = 'komorebi-open-on-cursor')

$ErrorActionPreference = 'Continue'

Add-Type @'
using System; using System.Runtime.InteropServices;
public static class CursorPos {
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
  [DllImport("user32.dll")] public static extern bool GetCursorPos(out POINT p);
}
'@

$known = New-Object 'System.Collections.Generic.HashSet[long]'
$initialized = $false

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

# Monitor (indice de komorebi) cuyos workspaces tienen la ventana en un contenedor tileado
function Get-WindowMonitor($state, [long]$hwnd) {
  $i = 0
  foreach ($m in $state.monitors.elements) {
    foreach ($ws in $m.workspaces.elements) {
      foreach ($c in $ws.containers.elements) {
        foreach ($w in $c.windows.elements) { if ([long]$w.hwnd -eq $hwnd) { return $i } }
      }
    }
    $i++
  }
  return $null
}

# Monitor bajo el cursor. En komorebi Rect, right/bottom son ancho/alto.
function Get-CursorMonitor($state) {
  $p = New-Object CursorPos+POINT
  [CursorPos]::GetCursorPos([ref]$p) | Out-Null
  $i = 0
  foreach ($m in $state.monitors.elements) {
    $r = $m.size
    if ($p.X -ge $r.left -and $p.X -lt ($r.left + $r.right) -and $p.Y -ge $r.top -and $p.Y -lt ($r.top + $r.bottom)) { return $i }
    $i++
  }
  return $null
}

function Get-FocusedHwnd($state) {
  $m = $state.monitors.elements[$state.monitors.focused]
  $ws = $m.workspaces.elements[$m.workspaces.focused]
  $c = $ws.containers.elements[$ws.containers.focused]
  if ($c) { return [long]$c.windows.elements[$c.windows.focused].hwnd }
  return $null
}

while ($true) {
  $server = $null
  try {
    $server = New-Object System.IO.Pipes.NamedPipeServerStream($PipeName, [System.IO.Pipes.PipeDirection]::In, 1,
      [System.IO.Pipes.PipeTransmissionMode]::Byte, [System.IO.Pipes.PipeOptions]::Asynchronous)
    $connect = $server.WaitForConnectionAsync()
    komorebic subscribe-pipe $PipeName 2>$null | Out-Null
    if (-not $connect.Wait(10000)) { throw 'komorebi no se conecto' }

    $reader = New-Object System.IO.StreamReader($server)
    while ($null -ne ($line = $reader.ReadLine())) {
      try { $n = $line | ConvertFrom-Json } catch { continue }
      $state = $n.state
      if (-not $state) { continue }

      if (-not $initialized) {
        foreach ($w in Get-StateWindows $state) { [void]$known.Add([long]$w.hwnd) }
        $initialized = $true
        continue
      }

      $type = $n.event.type
      if ($type -eq 'Destroy') {
        [void]$known.Remove([long]$n.event.content[1].hwnd)
        continue
      }
      if ($type -ne 'Show') { continue }

      $hwnd = [long]$n.event.content[1].hwnd
      if (-not $known.Add($hwnd)) { continue }   # ya conocida: no es nueva

      $winMonitor = Get-WindowMonitor $state $hwnd
      $cursorMonitor = Get-CursorMonitor $state
      if ($null -eq $winMonitor -or $null -eq $cursorMonitor -or $winMonitor -eq $cursorMonitor) { continue }

      # move-to-monitor actua sobre la ventana enfocada: solo si es la nueva
      if ((Get-FocusedHwnd $state) -eq $hwnd) {
        komorebic move-to-monitor $cursorMonitor 2>$null | Out-Null
      }
    }
  } catch {
    Start-Sleep -Seconds 5
  } finally {
    if ($server) { $server.Dispose() }
  }
}
