# feel-lib.ps1 - dot-sourced library (S63, contract C9). No work at load.
#
# The one home of what the feel gate reads: the tag test, the exemption reader and the sign-off command
# line. close-unit.ps1 and (T63.4) doc-stats.ps1 dot-source it; there must never be a second copy of the
# tag test or of the exemption reader.
# Every function has an INLINE parameter list (a dot-sourced library has no script-level param block).

# C9 "The tag": [feel] is recognised anywhere in the heading line, in any case, beside another tag or alone.
function Test-FeelTag([string]$Heading) {
  return ($Heading -match '(?i)\[feel\]')
}

# C9 "grades/feel-exempt.txt": the owner's file, read as grades\e2e-exempt.txt is read. Returns an ordered
# map id -> reason (ids compare without case, as a task id does everywhere else in close-unit). A blank line
# and a line that starts with '#' are skipped; the id is the text before the FIRST '#', trimmed; the reason
# is the text after it, trimmed. The reason is REQUIRED: a line with no '#', or with nothing but spaces
# after it, exempts NOTHING and is not in the map. An id listed twice keeps its first reason. No file: an
# empty map. Never writes.
function Get-FeelExemptions([string]$ProjectDir) {
  $map = [ordered]@{}
  $file = Join-Path $ProjectDir "grades\feel-exempt.txt"
  if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $map }
  foreach ($line in [System.IO.File]::ReadAllLines($file)) {
    $text = ([string]$line).Trim()
    if (-not $text -or $text.StartsWith('#')) { continue }
    if ($text -match '(?i)^ACK-REMOVED(\s|$)') { continue }   # T46.44: an acknowledgment of a removed tag is NEVER an exemption
    $cut = $text.IndexOf('#')
    if ($cut -lt 0) { continue }                       # no reason at all: exempts nothing
    $id = $text.Substring(0, $cut).Trim()
    $reason = $text.Substring($cut + 1).Trim()
    if (-not $id -or -not $reason) { continue }        # '#' with nothing but spaces after it: exempts nothing
    if (-not $map.Contains($id)) { $map[$id] = $reason }
  }
  return $map
}

# T46.44: the owner's acknowledgments of a removed [feel] tag, from the same file: a line 'ACK-REMOVED <id>   # reason'
# (keyword without case; ONE id, no spaces in it, no wildcard; the reason after the first '#' is REQUIRED). Returns an
# ordered map id -> reason; a line with no reason, with no id or with more than one word as the id is not in it. An
# ack never exempts a close (Get-FeelExemptions skips it). No file: an empty map. Never writes.
function Get-FeelRemovedAcks([string]$ProjectDir) {
  $map = [ordered]@{}
  $file = Join-Path $ProjectDir "grades\feel-exempt.txt"
  if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return $map }
  foreach ($line in [System.IO.File]::ReadAllLines($file)) {
    $text = ([string]$line).Trim()
    if ($text -notmatch '(?i)^ACK-REMOVED(\s|$)') { continue }
    $cut = $text.IndexOf('#')
    if ($cut -lt 0) { continue }
    $id = $text.Substring(0, $cut).Substring('ACK-REMOVED'.Length).Trim()
    $reason = $text.Substring($cut + 1).Trim()
    if (-not $id -or -not $reason -or $id -match '\s' -or $id -match '[*?]') { continue }
    if (-not $map.Contains($id)) { $map[$id] = $reason }
  }
  return $map
}

# C9 "The sign-off": the ONE place the sign-off command line is spelled. An empty title or note is printed
# as its placeholder, angle brackets included.
function Get-FeelSignOffLine([string]$Id, [string]$Title, [string]$Note) {
  $shownTitle = $Title; if ([string]::IsNullOrEmpty($shownTitle)) { $shownTitle = '<short title>' }
  $shownNote = $Note; if ([string]::IsNullOrEmpty($shownNote)) { $shownNote = '<what I saw>' }
  return ('dad close-unit -Id ' + $Id + ' -Title "' + $shownTitle + '" -FeelReviewed -FeelNote "' + $shownNote + '"')
}

# C9 "The trailer" (T63.8), the host probe: where was the sign-off typed? Four functions; NOTHING runs at load
# (the P/Invoke type is compiled inside Get-FeelHostWindow, on its first call). The line is written from what the
# process reads of ITSELF and never from an argument: Get-FeelHostLine has no parameter.

# The state of this process's console window: 'visible' (GetConsoleWindow gives a handle and IsWindowVisible is
# true for it), 'hidden' (a handle, not visible) or 'none' (no console window). Does not catch: Get-FeelHostLine
# turns any error into 'unknown'.
function Get-FeelHostWindow {
  if (-not ('DrDadFeel.Win' -as [type])) {
    Add-Type -Namespace DrDadFeel -Name Win -MemberDefinition '[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow(); [DllImport("user32.dll")] public static extern bool IsWindowVisible(IntPtr hWnd);'
  }
  $h = [DrDadFeel.Win]::GetConsoleWindow()
  if ($h -eq [IntPtr]::Zero) { return 'none' }
  if ([DrDadFeel.Win]::IsWindowVisible($h)) { return 'visible' }
  return 'hidden'
}

# The name (no path, no extension - Get-Process gives it so) of the process that started THIS PowerShell process.
# The grandparent is not read (C9). Does not catch either.
function Get-FeelHostParent {
  $me = Get-CimInstance Win32_Process -Filter "ProcessId=$PID"
  $pp = Get-Process -Id $me.ParentProcessId -ErrorAction Stop
  return $pp.ProcessName
}

# The ONE place the line is spelled: 'Feel-host: window=<w>; parent=<p>'. <w> is $Window when it is EXACTLY one of
# the four words (ordinal, lower case) and 'unknown' otherwise. <p>: every character below 0x20 removed (no newline
# can reach the line), the text after the last '\' or '/', a final '.<letters or digits>' dropped, every character
# outside [A-Za-z0-9_.-] removed; empty gives 'unknown'. The result is ONE line.
function Format-FeelHostLine([string]$Window, [string]$Parent) {
  $w = 'unknown'
  foreach ($word in @('visible', 'hidden', 'none', 'unknown')) { if ($Window -ceq $word) { $w = $word } }
  $p = ''
  if ($Parent) {
    $p = -join ($Parent.ToCharArray() | Where-Object { [int]$_ -ge 0x20 })
    $cut = [Math]::Max($p.LastIndexOf('\'), $p.LastIndexOf('/'))
    if ($cut -ge 0) { $p = $p.Substring($cut + 1) }
    $p = $p -replace '\.[A-Za-z0-9]+$', ''
    $p = $p -replace '[^A-Za-z0-9_.-]', ''
  }
  if (-not $p) { $p = 'unknown' }
  return ('Feel-host: window=' + $w + '; parent=' + $p)
}

# The line close-unit writes under 'Feel-reviewed:' (T63.9 calls it). NO parameters: C9 "written from what
# close-unit read and never from an argument". A probe that cannot decide gives 'unknown', never a guess; this
# function never throws and never refuses anything (C9: when the read fails the sign-off is NOT refused).
function Get-FeelHostLine {
  $w = 'unknown'
  try { $w = [string](Get-FeelHostWindow) } catch { $w = 'unknown' }
  $p = 'unknown'
  try { $p = [string](Get-FeelHostParent) } catch { $p = 'unknown' }
  return (Format-FeelHostLine $w $p)
}

# C9 "A removed tag": the heading line of task <Id> in the COMMITTED (HEAD) version of the task map, or $null.
# $null is also the answer for no git, no repository, no HEAD, a TASKS.md that is not in HEAD and a task that is
# not in the committed file - there is nothing to compare, and that is not an error. Judges git by
# $LASTEXITCODE only; the error preference is relaxed around the calls (PowerShell 5.1 turns git's stderr
# into a terminating error under 'Stop') and no call merges stderr into the output.
function Get-CommittedTaskHeading([string]$ProjectDir, [string]$TasksPath, [string]$Id) {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $null }
  $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try {
    $top = (@(git -C $ProjectDir rev-parse --show-toplevel) | Select-Object -First 1)
    if ($LASTEXITCODE -ne 0 -or -not $top) { return $null }
    $topFull = [System.IO.Path]::GetFullPath(([string]$top).Trim()).TrimEnd('\', '/')
    $full = [System.IO.Path]::GetFullPath($TasksPath)
    if (-not $full.StartsWith($topFull + '\', [System.StringComparison]::OrdinalIgnoreCase) -and -not $full.StartsWith($topFull + '/', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    $rel = $full.Substring($topFull.Length + 1).Replace('\', '/')
    $text = @(git -C $ProjectDir show ("HEAD:" + $rel))
    if ($LASTEXITCODE -ne 0) { return $null }
  } finally { $ErrorActionPreference = $prev }
  $esc = [regex]::Escape($Id)
  foreach ($line in $text) {
    if (([string]$line) -match "^###\s*\[[ x]\]\s*$esc\b") { return [string]$line }
  }
  return $null
}

# C9 "The two [feel] findings", 1 (T63.5): the history of the project, read ONCE. Returns a list of
# [pscustomobject]@{ Hash; Subject; Body } (newest first; Hash is the short hash, T63.8), or $null when there is no git, no repository or the log
# fails. Relaxes the error preference around git as Get-CommittedTaskHeading does; judges git by $LASTEXITCODE.
function Get-FeelCommitLog([string]$ProjectDir) {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $null }
  $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try {
    $raw = (@(git -C $ProjectDir log '--format=%x1e%h%x1f%s%x1f%B') | Out-String)
    if ($LASTEXITCODE -ne 0) { return $null }
  } finally { $ErrorActionPreference = $prev }
  $list = New-Object System.Collections.Generic.List[object]
  foreach ($rec in $raw.Split([char]0x1e)) {
    if (-not $rec.Trim()) { continue }
    $parts = $rec.Split([char]0x1f, 3)
    $subject = ""; if ($parts.Count -gt 1) { $subject = $parts[1].Trim() }
    $body = ""; if ($parts.Count -gt 2) { $body = $parts[2] }
    [void]$list.Add([pscustomobject]@{ Hash = $parts[0].Trim(); Subject = $subject; Body = $body })
  }
  return ,$list
}

# True when a commit of $Log whose subject begins with '<Id>: ' has a body line 'Feel-reviewed:' (C9 "The trailer").
function Test-FeelReviewRecorded($Log, [string]$Id) {
  foreach ($c in $Log) {
    if ($c.Subject.StartsWith($Id + ': ', [System.StringComparison]::OrdinalIgnoreCase) -and $c.Body -match '(?im)^\s*Feel-reviewed:') { return $true }
  }
  return $false
}

# C9 "The three [feel] findings", 3 (T63.8): over the commits of $Log (newest first) whose subject begins with
# '<Id>: ' and whose body has a 'Feel-reviewed:' line, the FIRST 'Feel-host: window=<word>' line of the body is read.
# A commit with no such line is skipped (a sign-off from before the rule is not reported). For the NEWEST commit with
# a host line whose word is not 'visible' (compared without case - this library's choice, as the tag test is), returns
# [pscustomobject]@{ Id; Hash; Window (as written); Line (the whole matched body line, trimmed) } and stops. Else $null.
# One result per task id, so the finding is once per task.
function Get-FeelHostFinding($Log, [string]$Id) {
  foreach ($c in $Log) {
    if (-not $c.Subject.StartsWith($Id + ': ', [System.StringComparison]::OrdinalIgnoreCase)) { continue }
    if ($c.Body -notmatch '(?im)^\s*Feel-reviewed:') { continue }
    $m = [regex]::Match($c.Body, '(?im)^\s*Feel-host:\s*window=(\w+)[^\r\n]*')
    if (-not $m.Success) { continue }
    if ($m.Groups[1].Value -ieq 'visible') { continue }
    return [pscustomobject]@{ Id = $Id; Hash = $c.Hash; Window = $m.Groups[1].Value; Line = $m.Value.Trim() }
  }
  return $null
}

# C9 "Edge cases", the removed tag (T63.5): the ids of every task whose heading carried [feel] in ANY commit of
# the task map. One git call; $null when there is no git or the call fails. The caller compares with the heading now.
function Get-FeelEverTaggedIds([string]$ProjectDir, [string]$TasksPath) {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { return $null }
  $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try {
    $top = (@(git -C $ProjectDir rev-parse --show-toplevel) | Select-Object -First 1)
    if ($LASTEXITCODE -ne 0 -or -not $top) { return $null }
    $topFull = [System.IO.Path]::GetFullPath(([string]$top).Trim()).TrimEnd('\', '/')
    $full = [System.IO.Path]::GetFullPath($TasksPath)
    if (-not $full.StartsWith($topFull + '\', [System.StringComparison]::OrdinalIgnoreCase) -and -not $full.StartsWith($topFull + '/', [System.StringComparison]::OrdinalIgnoreCase)) { return $null }
    $rel = $full.Substring($topFull.Length + 1).Replace('\', '/')
    $out = @(git -C $ProjectDir log -p --format= -G '\[[Ff][Ee][Ee][Ll]\]' -- $rel)
    if ($LASTEXITCODE -ne 0) { return $null }
  } finally { $ErrorActionPreference = $prev }
  $ids = New-Object System.Collections.Generic.List[string]
  foreach ($line in $out) {
    $s = [string]$line
    if (-not ($s.StartsWith('-###') -or $s.StartsWith('+###'))) { continue }
    if (-not (Test-FeelTag $s)) { continue }
    $m = [regex]::Match($s, '^[-+]###\s*\[[ x]\]\s*(\S+)')
    if ($m.Success -and -not $ids.Contains($m.Groups[1].Value)) { [void]$ids.Add($m.Groups[1].Value) }
  }
  return ,$ids
}
