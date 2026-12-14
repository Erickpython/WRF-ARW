#!/usr/bin/env bash
# GNU Compilation of WRF and MPAS-Atmosphere dependencies 
# For gcc,g++,gfortran,cpp Version: 11.5.0: gcc --version 
# gcc (Ubuntu 11.5.0-11ubuntu2) 11.5.0
# Copyright (C) 2021 Free Software Foundation, Inc.
# This is free software; see the source for copying conditions.  There is NO
# warranty; not even for MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.
set -euo pipefail

STACK_RAW="${1:-both}"
STACK="$(printf '%s' "$STACK_RAW" | tr '[:upper:]' '[:lower:]')"
MODULE_FILE="${2:-$PWD/.modelmodules}"

case "$STACK" in
    wrf|mpas|both) ;;
    *)
        echo "ERROR: Invalid dependency stack '$STACK_RAW'. Use: wrf, mpas, or both." >&2
        exit 1
        ;;
esac

mkdir -p "$PWD/model_dependencies"
DIR="$(cd "$PWD/model_dependencies" && pwd)"

# Set these again in any new shell environment to build and run WRF
export NETCDF="$DIR/netcdf"
export PNETCDF="$DIR/pnetcdf"
export PIO="$DIR/pio"
export MPICH="$DIR/mpich"
export GRIB2="$DIR/grib2"

export LD_LIBRARY_PATH="$NETCDF/lib:$PNETCDF/lib:$PIO/lib:$MPICH/lib:$GRIB2/lib:${LD_LIBRARY_PATH:-}"
export PATH="$NETCDF/bin:$PNETCDF/bin:$PIO/bin:$MPICH/bin:$GRIB2/bin:${PATH}"
export JASPERLIB="$GRIB2/lib"
export JASPERINC="$GRIB2/include"

# Use these ONLY when building these dependencies. These SHOULD NOT be set when building WRF or WPS
export CC=gcc
export CXX=g++
export FC=gfortran
export FCFLAGS="-m64 -fallow-argument-mismatch"
export F77=gfortran
export FFLAGS="-m64 -fallow-argument-mismatch"
export LDFLAGS="-L$NETCDF/lib -L$PNETCDF/lib -L$PIO/lib -L$GRIB2/lib"
export CPPFLAGS="-I$NETCDF/include -I$PNETCDF/include -I$PIO/include -I$GRIB2/include -fcommon"

export DEP_JOBS="${DEP_JOBS:-$(nproc)}"

has_zlib() {
    [ -f "$GRIB2/lib/libz.a" ] || [ -f "$GRIB2/lib/libz.so" ] || [ -f "$GRIB2/lib/libz.dylib" ]
}

has_hdf5() {
    [ -f "$NETCDF/include/hdf5.h" ] && ls "$NETCDF/lib"/libhdf5* >/dev/null 2>&1
}

has_netcdf_c() {
    [ -x "$NETCDF/bin/nc-config" ] && [ -f "$NETCDF/include/netcdf.h" ]
}

has_netcdf_fortran() {
    [ -x "$NETCDF/bin/nf-config" ] && ls "$NETCDF/lib"/libnetcdff* >/dev/null 2>&1
}

has_mpich() {
    [ -x "$MPICH/bin/mpif90" ] && [ -x "$MPICH/bin/mpicc" ]
}

has_pnetcdf() {
    [ -x "$PNETCDF/bin/pnetcdf_version" ] || [ -f "$PNETCDF/lib/libpnetcdf.a" ] || [ -f "$PNETCDF/lib/libpnetcdf.so" ]
}

has_pio() {
    ([ -f "$PIO/include/pio.h" ] || [ -f "$PIO/include/pio.mod" ]) && ls "$PIO/lib"/libpio* >/dev/null 2>&1
}

has_libpng() {
    [ -x "$GRIB2/bin/libpng-config" ] || ls "$GRIB2/lib"/libpng* >/dev/null 2>&1
}

has_jasper() {
    [ -f "$GRIB2/include/jasper/jasper.h" ] && ls "$GRIB2/lib"/libjasper* >/dev/null 2>&1
}

#zlib updated to version 1.3.2 from github releases
install_zlib() {
    if has_zlib; then
        echo "[skip] zlib already installed in $GRIB2"
        return 0
    fi
    echo "[install] Building zlib 1.3.2..."
    (
        cd "$DIR"
        wget -q "https://github.com/madler/zlib/releases/download/v1.3.2/zlib-1.3.2.tar.gz"
        tar xzf zlib-1.3.2.tar.gz
        cd zlib-1.3.2
        ./configure --prefix="$GRIB2"
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/zlib*
}

# hdf5 to version 1.14.5 from github releases 
install_hdf5() {
    if has_hdf5; then
        echo "[skip] HDF5 already installed in $NETCDF"
        return 0
    fi
    echo "[install] Building HDF5 1.14.5..."
    (
        cd "$DIR"
        wget -q "https://github.com/HDFGroup/hdf5/releases/download/hdf5_1.14.5/hdf5-1.14.5.tar.gz"
        tar xzf hdf5-1.14.5.tar.gz
        cd hdf5-1.14.5
        ./configure --prefix="$NETCDF" --with-zlib="$GRIB2" --enable-fortran --enable-shared
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/hdf5*
}


# netcdf-c to version 4.10.0 from github releases 
install_netcdf_c() {
    if has_netcdf_c; then
        echo "[skip] NetCDF-C already installed in $NETCDF"
        return 0
    fi
    echo "[install] Building NetCDF-C 4.10.0..."
    (
        cd "$DIR"
        wget -q "https://github.com/Unidata/netcdf-c/archive/refs/tags/v4.10.0.tar.gz"
        tar xzf v4.10.0.tar.gz
        cd netcdf-c-4.10.0
        ./configure --prefix="$NETCDF" --disable-dap --enable-netcdf-4 --enable-hdf5 --enable-shared
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/v4.10.0.tar.gz "$DIR"/netcdf-c*
}

# netcdf-fortran to version 4.6.2 from github releases 
install_netcdf_fortran() {
    if has_netcdf_fortran; then
        echo "[skip] NetCDF-Fortran already installed in $NETCDF"
        return 0
    fi
    echo "[install] Building NetCDF-Fortran 4.6.2..."
    (
        cd "$DIR"
        export PATH=$NETCDF/bin:$PATH
	export NETCDF=$NETCDF
        export LIBS='-lnetcdf -lz'
        wget -q "https://github.com/Unidata/netcdf-fortran/archive/refs/tags/v4.6.2.tar.gz"
        tar xzf v4.6.2.tar.gz
        cd netcdf-fortran-4.6.2
        ./configure --prefix="$NETCDF" --disable-hdf5 --enable-shared
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/netcdf-fortran* "$DIR"/v4.6.2.tar.gz
}

#mpich updated to version 5.0.0 from github releases 
install_mpich() {
    if has_mpich; then
        echo "[skip] MPICH already installed in $MPICH"
        return 0
    fi
    echo "[install] Building MPICH 5.0.0..."
    (
        cd "$DIR"
        wget -q "https://github.com/pmodels/mpich/releases/download/v5.0.0/mpich-5.0.0.tar.gz"
        tar -xf mpich-5.0.0.tar.gz
        cd mpich-5.0.0
        CC=gcc CXX=g++ FC=gfortran F77=gfortran \
        CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC" FFLAGS="-O2 -fallow-argument-mismatch -fPIC" FFLAGS_F77="-O2 -fallow-argument-mismatch -fPIC" \
        LDFLAGS="" CPPFLAGS="" \
        ./configure --prefix="$MPICH"
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/mpich-5.0.0*
}

#pnetcdf updated to version from their htm file : version 1.15.0 
# pnetcdf updated to version 1.15.0
install_pnetcdf() {
    if has_pnetcdf; then
        echo "[skip] Parallel-NetCDF already installed in $PNETCDF"
        return 0
    fi
    echo "[install] Building Parallel-NetCDF 1.15.0..."
    (
        cd "$DIR"
        rm -rf pnetcdf-1.15.0 pnetcdf-1.15.0.tar.gz
        wget -q "https://parallel-netcdf.github.io/Release/pnetcdf-1.15.0.tar.gz"
        tar xzf pnetcdf-1.15.0.tar.gz
        cd pnetcdf-1.15.0
        CC="$MPICH/bin/mpicc" CXX="$MPICH/bin/mpicxx" FC="$MPICH/bin/mpif90" \
        CFLAGS="-O2 -fPIC" CXXFLAGS="-O2 -fPIC" FFLAGS="-O2 -fallow-argument-mismatch -fPIC" \
        LDFLAGS="" CPPFLAGS="" \
        ./configure --prefix="$PNETCDF"
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/pnetcdf-1.15.0*
}

#PIO library to version 2.6.9 from github releases  NB** Needs cmake , m4 .. 
install_pio() {
    if has_pio; then
        echo "[skip] PIO already installed in $PIO"
        return 0
    fi

    local missing_tools=()
    command -v cmake >/dev/null 2>&1 || missing_tools+=("cmake")
    command -v m4 >/dev/null 2>&1 || missing_tools+=("m4")

    if [ "${#missing_tools[@]}" -gt 0 ]; then
        echo "" >&2
        echo "ERROR: Missing required build tool(s) for ParallelIO (PIO): ${missing_tools[*]}" >&2
        echo "Please install the missing tool(s) using your package manager:" >&2
        echo "  Ubuntu/Debian : sudo apt-get update && sudo apt-get install -y cmake m4" >&2
        echo "  RHEL/CentOS   : sudo dnf install -y cmake m4" >&2
        echo "  macOS (brew)  : brew install cmake m4" >&2
        echo "" >&2
        echo "Once installed, re-run your previous setup command — already-built libraries and downloads will be skipped and the build will resume from where it stopped." >&2
        exit 1
    fi

    echo "[install] Downloading and building ParallelIO (pio2_6_9)..."
    (
        cd "$DIR"
        rm -rf ParallelIO-pio2_6_9 pio_build
        wget -q "https://github.com/NCAR/ParallelIO/archive/refs/tags/pio2_6_9.tar.gz"
        tar xzf pio2_6_9.tar.gz
        mkdir -p pio_build
        cd pio_build
        export PKG_CONFIG_PATH="$NETCDF/lib/pkgconfig:$PNETCDF/lib/pkgconfig:${PKG_CONFIG_PATH:-}"
        CC="$MPICH/bin/mpicc" CXX="$MPICH/bin/mpicxx" FC="$MPICH/bin/mpif90" \
        cmake "$DIR/ParallelIO-pio2_6_9" \
            -DCMAKE_INSTALL_PREFIX="$PIO" \
            -DCMAKE_PREFIX_PATH="$NETCDF;$PNETCDF" \
            -DNetCDF_C_PATH="$NETCDF" \
            -DNetCDF_Fortran_PATH="$NETCDF" \
            -DPnetCDF_PATH="$PNETCDF" \
            -DPIO_ENABLE_TIMING=OFF
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR/ParallelIO-pio2_6_9" "$DIR/pio_build" "$DIR/pio2_6_9."*
}

#libpng to version 1.6.56 from sourceForge
install_libpng() {
    if has_libpng; then
        echo "[skip] libpng already installed in $GRIB2"
        return 0
    fi
    echo "[install] Building libpng 1.6.56..."
    (
        cd "$DIR"
        wget -q "https://sourceforge.net/projects/libpng/files/libpng16/1.6.56/libpng-1.6.56.tar.gz"
        tar xzvf libpng-1.6.56.tar.gz
        cd libpng-1.6.56
        ./configure --prefix="$GRIB2"
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/libpng*
} 

# jasper remains as it is:
install_jasper() {
    if has_jasper; then
        echo "[skip] JasPer already installed in $GRIB2"
        return 0
    fi
    echo "[install] Building JasPer 1.900.1..."
    (
        cd "$DIR"
        rm -rf jasper-1.900.1 jasper-1.900.1.tar.gz
        wget -q "https://www2.mmm.ucar.edu/wrf/OnLineTutorial/compile_tutorial/tar_files/jasper-1.900.1.tar.gz"
        tar xzvf jasper-1.900.1.tar.gz
        cd jasper-1.900.1
        
        # Ensure jas_eprintf prototype is visible on strict compilers (GCC 14+)
        grep -q "jas_debug.h" src/libjasper/base/jas_getopt.c || \
            sed -i '1i #include <jasper/jas_debug.h>' src/libjasper/base/jas_getopt.c
            
        GCC_MAJOR="$(gcc -dumpversion | cut -d. -f1)"
        if [ "$GCC_MAJOR" -ge 14 ]; then
            CC="gcc" \
            CFLAGS="-O2 -fcommon -std=gnu89 -Wno-implicit-function-declaration -Wno-int-conversion -Wno-incompatible-pointer-types -Wno-error" \
            CPPFLAGS="-I$GRIB2/include" \
            LDFLAGS="-L$GRIB2/lib" \
            ./configure --prefix="$GRIB2"
        else
            CC="gcc" \
            CFLAGS="-O2 -fcommon" \
            CPPFLAGS="-I$GRIB2/include" \
            LDFLAGS="-L$GRIB2/lib" \
            ./configure --prefix="$GRIB2"
        fi
        make -j "$DEP_JOBS"
        make install
    )
    rm -rf "$DIR"/jasper* "$DIR"/._jasper-1.900.1
}


# Base stack shared by WRF and MPAS
install_zlib
install_hdf5
install_netcdf_c
install_netcdf_fortran
install_mpich

# GRIB2 libraries (libpng + JasPer) are needed by WPS (both full WPS for WRF and standalone ungrib for MPAS)
install_libpng
install_jasper

# Stack-specific dependencies
if [ "$STACK" = "mpas" ] || [ "$STACK" = "both" ]; then
    install_pnetcdf
    install_pio
fi


# putting to .modules file which we will source
cat << EOF > "$MODULE_FILE"
export DIR="$DIR"
export NETCDF="\$DIR/netcdf"
export MPICH="\$DIR/mpich"

EOF

case "$STACK" in
    wrf)
        cat << EOF >> "$MODULE_FILE"
export GRIB2="\$DIR/grib2"
export JASPERLIB="\$GRIB2/lib"
export JASPERINC="\$GRIB2/include"

export LD_LIBRARY_PATH="\$NETCDF/lib:\$MPICH/lib:\$GRIB2/lib:\${LD_LIBRARY_PATH:-}"
export PATH="\$NETCDF/bin:\$MPICH/bin:\$GRIB2/bin:\${PATH}"
EOF
        ;;
    mpas)
        cat << EOF >> "$MODULE_FILE"
export PNETCDF="\$DIR/pnetcdf"
export PIO="\$DIR/pio"
export GRIB2="\$DIR/grib2"
export JASPERLIB="\$GRIB2/lib"
export JASPERINC="\$GRIB2/include"

export LD_LIBRARY_PATH="\$NETCDF/lib:\$MPICH/lib:\$PNETCDF/lib:\$PIO/lib:\$GRIB2/lib:\${LD_LIBRARY_PATH:-}"
export PATH="\$NETCDF/bin:\$MPICH/bin:\$PNETCDF/bin:\$PIO/bin:\$GRIB2/bin:\${PATH}"
EOF
        ;;
    both)
        cat << EOF >> "$MODULE_FILE"
export PNETCDF="\$DIR/pnetcdf"
export PIO="\$DIR/pio"
export GRIB2="\$DIR/grib2"
export JASPERLIB="\$GRIB2/lib"
export JASPERINC="\$GRIB2/include"

export LD_LIBRARY_PATH="\$NETCDF/lib:\$MPICH/lib:\$PNETCDF/lib:\$PIO/lib:\$GRIB2/lib:\${LD_LIBRARY_PATH:-}"
export PATH="\$NETCDF/bin:\$MPICH/bin:\$PNETCDF/bin:\$PIO/bin:\$GRIB2/bin:\${PATH}"
EOF
        ;;
esac
