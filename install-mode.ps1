# install-mode.ps1 - dot-sourced library (Story S29, contract C6). No work at load.
# Resolve-InstallMode is PURE: it reads $SettingsPath (only when no flag is given), and writes
# and prints nothing. install.ps1 acts on the returned object.
#
# Returns [pscustomobject] Mode ('Cloud'|'Local'|'Hybrid', $null on conflict),
#   Reason ('default'|'kept'|'explicit'), ReasonText, Conflict (string|$null), Warn (string|$null).

function Resolve-InstallMode {
  param([bool]$LocalFlag, [bool]$CloudFlag, [bool]$HybridFlag, [string]$SettingsPath)

  $mode = $null; $reason = 'default'; $conflict = $null; $warn = $null

  if ($LocalFlag -and ($CloudFlag -or $HybridFlag)) {
    if ($CloudFlag -and $HybridFlag) { $conflict = '-Local conflicts with -Cloud and -Hybrid' }
    elseif ($HybridFlag)             { $conflict = '-Local conflicts with -Hybrid' }
    else                             { $conflict = '-Local conflicts with -Cloud' }
    return [pscustomobject]@{ Mode = $null; Reason = $null; ReasonText = $null; Conflict = $conflict; Warn = $null }
  }

  if ($HybridFlag -or $CloudFlag -or $LocalFlag) {
    $reason = 'explicit'
    if ($HybridFlag)     { $mode = 'Hybrid' }
    elseif ($CloudFlag)  { $mode = 'Cloud' }
    else                 { $mode = 'Local' }
  } else {
    $mode = 'Cloud'; $reason = 'default'
    if ($SettingsPath -and (Test-Path -LiteralPath $SettingsPath)) {
      $cfg = $null; $ok = $true
      try { $cfg = Get-Content -LiteralPath $SettingsPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop }
      catch { $ok = $false; $warn = "could not parse $SettingsPath - treating it as nothing to keep (Cloud)" }
      if ($ok -and $cfg -and (@($cfg.PSObject.Properties | ForEach-Object { $_.Name }) -contains 'env') -and $cfg.env) {
        $names = @($cfg.env.PSObject.Properties | ForEach-Object { $_.Name })
        if (($names -contains 'ANTHROPIC_BASE_URL') -and "$($cfg.env.ANTHROPIC_BASE_URL)") {
          $mode = 'Local'; $reason = 'kept'
        } elseif (($names -contains 'LOCALTOOLS_HYBRID') -and ("$($cfg.env.LOCALTOOLS_HYBRID)" -eq '1')) {
          $mode = 'Hybrid'; $reason = 'kept'
        }
      }
    }
  }

  $text = switch ($reason) {
    'default'  { 'default (no flag, nothing installed to keep)' }
    'kept'     { 'kept from the existing install (pass -Cloud to switch)' }
    'explicit' { 'explicit flag' }
  }
  [pscustomobject]@{ Mode = $mode; Reason = $reason; ReasonText = $text; Conflict = $null; Warn = $warn }
}

# ---- S58 / contract C10: the per-agent model pin. Functions only, no work at load.

# Reads the manifest's agentModels table and returns ONE object: Pins (ordered map agent -> cloud id), Errors, Warns.
# Reads only; never writes. A manifest without agentModels gives no pins and no error.
function Get-AgentModelPlan([string]$ManifestPath, [string]$AgentsDir) {
  $pins = [ordered]@{}; $errors = @(); $warns = @()
  try { $mf = Get-Content -LiteralPath $ManifestPath -Raw -Encoding UTF8 | ConvertFrom-Json }
  catch {
    $errors += "models.json is not valid JSON: $($_.Exception.Message)"
    return [pscustomobject]@{ Pins = $pins; Errors = $errors; Warns = $warns }
  }
  $have = @($mf.PSObject.Properties | ForEach-Object { $_.Name })
  if (($have -contains 'agentModels') -and $mf.agentModels) {
    foreach ($p in @($mf.agentModels.PSObject.Properties)) {
      $agent = $p.Name; $alias = [string]$p.Value
      $entry = @($mf.models | Where-Object { $_.alias -eq $alias })
      if ($entry.Count -eq 0) { $errors += "agentModels: '$agent' -> '$alias' is not the alias of a models entry"; continue }
      $cloud = ""
      if ($entry[0].PSObject.Properties.Name -contains 'cloud') { $cloud = [string]$entry[0].cloud }
      if (-not $cloud.Trim()) { $errors += "agentModels: '$agent' -> '$alias' has no cloud id"; continue }
      if (-not (Test-Path -LiteralPath (Join-Path $AgentsDir "$agent.md") -PathType Leaf)) {
        $warns += "agentModels: '$agent' has no file under global\agents - no pin written for it"; continue
      }
      $pins[$agent] = $cloud.Trim()
    }
  }
  [pscustomobject]@{ Pins = $pins; Errors = $errors; Warns = $warns }
}

# Returns $Text with the frontmatter's model: line set by C10's rule: every frontmatter line beginning with
# 'model:' is taken out; a non-empty $ModelId goes in as the LAST frontmatter line, in the line ending found.
function Set-AgentModelLine([string]$Text, [string]$ModelId) {
  if (-not $Text) { return $Text }
  $segs = @([regex]::Split($Text, '(?<=\n)') | Where-Object { $_ -ne '' })
  $strip = { param($s) $s.TrimEnd("`r", "`n") }
  if ($segs.Count -lt 2 -or (& $strip $segs[0]) -ne '---') { return $Text }
  $close = -1
  for ($i = 1; $i -lt $segs.Count; $i++) { if ((& $strip $segs[$i]) -eq '---') { $close = $i; break } }
  if ($close -lt 0) { return $Text }
  $front = @()
  for ($i = 1; $i -lt $close; $i++) { if (-not ($segs[$i].StartsWith('model:'))) { $front += $segs[$i] } }
  $prev = if ($front.Count -gt 0) { $front[$front.Count - 1] } else { $segs[0] }
  $eol = if ($prev.EndsWith("`r`n")) { "`r`n" } else { "`n" }
  if ($ModelId) { $front += "model: $ModelId$eol" }
  $out = @($segs[0]) + $front + @($segs[$close..($segs.Count - 1)])
  return ($out -join '')
}

# The id on the frontmatter's model: line, or ''.
function Get-AgentModelLine([string]$Text) {
  if (-not $Text) { return '' }
  $segs = @([regex]::Split($Text, '(?<=\n)') | Where-Object { $_ -ne '' })
  if ($segs.Count -lt 2 -or $segs[0].TrimEnd("`r", "`n") -ne '---') { return '' }
  for ($i = 1; $i -lt $segs.Count; $i++) {
    $l = $segs[$i].TrimEnd("`r", "`n")
    if ($l -eq '---') { break }
    if ($l.StartsWith('model:')) { return $l.Substring(6).Trim() }
  }
  return ''
}

# ---- S78 / contract C12: the Basalt readiness check. Functions only, no work at load.

# Runs '<exe> --version'; returns @{ Exit; Text }. Exit is -1 when the process could not start.
function Invoke-BasaltVersionProbe([string]$Exe) {
  try {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $Exe; $psi.Arguments = '--version'
    $psi.UseShellExecute = $false; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.CreateNoWindow = $true
    $p = [System.Diagnostics.Process]::Start($psi)
    $out = $p.StandardOutput.ReadToEnd(); $err = $p.StandardError.ReadToEnd()
    $p.WaitForExit()
    return @{ Exit = $p.ExitCode; Text = "$out $err" }
  } catch { return @{ Exit = -1; Text = '' } }
}

# C12 install-time readiness: five checks in order, the first failure is the reason. Pure: prints and writes nothing.
# -Server is the basalt entry of models.json 'servers'. Returns Ok, Check (1-5, 0 when ok), Reason, Version, Info.
function Test-BasaltReady($Server, [string]$Dir, [string]$Pack) {
  $ver = $null; $info = $null
  $fail = {
    param($n, $why)
    [pscustomobject]@{ Ok = $false; Check = $n; Reason = $why; Version = $ver; Info = $null }
  }
  if (-not $Dir -or -not (Test-Path -LiteralPath $Dir -PathType Container)) {
    $shown = if ($Dir) { "$Dir does not exist" } else { "$($Server.homeEnv) is not set" }
    return (& $fail 1 $shown)
  }
  $exe = Join-Path $Dir $Server.exe
  if (-not (Test-Path -LiteralPath $exe -PathType Leaf)) { return (& $fail 2 "$exe does not exist") }
  $probe = Invoke-BasaltVersionProbe $exe
  $m = [regex]::Match([string]$probe.Text, 'v(\d+\.\d+\.\d+)')
  $why3 = "$exe --version failed (cuBLAS 13 DLLs on PATH?)"
  if ($probe.Exit -ne 0 -or -not $m.Success) { return (& $fail 3 $why3) }
  $ver = $m.Groups[1].Value
  if ([version]$ver -lt [version]$Server.minVersion) {
    return (& $fail 3 "$exe is v$ver, older than the minimum v$($Server.minVersion) (cuBLAS 13 DLLs on PATH?)")
  }
  $py = Join-Path $Dir $Server.python
  if (-not (Test-Path -LiteralPath $py -PathType Leaf)) { return (& $fail 4 "$py does not exist") }
  if ($Pack) {
    $packPath = if ([System.IO.Path]::IsPathRooted($Pack)) { $Pack } else { Join-Path $Dir $Pack }
  } else {
    $dm = @($Server.models | Where-Object { $_.alias -eq $Server.defaultModel })
    $packPath = if ($dm.Count -gt 0) { Join-Path $Dir ([string]$dm[0].pack) } else { $Dir }
  }
  if (-not (Test-Path -LiteralPath $packPath -PathType Leaf)) { return (& $fail 5 "the pack $packPath does not exist") }
  if ([version]$ver -gt [version]$Server.measuredVersion) {
    $info = "INFO: Basalt v$ver is newer than the measured v$($Server.measuredVersion) ($($Server.measured.record))."
  }
  [pscustomobject]@{ Ok = $true; Check = 0; Reason = $null; Version = $ver; Info = $info }
}

function Get-BasaltRefusalLine([string]$Reason) {
  "install refused: Basalt not ready - $Reason. Nothing was changed; -Server Ollama selects Ollama."
}

# ---- S78 / contract C12: the generated Basalt config. ONE place, from the manifest entry.

function ConvertTo-BasaltJsonString([string]$s) { '"' + $s.Replace('\', '\\').Replace('"', '\"') + '"' }

# Compact JSON, C12's key order. -Pack: absolute as given, relative under -Dir, else the default model's manifest pack.
function Get-BasaltConfigJson($Server, [string]$Dir, [string]$Pack) {
  $port = ([uri][string]$Server.baseUrl).Port
  $items = @()
  foreach ($m in @(Get-BasaltEntryPacks $Server $Dir $Pack)) {
    # C12 (T79.5): the default model is always listed (the readiness check already holds its pack); every other
    # entry is listed only when its pack file exists - an absent pack is left out.
    if (-not $m.IsDefault -and -not $m.Exists) { continue }
    $dm = $m.Entry
    $fit = if ($dm.fitMaxTokens) { 'true' } else { 'false' }
    $items += '{"model":' + (ConvertTo-BasaltJsonString $m.PackPath) +
      ',"alias":' + (ConvertTo-BasaltJsonString ([string]$dm.serverName)) +
      ',"gpu":' + [int]$dm.gpu + ',"kv":' + (ConvertTo-BasaltJsonString ([string]$dm.kv)) +
      ',"max-context":' + [int]$dm.maxContext + ',"fit-max-tokens":' + $fit + '}'
  }
  '{"version":2,"models":[' + ($items -join ',') + '],"server":{"port":' + $port + '}}'
}

# Every Basalt manifest entry in manifest order with its absolute pack path and whether that file exists.
# -Pack (DRDAD_BASALT_PACK) overrides the DEFAULT model's pack only: absolute as given, relative under -Dir.
function Get-BasaltEntryPacks($Server, [string]$Dir, [string]$Pack) {
  foreach ($m in @($Server.models)) {
    $isDef = ([string]$m.alias -ceq [string]$Server.defaultModel)
    $rel = if ($isDef -and $Pack) { $Pack } else { [string]$m.pack }
    $abs = if ([System.IO.Path]::IsPathRooted($rel)) { $rel } else { Join-Path $Dir $rel }
    [pscustomobject]@{ Entry = $m; IsDefault = $isDef; PackPath = $abs; Exists = [bool](Test-Path -LiteralPath $abs -PathType Leaf) }
  }
}

function Get-BasaltConfigPath { Join-Path $env:USERPROFILE '.claude\drdad\basalt_config.json' }

# Writes exactly $Json (no newline added) as UTF-8 without BOM. Leaves the file alone when the bytes are equal.
# Returns $true when it wrote, $false when it left the file as it was.
function Write-BasaltConfig([string]$Path, [string]$Json) {
  $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($Json)
  if (Test-Path -LiteralPath $Path -PathType Leaf) {
    $have = [System.IO.File]::ReadAllBytes($Path)
    if ($have.Length -eq $bytes.Length) {
      $same = $true
      for ($i = 0; $i -lt $bytes.Length; $i++) { if ($have[$i] -ne $bytes[$i]) { $same = $false; break } }
      if ($same) { return $false }
    }
  }
  $parent = Split-Path -Parent $Path
  if ($parent) { New-Item -ItemType Directory -Force $parent | Out-Null }
  [System.IO.File]::WriteAllBytes($Path, $bytes)
  return $true
}

# ---- S78 / contract C12: the server selection. PURE: reads $SettingsPath (the recorded env), prints and writes nothing.
# Returns Server ('ollama'|'basalt'), Dir, Pack (the dir/pack to check: given, else recorded), Conflict (usage error text or $null).
function Resolve-InstallServer {
  param([string]$Named, [bool]$CloudFlag, [bool]$LocalFlag, [bool]$WithOllamaModels, [string]$DirGiven, [string]$PackGiven, [string]$SettingsPath)
  $bad = { param($c) [pscustomobject]@{ Server = $null; Dir = $null; Pack = $null; Conflict = $c } }
  if ($Named -and $CloudFlag) { return (& $bad '-Server conflicts with -Cloud') }
  if ($WithOllamaModels -and $CloudFlag) { return (& $bad '-WithOllamaModels conflicts with -Cloud') }
  $recServer = ''; $recDir = ''; $recPack = ''
  if ($SettingsPath -and (Test-Path -LiteralPath $SettingsPath)) {
    try {
      $cfg = Get-Content -LiteralPath $SettingsPath -Raw -ErrorAction Stop | ConvertFrom-Json -ErrorAction Stop
      if ($cfg -and ($cfg.PSObject.Properties.Name -contains 'env') -and $cfg.env) {
        $n = @($cfg.env.PSObject.Properties.Name)
        if ($n -contains 'DRDAD_LOCAL_SERVER') { $recServer = "$($cfg.env.DRDAD_LOCAL_SERVER)".ToLowerInvariant() }
        if ($n -contains 'DRDAD_BASALT_DIR')   { $recDir = "$($cfg.env.DRDAD_BASALT_DIR)" }
        if ($n -contains 'DRDAD_BASALT_PACK')  { $recPack = "$($cfg.env.DRDAD_BASALT_PACK)" }
      }
    } catch { }
  }
  $server = if ($Named) { $Named.ToLowerInvariant() } elseif ($recServer -eq 'basalt') { 'basalt' } else { 'ollama' }
  $dir = if ($DirGiven) { $DirGiven } else { $recDir }
  $pack = if ($PackGiven) { $PackGiven } else { $recPack }
  [pscustomobject]@{ Server = $server; Dir = $dir; Pack = $pack; Conflict = $null }
}
