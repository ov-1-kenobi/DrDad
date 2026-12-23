<#
.SYNOPSIS
  Reads the capture folder of the OpenCode probe, round 2 (S82's gate; contract C15 (i)) and writes the record.
.DESCRIPTION
  run-probe.cmd leaves, per phase, probe-log-<phase>.jsonl (written by probe-log.js: one JSON object per
  line with kind, side, phase) and run-output-<phase>.jsonl / run-stderr-<phase>.txt (OpenCode's own output).
  This script states, point by point, what those files show. It gives no verdict: the record is a list of
  observations, and a phase with no files reads NOT-RUN.
  -Out overrides the default record path docs/measurements/opencode-probe-<yyyymmdd>.md under the kit root.
  An existing record is never overwritten without -Force (one line, exit 2). The record is ASCII, LF, no BOM;
  a user profile path, host name or user name is replaced by a placeholder, any other non-ASCII character by '?'.
  The logic lives in functions; dot-sourcing this file defines them and runs nothing.
  No suite case runs OpenCode or a model.
#>
[CmdletBinding()]
param(
  [string]$Capture,
  [string]$Marker,
  [string]$Model,
  [string]$Pin,
  [string]$Out,
  [switch]$Force
)

$script:ProbePhases = @(
  @{ Name = 'A';  Title = 'directory, end of turn, tool names (project sub-agent probe-agent)' }
  @{ Name = 'B';  Title = 'model pin in agent frontmatter (probe-pin-agent)' }
  @{ Name = 'P';  Title = 'allow-list of tools as permission rules (probe-perm-agent)' }
  @{ Name = 'C';  Title = 'user-level agent and plugin from the scratch config folder (probe-user-agent)' }
  @{ Name = 'D1'; Title = 'project command typed as /probe-cmd; user-level command sent by the plugin' }
  @{ Name = 'C2'; Title = 'user-level command typed as /probe-user-cmd' }
  @{ Name = 'E';  Title = 'agent and plugin from the REAL user-level folder (probe-real-agent)' }
  @{ Name = 'E2'; Title = 'command from the REAL user-level folder typed as /probe-real-cmd' }
)

function Get-ProbeProp($Object, [string]$Name) {
  if ($null -eq $Object) { return $null }
  $p = $Object.PSObject.Properties[$Name]
  if ($null -eq $p) { return $null }
  return $p.Value
}

function Protect-ProbeText([string]$Text) {
  $t = [string]$Text
  if ($env:USERPROFILE -and $env:USERPROFILE.Length -ge 3) {
    $t = $t -ireplace [regex]::Escape($env:USERPROFILE.Replace('\', '\\')), '<USERPROFILE>'
    $t = $t -ireplace [regex]::Escape($env:USERPROFILE), '<USERPROFILE>'
  }
  if ($env:COMPUTERNAME -and $env:COMPUTERNAME.Length -ge 3) { $t = $t -ireplace [regex]::Escape($env:COMPUTERNAME), '<HOST>' }
  if ($env:USERNAME -and $env:USERNAME.Length -ge 3) { $t = $t -ireplace [regex]::Escape($env:USERNAME), '<USER>' }
  return [regex]::Replace($t, '[^\x09\x0A\x20-\x7E]', '?')
}

function Get-ProbeShort([string]$Text, [int]$Max = 200) {
  $t = ([string]$Text -replace '\s+', ' ').Trim()
  if ($t.Length -gt $Max) { return $t.Substring(0, $Max) + ' ...' }
  return $t
}

# One row per parsable line: Obj (the parsed object) and Raw (the line). Unparsable lines are counted.
function Read-ProbeRows([string]$Path) {
  $rows = New-Object System.Collections.Generic.List[object]
  $bad = 0
  if ($Path -and (Test-Path -LiteralPath $Path)) {
    foreach ($line in [System.IO.File]::ReadAllLines($Path)) {
      if (-not $line.Trim()) { continue }
      try { $o = $line | ConvertFrom-Json -ErrorAction Stop } catch { $bad++; continue }
      $rows.Add([pscustomobject]@{ Obj = $o; Raw = $line })
    }
  }
  return [pscustomobject]@{ Rows = $rows.ToArray(); Bad = $bad }
}

function Get-ProbePhaseData([string]$Capture, [string]$Phase) {
  $logPath = Join-Path $Capture "probe-log-$Phase.jsonl"
  $outPath = Join-Path $Capture "run-output-$Phase.jsonl"
  $errPath = Join-Path $Capture "run-stderr-$Phase.txt"
  $log = Read-ProbeRows $logPath
  $outText = ''
  if (Test-Path -LiteralPath $outPath) { $outText = [System.IO.File]::ReadAllText($outPath) }
  $errLine = ''
  if (Test-Path -LiteralPath $errPath) {
    $errLine = [string](@([System.IO.File]::ReadAllLines($errPath) | Where-Object { $_.Trim() }) | Select-Object -First 1)
  }
  return [pscustomobject]@{
    Phase = $Phase
    Ran = ((Test-Path -LiteralPath $outPath) -or (Test-Path -LiteralPath $logPath))
    HasLog = (Test-Path -LiteralPath $logPath)
    Rows = $log.Rows
    Bad = $log.Bad
    Output = $outText
    OutputLines = @($outText -split "`n" | Where-Object { $_.Trim() }).Count
    ErrLine = $errLine
  }
}

function Select-ProbeRows($Data, [string]$Kind, [string]$Side) {
  return @($Data.Rows | Where-Object {
    (Get-ProbeProp $_.Obj 'kind') -eq $Kind -and ((-not $Side) -or ((Get-ProbeProp $_.Obj 'side') -eq $Side))
  })
}

# Events are logged by every loaded side; one side's copy is enough. Project first.
function Get-ProbeEventSide($Data) {
  foreach ($s in @('project', 'user', 'real')) { if (@(Select-ProbeRows $Data 'event' $s).Count -gt 0) { return $s } }
  return ''
}

function Get-ProbeYesNo([bool]$Value) { if ($Value) { return 'yes' } return 'no' }

# What every phase reports, the same way.
function Get-ProbeCommonLines($Data, [string]$Marker) {
  $L = New-Object System.Collections.Generic.List[string]
  $L.Add("- run output: $($Data.OutputLines) line(s); plugin log: $(@($Data.Rows).Count) line(s)" + $(if ($Data.Bad) { ", $($Data.Bad) unparsable" } else { '' }))
  if ($Data.ErrLine) { $L.Add('- stderr, first line: ' + (Get-ProbeShort $Data.ErrLine 240)) }
  $setups = @(Select-ProbeRows $Data 'setup' '')
  if ($setups.Count -eq 0) { $L.Add('- plugin sides loaded: none (no setup line in the log)'); return $L }
  foreach ($s in $setups) {
    $o = $s.Obj
    $loc = Get-ProbeProp (Get-ProbeProp $o 'ctx_location') 'directory'
    $L.Add("- plugin loaded, side $(Get-ProbeProp $o 'side'): file $(Get-ProbeProp $o 'file'); ctx.location.directory: $(if ($loc) { $loc } else { 'absent' }); process.cwd(): $(Get-ProbeProp $o 'cwd'); runtime $(Get-ProbeProp $o 'runtime')")
  }
  $side = Get-ProbeEventSide $Data
  $events = @(Select-ProbeRows $Data 'event' $side)
  foreach ($e in @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.created' -and (Get-ProbeProp $_.Obj 'parentID') })) {
    $m = Get-ProbeProp $e.Obj 'model'
    $L.Add("- sub-agent session: agent $(Get-ProbeProp $e.Obj 'agent'), model $(Get-ProbeProp $m 'providerID')/$(Get-ProbeProp $m 'id')")
  }
  $names = @{}
  foreach ($e in @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.tool.input.started' })) {
    $names[[string](Get-ProbeProp $e.Obj 'call')] = [string](Get-ProbeProp $e.Obj 'name')
  }
  foreach ($b in @(Select-ProbeRows $Data 'execute.before' '')) {
    $o = $b.Obj
    $c = Get-ProbeProp $o 'dir_candidates'
    $q = Get-ProbeProp (Get-ProbeProp $o 'input') 'query'
    $L.Add("- execute.before, side $(Get-ProbeProp $o 'side'): agent $(Get-ProbeProp $o 'agent'), tool $(Get-ProbeProp $o 'tool')$(if ($q) { ", query $q" } else { '' }); directory from ctx.location: $(Get-ProbeYesNo ([bool](Get-ProbeProp $c 'ctx_location'))), from events: $(Get-ProbeYesNo ([bool](Get-ProbeProp $c 'events')))$(if (Get-ProbeProp $o 'refused_by') { '; REFUSED by ' + (Get-ProbeProp $o 'refused_by') } else { '' })")
  }
  foreach ($v in @(Select-ProbeRows $Data 'evaluate' '')) {
    $L.Add("- evaluate: agent $(Get-ProbeProp $v.Obj 'agent'), action $(Get-ProbeProp $v.Obj 'action'), effect $(Get-ProbeProp $v.Obj 'effect')")
  }
  foreach ($e in @($events | Where-Object { @('session.tool.success', 'session.tool.failed') -contains (Get-ProbeProp $_.Obj 'type') })) {
    $o = $e.Obj
    $call = [string](Get-ProbeProp $o 'call')
    $msg = Get-ProbeProp (Get-ProbeProp (Get-ProbeProp $o 'detail') 'error') 'message'
    $L.Add("- tool outcome: $(if ($names.ContainsKey($call)) { $names[$call] } else { 'call ' + $call }): $((Get-ProbeProp $o 'type') -replace '^session\.tool\.', '')$(if ($null -ne (Get-ProbeProp $o 'executed')) { ', executed ' + (Get-ProbeProp $o 'executed') } else { '' })$(if ($msg) { ', message: ' + (Get-ProbeShort $msg 200) } else { '' })")
  }
  foreach ($e in @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.inbox.enqueued' -and (Get-ProbeProp $_.Obj 'text') })) {
    $L.Add("- text admitted (event session.inbox.enqueued, $(Get-ProbeProp $e.Obj 'item_type')): " + (Get-ProbeShort (Get-ProbeProp $e.Obj 'text') 200))
  }
  foreach ($p in @(Select-ProbeRows $Data 'prompt-hook' '')) {
    $L.Add('- text admitted (prompt hook): ' + (Get-ProbeShort (Get-ProbeProp $p.Obj 'text') 200))
  }
  foreach ($r in @(Select-ProbeRows $Data 'register' '' | Where-Object { -not (Get-ProbeProp $_.Obj 'ok') })) {
    $L.Add("- hook NOT registered, side $(Get-ProbeProp $r.Obj 'side'): $(Get-ProbeProp $r.Obj 'hook') - $(Get-ProbeShort (Get-ProbeProp $r.Obj 'error') 160)")
  }
  foreach ($x in @(@(Select-ProbeRows $Data 'hook-error' '') + @(Select-ProbeRows $Data 'event-stream-error' ''))) {
    $L.Add("- plugin error, side $(Get-ProbeProp $x.Obj 'side'): $(Get-ProbeProp $x.Obj 'kind') $(Get-ProbeProp $x.Obj 'hook') - $(Get-ProbeShort (Get-ProbeProp $x.Obj 'error') 160)")
  }
  return $L
}

function Test-ProbeAdmitted($Data, [string]$Needle) {
  foreach ($r in $Data.Rows) {
    $k = Get-ProbeProp $r.Obj 'kind'
    if (($k -eq 'prompt-hook' -or $k -eq 'event') -and ([string](Get-ProbeProp $r.Obj 'text')).Contains($Needle)) { return $true }
  }
  return $false
}

# The answers each phase was built to give.
function Get-ProbeAnswerLines($Data, [string]$Marker, [string]$Pin) {
  $L = New-Object System.Collections.Generic.List[string]
  $phase = $Data.Phase
  $side = Get-ProbeEventSide $Data
  $events = @(Select-ProbeRows $Data 'event' $side)
  $children = @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.created' -and (Get-ProbeProp $_.Obj 'parentID') })
  $failed = @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.tool.failed' })
  # The tool names an agent is offered (the model request): the primary's long list in phase A only.
  foreach ($c in @(Select-ProbeRows $Data 'context-hook' 'project')) {
    if ($phase -ne 'A' -and (Get-ProbeProp $c.Obj 'agent') -eq 'build') { continue }
    $L.Add("- ANSWER tool names offered to agent $(Get-ProbeProp $c.Obj 'agent'): $(@(Get-ProbeProp $c.Obj 'tools') -join ', ')")
  }
  # What the catalogs list under a probe name, as the plugin of this phase's own side saw them.
  $catSide = $(if ($phase -eq 'C') { 'user' } elseif ($phase -eq 'E') { 'real' } else { 'project' })
  if (@('A', 'C', 'E') -contains $phase) {
    foreach ($c in @(Select-ProbeRows $Data 'catalog' $catSide | Where-Object { (Get-ProbeProp $_.Obj 'when') -eq 'first-hook' })) {
      $o = $c.Obj
      if ((Get-ProbeProp $o 'list') -ne 'ok') { $L.Add("- ANSWER catalog ctx.$(Get-ProbeProp $o 'domain').list(), side ${catSide}: failed - $(Get-ProbeShort (Get-ProbeProp $o 'error') 160)"); continue }
      $found = @([regex]::Matches($c.Raw, '"(?:id|name)":"(probe-[a-z-]+)"') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
      $L.Add("- ANSWER catalog ctx.$(Get-ProbeProp $o 'domain').list(), side ${catSide}: ok; probe names in it: $(if ($found.Count) { $found -join ', ' } else { 'none' })")
    }
  }
  if ($phase -eq 'A') {
    foreach ($g in @(Select-ProbeRows $Data 'session-get' 'project')) {
      $gotDir = Get-ProbeProp (Get-ProbeProp (Get-ProbeProp $g.Obj 'result') 'location') 'directory'
      $L.Add("- ANSWER session.get: $(if (Get-ProbeProp $g.Obj 'ok') { 'ok; result.location.directory: ' + $(if ($gotDir) { $gotDir } else { 'absent' }) } else { 'failed - ' + (Get-ProbeShort (Get-ProbeProp $g.Obj 'error') 160) })")
    }
    $ends = @(Select-ProbeRows $Data 'turn-end' 'project')
    foreach ($t in $ends) {
      $L.Add("- ANSWER end of turn seen: event $(Get-ProbeProp $t.Obj 'type'), sub-agents still open $(Get-ProbeProp $t.Obj 'children_open'), final $(Get-ProbeProp $t.Obj 'final'), directory known from events: $(Get-ProbeYesNo ([bool](Get-ProbeProp $t.Obj 'dir_from_events')))")
    }
    if ($ends.Count -eq 0) { $L.Add('- ANSWER end of turn seen: no (no session.execution.* end event for the primary session)') }
    $act = @(Select-ProbeRows $Data 'turn-end-action' 'project') | Select-Object -First 1
    if ($act) {
      $ok = [bool](Get-ProbeProp $act.Obj 'ok')
      $delivery = Get-ProbeProp (Get-ProbeProp $act.Obj 'result') 'delivery'
      $L.Add("- ANSWER prompt sent at the end of the turn (ctx.session.prompt): $(if ($ok) { 'accepted' + $(if ($delivery) { ', delivery ' + $delivery } else { '' }) } else { 'failed - ' + (Get-ProbeShort (Get-ProbeProp $act.Obj 'error') 200) })")
      $finalEnd = @($ends | Where-Object { Get-ProbeProp $_.Obj 'final' }) | Select-Object -First 1
      $endT = $(if ($finalEnd) { Get-ProbeProp $finalEnd.Obj 't' } else { Get-ProbeProp $act.Obj 't' })
      $after = @($events | Where-Object { (Get-ProbeProp $_.Obj 'type') -eq 'session.execution.started' -and (Get-ProbeProp $_.Obj 'sessionID') -eq (Get-ProbeProp $act.Obj 'sessionID') -and (Get-ProbeProp $_.Obj 't') -ge $endT })
      $L.Add("- ANSWER the session went on after that prompt: a new execution started: $(Get-ProbeYesNo ($after.Count -gt 0)); the prompt text was admitted: $(Get-ProbeYesNo (Test-ProbeAdmitted $Data 'PROBE-CONTINUE')); the run output holds CONTINUED-${Marker}: $(Get-ProbeYesNo ($Data.Output.Contains('CONTINUED-' + $Marker)))")
    } else {
      $L.Add('- ANSWER prompt sent at the end of the turn: not tried (no final end of turn was seen while the run lived)')
    }
    $setup = @(Select-ProbeRows $Data 'setup' 'project') | Select-Object -First 1
    if ($setup) {
      $shape = Get-ProbeProp $setup.Obj 'ctx_shape'
      if ($shape) { $L.Add("- ANSWER ctx top-level keys: $(@($shape.PSObject.Properties | ForEach-Object { $_.Name }) -join ', ')") }
    }
    $absent = @(Select-ProbeRows $Data 'catalog-absent' 'project') | Select-Object -Last 1
    if ($absent) { $L.Add("- ANSWER ctx domains without a list(): $(@(Get-ProbeProp $absent.Obj 'domains') -join ', ')") }
  }
  if ($phase -eq 'B') {
    $c = $children | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq 'probe-pin-agent' } | Select-Object -First 1
    if ($c) {
      $m = Get-ProbeProp $c.Obj 'model'
      $got = "$(Get-ProbeProp $m 'providerID')/$(Get-ProbeProp $m 'id')"
      $L.Add("- ANSWER model pin: the frontmatter asked for $Pin, the sub-agent session ran on $got - honoured: $(Get-ProbeYesNo ($got -eq $Pin))")
    } else { $L.Add('- ANSWER model pin: no session of probe-pin-agent was created') }
  }
  if ($phase -eq 'P') {
    $before = @(Select-ProbeRows $Data 'execute.before' 'project' | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq 'probe-perm-agent' })
    $evals = @(Select-ProbeRows $Data 'evaluate' 'project' | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq 'probe-perm-agent' })
    foreach ($tool in @('local-tools_search_datasheets', 'local-tools_list_datasheets')) {
      $nb = @($before | Where-Object { (Get-ProbeProp $_.Obj 'tool') -eq $tool }).Count
      $ne = @($evals | Where-Object { (Get-ProbeProp $_.Obj 'action') -eq $tool }).Count
      $L.Add("- ANSWER rules (deny *, then allow local-tools_search_datasheets), tool ${tool}: execute.before lines $nb, evaluate lines $ne (the outcome is in the tool outcome lines above)")
    }
    if ($children.Count -eq 0) { $L.Add('- ANSWER rules: no session of probe-perm-agent was created') }
  }
  if ($phase -eq 'C' -or $phase -eq 'E') {
    $who = $(if ($phase -eq 'C') { 'user' } else { 'real' })
    $agent = "probe-$who-agent"
    $L.Add("- ANSWER agent file in the $who folder was loaded (a session of $agent was created): $(Get-ProbeYesNo (@($children | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq $agent }).Count -gt 0))")
    $L.Add("- ANSWER plugin file in the $who folder was loaded: $(Get-ProbeYesNo (@(Select-ProbeRows $Data 'setup' $who).Count -gt 0))")
    $seen = @(Select-ProbeRows $Data 'execute.before' $who)
    $L.Add("- ANSWER that plugin's execute.before saw tool calls: $($seen.Count); of the sub-agent: $(@($seen | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq $agent }).Count)")
    $threw = @($seen | Where-Object { Get-ProbeProp $_.Obj 'refused_by' }).Count -gt 0
    $notRun = @($failed | Where-Object { (Get-ProbeProp $_.Obj 'executed') -eq $false -and $_.Raw.Contains("probe-${who}: refused") }).Count -gt 0
    $L.Add("- ANSWER that plugin refused the designated call: it threw: $(Get-ProbeYesNo $threw); the event session.tool.failed carries its message: $(Get-ProbeYesNo $notRun)")
    $refused = @($seen | Where-Object { Get-ProbeProp $_.Obj 'refused_by' }) | Select-Object -First 1
    if ($refused) {
      $call = Get-ProbeProp $refused.Obj 'call'
      $later = { param($kind) @(Select-ProbeRows $Data $kind 'project' | Where-Object { (Get-ProbeProp $_.Obj 'call') -eq $call }).Count }
      $L.Add("- ANSWER for the refused call, the project plugin (loaded after the $who one) logged: execute.before lines $(& $later 'execute.before'), evaluate lines $(& $later 'evaluate'), execute.after lines $(& $later 'execute.after')")
    }
  }
  $typed = @{ 'D1' = '/probe-cmd alpha beta'; 'C2' = '/probe-user-cmd gamma delta'; 'E2' = '/probe-real-cmd epsilon zeta' }
  if ($typed.ContainsKey($phase)) {
    $literal = @($Data.Rows | Where-Object { ([string](Get-ProbeProp $_.Obj 'text')) -ceq $typed[$phase] }).Count -gt 0
    $L.Add("- ANSWER the message '$($typed[$phase])' given to opencode run was admitted exactly as typed (not expanded): $(Get-ProbeYesNo $literal)")
  }
  if ($phase -eq 'D1') {
    $L.Add("- ANSWER project command expanded (text 'PROBE-CMD-PROJECT args=[alpha beta] one=[alpha] two=[beta]' admitted): $(Get-ProbeYesNo (Test-ProbeAdmitted $Data 'PROBE-CMD-PROJECT args=[alpha beta] one=[alpha] two=[beta]')); the run output holds CMD-SEEN-PROJECT: $(Get-ProbeYesNo ($Data.Output.Contains('CMD-SEEN-PROJECT')))")
  }
  if ($phase -eq 'D1') {
    $act = @(Select-ProbeRows $Data 'turn-end-action' 'project') | Select-Object -First 1
    if ($act) {
      $L.Add("- ANSWER command sent by the plugin (ctx.session.command, probe-user-cmd): $(if (Get-ProbeProp $act.Obj 'ok') { 'accepted' } else { 'failed - ' + (Get-ProbeShort (Get-ProbeProp $act.Obj 'error') 200) }); expanded text admitted: $(Get-ProbeYesNo (Test-ProbeAdmitted $Data 'PROBE-CMD-USER args=[gamma delta]')); the run output holds CMD-SEEN-USER: $(Get-ProbeYesNo ($Data.Output.Contains('CMD-SEEN-USER')))")
    } else { $L.Add('- ANSWER command sent by the plugin: not tried (no final end of turn was seen while the run lived)') }
  }
  if ($phase -eq 'C2') {
    $L.Add("- ANSWER user-level command expanded (text 'PROBE-CMD-USER args=[gamma delta] one=[gamma] two=[delta]' admitted): $(Get-ProbeYesNo (Test-ProbeAdmitted $Data 'PROBE-CMD-USER args=[gamma delta] one=[gamma] two=[delta]')); the run output holds CMD-SEEN-USER: $(Get-ProbeYesNo ($Data.Output.Contains('CMD-SEEN-USER')))")
  }
  if ($phase -eq 'E2') {
    $L.Add("- ANSWER real-folder command expanded (text 'PROBE-CMD-REAL args=[epsilon zeta] one=[epsilon] two=[zeta]' admitted): $(Get-ProbeYesNo (Test-ProbeAdmitted $Data 'PROBE-CMD-REAL args=[epsilon zeta] one=[epsilon] two=[zeta]')); the run output holds CMD-SEEN-REAL: $(Get-ProbeYesNo ($Data.Output.Contains('CMD-SEEN-REAL')))")
  }
  return $L
}

function Format-ProbeRecord([string]$Capture, [string]$Marker, [string]$Model, [string]$Pin, [string]$Version, [string]$Date) {
  $L = New-Object System.Collections.Generic.List[string]
  $L.Add('# OpenCode probe, round 2 - the record (S82 gate, contract C15 (i))')
  $L.Add('')
  $L.Add('This record lists observations and gives no verdict. Each line says what the capture shows; a phase')
  $L.Add('with no files reads NOT-RUN. Written by `harness-tests\opencode-probe\check-probe.ps1`.')
  $L.Add('')
  $L.Add('## Run')
  $L.Add('')
  $L.Add("- Date: $Date (the day check-probe.ps1 wrote this record)")
  $L.Add("- OpenCode version: $(if ($Version) { $Version } else { 'NOT-RUN (no opencode-version.txt in the capture)' })")
  $L.Add("- Model: $(if ($Model) { $Model } else { 'NOT-RUN' })")
  $L.Add("- Model pin asked for in phase B: $(if ($Pin) { $Pin } else { 'none' })")
  $L.Add("- Marker: $(if ($Marker) { $Marker } else { 'NOT-RUN' })")
  $helpPath = Join-Path $Capture 'opencode-run-help.txt'
  if (Test-Path -LiteralPath $helpPath) {
    $flags = @([regex]::Matches([System.IO.File]::ReadAllText($helpPath), '(?m)^\s+(--[a-z][a-z-]*)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique)
    $L.Add("- Flags listed by 'opencode run --help': $(if ($flags.Count) { $flags -join ', ' } else { 'none read' }); a --command flag among them: $(Get-ProbeYesNo ($flags -contains '--command'))")
  } else { $L.Add("- Flags listed by 'opencode run --help': NOT-RUN (no opencode-run-help.txt in the capture)") }
  $types = @{}
  foreach ($ph in $script:ProbePhases) {
    $d = Get-ProbePhaseData $Capture $ph.Name
    $L.Add('')
    $L.Add("## Phase $($ph.Name) - $($ph.Title)")
    $L.Add('')
    if (-not $d.Ran) { $L.Add('- NOT-RUN (no file of this phase is in the capture)'); continue }
    foreach ($line in (Get-ProbeCommonLines $d $Marker)) { $L.Add($line) }
    foreach ($line in (Get-ProbeAnswerLines $d $Marker $Pin)) { $L.Add($line) }
    foreach ($e in @(Select-ProbeRows $d 'event' '')) { $types[[string](Get-ProbeProp $e.Obj 'type')] = $true }
  }
  $L.Add('')
  $L.Add('## Event types seen (all phases; text and reasoning deltas are not logged)')
  $L.Add('')
  foreach ($t in @($types.Keys | Sort-Object)) { $L.Add("- $t") }
  if ($types.Count -eq 0) { $L.Add('- none') }
  return (Protect-ProbeText ((@($L) -join "`n") + "`n"))
}

if ($MyInvocation.InvocationName -eq '.') { return }

try {
  if (-not $Capture -or -not (Test-Path -LiteralPath $Capture)) { throw "the capture folder does not exist: $Capture" }
  if (@(Get-ChildItem -LiteralPath $Capture -Filter 'probe-log-*.jsonl').Count -eq 0 -and @(Get-ChildItem -LiteralPath $Capture -Filter 'run-output-*.jsonl').Count -eq 0) { throw "no phase file in the capture folder (nothing written): $Capture" }
  $kitRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
  $today = Get-Date
  if (-not $Out) { $Out = Join-Path $kitRoot ("docs\measurements\opencode-probe-{0}.md" -f $today.ToString('yyyyMMdd')) }
  if ((Test-Path -LiteralPath $Out) -and -not $Force) { throw "the record exists already; give -Force or another -Out (nothing written): $Out" }
  $version = ''
  $vf = Join-Path $Capture 'opencode-version.txt'
  if (Test-Path -LiteralPath $vf) { $version = [string](@(([System.IO.File]::ReadAllText($vf)).Trim() -split '\s+') | Select-Object -Last 1) }
  $text = Format-ProbeRecord $Capture $Marker $Model $Pin $version $today.ToString('yyyy-MM-dd')
  $dir = Split-Path -Parent $Out
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
  [System.IO.File]::WriteAllText($Out, $text, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host (($text -split "`n" | Where-Object { $_ -match '^(## Phase|- ANSWER|- NOT-RUN|- plugin sides loaded: none)' }) -join "`n")
  Write-Host ''
  Write-Host "record: $Out"
  exit 0
} catch {
  Write-Host "check-probe: $($_.Exception.Message)"
  exit 2
}
