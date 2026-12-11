# ux-run.ps1 - run a scripted FTUX scenario in a browser and leave evidence (DESIGN R60, contract C11; story S76, task T76.2)
#   dad ux-run <scenario> [-Unit <id>] [-Steps <list>] [-List] [-Headless] [-Out <dir>]
#                         [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]
# <scenario> is an existing path, or a bare name resolved to <ProjectDir>\docs\ux\<name>.ftux.md.
# Exit: 0 ok | 1 a step FAILED | 2 a bad call or a scenario parse error (nothing started, no folder written)
#       3 no browser could be started | 4 the browser started but a failure left no evidence.
# This task (T76.2) holds the command line, the scenario parser, the -Steps parser and -List. Running the steps
# is T76.3: until then a call without -List that parses cleanly stops with exit 2 and the words "not built yet".
#
# Plain string parameters and no [CmdletBinding()] ON PURPOSE (as motion-check.ps1): an unknown argument is left in
# $args and is exit 2 with a message, not PowerShell's own exit 1. A NAMED parameter given without its value
# (`-Steps` alone) is still a binding error PowerShell ends with exit 1 before any line here runs.
#
# The scenario file (C11): optional first lines `Unit: <id>` and `Url: <base url>`; a step is a line `<n>. <verb> <arguments>`
# starting at column 1, numbered from 1 without gaps; every other line is prose shown before the step that follows it.
# Decisions where C11 is silent (TASKS Open questions "S76 argument errors" give the default: each is a parse error):
#   - Any line that starts with digits, a dot and white space (or the end of the line) is a step line - "2019. was a good
#     year" at column 1 is a parse error (a gap, and the unknown verb 'was'). An indented "  1. x" or "1.5 s" is prose.
#   - Verbs are matched case-insensitively and kept in lower case.
#   - Arguments are separated by spaces or tabs. An argument that starts with a double quote runs to the next double quote,
#     and the quotes are removed. A LITERAL double quote cannot be written inside an argument: a quote inside an unquoted
#     argument, text glued to a closing quote, and an unclosed quote are each a parse error (in CSS use single quotes).
#   - Unit: and Url: are read only in the leading lines (blank lines between them allowed); a Unit: or Url: line at
#     column 1 anywhere later, a second one, or an empty value is a parse error. Unit is safe as a folder name.
#   - A byte above 127 (a UTF-8 byte order mark included), a wrong argument count, a bad value shape, a shot / motion label
#     that is not a plain file name, and a file without any step are parse errors.
#   - Blank lines are not prose. Prose after the last step is kept in TrailingProse (no step follows it).

param(
  [string]$Scenario = "",
  [string]$Unit = "",
  [string]$Steps = "",
  [switch]$List,
  [switch]$Headless,
  [string]$Out = "",
  [string]$ProjectDir = ".",
  [string]$Browser = "auto"
)

# Copy every parameter to a ux* name NOW and use only those below. T76.3 dot-sources motion-check.ps1, and dot-sourcing
# runs ITS param() block: $Url, $Frames, $IntervalMs, $SettleMs, $Selector, $Out, $ProjectDir and $Browser are reset to
# motion-check's defaults in this scope, and it defines Say and $diffSource here. So no name below is Say, and none of
# motion-check's parameter names is read after this block.
$uxScenario = $Scenario
$uxUnit = $Unit
$uxSteps = $Steps
$uxStepsGiven = $PSBoundParameters.ContainsKey('Steps')
$uxList = [bool]$List
$uxHeadless = [bool]$Headless
$uxOut = $Out
$uxProjectDir = $ProjectDir
$uxBrowser = $Browser
$uxExtra = @($args)

function Write-UxLine([string]$m) { Write-Host ("ux-run: " + $m) }

# The twelve verbs of C11, the complete list.
$script:UxVerbs = @('open', 'click', 'type', 'press', 'wait', 'resize', 'reduced-motion', 'expect', 'expect-not', 'shot', 'motion', 'ask')

# A name used as a folder or file name (the unit, a shot / motion label): letters, digits, dot, dash, underscore; starts
# with a letter or digit; no '..'; at most 64 characters. Path separators, ':' and spaces can never get in.
function Test-UxSafeName([string]$Name) {
  if (-not $Name) { return $false }
  if ($Name.Length -gt 64) { return $false }
  if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { return $false }
  if ($Name.Contains('..')) { return $false }
  return $true
}

# Split the argument text of one step. Returns @{ Args = [string[]]; Error = '' or the reason }.
function Split-UxArguments([string]$Text) {
  $list = New-Object System.Collections.Generic.List[string]
  $i = 0
  $n = $Text.Length
  while ($i -lt $n) {
    $c = $Text[$i]
    if ($c -eq ' ' -or $c -eq "`t") { $i++; continue }
    if ($c -eq '"') {
      $close = $Text.IndexOf('"', $i + 1)
      if ($close -lt 0) { return [pscustomobject]@{ Args = [string[]]@(); Error = 'an unclosed double quote' } }
      $j = $close + 1
      if ($j -lt $n -and $Text[$j] -ne ' ' -and $Text[$j] -ne "`t") {
        return [pscustomobject]@{ Args = [string[]]@(); Error = 'text right after a closing double quote (a literal double quote cannot be written inside an argument)' }
      }
      $list.Add($Text.Substring($i + 1, $close - $i - 1))
      $i = $j
      continue
    }
    $j = $i
    while ($j -lt $n -and $Text[$j] -ne ' ' -and $Text[$j] -ne "`t") { $j++ }
    $tokenText = $Text.Substring($i, $j - $i)
    if ($tokenText.Contains('"')) {
      return [pscustomobject]@{ Args = [string[]]@(); Error = ("a double quote inside the argument '" + $tokenText + "' (quote the whole argument; a literal double quote cannot be written)") }
    }
    $list.Add($tokenText)
    $i = $j
  }
  return [pscustomobject]@{ Args = [string[]]$list.ToArray(); Error = '' }
}

# Check one step's arguments against its verb (C11's table). Returns '' when they fit, else the reason.
function Test-UxStepArguments([string]$Verb, [string[]]$Arguments) {
  $a = @($Arguments)
  $k = $a.Count
  $hint = ' (an argument holding a space is written in double quotes)'
  switch ($Verb) {
    'open' {
      if ($k -ne 1) { return "open takes one argument, <url or path>, not $k$hint" }
      if (-not $a[0]) { return 'open needs a url or path' }
    }
    'click' {
      if ($k -ne 1) { return "click takes one argument, <css>, not $k$hint" }
      if (-not $a[0]) { return 'click needs a CSS selector' }
    }
    'type' {
      if ($k -ne 2) { return "type takes two arguments, <css> `"<text>`", not $k$hint" }
      if (-not $a[0]) { return 'type needs a CSS selector' }
    }
    'press' {
      if ($k -ne 1) { return "press takes one argument, <key>, not $k" }
      if (-not $a[0]) { return 'press needs a key' }
    }
    'wait' {
      if ($k -ne 1) { return "wait takes one argument, <ms> or <css>, not $k$hint" }
      if (-not $a[0]) { return 'wait needs milliseconds or a CSS selector' }
      if ($a[0] -match '^\d' -and $a[0] -notmatch '^\d{1,9}$') { return ("wait takes whole milliseconds or a CSS selector, not '" + $a[0] + "'") }
    }
    'resize' {
      if ($k -ne 1) { return "resize takes one argument, <width>x<height>, not $k" }
      if ($a[0] -notmatch '^(\d{1,5})x(\d{1,5})$' -or [int]$Matches[1] -lt 1 -or [int]$Matches[2] -lt 1) { return ("resize takes <width>x<height> in whole pixels above 0 (1280x800), not '" + $a[0] + "'") }
    }
    'reduced-motion' {
      if ($k -ne 1) { return "reduced-motion takes one argument, on or off, not $k" }
      if ($a[0] -ne 'on' -and $a[0] -ne 'off') { return ("reduced-motion takes on or off, not '" + $a[0] + "'") }
    }
    'expect' {
      if ($k -lt 1 -or $k -gt 2) { return "expect takes <css> and an optional `"<text>`", not $k argument(s)$hint" }
      if (-not $a[0]) { return 'expect needs a CSS selector' }
    }
    'expect-not' {
      if ($k -ne 1) { return "expect-not takes one argument, <css>, not $k$hint" }
      if (-not $a[0]) { return 'expect-not needs a CSS selector' }
    }
    'shot' {
      if ($k -ne 1) { return "shot takes one argument, <label>, not $k" }
      if (-not (Test-UxSafeName $a[0])) { return ("shot label '" + $a[0] + "' is not a plain file name (letters, digits, . - _; no path, no '..')") }
    }
    'motion' {
      if ($k -lt 1 -or $k -gt 3) { return "motion takes <label> [frames] [intervalMs], not $k argument(s)" }
      if (-not (Test-UxSafeName $a[0])) { return ("motion label '" + $a[0] + "' is not a plain file name (letters, digits, . - _; no path, no '..')") }
      if ($k -ge 2 -and ($a[1] -notmatch '^\d{1,9}$' -or [int]$a[1] -lt 2)) { return ("motion frames must be a whole number of 2 or more, not '" + $a[1] + "'") }
      if ($k -ge 3 -and ($a[2] -notmatch '^\d{1,9}$' -or [int]$a[2] -lt 400)) { return ("motion intervalMs must be a whole number of 400 or more (C8), not '" + $a[2] + "'") }
    }
    'ask' {
      if ($k -ne 1) { return "ask takes one argument, `"<question>`", not $k$hint" }
      if (-not $a[0]) { return 'ask needs a question' }
    }
    # $script:UxVerbs is the ONE list a verb is checked against (ConvertFrom-UxScenario); a verb in it without a rule here is a bug
    default { return ("no argument rule for the verb '" + $Verb + "'") }
  }
  return ''
}

# Parse a scenario's text (C11 "The scenario file"). Prints nothing; returns one object:
#   Unit           [string]   the Unit: value, '' when none
#   Url            [string]   the Url: value, '' when none
#   Steps          [object[]] one per step, in file order:
#                    Number [int]; Verb [string] (lower case); Args [string[]] (quotes removed);
#                    ArgText [string] (the arguments as written); Prose [string[]] (the non-blank prose lines
#                    before this step, since the previous step); Line [int] (1-based line number)
#   TrailingProse  [string[]] prose after the last step
#   Errors         [string[]] each 'line <n>: <reason>'; empty when the scenario is good
function ConvertFrom-UxScenario([string]$Text) {
  $errors = New-Object System.Collections.Generic.List[string]
  $stepList = New-Object System.Collections.Generic.List[object]
  $prose = New-Object System.Collections.Generic.List[string]
  $unitValue = ''
  $urlValue = ''
  $inHeader = $true
  $expected = 1
  $seen = @{}
  $lines = $Text -split "`n"
  # a final newline leaves one empty piece: not a line of the file
  $count = $lines.Count
  if ($count -gt 0 -and $lines[$count - 1] -eq '') { $count-- }
  for ($idx = 0; $idx -lt $count; $idx++) {
    $lineNo = $idx + 1
    $raw = $lines[$idx].TrimEnd("`r")
    $bad = -1
    for ($p = 0; $p -lt $raw.Length; $p++) { if ([int]$raw[$p] -gt 127) { $bad = $p; break } }
    if ($bad -ge 0) {
      $errors.Add(("line {0}: a character that is not ASCII (code {1}) at column {2} - the file is ASCII (C11)" -f $lineNo, [int]$raw[$bad], ($bad + 1)))
      continue
    }
    $head = [regex]::Match($raw, '^(?i)(Unit|Url):(.*)$')
    if ($head.Success) {
      $key = $head.Groups[1].Value.ToLower()
      $value = $head.Groups[2].Value.Trim()
      if (-not $inHeader) { $errors.Add(("line {0}: a {1}: line is read only in the first lines of the file" -f $lineNo, $head.Groups[1].Value)); continue }
      if ($key -eq 'unit') {
        if ($unitValue) { $errors.Add(("line {0}: a second Unit: line" -f $lineNo)); continue }
        if (-not (Test-UxSafeName $value)) { $errors.Add(("line {0}: Unit: '{1}' is not a unit id that can name a folder (letters, digits, . - _)" -f $lineNo, $value)); continue }
        $unitValue = $value
      } else {
        if ($urlValue) { $errors.Add(("line {0}: a second Url: line" -f $lineNo)); continue }
        if (-not $value -or $value -match '\s') { $errors.Add(("line {0}: Url: needs one base url without spaces" -f $lineNo)); continue }
        $urlValue = $value
      }
      continue
    }
    if ($raw.Trim() -eq '') { continue }
    $inHeader = $false
    $m = [regex]::Match($raw, '^(\d+)\.(?:[ \t]+(.*))?$')
    if (-not $m.Success) { $prose.Add($raw); continue }
    # ---- a step line
    $numText = $m.Groups[1].Value
    $rest = $m.Groups[2].Value.Trim()
    if ($numText.Length -gt 9) { $errors.Add(("line {0}: step number {1} is too large" -f $lineNo, $numText)); $prose.Clear(); continue }
    $num = [int]$numText
    if ($seen.ContainsKey($num)) {
      $errors.Add(("line {0}: step {1} repeats the step {1} of line {2} (steps are numbered from 1 without repeats)" -f $lineNo, $num, $seen[$num]))
    } elseif ($num -ne $expected) {
      $errors.Add(("line {0}: step {1} where step {2} was expected (steps are numbered from 1 without gaps)" -f $lineNo, $num, $expected))
    }
    if (-not $seen.ContainsKey($num)) { $seen[$num] = $lineNo }
    # the next step follows THIS one (not the highest seen), so one stray number is reported once, not on every later line
    $expected = $num + 1
    if (-not $rest) { $errors.Add(("line {0}: step {1} has no verb" -f $lineNo, $num)); $prose.Clear(); continue }
    $vm = [regex]::Match($rest, '^(\S+)(?:[ \t]+(.*))?$')
    $verb = $vm.Groups[1].Value.ToLower()
    $argText = $vm.Groups[2].Value
    if ($script:UxVerbs -notcontains $verb) {
      $errors.Add(("line {0}: unknown verb '{1}' (the verbs are: {2})" -f $lineNo, $vm.Groups[1].Value, ($script:UxVerbs -join ', ')))
      $prose.Clear(); continue
    }
    $split = Split-UxArguments $argText
    if ($split.Error) { $errors.Add(("line {0}: {1}" -f $lineNo, $split.Error)); $prose.Clear(); continue }
    $why = Test-UxStepArguments $verb $split.Args
    if ($why) { $errors.Add(("line {0}: {1}" -f $lineNo, $why)); $prose.Clear(); continue }
    $stepList.Add([pscustomobject]@{
      Number  = $num
      Verb    = $verb
      Args    = [string[]]$split.Args
      ArgText = $argText
      Prose   = [string[]]$prose.ToArray()
      Line    = $lineNo
    })
    $prose.Clear()
  }
  if ($errors.Count -eq 0 -and $stepList.Count -eq 0) { $errors.Add("line 1: the scenario has no step (a step is a line '<n>. <verb> <arguments>')") }
  return [pscustomobject]@{
    Unit          = $unitValue
    Url           = $urlValue
    Steps         = [object[]]$stepList.ToArray()
    TrailingProse = [string[]]$prose.ToArray()
    Errors        = [string[]]$errors.ToArray()
  }
}

# Read a scenario file byte for byte (each byte one character, so a non-ASCII byte is seen and named, never decoded away).
function Read-UxScenarioText([string]$Path) {
  $bytes = [System.IO.File]::ReadAllBytes($Path)
  return [System.Text.Encoding]::GetEncoding('iso-8859-1').GetString($bytes)
}

# Parse a -Steps list (C11: a comma list of step numbers and ranges, '3,5-7') against a scenario of $Count steps.
# Prints nothing; returns @{ Steps = [int[]] sorted, each once (a step named twice runs once - TASKS Open questions
# "S76 re-run of a step"); Error = '' or the reason }. Spaces around items are allowed; an empty item, 0, a number past
# $Count, a reversed range and anything that is not numbers / ranges are refused.
function ConvertFrom-UxStepList([string]$List, [int]$Count) {
  $set = New-Object 'System.Collections.Generic.SortedSet[int]'
  $text = ([string]$List).Trim()
  if (-not $text) { return [pscustomobject]@{ Steps = [int[]]@(); Error = 'an empty step list (write 3,5-7)' } }
  foreach ($item in ($text -split ',')) {
    $it = $item.Trim()
    $one = [regex]::Match($it, '^(\d{1,9})$')
    $range = [regex]::Match($it, '^(\d{1,9})\s*-\s*(\d{1,9})$')
    if ($one.Success) { $lo = [int]$one.Groups[1].Value; $hi = $lo }
    elseif ($range.Success) { $lo = [int]$range.Groups[1].Value; $hi = [int]$range.Groups[2].Value }
    else { return [pscustomobject]@{ Steps = [int[]]@(); Error = ("'" + $it + "' is not a step number or a range (write 3,5-7)") } }
    if ($lo -lt 1 -or $hi -lt 1) { return [pscustomobject]@{ Steps = [int[]]@(); Error = ("'" + $it + "': steps are numbered from 1") } }
    if ($hi -lt $lo) { return [pscustomobject]@{ Steps = [int[]]@(); Error = ("'" + $it + "' is a reversed range (write " + $hi + "-" + $lo + ")") } }
    if ($hi -gt $Count) { return [pscustomobject]@{ Steps = [int[]]@(); Error = ("'" + $it + "': the scenario has " + $Count + " step(s)") } }
    for ($s = $lo; $s -le $hi; $s++) { [void]$set.Add($s) }
  }
  return [pscustomobject]@{ Steps = [int[]]@($set); Error = '' }
}

# A positional argument PowerShell bound to a NAMED parameter: without [CmdletBinding()] every string parameter is
# positional, so 'ux-run landing extra' would quietly set -Unit to 'extra'. Read from the raw command line of a
# 'powershell -File ...ux-run.ps1 ...' call; returns the first stray token, or '' (also when not run that way).
function Get-UxStrayArgument([string[]]$Raw) {
  $start = -1
  for ($i = 1; $i -lt $Raw.Count; $i++) {
    if ($Raw[$i - 1] -match '^-(f|fi|fil|file)$' -and $Raw[$i].Trim('"').ToLower().EndsWith('ux-run.ps1')) { $start = $i + 1; break }
  }
  if ($start -lt 0) { return '' }
  $valueNames = @('Scenario', 'Unit', 'Steps', 'Out', 'ProjectDir', 'Browser')
  $allNames = $valueNames + @('List', 'Headless')
  $positional = 0
  $allowed = 1
  for ($i = $start; $i -lt $Raw.Count; $i++) {
    $t = $Raw[$i]
    $nm = [regex]::Match($t, '^-([A-Za-z]+)(:.*)?$')
    if ($nm.Success) {
      $prefix = $nm.Groups[1].Value
      $hits = @($allNames | Where-Object { $_.StartsWith($prefix, [System.StringComparison]::OrdinalIgnoreCase) })
      if ($hits.Count -eq 1) {
        if ($hits[0] -eq 'Scenario') { $allowed = 0 }
        if ($valueNames -contains $hits[0] -and -not $nm.Groups[2].Success) { $i++ }
      }
      continue
    }
    $positional++
    if ($positional -gt $allowed) { return $t }
  }
  return ''
}

# Dot-sourced ('. .\ux-run.ps1', as the suite does): define the functions above and return - no output, no exit.
if ($MyInvocation.InvocationName -eq '.') { return }

# ================================================================ main
$ErrorActionPreference = 'Stop'
$usage = 'Usage: dad ux-run <scenario> [-Unit <id>] [-Steps <list>] [-List] [-Headless] [-Out <dir>] [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]'

# ---- arguments (exit 2: nothing is started, no folder is written)
if ($uxExtra.Count -gt 0) { Write-UxLine ("ERROR: unknown argument '" + $uxExtra[0] + "'. " + $usage); exit 2 }
$stray = Get-UxStrayArgument ([Environment]::GetCommandLineArgs())
if ($stray) { Write-UxLine ("ERROR: unexpected argument '" + $stray + "' (one <scenario> only). " + $usage); exit 2 }
if (-not $uxScenario) { Write-UxLine ("ERROR: no <scenario> given. " + $usage); exit 2 }
if (-not (Test-Path -LiteralPath $uxProjectDir -PathType Container)) { Write-UxLine ("ERROR: -ProjectDir does not exist: " + $uxProjectDir); exit 2 }
if ($uxUnit -and -not (Test-UxSafeName $uxUnit)) { Write-UxLine ("ERROR: -Unit '" + $uxUnit + "' is not a unit id that can name a folder (letters, digits, . - _)"); exit 2 }

# ---- the scenario: an existing path as it is; a bare name -> <ProjectDir>\docs\ux\<name>.ftux.md
$scenarioPath = $uxScenario
if (-not (Test-Path -LiteralPath $scenarioPath -PathType Leaf)) {
  if ($uxScenario -notmatch '[\\/:]') { $scenarioPath = Join-Path (Join-Path (Join-Path $uxProjectDir 'docs') 'ux') ($uxScenario + '.ftux.md') }
  if (-not (Test-Path -LiteralPath $scenarioPath -PathType Leaf)) { Write-UxLine ("ERROR: no such scenario file: " + $scenarioPath); exit 2 }
}

$parsed = ConvertFrom-UxScenario (Read-UxScenarioText $scenarioPath)
if ($parsed.Errors.Count -gt 0) {
  foreach ($e in $parsed.Errors) { Write-UxLine ("ERROR: " + $scenarioPath + " " + $e) }
  Write-UxLine ("exit 2 - the scenario does not parse; nothing was started")
  exit 2
}

# ---- -Steps (a bad list is a bad call, exit 2)
$selected = [int[]]@($parsed.Steps | ForEach-Object { $_.Number })
if ($uxStepsGiven) {
  $sel = ConvertFrom-UxStepList $uxSteps $parsed.Steps.Count
  if ($sel.Error) { Write-UxLine ("ERROR: -Steps '" + $uxSteps + "': " + $sel.Error); exit 2 }
  $selected = $sel.Steps
}

# ---- -List: every step as written, one line each; no browser, no folder
if ($uxList) {
  foreach ($st in $parsed.Steps) {
    $line = [string]$st.Number + '. ' + $st.Verb
    if ($st.ArgText) { $line += ' ' + $st.ArgText }
    Write-Output $line
  }
  exit 0
}

# TODO T76.3: dot-source motion-check.ps1 HERE (after parsing and after -List) and run $selected in one browser session;
# use only the ux* names above ($uxOut, $uxProjectDir, $uxBrowser, $uxHeadless, $uxUnit, $parsed, $selected, $scenarioPath).
Write-UxLine ("running a scenario is not built yet (T76.3); " + $selected.Count + " step(s) of " + $scenarioPath + " parse clean - use -List to print them. Headless: " + $uxHeadless + "; Out: '" + $uxOut + "'; Browser: " + $uxBrowser)
exit 2
