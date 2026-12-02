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
    $cut = $text.IndexOf('#')
    if ($cut -lt 0) { continue }                       # no reason at all: exempts nothing
    $id = $text.Substring(0, $cut).Trim()
    $reason = $text.Substring($cut + 1).Trim()
    if (-not $id -or -not $reason) { continue }        # '#' with nothing but spaces after it: exempts nothing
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
