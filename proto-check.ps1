# proto-check.ps1 - the ONE check a /proto pass ends on: build, test, and commit on green (Story S49, R5).
#
# /proto prototypes against a DRAFT design. It had no build, no test and no commit anywhere, so a pass could
# end on code nobody had run - and it has no task or story id, so close-unit cannot be its check. This is
# the smallest script that closes that gap, because a script gate beats a prose instruction:
#
#   1. CLAUDE.md's "Build:" command            red, or no such line -> nothing is committed, exit 1
#   2. its "Fast test:" command when the file has that line, else its "Test:" command
#                                              red, or ZERO tests reported -> nothing is committed, exit 1
#                                              neither line -> build only, and the run is YELLOW: nothing was tested
#   3. on green or yellow: git add -A, commit "proto: <topic>", print the short sha
#
# Usage (run from the project folder, or pass -ProjectDir):
#   proto-check.ps1 -Title "csv export spike"
#
# Exit codes: 0 = green (committed, or nothing to commit, or no repository to commit to), last line "proto-check OK"
#                 or YELLOW: the tests exited 0 but printed no test count, or CLAUDE.md has no test command at
#                 all (build only) - it still commits, with a WARN, the last line says "proto-check YELLOW - <why>",
#                 and no .dad-verified stamp is written
#             1 = red (build, tests, or the commit was refused) - nothing was committed, "proto-check RED"
#             2 = usage (no -Title, or -ProjectDir does not exist)
#
# NOT A UNIT CLOSE. It ticks nothing in TASKS.md, writes no story marker, no evidence file and no STATUS
# snapshot, does not run the ratchet and does not archive: those belong to close-unit.ps1 and to units that
# have an id. What it shares with close-unit is HOW a project is verified (verify-lib.ps1), the gate log
# (gate id "proto-check", DESIGN C3) and the two things the Stop hook reads: a commit, and the
# .claude\.dad-verified stamp. The project's pre-commit hook (secret scanner, status guard) runs on this
# commit like on any other and is never bypassed.
#
# Left to close-unit on purpose (this is the cheap check): the file-lock retry, the environment-block notice,
# the API-surface refresh and the signature lookup on a compile error.

# CmdletBinding so a MISTYPED parameter is an ERROR rather than a silent default.
[CmdletBinding()]
param(
  # The topic. Required - checked below instead of [Parameter(Mandatory)], which PROMPTS on a console and
  # leaves a model's shell call waiting for input that never comes. A leading "proto:" is stripped.
  [string]$Title = "",
  [string]$ProjectDir = "."
)
$ErrorActionPreference = "Stop"
$kit = $PSScriptRoot

if (-not (Test-Path -LiteralPath $ProjectDir -PathType Container)) {
  Write-Host "ERROR: -ProjectDir does not exist: $ProjectDir" -ForegroundColor Red
  exit 2
}
# The LONG form, as close-unit.ps1 and tidy.ps1 take it (review of 2026-11-24, short-form project path):
# Resolve-Path keeps an 8.3 short path (C:\Users\KOVERM~1\...) while Get-ChildItem's FullName is always long,
# so one folder ends up with two spellings. Never Resolve-Path here.
# The trim is guarded: a drive root trimmed to 'C:' is drive-RELATIVE (it means the cwd on C:, not C:\).
$proj = (Get-Item -LiteralPath $ProjectDir -Force).FullName; if ($proj.Length -gt [System.IO.Path]::GetPathRoot($proj).Length) { $proj = $proj.TrimEnd('\') }

# One line for the commit subject: whitespace flattened, double quotes swapped (PS 5.1 mangles an embedded
# double quote in a native argument), and a leading "proto:" stripped so the subject never reads
# "proto: proto: x" - the same doubling close-unit strips for a title that repeats its id.
$topic = ([regex]::Replace([string]$Title, '\s+', ' ')).Replace([string][char]34, "'").Trim()
while ($topic -match '^(?i)proto\s*:\s*') { $topic = $topic.Substring($Matches[0].Length).Trim() }
if (-not $topic) {
  Write-Host "ERROR: -Title is required - the topic of this /proto pass. It becomes the commit subject 'proto: <topic>'." -ForegroundColor Red
  Write-Host "  proto-check.ps1 -Title `"csv export spike`" [-ProjectDir <dir>]" -ForegroundColor Red
  exit 2
}
$msg = "proto: $topic"

# Gate log (DESIGN C3/C3b, gate "proto-check"): via dad-gates-log.ps1, into the project's
# grades\gates-log.jsonl. ONE line per run, except where the allow line has to be written before the commit
# it announces (so that it lands inside that commit) and the commit then does not happen - those runs leave
# TWO lines, the second correcting the first: allow "... committing as proto: <topic>", then
#   - block "... but the commit was refused: <why>"                 (git or the pre-commit hook refused it)
#   - allow "... nothing could be staged - no commit made"          (status listed a change git add staged none of)
# Fail-open: logging never changes the verdict or the exit code. Written the way
# ratchet.ps1's Write-GateLog is - empty args are omitted (a native call drops them); the reason is
# flattened, quote-swapped and capped before the native call. Keep the arg-cleanup in step with that copy.
function Write-GateLog([string]$decision, [string]$why) {
  try {
    $why = ([regex]::Replace([string]$why, '\s+', ' ')).Replace([string][char]34, "'").Trim()
    if ($why.Length -gt 300) { $why = $why.Substring(0, 300) }
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-gates-log.ps1") -ProjectDir $proj -Gate "proto-check" -Decision $decision -Reason $why 2>$null | Out-Null
  } catch { }
}

# Get-ClaudeCommand, Invoke-Verify and Get-TestCount - the SAME three close-unit.ps1 verifies a unit with.
# They read $proj, set above. An incomplete kit copy says so, instead of a raw CommandNotFoundException.
if (-not (Test-Path -LiteralPath (Join-Path $PSScriptRoot "verify-lib.ps1"))) { Write-Host "ERROR: verify-lib.ps1 is missing next to proto-check.ps1 - this kit copy is incomplete; recopy the kit or re-run install.cmd. Nothing was committed." -ForegroundColor Red; exit 1 }
. (Join-Path $PSScriptRoot "verify-lib.ps1")

function Show-Tail([string]$text) {
  foreach ($l in ($text -split "`r?`n" | Where-Object { $_.Trim() } | Select-Object -Last 15)) {
    Write-Host "    $l" -ForegroundColor DarkYellow
  }
}

# A red check: say what failed, show the tail of its output, log the block, exit 1. Nothing was staged yet.
function Stop-Red([string]$headline, [string]$why, [string]$output, [string]$hint) {
  Write-Host "[proto-check] $headline - nothing was committed." -ForegroundColor Red
  if ($output) { Show-Tail $output }
  if ($hint) { Write-Host "              $hint" -ForegroundColor Red }
  Write-Host "proto-check RED - this pass is NOT done. Fix the above, then run it again." -ForegroundColor Red
  Write-GateLog "block" "proto-check: $why - nothing was committed"
  exit 1
}

# The Stop hook (dad-guard.ps1) allows a turn to end when no code file is uncommitted, or when this stamp is
# newer than the newest uncommitted code edit. A green check leaves both, as a clean close-unit close does.
# Only on green - a red check must stay blocked.
function Write-VerifiedStamp {
  try {
    $dotClaude = Join-Path $proj ".claude"
    if (-not (Test-Path -LiteralPath $dotClaude)) { New-Item -ItemType Directory -Path $dotClaude -Force | Out-Null }
    [System.IO.File]::WriteAllText((Join-Path $dotClaude ".dad-verified"),
      "verified-by: proto-check`r`n", (New-Object System.Text.UTF8Encoding($false)))
  } catch { Write-Host "  WARN could not write the .dad-verified stamp: $($_.Exception.Message)" -ForegroundColor Yellow }
}

Write-Host "[proto-check] project: $proj" -ForegroundColor Cyan
# The report: 'ok' lines (verified) and 'WARN' lines (passed, but not verified), in the order they happened.
$notes = New-Object System.Collections.Generic.List[object]
$yellow = ""      # why this run is YELLOW; empty = green
function Add-Note([string]$kind, [string]$text) { $notes.Add([pscustomobject]@{ Kind = $kind; Text = $text }) }
function Show-Notes {
  foreach ($n in $notes) {
    if ($n.Kind -eq 'WARN') { Write-Host "  WARN $($n.Text)" -ForegroundColor Yellow }
    else { Write-Host "  ok   $($n.Text)" -ForegroundColor Green }
  }
}
# The LAST line is the result a /proto pass reports verbatim: OK (green), YELLOW, or RED (Stop-Red and the
# refused commit below). green = the build and the tests ran; yellow = the tests exited clean but reported
# no count, or the project has no test command (the reason is ON the line, since it is the one line that
# gets quoted); red = nothing was committed.
function Show-Result([string]$suffix) {
  if ($yellow) { Write-Host "proto-check YELLOW$suffix - $yellow" -ForegroundColor Yellow }
  else { Write-Host "proto-check OK$suffix" -ForegroundColor Green }
}

# --- 1) build ---------------------------------------------------------------------------------------
$buildCmd = Get-ClaudeCommand 'Build'
if (-not $buildCmd) {
  Stop-Red "NO BUILD COMMAND FOUND in CLAUDE.md" "no build command found in CLAUDE.md" "" `
    "Fill CLAUDE.md's 'Build:' line first - a '<...>' placeholder counts as empty (with nothing to compile, a syntax check is a build)."
}
Write-Host "[proto-check] build: $buildCmd" -ForegroundColor Cyan
$b = Invoke-Verify $buildCmd
if ($b.Code -ne 0) {
  Stop-Red "BUILD FAILED (exit $($b.Code))" "build failed (exit $($b.Code))" $b.Output ""
}
Add-Note 'ok' "build verified ($buildCmd)"

# --- 2) tests: the quick subset when the project names one, else the suite -----------------------------
# "Cheap" is the point of this check, so 'Fast test:' wins when CLAUDE.md has it (close-unit runs that
# subset on every task close). Zero tests reported is red, as it is for close-unit: a filter that selects
# nothing exits 0.
# YELLOW (owner's decision, 2026-11-24): a command that exits 0 and prints NO count at all is not a refusal
# - it still commits, exit 0 - but nothing confirms a test ran, so it is not reported as verified either:
# a WARN line, a YELLOW result line, the condition in the gate-log reason, and no .dad-verified stamp.
# The same for 'Test:' and 'Fast test:'. (close-unit's own rules for a missing count are not changed.)
# BUILD ONLY IS YELLOW TOO (S49 grade card, 2026-11-24): with no test line at all (absent, or a '<...>'
# placeholder) certainly nothing was tested. That run used to end 'proto-check OK' with the stamp - reported
# BETTER than the run above, where something probably was. Same treatment, and the warning is said ONCE: the
# WARN line of the report (the result line under it carries the reason, as every yellow result line does).
$testKind = 'Fast test'
$testCmd = Get-ClaudeCommand 'Fast test'
if (-not $testCmd) { $testKind = 'Test'; $testCmd = Get-ClaudeCommand 'Test' }
$tested = ""
if (-not $testCmd) {
  $yellow = "the build ran and NOTHING WAS TESTED (CLAUDE.md has no 'Fast test:' and no 'Test:' line)"
  $tested = "NOTHING TESTED - no test command (yellow)"
  Add-Note 'WARN' "the build ran and NOTHING WAS TESTED - CLAUDE.md has no 'Fast test:' and no 'Test:' line"
} else {
  Write-Host "[proto-check] tests (CLAUDE.md '${testKind}:'): $testCmd" -ForegroundColor Cyan
  $t = Invoke-Verify $testCmd
  $count = Get-TestCount $t.Output
  if ($t.Code -ne 0) {
    Stop-Red "TESTS FAILED (exit $($t.Code))" "tests failed (exit $($t.Code), the ${testKind}: command)" $t.Output ""
  }
  if ($count -eq 0) {
    Stop-Red "TESTS RAN ZERO TESTS" "tests ran zero tests (the ${testKind}: command)" $t.Output `
      "A green run of 0 tests verifies nothing: the command selected no test. Fix it, or remove the line."
  }
  if ($count -lt 0) {
    $yellow = "the tests exited 0 but printed NO TEST COUNT, so nothing confirms that any test ran"
    $tested = "tests exited 0 with NO TEST COUNT (yellow)"
    Add-Note 'WARN' "tests exited 0 but printed NO TEST COUNT - nothing confirms that any test ran (CLAUDE.md '${testKind}:')"
  } else {
    $tested = "$count test(s) ran"
    Add-Note 'ok' "tests verified ($tested; CLAUDE.md '${testKind}:')"
  }
}
$green = "build ok, $tested"

# --- 3) commit --------------------------------------------------------------------------------------
# No repository (or no git) is not red: the checks ran and passed, there is just nowhere to commit to.
$haveGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
if (-not $haveGit -or -not (Test-Path -LiteralPath (Join-Path $proj ".git"))) {
  $whyNot = if (-not $haveGit) { "git is not installed" } else { "no git repository here" }
  Write-GateLog "allow" "proto-check: $green, $whyNot - nothing committed"
  if (-not $yellow) { Write-VerifiedStamp }
  Write-Host "== proto-check: $topic ==" -ForegroundColor Cyan
  Show-Notes
  Write-Host "  NOTE $whyNot - there is no git repository to commit to, so nothing was committed." -ForegroundColor Yellow
  Show-Result " (not committed)"
  exit 0
}

$sha = ""
$commitProblem = ""
$nothingToCommit = $false
$allowLogged = $false     # set when this run's last word is already in the gate log (no "nothing to commit" line after it)
Push-Location $proj
# git writes harmless notices (CRLF normalization) to stderr. In PS 5.1 those become NativeCommandError
# records, which ErrorActionPreference=Stop would treat as fatal - so relax it here and judge git ONLY by
# $LASTEXITCODE. Never add '2>&1' to these calls. (As in close-unit.ps1.)
$prevEap = $ErrorActionPreference
$ErrorActionPreference = "Continue"
try {
  # Is there anything to commit? Decided BEFORE the gate-log line is written, because that line changes a
  # tracked file itself: a run on an unchanged tree would otherwise always find "something" and commit a
  # "proto: <topic>" holding nothing but log noise. The log alone is never a reason to commit - its lines
  # ride along with the next real one (close-unit's rule for a re-run). -uall: git collapses an untracked
  # folder to one entry, and a first-ever grades\ would hide the log file inside "?? grades/".
  $dirty = @(git status --porcelain -uall)
  if ($LASTEXITCODE -ne 0) { $commitProblem = "git status exited $LASTEXITCODE" }
  else {
    # The kit keeps its own state in .claude\.dad-* (the stamp below, the ratchet baseline, the open-story
    # list). A project whose .gitignore does not list .claude\ would otherwise see the stamp of run 1 as "a
    # change" in run 2 and commit it - so those files are neither a reason to commit nor ever staged here.
    $real = @($dirty | Where-Object {
        $path = if ($_ -and $_.Length -gt 3) { $_.Substring(3).Trim().Trim('"') } else { "" }
        # only the KIT's own state files (.claude\.dad-*): a project may track .claude\settings.json or its
        # own agents there on purpose, and those are real changes
        $path -and ($path -ne 'grades/gates-log.jsonl') -and ($path -notlike '.claude/.dad-*')
      })
    if ($real.Count -eq 0) { $nothingToCommit = $true }
    else {
      # The allow line is written BEFORE staging so it lands in this very commit; written after, every green
      # check would leave the tree dirty. If the commit is then refused, a block line follows it below
      # (the honest sequence, as in close-unit.ps1). It cannot carry the sha: a commit cannot name itself.
      # (No quote marks around the subject: the log's JSON writer escapes an apostrophe, which reads badly.)
      Write-GateLog "allow" "proto-check: $green - committing as $msg"
      # Everything except the kit's state files (see above): stage all, then take .claude\.dad-* back out of
      # the index. Not an exclude pathspec - "git add -A -- . ':(exclude).claude'" exits 1 with "paths are
      # ignored" as soon as the folder exists AND is gitignored, which is the normal case (measured, git 2.53).
      # The glob reset exits 0 with .claude\ absent, untracked, ignored or tracked, and leaves a tracked
      # .claude\settings.json staged (measured 2026-11-24).
      # $step: WHICH of the two failed. A failing reset used to be reported as "git add exited N".
      $step = "git add -A"
      git add -A | Out-Null
      if ($LASTEXITCODE -eq 0) { $step = "git reset (taking .claude/.dad-* back out of the index)"; git reset -q -- ":(glob).claude/.dad-*" | Out-Null }
      if ($LASTEXITCODE -ne 0) { $commitProblem = "$step exited $LASTEXITCODE" }
      elseif (-not ((git diff --cached --name-only | Out-String).Trim())) {
        # status listed something git add staged none of. The allow line above already says "committing as
        # ..." and no commit follows, so a second line corrects it (it keeps $green: on a yellow run the last
        # line must still carry the condition).
        $nothingToCommit = $true; $allowLogged = $true
        Write-GateLog "allow" "proto-check: $green, nothing could be staged - no commit made"
      }
      else {
        # The identity strings are close-unit.ps1's, so a machine with no git identity can still commit.
        # No --no-verify: the pre-commit hook (secret scanner, status guard) runs and may refuse.
        git -c user.name="DAD-kit" -c user.email="dad-kit@local" commit -q -m $msg | Out-Null
        if ($LASTEXITCODE -ne 0) {
          $commitProblem = "git commit exited $LASTEXITCODE - the project's pre-commit hook (secret scanner, status guard) or git itself refused it; its own message is above"
        } else {
          $last = (git log -1 --format=%s | Out-String).Trim()
          if ($last -cne $msg) { $commitProblem = "the commit did not land (last subject: $last)" }
          else { $sha = (git rev-parse --short HEAD | Out-String).Trim() }
        }
      }
      # Refused: unstage, so the project is as the pass left it (and a later hand commit banks nothing by accident).
      if ($commitProblem) { git reset -q | Out-Null }
    }
  }
} catch { $commitProblem = "git failed: $($_.Exception.Message)" }
finally { $ErrorActionPreference = $prevEap; Pop-Location }

if ($commitProblem) {
  # never "the tests are green" on a run that had no test command
  $passed = if ($testCmd) { "the build and the tests are green" } else { "the build is green (nothing was tested)" }
  Write-Host "[proto-check] COMMIT REFUSED - $passed, but nothing was committed." -ForegroundColor Red
  Write-Host "              $commitProblem" -ForegroundColor Red
  Write-Host "              The files were unstaged again. Fix what the hook names (never --no-verify), then run this again." -ForegroundColor Red
  Write-Host "proto-check RED - this pass is NOT done. Fix the above, then run it again." -ForegroundColor Red
  Write-GateLog "block" "proto-check: $green, but the commit was refused: $commitProblem"
  exit 1
}

if ($nothingToCommit) {
  if (-not $allowLogged) { Write-GateLog "allow" "proto-check: $green, nothing to commit" }
  Add-Note 'ok' "nothing to commit (no change since the last commit) - no commit made"
} else {
  Add-Note 'ok' "committed: $sha $msg"
}
# The stamp says "verified". A yellow run verified the build only (its tests printed no count, or it has no
# test command), so it leaves none: its commit is what satisfies the Stop hook (no uncommitted code), and
# that is true without overstating anything.
if (-not $yellow) { Write-VerifiedStamp }
Write-Host "== proto-check: $topic ==" -ForegroundColor Cyan
Show-Notes
Show-Result ""
exit 0
