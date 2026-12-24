# new-project.ps1 - deterministic, STACK-AGNOSTIC DrDad scaffolder (no local-model involved).
# Lays down the DAD structure: a generic CLAUDE.md + .mcp.json (wired) + docs/ + the design doc as DRAFT.
# The KIND (general vs experience) picks WHICH design doc is created. The STACK is decided FIRST inside
# /design (step 2) - scaffold stays stack-agnostic so the choice is made with the requirements in view.
#
# Usage:
#   new-project.ps1 general                 (general software -> docs\DESIGN.md, into the CURRENT folder)
#   new-project.ps1 experience              (interactive/game/XR/sim -> docs\TEDD.md)
#   new-project.ps1 general C:\src\MyApp    (scaffold into a named folder)

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
param(
  [string]$Kind = "",
  [string]$ProjectDir = ".",
  # T82.4 (R69 (c)): also write opencode.json - the project's OpenCode MCP entry for local-tools. Off by default.
  [switch]$OpenCode
)
$ErrorActionPreference = "Stop"
$kit = $PSScriptRoot
$templates = Join-Path $kit "templates"

$kinds = @{
  "general"    = "DESIGN.md"
  "experience" = "TEDD.md"
}

if (-not $kinds.ContainsKey($Kind)) {
  Write-Host "Specify the project KIND so the right design doc is created:" -ForegroundColor Yellow
  Write-Host "  general     -> docs\DESIGN.md  (general software project)"
  Write-Host "  experience  -> docs\TEDD.md    (interactive / game / XR / infographic / simulation)"
  Write-Host ""
  Write-Host "Usage: new-project.ps1 <general|experience> [projectDir]"
  exit 1
}
$docName = $kinds[$Kind]

if (-not (Test-Path $ProjectDir)) { New-Item -ItemType Directory -Force $ProjectDir | Out-Null }
$proj = (Resolve-Path -LiteralPath $ProjectDir).Path
Write-Host "Scaffolding a stack-agnostic DAD project ($Kind) at $proj" -ForegroundColor Cyan
New-Item -ItemType Directory -Force (Join-Path $proj "docs") | Out-Null

# Generic, stack-agnostic CLAUDE.md (build/test/stack get filled during /design's architecture step).
Copy-Item (Join-Path $templates "generic\CLAUDE.md") (Join-Path $proj "CLAUDE.md") -Force
# Record the chosen design doc path in CLAUDE.md (replace the __DESIGN_DOC__ token).
$cm = Join-Path $proj "CLAUDE.md"
$cmText = (Get-Content $cm -Raw -Encoding UTF8).Replace("__DESIGN_DOC__", "``docs/$docName``")
[System.IO.File]::WriteAllText($cm, $cmText, (New-Object System.Text.UTF8Encoding($false)))

# The design doc itself, created as Status: DRAFT from the matching template.
Copy-Item (Join-Path $templates "_common\docs\$docName") (Join-Path $proj "docs\$docName") -Force

# Provenance: record which kit version scaffolded this project, so dad-doctor can tell you when the project
# has fallen behind the kit (a stale project CLAUDE.md is what makes local models improvise).
$verFile = Join-Path $kit "VERSION"
if (Test-Path $verFile) {
  $kitVer = (Get-Content $verFile -Raw).Trim()
  [System.IO.File]::WriteAllText((Join-Path $proj ".dad-kit-version"), "$kitVer`r`n", (New-Object System.Text.UTF8Encoding($false)))
}

# Version and changelog stubs (T73.1, R63 rule 1): a scaffolded project has a version file and a changelog from
# its first commit. The scheme is NOT known yet, so 0.1.0 is only a starting value that /design replaces; no epic
# is created here. This is the PROJECT's version - .dad-kit-version above is the KIT's. Never overwrite one the
# folder already has (the README / ci.yml precedent below).
$projVerFile = Join-Path $proj "VERSION"
if (-not (Test-Path -LiteralPath $projVerFile)) {
  [System.IO.File]::WriteAllText($projVerFile, "0.1.0`r`n", (New-Object System.Text.UTF8Encoding($false)))
}
$projChangelog = Join-Path $proj "CHANGELOG.md"
if (-not (Test-Path -LiteralPath $projChangelog)) {
  [System.IO.File]::WriteAllText($projChangelog, "# Changelog`r`n`r`n## Unreleased`r`n", (New-Object System.Text.UTF8Encoding($false)))
}
# Proven-commands log (indexed; agents look up working shell syntax here and append new successes).
Copy-Item (Join-Path $templates "_common\docs\RECIPES.md") (Join-Path $proj "docs\RECIPES.md") -Force
# Status dashboard (indexed; done/next/blockers at a glance - close-unit writes its Snapshot through
# doc-stats, librarian-agent composes the narrative and the orchestrator applies it).
Copy-Item (Join-Path $templates "_common\docs\STATUS.md") (Join-Path $proj "docs\STATUS.md") -Force
# The research corpus: captured sources live here, their provenance in SOURCES.md. Both exist from the
# start so /research has somewhere to put things and source-stats has something to check.
Copy-Item (Join-Path $templates "_common\docs\SOURCES.md") (Join-Path $proj "docs\SOURCES.md") -Force
# The schema ledger for data the project charts - the counterpart to SOURCES.md. `dad data-stats`
# checks real files against it; a column that vanishes or a unit that changes is otherwise invisible.
Copy-Item (Join-Path $templates "_common\docs\DATASETS.md") (Join-Path $proj "docs\DATASETS.md") -Force
# The VISUAL contract: palette / type / tone / branding. Human-owned; /design fills it for a surface
# project. ux-agent reviews against it and doc-stats checks the palette is actually used - so "complete UI"
# has a defined target instead of being reinvented (or skipped) every run.
Copy-Item (Join-Path $templates "_common\docs\STYLE.md") (Join-Path $proj "docs\STYLE.md") -Force
# Optional UI tooling reference: the offline see->adjust loop + the external tools the kit does NOT install.
Copy-Item (Join-Path $templates "_common\docs\UI-TOOLING.md") (Join-Path $proj "docs\UI-TOOLING.md") -Force
New-Item -ItemType Directory -Force (Join-Path $proj "site") | Out-Null
# The prompt /site reads (T75.4, S75 AC4): project-owned once copied.
Copy-Item (Join-Path $templates "_common\site\PROMPT.md") (Join-Path $proj "site\PROMPT.md") -Force
New-Item -ItemType Directory -Force (Join-Path $proj "docs\sources") | Out-Null

# A minimal README and a CI workflow (T46.11): the project is verifiable somewhere other than one machine.
# Never overwrite one the folder already has. The workflow reads CLAUDE.md's Build/Test lines at run time, so
# /design filling them in is all it needs, and it fails (not passes) while they are still placeholders.
$readme = Join-Path $proj "README.md"
if (-not (Test-Path -LiteralPath $readme)) {
  $rt = (Get-Content (Join-Path $templates "_common\README.md") -Raw -Encoding UTF8).Replace("__PROJECT_NAME__", (Split-Path $proj -Leaf))
  [System.IO.File]::WriteAllText($readme, $rt, (New-Object System.Text.UTF8Encoding($false)))
}
$ciDir = Join-Path $proj ".github\workflows"
$ciFile = Join-Path $ciDir "ci.yml"
if (-not (Test-Path -LiteralPath $ciFile)) {
  New-Item -ItemType Directory -Force $ciDir | Out-Null
  Copy-Item (Join-Path $templates "_common\.github\workflows\ci.yml") $ciFile
}

# Shared MCP config (RAG over this project's docs).
Copy-Item (Join-Path $templates "_common\.mcp.json") (Join-Path $proj ".mcp.json") -Force
$mp = Join-Path $proj ".mcp.json"
$j = Get-Content $mp -Raw | ConvertFrom-Json
# PORTABLE paths (0.60.0): .mcp.json is COMMITTED, so an absolute kit path or project path in it is wrong on
# every other machine and after every move (one project carried D:\Tools\... and D:\projects\... in git).
# Claude Code expands ${VAR} in .mcp.json and install.cmd sets DAD_HOME for every shell, so the kit is named
# through it; the corpus is "docs", relative to the project root (docs-dir.ps1 and the server resolve it).
. (Join-Path $kit "docs-dir.ps1")
$j.mcpServers.'local-tools'.command = (Get-DadPortableExe)
$j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR = "docs"
if ($j.PSObject.Properties.Name -contains '_comment') {
  $j._comment = "Portable on purpose: DAD_HOME (set by the kit's install.cmd) locates the shared server exe, and LOCALTOOLS_DOCS_DIR is relative to this project root. Keep both free of absolute paths - this file is committed."
}
[System.IO.File]::WriteAllText($mp, ($j | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))

# OpenCode's MCP entry (T82.4, R69 (c), C15 (b)/(c)) - ONLY with -OpenCode. Same placeholder template -> same
# {env:DAD_HOME} form (OpenCode does not expand ${DAD_HOME}), committed like it (git add -A below), so no machine path lands in git.
if ($OpenCode) {
  $ocRoot = Get-DadOpenCodeRoot (Join-Path $templates "_common\opencode.json")
  [System.IO.File]::WriteAllText((Join-Path $proj "opencode.json"), ((($ocRoot | ConvertTo-Json -Depth 10) -replace "`r`n", "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "  created: opencode.json (OpenCode MCP entry for local-tools, no machine path)" -ForegroundColor Green
}

# The gate log (grades\gates-log.jsonl) exists from the FIRST commit (0.60.0, issue 15). It used to be
# created by whichever gate fired first - in one project eleven days after the scaffold - so the first
# decisions of a project were never recorded, and the file first appeared as an untracked stray in the
# middle of a run. dad-gates-log writes its genesis line plus this one; it fails open, so a scaffold never
# fails over it. The gate id is the log's own ("gates-log"): no new id enters the pinned gate set.
try {
  $glVer = if (Test-Path $verFile) { (Get-Content $verFile -Raw).Trim() } else { "unknown" }
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-gates-log.ps1") -ProjectDir $proj -Gate "gates-log" -Decision "allow" -Reason "project scaffolded ($Kind, kit $glVer)" 2>$null | Out-Null
} catch { }

# The [e2e] rule is ON for a new project (0.61.0, issue 9): this file existing is the switch, and its
# lines are the stories exempt from "one [e2e] task per story". Empty here - every story is held to it.
$e2eFile = Join-Path $proj "grades\e2e-exempt.txt"
if (-not (Test-Path -LiteralPath $e2eFile)) {
  New-Item -ItemType Directory -Force (Join-Path $proj "grades") | Out-Null
  [System.IO.File]::WriteAllText($e2eFile, "# Stories EXEMPT from the 'one [e2e] task per story' rule, one id per line. Human-owned: an agent never adds a line.`n", (New-Object System.Text.UTF8Encoding($false)))
}
# The owner's price table (C14 (e), S85): shipped with every price null, never filled by the kit.
$spendPrices = Join-Path $proj "grades\spend-prices.json"
if (-not (Test-Path -LiteralPath $spendPrices)) {
  $spendTpl = Join-Path $templates "spend-prices.json"
  if (Test-Path -LiteralPath $spendTpl) {
    New-Item -ItemType Directory -Force (Join-Path $proj "grades") | Out-Null
    [System.IO.File]::WriteAllBytes($spendPrices, [System.IO.File]::ReadAllBytes($spendTpl))
  } else { Write-Host "  templates\spend-prices.json is missing - grades\spend-prices.json not written" -ForegroundColor Yellow }
}
# Git safety net: init + first commit, so /build can checkpoint each passing unit and a mangled file
# can be restored (git checkout) instead of hand-reconstructed.
if (Get-Command git -ErrorAction SilentlyContinue) {
  if (-not (Test-Path (Join-Path $proj ".git"))) {
    $gi = Join-Path $proj ".gitignore"
    if (-not (Test-Path $gi)) {
      # Includes the secret-bearing files that must never be committed.
      # .claude/ holds agent worktrees - one project showed 247 of them as "changed" code.
    $ignore = (@("bin/","obj/","docs/.index/",".tmp/","__pycache__/","node_modules/","*.user",".claude/",
                   ".env",".env.*","!.env.example","*.pem","*.pfx","*.key","secrets/",
                   "appsettings.*.local.json","*.binlog","_tmp/","nul","NUL") -join "`r`n") + "`r`n"
      [System.IO.File]::WriteAllText($gi, $ignore, (New-Object System.Text.UTF8Encoding($false)))
    }
    # Refuse to init over a folder that CONTAINS other repositories. git accepts this and warns
    # ("adding embedded git repository"), the commit then fails, and what is left behind is a .git with
    # NO commits - strictly worse than no repo at all, because the ratchet has no baseline, recover-lost
    # has nothing to diff, and dad-guard sees every file as untracked forever. Observed for real when a
    # scaffold landed one level above an existing kit checkout.
    $embedded = @()
    try {
      $embedded = @(Get-ChildItem $proj -Directory -Force -ErrorAction SilentlyContinue |
                    Where-Object { Test-Path (Join-Path $_.FullName ".git") } |
                    Select-Object -First 5 -ExpandProperty Name)
    } catch { }
    if ($embedded.Count -gt 0) {
      Write-Host "  git: SKIPPED - this folder already contains git repositories ($($embedded -join ', '))." -ForegroundColor Yellow
      Write-Host "       Scaffolding a repo AROUND existing repos produces a baseline-less repo and every" -ForegroundColor Yellow
      Write-Host "       git-based gate (ratchet, recover-lost, dad-guard) then misreports. Scaffold into" -ForegroundColor Yellow
      Write-Host "       its OWN empty folder instead:  new-project.cmd $Kind C:\src\<project>" -ForegroundColor Yellow
    } else {
      Push-Location $proj
      $gitOk = $false
      try {
        git init -q
        # Commit files exactly as written - avoids git's "LF will be replaced by CRLF" notices (which PS 5.1
        # can escalate into errors) and keeps line endings predictable for the agents editing these files.
        git config core.autocrlf false
        git add -A
        # -c fallbacks so the commit works even if git user.name/email is not configured on this box.
        git -c user.name="DrDad" -c user.email="drdad@local" commit -q -m "DrDad scaffold: initial commit"
        # Verify a commit EXISTS rather than trusting that the command did not throw - git reports plenty
        # of failures through its exit code and stderr without raising anything PowerShell would catch.
        $head = (git rev-parse --verify HEAD 2>$null)
        $gitOk = [bool]$head
        if ($gitOk) { Write-Host "  git: initialized + initial commit (each /build unit will be a checkpoint)" -ForegroundColor Green }
      } catch {
        Write-Host "  git: init/commit failed ($($_.Exception.Message))" -ForegroundColor Yellow
      } finally { Pop-Location }
      if (-not $gitOk) {
        # Remove the half-made repo. A .git with no HEAD makes the project LOOK version-controlled to
        # every gate while providing none of the guarantees, which is the worst of both.
        $dotGit = Join-Path $proj ".git"
        if (Test-Path $dotGit) {
          try { Remove-Item $dotGit -Recurse -Force; Write-Host "  git: removed the baseline-less repo it left behind" -ForegroundColor Yellow } catch { }
        }
        Write-Host "  git: continuing WITHOUT checkpoints - 'git init' + a first commit by hand restores them" -ForegroundColor Yellow
      }
    }
    & (Join-Path $kit "install-hooks.ps1") -ProjectDir $proj
  }
} else {
  Write-Host "  git not found - skipping the safety net (install git so /build can checkpoint + recover)" -ForegroundColor Yellow
}

if (-not $env:DAD_HOME -and -not [Environment]::GetEnvironmentVariable("DAD_HOME", "User")) {
  Write-Host "  NOTE: DAD_HOME is not set. .mcp.json finds the kit through it - run the kit's install.cmd once" -ForegroundColor Yellow
  Write-Host "        (it sets DAD_HOME for every shell), then restart the editor." -ForegroundColor Yellow
}
Write-Host "  created: CLAUDE.md (generic), .mcp.json (docs -> $proj\docs), docs\$docName (Status: DRAFT), docs\RECIPES.md, docs\STATUS.md, docs\SOURCES.md + docs\sources\, site\PROMPT.md, grades\gates-log.jsonl, grades\spend-prices.json" -ForegroundColor Green
Write-Host ""
Write-Host "Next:" -ForegroundColor Green
Write-Host "  1. Open $proj in VS Code (Claude Code); approve the local-tools server."
Write-Host "  2. Run /design (design-first) or /proto (build-as-you-go) - grow docs\$docName while DRAFT."
Write-Host "     /design decides the STACK FIRST (step 2) and fills CLAUDE.md's build/test."
Write-Host "  3. When stories + architecture are set, /design or /proto will offer to set Status: LOCKED."
Write-Host "  4. Optional: /taskmap shards stories into docs\TASKS.md. Then /spec or /build to implement."
