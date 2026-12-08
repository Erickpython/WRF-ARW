#!/usr/bin/env bash
set -euo pipefail

BASE_DIR="${1:-$PWD}"
BASE_DIR="$(cd "$BASE_DIR" && pwd)"
MODULES_FILE="${2:-$BASE_DIR/.modelmodules}"
MPAS_DIR="$BASE_DIR/MPAS-Model"
WPS_DIR="$BASE_DIR/WPS"

NPROCS="${NPROCS:-$(nproc)}"
LOG_DIR="$BASE_DIR/mpas_compile_logs_$(date +%Y%m%d_%H%M%S)"
mkdir -p "$LOG_DIR"

[ -f "$MODULES_FILE" ] || { echo "ERROR: Modules file not found: $MODULES_FILE" >&2; exit 1; }

[ -d "$MPAS_DIR" ] || { echo "ERROR: MPAS-Model directory not found: $MPAS_DIR" >&2; exit 1; }

# shellcheck disable=SC1090
source "$MODULES_FILE"
unset CC CXX FC FCFLAGS F77 FFLAGS LDFLAGS CPPFLAGS || true

command -v mpif90 >/dev/null 2>&1 || { echo "ERROR: mpif90 not found in PATH" >&2; exit 1; }
command -v mpicc >/dev/null 2>&1 || { echo "ERROR: mpicc not found in PATH" >&2; exit 1; }
[ -n "${PNETCDF:-}" ] && [ -d "$PNETCDF" ] || { echo "ERROR: PNETCDF is not set or missing" >&2; exit 1; }
[ -n "${PIO:-}" ] && [ -d "$PIO" ] || { echo "ERROR: PIO is not set or missing" >&2; exit 1; }

cd "$MPAS_DIR"

echo "[1/3] Compiling init_atmosphere core..."
make clean CORE=init_atmosphere >/dev/null 2>&1 || true
make -j "$NPROCS" gnu CORE=init_atmosphere USE_PIO2=true 2>&1 | tee "$LOG_DIR/mpas_init_atmosphere.log"
[ -s "$MPAS_DIR/init_atmosphere_model" ] || { echo "ERROR: init_atmosphere_model was not built." >&2; exit 1; }

echo "[2/3] Compiling atmosphere core..."
make clean CORE=atmosphere >/dev/null 2>&1 || true
make -j "$NPROCS" gnu CORE=atmosphere USE_PIO2=true 2>&1 | tee "$LOG_DIR/mpas_atmosphere.log"
[ -s "$MPAS_DIR/atmosphere_model" ] || { echo "ERROR: atmosphere_model was not built." >&2; exit 1; }

echo "MPAS build verified: init_atmosphere_model and atmosphere_model ready in $MPAS_DIR"


if [ -d "$WPS_DIR" ]; then
    echo "[3/3] Configuring and compiling standalone WPS ungrib.exe (--nowrf)..."
    cd "$WPS_DIR"
    ./clean -a >/dev/null 2>&1 || true

    # Option 1 = Linux x86_64, gfortran (dmpar with GRIB2)
    printf "1\n" | ./configure --nowrf 2>&1 | tee "$LOG_DIR/wps_ungrib_configure.log"

    if [ ! -f "configure.wps" ]; then
        echo "ERROR: WPS configure.wps (--nowrf) was not generated." >&2
        exit 1
    fi

    ./compile ungrib 2>&1 | tee "$LOG_DIR/wps_ungrib_compile.log"

    if [ ! -s "$WPS_DIR/ungrib/src/ungrib.exe" ] || [ ! -L "$WPS_DIR/ungrib.exe" ]; then
        echo "ERROR: Standalone ungrib.exe was not built or linked." >&2
        exit 1
    fi
    echo "WPS ungrib.exe verified at $WPS_DIR/ungrib.exe"
fi
