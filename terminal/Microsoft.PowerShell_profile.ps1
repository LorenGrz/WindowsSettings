# Perfil de Windows PowerShell: pokefetch al abrir una terminal interactiva (no en scripts ni en -Command).
function pokefetch { & "$HOME\.local\bin\pokefetch.ps1" @args }

$psArgs = [Environment]::GetCommandLineArgs() | Select-Object -Skip 1
$scripted = $psArgs | Where-Object { $_ -match '^-(c|com|command|f|file|e|ec|enc|encodedcommand|noni|noninteractive)' }
if ($Host.Name -eq 'ConsoleHost' -and -not $scripted) { pokefetch }
Remove-Variable psArgs, scripted
