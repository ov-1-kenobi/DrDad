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
  return "$DesignName is not LOCKED (its Status: line reads '$($Lock.Reads)') - a DRAFT design is edited through /design"
}

# C7 "Order" step 2, ONE function: every refusal that does not depend on the owner's answer. The script body calls
# it before the console check, Invoke-ChangeApplyCore calls it again first (so a refused proposal never gets past
# either door). Returns Causes (every one that applies, plain sentences; empty = none) and the Plan (null when the
# name is bad or the proposal is missing). Writes nothing.
function Get-ChangeApplyRefusals([string]$ProjectDir, [string]$Name, [string]$Date) {
  $causes = @()
  if (-not (Test-ChangeName $Name)) {
    return [pscustomobject]@{ Causes = @("'$Name' is not a change name: lowercase kebab-case (a-z, 0-9, single hyphens)"); Plan = $null }
  }
  $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  $isRepo = $false
  try {
    $gitOut = & git -C $ProjectDir rev-parse --is-inside-work-tree 2>&1
    if ($LASTEXITCODE -eq 0 -and (($gitOut | Out-String).Trim() -ceq 'true')) { $isRepo = $true }
  } catch { $isRepo = $false }
  $ErrorActionPreference = $prevEap
  if (-not $isRepo) { $causes += "$ProjectDir is not a git repository - dad change-apply makes one commit and has no -NoCommit" }
  $plan = Get-ChangePlan $ProjectDir $Name
  foreach ($f in @($plan.Faults)) { $causes += $f }
  $designOk = ($plan.DesignPath -ne "" -and (Test-Path -LiteralPath $plan.DesignPath -PathType Leaf))
  if ($designOk) {
    $lock = Get-ChangeDesignLock $plan.DesignLines
    if ($lock.Index -lt 0) { $causes += (Get-ChangeNotLockedMessage $plan.Proposal.Design $lock) }
  }
  foreach ($op in $plan.Operations) {
    if ($op.BaseIndex -lt 0 -and ($op.Operation -ceq 'MODIFIED' -or $op.Operation -ceq 'REMOVED')) {
      $causes += "$($op.Id) has no Base: line - run dad change-impact $Name first"
    }
  }
  foreach ($s in @($plan.Stale)) {
    $sid = ([regex]::Match($s, '^(\S+)')).Groups[1].Value
    $causes += "$sid is stale: the design changed after the proposal was written - rebase the proposal (rewrite its text, delete the Base: line, run dad change-impact $Name)"
  }
  if ($null -ne $plan.Proposal) {
    if ($plan.Proposal.Status -cne 'PROPOSED') { $causes += "the proposal's Status: is '$($plan.Proposal.Status)', not PROPOSED" }
    $ids = @($plan.Operations | ForEach-Object { $_.Id })
    if (@($ids | Sort-Object -Unique).Count -ne $ids.Count -and -not (@($plan.Faults) -match 'appears under two operations')) { $causes += "one id is under two operations" }
  }
  $archiveTo = Join-Path $ProjectDir "docs\changes\archive\$Date-$Name"
  if (Test-Path -LiteralPath $archiveTo) { $causes += "the folder docs\changes\archive\$Date-$Name already exists - an archive is never overwritten" }
  if ($isRepo -and $designOk) {
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $dirty = (& git -C $ProjectDir status --porcelain -- $plan.DesignPath 2>$null | Out-String).Trim()
    $ErrorActionPreference = $prevEap
    if ($dirty -ne "") { $causes += "$($plan.Proposal.Design) has uncommitted changes - commit or stash them, then run dad change-apply $Name again" }
  }
  if ($isRepo) {
    # T46.29: the undo resets the index for docs/changes, so the owner's own staged work there would be lost to it.
    $prevEap = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $staged = @(& git -c core.quotepath=false -C $ProjectDir diff --cached --name-only -- docs/changes 2>$null)
    $ErrorActionPreference = $prevEap
    foreach ($sp in $staged) {
      if ("$sp".Trim() -ne "") { $causes += "$sp is staged in the index - commit or unstage it, then run dad change-apply $Name again" }
    }
  }
  return [pscustomobject]@{ Causes = $causes; Plan = $plan }
}
function Write-ChangeRefusals($Causes) {
  Write-Host "NOT changed:" -ForegroundColor Red
  foreach ($c in @($Causes)) { Write-Host "  $c" -ForegroundColor Red }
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
  # The refusals the script body made before the console check, from the SAME function: a guard here, since a
  # proposal the body refused never reaches the seam by that door.
  $ref = Get-ChangeApplyRefusals $ProjectDir $Name $date
  if (@($ref.Causes).Count -gt 0) { Write-ChangeRefusals $ref.Causes; return 1 }
  $plan = $ref.Plan
  $lock = Get-ChangeDesignLock $plan.DesignLines
  $archiveDir = Join-Path $ProjectDir "docs\changes\archive"
  $archiveTo = Join-Path $archiveDir "$date-$Name"
  $exe = Join-Path $PSScriptRoot "local-tools\bin\Release\net8.0\local-tools.exe"

  # What the undo needs, taken BEFORE step (5): the bytes of both files, HEAD, and whether the archive folder was there.
  $designBytes = [System.IO.File]::ReadAllBytes($plan.DesignPath)
  $propBytes = [System.IO.File]::ReadAllBytes($plan.ProposalPath)
  $head0 = (& git -C $ProjectDir rev-parse HEAD 2>$null | Out-String).Trim()
  $archiveExisted = Test-Path -LiteralPath $archiveDir
  $script:ChangeFailedStep = ""
  $code = 1
  try {
    $r = @(Invoke-ChangeApplyWrites $ProjectDir $Name $plan $date $archiveDir $archiveTo $exe)
    $code = [int]$r[$r.Count - 1]
  } catch {
    Write-ChangeStepFailed "(5)-(11) the apply" $_.Exception.Message
    $code = 1
  }
  if ($code -ne 0) {
    Undo-ChangeApply $ProjectDir $Name $plan $designBytes $propBytes $head0 $archiveExisted $archiveDir $archiveTo $exe
    return 1
  }
  return 0
}

function Write-ChangeStepFailed([string]$Step, [string]$Why) {
  $script:ChangeFailedStep = "$Step - $Why"
  Write-Host "FAILED at step $Step - $Why" -ForegroundColor Red
}

# The ONE undo (C7 invariant i): takes back whichever of steps (5)-(11) ran, from the bytes kept before step (5).
function Undo-ChangeApply($ProjectDir, [string]$Name, $plan, [byte[]]$designBytes, [byte[]]$propBytes, [string]$head0, [bool]$archiveExisted, [string]$archiveDir, [string]$archiveTo, [string]$exe) {
  $src = Join-Path $ProjectDir "docs\changes\$Name"
  $resetFailed = $false
  try {
    if ((Test-Path -LiteralPath $archiveTo) -and -not (Test-Path -LiteralPath $src)) {
      Move-Item -LiteralPath $archiveTo -Destination $src -ErrorAction Stop
    }
    if (-not $archiveExisted -and (Test-Path -LiteralPath $archiveDir) -and @(Get-ChildItem -LiteralPath $archiveDir -Force).Count -eq 0) {
      Remove-Item -LiteralPath $archiveDir -Force -ErrorAction Stop
    }
    [System.IO.File]::WriteAllBytes($plan.ProposalPath, $propBytes)
    [System.IO.File]::WriteAllBytes($plan.DesignPath, $designBytes)
    & git -C $ProjectDir reset -q -- $plan.Proposal.Design docs/changes 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) {
      $resetFailed = $true
      Write-Host "WARNING: git reset of the index exited $LASTEXITCODE - the design or docs\changes may still be staged; look at git status" -ForegroundColor Red
    }
    $head1 = (& git -C $ProjectDir rev-parse HEAD 2>$null | Out-String).Trim()
    if ($head1 -ne $head0) {
      Write-Host "WARNING: HEAD moved ($head0 -> $head1) although a later step failed; history is NOT rewritten - look at git log" -ForegroundColor Red
    }
  } catch {
    Write-Host "UNDO FAILED: $($_.Exception.Message) - restore the design and docs\changes by hand from git" -ForegroundColor Red
    return
  }
  if (Test-Path -LiteralPath $exe) {
    & $exe --reindex (Join-Path $ProjectDir "docs") | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Host "WARN: the reindex after the undo exited $LASTEXITCODE; the search index may be out of date" -ForegroundColor Yellow }
  } else {
    Write-Host "WARN: local-tools.exe is not built; the search index was not refreshed after the undo" -ForegroundColor Yellow
  }
  if ($resetFailed) {
    Write-Host "UNDONE: the design, the proposal and the folder bytes are as they were; nothing was committed - but the index reset failed, so check git status" -ForegroundColor Yellow
  } else {
    Write-Host "UNDONE: the design, the proposal and the folder are as they were; nothing was committed" -ForegroundColor Yellow
  }
  if ($script:ChangeFailedStep) { Write-Host "  the step that failed: $script:ChangeFailedStep" -ForegroundColor Yellow }
}

# T55.2: the lines a CONTRACT operation writes (C7 "What apply writes, CONTRACTS"). MODIFIED / ADDED: the fence's
# content with every stamp line out, and ONE column-0 stamp bullet directly under the heading (the first line);
# REMOVED: the heading line stays (taken from the design) over ONE bullet that does not repeat the id; a '### C<n>'
# that held sub-contracts names them ('..., change <name>, with C1a, C1b: ...', T55.3, owner answer 9).
function Get-ChangeContractNewLines($op, [string]$Heading, [string]$Name, [string]$date, [string[]]$Subs = @()) {
  if ($op.Operation -ceq 'REMOVED') {
    $with = ""; if (@($Subs).Count -gt 0) { $with = ", with " + (@($Subs) -join ", ") }
    return @($Heading,"- REMOVED $date (human), change ${Name}${with}: $($op.Reason) Migration: $($op.Migration)")
  }
  $text = @(@($op.Text) | Where-Object { -not (Test-ChangeStampLine $_) })
  $word = "Amended"; if ($op.Operation -ceq 'ADDED') { $word = "Added" }
  $out = @($text[0], "- $word $date (human), change ${Name}.")
  if ($text.Count -gt 1) { $out += @($text[1..($text.Count - 1)]) }
  return $out
}

# Steps (5)-(11). Returns 0, or 1 after naming the failed step; the caller undoes.
function Invoke-ChangeApplyWrites([string]$ProjectDir, [string]$Name, $plan, [string]$date, [string]$archiveDir, [string]$archiveTo, [string]$exe) {
  $utf8 = New-Object System.Text.UTF8Encoding($false)
  $lock = Get-ChangeDesignLock $plan.DesignLines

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
      $isContract = ((Get-ChangeIdKind $op.Id) -ceq 'contract')
      if ($isContract) {
        $heading = ""; $subs = @()
        if ($op.Operation -ceq 'REMOVED') {
          $cur = Find-ChangeItem $lines $op.Id
          if ($null -eq $cur) { throw "$($op.Id) is no longer in the design" }
          $heading = $lines[$cur.Start]
          $subs = @(Get-ChangeSubContractIds $lines $op.Id)
        }
        $new = @(Get-ChangeContractNewLines $op $heading $Name $date $subs)
      } elseif ($op.Operation -ceq 'REMOVED') {
        # Reason and Migration come from the plan (parsed once, in change-lib.ps1).
        $new = @("- $($op.Id): REMOVED $date (human), change ${Name}: $($op.Reason) Migration: $($op.Migration)")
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
      if ($isContract -and $op.Operation -ceq 'ADDED' -and $op.Id -cmatch '^C\d+$') {
        # T55.3: an ADDED C<n> goes after the last line that is not blank of the LAST '### C' item (by position).
        $at = Get-ChangeLastContractEnd $lines
        # T46.28: a design with no '### C' item takes it as the first item, at the end of the ## Contracts section.
        if ($at -lt 0) { $at = Get-ChangeSectionEnd $lines '## Contracts' }
        if ($at -lt 0) { throw "$($op.Id): the design has no ## Contracts section" }
        $start = $at + 1; $endIdx = $at
      } elseif ($isContract -and $op.Operation -ceq 'ADDED') {
        # C7: an ADDED C<n><letter> goes DIRECTLY after the parent's last line that is not blank, no blank before it.
        $par = $op.Id.Substring(0, $op.Id.Length - 1)
        $pItem = Find-ChangeItem $lines $par
        if ($null -eq $pItem) { throw "${par}: the parent of $($op.Id) is no longer in the design" }
        $start = $pItem.End + 1; $endIdx = $pItem.End
      } elseif ($op.Operation -ceq 'ADDED') {
        $at = Get-ChangeLastItemEnd $lines
        # T46.28: a design with no requirement item takes it as the first item, at the end of the ## Requirements section.
        if ($at -lt 0) { $at = Get-ChangeSectionEnd $lines '## Requirements' }
        if ($at -lt 0) { throw "$($op.Id): the design has no ## Requirements section" }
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
    Write-ChangeStepFailed "(5) write the design" $_.Exception.Message
    return 1
  }
  Write-Host "(5) wrote the design: $($plan.Operations.Count) item(s) written, stamped '$date (human), change $Name.'" -ForegroundColor Cyan

  # (6) LOCK CHECK - the script's own rule, not a copy
  $lc = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot "source-stats.ps1") -ProjectDir $ProjectDir -LockCheck 2>&1 | Out-String)
  $lcCode = $LASTEXITCODE
  Write-Host $lc.TrimEnd()
  if ($lcCode -ne 0) {
    Write-ChangeStepFailed "(6) lock check" "exit $lcCode"
    return 1
  }
  Write-Host "(6) lock check passed" -ForegroundColor Cyan

  # (7) RE-LOCK - the original Status: line, byte for byte
  try {
    $lines[$lock.Index] = $origStatus
    [System.IO.File]::WriteAllText($plan.DesignPath, ($lines -join $eol), $utf8)
  } catch {
    Write-ChangeStepFailed "(7) re-lock" $_.Exception.Message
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
    Write-ChangeStepFailed "(8) proposal status" $_.Exception.Message
    return 1
  }
  Write-Host "(8) proposal Status: APPLIED $date (human)" -ForegroundColor Cyan

  # (9) MOVE the folder to the archive
  try {
    New-Item -ItemType Directory -Force -Path $archiveDir | Out-Null
    Move-Item -LiteralPath (Join-Path $ProjectDir "docs\changes\$Name") -Destination $archiveTo -ErrorAction Stop
  } catch {
    Write-ChangeStepFailed "(9) archive" $_.Exception.Message
    return 1
  }
  Write-Host "(9) moved docs\changes\$Name to docs\changes\archive\$date-$Name" -ForegroundColor Cyan

  # (10) REINDEX, after the move (the call close-unit makes in its step 3). Never 2>&1 on the exe in PS 5.1.
  if (-not (Test-Path -LiteralPath $exe)) {
    Write-ChangeStepFailed "(10) reindex" "local-tools.exe is not built ($exe)"
    return 1
  }
  & $exe --reindex (Join-Path $ProjectDir "docs") | Out-Null
  if ($LASTEXITCODE -ne 0) {
    Write-ChangeStepFailed "(10) reindex" "exit $LASTEXITCODE"
    return 1
  }
  Write-Host "(10) reindexed docs" -ForegroundColor Cyan

  # (11) ONE COMMIT
  $what = @($plan.Operations | ForEach-Object { "$($_.Id) $($_.Operation.ToLower())" }) -join ", "
  & git -C $ProjectDir add -A -- $plan.Proposal.Design docs/changes | Out-Null
  $addCode = $LASTEXITCODE
  if ($addCode -eq 0) {
    # a pathspec commit: only the design and docs/changes go in; anything else the owner had staged stays staged
    & git -C $ProjectDir -c "user.name=DrDad" -c "user.email=drdad@local" commit -q -m "change ${Name}: $what" -- $plan.Proposal.Design docs/changes | Out-Null
    $addCode = $LASTEXITCODE
  }
  if ($addCode -ne 0) {
    Write-ChangeStepFailed "(11) commit" "git exit $addCode"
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
# (2b) every other refusal, one function: git, the proposal's faults, the lock, Base:, a stale Base:, Status:,
# the archive folder, an uncommitted design - ALL causes listed, then exit 1
$ref = Get-ChangeApplyRefusals $proj $Name (Get-Date -Format 'yyyy-MM-dd')
if (@($ref.Causes).Count -gt 0) { Write-ChangeRefusals $ref.Causes; exit 1 }
$plan = $ref.Plan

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
