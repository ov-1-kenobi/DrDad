# change-lib.ps1 - dot-sourced library (S53, contract C7). No work at load.
#
# The one home of what a change proposal needs: the name check, the base hash, the item boundary finder,
# the proposal parser, the plan (operations + faults) and the Impact lines. change-impact.ps1 and
# change-apply.ps1 dot-source it; there must never be a second copy of any of these.
# Every function has an INLINE parameter list (a dot-sourced library has no script-level param block).

# R49: a change name is lowercase kebab-case. -cmatch: plain -match ignores case and would accept Export-Json.
function Test-ChangeName([string]$Name) {
  return ($Name -cmatch '^[a-z0-9]+(-[a-z0-9]+)*$')
}

# C7 "Base hash": lines with trailing whitespace removed, joined with LF, no final LF, UTF-8 without a BOM,
# SHA-256, lower-case hex, first 12 characters.
function Get-ChangeBaseHash([string[]]$Lines) {
  $trimmed = @()
  foreach ($l in @($Lines)) { $trimmed += ([string]$l).TrimEnd() }
  $text = $trimmed -join "`n"
  $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($text)
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try { $hash = $sha.ComputeHash($bytes) } finally { $sha.Dispose() }
  $hex = ($hash | ForEach-Object { $_.ToString("x2") }) -join ""
  return $hex.Substring(0, 12)
}

# Marks which lines are INSIDE a fenced code block (the opening and closing fence lines count as inside).
# A fence opens at optional whitespace + 3 or more backticks (an info word may follow) and closes at the next
# line of optional whitespace + at least as many backticks and nothing else. Returns a bool[] the size of the input.
function Get-ChangeFenceMask([string[]]$DesignLines) {
  $lines = @($DesignLines)
  $mask = New-Object 'bool[]' $lines.Count
  $open = 0   # length of the opening fence; 0 = not inside a block
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = [string]$lines[$i]
    if ($open -eq 0) {
      # CommonMark: the info string of a backtick fence may not contain a backtick (```x``` text is inline code).
      if ($l -match '^\s*(`{3,})[^`]*$') { $open = $Matches[1].Length; $mask[$i] = $true }
    } else {
      $mask[$i] = $true
      if ($l -match '^\s*(`{3,})\s*$' -and $Matches[1].Length -ge $open) { $open = 0 }
    }
  }
  return ,$mask
}

# C7 "Item boundaries" for a REQUIREMENT id R<n>. Returns @{ Start; End } (0-based line indexes) or $null.
# A line inside a fenced code block never starts an item and never ends one.
function Find-ChangeItem([string[]]$DesignLines, [string]$Id) {
  $lines = @($DesignLines)
  if ($Id -cnotmatch '^R\d+$') { return $null }
  $fenced = Get-ChangeFenceMask $lines
  $startRx = '^\s*[-*]\s*(\[[ x]\]\s*)?' + [regex]::Escape($Id) + '\s*:'
  $anyRx = '^\s*[-*]\s*(\[[ x]\]\s*)?R\d+\s*:'
  $start = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($fenced[$i]) { continue }
    if ($lines[$i] -match $startRx) { $start = $i; break }
  }
  if ($start -lt 0) { return $null }
  $end = $lines.Count - 1
  for ($j = $start + 1; $j -lt $lines.Count; $j++) {
    if ($fenced[$j]) { continue }
    if (($lines[$j] -match $anyRx) -or ($lines[$j] -match '^## ')) { $end = $j - 1; break }
  }
  while ($end -gt $start -and [string]::IsNullOrWhiteSpace($lines[$end])) { $end-- }
  return @{ Start = $start; End = $end }
}

# C7 "Format": reads a proposal, never writes. Line indexes are 0-based into .Lines.
function Read-ChangeProposal([string]$Path) {
  $raw = [System.IO.File]::ReadAllText($Path)
  $eol = "`n"
  if ($raw.Contains("`r`n")) { $eol = "`r`n" }
  $lines = @($raw -split "`r?`n")
  $status = ""; $design = ""
  foreach ($l in $lines) {
    if ($status -eq "" -and $l -match '^Status:\s*(.*)$') { $status = $Matches[1].Trim() }
    if ($design -eq "" -and $l -match '^Design:\s*(\S.*)$') { $design = $Matches[1].Trim() }
  }
  $whatIdx = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i].TrimEnd() -ceq '## What changes') { $whatIdx = $i; break } }
  $whatEnd = $lines.Count
  if ($whatIdx -ge 0) {
    for ($i = $whatIdx + 1; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^## ') { $whatEnd = $i; break } }
  }
  $ops = @()
  $other = @()
  if ($whatIdx -ge 0) {
    $i = $whatIdx + 1
    while ($i -lt $whatEnd) {
      $l = $lines[$i]
      if ($l -cmatch '^### (MODIFIED|ADDED|REMOVED) ([RC]\d+[a-z]?)$') {
        $opName = $Matches[1]; $opId = $Matches[2]
        $j = $i + 1
        while ($j -lt $whatEnd -and $lines[$j] -notmatch '^###? ') { $j++ }
        $body = @()
        if ($j - 1 -ge $i + 1) { $body = @($lines[($i + 1)..($j - 1)]) }
        $baseIndex = -1; $base = ""; $baseBad = $false
        $firstNb = -1
        for ($k = 0; $k -lt $body.Count; $k++) { if (-not [string]::IsNullOrWhiteSpace($body[$k])) { $firstNb = $k; break } }
        $textFrom = 0
        if ($firstNb -ge 0 -and $body[$firstNb] -match '^Base:') {
          $baseIndex = $i + 1 + $firstNb
          if ($body[$firstNb].TrimEnd() -cmatch '^Base: ([0-9a-f]{12})$') { $base = $Matches[1] } else { $baseBad = $true }
          $textFrom = $firstNb + 1
        }
        $text = @()
        if ($textFrom -lt $body.Count) { $text = @($body[$textFrom..($body.Count - 1)]) }
        while ($text.Count -gt 0 -and [string]::IsNullOrWhiteSpace($text[0])) { if ($text.Count -eq 1) { $text = @() } else { $text = @($text[1..($text.Count - 1)]) } }
        while ($text.Count -gt 0 -and [string]::IsNullOrWhiteSpace($text[$text.Count - 1])) { if ($text.Count -eq 1) { $text = @() } else { $text = @($text[0..($text.Count - 2)]) } }
        $reason = ""; $migration = ""
        if ($opName -ceq 'REMOVED') {
          foreach ($tl in $text) {
            if ($reason -eq "" -and $tl -cmatch '^Reason: (.*\S.*)$') { $reason = $Matches[1].Trim() }
            elseif ($migration -eq "" -and $tl -cmatch '^Migration: (.*\S.*)$') { $migration = $Matches[1].Trim() }
          }
        }
        $ops += [pscustomobject]@{ Operation = $opName; Id = $opId; HeadingIndex = $i; BaseIndex = $baseIndex; Base = $base; BaseMalformed = $baseBad; Text = $text; Reason = $reason; Migration = $migration }
        $i = $j
        continue
      }
      if ($l -match '^### ') { $other += $l.TrimEnd() }
      $i++
    }
  }
  $begin = -1; $end = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $t = $lines[$i].Trim()
    if ($begin -lt 0 -and $t.StartsWith('<!-- change-impact:begin')) { $begin = $i; continue }
    if ($begin -ge 0 -and $end -lt 0 -and $t -ceq '<!-- change-impact:end -->') { $end = $i; break }
  }
  return [pscustomobject]@{
    Path = $Path; Eol = $eol; Lines = $lines; Status = $status; Design = $design
    HasWhatChanges = ($whatIdx -ge 0); Operations = $ops; OtherHeadings = $other
    MarkerBegin = $begin; MarkerEnd = $end
  }
}

# The kind of an id: "requirement" (R<n>), "contract" (C<n>, T55.1) or "" when it is neither.
function Get-ChangeIdKind([string]$Id) {
  if ($Id -cmatch '^R\d+$') { return "requirement" }
  if ($Id -cmatch '^C\d+[a-z]?$') { return "contract" }
  return ""
}

# C7 "Stamp lines": true for a line of the exact shape the apply writes - optional leading whitespace, an optional
# "- ", Amended or Added, a date, " (human), change ", a change name and a full stop.
function Test-ChangeStampLine([string]$Line) {
  return ($Line -cmatch '^\s*(- )?(Amended|Added) \d{4}-\d{2}-\d{2} \(human\), change [a-z0-9]+(-[a-z0-9]+)*\.\s*$')
}

# The index of the last line that is not blank of the LAST requirement item in the file (by position; a fenced line
# is not an item), or -1 when the file has no requirement item.
function Get-ChangeLastItemEnd([string[]]$DesignLines) {
  $lines = @($DesignLines)
  $fenced = Get-ChangeFenceMask $lines
  $last = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($fenced[$i]) { continue }
    if ($lines[$i] -match '^\s*[-*]\s*(\[[ x]\]\s*)?R\d+\s*:') { $last = $i }
  }
  if ($last -lt 0) { return -1 }
  $end = $lines.Count - 1
  for ($j = $last + 1; $j -lt $lines.Count; $j++) {
    if ($fenced[$j]) { continue }
    if ($lines[$j] -match '^## ') { $end = $j - 1; break }
  }
  while ($end -gt $last -and [string]::IsNullOrWhiteSpace($lines[$end])) { $end-- }
  return $end
}

# R50 tombstone test, keyed by the id's kind: is the item's FIRST line the one-line mark a REMOVED left?
function Test-ChangeTombstone([string]$FirstLine, [string]$Id) {
  if ((Get-ChangeIdKind $Id) -ceq "requirement") {
    return ($FirstLine -cmatch ('^\s*[-*]\s*' + [regex]::Escape($Id) + '\s*:\s*REMOVED \d{4}-\d{2}-\d{2} \(human\), change '))
  }
  return $false
}

# R50 own-id rule, keyed by the id's kind: the first non-blank line of the text is the item line of THIS id.
function Test-ChangeTextOwnId([string[]]$Text, [string]$Id) {
  $first = ""
  foreach ($t in @($Text)) { if (-not [string]::IsNullOrWhiteSpace($t)) { $first = $t; break } }
  if ((Get-ChangeIdKind $Id) -ceq "requirement") {
    return ($first -cmatch ('^\s*[-*]\s*(\[[ x]\]\s*)?' + [regex]::Escape($Id) + '\s*:'))
  }
  return $false
}

# The plan both scripts use: operations with the item's place in the design and its recomputed hash, FAULTS
# (a proposal that is invalid) and STALE (a Base: that no longer matches; kept apart, change-impact keeps the line).
# change-apply reads Stale for its own cause and wording (T54.4).
function Get-ChangePlan([string]$ProjectDir, [string]$Name) {
  $faults = @()
  $stale = @()
  $rel = "docs\changes\$Name\proposal.md"
  $propPath = Join-Path $ProjectDir $rel
  $plan = [pscustomobject]@{ Name = $Name; ProposalPath = $propPath; Proposal = $null; DesignPath = ""; DesignLines = @(); Operations = @(); Faults = @(); Stale = @() }
  if (-not (Test-Path -LiteralPath $propPath -PathType Leaf)) {
    $plan.Faults = @("the proposal does not exist: $rel")
    return $plan
  }
  $prop = Read-ChangeProposal $propPath
  $plan.Proposal = $prop
  if ($prop.Design -eq "") { $faults += "the proposal has no Design: line" }
  else {
    $plan.DesignPath = Join-Path $ProjectDir ($prop.Design -replace '/', '\')
    if (-not (Test-Path -LiteralPath $plan.DesignPath -PathType Leaf)) { $faults += "the design named by Design: does not exist: $($prop.Design)" }
    else { $plan.DesignLines = @(([System.IO.File]::ReadAllText($plan.DesignPath)) -split "`r?`n") }
  }
  if ($prop.MarkerBegin -lt 0 -or $prop.MarkerEnd -lt 0) { $faults += "the proposal has no pair of change-impact markers under ## Impact" }
  if (-not $prop.HasWhatChanges) { $faults += "the proposal has no ## What changes section" }
  foreach ($h in $prop.OtherHeadings) { $faults += "unrecognised level-3 heading under ## What changes: $h" }
  if ($prop.HasWhatChanges -and $prop.Operations.Count -eq 0 -and $prop.OtherHeadings.Count -eq 0) { $faults += "the proposal has no operation under ## What changes" }
  $designOk = ($plan.DesignPath -ne "" -and (Test-Path -LiteralPath $plan.DesignPath -PathType Leaf))
  $ops = @()
  foreach ($op in $prop.Operations) {
    $item = $null; $hash = ""
    $id = $op.Id; $verb = $op.Operation
    if ((Get-ChangeIdKind $id) -cne "requirement") {
      $faults += "unsupported operation: $verb $id - contract ids are not supported yet (contracts: T55.1)"
    } else {
      if (@($prop.Operations | Where-Object { $_.Id -ceq $id }).Count -gt 1 -and (@($ops | Where-Object { $_.Id -ceq $id }).Count -eq 0)) {
        $faults += "$id appears under two operations - one id, one operation"
      }
      $tomb = $false
      if ($designOk) {
        $item = Find-ChangeItem $plan.DesignLines $id
        if ($null -ne $item) { $tomb = (Test-ChangeTombstone $plan.DesignLines[$item.Start] $id) }
        if ($verb -ceq "ADDED") {
          if ($null -ne $item -and $tomb) { $faults += "$id was removed; an id is never reused" }
          elseif ($null -ne $item) { $faults += "$id is already in use in $($prop.Design) - an ADDED needs a free id" }
          $item = $null
        } elseif ($null -eq $item) {
          $faults += "$id is not in $($prop.Design) - a $verb needs an item that exists"
        } elseif ($tomb) {
          $faults += "$id was removed; a tombstone is neither modified nor removed"
        } else {
          $hash = Get-ChangeBaseHash @($plan.DesignLines[$item.Start..$item.End])
          if ($op.BaseMalformed) { $faults += "$id has a Base: line that is not 12 lower-case hex digits" }
          elseif ($op.Base -ne "" -and $op.Base -cne $hash) {
            $stale += "$id is stale: Base $($op.Base) no longer matches the design ($hash)"
          }
        }
      }
      if ($verb -ceq "REMOVED") {
        if ($op.Reason -eq "") { $faults += "$id has no Reason: - a REMOVED carries a Reason: line" }
        if ($op.Migration -eq "") { $faults += "$id has no Migration: - a REMOVED carries a Migration: line" }
      } else {
        if ($op.Text.Count -eq 0) { $faults += "$id has no text - a $verb carries the complete text of the item" }
        elseif (-not (Test-ChangeTextOwnId $op.Text $id)) { $faults += "${id}: the text must begin with the item line of $id" }
      }
    }
    $ops += [pscustomobject]@{ Operation = $op.Operation; Id = $op.Id; HeadingIndex = $op.HeadingIndex; BaseIndex = $op.BaseIndex; Base = $op.Base; Text = $op.Text; Reason = $op.Reason; Migration = $op.Migration; Item = $item; Hash = $hash }
  }
  $plan.Operations = $ops
  $plan.Faults = $faults
  $plan.Stale = $stale
  return $plan
}

# Sort key of an id: R before C, then number, then letter.
function Get-ChangeIdKey([string]$Id) {
  if ($Id -cmatch '^([RC])(\d+)([a-z]?)$') {
    $kind = 1; if ($Matches[1] -ceq 'R') { $kind = 0 }
    return ("{0}{1:D8}{2}" -f $kind, [int]$Matches[2], $Matches[3])
  }
  return "9" + $Id
}

# C7 "Format": the five Impact lines, all five, always in this order; an empty list is "none".
function Get-ChangeImpactLines($Plan, [string]$StoriesText, [string]$TasksText) {
  $ids = @($Plan.Operations | ForEach-Object { $_.Id } | Sort-Object { Get-ChangeIdKey $_ } -Unique)
  $word = @{ MODIFIED = "modified"; ADDED = "added"; REMOVED = "removed" }
  $affected = @()
  foreach ($id in $ids) {
    $op = @($Plan.Operations | Where-Object { $_.Id -ceq $id })[0]
    $affected += "$id ($($word[$op.Operation]))"
  }
  $cites = { param($line, $id) $line -cmatch ('(?<![A-Za-z0-9])' + [regex]::Escape($id) + '(?![A-Za-z0-9])') }
  $storyEntries = @(); $taskEntries = @(); $done = @(); $citedByStory = @{}
  if ($StoriesText) {
    foreach ($l in @($StoriesText -split "`r?`n")) {
      if ($l -match '^###\s+Story\s+(S\d+)\b') {
        $sid = $Matches[1]
        $isDone = ($l -match '<!--\s*Status:\s*DONE')
        $label = "open"; if ($isDone) { $label = "DONE" }
        foreach ($id in $ids) {
          if (& $cites $l $id) {
            $storyEntries += "$sid ($label) cites $id"
            $citedByStory[$id] = $true
            if ($isDone -and ($done -notcontains $sid)) { $done += $sid }
          }
        }
      }
    }
  }
  if ($TasksText) {
    $curTask = ""; $curDone = $false
    foreach ($l in @($TasksText -split "`r?`n")) {
      if ($l -match '^###\s') {
        $curTask = ""
        if ($l -match '^###\s+\[(.)\]\s+(T\d+(?:\.\d+)*)') { $curTask = $Matches[2]; $curDone = ($Matches[1] -ceq 'x') }
        continue
      }
      if ($curTask -ne "" -and $l -match '^\s*-\s*\*\*Refs:\*\*') {
        $label = "open"; if ($curDone) { $label = "DONE" }
        foreach ($id in $ids) {
          if (& $cites $l $id) {
            $taskEntries += "$curTask ($label) cites $id"
            if ($curDone -and ($done -notcontains $curTask)) { $done += $curTask }
          }
        }
      }
    }
  }
  $uncovered = @()
  foreach ($id in $ids) {
    $op = @($Plan.Operations | Where-Object { $_.Id -ceq $id })[0]
    if ($op.Operation -ceq 'ADDED' -and -not $citedByStory.ContainsKey($id)) { $uncovered += $id }
  }
  $fmt = { param($label, $list) if (@($list).Count -eq 0) { "${label}: none" } else { "${label}: " + (@($list) -join ", ") } }
  return @(
    (& $fmt "Affected ids" $affected),
    (& $fmt "Stories citing them" $storyEntries),
    (& $fmt "Tasks citing them" $taskEntries),
    (& $fmt "DONE work to review" $done),
    (& $fmt "No story covers" $uncovered)
  )
}
