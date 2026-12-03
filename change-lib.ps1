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

# C7 "Item boundaries" for a REQUIREMENT id R<n> or a CONTRACT id C<n> / C<n><letter>. Returns @{ Start; End } (0-based line indexes) or $null.
# A line inside a fenced code block never starts an item and never ends one.
function Find-ChangeItem([string[]]$DesignLines, [string]$Id) {
  $lines = @($DesignLines)
  $kind = Get-ChangeIdKind $Id
  if ($kind -ceq "") { return $null }
  $fenced = Get-ChangeFenceMask $lines
  if ($kind -ceq "contract") {
    # T55.1: C<n> starts at a line starting '### C<n>:' and runs to the line before the next '# ', '## ' or '### '
    # heading; C<n><letter> starts at '#### C<n><letter>:' and also stops at '#### '. Exact id: the colon ends it.
    $hashes = '###'; $stopRx = '^#{1,3} '
    if ($Id -cmatch '^C\d+[a-z]$') { $hashes = '####'; $stopRx = '^#{1,4} ' }
    $cStart = '^' + $hashes + ' ' + [regex]::Escape($Id) + ':'
    $s = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($fenced[$i]) { continue }
      if ($lines[$i] -cmatch $cStart) { $s = $i; break }
    }
    if ($s -lt 0) { return $null }
    $e = $lines.Count - 1
    for ($j = $s + 1; $j -lt $lines.Count; $j++) {
      if ($fenced[$j]) { continue }
      if ($lines[$j] -match $stopRx) { $e = $j - 1; break }
    }
    while ($e -gt $s -and [string]::IsNullOrWhiteSpace($lines[$e])) { $e-- }
    return @{ Start = $s; End = $e }
  }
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

# C7 "Format", the fence of a PROPOSAL: it OPENS with a line that is three or more backticks and nothing else, and is
# CLOSED by the NEXT line that is at least that many backticks and nothing else (trailing whitespace allowed), so a
# four-backtick fence may hold three-backtick ones. A fence that never closes runs to the end of the file.
# Backticks only: tildes open nothing. Returns Mask (bool[], the fence lines themselves count as inside), Opener (the
# line index a fence opens at, else -1) and Closer (the line index that closes it, -1 while open). An opener with no
# closer is listed in Unclosed.
function Get-ChangeProposalFences([string[]]$Lines) {
  $ls = @($Lines)
  $mask = New-Object 'bool[]' $ls.Count
  $opener = New-Object 'int[]' $ls.Count
  $closer = New-Object 'int[]' $ls.Count
  for ($k = 0; $k -lt $ls.Count; $k++) { $opener[$k] = -1; $closer[$k] = -1 }
  $unclosed = @()
  $open = 0; $openAt = -1
  for ($i = 0; $i -lt $ls.Count; $i++) {
    $t = ([string]$ls[$i]).TrimEnd()
    if ($open -eq 0) {
      if ($t -cmatch '^(`{3,})$') { $open = $Matches[1].Length; $openAt = $i; $mask[$i] = $true; $opener[$i] = $i }
    } else {
      $mask[$i] = $true
      if ($t -cmatch '^(`{3,})$' -and $Matches[1].Length -ge $open) { $closer[$openAt] = $i; $open = 0; $openAt = -1 }
    }
  }
  if ($open -ne 0) { $unclosed += $openAt }
  return [pscustomobject]@{ Mask = $mask; Opener = $opener; Closer = $closer; Unclosed = $unclosed }
}

# Drops the blank lines at the start and end of a block of lines; returns an array (possibly empty).
function Remove-ChangeBlankEdges([string[]]$Block) {
  $b = @($Block)
  $from = 0; $to = $b.Count - 1
  while ($from -le $to -and [string]::IsNullOrWhiteSpace($b[$from])) { $from++ }
  while ($to -ge $from -and [string]::IsNullOrWhiteSpace($b[$to])) { $to-- }
  if ($to -lt $from) { return ,@() }
  return ,@($b[$from..$to])
}
# C7 "Format": reads a proposal, never writes. Line indexes are 0-based into .Lines.
function Read-ChangeProposal([string]$Path) {
  $raw = [System.IO.File]::ReadAllText($Path)
  $eol = "`n"
  if ($raw.Contains("`r`n")) { $eol = "`r`n" }
  $lines = @($raw -split "`r?`n")
  $fences = Get-ChangeProposalFences $lines
  $pm = $fences.Mask
  $status = ""; $design = ""
  foreach ($l in $lines) {
    if ($status -eq "" -and $l -match '^Status:\s*(.*)$') { $status = $Matches[1].Trim() }
    if ($design -eq "" -and $l -match '^Design:\s*(\S.*)$') { $design = $Matches[1].Trim() }
  }
  $whatIdx = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if (-not $pm[$i] -and $lines[$i].TrimEnd() -ceq '## What changes') { $whatIdx = $i; break } }
  $whatEnd = $lines.Count
  if ($whatIdx -ge 0) {
    for ($i = $whatIdx + 1; $i -lt $lines.Count; $i++) { if (-not $pm[$i] -and $lines[$i] -match '^## ') { $whatEnd = $i; break } }
  }
  $ops = @()
  $other = @()
  if ($whatIdx -ge 0) {
    $i = $whatIdx + 1
    while ($i -lt $whatEnd) {
      $l = $lines[$i]
      if (-not $pm[$i] -and $l -cmatch '^### (MODIFIED|ADDED|REMOVED) ([RC]\d+[a-z]?)$') {
        $opName = $Matches[1]; $opId = $Matches[2]
        $j = $i + 1
        while ($j -lt $whatEnd -and ($pm[$j] -or $lines[$j] -notmatch '^###? ')) { $j++ }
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
        $contentFault = ""
        if ((Get-ChangeIdKind $opId) -ceq "contract" -and $opName -cne 'REMOVED') {
          # T55.1: the text of a contract is the CONTENT of the ONE fence under the heading (after the optional Base:).
          $first = -1
          for ($k = 0; $k -lt $text.Count; $k++) { if (-not [string]::IsNullOrWhiteSpace($text[$k])) { $first = $k; break } }
          $fenceAt = -1
          if ($first -ge 0) { $abs = $i + 1 + $textFrom + $first; if ($fences.Opener[$abs] -ge 0) { $fenceAt = $abs } }
          if ($fenceAt -lt 0) {
            $contentFault = "$opId has no fenced text - the text of a contract is ONE fenced block under the heading, its own heading line included (a line of four backticks, the text, four backticks)"
            $text = @()
          } else {
            $close = $fences.Closer[$fenceAt]
            if ($close -lt 0) {
              $contentFault = "$opId has a fence that is never closed - the closing line is at least as many backticks as the opening one"
              $text = @()
            } else {
              $stray = ""
              for ($k = $close + 1; $k -lt $j; $k++) { if (-not [string]::IsNullOrWhiteSpace($lines[$k])) { $stray = $lines[$k].TrimEnd(); break } }
              $content = @()
              if ($close - 1 -ge $fenceAt + 1) { $content = @($lines[($fenceAt + 1)..($close - 1)]) }
              $text = Remove-ChangeBlankEdges $content
              if ($stray -ne "") { $contentFault = "$opId has a line outside its fence: '$stray' - nothing but blank lines may follow the fence"; $text = @() }
            }
          }
        } else {
          $text = Remove-ChangeBlankEdges $text
        }
        $reason = ""; $migration = ""
        if ($opName -ceq 'REMOVED') {
          foreach ($tl in $text) {
            if ($reason -eq "" -and $tl -cmatch '^Reason: (.*\S.*)$') { $reason = $Matches[1].Trim() }
            elseif ($migration -eq "" -and $tl -cmatch '^Migration: (.*\S.*)$') { $migration = $Matches[1].Trim() }
          }
        }
        $ops += [pscustomobject]@{ Operation = $opName; Id = $opId; HeadingIndex = $i; BaseIndex = $baseIndex; Base = $base; BaseMalformed = $baseBad; Text = $text; Reason = $reason; Migration = $migration; ContentFault = $contentFault }
        $i = $j
        continue
      }
      if (-not $pm[$i] -and $l -match '^### ') { $other += $l.TrimEnd() }
      $i++
    }
  }
  # A marker line inside a fence is the contract's own text (C7's Format example quotes both), never the Impact block.
  $begin = -1; $end = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($pm[$i]) { continue }
    $t = $lines[$i].Trim()
    if ($begin -lt 0 -and $t.StartsWith('<!-- change-impact:begin')) { $begin = $i; continue }
    if ($begin -ge 0 -and $end -lt 0 -and $t -ceq '<!-- change-impact:end -->') { $end = $i; break }
  }
  return [pscustomobject]@{
    Path = $Path; Eol = $eol; Lines = $lines; Status = $status; Design = $design
    HasWhatChanges = ($whatIdx -ge 0); Operations = $ops; OtherHeadings = $other
    MarkerBegin = $begin; MarkerEnd = $end; UnclosedFences = @($fences.Unclosed)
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

# T55.3: the index of the last line that is not blank of the LAST '### C<n>:' item of the file (by position; a fenced
# line is no heading), or -1 when there is none.
function Get-ChangeLastContractEnd([string[]]$DesignLines) {
  $lines = @($DesignLines)
  $fenced = Get-ChangeFenceMask $lines
  $id = ""
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($fenced[$i]) { continue }
    if ($lines[$i] -cmatch '^### (C\d+):') { $id = $Matches[1] }
  }
  if ($id -ceq "") { return -1 }
  return (Find-ChangeItem $lines $id).End
}

# T46.28: the index of the last line that is not blank of a section ('## Requirements' or '## Contracts', found by its
# exact heading line after TrimEnd; a fenced line is no heading), BEFORE the next '## ' heading or the end of the file;
# the heading's own index when the section is empty; -1 when the heading is missing.
function Get-ChangeSectionEnd([string[]]$DesignLines, [string]$Heading) {
  $lines = @($DesignLines)
  $fenced = Get-ChangeFenceMask $lines
  $h = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($fenced[$i]) { continue }
    if ($lines[$i].TrimEnd() -ceq $Heading) { $h = $i; break }
  }
  if ($h -lt 0) { return -1 }
  $end = $lines.Count - 1
  for ($j = $h + 1; $j -lt $lines.Count; $j++) {
    if ($fenced[$j]) { continue }
    if ($lines[$j] -match '^## ') { $end = $j - 1; break }
  }
  while ($end -gt $h -and [string]::IsNullOrWhiteSpace($lines[$end])) { $end-- }
  return $end
}

# R50 tombstone test, keyed by the id's kind: is the item's FIRST line the one-line mark a REMOVED left?
function Test-ChangeTombstone([string[]]$ItemLines, [string]$Id) {
  $il = @($ItemLines)
  if ($il.Count -eq 0) { return $false }
  if ((Get-ChangeIdKind $Id) -ceq "requirement") {
    return ($il[0] -cmatch ('^\s*[-*]\s*' + [regex]::Escape($Id) + '\s*:\s*REMOVED \d{4}-\d{2}-\d{2} \(human\), change '))
  }
  if ((Get-ChangeIdKind $Id) -ceq "contract") {
    # C7: the heading over exactly ONE line (its body), which is a column-0 '- REMOVED <date> (human), change '.
    return ($il.Count -eq 2 -and $il[1] -cmatch '^- REMOVED \d{4}-\d{2}-\d{2} \(human\), change ')
  }
  return $false
}

# T55.1: the sub-contract ids ('C1a', 'C1b', ...) a '### C<n>' item holds, in file order. A fenced line is no heading.
function Get-ChangeSubContractIds([string[]]$DesignLines, [string]$Id) {
  $lines = @($DesignLines)
  if ($Id -cnotmatch '^C\d+$') { return @() }
  $item = Find-ChangeItem $lines $Id
  if ($null -eq $item) { return @() }
  $fenced = Get-ChangeFenceMask $lines
  $ids = @()
  for ($i = $item.Start + 1; $i -le $item.End; $i++) {
    if ($fenced[$i]) { continue }
    if ($lines[$i] -cmatch ('^#### (' + [regex]::Escape($Id) + '[a-z]):')) { $ids += $Matches[1] }
  }
  return $ids
}

# R50 own-id rule, keyed by the id's kind: the first non-blank line of the text is the item line of THIS id.
function Test-ChangeTextOwnId([string[]]$Text, [string]$Id) {
  $first = ""
  foreach ($t in @($Text)) { if (-not [string]::IsNullOrWhiteSpace($t)) { $first = $t; break } }
  if ((Get-ChangeIdKind $Id) -ceq "requirement") {
    return ($first -cmatch ('^\s*[-*]\s*(\[[ x]\]\s*)?' + [regex]::Escape($Id) + '\s*:'))
  }
  if ((Get-ChangeIdKind $Id) -ceq "contract") {
    # the heading of THIS id at its own level: '### C<n>:' or '#### C<n><letter>:' (exact id, exact level)
    $hashes = '###'; if ($Id -cmatch '^C\d+[a-z]$') { $hashes = '####' }
    return ($first -cmatch ('^' + $hashes + ' ' + [regex]::Escape($Id) + ':'))
  }
  return $false
}

# The plan both scripts use: operations with the item's place in the design and its recomputed hash, FAULTS
# (a proposal that is invalid) and STALE (a Base: that no longer matches; kept apart, change-impact keeps the line).
# change-apply reads Stale for its own cause and wording (T54.4).
function Get-ChangePlan([string]$ProjectDir, [string]$Name) {
  $faults = @()
  $stale = @()
  $problems = @()   # T57.2: Kind ('missing-id' | 'stale') and Id of the entries above, so doc-stats need not parse sentences
  $rel = "docs\changes\$Name\proposal.md"
  $propPath = Join-Path $ProjectDir $rel
  $plan = [pscustomobject]@{ Name = $Name; ProposalPath = $propPath; Proposal = $null; DesignPath = ""; DesignLines = @(); Operations = @(); Faults = @(); Stale = @(); Problems = @() }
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
  # T46.27: an unclosed fence is named by its line; it is the cause of a hidden ## What changes, so that message is not added.
  foreach ($u in @($prop.UnclosedFences)) { $faults += "unclosed fence at line $([int]$u + 1)" }
  if (-not $prop.HasWhatChanges -and @($prop.UnclosedFences).Count -eq 0) { $faults += "the proposal has no ## What changes section" }
  foreach ($h in $prop.OtherHeadings) { $faults += "unrecognised level-3 heading under ## What changes: $h" }
  if ($prop.HasWhatChanges -and $prop.Operations.Count -eq 0 -and $prop.OtherHeadings.Count -eq 0) { $faults += "the proposal has no operation under ## What changes" }
  $designOk = ($plan.DesignPath -ne "" -and (Test-Path -LiteralPath $plan.DesignPath -PathType Leaf))
  $ops = @()
  # T55.1: a proposal that names a contract AND one of its own sub-contracts, in any two operations, is invalid.
  $cids = @($prop.Operations | ForEach-Object { $_.Id } | Where-Object { $_ -cmatch '^C\d+[a-z]?$' } | Sort-Object -Unique)
  foreach ($parent in @($cids | Where-Object { $_ -cmatch '^C\d+$' })) {
    foreach ($sub in @($cids | Where-Object { $_ -cmatch ('^' + $parent + '[a-z]$') })) {
      $faults += "$parent and ${sub}: a proposal cannot name a contract and one of its own sub-contracts"
    }
  }
  foreach ($op in $prop.Operations) {
    $item = $null; $hash = ""
    $id = $op.Id; $verb = $op.Operation
    if (@($prop.Operations | Where-Object { $_.Id -ceq $id }).Count -gt 1 -and (@($ops | Where-Object { $_.Id -ceq $id }).Count -eq 0)) {
      $faults += "$id appears under two operations - one id, one operation"
    }
    $tomb = $false
    if ($designOk) {
      $item = Find-ChangeItem $plan.DesignLines $id
      if ($null -ne $item) { $tomb = (Test-ChangeTombstone @($plan.DesignLines[$item.Start..$item.End]) $id) }
      if ($verb -ceq "ADDED") {
        if ($null -ne $item -and $tomb) { $faults += "$id was removed; an id is never reused" }
        elseif ($null -ne $item) { $faults += "$id is already in use in $($prop.Design) - an ADDED needs a free id" }
        elseif ($id -cmatch '^R\d+$' -and (Get-ChangeLastItemEnd $plan.DesignLines) -lt 0 -and (Get-ChangeSectionEnd $plan.DesignLines '## Requirements') -lt 0) {
          $faults += "${id}: $($prop.Design) has no ## Requirements section - an ADDED requirement goes under it"
        }
        elseif ($id -cmatch '^C\d+$' -and (Get-ChangeLastContractEnd $plan.DesignLines) -lt 0 -and (Get-ChangeSectionEnd $plan.DesignLines '## Contracts') -lt 0) {
          $faults += "${id}: $($prop.Design) has no ## Contracts section - an ADDED contract goes under it"
        }
        elseif ($id -cmatch '^(C\d+)[a-z]$') {
          # a lettered id needs a parent C<n> that exists and is not a tombstone
          $par = $Matches[1]
          $pItem = Find-ChangeItem $plan.DesignLines $par
          if ($null -eq $pItem) { $faults += "${id}: the parent $par does not exist in $($prop.Design) - an ADDED lettered id needs its parent" }
          elseif (Test-ChangeTombstone @($plan.DesignLines[$pItem.Start..$pItem.End]) $par) { $faults += "${id}: $par was removed; no lettered id under a removed $par is ever free" }
        }
        $item = $null
      } elseif ($null -eq $item) {
        $faults += "$id is not in $($prop.Design) - a $verb needs an item that exists"
        $problems += [pscustomobject]@{ Kind = 'missing-id'; Id = $id }
      } elseif ($tomb) {
        $faults += "$id was removed; a tombstone is neither modified nor removed"
      } else {
        $hash = Get-ChangeBaseHash @($plan.DesignLines[$item.Start..$item.End])
        if ($op.BaseMalformed) { $faults += "$id has a Base: line that is not 12 lower-case hex digits" }
        elseif ($op.Base -ne "" -and $op.Base -cne $hash) {
          $stale += "$id is stale: Base $($op.Base) no longer matches the design ($hash)"
          $problems += [pscustomobject]@{ Kind = 'stale'; Id = $id }
        }
      }
    }
    if ($verb -ceq "REMOVED") {
      if ($op.Reason -eq "") { $faults += "$id has no Reason: - a REMOVED carries a Reason: line" }
      if ($op.Migration -eq "") { $faults += "$id has no Migration: - a REMOVED carries a Migration: line" }
    } else {
      $what = "item line"; if ((Get-ChangeIdKind $id) -ceq "contract") { $what = "heading" }
      if ($op.ContentFault -ne "") { $faults += $op.ContentFault }
      elseif ($op.Text.Count -eq 0) { $faults += "$id has no text - a $verb carries the complete text of the item" }
      elseif (-not (Test-ChangeTextOwnId $op.Text $id)) { $faults += "${id}: the text must begin with the $what of $id" }
    }
    $ops += [pscustomobject]@{ Operation = $op.Operation; Id = $op.Id; HeadingIndex = $op.HeadingIndex; BaseIndex = $op.BaseIndex; Base = $op.Base; Text = $op.Text; Reason = $op.Reason; Migration = $op.Migration; Item = $item; Hash = $hash }
  }
  $plan.Operations = $ops
  $plan.Faults = $faults
  $plan.Stale = $stale
  $plan.Problems = $problems
  return $plan
}

# T57.3: the story ids (S<n>) on the Impact block's line "DONE work to review:" of a parsed proposal. Task ids need no decision.
function Get-ChangeReviewStories($Proposal) {
  $ids = @()
  if ($Proposal.MarkerBegin -lt 0 -or $Proposal.MarkerEnd -lt 0) { return ,@() }
  for ($i = $Proposal.MarkerBegin + 1; $i -lt $Proposal.MarkerEnd; $i++) {
    if ($Proposal.Lines[$i] -cmatch '^DONE work to review:(.*)$') {
      foreach ($m in [regex]::Matches($Matches[1], '(?<![A-Za-z0-9])S\d+(?![A-Za-z0-9])')) { if ($ids -notcontains $m.Value) { $ids += $m.Value } }
      break
    }
  }
  return ,$ids
}

# T57.3: the lines of the section "## Follow-up" that stand AFTER the end marker (up to the next "## " heading).
function Get-ChangeFollowUpLines($Proposal) {
  $out = @()
  if ($Proposal.MarkerEnd -lt 0) { return ,@() }
  $in = $false
  for ($i = $Proposal.MarkerEnd + 1; $i -lt $Proposal.Lines.Count; $i++) {
    $l = [string]$Proposal.Lines[$i]
    if ($l.TrimEnd() -ceq '## Follow-up') { $in = $true; continue }
    if ($in -and $l -match '^## ') { break }
    if ($in) { $out += $l.TrimEnd() }
  }
  return ,$out
}

# T57.3: true when a task of story $StoryId in $TasksText (TASKS.md or docs\archive\TASKS-S<n>.md: a heading
# '### [ ] T<n> - ...   (Story S<n>)' then its '- **Refs:**' line) has a Refs line holding 'change <Name>' as a whole name.
function Test-ChangeReworkTask([string]$TasksText, [string]$StoryId, [string]$Name) {
  if (-not $TasksText) { return $false }
  $inStory = $false
  $rx = '(?<![A-Za-z0-9])change ' + [regex]::Escape($Name) + '(?![A-Za-z0-9-])'
  foreach ($l in @($TasksText -split "`r?`n")) {
    if ($l -match '^###\s') { $inStory = ($l -cmatch ('\(Story ' + [regex]::Escape($StoryId) + '\)\s*$')); continue }
    if ($inStory -and $l -match '^\s*-\s*\*\*Refs:\*\*' -and $l -cmatch $rx) { return $true }
  }
  return $false
}

# T57.3: true when one of $FollowUpLines (from Get-ChangeFollowUpLines) is the exact C7 no-rework shape for story $StoryId:
# '- <YYYY-MM-DD> S<n>: no rework - <reason>'.
function Test-ChangeNoRework($FollowUpLines, [string]$StoryId) {
  $rx = '^- \d{4}-\d{2}-\d{2} ' + [regex]::Escape($StoryId) + ': no rework - \S'
  foreach ($fl in @($FollowUpLines)) { if ([string]$fl -cmatch $rx) { return $true } }
  return $false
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
