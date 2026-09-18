#!/usr/bin/env bash
# ============================================================
# install.sh — SHIM DE RETROCOMPATIBILIDAD
# ============================================================
# EndeavourOS Post-Install (flujo histórico de main).
#
# Ahora todo lo hace setup.sh (maestro unificado de 3 modos).
# Este archivo se mantiene como alias para no romper workflows
# que ya usaban `./install.sh`.
#
# Uso: ./install.sh [mismas opciones que setup.sh modo post-install]
# ============================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

exec "$SCRIPT_DIR/setup.sh" "$@"
