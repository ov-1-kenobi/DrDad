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
# An alias whose pack file is absent is refused (S87, C12): one line, non-zero exit, nothing written.
[CmdletBinding()]
param([Parameter(Position = 0)][string]$which = "")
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

# S79 / C12 (T79.5): no argument -> list what the recorded server serves, then what it does not (the other server only).
# Lines: "server: <Name> (<baseUrl>)"; per alias "  <alias> -> <served name>  <label>" + " [default]" / " [not downloaded]";
# last "not served here (<Other> only): <aliases>" - omitted when the list is empty. A prompt for the alias is gone.
if (-not $which) {
  $mfPath0 = Join-Path $PSScriptRoot "models.json"
  if (-not (Test-Path $mfPath0)) { Write-Host "use-model: models.json not found - nothing to list." -ForegroundColor Red; exit 1 }
  $mf0 = Get-Content $mfPath0 -Raw | ConvertFrom-Json
  $bs0 = @($mf0.servers | Where-Object { $_.id -eq 'basalt' })[0]
  $os0 = @($mf0.servers | Where-Object { $_.id -eq 'ollama' })[0]
  $lines = @()
  if ($isBasalt) {
    if (-not $bs0) { Write-Host "use-model: models.json has no 'basalt' entry under servers - nothing was changed." -ForegroundColor Red; exit 1 }
    . (Join-Path $PSScriptRoot "install-mode.ps1")
    $pk = ""; if ($envNames -contains 'DRDAD_BASALT_PACK') { $pk = "$($json.env.DRDAD_BASALT_PACK)" }
    $lines += "server: Basalt ($($bs0.baseUrl))"
    foreach ($p in @(Get-BasaltEntryPacks $bs0 $basaltDir $pk)) {
      $l = "  $($p.Entry.alias) -> $($p.Entry.serverName)  $($p.Entry.label)"
      if ($p.IsDefault) { $l += ' [default]' }
      if (-not $p.Exists) { $l += ' [not downloaded]' }
      $lines += $l
    }
    $mine = @($bs0.models | ForEach-Object { [string]$_.alias })
    $other = @($mf0.models | ForEach-Object { [string]$_.alias } | Where-Object { $mine -cnotcontains $_ })
    $otherName = 'Ollama'
  } else {
    $ou = if ($os0) { [string]$os0.baseUrl } else { "http://localhost:11434" }
    $lines += "server: Ollama ($ou)"
    foreach ($m in @($mf0.models)) {
      $role = [string]$m.role; $i = $role.IndexOf(' - ')
      $label = if ($i -ge 0) { $role.Substring(0, $i) } else { $role }
      $l = "  $($m.alias) -> $($m.name)  $label"
      if ($m.default) { $l += ' [default]' }
      $lines += $l
    }
    $mine = @($mf0.models | ForEach-Object { [string]$_.alias })
    $other = @(); if ($bs0) { $other = @($bs0.models | ForEach-Object { [string]$_.alias } | Where-Object { $mine -cnotcontains $_ }) }
    $otherName = 'Basalt'
  }
  if ($other.Count -gt 0) { $lines += "not served here ($otherName only): $($other -join ', ')" }
  foreach ($l in $lines) { Write-Host $l }
  exit 0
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
  # S87 / C12: an alias whose pack file is absent is refused (Exists only - no separate Test-Path); nothing is written.
  $pk = ""; if ($envNames -contains 'DRDAD_BASALT_PACK') { $pk = "$($json.env.DRDAD_BASALT_PACK)" }
  $pe = @(Get-BasaltEntryPacks $bs $basaltDir $pk | Where-Object { [string]$_.Entry.alias -eq $which })[0]
  if ($pe -and -not $pe.Exists) {
    Write-Host "use-model: '$which' is not downloaded - its pack file is missing: $($pe.PackPath). Nothing was changed." -ForegroundColor Red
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
