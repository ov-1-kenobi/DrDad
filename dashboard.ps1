# dashboard.ps1 - write _site\dash.html: ONE offline, self-contained status page for a project (R59, S66).
#   dashboard.ps1                          current folder
#   dashboard.ps1 -ProjectDir C:\src\App
#   dashboard.ps1 -ClosingId T2.2          (close-unit: the page is rendered BEFORE the close commit, so the
#                                           unit being closed is shown as the newest close without hash or date)
# Every figure is COMPUTED: the counts, the next unit, the open stories and the findings come from
# doc-stats.ps1 (-Json and -Findings - nothing is re-parsed here), the grades from grades\<id>_GRADE.md, the
# recent closes from git log. The only composed part is the narrative of docs\STATUS.md, shown verbatim
# under a label that says so. DETERMINISTIC: no clock, no machine name, no absolute path - two runs on the
# same tree write the same bytes, so a re-run after the close commit leaves the tree clean.
# PowerShell 5.1. Exit 0 on success, 2 when the project folder is missing, 1 (and a one-line
# '[dashboard] FAILED: ...') on any other error.
[CmdletBinding()]
param([string]$ProjectDir = ".", [string]$ClosingId = "")

if (-not (Test-Path -LiteralPath $ProjectDir -PathType Container)) {
  Write-Host "[dashboard] project folder not found: $ProjectDir" -ForegroundColor Red
  exit 2
}

# HTML-escape, and write every character above 0x7E as a numeric entity so the file is ASCII.
function Esc([string]$s) {
  if ($null -eq $s) { return "" }
  $s = $s.Replace("&", "&amp;").Replace("<", "&lt;").Replace(">", "&gt;").Replace('"', "&quot;")
  $sb = New-Object System.Text.StringBuilder
  for ($i = 0; $i -lt $s.Length; $i++) {
    $c = $s[$i]
    if ([int]$c -gt 126) {
      if ([char]::IsHighSurrogate($c) -and ($i + 1) -lt $s.Length -and [char]::IsLowSurrogate($s[$i + 1])) {
        [void]$sb.Append("&#" + [char]::ConvertToUtf32($c, $s[$i + 1]) + ";"); $i++
      } else { [void]$sb.Append("&#" + [int]$c + ";") }
    } else { [void]$sb.Append($c) }
  }
  return $sb.ToString()
}
# 'S10' sorts after 'S9': pad every digit run
function Get-NatKey([string]$s) { return [regex]::Replace($s, '\d+', { param($m) $m.Value.PadLeft(8, '0') }) }
function Get-Pct([int]$d, [int]$t) { if ($t -le 0) { return 0 }; return [int][math]::Floor(100 * $d / $t) }
function Get-Badge([string]$cls) {
  $label = "DONE"
  if ($cls -eq "in-progress") { $label = "IN PROGRESS" }
  elseif ($cls -eq "blocked") { $label = "BLOCKED" }
  elseif ($cls -eq "waiting-on-owner") { $label = "WAITING ON THE OWNER" }
  return "<span class=`"badge $cls`">$label</span>"
}
function Get-Bar([int]$d, [int]$t, [string]$cls) {
  return "<span class=`"bar $cls`"><span style=`"width:$(Get-Pct $d $t)%`"></span></span> $d/$t"
}

try {
  $proj = (Resolve-Path -LiteralPath $ProjectDir).Path
  $projName = Split-Path -Leaf $proj
  $ds = Join-Path $PSScriptRoot "doc-stats.ps1"
  if (-not (Test-Path -LiteralPath $ds)) { throw "doc-stats.ps1 not found next to dashboard.ps1" }
  $ErrorActionPreference = "Continue"

  # --- FACTS: doc-stats' own output, not a second parser ---------------------------------------------
  $jsonText = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $proj -Json 2>$null | Out-String)
  $jm = [regex]::Match($jsonText, '(?m)^\{')
  if (-not $jm.Success) { throw "doc-stats -Json printed no JSON" }
  $facts = $jsonText.Substring($jm.Index) | ConvertFrom-Json

  $findText = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $proj -Findings 2>$null | Out-String)
  $findings = New-Object System.Collections.Generic.List[string]
  $inF = $false
  foreach ($ln in ($findText -split "`r?`n")) {
    if ($ln -match '^== STATE FINDINGS') { $inF = $true; continue }
    if (-not $inF) { continue }
    if ($ln -match '^\s+(\[[A-Za-z0-9_-]+\].*)$') {
      $f = $Matches[1].TrimEnd()
      # stable across the close commit (T66.1 step 5)
      if ($ClosingId -and $f -ceq "[dev] $ClosingId is done but no commit mentions it - missed checkpoint") { continue }
      $f = [regex]::Replace($f, '\(HEAD [0-9a-f]+\)', '(HEAD)')
      $f = [regex]::Replace($f, '\b\d+ unit\(s\) have closed since', 'unit(s) have closed since')
      [void]$findings.Add($f)
    }
  }

  # --- GRADES: '**Current grade: B**' as close-unit and grade-trends read it ----------------------------
  $grades = @()
  $gd = Join-Path $proj "grades"
  if (Test-Path -LiteralPath $gd -PathType Container) {
    foreach ($gf in (Get-ChildItem -LiteralPath $gd -Filter "*_GRADE.md" -File)) {
      $gid = $gf.Name.Substring(0, $gf.Name.Length - "_GRADE.md".Length)
      $gtext = [System.IO.File]::ReadAllText($gf.FullName)
      $gm = [regex]::Match($gtext, '(?im)^\s*\**\s*Current grade:\s*\**\s*([A-F][+-]?)')
      $letter = "?"
      if ($gm.Success) { $letter = $gm.Groups[1].Value }
      $grades += [pscustomobject]@{ Key = (Get-NatKey $gid); Id = $gid; Grade = $letter }
    }
    $grades = @($grades | Sort-Object Key)
  }

  # --- RECENT CLOSES: git log subjects '<id>' / '<id>: <title>', newest first ---------------------------
  $titles = @{}
  foreach ($doc in @("TASKS.md", "STORIES.md")) {
    $dp = Join-Path (Join-Path $proj "docs") $doc
    if (-not (Test-Path -LiteralPath $dp)) { continue }
    foreach ($ln in ([System.IO.File]::ReadAllText($dp) -split "`r?`n")) {
      $tm = [regex]::Match($ln, '^###\s*(?:\[[ x]\]\s*)?(?:Story\s+)?([A-Za-z0-9._-]+?)\s*[:-]\s+(.*)$')
      if ($tm.Success -and -not $titles.ContainsKey($tm.Groups[1].Value)) {
        $t = $tm.Groups[2].Value
        $t = [regex]::Replace($t, '<!--.*?-->', '')
        $t = [regex]::Replace($t, '\s*\(Story\s+[A-Za-z0-9._-]+\)\s*$', '')
        $titles[$tm.Groups[1].Value] = $t.Trim()
      }
    }
  }
  $commits = @()
  if ((Get-Command git -ErrorAction SilentlyContinue) -and (Test-Path -LiteralPath (Join-Path $proj ".git"))) {
    Push-Location $proj
    try {
      $raw = @(& git log -n 400 "--format=%h%x09%cs%x09%s" 2>$null)
      foreach ($l in $raw) {
        $parts = ([string]$l).Split([char]9, 3)
        if ($parts.Count -lt 3) { continue }
        $sm = [regex]::Match($parts[2], '^([TS][0-9]+(?:\.[0-9]+)?)(?::\s*(.*))?$')
        if (-not $sm.Success) { continue }
        $commits += [pscustomobject]@{ Hash = $parts[0]; Date = $parts[1]; Id = $sm.Groups[1].Value; Rest = $sm.Groups[2].Value }
      }
    } finally { Pop-Location }
  }
  $closes = New-Object System.Collections.Generic.List[object]
  $skip = 0
  # A -ClosingId that is already in the history (a re-run of a closed unit, even an older one) adds nothing: the page is the one of the newest close.
  $closingKnown = [bool]($ClosingId -and @($commits | Where-Object { $_.Id -ceq $ClosingId }).Count -gt 0)
  if ($ClosingId -and -not $closingKnown) {
    [void]$closes.Add([pscustomobject]@{ Id = $ClosingId; Hash = ""; Date = ""; Rest = "" })
  } elseif ($commits.Count -gt 0) {
    [void]$closes.Add([pscustomobject]@{ Id = $commits[0].Id; Hash = ""; Date = ""; Rest = $commits[0].Rest })
    $skip = 1
  }
  for ($i = $skip; $i -lt $commits.Count -and $closes.Count -lt 10; $i++) { [void]$closes.Add($commits[$i]) }

  # --- NARRATIVE: docs\STATUS.md, every section but the Snapshot, verbatim ---------------------------------
  $narr = New-Object System.Collections.Generic.List[object]
  $sp = Join-Path (Join-Path $proj "docs") "STATUS.md"
  if (Test-Path -LiteralPath $sp) {
    $cur = $null; $buf = $null
    foreach ($ln in ([System.IO.File]::ReadAllText($sp) -split "`r?`n")) {
      if ($ln -match '^## ') {
        if ($cur) { [void]$narr.Add([pscustomobject]@{ Head = $cur; Body = ($buf -join "`n").TrimEnd() }) }
        $cur = $ln; $buf = New-Object System.Collections.Generic.List[string]
        if ($ln -match '^##\s+Snapshot\s*$') { $cur = $null }
        continue
      }
      if ($cur) { [void]$buf.Add($ln) }
    }
    if ($cur) { [void]$narr.Add([pscustomobject]@{ Head = $cur; Body = ($buf -join "`n").TrimEnd() }) }
  }

  # --- PAGE -----------------------------------------------------------------------------------------------
  $h = New-Object System.Text.StringBuilder
  function Add-Line([string]$s) { [void]$h.Append($s).Append("`n") }
  Add-Line '<!DOCTYPE html>'
  Add-Line '<html lang="en">'
  Add-Line '<head>'
  Add-Line '<meta charset="utf-8">'
  Add-Line '<meta name="viewport" content="width=device-width, initial-scale=1">'
  Add-Line "<title>$(Esc $projName) - status</title>"
  Add-Line '<style>'
  Add-Line ':root { --bg: #fafaf7; --fg: #1f2328; --muted: #5b6470; --card: #ffffff; --line: #d8d8d0; --done: #1b7f3b; --in-progress: #1d5fbf; --blocked: #b3261e; --waiting: #8a5a00; --track: #e6e6df; }'
  Add-Line '@media (prefers-color-scheme: dark) {'
  Add-Line '  :root { --bg: #16181c; --fg: #e6e8eb; --muted: #9aa4b0; --card: #1f2227; --line: #343a42; --done: #5fcf80; --in-progress: #7db3ff; --blocked: #ff8a80; --waiting: #f2c04d; --track: #2c3138; }'
  Add-Line '}'
  Add-Line 'body { margin: 0; padding: 1.5rem; background: var(--bg); color: var(--fg); font: 15px/1.5 system-ui, "Segoe UI", sans-serif; }'
  Add-Line 'main { max-width: 60rem; margin: 0 auto; }'
  Add-Line 'h1 { font-size: 1.5rem; margin: 0 0 1rem; }'
  Add-Line 'h2 { font-size: 1.1rem; margin: 0 0 .5rem; }'
  Add-Line 'section { background: var(--card); border: 1px solid var(--line); border-radius: 6px; padding: .8rem 1rem; margin: 0 0 1rem; transition: border-color .2s ease; }'
  Add-Line 'section:hover { border-color: var(--muted); }'
  Add-Line 'ul { margin: 0; padding-left: 1.2rem; } li { margin: .2rem 0; }'
  Add-Line 'pre { white-space: pre-wrap; margin: 0 0 .8rem; font: 13px/1.45 ui-monospace, Consolas, monospace; }'
  Add-Line '.muted { color: var(--muted); }'
  Add-Line '.badge { display: inline-block; font-size: .72rem; font-weight: 700; letter-spacing: .03em; padding: 0 .45rem; border: 1px solid currentColor; border-radius: 3px; margin-right: .4rem; }'
  Add-Line '.done { color: var(--done); } .in-progress { color: var(--in-progress); } .blocked { color: var(--blocked); } .waiting-on-owner { color: var(--waiting); }'
  Add-Line '.bar { display: inline-block; width: 8rem; height: .6rem; background: var(--track); border-radius: 3px; vertical-align: middle; overflow: hidden; }'
  Add-Line '.bar > span { display: block; height: 100%; background: currentColor; animation: fill .8s ease-out; }'
  Add-Line '@keyframes fill { from { width: 0; } }'
  Add-Line '@media (prefers-reduced-motion: reduce) {'
  Add-Line '  *, *::before, *::after { animation: none !important; transition: none !important; }'
  Add-Line '}'
  Add-Line '</style>'
  Add-Line '</head>'
  Add-Line '<body>'
  Add-Line '<main>'
  Add-Line "<h1>$(Esc $projName) - project status</h1>"
  Add-Line '<p class="muted">Computed from the project files by dad dashboard; no clock is read. States: <span class="badge done">DONE</span><span class="badge in-progress">IN PROGRESS</span><span class="badge blocked">BLOCKED</span><span class="badge waiting-on-owner">WAITING ON THE OWNER</span></p>'

  # 1 design status
  $dcls = "in-progress"
  if ([string]$facts.designStatus -ceq "LOCKED") { $dcls = "done" }
  Add-Line '<section id="design"><h2>Design status</h2>'
  Add-Line "<p>$(Get-Badge $dcls) <span id=`"design-status`">$(Esc ([string]$facts.designStatus))</span> <span class=`"muted`">($(Esc ([string]$facts.design)))</span></p></section>"

  # 2 done / total
  Add-Line '<section id="totals"><h2>Stories and tasks</h2><ul>'
  Add-Line "<li>Stories: <span id=`"stories`">$([int]$facts.storiesDone)/$([int]$facts.storiesTotal)</span> done $(Get-Bar ([int]$facts.storiesDone) ([int]$facts.storiesTotal) 'done')</li>"
  Add-Line "<li>Tasks: <span id=`"tasks`">$([int]$facts.tasksDone)/$([int]$facts.tasksTotal)</span> done $(Get-Bar ([int]$facts.tasksDone) ([int]$facts.tasksTotal) 'done')</li>"
  Add-Line '</ul></section>'

  # 3 next unit
  Add-Line '<section id="next"><h2>Next unit</h2>'
  Add-Line "<p id=`"next-unit`">$(Esc ([string]$facts.nextTask))</p></section>"

  # 4 open stories
  Add-Line '<section id="open-stories"><h2>Open stories</h2>'
  $os = @($facts.openStories)
  if ($os.Count -eq 0) { Add-Line '<p class="muted">none</p>' } else {
    Add-Line '<ul>'
    foreach ($s in $os) {
      $open = [int]$s.tasksTotal - [int]$s.tasksDone
      $cls = "in-progress"
      if ($s.waitingOnOwner) { $cls = "waiting-on-owner" }
      elseif ($open -gt 0 -and [int]$s.tasksBlocked -ge $open) { $cls = "blocked" }
      $ttl = ""
      if ($titles.ContainsKey([string]$s.id)) { $ttl = " " + (Esc $titles[[string]$s.id]) }
      Add-Line "<li>$(Get-Badge $cls) <strong>$(Esc ([string]$s.id))</strong>$ttl $(Get-Bar ([int]$s.tasksDone) ([int]$s.tasksTotal) $cls)</li>"
    }
    Add-Line '</ul>'
  }
  Add-Line '</section>'

  # 5 grades
  Add-Line '<section id="grades"><h2>Grades</h2>'
  if ($grades.Count -eq 0) { Add-Line '<p class="muted">no grade cards</p>' } else {
    Add-Line '<ul>'
    foreach ($g in $grades) { Add-Line "<li><strong>$(Esc $g.Id)</strong>: $(Esc $g.Grade)</li>" }
    Add-Line '</ul>'
  }
  Add-Line '</section>'

  # 6 blockers and human gates
  Add-Line '<section id="blockers"><h2>Blockers and human gates</h2>'
  $bl = @($facts.blockedTasks); $hg = @($facts.humanGateTasks)
  if ($bl.Count -eq 0 -and $hg.Count -eq 0) { Add-Line '<p class="muted">none</p>' } else {
    Add-Line '<ul>'
    foreach ($b in $bl) { Add-Line "<li>$(Get-Badge 'blocked') $(Esc ([string]$b))</li>" }
    foreach ($g in $hg) { Add-Line "<li>$(Get-Badge 'waiting-on-owner') $(Esc ([string]$g))</li>" }
    Add-Line '</ul>'
  }
  Add-Line '</section>'

  # 7 recent closes
  Add-Line '<section id="closes"><h2>Recent closes</h2>'
  if ($closes.Count -eq 0) { Add-Line '<p class="muted">no close commits</p>' } else {
    Add-Line '<ul>'
    $first = $true
    foreach ($c in $closes) {
      $ttl = ""
      if ($titles.ContainsKey([string]$c.Id)) { $ttl = [string]$titles[[string]$c.Id] } elseif ($c.Rest) { $ttl = [string]$c.Rest }
      $line = "<li>$(Get-Badge 'done') <strong>$(Esc ([string]$c.Id))</strong> $(Esc $ttl)"
      if ($first) { $line += " <span class=`"muted`">(the close this page belongs to)</span>" }
      else { $line += " <span class=`"muted`">$(Esc ([string]$c.Hash)) $(Esc ([string]$c.Date))</span>" }
      Add-Line ($line + "</li>")
      $first = $false
    }
    Add-Line '</ul>'
  }
  Add-Line '</section>'

  # 8 findings
  Add-Line '<section id="findings"><h2>Findings</h2>'
  if ($findings.Count -eq 0) { Add-Line '<p class="muted">none</p>' } else {
    Add-Line '<ul>'
    foreach ($f in $findings) { Add-Line "<li>$(Esc $f)</li>" }
    Add-Line '</ul>'
  }
  Add-Line '</section>'

  # 9 composed narrative
  Add-Line '<section id="narrative"><h2>Narrative (composed, not computed)</h2>'
  Add-Line '<p class="muted">Shown verbatim from docs/STATUS.md. A model wrote it; no figure above is taken from it.</p>'
  if ($narr.Count -eq 0) { Add-Line '<p class="muted">docs/STATUS.md has no narrative sections (or no STATUS.md).</p>' }
  foreach ($n in $narr) {
    Add-Line "<h3>$(Esc ($n.Head -replace '^##\s*', ''))</h3>"
    Add-Line "<pre>$(Esc $n.Body)</pre>"
  }
  Add-Line '</section>'
  Add-Line '</main>'
  Add-Line '</body>'
  Add-Line '</html>'

  $outDir = Join-Path $proj "_site"
  if (-not (Test-Path -LiteralPath $outDir)) { New-Item -ItemType Directory -Force $outDir | Out-Null }
  [System.IO.File]::WriteAllText((Join-Path $outDir "dash.html"), $h.ToString(), (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "[dashboard] wrote _site\dash.html"
  exit 0
} catch {
  Write-Host "[dashboard] FAILED: $($_.Exception.Message)"
  exit 1
}
