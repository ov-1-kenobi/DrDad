# use-model.ps1 - switch the Claude Code session model in one command.
# Edits ANTHROPIC_MODEL in %USERPROFILE%\.claude\settings.json. Start a NEW Claude Code
# session (or reload the extension) afterward to apply.
#
# Usage:
#   .\use-model.ps1 <alias>     -> aliases + roles are in models.json (dev/coder/oss/gemma/quality/fast)
#   .\use-model.ps1 <name|id>   -> any Ollama tag, or any Anthropic model id, passes through
#
# LOCAL vs CLOUD is DERIVED from settings.json (an Ollama base-URL = local, its absence = cloud - exactly
# how install.ps1 (Cloud, the default) vs install.ps1 -Local leave it). An alias then resolves to its Ollama tag OR its Anthropic
# 'cloud' id to match how the kit was installed. See what exists (local): sync-models.cmd -Report

# Basalt recorded (S79, contract C12): DRDAD_LOCAL_SERVER=basalt in a Local install - an alias must be one Basalt serves,
# ANTHROPIC_MODEL gets its served name, and the run-time /health check runs. -Server is NOT a parameter: an unknown
# parameter is an error (CmdletBinding), so the server is changed only by install.ps1.
[CmdletBinding()]
param([Parameter(Mandatory)][string]$which)
$ErrorActionPreference = "Stop"

$settings = Join-Path $env:USERPROFILE ".claude\settings.json"
if (-not (Test-Path $settings)) { throw "Not found: $settings  (run install.ps1 first)" }
$json = Get-Content $settings -Raw | ConvertFrom-Json

# S79: is Basalt the recorded server of a LOCAL install? (-Cloud leaves the record but drops the base URL: cloud path then.)
$envNames = @(); try { $envNames = @($json.env.PSObject.Properties.Name) } catch { }
$isBasalt = $false; $basaltDir = ""
if (($envNames -contains 'DRDAD_LOCAL_SERVER') -and ("$($json.env.DRDAD_LOCAL_SERVER)".ToLowerInvariant() -eq 'basalt') -and
    ($envNames -contains 'ANTHROPIC_BASE_URL') -and "$($json.env.ANTHROPIC_BASE_URL)") {
  $isBasalt = $true
  if ($envNames -contains 'DRDAD_BASALT_DIR') { $basaltDir = "$($json.env.DRDAD_BASALT_DIR)" }
}
if ($isBasalt) {
  . (Join-Path $PSScriptRoot "install-mode.ps1")
  $mfPath = Join-Path $PSScriptRoot "models.json"
  $bs = $null
  if (Test-Path $mfPath) { $bs = @((Get-Content $mfPath -Raw | ConvertFrom-Json).servers | Where-Object { $_.id -eq 'basalt' })[0] }
  if (-not $bs) { Write-Host "use-model: models.json has no 'basalt' entry under servers - nothing was changed." -ForegroundColor Red; exit 1 }
  $entry = @($bs.models | Where-Object { $_.alias -eq $which })
  if ($entry.Count -eq 0) {
    $served = @($bs.models | ForEach-Object { $_.alias })
    Write-Host "use-model: '$which' is not served by Basalt. Basalt serves: $($served -join ', '). Nothing was changed." -ForegroundColor Red
    exit 1
  }
  $served = [string]$entry[0].serverName
  $json.env.ANTHROPIC_MODEL = $served
  $out = $json | ConvertTo-Json -Depth 10
  [System.IO.File]::WriteAllText($settings, $out, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "ANTHROPIC_MODEL = $served  (local mode, Basalt serves $which as $served)" -ForegroundColor Green
  # The run-time check (C12): /health within 5 s, loaded, the configured served name, max_context at least maxContext.
  $healthUrl = ([string]$bs.baseUrl).TrimEnd('/') + [string]$bs.health
  $startCmd = 'Set-Location "' + $basaltDir + '"; .\' + (([string]$bs.exe).Replace('/', '\')) + ' ' + ([string]$bs.startArgs).Replace('{config}', '"' + (Get-BasaltConfigPath) + '"')
  $h = $null
  try { $h = (Invoke-WebRequest -Uri $healthUrl -TimeoutSec 5 -UseBasicParsing -ErrorAction Stop).Content | ConvertFrom-Json } catch { $h = $null }
  if ($null -eq $h) {
    Write-Host "WARNING: Basalt not answering at $healthUrl - start it: $startCmd" -ForegroundColor Yellow
  } else {
    $bad = @()
    if ("$($h.loaded)" -ne 'True') { $bad += "loaded is '$($h.loaded)', expected true" }
    if ("$($h.model)" -cne $served) { $bad += "model is '$($h.model)', expected '$served'" }
    $mc = 0; [int]::TryParse("$($h.max_context)", [ref]$mc) | Out-Null
    if ($mc -lt [int]$entry[0].maxContext) { $bad += "max_context is '$($h.max_context)', expected at least $($entry[0].maxContext)" }
    if ($bad.Count -gt 0) { Write-Host "WARNING: Basalt answers at $healthUrl but $($bad -join '; ') - start it: $startCmd" -ForegroundColor Yellow }
    else { Write-Host "Basalt /health: loaded, model $($h.model), max_context $($h.max_context)." -ForegroundColor Green }
  }
  Write-Host "Start a new Claude Code session (or reload the extension) to apply." -ForegroundColor Cyan
  exit 0
}

# Mode: an Ollama base-URL means LOCAL; its absence means CLOUD.
$baseUrl = ""
try { $baseUrl = "$($json.env.ANTHROPIC_BASE_URL)" } catch { }
$cloud = -not ($baseUrl -match '11434|localhost')
$modeLabel = if ($cloud) { "cloud" } else { "local" }

# Aliases come from models.json (single source of truth); a raw tag/id also works.
$map = @{}
$manifest = Join-Path $PSScriptRoot "models.json"
if (Test-Path $manifest) {
  foreach ($m in (Get-Content $manifest -Raw | ConvertFrom-Json).models) {
    $map[$m.alias] = if ($cloud -and $m.cloud) { $m.cloud } else { $m.name }
  }
}
$model = if ($map.ContainsKey($which)) { $map[$which] } else { $which }
if (-not $map.ContainsKey($which) -and $map.Count -gt 0 -and $which -notmatch '[:\\/]') {
  Write-Host "('$which' is not an alias in models.json - passing it through as a model tag.)" -ForegroundColor DarkYellow
  Write-Host "Known aliases: $((($map.Keys | Sort-Object) -join ', '))" -ForegroundColor DarkYellow
}

$json.env.ANTHROPIC_MODEL = $model
$out = $json | ConvertTo-Json -Depth 10
[System.IO.File]::WriteAllText($settings, $out, (New-Object System.Text.UTF8Encoding($false)))

Write-Host "ANTHROPIC_MODEL = $model  ($modeLabel mode)" -ForegroundColor Green
Write-Host "Start a new Claude Code session (or reload the extension) to apply." -ForegroundColor Cyan
