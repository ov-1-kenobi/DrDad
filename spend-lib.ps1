# spend-lib.ps1 - dot-sourced library (S85, contract C14). No work at load.
#
# The one home of the spend arithmetic: the raw-line roll-up (C14 (c)3-4), the estimated cost (C14 (e)), the
# summary line in C14's key order and the story-close EVIDENCE line (C14 (f)). close-unit's unit line (T85.4)
# and story line (T85.9) both call it; there must never be a second copy of this arithmetic.
# PURE: reads nothing but its arguments, writes no file, starts no process, touches no environment variable.
# Every function has an INLINE parameter list (a dot-sourced library has no script-level param block).

# Ordered string of a dollar value as C14 spells it: rounded to 4 places, plain digits, no exponent.
function Format-SpendDollar($x) {
  if ($null -eq $x) { return 'n/a' }
  return ([math]::Round([double]$x, 4)).ToString('0.####', [Globalization.CultureInfo]::InvariantCulture)
}

# A JSON string literal: backslash, quote, control characters and anything non-ASCII escaped.
function ConvertTo-SpendJsonString([string]$s) {
  $sb = New-Object System.Text.StringBuilder
  [void]$sb.Append('"')
  foreach ($ch in $s.ToCharArray()) {
    $c = [int]$ch
    if ($ch -eq '\') { [void]$sb.Append('\\') }
    elseif ($ch -eq '"') { [void]$sb.Append('\"') }
    elseif ($c -lt 32 -or $c -gt 126) { [void]$sb.Append(('\u{0:x4}' -f $c)) }
    else { [void]$sb.Append($ch) }
  }
  [void]$sb.Append('"')
  return $sb.ToString()
}

# The raw lines that parse; an empty or corrupt line is skipped.
function ConvertFrom-SpendJsonl([string[]]$lines) {
  $out = @()
  foreach ($l in @($lines)) {
    if ([string]::IsNullOrWhiteSpace($l)) { continue }
    try { $o = $l | ConvertFrom-Json -ErrorAction Stop } catch { continue }
    if ($null -ne $o) { $out += $o }
  }
  return ,$out
}

# A ts as C14 writes it (UTC, Z, whole seconds), or $null.
function ConvertTo-SpendTime($ts) {
  if ($null -eq $ts) { return $null }
  $d = [datetime]::MinValue
  if ([datetime]::TryParseExact([string]$ts, "yyyy-MM-dd'T'HH:mm:ss'Z'", [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal -bor [Globalization.DateTimeStyles]::AdjustToUniversal, [ref]$d)) { return $d }
  return $null
}

# Move unknown_calls to the last key, and drop it when it is not > 0.
function Set-SpendUnknownLast($entry) {
  if ($entry.Contains('unknown_calls')) {
    $n = $entry['unknown_calls']
    $entry.Remove('unknown_calls')
    if ($n -gt 0) { $entry['unknown_calls'] = $n }
  }
}

# Raw lines since a ts -> the C14 (c)4 cloud / local maps.
function Get-SpendRollup([object[]]$raw, [string]$since) {
  $cloud = [ordered]@{}
  $local = [ordered]@{}
  $sinceT = $null
  if ($since) { $sinceT = ConvertTo-SpendTime $since }
  foreach ($o in @($raw)) {
    if ($null -eq $o) { continue }
    $t = ConvertTo-SpendTime $o.ts
    if ($null -eq $t) { continue }
    if ($null -ne $sinceT -and -not ($t -gt $sinceT)) { continue }
    if ($o.kind -eq 'cloud') {
      if (-not $o.model) { continue }
      $k = [string]$o.model
      if (-not $cloud.Contains($k)) { $cloud[$k] = [ordered]@{ msgs = [long]0; in = [long]0; out = [long]0; cache_read = [long]0; cache_create = [long]0 } }
      $e = $cloud[$k]
      $e['msgs'] = $e['msgs'] + 1
      foreach ($f in @('in', 'out', 'cache_read', 'cache_create')) {
        $v = $o.PSObject.Properties[$f]
        if ($null -ne $v -and $null -ne $v.Value) { $e[$f] = $e[$f] + [long]$v.Value }
      }
    }
    elseif ($o.kind -eq 'local') {
      if (-not $o.model) { continue }
      $k = ([string]$o.server) + '/' + ([string]$o.model)
      if (-not $local.Contains($k)) { $local[$k] = [ordered]@{ calls = [long]0; ok = [long]0; in = [long]0; out = [long]0; ms = [long]0; unknown_calls = [long]0 } }
      $e = $local[$k]
      $e['calls'] = $e['calls'] + 1
      if ($o.ok -eq $true) { $e['ok'] = $e['ok'] + 1 }
      $unknown = $false
      foreach ($f in @('in', 'out')) {
        $v = $o.PSObject.Properties[$f]
        if ($null -eq $v -or $null -eq $v.Value) { $unknown = $true } else { $e[$f] = $e[$f] + [long]$v.Value }
      }
      $m = $o.PSObject.Properties['ms']
      if ($null -ne $m -and $null -ne $m.Value) { $e['ms'] = $e['ms'] + [long]$m.Value }
      if ($unknown) { $e['unknown_calls'] = $e['unknown_calls'] + 1 }
    }
  }
  foreach ($k in @($local.Keys)) { Set-SpendUnknownLast $local[$k] }
  return @{ cloud = $cloud; local = $local }
}

# Parsed summary lines -> the same two maps, every field summed (the story line, T85.9).
function Merge-SpendMaps([object[]]$summaryLines) {
  $res = @{ cloud = [ordered]@{}; local = [ordered]@{} }
  foreach ($line in @($summaryLines)) {
    if ($null -eq $line) { continue }
    foreach ($which in @('cloud', 'local')) {
      $map = $line.PSObject.Properties[$which]
      if ($null -eq $map -or $null -eq $map.Value) { continue }
      foreach ($entry in $map.Value.PSObject.Properties) {
        if (-not $res[$which].Contains($entry.Name)) { $res[$which][$entry.Name] = [ordered]@{} }
        $dst = $res[$which][$entry.Name]
        foreach ($fld in $entry.Value.PSObject.Properties) {
          $n = 0
          if ($null -ne $fld.Value) { $n = [long]$fld.Value }
          if ($dst.Contains($fld.Name)) { $dst[$fld.Name] = $dst[$fld.Name] + $n } else { $dst[$fld.Name] = [long]$n }
        }
      }
    }
  }
  foreach ($k in @($res.local.Keys)) { Set-SpendUnknownLast $res.local[$k] }
  return $res
}

# One price of one model from the parsed spend-prices.json, or $null (absent model, absent field, null).
function Get-SpendPrice($prices, [string]$model, [string]$field) {
  if ($null -eq $prices -or [string]::IsNullOrEmpty($model)) { return $null }
  $ms = $prices.PSObject.Properties['models']
  if ($null -eq $ms -or $null -eq $ms.Value) { return $null }
  $mp = $ms.Value.PSObject.Properties[$model]
  if ($null -eq $mp -or $null -eq $mp.Value) { return $null }
  $fp = $mp.Value.PSObject.Properties[$field]
  if ($null -eq $fp) { return $null }
  return $fp.Value
}

# C14 (e): cloud_est, local_would_have_cost_est, prices_as_of, then missing_prices only when non-empty.
function Get-SpendUsd($cloud, $local, $prices) {
  $missing = @()
  $total = [double]0
  foreach ($m in @($cloud.Keys)) {
    $e = $cloud[$m]
    $sum = [double]0
    $bad = $false
    foreach ($f in @('in', 'out', 'cache_read', 'cache_create')) {
      $tokens = [double]$e[$f]
      if ($tokens -le 0) { continue }
      $p = Get-SpendPrice $prices $m $f
      if ($null -eq $p) { $bad = $true } else { $sum += $tokens * [double]$p }
    }
    if ($bad) { $missing += $m } else { $total += $sum / 1e6 }
  }
  $cloudEst = $null
  if ($missing.Count -eq 0) { $cloudEst = [math]::Round($total, 4) }

  $localEst = $null
  $ref = $null
  $asOf = $null
  if ($null -ne $prices) {
    $rp = $prices.PSObject.Properties['reference_model']
    if ($null -ne $rp) { $ref = $rp.Value }
    $ap = $prices.PSObject.Properties['as_of']
    if ($null -ne $ap) { $asOf = $ap.Value }
  }
  if ($ref) {
    $inTok = [double]0; $outTok = [double]0
    foreach ($k in @($local.Keys)) { $inTok += [double]$local[$k]['in']; $outTok += [double]$local[$k]['out'] }
    $pin = Get-SpendPrice $prices ([string]$ref) 'in'
    $pout = Get-SpendPrice $prices ([string]$ref) 'out'
    $present = $null -ne $prices.PSObject.Properties['models'] -and $null -ne $prices.models -and $null -ne $prices.models.PSObject.Properties[[string]$ref]
    $usable = $present
    if ($inTok -gt 0 -and $null -eq $pin) { $usable = $false }
    if ($outTok -gt 0 -and $null -eq $pout) { $usable = $false }
    if ($usable) {
      $x = [double]0
      if ($inTok -gt 0) { $x += $inTok * [double]$pin }
      if ($outTok -gt 0) { $x += $outTok * [double]$pout }
      $localEst = [math]::Round($x / 1e6, 4)
    }
  }

  $usd = [ordered]@{ cloud_est = $cloudEst; local_would_have_cost_est = $localEst; prices_as_of = $asOf }
  if ($missing.Count -gt 0) { $usd['missing_prices'] = $missing }
  return $usd
}

# One map -> its JSON text, fields as plain digits.
function ConvertTo-SpendMapJson($map) {
  $parts = @()
  foreach ($k in @($map.Keys)) {
    $fields = @()
    foreach ($f in @($map[$k].Keys)) { $fields += ((ConvertTo-SpendJsonString $f) + ':' + ([long]$map[$k][$f]).ToString([Globalization.CultureInfo]::InvariantCulture)) }
    $parts += ((ConvertTo-SpendJsonString $k) + ':{' + ($fields -join ',') + '}')
  }
  return '{' + ($parts -join ',') + '}'
}

# ONE JSON line in C14 (c)4's key order, built by hand. story only for kind unit; partial only when asked.
function Format-SpendSummaryLine([string]$kind, [string]$id, [string]$story, [string]$ts, $maps, $usd, [bool]$partial) {
  $s = '{"v":1,"ts":' + (ConvertTo-SpendJsonString $ts) + ',"kind":' + (ConvertTo-SpendJsonString $kind) + ',"id":' + (ConvertTo-SpendJsonString $id)
  if ($kind -eq 'unit') { $s += ',"story":' + (ConvertTo-SpendJsonString $story) }
  $s += ',"cloud":' + (ConvertTo-SpendMapJson $maps.cloud) + ',"local":' + (ConvertTo-SpendMapJson $maps.local)
  $asOf = 'null'
  if ($null -ne $usd['prices_as_of']) { $asOf = ConvertTo-SpendJsonString ([string]$usd['prices_as_of']) }
  $u = '{"cloud_est":' + (Format-SpendDollarJson $usd['cloud_est']) + ',"local_would_have_cost_est":' + (Format-SpendDollarJson $usd['local_would_have_cost_est']) + ',"prices_as_of":' + $asOf
  if ($usd.Contains('missing_prices')) {
    $names = @(); foreach ($n in @($usd['missing_prices'])) { $names += (ConvertTo-SpendJsonString ([string]$n)) }
    $u += ',"missing_prices":[' + ($names -join ',') + ']'
  }
  $s += ',"usd":' + $u + '}'
  if ($partial) { $s += ',"partial":true' }
  return $s + '}'
}

# A dollar value as JSON: the number, or null.
function Format-SpendDollarJson($x) {
  if ($null -eq $x) { return 'null' }
  return Format-SpendDollar $x
}

# C14 (f): the story-close EVIDENCE line from a parsed summary line.
function Format-SpendEvidenceLine($line) {
  $cin = [long]0; $cout = [long]0; $lin = [long]0; $lout = [long]0; $calls = [long]0
  if ($null -ne $line.cloud) { foreach ($e in $line.cloud.PSObject.Properties) { $cin += [long]$e.Value.in; $cout += [long]$e.Value.out } }
  if ($null -ne $line.local) { foreach ($e in $line.local.PSObject.Properties) { $lin += [long]$e.Value.in; $lout += [long]$e.Value.out; $calls += [long]$e.Value.calls } }
  $asOf = 'no prices'
  if ($line.usd -and $line.usd.prices_as_of) { $asOf = [string]$line.usd.prices_as_of }
  $cx = $null; $lx = $null
  if ($line.usd) { $cx = $line.usd.cloud_est; $lx = $line.usd.local_would_have_cost_est }
  return ('Spend (estimate, {0}): cloud in/out {1}/{2} tokens, ~${3}; local in/out {4}/{5} tokens ({6} calls), would-have-cost ~${7}.' -f $asOf, $cin, $cout, (Format-SpendDollar $cx), $lin, $lout, $calls, (Format-SpendDollar $lx))
}
