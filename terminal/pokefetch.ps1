# pokefetch (Windows): pokemon al azar a la izquierda y fastfetch a la derecha. Lo llama el perfil de PowerShell
# al abrir la terminal. Port de dotfiles/.local/bin/pokefetch de OmarchySettings.
# El pokemon nunca es mas alto que fastfetch (InfoH): grande si cabe, si no chico; si la terminal no da, solo la info.
# Arte: https://gitlab.com/phoneybadger/pokemon-colorscripts (solo texto ANSI), clonado por install.ps1.
#   pokefetch [nombre]   un pokemon puntual (ej: pokefetch pikachu); sin nombre, uno al azar (1/32 shiny)
param([string]$Name)

$InfoW = 28   # columnas minimas para la columna de fastfetch
$InfoH = 12   # filas de fastfetch: el pokemon no puede ser mas alto que esto

$ff = (Get-Command fastfetch -ErrorAction SilentlyContinue).Source
if (-not $ff) {
  $ff = Get-ChildItem "$env:LOCALAPPDATA\Microsoft\WinGet\Packages\Fastfetch-cli.Fastfetch*\fastfetch.exe" -ErrorAction SilentlyContinue |
    Select-Object -First 1 -ExpandProperty FullName
}
if (-not $ff) { return }

$root = if ($env:POKEFETCH_ART) { $env:POKEFETCH_ART } else { "$HOME\.local\share\pokemon-colorscripts" }
$art = Join-Path $root 'colorscripts'
$cols = try { $Host.UI.RawUI.WindowSize.Width } catch { 80 }

# Ancho visible (sin codigos de color) y alto de un archivo de arte.
function Get-ArtSize($file) {
  $lines = [IO.File]::ReadAllLines($file)
  $w = 0
  foreach ($l in $lines) { $n = ($l -replace "\x1b\[[0-9;]*m", '').Length; if ($n -gt $w) { $w = $n } }
  $w; $lines.Count
}

$logo = $null
if (Test-Path "$art\small\regular") {
  $kind = if ((Get-Random -Maximum 32) -eq 0) { 'shiny' } else { 'regular' }
  if (-not $Name) {
    # Lista cacheada de pokemon cuyo arte chico no supera la altura de fastfetch (leer ~900 archivos es lento)
    $cache = "$HOME\.cache\pokefetch\fit-$InfoH.txt"
    if (-not (Test-Path $cache)) {
      New-Item -ItemType Directory -Force -Path (Split-Path $cache) | Out-Null
      Get-ChildItem "$art\small\regular" -File |
        Where-Object { [IO.File]::ReadAllLines($_.FullName).Count -le $InfoH } |
        ForEach-Object Name | Set-Content -Encoding ascii $cache
    }
    $names = @(Get-Content $cache)
    if (-not $names) { $names = @(Get-ChildItem "$art\small\regular" -File | ForEach-Object Name) }
    $Name = $names | Get-Random
  }
  foreach ($size in 'large', 'small') {
    $f = "$art\$size\$kind\$Name"
    if (-not (Test-Path $f)) { continue }
    $w, $h = Get-ArtSize $f
    if ($w + $InfoW + 4 -le $cols -and $h -le $InfoH) { $logo = $f; break }
  }
  # Nombre lindo para el modulo de fastfetch: "charizard-mega-x" -> "Charizard Mega X" (+ shiny)
  $pretty = (Get-Culture).TextInfo.ToTitleCase(($Name -replace '-', ' '))
  if ($kind -eq 'shiny') { $pretty += ' (shiny)' }
  $env:POKEFETCH_NAME = $pretty
}

# Recorta una linea a $max columnas visibles con "…" al final, asi la terminal no la parte y no corre el arte.
# Entiende los codigos de color y el salto de columna (ESC[nG) que usa fastfetch para la columna de info.
# Los iconos de Nerd Font (pares surrogate) cuentan 1 columna.
$tokenRe = [regex]'\x1b\[[0-9;?]*[A-Za-z]|\x1b\][^\a]*\a|[\uD800-\uDBFF][\uDC00-\uDFFF]|.'
function Limit-Line([string]$line, [int]$max) {
  $tokens = $tokenRe.Matches($line)
  $col = 0; $over = $false
  foreach ($t in $tokens) {
    $v = $t.Value
    if ($v -match '^\x1b\[(\d*)G$') { $col = [Math]::Max([int]('0' + $Matches[1]), 1) - 1; continue }
    if ($v[0] -eq [char]27) { continue }
    $col++; if ($col -gt $max) { $over = $true; break }
  }
  if (-not $over) { return $line }
  $sb = [Text.StringBuilder]::new(); $col = 0
  foreach ($t in $tokens) {
    $v = $t.Value
    if ($v -match '^\x1b\[(\d*)G$') { $col = [Math]::Max([int]('0' + $Matches[1]), 1) - 1; [void]$sb.Append($v); continue }
    if ($v[0] -eq [char]27) { [void]$sb.Append($v); continue }
    if ($col + 1 -gt $max - 1) { [void]$sb.Append([char]0x2026); break }
    [void]$sb.Append($v); $col++
  }
  $sb.Append([string][char]27 + '[0m').ToString()   # PowerShell 5.1 no tiene `e
}

$ffArgs = if ($logo) {
  @('--logo', $logo, '--logo-type', 'file-raw', '--logo-padding-top', '1', '--logo-padding-right', '3')
} elseif ($cols -ge $InfoW) { @('--logo', 'none') }
if ($ffArgs) {
  # --pipe false: fastfetch escribe a un pipe (lo capturamos para recortar) pero tiene que seguir mandando colores.
  $prevEnc = [Console]::OutputEncoding
  [Console]::OutputEncoding = [Text.Encoding]::UTF8
  try { $out = & $ff --pipe false @ffArgs } finally { [Console]::OutputEncoding = $prevEnc }
  foreach ($l in $out) { Limit-Line $l ($cols - 1) }
}
