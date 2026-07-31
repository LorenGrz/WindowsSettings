# komorebic-config

Configuración personal de Komorebi para Windows 11 con dos monitores, Catppuccin Mocha, barras compactas, atajos estilo Hyprland, Masir y exclusión de CS2.

## Requisitos

```powershell
winget install --exact --id LGUG2Z.komorebi
winget install --exact --id LGUG2Z.whkd
winget install --exact --id LGUG2Z.masir
```

## Instalación

Ejecutar PowerShell dentro del repositorio:

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
```

Después:

```powershell
komorebic start --whkd --bar --masir --clean-state
komorebic enable-autostart --whkd --bar --masir
```

## Atajos principales

- `Alt + flechas`: enfocar ventanas.
- `Alt + Shift + flechas`: mover ventanas.
- `Alt + Ctrl + flechas`: redimensionar.
- `Alt + ,` / `Alt + .`: monitor anterior/siguiente.
- `Alt + Shift + ,` / `Alt + Shift + .`: mover ventana entre monitores.
- `Alt + 1..0`: workspaces 1..10.
- `Alt + Shift + 1..0`: mover ventana al workspace.
- `Alt + W`: cerrar ventana.
- `Alt + Shift + M`: encender/apagar Masir.

## Notas para CS2

`cs2.exe` está excluido de Komorebi. Para fullscreen exclusivo con resolución estirada, apagar Masir antes de jugar.