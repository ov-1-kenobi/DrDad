# S040 - Basalt `basalt doctor` source: src/program/cli/doctor.cpp, doctor_run.cpp and serve/doctor.py (jesdga95/basalt, branch main)

- Title: The source of `basalt doctor` (and of the checks `basalt serve` runs before it starts) - the
  driver, GPU and cuBLAS judgements (doctor.cpp), what the machine is asked and how the Python half is
  run (doctor_run.cpp), and the Python half: interpreter, locked packages, model files, port (serve/doctor.py)
- Publisher: the jesdga95/basalt repository on GitHub (MIT)
- URL: https://raw.githubusercontent.com/jesdga95/basalt/main/src/program/cli/doctor.cpp
  (the row's URL). Also read, same fetch date, same branch:
  https://raw.githubusercontent.com/jesdga95/basalt/main/src/program/cli/doctor_run.cpp and
  https://raw.githubusercontent.com/jesdga95/basalt/main/serve/doctor.py
- Fetched: 2026-12-13
- Published: undated. Source files carry no date; read from branch `main` on 2026-12-13. Last-commit
  dates were not fetched (the commits API returns author names and e-mail addresses).
- Capture note: doctor.cpp is reproduced whole as fetched; doctor_run.cpp and serve/doctor.py are
  EXCERPTS (the functions that decide what is checked; helpers and imports omitted, marked `[...]`).
  The text extraction STRIPPED everything between angle brackets: every `#include <...>` line is empty
  and template arguments are gone (`std::vector` stands for e.g. `std::vector<Finding>`), and in
  doctor.py's docstring the line format `TAG: error: <...>: <...>` lost its placeholders. Read the
  files at their URLs for those. ASCII only.
- Captured for: Q5 of the 2026-12-12 topic (what `basalt doctor` checks).

---

## src/program/cli/doctor.cpp (whole file as fetched)

```cpp
// src/program/cli/doctor.cpp - the judgements of `basalt doctor` over what was found (no CUDA, no OS calls), so a CPU
// test can give them any machine. What the machine is asked lives in doctor_run.cpp.
#include "doctor.hpp"

#include 

namespace basalt::program::cli {

namespace {

constexpr const char* kDriverUrl = "https://www.nvidia.com/drivers";

std::string cc_text(int major, int minor) { return std::to_string(major) + "." + std::to_string(minor); }

}  // namespace

Finding check_driver(int driver_cuda, const std::string& driver_name, int need_major) {
    const std::string named = driver_name.empty() ? std::string() : " " + driver_name;
    if (driver_cuda <= 0)
        return {true, "no NVIDIA driver was found: install the NVIDIA driver, release 580 or newer, from " +
                          std::string(kDriverUrl)};
    const int major = driver_cuda / 1000, minor = (driver_cuda % 1000) / 10;
    const std::string have = "the NVIDIA driver" + named + " (CUDA " + std::to_string(major) + "." + std::to_string(minor) + ")";
    if (major < need_major)
        return {true, have + " is older than Basalt needs (CUDA " + std::to_string(need_major) +
                          "): install release 580 or newer from " + kDriverUrl};
    return {false, have};
}

Finding check_gpus(const std::vector& cards, bool known, int build_cc) {
    const std::string need = cc_text(build_cc / 10, build_cc % 10);
    if (!known)
        return {true, "the NVIDIA management library (NVML) did not load, so the GPUs cannot be listed: reinstall the "
                      "NVIDIA driver from " + std::string(kDriverUrl)};
    std::string found;
    bool usable = false;
    for (const DoctorCard& c : cards) {
        const bool cc_known = c.cc_major > 0;
        if (cc_known && c.cc_major * 10 + c.cc_minor == build_cc) usable = true;
        if (!found.empty()) found += ", ";
        found += "GPU " + (c.number >= 0 ? std::to_string(c.number) : std::string("?")) + " " +
                 (c.name.empty() ? std::string("(unnamed)") : c.name) + " (" +
                 (cc_known ? cc_text(c.cc_major, c.cc_minor) : std::string("compute capability unknown")) + ")";
    }
    if (cards.empty())
        return {true, "no GPU is visible (CUDA_VISIBLE_DEVICES may hide them): Basalt needs a Blackwell GPU of compute "
                      "capability " + need};
    if (!usable)
        return {true, "no Blackwell GPU of compute capability " + need + " is visible (found " + found +
                          "): this build runs on " + (build_cc == 121 ? "the integrated GPU of a DGX Spark or RTX Spark"
                                                                       : "an RTX 50-series or RTX PRO Blackwell card")};
    return {false, found};
}

}  // namespace basalt::program::cli
```

## src/program/cli/doctor_run.cpp (excerpt)

```cpp
// src/program/cli/doctor_run.cpp - `basalt doctor` and the checks `basalt serve` runs first: what the machine is asked
// (the driver, the GPUs, cuBLAS) and the Python half, serve/doctor.py. The judgements are in doctor.cpp.
[... includes and the helper that reads the driver's version name from NVML omitted ...]

Finding check_cublas() {
    const basalt::platform::CublasLibrary& lib = basalt::platform::cublas_library();
    if (!lib.loaded) return {true, basalt::platform::cublas_missing_line(lib)};
    return {false, "cuBLAS " + std::to_string(lib.major) + "." + std::to_string(lib.minor) + "." +
                       std::to_string(lib.patch) + " (" + (lib.path.empty() ? lib.file : lib.path) + ")"};
}

constexpr int kPythonProblems = 3;   // serve/doctor.py's PROBLEMS
[...]

std::vector machine_findings() {
    std::vector out;
    int driver = 0;
    if (cudaDriverGetVersion(&driver) != cudaSuccess) driver = 0;
    out.push_back(check_driver(driver, driver_version_name(), CUDART_VERSION / 1000));
    bool known = false;
    std::vector cards;
    for (const GpuCard& c : visible_gpus(known)) cards.push_back({c.smi, c.name, c.cc_major, c.cc_minor});
    out.push_back(check_gpus(cards, known, BASALT_CUDA_CC));
    out.push_back(check_cublas());
    return out;
}

bool run_checks(const char* tag, const std::string& exe, const std::string& root, const ServerArgs& sa, bool quiet) {
    std::vector found;
    // the server's mock engine needs no GPU, driver or cuBLAS
    if (!says(sa.args, "--mock-engine")) found = machine_findings();
    for (const std::string& p : sa.problems) found.push_back({true, p});
    [... logging of each finding omitted ...]
    // The Python half writes its own lines in the same form; 0 is no problem, kPythonProblems is problems it has named,
    // anything else that it did not run to the end.
    std::vector py = {sa.python, "-m", "serve.doctor", "--tag", tag};
    [...]
    const int code = basalt::platform::spawn_and_wait(py);
    const std::string fix = "run `uv sync` in " + root + " (uv: https://docs.astral.sh/uv/getting-started/installation/), "
                            "or name an interpreter with --python";
    if (code == -1) {
        basalt::log::error(tag, "%s", ("Python (" + sa.python + ") was not found: " + fix).c_str());
        return false;
    }
    if (code != 0 && code != kPythonProblems) {
        basalt::log::error(tag, "%s", (sa.python + " did not run serve/doctor.py (exit code " + std::to_string(code) +
                                       "): " + fix).c_str());
        return false;
    }
    return ok && code == 0;
}

int doctor_subcommand(int argc, char** argv) {
    [... argument reading, locating the binary and the install root, choosing the interpreter, entering the root ...]
    const bool ok = run_checks("basalt doctor", exe, root, sa, /*quiet=*/false);
    basalt::log::info("basalt doctor", "%s", ok ? "no problems found" : "a problem above stops `basalt serve`");
    return ok ? 0 : 1;
}
```

## serve/doctor.py (excerpt)

```python
"""The Python half of `basalt doctor` (and of the checks `basalt serve` runs first): the interpreter, the packages uv.lock
pins, the model files the settings name and the port the server would listen on.

    python -m serve.doctor --tag TAG [--quiet] [server args...]

The server arguments are the ones `basalt serve` passes on (--engine-bin, --config, --model, --host, --port, ...), read
the way the server reads them. Each problem is one line `TAG: error: [placeholders stripped on fetch]` on stderr; without --quiet each
check that passes says so on one line `TAG: [placeholder stripped]`. Exit code PROBLEMS (3) when there is a problem, 0 otherwise: any other
code means this module did not run to the end (a Python without the server's files, say), which `basalt doctor` reports as
such.

The interpreter and package checks use the standard library alone and are written for any Python 3, so an old or bare
interpreter is told what to do instead of failing on an import.
"""
[...]
MIN_PYTHON = (3, 12)
[...]
PROBLEMS = 3                                # the exit code that says the problems were named; src/program/cli/doctor_run.cpp

def environment_problems() -> list[str]:
    if sys.version_info[:2] < MIN_PYTHON:
        [... returns: "<python> is Python <found>; the server needs Python 3.12 or newer: run `uv sync` ..." ...]
    try:
        wanted = locked_versions((ROOT / "uv.lock").read_text(encoding="utf-8"))
    except (OSError, ValueError) as e:
        return [f"{ROOT / 'uv.lock'} cannot be read ({e}): download Basalt again"]
    line = package_problem(wanted, installed_version)
    return [line] if line else []

def port_problem(host: str, port: int) -> str | None:
    """None when the server could listen on (host, port), else the line that says it cannot."""
    [... tries to bind a ThreadingHTTPServer on (host, port); on OSError:
         "port {port} on {host} is not free (...): stop what holds it, or give another with --port N" ...]

def settings_problems(argv: list[str]) -> tuple[list[str], list[str]]:
    """(problems, passes) for the model files the settings name and the port, read the way the server reads them."""
    [... a missing --config file: "config file not found: ... give the path of your basalt_config.json";
         a config error: "--config: <error>";
         each missing model file: "...: give the path of an existing .basalt model file";
         then port_problem() on the first model's host and port ...]

def main(argv: list[str]) -> int:
    [... runs environment_problems(); only when it passes, settings_problems(); prints passes (unless --quiet)
         and problems as "<tag>: error: <line>"; returns PROBLEMS if any problem else 0 ...]
```
