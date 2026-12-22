# WindowsSettings

Mi setup de Windows 11 estilo [Omarchy](https://github.com/LorenGrz/OmarchySettings): tiling con komorebi, atajos con whkd (Win como Super), barra YASB que replica la de omarchy-shell y Flow Launcher como Walker. Tema Catppuccin Mocha, dos monitores 1920x1080.

## Stack

| Omarchy (Linux) | Windows | Archivo |
|---|---|---|
| Hyprland | komorebi | `komorebi.json`, `applications.json` |
| Atajos de Hyprland | whkd | `whkdrc` |
| omarchy-shell bar | YASB | `yasb/config.yaml`, `yasb/styles.css` |
| Walker | Flow Launcher | atajo propio `Alt + Space` (`install.ps1`); `Win + Space` de respaldo en `whkdrc` |
| Focus follows mouse | masir | — |
| Slide entre workspaces | komorebi nightly | `komorebi.json` (`animation`), `scripts/start-komorebi.ps1` |
| Foco al salir de un workspace vacio | script propio | `scripts/focus-from-desktop.ps1` |
| Apps nuevas en el monitor actual | script propio | `scripts/open-on-cursor-monitor.ps1` |
| komorebi al dia al enchufar el HDMI | script propio | `scripts/fix-stale-monitors.ps1` |
| Abrir mis apps en su lugar (`Win + Shift + H`) | script propio | `scripts/open-layout.ps1` |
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
powershell -ExecutionPolicy Bypass -File .\scripts\start-komorebi.ps1
yasbc start
yasbc enable-autostart
```

Arranque automatico: `install.ps1` crea el acceso directo en `shell:startup` a `scripts/start-komorebi.ps1` (sin `--bar`: la barra es YASB), YASB con `yasbc enable-autostart` y Flow Launcher con su opcion "Start on system startup" (sin acceso directo propio en `shell:startup`: duplica la entrada en apps de inicio). Ademas, acceso directo en `shell:startup` a `powershell -WindowStyle Hidden -File scripts/open-on-cursor-monitor.ps1` y otros iguales a `scripts/fix-stale-monitors.ps1` y `scripts/focus-from-desktop.ps1`: si komorebi queda con los monitores desfasados de Windows (pasa a veces al enchufar el HDMI y Win+flechas deja de cruzar de monitor), lo reinicia y devuelve cada ventana a su workspace.

## Look and feel (igual que Omarchy)

- Gaps 2px, borde nativo de Windows 11 (`border_implementation: Windows`, sigue las esquinas redondeadas), acento azul `#89b4fa` (theme catppuccin de Omarchy).
- Slide de 200 ms al cambiar de workspace, como en macOS (`animation` con solo `workspace` activado). Mover y redimensionar ventanas sigue siendo instantaneo, y la barra YASB no tiene animaciones.
- Barra: menu + workspaces | reloj `dddd HH:mm` | solo la flecha de la bandeja (apps en segundo plano). Workspaces vacios al 50%, el activo muestra `󱓻`. Fondo opaco `#1e1e2e`.

## Atajos principales

| Atajo | Accion |
|---|---|
| `Win + Enter` | Terminal |
| `Alt + Space` | Flow Launcher (al instante; `Win + Space` tambien, via whkd, pero tarda ~1,4 s) |
| `Win + W` | Cerrar ventana |
| `Win + flechas` | Enfocar ventana (sin hjkl: `Win + L` bloquea la PC) |
| `Win + Shift + flechas` | Mover ventana |
| `Win + Ctrl + flechas` | Redimensionar (pisa el cambio de escritorio virtual) |
| `Ctrl + Win + Shift + flechas` / `U` | Apilar / desapilar |
| `Win + 1..9, 0` / `Win + Shift + 1..9, 0` | Ir a / mover a workspace (10 por monitor, del 1 al 9 y el 0) |
| `Win + ,` / `Win + .` | Monitor anterior / siguiente |
| `Win + Shift + ,` / `.` | Mover ventana al otro monitor |
| `Win + T` | Flotar ventana |
| `Win + F` / `Win + Shift + F` | Maximizar / monocle |
| `Win + Shift + B` / `D` / `M` / `W` / `K` / `O` | Chrome / Docker Desktop / Spotify / WhatsApp Web (ventana app de Chrome) / Slack / Orca |
| `Win + Shift + E` / `S` | Explorador / captura |
| `Win + Shift + H` | Abrir Slack, WhatsApp Web, Spotify, Jira y PRs de CX (webapps de Chrome), un Chrome libre y Orca, cada una en su monitor y workspace (si ya esta abierta, la lleva a su lugar); Docker y OpenVPN quedan minimizados |
| `Win + Shift + R` / `Win + O` | Recargar komorebi / whkd |
| `Win + Shift + T` | Reacomodar ventanas (retile) |
| `Win + Shift + Y` | Recargar YASB |
| `Win + P` | Pausar komorebi |
## Terminal: pokefetch

Igual que en Omarchy: cada terminal nueva muestra un pokémon al azar (1/32 shiny) a la izquierda y fastfetch a la derecha. `pokefetch pikachu` muestra uno puntual. Si el pokémon no entra en alto o ancho junto a la info, sale solo la info.

- `terminal/pokefetch.ps1` -> `~/.local/bin/pokefetch.ps1`; `terminal/fastfetch.jsonc` -> `~/.config/fastfetch/config.jsonc`.
- `terminal/Microsoft.PowerShell_profile.ps1` -> perfil de Windows PowerShell. Corre pokefetch solo en terminales interactivas (no con `-Command`/`-File`).
- `install.ps1` clona el arte de [pokemon-colorscripts](https://gitlab.com/phoneybadger/pokemon-colorscripts) en `~/.local/share/pokemon-colorscripts`, pone la politica de ejecucion `RemoteSigned` (CurrentUser; sin eso Windows no carga el perfil) y la fuente `JetBrainsMono NF` en Windows Terminal (los iconos son de Nerd Font).
- La primera vez arma la lista de pokémon que entran en alto (`~/.cache/pokefetch`) y tarda unos segundos; despues es instantaneo.

## Juegos

komorebi ignora todo lo que corre desde `steamapps\common`, `Epic Games\` y `Riot Games\`, mas las clases `UnrealWindow`, `UnityWndClass` y `SDL_app` (CS2). La barra se oculta en pantalla completa. Los atajos usan Win con whkd (sin AutoHotkey, que choca con anti-cheats como FACEIT y Vanguard), asi que `Alt + Enter` queda libre para pantalla completa en los juegos.

## Gotchas

- El slide entre workspaces necesita komorebi nightly (0.1.42): la 0.1.41 no conoce la animacion `workspace`. `install.ps1` baja el zip oficial a `%LOCALAPPDATA%\komorebi-nightly\bin`, verifica el checksum y no toca la 0.1.41 de winget. Para actualizarlo: `komorebic stop --whkd --masir`, borrar esa carpeta `bin` y correr `scripts/start-komorebi.ps1 -Install`. Cuando salga una estable con el slide, volver a winget. Para volver a la 0.1.41: borrar `bin` y dejar `"animation": { "enabled": false }`.
- Bugs abiertos del nightly: flash negro de 1 o 2 cuadros al terminar el slide en ventanas Chromium ([#1796](https://github.com/LGUG2Z/komorebi/issues/1796)) y la imagen de una ventana cerrada que a veces queda pegada hasta reiniciar komorebi ([#1781](https://github.com/LGUG2Z/komorebi/issues/1781)).
- whkd no acepta nombres de proceso con guion en los bloques por app, y despues de un bloque `[ ]` tiene que haber al menos un atajo normal.
- Claude Desktop usa `WS_EX_LAYERED`: esta en `layered_applications` + `manage_rules`. La regla de `manage_rules` pide exe y clase (`Chrome_WidgetWin_1`): solo por exe, komorebi tambien gestionaba su ventana auxiliar de IME (`MSCTFIME UI`), que no dibuja nada y dejaba un hueco vacio en un workspace.
- `komorebic replace-configuration` agrega reglas pero no saca las viejas, y junta todas las ventanas en el workspace 1 de cada monitor. Para sacar o cambiar una regla hay que reiniciar komorebi; al arrancar restaura el estado guardado, asi que una ventana que ya estaba gestionada sigue ahi hasta que se cierra su app.
- Si quedan huecos arriba/abajo despues de usar komorebi-bar: `komorebic monitor-work-area-offset <n> 0 0 0 0`.
- Flow Launcher: desactivar "Dialog Jump" (`EnableDialogJump: false`). Su atajo Alt+G choca con otro programa y el aviso de error bloquea el buscador, asi que el buscador parece no andar.
- Tecla Win: whkd la captura antes que Windows, pero `install.ps1` igual apaga Snap (libera `Win + flechas`) y, corriendo como administrador, pone `NoWinKeys=1` (apaga los atajos Win de Explorer; reiniciar Explorer). `Win + L` no se puede capturar.
- `Win + Space`: Windows lo reserva para el idioma del teclado y Flow no puede registrarlo ("Failed to register hotkey"). Lo toma whkd, que relanza Flow (una segunda instancia le muestra la ventana; se cierra con `Esc`), pero tarda ~1,4 s: ~0,3 s la PowerShell que abre whkd y ~1,1 s la segunda instancia. Por eso el atajo propio de Flow es `Alt + Space`, que abre al instante. Para editar su `Settings.json` a mano, cerrar Flow forzado: al cerrarse normal guarda encima la config en memoria.
- Flow Launcher va en `ignore_rules` de komorebi: como flotante, komorebi le achica la ventana.
- Las ventanas nuevas se abren donde Windows las crea (ultima posicion o monitor principal), no donde estas. `scripts/open-on-cursor-monitor.ps1` escucha los eventos de komorebi (`subscribe-pipe`) y mueve cada ventana nueva al monitor del mouse.
- Con masir (foco sigue al mouse), cambiar de monitor con el teclado hacia un workspace vacio dejaba el cursor en el otro monitor y masir devolvia el foco ahi (Alt+2 cambiaba el workspace del monitor equivocado). Fix: `mouse_follows_focus: true` y el mismo script centra el cursor en el monitor enfocado cuando no hay ventana.
- masir solo cambia el foco si la ventana enfocada tambien es gestionada. En un workspace vacio komorebi enfoca el escritorio, asi que al pasar el mouse al otro monitor no se enfocaba nada. `scripts/focus-from-desktop.ps1` cubre ese caso: con el foco en el escritorio, enfoca la ventana gestionada bajo el cursor (`-SelfTest` corre sus asserts).
- komorebi solo tilea el workspace visible de cada monitor: una ventana que se manda a un workspace oculto (reglas, `enforce-workspace-rules`) conserva el tamano que traia y se reacomoda recien al entrar ahi; `komorebic retile` tampoco toca los ocultos. `scripts/open-layout.ps1` por eso entra una vez a cada workspace adonde mando ventanas y vuelve al que estabas (y el cursor a su lugar): un parpadeo corto al final del atajo, y despues ya esta todo acomodado.
- Una ventana minimizada en un workspace oculto sigue gestionada por komorebi, que le da el foco al entrar ahi. Si su posicion guardada cae en el otro monitor, komorebi salta a ese monitor (`Win + 0` en la notebook saltaba al Samsung por Docker); al salir, Windows le puede pasar el foco a una ventana del otro monitor. Minimizada con el workspace visible, komorebi la suelta: por eso `scripts/open-layout.ps1` minimiza Docker y OpenVPN durante ese recorrido.
