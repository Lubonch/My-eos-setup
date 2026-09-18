# My-eos-setup

Automatización para **EndeavourOS**: script maestro con **3 modos** para (1) post-install del sistema, (2) build de una **ISO "Daily EndeavourOS"** y (3) build de una **ISO "Benchmark EndeavourOS"** — todo fusionado en un único repo/branch `unified`.

> Repo: https://github.com/Lubonch/My-eos-setup · Branch: `unified` (merge de `main` + `eos-setup-iso` + `benchmark-iso`)

## Script maestro: `setup.sh`

Un solo script, tres modos. El dispatch es automático por primer argumento:

```bash
./setup.sh                  # POST-INSTALL EndeavourOS (modo por defecto)
./setup.sh --daily          # Buildea ISO "Daily EndeavourOS <fecha>.iso"
./setup.sh --benchmark      # Buildea ISO "Benchmark EndeavourOS <fecha>.iso"
```

`install.sh` se conserva como **shim → setup.sh** para no romper workflows previos que usaban `./install.sh`.

### Modo 1 — POST-INSTALL (por defecto)

Detecta el escritorio, instala `yay`, opencode (CLI + desktop), y por cada categoría instala los paquetes **pacman** y **AUR** que no estén ya instalados. Log en `/tmp/eos-postinstall-*.log`.

```bash
./setup.sh --list             # Muestra categorías disponibles
./setup.sh --only dev,gaming  # Instala solo esas categorías
./setup.sh --dry-run          # Simula sin instalar nada
./setup.sh --no-dotfiles      # No copia los dotfiles
```

Las categorías abajo usan archivos en `packages/*.txt` — lista pacman + sección `# --- AUR ---`:

| Categoría | Archivo | Contenido |
|---|---|---|
| `system` | `system.txt` | Base del sistema |
| `gaming` | `gaming.txt` | Steam, Proton, protontricks |
| `gamedev` | `gamedev.txt` | Godot Mono, Blender |
| `dev` | `development.txt` | Docker, .NET, Python, VS Code, DBeaver |
| `browsers` | `browsers.txt` | Edge Stable + Beta |
| `comms` | `communication.txt` | Vesktop, Teams, Telegram, Thunderbird |
| `vpn` | `vpn-network.txt` | Mullvad, ZeroTier, Rclone |
| `media` | `multimedia.txt` | OBS, Handbrake, GIMP, Inkscape, MKVToolNix, Olive |
| `util` | `utilities.txt` | fastfetch, htop, GParted, qBittorrent, FileZilla, Timeshift, KeePassXC |
| `desktop` | `desktop-hardware.txt` | AMD, Vulkan, Omnissa, Parsec, **opencode-desktop-bin** |
| `fonts` | `fonts-other.txt` | ttf-vista-fonts, gtk2-compat, varias |

> **opencode**: el post-install instala el **CLI** (`~/.opencode/bin`, vía instalador oficial) si falta, y `desktop-hardware.txt` ya trae `opencode-desktop-bin` (AUR desktop). El PATH `~/.opencode/bin` ya está en `dotfiles/bashrc`.

### Modo 2 y 3 — Builder ISO (EndeavourOS-ISO + archiso)

```bash
./setup.sh --daily            # ISO "Daily EndeavourOS <fecha>.iso"
./setup.sh --benchmark        # ISO "Benchmark EndeavourOS <fecha>.iso"

# Flags auxiliares del builder (conservados)
./setup.sh --daily --aur-only   # Solo compila los paquetes AUR del perfil
./setup.sh --daily --iso-only   # Solo buildea la ISO (AUR ya listos)
./setup.sh --benchmark --clean  # Borra repo ISO + cache y empieza de cero
./setup.sh --benchmark --profile benchmark   # Perfil explícito (benchmark/daily)
```

El builder: clona `EndeavourOS-ISO`, corre `prepare.sh`, agrega los paquetes del perfil (`profiles/*.conf` → `[packages]`/`[aur_packages]`), coloca los dotfiles en `airootfs/etc/skel` (con el punto de dotfile) y `user_commands.bash` en `airootfs/root/`, compila los AUR del perfil (`makepkg`) y buildea con `mkarchiso`. Salida en `out/` y copiada a `Daily/Benchmark EndeavourOS <fecha>.iso`.

| Perfil | Archivo | Uso |
|---|---|---|
| `daily` | `profiles/daily.conf` | Daily driver KDE Plasma |
| `benchmark` | `profiles/benchmark.conf` | Benchmarking KDE Plasma (ignora i3, usa KDE) |

## Estructura del repo

```
My-eos-setup/
├── setup.sh                  # Script maestro: 3 modos (post-install + ISO daily/benchmark)
├── install.sh                # Shim → setup.sh (retrocompat)
├── config.conf               # Categorías → archivos en packages/
├── profiles/
│   ├── daily.conf            # Perfil ISO daily (KDE)
│   └── benchmark.conf        # Perfil ISO benchmark (KDE)
├── packages/*.txt            # Categorías post-install (pacman + sección AUR)
├── dotfiles/
│   ├── bashrc                # Sin punto en repo (post-install → ~/.bashrc)
│   ├── gitconfig             # → ~/.gitconfig
│   └── gtkrc-2.0             # → ~/.gtkrc-2.0
├── user_commands.bash        # Comandos post-arme del builder ISO
└── README.md
```

## Requisitos

- **Post-install**: EndeavourOS ya instalado, cuenta con sudo, `pacman`. `yay` se instala automáticamente.
- **Builder ISO**: `archiso` (`pacman -S --needed archiso git squashfs-tools yay`), conexión para `git clone`, y `mkarchiso` vía sudo (15–45 min).

## Seguridad

- Muestra cada comando con sudo/yay y pide confirmación.
- El log de la instalación queda en `/tmp/eos-postinstall-*.log`.
