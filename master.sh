#!/usr/bin/env bash
set -euo pipefail

# Resolve the directory where master.sh lives so it works regardless of where it is called from
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

CHOICE_RAW=""
TARGET_DIR=""

if [ "$#" -ge 1 ]; then
    LOWER_ARG1="$(printf '%s' "$1" | tr '[:upper:]' '[:lower:]')"
    case "$LOWER_ARG1" in
        wrf|mpas|both)
            CHOICE_RAW="$LOWER_ARG1"
            TARGET_DIR="${2:-$PWD}"
            ;;
        *)
            TARGET_DIR="$1"
            ;;
    esac
else
    TARGET_DIR="$PWD"
fi

if [ -z "$CHOICE_RAW" ]; then
    echo "Select which model stack to install:"
    echo "  1) WRF  (WRF-ARW, WPS, WRFDA, dependencies, and WPS_GEOG)"
    echo "  2) MPAS (MPAS-Model init_atmosphere & atmosphere, dependencies, and static data)"
    echo "  3) BOTH (WRF + WPS + WRFDA + MPAS + all dependencies)"
    while true; do
        read -rp "Enter choice [1, 2, or 3]: " MENU_CHOICE
        case "$MENU_CHOICE" in
            1) CHOICE_RAW="wrf"; break ;;
            2) CHOICE_RAW="mpas"; break ;;
            3) CHOICE_RAW="both"; break ;;
            *) echo "Invalid input. Enter 1, 2, or 3." ;;
        esac
    done
fi

# Optional target directory argument (defaults to current working directory)
mkdir -p "$TARGET_DIR"
TARGET_DIR="$(cd "$TARGET_DIR" && pwd)"

DEP_SCRIPT="$SCRIPT_DIR/build_dependencies.sh"
MOD_FILE="$TARGET_DIR/.modelmodules"
#SRC_SCRIPT="$SCRIPT_DIR/get_wrf_sources.sh"
#CMP_SCRIPT="$SCRIPT_DIR/compile_wrf_wps_wrfda.sh"
LOG_FILE="$TARGET_DIR/setup_${CHOICE_RAW}_$(date +%Y%m%d_%H%M%S).log"


[ -f "$DEP_SCRIPT" ] || { echo "ERROR: Missing $DEP_SCRIPT" >&2; exit 1; }
chmod +x "$DEP_SCRIPT"

#Intalattion of WRF, WPS, WPS and WPS_GEOG 
install_wrf() {
    local src_script="$SCRIPT_DIR/get_wrf_sources.sh"
    local cmp_script="$SCRIPT_DIR/compile_wrf_wps_wrfda.sh"
    for s in "$src_script" "$cmp_script"; do
        [ -f "$s" ] || { echo "ERROR: Missing $s" >&2; exit 1; }
        chmod +x "$s"
    done
    bash "$src_script" "$TARGET_DIR"
    bash "$cmp_script" "$TARGET_DIR" "$MOD_FILE"
}

#Installation and compiling of MPAS-Atmosphere Model
install_mpas() {
    local src_script="$SCRIPT_DIR/get_mpas_sources.sh"
    local cmp_script="$SCRIPT_DIR/compile_mpas.sh"
    for s in "$src_script" "$cmp_script"; do
        [ -f "$s" ] || { echo "ERROR: Missing $s" >&2; exit 1; }
        chmod +x "$s"
    done
    bash "$src_script" "$TARGET_DIR"
    bash "$cmp_script" "$TARGET_DIR" "$MOD_FILE"
}


{
    echo "============================================================"
    echo " Model Setup ($CHOICE_RAW)"
    echo " Target Directory : $TARGET_DIR"
    echo " Modules File     : $MOD_FILE"
    echo " Log File         : $LOG_FILE"
    echo "============================================================"

    cd "$TARGET_DIR"

    echo ""
    echo "[Step 1] Checking/building dependencies for stack: $CHOICE_RAW..."
    bash "$DEP_SCRIPT" "$CHOICE_RAW" "$MOD_FILE"
    [ -f "$MOD_FILE" ] || { echo "ERROR: $MOD_FILE was not generated." >&2; exit 1; }

    case "$CHOICE_RAW" in
        wrf)
            echo ""
            echo "[Step 2] Fetching and compiling WRF, WPS, and WRFDA..."
            install_wrf
            ;;
        mpas)
            echo ""
            echo "[Step 2] Fetching and compiling MPAS-Model..."
            install_mpas
            ;;
        both)
            echo ""
            echo "[Step 2] Fetching and compiling WRF, WPS, and WRFDA..."
            install_wrf
            echo ""
            echo "[Step 3] Fetching and compiling MPAS-Model..."
            install_mpas
            ;;
    esac

    echo ""
    echo "============================================================"
    echo " Setup complete ($CHOICE_RAW)."
    echo " Load environment in a new shell with:"
    echo "   source \"$MOD_FILE\""
    echo "============================================================"
} 2>&1 | tee -a "$LOG_FILE"
