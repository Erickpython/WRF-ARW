#!/usr/bin/env bash
set -euo pipefail

TARGET_DIR="${1:-$PWD}"
mkdir -p "$TARGET_DIR"
cd "$TARGET_DIR"

echo "Working in: $(pwd)"

# 1. Clone MPAS-Model repository
if [ ! -d "MPAS-Model/.git" ]; then
    git clone https://github.com/MPAS-Dev/MPAS-Model.git
else
    echo "MPAS-Model already exists, skipping clone."
fi

# 2. Clone WPS for standalone ungrib.exe (GRIB2 preprocessing for MPAS)
if [ ! -d "WPS/.git" ]; then
    git clone https://github.com/wrf-model/WPS.git
else
    echo "WPS already exists, skipping clone."
fi

# 3. Download, extract, and place MPAS static dataset in $TARGET_DIR/mpas_static
STATIC_DIR="$TARGET_DIR/mpas_static"
STATIC_URL="${MPAS_STATIC_URL:-https://www2.mmm.ucar.edu/projects/mpas/mpas_static.tar.bz2}"
STATIC_ARCHIVE="$(basename "$STATIC_URL")"

mkdir -p "$STATIC_DIR"

if [ -z "$(ls -A "$STATIC_DIR" 2>/dev/null)" ]; then
    echo "Downloading MPAS static dataset: $STATIC_URL"
    wget -c "$STATIC_URL" -O "$TARGET_DIR/$STATIC_ARCHIVE"

    case "$STATIC_ARCHIVE" in
        *.tar.bz2|*.tbz2)
            tar -xjvf "$TARGET_DIR/$STATIC_ARCHIVE" -C "$STATIC_DIR"
            ;;
        *.tar.gz|*.tgz)
            tar -xzvf "$TARGET_DIR/$STATIC_ARCHIVE" -C "$STATIC_DIR"
            ;;
        *)
            tar -xvf "$TARGET_DIR/$STATIC_ARCHIVE" -C "$STATIC_DIR"
            ;;
    esac

    # If the archive created a single nested subdirectory, move its contents up into $STATIC_DIR
    shopt -s dotglob nullglob
    SUBDIRS=("$STATIC_DIR"/*/)
    if [ "${#SUBDIRS[@]}" -eq 1 ]; then
        mv "${SUBDIRS[0]}"* "$STATIC_DIR/" 2>/dev/null || true
        rmdir "${SUBDIRS[0]}" 2>/dev/null || true
    fi
    shopt -u dotglob nullglob

    rm -f "$TARGET_DIR/$STATIC_ARCHIVE"
else
    echo "MPAS static dataset already present in $STATIC_DIR, skipping download."
fi

echo "Done. Static files in $STATIC_DIR:"
ls -la "$STATIC_DIR"
