# change-impact.ps1 - validate a change proposal and write its Base: lines and Impact block (S53, contract C7).
#
#   dad change-impact <name>        checks docs\changes\<name>\proposal.md against the design it names
#
# On a valid proposal it inserts `Base: <hash>` under each operation heading that has none (a Base: line that
# is there is never rewritten) and rewrites everything between the two change-impact markers. On any fault it
# prints each one, says nothing was written and exits 1. The proposal is the only file it ever writes;
# it needs no git.

# CmdletBinding so a MISTYPED parameter is an ERROR rather than a silent default.
[CmdletBinding()]
param(
  [Parameter(Position = 0)][string]$Name = "",
  [string]$ProjectDir = "."
)
$ErrorActionPreference = "Stop"
. (Join-Path $PSScriptRoot "change-lib.ps1")

if (-not (Test-ChangeName $Name)) {
  Write-Host "'$Name' is not a change name: lowercase kebab-case (a-z, 0-9, single hyphens)" -ForegroundColor Red
  exit 2
}
if (-not (Test-Path -LiteralPath $ProjectDir)) { Write-Host "ERROR: -ProjectDir does not exist: $ProjectDir" -ForegroundColor Red; exit 2 }
$proj = (Resolve-Path -LiteralPath $ProjectDir).Path

$plan = Get-ChangePlan $proj $Name
if (@($plan.Faults).Count -gt 0 -or @($plan.Stale).Count -gt 0) {
  foreach ($f in $plan.Faults) { Write-Host "  FAULT: $f" -ForegroundColor Red }
  foreach ($s in $plan.Stale) { Write-Host "  STALE: $s - rebase by hand: re-read the item, rewrite the proposal's text, delete the old Base: line, run dad change-impact again" -ForegroundColor Red }
  Write-Host "nothing was written" -ForegroundColor Yellow
  exit 1
}

$stories = ""; $tasks = ""
$sp = Join-Path $proj "docs\STORIES.md"; $tp = Join-Path $proj "docs\TASKS.md"
if (Test-Path -LiteralPath $sp -PathType Leaf) { $stories = [System.IO.File]::ReadAllText($sp) }
if (Test-Path -LiteralPath $tp -PathType Leaf) { $tasks = [System.IO.File]::ReadAllText($tp) }
$impact = @(Get-ChangeImpactLines $plan $stories $tasks)

$prop = $plan.Proposal
$insertAfter = @{}
foreach ($op in $plan.Operations) {
  if ($op.BaseIndex -lt 0 -and ($op.Operation -ceq 'MODIFIED' -or $op.Operation -ceq 'REMOVED')) { $insertAfter[[int]$op.HeadingIndex] = "Base: $($op.Hash)" }
}
$out = New-Object System.Collections.Generic.List[string]
for ($i = 0; $i -lt $prop.Lines.Count; $i++) {
  if ($i -gt $prop.MarkerBegin -and $i -lt $prop.MarkerEnd) { continue }
  $out.Add($prop.Lines[$i])
  if ($insertAfter.ContainsKey($i)) { $out.Add($insertAfter[$i]) }
  if ($i -eq $prop.MarkerBegin) { foreach ($l in $impact) { $out.Add($l) } }
}
$old = [System.IO.File]::ReadAllText($prop.Path)
$new = $out.ToArray() -join $prop.Eol
if ($new -cne $old) {
  [System.IO.File]::WriteAllText($prop.Path, $new, (New-Object System.Text.UTF8Encoding($false)))
  Write-Host "change-impact: wrote Base: and the Impact block to docs\changes\$Name\proposal.md" -ForegroundColor Green
} else {
  Write-Host "change-impact: docs\changes\$Name\proposal.md is already up to date" -ForegroundColor Green
}
exit 0
