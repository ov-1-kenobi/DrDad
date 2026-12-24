# install.ps1 - one-shot installer for the local Claude Code kit.
# Copy this whole folder anywhere on a Windows machine, then run from inside it:
#   powershell -ExecutionPolicy Bypass -File .\install.ps1
# Safe to re-run. It detects its own location, so the folder can live anywhere.
#   powershell -ExecutionPolicy Bypass -File .\install.ps1           CLOUD mode (Anthropic API), the default (no flag).
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Local    LOCAL mode: redirects Claude Code to Ollama (the offline switches are set in EVERY mode).
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Hybrid   HYBRID: cloud agent + local 5080 tools.
# A no-flag re-run KEEPS an already-installed Local or Hybrid mode (contract C6); -Cloud forces Cloud explicitly.
# -Local combined with -Cloud or -Hybrid exits non-zero before anything is written.
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -LocalBasalt -BasaltDir <folder>   (= -Local -Server Basalt; with -Cloud, -Hybrid or -Server Ollama it exits non-zero)
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -Hybrid -Server Basalt -BasaltDir <folder> [-BasaltPack <file>]   (contract C12)
# -Server names the local server (Ollama or Basalt); with no -Server the recorded one is kept. A named Basalt that fails the
# readiness check is REFUSED before anything is written (no fallback to Ollama). -Server or -WithOllamaModels with -Cloud exits non-zero.
# Cloud (default; -Cloud forces it): same commands, agents, and gates, on Anthropic's frontier models. Each alias resolves to its
# models.json 'cloud' id (the manifest is the ONE place the tiers are listed; the closing lines print them). The Ollama
# base-URL redirect is dropped - and its ABSENCE is what use-model and dad-doctor read back as "cloud" mode
# (no separate marker file). The local-tools RAG still uses Ollama on the GPU if present, so cloud mode
# VERIFIES the embed/vision models are pulled (else semantic search is unavailable: dad docs-find falls back to a literal keyword scan, the MCP search_datasheets and indexing fail).
# -Hybrid: the cloud agent loop of -Cloud PLUS the 5080 offered to the cloud model as a drudge co-processor -
# it sets LOCALTOOLS_HYBRID=1, which turns on the local_generate MCP tool (implementation guesses, test data)
# and pulls a local generation model. The presence of LOCALTOOLS_HYBRID is what dad-doctor reads as "hybrid".
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -CopilotCli  ALSO wire the gates into Copilot CLI.
# -CopilotCli: an ADDITIVE target, not a mode. It leaves the Claude Code install untouched and additionally
# writes %USERPROFILE%\.copilot\hooks\dad.json so the SAME two guard scripts run under GitHub Copilot CLI.
# Combine it with -Cloud/-Hybrid or use it on its own.
#   powershell -ExecutionPolicy Bypass -File .\install.ps1 -OpenCode   ALSO generate the OpenCode commands/agents and install its gate plugin.
# -OpenCode (S82, contract C15): an ADDITIVE target like -CopilotCli, never a mode and never a default. It leaves the Claude Code
# install untouched and additionally writes, under <XDG_CONFIG_HOME>\opencode (else %USERPROFILE%\.config\opencode): commands\ and
# agents\ (generated from global\ by opencode-gen.ps1) and plugins\dad-gates.js (pointing at dad-guard-opencode.ps1 in THIS kit
# folder - the shim finds the guards beside itself, so it is not copied). Without the switch nothing OpenCode is read or written.
[CmdletBinding()]
param([switch]$Cloud, [switch]$Hybrid, [switch]$Local, [switch]$LocalBasalt, [switch]$CopilotCli, [switch]$OpenCode, [switch]$Yes,
      [ValidateSet('','Ollama','Basalt')][string]$Server, [string]$BasaltDir, [string]$BasaltPack, [switch]$WithOllamaModels)
$ErrorActionPreference = "Stop"
$root  = $PSScriptRoot
$old    = 'C:\Projects\Claude\MCP\DrDad'              # dev-path placeholder baked into the config files and the markdown command files
$oldPre = 'C:\Projects\Claude\MCP\DAD-kit'   # pre-0.62.0: the old name is matched on purpose - a kit copy made before 0.62.0 (or a file patched by hand) carries the placeholder under it
$claude = Join-Path $env:USERPROFILE ".claude"
# S79/C12: -LocalBasalt is EXACTLY -Local -Server Basalt (NOT a fourth mode). Its usage errors end the install here, nothing touched.
if ($LocalBasalt) {
  $lbBad = $null
  if ($Cloud) { $lbBad = '-LocalBasalt conflicts with -Cloud' }
  elseif ($Hybrid) { $lbBad = '-LocalBasalt conflicts with -Hybrid' }
  elseif ($Server -eq 'Ollama') { $lbBad = '-LocalBasalt conflicts with -Server Ollama' }
  if ($lbBad) { Write-Host "ERROR: $lbBad" -ForegroundColor Red; exit 1 }
  $Local = [switch]$true
  $Server = 'Basalt'
}
# S29/C6: resolve the install mode BEFORE anything is written. A flag conflict exits here, with nothing touched.
. (Join-Path $root "install-mode.ps1")
$resolved = Resolve-InstallMode ([bool]$Local) ([bool]$Cloud) ([bool]$Hybrid) (Join-Path $claude "settings.json")
if ($resolved.Conflict) { Write-Host "ERROR: $($resolved.Conflict)" -ForegroundColor Red; exit 1 }
if ($resolved.Warn) { Write-Host "  [warn] $($resolved.Warn)" -ForegroundColor Yellow }
$mode = $resolved.Mode
$modeReason = $resolved.ReasonText
$cloudFlagGiven = [bool]$Cloud   # S78: the EXPLICIT -Cloud, before the rebind below (which makes $Cloud true for Hybrid too)
# Rebind so every downstream test of $Cloud/$Hybrid follows the RESOLVED mode.
# $Cloud is intentionally TRUE for Hybrid as well (Hybrid runs the cloud agent loop); only $Hybrid distinguishes them.
$Hybrid = [switch]($mode -eq 'Hybrid')
$Cloud  = [switch]($mode -ne 'Local')
# -Hybrid runs the cloud AGENT LOOP (base-URL dropped) like -Cloud, and additionally lights up the local GPU
# tools. $cloudLoop = "the agent talks to Anthropic, not Ollama" and drives the settings.json edit + labels.
$cloudLoop = $Cloud -or $Hybrid
# S58/C10: validate models.json's agentModels table at the START of every install, in every mode. An error ends the
# install here, before the sandbox directory, settings, hooks or agent files are touched.
$pinPlan = Get-AgentModelPlan (Join-Path $root "models.json") (Join-Path $root "global\agents")
foreach ($w in $pinPlan.Warns) { Write-Host "  [warn] $w" -ForegroundColor Yellow }
if ($pinPlan.Errors.Count -gt 0) {
  foreach ($e in $pinPlan.Errors) { Write-Host "ERROR: $e" -ForegroundColor Red }
  exit 1
}
# S78/C12: resolve the local server BEFORE anything is written. A usage error or a Basalt that is not ready ends the install
# here: no sandbox directory, no settings .bak, no copy. There is NO fallback to Ollama.
$srvSel = Resolve-InstallServer $Server $cloudFlagGiven ([bool]$Local) ([bool]$WithOllamaModels) $BasaltDir $BasaltPack (Join-Path $claude "settings.json")
if ($srvSel.Conflict) { Write-Host "ERROR: $($srvSel.Conflict)" -ForegroundColor Red; exit 1 }
if ($srvSel.Server -eq 'basalt' -and ($mode -eq 'Hybrid' -or $mode -eq 'Local')) {
  $basaltEntry = @((Get-Content -LiteralPath (Join-Path $root "models.json") -Raw | ConvertFrom-Json).servers | Where-Object { $_.id -eq 'basalt' })[0]
  $ready = Test-BasaltReady $basaltEntry $srvSel.Dir $srvSel.Pack
  if (-not $ready.Ok) { Write-Host (Get-BasaltRefusalLine $ready.Reason) -ForegroundColor Red; exit 1 }
  if ($ready.Info) { Write-Host "  $($ready.Info)" -ForegroundColor Yellow }
}
# T78.5: Basalt answers local_generate in Hybrid. T79.2: in Local it answers the agent loop ($basaltLocal; a plain -Local with
# Basalt recorded stays on Basalt through Resolve-InstallServer).
$basaltHybrid = [bool]($srvSel.Server -eq 'basalt' -and $mode -eq 'Hybrid')
$basaltLocal = [bool]($srvSel.Server -eq 'basalt' -and $mode -eq 'Local')
# S29/C6 invariant (v) test seam (R35b): env-var ONLY (no parameter, no switch). Inert unless non-empty. When set, every
# machine-wide write below (USER Path, DAD_HOME, ~/.bashrc, Ollama tuning/pulls/builds, npm, VS Code extension) is
# redirected under this directory or skipped, so a full run touches only the sandbox profile + this directory.
$sandbox = $env:DAD_INSTALL_SANDBOX
if ($sandbox) {
  New-Item -ItemType Directory -Force $sandbox | Out-Null
  Write-Host "  [sandbox] DAD_INSTALL_SANDBOX=$sandbox - machine-wide writes redirected or skipped" -ForegroundColor Yellow
}
# The Copilot CLI version DESIGN.md's C2 contract was MEASURED against. Contract C2f makes this the ONE
# source of truth for that number, and test-kit.ps1 asserts it equals the version stamped in C2 - so the doc
# and the code cannot drift apart silently, which is the precise failure the contract exists to prevent.
# Bump it only after re-measuring C2a-C2e (hook location, event casing, block semantics, subagent coverage).
$CopilotMeasuredVersion = "1.0.89"
$ClaudeCodeMeasuredVersion = "2.1.285"
# The OpenCode version contract C15 was MEASURED against (its Status line: v2.6.7, Windows 11). Bump only after re-measuring.
$OpenCodeMeasuredVersion = "2.6.7"

function Have($n) { [bool](Get-Command $n -ErrorAction SilentlyContinue) }
. (Join-Path $root "harness-versions.ps1")   # S17/R40: Get-HarnessVersion, Get-LatestVersion, Write-HarnessReport
# Consent prompt. -Yes = consent. Empty input, or no usable stdin (Read-Host throws/returns nothing) = the DEFAULT.
function Read-Consent($prompt, [bool]$defaultYes) {
  if ($Yes) { return $true }
  $ans = ""
  try { $ans = "$(Read-Host $prompt)".Trim() } catch { $ans = "" }
  if (-not $ans) { return $defaultYes }
  return ($ans -match '^(y|yes)$')
}
function Write-NoBom($path, $content) {
  [System.IO.File]::WriteAllText($path, $content, (New-Object System.Text.UTF8Encoding($false)))
}
# The dev-path placeholder -> the folder this kit really lives in, under EITHER product name ($old, $oldPre:
# S52 AC5, DESIGN R8). ONE pass over the text, not one Replace per name: a kit folder whose own path begins
# with a placeholder (...\MCP\DrDad\current, or a folder still named as before the rename) would otherwise be
# rewritten a second time inside the path the first pass had just written. Works on TEXT; for JSON, call it on
# the values of the PARSED object (see step 7). '$' is doubled because it is special in a regex replacement.
function Convert-DevPath([string]$Text, [string]$To) {
  if (-not $Text) { return $Text }
  $either = [regex]::Escape($old) + '|' + [regex]::Escape($oldPre)
  return [regex]::Replace($Text, $either, $To.Replace('$', '$$'))
}
# Pull an Ollama model only if it is not already present (idempotent). Used by cloud/hybrid to guarantee the
# local-tools RAG (and, in hybrid, local_generate) actually run on the GPU instead of silently degrading.
function Ensure-OllamaModel($tag, $why) {
  if (-not $tag) { return }
  if ($script:models -match [regex]::Escape($tag)) { Write-Host "  [ok]  $tag present ($why)" -ForegroundColor Green; return }
  if ($sandbox) {
    Write-Host "  SKIP (sandbox): ollama pull $tag ($why)" -ForegroundColor Yellow
  } else {
  Write-Host "  pulling $tag ($why)..." -ForegroundColor Cyan
  try { ollama pull $tag; Write-Host "  [ok]  $tag pulled" -ForegroundColor Green }
  catch { Write-Host "  [warn] could not pull $tag ($($_.Exception.Message)) - '$why' will not work until it is pulled" -ForegroundColor Yellow }
  }
}

Write-Host "== Prerequisites ==" -ForegroundColor Cyan
$haveOllama = Have ollama; $haveDotnet = Have dotnet; $haveNode = Have node; $haveCode = Have code
foreach ($t in @(@("ollama",$haveOllama),@("dotnet",$haveDotnet),@("node",$haveNode),@("code",$haveCode))) {
  if ($t[1]) { Write-Host "  [ok]   $($t[0])" -ForegroundColor Green }
  else       { Write-Host "  [MISS] $($t[0])" -ForegroundColor Yellow }
}
$models = ""
if ($haveOllama) { $models = (ollama list | Out-String) }
$haveNomic = $models -match "nomic-embed-text"
# The manifest default model is pulled by step 1 (sync-models) if missing.
if (-not $haveDotnet){ Write-Host "  [stop] .NET 8+ SDK required to build the server. Install it, then re-run." -ForegroundColor Yellow }

$kitVersion = if (Test-Path (Join-Path $root "VERSION")) { (Get-Content (Join-Path $root "VERSION") -Raw).Trim() } else { "unknown" }
Write-Host "`n== DrDad $kitVersion ==" -ForegroundColor Green

Write-Host "`n== 1) Models ==" -ForegroundColor Cyan
# One manifest drives everything (aliases, -cc variants, cloud ids). Add a model = one JSON entry.
if ($cloudLoop) {
  # Cloud/hybrid: the AGENT LOOP is Anthropic (aliases resolve to models.json 'cloud'), so we do NOT build the
  # local chat zoo. But the local-tools RAG still runs on Ollama if it is up - so verify the support models are
  # pulled (else the MCP search_datasheets / indexing / describe_image fail; only dad docs-find falls back to a literal keyword scan). Hybrid also needs a generation model
  # for local_generate. This is the "your 5080 is not idle in cloud mode" guarantee, made explicit.
  $mf1 = Get-Content (Join-Path $root "models.json") -Raw | ConvertFrom-Json
  $draftTag = $mf1.models | Where-Object { $_.default } | Select-Object -First 1 -ExpandProperty from
  # No literal model name: a manifest with no default entry falls back to its first entry that has a base tag.
  if (-not $draftTag) { $draftTag = $mf1.models | Where-Object { $_.from } | Select-Object -First 1 -ExpandProperty from }
  if ($haveOllama) {
    Ensure-OllamaModel $mf1.embedModel  "semantic RAG - search_datasheets / corpus"
    Ensure-OllamaModel $mf1.visionModel "describe_image - the offline UI screenshot review"
    if ($basaltHybrid) {
      # C12 (change basalt-ollama-models-switch): Basalt answers local_generate (R67 (g)), so the Ollama draft model is
      # pulled only on request; embedding and vision above are pulled in every selection.
      if ($WithOllamaModels -and $draftTag) { Ensure-OllamaModel $draftTag "-WithOllamaModels: the Ollama draft model (local_generate stays on Basalt)" }
      else { Write-Host "  Ollama draft model not pulled - Basalt answers local_generate (-WithOllamaModels pulls it)." -ForegroundColor Green }
    }
    elseif ($Hybrid -and $draftTag) { Ensure-OllamaModel $draftTag "local_generate - the 5080 drudge co-processor" }
    else { Write-Host "  aliases resolve to Anthropic ids via models.json 'cloud' (add -Hybrid to also run local_generate)." -ForegroundColor Green }
  } else {
    Write-Host "  [warn] ollama not found - the MCP search_datasheets and indexing will fail (only dad docs-find falls back to a literal keyword scan)." -ForegroundColor Yellow
    if ($Hybrid -and -not $basaltHybrid) { Write-Host "  [warn] hybrid needs Ollama for local_generate; install Ollama.Ollama, then re-run install.cmd -Hybrid." -ForegroundColor Yellow }
  }
} elseif ($haveOllama) {
  if ($sandbox) {
    Write-Host "  SKIP (sandbox): sync-models.ps1 (ollama pull / ollama create write the machine-wide Ollama model store)" -ForegroundColor Yellow
  } else {
  try { & (Join-Path $root "sync-models.ps1") }
  catch { Write-Host "  (sync-models failed: $($_.Exception.Message) - run sync-models.cmd manually)" -ForegroundColor Yellow }
  }
} else {
  Write-Host "  [warn] -Local needs Ollama, which was not found: install it (winget install Ollama.Ollama), then re-run install.cmd -Local." -ForegroundColor Yellow
  Write-Host "  skipped (need ollama)" -ForegroundColor Yellow
}

Write-Host "`n== 3) Claude Code engine + VS Code extension ==" -ForegroundColor Cyan
if (-not $haveNode) { Write-Host "  [warn] node missing - install Claude Code manually" -ForegroundColor Yellow }
else {
  # R40(a): report first; npm install runs ONLY inside a consent branch, at most once.
  $ccInstalled = Get-HarnessVersion claude
  $ccLatest = Get-LatestVersion "@anthropic-ai/claude-code"
  Write-HarnessReport -Name "claude-code" -Installed $ccInstalled -Latest $ccLatest -Measured $ClaudeCodeMeasuredVersion
  $ccUpdated = $false
  $ccPrevious = $ccInstalled   # captured BEFORE any npm install (T17.4: the way-back version)
  if (-not $ccInstalled) {
    if ($sandbox) { Write-Host "  SKIP (sandbox): npm install -g @anthropic-ai/claude-code" -ForegroundColor Yellow }
    else {
    if (Read-Consent "  install Claude Code now? [Y/n]" $true) { npm install -g @anthropic-ai/claude-code; $ccUpdated = $true }
    }
  } elseif ($ccLatest -and ((Compare-HarnessVersion $ccInstalled $ccLatest) -lt 0)) {
    Write-Host "  [harness] update available: $ccInstalled -> $ccLatest"
    if ($sandbox) { Write-Host "  SKIP (sandbox): npm install -g @anthropic-ai/claude-code" -ForegroundColor Yellow }
    else {
    if (Read-Consent "  update now? [y/N]" $false) { npm install -g @anthropic-ai/claude-code; $ccUpdated = $true }
    }
  }
  if ($ccUpdated) {
    $ccNow = Get-HarnessVersion claude
    if ($ccNow) { Write-HarnessReport -Name "claude-code" -Installed $ccNow -Latest $ccLatest -Measured $ClaudeCodeMeasuredVersion }
    # T17.4: post-update smoke (only when an update ran). Loud, never blocking: exit code stays 0.
    if (Get-Command Invoke-PostUpdateSmoke -ErrorAction SilentlyContinue) { $null = Invoke-PostUpdateSmoke -Name "claude-code" -Previous $ccPrevious -Package "@anthropic-ai/claude-code" }
  }
}
if ($haveCode) { if ($sandbox) { Write-Host "  SKIP (sandbox): code --install-extension anthropic.claude-code" -ForegroundColor Yellow } else { code --install-extension anthropic.claude-code } } else { Write-Host "  [warn] 'code' CLI missing - install the Claude Code extension from the VS Code marketplace" -ForegroundColor Yellow }

Write-Host "`n== 4) Build the C# local-tools server ==" -ForegroundColor Cyan
if ($sandbox) { Write-Host "  SKIP (sandbox): dotnet build" -ForegroundColor Yellow }
elseif ($haveDotnet) { dotnet build (Join-Path $root "local-tools\local-tools.csproj") -c Release }
else { Write-Host "  skipped (need .NET SDK)" -ForegroundColor Yellow }

Write-Host "`n== 5) Point .mcp.json files at this folder ==" -ForegroundColor Cyan
# Edit JSON via parse/serialize (NOT string-replace): JSON doubles backslashes, and this sets the
# path deterministically, so it is correct, idempotent, and works even if the folder was moved.
$exe = Join-Path $root "local-tools\bin\Release\net8.0\local-tools.exe"
if ($sandbox) {
  Write-Host "  SKIP (sandbox): .mcp.json rewrite" -ForegroundColor Yellow
} else {
foreach ($rel in @(".mcp.json","templates\_common\.mcp.json","templates\unity\.mcp.json")) {
  $p = Join-Path $root $rel
  if (-not (Test-Path $p)) { continue }
  $j = Get-Content $p -Raw | ConvertFrom-Json
  $j.mcpServers.'local-tools'.command = $exe
  # Only the dev/root .mcp.json keeps its corpus under the kit (its own docs\); templates keep the placeholder.
  if ($rel -eq ".mcp.json") {
    $j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR = (Join-Path $root "docs")
  }
  Write-NoBom $p ($j | ConvertTo-Json -Depth 10)
  Write-Host "  fixed $rel"
}
}

Write-Host "`n== 6) Install global commands + agents to $claude ==" -ForegroundColor Cyan
New-Item -ItemType Directory -Force (Join-Path $claude "commands") | Out-Null
New-Item -ItemType Directory -Force (Join-Path $claude "agents")   | Out-Null

# Remove RETIRED names first. Renames would otherwise leave the old command installed alongside the new
# one, and a model could invoke the stale copy. Keep this list append-only.
$retiredCommands = @("forge","scribe","blueprint","librarian","plan")     # 0.9.8 rename; /plan predates it
$retiredAgents   = @("planner-agent")
foreach ($r in $retiredCommands) {
  $rp = Join-Path $claude "commands\$r.md"
  if (Test-Path $rp) { Remove-Item $rp -Force; Write-Host "  removed retired /$r" -ForegroundColor Yellow }
}
foreach ($r in $retiredAgents) {
  $rp = Join-Path $claude "agents\$r.md"
  if (Test-Path $rp) { Remove-Item $rp -Force; Write-Host "  removed retired $r" -ForegroundColor Yellow }
}
Get-ChildItem (Join-Path $root "global\commands") -File | ForEach-Object {
  Write-NoBom (Join-Path $claude "commands\$($_.Name)") (Convert-DevPath (Get-Content $_.FullName -Raw -Encoding UTF8) $root)
}
# Agents get the SAME placeholder rewrite as commands - librarian-agent invokes doc-stats.ps1 by absolute
# path, and a plain copy would leave it pointing at the dev machine's folder.
# S58/C10: the model pin. The kit's own agent names only; Cloud and Hybrid pin, Local adds nothing (and takes a stale pin out).
# Reads $mode, not $Cloud ($Cloud is deliberately true for Hybrid). The pinned text is computed first: ONE write per agent file.
$pinned = 0
Get-ChildItem (Join-Path $root "global\agents") -File | ForEach-Object {
  $pinId = ""
  if (($mode -eq 'Cloud' -or $mode -eq 'Hybrid') -and $pinPlan.Pins.Contains($_.BaseName)) { $pinId = $pinPlan.Pins[$_.BaseName]; $pinned++ }
  $new = Set-AgentModelLine (Convert-DevPath (Get-Content $_.FullName -Raw -Encoding UTF8) $root) $pinId
  Write-NoBom (Join-Path $claude "agents\$($_.Name)") $new
}
Write-Host "  agent model pins: $pinned pinned (mode $mode)"
Write-Host "  commands: /scaffold /research /document /design /taskmap /proto /spec /build /assets /tidy /stories /diagram /audit /grade /retro /corpus /assess /change /site /ftux   agents: requirements/architect/taskmap/dev/ui/ux/playtest/grade/scribe/hygiene/qa/doc-researcher/research/survey/security/librarian/corpus/codebase-analyst"

$mode7 = switch ($mode) { 'Hybrid' { "HYBRID: Anthropic API + local 5080 tools" } 'Cloud' { "CLOUD: Anthropic API" } default { "LOCAL: Ollama redirect (the offline switches are set in every mode)" } }
Write-Host "`n== 7) Install settings.json ($mode7) ==" -ForegroundColor Cyan
Write-Host "  MODE: $mode - $modeReason" -ForegroundColor Cyan
$dst = Join-Path $claude "settings.json"
# C12 crash rule: the generated Basalt config goes first and the env values last, so an interrupted install is repaired by re-running it.
if ($basaltHybrid -or $basaltLocal) {
  $basaltCfgPath = Get-BasaltConfigPath
  $basaltCfgWrote = Write-BasaltConfig $basaltCfgPath (Get-BasaltConfigJson $basaltEntry $srvSel.Dir $srvSel.Pack)
  Write-Host "  basalt config: $(if ($basaltCfgWrote) { 'wrote' } else { 'unchanged' }) $basaltCfgPath" -ForegroundColor Green
}
if (Test-Path $dst) { Copy-Item $dst "$dst.bak" -Force; Write-Host "  existing settings.json -> settings.json.bak (MERGE if you had custom settings)" -ForegroundColor Yellow }
$s = Get-Content (Join-Path $root "settings.json") -Raw | ConvertFrom-Json
# settings.json carries the dev-path placeholder too, in the Stop hook's command line. Rewrite it on the
# PARSED object, not the raw text: JSON escapes backslashes, so the on-disk form is C:\\Projects\\... and
# a text replace of C:\Projects\... silently matches nothing (same trap as the .mcp.json paths above).
# Walk EVERY hook event, not just Stop. 0.19.3 added a PreToolUse hook and a Stop-only loop here would
# have installed it still pointing at the dev machine's folder - the same stale-path bug that shipped in
# three consecutive releases (guard commands, project .mcp.json, pre-commit hook).
try {
  foreach ($evt in $s.hooks.PSObject.Properties.Name) {
    foreach ($entry in $s.hooks.$evt) {
      foreach ($h in $entry.hooks) { if ($h.command) { $h.command = Convert-DevPath $h.command $root } }
    }
  }
} catch { }
# CLOUD mode: drop the Ollama redirect + token so Claude Code uses its NORMAL Anthropic auth (subscription
# or `ant auth login`), and point the model + small-fast at their cloud ids from models.json. Removing
# ANTHROPIC_BASE_URL is the whole tell - use-model and dad-doctor read its absence back as "cloud".
if ($cloudLoop) {
  $mfc = Get-Content (Join-Path $root "models.json") -Raw | ConvertFrom-Json
  $defModel = @($mfc.models | Where-Object { $_.default }) | Select-Object -First 1
  # models.json is the single source of truth for the cloud ids. The two literals in this block are a LAST
  # RESORT for a manifest that lost its default entry or its cloudSmallFast: the manifest wins whenever it
  # has a value, and the suite (S51 AC1) fails if a literal here is an id the manifest does not name.
  $defCloud = if ($defModel -and $defModel.cloud) { $defModel.cloud } else { "claude-sonnet-5-5" }
  $defAlias = if ($defModel -and $defModel.alias) { $defModel.alias } else { "dev" }
  # The tier list the closing lines print, built from the manifest: aliases grouped by cloud id, manifest order.
  $tierMap = [ordered]@{}
  foreach ($cm in $mfc.models) {
    if (-not $cm.cloud) { continue }
    if (-not $tierMap.Contains($cm.cloud)) { $tierMap[$cm.cloud] = @() }
    $tierMap[$cm.cloud] += $cm.alias
  }
  $cloudTiers = (@($tierMap.Keys) | ForEach-Object { "$($tierMap[$_] -join '|') -> $_" }) -join " | "
  foreach ($k in @("ANTHROPIC_BASE_URL","ANTHROPIC_AUTH_TOKEN","ANTHROPIC_API_KEY")) {
    if ($s.env.PSObject.Properties.Name -contains $k) { $s.env.PSObject.Properties.Remove($k) }
  }
  $s.env.ANTHROPIC_MODEL = $defCloud
  $s.env.ANTHROPIC_SMALL_FAST_MODEL = if ($mfc.cloudSmallFast) { $mfc.cloudSmallFast } else { "claude-haiku-5-5" }
  Write-Host "  cloud: base-URL redirect dropped; ANTHROPIC_MODEL=$defCloud (uses your normal Anthropic login)" -ForegroundColor Green
}
# HYBRID mode marker: LOCALTOOLS_HYBRID=1 in settings.json env is inherited by the local-tools MCP server
# (turning on the local_generate tool) AND is what dad-doctor reads back as "hybrid". Set it for -Hybrid,
# and REMOVE any stale copy otherwise, so re-installing as cloud or local cleanly turns the local tools off.
if ($Hybrid) {
  # settings.json's env block has NO LOCALTOOLS_HYBRID key by default - this is a NEW property, and plain
  # dot-assignment to set it can only OVERWRITE an existing PSCustomObject property, never CREATE one; it
  # throws "the property ... cannot be found on this object" when the key does not already exist. Every
  # -Hybrid install hit this. Add-Member -Force both creates it (first install) and overwrites it (re-install).
  $s.env | Add-Member -NotePropertyName "LOCALTOOLS_HYBRID" -NotePropertyValue "1" -Force
  Write-Host "  hybrid: LOCALTOOLS_HYBRID=1 (the 5080 is offered to the cloud model via the local_generate tool)" -ForegroundColor Green
} elseif ($s.env.PSObject.Properties.Name -contains "LOCALTOOLS_HYBRID") {
  $s.env.PSObject.Properties.Remove("LOCALTOOLS_HYBRID")
}
# C12: the recorded local server. settings.json is rebuilt from the kit template on every install, so a value is present
# only when written here: Hybrid on Basalt writes the five; Hybrid or Local on Ollama writes none (that IS the removal);
# a Cloud install, or a Local one that named no server, keeps what the installed file records.
$dropBasaltCfg = $false
if ($basaltHybrid -or $basaltLocal) {
  $dm5 = @($basaltEntry.models | Where-Object { $_.alias -eq $basaltEntry.defaultModel })[0]
  if ($basaltHybrid) {
    $s.env | Add-Member -NotePropertyName "LOCALTOOLS_DRAFT_URL" -NotePropertyValue ("$($basaltEntry.baseUrl)$($basaltEntry.draftPath)") -Force
    $s.env | Add-Member -NotePropertyName "LOCALTOOLS_DRAFT_MODEL" -NotePropertyValue ([string]$dm5.serverName) -Force
  } else {
    # T79.2/C12 Local + Basalt: the agent loop talks to Basalt. ANTHROPIC_AUTH_TOKEN stays the template's dummy value; Add-Member -Force
    # because the served name and the URL replace the template's Ollama ones (gemma3:4b is a model Basalt does not serve).
    $s.env | Add-Member -NotePropertyName "ANTHROPIC_BASE_URL" -NotePropertyValue ([string]$basaltEntry.baseUrl) -Force
    $s.env | Add-Member -NotePropertyName "ANTHROPIC_MODEL" -NotePropertyValue ([string]$dm5.serverName) -Force
    $s.env | Add-Member -NotePropertyName "ANTHROPIC_SMALL_FAST_MODEL" -NotePropertyValue ([string]$dm5.serverName) -Force
  }
  $s.env | Add-Member -NotePropertyName "DRDAD_LOCAL_SERVER" -NotePropertyValue "basalt" -Force
  $s.env | Add-Member -NotePropertyName "DRDAD_BASALT_DIR" -NotePropertyValue ([string]$srvSel.Dir) -Force
  if ($srvSel.Pack) { $s.env | Add-Member -NotePropertyName "DRDAD_BASALT_PACK" -NotePropertyValue ([string]$srvSel.Pack) -Force }
} elseif ((-not $Hybrid) -and (-not $Server)) {
  $rec5 = Resolve-InstallServer '' $false $false $false '' '' $dst
  if ($rec5.Server -eq 'basalt') {
    $s.env | Add-Member -NotePropertyName "DRDAD_LOCAL_SERVER" -NotePropertyValue "basalt" -Force
    $s.env | Add-Member -NotePropertyName "DRDAD_BASALT_DIR" -NotePropertyValue ([string]$rec5.Dir) -Force
    if ($rec5.Pack) { $s.env | Add-Member -NotePropertyName "DRDAD_BASALT_PACK" -NotePropertyValue ([string]$rec5.Pack) -Force }
  }
} elseif ($mode -eq 'Local' -and $srvSel.Server -eq 'ollama' -and $Server) {
  # T79.3, owner's answer 2026-12-14 ("S79 -Server Ollama keeps or removes"): -Local -Server Ollama KEEPS the recorded
  # DRDAD_BASALT_DIR / DRDAD_BASALT_PACK (a later -LocalBasalt needs no -BasaltDir), drops DRDAD_LOCAL_SERVER (never re-added here)
  # and REMOVES the generated config after the settings are written. The template's Ollama env values are already in $s.
  $rec6 = Resolve-InstallServer '' $false $false $false '' '' $dst
  if ($rec6.Dir) { $s.env | Add-Member -NotePropertyName "DRDAD_BASALT_DIR" -NotePropertyValue ([string]$rec6.Dir) -Force }
  if ($rec6.Pack) { $s.env | Add-Member -NotePropertyName "DRDAD_BASALT_PACK" -NotePropertyValue ([string]$rec6.Pack) -Force }
  $dropBasaltCfg = $true
}
# (apiKeyHelper intentionally NOT set: ANTHROPIC_AUTH_TOKEN alone skips login; setting both
#  triggers Claude Code's "auth may not work as expected" warning every session.)
Write-NoBom $dst ($s | ConvertTo-Json -Depth 10)
if ($dropBasaltCfg) {
  $dropCfgPath = Get-BasaltConfigPath
  if (Test-Path -LiteralPath $dropCfgPath) { Remove-Item -LiteralPath $dropCfgPath -Force; Write-Host "  basalt config: removed $dropCfgPath (Ollama selected; it is regenerated when Basalt is named again)" -ForegroundColor Green }
}
Write-Host "  wrote $dst"
$hookCmd = ""
try {
  $hookCmd = ($s.hooks.PSObject.Properties.Name | ForEach-Object { $s.hooks.$_ } |
              ForEach-Object { $_.hooks } | ForEach-Object { $_.command }) -join " "
} catch { }
# 'dad-guard\.' matches the FILE, so a future sibling script named ...guard cannot satisfy this check by
# accident. ("dad-loopguard" does not contain "dad-guard", but the next one might.)
if ($hookCmd -match 'dad-guard\.') { Write-Host "  Stop hook: dad-guard.ps1 (blocks a turn ending on unverified code)" -ForegroundColor Green }
else { Write-Host "  WARNING: no Stop hook in settings.json - the close-out gates are model-optional again" -ForegroundColor Yellow }
if ($hookCmd -match 'dad-loopguard') { Write-Host "  PreToolUse hook: dad-loopguard.ps1 (breaks command loops; rejects 2>nul under Bash)" -ForegroundColor Green }
else { Write-Host "  WARNING: no PreToolUse hook - a subagent can repeat one failing command indefinitely" -ForegroundColor Yellow }

Write-Host "`n== 7b) Put the kit on PATH so `dad` works from any shell ==" -ForegroundColor Cyan
# ONE entry point, on PATH, is what makes the kit shell-neutral. `dad doc-stats` runs identically from
# Git Bash, cmd and PowerShell, so the model never picks a shell dialect for a kit operation - which is
# how one run emitted cmd's `2>nul` under bash, got an empty result with no error, and looped 920 times.
# It also means the Claude Code allow list needs ONE entry, Bash(dad:*), instead of one per script; a
# permission prompt per call is what makes agents stall and start improvising.
try {
  $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
  if (-not $userPath) { $userPath = "" }
  $already = ($userPath -split ';' | Where-Object { $_ -and ((($_.TrimEnd('\')) -ieq $root.TrimEnd('\'))) })
  if ($sandbox) {
    # Seam: record the USER Path value this step WOULD have written (NAME=value) instead of touching the registry.
    $sepS = if ($userPath -and -not $userPath.EndsWith(';')) { ';' } else { '' }
    $pathS = if ($already) { $userPath } else { "$userPath$sepS$root" }
    Write-NoBom (Join-Path $sandbox "machine-env.txt") "Path=$pathS`n"
    Write-Host "  [sandbox] USER Path recorded to $(Join-Path $sandbox 'machine-env.txt') (registry untouched)" -ForegroundColor Yellow
  } elseif ($already) {
    Write-Host "  already on PATH: $root" -ForegroundColor Green
  } else {
    $sep = if ($userPath -and -not $userPath.EndsWith(';')) { ';' } else { '' }
    [Environment]::SetEnvironmentVariable("Path", "$userPath$sep$root", "User")
    Write-Host "  added to your USER PATH: $root" -ForegroundColor Green
    Write-Host "  (open a NEW shell for it to take effect)" -ForegroundColor Yellow
  }
  $env:Path = "$env:Path;$root"       # live for the rest of this install
} catch {
  Write-Host "  could not update PATH: $($_.Exception.Message)" -ForegroundColor Yellow
  Write-Host "  add $root to PATH by hand, or call the wrappers by full path" -ForegroundColor Yellow
}

# DAD_HOME: a named handle on the kit, set as a Windows USER variable so EVERY Windows-launched shell -
# cmd, PowerShell, AND Git Bash (which inherits the Windows environment) - sees it. Projects and scripts
# can reference it without hard-coding the install path.
try {
  if ($sandbox) {
    [System.IO.File]::AppendAllText((Join-Path $sandbox "machine-env.txt"), "DAD_HOME=$root`n", (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  [sandbox] DAD_HOME=$root recorded to $(Join-Path $sandbox 'machine-env.txt') (registry untouched)" -ForegroundColor Yellow
  } else {
  [Environment]::SetEnvironmentVariable("DAD_HOME", $root, "User")
  }
  $env:DAD_HOME = $root
  Write-Host "  set DAD_HOME=$root (User; inherited by cmd, PowerShell, and Git Bash)" -ForegroundColor Green
} catch { Write-Host "  could not set DAD_HOME: $($_.Exception.Message)" -ForegroundColor Yellow }

# Git Bash reach. The Bash TOOL runs non-interactively and inherits the Windows PATH above, so a NEW
# session already finds the `dad` shim. But an INTERACTIVE Git Bash whose ~/.bashrc rewrites PATH would
# lose it - so drop an idempotent, clearly-marked, removable block there too. Bash form of the path
# (D:\x -> /d/x); written LF (a CRLF .bashrc breaks bash).
try {
  if ($sandbox) {
    $bashHome = $sandbox     # seam: the .bashrc lives under the sandbox dir, never $env:HOME
  } else {
  $bashHome = if ($env:HOME) { $env:HOME } else { $env:USERPROFILE }
  }
  $bashrc = Join-Path $bashHome ".bashrc"
  $bashRoot = '/' + $root.Substring(0,1).ToLower() + ($root.Substring(2) -replace '\\','/')
  $begin = "# >>> DrDad >>>"; $end = "# <<< DrDad <<<"
  # A prior managed block under EITHER product name, so that a block written under the previous name is
  # REPLACED and never stacked (S52 AC4, DESIGN R8). \1: a block ends at the end marker of its OWN name, so
  # a begin marker with no end (a hand-damaged file) cannot swallow the user's lines up to the next block.
  # Each marker must be a WHOLE LINE (trailing blanks and a CR allowed): marker text that is only mentioned
  # inside a line - an echo, a comment - is the user's text. Single-quoted: it holds regex '$' anchors.
  $anyBlock = '(?ms)\r?\n?^# >>> (DrDad|DAD-kit) >>>[ \t]*\r?$.*?^# <<< \1 <<<[ \t]*\r?$\n?'   # pre-0.62.0: the old name is matched on purpose - installs made before 0.62.0 wrote the block under it
  $block = "$begin`nexport DAD_HOME=`"$bashRoot`"`ncase `":`$PATH:`" in *`":`$DAD_HOME:`"*) ;; *) export PATH=`"`$DAD_HOME:`$PATH`";; esac`n$end`n"
  $existing = if (Test-Path $bashrc) { [System.IO.File]::ReadAllText($bashrc) } else { "" }
  # strip every prior managed block (either name), then append the fresh one (idempotent)
  $stripped = [regex]::Replace($existing, $anyBlock, "`n")
  $stripped = $stripped.TrimEnd("`r","`n")
  $out = if ($stripped) { $stripped + "`n`n" + $block } else { $block }
  [System.IO.File]::WriteAllText($bashrc, ($out -replace "`r`n","`n"), (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "  updated $bashrc (DrDad block: exports DAD_HOME + adds it to PATH for interactive Git Bash)" -ForegroundColor Green
} catch { Write-Host "  could not update ~/.bashrc (Git Bash): $($_.Exception.Message) - not fatal; the Windows PATH already covers the Bash tool" -ForegroundColor Yellow }

if ($mode -ne 'Cloud') {
  Write-Host "`n== 8) Tune Ollama for the GPU ==" -ForegroundColor Cyan
  Write-Host "  This step sets user-scope OLLAMA_FLASH_ATTENTION, OLLAMA_KV_CACHE_TYPE and OLLAMA_KEEP_ALIVE and restarts Ollama." -ForegroundColor Yellow
  if ($sandbox) {
    Write-Host "  SKIP (sandbox): ollama-tuning.ps1 (user-scope OLLAMA_FLASH_ATTENTION / OLLAMA_KV_CACHE_TYPE / OLLAMA_KEEP_ALIVE and the Ollama restart)" -ForegroundColor Yellow
  } else {
  & (Join-Path $root "ollama-tuning.ps1")
  }
}

# GitHub Copilot CLI is a SECOND harness that runs the same two guard scripts. Opt-in, additive: the
# Claude Code wiring above is untouched, so a machine can run both.
# R40(b): report when copilot is present or opted in; ask before updating; NEVER install it when absent.
if ((Have copilot) -or $CopilotCli) {
  $cpInstalled = Get-HarnessVersion copilot
  $cpLatest = Get-LatestVersion "@github/copilot"
  Write-HarnessReport -Name "copilot-cli" -Installed $cpInstalled -Latest $cpLatest -Measured $CopilotMeasuredVersion
  if ($cpInstalled -and $cpLatest -and ((Compare-HarnessVersion $cpInstalled $cpLatest) -lt 0)) {
    Write-Host "  [harness] update available: $cpInstalled -> $cpLatest"
    if ($sandbox) { Write-Host "  SKIP (sandbox): npm install -g @github/copilot" -ForegroundColor Yellow }
    else {
    if (Read-Consent "  update Copilot CLI now? [y/N]" $false) { npm install -g @github/copilot }
    }
  }
} else {
  Write-Host "[harness] copilot-cli   skipped (not installed; use -CopilotCli to opt in)"
}
if ($CopilotCli) {
  Write-Host "`n== 9) Install GitHub Copilot CLI hooks ==" -ForegroundColor Cyan
  if (-not (Have copilot)) {
    Write-Host "  [warn] 'copilot' not on PATH - installing the hooks anyway; they activate once you" -ForegroundColor Yellow
    Write-Host "         run 'npm install -g @github/copilot' (needs Node 22+)." -ForegroundColor Yellow
  } else {
    # C2f: LOUD at setup, never at runtime. C2a-C2e are true of $CopilotMeasuredVersion and of nothing else,
    # and a harness that changed any of them breaks the gates SILENTLY - so say so here, where setup is
    # inspected. A WARN, not a stop: an unmeasured version is a known-unknown, not a known-broken.
    $cv = ""
    try { $cv = ((copilot --version 2>&1 | Out-String) -split "`n" | Select-Object -First 1).Trim() } catch { }
    # EXTRACT the version, then compare for EQUALITY. A substring/-match test is silently wrong here:
    # "1.0.890" and "11.0.89" both CONTAIN "1.0.89", so an unmeasured harness would report [ok] and C2f's
    # only drift mechanism would defeat itself - the exact silent-failure class this contract exists to stop.
    $cvNum = ""
    $vm = [regex]::Match($cv, '\d+(\.\d+)+')
    if ($vm.Success) { $cvNum = $vm.Value }
    if ($cvNum -and ($cvNum -ne $CopilotMeasuredVersion)) {
      Write-Host "  [warn] DESIGN.md contract C2 was measured against Copilot CLI $CopilotMeasuredVersion." -ForegroundColor Yellow
      Write-Host "         You are running: $cv" -ForegroundColor Yellow
      Write-Host "         Hook location, event casing and the Stop block contract may have changed - and a" -ForegroundColor Yellow
      Write-Host "         mismatch fails SILENTLY (the gate just stops firing). Re-measure C2a-C2e before" -ForegroundColor Yellow
      Write-Host "         trusting these gates. Installing anyway." -ForegroundColor Yellow
    } elseif ($cvNum) {
      Write-Host "  [ok]   Copilot CLI matches the measured contract version ($CopilotMeasuredVersion)" -ForegroundColor Green
    }
  }
  # USER-level only. Copilot CLI's DOCUMENTED repo-level location (.github/hooks/*.json) silently loads
  # nothing on 1.0.89 - measured 2026-09-29 - and its parser skips unrecognised keys without an error, so
  # an installer that followed the docs would report success and wire a hook that never fires.
  $copilotHooks = Join-Path $env:USERPROFILE ".copilot\hooks"
  New-Item -ItemType Directory -Force $copilotHooks | Out-Null
  $cdst = Join-Path $copilotHooks "dad.json"
  if (Test-Path $cdst) { Copy-Item $cdst "$cdst.bak" -Force; Write-Host "  existing dad.json -> dad.json.bak" -ForegroundColor Yellow }
  $cj = Get-Content (Join-Path $root "copilot-hooks.json") -Raw | ConvertFrom-Json
  # Same placeholder rewrite as settings.json, and for the same reason: do it on the PARSED object,
  # because JSON doubles backslashes and a text replace of C:\Projects\... matches nothing on disk.
  # Copilot puts the command under 'bash'/'powershell' keys rather than Claude Code's 'command'.
  try {
    foreach ($evt in $cj.hooks.PSObject.Properties.Name) {
      foreach ($h in $cj.hooks.$evt) {
        if ($h.bash)       { $h.bash       = Convert-DevPath $h.bash $root }
        if ($h.powershell) { $h.powershell = Convert-DevPath $h.powershell $root }
      }
    }
  } catch { }
  Write-NoBom $cdst ($cj | ConvertTo-Json -Depth 10)
  Write-Host "  wrote $cdst"
  $ccmd = ""
  try {
    $ccmd = ($cj.hooks.PSObject.Properties.Name | ForEach-Object { $cj.hooks.$_ } |
             ForEach-Object { @($_.bash) + @($_.powershell) }) -join " "
  } catch { }
  # dad-guard-copilot, NOT dad-guard: Copilot ignores exit code 2 and discards stdout with it, so
  # dad-guard.ps1 wired directly would emit the right JSON and still be ignored - the close-out gates
  # would quietly go back to being model-optional. The adapter re-emits the verdict with exit 0.
  if ($ccmd -match 'dad-guard-copilot') { Write-Host "  Stop hook: dad-guard-copilot.ps1 (adapts dad-guard's verdict to Copilot's JSON+exit-0 contract)" -ForegroundColor Green }
  else { Write-Host "  WARNING: no Copilot Stop hook - the close-out gates are model-optional under Copilot" -ForegroundColor Yellow }
  if ($ccmd -match 'dad-loopguard') { Write-Host "  PreToolUse hook: dad-loopguard.ps1 (unchanged - Copilot honors exit 2 for tool calls)" -ForegroundColor Green }
  else { Write-Host "  WARNING: no Copilot PreToolUse hook - a subagent can repeat one failing command indefinitely" -ForegroundColor Yellow }
  Write-Host "  Copilot CLI subagents ARE covered: its PreToolUse fires for a subagent's own tool calls." -ForegroundColor Cyan
  Write-Host "  RESTART Copilot CLI - it loads hooks at startup." -ForegroundColor Yellow
}

# OpenCode (S82 T82.6, contract C15, R69): explicit and additive, like -CopilotCli. NOTHING here runs without -OpenCode, even
# when opencode is on PATH, and nothing above is changed by it. The user-level folder is C15 (b): <XDG_CONFIG_HOME>\opencode when
# that variable is set, else %USERPROFILE%\.config\opencode. A user-level plugin's hooks run before a project plugin's (C15 (e)).
if ($OpenCode) {
  Write-Host "`n== 10) Install OpenCode commands, agents and gate plugin ==" -ForegroundColor Cyan
  $ocBase = if ($env:XDG_CONFIG_HOME) { Join-Path $env:XDG_CONFIG_HOME "opencode" } else { Join-Path $env:USERPROFILE ".config\opencode" }
  Write-Host "  OpenCode user-level folder: $ocBase"
  # Measured-version warning (C15 Status), in the shape of the Copilot one: LOUD at setup, never a stop, equality not substring.
  $ocv = ""
  if (Have opencode) { $ocv = Get-HarnessVersion opencode }
  if (-not $ocv) {
    Write-Host "  [warn] 'opencode' not on PATH (or it printed no version) - installing the files anyway; they load when OpenCode starts." -ForegroundColor Yellow
  } elseif ($ocv -ne $OpenCodeMeasuredVersion) {
    Write-Host "  [warn] DESIGN.md contract C15 was measured against OpenCode $OpenCodeMeasuredVersion." -ForegroundColor Yellow
    Write-Host "         You are running: $ocv" -ForegroundColor Yellow
    Write-Host "         Folder names, the plugin hooks and the refusal by throw may have changed - and a mismatch" -ForegroundColor Yellow
    Write-Host "         fails SILENTLY (the gate just stops firing). Re-measure C15 before trusting these gates. Installing anyway." -ForegroundColor Yellow
  } else {
    Write-Host "  [ok]   OpenCode matches the measured contract version ($OpenCodeMeasuredVersion)" -ForegroundColor Green
  }
  # A same-named file the owner wrote by hand is kept as <name>.md.bak before the generated one replaces it. A file this
  # generator wrote (its note line) is simply regenerated. Files of a source command since REMOVED are left where they are.
  # "Is this existing file the kit's?" - the SAME two rules as $isOurs in uninstall.ps1 (Remove-OpenCodeGenerated); keep the two
  # textually parallel. A command/agent is ours only when the note is the first line after the closing --- of the leading
  # frontmatter; the plugin only when the file STARTS with the marker. A hand-written file that merely quotes either is NOT ours.
  $ocIsOurs = {
    param([string]$p, [bool]$plugin)
    $t = [System.IO.File]::ReadAllText($p)
    if ($plugin) { return $t.StartsWith('// dad-gates.js - the DrDad gate adapter') }
    $ls = $t -split "`r?`n"
    if ($ls.Count -lt 3 -or $ls[0].TrimEnd() -ne '---') { return $false }
    for ($i = 1; $i -lt $ls.Count - 1; $i++) {
      if ($ls[$i].TrimEnd() -eq '---') { return [regex]::IsMatch($ls[$i + 1], '^NOTE: generated by opencode-gen\.ps1\b') }
    }
    return $false
  }
  foreach ($kind in @("commands", "agents")) {
    foreach ($sf in @(Get-ChildItem -LiteralPath (Join-Path $root "global\$kind") -Filter "*.md" -File)) {
      $ocDest = Join-Path $ocBase "$kind\$($sf.Name)"
      if ((Test-Path -LiteralPath $ocDest -PathType Leaf) -and -not (& $ocIsOurs $ocDest $false)) {
        Copy-Item -LiteralPath $ocDest -Destination "$ocDest.bak" -Force
        Write-Host "  existing $kind\$($sf.Name) is not generated -> $($sf.Name).bak" -ForegroundColor Yellow
      }
    }
  }
  # The generator is all-or-nothing: a bad source or tool name writes NO file, and the install stops here with its message.
  # Run with & so its own param names ($Mode ...) never reach this script's variables.
  & (Join-Path $root "opencode-gen.ps1") -Source $root -OutDir $ocBase -Mode $mode
  if ($LASTEXITCODE -ne 0) { Write-Host "ERROR: opencode-gen.ps1 failed (exit $LASTEXITCODE); no OpenCode file was written by it" -ForegroundColor Red; exit 1 }
  # The generated text carries the dev-path placeholder where the Claude-side source does (scaffold.md names the kit
  # folder): rewrite it to this kit's folder, exactly as step 6 does for the Claude copies.
  $ocFixed = 0
  foreach ($kind in @("commands", "agents")) {
    foreach ($sf in @(Get-ChildItem -LiteralPath (Join-Path $root "global\$kind") -Filter "*.md" -File)) {
      $ocDest = Join-Path $ocBase "$kind\$($sf.Name)"
      $t0 = [System.IO.File]::ReadAllText($ocDest)
      $t1 = Convert-DevPath $t0 $root
      if ($t1 -ne $t0) { Write-NoBom $ocDest $t1; $ocFixed++ }
    }
  }
  if ($ocFixed) { Write-Host "  dev-path placeholder rewritten in $ocFixed generated file(s)" }
  # The plugin: a JS string literal holds the shim path with every backslash doubled, so the placeholder is matched and
  # the new path written in that doubled form (Convert-DevPath would match nothing). The shim itself is NOT copied: it finds
  # dad-guard.ps1 and dad-loopguard.ps1 beside itself, so it stays in this kit folder, as the Copilot hook scripts do.
  $ocPlugins = Join-Path $ocBase "plugins"
  New-Item -ItemType Directory -Force $ocPlugins | Out-Null
  $pj = [System.IO.File]::ReadAllText((Join-Path $root "opencode\dad-gates.js"))
  $eitherJs = [regex]::Escape($old.Replace('\', '\\')) + '|' + [regex]::Escape($oldPre.Replace('\', '\\'))
  $pj2 = [regex]::Replace($pj, $eitherJs, $root.Replace('\', '\\').Replace('$', '$$'))
  $shimJs = (Join-Path $root "dad-guard-opencode.ps1").Replace('\', '\\')
  if (-not $pj2.Contains($shimJs)) { Write-Host "ERROR: opencode\dad-gates.js does not name the shim after the path rewrite" -ForegroundColor Red; exit 1 }
  # A same-named plugin the owner wrote by hand (no kit marker line) is kept as dad-gates.js.bak, like a hand-written command.
  $ocPlugDest = Join-Path $ocPlugins "dad-gates.js"
  if ((Test-Path -LiteralPath $ocPlugDest -PathType Leaf) -and -not (& $ocIsOurs $ocPlugDest $true)) {
    Copy-Item -LiteralPath $ocPlugDest -Destination "$ocPlugDest.bak" -Force
    Write-Host "  existing plugins\dad-gates.js is not the kit's -> dad-gates.js.bak" -ForegroundColor Yellow
  }
  Write-NoBom $ocPlugDest $pj2
  Write-Host "  wrote $(Join-Path $ocPlugins 'dad-gates.js') (shim: $(Join-Path $root 'dad-guard-opencode.ps1'))"
  Write-Host "  RESTART OpenCode - it loads plugins at startup. Commands run by name through the plugin API; see the README harness table for what is not at parity." -ForegroundColor Yellow
}

Write-Host "`n== DONE ==" -ForegroundColor Green
$ollamaLineBasalt = if ($WithOllamaModels) { 'ollama: embedding, vision and chat models pulled (-WithOllamaModels).' } else { 'ollama: embedding and vision models only - chat models not pulled (-WithOllamaModels pulls them).' }
$ollamaNote = 'NOTE: -WithOllamaModels changes nothing on an Ollama selection - the chat models are pulled already.'
if ($basaltHybrid -or $basaltLocal) {
  $startCmd = "Set-Location `"$($srvSel.Dir)`"; .\$($basaltEntry.exe) " + ([string]$basaltEntry.startArgs).Replace('{config}', "`"$basaltCfgPath`"")
  if ($basaltHybrid) {
    Write-Host "mode: Hybrid (Basalt) - local_generate answered by Basalt v$($ready.Version) at $($basaltEntry.baseUrl)$($basaltEntry.draftPath), model $($dm5.serverName). Start it: $startCmd" -ForegroundColor Green
    Write-Host $ollamaLineBasalt -ForegroundColor Green
  } else {
    Write-Host "mode: Local (Basalt) - Basalt v$($ready.Version) at $($basaltEntry.baseUrl), model $($dm5.serverName) [$($dm5.alias)]. Start it: $startCmd. Context $($dm5.maxContext): Claude Code assumes 1M and will not compact before it." -ForegroundColor Green
    Write-Host "vision: a Basalt started without --vision cannot read images - an image read fails with `"API Error: 400 this server was started without image input (--vision), so it cannot read images`" (docs/measurements/basalt-local-fishtank-20261216.md). The kit does not add --vision; working vision on Basalt is UNMEASURED." -ForegroundColor Green
  }
}
if ($Hybrid) {
  Write-Host "MODE = HYBRID (Anthropic API agent loop + local 5080 tools) [$modeReason]. DEFAULT = $defCloud (alias '$defAlias')." -ForegroundColor Green
  if ($WithOllamaModels -and -not $basaltHybrid -and $srvSel.Server -ne 'basalt') { Write-Host $ollamaNote -ForegroundColor Yellow }
  Write-Host "The 5080 runs: semantic RAG (search/corpus), describe_image (UI review), AND local_generate - the" -ForegroundColor Green
  Write-Host "cloud model's drudge co-processor for implementation guesses + test data (LOCALTOOLS_HYBRID=1)." -ForegroundColor Green
  Write-Host "Switch cloud tiers with use-model: $cloudTiers." -ForegroundColor Green
  Write-Host "Next: 1) make sure Claude Code is logged in (run 'claude' once if unsure) and Ollama is running." -ForegroundColor Green
  Write-Host "      2) RESTART Claude Code - hooks load at startup, and the MCP server picks up LOCALTOOLS_HYBRID." -ForegroundColor Green
  Write-Host "      3) Open a project in VS Code; the cloud model can now call local_generate for drafts + test data." -ForegroundColor Green
  Write-Host "      Verify with 'dad doctor' - it reports the local co-processor and lists local_generate." -ForegroundColor Cyan
} elseif ($mode -eq 'Cloud') {
  Write-Host "MODE = CLOUD (Anthropic API) [$modeReason]. DEFAULT = $defCloud (alias '$defAlias')." -ForegroundColor Green
  Write-Host "Switch tiers with use-model:  $cloudTiers." -ForegroundColor Green
  Write-Host "Cost: run bulk on a cheaper alias, 'use-model quality' for the hard parts; prompt caching is automatic." -ForegroundColor Cyan
  Write-Host "Your GPU is still used: local-tools RAG (search/corpus/describe_image) runs on Ollama if present." -ForegroundColor Cyan
  Write-Host "Next: 1) make sure Claude Code is logged in - it uses your normal Anthropic auth (run 'claude' once if unsure)." -ForegroundColor Green
  Write-Host "      2) RESTART Claude Code - hooks (the dad-guard stop guard) load at startup." -ForegroundColor Green
  Write-Host "      3) Open a project in VS Code, run /scaffold then index_datasheets (RAG needs Ollama: without it search_datasheets and indexing fail, only dad docs-find falls back to a literal scan)." -ForegroundColor Green
  Write-Host "Local resilience mode: install.cmd -Local" -ForegroundColor Cyan
} else {
  # The Local closing lines read the manifest, as the Cloud and Hybrid ones do (S51 AC4): the default entry,
  # every alias, and the base tags of the entries install does not pull by itself (autoPull false). Computed
  # HERE because the Cloud variables above are set only inside 'if ($cloudLoop)'. No model name is typed in:
  # if the manifest has no default entry, the name is the one step 7 just wrote to settings.json.
  $mfl = Get-Content (Join-Path $root "models.json") -Raw | ConvertFrom-Json
  $defLocal = @($mfl.models | Where-Object { $_.default }) | Select-Object -First 1
  $defLocalName = if ($defLocal -and $defLocal.name) { $defLocal.name } else { "$($s.env.ANTHROPIC_MODEL)" }
  $defLocalAlias = if ($defLocal -and $defLocal.alias) { " (alias '$($defLocal.alias)')" } else { "" }
  $localAliases = @($mfl.models | ForEach-Object { $_.alias }) -join " / "
  $optionalPulls = @($mfl.models | Where-Object { -not $_.autoPull } | ForEach-Object { "$($_.from) ($($_.alias))" }) -join ", "
  # T79.3/C12: Local on Ollama says so in C12's words (name and alias from the manifest default, no literal); Basalt printed its own line above.
  if (-not $basaltLocal) {
    $defLocalAliasBare = if ($defLocal -and $defLocal.alias) { [string]$defLocal.alias } else { "" }
    Write-Host "mode: Local (Ollama) - model $defLocalName [$defLocalAliasBare]." -ForegroundColor Green
  }
  Write-Host "MODE = LOCAL (Ollama redirect; the offline switches are set in every mode) [$modeReason]" -ForegroundColor Green
  if ($WithOllamaModels -and $srvSel.Server -ne 'basalt') { Write-Host $ollamaNote -ForegroundColor Yellow }
  if (-not $basaltLocal) { Write-Host "DEFAULT model = $defLocalName$defLocalAlias. Switch with use-model.cmd: $localAliases." -ForegroundColor Green }
  Write-Host "Next: 1) RESTART Ollama (quit from tray, reopen) so tuning + the new models are live." -ForegroundColor Green
  Write-Host "      2) RESTART Claude Code - hooks (the dad-guard stop guard) load at startup." -ForegroundColor Green
  Write-Host "      3) Open a project folder in VS Code, run /scaffold then index_datasheets." -ForegroundColor Green
  if ($optionalPulls) { Write-Host "      Optional pulls ('ollama pull <tag>'), then re-run: $optionalPulls." -ForegroundColor Cyan }
  Write-Host "Switch to the cloud with: install.cmd -Cloud" -ForegroundColor Cyan
}
