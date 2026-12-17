# dad-doctor.ps1 - readiness check for the DrDad stack. Read-only: it DIAGNOSES and points at the fixer,
# it never changes anything (same split as the librarian: inspect + route).
#
# Named dad-doctor, not /doctor, because Claude Code already owns the /doctor command.
#
#   dad-doctor.ps1                       check prerequisites + the kit + the global install
#   dad-doctor.ps1 -ProjectDir C:\src\App   also check that project's wiring
#
# Exit code: 0 = no FAILs (warnings are fine), 1 = at least one FAIL.

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
param([string]$ProjectDir = "", [switch]$PrunePermissions, [string]$PlanOut = "")
$ErrorActionPreference = "Continue"     # this script probes things that are ALLOWED to be missing
$kit = $PSScriptRoot
. (Join-Path $kit "docs-dir.ps1")

# --- permission allow-rules: what is clutter, and what is too broad (0.61.0, issue 16 option B) ---
# ONE-OFF: a Bash rule that is a frozen snapshot of one command line - it will never match again.
# BROAD:   a wildcard straight after a shell, an interpreter-of-shells or a network/delete tool, or a
#          Read of a whole drive. "Bash(cmd.exe *)" approves every command there is; one project's list held
#          Bash(curl *), Bash(cmd.exe *), Bash(wsl *) and rm -rf prefixes among about 180 accumulated rules.
# Not broad: "Bash(dotnet:*)", "Bash(git:*)" and the like - one named tool, which is what the kit's own
# global list grants (powershell and python are granted there too, so they are not flagged here).
function Get-PermissionPlan([string]$settingsPath) {
  $o = [System.IO.File]::ReadAllText($settingsPath) | ConvertFrom-Json
  $allow = @(); if ($o.permissions -and $o.permissions.allow) { $allow = @($o.permissions.allow) }
  $broadRx = '^(?i)(Bash\((cmd|cmd\.exe|wsl|wsl\.exe|bash|sh|curl|wget|rm|del|rmdir|Remove-Item)([ :]|\.exe[ :])(-[A-Za-z]+[ :])*\*\)|Read\(/{1,2}[a-z](/{1,2}|:)?\*\*\))$'
  $durableRx = '^Bash\([A-Za-z0-9_.\-]+[: ]\*\)$'
  $broad = @($allow | Where-Object { $_ -match $broadRx })
  $oneOff = @($allow | Where-Object { $_ -like 'Bash(*' -and $_ -notmatch $durableRx -and $broad -notcontains $_ })
  $keep = @($allow | Where-Object { $broad -notcontains $_ -and $oneOff -notcontains $_ })
  return [pscustomobject]@{ Object = $o; Allow = $allow; Broad = $broad; OneOff = $oneOff; Keep = $keep }
}
function Get-PrunedSettingsJson($plan) {
  $plan.Object.permissions.allow = @($plan.Keep)
  return (($plan.Object | ConvertTo-Json -Depth 20) -replace "`r`n", "`n") + "`n"
}

# dad doctor -PrunePermissions : show what would go, ask, back up, write. A HUMAN command: it asks at the
# console and refuses when input is redirected, because pruning under a running agent session means more
# permission prompts mid-run, and that is the owner's call. -PlanOut <file> writes the pruned settings to
# ANOTHER file and changes nothing (how the result can be inspected, and how the suite checks it).
if ($PrunePermissions) {
  $pp = if ($ProjectDir) { $ProjectDir } else { (Get-Location).Path }
  $sf = Join-Path $pp ".claude\settings.local.json"
  if (-not (Test-Path -LiteralPath $sf)) { Write-Host "no .claude\settings.local.json in $pp - nothing to prune." -ForegroundColor Green; exit 0 }
  $plan = $null
  try { $plan = Get-PermissionPlan $sf } catch { Write-Host "settings.local.json is not valid JSON: $($_.Exception.Message)" -ForegroundColor Red; exit 2 }
  Write-Host "== prune permissions: $sf ==" -ForegroundColor Cyan
  Write-Host ("  {0} allow rule(s): {1} broad, {2} one-off, {3} kept" -f $plan.Allow.Count, $plan.Broad.Count, $plan.OneOff.Count, $plan.Keep.Count)
  foreach ($r in $plan.Broad)  { Write-Host "  REMOVE (broad)   $r" -ForegroundColor Red }
  foreach ($r in $plan.OneOff) { Write-Host "  REMOVE (one-off) $r" -ForegroundColor Yellow }
  foreach ($r in $plan.Keep)   { Write-Host "  keep             $r" -ForegroundColor DarkGray }
  if ($PlanOut) {
    [System.IO.File]::WriteAllText($PlanOut, (Get-PrunedSettingsJson $plan), (New-Object System.Text.UTF8Encoding($false)))
    Write-Host "  pruned settings written to $PlanOut - the real file is unchanged." -ForegroundColor Cyan
    exit 0
  }
  if (($plan.Broad.Count + $plan.OneOff.Count) -eq 0) { Write-Host "  nothing to remove." -ForegroundColor Green; exit 0 }
  $redirected = $false
  try { $redirected = [Console]::IsInputRedirected } catch { $redirected = $true }
  if ($redirected) {
    Write-Host "  NOT changed: this asks a human for confirmation and input is not a console." -ForegroundColor Yellow
    Write-Host "  Run it yourself in a terminal:  dad doctor -PrunePermissions" -ForegroundColor Yellow
    exit 3
  }
  $ans = Read-Host "Remove the $($plan.Broad.Count + $plan.OneOff.Count) rule(s) marked REMOVE? A backup is kept. [y/N]"
  if ($ans -notmatch '^(y|yes)$') { Write-Host "  nothing changed." -ForegroundColor Cyan; exit 0 }
  $bak = "$sf.bak-$(Get-Date -Format 'yyyyMMdd-HHmmss')"
  Copy-Item -LiteralPath $sf -Destination $bak -Force
  [System.IO.File]::WriteAllText($sf, (Get-PrunedSettingsJson $plan), (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "  removed $($plan.Broad.Count + $plan.OneOff.Count) rule(s); backup: $bak" -ForegroundColor Green
  Write-Host "  Expect permission prompts for commands those rules covered - approve the tool, not the command line." -ForegroundColor Cyan
  exit 0
}
$GATES_LOG_WARN_BYTES = 5MB   # C3d: WARN past this size; the roll is a HUMAN rename, never automatic
$script:fails = 0
$script:warns = 0
$script:fixes = New-Object System.Collections.Generic.List[string]

function Say([string]$state, [string]$what, [string]$detail = "", [string]$fix = "") {
  $color = switch ($state) { "OK" { "DarkGreen" } "WARN" { "Yellow" } "FAIL" { "Red" } default { "Gray" } }
  $pad = $what.PadRight(34)
  Write-Host ("  [{0}] {1} {2}" -f $state.PadRight(4), $pad, $detail) -ForegroundColor $color
  if ($state -eq "FAIL") { $script:fails++ } elseif ($state -eq "WARN") { $script:warns++ }
  if ($fix -and $state -ne "OK") { $script:fixes.Add($fix) }
}
function Get-Exe([string]$n) { return (Get-Command $n -ErrorAction SilentlyContinue) }
function Get-Ver([string]$n, [string]$arg = "--version") {
  $c = Get-Exe $n; if (-not $c) { return $null }
  try { return ((& $n $arg 2>$null | Out-String) -split "`n")[0].Trim() } catch { return "present" }
}

$kitVersion = if (Test-Path (Join-Path $kit "VERSION")) { (Get-Content (Join-Path $kit "VERSION") -Raw).Trim() } else { "unknown" }
Write-Host ""
Write-Host "== DrDad doctor ==" -ForegroundColor Cyan
Write-Host "kit: $kit  (version $kitVersion)"

# Mode: a cloud install (the no-flag default of install.ps1; Local is -Local) drops the Ollama base-URL. Read it back from the installed
# settings so a cloud user is not told their (correctly) missing Ollama + local models are failures.
$cloudMode = $false
$hybridMode = $false
$recordedServer = ""; $recDraftUrl = ""; $recBasaltDir = ""; $recBasaltPack = ""
$recBaseUrl = ""; $recModel = ""; $recSmallModel = ""; $localBasalt = $false; $modeRead = $false
$modeSettings = Join-Path (Join-Path $env:USERPROFILE ".claude") "settings.json"
if (Test-Path $modeSettings) {
  try {
    $me = (Get-Content $modeSettings -Raw | ConvertFrom-Json).env
    $bu = "$($me.ANTHROPIC_BASE_URL)"; $cloudMode = -not ($bu -match '11434|localhost')
    # HYBRID = cloud agent loop (base-URL dropped) PLUS LOCALTOOLS_HYBRID=1 (local_generate on the 5080).
    $hybridMode = $cloudMode -and ("$($me.LOCALTOOLS_HYBRID)" -match '^(1|true|yes)$')
    $recordedServer = "$($me.DRDAD_LOCAL_SERVER)".ToLowerInvariant()
    $recDraftUrl = "$($me.LOCALTOOLS_DRAFT_URL)"; $recBasaltDir = "$($me.DRDAD_BASALT_DIR)"; $recBasaltPack = "$($me.DRDAD_BASALT_PACK)"
    $recBaseUrl = $bu; $recModel = "$($me.ANTHROPIC_MODEL)"; $recSmallModel = "$($me.ANTHROPIC_SMALL_FAST_MODEL)"
    # LOCAL on Basalt (S79): the agent loop itself is redirected to Basalt, so ANTHROPIC_BASE_URL is set but is not the
    # Ollama address. Cloud and Hybrid drop the base URL, so Basalt recorded + a base URL present means Local (Basalt).
    if ($recordedServer -eq "basalt" -and $bu -ne "") { $localBasalt = $true; $cloudMode = $false; $hybridMode = $false }
    $modeRead = $true
  } catch { }
}
# C12 I1: the mode line names the server that answers local_generate, read from the installed env (DRDAD_LOCAL_SERVER).
$hybridServerName = "Ollama"
if ($recordedServer -eq "basalt") { $hybridServerName = "Basalt" }
if ($localBasalt) { Write-Host "mode: Local (Basalt) (local agent loop on Basalt at $recBaseUrl) - Ollama still runs RAG embeddings and describe_image" -ForegroundColor Cyan }
elseif ($modeRead -and -not $cloudMode -and -not $hybridMode) { Write-Host "mode: Local (Ollama) (local agent loop on Ollama) - the GPU runs the chat models, RAG, and describe_image" -ForegroundColor Cyan }
if ($hybridMode) { Write-Host "mode: Hybrid ($hybridServerName) (Anthropic API agent loop + local 5080 tools) - the GPU runs RAG, describe_image, AND local_generate" -ForegroundColor Cyan }
elseif ($cloudMode) { Write-Host "mode: CLOUD (Anthropic API) - the local agent loop + chat-model checks are skipped; the GPU still runs local-tools RAG if Ollama is up" -ForegroundColor Cyan }

# ---------------------------------------------------------------- prerequisites
Write-Host "`n-- prerequisites --" -ForegroundColor Cyan
Say "OK" "PowerShell" "$($PSVersionTable.PSVersion) on $([Environment]::OSVersion.VersionString)"

# 0.60.0 (issue 16): an ELEVATED shell means every command an agent runs here has admin rights. Usually
# nobody chose that - the editor was started from an Administrator terminal once and kept. WARN, not FAIL:
# an installer step may need it. DAD_ASSUME_ELEVATED=1/0 overrides the probe (tests).
$isElevated = $false
try {
  if ($env:DAD_ASSUME_ELEVATED -eq '1') { $isElevated = $true }
  elseif ($env:DAD_ASSUME_ELEVATED -eq '0') { $isElevated = $false }
  else { $isElevated = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator) }
} catch { $isElevated = $false }
if ($isElevated) {
  Say "WARN" "shell" "ELEVATED (Administrator) - agent commands run with admin rights; tools that refuse elevation will fail" "start the editor / terminal NON-elevated for agent work"
} else { Say "OK" "shell" "not elevated" }

if (Get-Exe "dotnet") { Say "OK" ".NET SDK" (Get-Ver "dotnet") }
else { Say "FAIL" ".NET SDK" "not found" "winget install Microsoft.DotNet.SDK.8   (needed to build local-tools)" }

if (Get-Exe "node") { Say "OK" "Node" (Get-Ver "node") }
else { Say "FAIL" "Node" "not found" "winget install OpenJS.NodeJS.LTS   (Claude Code engine needs it)" }

if (Get-Exe "claude") { Say "OK" "claude CLI" "on PATH" }
else { Say "WARN" "claude CLI" "not on PATH" "npm install -g @anthropic-ai/claude-code" }

if (Get-Exe "code") { Say "OK" "VS Code CLI" "on PATH" }
else { Say "WARN" "VS Code 'code'" "not on PATH" "install VS Code with 'Add to PATH' (extension install needs it)" }

if (Get-Exe "git") { Say "OK" "git" (Get-Ver "git") }
else { Say "FAIL" "git" "not found" "winget install Git.Git   (checkpoints + /audit recover need it)" }

if (Get-Exe "uv") { Say "OK" "uv (optional)" (Get-Ver "uv") }
else { Say "WARN" "uv (optional)" "not found" "winget install astral-sh.uv   (only for voice.cmd + transcribe_audio)" }

# GPU - informational, drives the fit advice below
$smi = Get-Exe "nvidia-smi"
$vramGb = $null
if ($smi) {
  $q = (& nvidia-smi --query-gpu=name,memory.total --format=csv,noheader 2>$null | Out-String).Trim()
  if ($q) {
    $parts = $q -split ","
    if ($parts.Count -ge 2 -and $parts[1] -match '(\d+)') { $vramGb = [int]([int]$Matches[1] / 1024) }
    Say "OK" "GPU" $q
  } else { Say "WARN" "GPU" "nvidia-smi gave no output" }
} else { Say "WARN" "GPU" "nvidia-smi not found (CPU-only inference will be slow)" }

# ---------------------------------------------------------------- ollama + models
Write-Host "`n-- ollama --" -ForegroundColor Cyan
$ollamaUp = $false
$installedModels = ""
if ($hybridMode -and -not (Get-Exe "ollama")) {
  Say "FAIL" "ollama" "not found - HYBRID mode needs it for local_generate + GPU RAG" "winget install Ollama.Ollama, then re-run install.cmd -Hybrid"
} elseif ($cloudMode -and -not (Get-Exe "ollama")) {
  Say "OK" "ollama" "not installed - optional in cloud mode (RAG falls back to a literal scan; -Hybrid would need it)"
} elseif (-not (Get-Exe "ollama")) {
  Say "FAIL" "ollama" "not found" "winget install Ollama.Ollama"
} else {
  Say "OK" "ollama" (Get-Ver "ollama")
  try {
    $null = Invoke-WebRequest -Uri "http://localhost:11434/api/version" -TimeoutSec 4 -UseBasicParsing
    $ollamaUp = $true
    Say "OK" "ollama server" "responding on :11434"
  } catch {
    Say "FAIL" "ollama server" "not responding on :11434" "start Ollama (system tray), then re-run"
  }
  $installedModels = (ollama list 2>$null | Out-String)
}

$manifest = Join-Path $kit "models.json"
if (-not (Test-Path $manifest)) {
  Say "FAIL" "models.json" "missing" "restore models.json - it drives aliases + variants"
} else {
  $mf = Get-Content $manifest -Raw | ConvertFrom-Json
  Say "OK" "models.json" "$($mf.models.Count) model(s) declared, num_ctx $($mf.numCtx)"
  # Support models power local-tools RAG in EVERY mode (embeddings for search/corpus, vision for describe_image),
  # so they are checked even in cloud/hybrid - the GPU is not idle. Hybrid also needs the draft model for
  # local_generate. Missing here is why "cloud mode" RAG quietly degrades to a literal scan.
  if ($installedModels) {
    $support = @($mf.embedModel, $mf.visionModel)
    if ($hybridMode) {
      $draftTag = $mf.models | Where-Object { $_.default } | Select-Object -First 1 -ExpandProperty from
      if ($draftTag) { $support += $draftTag }
    }
    foreach ($s in ($support | Select-Object -Unique)) {
      if ($installedModels -match [regex]::Escape($s)) { Say "OK" "support model" $s }
      else {
        $for = if ($s -eq $mf.embedModel) { "semantic RAG - search/corpus" } elseif ($s -eq $mf.visionModel) { "describe_image / UI review" } else { "local_generate (hybrid)" }
        Say "WARN" "support model" "$s missing" "ollama pull $s   ($for)"
      }
    }
  }
  # Retired models (models.json 'retired', S51): the kit no longer builds or uses them, so one that is still
  # installed is disk space nothing else in the kit will ever mention. A NOTE - not a FAIL or a WARN, nothing
  # is broken - with the command that removes it. Checked in every mode: the files are there whichever
  # backend the agent loop uses.
  if ($installedModels) {
    foreach ($r in @($mf.retired | Where-Object { $_ -and $_.name })) {
      if ($installedModels -match [regex]::Escape($r.name)) {
        Say "NOTE" "retired model" "$($r.name) is still installed - the kit no longer uses it (retired $($r.retiredOn))" "ollama rm $($r.name)   (frees the retired model; the kit no longer uses it)"
      }
    }
  }
  # Minimum Ollama version (S83, R66 (b)): a manifest entry that names minOllamaVersion WARNs when the installed
  # Ollama is older. Checked in every mode where the model is on disk (like the retired NOTE above). A WARN only:
  # Say counts it as a warning, never a failure, and the exit code reflects failures alone. The kit never updates
  # Ollama (R40) - the fix line says so.
  if ($installedModels) {
    try {
      . (Join-Path $kit "harness-versions.ps1")
      $ollamaVerText = Get-Ver "ollama"
      foreach ($mm in @($mf.models)) {
        if (-not ($installedModels -match [regex]::Escape("$($mm.name)"))) { continue }
        $minWarn = Get-OllamaMinVersionWarning -Model $mm -OllamaVersionText $ollamaVerText
        if ($minWarn) { Say "WARN" "model $($mm.alias)" $minWarn "update Ollama yourself, then re-run dad doctor (the kit never updates Ollama - R40)" }
      }
    } catch { Say "WARN" "minimum Ollama version" "could not be checked: $($_.Exception.Message)" }
  }
  if ($installedModels -and -not $cloudMode -and -not $localBasalt) {
    $built = 0
    # Fit must include the KV cache: at numCtx 64K it adds a few GB, which is what pushes several
    # "14 GB" models over a 16 GB card. Weights-only numbers read as comfortable when they are not.
    $budget = if ($vramGb) { $vramGb } elseif ($mf.assumeVramGb) { $mf.assumeVramGb } else { 16 }
    foreach ($m in $mf.models) {
      $have = $installedModels -match [regex]::Escape($m.name)
      # Plain statements - see sync-models.ps1: a multi-line `$x = if ...` with elseif on the next
      # line parses fine and fails at RUNTIME.
      $kvGb = 0
      if ($mf.kvCacheGbAt64k) { $kvGb = $mf.kvCacheGbAt64k }
      if (($m.PSObject.Properties.Name -contains 'kvGb') -and $m.kvGb) { $kvGb = $m.kvGb }
      $effGb = $m.approxVramGb + $kvGb
      $detail = "$($m.name) (~$($m.approxVramGb) GB + ~$kvGb KV = $effGb GB vs $budget GB)"
      if (-not $have) {
        Say "WARN" "model $($m.alias)" "$($m.name) not built" "ollama pull $($m.from); sync-models.cmd -Only $($m.alias)"
      } elseif (($effGb + 1.5) -le $budget) {
        $built++; Say "OK" "model $($m.alias)" "$detail - fits GPU"
      } elseif ($effGb -le ($budget + 1)) {
        $built++
        Say "WARN" "model $($m.alias)" "$detail - BORDERLINE, partial offload likely (results may vary)" `
            "lower numCtx in models.json to 32768 to pull '$($m.alias)' back onto the GPU"
      } else {
        $built++; Say "OK" "model $($m.alias)" "$detail - offloads to RAM (expected for this size)"
      }
    }
    if ($built -eq 0) { Say "FAIL" "chat models" "none built" "sync-models.cmd   (builds every variant whose base is pulled)" }
  }
  # Ollama tuning env vars (local only)
  if (-not $cloudMode -and -not $localBasalt) {
    foreach ($v in @("OLLAMA_FLASH_ATTENTION","OLLAMA_KV_CACHE_TYPE","OLLAMA_KEEP_ALIVE")) {
      $val = [Environment]::GetEnvironmentVariable($v, "User")
      if ($val) { Say "OK" "tuning $v" $val } else { Say "WARN" "tuning $v" "unset" "run ollama-tuning.ps1, then restart Ollama" }
    }
  }
}

# ---------------------------------------------------------------- Basalt (S78 / C12) - Hybrid with Basalt recorded
# I4 install-time check, I2 draft URL, then the run-time /health. The kit never starts a server (R67 (h)); a server
# that does not answer is a WARN with the start command, never a FAIL. DAD_BASALT_BASEURL overrides the manifest
# baseUrl (tests point it at a stub).
if (($hybridMode -or $localBasalt) -and $recordedServer -eq "basalt") {
  $bHeading = if ($localBasalt) { "agent loop server" } else { "local_generate server" }
  $bReinstall = if ($localBasalt) { "install -LocalBasalt" } else { "install -Hybrid -Server Basalt" }
  Write-Host "`n-- basalt ($bHeading) --" -ForegroundColor Cyan
  . (Join-Path $kit "install-mode.ps1")
  $bs = $null
  if (Test-Path $manifest) { $bs = @((Get-Content $manifest -Raw | ConvertFrom-Json).servers | Where-Object { $_.id -eq 'basalt' })[0] }
  if (-not $bs) {
    Say "FAIL" "basalt" "models.json has no 'basalt' entry under servers" "restore models.json from the kit"
  } else {
    $bBase = ([string]$bs.baseUrl).TrimEnd('/')
    if ($env:DAD_BASALT_BASEURL) { $bBase = $env:DAD_BASALT_BASEURL.TrimEnd('/') }
    $ready = Test-BasaltReady $bs $recBasaltDir $recBasaltPack
    if ($ready.Ok) { Say "OK" "basalt install" "v$($ready.Version) at $recBasaltDir" }
    else { Say "FAIL" "basalt install" "not ready - $($ready.Reason)" "fix the Basalt install, then re-run $bReinstall (-Server Ollama selects Ollama)" }
    if ($hybridMode) {
      $wantUrl = $bBase + [string]$bs.draftPath
      if ($recDraftUrl -ceq $wantUrl) { Say "OK" "basalt draft URL" $recDraftUrl }
      else { Say "FAIL" "basalt draft URL" "LOCALTOOLS_DRAFT_URL is '$recDraftUrl', expected '$wantUrl'" "re-run install -Hybrid -Server Basalt to rewrite it" }
    } else {
      # C12 I2 (Local): the base URL is Basalt's baseUrl, and BOTH model values are names Basalt serves.
      if ($recBaseUrl.TrimEnd('/') -ceq $bBase) { Say "OK" "basalt base URL" $recBaseUrl }
      else { Say "FAIL" "basalt base URL" "ANTHROPIC_BASE_URL is '$recBaseUrl', expected '$bBase'" "re-run $bReinstall to rewrite it" }
      $served = @($bs.models | ForEach-Object { [string]$_.serverName })
      foreach ($pair in @(@('ANTHROPIC_MODEL', $recModel), @('ANTHROPIC_SMALL_FAST_MODEL', $recSmallModel))) {
        if ($served -ccontains $pair[1]) { Say "OK" "basalt $($pair[0])" $pair[1] }
        else { Say "FAIL" "basalt $($pair[0])" "'$($pair[1])' is not a name Basalt serves ($($served -join ', '))" "use-model.cmd <alias> (a Basalt alias), or re-run $bReinstall" }
      }
      Say "INFO" "basalt vision" "a Basalt started without --vision cannot read images (API Error: 400 this server was started without image input (--vision), so it cannot read images); the kit does not add --vision - working vision on Basalt is UNMEASURED"
    }
    # C12 I3: the generated config exists and regenerating it from the manifest and env gives the same bytes.
    $cfgFile = Get-BasaltConfigPath
    if (-not (Test-Path -LiteralPath $cfgFile)) { Say "FAIL" "basalt config" "generated config $cfgFile is missing" "re-run $bReinstall to write it" }
    else {
      $haveCfg = [System.Text.Encoding]::UTF8.GetString([System.IO.File]::ReadAllBytes($cfgFile))
      $wantCfg = Get-BasaltConfigJson $bs $recBasaltDir $recBasaltPack
      if ($haveCfg -ceq $wantCfg) { Say "OK" "basalt config" "$cfgFile matches the manifest" }
      else { Say "FAIL" "basalt config" "$cfgFile differs from what the manifest and DRDAD_BASALT_* produce" "re-run $bReinstall to regenerate it" }
    }
    $dm = @($bs.models | Where-Object { $_.alias -eq $bs.defaultModel })[0]
    $healthUrl = $bBase + [string]$bs.health
    $cfgPath = Get-BasaltConfigPath
    $dirShown = $recBasaltDir
    $startCmd = 'Set-Location "' + $dirShown + '"; .\' + (([string]$bs.exe).Replace('/', '\')) + ' ' + ([string]$bs.startArgs).Replace('{config}', '"' + $cfgPath + '"')
    $h = $null
    try {
      $resp = Invoke-WebRequest -Uri $healthUrl -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop
      $h = $resp.Content | ConvertFrom-Json
    } catch { $h = $null }
    if ($null -eq $h) {
      $line = "WARNING: Basalt not answering at $healthUrl - start it: $startCmd"
      Say "WARN" "basalt /health" $line $startCmd
    } else {
      $bad = @()
      if ("$($h.loaded)" -ne 'True') { $bad += "loaded is '$($h.loaded)', expected true" }
      if ("$($h.model)" -cne [string]$dm.serverName) { $bad += "model is '$($h.model)', expected '$($dm.serverName)'" }
      $mc = 0; [int]::TryParse("$($h.max_context)", [ref]$mc) | Out-Null
      if ($mc -lt [int]$dm.maxContext) { $bad += "max_context is '$($h.max_context)', expected at least $($dm.maxContext)" }
      if ($bad.Count -eq 0) { Say "OK" "basalt /health" "$healthUrl answers: loaded, model $($h.model), max_context $($h.max_context)" }
      else { Say "WARN" "basalt /health" "$healthUrl answers but $($bad -join '; ')" $startCmd }
    }
  }
}
# ---------------------------------------------------------------- the kit itself
Write-Host "`n-- kit --" -ForegroundColor Cyan
$exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
if (Test-Path $exe) {
  Say "OK" "local-tools.exe" "built"
  # does it actually speak MCP? In HYBRID, set the flag the child inherits so the probe SEES the extra tool -
  # this is the deterministic check that hybrid actually exposes local_generate, not just that the marker is set.
  $prevHybrid = $env:LOCALTOOLS_HYBRID
  if ($hybridMode) { $env:LOCALTOOLS_HYBRID = "1" }
  $tools = @()
  try {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe; $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $p.StandardInput.WriteLine('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"doctor","version":"1"}}}')
    $p.StandardInput.WriteLine('{"jsonrpc":"2.0","method":"notifications/initialized"}')
    $p.StandardInput.WriteLine('{"jsonrpc":"2.0","id":2,"method":"tools/list"}')
    $p.StandardInput.Flush()
    $deadline = [DateTime]::Now.AddSeconds(20)
    while ([DateTime]::Now -lt $deadline -and $tools.Count -eq 0) {
      $t = $p.StandardOutput.ReadLineAsync(); if (-not $t.Wait(6000)) { break }
      $line = $t.Result; if ($null -eq $line) { break }
      if ($line -match '"id":2') { $tools = @(($line | ConvertFrom-Json).result.tools | ForEach-Object { $_.name }) }
    }
    try { $p.Kill() } catch {}
  } catch {}
  if ($null -ne $prevHybrid) { $env:LOCALTOOLS_HYBRID = $prevHybrid } else { Remove-Item Env:\LOCALTOOLS_HYBRID -ErrorAction SilentlyContinue }
  if ($tools.Count -gt 0) { Say "OK" "MCP server" "$($tools.Count) tools: $(($tools | Sort-Object) -join ', ')" }
  else { Say "FAIL" "MCP server" "did not answer tools/list" "rebuild: dotnet build local-tools\local-tools.csproj -c Release" }
  # The hybrid co-processor: local_generate must appear when hybrid is on, and must NOT leak into cloud/local.
  if ($hybridMode) {
    if ($tools -contains 'local_generate') { Say "OK" "local co-processor" "local_generate exposed - the 5080 is a drudge tool for the cloud model" }
    else { Say "FAIL" "local co-processor" "hybrid is set but local_generate is not exposed" "rebuild local-tools, then RESTART Claude Code" }
  } elseif ($tools -contains 'local_generate') {
    Say "WARN" "local co-processor" "local_generate is exposed but mode is not hybrid" "re-run install.cmd -Cloud (or -Local) to clear LOCALTOOLS_HYBRID"
  }
} else {
  Say "FAIL" "local-tools.exe" "not built" "run install.cmd (or: dotnet build local-tools\local-tools.csproj -c Release)"
}

$cmdCount = (Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md -ErrorAction SilentlyContinue).Count
$agtCount = (Get-ChildItem (Join-Path $kit "global\agents")   -Filter *.md -ErrorAction SilentlyContinue).Count
Say "OK" "kit sources" "$cmdCount commands, $agtCount agents"

# ---------------------------------------------------------------- global install (%USERPROFILE%\.claude)
Write-Host "`n-- global install --" -ForegroundColor Cyan
$claudeDir = Join-Path $env:USERPROFILE ".claude"
$settings = Join-Path $claudeDir "settings.json"
if (-not (Test-Path $settings)) {
  Say "FAIL" "settings.json" "not installed" "run install.cmd"
} else {
  try {
    $s = Get-Content $settings -Raw | ConvertFrom-Json
    Say "OK" "settings.json" "valid JSON"
    if ($hybridMode) { Say "OK" "backend" "HYBRID - Anthropic agent loop (LOCALTOOLS_HYBRID=1 lights up local_generate on the 5080)" }
    elseif ($cloudMode) { Say "OK" "backend" "CLOUD - no base-URL redirect (Claude Code uses your Anthropic login)" }
    elseif ($localBasalt) { Say "OK" "backend" "LOCAL (Basalt) - ANTHROPIC_BASE_URL $($s.env.ANTHROPIC_BASE_URL); the URL and model names are checked in the basalt section" }
    elseif ($s.env.ANTHROPIC_BASE_URL -match '11434') { Say "OK" "ANTHROPIC_BASE_URL" $s.env.ANTHROPIC_BASE_URL }
    else { Say "FAIL" "ANTHROPIC_BASE_URL" "not pointing at Ollama ('$($s.env.ANTHROPIC_BASE_URL)')" "re-run install.cmd -Local (to switch to the Local mode) or install.cmd (Cloud) if Cloud is what you want" }

    $model = $s.env.ANTHROPIC_MODEL
    if ($localBasalt) {
      # I2: the served-name check is in the basalt section; the Ollama list does not apply to a Basalt model name.
    } elseif ($cloudMode) {
      if ($model -match '^claude-') { Say "OK" "ANTHROPIC_MODEL" "$model (Anthropic cloud)" }
      else { Say "WARN" "ANTHROPIC_MODEL" "$model is not a claude-* id in cloud mode" "use-model.cmd <alias> (dev/coder/oss/quality/fast)" }
    } elseif ($installedModels -and $model -and ($installedModels -match [regex]::Escape($model))) {
      Say "OK" "ANTHROPIC_MODEL" "$model (present in Ollama)"
    } elseif ($model) {
      Say "WARN" "ANTHROPIC_MODEL" "$model not found in ollama list" "use-model.cmd <alias>, or sync-models.cmd to build it"
    }
    if ($s.PSObject.Properties.Name -contains 'apiKeyHelper' -and $s.env.ANTHROPIC_AUTH_TOKEN) {
      Say "WARN" "auth" "apiKeyHelper AND ANTHROPIC_AUTH_TOKEN both set" "remove apiKeyHelper - the token alone is enough (avoids a startup warning)"
    } else { Say "OK" "auth" "no conflicting auth settings" }
    if ($s.env.CLAUDE_CODE_MAX_OUTPUT_TOKENS) { Say "OK" "max output tokens" $s.env.CLAUDE_CODE_MAX_OUTPUT_TOKENS }
    else { Say "WARN" "max output tokens" "unset" "add CLAUDE_CODE_MAX_OUTPUT_TOKENS to settings env" }

    # The bug that cost a whole /build session: commands invoke close-unit.ps1 via powershell. If that is
    # not in the allow list, the call hits a permission prompt and the loop silently skips ALL bookkeeping
    # (no ticks, no story roll-ups, no checkpoint commits).
    $allowed = @($s.permissions.allow | ForEach-Object { if ($_ -match '^Bash\(([^:)]+)') { $Matches[1] } })
    if ($allowed -contains 'powershell') { Say "OK" "close-out permitted" "Bash(powershell:*) allowed" }
    else {
      Say "FAIL" "close-out NOT permitted" "/build cannot run close-unit.ps1 - bookkeeping will be skipped" `
          "re-run install.cmd (adds Bash(powershell:*)), then RESTART Claude Code"
    }
    # Same failure, wider blast radius: a run that cannot reach the shell at all cannot build or test,
    # and will happily write code for hours anyway.
    $needTools = @('dotnet','git')
    $missingTools = @($needTools | Where-Object { $allowed -notcontains $_ })
    if ($missingTools.Count -eq 0) { Say "OK" "toolchain permitted" "dotnet + git allowed" }
    else {
      Say "WARN" "toolchain NOT permitted" "missing Bash($($missingTools -join ':*, '):*)" `
          "re-run install.cmd; without these the model gets prompted on every build/test and stops trying"
    }
    if ($s.permissions.defaultMode -eq 'acceptEdits') { Say "OK" "permission mode" "acceptEdits" }
    else { Say "WARN" "permission mode" "$($s.permissions.defaultMode) - agents may stall on prompts" "set permissions.defaultMode to acceptEdits" }

    # The dev-path placeholder install.ps1 rewrites to the kit's real folder, under the current product name
    # and the previous one: a hook command that still holds either was never rewritten (used by the stop-guard
    # and the loop-guard checks below).
    $devRoots = @('C:\Projects\Claude\MCP\DrDad', 'C:\Projects\Claude\MCP\DAD-kit')   # pre-0.62.0: the old name is matched on purpose - settings written from a kit copy made before 0.62.0 can hold the placeholder under it
    # The stop guard. Without it, every gate in the kit is one the model can decline to invoke.
    $stopCmd = ""
    try { $stopCmd = ($s.hooks.Stop | ForEach-Object { $_.hooks } | ForEach-Object { $_.command }) -join " " } catch { }
    if ($stopCmd -match 'dad-guard') {
      # Compare against THIS kit's real path, the way the .mcp.json check does. Matching on the
      # substring '<the placeholder's folder name>\dad-guard' was wrong: a correctly installed kit whose
      # folder simply carries that NAME contains the substring too, so a healthy install got reported as broken.
      $expectedGuard = Join-Path $kit "dad-guard.ps1"
      if ($stopCmd -like "*$expectedGuard*") {
        Say "OK" "stop guard" "dad-guard.ps1 wired as a Stop hook"
      } elseif (@($devRoots | Where-Object { $stopCmd -like "*$_\dad-guard.ps1*" }).Count) {
        Say "WARN" "stop guard" "still points at the dev placeholder path" "re-run install.cmd from the kit's real location"
      } else {
        Say "WARN" "stop guard" "points at another copy of the kit, not $expectedGuard" `
            "re-run install.cmd from the folder you actually want to use"
      }
    } else {
      Say "FAIL" "stop guard" "no Stop hook - nothing stops a turn ending on unverified code" `
          "re-run install.cmd, then RESTART Claude Code (hooks load at startup)"
    }

    # ONE entry point on PATH is what makes the kit shell-neutral: `dad doc-stats` behaves identically from
    # Git Bash, cmd and PowerShell. If PATH is missing the failure is at least LOUD ("command not found")
    # rather than silent - but every kit call in every command file would fail, so check it.
    $onPath = [bool](Get-Command dad -ErrorAction SilentlyContinue)
    $userPath = ""
    try { $userPath = [Environment]::GetEnvironmentVariable("Path", "User") } catch { }
    $inUserPath = ($userPath -split ';' | Where-Object { $_ -and (($_.TrimEnd('\')) -ieq $kit.TrimEnd('\')) })
    if ($onPath) { Say "OK" "dad on PATH" "kit commands run from any shell" }
    elseif ($inUserPath) {
      Say "WARN" "dad on PATH" "in your USER PATH but not in THIS shell" "open a new shell (PATH is read at process start)"
    } else {
      Say "FAIL" "dad on PATH" "'dad' is not runnable - every command file invokes it" `
          "re-run install.cmd, then open a NEW shell"
    }
    if (-not ($s.permissions.allow -contains "Bash(dad:*)")) {
      Say "WARN" "dad permitted" "settings.json has no Bash(dad:*)" "re-run install.cmd, or every kit call will prompt"
    }

    # The loop guard. Same path checks, for the same reason: a hook pointing at a folder that no longer
    # exists is silently dead, and this one is what stops a subagent repeating one failing command 920
    # times (measured). Checked separately from the Stop hook - either can be stale on its own.
    $preCmd = ""
    try { $preCmd = ($s.hooks.PreToolUse | ForEach-Object { $_.hooks } | ForEach-Object { $_.command }) -join " " } catch { }
    if ($preCmd -match 'dad-loopguard') {
      $expectedLoop = Join-Path $kit "dad-loopguard.ps1"
      if ($preCmd -like "*$expectedLoop*") {
        Say "OK" "loop guard" "dad-loopguard.ps1 wired as a PreToolUse hook"
      } elseif (@($devRoots | Where-Object { $preCmd -like "*$_\dad-loopguard.ps1*" }).Count) {
        Say "WARN" "loop guard" "still points at the dev placeholder path" "re-run install.cmd from the kit's real location"
      } else {
        Say "WARN" "loop guard" "points at another copy of the kit, not $expectedLoop" `
            "re-run install.cmd from the folder you actually want to use"
      }
    } else {
      Say "WARN" "loop guard" "no PreToolUse hook - a subagent can repeat one failing command indefinitely" `
          "re-run install.cmd, then RESTART Claude Code (hooks load at startup)"
    }
  } catch { Say "FAIL" "settings.json" "invalid JSON" "re-run install.cmd" }
}
$iCmd = (Get-ChildItem (Join-Path $claudeDir "commands") -Filter *.md -ErrorAction SilentlyContinue).Count
$iAgt = (Get-ChildItem (Join-Path $claudeDir "agents")   -Filter *.md -ErrorAction SilentlyContinue).Count
if ($iCmd -eq $cmdCount -and $iAgt -eq $agtCount) { Say "OK" "commands/agents installed" "$iCmd / $iAgt (match the kit)" }
else { Say "WARN" "commands/agents installed" "$iCmd/$iAgt vs kit $cmdCount/$agtCount" "re-run install.cmd to sync them" }

# S58 / C10: the installed agents' model: pins against models.json agentModels and the mode read back above. Read-only.
try {
  . (Join-Path $kit "install-mode.ps1")
  $pinMode = if ($hybridMode) { "Hybrid" } elseif ($cloudMode) { "Cloud" } else { "Local" }
  $kitAgents = Join-Path $kit "global\agents"
  $plan = Get-AgentModelPlan (Join-Path $kit "models.json") $kitAgents
  if (@($plan.Errors).Count -gt 0) {
    foreach ($pe in @($plan.Errors)) {
      Say "WARN" "agent model pins" "$pe" "fix agentModels in models.json, then re-run install.cmd"
    }
  } else {
    $pinned = 0; $bad = @()
    foreach ($ka in @(Get-ChildItem $kitAgents -Filter *.md -ErrorAction SilentlyContinue)) {
      $ip = Join-Path (Join-Path $claudeDir "agents") $ka.Name
      if (-not (Test-Path -LiteralPath $ip -PathType Leaf)) { continue }
      $name = $ka.BaseName
      $actual = Get-AgentModelLine ([System.IO.File]::ReadAllText($ip, (New-Object System.Text.UTF8Encoding($false))))
      $expected = ""
      if ($pinMode -ne "Local" -and $plan.Pins.Contains($name)) { $expected = [string]$plan.Pins[$name] }
      if ($actual) { $pinned++ }
      if ($actual -ne $expected) {
        $a = if ($actual) { $actual } else { "none" }; $e = if ($expected) { $expected } else { "none" }
        $bad += "${name}: has '$a', expected '$e'"
      }
    }
    Say "OK" "agent model pins" "$pinned agent(s) pinned - mode $pinMode (models.json agentModels)"
    if ($bad.Count -gt 0) { Say "WARN" "agent pin mismatch" ($bad -join "; ") "re-run install.cmd" }
  }
} catch { Say "WARN" "agent model pins" "could not be checked: $($_.Exception.Message)" }

# ---------------------------------------------------------------- optional: a project
# If no -ProjectDir was given but we are standing INSIDE a DAD project, check it anyway. The whole point of
# these checks (a stale .mcp.json or git hook after the kit or project was MOVED) is to catch a break nobody
# went looking for, and "run dad doctor" is the natural reflex. Skip the kit's own folder - it is not a
# project to onboard, and it self-hosts a .mcp.json that would otherwise look like one.
$autoProject = $false
if (-not $ProjectDir) {
  $cwd = (Get-Location).Path
  $looksProject = (Test-Path (Join-Path $cwd ".mcp.json")) -and
                  ((Test-Path (Join-Path $cwd "CLAUDE.md")) -or (Test-Path (Join-Path $cwd "docs")))
  if ($looksProject -and ($cwd.TrimEnd('\') -ne $kit.TrimEnd('\'))) { $ProjectDir = $cwd; $autoProject = $true }
}
if ($ProjectDir) {
  Write-Host "`n-- project --" -ForegroundColor Cyan
  if ($autoProject) { Write-Host "  (auto-detected the current directory - pass -ProjectDir to check another)" -ForegroundColor DarkGray }
  if (-not (Test-Path $ProjectDir)) { Say "FAIL" "project" "$ProjectDir not found" }
  else {
    $p = (Resolve-Path $ProjectDir).Path
    Write-Host "  $p"
    $stamp = Join-Path $p ".dad-kit-version"
    if (-not (Test-Path $stamp)) {
      $legacyStamp = Join-Path $p ".ad-kit-version"      # pre-rename projects
      if (Test-Path $legacyStamp) { $stamp = $legacyStamp }
    }
    if (Test-Path $stamp) {
      $pv = (Get-Content $stamp -Raw).Trim()
      if ($pv -eq $kitVersion) { Say "OK" "kit version" "$pv (matches the kit)" }
      else { Say "WARN" "kit version" "project built with $pv, kit is $kitVersion" "upgrade-project.cmd `"$p`"" }
    } else {
      Say "WARN" "kit version" "project is unstamped (predates 0.9.0)" "upgrade-project.cmd `"$p`""
    }
    if (Test-Path (Join-Path $p "CLAUDE.md")) {
      $cm = Get-Content (Join-Path $p "CLAUDE.md") -Raw
      Say "OK" "CLAUDE.md" "present"
      foreach ($sec in @("## Secrets","docs/STATUS.md","Task tool")) {
        if ($cm -match [regex]::Escape($sec)) { Say "OK" "CLAUDE.md has" $sec }
        else { Say "WARN" "CLAUDE.md missing" $sec "upgrade-project.cmd `"$p`"" }
      }
      if ($cm -match '<set in|<decided in') { Say "WARN" "CLAUDE.md" "Stack/Build/test still placeholders" "finish /design's architecture step" }
    } else { Say "FAIL" "CLAUDE.md" "missing" "new-project.cmd <general|experience>" }

    # UI advisory (informational - the kit installs NO UI tooling; it points at the offline loop + the doc).
    $hasUi = @(Get-ChildItem $p -Recurse -Include *.cshtml,*.razor,*.tsx,*.jsx,*.vue,*.svelte -File -ErrorAction SilentlyContinue |
               Where-Object { $_.FullName -notmatch '\\(bin|obj|node_modules|dist)\\' } | Select-Object -First 1).Count -gt 0
    if ($hasUi) {
      $isJs = (Test-Path (Join-Path $p "components.json")) -or
              @(Get-ChildItem $p -Recurse -Include *.tsx,*.jsx -File -ErrorAction SilentlyContinue | Select-Object -First 1).Count -gt 0
      $optTools = if ($isJs) { "superdesign + shadcn MCP" } else { "superdesign (shadcn is React/Vue only)" }
      Write-Host "  UI surfaces detected -> the offline see->adjust loop is built in (STYLE.md '## Reference' + /build [ui] screenshot review)." -ForegroundColor DarkGray
      Write-Host "    optional external tools: $optTools - see docs/UI-TOOLING.md; the kit installs NONE." -ForegroundColor DarkGray
    }

    $mcp = Join-Path $p ".mcp.json"
    if (Test-Path $mcp) {
      try {
        $j = Get-Content $mcp -Raw | ConvertFrom-Json
        $cmd = $j.mcpServers.'local-tools'.command
        # 0.60.0: the portable form names the kit through DAD_HOME. It is healthy when DAD_HOME resolves to
        # an exe that exists; an ABSOLUTE path - even a correct one - is machine-specific in a committed file.
        $portable = ($cmd -and ([string]$cmd).Contains('${DAD_HOME}'))
        $cmdReal = if ($portable) { Expand-DadHome ([string]$cmd) } else { $cmd }
        if ($portable -and -not $cmdReal) {
          Say "WARN" ".mcp.json" "uses `${DAD_HOME} but DAD_HOME is not set - MCP server will not start" "install.cmd (sets DAD_HOME), then restart the editor"
        }
        elseif ($portable -and (Test-Path -LiteralPath $cmdReal)) { Say "OK" ".mcp.json" "portable (`${DAD_HOME} -> $cmdReal)" }
        elseif ($portable) {
          Say "WARN" ".mcp.json" "`${DAD_HOME} resolves to '$cmdReal' which does NOT exist - MCP server will not start" "install.cmd (rebuilds the server and resets DAD_HOME)"
        }
        elseif ($cmd -eq $exe) {
          Say "WARN" ".mcp.json" "points at this kit's exe by ABSOLUTE path - machine-specific in a committed file" `
              "upgrade-project.cmd `"$p`"   (rewrites it to the portable `${DAD_HOME} form)"
        }
        elseif ($cmd -and -not (Test-Path -LiteralPath $cmd)) {
          # The stale-after-a-move case: the path does not resolve, so the MCP server never starts and
          # search_datasheets silently returns nothing. This is the .mcp.json half of the relocation break.
          Say "WARN" ".mcp.json" "kit exe '$cmd' does NOT exist - MCP server will not start (stale after a move?)" `
              "upgrade-project.cmd `"$p`"   (repoints .mcp.json AND the git hook at this kit)"
        }
        else { Say "WARN" ".mcp.json" "exe path is '$cmd' - not this kit" "upgrade-project.cmd `"$p`"   (install.cmd only fixes the kit's OWN .mcp.json, never a project's)" }
        $dd = $j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR
        $rd = Resolve-DocsDir $p -Quiet
        if (-not $dd) { Say "OK" "docs dir" $rd }
        elseif ($dd -ne $rd -and (Test-Path -LiteralPath $dd) -and ((Resolve-Path -LiteralPath $dd).Path -eq $rd)) { Say "OK" "docs dir" $rd }
        elseif ($dd -ne $rd) { Say "WARN" "docs dir" "'$dd' has no DESIGN/TEDD/STORIES - scripts use $p\docs instead" }
        else { Say "OK" "docs dir" $rd }
        if (Test-Path -LiteralPath (Join-Path $rd ".index\chunks.json")) { Say "OK" "RAG index" "built" }
        else { Say "WARN" "RAG index" "not built" "run index_datasheets in a session, or reindex.cmd `"$rd`"" }
      } catch { Say "FAIL" ".mcp.json" "invalid JSON" }
    } else { Say "FAIL" ".mcp.json" "missing" "new-project.cmd / upgrade-project.cmd" }

    foreach ($d in @("DESIGN.md","TEDD.md")) { if (Test-Path (Join-Path $p "docs\$d")) { Say "OK" "design doc" "docs\$d" } }
    foreach ($d in @("STATUS.md","RECIPES.md")) {
      if (Test-Path (Join-Path $p "docs\$d")) { Say "OK" "doc" "docs\$d" }
      else { Say "WARN" "doc" "docs\$d missing" "upgrade-project.cmd `"$p`"" }
    }
    if (Test-Path (Join-Path $p ".git")) {
      Say "OK" "git repo" "present (checkpoints + recover available)"
      $hp = Join-Path $p ".git\hooks\pre-commit"
      if (Test-Path $hp) {
        # Presence is not health. A hook naming a scanner that no longer exists fails CLOSED - every
        # commit in the project aborts - and this used to report it as OK.
        $hookTxt = Get-Content $hp -Raw
        $ref = [regex]::Match($hookTxt, '-File\s+"([^"]*scan-secrets\.ps1)"')
        if ($hookTxt -match 'dad-hook-version:\s*2\b') {
          # v2 (0.60.0): the hook finds the kit through DAD_HOME at commit time, then its fallback path.
          $fbm = [regex]::Match($hookTxt, "(?m)^\s*fallback='([^']*)'")
          $viaEnv = Expand-DadHome '${DAD_HOME}\scan-secrets.ps1'
          if ($viaEnv -and (Test-Path -LiteralPath $viaEnv)) { Say "OK" "pre-commit hook" "secret scan + story-status guard (kit found through DAD_HOME)" }
          elseif ($fbm.Success -and (Test-Path -LiteralPath (Join-Path $fbm.Groups[1].Value "scan-secrets.ps1"))) {
            Say "WARN" "pre-commit hook" "DAD_HOME does not resolve; the hook is running on its fallback kit path ($($fbm.Groups[1].Value))" "install.cmd (sets DAD_HOME)"
          }
          else {
            Say "FAIL" "pre-commit hook" "cannot find the kit (DAD_HOME and the fallback are both stale) - every commit here is blocked" `
                "install.cmd, then upgrade-project.cmd `"$p`""
          }
        }
        elseif (-not $ref.Success) { Say "OK" "pre-commit hook" "present (not this kit's secret scan)" }
        elseif (Test-Path -LiteralPath $ref.Groups[1].Value) {
          Say "WARN" "pre-commit hook" "old-style hook pinned to one kit path ($($ref.Groups[1].Value)) - it will not follow a kit upgrade and has no story-status guard" `
              "upgrade-project.cmd `"$p`""
        }
        else {
          Say "FAIL" "pre-commit hook" "points at a MISSING scanner - every commit here is blocked" `
              "upgrade-project.cmd `"$p`"   (repoints the hook AND .mcp.json; or: install-hooks.ps1 -ProjectDir `"$p`" -Force)"
        }
      }
      else { Say "WARN" "pre-commit hook" "missing" "install-hooks.ps1 -ProjectDir `"$p`"" }
    } else { Say "FAIL" "git repo" "none - a mangled file cannot be recovered" "upgrade-project.cmd `"$p`"" }

    # A project's own allow list ACCRETES. Every "yes, just this once" writes a literal one-off entry
    # here, and a list full of them is the fingerprint of a session that spent its time answering
    # permission prompts. One real project collected ten - Bash(xargs cat), Bash(</) - and then made
    # 106 file edits without ever running a build.
    $localSettings = Join-Path $p ".claude\settings.local.json"
    if (Test-Path $localSettings) {
      try {
        $ls = Get-Content $localSettings -Raw | ConvertFrom-Json
        $bashRules = @($ls.permissions.allow | Where-Object { $_ -like 'Bash(*' })
        # A rule is "durable" if it grants a whole executable (Bash(dotnet:*)); anything else is a
        # frozen snapshot of one command line and will never match again.
        $permPlan = Get-PermissionPlan $localSettings
        $oneOff = @($permPlan.OneOff)
        # 0.61.0 (issue 16): BROAD rules are the dangerous half - name each one.
        if ($permPlan.Broad.Count -gt 0) {
          Say "WARN" "project allow list" "$($permPlan.Broad.Count) BROAD rule(s) approve almost anything: $(($permPlan.Broad | Select-Object -First 8) -join '  ')" `
              "dad doctor -PrunePermissions   (shows every removal, asks, keeps a backup; run it yourself)"
        }
        if ($oneOff.Count -ge 3) {
          Say "WARN" "project allow list" "$($oneOff.Count) one-off Bash approvals accreted" `
              "dad doctor -PrunePermissions   (or delete permissions.allow in $localSettings - the kit's global list already covers dotnet/git/powershell)"
        } elseif ($bashRules.Count -and $permPlan.Broad.Count -eq 0) { Say "OK" "project allow list" "$($bashRules.Count) Bash rule(s), no clutter" }
      } catch { Say "WARN" "project allow list" "settings.local.json is not valid JSON" "fix or delete $localSettings" }
    }

    $stamp = Join-Path $p ".claude\.dad-verified"
    $guard = Join-Path $kit "dad-guard.ps1"
    if (Test-Path $guard) {
      & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
      if ($LASTEXITCODE -eq 0) { Say "OK" "stop guard state" "no unverified code changes" }
      else {
        Say "WARN" "stop guard state" "uncommitted code that nothing has built or tested" `
            "powershell -File `"$kit\close-unit.ps1`" -Id <id> -Title `"...`" -ProjectDir `"$p`"   (or dad-guard.ps1 -Ack)"
      }
    }

    # Gate-decision log (C3d/C3f). REPORT ONLY - never creates, trims or renames the log; the roll is a human act.
    $glog = Join-Path $p "grades\gates-log.jsonl"
    if (-not (Test-Path -LiteralPath $glog)) {
      Say "OK" "gate log" "none yet (grades\gates-log.jsonl is created by the first gate decision)"
    } else {
      try {
        $glBytes = (Get-Item -LiteralPath $glog).Length
        $glLines = 0; $glLast = ""
        foreach ($ln in [System.IO.File]::ReadLines($glog)) { if ($ln.Trim()) { $glLines++; $glLast = $ln } }
        $glAge = "newest entry age unknown"
        if ($glLast) {
          try {
            $ts = [datetime]::ParseExact(([string]($glLast | ConvertFrom-Json).ts), "yyyy-MM-ddTHH:mm:ss.fffZ",
                    [System.Globalization.CultureInfo]::InvariantCulture,
                    [System.Globalization.DateTimeStyles]::AssumeUniversal -bor [System.Globalization.DateTimeStyles]::AdjustToUniversal)
            $span = [datetime]::UtcNow - $ts
            if ($span.TotalDays -ge 1) { $glAge = "newest entry {0:N1} day(s) old" -f $span.TotalDays }
            elseif ($span.TotalHours -ge 1) { $glAge = "newest entry {0:N1} hour(s) old" -f $span.TotalHours }
            else { $glAge = "newest entry {0:N0} minute(s) old" -f [math]::Max(0, $span.TotalMinutes) }
          } catch { }
        }
        $glDetail = "{0:N1} KB, {1} line(s), {2}" -f ($glBytes / 1KB), $glLines, $glAge
        if ($glBytes -gt $GATES_LOG_WARN_BYTES) {
          Say "WARN" "gate log" "$glDetail - over 5 MB; roll by hand: rename to grades/gates-log-<yyyy-MM-dd>.jsonl" `
              "roll the gate log by hand: rename grades/gates-log.jsonl to grades/gates-log-<yyyy-MM-dd>.jsonl (next append starts a fresh log with a genesis record; nothing rolls it automatically)"
        } else { Say "OK" "gate log" $glDetail }
      } catch { Say "WARN" "gate log" "could not read grades\gates-log.jsonl: $($_.Exception.Message)" }
    }
  }
}

# ---------------------------------------------------------------- harness versions (R40, C2f)
# Read-only: installed vs latest vs measured. Newer than measured is a WARN, never a FAIL. Nothing installs.
Write-Host "`n-- harness versions (R40) --" -ForegroundColor Cyan
try {
  . (Join-Path $kit "harness-versions.ps1")
  $hvRaw = ""
  try { $hvRaw = Get-Content (Join-Path $kit "install.ps1") -Raw } catch { }
  $hvMeasured = @{}
  $hvCc = [regex]::Match($hvRaw, '\$ClaudeCodeMeasuredVersion\s*=\s*"([^"]+)"')
  if ($hvCc.Success) { $hvMeasured['claude-code'] = $hvCc.Groups[1].Value }
  $hvCp = [regex]::Match($hvRaw, '\$CopilotMeasuredVersion\s*=\s*"([^"]+)"')
  if ($hvCp.Success) { $hvMeasured['copilot-cli'] = $hvCp.Groups[1].Value }
  $hvNames = @('claude-code')
  if (Get-Exe "copilot") { $hvNames += 'copilot-cli' }
  foreach ($hvName in $hvNames) {
    $hvTable = Get-Variable -Name HarnessTable -ValueOnly   # defined by harness-versions.ps1 (dot-sourced)
    $hvT = $hvTable[$hvName]
    $hvInst = Get-HarnessVersion -Cli $hvT.Cli
    $hvLatest = $null
    if ($hvInst) { $hvLatest = Get-LatestVersion -Package $hvT.Package }
    $hvM = "$($hvMeasured[$hvName])"
    Write-HarnessReport -Name $hvName -Installed $hvInst -Latest $hvLatest -Measured $hvM
    if ($hvInst -and $hvM -and ((Compare-HarnessVersion $hvInst $hvM) -gt 0)) {
      Say "WARN" "$hvName newer than measured" "$hvInst > $hvM" "re-check $hvName against hooks/payload (C2, T9.5), usage fields (C4a), local model catalog"
    }
  }
} catch { Say "WARN" "harness versions" "could not read: $($_.Exception.Message)" }

# ---------------------------------------------------------------- copilot cli harness (R37)
# Silent unless this machine actually uses the Copilot harness - either the hooks are installed or the CLI is
# on PATH. Nobody running plain Claude Code should see a word about it.
$copilotHookFile = Join-Path $env:USERPROFILE ".copilot\hooks\dad.json"
$haveCopilot = [bool](Get-Command copilot -ErrorAction SilentlyContinue)
if ((Test-Path $copilotHookFile) -or $haveCopilot) {
  Write-Host "`n-- copilot cli harness (R37) --" -ForegroundColor Cyan
  # C2f: ONE source of truth for the measured version - install.ps1's $CopilotMeasuredVersion. Read it back
  # rather than duplicating the number here, or doctor and install can disagree about what was measured.
  $measured = ""
  try {
    $instRaw = Get-Content (Join-Path $kit "install.ps1") -Raw
    $mm = [regex]::Match($instRaw, '\$CopilotMeasuredVersion\s*=\s*"([^"]+)"')
    if ($mm.Success) { $measured = $mm.Groups[1].Value }
  } catch { }

  if (-not (Test-Path $copilotHookFile)) {
    Say "OK" "copilot hooks" "not installed (Claude Code only)" "install.cmd -CopilotCli   (to also gate Copilot CLI)"
  } else {
    try {
      $cjson = Get-Content $copilotHookFile -Raw
      if ($cjson -match 'dad-guard-copilot') { Say "OK" "copilot Stop hook" "dad-guard-copilot.ps1 (adapts the verdict to Copilot's JSON+exit-0 contract)" }
      else { Say "WARN" "copilot Stop hook" "dad.json does not call dad-guard-copilot.ps1" "re-run install.cmd -CopilotCli" }
      if ($cjson -match 'dad-loopguard') { Say "OK" "copilot PreToolUse hook" "dad-loopguard.ps1 (covers a SUBAGENT's own tool calls)" }
      else { Say "WARN" "copilot PreToolUse hook" "dad.json does not call dad-loopguard.ps1" "re-run install.cmd -CopilotCli" }
      # A hook pointing at a kit folder that has MOVED fires on every turn and fails - the stale-path trap.
      if ($cjson -notmatch [regex]::Escape($kit.Replace('\','\\'))) {
        Say "WARN" "copilot hook path" "dad.json does not point at THIS kit ($kit)" "re-run install.cmd -CopilotCli from this folder"
      } else { Say "OK" "copilot hook path" "points at this kit" }
    } catch { Say "WARN" "copilot hooks" "dad.json is not readable/valid JSON" "re-run install.cmd -CopilotCli" }
  }

  # C2f: version drift is LOUD at setup and silent at runtime. A changed harness breaks the gates with no
  # error at all, so setup is the only honest place to say the contract may no longer hold.
  if ($haveCopilot -and $measured) {
    $cver = ""
    try { $cver = ((copilot --version 2>&1 | Out-String) -split "`n" | Select-Object -First 1).Trim() } catch { }
    # EXTRACT then compare for EQUALITY - never substring. A longer build number, or one with a wider major
    # version, CONTAINS the measured one as a substring, so a -match test reports OK on an unmeasured
    # harness and quietly defeats C2f's only mechanism. (No literal version here on purpose: C2f keeps ONE
    # source of truth for that number, and test-kit.ps1 fails this file if it carries its own copy.)
    $cverNum = ""
    $dvm = [regex]::Match($cver, '\d+(\.\d+)+')
    if ($dvm.Success) { $cverNum = $dvm.Value }
    if ($cverNum -and ($cverNum -ne $measured)) {
      Say "WARN" "copilot version" "contract C2 was measured against $measured; you are on '$cver'" `
          "re-measure DESIGN.md C2a-C2e (hook location, casing, block semantics) - a mismatch fails SILENTLY"
    } elseif ($cverNum) { Say "OK" "copilot version" "matches the measured contract ($measured)" }
  }
}

# ---------------------------------------------------------------- summary
Write-Host ""
if ($script:fails -eq 0 -and $script:warns -eq 0) { Write-Host "== all clear ==" -ForegroundColor Green }
else { Write-Host ("== {0} fail, {1} warn ==" -f $script:fails, $script:warns) -ForegroundColor $(if ($script:fails) { "Red" } else { "Yellow" }) }
if ($script:fixes.Count) {
  Write-Host "`nSuggested next steps:" -ForegroundColor Cyan
  foreach ($f in ($script:fixes | Select-Object -Unique)) { Write-Host "  - $f" }
}
exit $(if ($script:fails) { 1 } else { 0 })
