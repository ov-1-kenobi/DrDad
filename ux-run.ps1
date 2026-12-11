# ux-run.ps1 - run a scripted FTUX scenario in a browser and leave evidence (DESIGN R60, contract C11; story S76, task T76.2)
#   dad ux-run <scenario> [-Unit <id>] [-Steps <list>] [-List] [-Headless] [-Out <dir>]
#                         [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]
# <scenario> is an existing path, or a bare name resolved to <ProjectDir>\docs\ux\<name>.ftux.md.
# Exit: 0 ok | 1 a step FAILED | 2 a bad call or a scenario parse error (nothing started, no folder written)
#       3 no browser could be started | 4 the browser started but a failure left no evidence.
# T76.2: the command line, the scenario parser, the -Steps parser and -List. T76.3: the run - one headless browser
# (motion-check.ps1's functions, dot-sourced), the selected steps in file order, the evidence folder
# <Out>\<unit>\<yyyymmdd-hhmmss>\ (run.jsonl, answers.md, summary.md). T76.4: 'shot' writes NN-<label>.png and 'motion'
# writes NN-<label>\ (C8's frame files, contact-sheet.png, summary.json) with motion-check.ps1's capture, scorer and writers;
# MOVING / STATIC / UNVERIFIED never change the exit code. T76.5, the console half: at a console without -Steps the steps
# are listed and a selection is read (Resolve-UxSelection), the browser is headed unless -Headless, each step's prose is
# shown before it, an ask reads one line and records it (Format-UxAnswer), and the sign-off line is PRINTED - ux-run never
# runs it, never starts the close of a unit, never writes the feel exemption file and never edits the task map.
# "A console" is decided in ONE place, Get-UxNotConsoleReason: input AND output both not redirected (see there).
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
#   - Unit: and Url: are read only in the leading lines (blank lines between them allowed); among them a second one or an
#     empty value is a parse error. A Unit: or Url: line after the first prose line or step is prose (C11: "every other
#     line is prose"). Unit is safe as a folder name (Test-UxSafeName -Folder: no Windows device name, no trailing dot).
#   - A byte above 127 (a UTF-8 byte order mark included), a control character other than tab (named by line and column),
#     a wrong argument count, a bad value shape, a press key not in $script:UxKeys, a shot / motion label that is not a
#     plain file name, and a file without any step are parse errors. 'on'/'off', the 'x' of resize and key names are
#     accepted in any case and compared case-insensitively when the step runs.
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
# with a letter or digit; no '..'; no trailing dot (Windows drops it); at most 64 characters. Path separators, ':' and
# spaces can never get in. -Folder (the unit id: it names the folder <Out>\<unit> on its own) also refuses the Windows
# device names CON, PRN, AUX, NUL, COM1-9 and LPT1-9, with or without an extension, in any case (T76.3). A label does
# not need that: it is always written behind its 'NN-' step number.
function Test-UxSafeName([string]$Name, [switch]$Folder) {
  if (-not $Name) { return $false }
  if ($Name.Length -gt 64) { return $false }
  if ($Name -notmatch '^[A-Za-z0-9][A-Za-z0-9._-]*$') { return $false }
  if ($Name.Contains('..')) { return $false }
  if ($Name.EndsWith('.')) { return $false }
  if ($Folder -and $Name -match '^(?i)(CON|PRN|AUX|NUL|COM[1-9]|LPT[1-9])(\.|$)') { return $false }
  return $true
}

# The key names 'press' takes (C11 lists Enter, Tab, Escape, ArrowDown, ...), matched in any case. Each is
# @(key, code, windowsVirtualKeyCode, text) for Input.dispatchKeyEvent; text '' = a key that types nothing.
$script:UxKeys = @{
  'Enter' = @('Enter', 'Enter', 13, "`r"); 'Tab' = @('Tab', 'Tab', 9, ''); 'Escape' = @('Escape', 'Escape', 27, '')
  'Backspace' = @('Backspace', 'Backspace', 8, ''); 'Delete' = @('Delete', 'Delete', 46, ''); 'Space' = @(' ', 'Space', 32, ' ')
  'ArrowUp' = @('ArrowUp', 'ArrowUp', 38, ''); 'ArrowDown' = @('ArrowDown', 'ArrowDown', 40, '')
  'ArrowLeft' = @('ArrowLeft', 'ArrowLeft', 37, ''); 'ArrowRight' = @('ArrowRight', 'ArrowRight', 39, '')
  'Home' = @('Home', 'Home', 36, ''); 'End' = @('End', 'End', 35, ''); 'PageUp' = @('PageUp', 'PageUp', 33, ''); 'PageDown' = @('PageDown', 'PageDown', 34, '')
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
      if (-not $script:UxKeys.ContainsKey($a[0])) { return ("press does not know the key '" + $a[0] + "' (the keys are: " + ((@($script:UxKeys.Keys) | Sort-Object) -join ', ') + ")") }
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
    $ctl = -1
    for ($p = 0; $p -lt $raw.Length; $p++) {
      $code = [int]$raw[$p]
      if ($code -gt 127) { $bad = $p; break }
      # a control character (tab and the CR of a CRLF line end excepted): NUL, 0x01-0x08, 0x0B, 0x0C, 0x0E-0x1F, 0x7F
      if ($ctl -lt 0 -and (($code -lt 32 -and $code -ne 9 -and $code -ne 13) -or $code -eq 127)) { $ctl = $p }
    }
    if ($bad -ge 0) {
      $errors.Add(("line {0}: a character that is not ASCII (code {1}) at column {2} - the file is ASCII (C11)" -f $lineNo, [int]$raw[$bad], ($bad + 1)))
      continue
    }
    if ($ctl -ge 0) {
      # reported, and the line is still read below, so its step number keeps the numbering (no second, false gap error)
      $errors.Add(("line {0}: a control character (code {1}) at column {2} - only a tab may stand between arguments" -f $lineNo, [int]$raw[$ctl], ($ctl + 1)))
    }
    $head = $null
    if ($inHeader) { $head = [regex]::Match($raw, '^(?i)(Unit|Url):(.*)$') }
    if ($head -and $head.Success) {
      $key = $head.Groups[1].Value.ToLower()
      $value = $head.Groups[2].Value.Trim()
      if ($key -eq 'unit') {
        if ($unitValue) { $errors.Add(("line {0}: a second Unit: line" -f $lineNo)); continue }
        if (-not (Test-UxSafeName $value -Folder)) { $errors.Add(("line {0}: Unit: '{1}' is not a unit id that can name a folder (letters, digits, . - _; no trailing dot; not a Windows device name such as CON or NUL)" -f $lineNo, $value)); continue }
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

# ================================================================ the console half (T76.5)
# THE one decision "is this a console?" for the step prompt, the headed browser and the ask. Returns '' at a console, else
# the reason. C11 names the input ("with input that is not a console it runs all"); the OUTPUT counts too (a decision
# where C11 is silent): with output redirected (dad ux-run x > log.txt, or piped) a prompt would go into the file or
# pipe and the run would wait for an answer to a question nobody sees - so that run is treated as not a console: all
# steps, no prompt, headless, every ask UNANSWERED. An input or output that cannot be probed counts as redirected
# (as close-unit's console check).
function Get-UxNotConsoleReason {
  $inRedirected = $true
  try { $inRedirected = [Console]::IsInputRedirected } catch { $inRedirected = $true }
  if ($inRedirected) { return 'input is not a console' }
  $outRedirected = $true
  try { $outRedirected = [Console]::IsOutputRedirected } catch { $outRedirected = $true }
  if ($outRedirected) { return 'output is not a console' }
  return ''
}

# One line typed at the console, ended by Enter; $null when the input has ended (Ctrl-Z then Enter, a closed input, or a
# read that throws) - the caller then stops asking, it never loops on an ended input.
function Read-UxConsoleLine {
  $line = $null
  try { $line = [Console]::In.ReadLine() } catch { return $null }
  if ($null -eq $line) { return $null }
  if ($line.Length -gt 0 -and [int]$line[0] -eq 26) { return $null }
  return $line
}

# The steps as -List prints them: '<n>. <verb> <arguments as written>', one string per step.
function Get-UxStepListLines($Parsed) {
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($st in $Parsed.Steps) {
    $line = [string]$st.Number + '. ' + $st.Verb
    if ($st.ArgText) { $line += ' ' + $st.ArgText }
    $out.Add($line)
  }
  return [string[]]$out.ToArray()
}

# One answer typed at the step prompt (C11: "asks for that list (a = all, q = quit, Enter = all)"), for a scenario of
# $Count steps. Prints nothing; returns @{ Action = 'run' | 'quit' | 'refuse'; Steps = [int[]]; Error = '' or the reason }.
# The text is trimmed; 'a' / 'A' or nothing = every step; 'q' / 'Q' = quit; anything else is a -Steps list read by
# ConvertFrom-UxStepList ('3,5-7'), and a list it refuses is 'refuse' with its reason (the prompt asks again).
function Resolve-UxSelection([string]$Text, [int]$Count) {
  $t = ([string]$Text).Trim()
  if ($t -eq '' -or $t -ieq 'a') {
    $all = New-Object System.Collections.Generic.List[int]
    for ($i = 1; $i -le $Count; $i++) { $all.Add($i) }
    return [pscustomobject]@{ Action = 'run'; Steps = [int[]]$all.ToArray(); Error = '' }
  }
  if ($t -ieq 'q') { return [pscustomobject]@{ Action = 'quit'; Steps = [int[]]@(); Error = '' } }
  $sel = ConvertFrom-UxStepList $t $Count
  if ($sel.Error) { return [pscustomobject]@{ Action = 'refuse'; Steps = [int[]]@(); Error = $sel.Error } }
  return [pscustomobject]@{ Action = 'run'; Steps = [int[]]$sel.Steps; Error = '' }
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

# ================================================================ the run (T76.3)
# Everything below calls motion-check.ps1's functions (Invoke-Cdp, Invoke-Js, Invoke-Navigate, ...), dot-sourced by the main
# body after -List has exited. $script:uxJson is the serializer the main body makes (System.Web.Extensions is loaded by
# that dot-source); it turns every selector and text into a JSON literal before it goes into the page.

# Text for the evidence files and the console: every character above 127 becomes \uXXXX (the escape JSON uses, so it can
# be read back) and every control character a space. The evidence files are ASCII (C11) whatever the page or browser said.
function ConvertTo-UxAscii([string]$Text) {
  if ($null -eq $Text) { return '' }
  $sb = New-Object System.Text.StringBuilder
  foreach ($ch in $Text.ToCharArray()) {
    $n = [int]$ch
    if ($n -gt 127) { [void]$sb.Append(('\u{0:x4}' -f $n)) }
    elseif ($n -lt 32 -or $n -eq 127) { [void]$sb.Append(' ') }
    else { [void]$sb.Append($ch) }
  }
  return $sb.ToString()
}

# One run.jsonl line: the serializer writes the JSON (quotes, backslashes and control characters escaped); a character
# above 127 can only stand inside a string there, so it is rewritten as \uXXXX - still the same JSON value, now ASCII.
function ConvertTo-UxJsonLine($Record) {
  $text = $script:uxJson.Serialize($Record)
  $sb = New-Object System.Text.StringBuilder
  foreach ($ch in $text.ToCharArray()) {
    if ([int]$ch -gt 127) { [void]$sb.Append(('\u{0:x4}' -f [int]$ch)) } else { [void]$sb.Append($ch) }
  }
  return $sb.ToString()
}

# A path as the evidence shows it: relative to $Base with forward slashes when it lies under $Base (the committed folder
# then names no machine path), else the full path with forward slashes.
function Get-UxShownPath([string]$Path, [string]$Base) {
  $full = [System.IO.Path]::GetFullPath($Path)
  $b = [System.IO.Path]::GetFullPath($Base).TrimEnd('\', '/') + '\'
  if ($full.StartsWith($b, [System.StringComparison]::OrdinalIgnoreCase)) { $full = $full.Substring($b.Length) }
  return $full.Replace('\', '/')
}

# The scenario's git blob id (C11), from 'git hash-object' (it works outside a repository too). Without git:
# 'unknown (git not found)' (TASKS Open questions "S76 git blob id without git"); a git that fails: 'unknown (git hash-object failed)'.
function Get-UxBlobId([string]$Path) {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return 'unknown (git not found)' }
  $prev = $ErrorActionPreference; $ErrorActionPreference = 'Continue'
  try { $got = @(& git hash-object -- $Path 2>$null); $gitCode = $LASTEXITCODE } finally { $ErrorActionPreference = $prev }
  if ($gitCode -ne 0 -or $got.Count -eq 0 -or ([string]$got[0]).Trim() -notmatch '^[0-9a-f]{40,64}$') { return 'unknown (git hash-object failed)' }
  return ([string]$got[0]).Trim()
}

# open's target (C11: "<url or path> (relative to Url:)"): a url with a scheme (http:, https:, file:, about:, ...) or an
# absolute Windows path is used as it is; anything else is resolved against Url: (itself a url, or a folder path read
# from -ProjectDir); with no Url: it is a path relative to -ProjectDir. Returns an absolute url.
function Resolve-UxTarget([string]$Target, [string]$Base, [string]$ProjectFull) {
  if ($Target -match '^[A-Za-z][A-Za-z0-9+.-]+:') { return ([System.Uri]$Target).AbsoluteUri }
  if ($Target -match '^([A-Za-z]:[\\/]|\\\\)') { return ([System.Uri]$Target).AbsoluteUri }
  if ($Base) {
    $b = $Base
    if ($b -notmatch '^[A-Za-z][A-Za-z0-9+.-]+:') {
      $folder = [System.IO.Path]::GetFullPath([System.IO.Path]::Combine($ProjectFull, $b))
      if (-not $folder.EndsWith('\')) { $folder += '\' }
      $b = ([System.Uri]$folder).AbsoluteUri
    }
    return (New-Object System.Uri -ArgumentList ([System.Uri]$b), $Target).AbsoluteUri
  }
  return ([System.Uri]([System.IO.Path]::GetFullPath([System.IO.Path]::Combine($ProjectFull, $Target)))).AbsoluteUri
}

# $File: what the step wrote, relative to the run folder ('03-home.png', '04-drift/'), or $null - run.jsonl's 'file'.
function New-UxOutcome([string]$Result, [string]$Note, $File = $null) { return [pscustomobject]@{ Result = $Result; Note = $Note; File = $File } }

# Runs $Body in the page as function(sel, txt): the selector and the text go in as JSON literals (DATA), never spliced
# into the script, so a quote or a backslash in a selector is just a character. Returns the string the body returns.
function Invoke-UxPageScript([string]$Body, [string]$Selector, $Text = $null) {
  $js = '(function(sel,txt){' + $Body + '})(' + $script:uxJson.Serialize($Selector) + ',' + $script:uxJson.Serialize($Text) + ')'
  return [string](Invoke-Js $js)
}
# the first match of sel, or the answer "bad;<why>" for a selector the browser refuses
$script:UxFind = 'var e;try{e=document.querySelector(sel)}catch(x){return "bad;"+x.message}'

# The outcome for a selector answer that is not "ok": FAIL naming the selector, or $null when $Answer starts with "ok".
function Get-UxSelectorFault([string]$Answer, [string]$Selector) {
  if ($Answer.StartsWith('bad;')) { return (New-UxOutcome 'FAIL' ("'" + $Selector + "' is not a valid CSS selector: " + $Answer.Substring(4))) }
  if ($Answer -eq 'none') { return (New-UxOutcome 'FAIL' ("no element matches '" + $Selector + "'")) }
  return $null
}

# Waits up to $TimeoutMs for document.readyState 'complete'. A probe that throws (the page is between documents) is retried.
function Wait-UxPageLoad([int]$TimeoutMs) {
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  while ($sw.ElapsedMilliseconds -lt $TimeoutMs) {
    $state = ''
    try { $state = [string](Invoke-Js 'document.readyState') } catch { $state = '' }
    if ($state -eq 'complete') { return $true }
    Start-Sleep -Milliseconds 50
  }
  return $false
}

# ---- the verbs (C11's table). Each returns New-UxOutcome; a throw is turned into a FAIL by Invoke-UxStep.
function Invoke-UxOpen([string]$Target, [string]$Base, [string]$ProjectFull) {
  $url = Resolve-UxTarget $Target $Base $ProjectFull
  # Invoke-Navigate (motion-check.ps1, the ONE Page.navigate) throws on a load error: here that is the step's FAIL
  try { Invoke-Navigate $url } catch { return (New-UxOutcome 'FAIL' ("load error: " + $_.Exception.GetBaseException().Message)) }
  if (-not (Wait-UxPageLoad 30000)) { return (New-UxOutcome 'FAIL' ("the page " + $url + " did not finish loading in 30 s")) }
  return (New-UxOutcome 'PASS' $url)
}

function Invoke-UxClick([string]$Selector) {
  $v = Invoke-UxPageScript ($script:UxFind + 'if(!e){return "none"}e.scrollIntoView({block:"center",inline:"center"});var r=e.getBoundingClientRect();if(r.width<1||r.height<1){return "nobox"}return "ok;"+(r.left+r.width/2)+";"+(r.top+r.height/2)') $Selector
  $fault = Get-UxSelectorFault $v $Selector
  if ($fault) { return $fault }
  if ($v -eq 'nobox') { return (New-UxOutcome 'FAIL' ("the first match of '" + $Selector + "' has no box on screen to click")) }
  $parts = $v.Split(';')
  $inv = [System.Globalization.CultureInfo]::InvariantCulture
  $x = [double]::Parse($parts[1], $inv); $y = [double]::Parse($parts[2], $inv)
  # a real mouse click at the centre of the first match, as a person's
  $null = Invoke-Cdp 'Input.dispatchMouseEvent' @{ type = 'mouseMoved'; x = $x; y = $y }
  $null = Invoke-Cdp 'Input.dispatchMouseEvent' @{ type = 'mousePressed'; x = $x; y = $y; button = 'left'; buttons = 1; clickCount = 1 }
  $null = Invoke-Cdp 'Input.dispatchMouseEvent' @{ type = 'mouseReleased'; x = $x; y = $y; button = 'left'; buttons = 0; clickCount = 1 }
  return (New-UxOutcome 'PASS' '')
}

function Invoke-UxType([string]$Selector, [string]$Text) {
  $v = Invoke-UxPageScript ($script:UxFind + 'if(!e){return "none"}e.scrollIntoView({block:"center"});e.focus();if(document.activeElement!==e){return "nofocus"}try{var n=e.value.length;e.setSelectionRange(n,n)}catch(x){}return "ok"') $Selector
  $fault = Get-UxSelectorFault $v $Selector
  if ($fault) { return $fault }
  if ($v -eq 'nofocus') { return (New-UxOutcome 'FAIL' ("the first match of '" + $Selector + "' cannot take the focus")) }
  # the literal text, one key at a time (a key down that carries the character, then its key up)
  foreach ($ch in $Text.ToCharArray()) {
    $s = [string]$ch
    $null = Invoke-Cdp 'Input.dispatchKeyEvent' @{ type = 'keyDown'; key = $s; text = $s; unmodifiedText = $s }
    $null = Invoke-Cdp 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = $s }
  }
  return (New-UxOutcome 'PASS' '')
}

function Invoke-UxPress([string]$KeyName) {
  if (-not $script:UxKeys.ContainsKey($KeyName)) { return (New-UxOutcome 'FAIL' ("unknown key '" + $KeyName + "'")) }
  $k = $script:UxKeys[$KeyName]
  $down = @{ type = 'rawKeyDown'; key = $k[0]; code = $k[1]; windowsVirtualKeyCode = $k[2]; nativeVirtualKeyCode = $k[2] }
  if ($k[3]) { $down['type'] = 'keyDown'; $down['text'] = $k[3]; $down['unmodifiedText'] = $k[3] }
  $null = Invoke-Cdp 'Input.dispatchKeyEvent' $down
  $null = Invoke-Cdp 'Input.dispatchKeyEvent' @{ type = 'keyUp'; key = $k[0]; code = $k[1]; windowsVirtualKeyCode = $k[2]; nativeVirtualKeyCode = $k[2] }
  return (New-UxOutcome 'PASS' '')
}

function Invoke-UxWait([string]$What) {
  if ($What -match '^\d{1,9}$') { Start-Sleep -Milliseconds ([int]$What); return (New-UxOutcome 'PASS' '') }
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  while ($true) {
    $v = Invoke-UxPageScript ($script:UxFind + 'return e?"ok":"none"') $What
    if ($v.StartsWith('bad;')) { return (Get-UxSelectorFault $v $What) }
    if ($v -eq 'ok') { return (New-UxOutcome 'PASS' '') }
    if ($sw.ElapsedMilliseconds -ge 10000) { return (New-UxOutcome 'FAIL' ("no element matched '" + $What + "' within 10 s")) }
    Start-Sleep -Milliseconds 100
  }
}

function Invoke-UxResize([string]$Size) {
  $wh = $Size -split '[xX]'
  $null = Invoke-Cdp 'Emulation.setDeviceMetricsOverride' @{ width = [int]$wh[0]; height = [int]$wh[1]; deviceScaleFactor = 1; mobile = $false }
  return (New-UxOutcome 'PASS' '')
}

function Invoke-UxReducedMotion([string]$Value) {
  $media = 'no-preference'
  if ($Value -ieq 'on') { $media = 'reduce' }
  $null = Invoke-Cdp 'Emulation.setEmulatedMedia' @{ features = @(@{ name = 'prefers-reduced-motion'; value = $media }) }
  return (New-UxOutcome 'PASS' '')
}

# expect <css> ["<text>"]: the first match exists and, with a text, holds it (case-sensitive, as written) in its value
# (input, textarea, select) or its rendered text (innerText, else textContent).
function Invoke-UxExpect([string]$Selector, $Text) {
  $v = Invoke-UxPageScript ($script:UxFind + 'if(!e){return "none"}if(txt===null){return "ok"}var t;if(e.tagName==="INPUT"||e.tagName==="TEXTAREA"||e.tagName==="SELECT"){t=String(e.value)}else{t=e.innerText||e.textContent||""}if(t.indexOf(txt)>=0){return "ok"}return "notext;"+t.substring(0,200)') $Selector $Text
  $fault = Get-UxSelectorFault $v $Selector
  if ($fault) { return $fault }
  if ($v.StartsWith('notext;')) { return (New-UxOutcome 'FAIL' ("the first match of '" + $Selector + "' does not hold '" + $Text + "'; it holds '" + $v.Substring(7) + "'")) }
  return (New-UxOutcome 'PASS' '')
}

function Invoke-UxExpectNot([string]$Selector) {
  $v = Invoke-UxPageScript ($script:UxFind + 'return e?"found":"none"') $Selector
  if ($v.StartsWith('bad;')) { return (Get-UxSelectorFault $v $Selector) }
  if ($v -eq 'found') { return (New-UxOutcome 'FAIL' ("an element matches '" + $Selector + "'")) }
  return (New-UxOutcome 'PASS' '')
}

# The record of one answer (T76.5, C11 "An ASK answer is free text ended by Enter; an empty answer is recorded as
# (no answer) and counts as ANSWERED"). $Text is the line as typed; $null = the input ended before a line was read.
#   a line with any character other than spaces / tabs -> ANSWERED, note = the line EXACTLY as typed (nothing trimmed,
#                                                         nothing escaped here; the writers keep the files ASCII)
#   '' or only spaces / tabs                           -> ANSWERED, note = '(no answer)'
#   $null                                              -> UNANSWERED (the input ended: nothing was answered)
function Format-UxAnswer($Text) {
  if ($null -eq $Text) { return (New-UxOutcome 'UNANSWERED' 'the input ended before an answer was typed') }
  $typed = [string]$Text
  if ($typed.Trim() -eq '') { return (New-UxOutcome 'ANSWERED' '(no answer)') }
  return (New-UxOutcome 'ANSWERED' $typed)
}

# ask: never a pass. Not a console (Get-UxNotConsoleReason, decided once by the main body into $script:uxNoConsole):
# UNANSWERED, the question not asked (R60, C11). At a console: the question is shown, ONE line is read and recorded by
# Format-UxAnswer - asked once, never again.
$script:uxNoConsole = 'input is not a console'
function Invoke-UxAsk([string]$Question) {
  if ($script:uxNoConsole) { return (New-UxOutcome 'UNANSWERED' ($script:uxNoConsole + ': the question was not asked')) }
  Write-UxLine ('QUESTION: ' + (ConvertTo-UxAscii $Question))
  Write-Host -NoNewline 'ux-run: your answer (one line, Enter ends it; Enter alone = no answer)> '
  return (Format-UxAnswer (Read-UxConsoleLine))
}

# The NN of NN-<label>: the step number, at least two digits (step 7 -> '07'; step 123 -> '123'). Step numbers are unique
# in a scenario, so two steps with the same label never share a name.
function Get-UxStepPrefix([int]$Number) { return ('{0:d2}' -f $Number) }

# shot <label> (T76.4): ONE screenshot of the page as it is (motion-check.ps1's Get-Screenshot: the viewport, no clip),
# written as NN-<label>.png in the run folder. A capture that fails is the step's FAIL; nothing is ever overwritten.
function Invoke-UxShot([string]$Label, [int]$Number, [string]$RunDir) {
  $name = (Get-UxStepPrefix $Number) + '-' + $Label + '.png'
  $path = Join-Path $RunDir $name
  if (Test-Path -LiteralPath $path) { return (New-UxOutcome 'FAIL' ($name + ' exists already in the run folder; nothing is overwritten')) }
  try { [byte[]]$png = Get-Screenshot }
  catch { return (New-UxOutcome 'FAIL' ('the capture failed: ' + $_.Exception.GetBaseException().Message)) }
  [System.IO.File]::WriteAllBytes($path, $png)
  return (New-UxOutcome 'PASS' '' $name)
}

# motion <label> [frames] [intervalMs] (T76.4, C11 "C8 frames + scores + contact sheet in the SAME page load"): the page AS
# IT IS - no navigation, no extra settle, the reduced-motion emulation left as the scenario set it, and none of C8's two
# extra reduced-motion frames (TASKS Open questions "S76 motion details"). C8's schedule (frame 1 at once, then the gaps
# cycle base - 200, base, base + 200 ms), motion-check.ps1's Get-MotionFrames, Measure-MotionPairs and
# Get-MotionPairsNeeded (MOVING when the pairs at or above the minimum are at least two thirds of the pairs, rounded up:
# with 2 frames the ONE pair decides), and its writers: frame-00.png .. in NN-<label>\, Write-ContactSheet, Write-Summary.
# The minimum is C8's: 0.05%, or ONE valid 'Motion check minimum' line of <ProjectDir>\docs\STYLE.md (Read-MotionStyle);
# a line below 0.05 is ignored with a warning. Anything that throws (the capture, frames of different sizes, the files, a
# STYLE.md motion-check refuses) is UNVERIFIED with the error in the note: never a pass, never a FAIL - none of MOVING,
# STATIC and UNVERIFIED changes the exit code (C11). $Run: @{ Dir; ProjectFull; Exe; Version }.
function Invoke-UxMotion([string[]]$Arguments, [int]$Number, $Run) {
  $label = $Arguments[0]
  $nFrames = 4
  if ($Arguments.Count -ge 2) { $nFrames = [int]$Arguments[1] }
  $baseMs = 1500
  if ($Arguments.Count -ge 3) { $baseMs = [int]$Arguments[2] }
  $name = (Get-UxStepPrefix $Number) + '-' + $label
  $dir = Join-Path $Run.Dir $name
  if (Test-Path -LiteralPath $dir) { return (New-UxOutcome 'FAIL' ($name + ' exists already in the run folder; nothing is overwritten')) }
  $notes = New-Object System.Collections.ArrayList
  $warnings = New-Object System.Collections.ArrayList
  $minimum = 0.05
  $minimumSource = 'default'
  $target = ''
  $made = $false
  $browserInfo = [ordered]@{ path = (ConvertTo-UxAscii $Run.Exe); version = (ConvertTo-UxAscii $Run.Version) }
  try {
    $style = Read-MotionStyle $Run.ProjectFull
    if ($style.Faults.Count -gt 0) { throw ('the motion minimum cannot be read: ' + ($style.Faults -join '; ')) }
    if ($style.Minimums.Count -eq 1) {
      $mn = $style.Minimums[0]
      $mv = [double]::Parse($mn.Number, [System.Globalization.CultureInfo]::InvariantCulture)
      if ($mv -lt 0.05) { [void]$warnings.Add('docs\STYLE.md line ' + $mn.Line + " ('" + (ConvertTo-UxAscii $mn.Text) + "') is below 0.05% and is ignored; the default 0.05% is used") }
      else { $minimum = $mv; $minimumSource = 'docs\STYLE.md:' + $mn.Line }
    }
    $null = New-Item -ItemType Directory -Path $dir -ErrorAction Stop
    $made = $true
    $cycle = @(-200, 0, 200)
    $gaps = @(0)
    for ($k = 2; $k -le $nFrames; $k++) { $gaps += ($baseMs + $cycle[($k - 2) % 3]) }
    $sw = [System.Diagnostics.Stopwatch]::StartNew()
    $captured = Get-MotionFrames -Stopwatch $sw -Gaps $gaps -Due 0
    $pngs = @($captured.Pngs)
    $t0 = $captured.Times[0]
    $times = @($captured.Times | ForEach-Object { [int]($_ - $t0) })
    # read AFTER the frames (the step neither navigates nor emulates, so this is the state they were taken in)
    $target = ConvertTo-UxAscii ([string](Invoke-Js 'location.href'))
    $reducedOn = [bool](Invoke-Js 'window.matchMedia("(prefers-reduced-motion: reduce)").matches')
    $nPairs = $nFrames - 1
    $scores = @(Measure-MotionPairs -Pngs $pngs -Second @(1..$nPairs))
    $reaching = @($scores | Where-Object { $_ -ge $minimum }).Count
    $needed = Get-MotionPairsNeeded $nPairs
    if ($reaching -ge $needed) { $resultWord = 'MOVING' } else { $resultWord = 'STATIC' }
    [void]$notes.Add('' + $reaching + ' of ' + $nPairs + ' pair(s) reach the minimum ' + (Format-Pct $minimum) + '% (' + $needed + ' needed); scores: ' + ((@($scores | ForEach-Object { (Format-Pct $_) + '%' })) -join ', '))
    if ($reducedOn) { [void]$notes.Add('captured with prefers-reduced-motion: reduce (the scenario set it)') }
    $shots = @()
    $files = @()
    for ($i = 0; $i -lt $nFrames; $i++) {
      $frameName = ('frame-{0:d2}.png' -f $i)
      [System.IO.File]::WriteAllBytes((Join-Path $dir $frameName), $pngs[$i])
      $files += $frameName
      $shots += , @{ png = $pngs[$i]; label = ('#' + $i + ' t=' + $times[$i] + 'ms'); brush = [System.Drawing.Brushes]::White }
    }
    Write-ContactSheet $shots (Join-Path $dir 'contact-sheet.png')
    $pairList = @()
    for ($i = 0; $i -lt $nPairs; $i++) { $pairList += [pscustomobject]@{ pair = ('' + ($i + 1) + '-' + ($i + 2)); scorePercent = $scores[$i] } }
    Write-Summary $dir ([ordered]@{
      step = $Number; label = $label; url = $target; frames = $nFrames; intervalMs = $baseMs; frameTimesMs = @($times); frameFiles = @($files)
      pairs = @($pairList); minimumPercent = $minimum; minimumSource = $minimumSource; styleDeclaresMotion = $null
      result = $resultWord; notes = @($notes); warnings = @($warnings); exitCode = $null; browser = $browserInfo
      reducedMotion = $null; reducedMotionEmulated = $reducedOn
    })
    $note = (@($notes) -join '; ')
    if ($warnings.Count -gt 0) { $note += '; warning: ' + ($warnings -join '; ') }
    return (New-UxOutcome $resultWord $note ($name + '/'))
  } catch {
    $msg = ConvertTo-UxAscii $_.Exception.GetBaseException().Message
    $file = $null
    if ($made) {
      $file = $name + '/'
      try {
        [void]$notes.Add('failed: ' + $msg)
        Write-Summary $dir ([ordered]@{
          step = $Number; label = $label; url = $target; frames = 0; intervalMs = $baseMs; frameTimesMs = @(); frameFiles = @()
          pairs = @(); minimumPercent = $minimum; minimumSource = $minimumSource; styleDeclaresMotion = $null
          result = 'UNVERIFIED'; notes = @($notes); warnings = @($warnings); exitCode = $null; browser = $browserInfo
          reducedMotion = $null; reducedMotionEmulated = $null
        })
      } catch { }
    }
    return (New-UxOutcome 'UNVERIFIED' ('the frames could not be captured: ' + $msg) $file)
  }
}

# One step: dispatch on the verb; anything that throws (a refused protocol call, a page script error, a closed
# browser) is the step's FAIL with the error as its note - the run goes on (C11). 'motion' catches its own throws
# (UNVERIFIED). $Run: @{ Dir (the run folder); ProjectFull; Exe; Version } for shot and motion.
function Invoke-UxStep($Step, [string]$Base, [string]$ProjectFull, $Run) {
  $a = @($Step.Args)
  try {
    switch ($Step.Verb) {
      'open' { return (Invoke-UxOpen $a[0] $Base $ProjectFull) }
      'click' { return (Invoke-UxClick $a[0]) }
      'type' { return (Invoke-UxType $a[0] $a[1]) }
      'press' { return (Invoke-UxPress $a[0]) }
      'wait' { return (Invoke-UxWait $a[0]) }
      'resize' { return (Invoke-UxResize $a[0]) }
      'reduced-motion' { return (Invoke-UxReducedMotion $a[0]) }
      'expect' { if ($a.Count -ge 2) { return (Invoke-UxExpect $a[0] $a[1]) } else { return (Invoke-UxExpect $a[0] $null) } }
      'expect-not' { return (Invoke-UxExpectNot $a[0]) }
      'ask' { return (Invoke-UxAsk $a[0]) }
      'shot' { return (Invoke-UxShot $a[0] ([int]$Step.Number) $Run.Dir) }
      'motion' { return (Invoke-UxMotion ([string[]]$a) ([int]$Step.Number) $Run) }
      default { return (New-UxOutcome 'FAIL' ("no handler for the verb '" + $Step.Verb + "'")) }
    }
  } catch {
    return (New-UxOutcome 'FAIL' $_.Exception.GetBaseException().Message)
  }
}

# Writes answers.md and summary.md into $Dir (ASCII, LF, no BOM). $Info: Scenario, Blob, Unit, Exe, Version, Selected,
# StepCount, Given, StepsText, Started, Records (the run.jsonl records), Exit, Error, HostLine, SignOff, Stamp.
function Write-UxEvidence([string]$Dir, $Info) {
  $enc = New-Object System.Text.UTF8Encoding($false)
  # ToArray, not @(...): PowerShell 5.1 throws 'Argument types do not match' wrapping a List of Dictionaries in @()
  $recs = [object[]]$Info.Records.ToArray()
  $a = New-Object System.Collections.Generic.List[string]
  $a.Add('# ux-run answers - ' + $Info.Unit + ' - ' + $Info.Stamp)
  $a.Add('')
  $asks = @($recs | Where-Object { $_['verb'] -eq 'ask' })
  if ($asks.Count -eq 0) { $a.Add('No ask step was run.') }
  foreach ($r in $asks) {
    $a.Add('## Step ' + $r['step'])
    $a.Add('Question: ' + (ConvertTo-UxAscii ([string]@($r['args'])[0])))
    if ([string]$r['result'] -eq 'ANSWERED') {
      # T76.5: the words as typed on an indented line of their own - Markdown shows an indented block literally, so
      # quotes, backticks, '|', '#', a leading '-' or '*' in an answer cannot break the file's structure; the spaces
      # typed before and after the words are kept. A character above 127 is written \uXXXX (ASCII file, C11);
      # run.jsonl's note holds the same answer as a JSON string that reads back to the exact characters typed.
      $a.Add('Answer: ANSWERED - as typed, on the indented line below:')
      $a.Add('')
      $a.Add('    ' + (ConvertTo-UxAscii ([string]$r['note'])))
      $a.Add('')
      continue
    }
    $answer = [string]$r['result']
    if ($r['note']) { $answer += ' (' + (ConvertTo-UxAscii ([string]$r['note'])) + ')' }
    $a.Add('Answer: ' + $answer)
    $a.Add('')
  }
  [System.IO.File]::WriteAllText((Join-Path $Dir 'answers.md'), (($a -join "`n") + "`n"), $enc)

  $count = @{ PASS = 0; FAIL = 0; ANSWERED = 0; UNANSWERED = 0; MOVING = 0; STATIC = 0; UNVERIFIED = 0 }
  foreach ($r in $recs) { if ($count.ContainsKey([string]$r['result'])) { $count[[string]$r['result']]++ } }
  $s = New-Object System.Collections.Generic.List[string]
  $s.Add('# ux-run summary - ' + $Info.Unit + ' - ' + $Info.Stamp)
  $s.Add('')
  $s.Add('Scenario: ' + (ConvertTo-UxAscii $Info.Scenario))
  $s.Add('Scenario blob: ' + $Info.Blob)
  $s.Add('Unit: ' + $Info.Unit)
  $s.Add('Browser: ' + (ConvertTo-UxAscii $Info.Exe))
  $s.Add('Browser version: ' + (ConvertTo-UxAscii $Info.Version))
  $s.Add('Steps selected: ' + ($Info.Selected -join ',') + ' (' + $Info.Given + '; the scenario has ' + $Info.StepCount + ' step(s))')
  $s.Add('Started: ' + $Info.Started)
  $s.Add('Exit: ' + $Info.Exit + ' (' + $count.PASS + ' PASS, ' + $count.FAIL + ' FAIL, ' + $count.ANSWERED + ' ANSWERED, ' + $count.UNANSWERED + ' UNANSWERED, ' + $count.MOVING + ' MOVING, ' + $count.STATIC + ' STATIC, ' + $count.UNVERIFIED + ' UNVERIFIED; no exit code is a feel sign-off)')
  if ($Info.Error) { $s.Add('Error: ' + (ConvertTo-UxAscii $Info.Error)) }
  $s.Add('')
  $s.Add('| Step | Verb | Result | File |')
  $s.Add('|---|---|---|---|')
  foreach ($r in $recs) {
    $file = '-'; if ($r['file']) { $file = [string]$r['file'] }
    $s.Add('| ' + $r['step'] + ' | ' + $r['verb'] + ' | ' + $r['result'] + ' | ' + $file + ' |')
  }
  $noted = @($recs | Where-Object { $_['note'] -and $_['result'] -ne 'PASS' })
  if ($noted.Count -gt 0) {
    $s.Add('')
    $s.Add('Notes:')
    foreach ($r in $noted) { $s.Add('- step ' + $r['step'] + ' (' + $r['verb'] + '): ' + (ConvertTo-UxAscii ([string]$r['note']))) }
  }
  $s.Add('')
  $s.Add($Info.HostLine)
  $s.Add('')
  $s.Add('Sign-off (ux-run never runs it; look at the surface, then type it at a console):')
  $s.Add($Info.SignOff)
  if ($Info.Unit -eq 'adhoc') { $s.Add('(adhoc: this run names no task - put the task id after -Id)') }
  [System.IO.File]::WriteAllText((Join-Path $Dir 'summary.md'), (($s -join "`n") + "`n"), $enc)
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
if ($uxUnit -and -not (Test-UxSafeName $uxUnit -Folder)) { Write-UxLine ("ERROR: -Unit '" + $uxUnit + "' is not a unit id that can name a folder (letters, digits, . - _; no trailing dot; not a Windows device name such as CON or NUL)"); exit 2 }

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
  foreach ($line in (Get-UxStepListLines $parsed)) { Write-Output $line }
  exit 0
}

# ---- the console (T76.5): decided ONCE, here, by Get-UxNotConsoleReason ('' = a console)
$script:uxNoConsole = Get-UxNotConsoleReason
$uxHeaded = (-not $script:uxNoConsole) -and (-not $uxHeadless)
$uxPromptText = $null

# ---- the step prompt: at a console without -Steps (C11). Input that is not a console: every step, no prompt. A list
# ConvertFrom-UxStepList refuses is named and the prompt asks again; 'q' - or an input that ends - quits: exit 0, no
# browser started, no folder written (TASKS Open questions "S76 quit").
if (-not $uxStepsGiven -and -not $script:uxNoConsole) {
  Write-UxLine ($scenarioPath + ' - ' + $parsed.Steps.Count + ' step(s):')
  foreach ($line in (Get-UxStepListLines $parsed)) { Write-Host ('  ' + $line) }
  while ($true) {
    Write-Host -NoNewline 'ux-run: steps to run (3,5-7; a or Enter = all; q = quit)> '
    $uxTyped = Read-UxConsoleLine
    if ($null -eq $uxTyped) { $uxPick = [pscustomobject]@{ Action = 'quit'; Steps = [int[]]@(); Error = '' } }
    else { $uxPick = Resolve-UxSelection $uxTyped $parsed.Steps.Count }
    if ($uxPick.Action -eq 'quit') { Write-UxLine 'quit - no browser was started and no folder was written'; Write-UxLine 'exit 0'; exit 0 }
    if ($uxPick.Action -eq 'run') { $selected = $uxPick.Steps; $uxPromptText = $uxTyped.Trim(); break }
    Write-UxLine ('not a step list: ' + (ConvertTo-UxAscii $uxPick.Error) + ' - type it again, or q to quit')
  }
}

# ---- the run (T76.3). Order: dot-source motion-check.ps1 and feel-lib.ps1 -> Initialize-MotionCapture -> Find-Browser
# (none: exit 3) -> Invoke-LeftoverSweep -> Start-MotionBrowser (failed: exit 3; error: exit 4) -> the evidence folder
# (only now, so exits 2 and 3 leave none) -> Connect-MotionCdp -> the steps -> answers.md + summary.md. The finally stops
# the browser and removes its profile on EVERY path. The browser is headed at a console unless -Headless ($uxHeaded, T76.5);
# a 'resize' or the 1280 x 720 start viewport is an emulated viewport, whatever the size of the visible window.
# Dot-sourcing motion-check.ps1 resets $Url, $Frames, $IntervalMs, $SettleMs, $Selector, $Out, $ProjectDir and $Browser here
# and defines Say: nothing below reads those names - only the ux* copies.
$uxExit = 4
$uxProc = $null
$uxProfileDir = $null
$uxProfileLeaf = $null
$uxRunDir = $null
$uxSummaryWritten = $false
$uxExe = ''
$uxVersion = ''
$uxStamp = ''
$uxRecords = New-Object System.Collections.Generic.List[object]
$script:motionStart = @{ Proc = $null; ProfileDir = $null; ProfileLeaf = $null }
$uxProjFull = (Get-Item -LiteralPath $uxProjectDir).FullName
$uxScenarioFull = (Get-Item -LiteralPath $scenarioPath).FullName
$uxUnitName = $uxUnit
if (-not $uxUnitName) { $uxUnitName = $parsed.Unit }
if (-not $uxUnitName) { $uxUnitName = 'adhoc' }
if ($uxOut) { $uxOutRoot = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($uxOut) }
else { $uxOutRoot = Join-Path $uxProjFull 'grades\ux' }
if ($uxStepsGiven) { $uxGiven = '-Steps ' + $uxSteps.Trim() }
elseif ($null -ne $uxPromptText) {
  if ($uxPromptText -eq '') { $uxGiven = 'all (Enter at the prompt)' } else { $uxGiven = "typed at the prompt: '" + (ConvertTo-UxAscii $uxPromptText) + "'" }
}
else { $uxGiven = 'all (' + $script:uxNoConsole + ')' }
$uxStarted = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss'Z'", [System.Globalization.CultureInfo]::InvariantCulture)
$uxInfo = $null
$uxSignOff = ''

try {
  . (Join-Path $PSScriptRoot 'motion-check.ps1')
  . (Join-Path $PSScriptRoot 'feel-lib.ps1')
  $script:uxJson = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  Initialize-MotionCapture

  # ---- the browser (exit 3: no folder)
  $uxExe = Find-Browser $uxBrowser
  $uxLookedFor = Get-BrowserLookedFor $uxBrowser
  if (-not $uxExe) { Write-UxLine ("no browser found - looked for " + $uxLookedFor + "; -Browser was '" + $uxBrowser + "'"); $uxExit = 3; exit 3 }
  # C8 invariant (iv): an earlier, killed run's browsers and profiles go first (this run's do not exist yet)
  $uxSwept = [int](Invoke-LeftoverSweep)
  if ($uxSwept -gt 0) { Write-UxLine ("swept " + $uxSwept + " left-over browser process(es) of an earlier run") }
  # T76.5: a visible browser at a console (C11), unless -Headless; headless whenever it is not a console
  $uxStart = Start-MotionBrowser -Exe $uxExe -LookedFor $uxLookedFor -Which $uxBrowser -Headed:$uxHeaded
  $uxProc = $uxStart.Proc
  $uxProfileDir = $uxStart.ProfileDir
  $uxProfileLeaf = $uxStart.ProfileLeaf
  if ($uxStart.Status -eq 'error') { throw $uxStart.Error }
  if ($uxStart.Status -ne 'ok') { Write-UxLine $uxStart.Message; $uxExit = 3; exit 3 }
  $uxVersion = $uxStart.Version

  # ---- the evidence folder <Out>\<unit>\<yyyymmdd-hhmmss>\ - a NEW one per run (a second run in the same second waits)
  try {
    $uxUnitDir = Join-Path $uxOutRoot $uxUnitName
    if (Test-Path -LiteralPath $uxUnitDir -PathType Leaf) { throw "it is an existing file, not a directory" }
    if (-not (Test-Path -LiteralPath $uxUnitDir)) { $null = New-Item -ItemType Directory -Force -Path $uxUnitDir }
    while ($true) {
      $uxStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
      $uxCand = Join-Path $uxUnitDir $uxStamp
      if (-not (Test-Path -LiteralPath $uxCand)) { $null = New-Item -ItemType Directory -Path $uxCand; $uxRunDir = $uxCand; break }
      Start-Sleep -Milliseconds 1000
    }
  } catch { throw ("the evidence folder under " + $uxOutRoot + " could not be created: " + $_.Exception.GetBaseException().Message) }
  $uxEvidence = Get-UxShownPath $uxRunDir $uxProjFull
  # the line the PERSON types at a console after looking (C9, R55); printed at the end, written into summary.md - never run
  $uxSignOff = Get-FeelSignOffLine $uxUnitName '' ('<what I saw> (evidence: ' + $uxEvidence + ')')
  $uxInfo = @{
    Scenario = (Get-UxShownPath $uxScenarioFull $uxProjFull); Blob = (Get-UxBlobId $uxScenarioFull); Unit = $uxUnitName
    Exe = $uxExe; Version = $uxVersion; Selected = $selected; StepCount = $parsed.Steps.Count; Given = $uxGiven
    Started = $uxStarted; Records = $uxRecords; Exit = 4; Error = ''; Stamp = $uxStamp
    HostLine = ((Get-FeelHostLine) -replace '^Feel-host:', 'Ux-host:')
    SignOff = $uxSignOff
  }
  $uxMode = 'headless'
  if ($uxHeaded) { $uxMode = 'headed' }
  Write-UxLine ($scenarioPath + ": " + $selected.Count + " of " + $parsed.Steps.Count + " step(s); unit " + $uxUnitName + "; browser " + $uxVersion + " (" + $uxMode + ")")

  # ---- connect; the viewport and the media emulation start where motion-check's do (1280 x 720; prefers-reduced-motion
  # no-preference, so the machine's own "show animations" switch does not decide what the page does - T46.43)
  Connect-MotionCdp $uxStart.WsUrl
  $null = Invoke-Cdp 'Emulation.setDeviceMetricsOverride' @{ width = 1280; height = 720; deviceScaleFactor = 1; mobile = $false }
  $null = Invoke-Cdp 'Emulation.setEmulatedMedia' @{ features = @(@{ name = 'prefers-reduced-motion'; value = 'no-preference' }) }

  # ---- the steps, in file order; a FAIL does not stop the run (C11). Each line of run.jsonl is written as its step ends.
  $uxJsonl = Join-Path $uxRunDir 'run.jsonl'
  $uxEnc = New-Object System.Text.UTF8Encoding($false)
  [System.IO.File]::WriteAllText($uxJsonl, '', $uxEnc)
  $uxInv = [System.Globalization.CultureInfo]::InvariantCulture
  $uxRunCtx = @{ Dir = $uxRunDir; ProjectFull = $uxProjFull; Exe = $uxExe; Version = $uxVersion }
  foreach ($uxStep in $parsed.Steps) {
    if ($selected -notcontains $uxStep.Number) { continue }
    # T76.5: the prose lines before this step (T76.2 attaches them to it), shown before it runs - in every mode, so a
    # redirected run's log reads as the person's screen does. A skipped step's prose is not shown.
    foreach ($uxProse in @($uxStep.Prose)) { Write-UxLine ('| ' + $uxProse.Trim()) }
    $uxAt = [DateTime]::UtcNow.ToString("yyyy-MM-dd'T'HH:mm:ss.fff'Z'", $uxInv)
    $uxSw = [System.Diagnostics.Stopwatch]::StartNew()
    $uxOutcome = Invoke-UxStep $uxStep $parsed.Url $uxProjFull $uxRunCtx
    $uxMs = [int]$uxSw.ElapsedMilliseconds
    $uxRec = New-Object 'System.Collections.Generic.Dictionary[string,object]'
    $uxRec['step'] = [int]$uxStep.Number
    $uxRec['verb'] = [string]$uxStep.Verb
    $uxRec['args'] = [string[]]@($uxStep.Args)
    $uxRec['start'] = $uxAt
    $uxRec['ms'] = $uxMs
    $uxRec['result'] = [string]$uxOutcome.Result
    $uxRec['file'] = $null
    if ($uxOutcome.File) { $uxRec['file'] = [string]$uxOutcome.File }
    $uxRec['note'] = [string]$uxOutcome.Note
    $uxRecords.Add($uxRec)
    [System.IO.File]::AppendAllText($uxJsonl, ((ConvertTo-UxJsonLine $uxRec) + "`n"), $uxEnc)
    $uxLine = "step " + $uxStep.Number + " " + $uxStep.Verb
    if ($uxStep.ArgText) { $uxLine += " " + $uxStep.ArgText }
    $uxLine += ": " + $uxOutcome.Result
    if ($uxOutcome.Note -and $uxOutcome.Result -ne 'PASS') { $uxLine += " - " + $uxOutcome.Note }
    Write-UxLine (ConvertTo-UxAscii $uxLine)
  }
  # prose after the scenario's LAST step follows that step: shown after the steps when that step ran, else not at all
  $uxLastNumber = $parsed.Steps[$parsed.Steps.Count - 1].Number
  if ($selected -contains $uxLastNumber) { foreach ($uxProse in @($parsed.TrailingProse)) { Write-UxLine ('| ' + $uxProse.Trim()) } }

  # ---- the exit code (C11): 1 when a step FAILED; PASS, UNANSWERED, MOVING, STATIC and UNVERIFIED leave it 0
  $uxRunExit = 0
  foreach ($uxRec in $uxRecords) { if ($uxRec['result'] -eq 'FAIL') { $uxRunExit = 1 } }
  $uxInfo.Exit = $uxRunExit
  Write-UxEvidence $uxRunDir $uxInfo
  $uxSummaryWritten = $true
  $uxExit = $uxRunExit
}
catch {
  Write-UxLine ("ERROR: " + (ConvertTo-UxAscii $_.Exception.GetBaseException().Message))
  # anything that throws out here (not a step: a step's throw is its own FAIL) is exit 4 - the browser start, the folder,
  # the protocol connection, the evidence files
  $uxExit = 4
  # a failure AFTER the folder exists: write what there is, with the error (exit 4, as C8)
  if ($uxRunDir -and $uxInfo -and -not $uxSummaryWritten) {
    try {
      $uxInfo.Exit = 4
      $uxInfo.Error = $_.Exception.GetBaseException().Message
      Write-UxEvidence $uxRunDir $uxInfo
    } catch { }
  }
}
finally {
  # on EVERY path: close the browser, stop what still carries OUR profile name, remove the profile. A start that never
  # returned (a Ctrl-C during its wait) published its state to $script:motionStart.
  if (-not $uxProfileLeaf -and $script:motionStart.ProfileLeaf) {
    $uxProc = $script:motionStart.Proc
    $uxProfileDir = $script:motionStart.ProfileDir
    $uxProfileLeaf = $script:motionStart.ProfileLeaf
  }
  if ($uxProfileLeaf) { Stop-MotionBrowser -Proc $uxProc -ProfileLeaf $uxProfileLeaf -ProfileDir $uxProfileDir }
  if ($uxRunDir) {
    Write-UxLine ("evidence: " + $uxRunDir)
    # T76.5 Do 4: on EVERY run that wrote a folder - the complete line for the person to type at a console after looking
    if ($uxSignOff) { Write-UxLine ("sign-off (ux-run never runs it; look at the surface, then type it at a console): " + $uxSignOff) }
  }
  Write-UxLine ("exit " + $uxExit)
}
exit $uxExit
