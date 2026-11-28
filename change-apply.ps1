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

# R51 / C7 "Order" step 2: the design must be LOCKED. ONE small function; the body and the seam both call it.
# The design's header Status: line is the FIRST line that starts at column 0 with Status: - an indented example
# further down is never it. Index is that line's index when it reads LOCKED (-1 when it does not, or none exists);
# Reads is what that line says. The decision and the line flipped/restored are the SAME line.
function Get-ChangeDesignLock([string[]]$DesignLines) {
  $idx = -1; $reads = "no Status: line"
  $lines = @($DesignLines)
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($lines[$i] -match '^Status:') {
      $reads = $lines[$i].TrimEnd()
      if ($lines[$i] -match '^Status:\s*LOCKED\b') { $idx = $i }
      break
    }
  }
  return [pscustomobject]@{ Index = $idx; Reads = $reads }
}
function Get-ChangeNotLockedMessage([string]$DesignName, $Lock) {
  return "NOT changed: $DesignName is not LOCKED (its Status: line reads '$($Lock.Reads)') - a DRAFT design is edited through /design"
}

# Everything after the owner's yes (C7 "Order" steps 5-11). RETURNS an exit code, never calls exit. Core does the
# work and returns a code; the wrapper keeps the return value an int even if a command leaks output.
function Invoke-ChangeApplySteps([string]$ProjectDir, [string]$Name) {
  $res = @(Invoke-ChangeApplyCore $ProjectDir $Name)
  return [int]$res[$res.Count - 1]
}

function Invoke-ChangeApplyCore([string]$ProjectDir, [string]$Name) {
  $ErrorActionPreference = "Continue"
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $date = Get-Date -Format 'yyyy-MM-dd'
  if (-not (Test-ChangeName $Name)) {
    Write-Host "NOT changed: '$Name' is not a change name: lowercase kebab-case (a-z, 0-9, single hyphens)" -ForegroundColor Red
    return 1
  }
  $plan = Get-ChangePlan $ProjectDir $Name -ForApply
  if (@($plan.Faults).Count -gt 0) {
    foreach ($f in $plan.Faults) { Write-Host "  FAULT: $f" -ForegroundColor Red }
    Write-Host "NOT changed: docs\changes\$Name\proposal.md cannot be applied" -ForegroundColor Red
    return 1
  }
  foreach ($op in $plan.Operations) {
    if ($op.BaseIndex -lt 0 -and ($op.Operation -ceq 'MODIFIED' -or $op.Operation -ceq 'REMOVED')) {
      Write-Host "NOT changed: $($op.Id) has no Base: line - run dad change-impact $Name first" -ForegroundColor Red
      return 1
    }
  }
  $lock = Get-ChangeDesignLock $plan.DesignLines
  if ($lock.Index -lt 0) { Write-Host (Get-ChangeNotLockedMessage $plan.Proposal.Design $lock) -ForegroundColor Red; return 1 }
  $ids = @($plan.Operations | ForEach-Object { $_.Id })
  if (@($ids | Sort-Object -Unique).Count -ne $ids.Count) {
    Write-Host "NOT changed: one id is under two operations" -ForegroundColor Red
    return 1
  }
  if ($plan.Proposal.Status -cne 'PROPOSED') {
    Write-Host "NOT changed: the proposal's Status: is '$($plan.Proposal.Status)', not PROPOSED" -ForegroundColor Red
    return 1
  }
  $archiveDir = Join-Path $ProjectDir "docs\changes\archive"
  $archiveTo = Join-Path $archiveDir "$date-$Name"
  if (Test-Path -LiteralPath $archiveTo) {
    Write-Host "NOT changed: $archiveTo already exists" -ForegroundColor Red
    return 1
  }
  $rollback = "the roll-back of a failed step is T54.5 (not built yet); look at git status and git diff"

  # (5) WRITE THE DESIGN
  try {
    $raw = [System.IO.File]::ReadAllText($plan.DesignPath)
    $eol = "`n"; if ($raw.Contains("`r`n")) { $eol = "`r`n" }
    $lines = @($raw -split "`r?`n")
    $lock = Get-ChangeDesignLock $lines
    $origStatus = $lines[$lock.Index]
    $lines[$lock.Index] = ([regex]'LOCKED').Replace($origStatus, 'DRAFT', 1)
    # REMOVED, then MODIFIED, then ADDED (heading order within each kind); every item is found again on the
    # CURRENT lines, so an earlier replacement cannot shift a later one.
    $ordered = @()
    foreach ($kind in @('REMOVED', 'MODIFIED', 'ADDED')) { $ordered += @($plan.Operations | Where-Object { $_.Operation -ceq $kind }) }
    foreach ($op in $ordered) {
      $new = @()
      if ($op.Operation -ceq 'REMOVED') {
        $reason = ""; $migration = ""
        foreach ($tl in @($op.Text)) {
          if ($reason -eq "" -and $tl -cmatch '^Reason: (.*\S.*)$') { $reason = $Matches[1].Trim() }
          elseif ($migration -eq "" -and $tl -cmatch '^Migration: (.*\S.*)$') { $migration = $Matches[1].Trim() }
        }
        $new = @("- $($op.Id): REMOVED $date (human), change ${Name}: $reason Migration: $migration")
      } else {
        $text = @(@($op.Text) | Where-Object { -not (Test-ChangeStampLine $_) })
        $indent = ""
        if ($text.Count -ge 2 -and -not [string]::IsNullOrWhiteSpace($text[1])) {
          $indent = [regex]::Match($text[1], '^\s*').Value
        } else {
          $indent = " " * ([regex]::Match($text[0], '^\s*[-*]\s*(\[[ x]\]\s*)?').Value.Length)
        }
        $word = "Amended"; if ($op.Operation -ceq 'ADDED') { $word = "Added" }
        $new = @($text) + @("${indent}$word $date (human), change $Name.")
      }
      if ($op.Operation -ceq 'ADDED') {
        $at = Get-ChangeLastItemEnd $lines
        if ($at -lt 0) { throw "$($op.Id): the design has no requirement item to insert after" }
        $start = $at + 1; $endIdx = $at
      } else {
        $item = Find-ChangeItem $lines $op.Id
        if ($null -eq $item) { throw "$($op.Id) is no longer in the design" }
        $start = $item.Start; $endIdx = $item.End
      }
      $before = @(); if ($start -gt 0) { $before = @($lines[0..($start - 1)]) }
      $after = @(); if ($endIdx + 1 -lt $lines.Count) { $after = @($lines[($endIdx + 1)..($lines.Count - 1)]) }
      $lines = @($before) + $new + @($after)
    }
    # Blank lines, as a LAST pass: when the first line after an item that is not blank is a heading, exactly one blank line between.
    foreach ($op in $ordered) {
      $item = Find-ChangeItem $lines $op.Id
      if ($null -eq $item) { continue }
      $k = $item.End + 1
      while ($k -lt $lines.Count -and [string]::IsNullOrWhiteSpace($lines[$k])) { $k++ }
      if ($k -lt $lines.Count -and $lines[$k] -match '^#+(\s|$)') {
        $b = @($lines[0..$item.End]) + @('') + @($lines[$k..($lines.Count - 1)])
        $lines = $b
      }
    }
    [System.IO.File]::WriteAllText($plan.DesignPath, ($lines -join $eol), $utf8)
  } catch {
    Write-Host "FAILED at step (5) write the design: $($_.Exception.Message) - $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(5) wrote the design: $($plan.Operations.Count) item(s) written, stamped '$date (human), change $Name.'" -ForegroundColor Cyan

  # (6) LOCK CHECK - the script's own rule, not a copy
  $lc = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "source-stats.ps1") -ProjectDir $ProjectDir -LockCheck 2>&1 | Out-String)
  $lcCode = $LASTEXITCODE
  Write-Host $lc.TrimEnd()
  if ($lcCode -ne 0) {
    Write-Host "FAILED at step (6) lock check (exit $lcCode) - the design stays as step (5) wrote it, Status: DRAFT; $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(6) lock check passed" -ForegroundColor Cyan

  # (7) RE-LOCK - the original Status: line, byte for byte
  try {
    $lines[$lock.Index] = $origStatus
    [System.IO.File]::WriteAllText($plan.DesignPath, ($lines -join $eol), $utf8)
  } catch {
    Write-Host "FAILED at step (7) re-lock: $($_.Exception.Message) - $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(7) re-locked: '$origStatus'" -ForegroundColor Cyan

  # (8) the proposal's Status:
  try {
    $pRaw = [System.IO.File]::ReadAllText($plan.ProposalPath)
    $pEol = "`n"; if ($pRaw.Contains("`r`n")) { $pEol = "`r`n" }
    $pLines = @($pRaw -split "`r?`n")
    $sIdx = -1
    for ($i = 0; $i -lt $pLines.Count; $i++) { if ($pLines[$i] -match '^Status:\s*PROPOSED\s*$') { $sIdx = $i; break } }
    if ($sIdx -lt 0) { throw "no 'Status: PROPOSED' line" }
    $pLines[$sIdx] = "Status: APPLIED $date (human)"
    [System.IO.File]::WriteAllText($plan.ProposalPath, ($pLines -join $pEol), $utf8)
  } catch {
    Write-Host "FAILED at step (8) proposal status: $($_.Exception.Message) - $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(8) proposal Status: APPLIED $date (human)" -ForegroundColor Cyan

  # (9) MOVE the folder to the archive
  try {
    New-Item -ItemType Directory -Force -Path $archiveDir | Out-Null
    Move-Item -LiteralPath (Join-Path $ProjectDir "docs\changes\$Name") -Destination $archiveTo -ErrorAction Stop
  } catch {
    Write-Host "FAILED at step (9) archive: $($_.Exception.Message) - $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(9) moved docs\changes\$Name to docs\changes\archive\$date-$Name" -ForegroundColor Cyan

  # (10) REINDEX, after the move (the call close-unit makes in its step 3). Never 2>&1 on the exe in PS 5.1.
  $exe = Join-Path $PSScriptRoot "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path -LiteralPath $exe)) {
    Write-Host "FAILED at step (10) reindex: local-tools.exe is not built ($exe) - $rollback" -ForegroundColor Red
    return 1
  }
  & $exe --reindex (Join-Path $ProjectDir "docs") | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Write-Host "FAILED at step (10) reindex (exit $LASTEXITCODE) - $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(10) reindexed docs" -ForegroundColor Cyan

  # (11) ONE COMMIT
  $what = @($plan.Operations | ForEach-Object { "$($_.Id) $($_.Operation.ToLower())" }) -join ", "
  & git -C $ProjectDir add -A -- $plan.Proposal.Design docs/changes | Out-Null
  $addCode = $LASTEXITCODE
  if ($addCode -eq 0) {
    & git -C $ProjectDir -c "user.name=DrDad" -c "user.email=drdad@local" commit -q -m "change ${Name}: $what" | Out-Null
    $addCode = $LASTEXITCODE
  }
  if ($addCode -ne 0) {
    Write-Host "FAILED at step (11) commit (git exit $addCode) - $rollback" -ForegroundColor Red
    return 1
  }
  Write-Host "(11) committed: change ${Name}: $what" -ForegroundColor Cyan
  Write-Host "Next: /change follow-up $Name"
  return 0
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
$plan = Get-ChangePlan $proj $Name -ForApply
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
# (2d) the design must be LOCKED (R51; a DRAFT design is edited through /design)
$lockState = Get-ChangeDesignLock $plan.DesignLines
if ($lockState.Index -lt 0) {
  Write-Host (Get-ChangeNotLockedMessage $plan.Proposal.Design $lockState) -ForegroundColor Red
  exit 1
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
