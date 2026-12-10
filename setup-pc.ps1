#Requires -RunAsAdministrator
<#
  setup-pc.ps1 - Debloat + personalizacion + WindowsSettings (komorebi/whkd/yasb) + fondo negro.

  Uso (PowerShell como Administrador):
    Set-ExecutionPolicy -Scope Process Bypass -Force
    .\setup-pc.ps1

  Que hace:
    1. Crea un punto de restauracion.
    2. Quita apps preinstaladas (bloat) y desactiva telemetria, anuncios, Bing, Copilot, Widgets, Recall.
    3. Ajustes de personalizacion (modo oscuro, extensiones, menu contextual clasico, etc.).
    4. Instala komorebi, whkd, masir, YASB, Flow Launcher, Git, Claude Code, la fuente y clona tu repo WindowsSettings.
    5. Fondo de escritorio y pantalla de bloqueo en negro.
    6. Arranca komorebi + whkd + masir, YASB y Flow Launcher (sin elevar) y deja todo en el inicio.

  Conserva: Store, Terminal, Recortes (Alt+Shift+S), Calculadora, Fotos, Bloc de notas, Edge, Xbox/Game Bar.
#>

$ErrorActionPreference = 'Continue'
$log = Join-Path $env:USERPROFILE ("setup-pc-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + '.log')
Start-Transcript -Path $log | Out-Null

function Step($t) { Write-Host "`n=== $t ===" -ForegroundColor Cyan }
function Set-Reg($path, $name, $value, $type = 'DWord') {
  if (-not (Test-Path $path)) { New-Item -Path $path -Force | Out-Null }
  New-ItemProperty -Path $path -Name $name -Value $value -PropertyType $type -Force | Out-Null
}

# ---------------------------------------------------------------- 1. Restore point
Step 'Punto de restauracion'
Enable-ComputerRestore -Drive "$env:SystemDrive\" -ErrorAction SilentlyContinue
Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore' 'SystemRestorePointCreationFrequency' 0
Checkpoint-Computer -Description 'Antes de setup-pc.ps1' -RestorePointType MODIFY_SETTINGS -ErrorAction SilentlyContinue

# ---------------------------------------------------------------- 2. Debloat
Step 'Quitando apps preinstaladas'
$bloat = @(
  'Clipchamp.Clipchamp',
  'Microsoft.3DBuilder', 'Microsoft.549981C3F5F10',            # Cortana
  'Microsoft.BingNews', 'Microsoft.BingWeather', 'Microsoft.BingSearch', 'Microsoft.BingFinance', 'Microsoft.BingSports',
  'Microsoft.Copilot', 'Microsoft.Windows.Ai.Copilot.Provider', 'MicrosoftWindows.Client.WebExperience', # Copilot / Widgets
  'Microsoft.GetHelp', 'Microsoft.Getstarted', 'Microsoft.WindowsFeedbackHub',
  'Microsoft.MicrosoftOfficeHub', 'Microsoft.Office.OneNote', 'Microsoft.OutlookForWindows', 'microsoft.windowscommunicationsapps',
  'Microsoft.MicrosoftSolitaireCollection', 'Microsoft.MicrosoftStickyNotes',
  'Microsoft.MixedReality.Portal', 'Microsoft.Microsoft3DViewer', 'Microsoft.MSPaint',
  'Microsoft.People', 'Microsoft.PowerAutomateDesktop', 'Microsoft.Todos',
  'Microsoft.SkypeApp', 'MicrosoftTeams', 'MSTeams', 'Microsoft.Wallet',
  'Microsoft.WindowsAlarms', 'Microsoft.WindowsMaps', 'Microsoft.WindowsSoundRecorder',
  'Microsoft.YourPhone', 'Microsoft.ZuneMusic', 'Microsoft.ZuneVideo',
  'Microsoft.Windows.DevHome', 'MicrosoftCorporationII.QuickAssist', 'MicrosoftCorporationII.MicrosoftFamily',
  'Microsoft.News', 'Microsoft.Messaging', 'Microsoft.OneConnect', 'Microsoft.Print3D',
  # Terceros que vienen preinstalados
  '*CandyCrush*', '*Disney*', '*Spotify*', '*TikTok*', '*Instagram*', '*Facebook*', '*Netflix*',
  '*king.com*', '*BytedancePte*', '*AmazonVideo*', '*PrimeVideo*', '*LinkedIn*', '*Duolingo*',
  '*Dolby*', '*McAfee*', '*Norton*', '*ExpressVPN*', '*WhatsApp*'
)
foreach ($p in $bloat) {
  Get-AppxPackage -AllUsers -Name $p -ErrorAction SilentlyContinue | ForEach-Object {
    Write-Host "  - $($_.Name)"
    Remove-AppxPackage -Package $_.PackageFullName -AllUsers -ErrorAction SilentlyContinue
  }
  Get-AppxProvisionedPackage -Online | Where-Object DisplayName -like $p | ForEach-Object {
    Remove-AppxProvisionedPackage -Online -PackageName $_.PackageName -ErrorAction SilentlyContinue | Out-Null
  }
}

Step 'Desinstalando OneDrive'
Get-Process OneDrive -ErrorAction SilentlyContinue | Stop-Process -Force
winget uninstall --exact --id Microsoft.OneDrive --silent --accept-source-agreements 2>$null
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\OneDrive' 'DisableFileSyncNGSC' 1

Step 'Telemetria, anuncios y sugerencias'
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'AllowTelemetry' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection' 'DoNotShowFeedbackNotifications' 1
foreach ($s in 'DiagTrack', 'dmwappushservice') {
  Stop-Service $s -Force -ErrorAction SilentlyContinue; Set-Service $s -StartupType Disabled -ErrorAction SilentlyContinue
}
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsConsumerFeatures' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\CloudContent' 'DisableSoftLanding' 1
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\AdvertisingInfo' 'Enabled' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Privacy' 'TailoredExperiencesWithDiagnosticDataEnabled' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\UserProfileEngagement' 'ScoobeSystemSettingEnabled' 0
$cdm = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\ContentDeliveryManager'
foreach ($n in 'ContentDeliveryAllowed', 'OemPreInstalledAppsEnabled', 'PreInstalledAppsEnabled', 'PreInstalledAppsEverEnabled',
               'SilentInstalledAppsEnabled', 'SystemPaneSuggestionsEnabled', 'SoftLandingEnabled', 'FeatureManagementEnabled',
               'SubscribedContent-310093Enabled', 'SubscribedContent-338388Enabled', 'SubscribedContent-338389Enabled',
               'SubscribedContent-338393Enabled', 'SubscribedContent-353694Enabled', 'SubscribedContent-353696Enabled',
               'SubscribedContent-353698Enabled') { Set-Reg $cdm $n 0 }
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'Start_IrisRecommendations' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowSyncProviderNotifications' 0

Step 'Bing en el buscador, Copilot, Widgets, Recall'
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\Explorer' 'DisableSearchBoxSuggestions' 1
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'BingSearchEnabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'AllowCortana' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search' 'DisableWebSearch' 1
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsCopilot' 'TurnOffWindowsCopilot' 1
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced' 'ShowCopilotButton' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Dsh' 'AllowNewsAndInterests' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsAI' 'AllowRecallEnablement' 0
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\WindowsAI' 'DisableAIDataAnalysis' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'HubsSidebarEnabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'ShowRecommendationsEnabled' 0
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Edge' 'StartupBoostEnabled' 0

# ---------------------------------------------------------------- 3. Personalizacion
Step 'Personalizacion'
$adv = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Advanced'
$theme = 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize'
Set-Reg $theme 'AppsUseLightTheme' 0                 # modo oscuro
Set-Reg $theme 'SystemUsesLightTheme' 0
Set-Reg $theme 'ColorPrevalence' 0
Set-Reg $adv 'HideFileExt' 0                         # mostrar extensiones
Set-Reg $adv 'Hidden' 1                              # mostrar ocultos
Set-Reg $adv 'LaunchTo' 1                            # Explorador abre en "Este equipo"
Set-Reg $adv 'TaskbarAl' 0                           # barra de tareas a la izquierda
Set-Reg $adv 'ShowTaskViewButton' 0
Set-Reg $adv 'TaskbarDa' 0                           # sin widgets
Set-Reg $adv 'TaskbarMn' 0                           # sin chat
Set-Reg $adv 'Start_TrackDocs' 0                     # sin recientes en Inicio
Set-Reg $adv 'Start_Layout' 1                        # mas pins en Inicio
Set-Reg "$adv\TaskbarDeveloperSettings" 'TaskbarEndTask' 1   # "Finalizar tarea" en la barra
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Search' 'SearchboxTaskbarMode' 0  # ocultar buscador
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowRecent' 0
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer' 'ShowFrequent' 0
# Menu contextual clasico (Windows 10)
Set-Reg 'HKCU:\Software\Classes\CLSID\{86ca1aa0-34aa-4e8b-a509-50c905bae2a2}\InprocServer32' '(default)' '' 'String'
# Sin aceleracion del mouse, sin Sticky Keys por Shift x5
Set-Reg 'HKCU:\Control Panel\Mouse' 'MouseSpeed' '0' 'String'
Set-Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold1' '0' 'String'
Set-Reg 'HKCU:\Control Panel\Mouse' 'MouseThreshold2' '0' 'String'
Set-Reg 'HKCU:\Control Panel\Accessibility\StickyKeys' 'Flags' '506' 'String'
# Modo desarrollador (symlinks sin admin, sideload) y rutas largas
Set-Reg 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\AppModelUnlock' 'AllowDevelopmentWithoutDevLicense' 1
Set-Reg 'HKLM:\SYSTEM\CurrentControlSet\Control\FileSystem' 'LongPathsEnabled' 1
# Plan de energia: maximo rendimiento
powercfg /duplicatescheme e9a42b02-d5df-448d-aa00-03f14749eb61 2>$null | Out-Null
powercfg /setactive SCHEME_MIN 2>$null

# ---------------------------------------------------------------- 4. WindowsSettings
Step 'Instalando komorebi, whkd, masir, YASB, Flow Launcher, Git, Chrome y fuente'
$pkgs = 'Git.Git', 'Microsoft.WindowsTerminal', 'LGUG2Z.komorebi', 'LGUG2Z.whkd', 'LGUG2Z.masir',
        'AmN.yasb', 'Flow-Launcher.Flow-Launcher', 'Google.Chrome', 'DEVCOM.JetBrainsMonoNerdFont'
foreach ($id in $pkgs) {
  Write-Host "  + $id"
  winget install --exact --id $id --silent --accept-package-agreements --accept-source-agreements --disable-interactivity
}
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

Step 'Instalando Claude Code'
# Instalador oficial nativo (queda en %USERPROFILE%\.local\bin y agrega 'claude' al PATH del usuario)
Invoke-RestMethod https://claude.ai/install.ps1 | Invoke-Expression
$env:Path = [Environment]::GetEnvironmentVariable('Path', 'Machine') + ';' + [Environment]::GetEnvironmentVariable('Path', 'User')

Step 'Clonando LorenGrz/WindowsSettings'
$repo = Join-Path $env:USERPROFILE 'WindowsSettings'
if (Test-Path (Join-Path $repo '.git')) { git -C $repo pull --ff-only }
else { git clone https://github.com/LorenGrz/WindowsSettings.git $repo }
& powershell -ExecutionPolicy Bypass -File (Join-Path $repo 'install.ps1')

Step 'Arranque automatico'
$startup = [Environment]::GetFolderPath('Startup')
$ws = New-Object -ComObject WScript.Shell
$kno = (Get-Command komorebic-no-console.exe -ErrorAction SilentlyContinue).Source
if (-not $kno) { $kno = 'C:\Program Files\komorebi\bin\komorebic-no-console.exe' }
$lnk = $ws.CreateShortcut((Join-Path $startup 'komorebi.lnk'))
$lnk.TargetPath = $kno; $lnk.Arguments = 'start --whkd --masir'; $lnk.Save()
$lnk = $ws.CreateShortcut((Join-Path $startup 'open-on-cursor-monitor.lnk'))
$lnk.TargetPath = 'powershell.exe'
$lnk.Arguments = "-WindowStyle Hidden -ExecutionPolicy Bypass -File `"$repo\scripts\open-on-cursor-monitor.ps1`""
$lnk.Save()
yasbc enable-autostart 2>$null

# ---------------------------------------------------------------- 5. Fondo negro
Step 'Fondo negro (escritorio y pantalla de bloqueo)'
# Imagen negra 1920x1080 para la pantalla de bloqueo
Add-Type -AssemblyName System.Drawing
$blackDir = 'C:\ProgramData\BlackWallpaper'
New-Item -ItemType Directory -Force -Path $blackDir | Out-Null
$black = Join-Path $blackDir 'black.png'
$bmp = New-Object System.Drawing.Bitmap 1920, 1080
$g = [System.Drawing.Graphics]::FromImage($bmp); $g.Clear([System.Drawing.Color]::Black); $g.Dispose()
$bmp.Save($black, [System.Drawing.Imaging.ImageFormat]::Png); $bmp.Dispose()

# Escritorio: sin imagen, color solido negro
Set-Reg 'HKCU:\Control Panel\Desktop' 'Wallpaper' '' 'String'
Set-Reg 'HKCU:\Control Panel\Colors' 'Background' '0 0 0' 'String'
Set-Reg 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\Wallpapers' 'BackgroundType' 1
Add-Type @'
using System; using System.Runtime.InteropServices;
public class Wp {
  [DllImport("user32.dll", CharSet=CharSet.Unicode)] public static extern int SystemParametersInfo(int a, int b, string c, int d);
  [DllImport("user32.dll")] public static extern bool SetSysColors(int n, int[] e, int[] c);
}
'@
[Wp]::SetSysColors(1, @(1), @(0)) | Out-Null               # COLOR_DESKTOP = negro
[Wp]::SystemParametersInfo(0x14, 0, '', 3) | Out-Null       # SPI_SETDESKWALLPAPER vacio

# Pantalla de bloqueo: imagen negra fija, sin Spotlight ni "datos curiosos"
$csp = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\PersonalizationCSP'
Set-Reg $csp 'LockScreenImagePath' $black 'String'
Set-Reg $csp 'LockScreenImageUrl' $black 'String'
Set-Reg $csp 'LockScreenImageStatus' 1
Set-Reg $cdm 'RotatingLockScreenEnabled' 0
Set-Reg $cdm 'RotatingLockScreenOverlayEnabled' 0
Set-Reg $cdm 'SubscribedContent-338387Enabled' 0
Set-Reg 'HKCU:\Software\Policies\Microsoft\Windows\CloudContent' 'DisableWindowsSpotlightFeatures' 1
Set-Reg 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\System' 'DisableAcrylicBackgroundOnLogon' 1

# ---------------------------------------------------------------- Fin
Step 'Reiniciando el Explorador'
Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue
Start-Sleep -Seconds 3
if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer.exe; Start-Sleep -Seconds 3 }

Step 'Arrancando komorebi, whkd, masir y YASB'
# Este script corre como Administrador; si komorebi arrancara elevado no podria manejar bien
# las ventanas normales. Abrir los accesos directos a traves de explorer.exe los lanza sin elevar.
komorebic stop --whkd --masir 2>$null | Out-Null
Start-Process explorer.exe -ArgumentList "`"$(Join-Path $startup 'komorebi.lnk')`""
Start-Process explorer.exe -ArgumentList "`"$(Join-Path $startup 'open-on-cursor-monitor.lnk')`""
$yasb = Get-ChildItem "$env:ProgramFiles\YASB", "$env:LOCALAPPDATA\Programs\YASB" -Filter yasb.exe -Recurse -ErrorAction SilentlyContinue | Select-Object -First 1
if ($yasb) { Start-Process explorer.exe -ArgumentList "`"$($yasb.FullName)`"" } else { Write-Warning 'No encontre yasb.exe: abrilo a mano o corre "yasbc start".' }
$flow = Join-Path $env:LOCALAPPDATA 'FlowLauncher\Flow.Launcher.exe'
if (Test-Path $flow) { Start-Process explorer.exe -ArgumentList "`"$flow`"" }
Start-Sleep -Seconds 8
if (Get-Process komorebi -ErrorAction SilentlyContinue) { Write-Host '  komorebi corriendo' -ForegroundColor Green }
else { Write-Warning 'komorebi no arranco. Proba a mano (sin admin): komorebic start --whkd --masir' }
if (-not (Get-Process whkd -ErrorAction SilentlyContinue)) { Write-Warning 'whkd no arranco: los atajos Alt+... no van a funcionar.' }
Stop-Transcript | Out-Null
Write-Host "`nListo. Log: $log" -ForegroundColor Green
Write-Host 'Reinicia la PC para que todo quede aplicado (pantalla de bloqueo, politicas, autoarranque).' -ForegroundColor Yellow
