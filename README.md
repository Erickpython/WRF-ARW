# Automated WRF-ARW, WPS, WRFDA & MPAS-Atmosphere Build Suite (Version 2.0.0)

This toolkit automates downloading dependencies, fetching model source code and static geographical datasets, and compiling atmospheric modeling software on Linux using the **GNU (`gcc` / `g++` / `gfortran`)** compiler suite[cite: 22].

Version 2.0.0 expands the original WRF-only workflow into a multi-model build system supporting **WRF + WPS + WRFDA**, **MPAS-Atmosphere**, or **both together**.

> **Scope Note for MPAS-Atmosphere:** This suite compiles **only** the `init_atmosphere` (`init_atmosphere_model`) and `atmosphere` (`atmosphere_model`) cores. **MPAS-JEDI** (data assimilation) is **not** included in this release.
---

## What Changed in Version 2.0.0

* **Unified dependency builder (`build_dependencies.sh`):** Replaces `build_wrfdependencies.sh`, checks what is already installed before building, and adds **Parallel-NetCDF (`1.15.0`)** and **ParallelIO (`pio2_6_9`)** alongside the shared base libraries (`zlib`, `HDF5`, `NetCDF-C`, `NetCDF-Fortran`, `MPICH`) and WRF GRIB2 libraries (`libpng`, `JasPer`).
* **Interactive & path-based `master.sh` workflow:** Prompts you to choose **`1`**, **`2`**, or **`3`**, and lets you pass a target folder path (such as `./master.sh WRF-MODEL` or `./master.sh MPAS`) or build directly in the current directory (`./master.sh`).
* **Dedicated MPAS scripts (`get_mpas_sources.sh` & `compile_mpas.sh`):** Clones `MPAS-Model`, downloads and extracts the MPAS static dataset (`mpas_static.tar.bz2`), and compiles `init_atmosphere_model` and `atmosphere_model`.
* **Unified `.modelmodules` environment file:** Replaces `.wrfmodules` with `.modelmodules` so you can load the right library paths in any terminal session or append them to `~/.bashrc`.

---

## Step-by-Step Usage Guide

### 1. Get the Scripts and Make Them Executable

```bash
git clone https://github.com/Erickpython/WRF-ARW.git
cd WRF-ARW
chmod +x *.sh
```

### 2. Run `master.sh` (Recommended: Pass Your Build Folder Path)

We recommend passing the folder path where you want the model and libraries built so your repository stays tidy:

```bash
# Build inside a dedicated WRF folder
./master.sh WRF-MODEL

# Build inside a dedicated MPAS folder
./master.sh MPAS

# Or build directly in the current directory
./master.sh
```

### 3. Pick What You Want to Compile (`1`, `2`, or `3`)

When `master.sh` runs, choose one of the three options:

* **`1` — WRF stack:** Builds required libraries, fetches **WRF**, **WPS**, **WRFDA**, and **`WPS_GEOG`**, and compiles WRF, WPS, and WRFDA.
* **`2` — MPAS stack:** Builds required libraries (including `PnetCDF` and `PIO`), fetches **MPAS-Model** and **MPAS static data**, and compiles the MPAS cores.
* **`3` — Everything (WRF + WPS + WRFDA + MPAS):** Builds all dependencies and compiles both the WRF/WPS/WRFDA stack and the MPAS stack.

*(Tip: If you install MPAS first and later run `master.sh` to add WRF—or vice versa—`build_dependencies.sh` skips libraries that are already built and only installs what is missing.)*

---

## Additional Tools & Meshes Needed for MPAS Workflows

Compiling `init_atmosphere_model` and `atmosphere_model` gives you the core MPAS executables, and for full pre-processing, regional/mesh workflows, and post-processing you will typically also use:

* **MPAS Meshes:** Download global, variable-resolution, or regional mesh files from https://www2.mmm.ucar.edu/projects/mpas/site/downloads/meshes.htm.
* **MPAS-Tools:** Mesh conversion, graph partitioning, and related utilities are available at https://github.com/MPAS-Dev/MPAS-Tools.
* **Other Helpful Tools:** Depending on your workflow, you may also use **METIS** (`gpmetis` for mesh partitioning in parallel/limited-area runs), external meteorological forcing datasets (such as GFS/GDAS or ERA5/IFS), and NetCDF/Python visualization tools (`ncdump`, `ncview`, `Matplotlib`, `Cartopy`, `UXarray`).

---

## Setting Up Your Environment (`.modelmodules` and `~/.bashrc`)

After building, your build folder contains a `.modelmodules` file with the environment exports needed to run your compiled models.

### Load for the Current Shell Session

```bash
source /path/to/your/build_folder/.modelmodules
```

### Add Permanently to `~/.bashrc`

You can copy or append the contents of `.modelmodules` into your `~/.bashrc` file so your environment loads automatically whenever you open a new terminal:

```bash
cat /path/to/your/build_folder/.modelmodules >> ~/.bashrc
source ~/.bashrc
```

---

## Project File Overview

| File | Role in Version 2 |
| :--- | :--- |
| `master.sh` | Main entry point; handles target directory setup, interactive `1` / `2` / `3` selection, and orchestration |
| `build_dependencies.sh` | Checks existing libraries and builds `zlib`, `HDF5`, `NetCDF-C`, `NetCDF-Fortran`, `MPICH`, plus `PnetCDF`/`PIO` (MPAS) and `libpng`/`JasPer` (WRF), then writes `.modelmodules` |
| `get_wrf_sources.sh` | Clones `WRF`, `WPS`, and `WRFDA`, and downloads/extracts `WPS_GEOG` |
| `compile_wrf_wps_wrfda.sh` | Configures and compiles `WRF` (`em_real`), `WPS`, and `WRFDA` (`all_wrfvar`), and fetches aerosol/CRTM files |
| `get_mpas_sources.sh` | Clones `MPAS-Model` and downloads/extracts `mpas_static.tar.bz2` into `mpas_static/` |
| `compile_mpas.sh` | Sources `.modelmodules` and compiles `init_atmosphere_model` and `atmosphere_model` |
| `.modelmodules` | Generated environment file containing `export` paths for `LD_LIBRARY_PATH`, `PATH`, and library variables |

---

## Helpful Tips

* **Building `PIO` requires `cmake` and `m4`:** If either tool is missing on your system when building MPAS dependencies, the script prints the install command for your OS and stops. Install `cmake` and `m4`, then run `master.sh` again—already-built libraries will be skipped and the build will resume from where it left off.
* **WRFDA compilation uses 1 CPU job (`-j 1`):** `compile_wrf_wps_wrfda.sh` runs `all_wrfvar` with a single job so Fortran `.mod` files finish generating before dependent files compile.
* **Log files:** Setup and compile logs (`*.log` and `compile_logs_*`) are saved in your target directory for troubleshooting and can be deleted once your build succeeds.

---

## References & Links

* **WRF & WPS Compilation Tutorial:** [https://www2.mmm.ucar.edu/wrf/OnLineTutorial/compilation_tutorial.php]
* **WRFDA Data Assimilation User's Guide:** [https://www2.mmm.ucar.edu/wrf/users/docs/user_guide_v4/v4.4/users_guide_chap6.html#_Introduction_2]
* **MPAS-Atmosphere Repository:** [https://github.com/MPAS-Dev/MPAS-Model]
* **MPAS Meshes Download Page:** [https://www2.mmm.ucar.edu/projects/mpas/site/downloads/meshes.html]
* **MPAS-Tools Repository:** [https://github.com/MPAS-Dev/MPAS-Tools]