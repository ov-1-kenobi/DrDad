<#
.SYNOPSIS
  Reads the capture folder of the OpenCode probe, round 3 (S82 T82.4; contract C15 (c)) and writes the record.
.DESCRIPTION
  run-mcp-probe.cmd makes one "opencode run" per FORM of the local-tools command in opencode.json
  (absolute, dollar, env, percent) and leaves, per form, probe-log-M-<form>.jsonl (written by probe-log.js),
  run-output-M-<form>.jsonl, run-stderr-M-<form>.txt and opencode-json-<form>.txt (the file OpenCode was given).
  This script states, form by form, what those files show: the command as written, what OpenCode said about
  the MCP server, which local-tools tools the primary agent was offered, whether the asked call was made and
  how it ended. It gives no verdict; a form with no files reads NOT-RUN.
  -Out overrides the default record path docs/measurements/opencode-mcp-forms-<yyyymmdd>.md under the kit root.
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
  [string]$Out,
  [switch]$Force
)

# check-probe.ps1 has a param block of its own: dot-sourcing it resets the names it shares with this
# script, so this script's arguments are kept under other names first.
$script:McpArgs = @{ Capture = $Capture; Marker = $Marker; Model = $Model; Out = $Out; Force = [bool]$Force }
$script:McpInvokedAs = $MyInvocation.InvocationName
. (Join-Path $PSScriptRoot 'check-probe.ps1')

$script:McpForms = @(
  @{ Name = 'absolute'; Title = 'the real path of the installed local-tools.exe (the form C15 (c) measured)' }
  @{ Name = 'dollar';   Title = '${DAD_HOME}\local-tools\... (the form a project''s .mcp.json holds)' }
  @{ Name = 'env';      Title = '{env:DAD_HOME}\local-tools\...' }
  @{ Name = 'percent';  Title = '%DAD_HOME%\local-tools\...' }
)
$script:McpAskedTool = 'local-tools_list_datasheets'

# The command string of the opencode.json a form's run was given, JSON escapes undone.
function Get-McpCommandAsWritten([string]$Capture, [string]$Form) {
  $path = Join-Path $Capture "opencode-json-$Form.txt"
  if (-not (Test-Path -LiteralPath $path)) { return '' }
  $m = [regex]::Match([System.IO.File]::ReadAllText($path), '"command"\s*:\s*\[\s*"((?:[^"\\]|\\.)*)"\s*\]')
  if (-not $m.Success) { return '(no one-element command array found)' }
  return $m.Groups[1].Value.Replace('\\', '\')
}

# The text parts of OpenCode's own output, in order.
function Get-McpReplyTexts($Data) {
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

# What one form's files show, as a small object the record and the suite both read.
function Get-McpFormFacts([string]$Capture, [string]$Form, [string]$Marker) {
  $data = Get-ProbePhaseData $Capture "M-$Form"
  $side = Get-ProbeEventSide $data
  $events = @(Select-ProbeRows $data 'event' $side)

  $offered = @()
  foreach ($r in @(Select-ProbeRows $data 'context-hook' '')) {
    if ((Get-ProbeProp $r.Obj 'agent') -ne 'build') { continue }
    foreach ($n in @(Get-ProbeProp $r.Obj 'tools')) { if ([string]$n -like 'local-tools_*' -and $offered -notcontains [string]$n) { $offered += [string]$n } }
  }
  $contextSeen = @(Select-ProbeRows $data 'context-hook' '' | Where-Object { (Get-ProbeProp $_.Obj 'agent') -eq 'build' }).Count -gt 0

  $nameByCall = @{}
  foreach ($e in $events) {
    if ((Get-ProbeProp $e.Obj 'type') -eq 'session.tool.input.started' -and (Get-ProbeProp $e.Obj 'call')) { $nameByCall[[string](Get-ProbeProp $e.Obj 'call')] = [string](Get-ProbeProp $e.Obj 'name') }
  }
  $outcomes = @()
  foreach ($e in $events) {
    $type = [string](Get-ProbeProp $e.Obj 'type')
    if ($type -ne 'session.tool.success' -and $type -ne 'session.tool.failed') { continue }
    $call = [string](Get-ProbeProp $e.Obj 'call')
    $name = '(unknown tool)'
    if ($nameByCall.ContainsKey($call)) { $name = $nameByCall[$call] }
    $outcomes += [pscustomobject]@{ Tool = $name; Result = $type.Substring('session.tool.'.Length); Raw = $e.Raw }
  }
  $beforeTools = @(Select-ProbeRows $data 'execute.before' '' | ForEach-Object { [string](Get-ProbeProp $_.Obj 'tool') } | Select-Object -Unique)
  $asked = @($outcomes | Where-Object { $_.Tool -eq $script:McpAskedTool })
  $askedResult = 'none'
  if ($asked.Count -gt 0) { $askedResult = [string]$asked[0].Result }

  $texts = @(Get-McpReplyTexts $data)
  $all = ($texts -join "`n")
  $reply = 'neither'
  $ok = $all.Contains("MCP-OK-$Marker"); $no = $all.Contains("MCP-NO-TOOL-$Marker")
  if ($ok -and $no) { $reply = 'both' } elseif ($ok) { $reply = 'MCP-OK' } elseif ($no) { $reply = 'MCP-NO-TOOL' }

  return [pscustomobject]@{
    Form = $Form
    Capture = $Capture
    Data = $data
    Command = (Get-McpCommandAsWritten $Capture $Form)
    ContextSeen = $contextSeen
    Offered = @($offered | Sort-Object)
    BeforeTools = $beforeTools
    AskedCalled = ($beforeTools -contains $script:McpAskedTool)
    AskedResult = $askedResult
    Outcomes = $outcomes
    Reply = $reply
    LastText = [string]($texts | Select-Object -Last 1)
    McpCatalog = @(Select-ProbeRows $data 'catalog' '' | Where-Object { (Get-ProbeProp $_.Obj 'domain') -eq 'mcp' })
    McpEvents = @($events | Where-Object { ([string](Get-ProbeProp $_.Obj 'type')) -like 'mcp.*' -or (Get-ProbeProp $_.Obj 'type') -eq 'integration.updated' })
  }
}

function Get-McpAnswerLine($Facts) {
  if (-not $Facts.Data.Ran) { return "- ANSWER form $($Facts.Form): NOT-RUN" }
  $offered = 'not observed (no model request was logged)'
  if ($Facts.ContextSeen) { $offered = "$(Get-ProbeYesNo ($Facts.Offered.Count -gt 0)) ($($Facts.Offered.Count))" }
  return "- ANSWER form $($Facts.Form): local-tools tools offered to the primary: $offered; $($script:McpAskedTool) called: $(Get-ProbeYesNo $Facts.AskedCalled); its outcome: $($Facts.AskedResult); the reply: $($Facts.Reply)"
}

function Get-McpFormLines($Facts) {
  $lines = New-Object System.Collections.Generic.List[string]
  $d = $Facts.Data
  if ($Facts.Command) { $lines.Add("- command as written in opencode.json: $($Facts.Command)") }
  if (-not $d.Ran) { $lines.Add('- NOT-RUN (no files for this form in the capture folder)'); return $lines.ToArray() }
  $lines.Add("- run output: $($d.OutputLines) line(s); plugin log: $(@($d.Rows).Count) line(s)$(if ($d.Bad) { "; unparsable log lines: $($d.Bad)" })")
  if ($d.ErrLine) { $lines.Add("- first line of the run's stderr: $(Get-ProbeShort $d.ErrLine 300)") }
  elseif (Test-Path -LiteralPath (Join-Path $Facts.Capture "run-stderr-M-$($Facts.Form).txt")) { $lines.Add("- the run's stderr: empty") }
  $sides = @(Select-ProbeRows $d 'setup' '' | ForEach-Object { [string](Get-ProbeProp $_.Obj 'side') } | Select-Object -Unique)
  $lines.Add("- plugin loaded: $(if ($sides.Count) { $sides -join ', ' } else { 'no setup line' })")
  if ($Facts.McpCatalog.Count -eq 0) { $lines.Add('- ctx.mcp.list(): no catalog line') }
  $seen = @{}
  foreach ($c in $Facts.McpCatalog) {
    $text = "- ctx.mcp.list() ($(Get-ProbeProp $c.Obj 'when')): $(Get-ProbeProp $c.Obj 'list'); result: $(Get-ProbeShort (ConvertTo-Json (Get-ProbeProp $c.Obj 'result') -Depth 6 -Compress) 400)$(if (Get-ProbeProp $c.Obj 'error') { "; error: $(Get-ProbeShort ([string](Get-ProbeProp $c.Obj 'error')) 300)" })"
    if (-not $seen.ContainsKey($text)) { $seen[$text] = $true; $lines.Add($text) }
  }
  if ($Facts.McpEvents.Count -eq 0) { $lines.Add('- MCP events (mcp.*, integration.updated): none logged') }
  $seenEv = @{}
  foreach ($e in $Facts.McpEvents) {
    $text = "- event $(Get-ProbeProp $e.Obj 'type'): $(Get-ProbeShort (ConvertTo-Json (Get-ProbeProp $e.Obj 'data') -Depth 6 -Compress) 400)"
    if (-not $seenEv.ContainsKey($text)) { $seenEv[$text] = $true; $lines.Add($text) }
  }
  if (-not $Facts.ContextSeen) { $lines.Add('- tools offered to agent build: not observed (no context-hook line for it)') }
  else { $lines.Add("- local-tools tools offered to agent build: $($Facts.Offered.Count)$(if ($Facts.Offered.Count) { ' - ' + ($Facts.Offered -join ', ') })") }
  $lines.Add("- tools called (execute.before): $(if ($Facts.BeforeTools.Count) { $Facts.BeforeTools -join ', ' } else { 'none' })")
  foreach ($o in $Facts.Outcomes) { $lines.Add("- tool outcome: $($o.Tool): $($o.Result)") }
  if ($Facts.LastText) { $lines.Add("- last text of the run: $(Get-ProbeShort $Facts.LastText 300)") }
  $lines.Add((Get-McpAnswerLine $Facts))
  return $lines.ToArray()
}

function Format-McpProbeRecord([string]$Capture, [string]$Marker, [string]$Model) {
  $version = ''
  $vf = Join-Path $Capture 'opencode-version.txt'
  if (Test-Path -LiteralPath $vf) { $version = [string](@(([System.IO.File]::ReadAllText($vf)).Trim() -split '\s+') | Select-Object -Last 1) }
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append("# OpenCode probe, round 3 - the form of the local-tools command in opencode.json (S82 T82.4, contract C15 (c))`n`n")
  [void]$sb.Append("This record lists observations and gives no verdict. Each form is one headless run in the same scratch`n")
  [void]$sb.Append("project with a different opencode.json; a form with no files reads NOT-RUN. Written by`n")
  [void]$sb.Append("``harness-tests\opencode-probe\check-mcp-probe.ps1``.`n`n## Run`n`n")
  [void]$sb.Append("- Date: $(Get-Date -Format 'yyyy-MM-dd') (the day check-mcp-probe.ps1 wrote this record)`n")
  [void]$sb.Append("- OpenCode version: $(if ($version) { $version.Trim() } else { 'not captured' })`n")
  [void]$sb.Append("- Model: $Model`n- Marker: $Marker`n")
  [void]$sb.Append("- The asked call: $($script:McpAskedTool), once; the reply MCP-OK-<marker> after it, or MCP-NO-TOOL-<marker> with no such tool`n")
  $answers = New-Object System.Collections.Generic.List[string]
  foreach ($f in $script:McpForms) {
    $facts = Get-McpFormFacts $Capture $f.Name $Marker
    [void]$sb.Append("`n## Form $($f.Name) - $($f.Title)`n`n")
    foreach ($line in (Get-McpFormLines $facts)) { [void]$sb.Append($line + "`n") }
    $answers.Add((Get-McpAnswerLine $facts))
  }
  [void]$sb.Append("`n## The four forms side by side`n`n")
  foreach ($a in $answers) { [void]$sb.Append($a + "`n") }
  [void]$sb.Append("`n## Not measured here`n`n")
  [void]$sb.Append("- Any other form of the command (a relative path, a bare name found on PATH, a wrapper script).`n")
  [void]$sb.Append("- More than one element in the command array, and any other OpenCode version or operating system.`n")
  return (Protect-ProbeText $sb.ToString())
}

if ($script:McpInvokedAs -eq '.') { return }

try {
  $a = $script:McpArgs
  if (-not $a.Capture -or -not (Test-Path -LiteralPath $a.Capture)) { throw 'give -Capture <the capture folder of run-mcp-probe.cmd>' }
  if (-not $a.Marker) { throw 'give -Marker <marker>' }
  if (-not $a.Model) { throw 'give -Model <provider/model>' }
  $any = @($script:McpForms | Where-Object { (Get-ProbePhaseData $a.Capture "M-$($_.Name)").Ran }).Count
  if ($any -eq 0) { throw "the capture folder holds no probe-log-M-<form>.jsonl and no run-output-M-<form>.jsonl: $($a.Capture)" }
  $target = $a.Out
  if (-not $target) {
    $kit = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
    $target = Join-Path $kit ("docs\measurements\opencode-mcp-forms-{0}.md" -f (Get-Date -Format 'yyyyMMdd'))
  }
  if ((Test-Path -LiteralPath $target) -and -not $a.Force) { throw "the record exists already (give -Force to replace it): $target" }
  $text = Format-McpProbeRecord $a.Capture $a.Marker $a.Model
  $dir = Split-Path -Parent $target
  if ($dir -and -not (Test-Path -LiteralPath $dir)) { [void][System.IO.Directory]::CreateDirectory($dir) }
  [System.IO.File]::WriteAllText($target, ($text -replace "`r`n", "`n"), (New-Object System.Text.UTF8Encoding($false)))
  foreach ($line in @($text -split "`n" | Where-Object { $_ -like '- ANSWER form *' } | Select-Object -Unique)) { Write-Host $line }
  Write-Host "record: $target"
  exit 0
} catch {
  Write-Host "STOP: $($_.Exception.Message)"
  exit 2
}
