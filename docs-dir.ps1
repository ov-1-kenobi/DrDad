# docs-dir.ps1 - shared helper (dot-source it): Resolve-DocsDir <projectDir> [-Quiet]  (Story S19)
# Returns the docs folder the kit scripts should read. A LOCALTOOLS_DOCS_DIR override in <proj>\.mcp.json is
# honoured ONLY when it is a real directory holding DESIGN.md, TEDD.md or STORIES.md; otherwise <proj>\docs is
# returned and (unless -Quiet) ONE WARN line is printed. It never creates a directory.
# 0.60.0: a RELATIVE override (new projects write "docs") is resolved against the project root, never the
# caller's current directory. Also home of the portable .mcp.json 'command' form, shared by new-project,
# upgrade-project and dad-doctor so the three cannot drift.
# (A function, not a variable: a variable assigned here and read in another file resolves to $null
# without any error if the dot-source is ever dropped - the kit's own static check refuses that shape.)
function Get-DadPortableExe { return '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe' }
# OpenCode's own substitution form (T82.4; record docs\measurements\opencode-mcp-forms-20261223.md, C15 (c)): v2.6.7
# does NOT expand ${DAD_HOME} (no tool offered, no error) but starts local-tools from {env:DAD_HOME}\... and from an
# absolute path. Same tail as Get-DadPortableExe; .mcp.json keeps the ${DAD_HOME} form.
function Get-DadOpenCodeExe { return '{env:DAD_HOME}' + (Get-DadPortableExe).Substring('${DAD_HOME}'.Length) }
# T82.4 (R69 (c), C15 (c)): the project's OpenCode MCP entry, written ONLY under -OpenCode by new-project and
# upgrade-project. The entry comes from templates\_common\opencode.json (dev-path placeholder, like the .mcp.json
# template) and its command is rewritten to a form with no machine path, because the file is committed.
function Set-DadJsonProp($Obj, [string]$Name, $Value) { Add-Member -InputObject $Obj -NotePropertyName $Name -NotePropertyValue $Value -Force }
function Get-DadOpenCodeRoot([string]$TemplatePath) {
  $t = Get-Content -LiteralPath $TemplatePath -Raw | ConvertFrom-Json
  $t.mcp.servers.'local-tools'.command = @(Get-DadOpenCodeExe)
  return $t
}
# Merge the local-tools entry into an EXISTING opencode.json object: add what is missing, refresh only the
# command, keep every other key. Returns $true when $Root changed, $false when it already had the entry.
function Merge-DadOpenCodeEntry($Root, $Tpl) {
  $entry = $Tpl.mcp.servers.'local-tools'
  $changed = $false
  if ($Root -isnot [System.Management.Automation.PSCustomObject]) { throw "opencode.json is not a JSON object" }
  if ($Root.PSObject.Properties.Name -notcontains 'mcp') { Set-DadJsonProp $Root 'mcp' ([pscustomobject]@{}); $changed = $true }
  if ($Root.mcp -isnot [System.Management.Automation.PSCustomObject]) { throw "opencode.json: 'mcp' is not an object" }
  if ($Root.mcp.PSObject.Properties.Name -notcontains 'servers') { Set-DadJsonProp $Root.mcp 'servers' ([pscustomobject]@{}); $changed = $true }
  if ($Root.mcp.servers -isnot [System.Management.Automation.PSCustomObject]) { throw "opencode.json: 'mcp.servers' is not an object" }
  $s = $Root.mcp.servers
  if ($s.PSObject.Properties.Name -notcontains 'local-tools') { Set-DadJsonProp $s 'local-tools' $entry; return $true }
  $cur = $s.'local-tools'
  if ($cur -isnot [System.Management.Automation.PSCustomObject]) { throw "opencode.json: 'local-tools' is not an object" }
  # Refresh rule: a one-element array, or a string naming local-tools.exe, becomes the measured one-element form.
  # A command array of MORE than one element holds the user's own arguments: left as it is, said in one line.
  $curCmd = @($cur.command)
  $isStr = ($cur.command -is [string])
  if ($curCmd.Count -gt 1) {
    Write-Host "  opencode.json: local-tools.command has $($curCmd.Count) elements (your own arguments) - left as it is" -ForegroundColor Yellow
  } elseif ($curCmd.Count -eq 0 -or ($curCmd.Count -eq 1 -and ($null -eq $curCmd[0] -or ([string]$curCmd[0]).Trim().ToLower().EndsWith('local-tools.exe')))) {
    # (QA T82.4 round 2: the name test now applies to an array element too, and a string with arguments after the exe is no longer cut to the bare exe)
    if ($curCmd.Count -ne 1 -or $isStr -or $curCmd[0] -ne $entry.command[0]) { Set-DadJsonProp $cur 'command' @($entry.command[0]); $changed = $true }
  } else {
    Write-Host "  opencode.json: local-tools.command is '$($curCmd[0])', which does not name local-tools.exe - left as it is" -ForegroundColor Yellow
  }
  return $changed
}
# Expand ${DAD_HOME} the way Claude Code will, for scripts that need the real path. "" when it cannot.
function Expand-DadHome([string]$Text) {
  if (-not $Text) { return "" }
  if (-not $Text.Contains('${DAD_HOME}')) { return $Text }
  $h = $env:DAD_HOME
  if (-not $h) { $h = [Environment]::GetEnvironmentVariable("DAD_HOME", "User") }
  if (-not $h) { return "" }
  return $Text.Replace('${DAD_HOME}', $h.TrimEnd('\', '/'))
}
function Resolve-DocsDir([string]$Proj, [switch]$Quiet) {
  $docs = Join-Path $Proj "docs"
  $mcp = Join-Path $Proj ".mcp.json"
  $d = $null
  if (Test-Path -LiteralPath $mcp) {
    try { $d = (Get-Content -LiteralPath $mcp -Raw | ConvertFrom-Json).mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR } catch { $d = $null }
  }
  if ($d) {
    # ';'-separated multi-root lists: the first root is primary, as in the server. Relative -> under $Proj.
    $first = (([string]$d) -split ';')[0].Trim()
    # T46.16 (S38): a ROOTED first root is the primary too - leaving $d as the whole 'a;b' list made the
    # check below fail and sent the scripts to <proj>\docs while the server honoured the list.
    if ($first) {
      if ([System.IO.Path]::IsPathRooted($first)) { $d = $first } else { $d = Join-Path $Proj $first }
    }
  }
  if ($d) {
    $ok = $false
    try {
      if (Test-Path -LiteralPath $d -PathType Container) {
        foreach ($n in @("DESIGN.md", "TEDD.md", "STORIES.md")) {
          if (Test-Path -LiteralPath (Join-Path $d $n)) { $ok = $true; break }
        }
      }
    } catch { $ok = $false }
    if ($ok) { return (Resolve-Path -LiteralPath $d).Path }
    if (-not $Quiet) {
      Write-Host "WARN: ignoring LOCALTOOLS_DOCS_DIR $d (no DESIGN/TEDD/STORIES there); using $Proj\docs" -ForegroundColor Yellow
    }
  }
  return $docs
}
