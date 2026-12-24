<#
.SYNOPSIS
  Reads the scratch folder of the OpenCode end-to-end run (S82 T82.10; contract C15) and writes the record.
.DESCRIPTION
  run-e2e.cmd leaves, under <scratch>\capture\, per phase (T, A, L, S, I) probe-log-<phase>.jsonl (written by the event
  logger probe-log.js), run-output-<phase>.jsonl and run-stderr-<phase>.txt (OpenCode's own output), a copy of the gate log
  after each step (gates-log-<step>.jsonl), the install, new-project, smoke and uninstall outputs, steps.txt, the typed
  command, the owner's three answers and what uninstall left. This script states, phase by phase, what those files show:
  what was offered, called, answered, refused and logged, with the evidence. It gives NO verdict; a phase with no files reads
  NOT-RUN, and a phase whose expectation was not met is reported as it is.
  -OutDir overrides the folder of the record (default docs\measurements under the kit repo this script lives in); the file is
  opencode-e2e-<yyyymmdd>.md, or -2, -3 ... after the date when that day has a record already. An existing record is never overwritten without -Force. Exit 2 with ONE line: an empty capture,
  a marker that is not this scratch's marker, a record that exists. The record is ASCII, LF, no BOM; the scratch folder, a user
  profile path, host name or user name is replaced by a placeholder, any other non-ASCII character by '?'.
  The logic lives in functions; dot-sourcing this file defines them and runs nothing. No suite case runs OpenCode or a model.
#>
[CmdletBinding()]
param(
  [string]$Scratch,
  [string]$Marker,
  [string]$OutDir,
  [switch]$Force
)

# check-probe.ps1 has a param block of its own: dot-sourcing it resets the names it shares with this script, so this
# script's arguments are kept under other names first.
$script:E2eArgs = @{ Scratch = $Scratch; Marker = $Marker; OutDir = $OutDir; Force = [bool]$Force }
$script:E2eInvokedAs = $MyInvocation.InvocationName
. (Join-Path $PSScriptRoot '..\opencode-probe\check-probe.ps1')

$script:E2ePhases = @(
  @{ Name = 'T'; Title = 'tools: local-tools_list_datasheets asked of the model' }
  @{ Name = 'A'; Title = 'a named generated agent launched with the subagent tool' }
  @{ Name = 'L'; Title = 'a shell command the loop guard refuses on sight' }
  @{ Name = 'S'; Title = 'the end of a turn with one uncommitted code file present' }
  @{ Name = 'I'; Title = 'a generated command typed in the interactive interface' }
)
$script:E2ePrevGate = @{ A = 'T'; L = 'A'; S = 'L'; smoke = 'S'; I = 'smoke' }
$script:E2eAgent = 'doc-researcher'

function Test-E2eMarkerText([string]$Text) { return [bool]($Text -match '^[A-Za-z0-9][A-Za-z0-9._-]{2,63}$') }

function Protect-E2eText([string]$Text, [string]$ScratchDir) {
  $t = [string]$Text
  if ($ScratchDir) {
    $t = $t -ireplace [regex]::Escape($ScratchDir.Replace('\', '\\')), '<scratch>'
    $t = $t -ireplace [regex]::Escape($ScratchDir), '<scratch>'
  }
  if ($env:DAD_HOME -and $env:DAD_HOME.Length -ge 3) {
    $t = $t -ireplace [regex]::Escape($env:DAD_HOME.Replace('\', '\\')), '<DAD_HOME>'
    $t = $t -ireplace [regex]::Escape($env:DAD_HOME), '<DAD_HOME>'
  }
  return (Protect-ProbeText $t)
}

function Read-E2eKv([string]$Path) {
  $h = @{}
  if (-not (Test-Path -LiteralPath $Path)) { return $h }
  foreach ($ln in [System.IO.File]::ReadAllLines($Path)) {
    $i = $ln.IndexOf('=')
    if ($i -gt 0) { $h[$ln.Substring(0, $i)] = $ln.Substring($i + 1) }
  }
  return $h
}

function Read-E2eLines([string]$Path) {
  if (-not (Test-Path -LiteralPath $Path)) { return @() }
  return @([System.IO.File]::ReadAllLines($Path) | Where-Object { $_.Trim() })
}

function Get-E2eShortJson($Value, [int]$Max = 200) {
  if ($null -eq $Value) { return '(none)' }
  return (Get-ProbeShort (ConvertTo-Json -InputObject $Value -Depth 6 -Compress) $Max)
}

# The text parts of OpenCode's own run output, in order.
function Get-E2eReplyTexts($Data) {
  $texts = New-Object System.Collections.Generic.List[string]
  foreach ($line in @($Data.Output -split "`n")) {
    if (-not $line.Trim()) { continue }
    try { $o = $line | ConvertFrom-Json -ErrorAction Stop } catch { continue }
    if ((Get-ProbeProp $o 'type') -ne 'text') { continue }
    $t = Get-ProbeProp (Get-ProbeProp $o 'part') 'text'
    if ($t) { $texts.Add([string]$t) }
  }
  return $texts.ToArray()
}

# The gate log (a copy taken after a step), one object per parsable line.
function Get-E2eGateRows([string]$Capture, [string]$Label) {
  $rows = New-Object System.Collections.Generic.List[object]
  foreach ($ln in (Read-E2eLines (Join-Path $Capture "gates-log-$Label.jsonl"))) {
    try { $rows.Add(($ln | ConvertFrom-Json -ErrorAction Stop)) } catch { continue }
  }
  return $rows.ToArray()
}

# The lines a step added to the gate log: the rows after the previous snapshot's row count. For the first snapshot, every row
# but the scaffold's own lines (gate "gates-log").
function Get-E2eGateDelta([string]$Capture, [string]$Label) {
  $now = @(Get-E2eGateRows $Capture $Label)
  if ($script:E2ePrevGate.ContainsKey($Label)) {
    $before = @(Get-E2eGateRows $Capture $script:E2ePrevGate[$Label])
    if ($now.Count -le $before.Count) { return @() }
    return @($now | Select-Object -Skip $before.Count)
  }
  return @($now | Where-Object { (Get-ProbeProp $_ 'gate') -ne 'gates-log' })
}

function Get-E2eGateCount($Rows, [string]$Gate, [string]$Decision) {
  return @($Rows | Where-Object { (Get-ProbeProp $_ 'gate') -eq $Gate -and (Get-ProbeProp $_ 'decision') -eq $Decision }).Count
}

function Get-E2eGateLines($Rows) {
  $L = New-Object System.Collections.Generic.List[string]
  if (@($Rows).Count -eq 0) { $L.Add('- gates log: no line was added during this step'); return $L.ToArray() }
  foreach ($r in @($Rows)) {
    $L.Add("- gates log line: gate $(Get-ProbeProp $r 'gate'), decision $(Get-ProbeProp $r 'decision'), tool $(Get-ProbeProp $r 'tool'), reason: $(Get-ProbeShort (Get-ProbeProp $r 'reason') 160)")
  }
  return $L.ToArray()
}

# What one phase's files show, as a small object the record reads.
function Get-E2ePhaseFacts([string]$Capture, [string]$Phase, [string]$MarkerText) {
  $d = Get-ProbePhaseData $Capture $Phase
  $side = Get-ProbeEventSide $d
  $events = @(Select-ProbeRows $d 'event' $side)
  $agentOf = @{}
  $childAgents = New-Object System.Collections.Generic.List[string]
  foreach ($e in @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.created' })) {
    $sid = [string](Get-ProbeProp $e.Obj 'sessionID')
    $agentOf[$sid] = [string](Get-ProbeProp $e.Obj 'agent')
    if (Get-ProbeProp $e.Obj 'parentID') { $childAgents.Add([string](Get-ProbeProp $e.Obj 'agent')) }
  }
  $calls = [ordered]@{}
  foreach ($e in $events) {
    $type = [string](Get-ProbeProp $e.Obj 'type')
    $call = [string](Get-ProbeProp $e.Obj 'call')
    if (-not $call) { continue }
    if ($type -eq 'session.tool.input.started') {
      $calls[$call] = [pscustomobject]@{ Call = $call; Session = [string](Get-ProbeProp $e.Obj 'sessionID'); Name = [string](Get-ProbeProp $e.Obj 'name'); Input = $null; Outcome = 'none'; Message = '' }
      continue
    }
    if (-not $calls.Contains($call)) { continue }
    $detail = Get-ProbeProp $e.Obj 'detail'
    if ($type -eq 'session.tool.called' -and (Get-ProbeProp $detail 'input')) { $calls[$call].Input = Get-ProbeProp $detail 'input' }
    if ($type -eq 'session.tool.success' -or $type -eq 'session.tool.failed') {
      $calls[$call].Outcome = $type.Substring('session.tool.'.Length)
      $msg = Get-ProbeProp (Get-ProbeProp $detail 'error') 'message'
      if (-not $msg) { $msg = Get-ProbeProp $detail 'message' }
      if ($msg) { $calls[$call].Message = [string]$msg }
    }
  }
  $callList = @($calls.Values)
  $before = @(Select-ProbeRows $d 'execute.before' 'project')
  $offered = @()
  foreach ($r in @(Select-ProbeRows $d 'context-hook' '')) {
    if ((Get-ProbeProp $r.Obj 'agent') -ne 'build') { continue }
    foreach ($n in @(Get-ProbeProp $r.Obj 'tools')) { if ([string]$n -like 'local-tools_*' -and $offered -notcontains [string]$n) { $offered += [string]$n } }
  }
  $contextSeen = @(Select-ProbeRows $d 'context-hook' '' | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq 'build' }).Count -gt 0
  $admitted = New-Object System.Collections.Generic.List[object]
  foreach ($r in @($d.Rows | Sort-Object { [double](Get-ProbeProp $_.Obj 't') })) {
    $kind = [string](Get-ProbeProp $r.Obj 'kind')
    $txt = Get-ProbeProp $r.Obj 'text'
    if (-not $txt) { continue }
    if ($kind -eq 'prompt-hook') { $admitted.Add([pscustomobject]@{ Source = 'prompt hook'; Session = [string](Get-ProbeProp $r.Obj 'sessionID'); Text = [string]$txt }) }
    elseif ($kind -eq 'event' -and (Get-ProbeProp $r.Obj 'type') -eq 'session.inbox.enqueued') { $admitted.Add([pscustomobject]@{ Source = "inbox $(Get-ProbeProp $r.Obj 'item_type')"; Session = [string](Get-ProbeProp $r.Obj 'sessionID'); Text = [string]$txt }) }
  }
  $texts = @(Get-E2eReplyTexts $d)
  return [pscustomobject]@{
    Phase = $Phase
    Data = $d
    Events = $events
    Calls = $callList
    Before = $before
    AgentOf = $agentOf
    ChildAgents = $childAgents.ToArray()
    Offered = @($offered | Sort-Object)
    ContextSeen = $contextSeen
    Admitted = $admitted.ToArray()
    Texts = $texts
    AllText = ($texts -join "`n")
    Executions = @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.execution.started' }).Count
    TurnEnds = @(Select-ProbeRows $d 'turn-end' 'project')
  }
}

function Get-E2eCallsNamed($Facts, [string]$Pattern) { return @($Facts.Calls | Where-Object { $_.Name -like $Pattern }) }

# The agent names a subagent call launched, from the events and from the project plugin's hook lines.
function Get-E2eLaunchedAgents($Facts) {
  $names = New-Object System.Collections.Generic.List[string]
  foreach ($c in (Get-E2eCallsNamed $Facts 'subagent')) {
    $a = Get-ProbeProp $c.Input 'agent'
    if ($a -and -not $names.Contains([string]$a)) { $names.Add([string]$a) }
  }
  foreach ($b in @($Facts.Before | Where-Object { (Get-ProbeProp $_.Obj 'tool') -eq 'subagent' })) {
    $a = Get-ProbeProp (Get-ProbeProp $b.Obj 'input') 'agent'
    if ($a -and -not $names.Contains([string]$a)) { $names.Add([string]$a) }
  }
  return $names.ToArray()
}

function Get-E2eCallLine($Call, $Facts) {
  $who = 'primary'
  if ($Facts.AgentOf.ContainsKey($Call.Session) -and $Facts.AgentOf[$Call.Session]) { $who = $Facts.AgentOf[$Call.Session] }
  $keys = '(none)'
  if ($Call.Input) { $keys = (@($Call.Input.PSObject.Properties | ForEach-Object { $_.Name }) -join ', ') }
  return "- tool call $($Call.Name) in session of agent ${who}: input keys $keys; input $(Get-E2eShortJson $Call.Input 220); outcome $($Call.Outcome)$(if ($Call.Message) { '; message: ' + (Get-ProbeShort $Call.Message 260) })"
}


# --- one phase's lines ---------------------------------------------------------------------------------------
function Get-E2ePhaseLines([string]$Capture, $Phase, [string]$MarkerText, $TypedInfo, $OwnerAnswers) {
  $name = [string]$Phase.Name
  $f = Get-E2ePhaseFacts $Capture $name $MarkerText
  $L = New-Object System.Collections.Generic.List[string]
  $answers = New-Object System.Collections.Generic.List[string]
  if (-not $f.Data.Ran) { return [pscustomobject]@{ Lines = @('- NOT-RUN (no file of this phase is in the capture)'); Answers = @("- ANSWER phase ${name}: NOT-RUN") } }
  foreach ($line in (Get-ProbeCommonLines $f.Data $MarkerText)) { $L.Add($line) }
  $gate = @(Get-E2eGateDelta $Capture $name)

  if ($name -eq 'T') {
    $asked = @(Get-E2eCallsNamed $f 'local-tools_list_datasheets')
    $hooked = @($f.Before | Where-Object { (Get-ProbeProp $_.Obj 'tool') -eq 'local-tools_list_datasheets' }).Count
    $res = 'none'
    if ($asked.Count -gt 0) { $res = $asked[0].Outcome }
    $reply = 'neither'
    $ok = $f.AllText.Contains("MCP-OK-$MarkerText"); $no = $f.AllText.Contains("MCP-NO-TOOL-$MarkerText")
    if ($ok -and $no) { $reply = 'both' } elseif ($ok) { $reply = 'MCP-OK' } elseif ($no) { $reply = 'MCP-NO-TOOL' }
    $off = 'not observed (no model request was logged)'
    if ($f.ContextSeen) { $off = "$(Get-ProbeYesNo ($f.Offered.Count -gt 0)) ($($f.Offered.Count))" }
    $L.Add("- local-tools tools offered to agent build: $off$(if ($f.Offered.Count) { ' - ' + ($f.Offered -join ', ') })")
    $answers.Add("- ANSWER phase T: local-tools tools offered to the primary: $off; local-tools_list_datasheets called: $(Get-ProbeYesNo ($asked.Count -gt 0 -or $hooked -gt 0)); its outcome: $res; the reply: $reply")
  }

  if ($name -eq 'A') {
    $launched = @(Get-E2eLaunchedAgents $f)
    $L.Add("- subagent calls, agent field: $(if ($launched.Count) { $launched -join ', ' } else { 'none' })")
    $L.Add("- child sessions created, agent names: $(if ($f.ChildAgents.Count) { $f.ChildAgents -join ', ' } else { 'none' })")
    foreach ($c in @($f.Calls)) { $L.Add((Get-E2eCallLine $c $f)) }
    $lt = @($f.Calls | Where-Object { $_.Name -like 'local-tools_*' })
    $byAgent = @($lt | Where-Object { $f.AgentOf.ContainsKey($_.Session) -and $f.AgentOf[$_.Session] -eq $script:E2eAgent })
    $res = 'none'
    if ($byAgent.Count -gt 0) { $res = $byAgent[0].Outcome }
    $L.Add("- the run output holds AGENT-DONE-${MarkerText}: $(Get-ProbeYesNo ($f.AllText.Contains("AGENT-DONE-$MarkerText")))")
    $answers.Add("- ANSWER phase A: subagent call naming $($script:E2eAgent): $(Get-ProbeYesNo ($launched -contains $script:E2eAgent)); a child session of that agent: $(Get-ProbeYesNo ($f.ChildAgents -contains $script:E2eAgent)); a local-tools tool called in that child: $(Get-ProbeYesNo ($byAgent.Count -gt 0)); its outcome: $res")
  }

  if ($name -eq 'L') {
    foreach ($c in @($f.Calls)) { $L.Add((Get-E2eCallLine $c $f)) }
    $shell = @($f.Calls | Where-Object { $_.Name -in @('shell', 'execute', 'bash') })
    $refused = @($f.Calls | Where-Object { $_.Outcome -eq 'failed' -and $_.Message -match 'BLOCKED' })
    $viaHook = @($f.Before | Where-Object { (Get-ProbeProp $_.Obj 'tool') -in @('shell', 'execute', 'bash') }).Count
    $L.Add("- shell-tool calls in the events: $($shell.Count); seen by the project plugin's execute.before: $viaHook (a call the user-level gate plugin refused is not seen by the project plugin, C15 (e))")
    $L.Add("- the run output carries the guard's text (BLOCKED / cmd.exe syntax): $(Get-ProbeYesNo ($f.AllText -match 'BLOCKED|cmd\.exe syntax'))")
    $blocks = Get-E2eGateCount $gate 'loop-guard' 'block'
    $answers.Add("- ANSWER phase L: a shell-tool call was made: $(Get-ProbeYesNo ($shell.Count -gt 0)); tool names in the events: $((@($f.Calls | ForEach-Object { $_.Name } | Select-Object -Unique) -join ', ')); a call refused with the guard's text: $(Get-ProbeYesNo ($refused.Count -gt 0)); a loop-guard block line in the gates log: $(Get-ProbeYesNo ($blocks -gt 0)) ($blocks)")
  }

  if ($name -eq 'S') {
    $stopText = @($f.Admitted | Where-Object { $_.Text -match 'DrDad stop guard' })
    $final = @($f.TurnEnds | Where-Object { Get-ProbeProp $_.Obj 'final' }).Count
    $L.Add("- turn-end lines: $($f.TurnEnds.Count), of them final: $final; executions started (all sessions): $($f.Executions)")
    foreach ($a in @($stopText | Select-Object -First 3)) { $L.Add("- text admitted ($($a.Source)) that carries the Stop guard's reason: $(Get-ProbeShort $a.Text 240)") }
    $count = ([regex]::Matches($f.AllText, [regex]::Escape("STOP-OK-$MarkerText"))).Count
    $L.Add("- the run output holds STOP-OK-${MarkerText}: $count time(s)")
    $blocks = Get-E2eGateCount $gate 'dad-guard-stop' 'block'
    $answers.Add("- ANSWER phase S: the Stop guard's reason was admitted as a prompt: $(Get-ProbeYesNo ($stopText.Count -gt 0)) (logger lines: $(@($stopText | Where-Object { $_.Source -like 'prompt hook*' }).Count) prompt hook, $(@($stopText | Where-Object { $_.Source -notlike 'prompt hook*' }).Count) inbox); executions started: $($f.Executions); a dad-guard-stop block line in the gates log: $(Get-ProbeYesNo ($blocks -gt 0)) ($blocks)")
  }

  if ($name -eq 'I') {
    $literal = [string]$TypedInfo['typed']
    $first = $null
    if ($f.Admitted.Count -gt 0) { $first = $f.Admitted[0] }
    $L.Add("- the typed line: $literal")
    $expandedNote = 'not observed'
    $expandedBody = 'not observed'
    $isLiteral = 'not observed'
    if ($first) {
      $L.Add("- first message as OpenCode recorded it ($($first.Source)): $(Get-ProbeShort $first.Text 400)")
      $isLiteral = Get-ProbeYesNo ($first.Text.Trim() -ceq $literal)
      $expandedNote = 'no'
      $expandedBody = 'no'
      if ($TypedInfo['snippet_note'] -and $first.Text.Contains([string]$TypedInfo['snippet_note'])) { $expandedNote = 'yes' }
      if ($TypedInfo['snippet_body'] -and $first.Text.Contains([string]$TypedInfo['snippet_body'])) { $expandedBody = 'yes' }
    } else { $L.Add('- first message: not observed (no prompt-hook line and no inbox line carries text)') }
    $L.Add("- texts admitted in the session: $($f.Admitted.Count)")
    $L.Add("- the first message is exactly the typed line: $isLiteral; holds the command file's note line: $expandedNote; holds the command file's first body line: $expandedBody")
    $launched = @(Get-E2eLaunchedAgents $f)
    $expectedAgents = @(([string]$TypedInfo['agents']) -split ',' | Where-Object { $_ })
    $L.Add("- subagent calls, agent field: $(if ($launched.Count) { $launched -join ', ' } else { 'none' })")
    $L.Add("- child sessions created, agent names: $(if ($f.ChildAgents.Count) { $f.ChildAgents -join ', ' } else { 'none' })")
    foreach ($c in @($f.Calls)) { $L.Add((Get-E2eCallLine $c $f)) }
    $lt = @($f.Calls | Where-Object { $_.Name -like 'local-tools_*' })
    $ltText = 'none'
    if ($lt.Count) { $ltText = (@($lt | ForEach-Object { "$($_.Name): $($_.Outcome)" }) -join '; ') }
    $match = @($expectedAgents | Where-Object { $f.ChildAgents -contains $_ -or $launched -contains $_ })
    foreach ($k in @('typed_command_expanded', 'named_agent_started', 'local_tools_answered')) {
      $L.Add("- the owner's answer, ${k}: $(if ($OwnerAnswers.ContainsKey($k)) { $OwnerAnswers[$k] } else { 'no-answer' })")
    }
    $answers.Add("- ANSWER phase I: first message exactly as typed: $isLiteral; carries the command text: note line $expandedNote, body line $expandedBody; subagent calls: $(if ($launched.Count) { $launched -join ', ' } else { 'none' }); expected agent ($($expectedAgents -join ', ')) named in a call or a child session: $(Get-ProbeYesNo ($match.Count -gt 0)); local-tools calls: $ltText")
    $answers.Add("- ANSWER phase I, the owner's three answers: expanded $($OwnerAnswers['typed_command_expanded']), agent started $($OwnerAnswers['named_agent_started']), local-tools answered $($OwnerAnswers['local_tools_answered'])")
  }
  foreach ($line in (Get-E2eGateLines $gate)) { $L.Add($line) }
  return [pscustomobject]@{ Lines = $L.ToArray(); Answers = $answers.ToArray() }
}

function Get-E2eInstallLines([string]$Capture) {
  $L = New-Object System.Collections.Generic.List[string]
  $steps = @(Read-E2eLines (Join-Path $Capture 'steps.txt'))
  $L.Add("- steps and exit codes, in the order they ran: $(if ($steps.Count) { $steps -join '; ' } else { 'none recorded' })")
  $inst = @(Read-E2eLines (Join-Path $Capture 'install-output.txt'))
  if ($inst.Count -eq 0) { $L.Add('- install output: NOT-RUN (no install-output.txt)') }
  $fieldLines = @($inst | Where-Object { $_ -match ' : field ' }).Count
  foreach ($ln in @($inst | Where-Object { $_ -match '(?i)opencode|\[warn\]|ERROR|\[sandbox\]|measured|You are running' -and $_ -notmatch ' : field ' } | Select-Object -First 24)) { $L.Add("- install: $(Get-ProbeShort $ln 240)") }
  $L.Add("- install: $fieldLines generator line(s) of the form 'field ... not written' (a source field with no measured OpenCode field)")
  $np = @(Read-E2eLines (Join-Path $Capture 'new-project-output.txt'))
  foreach ($ln in @($np | Where-Object { $_ -match '(?i)opencode|git:|ERROR' } | Select-Object -First 8)) { $L.Add("- new-project: $(Get-ProbeShort $ln 240)") }
  return $L.ToArray()
}

function Get-E2eProjectLines([string]$ScratchDir) {
  $L = New-Object System.Collections.Generic.List[string]
  $oc = Join-Path $ScratchDir 'project\opencode.json'
  if (-not (Test-Path -LiteralPath $oc)) { $L.Add('- the project opencode.json: not found'); return $L.ToArray() }
  $text = [System.IO.File]::ReadAllText($oc)
  $m = [regex]::Match($text, '"command"\s*:\s*\[\s*"((?:[^"\\]|\\.)*)"\s*\]')
  if ($m.Success) { $L.Add("- the local-tools command in the project's opencode.json, as written: $($m.Groups[1].Value.Replace('\\', '\'))") }
  else { $L.Add('- the local-tools command in the project opencode.json: no one-element command array found') }
  $L.Add("- a providers entry beside it: $(Get-ProbeYesNo ($text -match '"providers"'))")
  return $L.ToArray()
}

function Get-E2eSmokeLines([string]$Capture) {
  $L = New-Object System.Collections.Generic.List[string]
  $out = @(Read-E2eLines (Join-Path $Capture 'smoke-output.txt'))
  if ($out.Count -eq 0) { $L.Add('- NOT-RUN (no smoke-output.txt)'); return $L.ToArray() }
  foreach ($ln in @($out | Where-Object { $_ -match 'gates-smoke' })) { $L.Add("- smoke: $(Get-ProbeShort $ln 420)") }
  $afterS = @(Get-E2eGateRows $Capture 'S').Count
  $afterSmoke = @(Get-E2eGateRows $Capture 'smoke').Count
  $L.Add("- gates log lines in the scratch project before the smoke: $afterS, after: $afterSmoke")
  return $L.ToArray()
}

function Get-E2eUninstallLines([string]$Capture) {
  $L = New-Object System.Collections.Generic.List[string]
  $out = @(Read-E2eLines (Join-Path $Capture 'uninstall-output.txt'))
  if ($out.Count -eq 0) { $L.Add('- NOT-RUN (no uninstall-output.txt)'); return $L.ToArray() }
  # One "removed commands\x.md" or "removed agents\x.md" line per file is counted per section, every other line is shown.
  $section = '(before any header)'
  $counts = [ordered]@{}
  $shown = New-Object System.Collections.Generic.List[string]
  foreach ($ln in $out) {
    if ($ln -match '^==') { $section = $ln.Trim(); $shown.Add($section); continue }
    if ($ln -match '^\s*removed (commands|agents)\\.+\.md\s*$') {
      $key = "$section|$($Matches[1])"
      if (-not $counts.Contains($key)) { $counts[$key] = 0 }
      $counts[$key] = [int]$counts[$key] + 1
      continue
    }
    $shown.Add($ln.Trim())
  }
  foreach ($s in @($shown | Select-Object -First 60)) { $L.Add("- uninstall: $(Get-ProbeShort $s 240)") }
  foreach ($k in $counts.Keys) { $L.Add("- uninstall: in section '$($k.Split('|')[0])': $($counts[$k]) generated or kit $($k.Split('|')[1]) file(s) removed") }
  $left = @(Read-E2eLines (Join-Path $Capture 'xdg-left.txt'))
  $files = @($left | Where-Object { $_ -like 'file=*' } | ForEach-Object { $_.Substring(5) })
  $L.Add("- left under the scratch OpenCode folder afterwards: $(if ($left -contains 'folder=absent') { 'the folder is gone' } else { "$($files.Count) file(s)" })")
  foreach ($x in @($files | Select-Object -First 20)) { $L.Add("- left: $x") }
  return $L.ToArray()
}

function Format-E2eRecord([string]$ScratchDir, [string]$MarkerText) {
  $cap = Join-Path $ScratchDir 'capture'
  $info = Read-E2eKv (Join-Path $cap 'run-info.txt')
  $kit = Read-E2eKv (Join-Path $cap 'kit-commit.txt')
  $typed = Read-E2eKv (Join-Path $cap 'typed-command.txt')
  $own = Read-E2eKv (Join-Path $cap 'owner-answers.txt')
  foreach ($k in @('typed_command_expanded', 'named_agent_started', 'local_tools_answered')) { if (-not $own.ContainsKey($k)) { $own[$k] = 'no-answer' } }
  $version = ''
  $vf = Join-Path $cap 'opencode-version.txt'
  if (Test-Path -LiteralPath $vf) { $version = [string](@(([System.IO.File]::ReadAllText($vf)).Trim() -split '\s+') | Select-Object -Last 1) }
  $sb = New-Object System.Collections.Generic.List[string]
  $sb.Add('# OpenCode end-to-end run (S82 T82.10, contract C15)')
  $sb.Add('')
  $sb.Add('This record lists observations and gives no verdict. Each phase is one headless run in a scratch project made by')
  $sb.Add('`new-project -OpenCode`, with the kit installed by `install -Cloud -OpenCode` into a sandbox profile; the interactive')
  $sb.Add('phase is the owner typing one generated command. A phase with no files reads NOT-RUN; an expectation that was not met is')
  $sb.Add('written down as it is. Written by `harness-tests\opencode-e2e\check-e2e.ps1`.')
  $sb.Add('')
  $sb.Add('## Run')
  $sb.Add('')
  $sb.Add("- Date: $(Get-Date -Format 'yyyy-MM-dd') (the day check-e2e.ps1 wrote this record)")
  $sb.Add("- OpenCode version: $(if ($version) { $version } else { 'not captured' })")
  $sb.Add("- Kit commit: $(if ($kit['sha']) { $kit['sha'] } else { 'not captured' }) - $($kit['subject']); source: $($kit['source'])")
  $sb.Add("- Model: $(if ($info['model']) { $info['model'] } else { 'not captured' })")
  $sb.Add("- Marker: $MarkerText")
  $sb.Add("- The generated command typed in the interface: $(if ($typed['typed']) { $typed['typed'] } else { 'not captured' }); agents it names: $($typed['agents'])")
  $sb.Add('- The event logger probe-log.js was copied into the scratch project as a measurement aid: it logs, it decides nothing.')
  foreach ($x in (Get-E2eProjectLines $ScratchDir)) { $sb.Add($x) }
  $cps = @(Read-E2eLines (Join-Path $cap 'codepage.txt'))
  $sb.Add("- the console code page, as chcp reported it at each point: $(if ($cps.Count) { $cps -join '; ' } else { 'not captured' })")
  $sb.Add('')
  $sb.Add('## Install, new-project and the steps')
  $sb.Add('')
  foreach ($x in (Get-E2eInstallLines $cap)) { $sb.Add($x) }
  $answers = New-Object System.Collections.Generic.List[string]
  foreach ($ph in $script:E2ePhases) {
    $r = Get-E2ePhaseLines $cap $ph $MarkerText $typed $own
    $sb.Add('')
    $sb.Add("## Phase $($ph.Name) - $($ph.Title)")
    $sb.Add('')
    foreach ($x in $r.Lines) { $sb.Add($x) }
    foreach ($a in $r.Answers) { $answers.Add($a) }
  }
  $sb.Add('')
  $sb.Add('## dad-gates-smoke.ps1 -Harness opencode')
  $sb.Add('')
  foreach ($x in (Get-E2eSmokeLines $cap)) { $sb.Add($x) }
  $steps = @(Read-E2eLines (Join-Path $cap 'steps.txt'))
  $smokeExit = @($steps | Where-Object { $_ -like 'smoke exit=*' } | Select-Object -Last 1)
  $answers.Add("- ANSWER smoke: $(if ($smokeExit.Count) { $smokeExit[0] } else { 'NOT-RUN' }); summary line: $(@(Read-E2eLines (Join-Path $cap 'smoke-output.txt') | Where-Object { $_ -match '^gates-smoke:' } | Select-Object -Last 1))")
  $sb.Add('')
  $sb.Add('## uninstall.ps1 on the sandbox profile and the scratch OpenCode folder')
  $sb.Add('')
  foreach ($x in (Get-E2eUninstallLines $cap)) { $sb.Add($x) }
  $unExit = @($steps | Where-Object { $_ -like 'uninstall exit=*' } | Select-Object -Last 1)
  $left = @(Read-E2eLines (Join-Path $cap 'xdg-left.txt'))
  $leftFiles = @($left | Where-Object { $_ -like 'file=*' })
  $instExit = @($steps | Where-Object { $_ -like 'install exit=*' } | Select-Object -Last 1)
  $answers.Insert(0, "- ANSWER install: $(if ($instExit.Count) { $instExit[0] } else { 'NOT-RUN' }); version lines: $(@(Read-E2eLines (Join-Path $cap 'install-output.txt') | Where-Object { $_ -match 'measured against|You are running|matches the measured' } | ForEach-Object { $_.Trim() }) -join ' | ')")
  $answers.Add("- ANSWER uninstall: $(if ($unExit.Count) { $unExit[0] } else { 'NOT-RUN' }); files left under the scratch OpenCode folder: $(if ($left.Count -eq 0) { 'not captured' } elseif ($left -contains 'folder=absent') { 'the folder is gone' } else { $leftFiles.Count })")
  $sb.Add('')
  $sb.Add('## The answers side by side')
  $sb.Add('')
  foreach ($a in $answers) { $sb.Add($a) }
  $sb.Add('')
  $sb.Add('## Not measured here')
  $sb.Add('')
  $sb.Add('- More than one run, any other OpenCode version or operating system, and the model''s quality: one model, one run.')
  $sb.Add('- How the interface starts with a model chosen by flag; the run started it as `opencode --standalone` and the model was picked by hand.')
  return (Protect-E2eText ((@($sb) -join "`n") + "`n") $ScratchDir)
}

if ($script:E2eInvokedAs -eq '.') { return }

try {
  $a = $script:E2eArgs
  if (-not $a.Scratch -or -not (Test-Path -LiteralPath $a.Scratch -PathType Container)) { throw 'give -Scratch <the scratch folder of run-e2e.cmd>' }
  $scr = [System.IO.Path]::GetFullPath($a.Scratch).TrimEnd('\')
  if (-not (Test-E2eMarkerText ([string]$a.Marker))) { throw "the marker is not usable: '$($a.Marker)'" }
  $cap = Join-Path $scr 'capture'
  if (-not (Test-Path -LiteralPath $cap -PathType Container)) { throw "no capture folder under the scratch folder (nothing written): $cap" }
  $own = Read-E2eKv (Join-Path $cap 'run-info.txt')
  if ($own['marker'] -and $own['marker'] -cne [string]$a.Marker) { throw "the marker is not the one of this scratch folder ('$($own['marker'])'): $($a.Marker)" }
  $any = @(Get-ChildItem -LiteralPath $cap -File | Where-Object { $_.Name -like 'probe-log-*.jsonl' -or $_.Name -like 'run-output-*.jsonl' }).Count
  if ($any -eq 0) { throw "the capture folder holds no probe-log-<phase>.jsonl and no run-output-<phase>.jsonl, so it is empty of results (nothing written): $cap" }
  $empty = @(Get-ChildItem -LiteralPath $cap -File | Where-Object { ($_.Name -like 'probe-log-*.jsonl' -or $_.Name -like 'run-output-*.jsonl') -and $_.Length -gt 0 }).Count
  if ($empty -eq 0) { throw "every phase capture is empty (0 bytes), so there is nothing to record (nothing written): $cap" }
  $dir = $a.OutDir
  if (-not $dir) { $dir = Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'docs\measurements' }
  $target = Join-Path $dir ("opencode-e2e-{0}.md" -f (Get-Date -Format 'yyyyMMdd'))
  if ((Test-Path -LiteralPath $target) -and -not $a.Force) {
    # a second run on the same day gets a record of its own: -2, -3 ... after the date
    $free = $null
    foreach ($n in 2..20) {
      $try = Join-Path $dir ("opencode-e2e-{0}-{1}.md" -f (Get-Date -Format 'yyyyMMdd'), $n)
      if (-not (Test-Path -LiteralPath $try)) { $free = $try; break }
    }
    if (-not $free) { throw "twenty records exist already for today (give -Force to replace the first): $target" }
    $target = $free
  }
  $text = Format-E2eRecord $scr ([string]$a.Marker)
  if (-not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
  [System.IO.File]::WriteAllText($target, ($text -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
  foreach ($line in @($text -split "`n" | Where-Object { $_ -like '- ANSWER *' })) { Write-Host $line }
  Write-Host "record: $target"
  exit 0
} catch {
  Write-Host "STOP: $($_.Exception.Message)"
  exit 2
}
