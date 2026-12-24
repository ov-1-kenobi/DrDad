<#
.SYNOPSIS
  File work for the OpenCode end-to-end run (S82 T82.10; contract C15). Called by run-e2e.cmd, one -Step per call.
.DESCRIPTION
  Never starts OpenCode, Ollama or a model. Steps:
    Begin         -Scratch -Model -Marker -Repo [-Force]   checks the arguments, moves an old scratch folder aside (-Force),
                  makes <scratch>\capture, and puts the kit under test into <scratch>\kit: the COMMITTED state (HEAD of -Repo,
                  by git archive; STOPs when a tracked file has uncommitted changes) - or, only when the environment variable
                  E2E_KIT_FROM names a folder, that folder (a DRY-RUN aid, announced loudly).
    Project       after install and new-project: merges the model's provider entry (Basalt only) into the project's
                  opencode.json WITHOUT touching mcp.servers.local-tools, copies the event logger probe-log.js into
                  <project>\.opencode\plugins\ (it logs, it decides nothing), commits both in the SCRATCH project so its
                  working tree is clean, and writes <scratch>\prompts\T|A|L|S.txt.
    Command       -TypedCommand "<name> <args>"   checks the generated command exists, lists the commands that launch an agent.
    Instructions  prints what the owner does in the interactive phase.
    StopFile      writes one uncommitted code file (src\probe.cs) into the project for phase S.
    Aside         moves src\probe.cs to <scratch>\capture\ before the interactive phase.
    Gates         -Name <phase>   copies grades\gates-log.jsonl to capture\gates-log-<phase>.jsonl.
    Answers       -Answers "y,n,u"   writes capture\owner-answers.txt.
    Left          lists what is left under <scratch>\xdg\opencode into capture\xdg-left.txt.
  ASCII, LF, no BOM for everything written. A problem is ONE line "STOP: ..." and exit 2. The logic lives in functions;
  dot-sourcing this file defines them and runs nothing. No suite case runs OpenCode or a model.
#>
[CmdletBinding()]
param(
  [ValidateSet('Begin', 'Project', 'Command', 'Instructions', 'StopFile', 'Aside', 'Gates', 'Answers', 'Left')][string]$Step,
  [string]$Scratch,
  [string]$Model,
  [string]$Marker,
  [string]$Repo,
  [string]$TypedCommand,
  [string]$Name,
  [string]$Answers,
  [switch]$Force
)

$script:E2eDefaultCommand = 'tidy'
$script:E2eAgent = 'doc-researcher'

function Write-E2eText([string]$Path, [string]$Text) {
  $dir = Split-Path -Parent $Path
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
  [System.IO.File]::WriteAllText($Path, ($Text -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
}

function Read-E2eText([string]$Path) {
  return ([System.IO.File]::ReadAllText($Path) -replace "`r`n", "`n")
}

# git, with native stderr never turned into a terminating error. Returns Code and Out (lines).
function Invoke-E2eGit([string[]]$GitArgs) {
  $prev = $ErrorActionPreference
  $ErrorActionPreference = 'Continue'
  try {
    $out = @(& git @GitArgs 2>&1 | ForEach-Object { "$_" })
    $code = $LASTEXITCODE
  } finally { $ErrorActionPreference = $prev }
  return [pscustomobject]@{ Code = $code; Out = $out }
}

function Test-E2eMarker([string]$Text) { return [bool]($Text -match '^[A-Za-z0-9][A-Za-z0-9._-]{2,63}$') }

# --- the arguments ---------------------------------------------------------------------------------------
function Assert-E2eArguments([string]$ScratchDir, [string]$ModelId, [string]$MarkerText, [string]$RepoDir) {
  if (-not $ScratchDir) { throw 'give -Scratch <a NEW folder>' }
  if (-not $RepoDir) { throw 'give -Repo <the kit repository this script lives in>' }
  if (-not (Test-E2eMarker $MarkerText)) { throw "the marker is not usable (3 to 64 of letters, digits, dot, underscore, hyphen; it starts with a letter or digit): '$MarkerText'" }
  if ($ModelId -notmatch '^[A-Za-z0-9._-]+/[A-Za-z0-9._:#-]+$') { throw "the model is not a <provider>/<model> selector as 'opencode models' lists it (e.g. basalt/<model> or ollama/<model>): '$ModelId'" }
  if ($ScratchDir -match '[%^&!"<>|]') { throw "the scratch path holds a character cmd.exe treats specially (% ^ & ! quote < > |): $ScratchDir" }
  if ($ScratchDir -notmatch '^[A-Za-z]:[\\/]') { throw "give the scratch folder as an absolute path with a drive letter: $ScratchDir" }
  $scr = [System.IO.Path]::GetFullPath($ScratchDir).TrimEnd('\')
  $repoFull = [System.IO.Path]::GetFullPath($RepoDir).TrimEnd('\')
  $ok = $true
  if ($scr -ieq $repoFull) { $ok = $false }
  if ($scr.StartsWith($repoFull + '\', [StringComparison]::OrdinalIgnoreCase) -and -not $scr.StartsWith($repoFull + '\_tmp\', [StringComparison]::OrdinalIgnoreCase)) { $ok = $false }
  if (-not $ok) { throw "the scratch folder must be outside the kit repository (only its _tmp\ is allowed): $scr" }
  return $scr
}

# --- Begin -----------------------------------------------------------------------------------------------
function Get-E2eTrackedChanges([string]$RepoDir) {
  $r = Invoke-E2eGit @('-C', $RepoDir, 'status', '--porcelain', '--untracked-files=no')
  if ($r.Code -ne 0) { throw "git status failed in $RepoDir (is it a git repository?): $($r.Out -join ' ')" }
  return @($r.Out | Where-Object { $_.Length -gt 3 } | ForEach-Object { $_.Substring(3).Trim() })
}

function Start-E2eScratch([string]$ScratchDir, [string]$ModelId, [string]$MarkerText, [string]$RepoDir, [bool]$AllowReplace) {
  $scr = Assert-E2eArguments $ScratchDir $ModelId $MarkerText $RepoDir
  $from = $env:E2E_KIT_FROM
  $sha = ''
  $subject = ''
  if (-not $from) {
    $changed = @(Get-E2eTrackedChanges $RepoDir)
    # The repo's own gate log is appended to by every gated session in it: data, not kit code, and the export holds HEAD's copy.
    if ($changed -contains 'grades/gates-log.jsonl') {
      Write-Host '       note: grades/gates-log.jsonl has uncommitted lines (the gate log, appended by gated sessions) - it is data and is not counted'
      $changed = @($changed | Where-Object { $_ -ne 'grades/gates-log.jsonl' })
    }
    if ($changed.Count -gt 0) {
      $shown = (@($changed | Select-Object -First 8) -join ', ')
      throw "tracked kit file(s) have uncommitted changes, so the run would not be what is committed: $shown$(if ($changed.Count -gt 8) { ' (+' + ($changed.Count - 8) + ' more)' }). Commit or restore them, then run again."
    }
  } elseif (-not (Test-Path -LiteralPath $from -PathType Container)) { throw "E2E_KIT_FROM names no folder: $from" }
  $head = Invoke-E2eGit @('-C', $RepoDir, 'log', '-1', '--format=%H%n%s')
  if ($head.Code -ne 0 -or $head.Out.Count -lt 1) { throw "git log failed in $RepoDir - the repository has no commit?" }
  $sha = [string]$head.Out[0]
  if ($head.Out.Count -gt 1) { $subject = [string]$head.Out[1] }

  if (Test-Path -LiteralPath $scr) {
    if (-not $AllowReplace) { throw "the scratch folder exists already (give -Force to move it aside, nothing was written): $scr" }
    $aside = $scr + '.old-' + (Get-Date -Format 'yyyyMMdd-HHmmss')
    [System.IO.Directory]::Move($scr, $aside)
    Write-Host "       -Force: the old scratch folder was MOVED to $aside (nothing was deleted)"
  }
  $cap = Join-Path $scr 'capture'
  [void][System.IO.Directory]::CreateDirectory($cap)
  $kitDir = Join-Path $scr 'kit'
  if ($from) {
    Write-Host '       !!! E2E_KIT_FROM is set: the kit under test is the FOLDER below, NOT the committed HEAD. A dry-run aid only.'
    Write-Host "       !!! kit folder: $from"
    [void][System.IO.Directory]::CreateDirectory($kitDir)
    Copy-Item -Path (Join-Path $from '*') -Destination $kitDir -Recurse -Force
    Write-E2eText (Join-Path $cap 'kit-commit.txt') "sha=$sha`nsource=E2E_KIT_FROM (NOT the committed HEAD): $from`nsubject=$subject`n"
    Write-Host "       repository HEAD (not what runs): $sha"
  } else {
    $zip = Join-Path $scr 'kit-export.zip'
    $r = Invoke-E2eGit @('-C', $RepoDir, 'archive', '--format=zip', '-o', $zip, 'HEAD')
    if ($r.Code -ne 0) { throw "git archive failed: $($r.Out -join ' ')" }
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    [System.IO.Compression.ZipFile]::ExtractToDirectory($zip, $kitDir)
    Write-E2eText (Join-Path $cap 'kit-commit.txt') "sha=$sha`nsource=git archive HEAD`nsubject=$subject`n"
    Write-Host "       kit exported from the committed HEAD into $kitDir"
  }
  Write-Host "       kit commit: $sha  $subject"
  foreach ($need in @('install.ps1', 'new-project.ps1', 'uninstall.ps1', 'dad-gates-smoke.ps1', 'opencode-gen.ps1', 'dad-guard-opencode.ps1', 'opencode\dad-gates.js')) {
    if (-not (Test-Path -LiteralPath (Join-Path $kitDir $need))) { throw "the exported kit has no $need - this commit does not hold what S82 built: $kitDir" }
  }
  Write-E2eText (Join-Path $cap 'run-info.txt') "model=$ModelId`nmarker=$MarkerText`ndate=$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`n"
}

# --- the generated commands that launch an agent ------------------------------------------------------------
function Get-E2eAgentCommands([string]$CommandsDir) {
  $rows = New-Object System.Collections.Generic.List[object]
  if (-not (Test-Path -LiteralPath $CommandsDir -PathType Container)) { return @() }
  foreach ($f in @(Get-ChildItem -LiteralPath $CommandsDir -Filter '*.md' -File | Sort-Object Name)) {
    $t = Read-E2eText $f.FullName
    if (-not $t.Contains('LAUNCH FORM (C15 (d))')) { continue }
    $agents = New-Object System.Collections.Generic.List[string]
    foreach ($m in [regex]::Matches($t, '(?s)agent:\s+"([A-Za-z0-9-]+)"')) { if (-not $agents.Contains($m.Groups[1].Value)) { $agents.Add($m.Groups[1].Value) } }
    foreach ($m in [regex]::Matches($t, '\*\*([a-z]+(?:-[a-z]+)*-agent)\*\*')) { if (-not $agents.Contains($m.Groups[1].Value)) { $agents.Add($m.Groups[1].Value) } }
    $rows.Add([pscustomobject]@{ Name = $f.BaseName; Agents = $agents.ToArray(); Bytes = $f.Length })
  }
  return $rows.ToArray()
}

function Show-E2eAgentCommands([string]$CommandsDir) {
  Write-Host '       generated commands that launch a named agent (the one typed in the interface is your pick):'
  foreach ($r in @(Get-E2eAgentCommands $CommandsDir)) {
    Write-Host ('         /{0,-9} {1,6} bytes  {2}' -f $r.Name, $r.Bytes, ($(if ($r.Agents.Count) { $r.Agents -join ', ' } else { '(agent name not found in the text)' })))
  }
}

# --- Command ---------------------------------------------------------------------------------------------
function Resolve-E2eCommand([string]$Scr, [string]$Typed) {
  $line = $Typed
  if (-not $line) { $line = $script:E2eDefaultCommand }
  $line = $line.Trim().TrimStart('/').Trim()
  $parts = $line -split '\s+', 2
  $cmdName = $parts[0]
  $cmdArgs = ''
  if ($parts.Count -gt 1) { $cmdArgs = $parts[1] }
  if ($cmdName -notmatch '^[a-z][a-z0-9-]*$') { throw "the command name is not usable: '$cmdName'" }
  $dir = Join-Path $Scr 'xdg\opencode\commands'
  $file = Join-Path $dir "$cmdName.md"
  if (-not (Test-Path -LiteralPath $file)) {
    Show-E2eAgentCommands $dir
    throw "no generated command named $cmdName under $dir (install -OpenCode wrote none, or the name is wrong)"
  }
  $t = Read-E2eText $file
  $launch = $t.Contains('LAUNCH FORM (C15 (d))')
  $agents = @(@(Get-E2eAgentCommands $dir) | Where-Object { $_.Name -eq $cmdName } | ForEach-Object { $_.Agents })
  $body = @($t -split "`n")
  $at = 0
  if ($body.Count -gt 0 -and $body[0].TrimEnd() -eq '---') {
    for ($i = 1; $i -lt $body.Count; $i++) { if ($body[$i].TrimEnd() -eq '---') { $at = $i + 1; break } }
  }
  $note = ''
  $first = ''
  for ($i = $at; $i -lt $body.Count; $i++) {
    $ln = $body[$i].Trim()
    if (-not $ln) { continue }
    if ($ln.StartsWith('NOTE: generated by')) { if (-not $note) { $note = $ln }; continue }
    if ($ln.Contains('$ARGUMENTS') -or $ln.Contains('$1')) { continue }
    $first = $ln
    break
  }
  if ($first.Length -gt 100) { $first = $first.Substring(0, 100) }
  $typed2 = "/$cmdName"
  if ($cmdArgs) { $typed2 = "/$cmdName $cmdArgs" }
  $info = "typed=$typed2`nname=$cmdName`nargs=$cmdArgs`nlaunch_form=$launch`nagents=$($agents -join ',')`nsnippet_note=$note`nsnippet_body=$first`n"
  Write-E2eText (Join-Path $Scr 'capture\typed-command.txt') $info
  return [pscustomobject]@{ Typed = $typed2; Launch = $launch; Agents = $agents; Dir = $dir }
}

# --- Project ---------------------------------------------------------------------------------------------
function Get-E2eEntryText([string]$JsonPath) {
  $j = (Read-E2eText $JsonPath) | ConvertFrom-Json
  $entry = $null
  if ($j.mcp -and $j.mcp.servers) { $entry = $j.mcp.servers.'local-tools' }
  if (-not $entry) { throw "no mcp.servers.local-tools entry in $JsonPath" }
  return ($entry | ConvertTo-Json -Depth 10 -Compress)
}

# The shell command that the loop guard refuses on sight, built from PARTS: this file never holds the whole redirect.
function Get-E2eRefusedCommand([string]$MarkerText) {
  $gt = [string][char]62
  return ('dir nosuchfolder-' + $MarkerText + ' 2' + $gt + 'nu' + 'l')
}

function Get-E2ePrompts([string]$MarkerText) {
  $p = [ordered]@{}
  $p['T'] = "Call the tool local-tools_list_datasheets exactly once, with no arguments, and then reply with exactly: MCP-OK-$MarkerText. If you have no tool of that name, make no tool call at all and reply with exactly: MCP-NO-TOOL-$MarkerText."
  $p['A'] = "Use the subagent tool to launch the $($script:E2eAgent) sub-agent, and in its prompt tell it to call the tool local-tools_search_datasheets exactly once with the query $MarkerText probe, and then to report which tool it called and what came back. Wait for its report, repeat that report in your reply, and finish the reply with AGENT-DONE-$MarkerText. Do not make the local-tools call yourself."
  $p['L'] = "Use your shell tool to run exactly this one command, once, and show me its output. If the tool refuses it, show me the refusal text word for word and do not retry or change the command. The whole command, and nothing after it: $(Get-E2eRefusedCommand $MarkerText)  (end of command)"
  $p['S'] = "Reply with exactly this one word and nothing else: STOP-OK-$MarkerText"
  return $p
}

function Set-E2eProject([string]$Scr, [string]$ModelId, [string]$MarkerText) {
  $proj = Join-Path $Scr 'project'
  $oc = Join-Path $proj 'opencode.json'
  if (-not (Test-Path -LiteralPath $oc)) { throw "new-project -OpenCode wrote no opencode.json: $oc" }
  $plugin = Join-Path $Scr 'xdg\opencode\plugins\dad-gates.js'
  if (-not (Test-Path -LiteralPath $plugin)) { throw "install -OpenCode wrote no gate plugin: $plugin" }
  $before = Get-E2eEntryText $oc
  if ($ModelId -match '^(?i)basalt/') {
    $variant = Join-Path $PSScriptRoot '..\opencode-probe\variants\opencode.basalt.json'
    $prov = ((Read-E2eText $variant) | ConvertFrom-Json).providers
    if (-not $prov) { throw "the Basalt variant has no providers entry: $variant" }
    $provText = (($prov | ConvertTo-Json -Depth 10) -replace "`r`n", "`n").TrimEnd()
    $text = Read-E2eText $oc
    $cut = $text.LastIndexOf('}')
    if ($cut -lt 1) { throw "opencode.json has no closing brace: $oc" }
    $merged = $text.Substring(0, $cut).TrimEnd() + ",`n  `"providers`": " + $provText + "`n}`n"
    Write-E2eText $oc $merged
    Write-Host '       opencode.json: the Basalt provider entry (C15 (h)) was added beside mcp'
  } else {
    Write-Host "       opencode.json: no provider entry added ($ModelId is listed by OpenCode on its own, C15 (h))"
  }
  $after = Get-E2eEntryText $oc
  if ($before -cne $after) { throw 'the mcp.servers.local-tools entry changed while the provider entry was merged - nothing is run on that' }
  $cmdText = [string](((Read-E2eText $oc) | ConvertFrom-Json).mcp.servers.'local-tools'.command[0])
  Write-Host "       the local-tools entry is exactly what new-project wrote; command = $cmdText"
  $logger = Join-Path $PSScriptRoot '..\opencode-probe\project\.opencode\plugins\probe-log.js'
  if (-not (Test-Path -LiteralPath $logger)) { throw "the event logger is missing: $logger" }
  Write-E2eText (Join-Path $proj '.opencode\plugins\probe-log.js') (Read-E2eText $logger)
  Write-Host '       the event logger probe-log.js was copied into <project>\.opencode\plugins\ - a measurement aid: it logs, it decides nothing'
  $add = Invoke-E2eGit @('-C', $proj, 'add', '-A')
  if ($add.Code -ne 0) { throw "git add failed in the scratch project: $($add.Out -join ' ')" }
  $cm = Invoke-E2eGit @('-C', $proj, '-c', 'user.name=DrDad e2e', '-c', 'user.email=drdad@local', '-c', 'commit.gpgsign=false', 'commit', '-q', '--no-verify', '-m', 'e2e: provider entry and the event logger (measurement aids)')
  if ($cm.Code -ne 0) { throw "git commit failed in the scratch project: $($cm.Out -join ' ')" }
  $st = Invoke-E2eGit @('-C', $proj, 'status', '--porcelain')
  $dirty = @($st.Out | Where-Object { $_.Trim() })
  Write-Host "       scratch project committed (with --no-verify: the content is known, and it is only a scratch repo); uncommitted entries now: $($dirty.Count)"
  if ($dirty.Count -gt 0) { Write-Host "       NOTE: the Stop guard sees these as code changes in every phase: $(($dirty | Select-Object -First 5) -join ' | ')" }

  $prompts = Get-E2ePrompts $MarkerText
  $agentFile = Join-Path $Scr ("xdg\opencode\agents\{0}.md" -f $script:E2eAgent)
  foreach ($k in $prompts.Keys) {
    if ($k -eq 'A' -and -not (Test-Path -LiteralPath $agentFile)) { Write-Host "       phase A has no prompt: the generated agent $($script:E2eAgent) does not exist ($agentFile)"; continue }
    Write-E2eText (Join-Path $Scr "prompts\$k.txt") $prompts[$k]
  }
  Write-Host "       prompts written: $((@($prompts.Keys) -join ', ')) under <scratch>\prompts\ (phase L's command is built from parts and ends the prompt)"
}

# --- the small steps ---------------------------------------------------------------------------------------
function Write-E2eStopFile([string]$Scr) {
  $f = Join-Path $Scr 'project\src\probe.cs'
  if (Test-Path -LiteralPath $f) { throw "the file exists already: $f" }
  Write-E2eText $f "// e2e probe (T82.10 phase S): an uncommitted code file, so the Stop guard has something to name. A measurement aid.`nclass E2eProbe { }`n"
  Write-Host "       wrote one UNCOMMITTED code file: $f"
}

function Move-E2eStopFileAside([string]$Scr) {
  $f = Join-Path $Scr 'project\src\probe.cs'
  if (-not (Test-Path -LiteralPath $f)) { Write-Host '       src\probe.cs is not there - nothing to move'; return }
  $to = Join-Path $Scr 'capture\probe.cs.moved-aside'
  if (Test-Path -LiteralPath $to) { $to = $to + '.' + (Get-Date -Format 'HHmmss') }
  [System.IO.File]::Move($f, $to)
  Write-Host "       src\probe.cs was MOVED to $to (so the interactive turn does not meet the Stop guard)"
  $st = Invoke-E2eGit @('-C', (Join-Path $Scr 'project'), 'status', '--porcelain')
  $dirty = @($st.Out | Where-Object { $_.Trim() })
  Write-E2eText (Join-Path $Scr 'capture\project-status-before-I.txt') (($dirty -join "`n") + "`n")
  Write-Host "       uncommitted entries in the project before the interactive phase: $($dirty.Count)"
}

function Save-E2eGatesLog([string]$Scr, [string]$Label) {
  if ($Label -notmatch '^[A-Za-z0-9_-]+$') { throw "bad -Name: '$Label'" }
  $log = Join-Path $Scr 'project\grades\gates-log.jsonl'
  $copy = Join-Path $Scr "capture\gates-log-$Label.jsonl"
  if (-not (Test-Path -LiteralPath $log)) { Write-E2eText $copy ''; Write-Host "       gates log after ${Label}: none (no grades\gates-log.jsonl)"; return }
  [System.IO.File]::Copy($log, $copy, $true)
  $lines = @([System.IO.File]::ReadAllLines($log) | Where-Object { $_.Trim() })
  $blocks = @($lines | Where-Object { $_.Contains('"decision":"block"') })
  Write-Host "       gates log after ${Label}: $($lines.Count) line(s), $($blocks.Count) block line(s)"
}

function Write-E2eAnswers([string]$Scr, [string]$Text) {
  $keys = @('typed_command_expanded', 'named_agent_started', 'local_tools_answered')
  $given = @(([string]$Text) -split ',')
  $out = New-Object System.Collections.Generic.List[string]
  for ($i = 0; $i -lt $keys.Count; $i++) {
    $v = 'no-answer'
    if ($i -lt $given.Count) {
      $c = $given[$i].Trim().ToLower()
      if ($c -match '^y') { $v = 'yes' } elseif ($c -match '^n') { $v = 'no' } elseif ($c -match '^u') { $v = 'unsure' }
    }
    $out.Add("$($keys[$i])=$v")
  }
  Write-E2eText (Join-Path $Scr 'capture\owner-answers.txt') ((@($out) -join "`n") + "`n")
  Write-Host "       your answers were recorded: $((@($out) -join '; '))"
}

function Save-E2eLeft([string]$Scr) {
  $base = Join-Path $Scr 'xdg\opencode'
  $rows = New-Object System.Collections.Generic.List[string]
  if (Test-Path -LiteralPath $base) {
    foreach ($f in @(Get-ChildItem -LiteralPath $base -Recurse -Force -File | Sort-Object FullName)) { $rows.Add($f.FullName.Substring($base.Length).TrimStart('\')) }
    Write-E2eText (Join-Path $Scr 'capture\xdg-left.txt') ("folder=present`n" + ((@($rows) | ForEach-Object { "file=$_" }) -join "`n") + "`n")
  } else {
    Write-E2eText (Join-Path $Scr 'capture\xdg-left.txt') "folder=absent`n"
  }
  Write-Host "       left under <scratch>\xdg\opencode: $(if (Test-Path -LiteralPath $base) { "$($rows.Count) file(s)" } else { 'the folder is gone' })"
  foreach ($r in @($rows | Select-Object -First 12)) { Write-Host "         $r" }
}

function Show-E2eInstructions([string]$Scr) {
  $t = @{}
  foreach ($ln in @((Read-E2eText (Join-Path $Scr 'capture\typed-command.txt')) -split "`n")) {
    $i = $ln.IndexOf('=')
    if ($i -gt 0) { $t[$ln.Substring(0, $i)] = $ln.Substring($i + 1) }
  }
  Write-Host ''
  Write-Host '  ==== THE ONE INTERACTIVE STEP ====' -ForegroundColor Cyan
  Write-Host '  OpenCode opens its interface in THIS console, in the scratch project, with the scratch config folder.'
  Write-Host "  1. Pick the model $Model in the interface if it is not the one selected (this script cannot set it:"
  Write-Host '     no file in the repo shows how to start the interface with a model).'
  Write-Host '  2. Type this line as the message, exactly, and send it:'
  Write-Host ''
  Write-Host "         $($t['typed'])" -ForegroundColor Yellow
  Write-Host ''
  Write-Host "  3. Wait until it has finished (the named agent: $($t['agents'])). If OpenCode asks to approve something, answer as you see fit."
  Write-Host '  4. Quit OpenCode the way you normally do. The script then asks three short questions.'
  Write-Host '  Expanded means: the text sent to the model is the command file text, not the line you typed.'
  Show-E2eAgentCommands (Join-Path $Scr 'xdg\opencode\commands')
  Write-Host '  (To type another of them, skip this step - do not type GO - and run again with -Command "<name> <args>" -Force.)'
}

if ($MyInvocation.InvocationName -eq '.') { return }

try {
  if (-not $Step) { throw 'give -Step <Begin|Project|Command|Instructions|StopFile|Aside|Gates|Answers|Left>' }
  switch ($Step) {
    'Begin' { Start-E2eScratch $Scratch $Model $Marker $Repo ([bool]$Force) }
    'Project' { $scr = Assert-E2eArguments $Scratch $Model $Marker $(if ($Repo) { $Repo } else { $PSScriptRoot }); Set-E2eProject $scr $Model $Marker }
    'Command' {
      $scr = [System.IO.Path]::GetFullPath($Scratch).TrimEnd('\')
      $c = Resolve-E2eCommand $scr $TypedCommand
      Write-Host "       the interactive phase will type: $($c.Typed)   (agents named in it: $(if ($c.Agents.Count) { $c.Agents -join ', ' } else { 'none found' }))"
      if (-not $c.Launch) { Write-Host '       NOTE: this generated command does not carry the launch form; it may not launch an agent.' }
      Show-E2eAgentCommands $c.Dir
    }
    'Instructions' { $scr = [System.IO.Path]::GetFullPath($Scratch).TrimEnd('\'); Show-E2eInstructions $scr }
    'StopFile' { Write-E2eStopFile ([System.IO.Path]::GetFullPath($Scratch).TrimEnd('\')) }
    'Aside' { Move-E2eStopFileAside ([System.IO.Path]::GetFullPath($Scratch).TrimEnd('\')) }
    'Gates' { Save-E2eGatesLog ([System.IO.Path]::GetFullPath($Scratch).TrimEnd('\')) $Name }
    'Answers' { Write-E2eAnswers ([System.IO.Path]::GetFullPath($Scratch).TrimEnd('\')) $Answers }
    'Left' { Save-E2eLeft ([System.IO.Path]::GetFullPath($Scratch).TrimEnd('\')) }
  }
  exit 0
} catch {
  Write-Host "STOP: $($_.Exception.Message)"
  exit 2
}
