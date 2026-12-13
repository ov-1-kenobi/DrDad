# S039 - Basalt docs/platforms.md - Platforms (jesdga95/basalt, branch main)

- Title: Platforms - supported OS / GPU / CUDA / Python, the release archives and what they need (driver,
  cuBLAS, uv), Windows limitations, building on Windows, numerics across the two builds
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/docs/platforms.md
- Fetched: 2026-12-13
- Published: undated. The page carries no date or version; read from branch `main` on 2026-12-13.
- Capture note: EXCERPT. The opening, the platform table, "Release archives", "Windows limitations",
  "Building on Windows" and "Numerics across the two builds" are reproduced verbatim, except that the
  last bullet of "Windows limitations" (an account of which GPU tests fail on the Windows-on-Arm
  machine) is abridged. "Container image", "Platform code", "FFmpeg for video" and "WSL2" are omitted.
  ASCII only (no characters needed replacing). The full page is at the URL above.
- Captured for: Q5 of the 2026-12-12 topic (which cards and drivers Basalt supports, the Windows install
  steps, and what is known not to work or not to be measured on Windows).

---

# Platforms

Linux x64 and Windows x64 with NVIDIA Blackwell (sm_120), and Arm64 with an integrated Blackwell GPU (sm_121): Linux on the DGX
Spark and Windows on Arm on the RTX Spark laptops, described in [arm64](arm64.md). Linux x64 is where the engine is tested and
benchmarked. CI builds all four and runs the CPU tests on each. The GPU tests and the quality suite need a card.

The main card is this build's Blackwell (sm_120 on x86-64, sm_121 on Arm64), with one exception in the multi-GPU tier: when built with `-DPEER_ADA=ON` or `-DPEER_AMPERE=ON`, a second card of sm_89 (Ada) or sm_86 / sm_80 (Ampere) can be a Flash-Next, GLM-5.3-Flash, DeepSeek or Hy4-flash peer that holds and
computes experts (`gpu-mode peer`, [GPUs](configuration/gpus.md#an-older-peer-card)); every other path and every other
architecture is Blackwell-only.

| | Linux | Windows | Linux Arm64 | Windows Arm64 |
| --- | --- | --- | --- | --- |
| OS | x86-64, AVX2 (AVX-512 used when present) | Windows 10 1903+ x64 | Armv8.2 with the dot product, an integrated sm_121 GPU | Windows 11 Arm64, the same integrated sm_121 GPU |
| Compiler, build | GCC 13+, CMake 3.30+, Ninja | MSVC 19.44+ (VS 2022 or newer), CMake 3.30+ | GCC 13+, CMake 3.30+, Ninja | MSVC 19.44+ (VS 2022 or newer), CMake 3.30+ |
| CUDA, Python | 13, 3.12+ | 13, 3.12+ | 13, 3.12+ | 13.4+, 3.12+ |

CMake 3.30 is what `CMakePresets.json` needs; a configure by hand takes 3.24. The configure checks the CUDA version, the
compiler and the generator before anything compiles ([building](building.md#what-a-build-needs)). uv makes the Python
environment and installs a Python 3.12+ where there is none.

## Release archives

Each release carries `basalt-vX.Y.Z-linux-x64.tar.gz`, `basalt-vX.Y.Z-linux-arm64.tar.gz` (the DGX Spark's, built for 12.1),
`basalt-vX.Y.Z-windows-x64.zip` and `basalt-vX.Y.Z-windows-arm64.zip` (the RTX Spark's, likewise built for 12.1):
`bin/` (`basalt`, `basalt-bench`, `basalt-device`, `basalt-vision`), `serve/`, `tools/` (what the server imports), `data/`,
`docs/`, `pyproject.toml` and `uv.lock`, and the licences.
They hold no CUDA libraries and no Python environment. Needs:

- An NVIDIA driver of the R580 branch or newer. The x64 and Linux Arm64 archives are built with CUDA 13.0.2, whose Linux minimum is
  580.95.05; NVIDIA publishes no Windows minimum since 13.0, so use a current driver there. The `windows-arm64` archive is built
  with CUDA 13.5.0 and needs a Windows-on-Arm driver of the R616 branch or newer (616.41 is what CUDA 13.4 names), the first with
  CUDA support for RTX Spark devices.
  On Linux, 615 builds before 615.71.09 make every reply loop endlessly: if output loops or looks garbled,
  update the driver before anything else.
- cuBLAS 13 (`libcublas.so.13` and `libcublasLt.so.13`; `cublas64_13.dll` and `cublasLt64_13.dll` on Windows), from the
  CUDA 13 toolkit or its cuBLAS package, where the system finds it: the loader's path on Linux (`ldconfig` or
  `LD_LIBRARY_PATH`; a source build also looks in the folder of the toolkit it was built with), a `PATH` directory on Windows (a Windows-on-Arm toolkit keeps it in its `bin\arm64`, a CUDA 13.5 x64
  toolkit in its `bin\x64`). The CUDA runtime is linked into the programs. Without cuBLAS the programs still start;
  `bin/basalt doctor` and `bin/basalt serve` say that it is missing and how to install it.
  On a Windows-on-Arm machine the x64 archive cannot load the Arm64 cuBLAS (an x64 process cannot load Arm64 DLLs)
  and refuses the sm_121 GPU: use `windows-arm64` there.
- glibc 2.38 and a libstdc++ that provides `GLIBCXX_3.4.32` (GCC 13's), on the Linux archives. Both are built on
  Ubuntu 24.04, so they will not start on Ubuntu 22.04 (glibc 2.35) and fail with
  `version 'GLIBC_2.38' not found` and `version 'GLIBCXX_3.4.32' not found`. Build from source on such a host, or use a
  container image; there is no older-baseline archive. A source build on Ubuntu 22.04 needs GCC 13+ and CMake 3.24+,
  which that release does not ship (it has GCC 11.4 and CMake 3.22), so the toolchain has to be raised first.
- The server's Python environment in a `.venv` at the archive's top directory, which `bin/basalt serve` uses when it is
  there. [uv](https://docs.astral.sh/uv/getting-started/installation/) makes it with the versions `uv.lock` pins, and
  installs a Python 3.12+ when the machine has none:

```sh
cd basalt-vX.Y.Z-linux-x64                   # tar xzf the archive first; on Windows unzip it
uv sync
bin/basalt doctor                            # the driver, the GPU, cuBLAS and the Python packages, one line per problem
```

Then follow the README's quick start from the model download on: `bin/basalt serve --config basalt_config.json`. `bin/basalt-bench` starts the `basalt` beside it and
reads the archive's `data/bench`.

[... sections "Container image", "Platform code", "FFmpeg for video" and "WSL2" omitted ...]

## Windows limitations

- Portable host registrations stay within the visible adapters' DXGI non-local allowances, leaving driver headroom.
  Whole-expert slices retain their own device aliases; the unregistered tail is locked in the working set.
  Qwen and DeepSeek's resident RAM tiers share CUDA host VMM when supported, with ordinary registration as the fallback.
  Allocation-backed pins stay in RAM across SLEEP/WAKE; the expert caches can still return their VRAM.
- The driver charges every GPU allocation and all page-locked RAM to the commit charge (RAM plus page file), so a model
  with experts in RAM can need more commit than it uses RAM. A load that cannot pin its memory says how much commit was
  free; when that is near zero, a larger page file lets it load.
- Large pages need "Lock pages in memory" (Administrators). Without it the engine uses 4 KiB pages and says so at start.
- No shared arena files and no cgroup limits. `--ple-io direct` reads through the file cache.
- `basalt serve` runs the Python server as a child.
- A display-attached GPU can hit the driver's timeout (TDR). Raise `TdrDelay` under `HKLM\SYSTEM\CurrentControlSet\Control\GraphicsDrivers`.
- A card that drives the desktop has VRAM that moves between starts, so greedy output can differ run to run. Pin `expert-cache` and raise
  `vram-reserve-mib` for reproducible output.
- Quality is not measured on Windows, and there are no headline benchmark numbers for it. Report Windows problems as issues labelled `windows`.
- CI has no card, so it never runs a `gpu`-labelled test and sees none of the ones that fail everywhere. [... the rest of this
  bullet, an account of the GPU-suite failures seen on the Windows-on-Arm build machine and their causes (test hashes recorded
  on another machine, one tolerance, one test's own copy race fixed in #2085; "no engine path was involved"), abridged ...]

## Building on Windows

From any shell, with Visual Studio 2022 or newer (its "Desktop development with C++" workload) and the CUDA toolkit
installed after it:

```bat
cmake --workflow --preset release
```

The preset uses the newest Visual Studio installed and the CUDA toolkit `CUDA_PATH` names (the toolset's `cuda=`), so it
needs no Developer prompt; the configure stops with one line when the toolkit lacks its Visual Studio integration. A Ninja
build runs from a Developer command prompt for the architecture being built (or after `vcvarsall.bat x64`,
`vcvarsall.bat arm64` on an Arm64 machine):

```bat
cmake -S . -B build -G Ninja -DCMAKE_BUILD_TYPE=Release -DBUILD_TESTING=ON
cmake --build build
ctest --test-dir build -L cpu -j 8 --output-on-failure
```

On Arm64 the CUDA architecture defaults to 121 and CUDA 13.4 or newer is needed, the first with Windows-on-Arm support
([arm64](arm64.md)). An x64 prompt on an Arm64 machine builds an x86-64 binary, which then refuses that GPU at start.

The executables land in `bin/` whatever the generator is (a Visual Studio generator would otherwise put them in `bin/Release`, away from `data/`).

`-DBASALT_MODELS` builds some models only, as everywhere ([building](building.md#building-only-some-models)).

If tests fail to create fixtures, point `TEMP` and `TMP` into the build tree. CUDA 13.2+ headers need `/Zc:preprocessor`; the CMakeLists
passes it to nvcc's host compiler.

## Numerics across the two builds

The CPU expert kernels are compiled by MSVC on Windows and GCC on Linux, AVX2 and AVX-512 on x86-64 and NEON on Arm64. On one
commit, `expert_parity` and `pool_test` give 0 failures on both, and the pool output matches the serial run bit for bit.

Greedy tokens can differ across the builds. One build matches itself run to run, so the difference is the host compiler's CPU expert code. Quality of the Windows build has not been run ([quality](precision/quality-suite.md)).
