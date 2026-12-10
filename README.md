# WindowsSettings

Mi setup de Windows 11 estilo [Omarchy](https://github.com/LorenGrz/OmarchySettings): tiling con komorebi, atajos con whkd (Alt en lugar de Super), barra YASB que replica la de omarchy-shell y Flow Launcher como Walker. Tema Catppuccin Mocha, dos monitores 1920x1080.

## Stack

| Omarchy (Linux) | Windows | Archivo |
|---|---|---|
| Hyprland | komorebi | `komorebi.json`, `applications.json` |
| Atajos de Hyprland | whkd | `whkdrc` |
| omarchy-shell bar | YASB | `yasb/config.yaml`, `yasb/styles.css` |
| Walker | Flow Launcher | (config propia de Flow) |
| Focus follows mouse | masir | — |
| Apps nuevas en el monitor actual | script propio | `scripts/open-on-cursor-monitor.ps1` |
| pokefetch (pokémon + fastfetch) | port a PowerShell | `terminal/` |

## Requisitos

```powershell
winget install --exact --id LGUG2Z.komorebi
winget install --exact --id LGUG2Z.whkd
winget install --exact --id LGUG2Z.masir
winget install --exact --id AmN.yasb
winget install --exact --id Flow-Launcher.Flow-Launcher
winget install --exact --id Fastfetch-cli.Fastfetch
```

Fuente: JetBrainsMono Nerd Font (familia `JetBrainsMono NF`).

## Instalacion

```powershell
powershell -ExecutionPolicy Bypass -File .\install.ps1
komorebic start --whkd --masir
yasbc start
yasbc enable-autostart
```

Arranque automatico: acceso directo en `shell:startup` a `komorebic-no-console.exe start --whkd --masir` (sin `--bar`: la barra es YASB), YASB con `yasbc enable-autostart` y Flow Launcher con su opcion "Start on system startup". Ademas, acceso directo en `shell:startup` a `powershell -WindowStyle Hidden -File scripts/open-on-cursor-monitor.ps1`.

## Look and feel (igual que Omarchy)

- Gaps 2px, borde nativo de Windows 11 (`border_implementation: Windows`, sigue las esquinas redondeadas), acento azul `#89b4fa` (theme catppuccin de Omarchy).
- Animacion de movimiento `EaseOutQuint` 200ms al mover/reacomodar ventanas.
- Pendiente: slide al cambiar de workspace (como Hyprland/Mac). No existe en komorebi estable (v0.1.41); lo agrega el PR [LGUG2Z/komorebi#1750](https://github.com/LGUG2Z/komorebi/pull/1750), abierto. Cuando salga en una release, activarlo en `komorebi.json`:

  ```json
  "animation": {
    "enabled": { "movement": true, "workspace": true },
    "duration": { "movement": 200, "workspace": 400 },
    "style": { "movement": "EaseOutQuint", "workspace": [0.05, 0.9, 0.1, 1.05] }
  }
  ```
- Barra: menu + workspaces | reloj `dddd HH:mm` | solo la flecha de la bandeja (apps en segundo plano). Workspaces vacios al 50%, el activo muestra `󱓻`. Fondo opaco `#1e1e2e`.

## Atajos principales

| Atajo | Accion |
|---|---|
| `Alt + Enter` | Terminal (ignorado en CS2, ahi es fullscreen) |
| `Alt + Space` | Flow Launcher (hotkey propio de Flow) |
| `Alt + W` | Cerrar ventana |
| `Alt + flechas` / `Alt + hjkl` | Enfocar ventana |
| `Alt + Shift + flechas` | Mover ventana |
| `Alt + Ctrl + flechas` | Redimensionar |
| `Alt + 1..5` / `Alt + Shift + 1..5` | Ir a / mover a workspace |
| `Alt + ,` / `Alt + .` | Monitor anterior / siguiente |
| `Alt + Shift + ,` / `.` | Mover ventana al otro monitor |
| `Alt + T` | Flotar ventana |
| `Alt + F` / `Alt + Shift + F` | Maximizar / monocle |
| `Alt + Shift + B` / `D` / `M` / `W` / `K` / `O` | Chrome / Docker Desktop / Spotify / WhatsApp / Slack / Orca |
| `Alt + Shift + E` / `S` | Explorador / captura |
| `Alt + Shift + R` / `Alt + O` | Recargar komorebi / whkd |
| `Alt + Shift + T` | Reacomodar ventanas (retile) |
| `Alt + Shift + Y` | Recargar YASB |
| `Alt + P` | Pausar komorebi |

## Terminal: pokefetch

Igual que en Omarchy: cada terminal nueva muestra un pokémon al azar (1/32 shiny) a la izquierda y fastfetch a la derecha. `pokefetch pikachu` muestra uno puntual. Si el pokémon no entra en alto o ancho junto a la info, sale solo la info.

- `terminal/pokefetch.ps1` -> `~/.local/bin/pokefetch.ps1`; `terminal/fastfetch.jsonc` -> `~/.config/fastfetch/config.jsonc`.
- `terminal/Microsoft.PowerShell_profile.ps1` -> perfil de Windows PowerShell. Corre pokefetch solo en terminales interactivas (no con `-Command`/`-File`).
- `install.ps1` clona el arte de [pokemon-colorscripts](https://gitlab.com/phoneybadger/pokemon-colorscripts) en `~/.local/share/pokemon-colorscripts`, pone la politica de ejecucion `RemoteSigned` (CurrentUser; sin eso Windows no carga el perfil) y la fuente `JetBrainsMono NF` en Windows Terminal (los iconos son de Nerd Font).
- La primera vez arma la lista de pokémon que entran en alto (`~/.cache/pokefetch`) y tarda unos segundos; despues es instantaneo.

## Juegos

komorebi ignora todo lo que corre desde `steamapps\common`, `Epic Games\` y `Riot Games\`, mas las clases `UnrealWindow`, `UnityWndClass` y `SDL_app` (CS2). La barra se oculta en pantalla completa. Se usa Alt (no Win) para no depender de AutoHotkey con anti-cheats (FACEIT, Vanguard).

## Gotchas

- whkd no acepta nombres de proceso con guion en los bloques por app, y despues de un bloque `[ ]` tiene que haber al menos un atajo normal.
- Claude Desktop usa `WS_EX_LAYERED`: esta en `layered_applications` + `manage_rules`, pero sin confirmar que komorebi lo gestione (pendiente: cerrarlo y reabrirlo con las reglas cargadas).
- Si quedan huecos arriba/abajo despues de usar komorebi-bar: `komorebic monitor-work-area-offset <n> 0 0 0 0`.
- Flow Launcher: desactivar "Dialog Jump" (`EnableDialogJump: false`). Su atajo Alt+G choca con otro programa y el aviso de error bloquea el buscador, asi que Alt+Space parece no andar.
- Flow Launcher va en `ignore_rules` de komorebi: como flotante, komorebi le achica la ventana.
- Las ventanas nuevas se abren donde Windows las crea (ultima posicion o monitor principal), no donde estas. `scripts/open-on-cursor-monitor.ps1` escucha los eventos de komorebi (`subscribe-pipe`) y mueve cada ventana nueva al monitor del mouse.
- Con masir (foco sigue al mouse), cambiar de monitor con el teclado hacia un workspace vacio dejaba el cursor en el otro monitor y masir devolvia el foco ahi (Alt+2 cambiaba el workspace del monitor equivocado). Fix: `mouse_follows_focus: true` y el mismo script centra el cursor en el monitor enfocado cuando no hay ventana.
