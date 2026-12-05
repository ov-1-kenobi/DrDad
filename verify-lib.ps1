# verify-lib.ps1 - dot-sourced library (Story S49, T49.2). No work at load beyond the contract check below.
#
# The three functions a script needs to VERIFY a project: read a command out of CLAUDE.md, run it, and count
# the tests it reports. They were written in close-unit.ps1 and moved here unchanged when proto-check.ps1
# needed the same three, so that "what counts as a build command" and "how many tests ran" have ONE
# definition: a fix to the test-count patterns must not have to be made twice (the 2026-10-01 fix below
# would have left a second copy reading 0 on a green run).
#
# Loaded by: close-unit.ps1, proto-check.ps1 -   . (Join-Path $PSScriptRoot "verify-lib.ps1")
# CONTRACT WITH THE CALLER: $proj must be set (the project folder, an absolute path) before any of these
# is CALLED. Get-ClaudeCommand reads $proj\CLAUDE.md and Invoke-Verify runs the command in $proj. They read
# the caller's $proj exactly as they did when they were defined inside close-unit.ps1.
# Checked at load, loudly: an unset $proj would make Join-Path throw far from the cause, inside a function.
if (-not (Get-Variable -Name proj -ValueOnly -ErrorAction SilentlyContinue)) {
  throw "verify-lib.ps1: the caller must set `$proj (the project folder) before dot-sourcing this file"
}

# Pull a command out of CLAUDE.md's "## Build / test" block ("Build", "Test" or "Fast test").
function Get-ClaudeCommand([string]$kind) {
  $cm = Join-Path $proj "CLAUDE.md"
  if (-not (Test-Path $cm)) { return "" }
  $raw = Get-Content $cm -Raw
  # Prefer the backtick-quoted command when the line has one. A model routinely appends trailing prose
  # after the closing backtick (e.g. "- Build: `npm run build` (root workspace)") - the old single regex
  # required only whitespace after the closing backtick, so that trailing text made the WHOLE line fail
  # to match and silently returned "". Match the backtick span on its own first; only if the line carries
  # no backticks at all, fall back to the rest of the line, trimmed.
  $m = [regex]::Match($raw, "(?m)^\s*-\s*\*{0,2}$kind\*{0,2}\s*:\s*``([^``\r\n]+)``")
  if (-not $m.Success) {
    $m = [regex]::Match($raw, "(?m)^\s*-\s*\*{0,2}$kind\*{0,2}\s*:\s*([^\r\n]+?)\s*$")
  }
  if (-not $m.Success) { return "" }
  $v = $m.Groups[1].Value.Trim()
  if ($v -match '^<' -or $v -match 'set in .design') { return "" }   # unfilled placeholder
  return $v
}

# Run a command in a CHILD shell (never Invoke-Expression: a string containing 'exit' would kill us).
function Invoke-Verify([string]$cmd) {
  Push-Location $proj
  $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try   { $out = (cmd /c "$cmd" | Out-String); $code = $LASTEXITCODE }
  catch { $out = $_.Exception.Message; $code = 1 }
  finally { $ErrorActionPreference = $prevEap; Pop-Location }
  return [pscustomobject]@{ Output = $out; Code = $code }
}

# How many tests actually ran? -1 = could not tell. A story must never close on 0 or unknown: mediamotor
# had six test projects missing from the .sln, so 'dotnet test' printed "Build succeeded" and ran NOTHING.
# Each pattern takes its LAST match: runners print their totals at the END, so earlier "N passed" text (a
# test NAME, a log line) must not win. 2026-10-01: a test named "...; 0 passed refuses" printed on a PASS
# line made first-match read 0 and refuse a green 243-test run (T21.3).
# Node's test runner (node --test) prints '# tests 14' (TAP) or '<info sign> tests 14' (default reporter, which
# can arrive as the cp1252 mojibake of the sign); the first pattern reads that whole line and nothing else, and
# '# tests 0' reads 0 so the zero-tests gate still refuses it (T46.39, found in the T67.3 run of 2026-12-05).
function Get-TestCount([string]$out) {
  foreach ($rx in @('(?im)^[^A-Za-z0-9\r\n]{0,8}tests[ \t]+(\d+)[ \t]*\r?$',
                    '(?im)^\s*Total:\s*(\d+)', '(?i)Total tests:\s*(\d+)', '(?i)Tests run:\s*(\d+)',
                    '(?i)(\d+)\s+passed', '(?i)Passed:\s*(\d+)', '(?i)(\d+)\s+test\(s\)')) {
    $ms = [regex]::Matches($out, $rx)
    if ($ms.Count -gt 0) { return [int]$ms[$ms.Count - 1].Groups[1].Value }
  }
  # "No test matches the given testcase filter" is dotnet's exit-0 answer to a --filter that selects nothing.
  if ($out -match '(?i)(no tests? (were run|to run|ran|available)|zero tests|found 0 test|no test matches)') { return 0 }
  return -1
}
