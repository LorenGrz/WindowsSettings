<#
  Completa a masir (foco sigue al mouse) cuando el foco quedo en el escritorio.

  Al ir a un workspace vacio, komorebi le da el foco al escritorio. masir solo
  cambia el foco si la ventana enfocada tambien es una ventana gestionada (esta en
  komorebi.hwnd.json), asi que al pasar el mouse al otro monitor no enfocaba nada.

  Cada 50 ms mira si el foco esta en el escritorio y el cursor sobre una ventana
  gestionada; si es asi, la enfoca como masir (SendInput vacio + SetForegroundWindow).
  Con el foco en cualquier otra ventana no gestionada (Flow Launcher, dialogos) no
  hace nada.

  -SelfTest corre los asserts de la decision.
#>
param([switch]$SelfTest)

$ErrorActionPreference = 'Continue'

Add-Type @'
using System; using System.Runtime.InteropServices; using System.Text;
public static class DesktopFocus {
  [StructLayout(LayoutKind.Sequential)] public struct POINT { public int X; public int Y; }
  [StructLayout(LayoutKind.Sequential)] struct INPUT { public uint type; public MOUSEINPUT mi; }
  [StructLayout(LayoutKind.Sequential)] struct MOUSEINPUT { public int dx, dy; public uint mouseData, dwFlags, time; public IntPtr extra; }
  [DllImport("user32.dll")] static extern bool GetCursorPos(out POINT p);
  [DllImport("user32.dll")] static extern IntPtr WindowFromPoint(POINT p);
  [DllImport("user32.dll")] static extern IntPtr GetAncestor(IntPtr h, uint flags);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern IntPtr GetDesktopWindow();
  [DllImport("user32.dll")] static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] static extern uint SendInput(uint n, INPUT[] inputs, int size);
  [DllImport("user32.dll", CharSet = CharSet.Unicode)] static extern int GetClassName(IntPtr h, StringBuilder s, int max);
  public static long CursorRoot() {
    POINT p; if (!GetCursorPos(out p)) return 0;
    IntPtr h = WindowFromPoint(p); if (h == IntPtr.Zero) return 0;
    return GetAncestor(h, 2).ToInt64(); // GA_ROOT
  }
  public static string ClassOf(IntPtr h) {
    if (h == IntPtr.Zero) return "";
    var s = new StringBuilder(256); GetClassName(h, s, s.Capacity); return s.ToString();
  }
  // Igual que masir: un input propio pasa el chequeo de foreground lock
  public static bool Focus(long hwnd) {
    var input = new INPUT[] { new INPUT() };
    SendInput(1, input, Marshal.SizeOf(typeof(INPUT)));
    return SetForegroundWindow(new IntPtr(hwnd));
  }
}
'@

# Foco en el escritorio: lo que deja komorebi en un workspace vacio (GetDesktopWindow),
# ninguna ventana, o el fondo de pantalla del Explorer (Progman/WorkerW).
function Test-ShouldFocus([long]$Foreground, [string]$ForegroundClass, [long]$Desktop, [long]$CursorRoot, $Managed) {
  $onDesktop = $Foreground -eq 0 -or $Foreground -eq $Desktop -or $ForegroundClass -in 'Progman', 'WorkerW'
  return $onDesktop -and $CursorRoot -ne 0 -and $CursorRoot -ne $Foreground -and $Managed -contains $CursorRoot
}

if ($SelfTest) {
  $managed = [long[]](100, 200)
  $cases = @(
    @{ Name = 'escritorio de komorebi + ventana gestionada'; Fg = 1; Class = '#32769'; Cursor = 100; Want = $true }
    @{ Name = 'sin ventana enfocada + ventana gestionada';  Fg = 0; Class = '';       Cursor = 200; Want = $true }
    @{ Name = 'fondo del Explorer + ventana gestionada';    Fg = 7; Class = 'Progman'; Cursor = 100; Want = $true }
    @{ Name = 'escritorio + ventana no gestionada';         Fg = 1; Class = '#32769'; Cursor = 300; Want = $false }
    @{ Name = 'escritorio + cursor sin ventana';            Fg = 1; Class = '#32769'; Cursor = 0;   Want = $false }
    @{ Name = 'ventana gestionada enfocada (es de masir)';   Fg = 200; Class = 'Chrome_WidgetWin_1'; Cursor = 100; Want = $false }
    @{ Name = 'Flow Launcher enfocado';                     Fg = 9; Class = 'HwndWrapper[Flow.Launcher]'; Cursor = 100; Want = $false }
  )
  $failed = 0
  foreach ($c in $cases) {
    $got = Test-ShouldFocus $c.Fg $c.Class 1 $c.Cursor $managed
    if ($got -ne $c.Want) { $failed++; Write-Host "FAIL $($c.Name): $got" -ForegroundColor Red }
    else { Write-Host "ok   $($c.Name)" }
  }
  exit $failed
}

$hwndsFile = Join-Path $env:LOCALAPPDATA 'komorebi\komorebi.hwnd.json'
$desktop = [DesktopFocus]::GetDesktopWindow().ToInt64()
$lastTried = 0L

while ($true) {
  Start-Sleep -Milliseconds 50
  $fg = [DesktopFocus]::GetForegroundWindow()
  $fgLong = $fg.ToInt64()
  if ($fgLong -ne 0 -and $fgLong -ne $desktop) {
    $class = [DesktopFocus]::ClassOf($fg)
    if ($class -notin 'Progman', 'WorkerW') { $lastTried = 0; continue }
  } else { $class = '' }

  $cursor = [DesktopFocus]::CursorRoot()
  if ($cursor -eq $lastTried) { continue }   # un intento por ventana mientras siga en el escritorio

  try { $managed = [long[]](Get-Content $hwndsFile -Raw -ErrorAction Stop | ConvertFrom-Json) } catch { continue }
  if (Test-ShouldFocus $fgLong $class $desktop $cursor $managed) {
    [void][DesktopFocus]::Focus($cursor)
    $lastTried = $cursor
  }
}
