# uninstall.ps1 - reverse what install.ps1 did to %USERPROFILE%\.claude (and \.copilot\hooks).
# Default: remove the kit's commands/agents, restore settings.json from its .bak, and remove the
#          Copilot CLI hook file (dad.json) that install.ps1 -CopilotCli writes.
#          It also removes the files install.ps1 -OpenCode generated (recognised by content, never by name alone), and
#          the plugin, from the OpenCode user-level folder; a hand-written file there stays (see -OpenCodeDir).
# -Full:   also remove the Ollama -cc model variants and the OLLAMA_* tuning env vars (sandboxable with
#          -OllamaCommand / -EnvTarget, see the parameters; under -ClaudeDir neither is touched by default).
# Never removes: the kit folder, the npm Claude Code CLI, or the VS Code extension (manual).
#
# Usage:  powershell -ExecutionPolicy Bypass -File .\uninstall.ps1 [-Full]

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
param(
  [switch]$Full,
  # -ClaudeDir exists so the teardown can be TESTED. It was previously asserted by grepping this file for
  # the string "Remove('Stop')", which pinned an implementation detail: generalising the removal to cover
  # a second hook event broke the test while improving the code. A gate that cannot be run is prose.
  [string]$ClaudeDir = "",
  # -CopilotDir is the same idea for the Copilot CLI hooks dir (install.ps1 -CopilotCli writes dad.json
  # there). Same reason: the removal has to be runnable against a sandbox instead of the real machine.
  [string]$CopilotDir = "",
  # -OpenCodeDir is the same idea for the OpenCode user-level folder (install.ps1 -OpenCode writes there; S82 T82.7). Without
  # it the folder is <XDG_CONFIG_HOME>\opencode, else %USERPROFILE%\.config\opencode (C15 (b)) - EXCEPT under -ClaudeDir (a
  # sandboxed run), where the OpenCode teardown is skipped unless -OpenCodeDir names a folder: the default would be the REAL one.
  [string]$OpenCodeDir = "",
  # -OllamaCommand and -EnvTarget scope the -Full block the way -ClaudeDir scopes the rest (S1, DESIGN R35).
  # -OllamaCommand is the program that lists and removes models (default: the real 'ollama' on PATH);
  # -EnvTarget is where the three OLLAMA_* variables are unset: 'User' (the real default) or 'Process'
  # (the running process only - what a test passes). Under -ClaudeDir (a sandbox) -Full touches NEITHER the
  # real ollama NOR the real User variables unless the caller names a fake command / a non-User target.
  [string]$OllamaCommand = "",
  [ValidateSet('','User','Process')][string]$EnvTarget = ""
)
$ErrorActionPreference = "Stop"
$claude = if ($ClaudeDir) { $ClaudeDir } else { Join-Path $env:USERPROFILE ".claude" }
$copilotHooks = if ($CopilotDir) { $CopilotDir } else { Join-Path $env:USERPROFILE ".copilot\hooks" }

# The -cc model names -Full removes: every variant models.json declares PLUS every name in its 'retired'
# list - a model the manifest no longer builds (S51) must still be removable, or it is left on disk with
# nothing in the kit that knows about it. Reads the manifest and changes nothing, so the suite checks this
# list by calling the function, without running a teardown.
function Get-FullRemovalModelNames([string]$ManifestPath) {
  if (-not (Test-Path -LiteralPath $ManifestPath)) { return @() }
  $mf = Get-Content -LiteralPath $ManifestPath -Raw | ConvertFrom-Json
  $names = @($mf.models | ForEach-Object { $_.name }) + @($mf.retired | ForEach-Object { $_.name })
  return @($names | Where-Object { $_ } | Select-Object -Unique)
}

# The text of a .bashrc with every managed block install.ps1 wrote removed - under EITHER product name
# (S52 AC4). A function that only transforms text, so the suite checks the strip by calling it: the section
# that uses it is skipped under -ClaudeDir and must never be run against a real profile by a test.
# \1: a block ends at the end marker of its OWN name. Each marker must be a WHOLE LINE (trailing blanks and
# a CR allowed), so marker text that is only mentioned inside a line stays. The pattern is the same text as
# install.ps1's $anyBlock - the suite compares the two.
function Remove-KitBashrcBlock([string]$Text) {
  return [regex]::Replace($Text, '(?ms)\r?\n?^# >>> (DrDad|DAD-kit) >>>[ \t]*\r?$.*?^# <<< \1 <<<[ \t]*\r?$\n?', "`n")   # pre-0.62.0: the old name is matched on purpose - a block written by an install made before 0.62.0 is still removed
}

# Keep these lists in sync with install.ps1 (global\commands and global\agents).
$commands = @("scaffold","research","document","design","taskmap","proto","spec","build","assets","tidy","stories","diagram","audit","grade","retro","corpus","assess","change","site","ftux")
$agents   = @("requirements-agent","architect-agent","taskmap-agent","dev-agent","grade-agent","qa-agent","doc-researcher","research-agent","survey-agent","ui-agent","ux-agent","playtest-agent","security-agent","deploy-agent","hygiene-agent","scribe-agent","librarian-agent","corpus-agent","codebase-analyst")
# Retired names, so a teardown also clears anything an older kit installed. Append-only.
$commands += @("forge","scribe","blueprint","librarian","plan")
$agents   += @("planner-agent")

Write-Host "== Removing kit commands ==" -ForegroundColor Cyan
foreach ($c in $commands) {
  $p = Join-Path $claude "commands\$c.md"
  if (Test-Path $p) { Remove-Item $p -Force; Write-Host "  removed commands\$c.md" }
}

Write-Host "== Removing kit agents ==" -ForegroundColor Cyan
foreach ($a in $agents) {
  $p = Join-Path $claude "agents\$a.md"
  if (Test-Path $p) { Remove-Item $p -Force; Write-Host "  removed agents\$a.md" }
}

# T78.8 (S78, C12 Teardown): take back what a Hybrid + Basalt install wrote - the four/five env values and the
# generated config. Never the Basalt folder, its .venv or a pack: only the one drdad_basalt_config.json file.
function Get-BasaltRecord([string]$SettingsPath) {
  $r = @{ Basalt = $false; Dir = "" }
  if (-not (Test-Path -LiteralPath $SettingsPath)) { return $r }
  try {
    $e = (Get-Content -LiteralPath $SettingsPath -Raw | ConvertFrom-Json).env
    if ($e -and $e.DRDAD_LOCAL_SERVER -eq 'basalt') { $r.Basalt = $true }
    if ($e -and $e.DRDAD_BASALT_DIR) { $r.Dir = [string]$e.DRDAD_BASALT_DIR }
  } catch { }
  return $r
}
function Remove-BasaltSettingsEnv([string]$SettingsPath, [bool]$BasaltRecorded) {
  if (-not (Test-Path -LiteralPath $SettingsPath)) { return }
  try {
    $s = Get-Content -LiteralPath $SettingsPath -Raw | ConvertFrom-Json
    if (-not $s.env) { return }
    $names = @('DRDAD_LOCAL_SERVER', 'DRDAD_BASALT_DIR', 'DRDAD_BASALT_PACK', 'LOCALTOOLS_DRAFT_URL')
    if ($BasaltRecorded -or $s.env.DRDAD_LOCAL_SERVER -eq 'basalt') { $names += 'LOCALTOOLS_DRAFT_MODEL' }
    $gone = @()
    foreach ($n in $names) {
      if ($s.env.PSObject.Properties.Name -contains $n) { $s.env.PSObject.Properties.Remove($n); $gone += $n }
    }
    # T79.7 (S79 AC8): a Local install on Basalt also wrote the base URL and the two model values. Take back only a value that
    # EQUALS Basalt's own (models.json), so an Ollama URL or an owner's model name is never touched.
    if ($BasaltRecorded -or $s.env.DRDAD_LOCAL_SERVER -eq 'basalt') {
      $bs = $null
      try { $bs = @((Get-Content -LiteralPath (Join-Path $PSScriptRoot "models.json") -Raw | ConvertFrom-Json).servers | Where-Object { $_.id -eq 'basalt' })[0] } catch { }
      if ($bs) {
        $served = @($bs.models | ForEach-Object { [string]$_.serverName })
        if (($s.env.PSObject.Properties.Name -contains 'ANTHROPIC_BASE_URL') -and ([string]$s.env.ANTHROPIC_BASE_URL -eq [string]$bs.baseUrl)) {
          $s.env.PSObject.Properties.Remove('ANTHROPIC_BASE_URL'); $gone += 'ANTHROPIC_BASE_URL'
        }
        foreach ($n in @('ANTHROPIC_MODEL', 'ANTHROPIC_SMALL_FAST_MODEL')) {
          if (($s.env.PSObject.Properties.Name -contains $n) -and ($served -contains [string]$s.env.$n)) { $s.env.PSObject.Properties.Remove($n); $gone += $n }
        }
      }
    }
    if ($gone.Count -gt 0) {
      [System.IO.File]::WriteAllText($SettingsPath, ($s | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "  removed the Basalt env values: $($gone -join ', ')"
    }
  } catch { Write-Host "  could not edit settings.json - remove the DRDAD_BASALT_* / LOCALTOOLS_DRAFT_URL values by hand" -ForegroundColor Yellow }
}

Write-Host "== Restoring settings.json ==" -ForegroundColor Cyan
$settings = Join-Path $claude "settings.json"
$bak = "$settings.bak"
$basaltBefore = Get-BasaltRecord $settings
$basaltAfter = $basaltBefore
if (Test-Path $bak) {
  Copy-Item $bak $settings -Force
  Write-Host "  restored settings.json from settings.json.bak"
  $basaltAfter = Get-BasaltRecord $settings
  Remove-BasaltSettingsEnv $settings ($basaltBefore.Basalt -or $basaltAfter.Basalt)
} else {
  Remove-BasaltSettingsEnv $settings $basaltBefore.Basalt
  Write-Host "  no settings.json.bak found - leaving settings.json as-is." -ForegroundColor Yellow
  # Mode-accurate: only a LOCAL install's settings carry the Ollama base-URL redirect (its presence is how
  # use-model and dad-doctor read the mode); a Cloud or Hybrid install's settings have no redirect.
  $leftRaw = if (Test-Path $settings) { Get-Content $settings -Raw } else { "" }
  if ($leftRaw -match 'ANTHROPIC_BASE_URL') {
    Write-Host "  (It redirects Claude Code to local Ollama - a Local install; delete/edit it by hand to get defaults back.)" -ForegroundColor Yellow
  } else {
    Write-Host "  (It has no Ollama redirect - a Cloud or Hybrid install - but still holds the kit's env switches and model pin; edit it by hand to get defaults back.)" -ForegroundColor Yellow
  }
  # But DO drop the Stop hook. Uninstalling removes dad-guard.ps1's folder from the picture; a hook left
  # pointing at a deleted script would fire on every single turn and fail.
  if (Test-Path $settings) {
    try {
      $s = Get-Content $settings -Raw | ConvertFrom-Json
      # Every hook event, not just Stop - 0.19.3 added a PreToolUse hook (dad-loopguard), and one left
      # behind would fire on every single tool call and fail once this folder is gone.
      $all = @()
      try {
        $all = @($s.hooks.PSObject.Properties.Name | ForEach-Object { $s.hooks.$_ } |
                 ForEach-Object { $_.hooks } | ForEach-Object { $_.command })
      } catch { }
      if (($all -join " ") -match 'dad-guard|dad-loopguard') {
        foreach ($evt in @($s.hooks.PSObject.Properties.Name)) {
          $cmds = @()
          try { $cmds = @($s.hooks.$evt | ForEach-Object { $_.hooks } | ForEach-Object { $_.command }) } catch { }
          if (($cmds -join " ") -match 'dad-guard|dad-loopguard') { $s.hooks.PSObject.Properties.Remove($evt) }
        }
        if (-not $s.hooks.PSObject.Properties.Name) { $s.PSObject.Properties.Remove('hooks') }
        [System.IO.File]::WriteAllText($settings, ($s | ConvertTo-Json -Depth 10), (New-Object System.Text.UTF8Encoding($false)))
        Write-Host "  removed the DAD hooks (they would fail once this folder is gone)" -ForegroundColor Yellow
      }
    } catch { Write-Host "  could not edit settings.json - remove the 'hooks' block by hand" -ForegroundColor Yellow }
  }
}

Write-Host "== Removing the generated Basalt config ==" -ForegroundColor Cyan
$basaltCfgs = @(Join-Path $claude "drdad\basalt_config.json")
foreach ($d in @($basaltBefore.Dir, $basaltAfter.Dir)) { if ($d) { $basaltCfgs += (Join-Path $d "drdad_basalt_config.json") } }
foreach ($c in ($basaltCfgs | Select-Object -Unique)) {
  if (Test-Path -LiteralPath $c -PathType Leaf) { Remove-Item -LiteralPath $c -Force; Write-Host "  removed $c" }
}
Write-Host "== Removing GitHub Copilot CLI hooks ==" -ForegroundColor Cyan
# install.ps1 -CopilotCli writes dad.json here. Left behind, its two hooks would fire on every Copilot
# tool call and every stop and fail once this folder is gone - the same reason the Claude Code hooks are
# stripped above. Only touch the file if it actually references OUR guards, so a same-named file that
# someone else wrote is never deleted.
$cdad = Join-Path $copilotHooks "dad.json"
if ($ClaudeDir -and -not $CopilotDir) {
  # The scoping: a sandbox run (-ClaudeDir) never reaches the REAL Copilot hooks folder on its own - the default
  # above is %USERPROFILE%\.copilot\hooks. Five suite cases ran exactly that way until 2026-12-23 (owner's OK).
  Write-Host "  SKIP (sandbox): Copilot CLI hooks - -ClaudeDir is set and no -CopilotDir was given" -ForegroundColor DarkGray
} elseif (Test-Path $cdad) {
  try {
    $craw = Get-Content $cdad -Raw
    if ($craw -match 'dad-guard-copilot|dad-guard|dad-loopguard') {
      Remove-Item $cdad -Force
      Write-Host "  removed $cdad"
      $cbak = "$cdad.bak"
      if (Test-Path $cbak) { Copy-Item $cbak $cdad -Force; Write-Host "  restored dad.json from dad.json.bak" }
    } else {
      Write-Host "  $cdad is not ours (no DAD guard reference) - left alone" -ForegroundColor Yellow
    }
  } catch { Write-Host "  could not remove $cdad - delete it by hand" -ForegroundColor Yellow }
} else {
  Write-Host "  (no Copilot CLI hooks installed)"
}

# OpenCode (S82 T82.7, R69 (f), C15 (b)): take back what install.ps1 -OpenCode wrote, and ONLY that. Ownership is by CONTENT, never
# by name: a commands\*.md or agents\*.md file goes only when the line after its frontmatter is the generator's note, the plugin only when
# its first line is the kit's marker. A hand-written file of any name stays. The shim is not here: install never copied it (it
# stays in the kit folder). A <name>.bak that install kept for a hand-written same-name file goes back to <name>. A folder goes
# only when it is EMPTY afterwards (no recursive delete anywhere); every deletion is checked to lie inside the resolved folder.
function Remove-OpenCodeGenerated([string]$Base) {
  $baseFull = [System.IO.Path]::GetFullPath($Base).TrimEnd('\')
  if (-not (Test-Path -LiteralPath $baseFull -PathType Container)) { return }
  $script:ocHeader = $false
  $say = {
    param([string]$m)
    if (-not $script:ocHeader) { Write-Host "== Removing OpenCode generated files ($baseFull) ==" -ForegroundColor Cyan; $script:ocHeader = $true }
    Write-Host "  $m"
  }
  $inside = { param([string]$p) [System.IO.Path]::GetFullPath($p).StartsWith($baseFull + '\', [StringComparison]::OrdinalIgnoreCase) }
  # The SAME two rules as $ocIsOurs in install.ps1 step 10 (its .bak decision): keep the two textually parallel.
  $isOurs = {
    param([string]$p, [bool]$plugin)
    $t = [System.IO.File]::ReadAllText($p)
    if ($plugin) { return $t.StartsWith('// dad-gates.js - the DrDad gate adapter') }
    # The generator writes the note as the FIRST line after the closing --- of the leading frontmatter (commands and agents alike).
    # Only that spot counts: a hand-written file that quotes the note on a line of its own further down (a fenced example in a
    # doc) is not ours.
    $ls = $t -split "`r?`n"
    if ($ls.Count -lt 3 -or $ls[0].TrimEnd() -ne '---') { return $false }
    for ($i = 1; $i -lt $ls.Count - 1; $i++) {
      if ($ls[$i].TrimEnd() -eq '---') { return [regex]::IsMatch($ls[$i + 1], '^NOTE: generated by opencode-gen\.ps1\b') }
    }
    return $false
  }
  $plain = {
    param([string]$d)
    (Test-Path -LiteralPath $d -PathType Container) -and -not ((Get-Item -LiteralPath $d -Force).Attributes -band [System.IO.FileAttributes]::ReparsePoint)
  }
  $targets = @()   # @(folder-name, file-name, is-plugin)
  foreach ($kind in @('commands', 'agents')) {
    $dir = Join-Path $baseFull $kind
    if (-not (& $plain $dir)) { continue }
    foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter '*.md' -File -Force)) { if ($f.Extension -ceq '.md') { $targets += , @($kind, $f.Name, $false) } }
  }
  if (& $plain (Join-Path $baseFull 'plugins')) {
    if (Test-Path -LiteralPath (Join-Path $baseFull 'plugins\dad-gates.js') -PathType Leaf) { $targets += , @('plugins', 'dad-gates.js', $true) }
  }
  foreach ($t in $targets) {
    $p = Join-Path $baseFull "$($t[0])\$($t[1])"
    if (-not (& $inside $p)) { continue }
    try {
      if (-not (& $isOurs $p $t[2])) { continue }
      Remove-Item -LiteralPath $p -Force
      & $say "removed $($t[0])\$($t[1])"
      $b = "$p.bak"
      if ((Test-Path -LiteralPath $b -PathType Leaf) -and (& $inside $b)) {
        if (& $isOurs $b $t[2]) { & $say "$($t[0])\$($t[1]).bak is itself generated - left alone" }
        else { Move-Item -LiteralPath $b -Destination $p; & $say "restored $($t[0])\$($t[1]) from $($t[1]).bak" }
      }
    } catch { Write-Host "  could not remove $p - delete it by hand" -ForegroundColor Yellow }
  }
  foreach ($d in @('commands', 'agents', 'plugins', '')) {
    $dp = if ($d) { Join-Path $baseFull $d } else { $baseFull }
    if ((& $plain $dp) -and ($d -eq '' -or (& $inside $dp)) -and (@(Get-ChildItem -LiteralPath $dp -Force).Count -eq 0)) {
      try { Remove-Item -LiteralPath $dp; & $say "removed the empty folder $(if ($d) { $d } else { $baseFull })" } catch { }
    }
  }
}
$ocBase = ""
if ($OpenCodeDir) { $ocBase = $OpenCodeDir }
elseif ($ClaudeDir) { $ocBase = "" }   # sandbox run: the default folder is the REAL one - not touched
elseif ($env:XDG_CONFIG_HOME) { $ocBase = Join-Path $env:XDG_CONFIG_HOME "opencode" }
else { $ocBase = Join-Path $env:USERPROFILE ".config\opencode" }
if ($ocBase) { Remove-OpenCodeGenerated $ocBase }

if ($Full) {
  Write-Host "`n== -Full: removing model variants ==" -ForegroundColor Cyan
  # The scoping: a sandbox run (-ClaudeDir) never reaches the real ollama or the real User variables on its own.
  $ollamaCmd = if ($OllamaCommand) { $OllamaCommand } elseif ($ClaudeDir) { "" } else { "ollama" }
  $envTarget = if ($EnvTarget) { $EnvTarget } elseif ($ClaudeDir) { "" } else { "User" }
  if (-not $ollamaCmd) {
    Write-Host "  SKIP (sandbox): model removal - -ClaudeDir is set and no -OllamaCommand was given" -ForegroundColor DarkGray
  } elseif (Get-Command $ollamaCmd -ErrorAction SilentlyContinue) {
    $list = (& $ollamaCmd list | Out-String)
    # Variant names come from models.json so this never goes stale - current entries and retired ones.
    $variants = Get-FullRemovalModelNames (Join-Path $PSScriptRoot "models.json")
    foreach ($m in $variants) {
      if ($list -like "*$m*") { & $ollamaCmd rm $m; Write-Host "  removed $m" } else { Write-Host "  ($m not present)" }
    }
  } else { Write-Host "  ollama not found - skipped" -ForegroundColor Yellow }

  Write-Host "== -Full: removing Ollama tuning env vars ==" -ForegroundColor Cyan
  if (-not $envTarget) {
    Write-Host "  SKIP (sandbox): OLLAMA_* env vars - -ClaudeDir is set and no -EnvTarget was given" -ForegroundColor DarkGray
  } else {
    foreach ($v in @("OLLAMA_FLASH_ATTENTION","OLLAMA_KV_CACHE_TYPE","OLLAMA_KEEP_ALIVE")) {
      [Environment]::SetEnvironmentVariable($v, $null, $envTarget); Write-Host "  unset $v ($envTarget)"
    }
  }
}

# Reverse install's cross-shell wiring: the kit dir on PATH, DAD_HOME, and the ~/.bashrc block.
# $PSScriptRoot is the kit dir being uninstalled.
# SKIPPED when -ClaudeDir is set: that means we're being run against a SANDBOX (a test), and this section
# touches the REAL machine's User PATH / DAD_HOME / ~/.bashrc regardless of -ClaudeDir - unlike the
# commands/agents/settings.json section above, it has no per-target scope to sandbox. A test that wants
# this behavior covered needs its own dedicated mechanism; silently mutating whichever real machine happens
# to run the suite (dev box or CI) is not that.
if ($ClaudeDir) {
  Write-Host "== Skipping cross-shell wiring (PATH, DAD_HOME, ~/.bashrc): -ClaudeDir means this is a sandboxed run ==" -ForegroundColor DarkGray
} else {
Write-Host "== Removing cross-shell wiring (PATH, DAD_HOME, ~/.bashrc block) ==" -ForegroundColor Cyan
$root = $PSScriptRoot
try {
  $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
  if ($userPath) {
    $kept = ($userPath -split ';' | Where-Object { $_ -and ($_.TrimEnd('\') -ine $root.TrimEnd('\')) })
    $new = ($kept -join ';')
    if ($new -ne $userPath) { [Environment]::SetEnvironmentVariable("Path", $new, "User"); Write-Host "  removed $root from USER PATH" }
  }
} catch { Write-Host "  could not edit PATH: $($_.Exception.Message)" -ForegroundColor Yellow }
try {
  if ([Environment]::GetEnvironmentVariable("DAD_HOME", "User")) {
    [Environment]::SetEnvironmentVariable("DAD_HOME", $null, "User"); Write-Host "  unset DAD_HOME (User)"
  }
} catch { }
try {
  $bashHome = if ($env:HOME) { $env:HOME } else { $env:USERPROFILE }
  $bashrc = Join-Path $bashHome ".bashrc"
  if (Test-Path $bashrc) {
    $t = [System.IO.File]::ReadAllText($bashrc)
    $stripped = Remove-KitBashrcBlock $t
    if ($stripped -ne $t) {
      [System.IO.File]::WriteAllText($bashrc, ($stripped -replace "`r`n","`n"), (New-Object System.Text.UTF8Encoding($false)))
      Write-Host "  removed the DrDad block from ~/.bashrc"
    }
  }
} catch { }
}

Write-Host "`n== DONE ==" -ForegroundColor Green
Write-Host "Manual (not removed): the kit folder, npm '@anthropic-ai/claude-code', the VS Code extension." -ForegroundColor Green
Write-Host "Restart Claude Code so it stops loading the removed commands/agents." -ForegroundColor Green
