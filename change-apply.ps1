# change-apply.ps1 - apply a validated change proposal to the LOCKED design (S53, contract C7, R51).
#
#   dad change-apply <name>        applies docs\changes\<name>\proposal.md - the OWNER's decision, console only
#
# It validates first and asks last: every refusal that does not depend on the answer (the name, the project,
# git, the proposal's faults, a missing Base:) comes BEFORE the console check and the question, so a caller whose
# input is not a console is still told why a proposal cannot be applied. Each refusal prints its cause and
# `NOT changed`. Exit codes: 2 a bad name or -ProjectDir, 1 every other refusal, 3 the console check.
#
# Test seam (C7): everything after the owner's yes is ONE function, Invoke-ChangeApplySteps. A case dot-sources
# this file and calls it. No switch and no environment variable reaches the yes path - R51 exists so that a
# model cannot approve its own change.

# CmdletBinding so a MISTYPED parameter is an ERROR rather than a silent default.
[CmdletBinding()]
param(
  [Parameter(Position = 0)][string]$Name = "",
  [string]$ProjectDir = "."
)
. (Join-Path $PSScriptRoot "change-lib.ps1")

# Everything after the answer. T53.3 builds it; here it is a stub.
function Invoke-ChangeApplySteps([string]$ProjectDir, [string]$Name) {
  Write-Host "not built yet (T53.3)" -ForegroundColor Yellow
  return 1
}

if ($MyInvocation.InvocationName -eq '.') { return }
$ErrorActionPreference = "Stop"

# (1) the name, before any Test-Path or read
if (-not (Test-ChangeName $Name)) {
  Write-Host "NOT changed: '$Name' is not a change name: lowercase kebab-case (a-z, 0-9, single hyphens)" -ForegroundColor Red
  exit 2
}
# (2a) the project, and git
if (-not (Test-Path -LiteralPath $ProjectDir)) { Write-Host "NOT changed: -ProjectDir does not exist: $ProjectDir" -ForegroundColor Red; exit 2 }
$proj = (Resolve-Path -LiteralPath $ProjectDir).Path
$isRepo = $false
$prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
try {
  $gitOut = & git -C $proj rev-parse --is-inside-work-tree 2>&1
  if ($LASTEXITCODE -eq 0 -and (($gitOut | Out-String).Trim() -ceq 'true')) { $isRepo = $true }
} catch { $isRepo = $false }
$ErrorActionPreference = $prevEap
if (-not $isRepo) {
  Write-Host "NOT changed: $proj is not a git repository - dad change-apply makes one commit and has no -NoCommit" -ForegroundColor Red
  exit 1
}
# (2b) the proposal's faults (the scope fence included)
$plan = Get-ChangePlan $proj $Name
if (@($plan.Faults).Count -gt 0) {
  foreach ($f in $plan.Faults) { Write-Host "  FAULT: $f" -ForegroundColor Red }
  Write-Host "NOT changed: docs\changes\$Name\proposal.md cannot be applied" -ForegroundColor Red
  exit 1
}
# (2c) a MODIFIED or REMOVED with no Base: line
foreach ($op in $plan.Operations) {
  if ($op.BaseIndex -lt 0 -and ($op.Operation -ceq 'MODIFIED' -or $op.Operation -ceq 'REMOVED')) {
    Write-Host "NOT changed: $($op.Id) has no Base: line - run dad change-impact $Name first" -ForegroundColor Red
    exit 1
  }
}

# (3) the console check, as in source-tier.ps1
$designName = $plan.Proposal.Design
$redirected = $false
try { $redirected = [Console]::IsInputRedirected } catch { $redirected = $true }
if ($redirected) {
  Write-Host "NOT changed: applying a change is the owner's decision, and input is not a console." -ForegroundColor Yellow
  Write-Host "Run it yourself in a terminal:  dad change-apply $Name" -ForegroundColor Yellow
  exit 3
}

# (4) what will change, then the question
Write-Host "== change '$Name' on $designName ==" -ForegroundColor Cyan
foreach ($op in $plan.Operations) {
  Write-Host ""
  Write-Host "$($op.Operation) $($op.Id)" -ForegroundColor Cyan
  Write-Host "  now:"
  if ($null -ne $op.Item) { foreach ($l in @($plan.DesignLines[$op.Item.Start..$op.Item.End])) { Write-Host "    $l" } }
  Write-Host "  proposed:"
  foreach ($l in @($op.Text)) { Write-Host "    $l" }
}
$ans = Read-Host "Apply change '$Name' to ${designName}? [y/N]"
if ($ans -notmatch '^(y|yes)$') { Write-Host "nothing changed." -ForegroundColor Cyan; exit 0 }
exit (Invoke-ChangeApplySteps -ProjectDir $proj -Name $Name)
