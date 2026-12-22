#!/usr/bin/env bash
# ============================================================
# setup.sh — SCRIPT MAESTRO UNIFICADO (branch: unified)
# Repo: https://github.com/Lubonch/My-eos-setup
# ============================================================
#
# 3 MODOS:
#   ./setup.sh                 → POST-INSTALL EndeavourOS (por defecto)
#   ./setup.sh --daily         → Buildea ISO "Daily EndeavourOS <fecha>.iso"
#   ./setup.sh --benchmark     → Buildea ISO "Benchmark EndeavourOS <fecha>.iso"
#
# FLAGS AUXILIARES (conservados de los scripts originales):
#   Post-install:   --list | --only cat1,cat2 | --dry-run | --no-dotfiles
#   ISO builder:    --aur-only | --iso-only | --clean | --profile NOMBRE
#   (el builder también acepta --aur-only/--iso-only/--clean, ver setup_master)
#
# opencode: el CLI (~/.opencode/bin) se instala en el post-install si falta.
# ============================================================

set -euo pipefail

# ────────────────────────────────────────────────────────────
# Helpers comunes (una sola definición para ambos modos)
# ────────────────────────────────────────────────────────────
RED='\033[0;31m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'
BLUE='\033[0;34m'; CYAN='\033[0;36m'; NC='\033[0m'

log()  { echo -e "${GREEN}[+]${NC} $*"; }
warn() { echo -e "${YELLOW}[!]${NC} $*"; }
err()  { echo -e "${RED}[x]${NC} $*"; }
info() { echo -e "${BLUE}[i]${NC} $*"; }

# ============================================================
# MODO 1 — POST-INSTALL (herencia del branch main)
# ============================================================

# Categorías (archivos en packages/). Índice → "archivo|descripción"
declare -A CATEGORIES=(
    [system]="system|Paquetes base del sistema (kernel, filesystem, ISO, etc)"
    [gaming]="gaming|Steam, Proton, protontricks, Lutris, lanzadores"
    [gamedev]="gamedev|Godot, GameMaker"
    [dev]="development|Docker, .NET, Python, VS Code, DBeaver, agentes IA"
    [browsers]="browsers|Firefox, Edge Stable/Beta/Canary, Chrome"
    [comms]="communication|Vesktop, Teams, Telegram, Thunderbird, ZapZap, Discord"
    [vpn]="vpn-network|Mullvad, Proton VPN, AnyConnect, ZeroTier, Rclone"
    [media]="multimedia|OBS, Handbrake, GIMP, Kodi, MKVToolNix, Olive"
    [util]="utilities|fastfetch, htop, GParted, qBittorrent, FileZilla, Ventoy, VirtualBox"
    [desktop]="desktop-hardware|Drivers AMD, Vulkan, Omnissa, Parsec, Remmina, opencode-desktop"
    [kde]="desktop-kde|KDE Plasma: sddm-kcm, kwalletmanager (solo si KDE)"
    [anime]="anime|Trackma"
    [fonts]="fonts-other|ttf-vista-fonts, gtk2-compat, herramientas varias"
)

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PACKAGES_DIR="$SCRIPT_DIR/packages"
DOTFILES_DIR="$SCRIPT_DIR/dotfiles"
PI_LOG_FILE="/tmp/eos-postinstall-$(date +%Y%m%d-%H%M%S).log"

pi_is_installed() {
    pacman -Qi "$1" &>/dev/null
}

pi_is_kde() {
    local de
    de="${XDG_CURRENT_DESKTOP:-}${DESKTOP_SESSION:-}"
    [[ "${de,,}" == *kde* || "${de,,}" == *plasma* ]] || pacman -Qi plasma-desktop &>/dev/null
}

pi_detect_desktop() {
    if command -v xfce4-session &>/dev/null; then echo "XFCE"

        elif command -v gnome-session &>/dev/null; then echo "GNOME"
    elif command -v startplasma-x11 &>/dev/null || command -v startplasma-wayland &>/dev/null; then
        echo "KDE"
    elif command -v i3 &>/dev/null; then echo "i3"
    elif command -v sway &>/dev/null; then echo "Sway"
    else
        echo "desconocido"
    fi
}

pi_show_categories() {
    echo -e "\n${CYAN}Categorías disponibles:${NC}\n"
    local key
    for key in $(echo "${!CATEGORIES[@]}" | tr ' ' '\n' | sort); do
        IFS='|' read -r file desc <<< "${CATEGORIES[$key]}"
        [[ -f "$PACKAGES_DIR/$file.txt" ]] && echo -e "  ${GREEN}$key${NC} -> $desc"
    done
    echo ""
}

pi_check_deps() {
    if ! command -v pacman &>/dev/null; then
        err "Esto es para Arch/EndeavourOS (pacman no encontrado)"
        exit 1
    fi
    if [[ $EUID -eq 0 ]]; then
        err "No correr como root. El script usa sudo cuando necesita."
        exit 1
    fi
}

pi_install_yay() {
    if command -v yay &>/dev/null; then
        log "yay ya instalado"
    else
        log "Instalando yay (AUR helper)..."
        sudo pacman -S --needed --noconfirm yay
    fi
}

pi_install_pacman_packages() {
    local category_file="$1"
    local list_file="$PACKAGES_DIR/${category_file}.txt"

    if [[ ! -f "$list_file" ]]; then
        warn "Archivo no encontrado: $list_file"
        return
    fi

    local packages=()
    while IFS= read -r line; do
        [[ "$line" == "# --- AUR ---" ]] && break
        line="${line%%#*}"
        line="${line// /}"
        [[ -n "$line" ]] && packages+=("$line")
    done < "$list_file"

    if [[ ${#packages[@]} -eq 0 ]]; then
        return
    fi

    log "Instalando ${#packages[@]} paquetes pacman de [$category_file]..."
    local to_install=()
    local pkg
    for pkg in "${packages[@]}"; do
        if ! pi_is_installed "$pkg"; then
            to_install+=("$pkg")
        fi
    done

    if [[ ${#to_install[@]} -eq 0 ]]; then
        log "  Todos ya instalados, nada que hacer"
        return
    fi

    log "  Paquetes a instalar: ${to_install[*]}"
    sudo pacman -S --needed --noconfirm "${to_install[@]}" 2>&1 | tee -a "$PI_LOG_FILE"
}

pi_install_aur_packages() {
    local category_file="$1"
    local list_file="$PACKAGES_DIR/${category_file}.txt"

    if [[ ! -f "$list_file" ]]; then
        return
    fi

    local packages=()
    while IFS= read -r line; do
        line="${line%%#*}"
        line="${line// /}"
        [[ -n "$line" ]] && packages+=("$line")
    done < <(awk '/^# --- AUR ---/,0' "$list_file" | tail -n +2)

    if [[ ${#packages[@]} -eq 0 ]]; then
        return
    fi

    log "Instalando ${#packages[@]} paquetes AUR de [$category_file]..."
    local to_install=()
    local pkg
    for pkg in "${packages[@]}"; do
        if ! pi_is_installed "$pkg"; then
            to_install+=("$pkg")
        fi
    done

    if [[ ${#to_install[@]} -eq 0 ]]; then
        log "  Todos ya instalados, nada que hacer"
        return
    fi

    log "  Paquetes AUR a instalar: ${to_install[*]}"
    yay -S --needed --noconfirm "${to_install[@]}" 2>&1 | tee -a "$PI_LOG_FILE"
}

pi_install_category() {
    local key="$1"
    local file="${CATEGORIES[$key]%%|*}"

    if [[ "$file" == "desktop-kde" ]] && ! pi_is_kde; then
        local de
        de=$(pi_detect_desktop)
        warn "Escritorio detectado: ${de:-desconocido} - saltando paquetes KDE"
        return
    fi

    echo -e "\n${CYAN}━━━ Instalando: $key ━━━${NC}"
    pi_install_pacman_packages "$file"
    pi_install_aur_packages "$file"
}

pi_copy_dotfiles() {
    log "Copiando dotfiles..."
    [[ -f "$DOTFILES_DIR/bashrc" ]] && cp "$DOTFILES_DIR/bashrc" "$HOME/.bashrc"
    [[ -f "$DOTFILES_DIR/gitconfig" ]] && cp "$DOTFILES_DIR/gitconfig" "$HOME/.gitconfig"
    [[ -f "$DOTFILES_DIR/gtkrc-2.0" ]] && cp "$DOTFILES_DIR/gtkrc-2.0" "$HOME/.gtkrc-2.0"
    log "Dotfiles copiados"
}

pi_install_opencode_cli() {
    if command -v opencode &>/dev/null || [[ -x "$HOME/.opencode/bin/opencode" ]]; then
        log "opencode CLI ya instalado"
        return
    fi
    log "Instalando opencode CLI (~/.opencode/bin)..."
    curl -fsSL https://opencode.ai/install | bash 2>&1 | tee -a "$PI_LOG_FILE"
    export PATH="$HOME/.opencode/bin:$PATH"
    if command -v opencode &>/dev/null; then
        log "opencode CLI instalado: $(command -v opencode)"
    else
        warn "  [!] opencode no quedó en PATH, revisá ~/.opencode/bin (el bashrc ya lo agrega en login)"
    fi
}

pi_run() {
    local categories_to_install=()
    local dry_run=0
    local copy_dotfiles=1

    while [[ $# -gt 0 ]]; do
        case "$1" in
            --list)
                pi_show_categories
                exit 0
                ;;
            --only)
                IFS=',' read -ra categories_to_install <<< "$2"
                shift 2
                ;;
            --dry-run)
                dry_run=1
                shift
                ;;
            --no-dotfiles)
                copy_dotfiles=0
                shift
                ;;
            --help|-h)
                echo "Uso: $0 [--list] [--only cat1,cat2] [--dry-run] [--no-dotfiles]"
                echo "  --list          Muestra categorías disponibles"
                echo "  --only cat1,...  Solo instala categorías específicas"
                echo "  --dry-run       Simula sin instalar nada"
                echo "  --no-dotfiles   No copia los dotfiles"
                exit 0
                ;;
            *)
                err "Opción desconocida: $1"
                exit 1
                ;;
        esac
    done

    echo -e "${CYAN}"
    echo "╔══════════════════════════════════════╗"
    echo "║   EndeavourOS Post-Install Setup     ║"
    echo "╚══════════════════════════════════════╝"
    echo -e "${NC}"

    pi_check_deps

    log "Pidiendo password de sudo una sola vez..."
    sudo -v

    local de
    de=$(pi_detect_desktop)
    if [[ -n "$de" && "$de" != "desconocido" ]]; then
        info "Escritorio detectado: $de"
    else
        warn "No se detectó escritorio - se saltarán paquetes de entorno de escritorio"
    fi

    pi_install_yay
    pi_install_opencode_cli

    if [[ ${#categories_to_install[@]} -eq 0 ]]; then
        local key
        for key in $(echo "${!CATEGORIES[@]}" | tr ' ' '\n' | sort); do
            pi_install_category "$key"
        done
    else
        local cat
        for cat in "${categories_to_install[@]}"; do
            cat=$(echo "$cat" | xargs)
            if [[ -v "CATEGORIES[$cat]" ]]; then
                pi_install_category "$cat"
            else
                warn "Categoría '$cat' no encontrada, saltando..."
            fi
        done
    fi

    if [[ "$copy_dotfiles" -eq 1 ]]; then
        pi_copy_dotfiles
    fi

    echo -e "\n${GREEN}╔══════════════════════════════════════╗"
    echo "║         Instalación completa!        ║"
    echo "╚══════════════════════════════════════╝${NC}"
    echo -e "\nLog guardado en: $PI_LOG_FILE\n"
}

# ============================================================
# MODO ISO BUILDER (herencia de eos-setup-iso / benchmark-iso)
# ============================================================

ISO_BASE_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ISO_DIR="$ISO_BASE_DIR/EndeavourOS-ISO"
AUR_CACHE_DIR="$ISO_BASE_DIR/aur-cache"
AUR_BUILD_DIR="/tmp/eos-aur-build"
ISO_BUILD_LOGS="$ISO_BASE_DIR/builds"
ISO_MODE="all"
ISO_PROFILE="${PROFILE:-benchmark}"

iso_profile_file() {
    echo "$ISO_BASE_DIR/profiles/${ISO_PROFILE}.conf"
}

iso_check_deps() {
    local missing=0
    for cmd in git mkarchiso yay; do
        if ! command -v "$cmd" &>/dev/null; then
            warn "Falta: $cmd"
            missing=1
        fi
    done
    if [[ "$missing" -eq 1 ]]; then
        err "Faltan dependencias. Instalá: sudo pacman -S --needed archiso git squashfs-tools yay"
        exit 1
    fi
}

iso_clone_and_patch() {
    if [[ -d "$ISO_DIR" ]]; then
        log "EndeavourOS-ISO ya existe"
        return
    fi

    log "Clonando EndeavourOS-ISO..."
    git clone https://github.com/endeavouros-team/EndeavourOS-ISO.git "$ISO_DIR"
    cd "$ISO_DIR"

    log "Ejecutando prepare.sh..."
    ./prepare.sh

    local profile_file
    profile_file=$(iso_profile_file)
    if [[ ! -f "$profile_file" ]]; then
        err "Perfil no encontrado: $profile_file"
        exit 1
    fi
    source "$profile_file"
    log "Perfil cargado: ${PROFILE_NAME:-$ISO_PROFILE}"

    log "Agregando paquetes del perfil a packages.x86_64..."
    echo "$PACKMAN_EXTRAS" >> packages.x86_64

    log "Agregando dotfiles a airootfs/etc/skel/..."
    mkdir -p airootfs/etc/skel
    cp "$ISO_BASE_DIR/dotfiles/bashrc"   airootfs/etc/skel/.bashrc
    cp "$ISO_BASE_DIR/dotfiles/gitconfig" airootfs/etc/skel/.gitconfig
    cp "$ISO_BASE_DIR/dotfiles/gtkrc-2.0" airootfs/etc/skel/.gtkrc-2.0

    log "Agregando user_commands.bash..."
    cp "$ISO_BASE_DIR/user_commands.bash" airootfs/root/

    log "Parcheando run_before_squashfs.sh (conflicto skel con dotfiles)..."
    sed -i 's|"/etc/skel/\.bashrc"|"/etc/skel/.bashrc","/etc/skel/.gtkrc-2.0","/etc/skel/.gitconfig"|' run_before_squashfs.sh
    grep -q '.gtkrc-2.0' run_before_squashfs.sh || warn "  [!] No se pudo verificar el parche de skel, revisá run_before_squashfs.sh"

    log "Parcheando pacman -U local packages (skip deps, resueltas en el batch)..."
    sed -i 's|pacman -U --noconfirm --needed -- "/root/packages/|pacman -Udd --noconfirm --needed -- "/root/packages/|' run_before_squashfs.sh
    grep -q 'pacman -Udd' run_before_squashfs.sh || warn "  [!] No se pudo parchear pacman -Udd, revisá run_before_squashfs.sh"

    configure_profile

    log "Repo parcheado correctamente."
}

iso_build_aur_packages() {
    local pkg_dir="$ISO_DIR/airootfs/root/packages"
    mkdir -p "$pkg_dir"
    mkdir -p "$AUR_CACHE_DIR"
    mkdir -p "$AUR_BUILD_DIR"
    mkdir -p "$ISO_BUILD_LOGS"

    local profile_file
    profile_file=$(iso_profile_file)
    local aur_list=()
    if [[ ! -f "$profile_file" ]]; then
        err "Perfil no encontrado: $profile_file"
        exit 1
    fi
    source "$profile_file"
    aur_list=("${AUR_PACKAGES[@]}")

    if [[ ${#aur_list[@]} -eq 0 ]]; then
        log "Sin paquetes AUR definidos en el perfil $ISO_PROFILE"
        return
    fi

    local total=${#aur_list[@]}
    local current=0

    for pkg in "${aur_list[@]}"; do
        current=$((current + 1))

        local cached
        cached=$(ls "$AUR_CACHE_DIR/${pkg}-"*.pkg.tar.zst 2>/dev/null | head -1) || true
        if [[ -n "$cached" ]]; then
            log "[$current/$total] $pkg - ya compilado en cache, copiando"
            cp "$cached" "$pkg_dir/"
            continue
        fi

        log "[$current/$total] Compilando $pkg..."
        cd "$AUR_BUILD_DIR"
        rm -rf "$pkg"

        if ! git clone --depth 1 "https://aur.archlinux.org/${pkg}.git" "$pkg" 2>/dev/null; then
            warn "  [!] Error clonando $pkg, saltando..."
            continue
        fi

        cd "$pkg"
        if makepkg -s --noconfirm --needed 2>&1 | tee "$ISO_BUILD_LOGS/${pkg}.log"; then
            cp *.pkg.tar.zst "$pkg_dir/"
            cp *.pkg.tar.zst "$AUR_CACHE_DIR/"
            log "  [OK] $pkg compilado (también guardado en cache)"
        else
            warn "  [!] Error compilando $pkg - log en $ISO_BUILD_LOGS/${pkg}.log"
        fi

        cd "$AUR_BUILD_DIR"
        rm -rf "$pkg"
    done
}

iso_build_iso() {
    cd "$ISO_DIR"

    log "Buildeando ISO (puede tomar 15-45 min)..."
    local out_name
    out_name="$(date +%Y%m%d-%H%M)"
    sudo ./mkarchiso -v "." 2>&1 | tee "$ISO_BUILD_LOGS/eosiso_${out_name}.log"

    local iso_file
    iso_file=$(ls -t out/*.iso 2>/dev/null | head -1)
    if [[ -n "$iso_file" ]]; then
        local label="Daily"
        [[ "$ISO_PROFILE" == "benchmark" ]] && label="Benchmark"
        local dest="$ISO_BASE_DIR/${label} EndeavourOS ${out_name}.iso"
        cp "$iso_file" "$dest"
        log "ISO creada:"
        ls -lh "$dest"
    else
        err "No se encontró la ISO en out/. Revisá el log eosiso_${out_name}.log"
        exit 1
    fi
}

iso_run() {
    local aur_only=0
    local iso_only=0
    local clean=0

    # Aceptar también las formas --aur-only/--iso-only/--clean para compat
    for arg in "$@"; do
        case "$arg" in
            --aur-only)   aur_only=1 ;;
            --iso-only)   iso_only=1 ;;
            --clean)      clean=1 ;;
            --help|-h)
                echo "Uso: $0 [--daily|--benchmark] [--aur-only|--iso-only|--clean] [--profile NOMBRE]"
                exit 0
                ;;
        esac
    done

    if [[ "$clean" -eq 1 ]]; then
        rm -rf "$ISO_DIR" "$AUR_CACHE_DIR"
        warn "Cache y repo ISO eliminados. Volvé a correr el modo ISO."
        exit 0
    fi

    iso_check_deps

    if [[ "$aur_only" -eq 1 ]]; then
        iso_clone_and_patch
        iso_build_aur_packages
        log "AUR terminado. Luego corré el modo ISO con --iso-only"
        exit 0
    fi

    if [[ "$iso_only" -eq 1 ]]; then
        iso_build_iso
        exit 0
    fi

    iso_clone_and_patch
    iso_build_aur_packages
    iso_build_iso
}

# ============================================================
# MASTER — dispatch de modos
# ============================================================

usage() {
    echo "Uso: $0 [MODO] [FLAGS]"
    echo ""
    echo "MODOS:"
    echo "  (sin modo)          POST-INSTALL EndeavourOS (por defecto)"
    echo "  --daily             Buildea ISO 'Daily EndeavourOS <fecha>.iso'"
    echo "  --benchmark         Buildea ISO 'Benchmark EndeavourOS <fecha>.iso'"
    echo ""
    echo "FLAGS POST-INSTALL:"
    echo "  --list              Muestra categorías disponibles"
    echo "  --only cat1,cat2    Solo instala esas categorías"
    echo "  --dry-run           Simula sin instalar nada"
    echo "  --no-dotfiles       No copia los dotfiles"
    echo ""
    echo "FLAGS ISO BUILDER:"
    echo "  --aur-only          Solo compila los paquetes AUR del perfil"
    echo "  --iso-only          Solo buildea la ISO (AUR ya compilados)"
    echo "  --clean             Borra repo ISO y cache"
    echo "  --profile NOMBRE    Perfil: daily | benchmark"
    echo ""
    echo "EJEMPLOS:"
    echo "  ./setup.sh                    # post-install completo"
    echo "  ./setup.sh --list             # ver categorías"
    echo "  ./setup.sh --daily            # ISO daily"
    echo "  ./setup.sh --benchmark --aur-only   # solo AUR del perfil benchmark"
}

main() {
    # == ISO BUILDER ==
    case "${1:-}" in
        --daily|--benchmark)
            ISO_PROFILE="${1#--}"
            shift
            iso_run "$@"
            exit 0
            ;;
        --profile)
            if [[ -z "${2:-}" ]]; then
                err "Falta el nombre del perfil (daily | benchmark)"
                exit 1
            fi
            ISO_PROFILE="$2"
            shift 2
            local rest=("$@")
            if [[ "${rest[0]:-}" == --daily || "${rest[0]:-}" == --benchmark ]]; then
                rest=("${rest[@]:1}")
            fi
            iso_run "${rest[@]}"
            exit 0
            ;;
        --aur-only|--iso-only|--clean)
            iso_run "$@"
            exit 0
            ;;
    esac

    # == POST-INSTALL (por defecto, cualquier otra cosa) ==
    pi_run "$@"
}

main "$@"
