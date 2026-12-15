# spend-log.ps1 - append this session's CLOUD token counts to the raw spend journal (DESIGN C14, R38, S85).
#
#   spend-log.ps1 [-ProjectDir .] [-TranscriptPath <file>]
#
# Writes ONE raw `cloud` line per message.id not yet in <proj>\_tmp\spend\spend-raw.jsonl (C14 (b) key order,
# NO unit key: attribution is done later from the timestamps). The journal is SCRATCH: append-only, idempotent
# by msg, a missing file is an empty journal, nothing may depend on it surviving. COUNTS and NAMES only - no
# prompt, reply or tool text is ever read into a line. A project without a _tmp folder, a missing transcript or
# a non-Claude-Code transcript appends nothing, says why on one line and exits 0. Exit 2 only when -ProjectDir
# does not exist. The transcript is found as dad-run-summary.ps1 finds it (C4b/C4c); subagent messages live in
# <session-id>\subagents\agent-*.jsonl beside the session file (T85.1 measurement) and are read too.
[CmdletBinding()]
param(
  [string]$ProjectDir = ".",
  [string]$TranscriptPath
)
$ErrorActionPreference = "Stop"

if (-not (Test-Path -LiteralPath $ProjectDir -PathType Container)) {
  [Console]::Error.WriteLine("spend-log: -ProjectDir does not exist: $ProjectDir")
  exit 2
}
$pd = (Resolve-Path -LiteralPath $ProjectDir).ProviderPath
$inv = [Globalization.CultureInfo]::InvariantCulture
$sessionRel = ".claude\.dad-session.json"
$tmpDir = Join-Path $pd "_tmp"
$spendDir = Join-Path $tmpDir "spend"
$journal = Join-Path $spendDir "spend-raw.jsonl"

if (-not (Test-Path -LiteralPath $tmpDir -PathType Container)) {
  Write-Output "spend-log: no _tmp folder in $pd - nothing written"
  exit 0
}

# ---- transcript (as dad-run-summary.ps1 finds it) ----
$session = $null; $sessionNote = ""
$sessionPath = Join-Path $pd $sessionRel
if (Test-Path -LiteralPath $sessionPath) {
  try { $session = Get-Content -LiteralPath $sessionPath -Raw | ConvertFrom-Json }
  catch { $session = $null; $sessionNote = "unreadable" }
}
$tp = ""; $from = ""
if ($PSBoundParameters.ContainsKey('TranscriptPath') -and $TranscriptPath) { $tp = $TranscriptPath; $from = "-TranscriptPath" }
elseif ($session -and $session.transcript_path) { $tp = [string]$session.transcript_path; $from = $sessionRel }
if (-not $tp) {
  if ($session) { $why = "session pointer $sessionRel has no transcript_path" }
  elseif ($sessionNote) { $why = "session pointer $sessionRel unreadable" }
  else { $why = "no session pointer: $sessionRel absent - run under a Claude Code session with the Stop hook installed" }
  Write-Output "spend-log: not available ($why)"
  exit 0
}
if (-not (Test-Path -LiteralPath $tp -PathType Leaf)) {
  Write-Output "spend-log: not available (transcript path recorded but file missing: $from -> $tp)"
  exit 0
}

# ---- helpers ----
function Get-LocalModelNames {
  $names = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::OrdinalIgnoreCase)
  $mj = Join-Path $PSScriptRoot "models.json"
  if (Test-Path -LiteralPath $mj) {
    foreach ($m in [regex]::Matches([IO.File]::ReadAllText($mj), '"name"\s*:\s*"([^"]+)"')) { [void]$names.Add($m.Groups[1].Value) }
  }
  return ,$names
}
function ConvertTo-JsonText([string]$s) {
  $sb = New-Object System.Text.StringBuilder
  foreach ($c in $s.ToCharArray()) {
    if ($c -eq [char]'\') { [void]$sb.Append('\\') }
    elseif ($c -eq [char]'"') { [void]$sb.Append('\"') }
    elseif ([int]$c -lt 32 -or [int]$c -gt 126) { [void]$sb.Append('\u' + ([int]$c).ToString("x4")) }
    else { [void]$sb.Append($c) }
  }
  return $sb.ToString()
}
function Get-UtcSeconds($ts) {
  try {
    if ($ts -is [datetime]) { $d = $ts.ToUniversalTime() }
    else { $d = [DateTimeOffset]::Parse([string]$ts, $inv, [Globalization.DateTimeStyles]::AssumeUniversal).UtcDateTime }
  } catch { $d = (Get-Date).ToUniversalTime() }
  return $d.ToString("yyyy-MM-ddTHH:mm:ss", $inv) + "Z"
}

# ---- known ids: the journal, if any (a bad line is skipped, never rewritten) ----
$known = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
$existing = ""
if (Test-Path -LiteralPath $journal -PathType Leaf) {
  $existing = [System.IO.File]::ReadAllText($journal)
  foreach ($l in ($existing -split "`n")) {
    $t = $l.Trim()
    if (-not $t) { continue }
    try { $o = $t | ConvertFrom-Json } catch { continue }
    if ([string]$o.kind -eq "cloud" -and $o.msg) { [void]$known.Add([string]$o.msg) }
  }
}

# ---- the session file plus every subagent file beside it ----
$files = @($tp)
$subDir = Join-Path (Join-Path ([IO.Path]::GetDirectoryName($tp)) ([IO.Path]::GetFileNameWithoutExtension($tp))) "subagents"
if (Test-Path -LiteralPath $subDir -PathType Container) {
  foreach ($f in @(Get-ChildItem -LiteralPath $subDir -Filter "agent-*.jsonl" -File | Sort-Object Name)) { $files += $f.FullName }
}

$local = Get-LocalModelNames
$best = New-Object 'System.Collections.Specialized.OrderedDictionary'
$nonCc = 0; $ccSeen = 0; $noId = 0
foreach ($file in $files) {
  $sr = New-Object System.IO.StreamReader($file)
  try {
    while ($null -ne ($line = $sr.ReadLine())) {
      if ($line.IndexOf('"type":"assistant"', [StringComparison]::Ordinal) -lt 0) { continue }
      try { $o = $line | ConvertFrom-Json } catch { continue }
      if ([string]$o.type -ne "assistant" -or -not $o.message) { continue }
      if (-not $o.version -or -not $o.sessionId) { $nonCc++; continue }
      $ccSeen++
      $model = [string]$o.message.model
      if ($model -eq "<synthetic>" -or -not $model) { continue }
      if (-not ($model -like "claude-*" -or $model -like "*-cc" -or $local.Contains($model))) { continue }
      $u = $o.message.usage
      if (-not $u) { continue }
      $id = [string]$o.message.id
      if (-not $id) { $noId++; continue }
      $vals = @([long]$u.input_tokens, [long]$u.output_tokens, [long]$u.cache_read_input_tokens, [long]$u.cache_creation_input_tokens)
      if ($best.Contains($id)) {
        $p = $best[$id].V
        for ($i = 0; $i -lt 4; $i++) { if ($vals[$i] -gt $p[$i]) { $p[$i] = $vals[$i] } }
      } else {
        $agent = "main"
        if ($o.attributionAgent) { $agent = [string]$o.attributionAgent }
        elseif ($o.isSidechain -eq $true) { $agent = "unknown" }
        $best[$id] = [pscustomobject]@{ V = $vals; Ts = $o.timestamp; Session = [string]$o.sessionId; Model = $model; Agent = $agent }
      }
    }
  } finally { $sr.Close() }
}

if ($ccSeen -eq 0 -and $nonCc -gt 0) {
  Write-Output "spend-log: not available (transcript is not a Claude Code transcript: assistant entries carry no version/sessionId stamp)"
  exit 0
}

$new = @(); $already = 0
foreach ($id in $best.Keys) {
  if ($known.Contains($id)) { $already++; continue }
  $e = $best[$id]
  $new += ('{"v":1,"ts":"' + (Get-UtcSeconds $e.Ts) + '","kind":"cloud","session":"' + (ConvertTo-JsonText $e.Session) +
    '","msg":"' + (ConvertTo-JsonText $id) + '","model":"' + (ConvertTo-JsonText $e.Model) + '","agent":"' + (ConvertTo-JsonText $e.Agent) +
    '","in":' + $e.V[0].ToString($inv) + ',"out":' + $e.V[1].ToString($inv) + ',"cache_read":' + $e.V[2].ToString($inv) +
    ',"cache_create":' + $e.V[3].ToString($inv) + '}')
}
if ($new.Count -gt 0) {
  [void][System.IO.Directory]::CreateDirectory($spendDir)
  $prefix = ""
  if ($existing.Length -gt 0 -and -not $existing.EndsWith("`n")) { $prefix = "`n" }
  [System.IO.File]::AppendAllText($journal, $prefix + ($new -join "`n") + "`n", (New-Object System.Text.UTF8Encoding($false)))
}
Write-Output "spend-log: appended $($new.Count) cloud line(s) to _tmp\spend\spend-raw.jsonl ($already already in the journal, $noId without a message id skipped)"
exit 0
