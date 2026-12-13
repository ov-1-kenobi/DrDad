<#
.SYNOPSIS
  The mechanical rules of the project's one-page site (R62, S75). No browser, no network.
.DESCRIPTION
  dad site-check [path]   (default site/index.html, resolved against the current directory)
  One line per rule, in this order: PASS <rule> or FAIL <rule>: <what and where>.
    1. ASCII only        2. LF line endings      3. one file
    4. no resource leaves the page (VALUES of src= srcset= url() @import and the arguments of
       fetch( XMLHttpRequest WebSocket EventSource sendBeacon - a plain <a href> is not a resource)
    5. @media print exists    6. a Written against: line exists
    7. reduced motion (a prefers-reduced-motion query; every animation / transition inside the no-preference block)
    8. motion control (the motion-off class and a MOTION control)
  The last line is always printed after the rules. A missing file prints one line saying so and exits 2
  (no rules ran, so no closing line).
  Exit 0 every rule PASSes, 1 a rule FAILs, 2 no file or a bad call (an unknown argument).
  A plain param() block and no [CmdletBinding()] ON PURPOSE (as motion-check.ps1 and ux-run.ps1): a mistyped
  parameter is left in $args and is exit 2 with a message, not PowerShell's own exit 1, which here means a rule FAILed.
#>
param([string]$Path = 'site/index.html')

$ErrorActionPreference = 'Stop'
if ($args.Count -gt 0) {
  Write-Host ("site-check: unknown argument '" + $args[0] + "'. Usage: dad site-check [path]")
  exit 2
}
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

# Rules 3 and 4 judge the page with every CLOSED HTML comment blanked to spaces (newlines kept, so line numbers
# stay right). An UNCLOSED <!-- is not blanked: that would hide the rest of the page and let a real resource
# after it pass. <script> bodies are NOT blanked (fetch( and the like in a script must still be caught).
# Rule 6 reads the raw page, since "Written against:" lives in a comment.
$noCmt = [regex]::Replace($text, '(?s)<!--.*?-->', [System.Text.RegularExpressions.MatchEvaluator] { param($x) [regex]::Replace($x.Value, '[^\n]', ' ') })

# 3. one file
$p = New-Object System.Collections.ArrayList
$oneFile = @(
  @('<link rel="stylesheet">', '(?is)<link\b[^>]*\brel\s*=\s*["'']?stylesheet'),
  @('<script src', '(?is)<script\b[^>]*(?<![\w-])src\b'),
  @('<img', '(?i)<img\b'),
  @('<iframe', '(?i)<iframe\b'),
  @('<video', '(?i)<video\b'),
  @('<audio', '(?i)<audio\b'),
  @('<object', '(?i)<object\b')
)
foreach ($r in $oneFile) {
  $m = [regex]::Match($noCmt, $r[1])
  if ($m.Success) { [void]$p.Add(($r[0] + " at line " + (Get-LineNo $noCmt $m.Index))) }
}
Write-Rule 'one file (no stylesheet link, script src, img, iframe, video, audio, object)' @($p)

# 4. no resource leaves the page: check the VALUES only
$p = New-Object System.Collections.ArrayList
$valuePatterns = @(
  @('src=', '(?is)(?<![\w-])src\s*=\s*("[^"]*"|''[^'']*''|[^\s>]+)'),
  @('srcset=', '(?is)(?<![\w-])srcset\s*=\s*("[^"]*"|''[^'']*''|[^\s>]+)'),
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
  foreach ($m in [regex]::Matches($noCmt, $vp[1])) {
    $v = $m.Groups[1].Value
    $cands = @($v)
    if ($vp[0] -eq 'srcset=') { $cands = @($v.Trim().Trim([char[]]@('"', "'")) -split ',') }
    $isSocket = ($vp[0] -eq 'WebSocket(')
    $hit = $false
    foreach ($cand in $cands) { if (Test-ExternalStart ($cand.Trim()) $isSocket) { $hit = $true } }
    if ($hit) {
      $shown = $v.Trim()
      if ($shown.Length -gt 40) { $shown = $shown.Substring(0, 40) + '...' }
      [void]$p.Add(($vp[0] + " " + $shown + " at line " + (Get-LineNo $noCmt $m.Index)))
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

# 7. reduced motion and 8. motion control (T75.2). The page is split ONCE, left to right, into HTML comments,
#    <script> blocks and <style> blocks; whichever starts first wins, so a "<style>" inside a comment is not CSS.
#    $markup is the page with those three blanked to spaces of the same length (offsets stay valid).
[int[]]$nlIdx = @([regex]::Matches($text, "`n") | ForEach-Object { $_.Index })
function Get-LineAt([int]$index) {
  $k = [Array]::BinarySearch($script:nlIdx, $index)
  if ($k -lt 0) { $k = -bnot $k }
  return $k + 1
}
$cssSegs = New-Object System.Collections.ArrayList     # each: @{ Off = file offset; Css = text; Attr = bool }
$scriptText = New-Object System.Text.StringBuilder
$mk = New-Object System.Text.StringBuilder
$pos = 0
foreach ($m in [regex]::Matches($text, '(?is)<!--.*?-->|<script\b[^>]*>(.*?)</script\s*>|<style\b[^>]*>(.*?)</style\s*>')) {
  [void]$mk.Append($text, $pos, $m.Index - $pos)
  [void]$mk.Append([char]32, $m.Length)
  $pos = $m.Index + $m.Length
  if ($m.Groups[1].Success) { [void]$scriptText.Append($m.Groups[1].Value).Append("`n") }
  if ($m.Groups[2].Success) { [void]$cssSegs.Add(@{ Off = $m.Groups[2].Index; Css = $m.Groups[2].Value; Attr = $false }) }
}
[void]$mk.Append($text, $pos, $text.Length - $pos)
$markup = $mk.ToString()
foreach ($m in [regex]::Matches($markup, '(?is)<[a-z][^<>]*?\sstyle\s*=\s*(?:"([^"]*)"|''([^'']*)'')')) {
  $g = $m.Groups[1]
  if (-not $g.Success) { $g = $m.Groups[2] }
  [void]$cssSegs.Add(@{ Off = $g.Index; Css = $g.Value; Attr = $true })
}

# CSS comments and string literals become spaces of the same length (newlines kept), so a brace, a ';' or the
# word animation / transition inside /* ... */, "..." or '...' (escapes honoured) never counts.
$cssNeutral = '(?s)/\*.*?(?:\*/|$)|"(?:\\.|[^"\\\n])*(?:"|(?=\n)|$)|''(?:\\.|[^''\\\n])*(?:''|(?=\n)|$)'
$blankEval = [System.Text.RegularExpressions.MatchEvaluator] { param($x) [regex]::Replace($x.Value, '[^\n]', ' ') }
function ConvertTo-NeutralCss([string]$css) { return [regex]::Replace($css, $script:cssNeutral, $script:blankEval) }

# Brace ranges: one pass with a stack maps each '{' to its matching '}' (an unclosed '{' runs to the end).
function Get-BraceMap([string]$css) {
  $map = @{}
  $stack = New-Object System.Collections.Generic.Stack[int]
  foreach ($b in [regex]::Matches($css, '[{}]')) {
    if ($b.Value -eq '{') { $stack.Push($b.Index) }
    elseif ($stack.Count -gt 0) { $map[$stack.Pop()] = $b.Index }
  }
  while ($stack.Count -gt 0) { $map[$stack.Pop()] = $css.Length }
  return $map
}

# A no-preference range is an @media block whose prelude is, in EVERY comma-separated query,
# (prefers-reduced-motion: no-preference) - other conditions joined with 'and' are allowed; a query that
# starts with 'not', or a (prefers-reduced-motion: reduce) one, is not a no-preference range.
function Test-NoPreference([string]$prelude) {
  foreach ($q in ($prelude -split ',')) {
    if ($q -notmatch '(?i)\(\s*prefers-reduced-motion\s*:\s*no-preference\s*\)') { return $false }
    if ($q -match '(?i)^\s*not\b') { return $false }
  }
  return $true
}

# A DECLARATION is animation, animation-*, transition or transition-* (an optional -webkit- / -moz- / -ms- /
# -o- prefix) in declaration position - right after '{' or ';' (or at the start of a style= attribute) -
# followed by ':' and a value that ends at ';' or '}'. So a selector (.animation-box {, .no-transition:hover {),
# a custom property (--animation-speed), a value (will-change: transition), an @keyframes name and text in a
# comment or a string are not declarations. Declarations inside an @keyframes block are not counted either
# (keyframes run only through an animation property, which this rule already holds).
# A declaration whose value is exactly 'none' (optionally !important) switches motion OFF and is allowed
# anywhere: the motion-off rule and the print stylesheet need it (S75 does not say; recorded for the owner).
$p = New-Object System.Collections.ArrayList
$hasQuery = $false
$outside = New-Object System.Collections.ArrayList
foreach ($seg in $cssSegs) {
  $css = ConvertTo-NeutralCss $seg.Css
  if ([regex]::IsMatch($css, '(?i)@media\b[^{;}]*prefers-reduced-motion')) { $hasQuery = $true }
  $braceMap = Get-BraceMap $css
  $ranges = New-Object System.Collections.ArrayList
  $skips = New-Object System.Collections.ArrayList
  foreach ($am in [regex]::Matches($css, '(?i)@media\b([^{;}]*)\{')) {
    if (Test-NoPreference $am.Groups[1].Value) {
      $open = $am.Index + $am.Length - 1
      [void]$ranges.Add(@($open, $braceMap[$open]))
    }
  }
  foreach ($km in [regex]::Matches($css, '(?i)@(?:-[a-z]+-)?keyframes\b[^{;}]*\{')) {
    $open = $km.Index + $km.Length - 1
    [void]$skips.Add(@($open, $braceMap[$open]))
  }
  $lead = '[{;]'
  if ($seg.Attr) { $lead = '(?:^|[{;])' }
  $declPat = '(?i)(?<=' + $lead + '\s*)((?:-(?:webkit|moz|ms|o)-)?(?:animation|transition)(?:-[a-z-]+)?)\s*:([^;{}]*)'
  foreach ($dm in [regex]::Matches($css, $declPat)) {
    $end = $dm.Index + $dm.Length
    if ($end -lt $css.Length -and $css[$end] -eq '{') { continue }        # a nested selector, not a declaration
    if ($dm.Groups[2].Value -match '(?i)^\s*none\s*(!\s*important\s*)?$') { continue }
    $inKf = $false
    foreach ($r in $skips) { if ($dm.Index -gt $r[0] -and $dm.Index -lt $r[1]) { $inKf = $true } }
    if ($inKf) { continue }
    $inside = $false
    if (-not $seg.Attr) {
      foreach ($r in $ranges) { if ($dm.Index -gt $r[0] -and $dm.Index -lt $r[1]) { $inside = $true } }
    }
    if (-not $inside) {
      $where = ''
      if ($seg.Attr) { $where = ' (style= attribute)' }
      [void]$outside.Add(($dm.Groups[1].Value.ToLower() + $where + " at line " + (Get-LineAt ($seg.Off + $dm.Index))))
    }
  }
}
if (-not $hasQuery) { [void]$p.Add('no @media (prefers-reduced-motion: ...) query') }
if ($outside.Count -gt 0) {
  $shownDecl = @($outside | Select-Object -First 5)
  $more = ''
  if ($outside.Count -gt 5) { $more = " (+" + ($outside.Count - 5) + " more)" }
  [void]$p.Add(("outside @media (prefers-reduced-motion: no-preference): " + ($shownDecl -join ', ') + $more))
}
Write-Rule 'reduced motion (a prefers-reduced-motion query; every animation / transition inside the no-preference block)' @($p)

# 8. motion control. The class: '.motion-off' in the CSS (comments and strings excluded), or 'motion-off' in a
#    <script> block or a class= attribute. The MOTION control (S75 does not pin it - Open questions
#    "S75 MOTION control"): a <button>, <a>, <label> or <summary> in the markup (not in a comment or a script)
#    whose visible text (tags stripped), aria-label or title contains the word MOTION, case-insensitive; or an
#    <input type=button|checkbox> whose value, aria-label or title does. An id or class alone does not count,
#    and a control that only a script creates does not count.
$p = New-Object System.Collections.ArrayList
$hasOff = $false
foreach ($seg in $cssSegs) { if ((ConvertTo-NeutralCss $seg.Css) -match '(?i)\.motion-off\b') { $hasOff = $true } }
if ($scriptText.ToString() -match '(?i)\bmotion-off\b') { $hasOff = $true }
if ([regex]::IsMatch($markup, '(?is)\sclass\s*=\s*(?:"[^"]*\bmotion-off\b|''[^'']*\bmotion-off\b|motion-off\b)')) { $hasOff = $true }
$attrPat = '(?is)(?<![\w-])(?:aria-label|title|value)\s*=\s*(?:"([^"]*)"|''([^'']*)''|([^\s>]+))'
function Get-LabelText([string]$attrs, [bool]$withValue) {
  $s = ''
  foreach ($a in [regex]::Matches($attrs, $script:attrPat)) {
    if ((-not $withValue) -and $a.Value -match '(?i)^value') { continue }
    $s += ' ' + $a.Groups[1].Value + $a.Groups[2].Value + $a.Groups[3].Value
  }
  return $s
}
$hasControl = $false
foreach ($c in [regex]::Matches($markup, '(?is)<(button|a|label|summary)\b([^>]*)>(.*?)</\1\s*>')) {
  $label = ([regex]::Replace($c.Groups[3].Value, '<[^>]*>', ' ')) + ' ' + (Get-LabelText $c.Groups[2].Value $false)
  if ($label -match '(?i)\bmotion\b') { $hasControl = $true }
}
foreach ($c in [regex]::Matches($markup, '(?is)<input\b([^>]*)>')) {
  if ($c.Groups[1].Value -match '(?i)\btype\s*=\s*["'']?(button|checkbox)\b' -and (Get-LabelText $c.Groups[1].Value $true) -match '(?i)\bmotion\b') { $hasControl = $true }
}
if (-not $hasOff) { [void]$p.Add('no motion-off class (in the CSS, a script or a class= attribute)') }
if (-not $hasControl) { [void]$p.Add('no MOTION control (a button, a, label or summary whose text, aria-label or title says MOTION, or an input type=button|checkbox whose value does)') }
Write-Rule 'motion control (the motion-off class and a MOTION control)' @($p)

Write-Host 'site-check does not score the look or the motion: dad motion-check checks motion and a person judges the look.'
if ($script:failed -gt 0) { exit 1 }
exit 0
