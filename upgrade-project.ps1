# upgrade-project.ps1 - retrofit an EXISTING DAD project to the current kit (deterministic, no model).
# The kit evolves; projects scaffolded earlier keep an old CLAUDE.md and miss new docs - and local models
# then improvise (root STATUS.md files, missed conventions). This closes that gap:
#   - docs\STATUS.md + docs\RECIPES.md created from templates if missing
#   - git init + .gitignore + baseline commit if the project has no repo
#   - CLAUDE.md: KIT-OWNED sections refreshed from the current template; YOUR sections preserved
#     (kit-owned: Modes / flow, Design doc(s), Proven recipes, Web / grounding, Hybrid (local co-processor),
#      Working agreement; preserved: Project name, Stack, Placeholder convention, Build / test, Human-in-loop,
#      anything custom)
#   - CLAUDE.md: '- Human-gate WIP limit: 10' added when the project has no such line (S50); a line that is
#     already there - a number, or 'off' to decline - is never changed
#   - rewritten files keep their existing line ending; fresh files follow .gitattributes eol, else LF (S27)
#
# Usage:  upgrade-project.ps1 [projectDir]     (default: current folder; safe to re-run)
# Refuses (exit 2, writes nothing) when the target is a DrDad kit checkout (install.ps1 + VERSION + global\commands\).

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
param(
  [string]$ProjectDir = ".",
  # T82.4 (R69 (c)): also add/refresh the OpenCode MCP entry in opencode.json. Off by default.
  [switch]$OpenCode
)
$ErrorActionPreference = "Stop"
$kit = $PSScriptRoot
$templates = Join-Path $kit "templates"
$proj = (Resolve-Path -LiteralPath $ProjectDir).Path

# S26: the kit repo is not a project. Retrofitting it repointed its .mcp.json at the repo build (undoing
# the deliberate "kit repo runs the INSTALLED copy" exception, so local-tools.exe file-locked bin\ and
# the build failed with MSB3026), restamped .dad-kit-version and rewrote CLAUDE.md - observed 2026-10-01.
# Refuse BEFORE any write, so "changes nothing" holds by construction. Key on the TARGET ($proj), never
# on $kit/$PSScriptRoot, so an installed copy run against a checkout is caught too. All three markers are
# required - one alone is too weak a signal for a user project. Exit 2 = refused (1 = no CLAUDE.md).
$isKit = (Test-Path -LiteralPath (Join-Path $proj "install.ps1") -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $proj "VERSION") -PathType Leaf) -and (Test-Path -LiteralPath (Join-Path $proj "global\commands") -PathType Container)
if ($isKit) {
  # Resolve-Path keeps a trailing '\' from a `kitA\` argument; trim it for the message only (drive root kept).
  $shown = $proj; if ($shown.Length -gt 3) { $shown = $shown.TrimEnd('\', '/') }
  Write-Host "$shown is a DrDad kit checkout, not a project - upgrade-project does not retrofit the kit; use install.cmd to deploy it" -ForegroundColor Yellow
  exit 2
}

# S27: line endings. Every file this script rewrites keeps its EXISTING ending (raw bytes - Get-Content
# strips endings); a fresh file (or one with no newline) follows the project's .gitattributes eol, else LF.
# Pinned subset: patterns '*', the exact file name, '*.<ext>'; eol=lf / eol=crlf; last applying line wins;
# directory patterns, '!' negation and macros are ignored.
function Get-ProjectEol([string]$Path) {
  if (Test-Path -LiteralPath $Path -PathType Leaf) {
    $raw = [System.IO.File]::ReadAllText($Path)
    if ($raw.Contains("`n")) {
      if ($raw.Contains("`r`n")) { return "`r`n" } else { return "`n" }
    }
  }
  $eol = "`n"
  $ga = Join-Path $proj ".gitattributes"
  if (Test-Path -LiteralPath $ga -PathType Leaf) {
    $name = Split-Path -Leaf $Path
    $ext = [System.IO.Path]::GetExtension($Path)
    foreach ($ln in ([System.IO.File]::ReadAllText($ga) -split "`r?`n")) {
      $l = $ln.Trim()
      if ($l -eq "" -or $l.StartsWith("#")) { continue }
      $tok = @($l -split '\s+')
      $pat = $tok[0]
      $applies = ($pat -eq "*") -or ($pat -eq $name) -or ($ext -ne "" -and $pat -eq ("*" + $ext))
      if (-not $applies) { continue }
      for ($i = 1; $i -lt $tok.Count; $i++) {
        if ($tok[$i] -eq "eol=lf") { $eol = "`n" }
        elseif ($tok[$i] -eq "eol=crlf") { $eol = "`r`n" }
      }
    }
  }
  return $eol
}
function ConvertTo-Eol([string]$Text, [string]$Eol) {
  $t = $Text -replace "`r?`n", "`n"
  if ($Eol -eq "`n") { return $t }
  return ($t -replace "`n", "`r`n")
}

if (-not (Test-Path (Join-Path $proj "CLAUDE.md"))) {
  Write-Host "No CLAUDE.md in $proj - not a DAD project (run new-project.ps1 to scaffold)." -ForegroundColor Yellow
  exit 1
}
$kitVer = if (Test-Path (Join-Path $kit "VERSION")) { (Get-Content (Join-Path $kit "VERSION") -Raw).Trim() } else { "unknown" }
$stampFile = Join-Path $proj ".dad-kit-version"
# Pre-0.11.0 the kit had a different name and the marker files were named for it (DAD-RENAME-OK).
# Migrate rather than orphan:
# an unmigrated project reads as "never scaffolded by this kit" to dad-doctor and the stop guard.
$legacyStamp = Join-Path $proj ".ad-kit-version"
if ((Test-Path $legacyStamp) -and -not (Test-Path $stampFile)) {
  Move-Item $legacyStamp $stampFile -Force
  Write-Host "  migrated .ad-kit-version -> .dad-kit-version (pre-rename marker)" -ForegroundColor Yellow
}
$legacyVerified = Join-Path $proj ".claude\.ad-verified"
if ((Test-Path $legacyVerified) -and -not (Test-Path (Join-Path $proj ".claude\.dad-verified"))) {
  Move-Item $legacyVerified (Join-Path $proj ".claude\.dad-verified") -Force
}
$was = if (Test-Path $stampFile) { (Get-Content $stampFile -Raw).Trim() } else { "pre-0.9.0 (unstamped)" }
Write-Host "Upgrading DAD project at $proj" -ForegroundColor Cyan
Write-Host "  project was built with kit $was -> upgrading to $kitVer" -ForegroundColor Cyan
New-Item -ItemType Directory -Force (Join-Path $proj "docs") | Out-Null

# --- 1a) Migrate the old name: docs\COMMANDS.md was renamed to RECIPES.md (it clashed conceptually with
#         the kit's slash COMMANDS). Preserve the project's accumulated entries.
$oldRecipes = Join-Path $proj "docs\COMMANDS.md"
$newRecipes = Join-Path $proj "docs\RECIPES.md"
if ((Test-Path $oldRecipes) -and -not (Test-Path $newRecipes)) {
  Move-Item $oldRecipes $newRecipes
  $t = [System.IO.File]::ReadAllText($newRecipes).Replace('COMMANDS.md', 'RECIPES.md')
  [System.IO.File]::WriteAllText($newRecipes, $t, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "  migrated docs\COMMANDS.md -> docs\RECIPES.md (entries preserved)" -ForegroundColor Green
}

# --- 0b) Repoint .mcp.json at THIS kit ---------------------------------------------------------
# install.ps1 only rewrites the .mcp.json files inside the kit folder; nothing rewrote a PROJECT's.
# So moving or renaming the kit left every existing project launching local-tools.exe from a path that
# may no longer exist - silently, because a dead MCP server just means no search_datasheets. Observed
# after the rename: a project still pointed at the old kit folder while the kit had moved. DAD-RENAME-OK
# Parse/serialize, never string-replace: JSON doubles backslashes.
# 0.60.0: the repoint now writes the PORTABLE form instead of this machine's absolute path. .mcp.json is
# committed, so "D:\Tools\...\local-tools.exe" and "D:\projects\<name>\docs" were wrong on every other
# machine and went stale on every kit move - which is the bug this block was written to repair, one
# project at a time. ${DAD_HOME} (expanded by Claude Code; set by install.cmd) follows the kit wherever it
# is installed. LOCALTOOLS_DOCS_DIR becomes "docs" ONLY when it pointed at this project's own docs folder;
# a deliberate external or multi-root corpus is left exactly as written.
. (Join-Path $kit "docs-dir.ps1")
$mcpPath = Join-Path $proj ".mcp.json"
if (Test-Path $mcpPath) {
  try {
    $j = Get-Content $mcpPath -Raw | ConvertFrom-Json
    $changed = $false
    $portableExe = Get-DadPortableExe
    $cur = $j.mcpServers.'local-tools'.command
    if ($cur -ne $portableExe) {
      $j.mcpServers.'local-tools'.command = $portableExe
      $changed = $true
      Write-Host "  .mcp.json: server command made portable (`${DAD_HOME}\local-tools\...)" -ForegroundColor Green
      Write-Host "    was: $cur" -ForegroundColor DarkGray
    }
    $curDocs = [string]$j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR
    if ($curDocs -and $curDocs -ne "docs" -and $curDocs -notmatch ';' -and [System.IO.Path]::IsPathRooted($curDocs)) {
      $own = (Join-Path $proj "docs").TrimEnd('\', '/')
      # The same folder under an OLD absolute location counts too: a moved or cloned project still carries
      # the previous machine's path, which no longer exists here - and "<anything>\docs" that is missing
      # can only have meant this project's docs.
      # (0.61.0, from the S38 grade card: "missing and named docs" alone also matched a deliberate external
      # corpus on a share that happens to be offline. It must ALSO sit in a folder with this project's name;
      # anything else is left alone and named, for the owner to decide.)
      $curTrim = $curDocs.TrimEnd('\', '/')
      $missingDocs = (-not (Test-Path -LiteralPath $curDocs)) -and ((Split-Path -Leaf $curTrim) -ieq "docs")
      $sameProjectName = $missingDocs -and ((Split-Path -Leaf (Split-Path -Parent $curTrim)) -ieq (Split-Path -Leaf $proj.TrimEnd('\', '/')))
      $isOwn = ($curTrim -ieq $own) -or $sameProjectName
      if ($missingDocs -and -not $sameProjectName) {
        Write-Host "  .mcp.json: LOCALTOOLS_DOCS_DIR is '$curDocs', which does not exist here. NOT changed (it may be a share that is" -ForegroundColor Yellow
        Write-Host "             offline). If it meant this project's own docs folder, set it to: docs" -ForegroundColor Yellow
      }
      if ($isOwn) {
        $j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR = "docs"
        $changed = $true
        Write-Host "  .mcp.json: LOCALTOOLS_DOCS_DIR made relative (docs)" -ForegroundColor Green
        Write-Host "    was: $curDocs" -ForegroundColor DarkGray
      }
    }
    if ($changed) {
      $mEol = Get-ProjectEol $mcpPath
      [System.IO.File]::WriteAllText($mcpPath, (ConvertTo-Eol ($j | ConvertTo-Json -Depth 10) $mEol), (New-Object System.Text.UTF8Encoding($false)))
    }
    if (-not (Expand-DadHome $portableExe)) {
      Write-Host "  NOTE: DAD_HOME is not set - .mcp.json finds the kit through it. Run the kit's install.cmd once, then restart the editor." -ForegroundColor Yellow
    }
  } catch { Write-Host "  could not repoint .mcp.json: $($_.Exception.Message)" -ForegroundColor Yellow }
}

# --- 0b2) OpenCode's MCP entry (T82.4, R69 (c), C15 (b)/(c)) - ONLY with -OpenCode ----------------
# opencode.json may be the user's own file (providers, agents...): it is NEVER overwritten. A missing file is
# written from the template; an existing one gets only mcp.servers.local-tools added (or its command
# refreshed to the {env:DAD_HOME} form) and every other key kept. A file that does not parse is
# left untouched and named. Nothing is written when the entry is already current.
if ($OpenCode) {
  $ocPath = Join-Path $proj "opencode.json"
  try {
    $ocTpl = Get-DadOpenCodeRoot (Join-Path $templates "_common\opencode.json")
    if (-not (Test-Path -LiteralPath $ocPath -PathType Leaf)) {
      $ocEol = Get-ProjectEol $ocPath
      [System.IO.File]::WriteAllText($ocPath, (ConvertTo-Eol (($ocTpl | ConvertTo-Json -Depth 10) + "`n") $ocEol), (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "  added opencode.json (OpenCode MCP entry for local-tools, no machine path; commit it)" -ForegroundColor Green
    } else {
      $ocCur = [System.IO.File]::ReadAllText($ocPath).TrimStart([char]0xFEFF) | ConvertFrom-Json
      if (Merge-DadOpenCodeEntry $ocCur $ocTpl) {
        $ocEol = Get-ProjectEol $ocPath
        [System.IO.File]::WriteAllText($ocPath, (ConvertTo-Eol (($ocCur | ConvertTo-Json -Depth 100) + "`n") $ocEol), (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "  opencode.json: mcp.servers.local-tools added/refreshed (every other key kept)" -ForegroundColor Green
      }
    }
  } catch { Write-Host "  could not write opencode.json: $($_.Exception.Message) - left as it was" -ForegroundColor Yellow }
}

# --- 0c) The API surface is a build product, not a document (0.60.0) ---------------------------
# It used to be generated into docs\API-SURFACE.md, where it was committed on every close and chunked into
# the search index. Move a generated copy to .claude\ (gitignored) and untrack it; the deletion is staged
# for the project's next commit. A hand-written file of that name is left alone.
try {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "api-surface.ps1") -ProjectDir $proj -Migrate -Quiet | Out-Null
  if ($LASTEXITCODE -eq 0) { Write-Host "  moved docs\API-SURFACE.md -> .claude\API-SURFACE.md (out of docs\ and out of git; reindex to drop it from search)" -ForegroundColor Green }
} catch { Write-Host "  could not move docs\API-SURFACE.md: $($_.Exception.Message)" -ForegroundColor Yellow }

# --- 0d) The gate log exists from now on (0.60.0) - same reason as in new-project.ps1 ----------
if (-not (Test-Path -LiteralPath (Join-Path $proj "grades\gates-log.jsonl"))) {
  try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-gates-log.ps1") -ProjectDir $proj -Gate "gates-log" -Decision "allow" -Reason "project upgraded to kit $kitVer (log created by upgrade-project)" 2>$null | Out-Null
    if (Test-Path -LiteralPath (Join-Path $proj "grades\gates-log.jsonl")) { Write-Host "  added grades\gates-log.jsonl (the gate-decision log; commit it)" -ForegroundColor Green }
  } catch { }
}

# --- 0e) Turn the [e2e] rule on WITHOUT blocking work already under way (0.61.0, issue 9) -------
# grades\e2e-exempt.txt existing is the switch. On first upgrade it is written with every story that is
# DONE or already has a ticked task: those were planned before the rule and are never held to it. Stories
# not yet started must get their one [e2e] task from /taskmap before their last task can close.
$e2eFile = Join-Path $proj "grades\e2e-exempt.txt"
if (-not (Test-Path -LiteralPath $e2eFile)) {
  try {
    $udocs = Resolve-DocsDir $proj -Quiet
    $started = New-Object System.Collections.Generic.List[string]
    $uStories = Join-Path $udocs "STORIES.md"; $uTasks = Join-Path $udocs "TASKS.md"
    if (Test-Path -LiteralPath $uStories) {
      foreach ($ln in [System.IO.File]::ReadAllLines($uStories)) {
        if ($ln -match '^#{1,6}\s' -and $ln -match '<!--\s*Status:\s*DONE\b' -and $ln -match '\b(S\d+[A-Za-z0-9._-]*)\b') { if (-not $started.Contains($Matches[1])) { $started.Add($Matches[1]) } }
      }
    }
    if (Test-Path -LiteralPath $uTasks) {
      foreach ($ln in [System.IO.File]::ReadAllLines($uTasks)) {
        if ($ln -match '^###\s*\[x\]' -and $ln -match '\(Story\s+([A-Za-z0-9._-]+)\)') { if (-not $started.Contains($Matches[1])) { $started.Add($Matches[1]) } }
      }
    }
    New-Item -ItemType Directory -Force (Join-Path $proj "grades") | Out-Null
    $e2eEol = Get-ProjectEol $e2eFile
    $body = "# Stories EXEMPT from the 'one [e2e] task per story' rule, one id per line. Human-owned: an agent never adds a line.`n" +
            "# Written by upgrade-project (kit $kitVer): stories that were DONE or already under way when the rule arrived.`n" +
            $(if ($started.Count) { ($started -join "`n") + "`n" } else { "" })
    [System.IO.File]::WriteAllText($e2eFile, (ConvertTo-Eol $body $e2eEol), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  added grades\e2e-exempt.txt ($($started.Count) stor(y/ies) already under way are exempt; the rest need one [e2e] task - run /taskmap)" -ForegroundColor Green
  } catch { Write-Host "  could not write grades\e2e-exempt.txt: $($_.Exception.Message)" -ForegroundColor Yellow }
}
# grades\spend-prices.json (C14 (e), S85): added only when absent; an owner-filled table is never touched.
$spendPrices = Join-Path $proj "grades\spend-prices.json"
if (-not (Test-Path -LiteralPath $spendPrices)) {
  try {
    $spendTpl = Join-Path $kit "templates\spend-prices.json"
    if (Test-Path -LiteralPath $spendTpl) {
      New-Item -ItemType Directory -Force (Join-Path $proj "grades") | Out-Null
      [System.IO.File]::WriteAllBytes($spendPrices, [System.IO.File]::ReadAllBytes($spendTpl))
      Write-Host "  added grades\spend-prices.json (every price null - fill it for a cost estimate; commit it)" -ForegroundColor Green
    }
  } catch { Write-Host "  could not write grades\spend-prices.json: $($_.Exception.Message)" -ForegroundColor Yellow }
}
# --- 0f) SOURCES.md gets the `tiered` column (0.61.0, issue 17) ---------------------------------
# From now on only `dad source-tier` (the human, at a console) sets a tier, and it stamps "human <date>"
# in this column. Tiers already in the ledger were set before that existed, by nobody-knows-who: they are
# marked `legacy` - a WARN, never a FAIL - so the upgrade breaks nothing. `unknown` rows stay empty.
$srcLedger = Join-Path $proj "docs\SOURCES.md"
if (Test-Path -LiteralPath $srcLedger) {
  try {
    $sRaw = [System.IO.File]::ReadAllText($srcLedger)
    if ($sRaw -match '(?m)^\s*\|\s*id\s*\|' -and $sRaw -notmatch '(?m)^\s*\|\s*id\s*\|.*\|\s*tiered\s*\|') {
      $sEol = if ($sRaw.Contains("`r`n")) { "`r`n" } else { "`n" }
      $sLines = @($sRaw -split "`r?`n"); $marked = 0
      for ($i = 0; $i -lt $sLines.Count; $i++) {
        $ln = $sLines[$i]
        if ($ln -match '^\s*\|\s*id\s*\|') {
          $sLines[$i] = $ln.TrimEnd().TrimEnd('|').TrimEnd() + " | tiered |"
          if ($i + 1 -lt $sLines.Count -and $sLines[$i + 1] -match '^\s*\|[\s:|-]+\|\s*$') { $sLines[$i + 1] = $sLines[$i + 1].TrimEnd().TrimEnd('|').TrimEnd() + "|------------|" }
        } elseif ($ln -match '^\s*\|\s*S\d+\s*\|') {
          $cells = New-Object System.Collections.Generic.List[string]
          foreach ($x in (($ln.Trim().Trim('|') -split '\|') | ForEach-Object { $_.Trim() })) { $cells.Add($x) }
          while ($cells.Count -lt 6) { $cells.Add("") }
          if ($cells.Count -lt 7) {
            $isSet = ($cells[1] -match '^(primary|secondary)$')
            $cells.Add($(if ($isSet) { "legacy" } else { "" }))
            if ($isSet) { $marked++ }
            $sLines[$i] = "| " + ($cells -join " | ") + " |"
          }
        }
      }
      [System.IO.File]::WriteAllText($srcLedger, ($sLines -join $sEol), (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "  docs\SOURCES.md: added the 'tiered' column ($marked existing tier(s) marked 'legacy'; confirm them with: dad source-tier -List)" -ForegroundColor Green
    }
  } catch { Write-Host "  could not add the 'tiered' column to docs\SOURCES.md: $($_.Exception.Message)" -ForegroundColor Yellow }
}
# --- 1) Missing docs from templates (never overwrite existing) ---
foreach ($doc in @("STATUS.md","RECIPES.md","SOURCES.md","DATASETS.md","STYLE.md","UI-TOOLING.md")) {
  $dst = Join-Path $proj "docs\$doc"
  if (-not (Test-Path $dst)) {
    Copy-Item (Join-Path $templates "_common\docs\$doc") $dst
    Write-Host "  added docs\$doc" -ForegroundColor Green
  }
}
New-Item -ItemType Directory -Force (Join-Path $proj "docs\sources") | Out-Null
# The prompt /site reads (T75.4, S75 AC4): added when missing; project-owned once copied, never compared or refreshed.
$sitePrompt = Join-Path $proj "site\PROMPT.md"
if (-not (Test-Path -LiteralPath $sitePrompt)) {
  New-Item -ItemType Directory -Force (Join-Path $proj "site") | Out-Null
  Copy-Item (Join-Path $templates "_common\site\PROMPT.md") $sitePrompt
  Write-Host "  added site\PROMPT.md" -ForegroundColor Green
}

# --- 2) Git safety net (same as scaffold) ---
if (Get-Command git -ErrorAction SilentlyContinue) {
  $gi = Join-Path $proj ".gitignore"
  # The .gitignore writes follow the S27 rule (existing ending kept; fresh -> .gitattributes eol, else LF).
  # An append onto an unterminated last line starts with one $gEol (T27.5).
  $gEol = Get-ProjectEol $gi
  function Get-GitignoreLead([string]$Path, [string]$Eol) { $raw = [System.IO.File]::ReadAllText($Path); if ($raw.Length -gt 0 -and $raw[$raw.Length - 1] -ne [char]10) { return $Eol }; return "" }
  $secretIgnores = @(".env",".env.*","!.env.example","*.pem","*.pfx","*.key","secrets/","appsettings.*.local.json","*.binlog","_tmp/")
  # `nul` is what a bash `2>nul` leaves behind - a reserved Windows device name, awkward to delete and
  # poisonous in a repo other Windows machines clone. Never commit one.
  $noiseIgnores2 = @("nul","NUL")
  # .claude/ holds agent worktrees - one project showed 247 of them as "changed". Never source.
  $noiseIgnores  = @(".claude/")
  if (-not (Test-Path $gi)) {
    $ignore = ConvertTo-Eol (((@("bin/","obj/","docs/.index/",".tmp/","__pycache__/","node_modules/","*.user",".claude/") + $secretIgnores + $noiseIgnores2) -join "`n") + "`n") $gEol
    [System.IO.File]::WriteAllText($gi, $ignore, (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  added .gitignore" -ForegroundColor Green
  } else {
    # Append only the secret-bearing entries that are missing (never rewrite the user's file).
    $cur = Get-Content $gi -Encoding UTF8
    $missing = ($secretIgnores + $noiseIgnores + $noiseIgnores2) | Where-Object { $cur -notcontains $_ }
    if ($missing) {
      $lead = Get-GitignoreLead $gi $gEol
      [System.IO.File]::AppendAllText($gi, ($lead + (ConvertTo-Eol (($missing -join "`n") + "`n") $gEol)), (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "  .gitignore: added $($missing.Count) secret-file pattern(s)" -ForegroundColor Green
    }
    if ($cur -notcontains "bin/") {
      $lead = Get-GitignoreLead $gi $gEol
      [System.IO.File]::AppendAllText($gi, ($lead + (ConvertTo-Eol "bin/`nobj/`ndocs/.index/`n" $gEol)), (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "  .gitignore: added build-output patterns" -ForegroundColor Green
    }
  }
  # A .gitignore does NOT untrack files already in the index - build output committed before the upgrade
  # keeps showing up in every diff (and in close-unit's commits). Untrack it now; files stay on disk.
  if (Test-Path (Join-Path $proj ".git")) {
    Push-Location $proj
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try {
      $tracked = @(git ls-files | Where-Object { $_ -match '(^|/)(bin|obj)/' -or $_ -match '^docs/\.index/' })
      if ($tracked.Count -gt 0) {
        git rm -r --cached --quiet -- $tracked 2>$null | Out-Null
        Write-Host "  git: untracked $($tracked.Count) build-output/index file(s) (still on disk)" -ForegroundColor Green
      }
    } catch { } finally { $ErrorActionPreference = $prevEap; Pop-Location }
  }
  if (-not (Test-Path (Join-Path $proj ".git"))) {
    # Same rule as new-project.ps1: never init AROUND existing repos, and never leave a .git with no HEAD.
    # A baseline-less repo looks version-controlled to every gate while guaranteeing nothing - the ratchet
    # has no baseline, recover-lost has nothing to diff, dad-guard sees every file as untracked forever.
    $embedded = @()
    try {
      $embedded = @(Get-ChildItem $proj -Directory -Force -ErrorAction SilentlyContinue |
                    Where-Object { Test-Path (Join-Path $_.FullName ".git") } |
                    Select-Object -First 5 -ExpandProperty Name)
    } catch { }
    if ($embedded.Count -gt 0) {
      Write-Host "  git: SKIPPED - this folder contains git repositories ($($embedded -join ', ')); a repo" -ForegroundColor Yellow
      Write-Host "       wrapped around them cannot produce a usable baseline." -ForegroundColor Yellow
    } else {
      Push-Location $proj
      $gitOk = $false
      try {
        git init -q
        git config core.autocrlf false   # see new-project.ps1: predictable endings, no CRLF notices
        git add -A
        git -c user.name="DrDad" -c user.email="drdad@local" commit -q -m "DrDad upgrade: baseline commit"
        $gitOk = [bool](git rev-parse --verify HEAD 2>$null)   # a commit must EXIST, not merely not-throw
        if ($gitOk) { Write-Host "  git: initialized + baseline commit" -ForegroundColor Green }
      } catch { Write-Host "  git init/commit failed" -ForegroundColor Yellow } finally { Pop-Location }
      if (-not $gitOk) {
        $dotGit = Join-Path $proj ".git"
        if (Test-Path $dotGit) {
          try { Remove-Item $dotGit -Recurse -Force; Write-Host "  git: removed the baseline-less repo it left behind" -ForegroundColor Yellow } catch { }
        }
        Write-Host "  git: continuing WITHOUT checkpoints" -ForegroundColor Yellow
      }
    }
  }
  & (Join-Path $kit "install-hooks.ps1") -ProjectDir $proj
} else { Write-Host "  git not found - skipped safety net" -ForegroundColor Yellow }

# --- 3) CLAUDE.md section refresh (kit-owned sections from the template; yours preserved) ---
# Sections are blocks starting at a '## ' header. Kit-owned blocks are matched by header PREFIX so older
# header wordings still match (e.g. '## Modes (forge / proto / spec)' -> '## Modes').
$kitPrefixes = @("## Modes", "## Design doc", "## Proven recipes", "## Secrets", "## Web / grounding", "## Hybrid", "## Working agreement")

function Split-Sections([string[]]$lines) {
  $sections = @(); $current = New-Object System.Collections.Generic.List[string]; $header = ""
  foreach ($ln in $lines) {
    if ($ln -match '^## ') {
      $sections += ,@($header, $current.ToArray()); $current = New-Object System.Collections.Generic.List[string]; $header = $ln
    } else { $current.Add($ln) }
  }
  $sections += ,@($header, $current.ToArray())
  return ,$sections
}
function Get-KitPrefix([string]$header) {
  foreach ($p in $kitPrefixes) { if ($header -like "$p*") { return $p } }
  return $null
}
# Canonical emit (idempotent): trailing blank lines trimmed, exactly one blank line between sections.
function Add-Section($out, [string]$header, [string[]]$body) {
  $n = $body.Count
  while ($n -gt 0 -and $body[$n-1] -match '^\s*$') { $n-- }
  if ($header -ne "") { $out.Add($header) | Out-Null }
  for ($i = 0; $i -lt $n; $i++) { $out.Add($body[$i]) | Out-Null }
  $out.Add("") | Out-Null
}

$cmPath = Join-Path $proj "CLAUDE.md"
$cmEol = Get-ProjectEol $cmPath
$projSecs = Split-Sections (Get-Content $cmPath -Encoding UTF8)
$tmplSecs = Split-Sections (Get-Content (Join-Path $templates "generic\CLAUDE.md") -Encoding UTF8)

# Resolve the design-doc token from what the project actually has.
$docName = if (Test-Path (Join-Path $proj "docs\TEDD.md")) { "TEDD.md" } else { "DESIGN.md" }

# Index the template's kit-owned blocks by prefix.
$tmplByPrefix = @{}
foreach ($s in $tmplSecs) { $p = Get-KitPrefix $s[0]; if ($p -and -not $tmplByPrefix.ContainsKey($p)) { $tmplByPrefix[$p] = $s } }

$out = New-Object System.Collections.Generic.List[string]
$discarded = New-Object System.Collections.Generic.List[object]
$discardedPath = $null
# T50.2 (owner decision 2026-12-03): the first WIP line a kit-section refresh discards, so the upgrade can put the
# project's OWN line (a number, or off) back under the human-in-loop heading instead of adding the default.
$wipDropped = $null
$wipLineRx = '(?i)^\s*(?:[-*+]\s*)?\*{0,2}Human-gate WIP limit\*{0,2}\s*:'
$seenPrefixes = @()
foreach ($s in $projSecs) {
  $p = Get-KitPrefix $s[0]
  if ($p -and $tmplByPrefix.ContainsKey($p)) {
    $t = $tmplByPrefix[$p]; $seenPrefixes += $p
    # S68 (R15 as amended): name every project-local line the refresh discards. The template set is what the
    # written text will hold (the same __DESIGN_DOC__ substitution as the write below); trimmed, case-sensitive.
    $tmplSet = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
    foreach ($tl in @($t[1])) {
      $tn = ([string]$tl -replace '__DESIGN_DOC__', "``docs/$docName``").Trim()
      if ($tn -ne "") { [void]$tmplSet.Add($tn) }
    }
    $dropped = New-Object System.Collections.Generic.List[string]
    foreach ($pl in @($s[1])) {
      $pn = ([string]$pl).Trim()
      if ($pn -ne "" -and -not $tmplSet.Contains($pn)) { $dropped.Add([string]$pl) }
    }
    if ($dropped.Count -gt 0) {
      $discarded.Add(@{ Header = $s[0]; Lines = $dropped.ToArray() })
      if (-not $wipDropped) {
        foreach ($wl in $dropped) { if ($wl -match $wipLineRx) { $wipDropped = @{ Header = $s[0]; Line = ([string]$wl).Trim() }; break } }
      }
      Write-Host "  WARN: CLAUDE.md '$($s[0])' held $($dropped.Count) line(s) the kit's section does not - the refresh discards them:" -ForegroundColor Yellow
      $shown = 0
      foreach ($dl in $dropped) {
        if ($shown -ge 5) { break }
        $dt = if ($dl.Length -gt 100) { $dl.Substring(0, 100) + "..." } else { $dl }
        Write-Host "        | $dt" -ForegroundColor Yellow
        $shown++
      }
      if ($dropped.Count -gt 5) { Write-Host "        ... and $($dropped.Count - 5) more" -ForegroundColor Yellow }
    }
    Add-Section $out $t[0] $t[1]
    Write-Host "  CLAUDE.md: refreshed '$($t[0])'" -ForegroundColor Green
  } else {
    Add-Section $out $s[0] $s[1]
  }
}
# Append kit-owned sections the project never had (in template order).
foreach ($s in $tmplSecs) {
  $p = Get-KitPrefix $s[0]
  if ($p -and $tmplByPrefix.ContainsKey($p) -and ($seenPrefixes -notcontains $p) -and $tmplByPrefix[$p][0] -eq $s[0]) {
    Add-Section $out $s[0] $s[1]
    $seenPrefixes += $p
    Write-Host "  CLAUDE.md: added '$($s[0])'" -ForegroundColor Green
  }
}

# S50 (the owner's decision of 2026-11-24; R15, R46a): a project with NO 'Human-gate WIP limit' line gets
# '- Human-gate WIP limit: 10'. Human-in-loop stays YOUR section: a line that is already there - a number,
# or a non-number such as 'off', the way to decline - is never changed, and nothing else in the section is
# touched. The line goes after the LAST list item of the human-in-loop section; a project with no such
# heading gets the template's heading and the line at the end of the file. It works on $out, so the one
# write below gives the line the file's own ending (S27), and a second run finds the line and adds nothing.
$wipDefault = 10
$wipLine = "- Human-gate WIP limit: $wipDefault"
# The heading by its START, as kit-owned headers are matched by prefix: any level, any case,
# 'Human-in-loop' / 'Human in the loop', whatever follows on the line.
$wipHeadRx = '(?i)^#{1,6}\s*Human[\s-]+in[\s-]+(?:the[\s-]+)?loop'
function Add-HumanGateLimit($lines, [string]$line, [string]$newHeading) {
  # Returns WHERE the line was put (text for the report), or $null when the project already has a line.
  # The bullet is optional here on purpose: 'Human-gate WIP limit: off' typed without the dash is still
  # the human's answer, and adding a second line under it would overrule that answer.
  foreach ($l in $lines) { if ($l -match '(?i)^\s*(?:[-*+]\s*)?\*{0,2}Human-gate WIP limit\*{0,2}\s*:') { return $null } }
  # Lines inside a fenced code block or a multi-line HTML comment are neither headings nor list items.
  $skip = New-Object bool[] $lines.Count
  $inFence = $false; $inComment = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    if ($inComment) { $skip[$i] = $true; if ($l -match '-->') { $inComment = $false } }
    elseif ($inFence) { $skip[$i] = $true; if ($l -match '^\s*(```|~~~)') { $inFence = $false } }
    elseif ($l -match '^\s*(```|~~~)') { $skip[$i] = $true; $inFence = $true }
    elseif ($l -match '<!--(?!.*-->)') { $skip[$i] = $true; $inComment = $true }
  }
  $headAt = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if (-not $skip[$i] -and $lines[$i] -match $wipHeadRx) { $headAt = $i; break } }
  if ($headAt -lt 0) {
    $n = $lines.Count
    while ($n -gt 0 -and $lines[$n-1] -match '^\s*$') { $n-- }
    if ($n -lt $lines.Count) { $lines.RemoveRange($n, $lines.Count - $n) }
    if ($n -gt 0) { $lines.Add("") }
    $lines.Add($newHeading); $lines.Add($line); $lines.Add("")
    return "at the end, under a new '$newHeading' heading"
  }
  $endAt = $lines.Count
  for ($i = $headAt + 1; $i -lt $lines.Count; $i++) { if (-not $skip[$i] -and $lines[$i] -match '^#{1,6}\s') { $endAt = $i; break } }
  $lastItem = -1
  for ($i = $headAt + 1; $i -lt $endAt; $i++) { if (-not $skip[$i] -and $lines[$i] -match '^\s*(?:[-*+]|\d+[.)])\s+\S') { $lastItem = $i } }
  if ($lastItem -ge 0) {
    # after the last item and the lines that continue it (a wrapped step), before a comment or a blank line
    $at = $lastItem + 1
    while ($at -lt $endAt -and -not $skip[$at] -and $lines[$at] -notmatch '^\s*$' -and $lines[$at] -notmatch '^\s*<!--') { $at++ }
  } else {
    # no list in the section: after its last line that is not blank (directly under the heading when empty)
    $at = $endAt
    while ($at -gt $headAt + 1 -and $lines[$at-1] -match '^\s*$') { $at-- }
  }
  $lines.Insert($at, $line)
  return "under '$($lines[$headAt].Trim())'"
}
$wipNewHeading = @($tmplSecs | ForEach-Object { $_[0] } | Where-Object { $_ -match $wipHeadRx }) | Select-Object -First 1
if (-not $wipNewHeading) { $wipNewHeading = "## Human-in-loop" }
# T50.2: a project WIP line the refresh just dropped from a kit-owned section is put back as it was (its number, or
# off) - never the default. It is still in the discard list above, so the WARN and the copy name it; the line
# ADDED here is never in that list.
$wipUse = $wipLine
if ($wipDropped) { $wipUse = $wipDropped.Line; if ($wipUse -notmatch '^[-*+]\s') { $wipUse = "- $wipUse" } }
$wipAddedWhere = Add-HumanGateLimit $out $wipUse $wipNewHeading

# S68: keep a full copy of what the refresh discards, BEFORE CLAUDE.md is rewritten. Never fatal.
if ($discarded.Count -gt 0) {
  try {
    $tmpDir = Join-Path $proj "_tmp"
    if (-not (Test-Path -LiteralPath $tmpDir)) { New-Item -ItemType Directory -Force $tmpDir -ErrorAction Stop | Out-Null }
    $dpath = Join-Path $tmpDir ("upgrade-discarded-" + (Get-Date -Format 'yyyyMMdd-HHmmss') + ".md")
    $copyLines = New-Object System.Collections.Generic.List[string]
    $copyLines.Add("# Lines discarded from CLAUDE.md by upgrade-project (kit $kitVer)"); $copyLines.Add("")
    foreach ($d in $discarded) {
      $copyLines.Add([string]$d.Header)
      foreach ($x in $d.Lines) { $copyLines.Add([string]$x) }
      $copyLines.Add("")
    }
    [System.IO.File]::WriteAllText($dpath, (($copyLines -join $cmEol) + $cmEol), (New-Object System.Text.UTF8Encoding($false)))
    $discardedPath = $dpath
    Write-Host "        copy of every discarded line: $dpath" -ForegroundColor Yellow
  } catch {
    Write-Host "  WARN: could not write the copy of the discarded lines ($($_.Exception.Message)) - the lines are quoted above" -ForegroundColor Yellow
  }
}

$text =((($out -join $cmEol) -replace '__DESIGN_DOC__', "``docs/$docName``")).TrimEnd() + $cmEol
[System.IO.File]::WriteAllText($cmPath, $text, (New-Object System.Text.UTF8Encoding($false)))

$stEol = Get-ProjectEol $stampFile
[System.IO.File]::WriteAllText($stampFile, "$kitVer$stEol", (New-Object System.Text.UTF8Encoding($false)))

# The security-review header is deliberately NOT injected here. Adding 'Security review: REQUIRED' to a
# project already mid-build would block its very next /build - a kit upgrade must not stop work that was
# running fine. Absent = WARN by design. But silence would mean an existing web app never gets gated at
# all, so name the one-line edit and let the human choose.
# Join-Path $proj, NOT a $docs variable - upgrade-project has no such variable (doc-stats does). Reaching
# for a name that exists in a NEIGHBOURING script is the third bug of this exact shape in this release;
# it never errors, it just silently evaluates to nothing and the check quietly passes.
$designPath = Join-Path $proj "docs\$docName"
$needsSecHeader = $false
if (Test-Path -LiteralPath $designPath) {
  $needsSecHeader = -not (Select-String -Path $designPath -Pattern '^\s*Security review:' -Quiet)
}

Write-Host ""
Write-Host "Done. Next:" -ForegroundColor Green
Write-Host "  1. Review CLAUDE.md (your Stack/Build/test sections were preserved; kit sections refreshed)."
Write-Host "  2. Reindex: run index_datasheets in a session (or reindex.cmd $proj\docs)."
Write-Host "  3. /audit status  - populate the new docs\STATUS.md dashboard."
# 0.60.0 (issue 12): Build / test is YOUR section, so the optional 'Fast test:' line is never injected.
$cmNow = [System.IO.File]::ReadAllText($cmPath)
if ($cmNow -match '(?m)^\s*-\s*\*{0,2}Test\*{0,2}\s*:' -and $cmNow -notmatch '(?m)^\s*-\s*\*{0,2}Fast test\*{0,2}\s*:') {
  Write-Host ""
  Write-Host "  OPTIONAL: close-unit can run a QUICK test subset on every TASK close (the full Test: still runs at" -ForegroundColor Yellow
  Write-Host "        story close). If the project has source-scan / static-guard tests, add under 'Build / test':" -ForegroundColor Yellow
  Write-Host "          - Fast test: ``<command that runs only those tests>``" -ForegroundColor Cyan
}
# S50: the human-gate WIP limit is no longer an OPTIONAL note - step 3 ADDED it when the project had no
# such line (Add-HumanGateLimit). Say what was added, why, and how to change or decline it. A project
# that already had a line (a number, or 'off') was left alone, and nothing is printed for it.
if ($wipAddedWhere -and $wipDropped) {
  Write-Host ""
  Write-Host "  MOVED in CLAUDE.md $wipAddedWhere (the project's own WIP line sat in kit-owned section '$($wipDropped.Header)' and was discarded there - see the WARN above):" -ForegroundColor Yellow
  Write-Host "          $wipUse" -ForegroundColor Cyan
  Write-Host "        Your value is kept as it was, not the default $wipDefault. Keep it under the human-in-loop heading: the refresh" -ForegroundColor Yellow
  Write-Host "        rewrites kit-owned sections. An upgrade never changes a line that is already there." -ForegroundColor Yellow
} elseif ($wipAddedWhere) {
  Write-Host ""
  Write-Host "  ADDED to CLAUDE.md $wipAddedWhere (the project had no human-gate WIP limit):" -ForegroundColor Yellow
  Write-Host "          $wipLine" -ForegroundColor Cyan
  Write-Host "        close-unit now refuses the FIRST task of a new story while more than $wipDefault stories wait only on a human" -ForegroundColor Yellow
  Write-Host "        task; 'dad doc-stats -HumanGates' lists the open gates. The number is yours to change - or write" -ForegroundColor Yellow
  Write-Host "        '- Human-gate WIP limit: off' to decline. An upgrade never changes a line that is already there." -ForegroundColor Yellow
}
if ($discarded.Count -gt 0) {
  Write-Host ""
  Write-Host "  NOTE: kit sections of CLAUDE.md are rewritten on every upgrade. Project rules belong under a heading the kit" -ForegroundColor Yellow
  Write-Host "        does not own (for example '## Project rules'). Lines the refresh discarded are quoted above" -ForegroundColor Yellow
  if ($discardedPath) {
    Write-Host "        and copied to $discardedPath; _tmp is swept at a story close once a file is an hour old," -ForegroundColor Yellow
    Write-Host "        so move the lines now." -ForegroundColor Yellow
  } else {
    Write-Host "        (the copy could not be written - move them from the quotes above)." -ForegroundColor Yellow
  }
}
if ($needsSecHeader) {
  Write-Host ""
  Write-Host "  NOTE: docs\$docName has no 'Security review:' header, so /build will WARN and continue." -ForegroundColor Yellow
  Write-Host "        If this project handles auth, user data, uploads or is internet-facing, add this line" -ForegroundColor Yellow
  Write-Host "        under 'Status:' to make /build gate on it (then run /design to satisfy it):" -ForegroundColor Yellow
  Write-Host "          Security review: REQUIRED" -ForegroundColor Cyan
  Write-Host "        Otherwise record the decision instead, so a later reader knows it was one:" -ForegroundColor Yellow
  Write-Host "          Security review: NOT-REQUIRED (local-only tool, no auth, never deployed)" -ForegroundColor Cyan
}
