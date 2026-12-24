# motion-check.ps1 - does the page MOVE? (DESIGN R56, contract C8; story S59, task T59.1)
# Loads ONE page in a headless Edge/Chrome over the DevTools Protocol, captures four frames from that single
# load, scores each consecutive pair (share of changed pixels), and says MOVING or STATIC.
#   dad motion-check <url-or-html-file> [-Frames 4] [-IntervalMs 1500] [-SettleMs 1000] [-Selector <css>] [-Out <dir>]
#                    [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]
# Exit: 0 MOVING (or STATIC with motion not declared) | 1 STATIC and STYLE.md declares motion | 2 bad call
#       3 no browser found / could not be started | 4 any other failure.
# Plain string parameters and no [CmdletBinding()] ON PURPOSE: under -File a parameter-binding error ends the
# script with PowerShell's own exit 1, which a caller reads as STATIC. Everything runs inside one try/catch, so a
# wrong value (not a whole number, too small) and an unknown argument (left in $args) are exit 2 with a message.
# -Selector clips every frame to the box of the first match (a selector with no match, or an empty / off-screen box, is exit 2);
# -Out is the output directory (an existing FILE, or one that cannot be made: exit 4).
# At the start of every run it stops the browser processes an earlier, killed run left behind and removes their profiles -
# matched by the text 'dad-motion-' on the command line and by nothing else (C8 invariant iv). Do not run two at once:
# each would sweep the other's browser.
# Dot-sourceable (T76.1, S76): '. .\motion-check.ps1' defines the functions below and returns before the main body
# (the guard above the main try) - ux-run.ps1 uses the same browser start, protocol client and frame scorer.

param(
  [string]$Url = "",
  [string]$Frames = "4",
  [string]$IntervalMs = "1500",
  [string]$SettleMs = "1000",
  [string]$Selector = "",
  [string]$Out = "",
  [string]$ProjectDir = ".",
  [string]$Browser = "auto"
)

function Say([string]$m) { Write-Host ("motion-check: " + $m) }

# C8 "Rule": MOVING when the pairs at or above the minimum are at least two thirds of the pairs, rounded up
# (2 of 2, 2 of 3, 3 of 4, 4 of 5, 4 of 6 for 2 to 6 pairs). The ONE place that count lives.
function Get-MotionPairsNeeded([int]$Pairs) { return [int][Math]::Ceiling(2 * $Pairs / 3) }

# The pixel loop is compiled: a PowerShell loop over 921,600 pixels takes minutes. Every pixel, no sampling.
$diffSource = @"
using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using System.Runtime.InteropServices;
public static class DadMotionDiff {
  static byte[] Load(byte[] png, out int w, out int h, out int stride) {
    using (MemoryStream ms = new MemoryStream(png))
    using (Bitmap bmp = new Bitmap(ms)) {
      w = bmp.Width; h = bmp.Height;
      BitmapData d = bmp.LockBits(new Rectangle(0, 0, w, h), ImageLockMode.ReadOnly, PixelFormat.Format32bppArgb);
      stride = d.Stride;
      byte[] buf = new byte[stride * h];
      Marshal.Copy(d.Scan0, buf, 0, buf.Length);
      bmp.UnlockBits(d);
      return buf;
    }
  }
  // returns { changed pixels, all pixels }, or null when the two frames differ in size
  public static long[] Compare(byte[] pngA, byte[] pngB) {
    int wa, ha, sa, wb, hb, sb;
    byte[] a = Load(pngA, out wa, out ha, out sa);
    byte[] b = Load(pngB, out wb, out hb, out sb);
    if (wa != wb || ha != hb) return null;
    long changed = 0;
    for (int y = 0; y < ha; y++) {
      int row = y * sa;
      for (int x = 0; x < wa; x++) {
        int i = row + x * 4;
        int d0 = Math.Abs(a[i] - b[i]), d1 = Math.Abs(a[i + 1] - b[i + 1]), d2 = Math.Abs(a[i + 2] - b[i + 2]);
        int m = d0 > d1 ? d0 : d1; if (d2 > m) m = d2;
        if (m > 8) changed++;
      }
    }
    return new long[] { changed, (long)wa * ha };
  }
}
"@

# ---------------------------------------------------------------- browser discovery
#   auto (Edge, then Chrome) | edge (Microsoft Edge only) | chrome (Google Chrome only) | a path to an .exe, used as given
function Get-BrowserLookedFor([string]$which) {
  if ($which -ieq "auto") { return "Microsoft Edge (msedge.exe), then Google Chrome (chrome.exe)" }
  if ($which -ieq "edge") { return "Microsoft Edge (msedge.exe)" }
  if ($which -ieq "chrome") { return "Google Chrome (chrome.exe)" }
  return "the browser program '" + $which + "' (a path to an .exe)"
}

function Find-Browser([string]$which) {
  $names = @(
    @{ exe = "msedge.exe"; sub = "Microsoft\Edge\Application"; key = "edge" },
    @{ exe = "chrome.exe"; sub = "Google\Chrome\Application"; key = "chrome" }
  )
  if ($which -ine "auto" -and $which -ine "edge" -and $which -ine "chrome") {
    # .exe only: Start-Process shell-executes, so a path that is not an .exe would OPEN the file
    if ($which -like "*.exe" -and (Test-Path -LiteralPath $which -PathType Leaf)) { return (Get-Item -LiteralPath $which).FullName }
    return $null
  }
  foreach ($n in $names) {
    if ($which -ine "auto" -and $which -ine $n.key) { continue }
    $cands = @()
    foreach ($root in @(${env:ProgramFiles(x86)}, $env:ProgramFiles, $env:LOCALAPPDATA)) {
      if ($root) { $cands += (Join-Path $root (Join-Path $n.sub $n.exe)) }
    }
    foreach ($hive in @("HKLM:", "HKCU:")) {
      foreach ($node in @("SOFTWARE", "SOFTWARE\WOW6432Node")) {
        $key = "$hive\$node\Microsoft\Windows\CurrentVersion\App Paths\$($n.exe)"
        try {
          $v = (Get-ItemProperty -LiteralPath $key -ErrorAction Stop)."(default)"
          if ($v) { $cands += $v.Trim('"') }
        } catch { }
      }
    }
    foreach ($c in $cands) { if (Test-Path -LiteralPath $c -PathType Leaf) { return $c } }
  }
  return $null
}

# ---------------------------------------------------------------- DevTools Protocol over ClientWebSocket
function Receive-CdpMessage([int]$timeoutMs) {
  $ms = New-Object System.IO.MemoryStream
  do {
    $t = $script:ws.ReceiveAsync($script:recvSeg, [System.Threading.CancellationToken]::None)
    if (-not $t.Wait($timeoutMs)) { throw "the browser did not answer within $timeoutMs ms" }
    $r = $t.Result
    if ($r.MessageType -eq [System.Net.WebSockets.WebSocketMessageType]::Close) { throw "the browser closed the protocol connection" }
    $ms.Write($script:recvBuf, 0, $r.Count)
  } until ($r.EndOfMessage)
  $text = [System.Text.Encoding]::UTF8.GetString($ms.ToArray())
  $ms.Dispose()
  return $text
}

function Invoke-Cdp([string]$method, $cdpParams = @{}, [int]$timeoutMs = 15000, [switch]$Raw) {
  $script:cdpId++
  $id = $script:cdpId
  $msg = (@{ id = $id; method = $method; params = $cdpParams } | ConvertTo-Json -Compress -Depth 8)
  $bytes = [System.Text.Encoding]::UTF8.GetBytes($msg)
  $seg = New-Object System.ArraySegment[byte] -ArgumentList @(, $bytes)
  $st = $script:ws.SendAsync($seg, [System.Net.WebSockets.WebSocketMessageType]::Text, $true, [System.Threading.CancellationToken]::None)
  if (-not $st.Wait($timeoutMs)) { throw "sending $method to the browser timed out" }
  while ($true) {
    $text = Receive-CdpMessage $timeoutMs
    # id check on the head of the message: events (no id) and multi-MB screenshot replies are not parsed
    $head = $text.Substring(0, [Math]::Min(40, $text.Length))
    if ($head -notmatch ('^\{"id":' + $id + '[,}]')) { continue }
    if ($Raw) { return $text }
    $obj = $script:json.DeserializeObject($text)
    if ($obj.ContainsKey('error')) { throw ("the browser refused " + $method + ": " + $obj['error']['message']) }
    return $obj['result']
  }
}

function Invoke-Js([string]$expr) {
  $r = Invoke-Cdp 'Runtime.evaluate' @{ expression = $expr; returnByValue = $true; awaitPromise = $true }
  if ($r.ContainsKey('exceptionDetails')) { throw ("a script error in the page: " + $r['exceptionDetails']['text']) }
  return $r['result']['value']
}

# The ONLY navigation of the run. The protocol reports a failed navigation as errorText in the reply.
function Invoke-Navigate([string]$target) {
  $nav = Invoke-Cdp 'Page.navigate' @{ url = $target } 30000
  if ($nav.ContainsKey('errorText') -and $nav['errorText']) { throw ("the navigation to " + $target + " failed: " + $nav['errorText']) }
}

# $script:clip: $null for the whole viewport, or the -Selector rectangle (measured ONCE) that EVERY frame is clipped to
function Get-Screenshot {
  $shotParams = @{ format = 'png' }
  if ($script:clip) { $shotParams['clip'] = $script:clip }
  $text = Invoke-Cdp 'Page.captureScreenshot' $shotParams 30000 -Raw
  # the reply is several MB of JSON: take the base64 out by position instead of ConvertFrom-Json
  $k = $text.IndexOf('"data":"')
  if ($k -lt 0) { throw ("the screenshot reply held no image data: " + $text.Substring(0, [Math]::Min(200, $text.Length))) }
  $start = $k + 8
  $end = $text.IndexOf('"', $start)
  return [System.Convert]::FromBase64String($text.Substring($start, $end - $start))
}

# -Selector: the bounding box of the FIRST element the selector matches, measured ONCE (after the load and the settle,
# before frame 1). Returns { Status = ok | none | bad; Message; X; Y; W; H } - the box clamped to the 1280 x 720 viewport.
# The selector goes into the page as a JSON string literal, never spliced in as code.
function Measure-SelectorBox([string]$sel) {
  $lit = $script:json.Serialize($sel)
  $js = '(function(){try{var e=document.querySelector(' + $lit + ');if(!e){return "none"}var r=e.getBoundingClientRect();' +
        'return "ok;"+r.left+";"+r.top+";"+r.width+";"+r.height}catch(x){return "bad;"+x.message}})()'
  $v = [string](Invoke-Js $js)
  if ($v -eq "none") { return [pscustomobject]@{ Status = "none"; Message = "" } }
  if ($v.StartsWith("bad;")) { return [pscustomobject]@{ Status = "bad"; Message = $v.Substring(4) } }
  $p = $v.Split(';')
  $inv = [System.Globalization.CultureInfo]::InvariantCulture
  $left = [double]::Parse($p[1], $inv); $top = [double]::Parse($p[2], $inv)
  $w = [double]::Parse($p[3], $inv); $h = [double]::Parse($p[4], $inv)
  $x0 = [Math]::Max(0.0, $left); $y0 = [Math]::Max(0.0, $top)
  $x1 = [Math]::Min(1280.0, $left + $w); $y1 = [Math]::Min(720.0, $top + $h)
  $cw = [Math]::Max(0.0, $x1 - $x0); $ch = [Math]::Max(0.0, $y1 - $y0)
  $raw = (Format-Pct $w) + " x " + (Format-Pct $h) + " px at (" + (Format-Pct $left) + ", " + (Format-Pct $top) + ")"
  return [pscustomobject]@{ Status = "ok"; Message = ""; X = $x0; Y = $y0; W = $cw; H = $ch; Raw = $raw }
}

# ---------------------------------------------------------------- docs\STYLE.md, the ## Motion section (C8 "The two lines read from STYLE.md")
# ONE function reads it and returns everything the run needs. The section is the lines after the first line matching
# '^## Motion\s*$' up to the next line starting '## '. Both of C8's patterns are applied to ONE LINE at a time (so a
# '\s*' cannot reach into the next line: a bare '- Kind:' does not take the next bullet as its text) and are anchored at
# the START of the line - which is all that keeps '<!-- - Motion check minimum: 2% -->' from being a minimum line.
# Returns: Path, FileExists, SectionExists, Kinds (Text, Line), Minimums (Line, Text, Valid, Number), Faults (exit 2).
function Read-MotionStyle([string]$ProjectDir) {
  $path = Join-Path $ProjectDir "docs\STYLE.md"
  $kinds = New-Object System.Collections.ArrayList
  $mins = New-Object System.Collections.ArrayList
  $faults = New-Object System.Collections.ArrayList
  $exists = Test-Path -LiteralPath $path -PathType Leaf
  $hasSection = $false
  if ($exists) {
    $all = @(Get-Content -LiteralPath $path)
    $inSec = $false
    for ($n = 0; $n -lt $all.Count; $n++) {
      $ln = [string]$all[$n]
      if (-not $inSec) { if ($ln -match '^## Motion\s*$') { $inSec = $true; $hasSection = $true }; continue }
      if ($ln -match '^## ') { break }
      $km = [regex]::Match($ln, '(?im)^\s*(?:[-*+]\s*)?Kind\s*:\s*(\S.*?)\s*$')
      if ($km.Success) { [void]$kinds.Add([pscustomobject]@{ Line = ($n + 1); Text = $km.Groups[1].Value.Trim() }) }
      if ($ln -match '(?i)^\s*(?:[-*+]\s*)?Motion check minimum') {
        $mm = [regex]::Match($ln, '(?im)^\s*(?:[-*+]\s*)?Motion check minimum\s*:\s*(\d+(?:\.\d+)?)\s*%')
        $num = ""; if ($mm.Success) { $num = $mm.Groups[1].Value }
        [void]$mins.Add([pscustomobject]@{ Line = ($n + 1); Text = $ln.Trim(); Valid = $mm.Success; Number = $num })
      }
    }
    if ($kinds.Count -gt 1) {
      [void]$faults.Add("docs\STYLE.md has " + $kinds.Count + " Kind lines in its ## Motion section (" + ((@($kinds | ForEach-Object { "line " + $_.Line })) -join " and ") + "); there must be one")
    }
    if ($mins.Count -gt 1) {
      [void]$faults.Add("docs\STYLE.md has " + $mins.Count + " 'Motion check minimum' lines in its ## Motion section (" + ((@($mins | ForEach-Object { "line " + $_.Line })) -join " and ") + "); there must be at most one")
    }
    foreach ($m in $mins) {
      if (-not $m.Valid) { [void]$faults.Add("docs\STYLE.md line " + $m.Line + ": '" + $m.Text + "' cannot be read as a minimum; write '- Motion check minimum: <n>%' (a number, then a percent sign)") }
    }
  }
  return [pscustomobject]@{ Path = $path; FileExists = $exists; SectionExists = $hasSection; Kinds = @($kinds); Minimums = @($mins); Faults = @($faults) }
}

# Creates $path with every parent it needs and records each directory that did NOT exist yet in $madeDirs (outermost first),
# so a fault that leaves them empty can take away exactly those and no directory that was there before the run.
function New-TrackedDirectory([string]$path) {
  $missing = New-Object System.Collections.ArrayList
  $p = $path
  while ($p -and -not (Test-Path -LiteralPath $p)) { [void]$missing.Add($p); $p = Split-Path -Parent $p }
  for ($k = $missing.Count - 1; $k -ge 0; $k--) { [void]$madeDirs.Add($missing[$k]) }
  $null = New-Item -ItemType Directory -Force -Path $path
}

# C8 invariant (iv): at the START of a run, stop the browser processes an earlier, killed run left behind and remove the
# profile directories it left. A process is ours to stop ONLY when its command line holds the text 'dad-motion-' (every
# process of a Chromium browser tree carries its --user-data-dir there) - never an image name, a window title or a port;
# this process and its parents are never touched. Returns the number of processes stopped. A failure here is a warning:
# the run goes on. It runs before this run's own profile exists, so it cannot touch it.
function Invoke-LeftoverSweep {
  $swept = 0
  try {
    $all = @(Get-CimInstance Win32_Process -ErrorAction Stop)
    $parent = @{}
    foreach ($q in $all) { $parent[[int]$q.ProcessId] = [int]$q.ParentProcessId }
    $skip = @{}
    $id = [int]$PID
    for ($i = 0; $i -lt 32 -and $id -gt 0 -and -not $skip.ContainsKey($id); $i++) {
      $skip[$id] = $true
      if ($parent.ContainsKey($id)) { $id = $parent[$id] } else { break }
    }
    # 0.64.3: up to five passes, each on a fresh process list. One snapshot missed the children a browser tree was
    # still starting when the list was taken (kit-ci run 47662408279: 7 processes of the left-over profile survived).
    for ($pass = 0; $pass -lt 5; $pass++) {
      if ($pass -gt 0) { Start-Sleep -Milliseconds 300; $all = @(Get-CimInstance Win32_Process -ErrorAction Stop) }
      $mine = @($all | Where-Object { $_.CommandLine -and $_.CommandLine.Contains('dad-motion-') -and -not $skip.ContainsKey([int]$_.ProcessId) })
      if ($mine.Count -eq 0) { break }
      foreach ($p in $mine) {
        try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop; $swept++ } catch { }
      }
      foreach ($p in $mine) {
        for ($k = 0; $k -lt 20 -and (Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue); $k++) { Start-Sleep -Milliseconds 100 }
      }
    }
    $tmp = [System.IO.Path]::GetTempPath()
    foreach ($d in @(Get-ChildItem -LiteralPath $tmp -Directory -Filter 'dad-motion-*' -ErrorAction SilentlyContinue)) {
      for ($k = 0; $k -lt 20 -and (Test-Path -LiteralPath $d.FullName); $k++) {
        try { Remove-Item -LiteralPath $d.FullName -Recurse -Force -ErrorAction Stop } catch { Start-Sleep -Milliseconds 150 }
      }
      if (Test-Path -LiteralPath $d.FullName) { Say ("warning: the temp profile of an earlier run was not removed yet: " + $d.FullName) }
    }
  } catch {
    Say ("WARNING: the sweep of an earlier run's browsers failed and the run goes on: " + $_.Exception.GetBaseException().Message)
  }
  return $swept
}

function Format-Pct([double]$v) { return $v.ToString("0.####", [System.Globalization.CultureInfo]::InvariantCulture) }

# All frames side by side in capture order, each in a 320 px wide cell with its label above it.
function Write-ContactSheet($shots, [string]$path) {
  $thumbW = 320; $thumbH = 180; $labelH = 22; $pad = 6
  $first = $null
  try {
    $first = New-Object System.Drawing.Bitmap((New-Object System.IO.MemoryStream(, $shots[0].png)))
    $thumbH = [int][Math]::Max(1, [Math]::Round($first.Height * ($thumbW / [double]$first.Width)))
  } finally { if ($first) { $first.Dispose() } }
  $sheetW = $pad + $shots.Count * ($thumbW + $pad)
  $sheetH = $pad + $labelH + $thumbH + $pad
  $sheet = New-Object System.Drawing.Bitmap($sheetW, $sheetH)
  $g = [System.Drawing.Graphics]::FromImage($sheet)
  $font = New-Object System.Drawing.Font("Consolas", 10)
  try {
    $g.Clear([System.Drawing.Color]::FromArgb(40, 40, 40))
    $g.InterpolationMode = [System.Drawing.Drawing2D.InterpolationMode]::HighQualityBicubic
    $x = $pad
    foreach ($f in $shots) {
      $g.DrawString($f.label, $font, $f.brush,[single]$x, [single]($pad + 2))
      $ms = New-Object System.IO.MemoryStream(, $f.png)
      $img = New-Object System.Drawing.Bitmap($ms)
      try { $g.DrawImage($img, $x, ($pad + $labelH), $thumbW, $thumbH) } finally { $img.Dispose(); $ms.Dispose() }
      $x += $thumbW + $pad
    }
  } finally { $font.Dispose(); $g.Dispose() }
  try { $sheet.Save($path, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $sheet.Dispose() }
}

# summary.json: written ONCE per run that created its directory (UTF-8 without a BOM).
function Write-Summary([string]$dir, $data) {
  $text = ($data | ConvertTo-Json -Depth 8)
  [System.IO.File]::WriteAllText((Join-Path $dir "summary.json"), $text, (New-Object System.Text.UTF8Encoding($false)))
}

# ---------------------------------------------------------------- the capture session (T76.1: moved out of the main body)
# What the protocol client and the scorer need, once per run: the JSON serializer, the receive buffer, a fresh message id,
# no socket and no clip yet, and the compiled DadMotionDiff - added only when the session does not have it yet, so a second
# call (or a second dot-source) in one session does not throw. Returns nothing; a failure throws.
function Initialize-MotionCapture {
  $script:cdpId = 0
  $script:ws = $null
  $script:clip = $null
  $script:json = New-Object System.Web.Script.Serialization.JavaScriptSerializer
  $script:json.MaxJsonLength = [int]::MaxValue
  $script:recvBuf = New-Object byte[] 65536
  $script:recvSeg = New-Object System.ArraySegment[byte] -ArgumentList @(, $script:recvBuf)
  if (-not ('DadMotionDiff' -as [type])) { Add-Type -TypeDefinition $diffSource -ReferencedAssemblies System.Drawing }
}

# Starts the browser on a NEW temp profile 'dad-motion-<guid>' (the name the sweep and Stop-MotionBrowser match) and waits for
# its page target. -Headed: a visible window (no headless flag, no hidden window style); the default is headless and hidden.
# Never throws and never exits: returns { Status; Message; Error; Proc; ProfileDir; ProfileLeaf; WsUrl; Port; Version }.
#   Status 'ok'     - WsUrl, Port and Version are set.
#   Status 'failed' - the browser could not be started or offered no page target: Message is the line to print (exit 3).
#   Status 'error'  - anything else threw: Error is that error record (rethrow it: exit 4).
# ProfileLeaf, ProfileDir and Proc are filled as soon as they exist, on EVERY status: hand them to Stop-MotionBrowser.
function Start-MotionBrowser([string]$Exe, [string]$LookedFor, [string]$Which, [switch]$Headed) {
  $res = [pscustomobject]@{ Status = 'error'; Message = ''; Error = $null; Proc = $null; ProfileDir = $null; ProfileLeaf = $null; WsUrl = $null; Port = 0; Version = '' }
  # the start state a caller's finally falls back to when this function never returns (a Ctrl-C during the wait below)
  $script:motionStart = @{ Proc = $null; ProfileDir = $null; ProfileLeaf = $null }
  try {
    $res.ProfileLeaf = "dad-motion-" + [guid]::NewGuid().ToString("N")
    $res.ProfileDir = Join-Path ([System.IO.Path]::GetTempPath()) $res.ProfileLeaf
    $script:motionStart.ProfileLeaf = $res.ProfileLeaf
    $script:motionStart.ProfileDir = $res.ProfileDir
    $profileDir = $res.ProfileDir
    $null = New-Item -ItemType Directory -Force -Path $profileDir -ErrorAction Stop
    $argList = @()
    if (-not $Headed) { $argList += "--headless=new" }
    $argList += @(
      "--remote-debugging-port=0",
      ('--user-data-dir="' + $profileDir + '"'),
      "--window-size=1280,720",
      "--force-device-scale-factor=1",
      "--hide-scrollbars",
      "--no-first-run",
      "--no-default-browser-check",
      "--disable-extensions",
      "--mute-audio",
      "--remote-allow-origins=*",
      "about:blank"
    )
    # hidden, so a console program given as -Browser flashes no window
    $startArgs = @{ FilePath = $Exe; ArgumentList = $argList; PassThru = $true; ErrorAction = 'Stop' }
    if (-not $Headed) { $startArgs['WindowStyle'] = 'Hidden' }
    try { $proc = Start-Process @startArgs }
    catch {
      $res.Status = 'failed'
      $res.Message = "the browser could not be started: " + $Exe + " (looked for " + $LookedFor + "; -Browser was '" + $Which + "'): " + $_.Exception.Message
      return $res
    }
    $res.Proc = $proc
    $script:motionStart.Proc = $proc

    # wait for the DevTools port (port 0: the browser writes it to DevToolsActivePort in its profile)
    $portFile = Join-Path $profileDir "DevToolsActivePort"
    $wc = New-Object System.Net.WebClient
    $wc.Proxy = $null
    $wsUrl = $null; $realPort = 0
    $swStart = [System.Diagnostics.Stopwatch]::StartNew()
    $endedEarly = $false
    while ($swStart.ElapsedMilliseconds -lt 20000 -and -not $wsUrl) {
      # a started process that has already EXITED and left no DevToolsActivePort is not going to offer a page: stop after about 3 s
      if ($swStart.ElapsedMilliseconds -ge 3000 -and $realPort -eq 0 -and -not (Test-Path -LiteralPath $portFile)) {
        $hasExited = $false
        try { $hasExited = [bool]$proc.HasExited } catch { }
        if ($hasExited) { $endedEarly = $true; break }
      }
      if ($realPort -eq 0 -and (Test-Path -LiteralPath $portFile)) {
        try { $realPort = [int](@(Get-Content -LiteralPath $portFile)[0]) } catch { $realPort = 0 }
      }
      if ($realPort -ne 0) {
        try {
          $list = $script:json.DeserializeObject($wc.DownloadString("http://127.0.0.1:$realPort/json/list"))
          foreach ($t in $list) { if ($t['type'] -eq 'page') { $wsUrl = $t['webSocketDebuggerUrl']; break } }
        } catch { }
      }
      if (-not $wsUrl) { Start-Sleep -Milliseconds 50 }
    }
    if (-not $wsUrl) {
      if ($endedEarly) { $why = "was started but ended at once and offered no page target" } else { $why = "was started but offered no page target within 20 s" }
      $res.Status = 'failed'
      $res.Message = "the browser " + $Exe + " " + $why + " (looked for " + $LookedFor + "; -Browser was '" + $Which + "')"
      return $res
    }
    $res.WsUrl = $wsUrl
    $res.Port = $realPort
    $ver = $script:json.DeserializeObject($wc.DownloadString("http://127.0.0.1:$realPort/json/version"))
    $res.Version = [string]$ver['Browser']
    $res.Status = 'ok'
  } catch {
    $res.Status = 'error'
    $res.Error = $_
  }
  return $res
}

# Opens the protocol connection to the page target into $script:ws. Returns nothing; a failure throws.
function Connect-MotionCdp([string]$WsUrl) {
  $script:ws = New-Object System.Net.WebSockets.ClientWebSocket
  $ct = $script:ws.ConnectAsync([System.Uri]$WsUrl, [System.Threading.CancellationToken]::None)
  try { if (-not $ct.Wait(10000)) { throw "timeout" } }
  catch { throw ("the protocol connection to " + $WsUrl + " failed: " + $_.Exception.GetBaseException().Message) }
}

# The timed frame loop: before each frame it adds the next gap to the due time ($Due, in ms of $Stopwatch), waits until then
# (request to request), and takes a screenshot; the due time then restarts from that frame's request time.
# Returns { Times (ms of $Stopwatch, one per frame); Pngs (one image per frame) }. A failure throws.
function Get-MotionFrames([System.Diagnostics.Stopwatch]$Stopwatch, [int[]]$Gaps, [long]$Due = 0) {
  $times = @()
  $pngs = @()
  foreach ($gap in $Gaps) {
    $Due += $gap
    $wait = $Due - $Stopwatch.ElapsedMilliseconds
    if ($wait -gt 0) { Start-Sleep -Milliseconds ([int]$wait) }
    # Start-Sleep can return up to a timer tick before the Stopwatch reaches $Due (0.67.0 full run: 1799 for 1800)
    while ($Stopwatch.ElapsedMilliseconds -lt $Due) { Start-Sleep -Milliseconds 1 }
    $times += [int]$Stopwatch.ElapsedMilliseconds
    $pngs += , (Get-Screenshot)
    $Due = $times[$times.Count - 1]
  }
  return [pscustomobject]@{ Times = $times; Pngs = $pngs }
}

# Scores pairs of frames: changed pixels / all pixels, in percent. $Second holds the 1-based number of the second frame of
# each pair (pair 1-2 compares $Pngs[0] and $Pngs[1]). Returns the scores in that order. Frames of different sizes throw.
function Measure-MotionPairs($Pngs, [int[]]$Second) {
  $scores = @()
  foreach ($i in $Second) {
    $r = [DadMotionDiff]::Compare($Pngs[$i - 1], $Pngs[$i])
    if ($null -eq $r) { throw ("frames " + $i + " and " + ($i + 1) + " differ in size; that is a failure, not a score") }
    $scores += ([double]$r[0] / [double]$r[1] * 100.0)
  }
  return $scores
}

# On EVERY path: ask the browser to close, drop the socket, stop what still carries OUR profile name, remove the profile.
# $ProfileLeaf empty: there is no profile to clean (the browser was never started). Returns nothing; never throws.
function Stop-MotionBrowser($Proc, [string]$ProfileLeaf, [string]$ProfileDir) {
  $closed = $false
  if ($script:ws -and $script:ws.State -eq [System.Net.WebSockets.WebSocketState]::Open) {
    try { $null = Invoke-Cdp 'Browser.close' @{} 2000; $closed = $true } catch { }
  }
  if ($script:ws) { try { $script:ws.Dispose() } catch { } }
  if ($Proc -and $closed) { try { $null = $Proc.WaitForExit(3000) } catch { } }
  if ($ProfileLeaf) {
    $left = @(Get-CimInstance Win32_Process -ErrorAction SilentlyContinue | Where-Object { $_.CommandLine -and $_.CommandLine.Contains($ProfileLeaf) -and $_.ProcessId -ne $PID })
    foreach ($p in $left) { try { Stop-Process -Id $p.ProcessId -Force -ErrorAction Stop } catch { } }
    for ($k = 0; $k -lt 40 -and (Test-Path -LiteralPath $ProfileDir); $k++) {
      try { Remove-Item -LiteralPath $ProfileDir -Recurse -Force -ErrorAction Stop } catch { Start-Sleep -Milliseconds 150 }
    }
    if (Test-Path -LiteralPath $ProfileDir) { Say "warning: the temp profile was not removed: $ProfileDir" }
  }
}

$script:cdpId = 0; $script:ws = $null; $script:clip = $null
$script:motionStart = @{ Proc = $null; ProfileDir = $null; ProfileLeaf = $null }
Add-Type -AssemblyName System.Drawing
Add-Type -AssemblyName System.Web.Extensions

# ---------------------------------------------------------------- the dot-source guard (T76.1)
# '. .\motion-check.ps1' stops HERE: the functions above are defined and System.Drawing / System.Web.Extensions are loaded;
# no sweep, no browser, no output, no exit. Initialize-MotionCapture compiles DadMotionDiff when it is first called.
# KNOWN HAZARD for a caller (T76.2): dot-sourcing runs the param() block above IN THE CALLER'S SCOPE, so the caller's
# $Url, $Frames, $IntervalMs, $SettleMs, $Selector, $Out, $ProjectDir and $Browser are reset to motion-check's defaults -
# copy your own parameters to other names BEFORE the dot-source. It also defines Say and $diffSource in that scope, and
# the functions keep their state in $script:cdpId, $script:ws, $script:clip, $script:json, $script:recvBuf, $script:recvSeg.
# Start-MotionBrowser also publishes the process, profile dir and profile leaf to $script:motionStart (Proc, ProfileDir,
# ProfileLeaf) as soon as each exists, BEFORE its wait. A Ctrl-C (a pipeline stop: no catch sees it, a finally does) during
# that wait means the function never returns: a caller's finally then passes the $script:motionStart values to
# Stop-MotionBrowser, so the browser and its profile are still cleaned.
if ($MyInvocation.InvocationName -eq '.') { return }

# ================================================================ main
$script:exitCode = 4
$proc = $null
$profileDir = $null
$profileLeaf = $null
$outDir = $null
$madeDirs = New-Object System.Collections.ArrayList
$summaryWritten = $false
$target = ""
$exe = $null
$browserVersion = ""
$minimum = 0.05
$minimumSource = "default"
$declared = $false
$notes = New-Object System.Collections.ArrayList
$warnings = New-Object System.Collections.ArrayList

try {
  $ErrorActionPreference = "Stop"

  # ---- arguments (exit 2)
  # an argument PowerShell could not bind (a mistyped name such as -Framez) is left in $args: never run on the defaults
  if ($args.Count -gt 0) { Say ("ERROR: unknown argument '" + $args[0] + "'"); $script:exitCode = 2; exit 2 }
  if (-not $Url) { Say "ERROR: no <url> given. Usage: dad motion-check <url-or-html-file> [-Frames 4] [-IntervalMs 1500] [-SettleMs 1000] [-Selector <css>] [-Out <dir>] [-ProjectDir <dir>] [-Browser auto|edge|chrome|<path.exe>]"; $script:exitCode = 2; exit 2 }
  if ($Url -match '^(https?|file)://') {
    $target = $Url
  } else {
    if (-not (Test-Path -LiteralPath $Url -PathType Leaf)) { Say "ERROR: no such file: $Url"; $script:exitCode = 2; exit 2 }
    $target = ([System.Uri](Get-Item -LiteralPath $Url).FullName).AbsoluteUri
  }
  # whole numbers only (digits, at most nine of them); C8: -Frames 3 or more, -IntervalMs 400 or more (base - 200 ms must stay a real wait), -SettleMs 0 or more
  if ($Frames -notmatch '^\d{1,9}$' -or [int]$Frames -lt 3) { Say "ERROR: -Frames must be a whole number of 3 or more, not '$Frames'"; $script:exitCode = 2; exit 2 }
  if ($IntervalMs -notmatch '^\d{1,9}$' -or [int]$IntervalMs -lt 400) { Say "ERROR: -IntervalMs must be a whole number of 400 or more, not '$IntervalMs'"; $script:exitCode = 2; exit 2 }
  if ($SettleMs -notmatch '^\d{1,9}$') { Say "ERROR: -SettleMs must be a whole number of 0 or more, not '$SettleMs'"; $script:exitCode = 2; exit 2 }
  if (-not (Test-Path -LiteralPath $ProjectDir -PathType Container)) { Say "ERROR: -ProjectDir does not exist: $ProjectDir"; $script:exitCode = 2; exit 2 }
  $nFrames = [int]$Frames; $baseMs = [int]$IntervalMs; $settleWait = [int]$SettleMs
  $nPairs = $nFrames - 1
  # resolved to a full path ONCE, here: the current directory (-ProjectDir's default) and a relative -Out are read now
  $projFull = (Get-Item -LiteralPath $ProjectDir).FullName
  $outFull = ""
  if ($Out -ne "") { $outFull = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($Out) }

  # ---- STYLE.md: does it declare motion? (read BEFORE the browser starts)
  $style = Read-MotionStyle $projFull
  if ($style.Faults.Count -gt 0) {
    foreach ($f in $style.Faults) { Say ("ERROR: " + $f) }
    $script:exitCode = 2; exit 2
  }
  # the minimum: ONE valid line raises it; a number below 0.05 is ignored with a warning (the minimum never goes under 0.05%)
  if ($style.Minimums.Count -eq 1) {
    $mn = $style.Minimums[0]
    $mv = [double]::Parse($mn.Number, [System.Globalization.CultureInfo]::InvariantCulture)
    if ($mv -lt 0.05) {
      $w = "docs\STYLE.md line " + $mn.Line + " ('" + $mn.Text + "') is below 0.05% and is ignored; the default 0.05% is used"
      [void]$warnings.Add($w)
      Say ("WARNING: " + $w)
    } else {
      $minimum = $mv
      $minimumSource = $style.Path + ":" + $mn.Line
    }
  }
  # "STYLE.md declares motion": ONLY the Kind line decides, and each case that does not has its own note
  if (-not $style.FileExists) {
    [void]$notes.Add("motion is not declared: there is no docs\STYLE.md under $projFull")
  } elseif (-not $style.SectionExists) {
    [void]$notes.Add("motion is not declared: STYLE.md has no ## Motion section")
  } elseif ($style.Kinds.Count -eq 0) {
    [void]$notes.Add("motion is not declared: ## Motion has no Kind line")
  } else {
    $kind = [string]$style.Kinds[0].Text
    if ($kind -ieq 'no motion' -or $kind -ieq 'static') {
      [void]$notes.Add("motion is not declared: the Kind line reads '" + $kind + "'")
    } elseif ($kind.StartsWith('<') -and $kind.EndsWith('>')) {
      [void]$notes.Add("motion is not declared: the Kind line is still a placeholder")
    } else { $declared = $true }
  }

  # ---- the sweep (C8 invariant iv): the arguments are accepted, this run's own browser and profile do not exist yet
  $sweptCount = [int](Invoke-LeftoverSweep)
  if ($sweptCount -gt 0) { Say ("swept " + $sweptCount + " left-over browser process(es) of an earlier run") }

  # ---- the browser (exit 3)
  $exe = Find-Browser $Browser
  $lookedFor = Get-BrowserLookedFor $Browser
  if (-not $exe) {
    Say "no browser found - looked for $lookedFor; -Browser was '$Browser'"
    $script:exitCode = 3; exit 3
  }
  Initialize-MotionCapture

  # the browser start returns a status instead of exiting; the profile and the process are known on every status, so the
  # finally below cleans them whichever way the start went
  $started = Start-MotionBrowser -Exe $exe -LookedFor $lookedFor -Which $Browser
  $proc = $started.Proc
  $profileDir = $started.ProfileDir
  $profileLeaf = $started.ProfileLeaf
  if ($started.Status -eq 'error') { throw $started.Error }
  if ($started.Status -ne 'ok') { Say $started.Message; $script:exitCode = 3; exit 3 }
  $wsUrl = $started.WsUrl
  $browserVersion = $started.Version

  # ---- the output directory: a NEW one per run, created only now so an exit 2 or 3 leaves none (exit 4 if it cannot be made)
  # -Out: that directory, created when it is not there and used as it is when it exists (a FILE of that name, or a path
  # that cannot be made: exit 4). Without it: <ProjectDir>\_tmp\motion-check\<yyyyMMdd-HHmmss>\, one new directory per run.
  # $madeDirs: the directories THIS run created, so an exit 2 that leaves them empty can take them away again.
  if ($outFull) {
    try {
      if (Test-Path -LiteralPath $outFull -PathType Leaf) { throw "it is an existing file, not a directory" }
      if (-not (Test-Path -LiteralPath $outFull -PathType Container)) { New-TrackedDirectory $outFull }
      $outDir = $outFull
    } catch { throw ("the output directory " + $outFull + " (-Out) could not be used: " + $_.Exception.GetBaseException().Message) }
  } else {
    $outRoot = Join-Path $projFull "_tmp\motion-check"
    try {
      if (-not (Test-Path -LiteralPath $outRoot)) { New-TrackedDirectory $outRoot }
      while ($true) {
        $cand = Join-Path $outRoot (Get-Date -Format 'yyyyMMdd-HHmmss')
        if (-not (Test-Path -LiteralPath $cand)) { $null = New-Item -ItemType Directory -Path $cand; $outDir = $cand; [void]$madeDirs.Add($cand); break }
        Start-Sleep -Milliseconds 1000
      }
    } catch { throw ("the output directory under " + $outRoot + " could not be created: " + $_.Exception.GetBaseException().Message) }
  }

  # ---- connect, fix the viewport, ONE navigation (exit 4 from here on, through the catch)
  Connect-MotionCdp $wsUrl

  $null = Invoke-Cdp 'Emulation.setDeviceMetricsOverride' @{ width = 1280; height = 720; deviceScaleFactor = 1; mobile = $false }
  # T46.43: the NORMAL frames are captured under an emulated prefers-reduced-motion = no-preference, before the page loads, so the
  # operating system's "show animations" switch does not decide the score (a Windows Server runner has it off: headless Edge then
  # reports 'reduce', a page that honours it stands still and every pair scores 0). The two reduced frames below emulate 'reduce'.
  $null = Invoke-Cdp 'Emulation.setEmulatedMedia' @{ features = @(@{ name = 'prefers-reduced-motion'; value = 'no-preference' }) }
  $swNav = [System.Diagnostics.Stopwatch]::StartNew()
  Invoke-Navigate $target
  $state = ""
  while ($swNav.ElapsedMilliseconds -lt 30000) {
    $state = Invoke-Js 'document.readyState'
    if ($state -eq 'complete') { break }
    Start-Sleep -Milliseconds 25
  }
  if ($state -ne 'complete') { throw "the page did not finish loading in 30 s" }

  # ---- schedule: settle, frame 1, then the interval before frame k (k = 2, 3, ...) cycles base - 200, base, base + 200 ms
  # (request to request): 1300, 1500, 1700 for the defaults; 800, 1000, 1200, 800, 1000 for -Frames 6 -IntervalMs 1000
  if ($settleWait -gt 0) { Start-Sleep -Milliseconds $settleWait }
  # -Selector: measured ONCE, here (after the load and the settle, before frame 1); every frame, the reduced-motion ones
  # included, is clipped to that rectangle. A bad selector is exit 2 although the browser is up: the finally still runs.
  if ($Selector -ne "") {
    $box = Measure-SelectorBox $Selector
    $fault = ""
    if ($box.Status -eq "none") { $fault = "-Selector '" + $Selector + "' matches no element in the page" }
    elseif ($box.Status -eq "bad") { $fault = "-Selector '" + $Selector + "' is not a valid CSS selector: " + $box.Message }
    elseif ($box.W -lt 1 -or $box.H -lt 1) {
      $fault = "-Selector '" + $Selector + "' matches an element whose box is empty or off screen: " + $box.Raw + "; inside the 1280 x 720 viewport that is " + (Format-Pct $box.W) + " x " + (Format-Pct $box.H) + " px"
    }
    if ($fault) {
      Say ("ERROR: " + $fault)
      # nothing was captured: take away the (empty) directories this run made for its outputs
      for ($k = $madeDirs.Count - 1; $k -ge 0; $k--) {
        try { if (@(Get-ChildItem -LiteralPath $madeDirs[$k] -Force).Count -eq 0) { Remove-Item -LiteralPath $madeDirs[$k] -Force } } catch { }
      }
      $outDir = $null
      $script:exitCode = 2; exit 2
    }
    $script:clip = @{ x = $box.X; y = $box.Y; width = $box.W; height = $box.H; scale = 1 }
    Say ("selector '" + $Selector + "': every frame is clipped to " + (Format-Pct $box.W) + " x " + (Format-Pct $box.H) + " px at (" + (Format-Pct $box.X) + ", " + (Format-Pct $box.Y) + ")")
  }
  $cycle = @(-200, 0, 200)
  $intervals = @(0)
  for ($k = 2; $k -le $nFrames; $k++) { $intervals += ($baseMs + $cycle[($k - 2) % 3]) }
  # NOT $frames: PowerShell variables are case-insensitive and $Frames is the parameter
  $sw = [System.Diagnostics.Stopwatch]::StartNew()
  $captured = Get-MotionFrames -Stopwatch $sw -Gaps $intervals -Due 0
  $pngs = @($captured.Pngs)
  $times = @($captured.Times)

  # ---- reduced motion: emulated on the SAME open page (no second load), 300 ms to settle, two frames -IntervalMs apart
  $null = Invoke-Cdp 'Emulation.setEmulatedMedia' @{ features = @(@{ name = 'prefers-reduced-motion'; value = 'reduce' }) }
  $emulationSeen = [bool](Invoke-Js 'window.matchMedia("(prefers-reduced-motion: reduce)").matches')
  Start-Sleep -Milliseconds 300
  $captured = Get-MotionFrames -Stopwatch $sw -Gaps @(0, $baseMs) -Due ([int]$sw.ElapsedMilliseconds)
  $pngs = $pngs + @($captured.Pngs)
  $times = $times + @($captured.Times)
  # the recorded time of a frame is its request in ms from the request of frame 1
  $t0 = $times[0]
  $times = @($times | ForEach-Object { [int]($_ - $t0) })

  # ---- score: changed pixels / all pixels, in percent, per consecutive pair; the one reduced pair is the last two frames
  # ($i is the 1-based number of the second frame of a pair: pair 1-2 compares frames[0] and frames[1])
  $scores = @(Measure-MotionPairs -Pngs $pngs -Second (@(1..($nFrames - 1)) + @($nFrames + 1)))
  $reducedScore = $scores[$nPairs]
  $scores = @($scores[0..($nPairs - 1)])
  if ($reducedScore -lt $minimum) { $reducedWord = "stops" } else { $reducedWord = "still moves" }
  if ($emulationSeen) { $seenWord = "yes" } else { $seenWord = "no" }
  $reaching = @($scores | Where-Object { $_ -ge $minimum }).Count
  $needed = Get-MotionPairsNeeded $nPairs
  $moving = ($reaching -ge $needed)

  # pair labels are 1-based, as in C8 ("1-2, 2-3, 3-4") and in summary.json; the frame FILES are 0-based
  for ($i = 0; $i -lt $nPairs; $i++) { Say ("pair " + ($i + 1) + "-" + ($i + 2) + ": score " + (Format-Pct $scores[$i]) + "%") }
  Say ("minimum: " + (Format-Pct $minimum) + "% (" + $minimumSource + "); " + $reaching + " of " + $nPairs + " pairs reach it (" + $needed + " needed)")
  if ($declared) { Say "STYLE.md declares motion: yes" } else { Say "STYLE.md declares motion: no" }
  Say ("reduced motion: " + (Format-Pct $reducedScore) + "% - " + $reducedWord + " (the page saw the emulation: " + $seenWord + ")")
  Say ("frame request times (ms): " + ($times -join ", ") + "; browser: " + $browserVersion)
  foreach ($n in $notes) { Say ("note: " + $n) }
  # the result word and the exit code are DECIDED here but neither printed nor set until the outputs are written (C8: exit 4
  # never prints MOVING or STATIC); $script:exitCode stays 4 until then, so any failure below ends 4
  if ($moving) { $resultWord = "MOVING"; $runExit = 0 }
  else { $resultWord = "STATIC"; if ($declared) { $runExit = 1 } else { $runExit = 0 } }

  # ---- outputs: the frames, the contact sheet, summary.json
  $shots = @()
  $files = @()
  for ($i = 0; $i -lt ($nFrames + 2); $i++) {
    if ($i -ge $nFrames) { $name = ("frame-{0:d2}-reduced.png" -f $i); $label = ("#" + $i + " REDUCED t=" + $times[$i] + "ms"); $color = [System.Drawing.Brushes]::Gold }
    else { $name = ("frame-{0:d2}.png" -f $i); $label = ("#" + $i + " t=" + $times[$i] + "ms"); $color = [System.Drawing.Brushes]::White }
    [System.IO.File]::WriteAllBytes((Join-Path $outDir $name), $pngs[$i])
    $files += $name
    $shots += , @{ png = $pngs[$i]; label = $label; brush = $color }
  }
  $sheetPath = Join-Path $outDir "contact-sheet.png"
  Write-ContactSheet $shots $sheetPath
  $pairList = @(); for ($i = 0; $i -lt $nPairs; $i++) { $pairList += [pscustomobject]@{ pair = ("" + ($i + 1) + "-" + ($i + 2)); scorePercent = $scores[$i] } }
  $sumData = [ordered]@{
    url = $target; frames = $nFrames; frameTimesMs = @($times); frameFiles = @($files); pairs = @($pairList)
    minimumPercent = $minimum; minimumSource = $minimumSource; styleDeclaresMotion = $declared
    result = $resultWord; notes = @($notes); warnings = @($warnings); exitCode = $runExit
    browser = [ordered]@{ path = $exe; version = $browserVersion }
    reducedMotion = [ordered]@{ scorePercent = $reducedScore; word = $reducedWord; emulationSeen = $emulationSeen }
  }
  Write-Summary $outDir $sumData
  $summaryWritten = $true
  # every output is on disk: only now the result line (then the contact-sheet line, T59.2) and the real exit code
  Say ("RESULT: " + $resultWord)
  $script:exitCode = $runExit
  Say ("contact sheet: " + $sheetPath)
}
catch {
  Say ("ERROR: " + $_.Exception.GetBaseException().Message)
  if ($script:exitCode -lt 2) { $script:exitCode = 4 }
  # a failure AFTER the directory exists: write what there is, result null, the error in notes
  if ($outDir -and -not $summaryWritten -and $script:exitCode -eq 4) {
    try {
      [void]$notes.Add("failed: " + $_.Exception.GetBaseException().Message)
      Write-Summary $outDir ([ordered]@{
        url = $target; frames = 0; frameTimesMs = @(); frameFiles = @(); pairs = @()
        minimumPercent = $minimum; minimumSource = $minimumSource; styleDeclaresMotion = $declared
        result = $null; notes = @($notes); warnings = @($warnings); exitCode = 4
        browser = [ordered]@{ path = $exe; version = $browserVersion }; reducedMotion = $null
      })
      $summaryWritten = $true
    } catch { }
  }
}
finally {
  # on EVERY path: ask the browser to close, drop the socket, stop what still carries OUR profile name, remove it.
  # Start-MotionBrowser never returned (a Ctrl-C during its wait): take what it published to $script:motionStart instead.
  if (-not $profileLeaf -and $script:motionStart.ProfileLeaf) {
    $proc = $script:motionStart.Proc
    $profileDir = $script:motionStart.ProfileDir
    $profileLeaf = $script:motionStart.ProfileLeaf
  }
  Stop-MotionBrowser -Proc $proc -ProfileLeaf $profileLeaf -ProfileDir $profileDir
  Say ("exit " + $script:exitCode)
}
exit $script:exitCode
