<#
.SYNOPSIS
  Reads the OpenCode marker log and run output (S80, R68) into one observation set.
.DESCRIPTION
  T80.3: the parser and the observation set. The verdict is T80.4 and the record writer is T80.5 (not built yet);
  -OpenCodeVersion, -Model, -Provider and -Out are accepted for them and unused here.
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
param(
  [string]$Log,
  [string]$RunOutput,
  [string]$Marker,
  [string]$OpenCodeVersion,
  [string]$Model,
  [string]$Provider,
  [string]$Out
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
      $child = [string](Get-MarkerProp $d 'sessionID'); $primary = [string]$parent
      $childAgent = [string](Get-MarkerProp $d 'agent')
      break
    }
  }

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
    $tool = if ($kind -eq 'evaluate') { [string](Get-MarkerProp $p 'action') } else { [string](Get-MarkerProp $p 'tool') }
    if ($tool) { $toolNames[$tool] = $true }
    $callId = if ($kind -eq 'evaluate') { [string](Get-MarkerProp (Get-MarkerProp $p 'source') 'id') } else { [string](Get-MarkerProp $p 'id') }
    $isChild = ($child -and $sid -eq $child)
    if ($hasMarker) {
      if ($isChild) {
        [void]$hookSightings.Add([pscustomobject]@{ Kind = $kind; Line = $r.Line; Tool = $tool; CallId = $callId; Refusing = ($script:MarkerRefusingHooks -contains $kind) })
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
  }
}

if ($MyInvocation.InvocationName -eq '.') { return }

# ---- script body: runs only when invoked
$ErrorActionPreference = 'Stop'
try {
  if ([string]::IsNullOrWhiteSpace($Marker)) { throw 'no -Marker given' }
  $logRows = Read-MarkerLog $Log
  $runRows = Read-MarkerRunOutput $RunOutput
  $obs = Get-MarkerObservation -LogRows $logRows -RunRows $runRows -Marker $Marker
} catch {
  # one line, non-zero exit, no record written
  Write-Host ("check-marker: " + ($_.Exception.Message -replace '\s+', ' '))
  exit 2
}
# T80.4 adds the verdict and T80.5 the record (-Out); until then the observation set is printed.
$obs | ConvertTo-Json -Depth 6
exit 0
