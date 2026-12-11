<#
.SYNOPSIS
  The mechanical rules of the project's one-page site (R62, S75). No browser, no network.
.DESCRIPTION
  dad site-check [path]   (default site/index.html, resolved against the current directory)
  One line per rule, in this order: PASS <rule> or FAIL <rule>: <what and where>.
    1. ASCII only        2. LF line endings      3. one file
    4. no resource leaves the page (VALUES of src= srcset= url() @import and the arguments of
       fetch( XMLHttpRequest WebSocket EventSource sendBeacon - a plain <a href> is not a resource)
    5. @media print exists    6. a Written against: line exists    (7. motion: T75.2 fills the marked place)
  The last line is always printed after the rules. A missing file prints one line saying so and exits 2
  (no rules ran, so no closing line).
  Exit 0 every rule PASSes, 1 a rule FAILs, 2 no file.
#>
param([string]$Path = 'site/index.html')

$ErrorActionPreference = 'Stop'
$full = $Path
if (-not [System.IO.Path]::IsPathRooted($full)) { $full = Join-Path (Get-Location).Path $Path }
if (-not (Test-Path -LiteralPath $full -PathType Leaf)) {
  Write-Host "site-check: the file is missing: $Path"
  exit 2
}

$bytes = [System.IO.File]::ReadAllBytes($full)
$text = [System.Text.Encoding]::GetEncoding('iso-8859-1').GetString($bytes)

function Get-LineNo([string]$s, [int]$index) {
  $n = 1
  for ($i = 0; $i -lt $index -and $i -lt $s.Length; $i++) { if ($s[$i] -eq "`n") { $n++ } }
  return $n
}

$script:failed = 0
function Write-Rule([string]$rule, [string[]]$problems) {
  if ($problems.Count -eq 0) { Write-Host "PASS $rule"; return }
  $script:failed++
  Write-Host ("FAIL " + $rule + ": " + ($problems -join '; '))
}

# 1. ASCII only
$p = New-Object System.Collections.ArrayList
$line = 1
for ($i = 0; $i -lt $bytes.Length; $i++) {
  if ($bytes[$i] -eq 10) { $line++ }
  if ($bytes[$i] -gt 127) { [void]$p.Add(("byte 0x{0:X2} at line {1}" -f $bytes[$i], $line)); break }
}
Write-Rule 'ASCII only' @($p)

# 2. LF line endings
$p = New-Object System.Collections.ArrayList
$line = 1
for ($i = 0; $i -lt $bytes.Length; $i++) {
  if ($bytes[$i] -eq 10) { $line++ }
  if ($bytes[$i] -eq 13) { [void]$p.Add("CR byte at line $line"); break }
}
Write-Rule 'LF line endings' @($p)

# 3. one file
$p = New-Object System.Collections.ArrayList
$oneFile = @(
  @('<link rel="stylesheet">', '(?is)<link\b[^>]*\brel\s*=\s*["'']?stylesheet'),
  @('<script src', '(?is)<script\b[^>]*\bsrc\b'),
  @('<img', '(?i)<img\b'),
  @('<iframe', '(?i)<iframe\b'),
  @('<video', '(?i)<video\b'),
  @('<audio', '(?i)<audio\b'),
  @('<object', '(?i)<object\b')
)
foreach ($r in $oneFile) {
  $m = [regex]::Match($text, $r[1])
  if ($m.Success) { [void]$p.Add(($r[0] + " at line " + (Get-LineNo $text $m.Index))) }
}
Write-Rule 'one file (no stylesheet link, script src, img, iframe, video, audio, object)' @($p)

# 4. no resource leaves the page: check the VALUES only
$p = New-Object System.Collections.ArrayList
$valuePatterns = @(
  @('src=', '(?is)\bsrc\s*=\s*("[^"]*"|''[^'']*''|[^\s>]+)'),
  @('srcset=', '(?is)\bsrcset\s*=\s*("[^"]*"|''[^'']*''|[^\s>]+)'),
  @('url()', '(?is)\burl\(\s*([^)]*)\)'),
  @('@import', '(?is)@import\s+([^;]*)'),
  @('fetch(', '(?is)\bfetch\s*\(([^)]*)\)'),
  @('XMLHttpRequest', '(?is)\bXMLHttpRequest\b([^;]*)'),
  @('XMLHttpRequest open(', '(?is)\.open\(\s*["''][A-Za-z]+["'']\s*,\s*([^)]*)\)'),
  @('WebSocket(', '(?is)\bWebSocket\s*\(([^)]*)\)'),
  @('EventSource(', '(?is)\bEventSource\s*\(([^)]*)\)'),
  @('sendBeacon(', '(?is)\bsendBeacon\s*\(([^)]*)\)')
)
# A value is external when it STARTS with http://, https:// or // (after trimming whitespace and quotes);
# a data: URI, a #fragment, a relative path or anything else is not. WebSocket( can only be given a
# ws:// or wss:// URL, so there those two also count (the orchestrator's default, recorded for the owner).
function Test-ExternalStart([string]$value, [bool]$socket) {
  $s = $value.Trim().Trim([char[]]@('"', "'", '`')).Trim()
  if ($s -match '^(?i)url\(') { $s = $s.Substring(4).Trim().Trim([char[]]@('"', "'", '`')).Trim() }
  if ($s -match '^(?i)(https?:)?//') { return $true }
  if ($socket -and $s -match '^(?i)wss?://') { return $true }
  return $false
}
foreach ($vp in $valuePatterns) {
  foreach ($m in [regex]::Matches($text, $vp[1])) {
    $v = $m.Groups[1].Value
    $cands = @($v)
    if ($vp[0] -eq 'srcset=') { $cands = @($v.Trim().Trim([char[]]@('"', "'")) -split ',') }
    $isSocket = ($vp[0] -eq 'WebSocket(')
    $hit = $false
    foreach ($cand in $cands) { if (Test-ExternalStart ($cand.Trim()) $isSocket) { $hit = $true } }
    if ($hit) {
      $shown = $v.Trim()
      if ($shown.Length -gt 40) { $shown = $shown.Substring(0, 40) + '...' }
      [void]$p.Add(($vp[0] + " " + $shown + " at line " + (Get-LineNo $text $m.Index)))
    }
  }
}
Write-Rule 'no resource leaves the page (src, srcset, url(), @import, fetch, XMLHttpRequest, WebSocket, EventSource, sendBeacon)' @($p)

# 5. @media print
$p = New-Object System.Collections.ArrayList
if (-not [regex]::IsMatch($text, '(?i)@media[^{;]*\bprint\b[^{;]*\{')) { [void]$p.Add('no @media print block') }
Write-Rule '@media print exists' @($p)

# 6. Written against:
$p = New-Object System.Collections.ArrayList
if (-not [regex]::IsMatch($text, 'Written against:')) { [void]$p.Add('no "Written against:" line') }
Write-Rule 'a Written against: line exists' @($p)

# 7. MOTION RULE - T75.2 fills this place (prefers-reduced-motion, animation / transition inside no-preference,
#    motion-off and a MOTION control). Prints nothing yet.

Write-Host 'site-check does not score the look or the motion: dad motion-check checks motion and a person judges the look.'
if ($script:failed -gt 0) { exit 1 }
exit 0
