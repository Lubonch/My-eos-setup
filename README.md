# My eos-setup — Branch `benchmark-iso` (ISO de benchmarking con KDE)

Branch **autocontenido** para generar una **ISO de EndeavourOS de benchmarking** con **KDE Plasma** (escritorio default de EndeavourOS) y todas las tools de benchmark/stress preinstaladas. **Este branch jamás se mergea a `main`.**

## Uso

```bash
# Clonar directo el branch
git clone -b benchmark-iso https://github.com/Lubonch/My-eos-setup.git
cd My-eos-setup

./setup.sh                    # Todo: clona + AUR (6 paquetes) + ISO (perfil benchmark)
./setup.sh --aur-only         # Solo compilar paquetes AUR (cache en aur-cache/)
./setup.sh --iso-only         # Solo buildear la ISO (AUR ya compilados)
./setup.sh --clean            # Borrar repo clonado y cache
./setup.sh --profile benchmark  # Perfil por defecto (no hace falta pasarlo)
```

Requisitos: `archiso`, `squashfs-tools`, `yay`. ~30GB libres en disco.

## Estructura

| Archivo | Descripción |
|---------|-------------|
| `setup.sh` | Builder de la ISO: clona EndeavourOS-ISO, parchea (mantiene KDE), compila AUR con cache y genera `out/*.iso` |
| `profiles/benchmark.conf` | Perfil benchmark: 6 AUR + paquetes extra (tools de benchmark) sobre KDE Plasma |
| `dotfiles/` | Dotfiles para `/etc/skel/` de la ISO: bashrc, gitconfig, gtkrc-2.0 |
| `user_commands.bash` | Comandos de post-instalación que corre Calamares |

## Tools de benchmark incluidas

- **CPU**: geekbench, sysbench, stress-ng, 7zip, blender-benchmark
- **GPU**: unigine-superposition, glmark2, vkmark, gputest, basemark, mangohud, nvtop
- **Suite**: phoronix-test-suite
- **Info hardware**: hardinfo2, cpufetch, btop, mesa-utils, openssl

## Fixes aplicados automáticamente por setup.sh

- **KDE Plasma**: el perfil benchmark **no toca el escritorio**; mantiene el KDE Plasma default del ISO EndeavourOS (solo agrega las tools de benchmark).
- **Conflicto skel**: los `.gtkrc-2.0`/`.gitconfig`/`.bashrc` copiados a `airootfs/etc/skel/` se agregan al `--overwrite` de `run_before_squashfs.sh` (el paquete `endeavouros-skel-liveuser` los pisa).
- **Dependencias AUR**: `mullvad-vpn-bin` requiere `mullvad-vpn-daemon-bin` y otras cadenas → se compilan en orden y se instalan juntas con `pacman -Udd`.

## Diferencia con el branch `eos-setup-iso`

`eos-setup-iso` arma la ISO diaria (KDE Plasma + apps de uso diario). `benchmark-iso` arma una ISO con KDE Plasma + tools de benchmark corriendo el mismo `setup.sh` parametrizado con perfil `benchmark`.