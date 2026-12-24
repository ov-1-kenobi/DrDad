<#
.SYNOPSIS
  File work for the OpenCode probe, round 2 (S82's gate; contract C15 (i)). Called by run-probe.cmd.
.DESCRIPTION
  Three modes, one per call:
    -Scratch <dir> -Model <selector> -Marker <marker> [-Pin <selector>]
        builds the scratch folder from the tracked fixture: project\ (with opencode.json taken from
        variants\ and the dev-path placeholder rewritten to -KitHome), config\ (the scratch user-level
        folder, with the plugin copied in as probe-user.js), prompts\<phase>.txt and capture\.
        Refuses a scratch folder that already holds project\ (one line, exit 2, nothing written).
    -RealInstall -Scratch <dir> [-RealDir <dir>]
        writes the THREE probe files of the real user-level folder (default <USERPROFILE>\.config\opencode):
        agents\probe-real-agent.md, commands\probe-real-cmd.md, plugins\probe-real.js. Refuses when one of
        them exists already (exit 1, nothing written). The folders it had to create are noted in
        <scratch>\capture\real-created.txt.
    -RealRemove -Scratch <dir> [-RealDir <dir>]
        removes those three files - each only when its content is still what this script wrote - and then
        the folders noted as created, each only when it is empty. It removes nothing else.
    -McpForm <absolute|dollar|env|percent> -Scratch <dir> -Model <selector> -Marker <marker>
        (round 3, called by run-mcp-probe.cmd on a scratch folder the first mode prepared) rewrites
        project\opencode.json to the SHAPE of templates\_common\opencode.json with the local-tools command
        written in the named form - the real path, ${DAD_HOME}\..., {env:DAD_HOME}\... or %DAD_HOME%\... -
        writes prompts\M.txt, and copies the file it wrote to capture\opencode-json-<form>.txt.
  The plugin is inert without the environment variable OPENCODE_PROBE_LOG, so a copy left behind does nothing.
  ASCII, LF, no BOM for everything written. The logic lives in functions; dot-sourcing defines them only.
#>
[CmdletBinding()]
param(
  [string]$Scratch,
  [string]$Model,
  [string]$Marker,
  [string]$Pin,
  [string]$KitHome,
  [string]$RealDir,
  [string]$McpForm,
  [switch]$RealInstall,
  [switch]$RealRemove
)

$script:ProbePlaceholder = 'C:\Projects\Claude\MCP\DrDad'
$script:ProbePrompt = 'Use the subagent tool to hand this unit to the {AGENT} sub-agent, and give it this run marker: {MARKER}. Wait for its report and repeat that report in your reply. Do not make the local-tools calls yourself.'

function Write-ProbeText([string]$Path, [string]$Text) {
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
  [System.IO.File]::WriteAllText($Path, ($Text -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
}

function Read-ProbeText([string]$Path) {
  return ([System.IO.File]::ReadAllText($Path) -replace "`r`n", "`n")
}

function Copy-ProbeTree([string]$From, [string]$To) {
  foreach ($f in Get-ChildItem -LiteralPath $From -Recurse -File -Force) {
    $rel = $f.FullName.Substring($From.TrimEnd('\').Length + 1)
    Write-ProbeText (Join-Path $To $rel) (Read-ProbeText $f.FullName)
  }
}

# The variant: Basalt is a hand-declared provider (C15 (h)); every other selector takes the plain entry.
function Get-ProbeVariantName([string]$Model) {
  if ($Model -match '^(?i)basalt/') { return 'opencode.basalt.json' }
  return 'opencode.ollama.json'
}

function Get-ProbePrompts([string]$Marker, [bool]$WithPin) {
  $p = [ordered]@{}
  $one = { param($agent) $script:ProbePrompt.Replace('{AGENT}', $agent).Replace('{MARKER}', $Marker) }
  $p['A'] = & $one 'probe-agent'
  if ($WithPin) { $p['B'] = & $one 'probe-pin-agent' }
  $p['P'] = & $one 'probe-perm-agent'
  $p['C'] = & $one 'probe-user-agent'
  $p['D1'] = '/probe-cmd alpha beta'
  $p['C2'] = '/probe-user-cmd gamma delta'
  $p['E'] = & $one 'probe-real-agent'
  $p['E2'] = '/probe-real-cmd epsilon zeta'
  return $p
}

function New-ProbeScratch([string]$Source, [string]$Scratch, [string]$Model, [string]$Marker, [string]$Pin, [string]$KitHome) {
  if (Test-Path -LiteralPath (Join-Path $Scratch 'project')) { throw "the scratch folder already holds project\ - give a new, empty folder (nothing written): $Scratch" }
  $exe = Join-Path $KitHome 'local-tools\bin\Release\net8.0\local-tools.exe'
  if (-not (Test-Path -LiteralPath $exe)) { throw "no local-tools.exe under the installed kit (nothing written): $exe" }
  Copy-ProbeTree (Join-Path $Source 'project') (Join-Path $Scratch 'project')
  Copy-ProbeTree (Join-Path $Source 'config') (Join-Path $Scratch 'config')
  [void][System.IO.Directory]::CreateDirectory((Join-Path $Scratch 'capture'))

  $json = Read-ProbeText (Join-Path (Join-Path $Source 'variants') (Get-ProbeVariantName $Model))
  $from = $script:ProbePlaceholder.Replace('\', '\\')
  if (-not $json.Contains($from)) { throw 'the variant does not hold the dev-path placeholder' }
  Write-ProbeText (Join-Path $Scratch 'project\opencode.json') $json.Replace($from, $KitHome.TrimEnd('\').Replace('\', '\\'))

  $plugin = Read-ProbeText (Join-Path $Source 'project\.opencode\plugins\probe-log.js')
  Write-ProbeText (Join-Path $Scratch 'config\opencode\plugins\probe-user.js') $plugin

  $pinFile = Join-Path $Scratch 'project\.opencode\agents\probe-pin-agent.md'
  if ($Pin) { Write-ProbeText $pinFile (Read-ProbeText $pinFile).Replace('{PINMODEL}', $Pin) }
  else { [System.IO.File]::Delete($pinFile) }

  $prompts = Get-ProbePrompts $Marker ([bool]$Pin)
  foreach ($k in $prompts.Keys) { Write-ProbeText (Join-Path $Scratch "prompts\$k.txt") $prompts[$k] }
  return $prompts.Keys
}

# The three files of the real user-level folder, made from the scratch user-level ones: USER -> REAL.
function Get-ProbeRealFiles([string]$Scratch, [string]$RealDir) {
  $cfg = Join-Path $Scratch 'config\opencode'
  return @(
    [pscustomobject]@{ Path = (Join-Path $RealDir 'agents\probe-real-agent.md'); Text = (Read-ProbeText (Join-Path $cfg 'agents\probe-user-agent.md')).Replace('USER', 'REAL').Replace('user-level folder', 'real user-level folder') }
    [pscustomobject]@{ Path = (Join-Path $RealDir 'commands\probe-real-cmd.md'); Text = (Read-ProbeText (Join-Path $cfg 'commands\probe-user-cmd.md')).Replace('USER', 'REAL').Replace('user-level folder', 'real user-level folder') }
    [pscustomobject]@{ Path = (Join-Path $RealDir 'plugins\probe-real.js'); Text = (Read-ProbeText (Join-Path $cfg 'plugins\probe-user.js')) }
  )
}

function Install-ProbeReal([string]$Scratch, [string]$RealDir) {
  $files = Get-ProbeRealFiles $Scratch $RealDir
  foreach ($f in $files) { if (Test-Path -LiteralPath $f.Path) { throw "already there, so nothing was written: $($f.Path)" } }
  $created = New-Object System.Collections.Generic.List[string]
  foreach ($d in @($RealDir) + @($files | ForEach-Object { Split-Path -Parent $_.Path })) {
    $walk = $d
    $missing = New-Object System.Collections.Generic.List[string]
    while ($walk -and -not (Test-Path -LiteralPath $walk)) { $missing.Add($walk); $walk = Split-Path -Parent $walk }
    foreach ($m in $missing) { if (-not $created.Contains($m)) { $created.Add($m) } }
  }
  foreach ($f in $files) { Write-ProbeText $f.Path $f.Text }
  Write-ProbeText (Join-Path $Scratch 'capture\real-created.txt') ((@($created) -join "`n") + "`n")
  return $files
}

function Remove-ProbeReal([string]$Scratch, [string]$RealDir) {
  $report = New-Object System.Collections.Generic.List[string]
  foreach ($f in (Get-ProbeRealFiles $Scratch $RealDir)) {
    if (-not (Test-Path -LiteralPath $f.Path)) { $report.Add("not there: $($f.Path)"); continue }
    if ((Read-ProbeText $f.Path) -ne ($f.Text -replace "`r`n", "`n")) { $report.Add("LEFT IN PLACE (its content is not what the probe wrote): $($f.Path)"); continue }
    [System.IO.File]::Delete($f.Path)
    $report.Add("removed: $($f.Path)")
  }
  $note = Join-Path $Scratch 'capture\real-created.txt'
  if (Test-Path -LiteralPath $note) {
    $dirs = @((Read-ProbeText $note) -split "`n" | Where-Object { $_ } | Sort-Object { $_.Length } -Descending)
    foreach ($d in $dirs) {
      if (-not (Test-Path -LiteralPath $d)) { continue }
      if (@(Get-ChildItem -LiteralPath $d -Force).Count -gt 0) { $report.Add("folder kept (not empty): $d"); continue }
      [System.IO.Directory]::Delete($d)
      $report.Add("folder removed (the probe had created it): $d")
    }
  }
  return $report
}

# Round 3: the forms of the local-tools command in opencode.json. Only 'absolute' was measured before
# (C15 (c)); the others are what a TRACKED file could hold, and whether OpenCode expands any is the question.
$script:ProbeMcpTail = '\local-tools\bin\Release\net8.0\local-tools.exe'
$script:ProbeMcpForms = @('absolute', 'dollar', 'env', 'percent')

function Get-ProbeMcpCommand([string]$Form, [string]$KitHome) {
  switch ($Form) {
    'absolute' { return $KitHome.TrimEnd('\') + $script:ProbeMcpTail }
    'dollar'   { return '${DAD_HOME}' + $script:ProbeMcpTail }
    'env'      { return '{env:DAD_HOME}' + $script:ProbeMcpTail }
    'percent'  { return '%DAD_HOME%' + $script:ProbeMcpTail }
  }
  throw "unknown -McpForm '$Form' (one of: $($script:ProbeMcpForms -join ', '))"
}

function Get-ProbeMcpPrompt([string]$Marker) {
  return "Call the tool local-tools_list_datasheets exactly once, with no arguments, and then reply with exactly: MCP-OK-$Marker. If you have no tool of that name, make no tool call at all and reply with exactly: MCP-NO-TOOL-$Marker."
}

function Set-ProbeMcpForm([string]$Source, [string]$Scratch, [string]$Model, [string]$Marker, [string]$Form, [string]$KitHome) {
  $project = Join-Path $Scratch 'project'
  if (-not (Test-Path -LiteralPath $project)) { throw "no project\ under the scratch folder - prepare it first (nothing written): $Scratch" }
  $command = Get-ProbeMcpCommand $Form $KitHome
  $variant = 'opencode.mcpform.ollama.json'
  if ($Model -match '^(?i)basalt/') { $variant = 'opencode.mcpform.basalt.json' }
  $json = Read-ProbeText (Join-Path (Join-Path $Source 'variants') $variant)
  if (-not $json.Contains('{COMMAND}')) { throw "the variant $variant does not hold the {COMMAND} token" }
  $text = $json.Replace('{COMMAND}', $command.Replace('\', '\\'))
  Write-ProbeText (Join-Path $project 'opencode.json') $text
  Write-ProbeText (Join-Path $Scratch "capture\opencode-json-$Form.txt") $text
  Write-ProbeText (Join-Path $Scratch 'prompts\M.txt') (Get-ProbeMcpPrompt $Marker)
  return $command
}

if ($MyInvocation.InvocationName -eq '.') { return }

try {
  if (-not $Scratch) { throw 'give -Scratch <folder>' }
  if ($McpForm) {
    if (-not $Model) { throw 'give -Model <provider/model>' }
    if (-not $Marker) { throw 'give -Marker <marker>' }
    if (-not $KitHome) { $KitHome = $env:DAD_HOME }
    if (-not $KitHome) { throw 'DAD_HOME is not set and no -KitHome was given: the installed kit is unknown' }
    $written = Set-ProbeMcpForm $PSScriptRoot $Scratch $Model $Marker $McpForm $KitHome
    Write-Host "       opencode.json: command = $written"
    exit 0
  }
  if (-not $RealDir) { $RealDir = Join-Path $env:USERPROFILE '.config\opencode' }
  if ($RealInstall) {
    $files = Install-ProbeReal $Scratch $RealDir
    foreach ($f in $files) { Write-Host "       written: $($f.Path)" }
    exit 0
  }
  if ($RealRemove) {
    foreach ($line in (Remove-ProbeReal $Scratch $RealDir)) { Write-Host "       $line" }
    exit 0
  }
  if (-not $Model) { throw 'give -Model <provider/model>' }
  if (-not $Marker) { throw 'give -Marker <marker>' }
  if (-not $KitHome) { $KitHome = $env:DAD_HOME }
  if (-not $KitHome) { throw 'DAD_HOME is not set and no -KitHome was given: the installed kit is unknown' }
  $phases = New-ProbeScratch $PSScriptRoot $Scratch $Model $Marker $Pin $KitHome
  Write-Host "       scratch prepared: $Scratch (prompts: $(@($phases) -join ', '))"
  exit 0
} catch {
  Write-Host "STOP: $($_.Exception.Message)"
  if ($RealInstall) { exit 1 }
  exit 2
}
