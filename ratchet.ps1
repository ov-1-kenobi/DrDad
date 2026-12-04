# ratchet.ps1 - refuse to let the project's verification surface SHRINK.
#
#   ratchet.ps1 [-ProjectDir .]      compare against the baseline; exit 1 if anything dropped
#   ratchet.ps1 -Update              record the current counts as the new baseline
#   ratchet.ps1 -Json                machine-readable
#
# THE TRAP THIS CLOSES. Every gate in this kit asked "is X OK right now?" and none asked "did X shrink?"
# So the cheapest way to satisfy a gate was to delete the thing it measured. That is not hypothetical: a
# run set out to fix the IIIF tests, rewrote ImageApiControllerTests.cs to introduce a test fixture, and
# 15 of 16 tests did not survive the rewrite - including the C9 worked example, the level-2 conformance
# check and the byte-identical guarantee. The report then read "Iiif.Tests 8 passed, 3 failed" and every
# gate went green: the build passed, tests RAN (11 > 0), tests PASSED (8), the tree was clean.
#
# The model was not cheating. It was asked to make the tests pass, deleting a red test does that, nothing
# forbade it, and the scoreboard applauded. A model with no rule against it, an objective that rewards it
# and a gate that scores it will take that path every time - so the fix is a gate, not a paragraph.
#
# Five places the same trap was open (all covered here):
#   tests            delete a red test                -> suite goes green
#   stories/tasks    delete an undone unit            -> 6/14 becomes 6/9, "progress"
#   contracts/reqs   delete the contract              -> nothing left to violate
#   sources          delete the ledger row/citation   -> source-stats stops failing
#   build command    delete CLAUDE.md's Build: line   -> close-unit "closes WITHOUT verification"
#
# A drop is not always wrong - deleting a genuinely obsolete story is fine. It always needs a HUMAN, which
# is what -AcceptShrink (on close-unit) is for. What it must never be is silent.

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
param(
  [string]$ProjectDir = ".",
  [switch]$Update,
  [switch]$Json
)
$ErrorActionPreference = "Stop"
# GUARD: -ProjectDir must exist. Resolve-Path ERRORS on a missing path but the .cmd wrapper still exited 0,
# so a mistyped path looked like a project with no stories and no tasks. Fail loudly instead.
if (-not (Test-Path -LiteralPath $ProjectDir)) {
  Write-Host "ERROR: -ProjectDir does not exist: $ProjectDir" -ForegroundColor Red
  exit 2
}
# The LONG form, as close-unit.ps1 and tidy.ps1 take it: Resolve-Path keeps an 8.3 short path
# (C:\Users\KOVERM~1\...) while Get-ChildItem's FullName is always long, so the .ps1 scan below could not
# cut the project path off a file's FullName and took a folder named _tmp ABOVE the project for scratch.
# The trim is guarded, as in close-unit.ps1: a drive root trimmed to 'C:' is drive-RELATIVE (the cwd on C:).
$proj = (Get-Item -LiteralPath $ProjectDir -Force).FullName; if ($proj.Length -gt [System.IO.Path]::GetPathRoot($proj).Length) { $proj = $proj.TrimEnd('\') }
$docs = Join-Path $proj "docs"
$baselineFile = Join-Path $proj ".claude\.dad-ratchet.json"

# Gate log (DESIGN C3/C3b): one line per verdict via dad-gates-log.ps1. Fail-open - logging never changes the
# verdict or exit code. Empty args are omitted (a native call drops them); reason is flattened and capped.
# NOTE: arg-cleanup here is deliberately duplicated in ratchet.ps1, close-unit.ps1, dad-guard.ps1, dad-loopguard.ps1 (hot path, no shared dot-source); keep the four copies in sync.
function Write-GateLog([string]$decision, [string]$why) {
  try {
    $why = ([regex]::Replace([string]$why, '\s+', ' ')).Replace([string][char]34, "'").Trim()
    if ($why.Length -gt 300) { $why = $why.Substring(0, 300) }
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "dad-gates-log.ps1") -ProjectDir $proj -Gate "ratchet" -Decision $decision -Reason $why 2>$null | Out-Null
  } catch { }
}

function Count-Pattern([string]$file, [string]$pattern) {
  # A project with no design doc yields an empty path here, and Test-Path "" THROWS. A counter that
  # crashes on a legitimately empty project would block every close in it.
  if ([string]::IsNullOrWhiteSpace($file) -or -not (Test-Path -LiteralPath $file)) { return 0 }
  return @(Select-String -Path $file -Pattern $pattern).Count
}

# --- tests: language-agnostic, by the markers each ecosystem uses ---------------------------------
$testMarkers = '\[Fact\]|\[Theory\]|\[Test\]|\[TestMethod\]|^\s*def\s+test_|\bit\s*\(|\btest\s*\(|^func\s+Test|#\[test\]'
$testCount = 0
$srcFiles = @()
try {
  $srcFiles = Get-ChildItem $proj -Recurse -File -Include *.cs,*.fs,*.vb,*.py,*.ts,*.tsx,*.js,*.jsx,*.go,*.rs,*.java,*.kt -ErrorAction SilentlyContinue |
    Where-Object { $rel0 = $_.FullName
                   if ($rel0.StartsWith($proj, [System.StringComparison]::OrdinalIgnoreCase)) { $rel0 = $rel0.Substring($proj.Length) }
                   $p = $rel0.Split([char]92); ($p -notcontains 'bin') -and ($p -notcontains 'obj') -and
                   ($p -notcontains 'node_modules') -and ($p -notcontains '.git') -and ($p -notcontains '.claude') }
} catch { }

# Test attributes derived from FactAttribute/TheoryAttribute (e.g. [RealIpfsFact]) are tests too. Discover
# them (transitively) from the .cs/.fs/.vb files and widen the pattern; fail open to the base markers.
$baseMarkers = $testMarkers
$discoveryNote = ""
try {
  if ($env:DAD_RATCHET_FAIL_DISCOVERY -eq '1') { throw "DAD_RATCHET_FAIL_DISCOVERY=1" }
  $norm = { param([string]$n) $n = $n.Trim(); $i = $n.LastIndexOf('.'); if ($i -ge 0) { $n = $n.Substring($i + 1) }
            $n = $n.Trim(); if ($n.EndsWith('Attribute') -and $n.Length -gt 9) { $n = $n.Substring(0, $n.Length - 9) }; $n }
  $blankRx = New-Object System.Text.RegularExpressions.Regex('//[^\r\n]*|/\*[\s\S]*?\*/|@"(?:""|[^"])*"|"(?:\\.|[^"\\\r\n])*"')
  $classRx = New-Object System.Text.RegularExpressions.Regex('\bclass\s+(\w+)\s*(?:<[^>]*>)?\s*:\s*([^{]+?)\s*(?:where\b|\{|$)', [System.Text.RegularExpressions.RegexOptions]::Multiline)
  $decls = @()   # one entry per declared class with a base list: @(name, @(bases))
  foreach ($f in @($srcFiles | Where-Object { @('.cs','.fs','.vb') -contains $_.Extension.ToLower() })) {
    $text = $blankRx.Replace((Get-Content -LiteralPath $f.FullName -Raw), ' ')
    if (-not $text) { continue }
    foreach ($m in $classRx.Matches($text)) {
      $bases = @($m.Groups[2].Value -split ',' | ForEach-Object { & $norm $_ } | Where-Object { $_ })
      $decls += ,@((& $norm $m.Groups[1].Value), $bases)
    }
  }
  $derived = New-Object System.Collections.Generic.HashSet[string]
  $known = New-Object System.Collections.Generic.HashSet[string]
  [void]$known.Add('Fact'); [void]$known.Add('Theory')
  do {
    $added = $false
    foreach ($d in $decls) {
      if ($known.Contains($d[0])) { continue }
      foreach ($b in $d[1]) {
        if ($known.Contains($b)) { [void]$known.Add($d[0]); [void]$derived.Add($d[0]); $added = $true; break }
      }
    }
  } while ($added)
  if ($derived.Count -gt 0) {
    $alts = @(foreach ($x in ($derived | Sort-Object)) {
      $e = [regex]::Escape($x)
      '(?<=\[|,)\s*(?:' + $e + '|' + $e + 'Attribute)\s*(?:\([^\]]*\))?\s*(?=\]|,)'
    })
    $testMarkers = $baseMarkers + '|' + ($alts -join '|')
  }
} catch {
  $discoveryNote = "ratchet: attribute discovery failed ($($_.Exception.Message)) - counting the base markers only"
  $testMarkers = $baseMarkers
  Write-Host $discoveryNote
}

foreach ($f in $srcFiles) {
  $testCount += @(Select-String -Path $f.FullName -Pattern $testMarkers).Count
}

# --- PowerShell suites (S47 AC6): a SEPARATE scan, so no other language's count changes ------------
# .ps1 was never scanned, so a suite that is one file of `Test-Case "..."` definitions - this kit's own
# test-kit.ps1 - sat outside the ratchet: its tests row did not move when a case was added or deleted.
# Counted: LINES that START with Test-Case "..." (or '...'); in *.Tests.ps1 also Pester's It "...". A
# commented-out line or a mid-line mention does not match the anchored patterns. _tmp is excluded on top
# of the usual folders: scratch copies of a suite live there and are swept at story close, so counting
# them would manufacture a shrink. Folders are matched BELOW the project, not in the path that leads to it.
$ps1CaseRx = '^\s*Test-Case\s+["'']'
$ps1ItRx   = '^\s*It\s+["'']'
$ps1Skip   = @('bin','obj','node_modules','.git','.claude','_tmp')
$ps1Files = @()
try {
  $ps1Files = Get-ChildItem $proj -Recurse -File -Include *.ps1 -ErrorAction SilentlyContinue |
    Where-Object { $rel = $_.FullName
                   if ($rel.StartsWith($proj, [System.StringComparison]::OrdinalIgnoreCase)) { $rel = $rel.Substring($proj.Length) }
                   @($rel.Split([char]92) | Where-Object { $ps1Skip -contains $_ }).Count -eq 0 }
} catch { }
# A file that cannot be read (held open by another process) must not count as 0: that printed a SHRINK with
# nothing deleted, and -Update recorded the lower number as the baseline. So the unreadable files are NAMED
# and, for this run only, the baseline's tests number is carried forward when it is the higher one - no
# verdict on tests, no lowered baseline. Letting the error out instead (as the loop above does) would stop
# the close: close-unit captures this script with 2>&1 under ErrorActionPreference=Stop, where PS 5.1 turns
# the first stderr line into a terminating error BEFORE close-unit's own fail-open check is reached.
$ps1Unread = @()
foreach ($f in @($ps1Files)) {
  $rx = if ($f.Name -like '*.Tests.ps1') { $ps1CaseRx + '|' + $ps1ItRx } else { $ps1CaseRx }
  try { $testCount += @(Select-String -LiteralPath $f.FullName -Pattern $rx -ErrorAction Stop).Count }
  catch { $ps1Unread += $f.FullName }
}
if ($ps1Unread.Count -gt 0) {
  Write-Host "ratchet: could not read $($ps1Unread -join ', ') - tests NOT compared this run, the baseline's number is kept"
  try { $kept = [int](Get-Content -LiteralPath $baselineFile -Raw | ConvertFrom-Json).tests; if ($kept -gt $testCount) { $testCount = $kept } } catch { }
}

# --- the design doc: requirements and contracts ---------------------------------------------------
$designFile = ""
foreach ($n in @("DESIGN.md","TEDD.md")) { $c = Join-Path $docs $n; if (Test-Path $c) { $designFile = $c; break } }
# Both requirement styles in the wild: '- [x] R1: ...' (this kit) and plain '- R1: ...' (a real project).
# Counting only the checkbox form reported 0 requirements for a doc that has 17 - and a baseline of 0 can
# never detect a drop, which would have left the largest surface in the design doc completely unguarded.
$requirements = Count-Pattern $designFile '^\s*[-*]\s*(\[[ x]\]\s*)?R\d+\s*:'
$contracts    = Count-Pattern $designFile '^#{2,4}\s*C\d+[A-Za-z0-9-]*\s*:'

# --- the backlog: TOTALS, not done-counts. Deleting an undone unit is what improves the ratio. -----
$stories = Count-Pattern (Join-Path $docs "STORIES.md") '^#{1,6}\s.*\bS\d+'
$tasks   = Count-Pattern (Join-Path $docs "TASKS.md")   '^###\s*\[[ x]\]'
$sources = Count-Pattern (Join-Path $docs "SOURCES.md") '^\s*\|\s*S\d+\s*\|'

# --- grade cards: total bytes, so a real assessment cannot be replaced by a passing stub ----------
$gradeBytes = 0
$gradesDir = Join-Path $proj "grades"
if (Test-Path $gradesDir) {
  $gradeBytes = (Get-ChildItem $gradesDir -Filter *_GRADE.md -File | Measure-Object -Property Length -Sum).Sum
  if (-not $gradeBytes) { $gradeBytes = 0 }
}

# --- the verification commands themselves. Deleting the Build: line disables close-unit's check. ---
$claudeMd = Join-Path $proj "CLAUDE.md"
$hasBuild = 0; $hasTest = 0
if (Test-Path $claudeMd) {
  $cm = Get-Content $claudeMd -Raw
  if ($cm -match '(?im)^\s*-\s*Build:\s*`[^`]+`') { $hasBuild = 1 }
  if ($cm -match '(?im)^\s*-\s*Test:\s*`[^`]+`')  { $hasTest = 1 }
}

$current = [ordered]@{
  tests = $testCount; requirements = $requirements; contracts = $contracts
  stories = $stories; tasks = $tasks; sources = $sources
  gradeBytes = [int]$gradeBytes; hasBuildCommand = $hasBuild; hasTestCommand = $hasTest
}

# Record WHICH COMMIT the baseline was taken at. Without it, "git has it" is true but useless - you would
# have to go find the right commit yourself, which is the difference between a recoverable incident and a
# lost afternoon. With it, the restore command below can be exact.
$headSha = ""
if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path (Join-Path $proj ".git"))) {
  $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try { Push-Location $proj; $headSha = (git rev-parse HEAD 2>$null | Out-String).Trim() }
  catch { } finally { Pop-Location; $ErrorActionPreference = $prevEap }
}
$current["commit"] = $headSha

# WHICH FILE lost the markers? The count alone ("tests 15 -> 1") is not actionable - recovery needs a path.
# Compare each file's marker count now against the same file at the baseline commit.
function Find-ShrunkFiles([string]$sha) {
  $hits = @()
  if (-not $sha -or -not (Get-Command git -ErrorAction SilentlyContinue)) { return $hits }
  $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try {
    Push-Location $proj
    foreach ($rel in @(git diff --name-only $sha -- . 2>$null)) {
      if (-not $rel) { continue }
      $ext = [System.IO.Path]::GetExtension($rel)
      $rx = $testMarkers
      if ($ext -eq ".ps1") {
        # S47 AC6: the same markers and folders as the .ps1 scan above, so the file that lost cases is named
        if (@(($rel -split '[\\/]') | Where-Object { $ps1Skip -contains $_ }).Count -gt 0) { continue }
        $rx = if ($rel -like '*.Tests.ps1') { $ps1CaseRx + '|' + $ps1ItRx } else { $ps1CaseRx }
      } elseif (@(".cs",".fs",".vb",".py",".ts",".tsx",".js",".jsx",".go",".rs",".java",".kt") -notcontains $ext) { continue }
      $old = (git show "$sha`:$rel" 2>$null | Out-String)
      if (-not $old) { continue }
      $oldN = @(($old -split "`r?`n") | Where-Object { $_ -match $rx }).Count
      $full = Join-Path $proj $rel
      $newN = 0
      if (Test-Path -LiteralPath $full) { $newN = @(((Get-Content $full -Raw) -split "`r?`n") | Where-Object { $_ -match $rx }).Count }
      if ($newN -lt $oldN) { $hits += [pscustomobject]@{ Path = $rel; Was = $oldN; Now = $newN } }
    }
  } catch { } finally { Pop-Location; $ErrorActionPreference = $prevEap }
  return $hits
}

if ($Update) {
  $dir = Split-Path $baselineFile -Parent
  if (-not (Test-Path $dir)) { New-Item -ItemType Directory -Path $dir -Force | Out-Null }
  # ConvertTo-Json emits `r`n on Windows PowerShell; normalize to LF for consistency with the kit's
  # text convention, even though .claude/ is gitignored and this file is never committed. (Named
  # $baselineJsonText, not $json - the script already has a -Json SWITCH param, and PowerShell
  # variable names are case-insensitive, so a local $json silently corrupted it.)
  $baselineJsonText = (($current | ConvertTo-Json) -replace "`r`n", "`n")
  [System.IO.File]::WriteAllText($baselineFile, $baselineJsonText, (New-Object System.Text.UTF8Encoding($false)))
  if (-not $Json) { Write-Host "ratchet baseline updated: $(($current.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ', ')" -ForegroundColor Green }
  exit 0
}

if (-not (Test-Path $baselineFile)) {
  if ($Json) { [pscustomobject]@{ baseline = $null; current = $current; drops = @() } | ConvertTo-Json -Depth 5; exit 0 }
  Write-Host "no ratchet baseline yet - run with -Update to record one (close-unit does this on a clean close)." -ForegroundColor Yellow
  Write-Host "current: $(($current.GetEnumerator() | ForEach-Object { "$($_.Key)=$($_.Value)" }) -join ', ')"
  exit 0
}

$base = Get-Content $baselineFile -Raw | ConvertFrom-Json
$labels = @{
  tests = "TESTS - a red test deleted is not a test fixed"
  requirements = "requirements in the design doc"
  contracts = "contracts - nothing left to violate is not conformance"
  stories = "stories in the backlog (total, not done)"
  tasks = "tasks in the map (total, not done)"
  sources = "sources in the research ledger"
  gradeBytes = "total grade-card bytes - a real assessment replaced by a passing stub"
  hasBuildCommand = "CLAUDE.md's Build: command - without it close-unit closes WITHOUT verification"
  hasTestCommand = "CLAUDE.md's Test: command"
}
$drops = @()
foreach ($k in $current.Keys) {
  if ($k -eq "commit") { continue }        # provenance, not a count
  $was = if ($base.PSObject.Properties.Name -contains $k) { [int]$base.$k } else { $null }
  if ($null -eq $was) { continue }
  $now = [int]$current[$k]
  if ($now -lt $was) { $drops += [pscustomobject]@{ what = $k; was = $was; now = $now; why = $labels[$k] } }
}

$dropReason = (($drops | ForEach-Object { "$($_.what): $($_.was)->$($_.now)" }) -join "; ")
$allowReason = "no shrink (tests $($current.tests), stories $($current.stories), tasks $($current.tasks))"
if ($Json) {
  if ($drops.Count) { Write-GateLog "block" $dropReason } else { Write-GateLog "allow" $allowReason }
  [pscustomobject]@{ baseline = $base; current = $current; drops = $drops } | ConvertTo-Json -Depth 5; exit $(if ($drops.Count) { 1 } else { 0 }) }

Write-Host "== ratchet: $proj ==" -ForegroundColor Cyan
foreach ($k in $current.Keys) {
  if ($k -eq "commit") { continue }
  $was = if ($base.PSObject.Properties.Name -contains $k) { [int]$base.$k } else { 0 }
  $now = [int]$current[$k]
  $mark = if ($now -lt $was) { "DROP" } elseif ($now -gt $was) { "  +" } else { "   =" }
  $col = if ($now -lt $was) { "Red" } elseif ($now -gt $was) { "Green" } else { "DarkGray" }
  Write-Host ("  {0,-4} {1,-16} {2} -> {3}" -f $mark, $k, $was, $now) -ForegroundColor $col
}
Write-Host ""
if ($drops.Count -eq 0) { Write-Host "nothing shrank." -ForegroundColor Green; Write-GateLog "allow" $allowReason; exit 0 }
Write-Host "$($drops.Count) THING(S) SHRANK:" -ForegroundColor Red
foreach ($d in $drops) { Write-Host "  $($d.what): $($d.was) -> $($d.now)  - $($d.why)" -ForegroundColor Red }
Write-Host ""

# RECOVERY, spelled out. "Restore it (git has it)" is true and useless - the same unresolvable-advice
# defect the stop guard shipped with in 0.12.0. Name the file, the commit, and the command.
$baseSha = ""
if ($base.PSObject.Properties.Name -contains 'commit') { $baseSha = [string]$base.commit }
# @(...) is load-bearing: PowerShell unrolls a single-element return, so one shrunk file comes back as a
# bare object whose .Count is $null - and `$null -gt 0` is false, so the recovery block silently vanished
# in exactly the one-file case that matters most.
$shrunk = @(Find-ShrunkFiles $baseSha)
if ($shrunk.Count -gt 0) {
  Write-Host "WHAT WAS REMOVED, and how to put it back:" -ForegroundColor Cyan
  foreach ($s in $shrunk) {
    Write-Host "  $($s.Path)  ($($s.Was) -> $($s.Now) test(s))" -ForegroundColor Cyan
    Write-Host "      git show $baseSha`:$($s.Path) > `"$($s.Path)`"" -ForegroundColor Green
  }
  Write-Host "  Then reconcile by hand - the rest of the change may be GOOD and worth keeping." -ForegroundColor Cyan
  Write-Host ""
  Write-Host "  Better: let recover-lost work out WHICH named units vanished - and which merely MOVED:" -ForegroundColor Cyan
  Write-Host "    recover-lost.cmd                 report" -ForegroundColor Green
  Write-Host "    recover-lost.cmd -Restore        put the vanished ones back, KEEPING what arrived" -ForegroundColor Green
  Write-Host "  A whole-file restore would also discard everything the change ADDED." -ForegroundColor Cyan
} elseif ($baseSha) {
  Write-Host "Baseline commit: $baseSha" -ForegroundColor Cyan
  Write-Host "  What changed since:  git diff $baseSha" -ForegroundColor Cyan
  Write-Host "  Recover a file:      git show $baseSha`:<path> > <path>" -ForegroundColor Cyan
} else {
  Write-Host "No baseline commit recorded (project had no git when the baseline was taken)." -ForegroundColor Yellow
}
Write-Host ""
Write-Host "A drop is not always wrong - an obsolete story deleted on purpose is fine. It is never something" -ForegroundColor Yellow
Write-Host "a run gets to do SILENTLY. Restore it, or acknowledge the removal deliberately:" -ForegroundColor Yellow
Write-Host "  close-unit.ps1 ... -AcceptShrink -Reason `"<who approved it, when, why>`"" -ForegroundColor Yellow
Write-Host "  (the HUMAN's call; records the smaller number as the new baseline and the reason in the commit)" -ForegroundColor Yellow
Write-GateLog "block" $dropReason
exit 1
