# dad-guard-opencode.ps1 - the shim between the OpenCode plugin (opencode\dad-gates.js) and the kit's own
# guards (S82 T82.5; contract C15 (d), (e), (f), (g), (k)).
#
# Why this exists: OpenCode has no hook that takes a guard's exit code. A plugin hands a hook payload to a
# program and acts on the answer. The plugin is thin on purpose (R68 (d)): it passes what OpenCode gave it
# and does what this shim says. EVERY translation and every "ask the guard or not" decision lives HERE, so
# the guards stay one script each (R37 (a)) and are called UNCHANGED:
#
#   dad-loopguard.ps1   reads {session_id, cwd, tool_name, tool_input} and exits 2 to block (its own gate log line)
#   dad-guard.ps1       reads {session_id, cwd, stop_hook_active} and exits 2 to block (its own gate log line)
#
# Input: ONE JSON object on stdin, from the plugin.
#   {"op":"tool",  "payload":{"tool","sessionID","input"}, "session":<session.get result or null>, "ctxDirectory":"..."}
#       a tool call is about to run (the execute.before hook). The loop guard decides.
#   {"op":"event", "event":{"type","data":{"sessionID","parentID"}}, "session":..., "ctxDirectory":"..."}
#       a session event (session.created, session.execution.*). Only the end of a PRIMARY session's execution
#       asks the Stop guard.
# The working directory is in NO hook payload (C15 (g)): it is "session".location.directory (what
# ctx.session.get returned), else "ctxDirectory" (ctx.location.directory).
#
# Output: ONE JSON line on stdout.
#   {"decision":"allow"}
#   {"decision":"block","reason":"..."}     the loop guard blocked the call; the plugin throws the reason (C15 (f)); exit code 2
#   {"decision":"continue","text":"..."}    the Stop guard blocked at the end of a turn; the plugin prompts the session
#                                           with the text (C15 (k)) - OpenCode cannot refuse the end, only go on
#
# Turn end under OpenCode (the stated limits, TASKS "S82 turn-end gate under OpenCode"):
#   - the guard is asked ONLY at the end of a primary session's execution (no parentID) with no child session open;
#   - it prompts AT MOST ONCE per user-started execution: the end of the continuation it caused is not asked;
#   - a child session's end is never answered.
#
# Fails OPEN like the guards: any error, a missing guard, empty input -> {"decision":"allow"}, exit 0.
# KNOWN LIMIT: two shims at once on ONE session can both answer "continue" (state is read and written without a
# lock). The plugin asks with spawnSync, one question at a time, so it does not happen through the plugin.
# State: one small key=value file per session in DAD_OPENCODE_STATE (default %TEMP%\dad-opencode).

# CmdletBinding so a MISTYPED parameter is an ERROR (see dad-guard-copilot.ps1).
[CmdletBinding()]
param([switch]$Check)
$ErrorActionPreference = "Stop"

$guardPath = Join-Path $PSScriptRoot "dad-guard.ps1"
$loopPath  = Join-Path $PSScriptRoot "dad-loopguard.ps1"

# -Check: would the Stop guard block right now? (passthrough, like the Copilot adapter)
if ($Check) {
  & powershell -NoProfile -ExecutionPolicy Bypass -File $guardPath -Check
  exit $LASTEXITCODE
}

# The ONE place a guard's exit code becomes a verdict. dad-guard.ps1 and dad-loopguard.ps1 both exit 2 to block.
function Get-Verdict([int]$code) {
  if ($code -eq 2) { return "block" } else { return "allow" }
}

# ASCII-only JSON text: the plugin reads stdout as UTF-8 and the guards read stdin in the console code page,
# so a non-ASCII character travels as a \u escape both ways.
function ConvertTo-AsciiJson($obj) {
  $t = ConvertTo-Json -InputObject $obj -Compress -Depth 20
  return [regex]::Replace($t, '[^\x00-\x7e]', { param($m) ('\u{0:x4}' -f [int][char]$m.Value) })
}

function Emit([string]$decision, [string]$text = "") {
  $o = [ordered]@{ decision = $decision }
  if ($text) { if ($decision -eq "continue") { $o["text"] = $text } else { $o["reason"] = $text } }
  [Console]::Out.Write((ConvertTo-AsciiJson $o) + "`n")
}

# Run a guard script with $stdinText on its stdin; returns @{ Code; Out; Err }. No temp file, no cmd.exe.
function Invoke-Guard([string]$script, [string]$stdinText) {
  $exe = Join-Path $PSHOME "powershell.exe"
  if (-not (Test-Path -LiteralPath $exe)) { $exe = "powershell.exe" }
  $psi = New-Object System.Diagnostics.ProcessStartInfo
  $psi.FileName = $exe
  $psi.Arguments = "-NoProfile -ExecutionPolicy Bypass -File `"$script`""
  $psi.UseShellExecute = $false
  $psi.CreateNoWindow = $true
  $psi.RedirectStandardInput = $true
  $psi.RedirectStandardOutput = $true
  $psi.RedirectStandardError = $true
  # In a console whose input code page is UTF-8 (65001) Windows PowerShell opens the child's stdin with a
  # byte-order mark, which lands in FRONT of the payload and the guard cannot parse it - it would then judge
  # the wrong folder or nothing at all. The same code page without the mark; the console is not changed.
  try { if ([Console]::InputEncoding.CodePage -eq 65001 -and [Console]::InputEncoding.GetPreamble().Length -gt 0) { [Console]::InputEncoding = New-Object System.Text.UTF8Encoding($false) } } catch { }
  $p = [System.Diagnostics.Process]::Start($psi)
  $outTask = $p.StandardOutput.ReadToEndAsync()
  $errTask = $p.StandardError.ReadToEndAsync()
  $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($stdinText)
  $p.StandardInput.BaseStream.Write($bytes, 0, $bytes.Length)
  $p.StandardInput.Close()
  if (-not $p.WaitForExit(120000)) { try { $p.Kill() } catch { } ; return @{ Code = 0; Out = ""; Err = "" } }
  return @{ Code = $p.ExitCode; Out = $outTask.Result; Err = $errTask.Result }
}

# --- per-session state -----------------------------------------------------------------------------
$stateDir = $env:DAD_OPENCODE_STATE
if (-not $stateDir) { $stateDir = Join-Path $env:TEMP "dad-opencode" }

function Get-StatePath([string]$sid) {
  $safe = ($sid -replace '[^A-Za-z0-9_.-]', '_')
  if ($safe.Length -gt 64) { $safe = $safe.Substring(0, 64) }
  return (Join-Path $stateDir "$safe.state")
}
function Read-StateFile([string]$path) {
  $s = @{ parent = ""; running = "0"; launches = "0"; awaiting = "0" }
  if ([System.IO.File]::Exists($path)) {
    foreach ($ln in [System.IO.File]::ReadAllLines($path)) {
      $i = $ln.IndexOf('=')
      if ($i -gt 0) { $s[$ln.Substring(0, $i)] = $ln.Substring($i + 1) }
    }
  }
  return $s
}
function Get-State([string]$sid) { return (Read-StateFile (Get-StatePath $sid)) }
function Set-State([string]$sid, $s) {
  if (-not [System.IO.Directory]::Exists($stateDir)) { [System.IO.Directory]::CreateDirectory($stateDir) | Out-Null }
  $text = (($s.Keys | Sort-Object | ForEach-Object { "$_=$($s[$_])" }) -join "`n") + "`n"
  [System.IO.File]::WriteAllText((Get-StatePath $sid), $text, (New-Object System.Text.UTF8Encoding($false)))
}

# The parent of a session, or "" for a PRIMARY one: what session.created said (data.parentID), else what
# ctx.session.get returned (parentID) - both measured (C15 (d), (k)).
function Get-ParentId($st, $session) {
  if ($st.parent) { return [string]$st.parent }
  if ($session -and $session.parentID) { return [string]$session.parentID }
  return ""
}

# How many launches or child sessions of $sid are still open.
function Get-OpenCount([string]$sid, $st) {
  $n = [int]$st.launches
  if ([System.IO.Directory]::Exists($stateDir)) {
    # A child state file not written for 24 hours is left over from a crashed run (the 24 hours is a CHOICE,
    # not a measurement) and does not hold the primary open.
    $stale = [DateTime]::UtcNow.AddHours(-24)
    foreach ($f in [System.IO.Directory]::GetFiles($stateDir, "*.state")) {
      if ([System.IO.File]::GetLastWriteTimeUtc($f) -lt $stale) { continue }
      $c = Read-StateFile $f
      if ($c.parent -eq $sid -and $c.running -eq "1") { $n++ }
    }
  }
  return $n
}

# The working directory: not in any hook payload (C15 (g)).
function Get-Directory($req) {
  $d = ""
  if ($req.session -and $req.session.location -and $req.session.location.directory) { $d = [string]$req.session.location.directory }
  if (-not $d -and $req.ctxDirectory) { $d = [string]$req.ctxDirectory }
  return $d
}

# --- the two operations ----------------------------------------------------------------------------
function Invoke-ToolOp($req) {
  $sid  = [string]$req.payload.sessionID
  $tool = [string]$req.payload.tool
  if (-not $tool) { Emit "allow"; return }
  $in = $req.payload.input
  if ($null -eq $in) { $in = @{} }
  elseif ($in -isnot [System.Management.Automation.PSCustomObject]) { $in = @{ value = $in } }
  $dir = Get-Directory $req
  $pl = [ordered]@{ session_id = $sid }
  if ($dir) { $pl["cwd"] = $dir }
  $pl["tool_name"] = $tool
  $pl["tool_input"] = $in      # LAST: the loop guard reads everything after "tool_input" as the call's signature
  $r = Invoke-Guard $loopPath (ConvertTo-AsciiJson $pl)
  if ((Get-Verdict $r.Code) -eq "block") {
    $reason = ([string]$r.Err).Trim()
    if (-not $reason) { $reason = "dad-loopguard blocked this call." }
    Emit "block" $reason
    exit 2
  }
  if ($tool -eq "subagent" -and $sid) {
    # a launch is open until its child session is created (the first end of the primary can arrive before that).
    # Counted only AFTER the loop guard let the call through: a blocked launch never gets a child.
    $st = Get-State $sid
    $st.launches = [string]([int]$st.launches + 1)
    Set-State $sid $st
  }
  Emit "allow"
}

function Invoke-EventOp($req) {
  $type = [string]$req.event.type
  $sid  = [string]$req.event.data.sessionID
  if (-not $type -or -not $sid) { Emit "allow"; return }
  $st = Get-State $sid

  if ($type -eq "session.created") {
    $parent = [string]$req.event.data.parentID
    if ($parent) {
      $st.parent = $parent
      $st.running = "1"          # a child counts as open from its creation
      $ps = Get-State $parent
      if ([int]$ps.launches -gt 0) { $ps.launches = [string]([int]$ps.launches - 1); Set-State $parent $ps }
    }
    Set-State $sid $st
    Emit "allow"; return
  }
  if ($type -eq "session.execution.started") {
    $st.running = "1"
    # a new execution of a PRIMARY starts with no launch pending: a launch that never got a child (refused,
    # failed) costs at most the end of the execution it was made in
    if (-not (Get-ParentId $st $null)) { $st.launches = "0" }
    Set-State $sid $st
    Emit "allow"; return
  }
  if ($type -notlike "session.execution.*") { Emit "allow"; return }

  # some end of an execution
  $st.running = "0"
  # a continuation that did not succeed ends the "asked once" state of a primary: the next end is asked again
  if ($type -ne "session.execution.succeeded" -and -not (Get-ParentId $st $req.session)) { $st.awaiting = "0" }
  Set-State $sid $st
  if ($type -ne "session.execution.succeeded") { Emit "allow"; return }
  if (Get-ParentId $st $req.session) { Emit "allow"; return }          # a child session's end is never answered
  if ((Get-OpenCount $sid $st) -gt 0) { Emit "allow"; return }        # a child is still open: not the end of the turn
  if ($st.awaiting -eq "1") {                                          # the end of the continuation WE caused: not again
    $st.awaiting = "0"
    Set-State $sid $st
    Emit "allow"; return
  }
  $dir = Get-Directory $req
  if (-not $dir) { Emit "allow"; return }
  $pl = [ordered]@{ session_id = $sid; cwd = $dir; stop_hook_active = $false }
  $r = Invoke-Guard $guardPath (ConvertTo-AsciiJson $pl)
  if ((Get-Verdict $r.Code) -ne "block") { Emit "allow"; return }
  $reason = ""
  try { $j = ([string]$r.Out).Trim() | ConvertFrom-Json; if ($j.decision -eq "block") { $reason = [string]$j.reason } } catch { }
  if (-not $reason) { $reason = ([string]$r.Err).Trim() }
  if (-not $reason) { $reason = "dad-guard blocked this stop (see dad-guard.cmd -Check)." }
  $st.awaiting = "1"
  Set-State $sid $st
  Emit "continue" $reason
}

# --- main: fail OPEN -------------------------------------------------------------------------------
try {
  $raw = ""
  try { $raw = [Console]::In.ReadToEnd() } catch { }
  if (-not $raw -or -not $raw.Trim()) { Emit "allow"; exit 0 }
  # A request is one JSON object. A sender in a UTF-8 console can put a byte-order mark in front of it, and
  # this console decodes that as other characters, so cut whatever stands before the first brace: a request
  # that cannot be parsed is answered 'allow', which made every gate silent (seen 2026-12-23, T82.10).
  $brace = $raw.IndexOf('{')
  if ($brace -gt 0) { $raw = $raw.Substring($brace) }
  $req = $raw | ConvertFrom-Json
  if ($req.op -eq "tool") { Invoke-ToolOp $req }
  elseif ($req.op -eq "event") { Invoke-EventOp $req }
  else { Emit "allow" }
} catch {
  Emit "allow"
}
exit 0
