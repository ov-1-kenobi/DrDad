# grade-trends.ps1 - the computed half of a retrospective.
#
#   grade-trends.ps1 [-ProjectDir .]     human-readable
#   grade-trends.ps1 -Json               machine-readable
#
# Grade cards are per-unit islands: each one says how ONE story went, and nothing ever asks what keeps
# going wrong ACROSS units. So the same defect gets found, written down, and found again three stories
# later. This reads every card in grades\ and reports the patterns - which is the half a script can do.
# /retro then has a model propose convention changes from these numbers, and a human approves them.
#
# It reports TRENDS, not causes. "Six cards mention error handling" is a fact; whether that means the
# convention is missing or the model is sloppy is a judgement, and it stays with the human.

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
#   grade-trends.ps1 -RecordRetro -Note "..."   append a line to grades\retro-log.md (the last step of /retro)
#   grade-trends.ps1 -Json -EnsureBaseline       what close-unit calls at a story roll-up (0.61.0)
param([string]$ProjectDir = ".", [switch]$Json, [switch]$RecordRetro, [string]$Note = "", [switch]$EnsureBaseline)
$ErrorActionPreference = "Stop"
# GUARD: -ProjectDir must exist. Resolve-Path ERRORS on a missing path but the .cmd wrapper still exited 0,
# so a mistyped path looked like a project with no stories and no tasks. Fail loudly instead.
if (-not (Test-Path -LiteralPath $ProjectDir)) {
  Write-Host "ERROR: -ProjectDir does not exist: $ProjectDir" -ForegroundColor Red
  exit 2
}
$proj = (Resolve-Path -LiteralPath $ProjectDir).Path
$gradesDir = Join-Path $proj "grades"

# --- the retro log (0.61.0, issue 6 options A+C) -------------------------------------------------
# grades\retro-log.md records each /retro and how many stories were DONE at that moment. close-unit reads
# it: when the same suggestion keeps coming back and five stories have closed since the last retro, the
# next story does not roll up until /retro has run. No recurring suggestions = no gate, whatever the count.
. (Join-Path $PSScriptRoot "docs-dir.ps1")
$retroLog = Join-Path $gradesDir "retro-log.md"
function Get-DoneStoryCount {
  $sf = Join-Path (Resolve-DocsDir $proj -Quiet) "STORIES.md"
  if (-not (Test-Path -LiteralPath $sf)) { return 0 }
  return @([System.IO.File]::ReadAllLines($sf) | Where-Object { $_ -match '^#{1,6}\s' -and $_ -match '<!--\s*Status:\s*DONE\b' }).Count
}
function Add-RetroLine([string]$kind, [string]$text) {
  if (-not (Test-Path $gradesDir)) { New-Item -ItemType Directory -Path $gradesDir -Force | Out-Null }
  $head = ""
  if (-not (Test-Path -LiteralPath $retroLog)) {
    $head = "# Retro log`n<!-- One line per /retro (written by 'dad grade-trends -RecordRetro'). close-unit reads the LAST line's`n     'stories DONE' number to know how many stories have closed since. Do not edit by hand. -->`n"
  }
  $line = "- $(Get-Date -Format 'yyyy-MM-dd') $kind; stories DONE: $(Get-DoneStoryCount)" + $(if ($text) { "; " + (($text -replace '\s+', ' ').Trim()) } else { "" })
  [System.IO.File]::AppendAllText($retroLog, ($head + $line + "`n"), (New-Object System.Text.UTF8Encoding($false)))
  return $line
}
if ($RecordRetro) {
  $l = Add-RetroLine "retro recorded" $Note
  Write-Host "recorded in grades\retro-log.md: $l" -ForegroundColor Green
  exit 0
}
if ($EnsureBaseline -and -not (Test-Path -LiteralPath $retroLog)) {
  [void](Add-RetroLine "baseline (no retro yet; counting story closes from here)" "")
}
$doneAtRetro = $null
if (Test-Path -LiteralPath $retroLog) {
  $lastRetro = @([System.IO.File]::ReadAllLines($retroLog) | Where-Object { $_ -match '^- .*stories DONE:\s*\d+' }) | Select-Object -Last 1
  if ($lastRetro) { $doneAtRetro = [int]([regex]::Match($lastRetro, 'stories DONE:\s*(\d+)').Groups[1].Value) }
}
$doneNow = Get-DoneStoryCount
$sinceRetro = if ($null -ne $doneAtRetro) { [Math]::Max(0, $doneNow - $doneAtRetro) } else { 0 }

if (-not (Test-Path $gradesDir)) {
  if ($Json) { [pscustomobject]@{ cards = 0; recurringSuggestions = @(); storyClosesSinceRetro = $sinceRetro; retroDue = $false } | ConvertTo-Json -Depth 5; exit 0 }
  Write-Host "no grades\ folder - nothing to retrospect on yet" -ForegroundColor Yellow
  exit 0
}
$cards = @(Get-ChildItem $gradesDir -Filter *_GRADE.md -File | Sort-Object Name)
if ($cards.Count -eq 0) {
  if ($Json) { [pscustomobject]@{ cards = 0; recurringSuggestions = @(); storyClosesSinceRetro = $sinceRetro; retroDue = $false } | ConvertTo-Json -Depth 5; exit 0 }
  Write-Host "no grade cards yet - run /build (or /grade <id>) first" -ForegroundColor Yellow
  exit 0
}

# Letter grades, newest entry per card. A card keeps a "## Grade history" table, so the LAST grade in it
# is the current one; a unit that needed three rounds tells you more than its final letter does.
$rows = @()
foreach ($c in $cards) {
  $text = Get-Content $c.FullName -Raw
  $id = $c.BaseName -replace '_GRADE$',''
  # Read the grade from the two places a card actually STATES it - never by scanning prose for a capital
  # letter. '\bA\b' matches the word "A", so "A worked example..." would have scored a card as an A.
  # Cards carry '**Current grade: X**' and a '## Grade history' table.
  $grade = "?"
  $m = [regex]::Match($text, '(?im)^\s*\**\s*Current grade:\s*\**\s*([A-F][+-]?)\b')
  if ($m.Success) { $grade = $m.Groups[1].Value }
  # History rows look like:  | 1 | 2026-08-04 | F | initial implementation |
  # The date is not in a fixed column, so match the ROW and pull whichever cell is a bare grade.
  # No trailing '$': in .NET multiline, '$' matches before \n, so on a CRLF file the position after
  # [^\r\n]* is before \r and the anchor never matches. Cards written on Windows counted zero rounds.
  $histRows = @([regex]::Matches($text, '(?m)^\s*\|(?=[^\r\n]*\d{4}-\d{2}-\d{2})[^\r\n]*') | ForEach-Object { $_.Value })
  if ($grade -eq "?" -and $histRows.Count) {
    $cells = ($histRows[-1] -split '\|') | ForEach-Object { $_.Trim() }
    $g = @($cells | Where-Object { $_ -match '^[A-F][+-]?$' }) | Select-Object -First 1
    if ($g) { $grade = $g }
  }
  $rounds = [Math]::Max($histRows.Count, 1)
  # Order by WHEN it was graded, not by filename. Sorted by name, S2..S6 precede T2.1..T6.1 even though
  # the tasks were graded first - so "early vs late" measured alphabetical order, which is noise. The
  # history table carries real dates; use the latest one.
  $when = [datetime]::MinValue
  foreach ($d in [regex]::Matches($text, '\d{4}-\d{2}-\d{2}')) {
    $parsed = $d.Value -as [datetime]
    if ($parsed -and $parsed -gt $when) { $when = $parsed }
  }
  $rows += [pscustomobject]@{
    Id = $id
    When = $when
    Grade = $grade
    Rounds = [Math]::Max($rounds, 1)
    Bytes = $c.Length
    Stub = ($c.Length -lt 800)
  }
}

# Recurring themes. These are the words that actually show up in suggestions; a theme appearing in half
# the cards is a CONVENTION problem, not a run-of-bad-luck problem, and that is the whole point of a retro.
$themes = [ordered]@{
  "error handling"      = 'error handling|exception|try/catch|swallow'
  "tests / coverage"    = '\btest(s|ing)?\b|coverage|assert'
  "naming"              = 'naming|rename|inconsistent name'
  "async correctness"   = '\basync\b|await|GetAwaiter|\.Result\b|deadlock'
  "null / validation"   = '\bnull\b|validation|guard clause|argument check'
  "duplication"         = 'duplicat|copy-paste|DRY'
  "contract adherence"  = 'contract|worked example|C\d+\b'
  "docs / comments"     = 'comment|xml doc|document'
  "dependency hygiene"  = 'dependency|package|csproj|\.sln\b'
  "logging"             = 'logging|logger|trace'
}
$themeHits = [ordered]@{}
foreach ($k in $themes.Keys) { $themeHits[$k] = @() }
foreach ($c in $cards) {
  $text = Get-Content $c.FullName -Raw
  $id = $c.BaseName -replace '_GRADE$',''
  foreach ($k in $themes.Keys) {
    if ($text -match $themes[$k]) { $themeHits[$k] += $id }
  }
}

# RECURRING SUGGESTIONS (issue 6): the same kind of suggestion, with the same owner tag, on three or more
# cards. Read from each card's "## Suggestions" section only - a theme word in the assessment prose is not
# a suggestion. "Same" is (tag, theme): crude, but deterministic, and it is what caught the real case - a
# duplicated-logic refactor suggested on five consecutive cards and never done.
$sugHits = @{}
foreach ($c in $cards) {
  $text = Get-Content $c.FullName -Raw
  $id = $c.BaseName -replace '_GRADE$',''
  $sec = [regex]::Match($text, '(?ms)^##\s*Suggestions\b.*?(?=^##\s|\z)')
  if (-not $sec.Success) { continue }
  foreach ($sl in ($sec.Value -split "`r?`n")) {
    $sm = [regex]::Match($sl, '^\s*(?:\d+[.)]|[-*])\s*\[([a-z-]+)\]\s*(.+)$')
    if (-not $sm.Success) { continue }
    $tag = $sm.Groups[1].Value.ToLower(); $body = $sm.Groups[2].Value.Trim()
    if ($body -match '^(none|nothing)\b') { continue }
    # T46.30: key on the suggestion's OWN first sentence (or its first 160 characters), normalised:
    # lower-case, markdown/backticks stripped, file:line citations and bare numbers collapsed. A theme
    # counts only when its keyword is in THAT text, and a body is filed under the ONE theme whose keyword
    # hits earliest (ties: the theme order above), so no sentence is listed under two themes.
    $first = $body
    $dot = [regex]::Match($first, '[.!?](\s|$)')
    if ($dot.Success) { $first = $first.Substring(0, $dot.Index + 1) }
    if ($first.Length -gt 160) { $first = $first.Substring(0, 160) }
    $norm = $first.ToLower() -replace '[`*_]', ''
    $norm = $norm -replace '[\w./\\-]+:\d+(-\d+)?', '<loc>'
    $norm = $norm -replace '\b\d+\b', '#'
    $bestK = $null; $bestAt = [int]::MaxValue
    foreach ($k in $themes.Keys) {
      $tm = [regex]::Match($norm, $themes[$k], 'IgnoreCase')
      if ($tm.Success -and $tm.Index -lt $bestAt) { $bestAt = $tm.Index; $bestK = $k }
    }
    if ($bestK) {
      $key = "[$tag] $bestK"
      if (-not $sugHits.ContainsKey($key)) { $sugHits[$key] = [pscustomobject]@{ Ids = (New-Object System.Collections.Generic.List[string]); Example = $body } }
      if (-not $sugHits[$key].Ids.Contains($id)) { $sugHits[$key].Ids.Add($id) }
    }
  }
}
$recurringSug = @($sugHits.Keys | Where-Object { $sugHits[$_].Ids.Count -ge 3 } | Sort-Object { -$sugHits[$_].Ids.Count }, { $_ } | ForEach-Object {
  $ex = $sugHits[$_].Example; if ($ex.Length -gt 110) { $ex = $ex.Substring(0, 110) + "..." }
  "$_ - $($sugHits[$_].Ids.Count) cards ($($sugHits[$_].Ids -join ', ')), e.g. '$ex'" })
$retroDue = ($recurringSug.Count -gt 0 -and $null -ne $doneAtRetro -and $sinceRetro -ge 5)

$order = @{ "A+"=1;"A"=2;"A-"=3;"B+"=4;"B"=5;"B-"=6;"C+"=7;"C"=8;"C-"=9;"D+"=10;"D"=11;"D-"=12;"F"=13;"?"=99 }
# Chronological, so the trend means something. Cards with no date fall to the end in name order.
$graded = @($rows | Where-Object { $_.Grade -ne "?" } | Sort-Object When, Id)
$avgIdx = if ($graded.Count) { [Math]::Round((($graded | ForEach-Object { $order[$_.Grade] }) | Measure-Object -Average).Average, 1) } else { 0 }
# Trend: cards are named by unit id, which sorts roughly in build order - compare the first half to the last.
$trend = "n/a"
if ($graded.Count -ge 4) {
  $half = [int]($graded.Count / 2)
  $early = (($graded[0..($half-1)] | ForEach-Object { $order[$_.Grade] }) | Measure-Object -Average).Average
  $late  = (($graded[$half..($graded.Count-1)] | ForEach-Object { $order[$_.Grade] }) | Measure-Object -Average).Average
  $delta = $early - $late          # lower index = better grade, so positive delta = improving
  $trend = if ($delta -gt 0.5) { "improving" } elseif ($delta -lt -0.5) { "DEGRADING" } else { "flat" }
}

$repeat = @($rows | Where-Object { $_.Rounds -ge 2 })
$stubs  = @($rows | Where-Object { $_.Stub })
$recurring = @($themeHits.Keys | Where-Object { $themeHits[$_].Count -ge [Math]::Max(2, [int]($cards.Count * 0.4)) })

$result = [pscustomobject]@{
  cards = $cards.Count
  averageGradeIndex = $avgIdx
  trend = $trend
  needingRework = @($repeat | ForEach-Object { "$($_.Id) x$($_.Rounds)" })
  stubCards = @($stubs | ForEach-Object { $_.Id })
  recurringThemes = @($recurring | ForEach-Object { "$_ ($($themeHits[$_].Count)/$($cards.Count) cards: $($themeHits[$_] -join ', '))" })
  grades = @(($rows | Sort-Object When, Id) | ForEach-Object { "$($_.Id)=$($_.Grade)" })
  recurringSuggestions = $recurringSug
  storyClosesSinceRetro = $sinceRetro
  retroDue = $retroDue
}
if ($Json) { $result | ConvertTo-Json -Depth 5; exit 0 }

Write-Host "== grade trends: $proj ==" -ForegroundColor Cyan
Write-Host ("  cards            : {0}" -f $cards.Count)
Write-Host ("  grades (oldest first): {0}" -f ((($rows | Sort-Object When, Id) | ForEach-Object { "$($_.Id)=$($_.Grade)" }) -join "  "))
Write-Host ("  direction        : {0}" -f $trend) -ForegroundColor $(if ($trend -eq "DEGRADING") { "Red" } elseif ($trend -eq "improving") { "Green" } else { "Gray" })
if ($repeat.Count) {
  Write-Host "  needed rework    : $(($repeat | ForEach-Object { "$($_.Id) x$($_.Rounds)" }) -join ', ')" -ForegroundColor Yellow
}
if ($stubs.Count) {
  Write-Host "  STUB cards       : $(($stubs.Id) -join ', ') - graded but not really assessed" -ForegroundColor Red
}
Write-Host ""
if ($recurring.Count) {
  Write-Host "  RECURRING THEMES - these are convention problems, not bad luck:" -ForegroundColor Yellow
  foreach ($r in $recurring) { Write-Host "    - $r" -ForegroundColor Yellow }
} else {
  Write-Host "  no theme appears in enough cards to call it a pattern yet." -ForegroundColor Green
}
Write-Host ""
if ($recurringSug.Count) {
  Write-Host "  RECURRING SUGGESTIONS - the same suggestion on 3+ cards, still not done:" -ForegroundColor Yellow
  foreach ($r in $recurringSug) { Write-Host "    - $r" -ForegroundColor Yellow }
  $sinceTxt = if ($null -ne $doneAtRetro) { "$sinceRetro stor(y/ies) closed since the last retro" } else { "no retro recorded yet" }
  Write-Host "    ($sinceTxt; at 5, close-unit holds the next story close until /retro has run)" -ForegroundColor $(if ($retroDue) { "Red" } else { "Yellow" })
  if ($retroDue) { Write-Host "    RETRO DUE - run /retro now." -ForegroundColor Red }
} else {
  Write-Host "  no suggestion recurs on 3 or more cards." -ForegroundColor Green
}
Write-Host ""
Write-Host "Themes seen (any count):" -ForegroundColor DarkGray
foreach ($k in $themeHits.Keys) {
  if ($themeHits[$k].Count -gt 0) { Write-Host ("    {0,-20} {1}" -f $k, $themeHits[$k].Count) -ForegroundColor DarkGray }
}
Write-Host ""
Write-Host "These are TRENDS, not causes. /retro turns them into proposed convention changes; you approve them." -ForegroundColor Cyan
exit 0
