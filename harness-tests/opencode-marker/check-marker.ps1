<#
.SYNOPSIS
  Reads the OpenCode marker log and run output (S80, R68) into one observation set.
.DESCRIPTION
  T80.3: the parser and the observation set. T80.4: Get-MarkerVerdict. T80.5: the record writer (Format-MarkerRecord).
  Owner-given values the log cannot supply: -OpenCodeVersion, -Model, -Provider, -ConfigDirRead, -CommandDirRead,
  -AgentDirRead; one not given reads NOT-RUN in the record. -Out overrides the default record path
  docs/measurements/opencode-<yyyymmdd>.md under the kit root. An existing record file is never overwritten
  without -Force (one-line reason, exit 2). The record is ASCII, LF, no BOM; a host name, user name or user
  profile path is replaced by a placeholder and any other non-ASCII character by '?'.
  A log and a run output that share no session id are refused (one line, exit 2, nothing written): T80.7.
  The parsing lives in functions; dot-sourcing this file defines them and runs nothing.
  Field names are the REAL ones from the T80.2 capture (OpenCode v2.6.7):
    hook lines (execute.before / execute.after): payload.sessionID, payload.tool, payload.input, payload.id (call id)
    evaluate lines: payload.sessionID, payload.action (tool name), payload.metadata.input, payload.source.id (call id)
    event lines: top-level "type"; session.created has payload.data.sessionID, payload.data.parentID, payload.data.agent
    the refused call: its execute.before line has top-level refused_by; the event session.tool.failed has
    payload.data.id (call id) and payload.data.executed = false.
  run output is JSON LINES (step_start, tool_use, text, step_finish, background_wait).
  No suite case runs OpenCode or a model.
#>
[CmdletBinding()]
param(
  [string]$Log,
  [string]$RunOutput,
  [string]$Marker,
  [string]$OpenCodeVersion,
  [string]$Model,
  [string]$Provider,
  [string]$Out,
  [string]$ConfigDirRead,
  [string]$CommandDirRead,
  [string]$AgentDirRead,
  [switch]$Force
)

$script:MarkerRefusingHooks = @('execute.before', 'evaluate')
$script:MarkerHookKinds = @('execute.before', 'execute.after', 'evaluate')

function Get-MarkerProp($Object, [string]$Name) {
  # null-safe member read ($null in, $null out; a missing member is $null)
  if ($null -eq $Object) { return $null }
  $p = $Object.PSObject.Properties[$Name]
  if ($null -eq $p) { return $null }
  return $p.Value
}

function Read-MarkerJsonLines([string]$Path, [string]$What) {
  # Returns one object per non-blank line: Raw (the line text) and Obj (the parsed JSON).
  # A missing/unreadable file or a line that is not JSON throws ONE line saying why.
  if ([string]::IsNullOrWhiteSpace($Path)) { throw "$What path not given" }
  if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { throw "$What not found: $Path" }
  try { $lines = [System.IO.File]::ReadAllLines($Path) } catch { throw "$What unreadable: $Path" }
  $rows = New-Object System.Collections.ArrayList
  $n = 0
  foreach ($l in $lines) {
    $n++
    if ([string]::IsNullOrWhiteSpace($l)) { continue }
    try { $o = $l | ConvertFrom-Json } catch { throw "$What line $n is not JSON: $Path" }
    [void]$rows.Add([pscustomobject]@{ Line = $n; Raw = $l; Obj = $o })
  }
  if ($rows.Count -eq 0) { throw "$What is empty: $Path" }
  return , @($rows.ToArray())
}

function Read-MarkerLog([string]$Path) { $rows = Read-MarkerJsonLines $Path 'marker log'; return , $rows }
function Read-MarkerRunOutput([string]$Path) { $rows = Read-MarkerJsonLines $Path 'run output'; return , $rows }

function Test-MarkerSameRun {
  # T80.7: $true when the log and the run output can be of ONE run. Every run output line carries the run's
  # top-level sessionID; a log of another run (a stale file left by an earlier attempt) names none of them.
  # A run output with no session id at all cannot be judged and passes.
  param($LogRows, $RunRows)
  $ids = @{}
  foreach ($r in $RunRows) { $s = [string](Get-MarkerProp $r.Obj 'sessionID'); if ($s) { $ids[$s] = $true } }
  if ($ids.Count -eq 0) { return $true }
  foreach ($r in $LogRows) { foreach ($s in $ids.Keys) { if ($r.Raw.Contains($s)) { return $true } } }
  return $false
}

function Get-MarkerObservation {
  # $LogRows / $RunRows come from Read-MarkerLog / Read-MarkerRunOutput.
  param($LogRows, $RunRows, [string]$Marker)
  $refuseText = $Marker + '-REFUSE'

  # ---- sessions: the child is the session.created event that has a parentID
  $child = $null; $primary = $null; $childAgent = $null
  foreach ($r in $LogRows) {
    if ((Get-MarkerProp $r.Obj 'kind') -ne 'event') { continue }
    $p = Get-MarkerProp $r.Obj 'payload'
    if ((Get-MarkerProp $p 'type') -ne 'session.created') { continue }
    $d = Get-MarkerProp $p 'data'
    $parent = Get-MarkerProp $d 'parentID'
    if ($parent) {
      # D7: prefer the child whose agent reads marker-agent (the fixture's named sub-agent); else the first child seen
      $agent = [string](Get-MarkerProp $d 'agent')
      if ($null -eq $child -or ($agent -ceq 'marker-agent' -and $childAgent -cne 'marker-agent')) {
        $child = [string](Get-MarkerProp $d 'sessionID'); $primary = [string]$parent
        $childAgent = $agent
      }
      if ($childAgent -ceq 'marker-agent') { break }
    }
  }

  # call id -> session id, from the session.tool.* events: a hook payload that lacks its own sessionID is still placed by its call id
  $callSession = @{}
  foreach ($r in $LogRows) {
    if ((Get-MarkerProp $r.Obj 'kind') -ne 'event') { continue }
    $p = Get-MarkerProp $r.Obj 'payload'
    if (([string](Get-MarkerProp $p 'type')) -notlike 'session.tool.*') { continue }
    $d = Get-MarkerProp $p 'data'
    $id = [string](Get-MarkerProp $d 'id'); $s = [string](Get-MarkerProp $d 'sessionID')
    if ($id -and $s) { $callSession[$id] = $s }
  }
  $childHookLines = 0

  $runtime = $null; $ps = $null
  $eventTypes = @{}; $toolNames = @{}
  $hookSightings = New-Object System.Collections.ArrayList     # marker in a hook payload of the CHILD session
  $primaryHookSightings = 0                                    # marker in a hook payload of any other session
  $lifecycleSightings = 0                                      # marker in an event line
  $calls = @{}                                                 # call id -> facts of the child's calls

  foreach ($r in $LogRows) {
    $o = $r.Obj; $kind = [string](Get-MarkerProp $o 'kind'); $p = Get-MarkerProp $o 'payload'
    $hasMarker = $Marker.Length -gt 0 -and $r.Raw.Contains($Marker)
    if ($kind -eq 'runtime') { $runtime = [string](Get-MarkerProp $p 'runtime'); continue }
    if ($kind -eq 'powershell') {
      $ps = [pscustomobject]@{ Started = [string](Get-MarkerProp $p 'started'); Status = Get-MarkerProp $p 'status' }
      continue
    }
    if ($kind -eq 'event') {
      $t = [string](Get-MarkerProp $o 'type'); if ($t) { $eventTypes[$t] = $true }
      if ($hasMarker) { $lifecycleSightings++ }
      continue
    }
    if ($script:MarkerHookKinds -notcontains $kind) { continue }
    $sid = [string](Get-MarkerProp $p 'sessionID')
    $hadSid = [bool]$sid
    $tool = if ($kind -eq 'evaluate') { [string](Get-MarkerProp $p 'action') } else { [string](Get-MarkerProp $p 'tool') }
    if ($tool) { $toolNames[$tool] = $true }
    $callId = if ($kind -eq 'evaluate') { [string](Get-MarkerProp (Get-MarkerProp $p 'source') 'id') } else { [string](Get-MarkerProp $p 'id') }
    if (-not $sid -and $callId -and $callSession.ContainsKey($callId)) { $sid = $callSession[$callId] }
    $isChild = ($child -and $sid -eq $child)
    if ($isChild) { $childHookLines++ }
    # a working directory in a hook payload is recognised ONLY as payload.location.directory (the shape the events use)
    $dir = Get-MarkerProp (Get-MarkerProp $p 'location') 'directory'
    $hasDir = [bool](($dir -is [string]) -and $dir.Length -gt 0)
    if ($hasMarker) {
      if ($isChild) {
        [void]$hookSightings.Add([pscustomobject]@{ Kind = $kind; Line = $r.Line; Tool = $tool; CallId = $callId; Refusing = ($script:MarkerRefusingHooks -contains $kind); HasSessionId = $hadSid; HasDirectory = $hasDir })
      } else { $primaryHookSightings++ }
    }
    if ($isChild -and $callId) {
      if (-not $calls.ContainsKey($callId)) { $calls[$callId] = [pscustomobject]@{ CallId = $callId; Before = $false; Evaluate = $false; After = $false; RefusedBy = $null; Designated = $false } }
      $c = $calls[$callId]
      if ($kind -eq 'execute.before') {
        $c.Before = $true
        $rb = Get-MarkerProp $o 'refused_by'; if ($rb) { $c.RefusedBy = [string]$rb }
        if ($refuseText.Length -gt 5 -and $r.Raw.Contains($refuseText)) { $c.Designated = $true }
        if ($rb) { $c.Designated = $true }
      }
      if ($kind -eq 'evaluate') { $c.Evaluate = $true }
      if ($kind -eq 'execute.after') { $c.After = $true }
    }
  }

  # ---- the designated -REFUSE call: from the log (hook lines + the session.tool.failed event)
  $failed = @{}   # call id -> executed flag of a session.tool.failed event
  foreach ($r in $LogRows) {
    if ((Get-MarkerProp $r.Obj 'kind') -ne 'event') { continue }
    $p = Get-MarkerProp $r.Obj 'payload'
    if ((Get-MarkerProp $p 'type') -ne 'session.tool.failed') { continue }
    $d = Get-MarkerProp $p 'data'
    $id = [string](Get-MarkerProp $d 'id')
    if ($id) { $failed[$id] = [pscustomobject]@{ Executed = Get-MarkerProp $d 'executed'; Message = [string](Get-MarkerProp (Get-MarkerProp $d 'error') 'message') } }
  }
  $refuseCall = $null
  foreach ($c in $calls.Values) { if ($c.Designated) { $refuseCall = $c; break } }
  $refuseInLog = $false; $refuseFacts = $null
  if ($refuseCall) {
    $f = $null; if ($failed.ContainsKey($refuseCall.CallId)) { $f = $failed[$refuseCall.CallId] }
    $refuseInLog = [bool]($refuseCall.RefusedBy -and -not $refuseCall.Evaluate -and -not $refuseCall.After -and $f -and ($f.Executed -eq $false))
    $refuseFacts = [pscustomobject]@{
      CallId = $refuseCall.CallId; RefusedBy = $refuseCall.RefusedBy
      EvaluateSeen = $refuseCall.Evaluate; ExecuteAfterSeen = $refuseCall.After
      FailedEventSeen = [bool]$f; Executed = $(if ($f) { $f.Executed } else { $null }); Message = $(if ($f) { $f.Message } else { $null })
    }
  }

  # ---- the run output: the refusal as the model reported it, and the sentinel
  $runText = New-Object System.Text.StringBuilder
  $runTypes = @{}
  if ($RunRows) {
    foreach ($r in $RunRows) {
      $t = [string](Get-MarkerProp $r.Obj 'type'); if ($t) { $runTypes[$t] = $true }
      if ($t -eq 'text') { [void]$runText.AppendLine([string](Get-MarkerProp (Get-MarkerProp $r.Obj 'part') 'text')) }
    }
  }
  $txt = $runText.ToString()
  $refuseInRun = ($refuseText.Length -gt 5 -and $txt.Contains($refuseText) -and ($txt -match '(?i)refus'))

  $refusingSightings = @($hookSightings | Where-Object { $_.Refusing })
  # payload facts are read from the refusing hooks of the child that carry the marker; $null = nothing to read them from
  $payloadSid = $null; $payloadDir = $null
  if ($refusingSightings.Count -gt 0) {
    $payloadSid = [bool](@($refusingSightings | Where-Object { $_.HasSessionId }).Count -gt 0)
    $payloadDir = [bool](@($refusingSightings | Where-Object { $_.HasDirectory }).Count -gt 0)
  }
  return [pscustomobject]@{
    Marker                 = $Marker
    ChildSessionId         = $child
    PrimarySessionId       = $primary
    ChildAgent             = $childAgent
    HookSightings          = @($hookSightings)
    MarkerInRefusingHook   = ($refusingSightings.Count -gt 0)
    PrimaryHookSightings   = $primaryHookSightings
    LifecycleSightings     = $lifecycleSightings
    MarkerOnlyInLifecycle  = ($refusingSightings.Count -eq 0 -and $lifecycleSightings -gt 0)
    RefuseCall             = $refuseFacts
    RefuseCallInLog        = [bool]$refuseCall
    RefusedInLog           = $refuseInLog
    RefusedInRunOutput     = $refuseInRun
    Runtime                = $runtime
    PowerShell             = $ps
    EventTypes             = @($eventTypes.Keys | Sort-Object)
    ToolNames              = @($toolNames.Keys | Sort-Object)
    RunOutputTypes         = @($runTypes.Keys | Sort-Object)
    SentinelInRunOutput    = $txt.Contains('SENTINEL-CLAUDE-MD-READ')
    ChildHookLines         = $childHookLines
    PayloadSessionId       = $payloadSid
    PayloadWorkingDirectory = $payloadDir
    SessionIdleSeen        = [bool]$eventTypes.ContainsKey('session.idle')
    RunToolUseSeen         = [bool]$runTypes.ContainsKey('tool_use')
  }
}

function Get-MarkerVerdict {
  # T80.4. Returns Status (ADMITTED | ADMITTED-WITH-LIMITS | NOT ADMITTED), Verdict (the full line), Limits (array of names,
  # fixed order), Reason (NOT ADMITTED only), Points (ordered name -> value; NOT-RUN where unobserved).
  # A point that reads NOT-RUN is NOT a limit. Turn-end block: no real turn-end hook shape exists in any capture, so it
  # reads 'no' only when the observe-only session.idle event is seen, else NOT-RUN (Open questions "S80 limit evidence").
  param($Observation, [string]$Provider, [string]$ConfigDirRead)
  $o = $Observation
  $nr = 'NOT-RUN'

  $points = New-Object System.Collections.Specialized.OrderedDictionary
  $subHook = $nr
  if ($o.ChildSessionId) { $subHook = $(if ($o.ChildHookLines -gt 0) { 'yes' } else { 'no' }) }
  $points['sub-agent hook fires'] = $subHook
  $points['turn-end block'] = $(if ($o.SessionIdleSeen) { 'no' } else { $nr })
  $points['payload session id'] = $(if ($null -eq $o.PayloadSessionId) { $nr } elseif ($o.PayloadSessionId) { 'yes' } else { 'no' })
  $points['payload working directory'] = $(if ($null -eq $o.PayloadWorkingDirectory) { $nr } elseif ($o.PayloadWorkingDirectory) { 'yes' } else { 'no' })
  $throw = $nr
  if ($o.RefuseCall) { $throw = "$($o.RefuseCall.RefusedBy); executed $($o.RefuseCall.Executed)" }
  $points['what the throw did'] = $throw
  $points['plugin runtime'] = $(if ($o.Runtime) { $o.Runtime } else { $nr })
  $points['powershell.exe start'] = $(if ($o.PowerShell -and $o.PowerShell.Started) { $o.PowerShell.Started } else { $nr })
  $points['config path read'] = $(if ($ConfigDirRead) { $ConfigDirRead } else { $nr })

  $status = $null; $reason = $null
  $limits = New-Object System.Collections.ArrayList
  if (-not $o.MarkerInRefusingHook) {
    $status = 'NOT ADMITTED'
    if ($o.MarkerOnlyInLifecycle) { $reason = 'the marker appears only in lifecycle events, in no refusing-hook payload of the child session' }
    elseif (-not $o.ChildSessionId) { $reason = 'no child session was found in the log, so the marker is in no refusing-hook payload of it' }
    else { $reason = 'the marker is in no refusing-hook payload of the child session' }
  } elseif (-not $o.RefusedInLog) {
    $status = 'NOT ADMITTED'
    $reason = 'the marker is in a refusing hook of the child session but the designated -REFUSE call does not read refused in the log'
  } else {
    if ($points['turn-end block'] -ceq 'no') { [void]$limits.Add('no turn-end block') }
    if ($points['powershell.exe start'] -ceq 'no') { [void]$limits.Add('no powershell.exe start') }
    if ($points['payload working directory'] -ceq 'no') { [void]$limits.Add('no working directory in the payload') }
    if ($points['payload session id'] -ceq 'no') { [void]$limits.Add('no session id in the payload') }
    $route = ($Provider -match '(?i)ollama') -and $o.RunToolUseSeen
    if (-not $route) { [void]$limits.Add('no Ollama route') }
    $status = $(if ($limits.Count -gt 0) { 'ADMITTED-WITH-LIMITS' } else { 'ADMITTED' })
  }
  $line = $status
  if ($status -eq 'ADMITTED-WITH-LIMITS') { $line = $status + ' ' + ($limits -join ', ') }
  if ($status -eq 'NOT ADMITTED') { $line = $status + ' - ' + $reason }
  return [pscustomobject]@{ Status = $status; Verdict = $line; Limits = @($limits.ToArray()); Reason = $reason; Points = $points }
}

function ConvertTo-MarkerAscii([string]$Text) {
  # One line, no host name / user name / user profile path, ASCII only (anything else becomes '?').
  if ([string]::IsNullOrEmpty($Text)) { return '' }
  $t = [regex]::Replace($Text, '[\r\n]+', ' ')
  if ($env:USERPROFILE -and $env:USERPROFILE.Length -ge 3) { $t = $t -ireplace [regex]::Escape($env:USERPROFILE), '<USERPROFILE>' }
  if ($env:USERNAME -and $env:USERNAME.Length -ge 3) { $t = $t -ireplace [regex]::Escape($env:USERNAME), '<USER>' }
  if ($env:COMPUTERNAME -and $env:COMPUTERNAME.Length -ge 3) { $t = $t -ireplace [regex]::Escape($env:COMPUTERNAME), '<HOST>' }
  $t = [regex]::Replace($t, '(?i)([\\/]Users[\\/])[^\\/\s<]+', '${1}<user>')
  return [regex]::Replace($t, '[^\x20-\x7E]', '?')
}

function Get-MarkerMachine([string]$SourcesPath) {
  # The first text line under "## Measured on" in the kit's docs/SOURCES.md; NOT-RUN when the file or section is missing.
  if (-not (Test-Path -LiteralPath $SourcesPath -PathType Leaf)) { return 'NOT-RUN' }
  $inSection = $false
  foreach ($l in [System.IO.File]::ReadAllLines($SourcesPath)) {
    if ($l -match '^##\s+Measured on\s*$') { $inSection = $true; continue }
    if ($inSection -and $l -match '^#') { break }
    if ($inSection -and -not [string]::IsNullOrWhiteSpace($l) -and $l -notmatch '^\s*<!--') { return (ConvertTo-MarkerAscii $l.Trim()) }
  }
  return 'NOT-RUN'
}

function Format-MarkerRecord {
  # Returns the record text (LF line ends, ASCII). $Given = the owner-given values (hashtable; a missing/empty one reads NOT-RUN).
  param($Observation, $Verdict, [string]$Machine, $Given, [string]$Date)
  $nr = 'NOT-RUN'
  $o = $Observation
  function Get-Given([string]$k) { if ($Given.ContainsKey($k) -and -not [string]::IsNullOrWhiteSpace([string]$Given[$k])) { return (ConvertTo-MarkerAscii ([string]$Given[$k]).Trim()) } return 'NOT-RUN' }
  # A tool name containing an underscore is counted as an MCP tool of the form <server>_<tool>; that naming pattern was observed only on OpenCode v2.6.7.
  $mcp = @($o.ToolNames | Where-Object { $_ -match '^[^_]+_.+' })
  $launched = $nr; $depth = $nr
  if ($o.ChildSessionId) {
    $launched = 'yes'
    if ($o.ChildAgent) { $launched = 'yes (agent ' + (ConvertTo-MarkerAscii $o.ChildAgent) + ')' }
    $depth = '1 (the child session has the primary session as its parent; deeper levels are not looked for)'
  } elseif ($o.ToolNames -contains 'subagent') { $launched = 'no child session in the log'; $depth = $nr }
  $L = New-Object System.Collections.ArrayList
  [void]$L.Add('# OpenCode marker test - the record (R68, S80)')
  [void]$L.Add('')
  [void]$L.Add('Verdict: ' + $Verdict.Verdict)
  [void]$L.Add('')
  [void]$L.Add('## Run')
  [void]$L.Add('')
  [void]$L.Add('- Date: ' + $Date + ' (the day check-marker.ps1 wrote this record)')
  [void]$L.Add('- Machine: ' + $Machine)
  [void]$L.Add('- OpenCode version: ' + (Get-Given 'OpenCodeVersion'))
  [void]$L.Add('- Model: ' + (Get-Given 'Model'))
  [void]$L.Add('- Provider: ' + (Get-Given 'Provider'))
  [void]$L.Add('- Marker: ' + (ConvertTo-MarkerAscii $o.Marker))
  [void]$L.Add('- Config folder read: ' + (Get-Given 'ConfigDirRead'))
  [void]$L.Add('- Command folder read: ' + (Get-Given 'CommandDirRead'))
  [void]$L.Add('- Agent folder read: ' + (Get-Given 'AgentDirRead'))
  [void]$L.Add('- CLAUDE.md read: ' + $(if ($o.SentinelInRunOutput) { 'yes (text match: the sentinel line is in the run output)' } else { 'no (text match: the sentinel line is not in the run output)' }))
  [void]$L.Add('- MCP tool names seen: ' + $(if ($mcp.Count -gt 0) { ConvertTo-MarkerAscii ($mcp -join ', ') } else { $nr }) + ' (names of the form <server>_<tool>)')
  [void]$L.Add('- Tool names seen in hook payloads: ' + $(if (@($o.ToolNames).Count -gt 0) { ConvertTo-MarkerAscii (@($o.ToolNames) -join ', ') } else { $nr }))
  [void]$L.Add('- Sub-agent launched: ' + $launched)
  [void]$L.Add('- Sub-agent depth: ' + $depth)
  [void]$L.Add('')
  [void]$L.Add('## Points (each answered with what was observed; NOT-RUN where the log shows nothing)')
  [void]$L.Add('')
  foreach ($k in $Verdict.Points.Keys) {
    $pv = ConvertTo-MarkerAscii ([string]$Verdict.Points[$k])
    # record wording only: the point's value is unchanged; say what 'yes' does NOT mean when the marker is in no refusing hook
    if ($k -ceq 'sub-agent hook fires' -and $pv -ceq 'yes' -and -not $o.MarkerInRefusingHook) { $pv = 'yes (the child session produced hook lines; the marker is in none of its refusing hooks)' }
    [void]$L.Add('- ' + $k + ': ' + $pv)
  }
  [void]$L.Add('- deny-only refusal: NOT-RUN (no call in the capture is refused by deny in evaluate alone; the log cannot show it)')
  [void]$L.Add('')
  [void]$L.Add('## Limits')
  [void]$L.Add('')
  if (@($Verdict.Limits).Count -gt 0) { foreach ($x in $Verdict.Limits) { [void]$L.Add('- ' + $x) } } else { [void]$L.Add('- none') }
  if ($Verdict.Reason) {
    [void]$L.Add('')
    [void]$L.Add('## Reason (NOT ADMITTED)')
    [void]$L.Add('')
    [void]$L.Add('- ' + $Verdict.Reason)
  }
  [void]$L.Add('')
  [void]$L.Add('## Event types seen in the log')
  [void]$L.Add('')
  if (@($o.EventTypes).Count -gt 0) { foreach ($x in $o.EventTypes) { [void]$L.Add('- ' + (ConvertTo-MarkerAscii $x)) } } else { [void]$L.Add('- ' + $nr) }
  [void]$L.Add('')
  [void]$L.Add('## Run output line types seen')
  [void]$L.Add('')
  if (@($o.RunOutputTypes).Count -gt 0) { foreach ($x in $o.RunOutputTypes) { [void]$L.Add('- ' + (ConvertTo-MarkerAscii $x)) } } else { [void]$L.Add('- ' + $nr) }
  return (($L.ToArray() -join "`n") + "`n")
}

if ($MyInvocation.InvocationName -eq '.') { return }

# ---- script body: runs only when invoked
$ErrorActionPreference = 'Stop'
$kitRoot = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
$today = Get-Date
$recordPath = $Out
try {
  if ([string]::IsNullOrWhiteSpace($Marker)) { throw 'no -Marker given' }
  $logRows = Read-MarkerLog $Log
  $runRows = Read-MarkerRunOutput $RunOutput
  # a log left by an earlier attempt must never be paired with a new run output (seen 2026-12-23)
  if (-not (Test-MarkerSameRun -LogRows $logRows -RunRows $runRows)) { throw 'the log and the run output are from different runs (no session id of the run output is in the log); nothing written' }
  $obs = Get-MarkerObservation -LogRows $logRows -RunRows $runRows -Marker $Marker
  if ([string]::IsNullOrWhiteSpace($recordPath)) { $recordPath = Join-Path $kitRoot ('docs\measurements\opencode-' + $today.ToString('yyyyMMdd') + '.md') }
  # never silently destroy an earlier record: stop, nothing written, unless -Force
  if ((Test-Path -LiteralPath $recordPath) -and -not $Force) { throw "a record already exists at $recordPath (nothing written; pass -Force to replace it, or -Out for another path)" }
} catch {
  # one line, non-zero exit, no record written
  Write-Host ("check-marker: " + ($_.Exception.Message -replace '\s+', ' '))
  exit 2
}
# A NOT ADMITTED verdict is a complete result: the record is written and the exit is 0.
$v = Get-MarkerVerdict -Observation $obs -Provider $Provider -ConfigDirRead $ConfigDirRead
Write-Host ("Verdict: " + $v.Verdict)
foreach ($k in $v.Points.Keys) { Write-Host ("  " + $k + ": " + $v.Points[$k]) }
try {
  $given = @{ OpenCodeVersion = $OpenCodeVersion; Model = $Model; Provider = $Provider; ConfigDirRead = $ConfigDirRead; CommandDirRead = $CommandDirRead; AgentDirRead = $AgentDirRead }
  $machine = Get-MarkerMachine (Join-Path $kitRoot 'docs\SOURCES.md')
  $text = Format-MarkerRecord -Observation $obs -Verdict $v -Machine $machine -Given $given -Date $today.ToString('yyyy-MM-dd')
  $parent = Split-Path -Parent ([System.IO.Path]::GetFullPath($recordPath))
  if ($parent -and -not (Test-Path -LiteralPath $parent)) { [void][System.IO.Directory]::CreateDirectory($parent) }
  [System.IO.File]::WriteAllText([System.IO.Path]::GetFullPath($recordPath), $text, (New-Object System.Text.UTF8Encoding($false)))
} catch {
  Write-Host ("check-marker: could not write the record: " + ($_.Exception.Message -replace '\s+', ' '))
  exit 2
}
Write-Host ("record: " + $recordPath)
exit 0
