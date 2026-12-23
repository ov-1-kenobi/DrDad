<#
.SYNOPSIS
  Generates OpenCode's command and agent files FROM the Claude-side single source (S82, T82.2; R69 (a)).
.DESCRIPTION
  Reads <Source>\global\commands\*.md and <Source>\global\agents\*.md and writes
    <OutDir>\commands\<name>.md   and   <OutDir>\agents\<name>.md
  (contract C15 (b), (l): the folder names are the same at user level and, under .opencode\, at project level).
  OutDir has NO default and is never the real profile unless the caller names it. UTF-8 without BOM, LF, ASCII.
  Field names come ONLY from contract C15; a source field with no measured OpenCode field is not written and one
  line names it. A source tool with no row in the tool table stops the run, naming the file and the tool.
  -Mode selects the install mode that R58's model pin is read for (Cloud | Local | Hybrid; install.ps1's default is Cloud).
  The logic lives in functions; dot-sourcing this file defines them and runs nothing.
  No suite case runs OpenCode or a model.
#>
[CmdletBinding()]
param(
  [string]$Source,
  [string]$OutDir,
  [ValidateSet('Cloud', 'Local', 'Hybrid')][string]$Mode = 'Cloud'
)

# ONE tool-name table (C15 (n): the names OpenCode offered; C15 (c): MCP tools appear as <server>_<tool>).
# T82.3 extends this same table to body text. A source tool not here is NOT guessed: the run fails.
$script:OpenCodeToolTable = [ordered]@{
  'Read'  = 'read'    # C15 (n)
  'Write' = 'write'   # C15 (n)
  'Edit'  = 'edit'    # C15 (n)
  'Grep'  = 'grep'    # C15 (n)
  'Glob'  = 'glob'    # C15 (n)
  'Bash'  = 'shell'   # C15 (n): the shell tool is named shell
}

# Claude-side tool name -> OpenCode tool name. Throws naming the file and the tool when there is no row.
function ConvertTo-OpenCodeToolName([string]$Tool, [string]$File) {
  $t = $Tool.Trim()
  if ($script:OpenCodeToolTable.Contains($t)) { return [string]$script:OpenCodeToolTable[$t] }
  if ($t -match '^mcp__local-tools__([A-Za-z0-9_]+)$') { return "local-tools_$($Matches[1])" }   # C15 (c), (n)
  throw "opencode-gen: $File names the tool '$t', which has no row in the tool table (C15 (n)); add a measured name, never a guessed one"
}

# Splits a source file into its frontmatter fields (ordered, name -> value text) and its body text.
function Read-OpenCodeSource([string]$Path) {
  $raw = [System.IO.File]::ReadAllText($Path, (New-Object System.Text.UTF8Encoding($false)))
  $lines = @($raw -replace "`r`n", "`n" -split "`n")
  if ($lines.Count -lt 2 -or $lines[0].TrimEnd() -ne '---') { throw "opencode-gen: $Path has no frontmatter (first line is not ---)" }
  $close = -1
  for ($i = 1; $i -lt $lines.Count; $i++) { if ($lines[$i].TrimEnd() -eq '---') { $close = $i; break } }
  if ($close -lt 0) { throw "opencode-gen: $Path has no closing --- of the frontmatter" }
  $fields = [ordered]@{}
  for ($i = 1; $i -lt $close; $i++) {
    if ($lines[$i] -match '^([A-Za-z_][A-Za-z0-9_-]*):\s*(.*)$') { $fields[$Matches[1]] = $Matches[2].TrimEnd() }
  }
  $body = ''
  if ($close + 1 -lt $lines.Count) { $body = (@($lines[($close + 1)..($lines.Count - 1)]) -join "`n") }
  [pscustomobject]@{ Fields = $fields; Body = $body }
}

# R58's pin for one agent, for the mode asked. Returns Line ('model: ollama/<tag>' or '') and Reason (why none).
# R58 (DESIGN): Cloud and Hybrid pin a CLOUD id (a claude-* id, not an Ollama tag); Local gets NO pin.
# A line is written only when the table's pin is the name of a local models entry (an Ollama tag), in the form
# C15 (m) measured: ollama/<name>:latest.
function Get-OpenCodeModelPin([string]$Agent, [string]$Mode, $Plan, $Manifest) {
  if ($Mode -eq 'Local') { return [pscustomobject]@{ Line = ''; Reason = 'R58 writes no pin under Local' } }
  if ($null -eq $Plan -or -not $Plan.Pins.Contains($Agent)) { return [pscustomobject]@{ Line = ''; Reason = 'the agentModels table has no entry for it' } }
  $pin = [string]$Plan.Pins[$Agent]
  $local = @($Manifest.models | Where-Object { $_.name -eq $pin })
  if ($local.Count -gt 0) { return [pscustomobject]@{ Line = "model: ollama/$($local[0].name):latest"; Reason = '' } }
  [pscustomobject]@{ Line = ''; Reason = "R58 yields the cloud id $pin under $Mode, not a local Ollama tag" }
}

# The whole 'description: ...' frontmatter line. Plain when the text is a safe YAML plain scalar; otherwise a
# double-quoted scalar (\ -> \\, " -> \"). The quoted-scalar form is the one C15 (m) measured, on 'action: "*"';
# a quoted DESCRIPTION itself is a stated extension of that measurement (listed in the T82.8 boundary).
# Needs quoting: ': ', ' #', leading/trailing whitespace, or a first character that is a YAML indicator
# ("  '  [  ]  {  }  >  |  *  &  !  %  @  `  #, or '-' / '?' followed by a space).
function Format-OpenCodeDescription([string]$Text) {
  $needs = $Text.Contains(': ') -or $Text.Contains(' #') -or ($Text -ne $Text.Trim()) -or
    ($Text -match '^["''\[\]{}>|*&!%@`#]') -or ($Text -match '^[-?] ')
  if (-not $needs) { return "description: $Text" }
  'description: "' + $Text.Replace('\', '\\').Replace('"', '\"') + '"'
}

function New-OpenCodeNote([string]$SourceRel) {
  "NOTE: generated by opencode-gen.ps1 from $SourceRel - do not edit this file; edit the source and regenerate."
}

# Builds one OpenCode command file. Returns Text and Notes (one line per source field not written).
function ConvertTo-OpenCodeCommand([string]$Path, [string]$SourceRel) {
  $src = Read-OpenCodeSource $Path
  if (-not $src.Fields.Contains('description')) { throw "opencode-gen: $SourceRel has no description:" }
  $notes = @()
  foreach ($k in $src.Fields.Keys) {
    if ($k -ne 'description') { $notes += "$SourceRel : field '$k' not written (no measured OpenCode field, C15 (i) 5)" }
  }
  # $ARGUMENTS, $1, $2 are OpenCode's own placeholders (C15 (l) worked example), so the Claude-side
  # $ARGUMENTS is kept as it is: the mapping is the IDENTITY.
  $text = "---`n$(Format-OpenCodeDescription $src.Fields['description'])`n---`n" + (New-OpenCodeNote $SourceRel) + "`n`n" + $src.Body
  [pscustomobject]@{ Text = $text; Notes = $notes }
}

# Builds one OpenCode agent file (C15 (b), (m)). $Pin is Get-OpenCodeModelPin's result or $null.
function ConvertTo-OpenCodeAgent([string]$Path, [string]$SourceRel, $Pin) {
  $src = Read-OpenCodeSource $Path
  if (-not $src.Fields.Contains('description')) { throw "opencode-gen: $SourceRel has no description:" }
  $notes = @()
  foreach ($k in $src.Fields.Keys) {
    if ($k -notin @('description', 'tools')) {
      $notes += "$SourceRel : field '$k' not written" + $(if ($k -eq 'name') { ' (the file name is the agent name, C15 (b), (d))' } else { ' (no measured OpenCode field)' })
    }
  }
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append("---`n")
  [void]$sb.Append((Format-OpenCodeDescription $src.Fields['description']) + "`n")
  [void]$sb.Append("mode: subagent`n")
  if ($Pin -and $Pin.Line) { [void]$sb.Append("$($Pin.Line)`n") }
  [void]$sb.Append("permissions:`n")
  [void]$sb.Append("  - action: `"*`"`n    resource: `"*`"`n    effect: deny`n")
  if ($src.Fields.Contains('tools')) {
    foreach ($t in @($src.Fields['tools'] -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })) {
      $n = ConvertTo-OpenCodeToolName $t $SourceRel
      [void]$sb.Append("  - action: $n`n    resource: `"*`"`n    effect: allow`n")
    }
  }
  [void]$sb.Append("---`n")
  [void]$sb.Append((New-OpenCodeNote $SourceRel) + "`n`n" + $src.Body)
  [pscustomobject]@{ Text = $sb.ToString(); Notes = $notes }
}

# Generates every file into $OutDir. Returns Written (paths), Notes (not-written fields and model lines).
function Invoke-OpenCodeGen([string]$Source, [string]$OutDir, [string]$Mode = 'Cloud') {
  if (-not $OutDir) { throw 'opencode-gen: -OutDir is required (no default: it is never the real profile unless named)' }
  $enc = New-Object System.Text.UTF8Encoding($false)
  $written = @(); $notes = @()
  $manifestPath = Join-Path $Source 'models.json'
  $plan = $null; $manifest = $null
  $lib = Join-Path $Source 'install-mode.ps1'
  if ((Test-Path -LiteralPath $manifestPath) -and (Test-Path -LiteralPath $lib)) {
    . $lib
    $plan = Get-AgentModelPlan $manifestPath (Join-Path $Source 'global\agents')
    $manifest = Get-Content -LiteralPath $manifestPath -Raw -Encoding UTF8 | ConvertFrom-Json
  }
  # Two phases: convert EVERYTHING first (a bad source or tool throws here, before any file is written), then write.
  # A failed run therefore never leaves a half-written set that looks complete.
  $pending = @()
  foreach ($kind in @('commands', 'agents')) {
    $dir = Join-Path $Source "global\$kind"
    $dest = Join-Path $OutDir $kind
    foreach ($f in @(Get-ChildItem -LiteralPath $dir -Filter '*.md' -File | Sort-Object Name)) {
      $rel = "global\$kind\$($f.Name)"
      if ($kind -eq 'commands') { $r = ConvertTo-OpenCodeCommand $f.FullName $rel }
      else {
        $pin = Get-OpenCodeModelPin $f.BaseName $Mode $plan $manifest
        if (-not $pin.Line) { $notes += "$rel : no model: line ($($pin.Reason))" }
        $r = ConvertTo-OpenCodeAgent $f.FullName $rel $pin
      }
      $notes += $r.Notes
      $pending += [pscustomobject]@{ Dest = $dest; Out = (Join-Path $dest $f.Name); Text = $r.Text }
    }
  }
  foreach ($p in $pending) {
    [void][System.IO.Directory]::CreateDirectory($p.Dest)
    [System.IO.File]::WriteAllText($p.Out, $p.Text, $enc)
    $written += $p.Out
  }
  [pscustomobject]@{ Written = $written; Notes = $notes }
}

if ($MyInvocation.InvocationName -eq '.') { return }

if (-not $Source) { $Source = Split-Path -Parent $MyInvocation.MyCommand.Path }
try {
  $res = Invoke-OpenCodeGen $Source $OutDir $Mode
} catch {
  Write-Host $_.Exception.Message -ForegroundColor Red
  exit 2
}
foreach ($n in $res.Notes) { Write-Host $n }
Write-Host "opencode-gen: wrote $($res.Written.Count) file(s) under $OutDir (mode $Mode)"
exit 0
