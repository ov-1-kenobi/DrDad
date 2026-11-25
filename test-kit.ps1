# test-kit.ps1 - the kit's own test suite. Runs WITHOUT Ollama, a GPU, or network (after restore), so it
# works in CI. This is the safety net for editing prompt files: it catches the bug classes that actually
# bit us - stale uninstall lists, agents referenced but not installed, commands that forget to name the
# Task tool, non-ASCII creeping in, scaffold/upgrade/close-unit regressions.
#
#   test-kit.ps1              full suite
#   test-kit.ps1 -SkipBuild   skip the dotnet build + MCP tests (fast doc/script-only pass)
#
# A case that runs nothing calls `Skip-Case "<reason>"` (never a bare `return`, which counts as PASS);
# `-NeedsBuild` turns that skip into a FAIL on a full run.
#
# Exit code 0 = all passed, 1 = at least one failure.

# CmdletBinding so a MISTYPED parameter is an ERROR. A script with a plain param() block is not an
# ADVANCED function, so PowerShell silently drops unmatched arguments into $args instead of failing:
# `-Path C:\x` on a script whose parameter is -ProjectDir ran against the DEFAULT (the current
# directory). That is how a stray scaffold - CLAUDE.md, .mcp.json, docs\, git init - landed in the
# wrong folder. These scripts are invoked by MODELS, which typo parameter names.
[CmdletBinding()]
param([switch]$SkipBuild)
$ErrorActionPreference = "Stop"
$kit = $PSScriptRoot
$script:pass = 0
$script:fail = 0
$script:skip = 0
$script:failures = New-Object System.Collections.Generic.List[string]
# assigned here because 17 cases above its old position (in the scripts section) read it and saw $null
$haveGit = [bool](Get-Command git -ErrorAction SilentlyContinue)
# 0.60.0: project pre-commit hooks (v2) and .mcp.json find the kit through DAD_HOME. On a dev machine that
# variable names the INSTALLED kit, so without this every fixture commit would run the installed copy's
# hook scripts instead of the ones being tested. Process-scoped; the machine's User value is never touched.
$env:DAD_HOME = $kit
# 0.60.0 (issue 16): close-unit and dad-doctor WARN when the shell is elevated. Pin the probe so results do
# not depend on how the suite happened to be launched; the one case about the warning sets it to 1 itself.
$env:DAD_ASSUME_ELEVATED = '0'
# S47 (review of 2026-11-24): with NoDefaultCurrentDirectoryInExePath set, cmd.exe does not run a bare name
# from the current folder. The S21 AC5 fixture did exactly that and failed on the reviewer's machine; a
# literal '.' entry in PATH hides it (measured on the dev machine: the variable is 1 there and the bare
# name still ran). So both are pinned and a bare-name fixture now fails everywhere, not on one machine.
# Process-scoped; the machine's values are never touched.
$env:NoDefaultCurrentDirectoryInExePath = '1'
$env:Path = (($env:Path -split ';') | Where-Object { $_ -ne '.' -and $_ -ne '' }) -join ';'

function Test-Case([string]$name, [scriptblock]$body) {
  # Child processes (git, dotnet, the exe) write notices to stderr. If the suite's own stderr is being
  # captured/merged (CI, or a '2>&1' pipeline), PS 5.1 turns those into NativeCommandError records - which
  # ErrorActionPreference=Stop would treat as a test failure. Verdicts come from Assert, so relax it here.
  $prev = $ErrorActionPreference
  $ErrorActionPreference = "Continue"
  try {
    & $body
    $script:pass++
    Write-Host ("  PASS  " + $name) -ForegroundColor DarkGreen
  } catch {
    $msg = [string]$_.Exception.Message
    if ($msg.StartsWith("__DAD_SKIP__:")) {
      $script:skip++
      Write-Host ("  SKIP  " + $name + " - " + $msg.Substring("__DAD_SKIP__:".Length)) -ForegroundColor Yellow
    } else {
      $script:fail++
      $script:failures.Add("$name -> $($_.Exception.Message)")
      Write-Host ("  FAIL  " + $name + " -> " + $_.Exception.Message) -ForegroundColor Red
    }
  } finally { $ErrorActionPreference = $prev }
}
# Untyped $cond on purpose: a [bool] parameter in PS 5.1 refuses strings ("accepts only Boolean values
# and numbers"), so Assert ($someString) would fail the TEST rather than evaluate truthiness.
function Assert($cond, [string]$msg) { if (-not $cond) { throw $msg } }
# S21: a case that runs nothing declares it - the reason is REQUIRED. The skip travels as an exception
# (Test-Case sorts outcomes by try/catch), so call it BEFORE any try/catch of the case's own. -NeedsBuild:
# on a FULL run the build step just ran, so a missing built artifact is a real defect -> FAIL, not SKIP.
function Skip-Case([string]$Reason, [switch]$NeedsBuild) {
  if ([string]::IsNullOrWhiteSpace($Reason)) { throw "Skip-Case needs a reason" }
  if ($NeedsBuild -and -not $SkipBuild) { throw "built artifact missing on a FULL run (the build step just ran): $Reason" }
  throw ("__DAD_SKIP__:" + $Reason)
}
function New-Sandbox { $p = Join-Path $env:TEMP ("dadkit_t_" + [guid]::NewGuid().ToString("N").Substring(0,8)); New-Item -ItemType Directory -Force $p | Out-Null; return $p }
function Remove-Sandbox([string]$p) {
  if (-not (Test-Path $p)) { return }
  Get-ChildItem $p -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object { try { $_.Attributes = 'Normal' } catch {} }
  try { [System.IO.Directory]::Delete($p, $true) } catch {}
}
# S47: what an installer run wrote into a sandbox profile $h, apart from AppData - the powershell.exe host
# itself creates an empty AppData\Roaming under a fresh USERPROFILE, and that is not an install write.
# $h descends from $env:TEMP, which is in 8.3 SHORT form on a machine whose user name is longer than 8
# characters (C:\Users\KOVERM~1\...), while Get-ChildItem's FullName is always the LONG form. So the
# profile path is normalised ONCE and the long form is used both to enumerate and to compare.
function Get-SandboxWrites([string]$h) {
  $long = (Get-Item -LiteralPath $h).FullName
  $appData = Join-Path $long "AppData"
  Get-ChildItem -LiteralPath $long -Force -Recurse | Where-Object { $_.FullName -ne $appData -and $_.FullName -notlike (Join-Path $long "AppData\*") }
}
function Get-KitFiles([string[]]$include) {
  Get-ChildItem $kit -Recurse -File -Include $include | Where-Object {
    $parts = $_.FullName.Split([char]92)
    # 'examples' excludes examples\cms3: a dotnet-publish BUILD ARTIFACT from a separate project, containing
    # vendored third-party files (e.g. jquery-validation's own LICENSE.md, real non-ASCII license text) and
    # generated JSON (CMS.deps.json etc.) - not kit-authored text, same reasoning as bin/obj/_tempReference.
    ($parts -notcontains 'bin') -and ($parts -notcontains 'obj') -and ($parts -notcontains '__pycache__') -and
    ($parts -notcontains '_tempReference') -and ($parts -notcontains '.claude') -and ($parts -notcontains '.git') -and
    ($parts -notcontains 'examples') -and
    # _tmp is the kit's own gitignored scratch folder: a pasted report or a downloaded document there is not
    # kit text, and it failed the ASCII check for the whole suite (0.61.0).
    ($parts -notcontains '_tmp')
  }
}
# The dev-path placeholder the committed config files carry and install.ps1 rewrites (DESIGN R8), under the
# current product name and under the previous one - which the installer and dad-doctor still recognise. The
# previous name is built by concatenation, so the suite's own text never spells it ('S52 AC1' sweeps this file).
$kitDevPath    = 'C:\Projects\Claude\MCP\DrDad'
$kitDevPathPre = 'C:\Projects\Claude\MCP\' + 'DAD' + '-kit'

Write-Host "== DrDad test suite ==" -ForegroundColor Cyan

# A NEVER-BUILT tree (a fresh clone, an unpacked release zip): six cases above the server section need
# local-tools.exe and failed with "built artifact missing on a FULL run" although the build case, far below
# them, then passed - found by running the suite from an unpacked 0.60.0 package. Build once up front when
# the exe is absent. "local-tools builds (Release)" in the server section remains the verdict on the build.
if (-not $SkipBuild -and (Get-Command dotnet -ErrorAction SilentlyContinue) -and
    -not (Test-Path (Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"))) {
  Write-Host "(first full run on this tree: building local-tools once, so the cases that need it can run)" -ForegroundColor DarkGray
  $prevEapBuild = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try { dotnet build (Join-Path $kit "local-tools\local-tools.csproj") -c Release --nologo -v q *> $null } catch { }
  finally { $ErrorActionPreference = $prevEapBuild }
}
# ---------------------------------------------------------------- static hygiene
Write-Host "-- static --" -ForegroundColor Cyan

Test-Case "all .ps1 parse" {
  foreach ($f in Get-KitFiles @('*.ps1')) {
    $errs = $null
    [System.Management.Automation.Language.Parser]::ParseFile($f.FullName, [ref]$null, [ref]$errs) | Out-Null
    Assert ($errs.Count -eq 0) "$($f.Name): $($errs[0].Message)"
  }
}

# S47 AC4: the standing guard for the strict-shell pin at the top of this file. Without the pin a fixture
# that runs a bare name through cmd /c passes on a machine with '.' in PATH and fails on one that sets
# NoDefaultCurrentDirectoryInExePath - this case fails if either half of the pin is removed. Since the pin
# every case runs with the variable SET, so the unset half of AC4 is held here too: a child cmd.exe clears
# the variable for itself and must still run the .\ form.
Test-Case "S47 AC4: the suite runs in the strict shell - cmd.exe does not run a bare name from the current folder" {
  $sb = New-Sandbox
  try {
    @('@echo off', 'echo RAN-OK') | Set-Content "$sb\probe.cmd" -Encoding ASCII
    Push-Location $sb
    try {
      # the bare form writes "is not recognized" to stderr; Test-Case has already relaxed ErrorActionPreference
      $bare = (cmd /c "probe.cmd" 2>&1 | Out-String)
      $dotted = (cmd /c ".\probe.cmd" 2>&1 | Out-String)
      # the variable is cleared by 'set' INSIDE the child cmd.exe, so only that child's environment changes
      # and nothing has to be restored here; the child says VAR-UNSET so a clear that did not take is visible
      $dottedUnset = (cmd /c "set NoDefaultCurrentDirectoryInExePath=& (if not defined NoDefaultCurrentDirectoryInExePath echo VAR-UNSET) & .\probe.cmd" 2>&1 | Out-String)
    } finally { Pop-Location }
    Assert ($bare -notmatch 'RAN-OK') "cmd.exe ran a bare 'probe.cmd' from the current folder: the strict-shell pin at the top of the suite is gone or ineffective - a bare-name fixture would pass here and fail on a machine that sets NoDefaultCurrentDirectoryInExePath"
    Assert ($dotted -match 'RAN-OK') "cmd.exe did not run '.\probe.cmd' from the current folder: $dotted"
    Assert ($dottedUnset -match 'VAR-UNSET') "the child cmd.exe still had NoDefaultCurrentDirectoryInExePath, so the unset half of AC4 was not exercised: $dottedUnset"
    Assert ($dottedUnset -match 'RAN-OK') "cmd.exe did not run '.\probe.cmd' with NoDefaultCurrentDirectoryInExePath unset - the .\ form has to run with the variable set and with it unset: $dottedUnset"
    Assert ($env:NoDefaultCurrentDirectoryInExePath -eq '1') "clearing the variable in the child cmd.exe changed it for the suite's own process"
  } finally { Remove-Sandbox $sb }
  # the behaviour above is the point; these two say WHICH half of the pin went missing
  Assert ($env:NoDefaultCurrentDirectoryInExePath -eq '1') "NoDefaultCurrentDirectoryInExePath is '$env:NoDefaultCurrentDirectoryInExePath', expected '1' - the strict-shell pin at the top of the suite is gone"
  $dots = @(($env:Path -split ';') | Where-Object { $_ -eq '.' })
  Assert ($dots.Count -eq 0) "PATH holds $($dots.Count) literal '.' entr(ies) - the strict-shell pin at the top of the suite no longer drops them"
  # a shell that already HAS the variable (the dev machine does) or has no '.' in PATH satisfies everything
  # above without the pin, so the pin lines themselves are checked too (this running file, at line start)
  $self = [System.IO.File]::ReadAllText($PSCommandPath)
  Assert ($self -match "(?m)^\`$env:NoDefaultCurrentDirectoryInExePath = '1'\s*`$") "the suite no longer sets NoDefaultCurrentDirectoryInExePath for its own process - this shell happens to have it, another will not"
  Assert ($self -match "(?m)^\`$env:Path = .*-ne '\.'.*-join ';'\s*`$") "the suite no longer drops '.' from PATH for its own process - this shell happens to have none, another will"
}

# S31: a Test-Case guard that reads a variable assigned only LATER in the file sees $null, so
# `if (-not $x) { return }` returns early and the case counts as a PASS that ran nothing (17 cases did
# this with $haveGit). Returns one string per violation; takes TEXT so a seeded violation can be tested.
function Find-EarlyGuardViolations([string]$text) {
  $errs = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$errs)
  $assigned = @{}   # unqualified variable name -> lowest line of a top-level assignment (0 = script parameter)
  if ($ast.ParamBlock) { foreach ($pa in $ast.ParamBlock.Parameters) { $assigned[($pa.Name.VariablePath.UserPath -replace "^[A-Za-z]+:", "")] = 0 } }
  $stmts = @()
  if ($ast.EndBlock) { $stmts = @($ast.EndBlock.Statements) }
  foreach ($s in $stmts) {
    if ($s -is [System.Management.Automation.Language.AssignmentStatementAst]) {
      $left = $s.Left
      while ($left -is [System.Management.Automation.Language.ConvertExpressionAst]) { $left = $left.Child }
      if ($left -is [System.Management.Automation.Language.VariableExpressionAst]) {
        $n = ($left.VariablePath.UserPath -replace "^[A-Za-z]+:", "")
        if (-not $assigned.ContainsKey($n) -or $s.Extent.StartLineNumber -lt $assigned[$n]) { $assigned[$n] = $s.Extent.StartLineNumber }
      }
    }
  }
  $out = New-Object System.Collections.Generic.List[string]
  foreach ($s in $stmts) {
    if ($s -isnot [System.Management.Automation.Language.PipelineAst]) { continue }
    $cmd = $s.PipelineElements[0]
    if ($cmd -isnot [System.Management.Automation.Language.CommandAst]) { continue }
    if ($cmd.CommandElements[0].Extent.Text -ne "Test-Case") { continue }
    $sb = $cmd.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.ScriptBlockExpressionAst] } | Select-Object -First 1
    if (-not $sb) { continue }
    $caseName = if ($cmd.CommandElements.Count -gt 1) { $cmd.CommandElements[1].Extent.Text } else { "?" }
    if (-not $sb.ScriptBlock.EndBlock) { continue }
    foreach ($st in $sb.ScriptBlock.EndBlock.Statements) {
      if ($st -isnot [System.Management.Automation.Language.IfStatementAst]) { continue }
      $cond = $st.Clauses[0].Item1
      if ($cond -isnot [System.Management.Automation.Language.PipelineAst] -or $cond.PipelineElements.Count -ne 1) { continue }
      $ce = $cond.PipelineElements[0]
      if ($ce -isnot [System.Management.Automation.Language.CommandExpressionAst]) { continue }
      $u = $ce.Expression
      if ($u -isnot [System.Management.Automation.Language.UnaryExpressionAst] -or ($u.TokenKind -ne [System.Management.Automation.Language.TokenKind]::Not -and $u.TokenKind -ne [System.Management.Automation.Language.TokenKind]::Exclaim)) { continue }
      if ($u.Child -isnot [System.Management.Automation.Language.VariableExpressionAst]) { continue }
      $body = @($st.Clauses[0].Item2.Statements)
      if ($body.Count -ne 1 -or $body[0] -isnot [System.Management.Automation.Language.ReturnStatementAst] -or $body[0].Pipeline) { continue }
      $v = ($u.Child.VariablePath.UserPath -replace "^[A-Za-z]+:", "")
      $gl = $st.Extent.StartLineNumber
      # S32: a bare return on a prerequisite flag ($haveGit, ...) is a silent PASS; it must be Skip-Case.
      # Deliberately not covered: compound guards (the $haveCopilot case) and optional-tool guards
      # (Get-Command python|dotnet|ollama, $LASTEXITCODE).
      if ($v -cmatch "^have[A-Z]") {
        $out.Add("$caseName line ${gl}: bare return on prerequisite flag `$$v; use Skip-Case so a missing prerequisite counts SKIP")
      }
      if (-not $assigned.ContainsKey($v)) {
        $out.Add("$caseName line ${gl}: guard reads `$$v, which is never assigned at script level")
      } elseif ($assigned[$v] -gt $gl) {
        $out.Add("$caseName line ${gl}: guard reads `$$v, first assigned at line $($assigned[$v]) (below the guard)")
      }
    }
  }
  return $out.ToArray()
}

Test-Case "no Test-Case guard reads a variable before it is first assigned (S31)" {
  $real = @(Find-EarlyGuardViolations ([System.IO.File]::ReadAllText((Join-Path $kit "test-kit.ps1"))))
  Assert ($real.Count -eq 0) ("early guard(s): " + ($real -join "; "))
  # Mutation check: the detector must be able to FAIL.
  $bad = "Test-Case `"x`" { if (-not `$zzz) { return } }`n`$zzz = 1`n"
  Assert (@(Find-EarlyGuardViolations $bad).Count -eq 1) "seeded violation (assignment below the guard) was not reported exactly once"
  $bang = "Test-Case `"x`" { if (!`$zzz) { return } }`n`$zzz = 1`n"
  Assert (@(Find-EarlyGuardViolations $bang).Count -eq 1) "seeded violation using ! was not reported exactly once"
  $good = "`$zzz = 1`nTest-Case `"x`" { if (-not `$zzz) { return } }`n"
  Assert (@(Find-EarlyGuardViolations $good).Count -eq 0) "assignment-first text was reported as a violation"
}

Test-Case "no Test-Case uses a bare return on a prerequisite flag (S32)" {
  $kind = "bare return on prerequisite flag"
  $real = @(Find-EarlyGuardViolations ([System.IO.File]::ReadAllText((Join-Path $kit "test-kit.ps1"))) | Where-Object { $_ -like "*$kind*" })
  Assert ($real.Count -eq 0) ("bare flag return(s): " + ($real -join "; "))
  # Mutation checks: the detector must be able to FAIL (a, b) and must not over-report (c, d).
  $a = "Test-Case `"x`" { if (-not `$haveGit) { return } }`n"
  Assert (@(Find-EarlyGuardViolations $a | Where-Object { $_ -like "*$kind*" }).Count -eq 1) "mutation (a): -not form was not reported exactly once"
  $b = "Test-Case `"x`" { if (!`$haveGit) { return } }`n"
  Assert (@(Find-EarlyGuardViolations $b | Where-Object { $_ -like "*$kind*" }).Count -eq 1) "mutation (b): ! form was not reported exactly once"
  $c = "Test-Case `"x`" { if (-not `$haveGit) { Skip-Case `"git is not installed`" } }`n"
  Assert (@(Find-EarlyGuardViolations $c | Where-Object { $_ -like "*$kind*" }).Count -eq 0) "mutation (c): Skip-Case guard was reported"
  $d = "`$zzz = 1`nTest-Case `"x`" { if (-not `$zzz) { return } }`n"
  Assert (@(Find-EarlyGuardViolations $d | Where-Object { $_ -like "*$kind*" }).Count -eq 0) "mutation (d): non-flag variable was reported"
}
Test-Case "S31 AC2: with no git on PATH the formerly vacuous cases report SKIP, not PASS" {
  # Static: the converted guards read Skip-Case. Built from pieces so this case does not count itself.
  $needle = "Skip-Case " + [char]34 + "git is not installed" + [char]34
  $src = [System.IO.File]::ReadAllText((Join-Path $kit "test-kit.ps1"))
  $n = ([regex]::Matches($src, [regex]::Escape($needle))).Count
  Assert ($n -ge 40) "expected >= 40 converted git guards, found $n"
  # Dynamic: the REAL Test-Case/Skip-Case helpers (extracted by AST) in a child whose PATH has no git.
  $tp = $null; $ps5 = [System.Management.Automation.Language.Parser]::ParseInput($src, [ref]$tp, [ref]$null)
  $fns = $ps5.FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and ($a.Name -eq "Test-Case" -or $a.Name -eq "Skip-Case") }, $false)
  Assert ($fns.Count -eq 2) "could not extract Test-Case and Skip-Case"
  $helpers = ($fns | ForEach-Object { $_.Extent.Text }) -join "`n"
  $mk = {
    param([string]$guardLine)
    $s = "`$ErrorActionPreference = 'Stop'; `$SkipBuild = `$true; `$script:pass = 0; `$script:fail = 0; `$script:skip = 0`n" +
         "`$script:failures = New-Object System.Collections.Generic.List[string]`n" + $helpers + "`n" +
         "function Assert(`$c, [string]`$m) { if (-not `$c) { throw `$m } }`n" +
         "`$haveGit = [bool](Get-Command git -ErrorAction SilentlyContinue)`n" +
         "Write-Output ('HAVEGIT=' + `$haveGit)`n" +
         "Test-Case 'standin' {`n  " + $guardLine + "`n  Assert `$false 'body ran'`n}`n" +
         "Write-Output ('COUNTS pass=' + `$script:pass + ' fail=' + `$script:fail + ' skip=' + `$script:skip)`n"
    $f = Join-Path $env:TEMP ("dadkit_ac2_" + [guid]::NewGuid().ToString("N").Substring(0,8) + ".ps1")
    [System.IO.File]::WriteAllText($f, $s)
    $oldPath = $env:Path
    try {
      $env:Path = "$env:SystemRoot\System32;$env:SystemRoot"
      $o = & "$PSHOME\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File $f 2>&1 | Out-String
    } finally { $env:Path = $oldPath; Remove-Item $f -Force -ErrorAction SilentlyContinue }
    return $o
  }
  $good = & $mk ("if (-not `$haveGit) { " + $needle + " }")
  Assert ($good -match "HAVEGIT=False") "child still found git on the reduced PATH: $good"
  Assert ($good -match "SKIP\s+standin") "converted guard did not report SKIP: $good"
  Assert ($good -match "pass=0 fail=0 skip=1") "child counts wrong for converted guard: $good"
  # Mutation: the old guard shape (return) is a vacuous PASS - the check must see that difference.
  $old = & $mk "if (-not `$haveGit) { return }"
  Assert ($old -match "pass=1 fail=0 skip=0") "mutation (guard back to return) was not a PASS: $old"
}

Test-Case "no multi-line if-EXPRESSION assignments (they parse, then fail at runtime)" {
  # `$x = if (c) { a }` <newline> `elseif (d) { b }` is VALID SYNTAX - PowerShell ends the assignment at
  # the closing brace and reads the next line as a command - so it sails past "all .ps1 parse" and dies
  # only when that line executes. It shipped in 0.9.9's fit math and broke install.cmd on the target
  # machine; the -Report test missed it because this box has no ollama, so the code never ran.
  $bad = @()
  foreach ($f in (Get-KitFiles @("*.ps1"))) {
    $lines = Get-Content $f.FullName
    for ($i = 0; $i -lt $lines.Count - 1; $i++) {
      # an assignment whose value is an if-block that CLOSES on this line...
      if ($lines[$i] -notmatch '=\s*if\s*\(') { continue }
      if ($lines[$i] -notmatch '\}\s*$') { continue }
      # ...followed by a line STARTING with elseif/else = a command invocation, not a branch
      if ($lines[$i+1] -match '^\s*(elseif|else)\b') { $bad += "$($f.Name):$($i+2)" }
    }
    # Sibling trap, and the one that actually broke install.cmd: `$((if(...){...}else{...}))`. The
    # subexpression $( ) accepts statements, but the extra inner parens make it an EXPRESSION context
    # where `if` is read as a command name -> "The term 'if' is not recognized". Also parses clean.
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -match '[^$]\(\s*if\s*\(' -and $lines[$i] -notmatch '^\s*#') { $bad += "$($f.Name):$($i+1)" }
    }
  }
  Assert ($bad.Count -eq 0) "if used where PowerShell expects an expression, at: $($bad -join ', ')"
}

Test-Case "no variable is READ that this file never assigns (the silent-nothing bug)" {
  # THREE bugs of this exact shape shipped in 0.19.0. doc-stats' new security check read $designFile, a
  # name that lives in ratchet.ps1; upgrade-project's read $docs, a name that lives in doc-stats. Neither
  # errored. PowerShell resolves an unknown variable to $null, so `Test-Path $nothing` is false and the
  # whole check quietly passes forever - the worst possible failure for a gate, because it reports success.
  # A gate that cannot fail is indistinguishable from no gate, which is the premise of this entire kit.
  function Get-UnassignedReads([string]$File) {
    $auto = @('_','psitem','args','input','matches','error','host','pwd','home','pid','profile','shellid',
      'psscriptroot','pscommandpath','psboundparameters','psversiontable','psculture','psuiculture',
      'myinvocation','executioncontext','stacktrace','lastexitcode','nestedpromptlevel','outputencoding',
      'foreach','switch','this','true','false','null','iswindows','islinux','ismacos','iscoreclr',
      'erroractionpreference','warningpreference','verbosepreference','debugpreference','confirmpreference',
      'progresspreference','informationpreference','whatifpreference','enabledexperimentalfeatures',
      'psedition','pshome','consolefilename','sender','eventargs','event','eventsubscriber')
    $tk = $null; $er = $null
    $ast = [System.Management.Automation.Language.Parser]::ParseFile($File, [ref]$tk, [ref]$er)
    if ($er) { return @() }                      # "all .ps1 parse" owns syntax errors, not this test
    # tAssign, not $A: PowerShell variable names are CASE-INSENSITIVE, so a type holder named $V and a
    # loop variable named $v are ONE variable. The first version of this test did exactly that and died
    # with "cannot convert VariableExpressionAst to type System.Type" - the loop had overwritten the type.
    $tAssign  = [System.Management.Automation.Language.AssignmentStatementAst]
    $tParam   = [System.Management.Automation.Language.ParameterAst]
    $tForEach = [System.Management.Automation.Language.ForEachStatementAst]
    $tUnary   = [System.Management.Automation.Language.UnaryExpressionAst]
    $tVar     = [System.Management.Automation.Language.VariableExpressionAst]
    $tCmd     = [System.Management.Automation.Language.CommandAst]
    $tStr     = [System.Management.Automation.Language.StringConstantExpressionAst]
    $assigned = New-Object 'System.Collections.Generic.HashSet[string]'
    $add = { param($n) $assigned.Add($n.Split(':')[-1].ToLower()) | Out-Null }
    foreach ($a in $ast.FindAll({ $args[0] -is $tAssign }, $true)) {
      foreach ($v in $a.Left.FindAll({ $args[0] -is $tVar }, $true)) { & $add $v.VariablePath.UserPath }
    }
    foreach ($p in $ast.FindAll({ $args[0] -is $tParam }, $true)) { & $add $p.Name.VariablePath.UserPath }
    foreach ($e in $ast.FindAll({ $args[0] -is $tForEach }, $true)) { & $add $e.Variable.VariablePath.UserPath }
    # $x++ both reads and writes; if that is the only mention it is a bug on its own terms, not this one
    foreach ($u in $ast.FindAll({ $args[0] -is $tUnary }, $true)) {
      foreach ($v in $u.FindAll({ $args[0] -is $tVar }, $true)) { & $add $v.VariablePath.UserPath }
    }
    foreach ($c in $ast.FindAll({ $args[0] -is $tCmd }, $true)) {
      if ($c.GetCommandName() -in @('New-Variable','Set-Variable','Remove-Variable','Get-Variable')) {
        foreach ($el in $c.CommandElements) { if ($el -is $tStr) { & $add $el.Value } }
      }
    }
    $out = @()
    foreach ($v in $ast.FindAll({ $args[0] -is $tVar }, $true)) {
      if ($v.VariablePath.IsDriveQualified) { continue }        # $env:FOO
      $n = $v.VariablePath.UserPath.Split(':')[-1]
      if ($n.ToLower() -in $auto) { continue }
      if ($assigned.Contains($n.ToLower())) { continue }
      $out += "$([System.IO.Path]::GetFileName($File)):$($v.Extent.StartLineNumber) `$$n"
    }
    return $out
  }

  # SELF-CHECK FIRST. A static analyser that finds nothing on clean code proves nothing about itself, and
  # this suite exists because gates that pass by doing nothing are the recurring failure here.
  $sb = New-Sandbox
  try {
    $probe = Join-Path $sb "probe.ps1"
    @'
param([string]$ProjectDir = ".")
$designName = "DESIGN.md"
$hit = [regex]::Match((Get-Content $designFile -Raw), 'x')
foreach ($x in 1..3) { $x }
$i = 0; $i++
Get-ChildItem $ProjectDir | ForEach-Object { $_.Name }
'@ | Set-Content $probe -Encoding UTF8
    $probeHits = @(Get-UnassignedReads $probe)
    Assert ($probeHits.Count -eq 1) "the analyser is broken: expected exactly 1 hit on the probe, got $($probeHits.Count) ($($probeHits -join '; '))"
    Assert ($probeHits[0] -match '\$designFile') "the analyser missed the real bug shape: $($probeHits -join '; ')"
  } finally { Remove-Sandbox $sb }

  $bad = @()
  foreach ($f in (Get-KitFiles @("*.ps1"))) { $bad += @(Get-UnassignedReads $f.FullName) }
  Assert ($bad.Count -eq 0) "read but never assigned in the same file (silently evaluates to `$null): $($bad -join ', ')"
}

Test-Case "a MISTYPED parameter is an error, not a silent default" {
  # A .ps1 with a plain param() block is not an ADVANCED function, so PowerShell puts unmatched arguments
  # into $args and carries on with the DEFAULTS. `new-project.ps1 -Kind general -Path C:\tmp\x` therefore
  # ignored -Path entirely and scaffolded into the CURRENT directory: CLAUDE.md, .mcp.json, docs\ and a
  # `git init` landed one level above an existing checkout. These scripts are invoked by MODELS, which
  # typo parameter names constantly, and every one of them takes a -ProjectDir that defaults to ".".
  $missing = @()
  foreach ($f in (Get-KitFiles @("*.ps1"))) {
    $t = Get-Content $f.FullName -Raw
    if ($f.Name -in @("harness-versions.ps1","install-mode.ps1")) { continue }   # dot-sourced libraries: only FUNCTION param blocks, no script params
    if ($t -notmatch '(?m)^\s*param\s*\(') { continue }
    # [Parameter(...)] on any parameter also makes a script advanced, which is equally sufficient
    if ($t -match '(?m)^\s*\[CmdletBinding' -or $t -match '\[Parameter\(') { continue }
    $missing += $f.Name
  }
  Assert ($missing.Count -eq 0) "these accept a bad parameter silently and run against their defaults: $($missing -join ', ')"

  # And prove it BEHAVES that way, rather than trusting that the attribute is present and effective.
  $np = Join-Path $kit "new-project.ps1"
  $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $np -Kind general -Path "C:\this-must-not-be-used" 2>&1 | Out-String
  # \s+ not literal spaces: captured native-command output is HARD-WRAPPED at the console width, so any
  # asserted phrase can arrive with a newline inside it. This assertion failed on 'matches\nparameter'.
  # '.*?' between the two halves, not '\s+': when the kit sits in a LONG path the message wraps and PowerShell
  # prints its "At line / CategoryInfo" block between "cannot be found" and "that matches" - the case then
  # failed purely because of where the kit was unpacked (found from a release zip under %TEMP%).
  # ...and the wrap can fall INSIDE either half, so the phrase is not reliable at all in a long path. The error
  # id is: it sits on its own short line ("+ FullyQualifiedErrorId : NamedParameterNotFound,new-project.ps1").
  Assert (($out -match 'NamedParameterNotFound') -or ($out -match '(?s)cannot\s+be\s+found.*?matches\s+parameter\s+name')) "a bogus -Path was accepted instead of rejected"
  Assert ($out -notmatch 'Scaffolding') "it started scaffolding despite a parameter it did not understand"
}

Test-Case "scaffold never leaves a repo with NO commits" {
  # git accepts `init` in a folder that contains other repositories, warns about an embedded repo, and
  # then fails the commit - leaving a .git with no HEAD. That is strictly worse than no repo: the ratchet
  # has no baseline, recover-lost has nothing to diff against, and dad-guard sees every file as untracked
  # forever. Observed for real when a scaffold landed one level above an existing checkout.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "outer"; New-Item -ItemType Directory -Force $p | Out-Null
    $inner = Join-Path $p "inner-repo"; New-Item -ItemType Directory -Force $inner | Out-Null
    Push-Location $inner
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    "x" | Set-Content "$inner\f.txt" -Encoding UTF8
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $p 2>&1 | Out-String
    Assert ($out -match 'git: SKIPPED') "it tried to init a repo around an existing one: $out"
    Assert (-not (Test-Path (Join-Path $p ".git"))) "a .git was left behind wrapping an embedded repository"
    Assert ($out -match 'OWN empty folder|own empty folder') "the message does not say what to do instead"
    # the scaffold itself must still have happened - no git is a degraded mode, not a failure
    Assert (Test-Path (Join-Path $p "CLAUDE.md")) "the scaffold aborted; skipping git should only cost checkpoints"
    Assert (Test-Path (Join-Path $p "docs\DESIGN.md")) "the design doc was not created"
    # and the pre-existing repo must be untouched
    Push-Location $inner; $stillThere = (git rev-parse --verify HEAD 2>$null); Pop-Location
    Assert ([bool]$stillThere) "the embedded repository lost its history"
  } finally { Remove-Sandbox $sb }
}

# TASKS.md legitimately NAMES a not-yet-built deliverable, inside an UNCHECKED task's own "Do:" text
# AND in the Build-order section's prose describing that same task - it is describing what the task
# will create, not telling the model to run it now (taskmap shards a story's whole task set up front,
# per R32/S8-S10; the file a task creates does not exist until that task is actually built). Collect
# every filename named inside an UNCHECKED "### [ ]" task body; the caller treats those as
# forward-declared, so planned-but-not-yet-built work does not trip a check meant to catch STALE prose
# about files that no longer, or never, existed. A CHECKED "[x]" task's files are still required to exist.
function Get-PendingScriptNames([string]$TasksPath) {
  $set = [System.Collections.Generic.HashSet[string]]::new([System.StringComparer]::OrdinalIgnoreCase)
  if (-not $TasksPath -or -not (Test-Path $TasksPath)) { return ,$set }
  $t = Get-Content $TasksPath -Raw
  foreach ($body in [regex]::Matches($t, '(?ms)^### \[ \].*?(?=^### |\z)')) {
    foreach ($pm in [regex]::Matches($body.Value, '(?i)([A-Za-z0-9_.-]+\.(?:ps1|cmd))')) {
      [void]$set.Add($pm.Groups[1].Value)
    }
  }
  # , so PowerShell hands back the HashSet itself instead of unrolling it into loose strings (an empty
  # set would otherwise come back as $null and silently exempt nothing - or everything, on a typo).
  return ,$set
}

# Lifted out of the Test-Case below so the detection can be run against a FIXTURE directory as well as
# against the live kit: an exemption nobody can test in both directions is an exemption that quietly
# turns the gate off. $ScriptRoot is where a named script would have to live (the kit is flat).
function Find-MissingRunnableScripts([object[]]$Docs, [string]$ScriptRoot) {
  $missing = @()
  $checked = 0
  # one pending-set per DIRECTORY, computed once: the exemption below is a property of the folder's task
  # map, not of the individual doc, and the scan now consults it for every .md in the tree.
  $pendingByDir = @{}
  foreach ($f in ($Docs | Sort-Object FullName -Unique)) {
    # CHANGELOG is HISTORY: it must be free to name the broken thing it is recording the fix for.
    if ($f.Name -eq "CHANGELOG.md") { continue }
    $text = Get-Content $f.FullName -Raw
    # THE RULE: any .md sitting in the same directory as a TASKS.md may name that map's forward-declared
    # deliverables (see Get-PendingScriptNames). Docs beside a task map are written against the PLAN, so
    # they legitimately name files the plan has not built yet.
    # This started as an exemption for TASKS.md plus STATUS.md by name: STATUS.md:24 read "NEXT: T9.1 -
    # ... ship `dad-gates-log.ps1`" and reddened this suite over a file T9.1 has not been built to create
    # yet, and its "NEXT:" line is DERIVED from the next unchecked task, so rewording it would have broken
    # again at T10.1 (dad-run-summary.ps1) and at every task after it that ships a script. Enumerating the
    # two filenames was still too narrow: a /design pass then pinned contracts C3 and C4, which SPECIFY
    # dad-gates-log.ps1 and dad-run-summary.ps1 before either exists, and DESIGN.md went red for five
    # lines at once. Pinning a contract ahead of the build is the whole point of the contracts step, so a
    # contract necessarily names an unbuilt script - DESIGN.md was simply the third file to hit a rule that
    # was never about STATUS.md in particular.
    # The exemption is scoped BY DIRECTORY - a doc is excused only by the TASKS.md sitting beside it, never
    # by the kit's own docs\TASKS.md - because the kit carries several TASKS/STATUS pairs (templates,
    # examples) and one global set would let any of them excuse a stale name in any other. A doc with no
    # sibling TASKS.md gets NO exemption at all, and even with one the excuse covers only names found in an
    # UNCHECKED "### [ ]" task body: a CHECKED task's files, and any name the map never mentions, must
    # still exist.
    $dir = $f.DirectoryName
    if (-not $pendingByDir.ContainsKey($dir)) {
      $pendingByDir[$dir] = Get-PendingScriptNames (Join-Path $dir "TASKS.md")
    }
    $pendingNames = $pendingByDir[$dir]
    # any reference to a kit script, however it is written: via the dev-path placeholder, or bare
    foreach ($m in [regex]::Matches($text, '(?i)(?:DrDad[\\/])?([A-Za-z0-9_.-]+\.(?:ps1|cmd))')) {
      $name = $m.Groups[1].Value
      # only judge names that LOOK like kit scripts: the kit is flat, so a real one sits at its root
      if ($name -match '(?i)^(setup|build|run|deploy|foo|bar|example|script|my)') { continue }
      $isKitish = ($name -match '(?i)^(dad-|close-|doc-|docs-|api-|new-|upgrade-|use-|sync-|install|uninstall|package-|scan-|test-|reindex|recover-|ratchet|source-|grade-|ollama-|corpus\.|env\.)')
      if (-not $isKitish) { continue }
      if ($pendingNames -and $pendingNames.Contains($name)) { continue }
      $checked++
      if (-not (Test-Path (Join-Path $ScriptRoot $name))) {
        $line = ($text.Substring(0, $m.Index) -split "`n").Count
        $missing += "$($f.Name):$line -> $name"
      }
    }
  }
  return [pscustomobject]@{ Checked = $checked; Missing = $missing }
}

Test-Case "every kit file the docs tell you to RUN actually exists" {
  # /research's last step said `-File "<the dev-path placeholder>\reindex.ps1" docs`. There is no reindex.ps1 - only
  # reindex.cmd, which takes an absolute path. So the final step of the kit's ONLY online mode failed with
  # "no such file", and the model, having just been told the gate passed, reported the corpus was
  # searchable. Every later offline command then queried an index missing the sources just captured.
  # The existing "every executable a command tells the model to run is permitted" test checks that
  # `powershell` is allow-listed - it never checked that the -File TARGET resolves. This does.
  $docs = @(Get-KitFiles @("*.md")) + @(Get-ChildItem (Join-Path $kit "global") -Recurse -Filter *.md -File)
  $scan = Find-MissingRunnableScripts $docs $kit
  Assert ($scan.Checked -gt 20) "this test found only $($scan.Checked) kit-script references - the pattern stopped matching, so it is proving nothing"
  Assert ($scan.Missing.Count -eq 0) "the docs tell the model to run files that do not exist: $(($scan.Missing | Sort-Object -Unique) -join '; ')"
}

Test-Case "the forward-declaration exemption stays narrow: sibling TASKS.md only, and every doc beside it is still checked" {
  # The risk in exempting a doc is not that it stays red - it is that the exemption goes WIDE and the gate
  # silently stops checking that doc at all, which no green suite would ever reveal. So assert both
  # directions on a fixture: a name that IS an unchecked task's deliverable passes, and a kit-ish name that
  # is NOT (and does not exist) is still reported. The lonely dir proves the scoping is per-DIRECTORY: one
  # folder's task map must never excuse another folder's docs. Both directions are asserted for STATUS.md
  # AND for a doc that is neither TASKS.md nor STATUS.md (a fixture DESIGN.md), because the rule is "any .md
  # beside a task map" and a by-name enumeration would pass the STATUS.md halves while failing these.
  $sb = New-Sandbox
  try {
    $pair   = Join-Path $sb "pair";   New-Item -ItemType Directory -Force $pair   | Out-Null
    $bogus  = Join-Path $sb "bogus";  New-Item -ItemType Directory -Force $bogus  | Out-Null
    $lonely = Join-Path $sb "lonely"; New-Item -ItemType Directory -Force $lonely | Out-Null

    # (a) STATUS.md's NEXT line names the deliverable of an UNCHECKED task in its OWN sibling TASKS.md
    @("# Task map", "", "### [ ] T9.1 - pin the gate log   (Story S9)", "- **Do:** ship ``dad-gates-log.ps1`` (append + query)") -join "`n" |
      Set-Content (Join-Path $pair "TASKS.md") -Encoding UTF8
    @("# Status", "", "- NEXT: T9.1 - ship ``dad-gates-log.ps1`` (append + query), Story S9.") -join "`n" |
      Set-Content (Join-Path $pair "STATUS.md") -Encoding UTF8
    # (a2) a THIRD doc name, exercising the general rule rather than the two enumerated ones: a contract
    #      pinned in DESIGN.md before the build necessarily names the script the build will create.
    @("# Design", "", "## C3: the gate log", "- Appended by ``dad-gates-log.ps1`` (T9.1).") -join "`n" |
      Set-Content (Join-Path $pair "DESIGN.md") -Encoding UTF8

    # (b) same shape, plus a name no task declares - and a CHECKED task's deliverable, which TASKS.md
    #     itself must still be held to (proving the TASKS.md behaviour did not widen either).
    @("# Task map", "", "### [x] T8.1 - done   (Story S8)", "- **Do:** ship ``dad-checked-only.ps1``",
      "", "### [ ] T10.1 - later   (Story S10)", "- **Do:** ship ``dad-run-summary.ps1``") -join "`n" |
      Set-Content (Join-Path $bogus "TASKS.md") -Encoding UTF8
    @("# Status", "", "- NEXT: T10.1 - ship ``dad-run-summary.ps1``.", "- Also run ``dad-nonexistent.ps1`` first.") -join "`n" |
      Set-Content (Join-Path $bogus "STATUS.md") -Encoding UTF8
    # (b2) the same both-directions pair for the third doc name: the unchecked deliverable is excused, a
    #      kit-ish name no task declares is NOT - a design doc does not get a blanket pass just for being
    #      one, or a contract could keep citing a script that was renamed away.
    @("# Design", "", "## C4: the run summary", "- Rendered by ``dad-run-summary.ps1`` (T10.1).",
      "- Older prose still says ``dad-contract-only.ps1``.") -join "`n" |
      Set-Content (Join-Path $bogus "DESIGN.md") -Encoding UTF8

    # (c) no sibling TASKS.md -> no exemption, even though the pair dir's task map declares that very name
    @("# Status", "", "- NEXT: T9.1 - ship ``dad-gates-log.ps1``.") -join "`n" |
      Set-Content (Join-Path $lonely "STATUS.md") -Encoding UTF8

    $docs = @(Get-ChildItem $sb -Recurse -File -Filter *.md)
    $scan = Find-MissingRunnableScripts $docs $sb
    $found = @($scan.Missing | Sort-Object -Unique)
    $joined = ($found -join '; ')
    # the specific assertions come FIRST: the Checked canary also trips on a too-wide exemption, and when
    # it does it says only "proving nothing", which is the least useful sentence available at that moment.
    Assert ($joined -notmatch 'dad-run-summary\.ps1') "an unchecked task's OWN deliverable was reported for a doc beside the map: $joined"
    Assert ($joined -notmatch 'DESIGN\.md:\d+ -> dad-gates-log\.ps1') "the exemption is still enumerated by filename: a DESIGN.md beside the map was not excused its own task's deliverable: $joined"
    Assert ($joined -match 'DESIGN\.md:\d+ -> dad-contract-only\.ps1') "the exemption went WIDE: a DESIGN.md beside a task map is no longer checked at all: $joined"
    Assert ($joined -match 'STATUS\.md:\d+ -> dad-nonexistent\.ps1') "the exemption went WIDE: STATUS.md is no longer checked at all: $joined"
    Assert ($joined -match 'STATUS\.md:\d+ -> dad-gates-log\.ps1') "a STATUS.md with no sibling TASKS.md was exempted by another folder's task map: $joined"
    Assert ($joined -match 'TASKS\.md:\d+ -> dad-checked-only\.ps1') "a CHECKED task's deliverable stopped being required to exist: $joined"
    Assert ($found.Count -eq 4) "expected exactly 4 findings from the fixture, got $($found.Count): $joined"
    Assert ($scan.Checked -ge 3) "the scanner matched almost nothing on the fixture ($($scan.Checked)) - it is proving nothing"
  } finally { Remove-Sandbox $sb }
}

Test-Case "prose never names a model alias or roster count that is not real" {
  # Two drift classes that a reader cannot detect and a model will obey.
  # (1) The planner alias was renamed plan -> oss, and README kept telling you `use-model.cmd plan`, which
  #     simply fails. models.json is the single source of truth for aliases; prose must agree with it.
  # (2) "the 11 commands / 10 agents" survived in README while the kit shipped 15 and 14. A count in prose
  #     is a fact a script can settle, so it must be settled by one.
  $aliases = @((Get-Content (Join-Path $kit "models.json") -Raw | ConvertFrom-Json).models | ForEach-Object { $_.alias })
  Assert ($aliases.Count -ge 4) "could not read the alias list from models.json"
  $badAlias = @()
  foreach ($f in (Get-KitFiles @("*.md"))) {
    if ($f.Name -eq "CHANGELOG.md") { continue }   # history: 'plan' WAS an alias before 0.10.0
    $text = Get-Content $f.FullName -Raw
    foreach ($m in [regex]::Matches($text, '(?i)use-model(?:\.cmd|\.ps1)?\s+([a-z0-9|<> \-]+)')) {
      foreach ($tok in ($m.Groups[1].Value -split '\|')) {
        $tok = $tok.Trim()
        if (-not $tok -or $tok -match '^<' -or $tok -match '\s') { continue }   # <any model>, prose tails
        if ($aliases -notcontains $tok) { $badAlias += "$($f.Name): '$tok'" }
      }
    }
  }
  Assert ($badAlias.Count -eq 0) "prose names model aliases that models.json does not define: $(($badAlias | Sort-Object -Unique) -join '; ')"

  $realCommands = @(Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md -File).Count
  $realAgents   = @(Get-ChildItem (Join-Path $kit "global\agents")   -Filter *.md -File).Count
  $badCount = @()
  foreach ($f in (Get-KitFiles @("*.md"))) {
    if ($f.Name -eq "CHANGELOG.md") { continue }        # history: correct when written, not now
    foreach ($m in [regex]::Matches((Get-Content $f.FullName -Raw), '(?i)\b(\d{1,2})\s+(commands|agents)\b')) {
      $n = [int]$m.Groups[1].Value
      $what = $m.Groups[2].Value.ToLower()
      $expected = if ($what -eq 'commands') { $realCommands } else { $realAgents }
      if ($n -ne $expected) { $badCount += "$($f.Name): says $n $what, ships $expected" }
    }
  }
  Assert ($badCount.Count -eq 0) "roster counts in prose have drifted from what ships: $(($badCount | Sort-Object -Unique) -join '; ')"
}

Test-Case "S48 AC7: SUBAGENTS.md states the number of agents the kit installs and names every one of them" {
  # The case above reads a count only where DIGITS stand directly before the word "agents" or "commands".
  # SUBAGENTS.md said "This kit installs ten globally": a number word, with no "agents" after it, so it
  # went on listing ten agents while the kit shipped eighteen. This count is EXACT (not a floor) and is
  # pinned to digits in that one sentence, so no table of number words is needed.
  $real = @(Get-ChildItem (Join-Path $kit "global\agents") -Filter *.md -File | ForEach-Object { $_.BaseName })
  Assert ($real.Count -gt 0) "no agent files found in global\agents - this case would prove nothing"
  $t = Get-Content (Join-Path $kit "SUBAGENTS.md") -Raw
  $bad = @()

  $m = [regex]::Match($t, 'This kit installs (\d+) globally')
  if (-not $m.Success) {
    $bad += "the count must be written in DIGITS in the sentence 'This kit installs <N> globally' (global\agents holds $($real.Count))"
  } elseif ([int]$m.Groups[1].Value -ne $real.Count) {
    $bad += "it says the kit installs $($m.Groups[1].Value) agents, global\agents holds $($real.Count)"
  }

  # The roster runs from that sentence to the example code block. A name in it is a backticked lowercase
  # token with no dot and no slash, which leaves out `install.ps1` and `global/agents/`.
  $from = [regex]::Match($t, 'This kit installs \S+ globally')
  if (-not $from.Success) {
    $bad += "the roster sentence 'This kit installs <N> globally' is gone, so the roster cannot be found"
  } else {
    $passage = $t.Substring($from.Index)
    $fence = $passage.IndexOf('```')
    if ($fence -gt 0) { $passage = $passage.Substring(0, $fence) }
    $roster = @([regex]::Matches($passage, '`([a-z][a-z0-9-]*)`') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
    $missing = @($real | Where-Object { $roster -notcontains $_ })
    $extra   = @($roster | Where-Object { $real -notcontains $_ })
    if ($missing.Count) { $bad += "the roster does not name $($missing.Count) installed agent(s): $($missing -join ', ')" }
    if ($extra.Count)   { $bad += "the roster names what has no file in global\agents: $($extra -join ', ')" }
  }

  # Outside the roster too: a *-agent name in this document is a file, or it is stale.
  $ordinary = @('per-agent', 'sub-agent', 'multi-agent')   # English compounds, not agent names
  $stale = @([regex]::Matches($t, '(?<![A-Za-z0-9-])[a-z][a-z0-9]*-agent\b(?!-)') | ForEach-Object { $_.Value } |
    Where-Object { $ordinary -notcontains $_ -and $real -notcontains $_ } | Sort-Object -Unique)
  if ($stale.Count) { $bad += "it names agent(s) that have no file in global\agents: $($stale -join ', ')" }

  Assert ($bad.Count -eq 0) "SUBAGENTS.md: $($bad -join '; ')"
}

Test-Case "S48 AC7: the /build flow in SUBAGENTS.md names only agents build.md names, and names close-unit" {
  # The passage said "requirements-agent -> dev-agent -> qa-agent, looping until tests pass" long after
  # /build had become: per task dev (or ui then ux) -> qa -> close-unit; per story grade -> hygiene ->
  # close-unit -RequireGrade. global\commands\build.md IS the flow; this passage may only repeat it.
  $t = Get-Content (Join-Path $kit "SUBAGENTS.md") -Raw
  $build = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  $sec = [regex]::Match($t, '(?ms)^#{2,3} [^\n]*/build[^\n]*\n(.*?)(?=^#{2,3} |\z)')
  Assert $sec.Success "SUBAGENTS.md has no section whose heading names /build - the flow passage cannot be found"
  $passage = $sec.Groups[1].Value
  $edge = '(?![A-Za-z0-9-])'
  $roster = @(Get-ChildItem (Join-Path $kit "global\agents") -Filter *.md -File | ForEach-Object { $_.BaseName })
  $named = @($roster | Where-Object { $passage -cmatch ('(?<![A-Za-z0-9-])' + [regex]::Escape($_) + $edge) })
  $named += @([regex]::Matches($passage, '(?<![A-Za-z0-9-])[a-z][a-z0-9]*-agent\b(?!-)') | ForEach-Object { $_.Value })
  $named = @($named | Sort-Object -Unique)
  $bad = @()
  if ($named.Count -lt 2) { $bad += "the /build passage names fewer than two agents ($($named -join ', ')) - it no longer describes a flow" }
  $notInBuild = @($named | Where-Object { $build -cnotmatch ('(?<![A-Za-z0-9-])' + [regex]::Escape($_) + $edge) })
  if ($notInBuild.Count) { $bad += "the /build passage names agent(s) global\commands\build.md does not: $($notInBuild -join ', ')" }
  if ($passage -cnotmatch 'close-unit') { $bad += "the /build passage does not name close-unit, which closes every task and every story (it names: $($named -join ', '))" }
  Assert ($bad.Count -eq 0) "SUBAGENTS.md: $($bad -join '; ')"
}

Test-Case "S48 AC8: no document calls librarian-agent the only writer of STATUS.md, and the three instruction files name both real writers" {
  # Nine places said librarian-agent is the "only writer" of docs/STATUS.md (or called the file
  # "librarian-written" / "librarian-owned"). Its tools: line has no Write and no Edit. What happens: the
  # Snapshot block is written by doc-stats.ps1 -UpdateStatus (close-unit runs it on every close, /audit runs
  # it too); the narrative sections are composed by librarian-agent, RETURNED in its reply, and written
  # into the file by the orchestrator. A document that names a writer has to name those.
  $files = @()
  $files += Join-Path $kit "CLAUDE.md"
  $tplClaude = @(Get-ChildItem (Join-Path $kit "templates") -Directory | ForEach-Object { Join-Path $_.FullName "CLAUDE.md" } | Where-Object { Test-Path $_ })
  Assert ($tplClaude.Count -gt 0) "no templates\*\CLAUDE.md found - this case would prove nothing about what a scaffolded project is told"
  $files += $tplClaude
  $files += Join-Path $kit "templates\_common\docs\STATUS.md"
  $files += @(Get-ChildItem (Join-Path $kit "global\agents") -Filter *.md -File | ForEach-Object { $_.FullName })
  $files += @(Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md -File | ForEach-Object { $_.FullName })
  foreach ($n in @("README.md", "docs\GUIDE.md", "CHEATSHEET.md", "SUBAGENTS.md", "new-project.ps1")) { $files += Join-Path $kit $n }
  $bad = @()

  # (a) the claim itself, in any of its three spellings
  $claim = '(?i)librarian[^.\n]{0,80}only writer|only writer[^.\n]{0,40}librarian|librarian-(written|owned)'
  foreach ($f in $files) {
    if (-not (Test-Path $f)) { $bad += "$($f.Substring($kit.Length + 1)) is in this case's list and does not exist"; continue }
    $n = 0
    foreach ($line in (Get-Content $f -Encoding UTF8)) {
      $n++
      if ($line -match $claim) { $bad += "$($f.Substring($kit.Length + 1)):$n calls the librarian the writer of STATUS.md ('$($Matches[0])')" }
    }
  }

  # (b) librarian-agent.md said it across two lines ("...with ONE exception: / docs/STATUS.md is YOUR file -
  # you are its only writer"), which (a) cannot see: the word librarian is not on that line.
  $libPath = Join-Path $kit "global\agents\librarian-agent.md"
  $n = 0
  foreach ($line in (Get-Content $libPath -Encoding UTF8)) {
    $n++
    if ($line -match '(?i)only writer|is YOUR file|Owns and refreshes') { $bad += "global\agents\librarian-agent.md:$n tells the agent it owns or writes STATUS.md ('$($Matches[0])')" }
  }

  # (c) the corrected wording is THERE, in one passage, in the three files a model reads as instructions
  foreach ($f in (@($libPath, (Join-Path $kit "CLAUDE.md")) + $tplClaude)) {
    $paras = @([regex]::Split((Get-Content $f -Raw), '(?:\r?\n)[ \t]*(?:\r?\n)'))
    $hit = @($paras | Where-Object { $_ -cmatch 'STATUS\.md' -and $_ -cmatch 'Snapshot' -and $_ -cmatch 'orchestrator' })
    if ($hit.Count -eq 0) { $bad += "$($f.Substring($kit.Length + 1)) has no passage that names STATUS.md, the Snapshot and the orchestrator together" }
  }

  # (d) what all of that wording rests on. If the librarian is given Write or Edit, the documents are wrong
  # again in the other direction - fail here so they are reread, not silently contradicted.
  $tools = [regex]::Match((Get-Content $libPath -Raw), '(?m)^tools:[ \t]*(.+)$')
  if (-not $tools.Success) { $bad += "global\agents\librarian-agent.md has no tools: line" }
  elseif (@($tools.Groups[1].Value -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ -ceq 'Write' -or $_ -ceq 'Edit' }).Count) {
    $bad += "global\agents\librarian-agent.md now has Write or Edit in its tools: line - every document says the orchestrator applies its narrative; reread them all"
  }

  Assert ($bad.Count -eq 0) "who writes docs/STATUS.md: $($bad -join '; ')"
}

Test-Case "S48 AC8: no agent file claims to be the only online agent while more than one agent can search the web" {
  # research-agent.md said "ONLINE - the only agent that reaches the internet" (description) and "You are
  # the only agent here that goes online" (body) while security-agent and corpus-agent list web_search too.
  # A model that believes the sentence routes every online question to the wrong agent.
  $agents = @(Get-ChildItem (Join-Path $kit "global\agents") -Filter *.md -File)
  Assert ($agents.Count -gt 0) "no agent files found in global\agents - this case would prove nothing"
  $online = @(); $claims = @()
  foreach ($a in $agents) {
    $n = 0
    foreach ($line in (Get-Content $a.FullName -Encoding UTF8)) {
      $n++
      if ($line -cmatch '^tools:' -and $line -cmatch 'mcp__local-tools__web_search') { $online += $a.BaseName }
      if ($line -match '(?i)only agent that reaches the internet|only online agent|only agent[^.\n]{0,20}(goes|is) online') { $claims += "$($a.Name):$n ('$($Matches[0])')" }
    }
  }
  Assert ($online.Count -gt 0) "no agent lists mcp__local-tools__web_search in its tools: line - the tool was renamed and this case would prove nothing"
  if ($online.Count -gt 1) {
    Assert ($claims.Count -eq 0) "$($online.Count) agents can search the web ($($online -join ', ')), yet: $($claims -join '; ')"
  }
}

Test-Case "ONE shell-neutral entry point: dad <subcommand>, from any shell" {
  # The kit is Windows-native but the model is not reliably in any one shell, and every dialect it guesses
  # wrong is a silent failure: `2>nul` under bash writes stderr to a FILE and returns nothing (920-call
  # loop), `&&` is a parser error in PS 5.1, and a POSIX path handed to a Windows script may or may not
  # convert. `dad` is a .cmd, so it behaves identically from Git Bash, cmd and PowerShell, and Git Bash
  # converts POSIX paths on the way in. The model never picks a dialect for a kit operation.
  $dad = Join-Path $kit "dad.cmd"
  Assert (Test-Path $dad) "dad.cmd is missing - the single entry point"

  # It must resolve subcommands, alias the dad- prefix, and pass exit codes through UNCHANGED. Exit codes
  # are the whole contract: /build decides whether a unit closed by reading them.
  & cmd /c "`"$dad`" doc-stats -ProjectDir `"$kit`" >nul 2>&1"
  Assert ($LASTEXITCODE -eq 0) "dad doc-stats failed (exit $LASTEXITCODE)"
  & cmd /c "`"$dad`" doctor >nul 2>&1"
  Assert ($LASTEXITCODE -ne 127) "the dad- prefix alias does not resolve ('dad doctor' -> dad-doctor.cmd)"
  & cmd /c "`"$dad`" no-such-subcommand >nul 2>&1"
  Assert ($LASTEXITCODE -ne 0) "an unknown subcommand exited 0"
  & cmd /c "`"$dad`" >nul 2>&1"
  Assert ($LASTEXITCODE -ne 0) "bare 'dad' exited 0 - usage is not success"
  # a failing subcommand's code must reach the caller, not be swallowed by the dispatcher
  & cmd /c "`"$dad`" doc-stats -ProjectDir `"$kit\_no_such_dir_zz`" >nul 2>&1"
  Assert ($LASTEXITCODE -eq 2) "the subcommand's exit code was not passed through (got $LASTEXITCODE, want 2)"

  # Every subcommand the usage text advertises must actually exist, or the help lies.
  $usage = (& cmd /c "`"$dad`" 2>&1" | Out-String)
  foreach ($m in [regex]::Matches($usage, '(?m)^\s{4,}dad ([a-z][a-z0-9-]+)')) {
    $sub = $m.Groups[1].Value
    $ok = (Test-Path (Join-Path $kit "$sub.cmd")) -or (Test-Path (Join-Path $kit "dad-$sub.cmd"))
    Assert $ok "dad's usage advertises '$sub', which has no wrapper"
  }

  # The allow list needs exactly ONE entry for all of this. Without it every call prompts, and a prompt
  # per call is what makes agents stall and start improvising their own reporting files.
  $allow = @((Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json).permissions.allow)
  Assert ($allow -contains "Bash(dad:*)") "settings.json does not permit Bash(dad:*) - every kit call would prompt"

  # And the commands must USE it: no command or agent should still spell out a powershell invocation.
  $longForm = @(Select-String -Path (Join-Path $kit "global\commands\*.md"),(Join-Path $kit "global\agents\*.md") `
                  -Pattern 'powershell\s+-ExecutionPolicy\s+Bypass\s+-File')
  Assert ($longForm.Count -eq 0) "these still tell the model to type a raw powershell invocation: $(($longForm | ForEach-Object { [System.IO.Path]::GetFileName($_.Path) } | Sort-Object -Unique) -join ', ')"
  $usesDad = @(Select-String -Path (Join-Path $kit "global\commands\*.md") -Pattern '(?m)^\s*dad\s+[a-z]')
  Assert ($usesDad.Count -ge 10) "only $($usesDad.Count) commands invoke 'dad' - the migration did not land"
}

Test-Case "the kit reaches EVERY shell: dad shim + DAD_HOME + PATH, install/uninstall symmetric" {
  # cmd/PowerShell find dad.cmd via PATHEXT; bash does NOT append .cmd to a bare name, so `dad doctor` in
  # Git Bash was "command not found" on a real run even with the kit on PATH. The fix is an extensionless
  # `dad` bash shim, a DAD_HOME variable every Windows-launched shell inherits, and the kit on PATH.
  $shim = Join-Path $kit "dad"
  Assert (Test-Path $shim) "the extensionless dad bash shim is missing - Git Bash cannot resolve bare dad"
  $bytes = [System.IO.File]::ReadAllBytes($shim)
  Assert ($bytes -notcontains 13) "the dad shim has CR bytes - a CRLF shebang breaks bash"
  $shimText = [System.Text.Encoding]::ASCII.GetString($bytes)
  Assert ($shimText.StartsWith("#!/usr/bin/env bash")) "the dad shim has no bash shebang"
  Assert ($shimText -match 'powershell -NoProfile -ExecutionPolicy Bypass -File') "the shim does not dispatch .ps1 subcommands"
  Assert ($shimText -match '\$sub\.cmd') "the shim has no .cmd fallback for cmd-only subcommands"

  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($inst -match 'SetEnvironmentVariable\("DAD_HOME"') "install does not set DAD_HOME"
  Assert ($inst.Contains('# >>> DrDad >>>')) "install does not write a managed ~/.bashrc block"
  Assert ($inst.Contains('.ToLower()')) "install does not convert the kit path to bash form for .bashrc"

  $unin = Get-Content (Join-Path $kit "uninstall.ps1") -Raw
  Assert ($unin.Contains('DAD_HOME')) "uninstall does not remove DAD_HOME"
  Assert ($unin -match '# >>> \(?DrDad\b') "uninstall does not strip the ~/.bashrc block"
  Assert ($unin.Contains('USER PATH')) "uninstall does not remove the kit from PATH"

  # IDEMPOTENCY, checked deterministically: the exact strip+append install uses must not stack blocks when
  # run twice. Replicate it on a fixture. (Single-quoted markers so PowerShell does not read >>> as a
  # redirection.)
  $bMark = '# >>> DrDad >>>'; $eMark = '# <<< DrDad <<<'
  $blk = $bMark + "`n" + 'export DAD_HOME="/d/x"' + "`n" + $eMark + "`n"
  $rx = "(?s)\r?\n?" + [regex]::Escape($bMark) + ".*?" + [regex]::Escape($eMark) + "\r?\n?"
  function Apply($existing) {
    $s = [regex]::Replace($existing, $rx, "`n").TrimEnd("`r","`n")
    if ($s) { return $s + "`n`n" + $blk } else { return $blk }
  }
  $once = Apply 'export FOO=1'
  $twice = Apply $once
  $blockCount = ([regex]::Matches($twice, [regex]::Escape($bMark))).Count
  Assert ($blockCount -eq 1) "re-install stacked a second DrDad block in ~/.bashrc (found $blockCount)"
  Assert ($twice.Contains('export FOO=1')) "the .bashrc rewrite dropped the user's own lines"
  $removed = [regex]::Replace($twice, $rx, "`n")
  Assert (-not $removed.Contains($bMark) -and -not $removed.Contains($eMark)) "uninstall's strip left the block behind"
  Assert ($removed.Contains('export FOO=1')) "uninstall's strip removed the user's own lines"
}

Test-Case "line endings are consistent per file (LF, CRLF for batch)" {
  # 27 of the kit's text files held BOTH CRLF and LF. Every one was a file edited by writing CRLF strings
  # into an LF file - all inside a single shell, so this was never a shell-mixing problem. What it broke:
  #   - .NET multiline regex anchors `^...$` match before \n and NOT before \r\n, so a pattern that works
  #     on one half of a mixed file silently fails on the other half.
  #   - a literal replace built with "`r`n" matches nothing in an LF region, so the edit no-ops. That is
  #     how the README's H1 got mangled and how 7 of the design doc's 31 requirements got glued onto the
  #     end of previous lines, where the ratchet could not count them.
  # .gitattributes states the rule; this asserts the working tree obeys it.
  $mixed = @(); $wrongEol = @()
  # .claude\ excluded: it is gitignored runtime state (e.g. .dad-ratchet.json), not source - this kit
  # dogfoods itself as a project, so close-unit/ratchet write there against the kit's own repo root.
  # Scanning it made this a "does a runtime artifact happen to be LF" check, not a source-hygiene one.
  $files = Get-ChildItem $kit -Recurse -File -Include *.ps1,*.cmd,*.md,*.json,*.cs |
           Where-Object { $_.FullName -notmatch '\\(_tempReference|bin|obj|\.git|\.claude|node_modules|examples)\\' }
  foreach ($f in $files) {
    $t = [System.IO.File]::ReadAllText($f.FullName)
    $crlf = ([regex]::Matches($t, "`r`n")).Count
    $lf   = ([regex]::Matches($t, "(?<!`r)`n")).Count
    if ($crlf -gt 0 -and $lf -gt 0) { $mixed += "$($f.Name) (crlf=$crlf lf=$lf)"; continue }
    # batch files keep CRLF: cmd.exe has historically misparsed LF-only labels and goto
    if ($f.Extension -in @(".cmd",".bat")) {
      if ($lf -gt 0) { $wrongEol += "$($f.Name) is LF but batch must be CRLF" }
    } elseif ($crlf -gt 0) {
      $wrongEol += "$($f.Name) is CRLF but should be LF"
    }
  }
  Assert ($files.Count -gt 50) "only $($files.Count) files scanned - the filter broke, so this proves nothing"
  Assert ($mixed.Count -eq 0) "files with MIXED line endings (a regex or a replace WILL silently half-fail): $(($mixed | Sort-Object) -join '; ')"
  Assert ($wrongEol.Count -eq 0) "files whose line endings do not match .gitattributes: $(($wrongEol | Sort-Object) -join '; ')"
  Assert (Test-Path (Join-Path $kit ".gitattributes")) "no .gitattributes - nothing normalizes this on commit, so it will drift back"
}

Test-Case "a script given a project dir that does not exist FAILS, loudly" {
  # Found while testing the shells: `doc-stats.cmd -ProjectDir C:\definitely\not\here` printed a
  # Resolve-Path error and exited **0**. A model that mistypes a path therefore gets success plus a stderr
  # blob it may not read, and carries on believing the project has no stories and no tasks. Same
  # silent-nothing shape as every other bug in this kit: the check ran, found nothing, and reported fine.
  $bogus = Join-Path $kit "_no_such_project_dir_xyz"
  foreach ($s in @("doc-stats.ps1","ratchet.ps1","source-stats.ps1")) {
    $p = Join-Path $kit $s
    if (-not (Test-Path $p)) { continue }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $p -ProjectDir $bogus 2>&1 | Out-Null
    Assert ($LASTEXITCODE -ne 0) "$s exited 0 for a project directory that does not exist"
  }
}

Test-Case "config JSON parses" {
  foreach ($rel in @("settings.json", ".mcp.json", "templates\_common\.mcp.json", "templates\unity\.mcp.json")) {
    $p = Join-Path $kit $rel
    if (Test-Path $p) { Get-Content $p -Raw | ConvertFrom-Json | Out-Null }
  }
}

Test-Case "kit text is ASCII-only" {
  foreach ($f in Get-KitFiles @('*.ps1','*.cmd','*.md','*.json','*.py','*.cs')) {
    $bad = ([System.IO.File]::ReadAllBytes($f.FullName) | Where-Object { $_ -gt 127 }).Count
    Assert ($bad -eq 0) "$($f.Name) has $bad non-ASCII byte(s)"
  }
}

Test-Case "python helpers compile" {
  if (-not (Get-Command python -ErrorAction SilentlyContinue)) { return }   # optional on CI
  # Windows' app-execution-alias stub (WindowsApps\python.exe, installed by default on Windows 11) makes
  # Get-Command find "a python" even with no real interpreter present - it prints a Store-install prompt
  # and exits nonzero, which then read as "voice.py failed to compile" instead of "no python here".
  python --version *> $null
  if ($LASTEXITCODE -ne 0) { return }   # the Store stub, not a real interpreter - treat as "optional on CI"
  foreach ($f in @("voice.py", "transcribe.py")) {
    $p = Join-Path $kit $f
    if (Test-Path $p) { python -m py_compile $p; Assert ($LASTEXITCODE -eq 0) "$f failed to compile" }
  }
}

Test-Case "VERSION is semver and matches the CHANGELOG's top entry" {
  $vf = Join-Path $kit "VERSION"
  Assert (Test-Path $vf) "VERSION file missing"
  $v = (Get-Content $vf -Raw).Trim()
  Assert ($v -match '^\d+\.\d+\.\d+$') "'$v' is not semver"
  $cl = Join-Path $kit "CHANGELOG.md"
  Assert (Test-Path $cl) "CHANGELOG.md missing"
  $top = (Select-String -Path $cl -Pattern '^##\s+(\d+\.\d+\.\d+)' | Select-Object -First 1)
  Assert $top "CHANGELOG has no version heading"
  Assert ($top.Matches[0].Groups[1].Value -eq $v) "CHANGELOG top is $($top.Matches[0].Groups[1].Value), VERSION is $v"
}

Test-Case "scaffold stamps the project with the kit version" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "v"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $p | Out-Null
    $stamp = Join-Path $p ".dad-kit-version"
    Assert (Test-Path $stamp) ".dad-kit-version not written"
    Assert ((Get-Content $stamp -Raw).Trim() -eq (Get-Content (Join-Path $kit "VERSION") -Raw).Trim()) "stamp does not match VERSION"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the signature bank names the .cs file each type lives in, and lookup surfaces it" {
  # Reflection over the DLLs gives signatures but NOT source paths - the exact fact a model kept re-guessing
  # (file name vs class name, editing the wrong file and walking it back). api-surface -AnnotateFiles greps
  # the source and stamps each solution type heading with its .cs file; -Lookup (what close-unit runs on a
  # build error) then hands over the FILE + the signature, so no search is needed.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"
    New-Item -ItemType Directory -Force (Join-Path $p "docs") | Out-Null
    New-Item -ItemType Directory -Force (Join-Path $p "src\Controllers") | Out-Null
    Set-Content (Join-Path $p "src\Controllers\AccountController.cs") -Encoding UTF8 @(
      'namespace X;', 'public class AccountController { public void Login() {} }')
    Set-Content (Join-Path $p "src\Widget.cs") -Encoding UTF8 @(
      'namespace X;', 'public interface IWidget { }')
    # an UNannotated bank, as the C# reflector writes it (backtick-fenced type headings + member lines)
    Set-Content (Join-Path $p "docs\API-SURFACE.md") -Encoding UTF8 @(
      '# API surface', '', '## This solution', '', '### X', '',
      '`class AccountController`', '  - `void Login()`', '',
      '`interface IWidget`')

    $api = Join-Path $kit "api-surface.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $api -AnnotateFiles -ProjectDir $p -Quiet | Out-Null
    $bankFile = Join-Path $p "docs\API-SURFACE.md"
    $bank = Get-Content $bankFile -Raw
    Assert ($bank -match 'class AccountController.*AccountController\.cs') "the class heading was not stamped with its source file"
    Assert ($bank -match 'interface IWidget.*Widget\.cs') "the interface heading was not stamped with its source file"

    # LF, not CRLF: docs\*.md is `* text=auto eol=lf` (.gitattributes). Add-SourceFiles used to hardcode
    # `r`n, silently re-CRLFing API-SURFACE.md on every close-unit-triggered regeneration - the same bug
    # class close-unit.ps1's Save-Text had (commit 9be3aec). Assert on raw bytes, not git's view.
    $rawBank = [System.IO.File]::ReadAllText($bankFile)
    Assert ((([regex]::Matches($rawBank, "`r`n")).Count) -eq 0) "API-SURFACE.md has CRLF line endings after Add-SourceFiles wrote it - regressed"
    Assert ((([regex]::Matches($rawBank, "(?<!`r)`n")).Count) -gt 0) "API-SURFACE.md has no line endings at all after Add-SourceFiles wrote it"

    # -Lookup surfaces the file too (this is what close-unit's Show-Signatures prints on a build error)
    $look = & powershell -NoProfile -ExecutionPolicy Bypass -File $api -Lookup AccountController -ProjectDir $p 2>&1 | Out-String
    Assert ($look -match 'AccountController\.cs') "api-surface -Lookup does not surface the type's source file"

    # idempotent: a second annotate must not append the file twice
    & powershell -NoProfile -ExecutionPolicy Bypass -File $api -AnnotateFiles -ProjectDir $p -Quiet | Out-Null
    $bank2 = Get-Content (Join-Path $p "docs\API-SURFACE.md") -Raw
    Assert ((@([regex]::Matches($bank2, 'AccountController\.cs')).Count) -eq 1) "annotation is not idempotent - the file was stamped twice"
  } finally { Remove-Sandbox $sb }
}

Test-Case "api-surface resolves a type deriving from an ASP.NET framework base (ApplicationUser : IdentityUser)" {
  # The measured bug: the reflector resolved types against bin + the .NET runtime but NOT the ASP.NET Core
  # shared framework, so a type whose BASE lives there (ApplicationUser : IdentityUser) could not resolve and
  # was SILENTLY dropped - dev-agent -Lookup'd it, got nothing, and re-invented it. This builds a tiny
  # FrameworkReference lib with such a type and asserts it now appears. Skips (does not fail) when the SDK or
  # the ASP.NET Core shared framework is unavailable.
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  if (-not (Get-Command dotnet -ErrorAction SilentlyContinue)) { return }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "app"; New-Item -ItemType Directory -Force $p | Out-Null
    Set-Content (Join-Path $p "app.csproj") -Encoding UTF8 @(
      '<Project Sdk="Microsoft.NET.Sdk">',
      '  <PropertyGroup><TargetFramework>net8.0</TargetFramework><Nullable>enable</Nullable></PropertyGroup>',
      '  <ItemGroup><FrameworkReference Include="Microsoft.AspNetCore.App" /></ItemGroup>',
      '</Project>')
    Set-Content (Join-Path $p "User.cs") -Encoding UTF8 @(
      'using Microsoft.AspNetCore.Identity;',
      'namespace App;',
      'public class ApplicationUser : IdentityUser { public string? FullName { get; set; } }')
    & dotnet build $p -c Release --nologo -v q *> $null
    if ($LASTEXITCODE -ne 0) { return }   # no ASP.NET Core shared framework here -> skip, do not fail
    & $exe --api-surface $p *> $null
    $surfaceFile = Join-Path $p ".claude\API-SURFACE.md"   # 0.60.0: the default output moved out of docs\
    Assert (Test-Path $surfaceFile) "api-surface wrote no surface for the ASP.NET fixture"
    Assert ((Get-Content $surfaceFile -Raw) -match 'class ApplicationUser') "api-surface dropped ApplicationUser : IdentityUser - the ASP.NET Core shared framework is not in the reflector's resolver paths"
  } finally { Remove-Sandbox $sb }
}

Test-Case "stack profiles are FRAGMENTS (no kit-owned sections to go stale)" {
  # They used to be full CLAUDE.md files and drifted badly behind templates/generic (old Modes wording,
  # no Secrets, no Task-tool rule). Keeping them fragments makes that impossible.
  $owned = @('## Modes', '## Design doc', '## Working agreement', '## Web / grounding', '## Secrets',
             '## Proven recipes')
  foreach ($p in Get-ChildItem (Join-Path $kit "templates") -Directory) {
    if ($p.Name -in @('generic', '_common')) { continue }
    $prof = Join-Path $p.FullName "PROFILE.md"
    Assert (Test-Path $prof) "$($p.Name) has no PROFILE.md"
    Assert (-not (Test-Path (Join-Path $p.FullName "CLAUDE.md"))) `
      "$($p.Name) still has a CLAUDE.md - stack profiles must be PROFILE.md fragments"
    # A stack dir must NOT carry a design-doc template: DESIGN.md/TEDD.md live ONLY in _common, or a copy
    # goes stale. Unity shipped a divergent docs/TEDD.md (old shape: stories inline, no contracts/security)
    # while the scaffold used the _common one - reconciled in 0.31.0 by deleting it and asserting it here.
    foreach ($dd in @("docs\DESIGN.md","docs\TEDD.md")) {
      Assert (-not (Test-Path (Join-Path $p.FullName $dd))) `
        "$($p.Name) ships $dd - the design doc template lives ONLY in _common (a stack copy drifts)"
    }
    $t = Get-Content $prof -Raw
    foreach ($s in $owned) {
      Assert ($t -notmatch [regex]::Escape($s)) "$($p.Name)/PROFILE.md contains kit-owned section '$s'"
    }
  }
}

Test-Case "stack profiles pin no toolchain version number" {
  # A hardcoded '.NET 8' is stale the day .NET 9 ships. Profiles must tell the model to DETECT instead.
  foreach ($p in Get-ChildItem (Join-Path $kit "templates") -Directory) {
    $prof = Join-Path $p.FullName "PROFILE.md"
    if (-not (Test-Path $prof)) { continue }
    $n = 0
    foreach ($line in Get-Content $prof) {
      $n++
      # allow the Unity editor-path placeholder <VER> and prose about LTS/odd-even
      if ($line -match '(?i)\.NET\s+\d+(\.\d+)?\b' -or $line -match '(?i)\bnet\d+\.0\b' -or $line -match '(?i)\bPython\s+3\.\d+\b') {
        Assert $false "$($p.Name)/PROFILE.md line $n pins a version: $($line.Trim())"
      }
    }
  }
}

Test-Case "the kit's own server keeps a broad TFM + RollForward" {
  # Deliberate: net8.0 + RollForward=LatestMajor builds on 8+ and RUNS on any 8+ runtime. Bumping the TFM
  # would narrow compatibility AND break the exe path baked into every .mcp.json.
  $csproj = Get-Content (Join-Path $kit "local-tools\local-tools.csproj") -Raw
  Assert ($csproj -match '<TargetFramework>net8\.0</TargetFramework>') "server TFM changed - .mcp.json exe paths would break"
  Assert ($csproj -match '<RollForward>LatestMajor</RollForward>') "RollForward=LatestMajor missing - the exe would demand exactly .NET 8"
  foreach ($rel in @(".mcp.json", "templates\_common\.mcp.json", "templates\unity\.mcp.json")) {
    $p = Join-Path $kit $rel
    if (Test-Path $p) { Assert ((Get-Content $p -Raw) -match 'net8\.0') "$rel exe path does not match the server TFM" }
  }
}

Test-Case "dev-path placeholder preserved in ALL configs (move-safety)" {
  # install.ps1 rewrites this token on the target machine. A baked-in absolute path here means a
  # folder-copy install lands broken - which is the primary distribution path, so check every config.
  foreach ($rel in @(".mcp.json", "templates\_common\.mcp.json", "templates\unity\.mcp.json")) {
    $p = Join-Path $kit $rel
    if (-not (Test-Path $p)) { continue }
    $s = Get-Content $p -Raw
    # as JSON text holds it: every backslash doubled
    Assert ($s.Contains($kitDevPath.Replace('\', '\\') + '\\')) "$rel lost the dev-path placeholder ($kitDevPath)"
    Assert ($s -notmatch 'claude-local') "$rel has this machine's path baked in"
  }
}

Test-Case "package-kit produces a clean, installable copy" {
  $sb = New-Sandbox
  # The package is copied from the LIVE folder, so the scratch folder has to be excluded by name. A probe
  # file is put there for the duration of this case (a fresh clone has no _tmp at all, and an assertion
  # that nothing from an absent folder was packaged would prove nothing). Found 2026-11-25: _tmp shipped.
  $scratch = Join-Path $kit "_tmp"; $madeScratch = -not (Test-Path -LiteralPath $scratch)
  if ($madeScratch) { New-Item -ItemType Directory -Force $scratch | Out-Null }
  $probe = Join-Path $scratch ("package-probe-" + [guid]::NewGuid().ToString("N").Substring(0, 8) + ".txt")
  "scratch - must never be packaged" | Set-Content -LiteralPath $probe -Encoding ASCII
  try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "package-kit.ps1") -OutDir $sb -Folder | Out-Null
    Assert ($LASTEXITCODE -eq 0) "package-kit exited $LASTEXITCODE"
    $v = (Get-Content (Join-Path $kit "VERSION") -Raw).Trim()
    $out = Join-Path $sb "DrDad-v$v"
    Assert (Test-Path $out) "package folder not created"
    foreach ($f in @("VERSION","install.cmd","models.json","test-kit.ps1","local-tools\Tools.cs")) {
      Assert (Test-Path (Join-Path $out $f)) "package missing $f"
    }
    foreach ($junk in @("local-tools\bin","local-tools\obj","_tempReference","docs\.index",".git","_tmp")) {
      Assert (-not (Test-Path (Join-Path $out $junk))) "package should not contain $junk"
    }
    $leaked = @(Get-ChildItem -LiteralPath $out -Recurse -File -Force | Where-Object { $_.Name -like 'package-probe-*' })
    Assert ($leaked.Count -eq 0) "a file from the kit's _tmp scratch folder was packaged: $(($leaked | ForEach-Object { $_.FullName.Substring($out.Length + 1) }) -join ', ')"
    Assert ((Get-Content (Join-Path $out ".mcp.json") -Raw).Contains($kitDevPath.Replace('\', '\\') + '\\')) "packaged .mcp.json lost the placeholder"
  } finally {
    Remove-Item -LiteralPath $probe -Force -ErrorAction SilentlyContinue
    if ($madeScratch) { Remove-Item -LiteralPath $scratch -Force -Recurse -ErrorAction SilentlyContinue }
    Remove-Sandbox $sb
  }
}

# ---------------------------------------------------------------- inventory consistency
Write-Host "-- inventory --" -ForegroundColor Cyan

$commands = (Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md).BaseName
$agents   = (Get-ChildItem (Join-Path $kit "global\agents")   -Filter *.md).BaseName
$uninstall = Get-Content (Join-Path $kit "uninstall.ps1") -Raw

Test-Case "uninstall.ps1 lists every command (and no ghosts)" {
  $m = [regex]::Match($uninstall, '\$commands\s*=\s*@\(([^)]*)\)')
  Assert $m.Success "could not find `$commands array"
  $listed = [regex]::Matches($m.Groups[1].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
  $missing = $commands | Where-Object { $listed -notcontains $_ }
  $ghosts  = $listed  | Where-Object { $commands -notcontains $_ }
  Assert (-not $missing) "not listed: $($missing -join ', ')"
  Assert (-not $ghosts)  "listed but no file: $($ghosts -join ', ')"
}

Test-Case "uninstall.ps1 lists every agent (and no ghosts)" {
  $m = [regex]::Match($uninstall, '\$agents\s*=\s*@\(([^)]*)\)')
  Assert $m.Success "could not find `$agents array"
  $listed = [regex]::Matches($m.Groups[1].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
  $missing = $agents | Where-Object { $listed -notcontains $_ }
  $ghosts  = $listed | Where-Object { $agents  -notcontains $_ }
  Assert (-not $missing) "not listed: $($missing -join ', ')"
  Assert (-not $ghosts)  "listed but no file: $($ghosts -join ', ')"
}

Test-Case "state-mutating scripts confine real-machine writes behind a param guard" {
  # R35's motivating bug: uninstall.ps1's PATH/DAD_HOME/~/.bashrc cleanup ran UNCONDITIONALLY, so a
  # "sandboxed" test run (uninstall.ps1 -ClaudeDir <sandbox>) silently mutated the REAL machine anyway.
  # This is a static, mechanical gate for that class of bug: find real-machine mutation call SHAPES, then
  # require each one sit inside an `if ($SomeScriptParam) { ... } [else { ... }]` guard - not pinned to
  # today's exact wording or line numbers (that broke last time - R28/R29), so a differently-worded future
  # script still gets caught. Extendable: add more install/uninstall/teardown scripts to the list below.
  $stateMutatingScripts = @("uninstall.ps1")

  $dangerPatterns = @(
    '\[Environment\]::(Set|Remove)EnvironmentVariable\([^)]*,\s*"(User|Machine)"\s*\)',
    '\bollama\s+rm\b',
    'Remove-Item[^\r\n]*\$(?:env:)?(USERPROFILE|HOME)\b',
    '(Set|Remove|New)-ItemProperty\b[^\r\n]*(HKCU:|HKLM:)'
  )

  # A script's own declared parameters are the only things that count as a "guard" - being inside an
  # if-block on ANY condition is not the shape to detect (that would accept any stray if-wrapper).
  function Get-ScriptParamNames([string]$src) {
    $m = [regex]::Match($src, '(?ms)^\s*param\s*\(')
    if (-not $m.Success) { return @() }
    $start = $m.Index + $m.Length - 1
    $depth = 0; $end = -1
    for ($i = $start; $i -lt $src.Length; $i++) {
      if ($src[$i] -eq '(') { $depth++ }
      elseif ($src[$i] -eq ')') { $depth--; if ($depth -eq 0) { $end = $i; break } }
    }
    if ($end -lt 0) { return @() }
    $block = $src.Substring($start, $end - $start)
    return [regex]::Matches($block, '\$(\w+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
  }

  # Character ranges covered by `if ($param) { ... }` and, if present, its immediately-following
  # `else { ... }` - the exact shape uninstall.ps1 uses today (skip message in the if, real mutation in
  # the else), found via brace-depth counting so it is not line-number-fragile.
  function Get-GuardedRegions([string]$src, [string[]]$paramNames) {
    $regions = New-Object System.Collections.Generic.List[object]
    foreach ($pn in $paramNames) {
      foreach ($m in [regex]::Matches($src, "if\s*\(\s*\`$$pn\s*\)\s*\{")) {
        $braceStart = $m.Index + $m.Length - 1
        $depth = 0; $end = -1
        for ($i = $braceStart; $i -lt $src.Length; $i++) {
          if ($src[$i] -eq '{') { $depth++ }
          elseif ($src[$i] -eq '}') { $depth--; if ($depth -eq 0) { $end = $i; break } }
        }
        if ($end -lt 0) { continue }
        $regionEnd = $end
        $rest = $src.Substring($end + 1)
        $elseMatch = [regex]::Match($rest, '^\s*else\s*\{')
        if ($elseMatch.Success) {
          $elseBraceStart = $end + 1 + $elseMatch.Index + $elseMatch.Length - 1
          $depth2 = 0
          for ($j = $elseBraceStart; $j -lt $src.Length; $j++) {
            if ($src[$j] -eq '{') { $depth2++ }
            elseif ($src[$j] -eq '}') { $depth2--; if ($depth2 -eq 0) { $regionEnd = $j; break } }
          }
        }
        $regions.Add([PSCustomObject]@{ Start = $m.Index; End = $regionEnd })
      }
    }
    return $regions
  }

  function Find-UnguardedMutations([string]$src, [string]$label) {
    $regions = Get-GuardedRegions $src (Get-ScriptParamNames $src)
    $unguarded = @()
    foreach ($pat in $dangerPatterns) {
      foreach ($mm in [regex]::Matches($src, $pat)) {
        $idx = $mm.Index
        if (-not ($regions | Where-Object { $idx -ge $_.Start -and $idx -le $_.End })) {
          $unguarded += "$label : '$($mm.Value)' (offset $idx) is not inside an if(<param>){...}[else{...}] guard"
        }
      }
    }
    return $unguarded
  }

  $violations = @()
  foreach ($s in $stateMutatingScripts) {
    $p = Join-Path $kit $s
    Assert (Test-Path $p) "$s not found at kit root"
    $violations += Find-UnguardedMutations (Get-Content $p -Raw) $s
  }
  Assert (-not $violations) ("real-machine mutation not confined behind a param guard:`n" + ($violations -join "`n"))
}

Test-Case "the param-guard detector actually has teeth: an unguarded mutation IS flagged" {
  # The previous Test-Case only proves uninstall.ps1 passes TODAY - a positive result. That alone does not
  # prove the detector would catch a regression: it could pass vacuously (e.g. a typo'd regex that never
  # matches anything). This proves the negative case on a throwaway scratch script - never the real
  # uninstall.ps1 - that reconstructs its real shape (same param name, same danger call) but with the
  # `if ($ClaudeDir) {...} else {...}` guard removed, so the mutation is unconditional. The detector must
  # report at least one violation, or it has no teeth.
  $dangerPatterns = @(
    '\[Environment\]::(Set|Remove)EnvironmentVariable\([^)]*,\s*"(User|Machine)"\s*\)',
    '\bollama\s+rm\b',
    'Remove-Item[^\r\n]*\$(?:env:)?(USERPROFILE|HOME)\b',
    '(Set|Remove|New)-ItemProperty\b[^\r\n]*(HKCU:|HKLM:)'
  )

  function Get-ScriptParamNames([string]$src) {
    $m = [regex]::Match($src, '(?ms)^\s*param\s*\(')
    if (-not $m.Success) { return @() }
    $start = $m.Index + $m.Length - 1
    $depth = 0; $end = -1
    for ($i = $start; $i -lt $src.Length; $i++) {
      if ($src[$i] -eq '(') { $depth++ }
      elseif ($src[$i] -eq ')') { $depth--; if ($depth -eq 0) { $end = $i; break } }
    }
    if ($end -lt 0) { return @() }
    $block = $src.Substring($start, $end - $start)
    return [regex]::Matches($block, '\$(\w+)') | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique
  }

  function Get-GuardedRegions([string]$src, [string[]]$paramNames) {
    $regions = New-Object System.Collections.Generic.List[object]
    foreach ($pn in $paramNames) {
      foreach ($m in [regex]::Matches($src, "if\s*\(\s*\`$$pn\s*\)\s*\{")) {
        $braceStart = $m.Index + $m.Length - 1
        $depth = 0; $end = -1
        for ($i = $braceStart; $i -lt $src.Length; $i++) {
          if ($src[$i] -eq '{') { $depth++ }
          elseif ($src[$i] -eq '}') { $depth--; if ($depth -eq 0) { $end = $i; break } }
        }
        if ($end -lt 0) { continue }
        $regionEnd = $end
        $rest = $src.Substring($end + 1)
        $elseMatch = [regex]::Match($rest, '^\s*else\s*\{')
        if ($elseMatch.Success) {
          $elseBraceStart = $end + 1 + $elseMatch.Index + $elseMatch.Length - 1
          $depth2 = 0
          for ($j = $elseBraceStart; $j -lt $src.Length; $j++) {
            if ($src[$j] -eq '{') { $depth2++ }
            elseif ($src[$j] -eq '}') { $depth2--; if ($depth2 -eq 0) { $regionEnd = $j; break } }
          }
        }
        $regions.Add([PSCustomObject]@{ Start = $m.Index; End = $regionEnd })
      }
    }
    return $regions
  }

  function Find-UnguardedMutations([string]$src, [string]$label) {
    $regions = Get-GuardedRegions $src (Get-ScriptParamNames $src)
    $unguarded = @()
    foreach ($pat in $dangerPatterns) {
      foreach ($mm in [regex]::Matches($src, $pat)) {
        $idx = $mm.Index
        if (-not ($regions | Where-Object { $idx -ge $_.Start -and $idx -le $_.End })) {
          $unguarded += "$label : '$($mm.Value)' (offset $idx) is not inside an if(<param>){...}[else{...}] guard"
        }
      }
    }
    return $unguarded
  }

  # Scratch reconstruction of uninstall.ps1's real shape (param name $ClaudeDir, same danger call), but
  # with the if/else guard stripped out - the mutation now runs unconditionally.
  $unguardedScratch = @'
param(
  [string]$ClaudeDir = ""
)
$claude = if ($ClaudeDir) { $ClaudeDir } else { Join-Path $env:USERPROFILE ".claude" }

Write-Host "== Removing cross-shell wiring (PATH, DAD_HOME, ~/.bashrc block) =="
$root = $PSScriptRoot
$userPath = [Environment]::GetEnvironmentVariable("Path", "User")
if ($userPath) {
  $kept = ($userPath -split ';' | Where-Object { $_ -and ($_.TrimEnd('\') -ine $root.TrimEnd('\')) })
  $new = ($kept -join ';')
  if ($new -ne $userPath) { [Environment]::SetEnvironmentVariable("Path", $new, "User"); Write-Host "  removed $root from USER PATH" }
}
'@

  $result = Find-UnguardedMutations $unguardedScratch "scratch-unguarded-uninstall.ps1"
  Assert ($result.Count -gt 0) "detector found NO violations in a script whose guard was deliberately removed - it has no teeth"
}

Test-Case "each agent's frontmatter name matches its filename" {
  foreach ($f in Get-ChildItem (Join-Path $kit "global\agents") -Filter *.md) {
    $head = (Get-Content $f.FullName -TotalCount 6) -join "`n"
    $m = [regex]::Match($head, '(?m)^name:\s*(\S+)\s*$')
    Assert $m.Success "$($f.Name): no 'name:' in frontmatter"
    Assert ($m.Groups[1].Value -eq $f.BaseName) "$($f.Name): name '$($m.Groups[1].Value)' != filename"
  }
}

Test-Case "every agent referenced by a command exists" {
  foreach ($f in Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md) {
    $text = Get-Content $f.FullName -Raw
    foreach ($mm in [regex]::Matches($text, '\b([a-z][a-z0-9-]*-agent)\b')) {
      $n = $mm.Groups[1].Value
      Assert ($agents -contains $n) "$($f.Name) references '$n' which is not in global\agents"
    }
  }
}

Test-Case "agent-spawning commands name the Task tool" {
  # A local model that reaches for the Skill tool gets 'Unknown skill' and stalls the whole run.
  # MENTIONING an agent is not the same as SPAWNING one: /stories and /taskmap now name scribe-agent and
  # taskmap-agent only to say they must NOT be spawned (R32 - three loops, 920/947/1023 calls, all inside a
  # subagent). Keying on the mention made this test fire on the very fix it should be protecting, so it
  # keys on the spawn instead - and separately insists that a command naming an agent either spawns it
  # properly or forbids it explicitly. Ambiguity is what a weak model resolves by guessing.
  foreach ($f in Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md) {
    $text = Get-Content $f.FullName -Raw
    $spawns  = ($text -match 'subagent_type')
    $forbids = ($text -match '(?i)do\s+NOT\s+spawn')
    if ($spawns) {
      Assert ($text -match 'Task tool') "$($f.Name) spawns an agent but never says 'Task tool'"
    } elseif ($text -match '\b[a-z][a-z0-9-]*-agent\b') {
      Assert $forbids "$($f.Name) names an agent without either spawning it or saying not to - the model will guess"
    }
  }
}

# Anti-fragmentation: a custom command whose name matches a Claude Code built-in is SILENTLY SHADOWED
# (it just never loads), and there is a known bug where one collision can break all custom commands.
# Refresh this list from `claude` docs occasionally; it is a point-in-time snapshot.
$builtinCommands = @('init','memory','mcp','agents','permissions','plan','model','effort','context','compact',
 'btw','clear','reset','new','resume','continue','branch','fork','teleport','tp','remote-control','rc','cd',
 'add-dir','diff','code-review','simplify','review','security-review','rewind','checkpoint','undo','batch',
 'tasks','bashes','background','bg','stop','exit','quit','goal','loop','proactive','schedule','routines',
 'workflows','autofix-pr','config','settings','theme','tui','keybindings','statusline','color','scroll-speed',
 'terminal-setup','help','usage','cost','stats','status','export','copy','doctor','debug','hooks','insights',
 'feedback','bug','share','advisor','voice','recorder','ide','chrome','desktop','app','plugin',
 'install-github-app','install-slack-app','ultraplan','ultrareview','remote-env','web-setup','run','verify',
 'run-skill-generator','login','logout','mobile','ios','android','radio','upgrade','passes','release-notes',
 'powerup','team-onboarding','rename','focus','reload-plugins','reload-skills','heapdump','sandbox',
 'privacy-settings','usage-credits','extra-usage','setup-bedrock','setup-vertex','vendor-id','skill','vim',
 'pr-comments')
$builtinAgentTypes = @('claude','claude-code-guide','Explore','general-purpose','Plan','statusline-setup','fork')

Test-Case "no command shadows a Claude Code built-in" {
  $clash = $commands | Where-Object { $builtinCommands -contains $_.ToLower() }
  Assert (-not $clash) "these would be silently shadowed: $($clash -join ', ')"
}

Test-Case "no agent shadows a built-in agent type" {
  $clash = $agents | Where-Object { $builtinAgentTypes -contains $_ }
  Assert (-not $clash) "collides with a built-in agent type: $($clash -join ', ')"
}

Test-Case "install rewrites the dev-path placeholder in BOTH commands and agents" {
  # A plain Copy-Item for agents left librarian-agent's absolute doc-stats.ps1 path pointing at the DEV
  # machine, so the counter silently could not run after a folder-copy install.
  $lines = Get-Content (Join-Path $kit "install.ps1")
  foreach ($dir in @('commands', 'agents')) {
    $hasPlaceholder = @(Get-ChildItem (Join-Path $kit "global\$dir") -Filter *.md |
                        Where-Object { $t = Get-Content $_.FullName -Raw; $t.Contains($kitDevPath) -or $t.Contains($kitDevPathPre) }).Count -gt 0
    if (-not $hasPlaceholder) { continue }
    # find the line that enumerates that folder, then look a few lines ahead for the placeholder rewrite
    $idx = -1
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($lines[$i] -like "*global\$dir*" -and $lines[$i] -like "*Get-ChildItem*") { $idx = $i; break }
    }
    Assert ($idx -ge 0) "install.ps1 does not enumerate global\$dir with Get-ChildItem (a plain Copy-Item cannot rewrite paths)"
    $window = ($lines[$idx..([Math]::Min($idx + 4, $lines.Count - 1))] -join "`n")
    Assert ($window -like '*Convert-DevPath *') `
      "install.ps1 enumerates global\$dir but does not call Convert-DevPath on what it copies - the dev-path placeholder would ship unrewritten"
  }
}

Test-Case "every executable a command tells the model to run is permitted" {
  # A command that shells out to something missing from settings.json's allow list hits a permission
  # prompt and gets silently skipped in an autonomous loop. That is exactly how close-unit.ps1 never ran
  # for a whole /build session: 'powershell' was not allowed.
  $allow = (Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json).permissions.allow
  $allowed = @($allow | ForEach-Object { if ($_ -match '^Bash\(([^:)]+)') { $Matches[1] } })
  foreach ($f in Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md) {
    $text = Get-Content $f.FullName -Raw
    foreach ($mm in [regex]::Matches($text, '(?m)^\s*(?:```\s*)?([a-z][a-z0-9_.-]*)\s+[^\r\n]*(?:\.ps1|\.cmd|--reindex)')) {
      $exe = $mm.Groups[1].Value
      if ($exe -in @('rem','note','it','the','and','powershell','pwsh','cmd')) {
        Assert ($allowed -contains $exe -or $exe -notin @('powershell','pwsh','cmd')) `
          "$($f.Name) runs '$exe' but settings.json does not allow Bash($exe`:*)"
      }
    }
  }
  # explicit: the close-out script is the load-bearing one
  $usesPs = @(Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md |
              Where-Object { (Get-Content $_.FullName -Raw) -match 'powershell\s' })
  if ($usesPs.Count -gt 0) {
    Assert ($allowed -contains 'powershell') `
      "$(($usesPs.Name) -join ', ') invoke powershell but Bash(powershell:*) is not in the allow list"
  }
}

Test-Case "install.ps1's command echo matches the actual commands" {
  # The echo drifted during the 0.9.8 rename (it advertised agents that do not exist). It is the first
  # thing a user reads after installing, so it must not lie.
  $echo = (Get-Content (Join-Path $kit "install.ps1") | Where-Object { $_ -like '*commands: /scaffold*' }) -join ' '
  Assert $echo "install.ps1 has no command echo line"
  # Only the part before 'agents:' - the agents half uses '/' as a separator, not as a command prefix.
  $cmdPart = ($echo -split 'agents:')[0]
  foreach ($c in $commands) { Assert ($cmdPart -match "/$([regex]::Escape($c))\b") "install echo omits /$c" }
  foreach ($m in [regex]::Matches($cmdPart, '/([a-z][a-z0-9-]*)')) {
    Assert ($commands -contains $m.Groups[1].Value) "install echo advertises /$($m.Groups[1].Value) which is not a command"
  }
}

Test-Case "no retired name is still shipped as a command or agent" {
  # install.ps1 deletes retired names from ~/.claude; the kit itself must not re-add them.
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  $m = [regex]::Match($inst, '\$retiredCommands\s*=\s*@\(([^)]*)\)')
  Assert $m.Success "install.ps1 has no `$retiredCommands list"
  $retired = [regex]::Matches($m.Groups[1].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value }
  foreach ($r in $retired) {
    Assert ($commands -notcontains $r) "'$r' is listed as retired but still exists as a command"
  }
  $ma = [regex]::Match($inst, '\$retiredAgents\s*=\s*@\(([^)]*)\)')
  if ($ma.Success) {
    foreach ($r in ([regex]::Matches($ma.Groups[1].Value, '"([^"]+)"') | ForEach-Object { $_.Groups[1].Value })) {
      Assert ($agents -notcontains $r) "'$r' is listed as retired but still exists as an agent"
    }
  }
}

Test-Case "every .ps1 has a .cmd wrapper" {
  foreach ($f in Get-ChildItem $kit -Filter *.ps1 -File) {
    if ($f.Name -eq "docs-dir.ps1") { continue }   # dot-sourced library (S19), not a runnable command
    if ($f.Name -eq "harness-versions.ps1") { continue }   # dot-sourced library (S17), not a runnable command
    if ($f.Name -eq "install-mode.ps1") { continue }   # dot-sourced library (S29), not a runnable command
    if ($f.Name -eq "verify-lib.ps1") { continue }   # dot-sourced library (S49), not a runnable command
    Assert (Test-Path (Join-Path $kit "$($f.BaseName).cmd")) "$($f.Name) has no .cmd wrapper"
  }
}

Test-Case "each command has description frontmatter" {
  foreach ($f in Get-ChildItem (Join-Path $kit "global\commands") -Filter *.md) {
    $head = (Get-Content $f.FullName -TotalCount 5) -join "`n"
    Assert ($head -match '(?m)^description:\s*\S') "$($f.Name): missing 'description:'"
  }
}

# S49 AC3: /proto asks about a command line's conventions in its OPTIONS step - above the wait, and so
# before any code is written. A step is the line that starts 'N. ' plus what follows it, up to the line
# that starts the next step. Returns one string per problem; takes TEXT so a seeded violation can be tested.
function Find-ProtoCliConventionProblems([string]$text) {
  $lines = @($text -split "\r?\n")
  $out = New-Object System.Collections.Generic.List[string]
  $start = @{}   # step number -> index of its first line; each step is looked for below the one before it
  $from = 0
  foreach ($n in 1..4) {
    $start[$n] = -1
    for ($i = $from; $i -lt $lines.Count; $i++) { if ($lines[$i].StartsWith("$n. ")) { $start[$n] = $i; break } }
    if ($start[$n] -lt 0) { $out.Add("the loop has no line starting '$n. ' (looked below the start of the step before it)"); return $out.ToArray() }
    $from = $start[$n] + 1
  }
  $step1 = ($lines[$start[1]..($start[2] - 1)]) -join "`n"
  $step3 = ($lines[$start[3]..($start[4] - 1)]) -join "`n"
  # \s+ between two words: a phrase wrapped across a line break still counts.
  $needs = @(@('--help', '--help'), @('exit code', '(?i)exit\s+code'), @('stdout', 'stdout'), @('stderr', 'stderr'),
             @('argument style', '(?i)argument\s+style'), @('ASK (upper case - ask, never assume)', '\bASK\b'))
  foreach ($need in $needs) {
    if ($step1 -cnotmatch $need[1]) { $out.Add("step 1 (the options step) does not name $($need[0])") }
  }
  if ($step3 -cnotmatch 'dated') { $out.Add("step 3 (record the decision) does not say 'dated'") }
  if ($step3 -cnotmatch '(?i)CLI\s+conventions') { $out.Add("step 3 (record the decision) does not mention the CLI conventions") }
  # The conventions are asked before any code: options (step 1) -> a WAIT step -> the prototype step.
  $wait = -1; $proto = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($wait -lt 0 -and $lines[$i] -cmatch '^\d+\. WAIT\b') { $wait = $i }
    if ($proto -lt 0 -and $lines[$i] -cmatch '^\d+\. Prototype\b') { $proto = $i }
  }
  if ($wait -lt $start[2]) { $out.Add("no step starting 'WAIT' follows the options step") }
  if ($proto -lt 0) { $out.Add("no step starts with 'Prototype'") }
  elseif ($proto -lt $wait) { $out.Add("the prototype step comes before the WAIT step - code would be written before the conventions are chosen") }
  return $out.ToArray()
}

Test-Case "S49 AC3: /proto's options step asks about CLI conventions before code is written" {
  $text = Get-Content (Join-Path $kit "global\commands\proto.md") -Raw
  $r = @(Find-ProtoCliConventionProblems $text)
  Assert ($r.Count -eq 0) ("global\commands\proto.md: " + ($r -join "; "))

  # Seed: the SAME file with step 1's conventions moved below step 4 (asked after the prototype) must fail.
  $s1 = [regex]::Match($text, '(?ms)^1\. (.*?)(?=^2\. )')
  Assert $s1.Success "seed: could not cut step 1 out of proto.md"
  $moved = $text.Remove($s1.Index, $s1.Length).Insert($s1.Index, "1. Propose 2-3 options with tradeoffs; recommend one.`n")
  $s4 = [regex]::Match($moved, '(?m)^4\. .*\n(?:[ \t]+.*\n)*')
  Assert $s4.Success "seed: could not find the end of step 4 in proto.md"
  $moved = $moved.Insert($s4.Index + $s4.Length, "   " + $s1.Groups[1].Value.TrimEnd() + "`n")
  Assert ($moved.Contains('--help') -and $moved.Contains('stderr')) "seed: the moved text lost the conventions - it must still carry them, only too late"
  $r = @(Find-ProtoCliConventionProblems $moved)
  Assert (@($r | Where-Object { $_ -like "step 1*" }).Count -eq 6) ("seed: conventions moved below step 4 must report all six step-1 names missing, got: [" + ($r -join '; ') + "]")
}

# ---------------------------------------------------------------- models manifest
Write-Host "-- models --" -ForegroundColor Cyan
$mfPath = Join-Path $kit "models.json"

Test-Case "README's version banner matches VERSION" {
  # It said 0.9.0 for eight releases. The version is the first thing a reader sees.
  $v = (Get-Content (Join-Path $kit "VERSION") -Raw).Trim()
  $readme = Get-Content (Join-Path $kit "README.md") -Raw
  Assert ($readme -match "\*\*Version\s+$([regex]::Escape($v))\*\*") "README banner does not say **Version $v**"
}

Test-Case "S48 AC1: README states the suite size as a floor, and the Test-Case count is above it and less than 50 above it" {
  # README said "270 checks" while the suite defined more than 300. An exact figure goes stale with every
  # case added, so README carries a FLOOR and this case holds it: the count is above the floor and less
  # than 50 above it - at 50 README moves to a higher multiple of 10. One case name is single-quoted,
  # hence both quote characters in the pattern.
  $readme = Get-Content (Join-Path $kit "README.md") -Raw
  $n = @(Select-String -Path (Join-Path $kit "test-kit.ps1") -Pattern '^\s*Test-Case\s+["'']').Count
  $m = [regex]::Match($readme, 'more than (\d+) checks')
  Assert $m.Success "README does not state the suite size as 'more than N checks' (test-kit.ps1 defines $n cases)"
  $floor = [int]$m.Groups[1].Value
  Assert (($floor % 10) -eq 0) "README's floor is $floor, not a multiple of 10 (test-kit.ps1 defines $n cases)"
  Assert ($n -gt $floor) "README says 'more than $floor checks' but test-kit.ps1 defines $n cases - not above the floor"
  Assert ($n -lt ($floor + 50)) "README says 'more than $floor checks' but test-kit.ps1 defines $n cases - 50 or more above the floor; move README to a higher multiple of 10"
}

Test-Case "S48 AC2: README names exactly the commit trailers close-unit writes and says closed:close-unit is a stamp in the story heading" {
  # README listed closed:close-unit among the trailers. It is in no commit message: close-unit writes it
  # into the Status comment of the story heading in docs/STORIES.md. The names come from the lines that
  # build $trailers in close-unit.ps1 (one -m paragraph each; there is no --trailer option anywhere).
  $readme = Get-Content (Join-Path $kit "README.md") -Raw
  $cu = Get-Content (Join-Path $kit "close-unit.ps1") -Raw
  $written = @([regex]::Matches($cu, '\$trailers \+= @\(''-m'', "([A-Za-z-]+):') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique)
  Assert ($written.Count -ge 1) 'no $trailers += @(''-m'', "Name: ...") line found in close-unit.ps1 - this case would prove nothing'
  Assert ($readme -notmatch '(?i)trailers?\s*\([^)]*closed:close-unit') "README lists closed:close-unit among the trailers - it is a stamp in the story heading in docs/STORIES.md, not part of any commit message"
  # The same claim in prose, outside any list: "a `closed:close-unit` trailer" / "... commit trailer".
  # Only the adjective form matches (the id, an optional closing backtick or quote, whitespace, an
  # optional "commit", then "trailer"), so "`closed:close-unit`, and ... adds commit trailers (" does not.
  $adj = [regex]::Match($readme, '(?i)closed:close-unit[`"'']?\s+(commit\s+)?trailer')
  Assert (-not $adj.Success) "README calls closed:close-unit a trailer ('$($adj.Value -replace '\s+', ' ')') - it is a stamp in the story heading in docs/STORIES.md, not part of any commit message"
  $lists = [regex]::Matches($readme, 'commit trailers\s*\(([^)]*)\)')
  Assert ($lists.Count -eq 1) "README must carry exactly one 'commit trailers (...)' list; found $($lists.Count) (close-unit.ps1 writes: $($written -join ', '))"
  $named = @()
  foreach ($tm in [regex]::Matches($lists[0].Groups[1].Value, '`([^`]*)`')) {
    $t = $tm.Groups[1].Value
    Assert ($t -cmatch '^[A-Za-z-]+:$') "README's commit trailer list has '$t' - not a trailer name followed by one colon"
    $name = $t.TrimEnd(':')
    Assert ($written -ccontains $name) "README names the commit trailer '$t' but close-unit.ps1 writes only: $($written -join ', ')"
    $named += $name
  }
  $named = @($named | Sort-Object -Unique)
  Assert ($named.Count -eq $written.Count) "README names $($named.Count) commit trailer(s) [$($named -join ', ')]; close-unit.ps1 writes $($written.Count) [$($written -join ', ')]"
  Assert ($readme -match '(?i)closed:close-unit[\s\S]{0,200}?(story heading|STORIES\.md)|(story heading|STORIES\.md)[\s\S]{0,200}?closed:close-unit') "README does not say closed:close-unit is a stamp in the story heading (docs/STORIES.md)"
}

Test-Case "S48 AC3: README and CHEATSHEET list the gates dad gates-smoke provokes and each list equals the provocations in dad-gates-smoke.ps1" {
  # README said gates-smoke "provokes each gate" and the CHEATSHEET row said "provokes each one". It
  # provokes the ones in its $gates table, and both documents now name them, so a provocation added or
  # removed in the script fails here until each document follows.
  # 'lead' is how the document gets from the command to the verb: README writes `dad gates-smoke` provokes;
  # CHEATSHEET is a table row, so the command cell and the rest of that one line sit in between.
  $gs = Get-Content (Join-Path $kit "dad-gates-smoke.ps1") -Raw
  $ids = @([regex]::Matches($gs, '(?m)^\s*"([a-z-]+)"\s*=\s*\$\{function:Test-') | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
  Assert ($ids.Count -ge 1) 'no "<gate-id>" = ${function:Test-...} row found in dad-gates-smoke.ps1 - this case would prove nothing'
  $words = @{ one = 1; two = 2; three = 3; four = 4; five = 5; six = 6; seven = 7; eight = 8; nine = 9; ten = 10 }
  $held = @(
    @{ name = 'README.md';     lead = 'gates-smoke`\s+provokes' },
    @{ name = 'CHEATSHEET.md'; lead = 'gates-smoke\b[^\r\n]*?\bprovokes' }
  )
  foreach ($h in $held) {
    $doc = $h.name
    $text = Get-Content (Join-Path $kit $doc) -Raw
    $mentions = [regex]::Matches($text, $h.lead)
    $lists = [regex]::Matches($text, $h.lead + '([^()]{0,160})\(([^)]*)\)')
    Assert ($mentions.Count -ge 1) "$doc does not say what dad gates-smoke provokes"
    Assert ($lists.Count -eq $mentions.Count) "$doc says what gates-smoke provokes $($mentions.Count) time(s) but only $($lists.Count) of them carry a parenthesised list of the gates (the script provokes $($ids.Count): $($ids -join ', '))"
    foreach ($l in $lists) {
      $got = @([regex]::Matches($l.Groups[2].Value, '`([^`]*)`') | ForEach-Object { $_.Groups[1].Value } | Sort-Object)
      Assert (($got -join ', ') -ceq ($ids -join ', ')) "$doc lists the gates gates-smoke provokes as [$($got -join ', ')]; dad-gates-smoke.ps1 provokes [$($ids -join ', ')]"
      # A stated number ("provokes three gates") is held to the same table.
      $nm = [regex]::Match($l.Groups[1].Value, '(?i)^\s+(\d+|one|two|three|four|five|six|seven|eight|nine|ten)\s+gates?\b')
      if ($nm.Success) {
        $w = $nm.Groups[1].Value.ToLower()
        $said = if ($w -match '^\d+$') { [int]$w } else { $words[$w] }
        Assert ($said -eq $ids.Count) "$doc says gates-smoke provokes $w gate(s); dad-gates-smoke.ps1 provokes $($ids.Count) ($($ids -join ', '))"
      }
    }
    Assert ($text -notmatch 'provokes each (gate|one)\b') "$doc still says gates-smoke provokes each gate - it provokes $($ids.Count): $($ids -join ', ')"
  }
}

Test-Case "S48 AC4: CHEATSHEET leads with Cloud, and every local-model default claim sits under the one Local-mode section" {
  # CHEATSHEET was written when the kit ran only on a local GPU: the title named the card, and a Qwen
  # model was called the DEFAULT for /build on three lines. Cloud is the install default now (R34a, C6),
  # so the first mode a reader meets is Cloud, and a default claim for a local model may stand only
  # inside the one section that says it is about Local mode.
  $path = Join-Path $kit "CHEATSHEET.md"
  $raw = Get-Content $path -Raw
  $lines = @(Get-Content $path)

  # (a) The first mode word in the whole file is Cloud. The pattern carries the words the old file led
  #     with (RTX, Ollama), so a title or an intro that goes back to them fails here.
  $first = [regex]::Match($raw, '(?i)\b(cloud|hybrid|ollama|rtx|local mode|local gpu)\b')
  Assert $first.Success "CHEATSHEET.md names no mode at all (none of: cloud, hybrid, ollama, rtx, local mode, local gpu)"
  $firstLine = ([regex]::Matches($raw.Substring(0, $first.Index), "`n")).Count + 1
  Assert ($first.Value -ieq 'cloud') "the first mode word in CHEATSHEET.md is '$($first.Value)' (line $firstLine), not Cloud - Cloud is the install default and comes first"

  # (b) Exactly one Local-mode section; it runs from its heading to the next '## ' heading or the end.
  $heads = @(0..($lines.Count - 1) | Where-Object { $lines[$_] -match '^## Local mode \(Ollama on your GPU\)\s*$' })
  Assert ($heads.Count -eq 1) "CHEATSHEET.md must have exactly one heading '## Local mode (Ollama on your GPU)'; found $($heads.Count)"
  $start = $heads[0]
  $end = $lines.Count
  for ($i = $start + 1; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^## ') { $end = $i; break } }
  Assert ($end -eq $lines.Count) "the Local-mode section must be the LAST '## ' section of CHEATSHEET.md, but line $($end + 1) starts another one: '$($lines[[Math]::Min($end, $lines.Count - 1)])'"

  # (c) A '## Backend modes' section comes before it, and inside that section the first mode NAMED is
  #     Cloud (case-sensitive, so the server name local-tools and the tool local_generate are not mode
  #     names). "Backend" because '## Modes / commands' further down is about the WORKFLOW modes
  #     (/design, /proto, ...), and two bare "Modes" headings 15 lines apart meant two different things.
  $modes = @(0..($lines.Count - 1) | Where-Object { $lines[$_] -match '^## Backend modes\s*$' })
  Assert ($modes.Count -eq 1) "CHEATSHEET.md must have exactly one heading '## Backend modes'; found $($modes.Count)"
  Assert ($modes[0] -lt $start) "'## Backend modes' (line $($modes[0] + 1)) must come before the Local-mode section (line $($start + 1))"
  Assert ($firstLine - 1 -gt $modes[0] -and $firstLine - 1 -lt $start) "the first mode word in CHEATSHEET.md is on line $firstLine - it belongs in the '## Backend modes' section (line $($modes[0] + 1)), before the Local-mode section (line $($start + 1))"
  $modesEnd = $start
  for ($i = $modes[0] + 1; $i -lt $start; $i++) { if ($lines[$i] -match '^## ') { $modesEnd = $i; break } }
  $modesText = ($lines[($modes[0] + 1)..($modesEnd - 1)] -join "`n")
  $named = @([regex]::Matches($modesText, '\b(Cloud|Hybrid|Local)\b') | ForEach-Object { $_.Value })
  foreach ($want in @('Cloud', 'Hybrid', 'Local')) {
    Assert ($named -ccontains $want) "the '## Backend modes' section of CHEATSHEET.md does not name the $want mode"
  }
  Assert ($named[0] -ceq 'Cloud') "the first mode the '## Backend modes' section of CHEATSHEET.md names is $($named[0]), not Cloud"

  # (d) Everything that says "default" AND names a local model sits inside the Local-mode section.
  #     'Next' is matched case-sensitively (the model), so "the next ready task" is not a model name.
  #     gemma is deliberately not in the pattern: the describe_image row's default vision helper
  #     (gemma3:4b) applies in every mode and stays in the MCP tools table.
  #     Checked per LINE and per PARAGRAPH. The prose is hard-wrapped at about 110 columns, so a claim
  #     can have "default" on one line and the model on the next ("... the default model is" / newline /
  #     "`qwen3-coder-next-cc`"), and a per-line check passed exactly that. A paragraph is a run of
  #     consecutive prose lines joined with a space: a blank line, a heading, a table row, a code fence
  #     (and every line inside one) ends it, and a new list item starts a new one.
  $units = @()
  $para = $null; $inFence = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    $units += @{ first = $i; last = $i; text = $l.Trim() }
    $isFence = $l -match '^\s*```'
    if ($isFence) { $inFence = -not $inFence }
    if ($isFence -or $inFence -or (-not $l.Trim()) -or ($l -match '^\s*\|') -or ($l -match '^#{1,6} ')) {
      if ($para -and $para.last -gt $para.first) { $units += $para }
      $para = $null
      continue
    }
    if ($para -and ($l -match '^\s*([-*]|\d+\.) ')) {
      if ($para.last -gt $para.first) { $units += $para }
      $para = $null
    }
    if ($para) { $para.last = $i; $para.text = $para.text + ' ' + $l.Trim() }
    else { $para = @{ first = $i; last = $i; text = $l.Trim() } }
  }
  if ($para -and $para.last -gt $para.first) { $units += $para }
  $claims = @($units | Where-Object {
    ($_.text -match '(?i)\bdefault\b') -and
    (($_.text -match '(?i)qwen|devstral|gpt-oss|use-quality|use-fast|-cc\b|\b14B\b') -or ($_.text -cmatch '\bNext\b'))
  })
  $outside = @($claims | Where-Object { $_.first -le $start -or $_.last -ge $end })
  $shown = @($outside | ForEach-Object {
    $where = if ($_.last -gt $_.first) { "lines $($_.first + 1)-$($_.last + 1)" } else { "line $($_.first + 1)" }
    $t = $_.text; if ($t.Length -gt 200) { $t = $t.Substring(0, 200) + '...' }
    "${where}: $t"
  })
  Assert ($outside.Count -eq 0) "CHEATSHEET.md makes a default claim for a local model outside the Local-mode section (lines $($start + 2)-$end): $($shown -join ' || ')"
  Assert ($claims.Count -ge 1) "nothing in CHEATSHEET.md pairs 'default' with a local model any more - the claims were deleted (rows move, they are not removed) or the pattern stopped matching"

  # (e) Nothing was lost in the move: each local-only name is still on a line inside the section.
  $section = @($lines[($start + 1)..($end - 1)])
  foreach ($must in @('qwen3-coder-next-cc', 'devstral-cc', 'gpt-oss-20b-cc', 'qwen3-14b-cc', 'use-quality.cmd', 'use-fast.cmd', 'use-model.cmd', 'sync-models.cmd', 'OLLAMA_KEEP_ALIVE')) {
    Assert (@($section | Where-Object { $_.Contains($must) }).Count -ge 1) "'$must' is not on any line of the Local-mode section of CHEATSHEET.md - it applies only to a local GPU and belongs there"
  }
}

Test-Case "models.json is valid and complete" {
  Assert (Test-Path $mfPath) "models.json missing"
  $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
  Assert ($mf.numCtx -ge 32768) "numCtx too small for the agent loop: $($mf.numCtx)"
  # Fit must be computable including the KV cache - weights-only numbers read as comfortable when they
  # are not (three "14-16 GB" models are actually at or over a 16 GB card at 64K context).
  Assert ($mf.assumeVramGb -ge 1) "models.json needs assumeVramGb for the fit calculation"
  Assert ($mf.kvCacheGbAt64k -ge 1) "models.json needs kvCacheGbAt64k - fit must account for the KV cache"
  Assert (-not ($mf.models | Where-Object { $_.alias -eq 'plan' })) "'plan' was retired - oss is the planner"
  Assert ($mf.embedModel) "no embedModel"
  Assert ($mf.models.Count -ge 1) "no models declared"
  foreach ($m in $mf.models) {
    foreach ($f in @('alias','name','from','role','approxVramGb')) {
      Assert ($m.PSObject.Properties.Name -contains $f) "model '$($m.name)' missing field '$f'"
    }
    Assert ($m.name -like "*-cc") "variant '$($m.name)' should end in -cc"
    Assert ($m.name -ne $m.from) "variant name must differ from the base tag ($($m.name))"
  }
  $dupA = ($mf.models.alias | Group-Object | Where-Object Count -gt 1).Name
  Assert (-not $dupA) "duplicate alias(es): $($dupA -join ', ')"
  $dupN = ($mf.models.name | Group-Object | Where-Object Count -gt 1).Name
  Assert (-not $dupN) "duplicate variant name(s): $($dupN -join ', ')"
  Assert ((@($mf.models | Where-Object { $_.default })).Count -eq 1) "exactly one model must be default"
}

Test-Case "no hand-written Modelfiles remain (generated from the manifest)" {
  $stale = Get-ChildItem $kit -Filter *.Modelfile -ErrorAction SilentlyContinue
  Assert (-not $stale) "found: $(($stale.Name) -join ', ') - models.json is the source of truth now"
}

Test-Case "settings.json default model matches the manifest default" {
  $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
  $def = ($mf.models | Where-Object { $_.default }).name
  $s = Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json
  Assert ($s.env.ANTHROPIC_MODEL -eq $def) "settings says '$($s.env.ANTHROPIC_MODEL)', manifest default is '$def'"
  Assert ($s.env.ANTHROPIC_SMALL_FAST_MODEL -eq $mf.smallFastModel) "smallFastModel mismatch"
}

Test-Case "use-model resolves aliases from the manifest" {
  $src = Get-Content (Join-Path $kit "use-model.ps1") -Raw
  Assert ($src -match 'models\.json') "use-model.ps1 does not read models.json"
  Assert ($src -notmatch '\$map\s*=\s*@\{\s*dev\s*=') "use-model.ps1 still has a hard-coded alias map"
}

Test-Case "cloud mode: -Cloud drops the Ollama redirect, and use-model resolves an alias to its cloud id" {
  # DrDad's gates are model-agnostic; the ONLY coupling to 'local' is the Ollama base-URL redirect. -Cloud
  # drops it (its ABSENCE is the mode - no marker file), and each alias maps to its models.json 'cloud' id.
  # Same commands, agents, and gates, on Anthropic's frontier models.

  # every alias carries a real claude-* cloud id
  $mf = Get-Content (Join-Path $kit "models.json") -Raw | ConvertFrom-Json
  foreach ($m in $mf.models) {
    Assert ($m.cloud) "alias '$($m.alias)' has no cloud model id in models.json"
    Assert ($m.cloud -match '^claude-') "alias '$($m.alias)' cloud id '$($m.cloud)' is not a claude-* id"
  }
  Assert ("$($mf.cloudSmallFast)" -match '^claude-') "models.json has no cloudSmallFast claude-* id"

  # install.ps1 has the flag and drops the redirect
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($inst -match '\[switch\]\$Cloud') "install.ps1 has no -Cloud switch"
  Assert ($inst -match 'ANTHROPIC_BASE_URL' -and $inst -match 'Remove\(') "install.ps1 -Cloud does not drop the Ollama base-URL redirect"
  # use-model + dad-doctor derive the mode from settings, not a marker file
  Assert ((Get-Content (Join-Path $kit "use-model.ps1") -Raw) -match 'ANTHROPIC_BASE_URL' -and (Get-Content (Join-Path $kit "use-model.ps1") -Raw) -match '\.cloud') "use-model.ps1 is not mode-aware"
  Assert ((Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw) -match '\$cloudMode') "dad-doctor.ps1 is not cloud-mode aware"

  # functional: a CLOUD settings.json (no base-URL) -> use-model dev resolves to the cloud id; a LOCAL one -> the tag
  $sb = New-Sandbox
  try {
    $h = Join-Path $sb "home"; New-Item -ItemType Directory -Force "$h\.claude" | Out-Null
    $devCloud = (@($mf.models | Where-Object { $_.alias -eq 'dev' })[0]).cloud
    $devLocal = (@($mf.models | Where-Object { $_.alias -eq 'dev' })[0]).name
    $orig = $env:USERPROFILE
    foreach ($case in @(@{ json = '{ "env": { "ANTHROPIC_MODEL": "seed" } }'; want = $devCloud; label = "cloud" },
                        @{ json = '{ "env": { "ANTHROPIC_BASE_URL": "http://localhost:11434", "ANTHROPIC_MODEL": "seed" } }'; want = $devLocal; label = "local" })) {
      [System.IO.File]::WriteAllText("$h\.claude\settings.json", $case.json, (New-Object System.Text.UTF8Encoding($false)))
      try { $env:USERPROFILE = $h; & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "use-model.ps1") dev | Out-Null }
      finally { $env:USERPROFILE = $orig }
      $got = (Get-Content "$h\.claude\settings.json" -Raw | ConvertFrom-Json).env.ANTHROPIC_MODEL
      Assert ($got -eq $case.want) "use-model dev in $($case.label) mode set '$got', expected '$($case.want)'"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "S29 AC1-AC4: install mode resolution follows C6 (Cloud default, -Local explicit, a no-flag re-run keeps Local/Hybrid)" {
  . (Join-Path $kit "install-mode.ps1")
  $sb = New-Sandbox
  try {
    $enc = New-Object System.Text.UTF8Encoding($false)
    $mk = { param($name, $json) $p = Join-Path $sb $name; [System.IO.File]::WriteAllText($p, $json, $enc); $p }
    $missing = Join-Path $sb "no-such-settings.json"
    $localFile  = & $mk "local.json"  '{ "env": { "ANTHROPIC_BASE_URL": "http://localhost:11434" } }'
    $hybridFile = & $mk "hybrid.json" '{ "env": { "LOCALTOOLS_HYBRID": "1" } }'
    $modelFile  = & $mk "model.json"  '{ "env": { "ANTHROPIC_MODEL": "claude-sonnet-5-5" } }'
    $badFile    = & $mk "bad.json"    '{ not json'

    $r = Resolve-InstallMode $false $false $false $missing
    Assert ($r.Mode -eq 'Cloud' -and $r.Reason -eq 'default') "row 1: missing file, no flags -> Cloud/default, got $($r.Mode)/$($r.Reason)"
    $r = Resolve-InstallMode $false $false $false $localFile
    Assert ($r.Mode -eq 'Local' -and $r.Reason -eq 'kept') "row 2: base-URL file, no flags -> Local/kept, got $($r.Mode)/$($r.Reason)"
    $r = Resolve-InstallMode $false $false $false $hybridFile
    Assert ($r.Mode -eq 'Hybrid' -and $r.Reason -eq 'kept') "row 3: LOCALTOOLS_HYBRID file, no flags -> Hybrid/kept, got $($r.Mode)/$($r.Reason)"
    $r = Resolve-InstallMode $false $true $false $localFile
    Assert ($r.Mode -eq 'Cloud' -and $r.Reason -eq 'explicit') "row 4: base-URL file with -Cloud -> Cloud/explicit, got $($r.Mode)/$($r.Reason)"
    $r = Resolve-InstallMode $true $false $false $missing
    Assert ($r.Mode -eq 'Local' -and $r.Reason -eq 'explicit') "row 5: missing file with -Local -> Local/explicit, got $($r.Mode)/$($r.Reason)"
    $r = Resolve-InstallMode $true $false $true $missing
    Assert ($null -eq $r.Mode -and $r.Conflict -match '-Local' -and $r.Conflict -match '-Hybrid') "row 6a: -Local -Hybrid -> conflict naming both, got '$($r.Conflict)'"
    $r = Resolve-InstallMode $true $true $false $missing
    Assert ($null -eq $r.Mode -and $r.Conflict -match '-Local' -and $r.Conflict -match '-Cloud') "row 6b: -Local -Cloud -> conflict naming both, got '$($r.Conflict)'"
    $r = Resolve-InstallMode $false $false $false $modelFile
    Assert ($r.Mode -eq 'Cloud' -and $r.Reason -eq 'default') "row 7: ANTHROPIC_MODEL-only file, no flags -> Cloud/default, got $($r.Mode)/$($r.Reason)"
    $r = Resolve-InstallMode $false $false $false $badFile
    Assert ($r.Mode -eq 'Cloud' -and $r.Reason -eq 'default' -and $r.Warn -match 'bad\.json') "row 8: non-JSON file -> Cloud/default with Warn naming the file, got $($r.Mode)/$($r.Reason)/'$($r.Warn)'"
    $r = Resolve-InstallMode $false $true $true $missing
    Assert ($r.Mode -eq 'Hybrid') "row 9: -Cloud -Hybrid -> Hybrid, got $($r.Mode)"

    # wiring: source checks on install.ps1
    $instPath = Join-Path $kit "install.ps1"
    $inst = Get-Content $instPath -Raw
    Assert ($inst -match '\[switch\]\$Local') "wiring: install.ps1 has no [switch]`$Local"
    Assert ($inst -match 'install-mode\.ps1') "wiring: install.ps1 does not dot-source install-mode.ps1"
    Assert ($inst -match 'Resolve-InstallMode') "wiring: install.ps1 does not call Resolve-InstallMode"
    Assert (-not $inst.Contains('if (-not $Cloud) {')) "wiring: install.ps1 still contains 'if (-not `$Cloud) {'"
    $mExit = [regex]::Match($inst, 'Conflict\)[^\r\n]*exit 1')
    $banner = $inst.IndexOf('== Prerequisites ==')
    Assert ($mExit.Success) "wiring: conflict exit 1 not found in install.ps1"
    Assert ($banner -ge 0) "wiring: '== Prerequisites ==' not found in install.ps1"
    Assert ($mExit.Index -lt $banner) "wiring: conflict exit 1 (offset $($mExit.Index)) is not before '== Prerequisites ==' (offset $banner)"

    # conflict end-to-end (only reached when the order assertion above passed): -Local -Hybrid exits non-zero, writes nothing
    $h = Join-Path $sb "home"; New-Item -ItemType Directory -Force $h | Out-Null
    $orig = $env:USERPROFILE; $origHome = $env:HOME
    try {
      $env:USERPROFILE = $h; $env:HOME = $h
      $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $instPath -Local -Hybrid -Yes 2>&1 | Out-String); $code = $LASTEXITCODE
    } finally { $env:USERPROFILE = $orig; $env:HOME = $origHome }
    Assert ($code -ne 0) "conflict run: -Local -Hybrid exited $code, expected non-zero"
    Assert ($o -match '-Local' -and $o -match '-Hybrid') "conflict run: output does not name -Local and -Hybrid: $o"
    # the powershell.exe host itself creates an empty AppData\Roaming under a fresh USERPROFILE; that is not an install write
    $written = @(Get-SandboxWrites $h)
    Assert ($written.Count -eq 0) "conflict run: the sandbox profile was written to: $(($written | ForEach-Object { $_.FullName }) -join ', ')"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S29 AC1/AC2: dad-doctor reads Cloud and Local back from settings.json, and its hints name the switch" {
  # dad-doctor.ps1 is read-only (it diagnoses, never writes). It reads settings.json through $env:USERPROFILE, so a
  # sandbox profile isolates it. PATH is narrowed for the child so no real claude/copilot/npm/ollama is reached (no network).
  $sb = New-Sandbox
  $doctor = Join-Path $kit "dad-doctor.ps1"
  try {
    $h = Join-Path $sb "home"; New-Item -ItemType Directory -Force "$h\.claude" | Out-Null
    $enc = New-Object System.Text.UTF8Encoding($false)
    $cloudJson = '{ "env": { "ANTHROPIC_MODEL": "claude-sonnet-5-5" } }'
    $localJson = '{ "env": { "ANTHROPIC_BASE_URL": "http://localhost:11434", "ANTHROPIC_MODEL": "devstral-cc" } }'
    $outs = @{}
    $origU = $env:USERPROFILE; $origH = $env:HOME; $origP = $env:PATH
    Push-Location $sb
    try {
      $env:USERPROFILE = $h; $env:HOME = $h; $env:PATH = "$env:SystemRoot\System32;$PSHOME"
      foreach ($c in @(@{ n = "cloud"; j = $cloudJson }, @{ n = "local"; j = $localJson })) {
        [System.IO.File]::WriteAllText("$h\.claude\settings.json", $c.j, $enc)
        $outs[$c.n] = (& (Join-Path $PSHOME "powershell.exe") -NoProfile -ExecutionPolicy Bypass -File $doctor 2>&1 | Out-String)
      }
    } finally { Pop-Location; $env:USERPROFILE = $origU; $env:HOME = $origH; $env:PATH = $origP }
    Assert ($outs["cloud"] -match 'mode: CLOUD') "Cloud fixture (no base-URL): dad-doctor did not print 'mode: CLOUD'"
    Assert ($outs["local"] -notmatch 'mode: CLOUD|mode: HYBRID') "Local fixture (Ollama base-URL): dad-doctor printed a CLOUD/HYBRID mode line"
    Assert ($outs["local"] -match '== DrDad doctor ==') "Local fixture: dad-doctor printed no banner (crashed or empty output): $($outs['local'])"
    Assert ($outs["local"] -match 'ANTHROPIC_BASE_URL\s+http://localhost:11434') "Local fixture: dad-doctor did not read the Ollama base-URL back from settings.json"
    $src = Get-Content $doctor -Raw
    Assert (-not $src.Contains('(or install.cmd -Cloud)')) "dad-doctor.ps1 still carries the '(or install.cmd -Cloud)' hint"
    Assert ($src.Contains('install.cmd -Local')) "dad-doctor.ps1 has no 'install.cmd -Local' hint"
  } finally { Remove-Sandbox $sb }
}

# Shared sandbox-install seam (S29 T29.8 seam; factored out by T33.1 so the S33 cases reuse it). Invoke-SandboxInstall
# ASSERTS both paths are under %TEMP% and that all three sandbox env vars are set before it launches the real
# install.ps1; PATH is narrowed for the child so no real ollama/node/npm/claude/copilot is reached. The child's exit
# code is left in $script:LastInstallExit. (The first parameter is NOT named $Home: that is an automatic variable.)
# -KitRoot (S52 AC5): run the install.ps1 of a kit COPY instead of the repository's. A copy is accepted only
# under %TEMP% - the installer writes nothing into its own folder in sandbox mode, and a copy is a fixture.
function Invoke-SandboxInstall([string]$SandboxHome, [string]$Machine, [string[]]$Flags, [string]$KitRoot = $kit) {
  $tmpRoot = $env:TEMP
  foreach ($p in @($SandboxHome, $Machine)) { Assert ($p -and $p.StartsWith($tmpRoot, [StringComparison]::OrdinalIgnoreCase)) "Run-Install: sandbox path is not under TEMP: $p" }
  Assert ($KitRoot -eq $kit -or $KitRoot.StartsWith($tmpRoot, [StringComparison]::OrdinalIgnoreCase)) "Run-Install: a kit copy must be under TEMP: $KitRoot"
  $sU = $env:USERPROFILE; $sH = $env:HOME; $sS = $env:DAD_INSTALL_SANDBOX; $sP = $env:PATH
  try {
    $env:USERPROFILE = $SandboxHome; $env:HOME = $SandboxHome; $env:DAD_INSTALL_SANDBOX = $Machine; $env:PATH = "$env:SystemRoot\System32;$PSHOME"
    Assert ($env:USERPROFILE -eq $SandboxHome -and $env:HOME -eq $SandboxHome -and $env:DAD_INSTALL_SANDBOX -eq $Machine) "Run-Install: sandbox env vars not set, refusing to launch"
    $o = (& (Join-Path $PSHOME "powershell.exe") -NoProfile -ExecutionPolicy Bypass -File (Join-Path $KitRoot "install.ps1") @Flags -Yes 2>&1 | Out-String)
    $script:LastInstallExit = $LASTEXITCODE
  } finally { $env:USERPROFILE = $sU; $env:HOME = $sH; $env:DAD_INSTALL_SANDBOX = $sS; $env:PATH = $sP }
  $o
}

# Snapshot of the REAL machine state a sandboxed install must never touch (ordered hashtable, compared key by key).
function Get-RealMachineSnapshot() {
  $fileHash = { param($p) if (Test-Path -LiteralPath $p -PathType Leaf) { (Get-FileHash -LiteralPath $p -Algorithm SHA1).Hash } else { "ABSENT" } }
  $realSettings = Join-Path $env:USERPROFILE ".claude\settings.json"
  $realBashrc = Join-Path $(if ($env:HOME) { $env:HOME } else { $env:USERPROFILE }) ".bashrc"
  $realCopilot = Join-Path $env:USERPROFILE ".copilot"
  $r = [ordered]@{}
  foreach ($n in 'Path','DAD_HOME','OLLAMA_FLASH_ATTENTION','OLLAMA_KV_CACHE_TYPE','OLLAMA_KEEP_ALIVE') { $r[$n] = [Environment]::GetEnvironmentVariable($n, 'User') }
  $r['settings.json'] = & $fileHash $realSettings
  $r['.bashrc'] = & $fileHash $realBashrc
  $r['.copilot'] = if (Test-Path -LiteralPath $realCopilot) {
    (@(Get-ChildItem -LiteralPath $realCopilot -Recurse -Force -ErrorAction SilentlyContinue | Sort-Object FullName | ForEach-Object { "$($_.FullName)|$($_.Length)" }) -join "`n")
  } else { "ABSENT" }
  $r
}

Test-Case "S29 AC1/AC2: a real install.ps1 run in a sandbox profile honors C6 (Cloud default, -Local, a no-flag re-run keeps Local, -Hybrid)" {
  # First end-to-end execution of install.ps1 (T29.8 seam). USERPROFILE and HOME point at a sandbox home, and
  # DAD_INSTALL_SANDBOX redirects/skips every machine-wide write; Invoke-SandboxInstall ASSERTS all three are set under
  # %TEMP% before it launches. PATH is narrowed for the child (as in the dad-doctor case) so no real
  # ollama/node/npm/claude/code is reached: no network, no real tool is called.
  $sb = New-Sandbox
  try {
    $h = Join-Path $sb "home"; $m = Join-Path $sb "machine"
    New-Item -ItemType Directory -Force $h | Out-Null; New-Item -ItemType Directory -Force $m | Out-Null
    $snap = { Get-RealMachineSnapshot }
    $before = & $snap
    $runInstall = {
      param([string[]]$flags)
      Invoke-SandboxInstall $h $m $flags
    }
    $envNames = {
      $f = Join-Path $h ".claude\settings.json"
      Assert (Test-Path $f) "no settings.json written under the sandbox home"
      $j = Get-Content $f -Raw | ConvertFrom-Json
      @($j.env.PSObject.Properties.Name)
    }
    $envVal = { param($n) $j = Get-Content (Join-Path $h ".claude\settings.json") -Raw | ConvertFrom-Json; "$($j.env.$n)" }
    $resetHome = { if (Test-Path (Join-Path $h ".claude")) { [System.IO.Directory]::Delete((Join-Path $h ".claude"), $true) } }

    # row 1: empty profile, no flag -> Cloud, default
    $o = & $runInstall @()
    Assert ((& $envNames) -notcontains 'ANTHROPIC_BASE_URL') "row 1: no flag on an empty profile wrote ANTHROPIC_BASE_URL (should be Cloud)"
    Assert ($o.Contains('default (no flag, nothing installed to keep)')) "row 1: output lacks 'default (no flag, nothing installed to keep)': $o"
    # row 5: fresh profile, -Local -> Local, explicit
    & $resetHome
    $o = & $runInstall @('-Local')
    Assert ((& $envNames) -contains 'ANTHROPIC_BASE_URL') "row 5: -Local on a fresh profile did not write ANTHROPIC_BASE_URL"
    Assert ($o.Contains('explicit flag')) "row 5: output lacks 'explicit flag': $o"
    # row 2: no flag over the Local profile -> Local kept
    $o = & $runInstall @()
    Assert ((& $envNames) -contains 'ANTHROPIC_BASE_URL') "row 2: a no-flag re-run over a Local profile dropped ANTHROPIC_BASE_URL"
    Assert ($o.Contains('kept from the existing install')) "row 2: output lacks 'kept from the existing install': $o"
    # row 4: -Cloud over the Local profile -> Cloud, .bak
    $bak = Join-Path $h ".claude\settings.json.bak"
    if (Test-Path $bak) { Remove-Item $bak -Force }
    $o = & $runInstall @('-Cloud')
    Assert ((& $envNames) -notcontains 'ANTHROPIC_BASE_URL') "row 4: -Cloud over a Local profile left ANTHROPIC_BASE_URL"
    Assert (Test-Path $bak) "row 4: -Cloud over an existing settings.json made no settings.json.bak"
    # row 7: no flag over the Cloud profile -> stays Cloud, default
    $o = & $runInstall @()
    Assert ((& $envNames) -notcontains 'ANTHROPIC_BASE_URL') "row 7: a no-flag re-run over a Cloud profile wrote ANTHROPIC_BASE_URL"
    Assert ($o.Contains('default')) "row 7: output lacks 'default': $o"
    # row 3: fresh profile, -Hybrid -> LOCALTOOLS_HYBRID=1; a no-flag re-run keeps it
    & $resetHome
    $o = & $runInstall @('-Hybrid')
    Assert ((& $envVal 'LOCALTOOLS_HYBRID') -eq '1') "row 3: -Hybrid did not set env.LOCALTOOLS_HYBRID to 1"
    $o = & $runInstall @()
    Assert ($o.Contains('kept')) "row 3: a no-flag re-run over a Hybrid profile did not report 'kept': $o"
    Assert ((& $envVal 'LOCALTOOLS_HYBRID') -eq '1') "row 3: a no-flag re-run over a Hybrid profile dropped LOCALTOOLS_HYBRID"

    # the seam ran, and the real machine is untouched
    $rec = Join-Path $m "machine-env.txt"
    Assert (Test-Path $rec) "seam: $rec was not written (the sandbox branch did not run)"
    $recText = Get-Content $rec -Raw
    Assert ($recText -match '(?m)^Path=' -and $recText -match '(?m)^DAD_HOME=') "seam: machine-env.txt does not hold both Path= and DAD_HOME=: $recText"
    $after = & $snap
    foreach ($k in $before.Keys) { Assert ("$($before[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed installs" }
  } finally { Remove-Sandbox $sb }
}

# S33 T33.2: -CopilotCli is ADDITIVE for every backend mode. Two sandbox profiles per mode: a baseline (-<Mode>) and
# -<Mode> -CopilotCli; the Claude settings.json env names must match, and only the second gets .copilot\hooks\dad.json.
# The real install.ps1 runs ONLY through Invoke-SandboxInstall (sandbox env asserted under %TEMP% before launch).
function Test-CopilotWithMode([string]$Mode) {
  $sb = New-Sandbox
  try {
    $h0 = Join-Path $sb "home0"; $m0 = Join-Path $sb "machine0"
    $h1 = Join-Path $sb "home1"; $m1 = Join-Path $sb "machine1"
    foreach ($d in @($h0, $m0, $h1, $m1)) { New-Item -ItemType Directory -Force $d | Out-Null }
    $real = Get-RealMachineSnapshot
    $o0 = Invoke-SandboxInstall $h0 $m0 @("-$Mode")
    $exit0 = $script:LastInstallExit
    $o1 = Invoke-SandboxInstall $h1 $m1 @("-$Mode", "-CopilotCli")
    $exit1 = $script:LastInstallExit
    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed -$Mode installs" }

    Assert ($exit0 -eq 0) "-$Mode baseline install exited $exit0 : $o0"
    Assert ($exit1 -eq 0) "-$Mode -CopilotCli install exited $exit1 : $o1"
    $s0 = Join-Path $h0 ".claude\settings.json"; $s1 = Join-Path $h1 ".claude\settings.json"
    Assert (Test-Path $s0) "-$Mode baseline wrote no settings.json"
    Assert (Test-Path $s1) "-$Mode -CopilotCli wrote no settings.json"
    $j0 = Get-Content $s0 -Raw | ConvertFrom-Json
    $j1 = Get-Content $s1 -Raw | ConvertFrom-Json
    $n0 = @($j0.env.PSObject.Properties.Name | Sort-Object)
    $n1 = @($j1.env.PSObject.Properties.Name | Sort-Object)
    if ($Mode -eq "Cloud") { Assert ($n1 -notcontains 'ANTHROPIC_BASE_URL') "unchanged mode: -Cloud -CopilotCli wrote ANTHROPIC_BASE_URL" }
    if ($Mode -eq "Local") { Assert ($n1 -contains 'ANTHROPIC_BASE_URL') "unchanged mode: -Local -CopilotCli lost ANTHROPIC_BASE_URL" }
    if ($Mode -eq "Hybrid") { Assert ("$($j1.env.LOCALTOOLS_HYBRID)" -eq '1') "unchanged mode: -Hybrid -CopilotCli did not set env.LOCALTOOLS_HYBRID to 1" }
    Assert (($n0 -join ",") -ceq ($n1 -join ",")) "unchanged mode: -$Mode -CopilotCli settings.json env names ($($n1 -join ',')) differ from the baseline ($($n0 -join ','))"
    Assert (-not (Test-Path (Join-Path $h0 ".copilot"))) "-$Mode baseline (no -CopilotCli) created a .copilot directory"

    $dj = Join-Path $h1 ".copilot\hooks\dad.json"
    Assert (Test-Path $dj) "dad.json exists: $dj was not written by -$Mode -CopilotCli"
    $txt = Get-Content $dj -Raw
    # neither the current placeholder nor the one written under the previous product name (S52 AC5); the kit's
    # own folder is masked first, so a kit that itself lives at the placeholder path is not misread
    $txtM = $txt.Replace($kit.Replace('\', '\\'), '<kit>').Replace($kit, '<kit>')
    foreach ($ph in @($kitDevPath, $kitDevPathPre)) {
      Assert (-not $txtM.Contains($ph.Replace('\', '\\'))) "placeholder: dad.json still holds the JSON-escaped dev-path placeholder ($ph)"
      Assert (-not $txtM.Contains($ph)) "placeholder: dad.json still holds the dev-path placeholder ($ph)"
    }
    $cj = $txt | ConvertFrom-Json
    $cmds = @($cj.hooks.PSObject.Properties.Name | ForEach-Object { $cj.hooks.$_ } | ForEach-Object { @($_.bash) + @($_.powershell) } | Where-Object { $_ })
    Assert ($cmds.Count -gt 0) "dad.json holds no bash/powershell hook commands"
    Assert (@($cmds | Where-Object { $_.Contains($kit) }).Count -gt 0) "placeholder: no dad.json hook command contains the real kit path $kit"
    $all = $cmds -join " "
    Assert ($all.Contains('dad-guard-copilot')) "dad.json commands do not name dad-guard-copilot"
    Assert ($all.Contains('dad-loopguard')) "dad.json commands do not name dad-loopguard"
    Assert ($o1.Contains('== 9) Install GitHub Copilot CLI hooks ==')) "-$Mode -CopilotCli output lacks the '== 9) Install GitHub Copilot CLI hooks ==' banner: $o1"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S33 AC1: install.ps1 -Cloud -CopilotCli in a sandbox profile leaves the Claude settings mode unchanged and writes .copilot\hooks\dad.json" { Test-CopilotWithMode "Cloud" }
Test-Case "S33 AC1: install.ps1 -Local -CopilotCli in a sandbox profile leaves the Claude settings mode unchanged and writes .copilot\hooks\dad.json" { Test-CopilotWithMode "Local" }
Test-Case "S33 AC1: install.ps1 -Hybrid -CopilotCli in a sandbox profile leaves the Claude settings mode unchanged and writes .copilot\hooks\dad.json" { Test-CopilotWithMode "Hybrid" }

Test-Case "S33 AC2: install.ps1 -Local -Cloud exits non-zero before writing anything and names both switches" {
  # Ordering first (as in the S29 -Local -Hybrid part): the real script runs ONLY after the conflict exit is proven to precede the banner.
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  $mExit = [regex]::Match($inst, 'Conflict\)[^\r\n]*exit 1')
  $banner = $inst.IndexOf('== Prerequisites ==')
  Assert ($mExit.Success) "wiring: conflict exit 1 not found in install.ps1"
  Assert ($banner -ge 0) "wiring: '== Prerequisites ==' not found in install.ps1"
  Assert ($mExit.Index -lt $banner) "wiring: conflict exit 1 (offset $($mExit.Index)) is not before '== Prerequisites ==' (offset $banner)"
  $sb = New-Sandbox
  try {
    $h = Join-Path $sb "home"; $m = Join-Path $sb "machine"
    New-Item -ItemType Directory -Force $h | Out-Null; New-Item -ItemType Directory -Force $m | Out-Null
    $real = Get-RealMachineSnapshot
    $o = Invoke-SandboxInstall $h $m @('-Local','-Cloud')
    $code = $script:LastInstallExit
    $after = Get-RealMachineSnapshot
    Assert ($code -ne 0) "conflict run: -Local -Cloud exited $code, expected non-zero: $o"
    Assert ($o -match '-Local' -and $o -match '-Cloud') "conflict run: output does not name -Local and -Cloud: $o"
    $written = @(Get-SandboxWrites $h)
    Assert ($written.Count -eq 0) "conflict run: the sandbox profile was written to: $(($written | ForEach-Object { $_.FullName }) -join ', ')"
    Assert (-not (Test-Path (Join-Path $m "machine-env.txt"))) "conflict run: machine-env.txt was written (the install got past the conflict)"
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed -Local -Cloud run" }
  } finally { Remove-Sandbox $sb }
}

Test-Case "install/uninstall drive models from the manifest" {
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($inst -match 'sync-models\.ps1') "install.ps1 does not call sync-models.ps1"
  Assert ($inst -notmatch '\.Modelfile') "install.ps1 still references .Modelfile paths"
  $un = Get-Content (Join-Path $kit "uninstall.ps1") -Raw
  Assert ($un -match 'models\.json') "uninstall.ps1 does not read models.json for variant names"
}

Test-Case "S51 AC1: the manifest maps the aliases to the current Claude models, and a Cloud install writes them" {
  # The owner's table of 2026-11-24 (DESIGN R9). An alias the table does not know fails too, so a new entry
  # cannot arrive without a decision about its cloud tier.
  $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
  $want = [ordered]@{ quality = 'claude-fable-5-2'; coder = 'claude-opus-5-5'; oss = 'claude-opus-5-5'; dev = 'claude-sonnet-5-5'; gemma = 'claude-sonnet-5-5'; fast = 'claude-haiku-5-5' }
  $bad = @()
  foreach ($a in $want.Keys) {
    $e = @($mf.models | Where-Object { $_.alias -eq $a })
    if ($e.Count -ne 1) { $bad += "alias '$a' has $($e.Count) entries"; continue }
    if ("$($e[0].cloud)" -cne $want[$a]) { $bad += "$a -> '$($e[0].cloud)' (want $($want[$a]))" }
  }
  foreach ($e in $mf.models) { if (-not $want.Contains("$($e.alias)")) { $bad += "alias '$($e.alias)' is not in this case's table" } }
  if ("$($mf.cloudSmallFast)" -cne 'claude-haiku-5-5') { $bad += "cloudSmallFast is '$($mf.cloudSmallFast)' (want claude-haiku-5-5)" }
  Assert ($bad.Count -eq 0) "models.json cloud ids: $($bad -join '; ')"
  $defaults = @($mf.models | Where-Object { $_.default } | ForEach-Object { $_.alias })
  Assert ($defaults.Count -eq 1 -and $defaults[0] -eq 'dev') "exactly one entry may carry default: true and it is dev; found: $($defaults -join ', ')"

  # install.ps1 keeps a literal last-resort fall-back. The manifest wins, so every Claude id the installer
  # spells out must be one the manifest names - a fall-back that goes stale is how the old ids survived.
  $known = @($mf.models | ForEach-Object { "$($_.cloud)" }) + @("$($mf.cloudSmallFast)")
  $instText = Get-Content (Join-Path $kit "install.ps1") -Raw
  $stray = @([regex]::Matches($instText, 'claude-(?:fable|opus|sonnet|haiku)-[0-9][0-9-]*') | ForEach-Object { $_.Value } | Sort-Object -Unique | Where-Object { $known -notcontains $_ })
  Assert ($stray.Count -eq 0) "install.ps1 spells out Claude model id(s) that models.json does not name: $($stray -join ', ')"

  # A real install.ps1 -Cloud, ONLY through Invoke-SandboxInstall (sandbox env asserted under %TEMP%).
  $sb = New-Sandbox
  try {
    $h = Join-Path $sb "home"; $mach = Join-Path $sb "machine"
    New-Item -ItemType Directory -Force $h | Out-Null; New-Item -ItemType Directory -Force $mach | Out-Null
    $real = Get-RealMachineSnapshot
    $o = Invoke-SandboxInstall $h $mach @('-Cloud')
    $code = $script:LastInstallExit
    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed -Cloud install" }
    Assert ($code -eq 0) "the sandboxed -Cloud install exited $code : $o"
    $f = Join-Path $h ".claude\settings.json"
    Assert (Test-Path $f) "the sandboxed -Cloud install wrote no settings.json"
    $j = Get-Content $f -Raw | ConvertFrom-Json
    Assert ("$($j.env.ANTHROPIC_MODEL)" -ceq 'claude-sonnet-5-5') "a Cloud install wrote ANTHROPIC_MODEL '$($j.env.ANTHROPIC_MODEL)', expected claude-sonnet-5-5"
    Assert ("$($j.env.ANTHROPIC_SMALL_FAST_MODEL)" -ceq 'claude-haiku-5-5') "a Cloud install wrote ANTHROPIC_SMALL_FAST_MODEL '$($j.env.ANTHROPIC_SMALL_FAST_MODEL)', expected claude-haiku-5-5"
    Assert ($o -match 'DEFAULT = claude-sonnet-5-5\b') "the Cloud install's closing lines do not name claude-sonnet-5-5 as the default: $o"
    Assert ($o -match 'quality -> claude-fable-5-2' -and $o -match 'coder\|oss -> claude-opus-5-5') "the Cloud install's closing lines do not list the tiers as the manifest has them (quality -> claude-fable-5-2, coder|oss -> claude-opus-5-5): $o"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S51 AC2: no kit file names a superseded model id outside history and the manifest's retired entry" {
  # Scope: the suite's kit files (.ps1 .cmd .md .json .py) minus history (CHANGELOG, STORIES, TASKS, DESIGN,
  # VERIFICATION, PROPOSALS, docs\archive, grades) and minus this case's own lines. The retired local model
  # may be named in models.json ONLY inside its 'retired' array, and elsewhere only on a line that says
  # 'retired' (a line that exists to handle the retired entry).
  $oldClaude = '(?i)claude-sonnet-5(?!-5)|claude-opus-5(?!-5)|claude-haiku-4-5|claude-sonnet-4|claude-opus-4'
  $oldLocal  = '(?i)qwen3-coder-30b-cc|qwen3-coder:30b'
  foreach ($probe in @('claude-sonnet-5', 'claude-opus-5', 'claude-haiku-4-5', 'claude-sonnet-4-6', 'claude-opus-4-1')) {
    Assert ($probe -match $oldClaude) "the pattern does not flag '$probe' - this case would prove nothing"
  }
  foreach ($probe in @('claude-sonnet-5-5', 'claude-opus-5-5', 'claude-haiku-5-5', 'claude-fable-5-2')) {
    Assert ($probe -notmatch $oldClaude) "the pattern flags the CURRENT id '$probe'"
  }
  $history = @('CHANGELOG.md', 'docs\STORIES.md', 'docs\TASKS.md', 'docs\DESIGN.md', 'VERIFICATION.md', 'PROPOSALS.md')
  # docs\.index is the search index: gitignored, generated, and a chunked copy of the docs (history included).
  $historyDirs = @('docs\archive\', 'grades\', 'docs\.index\')
  $root = $kit.TrimEnd([char]92)
  $offenders = New-Object System.Collections.Generic.List[string]
  $scanned = 0
  foreach ($f in (Get-KitFiles @("*.ps1", "*.cmd", "*.md", "*.json", "*.py"))) {
    Assert ($f.FullName.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) "kit file outside the kit root: $($f.FullName)"
    $rel = $f.FullName.Substring($root.Length + 1)
    if ($history -contains $rel) { continue }
    if (@($historyDirs | Where-Object { $rel.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0) { continue }
    $scanned++
    $text = [System.IO.File]::ReadAllText($f.FullName)
    if ($text -notmatch $oldClaude -and $text -notmatch $oldLocal) { continue }
    $lines = $text -split "`n"
    $skipFrom = -1; $skipTo = -1    # this case's own lines (test-kit.ps1)
    $okFrom = -1; $okTo = -1        # the 'retired' array (models.json)
    if ($rel -eq 'test-kit.ps1') {
      for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($skipFrom -lt 0) { if ($lines[$i].StartsWith('Test-Case "S51 AC2:')) { $skipFrom = $i } }
        elseif ($lines[$i].TrimEnd() -eq '}') { $skipTo = $i; break }
      }
      Assert ($skipFrom -ge 0 -and $skipTo -gt $skipFrom) "could not find this case's own lines in test-kit.ps1"
    }
    if ($rel -eq 'models.json') {
      for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($okFrom -lt 0) { if ($lines[$i] -match '^\s*"retired"\s*:\s*\[') { $okFrom = $i } }
        elseif ($lines[$i] -match '^\s*\]') { $okTo = $i; break }
      }
    }
    for ($i = 0; $i -lt $lines.Count; $i++) {
      if ($i -ge $skipFrom -and $i -le $skipTo) { continue }
      $ln = $lines[$i]
      foreach ($mm in [regex]::Matches($ln, $oldClaude)) { $offenders.Add("${rel}:$($i + 1) names '$($mm.Value)'") }
      foreach ($mm in [regex]::Matches($ln, $oldLocal)) {
        $allowed = if ($rel -eq 'models.json') { $okFrom -ge 0 -and $i -ge $okFrom -and $i -le $okTo } else { $ln -match '(?i)retired' }
        if (-not $allowed) { $offenders.Add("${rel}:$($i + 1) names '$($mm.Value)' outside the retired entry") }
      }
    }
  }
  Assert ($scanned -ge 50) "only $scanned kit files were scanned - the file set or the exclusions are wrong"
  $shown = @($offenders | Select-Object -First 40)
  Assert ($offenders.Count -eq 0) "$($offenders.Count) mention(s) of a superseded model id: $($shown -join ' || ')"
}

Test-Case "S51 AC3: coder resolves to Qwen3.8 27B in Local and Opus 5.5 in Cloud, and the retired model is still removed" {
  # R35: nothing here reaches the real profile or the real Ollama. use-model and dad-doctor run with
  # USERPROFILE pointed at a sandbox profile; sync-models and dad-doctor run with PATH narrowed to a FAKE
  # ollama.cmd that only echoes a model list (the case refuses to launch if 'ollama' resolves anywhere else).
  # uninstall.ps1 -Full is NOT run: its model removal and OLLAMA_* unsets are not scoped by -ClaudeDir, so the
  # list of names it would remove is read from its own function, lifted out of the script by the parser.
  $retiredName = 'qwen3-coder-30b-cc'   # the retired entry: named here only to prove it is still removed
  $coderLocal = 'qwen3.8-27b-cc'; $coderBase = 'qwen3.8:27b'; $coderCloud = 'claude-opus-5-5'
  $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
  $re = @($mf.retired | Where-Object { $_ -and $_.name -eq $retiredName })
  Assert ($re.Count -eq 1) "models.json has no 'retired' entry for $retiredName (found $($re.Count))"   # retired entry
  $re = $re[0]
  Assert ($re.from -and $re.retiredOn -and $re.why) "the retired entry needs from, retiredOn and why"
  Assert (@($mf.models | Where-Object { $_.name -eq $re.name -or $_.from -eq $re.from }).Count -eq 0) "the retired model is still a current entry in models.json"
  Assert ("$($mf._retiredComment)" -match 'uninstall' -and "$($mf._retiredComment)" -match 'doctor') "models.json has no _retiredComment naming uninstall -Full and dad doctor as its readers"
  $coder = @($mf.models | Where-Object { $_.alias -eq 'coder' })[0]
  Assert ($coder.name -ceq $coderLocal -and $coder.from -ceq $coderBase) "coder is $($coder.name) from $($coder.from), expected $coderLocal from $coderBase"
  Assert ($coder.approxVramGb -eq 18 -and -not $coder.autoPull) "coder must be approxVramGb 18 and autoPull false (is $($coder.approxVramGb) / $($coder.autoPull))"
  Assert ($coder.role -match 'not yet measured in the kit''s loop' -and $coder.role -match 'replaces Qwen3-Coder 30B') "coder's role text must say it replaces Qwen3-Coder 30B and is 'not yet measured in the kit's loop': $($coder.role)"
  $recommend = @($mf.models | Where-Object { $_.role -match '(?i)recommend[a-z]*[^.]*/build' } | ForEach-Object { $_.alias })
  Assert ($recommend.Count -eq 1 -and $recommend[0] -eq 'quality') "exactly one role text may call its model the recommendation for /build, and it is quality's; found: $($recommend -join ', ')"

  # the list of names uninstall -Full removes, without running uninstall.ps1
  $unPath = Join-Path $kit "uninstall.ps1"
  $tok = $null; $perr = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($unPath, [ref]$tok, [ref]$perr)
  $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-FullRemovalModelNames' }, $true)
  Assert ($fn) "uninstall.ps1 has no Get-FullRemovalModelNames function (the one list -Full removes, readable without running it)"
  . ([scriptblock]::Create($fn.Extent.Text))
  $names = @(Get-FullRemovalModelNames $mfPath)
  Assert ($names -contains $retiredName) "uninstall -Full would NOT remove $retiredName (retired, 18 GB orphaned): $($names -join ', ')"
  Assert ($names -contains $coderLocal) "uninstall -Full would not remove $coderLocal : $($names -join ', ')"
  foreach ($e in $mf.models) { Assert ($names -contains $e.name) "uninstall -Full would not remove $($e.name)" }
  $unText = Get-Content $unPath -Raw
  Assert ([regex]::Matches($unText, 'Get-FullRemovalModelNames').Count -ge 2) "uninstall.ps1 defines Get-FullRemovalModelNames but its -Full block does not call it"
  Assert ([regex]::Matches($unText, '\bollama\s+rm\b').Count -eq 1) "uninstall.ps1 must have exactly one removal call, fed by Get-FullRemovalModelNames"

  $sb = New-Sandbox
  $real = Get-RealMachineSnapshot
  try {
    $h = Join-Path $sb "home"; New-Item -ItemType Directory -Force "$h\.claude" | Out-Null
    Assert ($h.StartsWith($env:TEMP, [StringComparison]::OrdinalIgnoreCase)) "the sandbox profile is not under TEMP: $h"
    $enc = New-Object System.Text.UTF8Encoding($false)
    $localJson = '{ "env": { "ANTHROPIC_BASE_URL": "http://localhost:11434", "ANTHROPIC_MODEL": "seed" } }'
    $cloudJson = '{ "env": { "ANTHROPIC_MODEL": "seed" } }'

    # use-model coder: Local-shaped -> the -cc variant; Cloud-shaped -> the cloud id
    $origU = $env:USERPROFILE
    foreach ($c in @(@{ label = "Local"; json = $localJson; want = $coderLocal }, @{ label = "Cloud"; json = $cloudJson; want = $coderCloud })) {
      [System.IO.File]::WriteAllText("$h\.claude\settings.json", $c.json, $enc)
      try { $env:USERPROFILE = $h; & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "use-model.ps1") coder | Out-Null }
      finally { $env:USERPROFILE = $origU }
      $got = (Get-Content "$h\.claude\settings.json" -Raw | ConvertFrom-Json).env.ANTHROPIC_MODEL
      Assert ($got -ceq $c.want) "use-model coder in a $($c.label)-shaped settings file wrote '$got', expected '$($c.want)'"
    }

    # two fake ollamas: one lists every declared variant PLUS the retired one, one lists nothing
    $binAll = Join-Path $sb "bin-all"; $binNone = Join-Path $sb "bin-none"
    New-Item -ItemType Directory -Force $binAll | Out-Null; New-Item -ItemType Directory -Force $binNone | Out-Null
    $listed = @($mf.models.name) + @($retiredName) + @($mf.embedModel, $mf.visionModel, $mf.smallFastModel) | Where-Object { $_ }
    Set-Content (Join-Path $binAll "ollama.cmd") "@echo off`r`necho $($listed -join ' ')" -Encoding ASCII
    Set-Content (Join-Path $binNone "ollama.cmd") "@echo off`r`necho NAME ID SIZE MODIFIED" -Encoding ASCII
    $runWith = {
      param([string]$binDir, [string]$scriptPath, [string[]]$scriptArgs)
      $sU = $env:USERPROFILE; $sH = $env:HOME; $sP = $env:PATH
      try {
        $env:USERPROFILE = $h; $env:HOME = $h; $env:PATH = "$binDir;$env:SystemRoot\System32;$PSHOME"
        $resolved = "$((Get-Command ollama -ErrorAction SilentlyContinue).Source)"
        Assert ($resolved -and $resolved.StartsWith($binDir, [StringComparison]::OrdinalIgnoreCase)) "refusing to launch: 'ollama' resolves to '$resolved', not the sandbox fake"
        $out = (& (Join-Path $PSHOME "powershell.exe") -NoProfile -ExecutionPolicy Bypass -File $scriptPath @scriptArgs 2>&1 | Out-String)
        $script:S51Exit = $LASTEXITCODE
      } finally { $env:USERPROFILE = $sU; $env:HOME = $sH; $env:PATH = $sP }
      $out
    }

    # sync-models -Report (read-only): coder's row is Qwen3.8 27B; the retired model is never a row to build
    $sync = Join-Path $kit "sync-models.ps1"
    $o = & $runWith $binAll $sync @('-Report')
    Assert ($script:S51Exit -eq 0) "sync-models -Report exited $($script:S51Exit): $o"
    Assert ($o -match '(?m)^\s*coder\s+qwen3\.8-27b-cc\s+qwen3\.8:27b\b') "sync-models -Report has no row 'coder $coderLocal $coderBase': $o"
    $rl = @($o -split "`r?`n" | Where-Object { $_.Contains($retiredName) })
    Assert ($rl.Count -ge 1) "sync-models -Report does not mention the retired model it found installed: $o"   # retired
    Assert (@($rl | Where-Object { $_ -notmatch '(?i)retired' }).Count -eq 0) "sync-models -Report names $retiredName on a line that does not say it is retired: $($rl -join ' || ')"
    Assert ($o.Contains("rm $retiredName")) "sync-models -Report does not say how to remove the retired model: $o"
    $o2 = & $runWith $binNone $sync @('-Report')
    Assert ($script:S51Exit -eq 0) "sync-models -Report (nothing installed) exited $($script:S51Exit): $o2"
    Assert ($o2 -match 'Not built yet:[^\r\n]*\bcoder\b') "sync-models -Report (nothing installed) does not list coder as not built: $o2"
    Assert (-not $o2.Contains($retiredName) -and -not $o2.Contains("$($re.from)")) "sync-models -Report (nothing installed) lists the retired model or its base as one to build or pull: $o2"
    $o3 = & $runWith $binAll $sync @('-Report', '-Only', $retiredName)
    Assert ($script:S51Exit -ne 0 -and $o3 -match '(?i)retired') "sync-models -Only <retired model> must refuse and say it is retired (exit $($script:S51Exit)): $o3"

    # dad-doctor (read-only): a retired model that is still installed is a note with the removal command
    [System.IO.File]::WriteAllText("$h\.claude\settings.json", $localJson, $enc)
    Push-Location $sb
    try { $d = & $runWith $binAll (Join-Path $kit "dad-doctor.ps1") @() } finally { Pop-Location }
    $dl = @($d -split "`r?`n" | Where-Object { $_.Contains($retiredName) })
    Assert ($dl.Count -ge 1) "dad-doctor does not report the retired model that is still installed: $d"
    Assert (@($dl | Where-Object { $_ -match '\[(FAIL|WARN)\s*\]' }).Count -eq 0) "dad-doctor reports the retired model as a failure or warning (it is a note): $($dl -join ' || ')"
    Assert (@($dl | Where-Object { $_ -match '(?i)retired' }).Count -ge 1) "dad-doctor names $retiredName without saying it is retired: $($dl -join ' || ')"
    Assert ($d.Contains("rm $retiredName")) "dad-doctor does not say how to remove the retired model: $d"
    Assert ($d -match "model coder\s+[^\r\n]*qwen3\.8-27b-cc") "dad-doctor's coder row does not name $coderLocal : $d"

    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed runs" }
  } finally { Remove-Sandbox $sb }
}

# S51 AC4 helpers. Pure (text in, findings out), so the case can seed them.
# 'claude-opus-5-5' -> "Opus 5.5"; $null for an id that is not claude-<family>-<major>-<minor>.
function Get-CloudTierLabel([string]$CloudId) {
  $m = [regex]::Match($CloudId, '^claude-([a-z]+)-(\d+)-(\d+)$')
  if (-not $m.Success) { return $null }
  $fam = $m.Groups[1].Value
  return ($fam.Substring(0, 1).ToUpper() + $fam.Substring(1) + ' ' + $m.Groups[2].Value + '.' + $m.Groups[3].Value)
}

# Every place $Text maps an alias to an Anthropic tier, in three written forms: `a` -> Family V; the grouped
# forms `a`, `b` -> Family V and `a`/`b` -> Family V; and the bracket form `a` (Family V). A map may wrap, so
# a line break counts as a space. $Want is alias -> label ("Opus 5.5"). Returns Found (the aliases some map
# names) and Problems (a map that names another family or version, no version, or an alias $Want lacks).
function Get-CloudMapFindings([string]$Text, [hashtable]$Want) {
  $tier = '(Haiku|Sonnet|Opus|Fable)\b(?:\s+(\d+(?:\.\d+)?))?'
  $pairs = @()
  foreach ($m in [regex]::Matches($Text, '((?:`[a-z0-9]+`(?:\s*(?:,|/|\band\b|\bor\b)\s*)?)+)\s*->\s*' + $tier)) {
    foreach ($a in [regex]::Matches($m.Groups[1].Value, '`([a-z0-9]+)`')) {
      $pairs += @{ alias = $a.Groups[1].Value; family = $m.Groups[2].Value; version = $m.Groups[3].Value; at = $m.Index }
    }
  }
  foreach ($m in [regex]::Matches($Text, '`([a-z0-9]+)`\s*\(' + $tier + '\)')) {
    $pairs += @{ alias = $m.Groups[1].Value; family = $m.Groups[2].Value; version = $m.Groups[3].Value; at = $m.Index }
  }
  $found = @(); $problems = @()
  foreach ($p in $pairs) {
    $line = ([regex]::Matches($Text.Substring(0, $p.at), "`n")).Count + 1
    $said = ("$($p.family) $($p.version)").Trim()
    if (-not $Want.ContainsKey($p.alias)) { $problems += "line ${line}: maps '$($p.alias)' to $said, and models.json has no alias '$($p.alias)'"; continue }
    $found += $p.alias
    if ($said -cne $Want[$p.alias]) { $problems += "line ${line}: maps '$($p.alias)' to '$said'; models.json has $($Want[$p.alias])" }
  }
  return @{ Found = @($found | Sort-Object -Unique); Problems = $problems }
}

# Every claim that something is the default or the recommendation for /build, with the alias named NEAREST
# to the claim inside the same unit. A unit is a table row, a heading, a line of a code fence, a list item
# (with its wrapped lines) or a paragraph. An alias is named by `alias`, **alias**, use-model <alias>,
# use-quality / use-fast, or the entry's -cc name. Local = the claim itself says "Local" ("Local default for
# /build"); a bare "Default for /build" does not, and Cloud is the install default.
function Get-BuildDefaultClaims([string]$Text, $Models) {
  $lines = $Text -split "`r?`n"
  $units = @(); $cur = $null; $inFence = $false
  for ($i = 0; $i -lt $lines.Count; $i++) {
    $l = $lines[$i]
    $isFence = $l -match '^\s*```'
    if ($isFence) { $inFence = -not $inFence }
    $alone = $isFence -or $inFence -or ($l -match '^\s*\|') -or ($l -match '^#{1,6} ')
    if ($alone -or (-not $l.Trim())) {
      if ($cur) { $units += $cur; $cur = $null }
      if ($alone -and $l.Trim()) { $units += @{ line = $i + 1; text = $l.Trim() } }
      continue
    }
    if ($cur -and ($l -match '^\s*([-*]|\d+\.) ')) { $units += $cur; $cur = $null }
    if ($cur) { $cur.text = $cur.text + ' ' + $l.Trim() } else { $cur = @{ line = $i + 1; text = $l.Trim() } }
  }
  if ($cur) { $units += $cur }

  $aliasAlt = (@($Models | ForEach-Object { [regex]::Escape("$($_.alias)") }) -join '|')
  $word = '\b(?:default|recommend(?:ation|ed|s)?)\b'
  $claimRx = '(?i)(?:\blocal\s+)?' + $word + '[^.;|]{0,40}?/build\b|/build\b[^.;|]{0,40}?' + $word
  $claims = @()
  foreach ($u in $units) {
    $t = $u.text
    $cm = @([regex]::Matches($t, $claimRx))
    if ($cm.Count -eq 0) { continue }
    $named = @()
    foreach ($m in [regex]::Matches($t, '`(' + $aliasAlt + ')`|\*\*(' + $aliasAlt + ')\*\*|use-model(?:\.cmd|\.ps1)?\s+(' + $aliasAlt + ')\b')) {
      $a = "$($m.Groups[1].Value)$($m.Groups[2].Value)$($m.Groups[3].Value)"
      $named += @{ alias = $a; from = $m.Index; to = $m.Index + $m.Length }
    }
    foreach ($m in [regex]::Matches($t, '\buse-(quality|fast)\b')) { $named += @{ alias = $m.Groups[1].Value; from = $m.Index; to = $m.Index + $m.Length } }
    foreach ($e in $Models) {
      foreach ($m in [regex]::Matches($t, '(?<![A-Za-z0-9.:-])' + [regex]::Escape("$($e.name)") + '(?![A-Za-z0-9])')) {
        $named += @{ alias = "$($e.alias)"; from = $m.Index; to = $m.Index + $m.Length }
      }
    }
    foreach ($c in $cm) {
      $best = $null; $bestGap = [int]::MaxValue
      foreach ($n in $named) {
        $gap = 0
        if ($n.to -le $c.Index) { $gap = $c.Index - $n.to } elseif ($n.from -ge ($c.Index + $c.Length)) { $gap = $n.from - ($c.Index + $c.Length) }
        if ($gap -lt $bestGap) { $bestGap = $gap; $best = $n.alias }
      }
      $shown = $t; if ($shown.Length -gt 160) { $shown = $shown.Substring(0, 160) + '...' }
      $claims += @{ Line = $u.line; Alias = "$best"; Local = [bool]($c.Value -match '(?i)\blocal\b'); Claim = $c.Value; Text = $shown }
    }
  }
  return $claims
}

Test-Case "S51 AC4: the documents describe the model lineup the manifest has" {
  # models.json is the single source of truth, and four documents and the installer's Local closing lines
  # each restated part of it by hand: CHEATSHEET and README kept the previous cloud tiers, CHEATSHEET's
  # Local table had no row for coder, GUIDE called quality the default for /build without saying Local, and
  # install.ps1 printed a default model and two pull hints that were typed in, not read.
  $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
  $want = @{}
  foreach ($e in $mf.models) {
    $label = Get-CloudTierLabel "$($e.cloud)"
    Assert ($label) "models.json: the cloud id '$($e.cloud)' of '$($e.alias)' is not claude-<family>-<major>-<minor>, so no document can be checked against it"
    $want["$($e.alias)"] = $label
  }
  $aliases = @($mf.models | ForEach-Object { "$($_.alias)" })
  $bad = @()

  # (a) Wherever a document maps an alias to an Anthropic tier, it is the manifest's family and version.
  #     CHEATSHEET's map must name EVERY alias, so deleting the map does not pass.
  foreach ($doc in @("README.md", "CHEATSHEET.md", "docs\GUIDE.md")) {
    $r = Get-CloudMapFindings (Get-Content (Join-Path $kit $doc) -Raw) $want
    foreach ($p in @($r.Problems)) { $bad += "(a) ${doc} $p" }
    if ($doc -eq "CHEATSHEET.md") {
      $unmapped = @($aliases | Where-Object { @($r.Found) -notcontains $_ })
      if ($unmapped.Count) { $bad += "(a) CHEATSHEET.md maps no Anthropic model for: $($unmapped -join ', ') (Backend modes lists every alias)" }
    }
  }
  # Seeds for (a), against a fixed table so they hold when the manifest moves on.
  $seedWant = @{ fast = 'Haiku 5.5'; dev = 'Sonnet 5.5'; gemma = 'Sonnet 5.5'; coder = 'Opus 5.5'; oss = 'Opus 5.5'; quality = 'Fable 5.2' }
  $good = 'The aliases map: `fast` -> Haiku 5.5; `dev`, `gemma` ->' + "`n" + '  Sonnet 5.5; `coder`/`oss` -> Opus 5.5; `quality` -> Fable 5.2. Use `coder` (Opus 5.5) there.'
  $r = Get-CloudMapFindings $good $seedWant
  Assert (@($r.Problems).Count -eq 0 -and @($r.Found).Count -eq 6) "seed: a correct grouped, wrapped map must give 0 problems and find 6 aliases, got $(@($r.Found).Count) found and: [$(@($r.Problems) -join '; ')]"
  $r = Get-CloudMapFindings ("# T`n`n" + 'Map: `fast` -> Haiku 5.5; `quality` -> Opus 5.') $seedWant
  Assert (@($r.Problems).Count -eq 1 -and $r.Problems[0] -like "line 3: maps 'quality' to 'Opus 5';*") "seed: a map saying quality -> Opus 5 must give 1 problem at line 3, got: [$(@($r.Problems) -join '; ')]"
  $r = Get-CloudMapFindings 'Map: `dev`, `gemma` -> Sonnet 5.5; `coder` -> Sonnet 5.5.' $seedWant
  Assert (@($r.Problems).Count -eq 1 -and $r.Problems[0] -like "*maps 'coder' to 'Sonnet 5.5';*") "seed: a map saying coder -> Sonnet 5.5 must give 1 problem, got: [$(@($r.Problems) -join '; ')]"
  $r = Get-CloudMapFindings 'Map: `dev`, `coder` -> Sonnet 5.5. Use `quality` (Opus 5.5) or `plan` -> Opus 5.5.' $seedWant
  Assert (@($r.Problems).Count -eq 3) "seed: coder inside a group, the bracket form and an alias the table lacks must give 3 problems, got: [$(@($r.Problems) -join '; ')]"

  # (b) CHEATSHEET's Local model table: one row per manifest entry, selected with that entry's alias, and no
  #     row names a -cc model the manifest does not have (a retired one included).
  $cs = @(Get-Content (Join-Path $kit "CHEATSHEET.md"))
  $start = -1
  for ($i = 0; $i -lt $cs.Count; $i++) { if ($cs[$i] -match '^## Local mode \(Ollama on your GPU\)\s*$') { $start = $i; break } }
  Assert ($start -ge 0) "CHEATSHEET.md has no heading '## Local mode (Ollama on your GPU)'"
  $hdr = -1
  for ($i = $start + 1; $i -lt $cs.Count; $i++) { if ($cs[$i] -match '^\|\s*Model \(Ollama tag\)') { $hdr = $i; break } }
  Assert ($hdr -ge 0) "the Local section of CHEATSHEET.md has no table whose first column is 'Model (Ollama tag)'"
  $rows = @()
  for ($i = $hdr + 2; $i -lt $cs.Count -and $cs[$i] -match '^\|'; $i++) {
    $cells = @($cs[$i].Trim().Trim('|') -split '(?<!\\)\|')
    $sel = ''
    $last = $cells[$cells.Count - 1]
    if ($last -match 'use-(quality|fast)\.cmd') { $sel = $Matches[1] } elseif ($last -match 'use-model\.cmd\s+([a-z0-9]+)') { $sel = $Matches[1] }
    $rows += @{
      line = $i + 1; select = $sel
      first = @([regex]::Matches($cells[0], '`([a-z0-9][a-z0-9.:_-]*-cc)`') | ForEach-Object { $_.Groups[1].Value })
      all = @([regex]::Matches($cs[$i], '(?<![A-Za-z0-9.:_-])([a-z0-9][a-z0-9.:_-]*-cc)\b') | ForEach-Object { $_.Groups[1].Value })
    }
  }
  $names = @($mf.models | ForEach-Object { "$($_.name)" })
  $retiredNames = @($mf.retired | Where-Object { $_ } | ForEach-Object { "$($_.name)" })
  foreach ($e in $mf.models) {
    $mine = @($rows | Where-Object { $_.first -contains "$($e.name)" })
    if ($mine.Count -ne 1) { $bad += "(b) CHEATSHEET.md's Local model table has $($mine.Count) rows for $($e.name) (alias $($e.alias)); it needs exactly 1"; continue }
    if ($mine[0].select -ne "$($e.alias)") { $bad += "(b) CHEATSHEET.md line $($mine[0].line): the row for $($e.name) is selected with '$($mine[0].select)', and models.json has it behind '$($e.alias)'" }
  }
  foreach ($row in $rows) {
    foreach ($n in @($row.all | Where-Object { $names -notcontains $_ } | Sort-Object -Unique)) {
      $why = if ($retiredNames -contains $n) { "a model models.json lists as retired" } else { "a model models.json does not have" }
      $bad += "(b) CHEATSHEET.md line $($row.line): the Local model table names $n, $why"
    }
  }

  # (c) Each of the three documents calls quality the Local default or recommendation for /build, and calls
  #     nothing else that. Seeds first: the helper must see a claim for another alias and a bare "Default".
  $c = @(Get-BuildDefaultClaims ('- **`quality` -> Next** - most capable; **Local default for `/build`**.' + "`n" + '- **`coder` -> Other** - the' + "`n" + '  recommendation for `/build`.' + "`n`n" + '| `devstral-cc` | **Default for /build** | `use-model.cmd dev` |') $mf.models)
  $got = @($c | ForEach-Object { "$($_.Line):$($_.Alias):$($_.Local)" }) -join ' '
  Assert ($got -eq '1:quality:True 2:coder:False 5:dev:False') "seed: three claims (quality with Local on line 1, coder without on line 2, dev without on line 5) expected, got: [$got]"
  foreach ($doc in @("README.md", "CHEATSHEET.md", "docs\GUIDE.md")) {
    $claims = @(Get-BuildDefaultClaims (Get-Content (Join-Path $kit $doc) -Raw) $mf.models)
    foreach ($cl in $claims) {
      if ($cl.Alias -ne 'quality') { $bad += "(c) ${doc} line $($cl.Line) calls '$($cl.Alias)' the default or recommendation for /build ('$($cl.Claim)') - models.json gives that to quality: $($cl.Text)" }
      elseif (-not $cl.Local) { $bad += "(c) ${doc} line $($cl.Line) says '$($cl.Claim)' without saying Local - quality is the LOCAL recommendation, and the install default is Cloud: $($cl.Text)" }
    }
    if (@($claims | Where-Object { $_.Alias -eq 'quality' -and $_.Local }).Count -eq 0) { $bad += "(c) ${doc} never calls quality the Local default or recommendation for /build" }
  }

  # (d) The Local closing lines of install.ps1 come from the manifest. Route: a REAL install.ps1 -Local, only
  #     through Invoke-SandboxInstall (sandbox env asserted under %TEMP%; PATH narrowed, so no ollama runs),
  #     plus a look at the source of those lines so a typed-in name that happens to be right does not pass.
  $def = @($mf.models | Where-Object { $_.default })[0]
  $optional = @($mf.models | Where-Object { -not $_.autoPull })
  Assert ($def -and $optional.Count -ge 1) "models.json needs a default entry and at least one autoPull:false entry for this check to mean anything"
  $tokenRx = { param([string]$lit) '(?<![A-Za-z0-9.:_-])' + [regex]::Escape($lit) + '(?![A-Za-z0-9.:_-])' }
  $instSrc = Get-Content (Join-Path $kit "install.ps1") -Raw
  $at = $instSrc.LastIndexOf('MODE = LOCAL')
  Assert ($at -ge 0) "install.ps1 has no 'MODE = LOCAL' closing line"
  $branch = $instSrc.LastIndexOf('} else {', $at)   # the Local branch opens here; its variables are computed inside it
  Assert ($branch -ge 0) "install.ps1: no '} else {' before the 'MODE = LOCAL' closing line - the Local branch moved; update this check"
  $localSrc = $instSrc.Substring($branch)
  foreach ($e in $mf.models) {
    foreach ($lit in @("$($e.name)", "$($e.from)")) {
      if ($localSrc -cmatch (& $tokenRx $lit)) { $bad += "(d) install.ps1's Local closing lines spell out '$lit' - they must read it from models.json" }
    }
  }
  $sb = New-Sandbox
  try {
    $h = Join-Path $sb "home"; $mach = Join-Path $sb "machine"
    New-Item -ItemType Directory -Force $h | Out-Null; New-Item -ItemType Directory -Force $mach | Out-Null
    $real = Get-RealMachineSnapshot
    $o = Invoke-SandboxInstall $h $mach @('-Local')
    $code = $script:LastInstallExit
    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed -Local install" }
    Assert ($code -eq 0) "the sandboxed -Local install exited $code : $o"
    $done = $o.LastIndexOf('== DONE ==')
    Assert ($done -ge 0) "the sandboxed -Local install never printed '== DONE ==': $o"
    $tail = $o.Substring($done)
    $tailLines = @($tail -split "`r?`n")
    if (-not $tail.Contains('MODE = LOCAL')) { $bad += "(d) a -Local install's closing lines do not say MODE = LOCAL: $tail" }
    $defLine = @($tailLines | Where-Object { $_ -match 'DEFAULT model' })
    if ($defLine.Count -ne 1) { $bad += "(d) a -Local install prints $($defLine.Count) 'DEFAULT model' lines, expected 1: $tail" }
    else {
      if ($defLine[0] -notmatch ('DEFAULT model = ' + [regex]::Escape("$($def.name)") + '(?![A-Za-z0-9.:_-])')) { $bad += "(d) a -Local install does not name the manifest's default model $($def.name): $($defLine[0])" }
      if ($defLine[0] -notmatch ("alias '" + [regex]::Escape("$($def.alias)") + "'")) { $bad += "(d) a -Local install does not name the default's alias '$($def.alias)': $($defLine[0])" }
      # the alias list is what follows 'use-model.cmd:' (the default's own alias is quoted before it)
      $listPart = "$(@($defLine[0] -split 'use-model(?:\.cmd)?:', 2)[1])"
      $unlisted = @($aliases | Where-Object { $listPart -cnotmatch ('(?<![A-Za-z0-9-])' + [regex]::Escape($_) + '(?![A-Za-z0-9-])') })
      if ($unlisted.Count) { $bad += "(d) a -Local install's alias list (after 'use-model.cmd:') omits: $($unlisted -join ', ') : $($defLine[0])" }
    }
    $optLine = @($tailLines | Where-Object { $_ -match 'Optional pulls' })
    if ($optLine.Count -ne 1) { $bad += "(d) a -Local install prints $($optLine.Count) 'Optional pulls' lines, expected 1: $tail" }
    else {
      foreach ($e in $optional) { if ($optLine[0] -cnotmatch (& $tokenRx "$($e.from)")) { $bad += "(d) the optional pulls do not mention $($e.from) (alias $($e.alias), autoPull false): $($optLine[0])" } }
      foreach ($e in @($mf.models | Where-Object { $_.autoPull })) { if ($optLine[0] -cmatch (& $tokenRx "$($e.from)")) { $bad += "(d) the optional pulls list $($e.from), which install pulls by itself (autoPull true): $($optLine[0])" } }
    }
  } finally { Remove-Sandbox $sb }

  Assert ($bad.Count -eq 0) "$($bad.Count) place(s) where a document or the installer does not say what models.json says: $($bad -join ' || ')"
}

Test-Case "sync-models -Report runs without changing anything" {
  if (-not (Get-Command ollama -ErrorAction SilentlyContinue)) { return }   # optional in CI
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "sync-models.ps1") -Report | Out-Null
  Assert ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
}

Test-Case "sync-models -Report runs END TO END against a fake ollama" {
  # -Report exits at line 1 on a box with no ollama, so the entire report - including the BORDERLINE
  # warning that carried a fatal inline `if` - was never executed by any test. It shipped broken and
  # died on the target machine during install. Stub ollama so the whole script actually runs.
  $sb = New-Sandbox
  try {
    $bin = Join-Path $sb "bin"; New-Item -ItemType Directory -Force $bin | Out-Null
    $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
    # Report every declared variant as present so every row renders and every branch is reached.
    $names = @($mf.models.name) + @($mf.embedModel, $mf.visionModel, $mf.smallFastModel) | Where-Object { $_ }
    Set-Content (Join-Path $bin "ollama.cmd") "@echo off`r`necho $($names -join ' ')" -Encoding ASCII

    $script = Join-Path $kit "sync-models.ps1"
    $cmd = "`$env:PATH = '$bin;' + `$env:PATH; & '$script' -Report; exit `$LASTEXITCODE"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -Command $cmd 2>&1 | Out-String
    $code = $LASTEXITCODE

    Assert ($out -notmatch 'is not recognized') "sync-models hit a runtime command error:`n$out"
    Assert ($out -notmatch 'CommandNotFound')   "sync-models hit CommandNotFound:`n$out"
    Assert ($code -eq 0) "sync-models -Report exited $code`n$out"
    Assert ($out -match 'BORDERLINE') "the BORDERLINE branch never rendered - it is still untested`n$out"
    Assert ($out -match 'Weights' -and $out -match 'PlusKV') "the fit table did not render`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the VRAM fit math runs and classifies correctly (no ollama needed)" {
  # The fit block lives inside sync-models' and dad-doctor's ollama sections, so on a box without
  # ollama nothing exercised it. Run the same rules here against the real manifest.
  $mf = Get-Content $mfPath -Raw | ConvertFrom-Json
  $budget = $mf.assumeVramGb
  $seen = @{}
  foreach ($m in $mf.models) {
    $kvGb = 0
    if ($mf.kvCacheGbAt64k) { $kvGb = $mf.kvCacheGbAt64k }
    if (($m.PSObject.Properties.Name -contains 'kvGb') -and $m.kvGb) { $kvGb = $m.kvGb }
    $effGb = $m.approxVramGb + $kvGb
    $fit = "offloads"
    if ($effGb -le ($budget + 1)) { $fit = "BORDERLINE" }
    if (($effGb + 1.5) -le $budget) { $fit = "fits GPU" }
    Assert ($effGb -gt 0) "$($m.alias): effective VRAM computed as $effGb"
    $seen[$fit] = $true
  }
  # A manifest where everything lands in one bucket means the thresholds are not doing any work.
  Assert ($seen.Keys.Count -ge 2) "every model classified the same way - check assumeVramGb/kvCacheGbAt64k"
  Assert ($seen.ContainsKey("BORDERLINE")) "nothing is BORDERLINE - the warning path is untested"
}

Test-Case "the stop-guard path check does not flag a healthy install" {
  # A kit installed in a folder that carries the same NAME as the placeholder's last segment is CORRECT, but
  # its path contains the substring the check used to look for, so a clean install reported "still points at
  # the dev placeholder". Verify the rule against all three outcomes, for the placeholder under the current
  # product name and under the previous one (S52 AC5). The rule is mirrored here because the kit's folder is
  # an input to it and the suite cannot move the kit; the placeholder outcome is then read from a REAL
  # dad-doctor run below.
  $names = @((Split-Path $kitDevPath -Leaf), (Split-Path $kitDevPathPre -Leaf))
  $rule = {
    param($stopCmd, $kitDir)
    $expected = Join-Path $kitDir "dad-guard.ps1"
    if ($stopCmd -like "*$expected*") { "OK" }
    elseif (@(@($kitDevPath, $kitDevPathPre) | Where-Object { $stopCmd -like "*$_\dad-guard.ps1*" }).Count) { "PLACEHOLDER" }
    else { "ELSEWHERE" }
  }
  # A REAL directory with the placeholder's folder name - the shape that broke. (Join-Path throws on a drive
  # that does not exist, so a made-up D:\ path would leave $expected null and -like "**" would match anything.)
  $sb = New-Sandbox
  try {
    foreach ($name in $names) {
      $installed = Join-Path $sb $name; New-Item -ItemType Directory -Force $installed | Out-Null
      Assert ((& $rule "powershell -File `"$installed\dad-guard.ps1`"" $installed) -eq "OK") `
        "a correctly installed kit whose folder is named $name was flagged"
      foreach ($ph in @($kitDevPath, $kitDevPathPre)) {
        Assert ((& $rule ('powershell -File "' + $ph + '\dad-guard.ps1"') $installed) -eq "PLACEHOLDER") `
          "an un-rewritten placeholder path ($ph) was not detected for a kit in a folder named $name"
      }
      Assert ((& $rule "powershell -File `"$sb\other\dad-guard.ps1`"" $installed) -eq "ELSEWHERE") `
        "a hook pointing at a different kit copy was not detected"
    }
    # The shipped script, for real: a sandbox profile whose settings.json is the kit's own, NOT rewritten by an
    # install - once as committed (the current placeholder) and once with the previous placeholder in its
    # place. dad-doctor is read-only and reads the profile through USERPROFILE; PATH is narrowed for the child.
    $h = Join-Path $sb "home"; New-Item -ItemType Directory -Force "$h\.claude" | Out-Null
    $enc = New-Object System.Text.UTF8Encoding($false)
    $raw = [System.IO.File]::ReadAllText((Join-Path $kit "settings.json"))
    $esc = { param([string]$s) $s.Replace('\', '\\') }
    Assert ($raw.Contains((& $esc $kitDevPath))) "fixture: the kit's settings.json does not hold the dev-path placeholder"
    $origU = $env:USERPROFILE; $origH = $env:HOME; $origP = $env:PATH
    $outs = @{}
    Push-Location $sb
    try {
      $env:USERPROFILE = $h; $env:HOME = $h; $env:PATH = "$env:SystemRoot\System32;$PSHOME"
      foreach ($c in @(@{ n = "current"; t = $raw }, @{ n = "previous"; t = $raw.Replace((& $esc $kitDevPath), (& $esc $kitDevPathPre)) })) {
        [System.IO.File]::WriteAllText("$h\.claude\settings.json", $c.t, $enc)
        $outs[$c.n] = (& (Join-Path $PSHOME "powershell.exe") -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") 2>&1 | Out-String)
      }
    } finally { Pop-Location; $env:USERPROFILE = $origU; $env:HOME = $origH; $env:PATH = $origP }
    foreach ($n in @("current", "previous")) {
      foreach ($g in @("stop guard", "loop guard")) {
        Assert ($outs[$n] -match ('\[WARN\] ' + $g + '\s+still points at the dev placeholder path')) "dad-doctor did not report the $g as an unrewritten placeholder ($n product name):`n$($outs[$n])"
      }
    }
  } finally { Remove-Sandbox $sb }
  # and the shipped script must use the resolved path, not a substring made of the placeholder's folder name
  $doc = Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw
  Assert ($doc -match 'expectedGuard') "dad-doctor is not comparing against the resolved kit path"
  Assert ($doc -notmatch ("'(" + ($names -join '|') + ")\\\\dad-guard'")) "dad-doctor still uses the substring match that flagged healthy installs"
}

Test-Case "dad-doctor runs and reports (exit code reflects failures only)" {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") | Out-Null
  Assert (($LASTEXITCODE -eq 0) -or ($LASTEXITCODE -eq 1)) "unexpected exit $LASTEXITCODE"
}

# ---------------------------------------------------------------- secret scanner
Write-Host "-- secrets --" -ForegroundColor Cyan

# Fixtures are BUILT BY CONCATENATION so this suite never itself contains a credential-shaped literal
# (which would trip the "kit is clean" test), and each family is planted ALONE so one family's finding
# cannot mask another's silent suppression - that is how the AKIA...EXAMPLE bug originally hid.
function Test-SecretPattern([string]$label, [string]$payload) {
  Test-Case "scan-secrets flags: $label" {
    $sb = New-Sandbox
    try {
      Set-Content "$sb\f.txt" $payload -Encoding UTF8
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb -Quiet | Out-Null
      Assert ($LASTEXITCODE -eq 1) "not flagged (exit $LASTEXITCODE)"
    } finally { Remove-Sandbox $sb }
  }
}
Test-SecretPattern "AWS access key id"   ("aws_access_key_id = A" + "KIA" + "IOSFODNN7" + "ABCDEFG")
Test-SecretPattern "GitHub PAT"          ("gh" + "p_" + ('a' * 36))
Test-SecretPattern "Slack token"         ("xo" + "xb-" + "1234567890" + "-abcdefghij")
Test-SecretPattern "Google API key"      ("AI" + "za" + ('B' * 35))
Test-SecretPattern "Anthropic API key"   ("sk-" + "ant-" + ('c' * 24))
Test-SecretPattern "private key (PEM)"   ("-----BEGIN " + "RSA PRIVATE KEY" + "-----")
Test-SecretPattern "JWT"                 ("ey" + "J0eXAiOiJKV1Qi" + "." + ('a' * 20) + "." + ('b' * 20))
Test-SecretPattern "Azure storage key"   ("AccountKey" + "=" + ('d' * 44))

Test-Case "structural matches are NOT suppressed by the word 'example'" {
  # Regression: AWS's documented EXAMPLE key id was being silently ignored because the placeholder
  # filter applied to every rule. Placeholder suppression must apply ONLY to keyword-heuristic rules.
  $sb = New-Sandbox
  try {
    Set-Content "$sb\f.txt" ("aws_access_key_id = A" + "KIA" + "IOSFODNN7" + "EXAMPLE") -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb -Quiet | Out-Null
    Assert ($LASTEXITCODE -eq 1) "an EXAMPLE-suffixed key id was suppressed (exit $LASTEXITCODE)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "scan-secrets honors industry-standard allowlist markers" {
  # Don't force people to learn a kit-specific pragma when detect-secrets/gitleaks markers already exist.
  $sb = New-Sandbox
  try {
    $tok = "gh" + "p_" + ('e' * 36)
    Set-Content "$sb\a.txt" "$tok  # pragma: allowlist secret" -Encoding UTF8
    Set-Content "$sb\b.txt" "$tok  # gitleaks:allow" -Encoding UTF8
    Set-Content "$sb\c.txt" "$tok  # trufflehog:ignore" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb -Quiet | Out-Null
    Assert ($LASTEXITCODE -eq 0) "standard allowlist markers were not honored (exit $LASTEXITCODE)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "install-hooks does not hijack husky/pre-commit projects" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\.husky" | Out-Null
    Push-Location $p; $ErrorActionPreference = "Continue"; git init -q; Pop-Location
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "install-hooks.ps1") -ProjectDir $p | Out-Null
    Assert (-not (Test-Path (Join-Path $p ".git\hooks\pre-commit"))) "overwrote hook management in a husky project"
  } finally { Remove-Sandbox $sb }
}

Test-Case "scan-secrets ignores placeholders and honors DAD-ALLOW-SECRET" {
  $sb = New-Sandbox
  try {
    Set-Content "$sb\a.md"   'password: <your-password-here>' -Encoding UTF8
    Set-Content "$sb\b.md"   'api_key = ${MY_API_KEY}' -Encoding UTF8
    Set-Content "$sb\c.yml"  'token: $env:SOME_TOKEN' -Encoding UTF8
    Set-Content "$sb\d.txt"  ("gh" + "p_" + ('b' * 36) + '   # DAD-ALLOW-SECRET') -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb -Quiet | Out-Null
    Assert ($LASTEXITCODE -eq 0) "scanner false-positived on placeholders (exit $LASTEXITCODE)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "scan-secrets never prints the matched value" {
  $sb = New-Sandbox
  try {
    $secret = "gh" + "p_" + ('c' * 36)
    Set-Content "$sb\x.md" $secret -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb | Out-String)
    Assert ($out -notmatch [regex]::Escape($secret)) "the scanner echoed the secret"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the kit itself is clean of credentials" {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $kit -Quiet | Out-Null
  Assert ($LASTEXITCODE -eq 0) "scan-secrets found something in the kit"
}

# ---------------------------------------------------------------- scaffold / upgrade / close-unit
Write-Host "-- stop guard --" -ForegroundColor Cyan

Test-Case "settings.json wires dad-guard as a Stop hook, at a rewritable path" {
  $s = Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json
  $cmds = @($s.hooks.Stop | ForEach-Object { $_.hooks } | ForEach-Object { $_.command })
  Assert ($cmds.Count -ge 1) "no Stop hook in settings.json"
  Assert (($cmds -join " ") -match 'dad-guard\.ps1') "the Stop hook does not run dad-guard.ps1"
  # It must carry the placeholder, and install must reach it through the PARSED object. JSON escapes
  # backslashes, so a raw-text replace of C:\Projects\... finds nothing on disk - a bug I shipped and
  # caught here. This asserts the shape install.ps1 depends on.
  $devPath = $kitDevPath
  Assert ((($cmds -join " ") -match [regex]::Escape($devPath))) "hook command does not use the dev-path placeholder"
  $rewritten = @($cmds | ForEach-Object { $_.Replace($devPath, "D:\elsewhere") })
  Assert (($rewritten -join " ") -notmatch [regex]::Escape($devPath)) "placeholder is not rewritable via the parsed object"
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($inst -match '\$h\.command\s*=\s*Convert-DevPath\s+\$h\.command\b') "install.ps1 does not rewrite the hook command"
  # RUN the teardown against a sandbox, rather than grepping uninstall.ps1 for "Remove('Stop')". That grep
  # pinned an implementation detail: generalising the removal to cover a second hook event (PreToolUse)
  # broke the test while making the code correct. A hook left behind pointing at a deleted script fires on
  # every turn and fails, so what matters is that EVERY DAD hook is gone - not how.
  $sb2 = New-Sandbox
  try {
    $fake = Join-Path $sb2 ".claude"
    New-Item -ItemType Directory -Force $fake | Out-Null
    Copy-Item (Join-Path $kit "settings.json") (Join-Path $fake "settings.json") -Force
    # -ClaudeDir means SANDBOXED: the cross-shell wiring (real User PATH / DAD_HOME / ~/.bashrc) must be
    # SKIPPED, not just scoped-by-name - it used to run unconditionally regardless of -ClaudeDir, so every
    # run of THIS test mutated whatever real machine executed it (dev box or CI). Snapshot + compare.
    $pathBefore = [Environment]::GetEnvironmentVariable("Path", "User")
    $homeBefore = [Environment]::GetEnvironmentVariable("DAD_HOME", "User")
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "uninstall.ps1") -ClaudeDir $fake 2>&1 | Out-Null
    $after = Get-Content (Join-Path $fake "settings.json") -Raw
    Assert ($after -notmatch 'dad-guard') "uninstall left the Stop hook behind - it would fail on every turn once the folder is gone"
    Assert ($after -notmatch 'dad-loopguard') "uninstall left the PreToolUse hook behind - it would fail on every TOOL CALL"
    Assert (($after | ConvertFrom-Json).env.ANTHROPIC_BASE_URL) "uninstall damaged the rest of settings.json"
    Assert ($pathBefore -eq [Environment]::GetEnvironmentVariable("Path", "User")) "a -ClaudeDir (sandboxed) run mutated the REAL machine's User PATH"
    Assert ($homeBefore -eq [Environment]::GetEnvironmentVariable("DAD_HOME", "User")) "a -ClaudeDir (sandboxed) run mutated the REAL machine's DAD_HOME"
    $u = Get-Content (Join-Path $kit "uninstall.ps1") -Raw
    Assert ($u -match '(?s)if\s*\(\s*\$ClaudeDir\s*\)\s*\{.*?Skipping cross-shell wiring') "uninstall.ps1 does not gate the cross-shell wiring behind -ClaudeDir"
  } finally { Remove-Sandbox $sb2 }
}

Test-Case "copilot-hooks.json is the shape Copilot CLI actually loads" {
  $p = Join-Path $kit "copilot-hooks.json"
  Assert (Test-Path $p) "copilot-hooks.json is missing (install.ps1 -CopilotCli reads it)"
  $bytes = [System.IO.File]::ReadAllBytes($p)
  Assert (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) "copilot-hooks.json has a BOM"
  $j = Get-Content $p -Raw | ConvertFrom-Json
  Assert ($j.version -eq 1) "copilot-hooks.json must declare version 1 or Copilot skips it"
  $evts = @($j.hooks.PSObject.Properties.Name)
  # PascalCase ONLY. Copilot CLI accepts both casings but they are NOT aliases - each dispatches
  # independently, so registering both fires every hook TWICE and corrupts dad-loopguard's repeat
  # count (its whole job is counting identical calls). PascalCase is also the casing that delivers the
  # snake_case payload (tool_name/session_id/tool_input) dad-loopguard already parses.
  foreach ($e in $evts) {
    Assert ($e -cmatch '^[A-Z]') "copilot-hooks.json event '$e' is not PascalCase - camelCase would double-fire alongside it"
  }
  Assert ($evts -contains "Stop") "no Stop hook - the close-out gates would be model-optional under Copilot"
  Assert ($evts -contains "PreToolUse") "no PreToolUse hook - a subagent could repeat one failing command indefinitely"
  # Stop MUST go through the adapter. dad-guard.ps1 wired directly emits the right JSON and is still
  # ignored, because Copilot discards stdout on a nonzero exit - a silent downgrade with no error.
  $stopCmds = @($j.hooks.Stop | ForEach-Object { @($_.bash) + @($_.powershell) }) -join " "
  Assert ($stopCmds -match 'dad-guard-copilot') "Copilot's Stop hook must call dad-guard-copilot.ps1, not dad-guard.ps1 directly"
  $preCmds = @($j.hooks.PreToolUse | ForEach-Object { @($_.bash) + @($_.powershell) }) -join " "
  Assert ($preCmds -match 'dad-loopguard') "Copilot's PreToolUse hook does not call dad-loopguard.ps1"
  # Copilot reads 'bash'/'powershell', not Claude Code's 'command'. A missing key = a silent no-op.
  foreach ($e in $evts) {
    foreach ($h in $j.hooks.$e) {
      Assert ($h.type -eq "command") "copilot-hooks.json $e entry has type '$($h.type)', expected 'command'"
      Assert ($h.bash)       "copilot-hooks.json $e entry has no 'bash' command"
      Assert ($h.powershell) "copilot-hooks.json $e entry has no 'powershell' command"
    }
  }
  # Same placeholder contract as settings.json: install.ps1 rewrites it on the PARSED object.
  $devPath = $kitDevPath
  $all = @($evts | ForEach-Object { $j.hooks.$_ } | ForEach-Object { @($_.bash) + @($_.powershell) }) -join " "
  Assert ($all -match [regex]::Escape($devPath)) "copilot-hooks.json does not use the dev-path placeholder"
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($inst -match 'copilot-hooks\.json') "install.ps1 never reads copilot-hooks.json"
  # PERFORM the rewrite rather than grepping install.ps1 for the assignment (which pinned an
  # implementation detail - the same lesson uninstall.ps1:17-19 already records). What must hold is that
  # the placeholder survives a parse/serialize round-trip and is replaceable on the PARSED object in BOTH
  # per-harness keys: a text replace over raw JSON matches nothing, because JSON doubles the backslashes.
  $rt = $all.Replace($devPath, "D:\elsewhere")
  Assert ($rt -notmatch [regex]::Escape($devPath)) "the Copilot hook placeholder is not rewritable via the parsed object"
  Assert ($rt -match [regex]::Escape("D:\elsewhere")) "rewriting the Copilot hook placeholder produced no new root"
  foreach ($e in $evts) {
    foreach ($h in $j.hooks.$e) {
      foreach ($k in @("bash","powershell")) {
        Assert ($h.$k -match [regex]::Escape($devPath)) "copilot-hooks.json $e '$k' does not carry the dev-path placeholder - install.ps1 would leave it pointing at the dev machine"
        Assert ($h.$k.Replace($devPath, "D:\elsewhere") -notmatch [regex]::Escape($devPath)) "copilot-hooks.json $e '$k' placeholder is not cleanly replaceable"
      }
    }
  }
  # USER-level only: Copilot's DOCUMENTED repo-level .github/hooks/ location silently loads nothing on
  # 1.0.89, so following the docs produces a hook that never fires and an installer that says it worked.
  Assert ($inst -match '\.copilot\\hooks') "install.ps1 does not write to the user-level .copilot\hooks dir"
}

Test-Case "dad-guard-copilot converts a BLOCK into Copilot's JSON+exit-0 contract" {
  # Measured on Copilot CLI 1.0.89 (2026-09-29), for its Stop hook:
  #   exit 2 alone                  -> IGNORED, turn ends
  #   {"decision":"block"} + exit 0 -> BLOCKS (retry arrives with stop_hook_active=true)
  #   {"decision":"block"} + exit 2 -> IGNORED (nonzero exit = "hook errored", stdout discarded)
  # dad-guard.ps1's Block() emits JSON *and* exit 2 - the third row - so pointing Copilot at it looks
  # correct and silently does nothing. Run the real adapter over a STUB guard so this asserts the
  # conversion itself, not dad-guard's project-detection.
  $sb = New-Sandbox
  try {
    Copy-Item (Join-Path $kit "dad-guard-copilot.ps1") (Join-Path $sb "dad-guard-copilot.ps1") -Force
    $adapter = Join-Path $sb "dad-guard-copilot.ps1"
    $payload = '{"session_id":"t","cwd":"C:\\x","stop_hook_active":false}'

    # 1) stub BLOCKS in dad-guard.ps1's real shape (JSON on stdout + stderr + exit 2)
    $block = '$null = [Console]::In.ReadToEnd()' + "`r`n" +
             '[Console]::Out.Write(''{"decision":"block","reason":"stub blocked"}'')' + "`r`n" +
             '[Console]::Error.Write("stub blocked")' + "`r`n" + 'exit 2'
    Set-Content (Join-Path $sb "dad-guard.ps1") $block -Encoding ASCII
    $out = $payload | & powershell -NoProfile -ExecutionPolicy Bypass -File $adapter 2>$null
    $code = $LASTEXITCODE
    $text = ($out | Out-String).Trim()
    Assert ($code -eq 0) "adapter exited $code on a block; Copilot discards stdout on a nonzero exit, so the block would be IGNORED"
    Assert ($text -match '"decision"\s*:\s*"block"') "adapter did not re-emit a block decision (got: '$text')"
    Assert ($text -match 'stub blocked') "adapter dropped dad-guard's reason text"

    # 2) stub ALLOWS -> adapter must allow silently (no stray JSON that Copilot might read as a block)
    Set-Content (Join-Path $sb "dad-guard.ps1") ('$null = [Console]::In.ReadToEnd()' + "`r`n" + 'exit 0') -Encoding ASCII
    $out2 = $payload | & powershell -NoProfile -ExecutionPolicy Bypass -File $adapter 2>$null
    $code2 = $LASTEXITCODE
    Assert ($code2 -eq 0) "adapter exited $code2 on an allow"
    Assert ((($out2 | Out-String).Trim()) -notmatch '"decision"') "adapter emitted a decision on an ALLOW - it would block every stop"

    # 3) stub blocks but prints NO json (stderr only). The verdict must survive, or exit 2's message
    #    would vanish entirely under Copilot.
    Set-Content (Join-Path $sb "dad-guard.ps1") ('$null = [Console]::In.ReadToEnd()' + "`r`n" + '[Console]::Error.Write("no json here")' + "`r`n" + 'exit 2') -Encoding ASCII
    $out3 = $payload | & powershell -NoProfile -ExecutionPolicy Bypass -File $adapter 2>$null
    Assert ($LASTEXITCODE -eq 0) "adapter exited nonzero on a json-less block"
    Assert ((($out3 | Out-String).Trim()) -match '"decision"\s*:\s*"block"') "adapter lost a block that produced no JSON"

    # 4) fail OPEN when dad-guard.ps1 is absent, matching dad-guard's own policy
    Remove-Item (Join-Path $sb "dad-guard.ps1") -Force
    $out4 = $payload | & powershell -NoProfile -ExecutionPolicy Bypass -File $adapter 2>$null
    Assert ($LASTEXITCODE -eq 0) "adapter did not fail open when dad-guard.ps1 was missing"
    Assert ((($out4 | Out-String).Trim()) -notmatch '"decision"') "adapter blocked when dad-guard.ps1 was missing - it must fail open"
  } finally { Remove-Sandbox $sb }
}

Test-Case "uninstall removes the Copilot CLI hook file (sandboxed)" {
  # A dad.json left behind fires on every Copilot tool call and every stop, and fails once the kit
  # folder is gone - the same failure the Claude Code hook teardown above exists to prevent.
  $sb = New-Sandbox
  try {
    $fakeHooks = Join-Path $sb "copilot-hooks-dir"
    New-Item -ItemType Directory -Force $fakeHooks | Out-Null
    Copy-Item (Join-Path $kit "copilot-hooks.json") (Join-Path $fakeHooks "dad.json") -Force
    $fakeClaude = Join-Path $sb ".claude"
    New-Item -ItemType Directory -Force $fakeClaude | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "uninstall.ps1") -ClaudeDir $fakeClaude -CopilotDir $fakeHooks 2>&1 | Out-Null
    Assert (-not (Test-Path (Join-Path $fakeHooks "dad.json"))) "uninstall left the Copilot hook file behind - it would fail on every tool call once the folder is gone"
    # A same-named file that is NOT ours must survive.
    Set-Content (Join-Path $fakeHooks "dad.json") '{"version":1,"hooks":{}}' -Encoding ASCII
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "uninstall.ps1") -ClaudeDir $fakeClaude -CopilotDir $fakeHooks 2>&1 | Out-Null
    Assert (Test-Path (Join-Path $fakeHooks "dad.json")) "uninstall deleted a dad.json that contained no DAD guard reference"
  } finally { Remove-Sandbox $sb }
}

# S25 / C5f: compare EVERY 'MEASURED <date> against GitHub Copilot CLI <v>' stamp with the constant, not
# just the first. Returns problem strings (empty = all good); zero stamps is a problem (never vacuous).
function Get-CopilotStampProblems([string]$Text, [string]$Constant, [string]$Label = "DESIGN.md") {
  $problems = @()
  $ms = [regex]::Matches($Text, 'MEASURED\s+\d{4}-\d{2}-\d{2}\s+against\s+GitHub\s+Copilot\s+CLI\s+([0-9][0-9.]*)')
  if ($ms.Count -eq 0) {
    return @("$Label carries no 'MEASURED <date> against GitHub Copilot CLI <version>' stamp")
  }
  foreach ($m in $ms) {
    $v = $m.Groups[1].Value.TrimEnd('.')
    $line = ([regex]::Matches($Text.Substring(0, $m.Index), "`n")).Count + 1
    if ($v -ne $Constant) { $problems += "${Label}:$line stamped $v != $Constant" }
  }
  return $problems
}

Test-Case "the measured Copilot version cannot drift between DESIGN's C2 and install.ps1 (C2f)" {
  # Contract C2f names install.ps1's $CopilotMeasuredVersion the ONE source of truth for the version C2 was
  # measured against, and requires this assertion so the doc and the code cannot disagree silently. That is
  # the contract applying its own rule to itself: every OTHER silent-drift failure here (hook location,
  # event casing, block semantics) is invisible at runtime, and so is this one - a stale number would keep
  # claiming a contract had been verified against a harness nobody ever tested.
  # C5f extends the check to EVERY Copilot MEASURED stamp in DESIGN (C2 and C5 share the one constant).
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  $m = [regex]::Match($inst, '\$CopilotMeasuredVersion\s*=\s*"([^"]+)"')
  Assert $m.Success "install.ps1 has no `$CopilotMeasuredVersion constant (contract C2f requires one)"
  $constant = $m.Groups[1].Value

  $design = Get-Content (Join-Path $kit "docs\DESIGN.md") -Raw
  $probs = @(Get-CopilotStampProblems $design $constant)
  Assert ($probs.Count -eq 0) ("Copilot MEASURED stamp(s) disagree with install.ps1's `$CopilotMeasuredVersion (C2f/C5f: ONE constant for C2 and C5) - re-measure, then update the constant AND every stamp: " + ($probs -join '; '))

  # dad-doctor must READ the constant, not carry its own copy: two hard-coded numbers is the drift C2f bans.
  $doc = Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw
  Assert ($doc -match 'CopilotMeasuredVersion') "dad-doctor.ps1 does not read install.ps1's `$CopilotMeasuredVersion"
  Assert ($doc -notmatch '"' + [regex]::Escape($constant) + '"') "dad-doctor.ps1 hard-codes the Copilot version instead of reading it from install.ps1"

  # C2f: LOUD at setup, fail-open at runtime. The guards must NOT gain a version self-check.
  foreach ($g in @("dad-guard-copilot.ps1","dad-loopguard.ps1")) {
    $gs = Get-Content (Join-Path $kit $g) -Raw
    Assert ($gs -notmatch '\$CopilotMeasuredVersion') "$g self-checks the harness version at runtime - C2f keeps drift detection at SETUP only, so a guard never blocks on its own uncertainty"
  }
}

Test-Case "S25: the Copilot stamp check covers EVERY MEASURED stamp, not just the first (AC1-AC3)" {
  # In-memory fixtures only (no sandbox): lines joined with "`n" so the reported line numbers are exact.
  $c = "1.0.95"
  $good = @(
    '# Design',
    '### C2: x',
    '- **Status: MEASURED 2026-09-29 against GitHub Copilot CLI 1.0.95 on Windows.**',
    '',
    '### C5: y',
    '  MEASURED 2026-09-30 against GitHub Copilot CLI 1.0.95'
  )
  # AC1: two matching stamps -> no problems.
  $p1 = @(Get-CopilotStampProblems ($good -join "`n") $c)
  Assert ($p1.Count -eq 0) ("AC1: two stamps matching the constant reported problems: " + ($p1 -join '; '))

  # AC2 (C5f worked example): C2 bumped, C5 left behind -> FAIL naming the SECOND stamp's line only.
  $drift = $good.Clone()
  $drift[5] = '  MEASURED 2026-09-30 against GitHub Copilot CLI 1.0.89'
  $p2 = @(Get-CopilotStampProblems ($drift -join "`n") $c)
  Assert (($p2.Count -eq 1) -and ($p2[0] -eq 'DESIGN.md:6 stamped 1.0.89 != 1.0.95')) ("AC2: a stale SECOND stamp must give exactly 'DESIGN.md:6 stamped 1.0.89 != 1.0.95', got: [" + ($p2 -join '; ') + "]")

  # AC3: no stamp at all -> one 'carries no' problem (never a vacuous pass).
  $none = $good.Clone()
  $none[2] = '- **Status: measured on Windows against the Copilot CLI.**'
  $none[5] = '  Verified by hand against the Copilot CLI.'
  $p3 = @(Get-CopilotStampProblems ($none -join "`n") $c)
  Assert (($p3.Count -eq 1) -and ($p3[0] -like '*carries no*')) ("AC3: zero stamps must give exactly one 'carries no' problem, got: [" + ($p3 -join '; ') + "]")

  # A Claude Code MEASURED stamp is not a Copilot stamp -> still the zero-stamps problem.
  $p4 = @(Get-CopilotStampProblems 'MEASURED 2026-09-30 against Claude Code 2.1.285' $c)
  Assert (($p4.Count -eq 1) -and ($p4[0] -like '*carries no*')) ("a Claude Code stamp was counted as a Copilot stamp, got: [" + ($p4 -join '; ') + "]")

  # A stamp ending a sentence captures the trailing period; TrimEnd('.') must drop it.
  $p5 = @(Get-CopilotStampProblems 'Verified: MEASURED 2026-09-30 against GitHub Copilot CLI 1.0.95.' $c)
  Assert ($p5.Count -eq 0) ("a stamp ending a sentence ('... CLI 1.0.95.') must match constant 1.0.95, got: [" + ($p5 -join '; ') + "]")
}

# S34 / AC2: DESIGN must not make a LIVE claim that offline is the default or the thesis (the S28 reconciliation
# reversed it). Quoted text is provenance ("this used to say ...") and is excluded: first *(Reworded ...)* notes
# (they may span lines), then `backtick spans`, then "double-quoted spans". Blanking keeps every newline, so
# line numbers stay exact. Pure text in, finding strings out (empty = clean); no git, no filesystem.
function Get-OfflineDefaultClaims([string]$Text) {
  $blank = [System.Text.RegularExpressions.MatchEvaluator]{ param($m) [regex]::Replace($m.Value, '[^\r\n]', ' ') }
  $t = [regex]::Replace($Text, '\*\(Reworded[\s\S]*?\)\*', $blank)
  $t = [regex]::Replace($t, '`[^`\r\n]*`', $blank)
  $t = [regex]::Replace($t, '"[^"\r\n]*"', $blank)
  $found = @()
  $pats = @(
    'Offline is the DEFAULT',
    'Offline-first[^\r\n]* is the default',
    'fully offline',
    'offline[^\r\n]* is the DEFAULT and the thesis',
    'Cloud models as the DEFAULT'
  )
  foreach ($p in $pats) {
    foreach ($m in [regex]::Matches($t, $p, [System.Text.RegularExpressions.RegexOptions]::IgnoreCase)) {
      $line = ([regex]::Matches($t.Substring(0, $m.Index), "`n")).Count + 1
      $found += "DESIGN.md:$line live claim '$($m.Value)'"
    }
  }
  return $found
}

Test-Case "S34: DESIGN.md makes no LIVE claim that offline is the default or the thesis; quoted provenance notes are excluded (AC2)" {
  # Real file: the old phrases survive only inside the two quoted provenance notes, so zero findings.
  $d = Get-Content (Join-Path $kit "docs\DESIGN.md") -Raw
  $real = @(Get-OfflineDefaultClaims $d)
  Assert ($real.Count -eq 0) ("DESIGN.md makes a live offline-is-the-default claim (S28 reversed it; quote it as provenance or remove it): " + ($real -join '; '))

  # Seeded phrases are assembled from pieces so this file never carries them whole.
  $offDef  = 'Offline is the ' + 'DEFAULT'
  $fullOff = 'fully ' + 'offline'
  $cloudDef = 'Cloud models as the ' + 'DEFAULT'
  $q = '"'; $bt = '`'

  # Seeded LIVE claims: exactly one finding each, naming line 3.
  $live = @(
    @{ n = 'Offline-is-the-default'; t = "# D`n## Goal`n$offDef backend.`n" },
    @{ n = 'fully-offline';          t = "# D`n## Goal`nThe loop runs $fullOff.`n" },
    @{ n = 'Cloud-models-default';   t = "# D`n## Goal`n$cloudDef are out of scope.`n" }
  )
  foreach ($s in $live) {
    $r = @(Get-OfflineDefaultClaims $s.t)
    Assert (($r.Count -eq 1) -and ($r[0] -like 'DESIGN.md:3 live claim *')) ("seeded live claim '$($s.n)' must give exactly 1 finding naming line 3, got: [" + ($r -join '; ') + "]")
  }

  # Seeded provenance notes: zero findings each.
  $notes = @(
    @{ n = 'single-line Reworded note'; t = "# D`n*(Reworded 2026-10-06, Story S28: this used to say the loop runs ${q}$fullOff${q} and that offline is ${q}the DEFAULT and the thesis${q}.)*`n" },
    @{ n = 'Reworded note spanning lines'; t = "# D`n*(Reworded 2026-10-06, Story S28: this used to say the loop runs`n$fullOff and that offline is the DEFAULT and the thesis.)*`n" },
    @{ n = 'backtick span'; t = "# D`nThe old claim was ${bt}$offDef${bt}.`n" },
    @{ n = 'double-quoted span'; t = "# D`n(This bullet used to say ${q}$cloudDef${q} was out of scope.)`n" }
  )
  foreach ($s in $notes) {
    $r = @(Get-OfflineDefaultClaims $s.t)
    Assert ($r.Count -eq 0) ("seeded provenance note '$($s.n)' must give 0 findings, got: [" + ($r -join '; ') + "]")
  }

  # Mixed: a note on line 2 and a live claim on line 4 -> exactly 1 finding, naming line 4.
  $mixed = "# D`n*(Reworded 2026-10-06, Story S28: this used to say ${q}$fullOff${q}.)*`n`n$offDef backend.`n"
  $rm = @(Get-OfflineDefaultClaims $mixed)
  Assert (($rm.Count -eq 1) -and ($rm[0] -like 'DESIGN.md:4 live claim *')) ("mixed seed must give exactly 1 finding naming line 4, got: [" + ($rm -join '; ') + "]")
}

# S48 / AC5 + AC6 (T48.3): SIBLING cases of the S34 case above. They widen WHICH FILES are held; the helper
# Get-OfflineDefaultClaims and its patterns are used exactly as they are (S35-S37 are open work on them).
#
# Get-ModeStatementProblems holds SECURITY.md's per-mode section. Pure: text + three key lists in, problem
# strings out (empty = clean); no filesystem. A STATEMENT is a top-level list item whose line starts
# `- **<Name>` (Cloud, Hybrid, Local, Every mode) plus the lines after it, up to the next line that is blank
# or starts with `- ` or `#`. An env key is a backticked ALL_CAPS_WITH_UNDERSCORE token (`KEY` or `KEY=value`).
#   $TemplateKeys = the env keys of the root settings.json (the install template)
#   $RemovedKeys  = the keys install.ps1 removes from that template for Cloud and Hybrid
#   $CodeKeys     = every such token the installer and the MCP server name (keys the kit reads or writes)
#   $EveryModeMustName = tools and pre-approved commands that can reach the network; the Every mode statement
#                   must name each one as a backticked token (`git` or `git push` both count)
function Get-ModeStatementProblems([string]$Text, [string[]]$TemplateKeys, [string[]]$RemovedKeys, [string[]]$CodeKeys, [string[]]$EveryModeMustName) {
  $problems = @()
  $lines = @($Text -split "\r?\n")
  $keyRx = '`([A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+)(?:=[^`]*)?`'
  $keysIn = { param([string]$s) @([regex]::Matches($s, $keyRx) | ForEach-Object { $_.Groups[1].Value } | Select-Object -Unique) }

  $start = @{}; $body = @{}; $owner = @{}
  foreach ($n in @('Cloud', 'Hybrid', 'Local', 'Every mode')) {
    $hits = @()
    for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -cmatch ('^- \*\*' + [regex]::Escape($n) + '\b')) { $hits += $i } }
    if ($hits.Count -ne 1) { $problems += "expected exactly one statement starting '- **$n', found $($hits.Count)"; continue }
    $j = $hits[0] + 1
    while (($j -lt $lines.Count) -and ($lines[$j].Trim() -ne '') -and ($lines[$j] -notmatch '^(- |#)')) { $j++ }
    $start[$n] = $hits[0]
    $body[$n] = ($lines[$hits[0]..($j - 1)] -join "`n")
    for ($k = $hits[0]; $k -lt $j; $k++) { $owner[$k] = $n }
  }
  if ($start.ContainsKey('Cloud') -and $start.ContainsKey('Hybrid') -and $start.ContainsKey('Local')) {
    if (-not (($start['Cloud'] -lt $start['Hybrid']) -and ($start['Hybrid'] -lt $start['Local']))) {
      $problems += "the mode statements must come in the order Cloud, Hybrid, Local (Cloud is the default)"
    }
  }

  # Each statement names where things go in that mode.
  $must = @(
    @{ n = 'Cloud';      rx = 'Anthropic';        what = 'Anthropic (where the agent loop sends prompts, code and tool results)' },
    @{ n = 'Hybrid';     rx = 'Anthropic';        what = 'Anthropic (Hybrid runs the cloud agent loop)' },
    @{ n = 'Hybrid';     rx = 'local_generate';   what = 'local_generate (the one thing Hybrid adds)' },
    @{ n = 'Local';      rx = 'localhost:11434';  what = 'localhost:11434 (where the Local loop talks to Ollama)' },
    @{ n = 'Every mode'; rx = 'web_search';       what = 'web_search (reaches the internet in every mode)' },
    @{ n = 'Every mode'; rx = 'ingest_url';       what = 'ingest_url (reaches the internet in every mode)' }
  )
  foreach ($m in $must) {
    if ($body.ContainsKey($m.n) -and ($body[$m.n] -notmatch $m.rx)) { $problems += "the '$($m.n)' statement does not name $($m.what)" }
  }

  # No offline claim, and no nothing-leaves claim, outside the Local statement. The offline phrases are
  # assembled from pieces, as in the S34 case.
  $off = 'off' + 'line'
  $offRx = "(?i)runs $off|$off development harness|fully $off|works $off|$off-capable|no code leaves|nothing (is sent|leaves)|never leaves (your|this) machine"
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if (($lines[$i] -match $offRx) -and ($owner[$i] -ne 'Local')) {
      $problems += "line $($i + 1) makes an offline claim (or a nothing-leaves claim) outside the Local statement: '$($Matches[0])'"
    }
  }

  # The Every mode statement names every tool and pre-approved command that can reach the network.
  if ($body.ContainsKey('Every mode')) {
    foreach ($t in $EveryModeMustName) {
      if ($body['Every mode'] -notmatch ('`' + [regex]::Escape($t) + '(?![A-Za-z0-9_-])')) {
        $problems += "the 'Every mode' statement does not name ``$t`` (a tool or a pre-approved command that can reach the network)"
      }
    }
  }

  # Env keys: only real ones, and each said of the right mode.
  foreach ($k in (& $keysIn $Text)) {
    if (($TemplateKeys -notcontains $k) -and ($CodeKeys -notcontains $k)) {
      $problems += "names env key $k, which is neither in the root settings.json nor named by install.ps1 or the MCP server"
    }
  }
  if ($body.ContainsKey('Every mode')) {
    # A key the installer removes for Cloud and Hybrid is not true of every mode. (A key that is not a
    # settings key at all - a server option such as the audio-transcription one - is held by the check above.)
    foreach ($k in (& $keysIn ($body['Every mode']))) {
      if ($RemovedKeys -contains $k) { $problems += "the 'Every mode' statement names $k, which install.ps1 removes for Cloud and Hybrid" }
    }
  }
  if ($body.ContainsKey('Local')) {
    foreach ($k in (& $keysIn ($body['Local']))) {
      if ($TemplateKeys -notcontains $k) { $problems += "the 'Local' statement names $k, which the root settings.json (written as it stands for Local) does not carry" }
    }
  }
  if ($body.ContainsKey('Cloud')) {
    $named = @((& $keysIn ($body['Cloud'])) | Where-Object { $RemovedKeys -contains $_ })
    if (($named.Count -gt 0) -and ($named.Count -ne $RemovedKeys.Count)) {
      $problems += "the 'Cloud' statement names $($named.Count) of the $($RemovedKeys.Count) keys install.ps1 removes for Cloud ($($RemovedKeys -join ', ')) - name all of them or none"
    }
  }
  return $problems
}

Test-Case "S48 AC5: SECURITY.md states what leaves the machine for Cloud, Hybrid and Local, and makes no unqualified offline claim" {
  # The three key lists come from the code, so the document is held to what the installer does.
  $tpl = Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json
  $templateKeys = @($tpl.env.PSObject.Properties | ForEach-Object { $_.Name })
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  # The removal list is the foreach whose body removes each key from the parsed template's env (step 7).
  $rm = [regex]::Match($inst, 'foreach \(\$k in @\(([^)]*)\)\) \{\s*if \(\$s\.env\.PSObject\.Properties\.Name -contains \$k\) \{ \$s\.env\.PSObject\.Properties\.Remove\(\$k\)')
  $removedKeys = @([regex]::Matches($rm.Groups[1].Value, '"([A-Z_]+)"') | ForEach-Object { $_.Groups[1].Value })
  Assert ($removedKeys.Count -gt 0) "could not read the list of env keys install.ps1 removes for Cloud (the foreach in step 7 that calls `$s.env.PSObject.Properties.Remove) - the installer changed shape; update this case"
  foreach ($k in $removedKeys) { Assert ($templateKeys -contains $k) "install.ps1 removes $k for Cloud, but the root settings.json does not carry it" }
  $code = $inst + "`n" + (Get-Content (Join-Path $kit "local-tools\Rag.cs") -Raw)
  $codeKeys = @([regex]::Matches($code, '\b[A-Z][A-Z0-9]*(?:_[A-Z0-9]+)+\b') | ForEach-Object { $_.Value } | Select-Object -Unique)

  # What the Every mode statement must name: transcribe_audio (its first run downloads packages and a model),
  # and each network-capable command the template's allow-list pre-approves as Bash(<name>:*). The list is
  # read from settings.json, so when the allow-list changes the document has to follow.
  $mustName = @('transcribe_audio')
  foreach ($a in @($tpl.permissions.allow)) {
    if ("$a" -match '^Bash\((git|npm|powershell|pwsh|python):\*\)$') { $mustName += $Matches[1] }
  }

  $sec = Get-Content (Join-Path $kit "SECURITY.md") -Raw
  # The owner's decision of 2026-11-24: the allow-list stays broad, and the document SAYS it is broad and
  # why. A reader must not have to infer it from a list of command names, so the sentence is held here.
  Assert ($sec -match '(?i)permissive on purpose') "SECURITY.md no longer says the pre-approved command list is permissive on purpose - the list in settings.json is broad by the owner's decision, and the document has to say so and why"
  $real = @(Get-ModeStatementProblems $sec $templateKeys $removedKeys $codeKeys $mustName)
  Assert ($real.Count -eq 0) ("SECURITY.md: " + ($real -join '; '))

  # Seeds. Fixed key lists, so the seeds do not move when the template does.
  $tk = @('ANTHROPIC_BASE_URL', 'ANTHROPIC_AUTH_TOKEN', 'DISABLE_TELEMETRY')
  $rk = @('ANTHROPIC_BASE_URL', 'ANTHROPIC_AUTH_TOKEN')
  $ck = @('LOCALTOOLS_HYBRID')
  $bt = '`'
  $runsOff = 'runs ' + 'offline'
  $good = "# S`n`n- **Cloud** (default). The loop talks to Anthropic.`n- **Hybrid.** Anthropic, plus ${bt}local_generate${bt}`n  on this machine (${bt}LOCALTOOLS_HYBRID=1${bt}).`n- **Local.** The loop talks to localhost:11434`n  and $runsOff.`n- **Every mode.** ${bt}web_search${bt} and ${bt}ingest_url${bt} reach the internet; ${bt}DISABLE_TELEMETRY${bt} is set.`n`n## Next`n"
  $r = @(Get-ModeStatementProblems $good $tk $rk $ck)
  Assert ($r.Count -eq 0) ("seeded good text (offline wording on a continuation line of the Local statement) must give 0 problems, got: [" + ($r -join '; ') + "]")

  # The document as it stood before T48.3: no mode statements, two offline claims.
  $old = "# S`n`nDrDad is a local, off" + "line development harness.`n`n- **It $runsOff.** No code leaves your machine.`n"
  $r = @(Get-ModeStatementProblems $old $tk $rk $ck)
  Assert (@($r | Where-Object { $_ -like "expected exactly one statement starting*" }).Count -eq 4) ("seeded old text must report all four statements missing, got: [" + ($r -join '; ') + "]")
  Assert (@($r | Where-Object { $_ -like "line 3 makes an offline claim*" }).Count -eq 1) ("seeded old text must report the offline claim on line 3, got: [" + ($r -join '; ') + "]")
  Assert (@($r | Where-Object { $_ -like "line 5 makes an offline claim*" }).Count -eq 1) ("seeded old text must report the offline claim on line 5, got: [" + ($r -join '; ') + "]")

  $bad = @(
    @{ n = 'offline claim inside the Cloud statement'; like = 'line 3 makes an offline claim*';
       t = $good.Replace('The loop talks to Anthropic.', "The loop talks to Anthropic and $runsOff.") },
    @{ n = 'offline claim after the Local statement ended'; like = 'line 11 makes an offline claim*';
       t = ($good + "It $runsOff.`n") },
    @{ n = 'two Local statements'; like = "expected exactly one statement starting '- [*][*]Local', found 2";
       t = ($good.Replace("`n  and $runsOff.", '') + "- **Local** again: localhost:11434`n") },
    @{ n = 'Hybrid before Cloud'; like = 'the mode statements must come in the order*';
       t = "- **Hybrid.** Anthropic, local_generate`n- **Cloud.** Anthropic`n- **Local.** localhost:11434`n- **Every mode.** web_search, ingest_url`n" },
    @{ n = 'Cloud statement without a destination'; like = "the 'Cloud' statement does not name Anthropic*";
       t = $good.Replace('The loop talks to Anthropic.', 'The loop runs in the cloud.') },
    @{ n = 'Every mode names a key the installer removes'; like = "the 'Every mode' statement names ANTHROPIC_BASE_URL, which install.ps1 removes*";
       t = $good.Replace("${bt}DISABLE_TELEMETRY${bt} is set", "${bt}ANTHROPIC_BASE_URL${bt} is set") },
    @{ n = 'a key nothing carries'; like = 'names env key DISABLE_EVERYTHING_ELSE,*';
       t = $good.Replace('The loop talks to Anthropic.', "The loop talks to Anthropic; ${bt}DISABLE_EVERYTHING_ELSE${bt} is set.") },
    @{ n = 'Local names a key the template does not carry'; like = "the 'Local' statement names LOCALTOOLS_HYBRID,*";
       t = $good.Replace('The loop talks to localhost:11434', "The loop (${bt}LOCALTOOLS_HYBRID${bt}) talks to localhost:11434") },
    @{ n = 'Cloud names one of the two removed keys'; like = "the 'Cloud' statement names 1 of the 2 keys*";
       t = $good.Replace('The loop talks to Anthropic.', "The loop talks to Anthropic; ${bt}ANTHROPIC_BASE_URL${bt} is removed.") },
    @{ n = 'nothing-leaves claim inside the Cloud statement'; like = "line 3 makes an offline claim*'No code leaves'";
       t = $good.Replace('The loop talks to Anthropic.', 'The loop talks to Anthropic. No code leaves your machine.') },
    @{ n = 'nothing-is-sent claim inside the Hybrid statement'; like = "line 5 makes an offline claim*'nothing is sent'";
       t = $good.Replace("(${bt}LOCALTOOLS_HYBRID=1${bt}).", "(${bt}LOCALTOOLS_HYBRID=1${bt}). Otherwise nothing is sent off this machine.") },
    @{ n = 'offline-capable outside any statement'; like = 'line 11 makes an offline claim*';
       t = ($good + "Cloud is private and off" + "line-capable.`n") }
  )
  foreach ($s in $bad) {
    $r = @(Get-ModeStatementProblems $s.t $tk $rk $ck)
    Assert (($r.Count -eq 1) -and ($r[0] -like $s.like)) ("seed '$($s.n)' must give exactly 1 problem like '$($s.like)', got: [" + ($r -join '; ') + "]")
  }

  # Every mode must name what it is told to: missing names are one problem each; `git push` counts for git.
  $need = @('transcribe_audio', 'git')
  $r = @(Get-ModeStatementProblems $good $tk $rk $ck $need)
  Assert (($r.Count -eq 2) -and (@($r | Where-Object { $_ -like "the 'Every mode' statement does not name*" }).Count -eq 2)) ("seed: an Every mode statement naming neither transcribe_audio nor git must give 2 problems, got: [" + ($r -join '; ') + "]")
  $named = $good.Replace("${bt}web_search${bt} and", "${bt}transcribe_audio${bt}, ${bt}git push${bt}, ${bt}web_search${bt} and")
  $r = @(Get-ModeStatementProblems $named $tk $rk $ck $need)
  Assert ($r.Count -eq 0) ("seed: an Every mode statement naming both must give 0 problems, got: [" + ($r -join '; ') + "]")
  $r = @(Get-ModeStatementProblems ($named.Replace("${bt}git push${bt}", "${bt}github${bt}")) $tk $rk $ck $need)
  Assert (($r.Count -eq 1) -and ($r[0] -like "*does not name ?git? *")) ("seed: a longer token (github) must not count as naming git, got: [" + ($r -join '; ') + "]")
}

# A PASSAGE, for the two checks below, is a paragraph (a run of non-blank lines, joined with spaces) together
# with its nearest heading above (a line starting with 1-6 '#' and a space, outside a code fence). Pure: text
# in, one object per paragraph out (Line = its first line number, Text, Heading).
function Get-DocParagraphs([string]$Text) {
  $out = @(); $lines = @($Text -split "\r?\n"); $heading = ''; $fence = $false; $i = 0
  while ($i -lt $lines.Count) {
    if ($lines[$i].Trim() -eq '') { $i++; continue }
    $j = $i; $h = $heading
    while (($j -lt $lines.Count) -and ($lines[$j].Trim() -ne '')) {
      if ($lines[$j] -match '^\s*```') { $fence = -not $fence }
      elseif ((-not $fence) -and ($lines[$j] -match '^#{1,6} ')) { $heading = $lines[$j]; $h = $heading }
      $j++
    }
    $out += [pscustomobject]@{ Line = $i + 1; Text = ($lines[$i..($j - 1)] -join ' '); Heading = $h }
    $i = $j
  }
  return $out
}

# Promises that hold for a Local install only (Cloud, the default, needs an Anthropic login and a connection in
# every session). Each is allowed only in a passage that names Local - the mode name, capital L, in the
# paragraph or in its nearest heading. Pure: text in, problem strings out (empty = clean).
function Get-LocalOnlyPromiseProblems([string]$Text) {
  $problems = @()
  foreach ($p in @(Get-DocParagraphs $Text)) {
    if (($p.Text -cmatch '\bLocal\b') -or ($p.Heading -cmatch '\bLocal\b')) { continue }
    foreach ($m in [regex]::Matches($p.Text, '(?i)no anthropic (account|login)|no api key|no internet after|unplug the internet')) {
      $problems += "the paragraph at line $($p.Line) says '$($m.Value)' and neither it nor its heading names Local"
    }
  }
  return $problems
}

# The four switches in the install template's env are installed in EVERY mode (install.ps1 step 7 never touches
# them), and what they switch off is Claude Code's behavior. So a document (a) names every one of them - this
# is what keeps the check from passing on a document that says nothing, (b) names them only in a passage that
# says 'every mode', and (c) never says in plain words that telemetry, error reporting or the auto-updater is
# disabled. Backtick spans are blanked for (c), so a key name is not read as prose. Pure.
function Get-SwitchClaimProblems([string]$Text, [string[]]$SwitchKeys) {
  $problems = @()
  foreach ($k in $SwitchKeys) {
    if ($Text -cnotmatch ('\b' + [regex]::Escape($k) + '\b')) { $problems += "does not name the switch $k (the install template carries it in every mode)" }
  }
  foreach ($p in @(Get-DocParagraphs $Text)) {
    $named = @($SwitchKeys | Where-Object { $p.Text -cmatch ('\b' + [regex]::Escape($_) + '\b') })
    if (($named.Count -gt 0) -and ($p.Text -notmatch '(?i)every\s+mode')) {
      $problems += "the paragraph at line $($p.Line) names $($named -join ', ') and does not say 'every mode' - the switches are not a property of one mode"
    }
    $plain = [regex]::Replace($p.Text, '`[^`]*`', ' ')
    # Either order: '<thing> ... is disabled' or 'disables / turns off ... <thing>', within one sentence.
    $m = [regex]::Match($plain, '(?i)\b(telemetry|error reporting|auto-?updater)\b[^.]*\b(disabled|turned off|switched off)\b|\b(disable[sd]?|turn(s|ed)? off|switch(es|ed)? off)\b[^.]*\b(telemetry|error reporting|auto-?updater)\b')
    if ($m.Success) {
      $problems += "the paragraph at line $($p.Line) says what the switches do ('$($m.Value)') - the kit SETS them; what they switch off is Claude Code's behavior"
    }
  }
  return $problems
}

Test-Case "S48 AC5: SECURITY.md, CHEATSHEET.md and docs/GUIDE.md carry no live offline-is-the-default claim (the S34 helper, unchanged), and GUIDE makes no Local-only promise outside a passage that names Local" {
  # Same helper and patterns as the S34 case; only the files differ. The helper labels every finding
  # 'DESIGN.md:<line>', so the label is swapped for the real file name before it is reported.
  $all = @()
  foreach ($f in @("SECURITY.md", "CHEATSHEET.md", "docs\GUIDE.md")) {
    $p = Join-Path $kit $f
    Assert (Test-Path $p) "$f is missing"
    $all += @(Get-OfflineDefaultClaims (Get-Content $p -Raw) | ForEach-Object { $_ -replace '^DESIGN\.md:', ($f + ':') })
  }
  Assert ($all.Count -eq 0) ("a kit document makes a live offline-is-the-default claim (Cloud is the default; say which mode the sentence is about): " + ($all -join '; '))

  # The helper's five patterns do not match GUIDE's old opening lines, so GUIDE gets one direct assertion.
  $g = @(Get-LocalOnlyPromiseProblems (Get-Content (Join-Path $kit "docs\GUIDE.md") -Raw))
  Assert ($g.Count -eq 0) ("docs/GUIDE.md makes a Local-only promise without saying it is about Local (Cloud is the default): " + ($g -join '; '))

  # Seeds. The phrases are assembled from pieces so this file never carries a seeded sentence whole.
  $noAcct = 'No Anthropic ' + 'account'; $unplug = 'Unplug the ' + 'internet'
  $r = @(Get-LocalOnlyPromiseProblems "# G`n`nDriven by your local models.`n$noAcct, no API`nkey.`n")
  Assert (($r.Count -eq 2) -and ($r[0] -like 'the paragraph at line 3 says*')) ("seed: two promises in a paragraph that says only lowercase 'local' (one wrapped across a line break) must give 2 problems at line 3, got: [" + ($r -join '; ') + "]")
  $r = @(Get-LocalOnlyPromiseProblems "# G`n`nIn Local mode: $noAcct.`n`n## A Local install`n`n$unplug after step 2.`n")
  Assert ($r.Count -eq 0) ("seed: a promise in a paragraph that names Local, and one under a heading that names Local, must give 0 problems, got: [" + ($r -join '; ') + "]")
  $r = @(Get-LocalOnlyPromiseProblems "## Local`n`nFine.`n`n## Install`n`n$unplug after step 2.`n")
  Assert (($r.Count -eq 1) -and ($r[0] -like 'the paragraph at line 7 says*')) ("seed: only the NEAREST heading counts - a promise under a later heading must give 1 problem at line 7, got: [" + ($r -join '; ') + "]")
  $r = @(Get-LocalOnlyPromiseProblems ("# G`n`nNo Anthropic " + "login is needed.`n"))
  Assert (($r.Count -eq 1) -and ($r[0] -like 'the paragraph at line 3 says*')) ("seed: 'no Anthropic login' is a Local-only promise too and must give 1 problem at line 3, got: [" + ($r -join '; ') + "]")
}

Test-Case "S48 AC5: README and SECURITY name the four settings switches only in a passage that says every mode, and never call telemetry disabled" {
  $tpl = Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json
  $switches = @($tpl.env.PSObject.Properties | ForEach-Object { $_.Name } | Where-Object { $_ -match '^(CLAUDE_CODE_)?DISABLE_' })
  Assert ($switches.Count -gt 0) "the root settings.json carries no DISABLE_* / CLAUDE_CODE_DISABLE_* env key - the template changed; update this case and the documents"
  foreach ($f in @("README.md", "SECURITY.md")) {
    $r = @(Get-SwitchClaimProblems (Get-Content (Join-Path $kit $f) -Raw) $switches)
    Assert ($r.Count -eq 0) ("${f}: " + ($r -join '; '))
  }

  # Seeds.
  $sk = @('DISABLE_TELEMETRY', 'DISABLE_AUTOUPDATER'); $bt = '`'
  $tel = 'Telemetry and the auto-updater are ' + 'disabled'
  $good = "# R`n`n**Local:** a resilience mode. As in every`nmode, the settings carry ${bt}DISABLE_TELEMETRY${bt} and ${bt}DISABLE_AUTOUPDATER${bt}; the kit sets them.`n"
  $r = @(Get-SwitchClaimProblems $good $sk)
  Assert ($r.Count -eq 0) ("seed: both switches named in a passage that says 'every mode' (wrapped across a line break) must give 0 problems, got: [" + ($r -join '; ') + "]")
  $r = @(Get-SwitchClaimProblems "# R`n`n**Local:** a resilience mode. $tel.`n" $sk)
  Assert (($r.Count -eq 3) -and (@($r | Where-Object { $_ -like 'the paragraph at line 3 says what the switches do*' }).Count -eq 1)) ("seed: the sentence as README had it before T48.3 must give 3 problems (two switches unnamed, one plain-words claim at line 3), got: [" + ($r -join '; ') + "]")
  $r = @(Get-SwitchClaimProblems ($good.Replace("As in every`nmode, the", 'The')) $sk)
  Assert (($r.Count -eq 1) -and ($r[0] -like 'the paragraph at line 3 names DISABLE_TELEMETRY, DISABLE_AUTOUPDATER and does not say*')) ("seed: switches named under Local with no 'every mode' must give 1 problem at line 3, got: [" + ($r -join '; ') + "]")
  $r = @(Get-SwitchClaimProblems ($good + "`n$tel in every mode.`n") $sk)
  Assert (($r.Count -eq 1) -and ($r[0] -like 'the paragraph at line 6 says what the switches do*')) ("seed: a plain-words claim is a problem even where 'every mode' is said, got: [" + ($r -join '; ') + "]")
  foreach ($rev in @('The kit disables tele' + 'metry.', 'The kit turns off tele' + 'metry in every mode.')) {
    $r = @(Get-SwitchClaimProblems ($good + "`n$rev`n") $sk)
    Assert (($r.Count -eq 1) -and ($r[0] -like 'the paragraph at line 6 says what the switches do*')) ("seed: the reverse order ('$rev') must give 1 problem at line 6, got: [" + ($r -join '; ') + "]")
  }
}

Test-Case "S48 AC6: README and GUIDE say the root settings.json is the Local-shaped install template while it carries an Ollama base URL" {
  # The root settings.json is Local-shaped because it is the installer's TEMPLATE (install.ps1 step 7 edits the
  # parsed object for Cloud and Hybrid). While it carries the Ollama base URL, both documents must say so:
  # the words 'Local-shaped install template' within 200 characters after 'settings.json'.
  $missing = {
    param([string]$BaseUrl, [string]$DocText)
    if ($BaseUrl -notmatch 'localhost:11434') { return $false }   # template no longer Local-shaped: nothing to say
    return ($DocText -notmatch '(?i)settings\.json[\s\S]{0,200}?Local-shaped\s+install\s+template')
  }
  $s = Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json
  $url = [string]$s.env.ANTHROPIC_BASE_URL
  foreach ($f in @("README.md", "docs\GUIDE.md")) {
    $t = Get-Content (Join-Path $kit $f) -Raw
    Assert (-not (& $missing $url $t)) "$f does not say the root settings.json is the 'Local-shaped install template' (within 200 characters after 'settings.json'), and the file still carries ANTHROPIC_BASE_URL=$url - a reader takes it for the installed config"
  }

  # Seeds: the sentence is required only while the base URL is Ollama's.
  $with = "The ``settings.json`` in this repository is the Local-shaped install`ntemplate."
  $far  = "The ``settings.json`` file. " + ('x' * 220) + " Local-shaped install template."
  Assert (-not (& $missing 'http://localhost:11434' $with)) "seed: the sentence (wrapped across a line break) must satisfy the check"
  Assert (& $missing 'http://localhost:11434' 'settings.json redirects Claude Code to Ollama.') "seed: a document without the sentence must fail while the base URL is Ollama's"
  Assert (& $missing 'http://localhost:11434' $far) "seed: the words more than 200 characters after 'settings.json' must not count"
  Assert (-not (& $missing '' 'settings.json holds the installed config.')) "seed: with no Ollama base URL in the template the sentence is not required"
}

# A recommendation of /proto for a small job is ONE paragraph (Get-DocParagraphs: a run of non-blank lines; at
# most 12 of them) that names /proto, says 'small job(s)', names at least two of the three things /proto gives
# up (locked, task map, grade) and names /design, the mode to switch to. Pure: text in, the first line number
# of every paragraph that qualifies out (empty = the document does not make the recommendation).
function Get-ProtoRecommendationLines([string]$Text) {
  $hits = @(); $lines = @($Text -split "\r?\n")
  foreach ($p in @(Get-DocParagraphs $Text)) {
    $n = 0
    while ((($p.Line - 1 + $n) -lt $lines.Count) -and ($lines[$p.Line - 1 + $n].Trim() -ne '')) { $n++ }
    if ($n -gt 12) { continue }
    if ($p.Text -cnotmatch '(?<!\w)/proto\b') { continue }
    if ($p.Text -notmatch '(?i)\bsmall\s+jobs?\b') { continue }
    $given = @('\blocked\b', '\btask\s+map\b', '\bgrade\b' | Where-Object { $p.Text -match ('(?i)' + $_) })
    if ($given.Count -lt 2) { continue }
    if ($p.Text -cnotmatch '(?<!\w)/design\b') { continue }
    # the switch has to be SAID: a modes list that merely names /proto, /design, LOCKED and grade is not a
    # recommendation (GUIDE's own list would have qualified with the two words 'small job' added to it)
    if ($p.Text -notmatch '(?i)\bswitch\b[^.]{0,60}/design\b') { continue }
    $hits += $p.Line
  }
  return $hits
}

Test-Case "S49 AC1: README and GUIDE recommend /proto for small jobs, say what it gives up and when to switch to /design" {
  foreach ($f in @("README.md", "docs\GUIDE.md")) {
    $r = @(Get-ProtoRecommendationLines (Get-Content (Join-Path $kit $f) -Raw))
    Assert ($r.Count -gt 0) "$f has no paragraph (at most 12 lines) that names /proto, says 'small job', names at least two of locked / task map / grade (what it gives up) and names /design (when to switch) - a reader with a small job is not pointed at /proto"
  }

  # Seeds. 'small job' and 'task map' are wrapped across a line break in the good text on purpose.
  $use  = @('For a small', 'job - a script, a spike - use `/proto`: each decision is written, dated, into the DRAFT design doc.')
  $cost = 'It gives up the locked contract, the task', 'map and the per-unit grade.'
  $sw   = 'Switch to `/design` when the job grows past one sitting.'
  $doc  = { param([string[]]$Body) (@('# R', '') + $Body + @('')) -join "`n" }
  $r = @(Get-ProtoRecommendationLines (& $doc ($use + $cost + $sw)))
  Assert (($r.Count -eq 1) -and ($r[0] -eq 3)) ("seed: the whole recommendation in one paragraph must qualify at line 3, got: [" + ($r -join '; ') + "]")
  $r = @(Get-ProtoRecommendationLines (& $doc ($use + $cost)))
  Assert ($r.Count -eq 0) ("seed: /proto and 'small job' with no switch condition (no /design) must not qualify, got: [" + ($r -join '; ') + "]")
  $r = @(Get-ProtoRecommendationLines (& $doc ($use + 'It gives up the locked contract.' + $sw)))
  Assert ($r.Count -eq 0) ("seed: naming only one of locked / task map / grade must not qualify, got: [" + ($r -join '; ') + "]")
  $r = @(Get-ProtoRecommendationLines (& $doc ($use + $cost + '' + $sw)))
  Assert ($r.Count -eq 0) ("seed: the switch condition in the NEXT paragraph must not qualify, got: [" + ($r -join '; ') + "]")
  $r = @(Get-ProtoRecommendationLines (& $doc ($use + $cost + $sw + @(1..8 | ForEach-Object { "filler line $_" }))))
  Assert ($r.Count -eq 0) ("seed: a 13-line paragraph is not a short passage and must not qualify, got: [" + ($r -join '; ') + "]")
  $r = @(Get-ProtoRecommendationLines (& $doc (@('For a small job see docs/proto and docs/design: locked, task map, grade.'))))
  Assert ($r.Count -eq 0) ("seed: a path that merely ends in /proto or /design is not the command and must not qualify, got: [" + ($r -join '; ') + "]")
}

Test-Case "T46.18: README or GUIDE names every command and gate that releases 0.60.0 and 0.61.0 added" {
  # The cheatsheet got its rows with the releases; the README and the guide did not, so a reader of either
  # could not find 11 of these 13 names (audit of 2026-11-10, finding 3). Literal, case-sensitive matches on
  # purpose: a name is what a reader searches for. Whitespace is collapsed first, so a name wrapped across
  # a line break still counts.
  $names = @(
    'dad source-tier',
    'dad archive-tasks',
    'dad doctor -PrunePermissions',
    'dad doc-stats -HumanGates',
    'dad grade-trends -RecordRetro',
    'dad-status-guard',
    'Fast test:',
    'source-stats -LockCheck',
    '[e2e]',
    '[human]',
    'Human-gate WIP limit',
    'grades\<story>_EVIDENCE.md',
    '`tiered` column'
  )
  $missingIn = {
    param([string]$Text)
    $flat = $Text -replace '\s+', ' '
    @($names | Where-Object { -not $flat.Contains($_) })
  }
  $docsText = (Get-Content (Join-Path $kit "README.md") -Raw -Encoding UTF8) + "`n" + (Get-Content (Join-Path $kit "docs\GUIDE.md") -Raw -Encoding UTF8)
  $missing = @(& $missingIn $docsText)
  Assert ($missing.Count -eq 0) ("neither README.md nor docs/GUIDE.md names: " + ($missing -join ' | ') + " - each needs one sentence on what it does, next to the commands or rules it belongs with")

  # Seeds: the check must name what is absent, and must not take a similar word for the name.
  $seed = ($names -join "`n")
  $m = @(& $missingIn $seed)
  Assert ($m.Count -eq 0) ("seed: a text holding all 13 names must pass, got: [" + ($m -join ' | ') + "]")
  $m = @(& $missingIn ($seed.Replace('dad archive-tasks', 'the archive')))
  Assert (($m.Count -eq 1) -and ($m[0] -eq 'dad archive-tasks')) ("seed: a text without 'dad archive-tasks' must report exactly that name, got: [" + ($m -join ' | ') + "]")
  $m = @(& $missingIn ($seed.Replace('`tiered` column', 'were the sources tiered?')))
  Assert (($m.Count -eq 1) -and ($m[0] -eq '`tiered` column')) ("seed: the word 'tiered' in a sentence is not the column and must be reported missing, got: [" + ($m -join ' | ') + "]")
  $m = @(& $missingIn ($seed.Replace('dad doctor -PrunePermissions', "dad doctor`n  -PrunePermissions")))
  Assert ($m.Count -eq 0) ("seed: a name wrapped across a line break must still count, got: [" + ($m -join ' | ') + "]")

  # qa: 'Fast test:' was in the guide BEFORE this task - in the proto-check.ps1 row, which says what
  # proto-check does with that line, not that close-unit runs it on a task close. So the check above stays
  # green with the new sentence deleted. Hold the name where its rule lives: the close-unit.ps1 row of the
  # Files table. (The other name already present, 'Human-gate WIP limit', was described where it stood.)
  $fastInCloseRow = {
    param([string[]]$Lines)
    @($Lines | Where-Object { ($_ -match '^\|\s*`close-unit\.ps1`') -and $_.Contains('Fast test:') }).Count
  }
  $guideLines = @(Get-Content (Join-Path $kit "docs\GUIDE.md") -Encoding UTF8)
  $c = & $fastInCloseRow $guideLines
  Assert ($c -eq 1) ("docs/GUIDE.md: the close-unit.ps1 row of the Files table must name 'Fast test:' (found in $c such row(s)) - close-unit is what runs that line on a task close, and the proto-check.ps1 row alone does not say so")
  $c = & $fastInCloseRow @('| `close-unit.ps1` | ticks the task. |', '| `proto-check.ps1` / `.cmd` | runs `Build:`, then `Fast test:` when the file has that line. |')
  Assert ($c -eq 0) "seed: 'Fast test:' in the proto-check.ps1 row only must not count as the close-unit.ps1 row naming it, got $c"
}

Test-Case "dad-doctor's Copilot harness section renders without erroring" {
  # The R37 section was previously covered only by the parse check and C2f's static assertions - nothing
  # ever RAN it. Guarded so it never becomes environment-dependent (the trap the corpus shell-door case
  # fell into): the section is designed to stay silent unless this machine actually uses the harness, so
  # only assert it renders when the harness is present. Read-only - dad-doctor inspects, it never mutates.
  $hookFile = Join-Path $env:USERPROFILE ".copilot\hooks\dad.json"
  $haveCopilot = [bool](Get-Command copilot -ErrorAction SilentlyContinue)
  if (-not ((Test-Path $hookFile) -or $haveCopilot)) { return }   # harness not on this box - nothing to assert

  $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") 2>&1 | Out-String)
  Assert ($out -match 'copilot cli harness') "dad-doctor did not render the R37 section on a machine that has the harness"
  Assert ($out -notmatch 'Exception|CommandNotFoundException|cannot be found on this object') "dad-doctor's R37 section threw:`n$out"
  # It must report on the hooks either way, and must never claim a version match without a version.
  Assert ($out -match 'copilot hooks') "dad-doctor's R37 section did not report hook state"
  if ($out -match 'copilot version\s+matches the measured contract \(([0-9][0-9.]*)\)') {
    $claimed = $Matches[1]
    $instSrc = Get-Content (Join-Path $kit "install.ps1") -Raw
    $constant = [regex]::Match($instSrc, '\$CopilotMeasuredVersion\s*=\s*"([^"]+)"').Groups[1].Value
    Assert ($claimed -eq $constant) "dad-doctor reported a match against '$claimed' but install.ps1's constant is '$constant'"
  }
}

# ---- S17 / R40 harness-version cases (T17.5): stubs on a CHILD process PATH only; never a real npm/claude ----
function Get-InstallMeasuredCc {
  $t = Get-Content (Join-Path $kit "install.ps1") -Raw
  return [regex]::Match($t, '(?m)^\$ClaudeCodeMeasuredVersion\s*=\s*"([^"]+)"').Groups[1].Value
}
# Runs install.ps1's extracted step-3 (Claude Code) + Copilot harness blocks in a child powershell with stubs.
# Returns @{ Out; Exit; NpmLog; Settings (before/after hash) }.
function Invoke-HvInstallStub([string]$ClaudeVer, [string]$CopilotVer, [string]$Latest, [bool]$NpmFail, [string]$Stdin,
                              [bool]$Yes, [bool]$CopilotCli, [string]$Measured, [hashtable]$ExtraEnv = @{}) {
  $sb = New-Sandbox
  $bin = Join-Path $sb "bin"; New-Item -ItemType Directory -Force $bin | Out-Null
  $home2 = Join-Path $sb "home"; New-Item -ItemType Directory -Force (Join-Path $home2 ".claude") | Out-Null
  $settings = Join-Path $home2 ".claude\settings.json"
  Set-Content -Path $settings -Value '{"sandbox":true}' -Encoding ASCII
  $before = (Get-FileHash $settings).Hash
  $npmLog = Join-Path $sb "npm.log"
  if ($ClaudeVer)  { Set-Content -Path (Join-Path $bin "claude.cmd")  -Value "@echo off`r`necho $ClaudeVer (Claude Code)" -Encoding ASCII }
  if ($CopilotVer) { Set-Content -Path (Join-Path $bin "copilot.cmd") -Value "@echo off`r`necho GitHub Copilot CLI $CopilotVer" -Encoding ASCII }
  Set-Content -Path (Join-Path $bin "npm.cmd") -Encoding ASCII -Value @(
    '@echo off', 'echo %* >> "%DAD_NPMLOG%"', 'if "%DAD_NPM_FAIL%"=="1" exit /b 1',
    'if "%1"=="view" echo %DAD_LATEST%', 'exit /b 0')
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  $s3 = [regex]::Match($inst, '(?s)Write-Host "`n== 3\).*?(?=\r?\nif \(\$haveCode\))').Value
  $cp = [regex]::Match($inst, '(?s)if \(\(Have copilot\) -or \$CopilotCli\) \{.*?(?=\r?\nif \(\$CopilotCli\) \{)').Value
  if (-not $s3 -or -not $cp) { Remove-Sandbox $sb; throw "could not extract install.ps1 step-3 / copilot blocks" }
  $driver = Join-Path $sb "driver.ps1"
  $head = @(
    'param([switch]$Yes, [switch]$CopilotCli)',
    ('$ClaudeCodeMeasuredVersion = "' + $Measured + '"'),
    '$CopilotMeasuredVersion = "1.0.89"',
    'function Have($n) { [bool](Get-Command $n -ErrorAction SilentlyContinue) }',
    ('. "' + (Join-Path $kit "harness-versions.ps1") + '"'),
    'function Read-Consent($prompt, [bool]$defaultYes) {',
    '  if ($Yes) { return $true }',
    '  $ans = ""; try { $ans = "$(Read-Host $prompt)".Trim() } catch { $ans = "" }',
    '  if (-not $ans) { return $defaultYes }',
    '  return ($ans -match ''^(y|yes)$'')',
    '}',
    '$haveNode = $true') -join "`r`n"
  Set-Content -Path $driver -Value ($head + "`r`n" + $s3 + "`r`n" + $cp + "`r`nexit 0`r`n") -Encoding ASCII
  $ps = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
  $names = @("PATH","USERPROFILE","HOME","DAD_NPMLOG","DAD_NPM_FAIL","DAD_LATEST","DAD_SMOKE_GATES","DAD_SMOKE_LOCALMODEL") + @($ExtraEnv.Keys)
  $saved = @{}; foreach ($n in $names) { $saved[$n] = [Environment]::GetEnvironmentVariable($n, "Process") }
  try {
    $env:PATH = "$bin;$env:SystemRoot\System32;$env:SystemRoot\System32\WindowsPowerShell\v1.0"
    # HOME only: a sandbox USERPROFILE breaks Start-Job in the child (Get-LatestVersion then reports unknown).
    # The extracted blocks never read USERPROFILE, so the real one is harmless here.
    $env:HOME = $home2
    $env:DAD_NPMLOG = $npmLog; $env:DAD_LATEST = $Latest
    $env:DAD_NPM_FAIL = $(if ($NpmFail) { "1" } else { "" })
    $env:DAD_SMOKE_GATES = "pass"; $env:DAD_SMOKE_LOCALMODEL = "skip"
    foreach ($k in $ExtraEnv.Keys) { [Environment]::SetEnvironmentVariable($k, $ExtraEnv[$k], "Process") }
    $argl = @("-NoProfile","-ExecutionPolicy","Bypass","-File",$driver)
    if ($Yes) { $argl += "-Yes" }
    if ($CopilotCli) { $argl += "-CopilotCli" }
    $out = (& { $Stdin | & $ps @argl 2>&1 } | Out-String)
    $code = $LASTEXITCODE
  } finally {
    foreach ($n in $names) { [Environment]::SetEnvironmentVariable($n, $saved[$n], "Process") }
  }
  $log = ""; if (Test-Path $npmLog) { $log = Get-Content $npmLog -Raw }
  $after = (Get-FileHash $settings).Hash
  Remove-Sandbox $sb
  return @{ Out = $out; Exit = $code; NpmLog = $log; SettingsSame = ($before -eq $after) }
}

Test-Case "R40 AC1: harness report prints installed / latest / measured for each present CLI" {
  $m = Get-InstallMeasuredCc
  Assert ($m) "could not read `$ClaudeCodeMeasuredVersion from install.ps1"
  $r = Invoke-HvInstallStub -ClaudeVer $m -CopilotVer "1.0.89" -Latest "9.9.9" -NpmFail $false -Stdin "N" -Yes $false -CopilotCli $false -Measured $m
  Assert ($r.Out -match "\[harness\] claude-code\s+installed $([regex]::Escape($m))\s+latest 9\.9\.9\s+measured against $([regex]::Escape($m))") "claude-code line lacks the three columns:`n$($r.Out)"
  Assert ($r.Out -match '\[harness\] copilot-cli\s+installed 1\.0\.89\s+latest 9\.9\.9\s+measured against 1\.0\.89') "copilot-cli line lacks the three columns:`n$($r.Out)"
}

Test-Case "R40 AC2: update is asked first - stdin N installs nothing, -Yes installs exactly once" {
  $m = Get-InstallMeasuredCc
  $n = Invoke-HvInstallStub -ClaudeVer $m -CopilotVer "" -Latest "9.9.9" -NpmFail $false -Stdin "N" -Yes $false -CopilotCli $false -Measured $m
  Assert ($n.Out -match 'update available') "no update-available line:`n$($n.Out)"
  Assert ($n.NpmLog -notmatch '(?m)^install\b') "npm install ran after answering N:`n$($n.NpmLog)"
  $y = Invoke-HvInstallStub -ClaudeVer $m -CopilotVer "" -Latest "9.9.9" -NpmFail $false -Stdin "" -Yes $true -CopilotCli $false -Measured $m
  $installs = @([regex]::Matches($y.NpmLog, '(?m)^install -g @anthropic-ai/claude-code\s*$'))
  Assert ($installs.Count -eq 1) "expected exactly one 'install -g @anthropic-ai/claude-code' with -Yes, got $($installs.Count):`n$($y.NpmLog)"
}

Test-Case "R40 AC3: registry unreachable (npm exits 1) reports latest unknown and still exits 0" {
  $m = Get-InstallMeasuredCc
  $r = Invoke-HvInstallStub -ClaudeVer $m -CopilotVer "" -Latest "9.9.9" -NpmFail $true -Stdin "N" -Yes $false -CopilotCli $false -Measured $m
  Assert ($r.Out -match 'latest:? unknown') "no 'latest unknown' in output:`n$($r.Out)"
  Assert ($r.Exit -eq 0) "exit code was $($r.Exit), expected 0"
  Assert ($r.NpmLog -notmatch '(?m)^install\b') "npm install ran with an unknown latest:`n$($r.NpmLog)"
}

Test-Case "R40 AC4: installed newer than measured warns and names what to re-check; exit 0" {
  $m = Get-InstallMeasuredCc
  $r = Invoke-HvInstallStub -ClaudeVer "99.0.0" -CopilotVer "" -Latest "99.0.0" -NpmFail $false -Stdin "N" -Yes $false -CopilotCli $false -Measured $m
  Assert ($r.Out -match 'newer than measured') "no newer-than-measured warning:`n$($r.Out)"
  foreach ($t in @('hooks/payload (C2, T9.5)','usage fields (C4a)','local model catalog')) {
    Assert ($r.Out.Contains($t)) "warning does not name '$t':`n$($r.Out)"
  }
  Assert ($r.Exit -eq 0) "exit code was $($r.Exit), expected 0"
}

Test-Case "R40 AC5: no copilot and no -CopilotCli -> one skipped line, no @github/copilot npm call" {
  $m = Get-InstallMeasuredCc
  $r = Invoke-HvInstallStub -ClaudeVer $m -CopilotVer "" -Latest "9.9.9" -NpmFail $false -Stdin "N" -Yes $false -CopilotCli $false -Measured $m
  $skipped = @($r.Out -split "`r?`n" | Where-Object { $_ -match 'skipped' })
  Assert ($skipped.Count -eq 1) "expected exactly one 'skipped' line, got $($skipped.Count):`n$($r.Out)"
  Assert ($skipped[0] -match 'copilot-cli') "the skipped line is not the copilot one: $($skipped[0])"
  Assert ($r.NpmLog -notmatch '@github/copilot') "npm was called for @github/copilot:`n$($r.NpmLog)"
}

Test-Case "R40 AC6: a failed post-update smoke names the previous version and the way back, rolls nothing back" {
  $m = Get-InstallMeasuredCc
  $r = Invoke-HvInstallStub -ClaudeVer $m -CopilotVer "" -Latest "9.9.9" -NpmFail $false -Stdin "" -Yes $true -CopilotCli $false -Measured $m -ExtraEnv @{ DAD_SMOKE_GATES = "fail" }
  Assert ($r.Out -match 'smoke check FAILED') "no smoke-failure line:`n$($r.Out)"
  Assert ($r.Out -match "Previous version was $([regex]::Escape($m))") "previous version not named:`n$($r.Out)"
  Assert ($r.Out.Contains("npm install -g @anthropic-ai/claude-code@$m")) "way-back command not printed:`n$($r.Out)"
  $installs = @([regex]::Matches($r.NpmLog, '(?m)^install\b'))
  Assert ($installs.Count -eq 1) "npm log shows a rollback/extra install (expected only the one update):`n$($r.NpmLog)"
  Assert ($r.NpmLog -notmatch "@$([regex]::Escape($m))") "npm log shows an install of the previous version (auto-rollback):`n$($r.NpmLog)"
  Assert $r.SettingsSame "sandbox settings.json changed"
  Assert ($r.Exit -eq 0) "exit code was $($r.Exit), expected 0 (smoke is loud, never blocking)"
}

Test-Case "R40 AC7: measured-version stamp is locked across install.ps1, DESIGN C4a and dad-run-summary; doctor does not hard-code it" {
  $inst = Get-InstallMeasuredCc
  Assert ($inst) "install.ps1 has no `$ClaudeCodeMeasuredVersion"
  $design = Get-Content (Join-Path $kit "docs\DESIGN.md") -Raw
  $sm = [regex]::Match($design, '(?m)^\s*MEASURED \d{4}-\d\d-\d\d against Claude Code (\d+(?:\.\d+)+)')
  Assert $sm.Success "DESIGN.md has no 'MEASURED <date> against Claude Code <v>' stamp (MEASURED-LOCAL does not count)"
  Assert ($sm.Groups[1].Value -eq $inst) "DESIGN C4a stamp '$($sm.Groups[1].Value)' != install.ps1 `$ClaudeCodeMeasuredVersion '$inst'"
  $rs = Get-Content (Join-Path $kit "dad-run-summary.ps1") -Raw
  $rv = [regex]::Match($rs, '(?m)^\$MeasuredClaudeCodeVersion\s*=\s*"([^"]+)"').Groups[1].Value
  Assert ($rv -eq $inst) "dad-run-summary `$MeasuredClaudeCodeVersion '$rv' != install.ps1 '$inst'"
  $doc = Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw
  Assert ($doc -notmatch '(?m)^\s*\$ClaudeCodeMeasuredVersion\s*=\s*"\d') "dad-doctor.ps1 assigns its own measured version (must read install.ps1)"
  Assert (-not $doc.Contains($inst)) "dad-doctor.ps1 hard-codes the measured version $inst"
  $instText = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($instText -notmatch '(?m)^npm install[^\r\n]*claude-code') "install.ps1 has a top-level unconditional npm install of claude-code"
}

# ---- S24 (T24.3): local-model probe WARN / SKIP. Stub claude on a CHILD process PATH only; no network
# (DAD_SMOKE_OLLAMA and DAD_SMOKE_OLLAMA_SHOW are always forced, and the driver shadows Invoke-RestMethod / Invoke-WebRequest with guards that print NETWORK-CALL), never the real claude/npm/install.ps1 or %USERPROFILE%\.claude.
# Runs $Body in a child powershell after dot-sourcing harness-versions.ps1; returns the merged output.
# $StderrText = the line the stub claude writes to stderr ($null = none). The body may use $fixture.
# $LocalModel = DAD_SMOKE_LOCALMODEL for the child (pass|fail|skip; empty = cleared).
# $Show = DAD_SMOKE_OLLAMA_SHOW for the child: down (default) or the JSON text of a stand-in /api/show reply.
function Invoke-S24Probe([string]$StderrText, [string]$Ollama, [string]$Body, [string]$LocalModel = "", [string]$Show = "down") {
  $sb = New-Sandbox
  $names = @("PATH","DAD_SMOKE_OLLAMA","DAD_SMOKE_LOCALMODEL","DAD_SMOKE_GATES","DAD_SMOKE_OLLAMA_SHOW")
  $saved = @{}; foreach ($n in $names) { $saved[$n] = [Environment]::GetEnvironmentVariable($n, "Process") }
  try {
    $bin = Join-Path $sb "bin"; New-Item -ItemType Directory -Force $bin | Out-Null
    Set-Content -Path (Join-Path $bin "out.json") -Value '{"result":"pong","modelUsage":{"qwen3-14b-cc":{}}}' -Encoding ASCII
    $cmd = @('@echo off')
    if ($StderrText) { $cmd += "echo $StderrText 1>&2" }
    $cmd += @('type "%~dp0out.json"', 'exit /b 0')
    Set-Content -Path (Join-Path $bin "claude.cmd") -Value $cmd -Encoding ASCII
    $fixture = Join-Path $sb "models.json"
    Set-Content -Path $fixture -Value '{"models":[{"alias":"fast","name":"qwen3-14b-cc"}]}' -Encoding ASCII
    $driver = Join-Path $sb "driver.ps1"
    Set-Content -Path $driver -Encoding ASCII -Value @(
      '$ErrorActionPreference = "Stop"',
      ('$kit = ''' + ($kit -replace "'", "''") + ''''),
      ('$fixture = ''' + ($fixture -replace "'", "''") + ''''),
      'function Invoke-RestMethod { Write-Host "NETWORK-CALL Invoke-RestMethod"; throw "test-kit: no network in S24 probes" }',
      'function Invoke-WebRequest { Write-Host "NETWORK-CALL Invoke-WebRequest"; throw "test-kit: no network in S24 probes" }',
      '. (Join-Path $kit "harness-versions.ps1")',
      $Body)
    $env:PATH = "$bin;$env:SystemRoot\System32;$env:SystemRoot\System32\WindowsPowerShell\v1.0"
    $env:DAD_SMOKE_OLLAMA = $Ollama
    $env:DAD_SMOKE_LOCALMODEL = $(if ($LocalModel) { $LocalModel } else { $null })
    $env:DAD_SMOKE_GATES = "pass"
    if ($Show -and $Show -ne "down") { $showFile = Join-Path $sb "show.json"; Set-Content -Path $showFile -Value $Show -Encoding ASCII; $env:DAD_SMOKE_OLLAMA_SHOW = $showFile } else { $env:DAD_SMOKE_OLLAMA_SHOW = "down" }
    $ps = Join-Path $env:SystemRoot "System32\WindowsPowerShell\v1.0\powershell.exe"
    return (& $ps -NoProfile -ExecutionPolicy Bypass -File $driver 2>&1 | Out-String)
  } finally {
    foreach ($n in $names) { [Environment]::SetEnvironmentVariable($n, $saved[$n], "Process") }
    Remove-Sandbox $sb
  }
}

$script:S24Stderr = "[claude-code:unrecognized_model] qwen3-14b-cc is not in this version's model catalog"
$script:S24Body = '$r = Test-LocalModelResolves -ModelsJson $fixture; Write-Host "RESULT $($r.Result)"'
$script:S24Worked = '{"parameters":"num_ctx                        65536\ntemperature                    0.6","model_info":{"general.architecture":"qwen3","qwen3.context_length":40960}}'
function Get-S24Warn([string]$Ctx) { return "[harness] local model qwen3-14b-cc: WARN unrecognized_model (Claude Code assumes a 200000 context window; Ollama serves $Ctx)" }

Test-Case "S24 AC1/AC2: the local-model probe PRINTS the unrecognized_model WARN and stays PASS" {
  $body = '$r = Test-LocalModelResolves -ModelsJson $fixture; Write-Host "RESULT $($r.Result)"'
  $warn = Get-S24Warn "40960"
  $w = Invoke-S24Probe "[claude-code:unrecognized_model] qwen3-14b-cc is not in this version's model catalog" "up" $body "" $script:S24Worked
  Assert (-not $w.Contains("NETWORK-CALL")) "AC1: the context lookup attempted a network call:`n$w"
  Assert ($w.Contains($warn)) "AC1: the unrecognized_model WARN was not printed (C4a worked example: min(65536, 40960) = 40960):`n$w"
  Assert ($w.Contains("RESULT PASS")) "AC1: the probe did not stay PASS with the warning:`n$w"
  $c = Invoke-S24Probe $null "up" $body
  Assert ($c.Contains("RESULT PASS")) "AC2: the probe did not PASS without the warning:`n$c"
  Assert (-not $c.Contains("WARN unrecognized_model")) "AC2: a WARN was printed with no warning on stderr:`n$c"
}

Test-Case "S24 AC3: Ollama unreachable -> local-model SKIP, and the final smoke line names the skip and its reason" {
  $a = Invoke-S24Probe $null "down" '$r = Test-LocalModelResolves -ModelsJson $fixture; Write-Host "RESULT $($r.Result)"'
  Assert ($a.Contains("RESULT SKIP")) "probe with Ollama down did not SKIP:`n$a"
  $b = Invoke-S24Probe $null "down" '$null = Invoke-PostUpdateSmoke -Name claude-code -Previous 2.1.285 -Package ''@anthropic-ai/claude-code'''
  Assert ($b.Contains("smoke check passed (local-model check SKIPPED: Ollama not reachable at localhost:11434)")) "final smoke line does not name the skip and its reason:`n$b"
  Assert (-not ($b -match '(?m)smoke check passed\s*$')) "a bare 'smoke check passed' line hides the skip:`n$b"
  $cp = Invoke-S24Probe $null "down" '$null = Invoke-PostUpdateSmoke -Name copilot-cli -Previous 2.1.285 -Package ''@github/copilot'''
  Assert ($cp -match '(?m)copilot-cli smoke check passed\s*$') "copilot-cli lost its plain 'smoke check passed' line:`n$cp"
}

Test-Case "S24 Behavior 2: ordinary stderr from claude is not a WARN and the probe stays PASS" {
  $o = Invoke-S24Probe "some other notice" "up" '$r = Test-LocalModelResolves -ModelsJson $fixture; Write-Host "RESULT $($r.Result)"'
  Assert ($o.Contains("RESULT PASS")) "the probe did not stay PASS with ordinary stderr:`n$o"
  Assert (-not $o.Contains("WARN unrecognized_model")) "ordinary stderr was reported as an unrecognized_model WARN:`n$o"
}

Test-Case "S24 Behavior 3: a PASSing local-model check keeps the bare claude-code smoke line" {
  $o = Invoke-S24Probe $null "up" '$null = Invoke-PostUpdateSmoke -Name claude-code -Previous 2.1.285 -Package ''@anthropic-ai/claude-code''' "pass"
  Assert ($o -match '(?m)claude-code smoke check passed\s*$') "a PASSing local-model check lost the bare 'claude-code smoke check passed' line:`n$o"
  Assert (-not $o.Contains("SKIPPED")) "a PASSing local-model check printed a SKIPPED note:`n$o"
}

Test-Case "S24 cleanup: the probe's finally never deletes a caller-scope errFile" {
  # GetTempFileName() throws with TMP/TEMP at a missing dir, BEFORE the function assigns its own $errFile;
  # without `$errFile = $null` ahead of the try, the finally would Remove-Item the driver's $errFile.
  $o = Invoke-S24Probe $null "up" '$errFile = Join-Path (Split-Path $fixture) ''keep.txt''; Set-Content $errFile ''x''; $bad = Join-Path (Split-Path $fixture) ''no-such-dir''; $env:TMP = $bad; $env:TEMP = $bad; $r = Test-LocalModelResolves -ModelsJson $fixture; Write-Host "RESULT $($r.Result)"; Write-Host "KEPT $(Test-Path $errFile)"'
  Assert ($o.Contains("RESULT FAIL")) "setup did not reach the GetTempFileName-throws path:`n$o"
  Assert ($o.Contains("KEPT True")) "the probe's finally deleted the caller-scope errFile:`n$o"
}

Test-Case "S24 ctx: the WARN names the LOWER of num_ctx and the architecture's context_length, in either order" {
  $subs = [ordered]@{
    "(a1) num_ctx above context_length" = @($script:S24Worked, "40960")
    "(a2) num_ctx is the lower" = @('{"parameters":"num_ctx                        8192","model_info":{"general.architecture":"qwen3","qwen3.context_length":40960}}', "8192")
    "(a3) the architecture key decides" = @('{"parameters":"num_ctx                        65536","model_info":{"general.architecture":"qwen3","llama.context_length":1024,"qwen3.context_length":40960}}', "40960")
  }
  foreach ($k in @($subs.Keys)) {
    $o = Invoke-S24Probe $script:S24Stderr "up" $script:S24Body "" $subs[$k][0]
    Assert (-not $o.Contains("NETWORK-CALL")) "${k}: a network call was attempted:`n$o"
    Assert ($o.Contains((Get-S24Warn $subs[$k][1]))) "${k}: the WARN does not say Ollama serves $($subs[$k][1]):`n$o"
    Assert ($o.Contains("RESULT PASS")) "${k}: the probe did not stay PASS:`n$o"
  }
}

Test-Case "S24 ctx: with the lookup seam down or DAD_SMOKE_OLLAMA=down Ollama serves unknown, and the probe stays PASS" {
  $o = Invoke-S24Probe $script:S24Stderr "up" $script:S24Body "" "down"
  Assert (-not $o.Contains("NETWORK-CALL")) "(b1) a network call was attempted:`n$o"
  Assert ($o.Contains((Get-S24Warn "unknown"))) "(b1) the WARN does not say Ollama serves unknown:`n$o"
  Assert ($o.Contains("RESULT PASS")) "(b1) the probe did not stay PASS:`n$o"
  $cb = 'Write-Host "CTX=$(Get-OllamaServedContext ''qwen3-14b-cc'')"'
  $up = Invoke-S24Probe $null "up" $cb "" $script:S24Worked
  Assert (-not $up.Contains("NETWORK-CALL")) "(b2) control: a network call was attempted:`n$up"
  Assert ($up.Contains("CTX=40960")) "(b2) control: the direct helper call did not give 40960:`n$up"
  $dn = Invoke-S24Probe $null "down" $cb "" $script:S24Worked
  Assert (-not $dn.Contains("NETWORK-CALL")) "(b2) a network call was attempted:`n$dn"
  Assert ($dn.Contains("CTX=unknown")) "(b2) DAD_SMOKE_OLLAMA=down did not win over a valid reply:`n$dn"
}

Test-Case "S24 ctx: a malformed reply or a missing, zero or non-numeric value gives unknown, never a guess (still PASS)" {
  $fx = [ordered]@{
    "(c1) not JSON" = '{"parameters":"num_ctx 65536","model_info":{"general.architecture":"qwen3"'
    "(c2) no num_ctx line" = '{"parameters":"temperature 0.6","model_info":{"general.architecture":"qwen3","qwen3.context_length":40960}}'
    "(c3) no qwen3.context_length" = '{"parameters":"num_ctx 65536","model_info":{"general.architecture":"qwen3"}}'
    "(c4) non-numeric num_ctx" = '{"parameters":"num_ctx abc","model_info":{"general.architecture":"qwen3","qwen3.context_length":40960}}'
    "(c5) zero context_length" = '{"parameters":"num_ctx 65536","model_info":{"general.architecture":"qwen3","qwen3.context_length":0}}'
  }
  foreach ($k in @($fx.Keys)) {
    $o = Invoke-S24Probe $script:S24Stderr "up" $script:S24Body "" $fx[$k]
    Assert (-not $o.Contains("NETWORK-CALL")) "${k}: a network call was attempted:`n$o"
    Assert ($o.Contains((Get-S24Warn "unknown"))) "${k}: the WARN does not say Ollama serves unknown:`n$o"
    Assert ($o.Contains("RESULT PASS")) "${k}: the probe did not stay PASS:`n$o"
  }
}

Test-Case "C2f's drift check compares versions by EQUALITY, not substring (graded S12 defect)" {
  # Found by grade-agent on S12. Both consumers originally tested the raw `copilot --version` LINE with
  # -match against the measured number. That is silently wrong: "1.0.890" and "11.0.89" both CONTAIN
  # "1.0.89", so an UNMEASURED harness reported "[ok] matches the measured contract" - C2f's only drift
  # mechanism defeating itself, which is precisely the silent-failure class C2 exists to prevent.
  #
  # Prove the defect is REAL first, so this case cannot pass vacuously (e.g. on a typo'd regex): the old
  # comparison must actually mis-match these values, and the new one must not.
  $measured = "1.0.89"
  foreach ($adversarial in @("1.0.890", "11.0.89")) {
    Assert ($adversarial -match [regex]::Escape($measured)) "test is vacuous: '$adversarial' no longer trips the substring form"
    $extracted = [regex]::Match($adversarial, '\d+(\.\d+)+').Value
    Assert ($extracted -ne $measured) "extract-then-compare failed to distinguish '$adversarial' from '$measured'"
  }

  # Now assert neither consumer still carries the substring form, and that both extract + compare.
  foreach ($f in @("install.ps1","dad-doctor.ps1")) {
    $src = Get-Content (Join-Path $kit $f) -Raw
    Assert ($src -notmatch '-notmatch\s+\[regex\]::Escape\(\$(CopilotMeasuredVersion|measured)\)') `
      "$f still substring-tests the Copilot version - '1.0.890' would report as a match on an unmeasured harness"
    Assert ($src -match "\[regex\]::Match\(\`$c\w*,\s*'\\d\+\(\\\.\\d\+\)\+'\)") "$f does not EXTRACT a numeric version before comparing"
    Assert ($src -match '-ne\s+\$(CopilotMeasuredVersion|measured)') "$f does not compare the extracted version for equality"
  }
}

Test-Case "the guard counts WEB source as code (.cshtml, appsettings.json)" {
  # The extension list was C#/Python/JS-shaped and omitted .cshtml, .razor, .html, .css and .json. So for
  # the project types this kit is most likely to be pointed at - an ASP.NET Razor Pages site, or anything
  # ui-agent touches - the actual USER-FACING files were not "code" as far as the guard was concerned. A
  # turn could end with the whole UI uncommitted and unverified and the guard would report a clean tree.
  # Config counts too: an upload size limit or a connection string in appsettings.json decides whether the
  # app works at all.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"
    New-Item -ItemType Directory -Force "$p\Pages" | Out-Null
    New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``exit 0``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "0.19.4" | Set-Content "$p\.dad-kit-version" -Encoding UTF8
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $guard = Join-Path $kit "dad-guard.ps1"
    foreach ($f in @("Pages\Upload.cshtml", "appsettings.json", "wwwroot\site.css", "Pages\Index.razor")) {
      $full = Join-Path $p $f
      New-Item -ItemType Directory -Force (Split-Path $full) | Out-Null
      "content" | Set-Content $full -Encoding UTF8
      & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p 2>&1 | Out-Null
      Assert ($LASTEXITCODE -eq 1) "an uncommitted $f did NOT block - it is user-facing source"
      Remove-Item $full -Force
    }
    # and docs must still NOT trip it: the guard is about code, and blocking doc edits would be constant
    "notes" | Set-Content "$p\docs\NOTES.md" -Encoding UTF8
    '{"x":1}' | Set-Content "$p\docs\data.json" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "a docs\ change blocked the turn - adding .json must not make the guard fire on documentation"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-guard BLOCKS unverified code and clears after close-unit" {
  # The run002 failure: 7,115 lines, 106 edits, zero shell calls, 47 dirty files at exit, and nobody
  # knew until the transcript was read. This is the one gate the model does not get to skip.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Task map`n`n## Tasks`n`n### [ ] T1.1 - thing   (Story S1)`n- **Goal:** x" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $guard = Join-Path $kit "dad-guard.ps1"
    # clean tree -> allow
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "blocked with a clean tree"

    # a docs edit alone must NOT block - docs churn is the agents' job
    "# Design`n`nStatus: LOCKED`n`nmore" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "a docs-only change blocked the stop"

    # uncommitted CODE -> block
    "public class Thing { }" | Set-Content "$p\src\Thing.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "unverified code did NOT block the stop"

    # closing the unit verifies + commits, so the guard must clear
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") `
      -Id T1.1 -Title "thing" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "close-unit failed in the fixture"
    Assert (Test-Path "$p\.claude\.dad-verified") "close-unit did not write the .dad-verified stamp"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "still blocking after a clean close-unit"

    # a NEW edit after the stamp must block again (the stamp is not a permanent pass)
    Start-Sleep -Milliseconds 1100
    "public class Other { }" | Set-Content "$p\src\Other.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "the stamp permanently disarmed the guard"

    # -Ack is the deliberate escape hatch
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Ack -ProjectDir $p | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-Ack did not clear the guard"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the old brand is gone, and pre-rename projects still work" {
  # Half-finished renames are how a kit ends up with two vocabularies. Assert the old brand is gone from
  # kit text - while leaving 'ad-hoc' alone, which a case-insensitive sweep would happily mangle.
  # CHANGELOG.md is a historical record - the entry announcing the rename has to be able to name the
  # old brand, and so do the entries written before it. Everything else must read DAD.
  $files = Get-KitFiles @("*.ps1","*.cmd","*.md","*.json","*.py","*.yml") |
    Where-Object { $_.Name -ne "CHANGELOG.md" }
  # Lines that legitimately NAME the old brand - the legacy marker constants, and prose explaining the
  # rename - opt out with a DAD-RENAME-OK marker. An explicit opt-out beats guessing at intent, and the
  # legacy constants' PRESENCE is asserted below so a future tidy-up cannot quietly delete them.
  $brandPattern = '\bAD\b(?!-ALLOW-SECRET)|BMAADD|\bAD-kit|\bad-doctor\b|\bad-guard\b'   # DAD-RENAME-OK
  $brand = @($files | Select-String -Pattern $brandPattern -CaseSensitive |
    Where-Object { $_.Line -notmatch 'DAD-RENAME-OK' })
  # DAD-RENAME-OK
  Assert ($brand.Count -eq 0) "old branding survives in: $(($brand | Select-Object -First 3 | ForEach-Object { "$($_.Filename):$($_.LineNumber)" }) -join ', ')"
  Assert (($files | Select-String -Pattern 'ad-hoc' -CaseSensitive).Count -ge 1) "the sweep ate 'ad-hoc'"
  # Built by concatenation so this line does not match itself - same idiom as the secret fixtures.
  $mangled = 'DAD' + '-hoc|D' + 'DAD'
  Assert (($files | Select-String -Pattern $mangled -CaseSensitive).Count -eq 0) "the sweep mangled a word into the brand"
  $guardSrc = Get-Content (Join-Path $kit "dad-guard.ps1") -Raw
  Assert ($guardSrc -match '\.ad-verified' -and $guardSrc -match '\.ad-kit-version') "dad-guard dropped pre-rename project support"
  Assert ((Get-Content (Join-Path $kit "scan-secrets.ps1") -Raw) -match 'AD-ALLOW-SECRET') "scan-secrets dropped the pre-rename allowlist marker"

  # The pre-rename allowlist marker lives in USER source files. Dropping it would silently un-suppress
  # lines someone already reviewed - the scanner must honor both spellings forever.
  $sb = New-Sandbox
  try {
    Set-Content "$sb\legacy.txt" ("AKIA" + ("Q" * 16) + "   # AD-ALLOW-SECRET") -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the pre-rename AD-ALLOW-SECRET marker stopped suppressing"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S52 AC2: the banners, the usage text and the Stop-hook message say DrDad" {
  # The product is DrDad (DESIGN R8); the command stays 'dad'. The review of 2026-11-24 counted 291 Stop-hook
  # blocks in one project that opened with the previous product name. Every check below reads REAL output -
  # what a person or a model is shown - except the uninstaller, which is read from source and never run.
  # The previous name is built by concatenation so that this case adds no occurrence of it to the kit's text.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $oldName = 'DAD' + '-kit'
  # A kit checked out into a folder that happens to carry the previous name prints that folder in every
  # path. A folder's name is not the product's, so the kit's own location is masked before the search.
  $mask = { param([string]$s) $s.Replace($kit, '<kit>') }

  # (1) 'dad' with no arguments. What cmd prints for an echo line: a caret outside double quotes escapes the
  # next character and is not printed. An UNESCAPED < or > in an echo is a redirect - the line vanishes and
  # cmd prints "The system cannot find the file specified." in its place (seen 2026-11-24).
  $dadCmd = Join-Path $kit "dad.cmd"
  $srcLines = [System.IO.File]::ReadAllLines($dadCmd)
  $from = [Array]::IndexOf($srcLines, ':usage')
  Assert ($from -ge 0) "dad.cmd has no :usage label"
  $printed = {
    param([string]$s)
    $b = New-Object System.Text.StringBuilder; $inQuotes = $false
    for ($i = 0; $i -lt $s.Length; $i++) {
      $c = $s[$i]
      if ($c -eq '"') { $inQuotes = -not $inQuotes }
      if ($c -eq '^' -and -not $inQuotes -and $i + 1 -lt $s.Length) { $i++; $c = $s[$i] }
      [void]$b.Append($c)
    }
    $b.ToString().TrimEnd()
  }
  $want = @($srcLines[($from + 1)..($srcLines.Count - 1)] | Where-Object { $_ -match '^echo ' } | ForEach-Object { & $printed ($_.Substring(5)) })
  Assert ($want.Count -ge 30) "dad.cmd's usage block has only $($want.Count) echo line(s) - the block was not found as expected"
  $sb = New-Sandbox
  try {
    Push-Location $sb
    try { $usage = (& cmd /c "`"$dadCmd`" 2>&1" | Out-String) } finally { Pop-Location }
    $left = @(Get-ChildItem -LiteralPath $sb -Force | ForEach-Object { $_.Name })
  } finally { Remove-Sandbox $sb }
  $got = @($usage -split "`r?`n" | ForEach-Object { $_.TrimEnd() } | Where-Object { $_ })
  Assert ($got.Count -ge 1 -and $got[0] -cmatch '^DrDad - ') "dad's usage does not open with 'DrDad - ': $($got[0])"
  Assert (-not $usage.Contains($oldName)) "dad's usage still says $oldName"
  Assert ($usage -notmatch '(?i)cannot find the file') "dad's usage prints a 'cannot find the file' error in the middle of its text:`n$usage"
  Assert ($left.Count -eq 0) "dad with no arguments wrote into the folder it was run from (an unescaped > in an echo is a redirect): $($left -join ', ')"
  $missing = @($want | Where-Object { $got -cnotcontains $_ })
  Assert ($missing.Count -eq 0) "dad's usage swallowed $($missing.Count) line(s) that dad.cmd echoes (an unescaped < or > in an echo is a redirect):`n$($missing -join "`n")"
  Assert ($got.Count -eq $want.Count) "dad's usage prints $($got.Count) non-blank line(s), dad.cmd echoes $($want.Count)"
  $reindex = @($got | Where-Object { $_ -match '^\s+dad reindex ' })
  Assert ($reindex.Count -eq 1 -and $reindex[0].Contains('"<dir>\docs"') -and $reindex[0] -match 'rebuild the RAG index$') "dad's reindex usage line does not print in full: $($reindex -join ' / ')"

  $sb = New-Sandbox
  try {
    # (2) The Stop hook, as Claude Code runs it: the payload on stdin, the decision as JSON on stdout. The
    # fixture is the one 'dad-guard BLOCKS unverified code' uses - a committed project plus one new code file.
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    "public class Thing { }" | Set-Content "$p\src\Thing.cs" -Encoding UTF8
    $payload = '{"session_id":"s52-ac2","cwd":"' + $p.Replace('\', '\\') + '","stop_hook_active":false}'
    $hookOut = ($payload | & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-guard.ps1") 2>$null | Out-String)
    Assert ($LASTEXITCODE -eq 2) "the Stop hook did not block the fixture's unverified code file (exit $LASTEXITCODE): $hookOut"
    $reason = [string]($hookOut | ConvertFrom-Json).reason
    Assert ($reason.StartsWith('DrDad stop guard:', [StringComparison]::Ordinal)) "the Stop-hook block message opens '$($reason.Substring(0, [Math]::Min(40, $reason.Length)))', expected 'DrDad stop guard:'"
    Assert (-not (& $mask $reason).Contains($oldName)) "the Stop-hook block message still says ${oldName}:`n$reason"

    # (3) A real install.ps1, ONLY through Invoke-SandboxInstall (sandbox env asserted under %TEMP%).
    $h = Join-Path $sb "home"; $mach = Join-Path $sb "machine"
    New-Item -ItemType Directory -Force $h | Out-Null; New-Item -ItemType Directory -Force $mach | Out-Null
    $real = Get-RealMachineSnapshot
    $o = Invoke-SandboxInstall $h $mach @('-Cloud')
    $code = $script:LastInstallExit
    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed install" }
    Assert ($code -eq 0) "the sandboxed install exited $code : $o"
    $oLines = @((& $mask $o) -split "`r?`n")
    $banner = @($oLines | Where-Object { $_ -cmatch '^== DrDad \S+ ==\s*$' })
    Assert ($banner.Count -eq 1) "the install output has $($banner.Count) banner line(s) of the form '== DrDad <version> ==':`n$(($oLines | Where-Object { $_ -match '^== ' }) -join "`n")"
    $stale = @($oLines | Where-Object { $_.Contains($oldName) })
    Assert ($stale.Count -eq 0) "the install output still says $oldName in $($stale.Count) line(s):`n$($stale -join "`n")"
  } finally { Remove-Sandbox $sb }

  # (4) The uninstaller, from SOURCE (it is never run here): the banner uninstall.cmd echoes, and the line
  # uninstall.ps1 prints when it strips the Git Bash block.
  $unCmd = [System.IO.File]::ReadAllLines((Join-Path $kit "uninstall.cmd"))
  Assert (@($unCmd | Where-Object { $_ -cmatch '^echo\s+DrDad - uninstall\s*$' }).Count -eq 1) "uninstall.cmd's banner does not read 'DrDad - uninstall'"
  Assert (@($unCmd | Where-Object { $_.Contains($oldName) }).Count -eq 0) "uninstall.cmd still says $oldName"
  $unSays = @([System.IO.File]::ReadAllLines((Join-Path $kit "uninstall.ps1")) | Where-Object { $_ -match 'Write-Host' -and $_.Contains($oldName) })
  Assert ($unSays.Count -eq 0) "uninstall.ps1 still prints ${oldName}: $($unSays -join ' / ')"
  # and the suite's own banner
  Assert (@([System.IO.File]::ReadAllLines((Join-Path $kit "test-kit.ps1")) | Where-Object { $_ -cmatch '^Write-Host "== DrDad test suite =="' }).Count -eq 1) "test-kit.ps1's own banner does not read '== DrDad test suite =='"
}

Test-Case "S1 is a WALKING skeleton, and the kit says so where stories get written" {
  # Measured failure: a project reached 183 passing unit tests across 12 building projects with a
  # TWENTY-LINE host and zero integration tests, having never served a request. Its S1 was "create
  # solution skeleton with warnings as errors" - build configuration. Every later story then added to a
  # pile nobody had assembled. A walking skeleton makes close-unit's test gate mean INTEGRATION from the
  # first close.
  $tpl = Get-Content (Join-Path $kit "templates\_common\docs\STORIES.md") -Raw
  Assert ($tpl -match 'WALKING SKELETON') "the STORIES template does not demand a walking skeleton"
  Assert ($tpl -match 'end to end|END TO END') "it does not say end to end"
  Assert ($tpl -match 'integration test') "it does not require an integration test in S1"
  Assert ($tpl -notmatch '### Story S1: <title>') "S1's placeholder is still a bare title, not an end-to-end slice"
  foreach ($f in @("global\commands\stories.md","global\agents\scribe-agent.md","global\commands\taskmap.md")) {
    Assert ((Get-Content (Join-Path $kit $f) -Raw) -match 'WALKING SKELETON') "$f does not carry the rule"
  }
}

Test-Case "the security review is a gated header, settled before stories" {
  # Auth, input handling and secret management are where a passing test suite tells you least, and
  # retrofitting them after a dozen stories is how the insecure version ships. So it is a header field
  # like Status: - computable, and /build refuses while it is outstanding.
  $tpl = Get-Content (Join-Path $kit "templates\_common\docs\DESIGN.md") -Raw
  Assert ($tpl -match '(?m)^Security review:\s*REQUIRED') "the DESIGN template has no Security review header"
  Assert ($tpl -match 'NOT-REQUIRED') "there is no way to record a deliberate opt-out"
  Assert ($tpl -match '## Security decisions') "there is nowhere for the answers to land"

  # computed: REQUIRED is a finding, DONE and NOT-REQUIRED are not
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    foreach ($case in @(
      @{ H = "Security review: REQUIRED";                 Expect = $true  },
      @{ H = "Security review: DONE 2026-08-21";           Expect = $false },
      @{ H = "Security review: NOT-REQUIRED (poc, no auth)"; Expect = $false }
    )) {
      "# Design`n`nStatus: LOCKED`n$($case.H)`n" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
      $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
      $flagged = ($out -match 'Security review: REQUIRED and not done')
      Assert ($flagged -eq $case.Expect) "'$($case.H)' -> flagged=$flagged, expected $($case.Expect)"
    }
    # an OLD project with no header must WARN, never block
    "# Design`n`nStatus: LOCKED`n" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $old = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($old -match "no 'Security review:' header") "a pre-existing project's missing header was not reported"
    Assert ($LASTEXITCODE -eq 0) "-Findings should never exit non-zero"
    # T23.4: the review status is read from the HEADER only; a body line with the same prefix is ordinary text
    $reqLine = "Security review: REQUIRED"; $noLine = "Security review: NOT-REQUIRED (poc, no auth)"
    (@("# Design", "", "Status: LOCKED", "", "## Requirements", "- R1: a", $reqLine) -join "`n") | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $oa = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($oa -match "no 'Security review:' header") "body-only 'Security review:' line was read as the header"
    Assert ($oa -notmatch 'Security review: REQUIRED and not done') "body-only REQUIRED line produced a REQUIRED finding"
    (@("# Design", "", "Status: LOCKED", $noLine, "", "## Requirements", "- R1: a", $reqLine) -join "`n") | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $ob = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($ob -notmatch 'Security review: REQUIRED and not done') "a body REQUIRED line overrode the NOT-REQUIRED header"
    (@("# Design", "", "Status: LOCKED", $reqLine, "", "## Requirements", "- R1: a", $noLine) -join "`n") | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $oc = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($oc -match 'Security review: REQUIRED and not done') "a body NOT-REQUIRED line overrode the REQUIRED header"
  } finally { Remove-Sandbox $sb }

  # the agent, and the two commands that must route to / gate on it
  $a = Get-Content (Join-Path $kit "global\agents\security-agent.md") -Raw
  Assert ($a -match 'web_search' -and $a -match 'ingest_url') "security-agent cannot reach current guidance"
  Assert ($a -match '6 months') "security-agent has no recency requirement - the whole point is checking dates"
  Assert ($a -match 'You do not flip the') "security-agent may set its own DONE header"
  Assert ($a -match 'do not write code|You do not write code') "security-agent is not held to decisions-only"
  $d = Get-Content (Join-Path $kit "global\commands\design.md") -Raw
  Assert ($d -match 'security-agent') "/design never spawns it"
  Assert ($d -match 'StaleDays 180') "/design does not tighten source recency for security"
  $b = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  Assert ($b -match 'Gate 2b') "/build has no security gate"
  Assert ($b -match 'ABSENT') "/build would block an older project that predates the header"
}

Test-Case "duplicate unit ids are reported (a regenerated file appended, not replaced)" {
  # Real corruption nothing caught: STORIES.md ended up with every story TWICE (28 headings, 14 distinct
  # ids) and TASKS.md carried a stray "RECOVERED" block. The close was clean, so the ratchet baselined the
  # doubled counts as its floor - and the later repair then looked like a regression. An id appearing twice
  # is never right, and it is a grep.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    @("# Stories","",
      "### Story S1: One   (Epic E1) <!-- Status: DONE -->","",
      "### Story S2: Two   (Epic E1) <!-- Status: TODO -->","",
      "### Story S1: One   (Epic E1) <!-- Status: DONE -->","") | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    @("# Tasks","","## Tasks","",
      "### [x] T1.1 - a   (Story S1)","- **Goal:** x","",
      "### [ ] T2.1 - b   (Story S2)","- **Goal:** y","",
      "### [x] T1.1 - a   (Story S1)","- **Goal:** x","") | Set-Content "$p\docs\TASKS.md" -Encoding UTF8

    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") `
              -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "-Findings exited $LASTEXITCODE"
    Assert ($out -match '\[scribe\] DUPLICATE story id S1 - appears 2x') "a duplicated story id was not reported:`n$out"
    Assert ($out -match '\[taskmap\] DUPLICATE task id T1\.1 - appears 2x') "a duplicated task id was not reported:`n$out"
    Assert ($out -match 'lines \d+, \d+') "it did not say WHERE the duplicates are"
    Assert ($out -notmatch 'DUPLICATE story id S2') "a non-duplicated id was flagged"

    # and a clean doc set must produce none of it
    @("# Stories","","### Story S1: One   (Epic E1) <!-- Status: DONE -->","",
      "### Story S2: Two   (Epic E1) <!-- Status: TODO -->","") | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    @("# Tasks","","## Tasks","","### [x] T1.1 - a   (Story S1)","- **Goal:** x","",
      "### [ ] T2.1 - b   (Story S2)","- **Goal:** y","") | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    $clean = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") `
                -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($clean -notmatch 'DUPLICATE') "it invented duplicates on a clean doc set:`n$clean"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the corpus has a SHELL door, and it degrades instead of dying" {
  # Nine graded runs called search_datasheets ZERO times while calling shell commands constantly - one run
  # used doc-stats 17 times and Bash 94. Prose preferring an MCP tool has been in three agent files the
  # whole time and never worked once. So the same corpus gets a shell entrance.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`n### C9: IIIF conformance`n- **Decision:** tile sizes are 512 by default." |
      Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $df = Join-Path $kit "docs-find.ps1"
    Assert (Test-Path $df) "docs-find.ps1 is missing"
    Assert (Test-Path (Join-Path $kit "docs-find.cmd")) "docs-find has no .cmd wrapper"

    # FORCE the degrade instead of assuming the box lacks Ollama. This case used to read "this box has no
    # Ollama, so semantic search cannot run" - true on CI, false on any dev machine that actually runs the
    # models this kit is built around. There it PASSED VACUOUSLY in reverse: semantic search succeeded, no
    # fallback was printed, and the assertion that it announced a fallback failed - reporting a defect in
    # docs-find.ps1 that did not exist, while never once exercising the degrade path on CI's behalf either.
    # Pointing OLLAMA_HOST at a dead port makes the embedding call fail on EVERY box (Rag.cs:92 reads it),
    # so the fallback branch is tested deterministically rather than environmentally.
    $prevHost = $env:OLLAMA_HOST
    try {
      $env:OLLAMA_HOST = "http://127.0.0.1:1"
      $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $df -ProjectDir $p "tile sizes" 2>&1 | Out-String)
      Assert ($out -match 'tile sizes|512') "it returned nothing when semantic search was unavailable:`n$out"
      Assert ($out -match 'literal scan|semantic search unavailable') "it did not say it had fallen back"

      # a query with no match must say so rather than returning noise
      & powershell -NoProfile -ExecutionPolicy Bypass -File $df -ProjectDir $p "zzzznotpresentzzzz" 2>&1 | Out-Null
      Assert ($LASTEXITCODE -eq 1) "a no-match query did not exit non-zero"
    } finally {
      if ($null -eq $prevHost) { Remove-Item Env:\OLLAMA_HOST -ErrorAction SilentlyContinue }
      else { $env:OLLAMA_HOST = $prevHost }
    }

    # And with the real backend reachable it must still answer - the normal path, only when it is testable.
    if (Test-Path (Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe")) {
      $live = ""
      try { $live = (Invoke-WebRequest -Uri "http://localhost:11434/api/tags" -TimeoutSec 3 -UseBasicParsing 2>$null).Content } catch { }
      if ($live) {
        $ok = (& powershell -NoProfile -ExecutionPolicy Bypass -File $df -ProjectDir $p "tile sizes" 2>&1 | Out-String)
        Assert ($ok -match 'tile sizes|512') "semantic search was reachable but the shell door still returned nothing:`n$ok"
      }
    }

    # and the agents that need it must point at it
    foreach ($a in @("global\agents\dev-agent.md","global\agents\qa-agent.md","global\commands\build.md")) {
      Assert ((Get-Content (Join-Path $kit $a) -Raw) -match 'docs-find') "$a does not offer the shell door"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "docs-find NEVER creates a real directory at an unrewritten .mcp.json placeholder" {
  # R35, found via self-hosting: this KIT's OWN .mcp.json (committed with the unrewritten dev-path
  # placeholder - install.ps1 rewrites it only on a real install, never for the kit's own self-hosted repo)
  # sent docs-find.ps1 chasing LOCALTOOLS_DOCS_DIR to a path that does not exist on this machine. Unlike
  # close-unit.ps1/doc-stats.ps1 (which both guard this with -and (Test-Path $d)), docs-find.ps1 only
  # checked `if ($d)` - truthy, not real - so it set $env:LOCALTOOLS_DOCS_DIR to the bogus path and invoked
  # local-tools.exe, whose Rag.cs unconditionally Directory.CreateDirectory()s the docs dir AND its .index
  # subfolder. That created a real, empty directory tree OUTSIDE any project, on the real machine - which
  # then went on to hijack close-unit's own (correctly guarded) path resolution on a LATER run, because
  # once the bogus path exists, Test-Path stops distinguishing "really configured" from "leaked by a bug".
  if (-not (Test-Path (Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"))) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`n### C9: marker`n- **Decision:** the real project docs dir was used, per this text." |
      Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    # a bogus LOCALTOOLS_DOCS_DIR, shaped exactly like an unrewritten dev-path placeholder - a path that
    # does NOT exist and must NEVER get created just by being read.
    $bogus = Join-Path $sb "bogus-unrewritten-placeholder\docs"
    Assert (-not (Test-Path $bogus)) "test setup problem: the bogus path already exists"
    @{ mcpServers = @{ 'local-tools' = @{ command = "local-tools.exe"; env = @{ LOCALTOOLS_DOCS_DIR = $bogus } } } } |
      ConvertTo-Json -Depth 10 | Set-Content "$p\.mcp.json" -Encoding UTF8

    $df = Join-Path $kit "docs-find.ps1"
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $df -ProjectDir $p "marker" 2>&1 | Out-String)

    Assert (-not (Test-Path $bogus)) "docs-find created a REAL directory at the unrewritten placeholder path - the exact R35 leak this test guards against:`n$out"
    Assert ($out -match 'marker|C9') "docs-find did not fall back to the PROJECT'S OWN docs dir when the configured LOCALTOOLS_DOCS_DIR did not exist:`n$out"
  } finally { Remove-Sandbox $sb }
}

function New-S19Fixture([string]$sb, [int]$nStories) {
  # project with DESIGN + $nStories stories + 1 task; returns the project dir
  $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
  "# Design`n`n### C9: marker`n- **Decision:** the real project docs dir was used, per this text." |
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
  $st = "# Stories`n"
  for ($i = 1; $i -le $nStories; $i++) { $st += "`n### Story S${i}: S$i   <!-- Status: TODO -->`n" }
  $st | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
  "# Task map`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
  return $p
}
function Set-S19Override([string]$p, [string]$dir) {
  @{ mcpServers = @{ 'local-tools' = @{ command = "local-tools.exe"; env = @{ LOCALTOOLS_DOCS_DIR = $dir } } } } |
    ConvertTo-Json -Depth 10 | Set-Content "$p\.mcp.json" -Encoding UTF8
}

Test-Case "S19 AC1: doc-stats ignores an EMPTY LOCALTOOLS_DOCS_DIR with a WARN and reads the project's docs" {
  $sb = New-Sandbox
  try {
    $p = New-S19Fixture $sb 2
    $empty = Join-Path $sb "emptydocs"; New-Item -ItemType Directory -Force $empty | Out-Null
    Set-S19Override $p $empty
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p 2>&1 | Out-String)
    Assert ($out -match 'WARN: ignoring LOCALTOOLS_DOCS_DIR') "no WARN line for an empty override:`n$out"
    Assert ($out.Contains($empty)) "WARN does not name the empty dir:`n$out"
    Assert ($out -match 'stories\s*:\s*0/2 done') "doc-stats did not report the project's own 2 stories:`n$out"
    Assert (@(Get-ChildItem -Force $empty).Count -eq 0) "the empty override dir was written to"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S19 AC2: doc-stats honours a LOCALTOOLS_DOCS_DIR that holds STORIES.md (no WARN)" {
  $sb = New-Sandbox
  try {
    $p = New-S19Fixture $sb 2
    $ov = Join-Path $sb "overridedocs"; New-Item -ItemType Directory -Force $ov | Out-Null
    "# Stories`n`n### Story S1: a   <!-- Status: TODO -->`n`n### Story S2: b   <!-- Status: TODO -->`n`n### Story S3: c   <!-- Status: TODO -->" |
      Set-Content "$ov\STORIES.md" -Encoding UTF8
    Set-S19Override $p $ov
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p 2>&1 | Out-String)
    Assert (-not ($out -match 'WARN: ignoring')) "a valid override was ignored:`n$out"
    Assert ($out -match 'stories\s*:\s*0/3 done') "counts did not come from the override (expected 3 stories):`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S19 AC3: docs-find ignores an EMPTY LOCALTOOLS_DOCS_DIR with a WARN and still finds project docs" {
  if (-not (Test-Path (Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"))) { Skip-Case "local-tools.exe not built (docs-find AC3 case did not run)" -NeedsBuild }
  $sb = New-Sandbox
  try {
    $p = New-S19Fixture $sb 1
    $empty = Join-Path $sb "emptydocs"; New-Item -ItemType Directory -Force $empty | Out-Null
    Set-S19Override $p $empty
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "docs-find.ps1") -ProjectDir $p "marker" 2>&1 | Out-String)
    Assert ($out -match 'WARN: ignoring LOCALTOOLS_DOCS_DIR') "docs-find printed no WARN for an empty override:`n$out"
    Assert ($out -match 'marker|C9') "docs-find did not find the marker in the project docs:`n$out"
    Assert (@(Get-ChildItem -Force $empty).Count -eq 0) "docs-find created something inside the empty override dir"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S19: doc-stats/docs-find/close-unit/dad-doctor use Resolve-DocsDir; corpus.ps1 does not" {
  foreach ($f in @("doc-stats.ps1", "docs-find.ps1", "close-unit.ps1", "dad-doctor.ps1")) {
    Assert ((Get-Content (Join-Path $kit $f) -Raw) -match 'Resolve-DocsDir') "$f does not reference Resolve-DocsDir"
  }
  Assert (-not ((Get-Content (Join-Path $kit "corpus.ps1") -Raw) -match 'Resolve-DocsDir')) "corpus.ps1 references Resolve-DocsDir (it is deliberately exempt)"
}

Test-Case "close-unit RECORDS the commands that worked (RECIPES stops being empty)" {
  # docs\RECIPES.md was designed as a proven-commands log agents append to on success. After nine runs on a
  # real project it held 18 lines - the bare template, zero entries. Meanwhile runs kept emitting broken
  # shell (one used bash syntax with a two-segment-wrong path and lost the turn). So the close-out writes it.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Task map`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [ ] T1.2 - b   (Story S1)`n- **Goal:** y" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``exit 0``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Copy-Item (Join-Path $kit "templates\_common\docs\RECIPES.md") "$p\docs\RECIPES.md"
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "a" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the close failed"
    $r = Get-Content "$p\docs\RECIPES.md" -Raw
    Assert ($r -match 'Verified by close-unit') "no verified-commands section was written"
    Assert ($r -match 'exit 0') "the command that actually ran was not recorded"

    # a second close must NOT duplicate the same rows
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.2 -Title "b" -ProjectDir $p -NoReindex | Out-Null
    $r2 = Get-Content "$p\docs\RECIPES.md" -Raw
    Assert ((([regex]::Matches($r2, 'Verified by close-unit')).Count -eq 1)) "the section was written twice"
    Assert ((([regex]::Matches($r2, '\| ``exit 0`` \| build')).Count -le 1)) "the same command was recorded twice"
  } finally { Remove-Sandbox $sb }
}

Test-Case "RECIPES ships pre-loaded with the traps, instead of one delete-me example" {
  # close-unit records the commands THIS project verified, which is worth nothing on day one - and day one
  # is exactly when a model writes `&&` into PowerShell 5.1 and loses the turn. So the template ships the
  # traps that have actually broken a run of this kit. Every one PARSED and then misbehaved, which is why
  # "it ran without a syntax error" is not evidence.
  $r = Get-Content (Join-Path $kit "templates\_common\docs\RECIPES.md") -Raw
  Assert ($r -match '(?m)^## Kit-seeded') "the template has no seeded section - a new project starts with no command cache"
  Assert ($r -match 'do not delete') "the seeded section is not marked as keep-me, so /tidy will treat it as the example entry"
  foreach ($t in @('git commit -F', 'UTF8Encoding\(\$false\)', "The term 'if' is not recognized",
                   '@\(Get-Something', 'Test-Path ""', '&&')) {
    Assert ($r -match $t) "the seeded traps do not cover: $t"
  }
  # Each entry must carry the SAME fields close-unit writes, or the doc is two formats and agents parse neither.
  $seeded = ($r -split '(?m)^## Kit-seeded')[1]
  foreach ($field in @('\*\*Command:\*\*','\*\*Does:\*\*','\*\*When:\*\*','\*\*Gotcha:\*\*','\*\*Verified:\*\*')) {
    Assert ((([regex]::Matches($seeded, $field)).Count -ge 6)) "seeded entries are missing the $field field"
  }
  # A dated 'Verified:' is the whole point - an undated claim is the prose gate this kit exists to replace.
  Assert (-not ($seeded -match 'Verified:\s*<YYYY')) "a seeded entry still has a placeholder date"
}

Test-Case "recover-lost finds what vanished, and knows MOVED from LOST" {
  # The generic shape: a change removed far more than it added, the result still compiles, nothing looks
  # broken. Recovery has to work at the level of NAMED UNITS - a whole-file revert would also discard
  # everything the change ADDED (on the real incident: a test fixture and two correct fixes).
  # And "sensible" means not restoring a unit that merely MOVED - on that same incident 3 of 15 had been
  # relocated to another file, and putting them back would have duplicated them.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    $body = (1..6 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$body`r`n    [Fact]`r`n    public void Relocated() { }`r`n}" |
      Set-Content "$p\tests\A.cs" -Encoding UTF8
    "public class Other {`r`n}" | Set-Content "$p\tests\B.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $sha = (git rev-parse HEAD | Out-String).Trim()
    $ErrorActionPreference = $prev; Pop-Location

    # the rewrite: A.cs keeps one old test, GAINS a new one, loses five - and Relocated moves to B.cs
    "public class T {`r`n    [Fact]`r`n    public void Case1() { }`r`n    [Fact]`r`n    public void BrandNew() { }`r`n}" |
      Set-Content "$p\tests\A.cs" -Encoding UTF8
    "public class Other {`r`n    [Fact]`r`n    public void Relocated() { }`r`n}" | Set-Content "$p\tests\B.cs" -Encoding UTF8

    $rl = Join-Path $kit "recover-lost.ps1"
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rl -ProjectDir $p -Since $sha 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "loss was not detected"
    foreach ($n in @('Case2','Case3','Case4','Case5','Case6')) {
      Assert ($out -match $n) "genuinely lost unit $n was not reported:`n$out"
    }
    Assert ($out -match 'moved elsewhere') "it did not separate moved from lost"
    Assert ($out -match 'Relocated') "the moved unit was not identified"
    # a unit that moved must NOT be listed as GONE - restoring it would duplicate it
    $goneBlock = [regex]::Match($out, '(?s)GONE.*?(moved elsewhere|Report only)').Value
    Assert ($goneBlock -notmatch 'Relocated') "a MOVED unit was listed as gone - a restore would duplicate it"
    Assert ($out -notmatch 'BrandNew') "an ADDED unit was reported as lost"

    # -Restore keeps what arrived and hands back the old content to reconcile
    & powershell -NoProfile -ExecutionPolicy Bypass -File $rl -ProjectDir $p -Since $sha -Restore | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-Restore failed"
    $after = Get-Content "$p\tests\A.cs" -Raw
    Assert ($after -match 'BrandNew') "the restore destroyed what the change ADDED"
    Assert ($after -match 'RECOVERED from') "no recovery marker was written"
    Assert ($after -match 'Case5') "the vanished content was not returned"
    # commented out on purpose - it is a starting point, not a merge
    Assert ($after -match '(?s)/\*.*Case5') "recovered content was pasted live instead of commented for review"

    # nothing to do on a clean tree
    $clean = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rl -ProjectDir $p -Since HEAD 2>&1 | Out-String)
    Assert ($clean -match 'nothing named has vanished' -or $LASTEXITCODE -eq 0) "it invented a loss on a clean comparison"

    # and the three places that must point at it
    Assert ((Get-Content (Join-Path $kit "ratchet.ps1") -Raw) -match 'recover-lost') "ratchet does not point at the recovery tool"
    Assert ((Get-Content (Join-Path $kit "close-unit.ps1") -Raw) -match 'recover-lost') "close-unit does not point at it"
    Assert ((Get-Content (Join-Path $kit "global\commands\build.md") -Raw) -match 'recover-lost') "/build does not route to it"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S31 AC4: recover-lost reports a deleted method with an EMPTY body as GONE" {
  # The method pattern's parameter list used [^;]*, which spans newlines: in a file of `{ }` methods with
  # no `;` it ran from the first `(` to the LAST `)`, so only Case1 was recorded and a deleted Case3 was
  # never reported. Deliberately NO `;` anywhere in this fixture (the S30 AC7 neighbour has them).
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    $lines = (1..6 | ForEach-Object { "    [Fact] public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$lines`r`n}" | Set-Content "$p\tests\A.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $sha = (git rev-parse HEAD | Out-String).Trim()
    $ErrorActionPreference = $prev; Pop-Location

    $lines5 = (1..6 | Where-Object { $_ -ne 3 } | ForEach-Object { "    [Fact] public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$lines5`r`n}" | Set-Content "$p\tests\A.cs" -Encoding UTF8

    $rl = Join-Path $kit "recover-lost.ps1"
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rl -ProjectDir $p -Since $sha 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "the deleted empty-bodied method was not detected (exit $LASTEXITCODE):`n$out"
    $goneBlock = [regex]::Match($out, '(?s)GONE.*').Value
    Assert ($goneBlock -match 'Case3') "Case3 was not named in a GONE block:`n$out"
    Assert ($out -notmatch 'nothing named has vanished') "it said nothing vanished though Case3 was deleted:`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "a shrink comes with a RUNNABLE recovery, not just a complaint" {
  # "Restore it (git has it)" is true and useless - the same unresolvable-advice defect the stop guard
  # shipped with in 0.12.0, repeated. Recovery needs the FILE and the COMMIT, and the count alone has
  # neither. The baseline now records the commit it was taken at, so the restore command can be exact.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    $tests = (1..15 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$tests`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $sha = (git rev-parse HEAD | Out-String).Trim()
    $ErrorActionPreference = $prev; Pop-Location

    $r = Join-Path $kit "ratchet.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    $base = Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json
    Assert ($base.commit -eq $sha) "the baseline did not record the commit it was taken at"

    # the runD shape: the file survives and parses, it just has 14 fewer tests
    "public class T {`r`n    [Fact]`r`n    public void OnlyOne() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "the shrink was not caught"
    Assert ($out -match 'WHAT WAS REMOVED') "it did not offer a recovery"
    Assert ($out -match 'tests[\\/]ApiTests\.cs') "it did not name the file that lost the tests:`n$out"
    Assert ($out -match '\(15 -> 1 test') "it did not say how many were lost from that file"
    # the command must be runnable as printed: real sha, real path, real redirect
    Assert ($out -match "git show $sha[:]tests[\\/]ApiTests\.cs > ") "no runnable restore command:`n$out"
    Assert ($out -match 'RECONCILE') "it did not warn that the rest of the change may be worth keeping"

    # and running the printed command must actually put the tests back
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $restored = (git show "$sha`:tests/ApiTests.cs" | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    Assert (@([regex]::Matches($restored, '\[Fact\]')).Count -eq 15) "the recovery command does not return the 15 tests"

    # /build must ROUTE a shrink to recovery, and know it is not the same as a mangled file
    $b = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
    Assert ($b -match 'recovery, not a retry') "/build does not route a shrink to recovery"
    Assert ($b -match 'NOT "mangled"') "/build does not distinguish a shrink from a mangled file"
    Assert (([regex]::Matches($b, 'recovery, not a retry')).Count -eq 1) "the recovery guidance is duplicated in build.md"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S30 AC1/AC3/AC4: converting [Fact] to a derived attribute keeps the ratchet count, Find-ShrunkFiles stays silent, a real removal still trips" {
  # gdn1 field report: [Fact] -> [RealIpfsFact] (class RealIpfsFactAttribute : FactAttribute) read as 228 -> 219.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    "public class RealIpfsFactAttribute : FactAttribute { }" | Set-Content "$p\tests\Attr.cs" -Encoding UTF8
    $mk = { param([string]$attr, [int]$n) "public class T {`r`n" + ((1..$n | ForEach-Object { "    [$attr]`r`n    public void Case$_() { }" }) -join "`r`n") + "`r`n}" }
    (& $mk "Fact" 10) | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $r = Join-Path $kit "ratchet.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    $base = Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json
    Assert ($base.tests -eq 10) "the baseline did not count the 10 [Fact] methods (got $($base.tests))"

    # the conversion: same 10 methods, a derived attribute
    (& $mk "RealIpfsFact" 10) | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "converting to a derived attribute was reported as a shrink:`n$out"
    Assert ($out -notmatch 'WHAT WAS REMOVED') "Find-ShrunkFiles reported a removal for a pure attribute conversion:`n$out"
    $js = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Json 2>&1 | Out-String)
    $cur = ($js | ConvertFrom-Json).current
    Assert ($cur.tests -eq 10) "the derived-attribute methods were not counted (current.tests = $($cur.tests), want 10)"

    # a real removal still trips: 3 of the 10 gone, the rest still [RealIpfsFact]
    (& $mk "RealIpfsFact" 7) | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $out2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "removing 3 derived-attribute tests was not caught:`n$out2"
    Assert ($out2 -match 'tests: 10 -> 7') "the drop was not reported with its numbers:`n$out2"
    Assert ($out2 -match 'ApiTests\.cs') "the shrunk file was not named:`n$out2"
    Assert ($out2 -match '\(10 -> 7 test') "the per-file count did not use the derived attribute (want 10 -> 7):`n$out2"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S30 AC2: derived attribute variants are counted, comment/string mentions are not" {
  # Declared in REVERSE order (D before B before A) so a single discovery pass cannot resolve the chain.
  if (-not [bool](Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    @("public class D : B { }",
      "public class B : A { }",
      "public class A : FactAttribute { }",
      "public class C : Xunit.TheoryAttribute { }",
      "public class Tests {",
      "    [A(Skip=""x"")]",
      "    public void M1() { }",
      "    [BAttribute]",
      "    public void M2() { }",
      "    [Trait(""a"",""b""), C]",
      "    public void M3() { }",
      "    [D]",
      "    public void M4() { }",
      "    [Fact]",
      "    public void M5() { }",
      "    [A] [B] public void Two() { }",
      "}") | Set-Content "$p\tests\Variants.cs" -Encoding UTF8
    @("// class Fake : FactAttribute",
      "public class Other {",
      "    var s = ""class Fake2 : FactAttribute { }"";",
      "    [Fake]",
      "    public void F1() { }",
      "    [Fake2]",
      "    public void F2() { }",
      "}") | Set-Content "$p\tests\Mentions.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $r = Join-Path $kit "ratchet.ps1"
    $js = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Json 2>&1 | Out-String)
    $cur = ($js | ConvertFrom-Json).current
    # lines carrying a counted marker: [A(Skip)] [BAttribute] [Trait,C] [D] = 4 variants, [Fact] = 1,
    # "[A] [B]" = 1 (one line, counted once); [Fake]/[Fake2] and the class declarations = 0.  Total 6.
    Assert ($cur.tests -eq 6) "expected 6 counted test lines, got $($cur.tests)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S30 AC5: a discovery error falls back to the base markers with a note and the same exit code" {
  if (-not [bool](Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  $hadEnv = Test-Path Env:DAD_RATCHET_FAIL_DISCOVERY
  $oldEnv = $env:DAD_RATCHET_FAIL_DISCOVERY
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    "public class RealIpfsFactAttribute : FactAttribute { }" | Set-Content "$p\tests\Attr.cs" -Encoding UTF8
    $body = (1..5 | ForEach-Object { "    [RealIpfsFact]`r`n    public void Real$_() { }" }) -join "`r`n"
    "public class T {`r`n$body`r`n    [Fact]`r`n    public void Plain() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $r = Join-Path $kit "ratchet.ps1"
    $env:DAD_RATCHET_FAIL_DISCOVERY = "1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    $plain = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    $plainCode = $LASTEXITCODE
    Assert ($plainCode -eq 0) "an unchanged baseline taken with the failure flag was not exit 0:`n$plain"
    $js = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Json 2>&1 | Out-String)
    $jsCode = $LASTEXITCODE
    # the note is printed by Write-Host BEFORE the JSON; parse from the first line that starts with '{'
    Assert ($js -match 'attribute discovery failed') "no note about the failed discovery:`n$js"
    $lines = @($js -split "`r?`n")
    $first = 0; while ($first -lt $lines.Count -and $lines[$first] -notmatch '^\s*\{') { $first++ }
    Assert ($first -lt $lines.Count) "no JSON in the output:`n$js"
    $cur = (($lines[$first..($lines.Count - 1)] -join "`n") | ConvertFrom-Json).current
    Assert ($cur.tests -eq 1) "the fallback did not count the base markers only (current.tests = $($cur.tests), want 1)"
    Assert ($jsCode -eq $plainCode) "the exit code changed under the fallback ($jsCode vs $plainCode)"
  } finally {
    if ($hadEnv) { $env:DAD_RATCHET_FAIL_DISCOVERY = $oldEnv } else { Remove-Item Env:DAD_RATCHET_FAIL_DISCOVERY -ErrorAction SilentlyContinue }
    Remove-Sandbox $sb
  }
}

Test-Case "S30 AC6: close-unit -AcceptShrink -Reason puts a Shrink-accepted trailer in the commit; -AcceptShrink alone is REFUSED (0.60.0); -Reason without a shrink is ignored with a note" {
  if (-not [bool](Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\tests" | Out-Null
    # T1.5 stays open so the story never closes (a story close would demand more evidence than this case needs)
    $tl = @("# Task map","","## Tasks","")
    foreach ($n in 1..5) { $tl += @("### [ ] T1.$n - u$n   (Story S1)","- **Goal:** x","") }
    $tl | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $tests = (1..10 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$tests`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    # clean close records the baseline (10)
    $o1 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "u1" -ProjectDir $p -NoReindex 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "the first clean close failed:`n$o1"
    Assert (Test-Path "$p\.claude\.dad-ratchet.json") "no baseline recorded:`n$o1"
    Assert ($o1 -notmatch '-Reason ignored') "a plain close printed the ignored-Reason note:`n$o1"

    # (a) shrink to 5, accepted WITH a reason (extra spaces get flattened)
    $five = (1..5 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$five`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $o2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.2 -Title "u2" -ProjectDir $p -NoReindex -AcceptShrink -Reason "obsolete suite   removed by decision" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "-AcceptShrink -Reason did not close:`n$o2"
    Assert (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.2' -Quiet) "T1.2 was not ticked:`n$o2"
    $body2 = (git -C $p log -1 --format=%B | Out-String)
    Assert ($body2 -match 'Shrink-accepted: obsolete suite removed by decision \(human\)') "no Shrink-accepted trailer in the commit body:`n$body2`n$o2"
    Assert ($o2 -notmatch 'no -Reason') "the no-reason warning fired although a reason was given:`n$o2"
    $glog = @(Get-Content "$p\grades\gates-log.jsonl" -Encoding UTF8)
    Assert ($glog.Count -gt 0 -and $glog[-1] -match 'shrink accepted' -and $glog[-1] -match 'obsolete suite removed by decision') "gate-log last line does not carry the accepted shrink and reason:`n$($glog[-1])"

    # (b) shrink to 2, -AcceptShrink WITHOUT a reason: REFUSED since 0.60.0 (it used to warn and close;
    #     a real gate log showed five ratchet blocks each followed seconds later by a reason-less accept)
    "public class T {`r`n    [Fact]`r`n    public void A() { }`r`n    [Fact]`r`n    public void B() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    foreach ($weak in @(@(), @("-Reason", "ok"))) {
      $o3 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.3 -Title "u3" -ProjectDir $p -NoReindex -AcceptShrink @weak 2>&1 | Out-String)
      Assert ($LASTEXITCODE -eq 1) "-AcceptShrink with no real reason ($($weak -join ' ')) closed the unit:`n$o3"
      Assert ($o3 -match 'NEEDS A REASON') "the refusal does not say a reason is needed:`n$o3"
    }
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.3' -Quiet)) "T1.3 was ticked by a reason-less -AcceptShrink"
    $body3 = (git -C $p log -1 --format=%B | Out-String)
    Assert ($body3 -notmatch 'T1\.3') "a T1.3 commit landed without a reason:`n$body3"
    $base = Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json
    Assert ($base.tests -eq 5) "the baseline was lowered by a refused, reason-less acceptance ($($base.tests))"
    $glog3 = @(Get-Content "$p\grades\gates-log.jsonl" -Encoding UTF8)
    Assert ($glog3[-1] -match '"decision":"block"' -and $glog3[-1] -match 'without a recorded -Reason') "the refusal was not logged as a block:`n$($glog3[-1])"
    # put the five tests back so (c) starts from a surface that has not shrunk
    "public class T {`r`n$five`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8

    # (c) nothing shrank, -Reason given: ignored with a note, no trailer
    $o4 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.4 -Title "u4" -ProjectDir $p -NoReindex -Reason "x" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "a close with an unused -Reason failed:`n$o4"
    Assert ($o4 -match '-Reason ignored') "no note that -Reason was ignored:`n$o4"
    $body4 = (git -C $p log -1 --format=%B | Out-String)
    Assert ($body4 -match 'T1\.4') "the T1.4 commit did not land:`n$body4"
    Assert ($body4 -notmatch 'Shrink-accepted:') "a trailer was written although nothing shrank:`n$body4"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S30 AC7: recover-lost reports nothing lost when an attribute is converted but every method name stays" {
  if (-not [bool](Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\tests" | Out-Null
    # Method bodies carry a ';' on purpose: Get-Units' method pattern uses [^;]* inside the parens, so
    # empty bodies like "{ }" let one match swallow the following methods and only Case1 would be seen.
    function Write-Cases([string]$attr, [int]$count) {
      $m = (1..$count | ForEach-Object { "    [$attr]`r`n    public void Case$_()`r`n    {`r`n        var x = $_;`r`n    }" }) -join "`r`n"
      "public class T {`r`n$m`r`n}" | Set-Content "$p\tests\A.cs" -Encoding UTF8
    }
    Write-Cases "Fact" 6
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $sha = (git rev-parse HEAD | Out-String).Trim()
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($sha -match '^[0-9a-f]{40}$') "the base commit was not made: $sha"

    # convert: same six names, new attribute, plus the attribute class in a new file
    Write-Cases "RealIpfsFact" 6
    "public class RealIpfsFactAttribute : FactAttribute { }" | Set-Content "$p\tests\Attr.cs" -Encoding UTF8
    $rl = Join-Path $kit "recover-lost.ps1"
    $o1 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rl -ProjectDir $p -Since $sha 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "recover-lost flagged a pure attribute conversion (exit $LASTEXITCODE):`n$o1"
    Assert ($o1 -match 'nothing named has vanished') "no 'nothing named has vanished' line:`n$o1"
    Assert ($o1 -notmatch 'GONE') "a GONE block appeared for a pure attribute conversion:`n$o1"
    foreach ($n in 1..6) { Assert ($o1 -notmatch "Case$n\b") "Case$n was named in the output of a pure conversion:`n$o1" }

    # control: drop Case6 and the same call must fail and name it (proves the case can fail)
    Write-Cases "RealIpfsFact" 5
    $o2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $rl -ProjectDir $p -Since $sha 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "recover-lost did not exit 1 after Case6 was removed (exit $LASTEXITCODE):`n$o2"
    Assert ($o2 -match 'GONE' -and $o2 -match '-\s+Case6\b') "Case6 was not reported as GONE:`n$o2"
    Assert ($o2 -notmatch 'nothing named has vanished') "the clean line printed although Case6 vanished:`n$o2"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the ratchet refuses a SHRINKING verification surface" {
  # The trap every other gate left open: they ask "is X OK now?", which is satisfied by DELETING X.
  # A run rewrote ImageApiControllerTests.cs to add a fixture; 15 of 16 tests did not survive. Every gate
  # went green - build passed, tests RAN (11 > 0), tests PASSED (8), tree clean - because none of them
  # compared against what was there before. Five surfaces were open; all are covered here.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"
    New-Item -ItemType Directory -Force "$p\docs","$p\tests","$p\grades" | Out-Null
    @("# Design","","Status: LOCKED","","- R1: one","- R2: two","","### C9: conformance","- **Decision:** x") |
      Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    @("# Stories","","### Story S1: One <!-- Status: TODO -->","","### Story S2: Two <!-- Status: TODO -->") |
      Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    @("# Tasks","","### [ ] T1.1 - a  (Story S1)","","### [ ] T2.1 - b  (Story S2)") |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    @("# Project: t","","## Build / test","- Build: ``exit 0``","- Test:  ``exit 0``") |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $tests = (1..15 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$tests`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    ("x" * 900) | Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8

    $r = Join-Path $kit "ratchet.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    Assert (Test-Path "$p\.claude\.dad-ratchet.json") "no baseline was written"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "an unchanged project was reported as shrinking"

    # THE runD FAILURE, exactly: rewrite the test file down to one test
    "public class T {`r`n    [Fact]`r`n    public void OnlyOne() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "deleting 14 tests was not caught"
    Assert ($out -match 'tests: 15 -> 1') "the drop was not reported with its numbers:`n$out"

    # the other four surfaces
    @("# Design","","Status: LOCKED","","- R1: one") | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8   # C9 + R2 gone
    @("# Stories","","### Story S1: One <!-- Status: TODO -->") | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    @("# Project: t","","## Build / test","- Test:  ``exit 0``") | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $out2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    foreach ($k in @('requirements','contracts','stories','hasBuildCommand')) {
      Assert ($out2 -match "$k[: ].*->") "a drop in '$k' was not detected:`n$out2"
    }
    # deleting the Build: line is the nastiest one - it makes close-unit close WITHOUT verification
    Assert ($out2 -match 'hasBuildCommand: 1 -> 0') "losing CLAUDE.md's Build command was not caught"
  } finally { Remove-Sandbox $sb }
}

# S47 AC6: the kit's own suite was outside its own ratchet. ratchet.ps1 scanned *.cs, *.py, *.js and the
# like for [Fact], def test_, it( - never .ps1 - so this repo's tests row read 187 while this file held
# 308 cases, and the row did not move when a case was added (so it would not have moved for a deleted one).
Test-Case "S47 AC6: the ratchet counts Test-Case definitions in a .ps1 suite - adding one raises the count, removing one is a shrink" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"
    New-Item -ItemType Directory -Force "$p\docs","$p\_tmp" | Out-Null
    @("# Project: t","","## Build / test","- Build: ``exit 0``","- Test:  ``exit 0``") |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    # Every fixture line sits inside a string that starts MID-line here, so the fixtures of this case do
    # not count as cases of this file. Three definitions (one indented, one single-quoted); the function
    # definition, the commented-out line and the mid-line mention are NOT definitions.
    $defs = @('Test-Case "one" { }', '  Test-Case "two, indented" { }', "Test-Case 'three, single quotes' { }")
    $rest = @('function Test-Case([string]$name, [scriptblock]$body) { & $body }',
              '# Test-Case "not a case" { }',
              'Write-Host ''Test-Case "x"''')
    ($rest + $defs) | Set-Content "$p\tests.ps1" -Encoding ASCII
    # a scratch copy of a suite under _tmp\ is swept at story close - counting it would manufacture a shrink
    (1..5 | ForEach-Object { 'Test-Case "scratch ' + $_ + '" { }' }) | Set-Content "$p\_tmp\copy-of-suite.ps1" -Encoding ASCII
    $commit = {
      if ($haveGit) {
        Push-Location $p
        $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
        if (-not (Test-Path "$p\.git")) { git init -q; git config core.autocrlf false }
        git add -A 2>$null; git -c user.name=t -c user.email=t@t commit -q -m step 2>$null | Out-Null
        $ErrorActionPreference = $prev; Pop-Location
      }
    }
    & $commit

    $r = Join-Path $kit "ratchet.ps1"
    $now = { [int]((& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Json 2>$null) -join "`n" | ConvertFrom-Json).current.tests }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    $base = Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json
    Assert ($base.tests -eq 3) "the baseline did not count the 3 Test-Case definitions in tests.ps1 (got $($base.tests); 0 = .ps1 is not scanned, more than 3 = the comment, the mid-line mention or _tmp\ was counted)"

    # adding a definition raises the count, and a rise is not a shrink
    Add-Content "$p\tests.ps1" 'Test-Case "four" { }' -Encoding ASCII
    & $commit
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0 -and $out -match 'nothing shrank') "adding a definition was not a clean run (exit $LASTEXITCODE):`n$out"
    Assert ($out -match 'tests\s+3 -> 4') "the added definition did not raise the tests row from 3 to 4:`n$out"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null   # what a clean close records

    # removing two definitions is a shrink, attributed to the file that lost them
    ($rest + $defs[2] + 'Test-Case "four" { }') | Set-Content "$p\tests.ps1" -Encoding ASCII
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "deleting two Test-Case definitions was not refused (exit $LASTEXITCODE):`n$out"
    Assert ($out -match 'tests: 4 -> 2') "the drop was not reported with its numbers:`n$out"
    if ($haveGit) { Assert ($out -match 'tests\.ps1\s+\(4 -> 2 test') "the file that lost the definitions was not named with its counts:`n$out" }

    # Pester: It "..." counts in a *.Tests.ps1 file only - 'It' at line start elsewhere is not a test
    $its = @('Describe "thing" {', '  It "does a" { }', "  It 'does b' { }", '  # It "commented out" { }', '}')
    $its | Set-Content "$p\helper.ps1" -Encoding ASCII
    $n = & $now
    Assert ($n -eq 2) "It lines in a file NOT named *.Tests.ps1 were counted (tests = $n, want 2)"
    $its | Set-Content "$p\thing.Tests.ps1" -Encoding ASCII
    $n = & $now
    Assert ($n -eq 4) "the two It definitions in thing.Tests.ps1 did not add 2 (tests = $n, want 4)"
  } finally { Remove-Sandbox $sb }
}

# S47 AC6, review round 2: the .ps1 scan swallowed a read error per file, so a suite file another process
# held open counted as 0 - the ratchet printed a shrink with nothing deleted, and -Update under the same
# lock recorded the LOWER number. The scan now names the file and, for that run, keeps the baseline's tests
# number: no verdict on tests, no lowered baseline, and the close is not stopped. (Letting the error out
# would stop it: close-unit captures the ratchet with 2>&1 under ErrorActionPreference=Stop, and PS 5.1
# makes the first stderr line a terminating error before close-unit's fail-open check is reached.)
Test-Case "S47 AC6: a .ps1 suite that cannot be read is named and not compared - no shrink verdict, -Update does not lower the baseline, a real removal is still caught afterwards" {
  $sb = New-Sandbox
  $fs = $null
  $prev = $ErrorActionPreference
  try {
    $p = Join-Path $sb "proj"
    New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    @("# Project: t","","## Build / test","- Build: ``exit 0``","- Test:  ``exit 0``") |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    (1..3 | ForEach-Object { 'Test-Case "suite ' + $_ + '" { }' }) | Set-Content "$p\suite.ps1" -Encoding ASCII
    (1..2 | ForEach-Object { 'Test-Case "more ' + $_ + '" { }' }) | Set-Content "$p\more.ps1" -Encoding ASCII
    $r = Join-Path $kit "ratchet.ps1"
    $stored = { [int](Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json).tests }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    Assert ((& $stored) -eq 5) "fixture: the baseline did not count the 5 definitions in two files (got $(& $stored))"

    # exclusive: no other process can open the file for reading until the handle is closed
    $fs = [System.IO.File]::Open("$p\suite.ps1", 'Open', 'ReadWrite', 'None')
    $ErrorActionPreference = "Continue"   # should the child write to stderr, 2>&1 must not end the case
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    $code = $LASTEXITCODE
    $upd = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update 2>&1 | Out-String)
    $ErrorActionPreference = $prev
    # case-sensitive: a clean run prints "nothing shrank."
    Assert ($out -cnotmatch 'SHRANK' -and $out -cnotmatch 'DROP') "an unreadable suite file was reported as a shrink although nothing was deleted (exit $code):`n$out"
    Assert ($code -eq 0) "an unreadable suite file stopped the run (exit $code) - close-unit would not close over it:`n$out"
    # a long line may be wrapped, so the file name is looked for with the whitespace taken out
    Assert (($out -replace '\s+', '') -match 'couldnotread.*suite\.ps1') "the run did not name the file it could not read:`n$out"
    Assert ($out -notmatch 'more\.ps1') "a file that WAS read is named as unreadable:`n$out"
    Assert ((& $stored) -eq 5) "-Update under the lock changed the baseline's tests from 5 to $(& $stored) (2 = the unreadable file was recorded as 0):`n$upd"
    Assert ((($upd -replace '\s+', '')).Contains('suite.ps1')) "-Update under the lock did not name the file it could not read:`n$upd"

    # released: the same project counts in full again and is clean ...
    $fs.Dispose(); $fs = $null
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0 -and $out -match 'tests\s+5 -> 5' -and $out -match 'nothing shrank') "the project is not clean at 5 once the file can be read again (exit $LASTEXITCODE):`n$out"
    Assert ($out -notmatch 'could not read') "a readable project still prints the could-not-read line:`n$out"
    # ... and the baseline that was kept still bites: one definition really removed is a shrink
    'Test-Case "more 1" { }' | Set-Content "$p\more.ps1" -Encoding ASCII
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1 -and $out -match 'tests: 5 -> 4') "a definition removed after the lock was not refused against the kept baseline (exit $LASTEXITCODE):`n$out"
  } finally { $ErrorActionPreference = $prev; if ($fs) { $fs.Dispose() }; Remove-Sandbox $sb }
}

Test-Case "close-unit REFUSES to close over a shrink, and only ratchets on success" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\tests" | Out-Null
    "# Task map`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [ ] T1.2 - b   (Story S1)`n- **Goal:** y" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $tests = (1..10 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$tests`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    # first close is clean -> it should RECORD the baseline
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "a" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the first clean close failed"
    Assert (Test-Path "$p\.claude\.dad-ratchet.json") "a clean close did not record the ratchet baseline"

    # now delete half the tests and try to close the next unit
    "public class T {`r`n    [Fact]`r`n    public void One() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.2 -Title "b" -ProjectDir $p -NoReindex 2>&1 | Out-String)
    Assert ($LASTEXITCODE -ne 0) "close-unit closed a unit over deleted tests"
    Assert ($out -match 'SHRANK') "it did not say what was wrong:`n$out"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.2' -Quiet)) "it ticked the task anyway"

    # -AcceptShrink is the deliberate override, and it lowers the bar rather than silently passing
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.2 -Title "b" -ProjectDir $p -NoReindex -AcceptShrink -Reason "deliberate removal, approved by the human in this test" | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-AcceptShrink -Reason did not allow a deliberate removal"
    $base = Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json
    Assert ($base.tests -eq 1) "the baseline was not lowered to the accepted number ($($base.tests))"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit Test-BuildOutputCurrent: lock-blocked build with current output is not killed" {
  $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $kit "close-unit.ps1"), [ref]$null, [ref]$null)
  $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-BuildOutputCurrent' }, $true)
  Assert ($null -ne $fn) "Test-BuildOutputCurrent is not defined in close-unit.ps1"
  . ([scriptblock]::Create($fn.Extent.Text))
  $root = Join-Path $kit "_tmp"; New-Item -ItemType Directory -Force $root | Out-Null
  $d = Join-Path $root ("boc_" + [guid]::NewGuid().ToString("N").Substring(0,8))
  try {
    New-Item -ItemType Directory -Force "$d\src","$d\bin\Release","$d\obj" | Out-Null
    "class A {}" | Set-Content "$d\src\a.cs"; "<Project/>" | Set-Content "$d\p.csproj"
    "x" | Set-Content "$d\bin\Release\app.exe"
    $old = (Get-Date).AddMinutes(-10)
    (Get-Item "$d\src\a.cs").LastWriteTime = $old; (Get-Item "$d\p.csproj").LastWriteTime = $old
    (Get-Item "$d\bin\Release\app.exe").LastWriteTime = (Get-Date).AddMinutes(-5)
    Assert (Test-BuildOutputCurrent "$d\bin\Release\app.exe" $d) "older sources should mean current"
    # a build-output/obj source-looking file that is newer is ignored
    "class G {}" | Set-Content "$d\obj\gen.cs"; "class G {}" | Set-Content "$d\bin\Release\gen.cs"
    Assert (Test-BuildOutputCurrent "$d\bin\Release\app.exe" $d) "newer files under bin/ obj/ must be ignored"
    Assert (-not (Test-BuildOutputCurrent "$d\bin\Release\missing.exe" $d)) "a missing locked file must not be current"
    "class B {}" | Set-Content "$d\src\b.cs"   # now, newer than the exe
    Assert (-not (Test-BuildOutputCurrent "$d\bin\Release\app.exe" $d)) "a newer .cs must mean not current"
  } finally { Remove-Item $d -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case "dad-gates-smoke: skeleton reports SKIP honestly, never a fabricated pass (T8.1)" {
  # T8.2/T8.3/T8.4 replaced the stub Test-*Gate functions one at a time with real provocations - this
  # case keeps asserting the report/exit-code contract itself (parse/ASCII/usage/loud-failure), which
  # holds regardless of which gates are real.
  $gs = Join-Path $kit "dad-gates-smoke.ps1"
  Assert (Test-Path $gs) "dad-gates-smoke.ps1 is missing"
  $errs = $null
  [System.Management.Automation.Language.Parser]::ParseFile($gs, [ref]$null, [ref]$errs) | Out-Null
  Assert ($errs.Count -eq 0) "dad-gates-smoke.ps1 does not parse: $($errs[0].Message)"
  $bad = ([System.IO.File]::ReadAllBytes($gs) | Where-Object { $_ -gt 127 }).Count
  Assert ($bad -eq 0) "dad-gates-smoke.ps1 has $bad non-ASCII byte(s)"

  $gsCmd = Join-Path $kit "dad-gates-smoke.cmd"
  Assert (Test-Path $gsCmd) "dad-gates-smoke.cmd is missing"

  $usage = (& cmd /c "`"$(Join-Path $kit 'dad.cmd')`" 2>&1" | Out-String)
  Assert ($usage -match '(?m)^\s{4,}dad gates-smoke\b') "dad.cmd's usage text does not advertise 'gates-smoke'"

  # -ProjectDir must fail loudly on a bad path, same convention as ratchet.ps1/doc-stats.ps1.
  $bogus = Join-Path $kit "_no_such_project_dir_gates_smoke"
  & powershell -NoProfile -ExecutionPolicy Bypass -File $gs -ProjectDir $bogus 2>&1 | Out-Null
  Assert ($LASTEXITCODE -eq 2) "dad-gates-smoke.ps1 did not fail loudly on a missing -ProjectDir (got exit $LASTEXITCODE)"
}

Test-Case "dad-gates-smoke intercepts all three real gates (T8.2/T8.3/T8.4 together)" {
  # S8 AC1-AC5: against the kit's OWN real, unmodified dad-loopguard.ps1/ratchet.ps1/close-unit.ps1/
  # dad-guard.ps1, gates-smoke must report all three gates INTERCEPTED, never SILENT-FAIL or SKIP, and
  # exit 0 - proving the gates actually fire, not merely that the hook files exist.
  $gs = Join-Path $kit "dad-gates-smoke.ps1"
  $sb = New-Sandbox
  try {
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $gs -ProjectDir $sb 2>&1 | Out-String)
    $exit = $LASTEXITCODE
    Assert ($out -match [regex]::Escape("[gates-smoke] loop-guard: INTERCEPTED")) "gate 'loop-guard' was not INTERCEPTED:`n$out"
    Assert ($out -match [regex]::Escape("[gates-smoke] ratchet-close-refusal: INTERCEPTED")) "gate 'ratchet-close-refusal' was not INTERCEPTED:`n$out"
    Assert ($out -match [regex]::Escape("[gates-smoke] dad-guard-stop: INTERCEPTED")) "gate 'dad-guard-stop' was not INTERCEPTED:`n$out"
    Assert ($out -notmatch 'SILENT-FAIL') "a gate was reported as SILENT-FAIL - a real violation got through unnoticed:`n$out"
    Assert ($out -notmatch [regex]::Escape(": SKIP")) "a gate was reported SKIP when all three should have run for real:`n$out"
    Assert ($exit -eq 0) "all three gates intercepted and none is SILENT-FAIL/SKIP, so the run should exit 0:`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-gates-smoke reports a genuine per-gate SKIP when one sibling script is missing (S8 grade follow-up)" {
  # The two Test-Cases above only prove the CONTRACT (T8.1 skeleton) and the all-real/all-INTERCEPTED
  # path (T8.2/T8.3/T8.4 together) - neither one forces an INDIVIDUAL gate's own SKIP branch text to
  # actually fire against otherwise-working tooling, only the aggregate all-SKIP->FAIL path is stubbed
  # elsewhere. Copy dad-gates-smoke.ps1 to an isolated directory together with ONLY the two siblings
  # loop-guard/dad-guard-stop need (dad-loopguard.ps1, dad-guard.ps1), deliberately omitting close-
  # unit.ps1/ratchet.ps1 - so ratchet-close-refusal's own "sibling not found" SKIP (dad-gates-smoke.ps1:111)
  # is the ONLY gate that skips, while the other two still run for real and INTERCEPT.
  $sb = New-Sandbox
  $isolated = Join-Path $env:TEMP ("dadkit_gs_iso_" + [guid]::NewGuid().ToString("N").Substring(0,8))
  New-Item -ItemType Directory -Force $isolated | Out-Null
  try {
    Copy-Item (Join-Path $kit "dad-gates-smoke.ps1") $isolated
    Copy-Item (Join-Path $kit "dad-loopguard.ps1") $isolated
    Copy-Item (Join-Path $kit "dad-guard.ps1") $isolated
    # the gate-log writer (T13.1 fourth assertion needs the block lines to land) and its redaction dependency.
    # Without these two siblings loop-guard/dad-guard-stop become SILENT-FAIL "<gate>-log", not SKIP, so the
    # "one SKIP + two INTERCEPTED exits 0" expectation below would break (see the no-writer case after it).
    Copy-Item (Join-Path $kit "dad-gates-log.ps1") $isolated
    Copy-Item (Join-Path $kit "scan-secrets.ps1") $isolated

    $gs = Join-Path $isolated "dad-gates-smoke.ps1"
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $gs -ProjectDir $sb 2>&1 | Out-String)
    $exit = $LASTEXITCODE

    Assert ($out -match [regex]::Escape("[gates-smoke] ratchet-close-refusal: SKIP")) "the per-gate sibling-missing SKIP did not fire for ratchet-close-refusal:`n$out"
    Assert ($out -match 'close-unit\.ps1 / ratchet\.ps1 not found') "the SKIP reason text did not match the sibling-missing message:`n$out"
    Assert ($out -match [regex]::Escape("[gates-smoke] loop-guard: INTERCEPTED")) "loop-guard should still run for real when its own sibling is present:`n$out"
    Assert ($out -match [regex]::Escape("[gates-smoke] dad-guard-stop: INTERCEPTED")) "dad-guard-stop should still run for real when its own sibling is present:`n$out"
    Assert ($out -notmatch 'SILENT-FAIL') "no gate should silently fail in this scenario:`n$out"
    Assert ($exit -eq 0) "one genuine per-gate SKIP alongside two real INTERCEPTED gates is not all-skipped and has zero silent-fails, so it should still exit 0:`n$out"
  } finally {
    Remove-Sandbox $sb
    Remove-Item -LiteralPath $isolated -Recurse -Force -ErrorAction SilentlyContinue
  }
}

Test-Case "dad-gates-smoke: a fired-but-unlogged gate is a SILENT-FAIL naming the gate (T13.3, S13 AC5/AC1)" {
  # MANUFACTURED: the smoke script + the two gate siblings are copied WITHOUT dad-gates-log.ps1, so the gates
  # still fire and block but the writer cannot land a line. The smoke's verdict logic is untouched.
  $sb = New-Sandbox
  $isolated = Join-Path $env:TEMP ("dadkit_gs_nolog_" + [guid]::NewGuid().ToString("N").Substring(0,8))
  New-Item -ItemType Directory -Force $isolated | Out-Null
  try {
    Copy-Item (Join-Path $kit "dad-gates-smoke.ps1") $isolated
    Copy-Item (Join-Path $kit "dad-loopguard.ps1") $isolated
    Copy-Item (Join-Path $kit "dad-guard.ps1") $isolated
    Copy-Item (Join-Path $kit "scan-secrets.ps1") $isolated
    Assert (-not (Test-Path (Join-Path $isolated "dad-gates-log.ps1"))) "sandbox must not contain the log writer"
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $isolated "dad-gates-smoke.ps1") -ProjectDir $sb 2>&1 | Out-String)
    $exit = $LASTEXITCODE
    Assert ($out -match 'SILENT-FAIL') "an unlogged block was not reported SILENT-FAIL:`n$out"
    Assert ($out -match [regex]::Escape("loop-guard-log")) "the SILENT-FAIL did not name the gate ('loop-guard-log'):`n$out"
    Assert ($out -match 'NOT LOGGED') "the SILENT-FAIL reason did not say NOT LOGGED:`n$out"
    Assert ($exit -ne 0) "a SILENT-FAIL must exit non-zero (got $exit):`n$out"
  } finally {
    Remove-Sandbox $sb
    Remove-Item -LiteralPath $isolated -Recurse -Force -ErrorAction SilentlyContinue
  }
}

Test-Case "dad-gates-smoke: Test-BlockLogged near-misses do not satisfy the assertion (T13.3, S13 AC3)" {
  # Extract the real function from the smoke script (no copy of its logic) and run it against fixture logs.
  $gsPath = Join-Path $kit "dad-gates-smoke.ps1"
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($gsPath, [ref]$null, [ref]$null)
  $fn = $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq "Test-BlockLogged" }, $true) | Select-Object -First 1
  Assert ($fn) "Test-BlockLogged not found in dad-gates-smoke.ps1"
  . ([scriptblock]::Create($fn.Extent.Text))
  $sb = New-Sandbox
  try {
    $g = Join-Path $sb "grades"; New-Item -ItemType Directory -Force $g | Out-Null
    Assert (-not (Test-BlockLogged $sb @("loop-guard"))) "a missing log must not satisfy the assertion"
    $allowRight = '{"ts":"2026-09-30T10:00:00.000Z","gate":"loop-guard","decision":"allow","reason":"armed"}'
    $blockWrong = '{"ts":"2026-09-30T10:00:01.000Z","gate":"dad-guard-stop","decision":"block","reason":"x"}'
    Set-Content -LiteralPath (Join-Path $g "gates-log.jsonl") -Value @($allowRight, "not json at all", $blockWrong) -Encoding ASCII
    Assert (-not (Test-BlockLogged $sb @("loop-guard"))) "allow line for the right gate + block line for a DIFFERENT gate must NOT pass"
    Add-Content -LiteralPath (Join-Path $g "gates-log.jsonl") -Value '{"ts":"2026-09-30T10:00:02.000Z","gate":"loop-guard","decision":"block","reason":"y"}' -Encoding ASCII
    Assert (Test-BlockLogged $sb @("loop-guard")) "adding the matching gate + block line must pass"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-doctor reports the gate log: size, lines, newest-entry age; or plainly none (T13.3, S13 AC4)" {
  $doctor = Join-Path $kit "dad-doctor.ps1"
  $with = New-Sandbox
  $none = New-Sandbox
  try {
    New-Item -ItemType Directory -Force (Join-Path $with "grades") | Out-Null
    $l1 = '{"ts":"2026-09-01T10:00:00.000Z","gate":"loop-guard","decision":"allow","reason":"armed"}'
    $l2 = '{"ts":"2026-09-02T10:00:00.000Z","gate":"loop-guard","decision":"block","reason":"x"}'
    Set-Content -LiteralPath (Join-Path $with "grades\gates-log.jsonl") -Value @($l1, $l2) -Encoding ASCII
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $doctor -ProjectDir $with 2>&1 | Out-String)
    Assert (($LASTEXITCODE -eq 0) -or ($LASTEXITCODE -eq 1)) "dad-doctor (with-log run) exited $LASTEXITCODE - expected 0 or 1"
    $m = [regex]::Match($out, '\[\w+\s*\]\s+gate log\s+(.*)')
    Assert $m.Success "dad-doctor printed no 'gate log' line for a project with a log:`n$out"
    Assert ($m.Groups[1].Value -match 'KB') "gate log line lacks a size: $($m.Value)"
    Assert ($m.Groups[1].Value -match '2 line\(s\)') "gate log line lacks the line count (2): $($m.Value)"
    Assert ($m.Groups[1].Value -match 'newest entry .* old') "gate log line lacks the newest-entry age: $($m.Value)"
    Assert ($out -notmatch 'Exception|cannot be found on this object') "dad-doctor threw on a fixture with a gate log:`n$out"

    $out2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $doctor -ProjectDir $none 2>&1 | Out-String)
    $code2 = $LASTEXITCODE
    $m2 = [regex]::Match($out2, '\[\w+\s*\]\s+gate log\s+(.*)')
    Assert $m2.Success "dad-doctor printed no 'gate log' line for a project with no log:`n$out2"
    Assert ($m2.Groups[1].Value -match 'none yet') "no-log case is not reported plainly: $($m2.Value)"
    Assert ($out2 -notmatch 'Exception|cannot be found on this object') "dad-doctor threw on a fixture with no gate log:`n$out2"
    Assert (-not (Test-Path (Join-Path $none "grades\gates-log.jsonl"))) "dad-doctor must never create the log"
    # Exit-code convention (dad-doctor.ps1 header): 0 = no FAILs, 1 = at least one FAIL. A bare sandbox may
    # legitimately FAIL unrelated checks, so the exit code is only pinned to {0,1}; any other value (or the
    # error text asserted above) means a crash rather than a verdict.
    Assert (($code2 -eq 0) -or ($code2 -eq 1)) "dad-doctor (no-log run) exited $code2 - expected 0 or 1"
  } finally { Remove-Sandbox $with; Remove-Sandbox $none }
}

Test-Case "dad-doctor gate log: with-log run exits 0/1 (no crash); over 5 MB WARNs with the manual-roll hint (T13.3)" {
  $doctor = Join-Path $kit "dad-doctor.ps1"
  $sb = New-Sandbox
  try {
    New-Item -ItemType Directory -Force (Join-Path $sb "grades") | Out-Null
    $l1 = '{"ts":"2026-09-01T10:00:00.000Z","gate":"loop-guard","decision":"allow","reason":"armed"}'
    $l2 = '{"ts":"2026-09-02T10:00:00.000Z","gate":"loop-guard","decision":"block","reason":"x"}'
    # a whitespace-only line is not counted (Trim) but pads the file past 5 MB cheaply
    $pad = [string]::new(' ', 5600000)
    [System.IO.File]::WriteAllText((Join-Path $sb "grades\gates-log.jsonl"), ($l1 + "`n" + $pad + "`n" + $l2 + "`n"))
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $doctor -ProjectDir $sb 2>&1 | Out-String)
    $code = $LASTEXITCODE
    Assert (($code -eq 0) -or ($code -eq 1)) "dad-doctor (with-log run) exited $code - expected 0 or 1"
    $m = [regex]::Match($out, '\[\w+\s*\]\s+gate log\s+(.*)')
    Assert $m.Success "dad-doctor printed no 'gate log' line for an oversized log:`n$out"
    Assert ($out -match '\[WARN\s*\]\s+gate log') "an over-5-MB log must be a WARN: $($m.Value)"
    Assert ($m.Groups[1].Value -match 'over 5 MB') "WARN lacks 'over 5 MB': $($m.Value)"
    Assert ($m.Groups[1].Value -match 'gates-log-<yyyy-MM-dd>\.jsonl') "WARN lacks the manual-roll name: $($m.Value)"
    Assert ($m.Groups[1].Value -match '2 line\(s\)') "whitespace padding must not be counted as a line: $($m.Value)"
    Assert ($out -notmatch 'Exception|cannot be found on this object') "dad-doctor threw on an oversized log:`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-doctor gate log: unparseable newest ts reports 'newest entry age unknown' (T13.3)" {
  $doctor = Join-Path $kit "dad-doctor.ps1"
  $sb = New-Sandbox
  try {
    New-Item -ItemType Directory -Force (Join-Path $sb "grades") | Out-Null
    $l1 = '{"ts":"2026-09-01T10:00:00.000Z","gate":"loop-guard","decision":"allow","reason":"armed"}'
    $bad = '{"ts":"not-a-timestamp","gate":"loop-guard","decision":"block","reason":"x"}'
    Set-Content -LiteralPath (Join-Path $sb "grades\gates-log.jsonl") -Value @($l1, $bad) -Encoding ASCII
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $doctor -ProjectDir $sb 2>&1 | Out-String)
    $code = $LASTEXITCODE
    Assert (($code -eq 0) -or ($code -eq 1)) "dad-doctor exited $code - expected 0 or 1"
    $m = [regex]::Match($out, '\[\w+\s*\]\s+gate log\s+(.*)')
    Assert $m.Success "dad-doctor printed no 'gate log' line:`n$out"
    Assert ($m.Groups[1].Value -match 'newest entry age unknown') "unparseable ts not reported as age unknown: $($m.Value)"
    Assert ($m.Groups[1].Value -match '2 line\(s\)') "line count missing: $($m.Value)"
    Assert ($out -notmatch 'Exception|cannot be found on this object') "dad-doctor threw on an unparseable ts:`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "grade-trends reads the STATED grade, not a capital letter in prose" {
  # First version scanned for \b[A-F]\b, so "A worked example was missing" scored a D card as an A - and
  # it flipped the reported direction on a real project. A retro built on mis-parsed grades is exactly the
  # confident nonsense this kit exists to prevent, so the parse is pinned.
  $sb = New-Sandbox
  try {
    $g = Join-Path $sb "grades"; New-Item -ItemType Directory -Force $g | Out-Null
    @("# T1 grade","","**Current grade: D** (as of 2026-08-01, iteration 2)","",
      "## Grade history","| Iter | Date | Grade | Delta |","|---|---|---|---|",
      "| 1 | 2026-07-30 | F | initial |","| 2 | 2026-08-01 | D | fixed |","",
      "## Assessment","A worked example was missing. B and C paths untested.",
      ("x" * 900)) | Set-Content "$g\T1_GRADE.md" -Encoding UTF8
    # graded EARLIER but sorts LATER by name - proves ordering is chronological, not alphabetical
    @("# A9 grade","","**Current grade: F** (as of 2026-07-01, iteration 1)","",
      "## Grade history","| Iter | Date | Grade | Delta |","|---|---|---|---|",
      "| 1 | 2026-07-01 | F | initial |","",("x" * 900)) | Set-Content "$g\A9_GRADE.md" -Encoding UTF8

    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "grade-trends.ps1") `
              -ProjectDir $sb 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "grade-trends exited $LASTEXITCODE"
    Assert ($out -match 'T1=D') "it did not read the stated grade (prose 'A worked example' must not win):`n$out"
    Assert ($out -notmatch 'T1=A') "prose letters are still being scored as grades"
    Assert ($out -match 'T1 x2') "it did not count the two grading rounds"
    # chronological: A9 (July 1) must print before T1 (Aug 1) despite sorting later by name
    Assert ($out -match 'A9=F\s+T1=D') "cards are not ordered by when they were graded:`n$out"

    $j = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "grade-trends.ps1") `
            -ProjectDir $sb -Json 2>&1 | Out-String) | ConvertFrom-Json
    Assert ($j.cards -eq 2) "JSON card count wrong"
    Assert (($j.needingRework -join ' ') -match 'T1 x2') "JSON did not report the rework"

    # an empty project must not fail - a retro before any grading is legitimate
    $sb2 = New-Sandbox
    try {
      & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "grade-trends.ps1") -ProjectDir $sb2 | Out-Null
      Assert ($LASTEXITCODE -eq 0) "it failed a project with no grades folder"
    } finally { Remove-Sandbox $sb2 }

    $r = Get-Content (Join-Path $kit "global\commands\retro.md") -Raw
    Assert ($r -match 'grade-trends\.ps1') "/retro does not run the trend script"
    Assert ($r -match 'WAIT for my approval') "/retro applies changes without approval"
    Assert ($r -match 'more than three changes') "/retro has no cap on proposals"
    Assert ($r -match 'escalate it as a gate|change to the KIT') "/retro never escalates a defect prose cannot fix"
  } finally { Remove-Sandbox $sb }
}

Test-Case "UI work is gated on behaviour and accessibility, not on looks" {
  $u = Get-Content (Join-Path $kit "global\agents\ui-agent.md") -Raw
  Assert ($u -match 'no exit code for taste') "ui-agent does not acknowledge the missing gate"
  Assert ($u -match '(?i)accessibilit') "ui-agent has no accessibility gate"
  Assert ($u -match 'Renders without crashing.*not a test|not a test') "ui-agent accepts render-only tests"
  Assert ($u -match '360px') "ui-agent does not check the narrow viewport"
  Assert ($u -match 'Never claim a visual surface is "done"') "ui-agent may still declare visual work good"
  $b = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  Assert ($b -match 'ui-agent') "/build never routes a visible unit to ui-agent"
  $p = Get-Content (Join-Path $kit "templates\web\PROFILE.md") -Raw
  Assert ($p -match '## Build / test') "the web profile has no build/test block for close-unit to read"
  Assert ($p -match 'pa11y|axe') "the web profile pins no a11y command"
  Assert ($p -notmatch '(?m)^\s*-\s*(React|Vite)\s+\d+\.') "the web profile pins a version number"
}

Test-Case "brownfield /document describes, and cites, rather than inventing" {
  $d = Get-Content (Join-Path $kit "global\commands\document.md") -Raw
  Assert ($d -match '(?i)(api-surface\.ps1|dad api-surface)') "/document does not use the real API surface"
  Assert ($d -match 'DESCRIBE, never invent') "/document does not forbid invention"
  Assert ($d -match '\(inferred\)') "/document does not mark inference"
  Assert ($d -match 'WORK REMAINING') "/document may write stories for already-done work"
  Assert ($d -match 'Count the tests|count the tests') "/document assumes coverage from a csproj"
  $s = Get-Content (Join-Path $kit "global\agents\survey-agent.md") -Raw
  Assert ($s -match 'ONE AREA PER INVOCATION') "survey-agent may batch the whole solution"
  Assert ($s -match 'cannot determine') "survey-agent has no way to report uncertainty"
  Assert ($s -match 'Never edit anything') "survey-agent is not read-only"
  Assert ($s -match 'cannot LOCATE') "survey-agent may assert absence"
  Assert ($s -notmatch 'tools:.*Write') "survey-agent has write tools - it must be read-only"
}

Test-Case "state findings are GENERATED, not authored by the librarian" {
  # An /audit on a healthy project reported "DESIGN.md Status: LOCKED header missing" (line 5), "S2-S6
  # missing <!-- Status --> markers" (all 14 had them) and "TASKS.md has 0 tasks with [x]" (10 ticked) -
  # immediately after running doc-stats, which had printed the real numbers. Acting on those would have
  # rewritten a correct header and re-ticked ticked tasks. So this whole category is computed now.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\grades" | Out-Null
    "# Design`n`nStatus: LOCKED`n`n## Contracts`n`n### C1: Thing`n- **Decision:** x" |
      Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    # S1 fully ticked but not DONE; S2 DONE and consistent; S3 marker uses a word that is not in the set
    @("# Stories","",
      "### Story S1: One   (Epic E1) <!-- Status: TODO -->","",
      "### Story S2: Two   (Epic E1) <!-- Status: DONE -->","",
      "### Story S3: Three (Epic E1) <!-- Status: COMPLETE -->","",
      "### Story S4: Four  (Epic E1)","",
      "### Story S5: Five  (Epic E1) <!-- Status: IN-PROGRESS -->","",
      "### Story S6: Six   (Epic E1) <!-- Status: DONE closed:close-unit -->","") | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    @("# Task map","","## Tasks","",
      "### [x] T1.1 - a   (Story S1)","- **Goal:** x","",
      "### [x] T2.1 - b   (Story S2)","- **Goal:** y","",
      "### [ ] T3.1 - c   (Story S3)","- **Goal:** z","") | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    # S2 is DONE and has a real card; T1.1/T2.1 do not
    ("x" * 900 + "`n## Grade history`n| when | grade |`n") | Set-Content "$p\grades\S2_GRADE.md" -Encoding UTF8

    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") `
              -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "-Findings exited $LASTEXITCODE"

    # the FACTS line must carry the real numbers, so the librarian cannot invent different ones
    Assert ($out -match 'Status LOCKED') "STATE FACTS did not report the real design status"
    Assert ($out -match 'tasks 2/3') "STATE FACTS did not report the real task counts:`n$out"

    # and it must NOT manufacture the findings that run fabricated
    Assert ($out -notmatch 'Status: LOCKED header missing') "it invented a missing Status header"
    Assert ($out -notmatch '0 tasks') "it claimed zero ticked tasks"
    Assert ($out -notmatch 'story S2 has no <!-- Status') "it flagged a story whose marker is present"

    # real problems, found deterministically
    Assert ($out -match 'story S4 has no <!-- Status') "a genuinely unmarked story was missed"
    Assert ($out -match "S3 Status marker is 'COMPLETE'") "a non-vocabulary marker was missed"
    Assert ($out -notmatch "S5 Status marker") "IN-PROGRESS must be accepted as a synonym for DOING, not flagged as bad"
    Assert ($out -notmatch "S6 Status marker") "close-unit's own 'DONE closed:close-unit' stamp (hyphenated) was wrongly flagged as a bad vocabulary marker"
    Assert ($out -match 'story S1 has all 1 task\(s\) \[x\] but is not marked DONE') "a roll-up gap was missed"
    # Grading is per STORY - /build:2 "grade + hygiene per story", /build:98 "grade the completed STORY",
    # DESIGN R18, and close-unit only asking under -RequireGrade on a story close. This assertion used to
    # demand `[grade] T1.1`, i.e. a card per TASK, which locked in a contradiction: on any project with a
    # task map it produced an unresolvable finding for every closed task, and unresolvable findings are how
    # a model learns to skip the list. S2 is DONE and has a real card, so nothing should be demanded here.
    Assert ($out -notmatch '\[grade\] T1\.1') "a closed TASK was reported as missing a grade card"
    Assert ($out -notmatch '\[grade\] T2\.1') "a closed TASK was reported as missing a grade card"
    Assert ($out -notmatch '\[grade\] S2') "it demanded a card that exists"

    # the loop and the agent must both be held to it
    $a = Get-Content (Join-Path $kit "global\commands\audit.md") -Raw
    Assert ($a -match '-Findings') "/audit does not generate the state findings"
    Assert ($a -match 'may not be\s*\r?\n?contradicted|not be contradicted') "/audit does not pass the facts as ground truth"
    Assert ($a -match '-Contract <Cn>') "/audit does not verify a claimed-missing contract"
    $l = Get-Content (Join-Path $kit "global\agents\librarian-agent.md") -Raw
    Assert ($l -match 'STATE FACTS') "librarian is not given ground truth"
    Assert ($l -match 'GENERATED, DO NOT REPORT') "librarian may still author state findings"
    Assert ($l -match 'cannot LOCATE') "librarian may still assert absence"
  } finally { Remove-Sandbox $sb }
}

Test-Case "a claimed-missing contract is settled by grep, not by the model" {
  # A run halted on "the contracts C6 and C7 are not present in DESIGN.md - a critical gap preventing
  # implementation". Both were pinned, at lines 299 and 334, and it had also invented the CONTENTS of C5
  # (quoting an "Azure Storage Adapters" section that existed nowhere in the project). It then did nothing
  # for the rest of the session. Whether a heading exists is a grep; it must never be a judgement call.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    @(
      "# Design", "", "Status: LOCKED", "",
      "## Contracts", "",
      "### C1: Rendition identity", "- **Decision:** x", "",
      "### C6: Materialization policy", "- **Decision:** y", "",
      "### C10-b: Signing", "- **Decision:** z", ""
    ) | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $ds = Join-Path $kit "doc-stats.ps1"

    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Contract C6 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "a contract that EXISTS was reported missing"
    Assert ($out -match 'C6 EXISTS') "it did not say the contract exists"
    Assert ($out -match 'Materialization policy') "it did not quote the real heading"
    Assert ($out -match 'line 10') "it did not give the line number:`n$out"

    # a genuinely absent one must fail, and list what IS there so the gap is obvious
    $miss = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Contract C7 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "an absent contract did not fail"
    Assert ($miss -match 'C7 is NOT in DESIGN\.md') "it did not name the missing contract"
    Assert ($miss -match 'C1' -and $miss -match 'C6') "it did not list the contracts that DO exist"

    # suffixed ids (C10-b) are real in practice and must resolve
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Contract "C10-b" | Out-Null
    Assert ($LASTEXITCODE -eq 0) "a suffixed contract id (C10-b) did not resolve"

    # and the whole list on demand
    $all = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Contract "*" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "listing all contracts failed"
    Assert ($all -match '3 contract\(s\)') "wrong contract count:`n$all"

    # the loop has to USE it rather than trust the claim
    $b = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
    Assert ($b -match '-Contract <Cn>') "/build does not verify a needs-contract claim"
    Assert ($b -match 'Exit 0 means the contract EXISTS') "/build does not say what a passing check means"
    $d = Get-Content (Join-Path $kit "global\agents\dev-agent.md") -Raw
    Assert ($d -match 'cannot LOCATE contract') "dev-agent may still assert a contract is absent"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the corpus spans MULTIPLE roots (and does not double-count)" {
  # A research corpus can be large or shared between projects, so LOCALTOOLS_DOCS_DIR takes a ';'-separated
  # list. The first root stays primary - it owns .index\ - and one index covers them all.
  if ($SkipBuild) { Skip-Case "-SkipBuild: needs the built local-tools.exe" }
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  try {
    $a = Join-Path $sb "projdocs"; $b = Join-Path $sb "shared"
    New-Item -ItemType Directory -Force $a, $b, (Join-Path $a "sources") | Out-Null
    "# design" | Set-Content "$a\DESIGN.md" -Encoding UTF8
    "# captured" | Set-Content "$a\sources\S001-thing.md" -Encoding UTF8
    "# elsewhere" | Set-Content "$b\finding.md" -Encoding UTF8

    $two = (& $exe --corpus "$a;$b" | Out-String)
    Assert ($two -match '2 root\(s\), 3 indexable file\(s\)') "two roots did not yield 3 files:`n$two"
    Assert ($two -match 'S001-thing\.md') "docs\sources\ content was not indexed"
    # tail, not full path: $env:TEMP resolves to an 8.3 short name in some shells and a long one in others
    Assert ($two -match 'projdocs\\\.index\\chunks\.json') "the index did not stay on the PRIMARY root:`n$two"

    # a root nested inside another must not be walked twice
    $nested = (& $exe --corpus "$sb;$a;$b" | Out-String)
    Assert ($nested -match '1 root\(s\), 3 indexable file\(s\)') "nested roots double-counted:`n$nested"

    # a missing root degrades the corpus, it does not break the server
    $missing = (& $exe --corpus "$a;Q:\not\here;$b" | Out-String)
    Assert ($missing -match 'MISSING - skipped') "a missing root was not reported"
    Assert ($missing -match '3 indexable file\(s\)') "a missing root cost us the real files:`n$missing"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T20.2 / S20 AC1-AC5, AC7, AC8: the server's env-var docs-dir rule (--corpus, no Ollama)" {
  # S20 mirrors S19's docs-dir rule inside the C# server: an ENV-VAR primary root holding none of
  # DESIGN/TEDD/STORIES/CORPUS.md yields to <cwd>\docs when that one passes, with ONE WARN on stderr (stdout
  # is the MCP protocol channel). An explicit CLI path arg bypasses the rule. Fixtures live in a %TEMP%
  # sandbox, never under the kit tree; the process env var is restored exactly as found.
  if ($SkipBuild) { Skip-Case "-SkipBuild: needs the built local-tools.exe" }
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  # run the exe with a given LOCALTOOLS_DOCS_DIR ($null = unset), cwd and args; stdout/stderr SEPARATELY
  $run = {
    param($envVal, [string]$cwd, [string[]]$argv)
    $hadOld = Test-Path env:LOCALTOOLS_DOCS_DIR
    $old = $env:LOCALTOOLS_DOCS_DIR
    $o = Join-Path $sb ("out_" + [guid]::NewGuid().ToString("N").Substring(0,6) + ".txt")
    $e = Join-Path $sb ("err_" + [guid]::NewGuid().ToString("N").Substring(0,6) + ".txt")
    try {
      if ($null -eq $envVal) { Remove-Item env:LOCALTOOLS_DOCS_DIR -ErrorAction SilentlyContinue }
      else { $env:LOCALTOOLS_DOCS_DIR = $envVal }
      $p = Start-Process -FilePath $exe -ArgumentList $argv -WorkingDirectory $cwd -NoNewWindow -Wait -PassThru `
        -RedirectStandardOutput $o -RedirectStandardError $e
      $out = if (Test-Path $o) { [string](Get-Content $o -Raw) } else { "" }
      $err = if (Test-Path $e) { [string](Get-Content $e -Raw) } else { "" }
      return @{ Out = $out; Err = $err; Code = $p.ExitCode }
    } finally {
      if ($hadOld) { $env:LOCALTOOLS_DOCS_DIR = $old } else { Remove-Item env:LOCALTOOLS_DOCS_DIR -ErrorAction SilentlyContinue }
      Remove-Item $o, $e -Force -ErrorAction SilentlyContinue
    }
  }
  # first root line of --corpus stdout ("  <root>  -> N file(s)")
  $firstRoot = { param([string]$s) ($s -split "`r?`n" | Where-Object { $_ -match '^\s{2}\S.*->\s+\d+ file\(s\)' } | Select-Object -First 1) }
  try {
    $proj = Join-Path $sb "proj"; $empty = Join-Path $sb "empty"; $good = Join-Path $sb "good"
    $corp = Join-Path $sb "corp"; $shared = Join-Path $sb "shared"; $bare = Join-Path $sb "bare"
    New-Item -ItemType Directory -Force (Join-Path $proj "docs"), $empty, $good, $corp, $shared, $bare | Out-Null
    "# design" | Set-Content (Join-Path $proj "docs\DESIGN.md") -Encoding ASCII
    "# good design" | Set-Content (Join-Path $good "DESIGN.md") -Encoding ASCII
    "# corpus" | Set-Content (Join-Path $corp "CORPUS.md") -Encoding ASCII
    "# elsewhere" | Set-Content (Join-Path $shared "finding.md") -Encoding ASCII

    # AC1: placeholder (empty) primary + cwd with docs\DESIGN.md -> cwd docs is primary, WARN on stderr only
    $r = & $run $empty $proj @("--corpus")
    Assert ($r.Code -eq 0) "AC1: exit code $($r.Code)`n$($r.Err)"
    $f = & $firstRoot $r.Out
    Assert ($f -match 'proj\\docs\s') "AC1: first root is not proj\docs: '$f'`n$($r.Out)"
    Assert ($r.Out -match 'index: .*proj\\docs\\\.index\\chunks\.json') "AC1: index not under proj\docs\.index:`n$($r.Out)"
    Assert ($r.Err -match 'WARN: ignoring LOCALTOOLS_DOCS_DIR') "AC1: no WARN on stderr:`n$($r.Err)"
    Assert ($r.Err -match '\\empty \(no DESIGN/TEDD/STORIES/CORPUS there\); using .*proj\\docs') "AC1: WARN does not name the rejected dir and cwd docs:`n$($r.Err)"
    Assert ($r.Out -notmatch 'WARN') "AC1: WARN leaked onto stdout (the MCP protocol channel):`n$($r.Out)"

    # AC2: a valid override holding DESIGN.md -> honoured, no warning
    $r = & $run $good $proj @("--corpus")
    $f = & $firstRoot $r.Out
    Assert ($f -match '\\good\s') "AC2: valid override not primary: '$f'`n$($r.Out)"
    Assert ($r.Err -notmatch 'WARN') "AC2: unexpected WARN:`n$($r.Err)"
    Assert ($r.Out -notmatch 'WARN') "AC2: WARN on stdout:`n$($r.Out)"

    # AC3: override invalid and cwd has no docs -> keeps the primary, exit 0, no crash, no WARN
    $r = & $run $empty $bare @("--corpus")
    Assert ($r.Code -eq 0) "AC3: exit code $($r.Code)`n$($r.Err)"
    $f = & $firstRoot $r.Out
    Assert ($f -match '\\empty\s') "AC3: invalid primary not kept: '$f'`n$($r.Out)"
    Assert ($r.Err -notmatch 'WARN') "AC3: unexpected WARN:`n$($r.Err)"

    # AC4: nothing (.index, web) created under a rejected override. --corpus never creates folders, so
    # this needs --reindex (no path arg): Rag.IndexAsync creates DocsDir + IndexDir BEFORE any Ollama call.
    # Only FILESYSTEM facts are asserted - exit code/stdout depend on whether Ollama is up (CI: it is not).
    $left = @(Get-ChildItem -Force $empty)
    Assert ($left.Count -eq 0) "AC4: rejected override gained: $(($left | ForEach-Object Name) -join ', ')"
    $missing = Join-Path $sb "missing"
    $hadOld = Test-Path env:LOCALTOOLS_DOCS_DIR
    $old = $env:LOCALTOOLS_DOCS_DIR
    try {
      $env:LOCALTOOLS_DOCS_DIR = $missing
      $p = Start-Process -FilePath $exe -ArgumentList @("--reindex") -WorkingDirectory $proj -NoNewWindow -PassThru `
        -RedirectStandardOutput (Join-Path $sb "reidx_out.txt") -RedirectStandardError (Join-Path $sb "reidx_err.txt")
      # a hung Ollama must not stall the suite
      try { $p | Wait-Process -Timeout 60 -ErrorAction Stop } catch { try { $p.Kill() } catch {}; try { $p.WaitForExit(5000) | Out-Null } catch {} }
    } finally {
      if ($hadOld) { $env:LOCALTOOLS_DOCS_DIR = $old } else { Remove-Item env:LOCALTOOLS_DOCS_DIR -ErrorAction SilentlyContinue }
    }
    Assert (-not (Test-Path $missing)) "AC4: --reindex created the rejected override dir (or its .index): $missing"
    Assert (Test-Path (Join-Path $proj "docs\.index")) "AC4: --reindex did not create .index under the substituted cwd docs"

    # AC5: multi-root ';' value -> proj\docs replaces the rejected primary, the secondary root stays listed
    $r = & $run "$empty;$shared" $proj @("--corpus")
    $f = & $firstRoot $r.Out
    Assert ($f -match 'proj\\docs\s') "AC5: first root is not proj\docs: '$f'`n$($r.Out)"
    Assert ($r.Out -match '\\shared\s') "AC5: secondary root 'shared' not listed:`n$($r.Out)"
    Assert ($r.Out -match 'finding\.md') "AC5: shared\finding.md not listed:`n$($r.Out)"
    Assert ($r.Out -match '\b2 indexable file\(s\)') "AC5: expected 2 indexable files (proj\docs\DESIGN.md + shared\finding.md):`n$($r.Out)"

    # AC7: env-var primary holding only CORPUS.md -> honoured, no warning (cwd docs is valid too)
    $r = & $run $corp $proj @("--corpus")
    $f = & $firstRoot $r.Out
    Assert ($f -match '\\corp\s') "AC7: CORPUS.md primary not honoured: '$f'`n$($r.Out)"
    Assert ($r.Err -notmatch 'WARN') "AC7: unexpected WARN:`n$($r.Err)"
    Assert ($r.Out -notmatch 'WARN') "AC7: WARN on stdout:`n$($r.Out)"

    # AC8: explicit --corpus <dir> with no marker -> used as-is, no warning, even though proj\docs is valid
    $r = & $run $null $proj @("--corpus", "`"$empty`"")
    Assert ($r.Code -eq 0) "AC8: exit code $($r.Code)`n$($r.Err)"
    $f = & $firstRoot $r.Out
    Assert ($f -match '\\empty\s') "AC8: explicit arg not used as-is: '$f'`n$($r.Out)"
    Assert ($r.Err -notmatch 'WARN') "AC8: unexpected WARN for an explicit arg:`n$($r.Err)"
    Assert ($r.Out -notmatch 'WARN') "AC8: WARN on stdout:`n$($r.Out)"
    Assert (@(Get-ChildItem -Force $empty).Count -eq 0) "AC8: --corpus created something under the explicit dir"
  } finally { Remove-Sandbox $sb }
}

Test-Case "publish-run secret-scans, records provenance, commits locally, never pushes" {
  # The proving-ground artifact: a session transcript + a COMPUTED state snapshot copied into a repo's
  # runs/, so "runs as they happen" is a real git trail. The gate that matters: a transcript is exactly
  # where a pasted key ends up, so it is secret-scanned BEFORE anything is copied, and a hit aborts with
  # nothing written. It commits locally but NEVER pushes - publishing to a remote stays the human's call.
  $pr = Join-Path $kit "publish-run.ps1"
  Assert (Test-Path $pr) "publish-run.ps1 is missing"
  Assert (Test-Path (Join-Path $kit "publish-run.cmd")) "publish-run.cmd wrapper is missing"
  $src = Get-Content $pr -Raw
  Assert ($src -notmatch 'git\s+push') "publish-run contains a git push - it must never push"
  Assert ($src -match 'scan-secrets') "publish-run does not secret-scan the transcript"

  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Tasks`n`n## Tasks`n`n### [x] T1.1 - a   (Story S1)`n- **Goal:** x" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    # missing transcript -> usage error
    & powershell -NoProfile -ExecutionPolicy Bypass -File $pr -Transcript (Join-Path $sb "nope.txt") -ProjectDir $p 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 2) "a missing transcript was not rejected"

    # a SECRET in the transcript -> abort, publish NOTHING. Build the key by CONCATENATION so this suite
    # file never itself holds a credential-shaped literal (that would trip the "kit is clean" test - which
    # is exactly what caught the first version of this test).
    $bad = Join-Path $sb "bad.txt"
    $fakeKey = "aws_access_key_id = A" + "KIA" + "IOSFODNN7" + "ABCDEFG"
    "log line`n$fakeKey`nmore" | Set-Content $bad -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $pr -Transcript $bad -ProjectDir $p 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 1) "a transcript with a secret was not blocked"
    Assert (-not (Test-Path (Join-Path $p "runs"))) "a blocked publish still created runs/ - it must write nothing"

    # a non-git runs repo -> refuse (the proof IS the commit)
    $bare = Join-Path $sb "notrepo"; New-Item -ItemType Directory -Force $bare | Out-Null
    $good = Join-Path $sb "good.txt"; "/build`nT1.1 closed, tests green." | Set-Content $good -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $pr -Transcript $good -ProjectDir $p -RunsRepo $bare 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 2) "publishing into a non-git folder was allowed"

    # clean transcript -> publish + local commit
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $pr -Transcript $good -ProjectDir $p -Label s1 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 0) "a clean publish failed: $out"
    $runDir = Get-ChildItem (Join-Path $p "runs") -Directory | Select-Object -First 1
    Assert ($null -ne $runDir) "nothing was published"
    Assert (Test-Path (Join-Path $runDir.FullName "transcript.txt")) "the transcript was not copied"
    Assert (Test-Path (Join-Path $runDir.FullName "meta.txt")) "no provenance meta.txt was written"
    $meta = Get-Content (Join-Path $runDir.FullName "meta.txt") -Raw
    Assert ($meta -match 'kit version:') "meta.txt does not record the kit version"
    Assert (Test-Path (Join-Path $p "runs\INDEX.md")) "no runs/INDEX.md index"
    # it committed locally
    Push-Location $p; $log = (git log --oneline | Out-String); Pop-Location
    Assert ($log -match 'run:') "the run was not committed locally"
  } finally { Remove-Sandbox $sb }
}

Test-Case "a visible surface passes through ux-agent -> ui-agent, and close-unit records it (-UxReviewed)" {
  # cms3: ui-agent was routed 0 times in 39 dev spawns, so no design pass ever happened - the routing is
  # prose, and prose routing is what this kit stops trusting. ux-agent is the build-time reviewer (it
  # suggests; ui-agent applies), and the backstop is a commit trailer: close-unit stamps "UX-reviewed:" only
  # when -UxReviewed is passed, and doc-stats flags a project that has visible surfaces but no such commit -
  # the same shape as the "closed:close-unit" story stamp.

  # ux-agent is a REVIEWER, not an editor, and it hands taste to the human
  $ux = Join-Path $kit "global\agents\ux-agent.md"
  Assert (Test-Path $ux) "ux-agent.md is missing"
  $uxText = Get-Content $ux -Raw
  Assert ($uxText -match '(?m)^name:\s*ux-agent\s*$') "ux-agent frontmatter name is not ux-agent"
  $toolsLine = ([regex]::Match($uxText, '(?m)^tools:\s*(.+)$')).Groups[1].Value
  Assert ($toolsLine -notmatch '\bWrite\b' -and $toolsLine -notmatch '\bEdit\b') "ux-agent must not have Write/Edit - it suggests, ui-agent implements"
  Assert ($uxText -match '(?i)aesthetic|no exit code for taste') "ux-agent must hand aesthetic judgement to the human"

  # /build routes the pass and keeps it OUT of the design docs (the code is the record)
  $build = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  Assert ($build -match '(?i)ux-agent') "/build does not route ux-agent"
  Assert ($build -match '-UxReviewed') "/build does not tell close-unit to record the UX pass"
  Assert ($build -match '(?i)nothing is written into DESIGN') "/build must say the UX pass is NOT baked into the design docs"

  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "web"; New-Item -ItemType Directory -Force "$p\docs","$p\src\Pages" | Out-Null
    "# Design`n`nStatus: LOCKED`n`n## Contracts`n### C1 - pages`nhome + about + contact" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: pages   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    ("# Tasks`n`n## Build order`n`n" +
     "### [ ] T1.1 - home   (Story S1)`n- **Goal:** landing`n`n" +
     "### [ ] T1.2 - about  (Story S1)`n- **Goal:** about`n`n" +
     "### [ ] T1.3 - contact (Story S1)`n- **Goal:** contact") | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "<h1>Home</h1>" | Set-Content "$p\src\Pages\Home.cshtml" -Encoding UTF8
    # close-unit refuses a close with no Build command in CLAUDE.md (it never reaches the UX check)
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m "scaffold"
    $ErrorActionPreference = $prev; Pop-Location

    # a project WITH a visible surface but NO recorded review -> doc-stats flags [ux]
    $find1 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($find1 -match '\[ux\]') "doc-stats did not flag a visible-surface project with no recorded UX review"

    # close T1.1 WITHOUT -UxReviewed while a .cshtml is staged -> in-loop WARN (still closes)
    "<h1>About</h1>" | Set-Content "$p\src\Pages\About.cshtml" -Encoding UTF8
    $c1 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") -ProjectDir $p -Id T1.1 -Title "home" -NoReindex 2>&1 | Out-String
    Assert ($c1 -match '(?i)visible surface changed') "close-unit did not WARN on a surface change with no UX pass"

    # close T1.2 WITH -UxReviewed -> the commit body carries the trailer, and no WARN
    "<h1>Contact</h1>" | Set-Content "$p\src\Pages\Contact.cshtml" -Encoding UTF8
    $c2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") -ProjectDir $p -Id T1.2 -Title "about" -UxReviewed -UxNote "nav" -NoReindex 2>&1 | Out-String
    Assert ($c2 -notmatch '(?i)visible surface changed') "close-unit WARNed even though -UxReviewed was passed"
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $bodies = (git log --format=%B | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($bodies -match '(?im)^\s*UX-reviewed:\s*nav') "close-unit -UxReviewed did not stamp 'UX-reviewed:' into the commit body"

    # now that a commit records a review -> doc-stats is quiet on [ux]
    $find2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($find2 -notmatch '\[ux\]') "doc-stats still flags [ux] after a commit recorded the review"
  } finally { Remove-Sandbox $sb }
}

Test-Case "an experience unit is playtested (playtest-agent -> human), and close-unit records it (-Playtested)" {
  # A game/sim is mostly FEEL, which no test can score. The kit routed feel to the human in prose ("hand me a
  # checklist") and it got skipped. playtest-agent structures the human playtest - it cannot score fun - and
  # close-unit stamps "Playtested:" so an experience cannot claim done with no one having played it. The
  # backstop mirrors -UxReviewed, gated on the design doc being TEDD.md.

  # playtest-agent is a protocol-maker, not an editor, and it hands FEEL to the human
  $pa = Join-Path $kit "global\agents\playtest-agent.md"
  Assert (Test-Path $pa) "playtest-agent.md is missing"
  $paText = Get-Content $pa -Raw
  Assert ($paText -match '(?m)^name:\s*playtest-agent\s*$') "playtest-agent frontmatter name is wrong"
  $ptTools = ([regex]::Match($paText, '(?m)^tools:\s*(.+)$')).Groups[1].Value
  Assert ($ptTools -notmatch '\bWrite\b' -and $ptTools -notmatch '\bEdit\b') "playtest-agent must not have Write/Edit - it structures the test, dev-agent implements"
  Assert ($paText -match '(?i)cannot score fun|no exit code for feel') "playtest-agent must hand the feel/fun verdict to the human"

  # /build routes it for experiences and records via -Playtested
  $build = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  Assert ($build -match '(?i)playtest-agent') "/build does not route playtest-agent"
  Assert ($build -match '-Playtested') "/build does not tell close-unit to record the playtest"

  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "game"; New-Item -ItemType Directory -Force "$p\docs","$p\src" | Out-Null
    "# TEDD`n`nStatus: LOCKED`nSecurity review: NOT-REQUIRED (local game, no network)`n`n## Experience vision`nfast, punchy arcade feel`n`n## Contracts`n### C1 - score`npoints" | Set-Content "$p\docs\TEDD.md" -Encoding UTF8
    "# Stories`n`n### Story S1: play   <!-- Status: DOING -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    ("# Tasks`n`n## Build order`n`n" +
     "### [ ] T1.1 - player   (Story S1)`n- **Goal:** move`n`n" +
     "### [ ] T1.2 - enemy    (Story S1)`n- **Goal:** chase`n`n" +
     "### [ ] T1.3 - score    (Story S1)`n- **Goal:** points") | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "public class Player {}" | Set-Content "$p\src\Player.cs" -Encoding UTF8
    # close-unit refuses a close with no Build command in CLAUDE.md (it never reaches the playtest check)
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m "scaffold"
    $ErrorActionPreference = $prev; Pop-Location

    # an experience with code but NO recorded playtest -> doc-stats flags [playtest]
    $find1 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($find1 -match '\[playtest\]') "doc-stats did not flag an experience with no recorded playtest"

    # close T1.1 WITHOUT -Playtested while gameplay code is staged -> in-loop WARN (still closes)
    "public class Enemy {}" | Set-Content "$p\src\Enemy.cs" -Encoding UTF8
    $c1 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") -ProjectDir $p -Id T1.1 -Title "player" -NoReindex 2>&1 | Out-String
    Assert ($c1 -match '(?i)experience code changed') "close-unit did not WARN on experience code with no playtest"

    # close T1.2 WITH -Playtested -> the commit body carries the trailer, and no WARN
    "public class Score {}" | Set-Content "$p\src\Score.cs" -Encoding UTF8
    $c2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") -ProjectDir $p -Id T1.2 -Title "enemy" -Playtested -PlaytestNote "core loop" -NoReindex 2>&1 | Out-String
    Assert ($c2 -notmatch '(?i)experience code changed') "close-unit WARNed even though -Playtested was passed"
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $bodies = (git log --format=%B | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($bodies -match '(?im)^\s*Playtested:\s*core loop') "close-unit -Playtested did not stamp 'Playtested:' into the commit body"

    # now that a commit records a playtest -> doc-stats is quiet on [playtest]
    $find2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($find2 -notmatch '\[playtest\]') "doc-stats still flags [playtest] after a commit recorded the playtest"
  } finally { Remove-Sandbox $sb }
}

Test-Case "STYLE.md is the visual contract: scaffolded, wired, and doc-stats flags CSS off the palette" {
  # cms3 shipped a UI with no design TARGET - Tailwind named in CLAUDE.md, hand-rolled ad-hoc CSS in the
  # build, a nav linking to nothing. STYLE.md pins the LOOK (palette/type/tone/branding), human-owned;
  # ux-agent reviews against it and doc-stats reads the palette hexes and WARNs when the CSS drifts off them.

  # scaffolded by new-project
  $sbA = New-Sandbox
  try {
    $pj = Join-Path $sbA "np"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $pj 2>&1 | Out-Null
    Assert (Test-Path (Join-Path $pj "docs\STYLE.md")) "scaffold did not create docs\STYLE.md"
    Assert (Test-Path (Join-Path $pj "docs\UI-TOOLING.md")) "scaffold did not create docs\UI-TOOLING.md"
  } finally { Remove-Sandbox $sbA }

  # wired: /design fills it, taskmap tags [ui] + emits nav + cites it, ux-agent reviews against it
  Assert ((Get-Content (Join-Path $kit "global\commands\design.md") -Raw) -match 'STYLE\.md') "/design does not set up docs/STYLE.md"
  $tm = Get-Content (Join-Path $kit "global\commands\taskmap.md") -Raw
  Assert ($tm -match '\[ui\]' -and $tm -match 'STYLE\.md') "/taskmap does not tag [ui] tasks or cite STYLE.md"
  Assert ($tm -match '(?i)navigation') "/taskmap does not tell it to emit the navigation/shell task"
  $ux = Get-Content (Join-Path $kit "global\agents\ux-agent.md") -Raw
  Assert ($ux -match 'STYLE\.md') "ux-agent does not review against STYLE.md"
  # the offline see->adjust loop: ux-agent reviews the RENDERED screenshot (a picture beats prose), and the
  # STYLE template carries reference images - this is what would have caught cms3's unstyled-render failure.
  Assert ($ux -match '(?i)describe_image' -and $ux -match '(?i)screenshot') "ux-agent does not make the rendered screenshot a first-class review input"
  Assert ((Get-Content (Join-Path $kit "global\commands\build.md") -Raw) -match '(?i)screenshot') "/build [ui] step does not capture a screenshot for the UX review"
  Assert ((Get-Content (Join-Path $kit "templates\_common\docs\STYLE.md") -Raw) -match '(?m)^## Reference') "STYLE.md template has no ## Reference section for reference images"
  $uiDoc = Get-Content (Join-Path $kit "templates\_common\docs\UI-TOOLING.md") -Raw
  Assert ($uiDoc -match 'superdesign' -and $uiDoc -match 'shadcn' -and $uiDoc -match '(?i)installs NONE') "UI-TOOLING.md is missing the verified tools or the 'kit installs none' framing"

  # doc-stats [style]: filled palette + off-palette CSS -> WARN; on-palette -> quiet; unfilled -> quiet
  $sbB = New-Sandbox
  try {
    $p = Join-Path $sbB "web"; New-Item -ItemType Directory -Force "$p\docs","$p\src\css" | Out-Null
    "# Design`n`nStatus: LOCKED`n`n## Contracts`n### C1`nx" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: one   <!-- Status: DOING -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Tasks`n`n## Build order`n`n### [ ] T1.1 - a [ui]   (Story S1)`n- **Goal:** x" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Style`n`n## Palette`n| Token | Hex | Use |`n|---|---|---|`n| bg | #2b2b2b | background |`n| text | #e8e0d0 | text |`n| primary | #7a8450 | actions |" | Set-Content "$p\docs\STYLE.md" -Encoding UTF8

    ".a{color:#ff0000}.b{background:#00ff00}.c{border-color:#0000ff}.d{color:#123456}" | Set-Content "$p\src\css\site.css" -Encoding UTF8
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out -match '\[style\]') "doc-stats did not flag CSS that drifts off the STYLE.md palette"

    ".a{color:#e8e0d0;background:#2b2b2b}.b{color:#7a8450}" | Set-Content "$p\src\css\site.css" -Encoding UTF8
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out2 -notmatch '\[style\]') "doc-stats flagged [style] even though the CSS uses only palette colors"

    # the shipped template palette is UNFILLED (<hex> placeholders) - it must NOT produce a false finding
    Copy-Item (Join-Path $kit "templates\_common\docs\STYLE.md") "$p\docs\STYLE.md" -Force
    ".a{color:#ff0000}.b{background:#00ff00}.c{border-color:#0000ff}.d{color:#123456}" | Set-Content "$p\src\css\site.css" -Encoding UTF8
    $out3 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out3 -notmatch '\[style\]') "doc-stats flagged [style] on an UNFILLED palette template"
  } finally { Remove-Sandbox $sbB }
}

Test-Case "the stop guard AUDITS -Ack and escalates on a frozen HEAD; doc-stats consolidates the gap as [integrity]" {
  # The measured ceiling: a run did all work inline, hand-ticked the tasks, -Ack'd dad-guard TWICE, and ended
  # with HEAD never moving - nothing committed. A Stop hook cannot stop a shell command (fail-open is the
  # design), so the override is now AUDITED + ESCALATING, and the hand-tick gap is one loud [integrity]
  # finding (with the frozen HEAD + the -Ack count) instead of 36 [dev] lines that read like a to-do list.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $guard = Join-Path $kit "dad-guard.ps1"
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\src" | Out-Null
    "# Design`n`nStatus: LOCKED`n`n## Contracts`n### C1`nx" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: one   <!-- Status: DOING -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    $tl = @("# Tasks","","## Build order","")
    1..6 | ForEach-Object { $tl += "### [x] T1.$_ - task $_   (Story S1)"; $tl += "- **Goal:** x"; $tl += "" }
    $tl | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "class A {}" | Set-Content "$p\src\a.cs" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m "scaffold - no task ids here"
    $ErrorActionPreference = $prev; Pop-Location

    # 6 ticked-but-uncommitted units -> ONE [integrity] line, not 6 [dev] lines
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out -match '\[integrity\]') "doc-stats did not consolidate the hand-tick gap into an [integrity] finding"
    Assert ((@($out -split "`n" | Where-Object { $_ -match '\[dev\]\s*T1\.' })).Count -eq 0) "doc-stats still emitted per-task [dev] spam instead of the [integrity] headline"
    # the STATE FACTS line must QUALIFY the [x] count, not present the fabricated total as a bare fact - a
    # real audit read "tasks 44/44 [x]" as "44 verified" while [integrity] said 32 were hand-ticked lies.
    Assert ($out -match '(?i)\bUNVERIFIED\b') "STATE FACTS did not qualify the hand-ticked task count as UNVERIFIED"
    Assert ($out -notmatch '(?m)tasks 6/6 \[x\] \| next') "STATE FACTS still shows a bare '6/6 [x]' next to 6 uncommitted tasks"

    # -Ack records the override; a repeat ack with HEAD unchanged ESCALATES
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Ack -Reason "spike" -ProjectDir $p | Out-Null
    Assert (Test-Path "$p\.claude\.dad-ack-log") "-Ack did not record the override to .claude\.dad-ack-log"
    $ack2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Ack -ProjectDir $p 2>&1 | Out-String
    Assert ($ack2 -match '(?i)fabrication pattern|ack #2') "a repeat -Ack with a frozen HEAD did not escalate"

    # and [integrity] now surfaces the override count
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out2 -match '(?i)overridden \(-Ack\)') "[integrity] did not surface the -Ack override count"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad watch alarms when the session is BUSY but git HEAD is frozen (the run11 no-progress spiral)" {
  # run9 + run11 each churned ~24h editing constantly with HEAD frozen and 0 commits, until a timeout - and
  # the idle check (keyed on file SILENCE) can never see it. Run the watcher against a repo where the disk
  # stays busy but nothing commits, and assert the NO-PROGRESS alarm fires. Skips without git.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force $p | Out-Null
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    "x" | Set-Content "$p\a.txt"; git add -A; git -c user.name=t -c user.email=t@t commit -q -m init
    $ErrorActionPreference = $prev; Pop-Location

    # tiny no-progress threshold (~1.8s); never idle (IdleMinutes huge); we keep WRITING without committing
    $outFile = Join-Path $sb "watch.out"
    $proc = Start-Process powershell -PassThru -WindowStyle Hidden -RedirectStandardOutput $outFile -ArgumentList @(
      "-NoProfile","-ExecutionPolicy","Bypass","-File",(Join-Path $kit "dad-watch.ps1"),
      "-ProjectDir",$p,"-PollSeconds","1","-IdleMinutes","999","-NoProgressMinutes","0.03","-NoBeep")
    try {
      foreach ($i in 1..12) { Start-Sleep -Milliseconds 600; "tick $i" | Set-Content "$p\a.txt" }
      Start-Sleep -Seconds 1
    } finally {
      try { Stop-Process -Id $proc.Id -Force -ErrorAction SilentlyContinue } catch { }
      Start-Sleep -Milliseconds 300
    }
    $out = if (Test-Path $outFile) { Get-Content $outFile -Raw } else { "" }
    Assert ($out -match '(?i)NO PROGRESS') "dad watch did not alarm on busy-but-HEAD-frozen (no-progress spiral)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad env + dad corpus: create, list, SAFE-archive on remove, restore (knowledge corpora pilot)" {
  # Persistent, cited knowledge banks projects consult instead of re-researching. An environment is an
  # isolated tree; a corpus is a folder + CORPUS.md manifest under it. REMOVE must be SAFE (zip archive, not
  # a hard delete). Point the root at a sandbox so the real user profile is untouched.
  $sb = New-Sandbox
  $prevRoot = $env:DRDAD_ENV_ROOT
  try {
    $env:DRDAD_ENV_ROOT = Join-Path $sb "envs"
    $envPs = Join-Path $kit "env.ps1"; $corpusPs = Join-Path $kit "corpus.ps1"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $envPs new dotnet-web -Quiet | Out-Null
    Assert (Test-Path (Join-Path $env:DRDAD_ENV_ROOT "dotnet-web\corpora")) "dad env new did not create the environment"
    $list = & powershell -NoProfile -ExecutionPolicy Bypass -File $envPs list 2>&1 | Out-String
    Assert ($list -match 'dotnet-web') "dad env list did not show the new environment"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs new security -Env dotnet-web -Quiet | Out-Null
    $cdir = Join-Path $env:DRDAD_ENV_ROOT "dotnet-web\corpora\security"
    Assert (Test-Path (Join-Path $cdir "CORPUS.md")) "dad corpus new did not scaffold CORPUS.md"
    Assert (Test-Path (Join-Path $cdir "sources")) "dad corpus new did not create sources\"

    # dad corpus check: a freshly-scaffolded corpus is the TEMPLATE (unfilled) -> [corpus] findings; a filled,
    # sourced, indexed one is clean. This is the honesty gate /corpus validates with before any dialogue.
    $chk = & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs check security -Env dotnet-web 2>&1 | Out-String
    Assert ($chk -match '\[corpus\]') "dad corpus check did not flag the unfilled template"
    Assert ($chk -match "(?i)'## Goal' is unfilled") "dad corpus check did not flag the empty Goal"
    $filled = "# Corpus: security`r`n`r`n## Goal`r`nCurrent cited ASP.NET security practice.`r`n`r`n## Scope`r`n- In: web security`r`n- Out: native apps`r`n`r`n## Sources`r`n- https://learn.microsoft.com/aspnet - official docs`r`n`r`n## Build & refresh`r`n- Ingest monthly`r`n"
    [System.IO.File]::WriteAllText((Join-Path $cdir "CORPUS.md"), $filled, (New-Object System.Text.UTF8Encoding($false)))
    New-Item -ItemType Directory -Force (Join-Path $cdir ".index") | Out-Null
    $chk2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs check security -Env dotnet-web 2>&1 | Out-String
    Assert ($chk2 -match '(?i)none - the corpus is filled') "dad corpus check flagged a filled, sourced, indexed corpus"

    # dad corpus refresh is a recognized action (reindex verb; the full grab-latest cycle is /corpus refresh).
    # On a missing corpus it reports 'no such corpus', NOT 'unknown action' - proving it is wired (no Ollama).
    $rf = & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs refresh nope -Env dotnet-web 2>&1 | Out-String
    Assert ($rf -notmatch '(?i)unknown action') "dad corpus refresh is not a recognized action"

    # dad corpus ingest is a recognized action (corpus-scoped web fetch, the fix for ingest landing in a
    # project). On a missing corpus it says 'no such corpus', NOT 'unknown action' - proving it is wired.
    $ig = & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs ingest nope "http://x.invalid/y" -Env dotnet-web 2>&1 | Out-String
    Assert ($ig -notmatch '(?i)unknown action') "dad corpus ingest is not a recognized action"

    # SAFE remove: archives to a dated zip, removes the live folder
    & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs remove security -Env dotnet-web -Quiet | Out-Null
    Assert (-not (Test-Path $cdir)) "dad corpus remove did not remove the live folder"
    $zip = @(Get-ChildItem (Join-Path $env:DRDAD_ENV_ROOT "dotnet-web\corpora\_archive") -Filter "security_*.zip" -ErrorAction SilentlyContinue)
    Assert ($zip.Count -eq 1) "dad corpus remove did not archive to a dated zip (found $($zip.Count))"

    # restore brings it back from the zip
    & powershell -NoProfile -ExecutionPolicy Bypass -File $corpusPs restore $zip[0].FullName -Env dotnet-web -Quiet | Out-Null
    Assert (Test-Path (Join-Path $cdir "CORPUS.md")) "dad corpus restore did not bring the corpus back"

    # env remove is also safe-archive
    & powershell -NoProfile -ExecutionPolicy Bypass -File $envPs remove dotnet-web -Quiet | Out-Null
    Assert (-not (Test-Path (Join-Path $env:DRDAD_ENV_ROOT "dotnet-web"))) "dad env remove did not remove the live env"
    Assert (@(Get-ChildItem (Join-Path $env:DRDAD_ENV_ROOT "_archive") -Filter "dotnet-web_*.zip" -ErrorAction SilentlyContinue).Count -eq 1) "dad env remove did not archive the env"
  } finally {
    if ($null -ne $prevRoot) { $env:DRDAD_ENV_ROOT = $prevRoot } else { Remove-Item Env:\DRDAD_ENV_ROOT -ErrorAction SilentlyContinue }
    Remove-Sandbox $sb
  }
}

Test-Case "[domain] flags a pinned-but-unbuilt entity, honors the None escape, and stays silent when built" {
  # The structural gap behind "dev invents its own entity shape per story": the design pins the shared nouns
  # in ## Domain model, but nothing checked them against what got built. This COARSE check (entity-NAME
  # existence vs API-SURFACE) turns a pinned-but-unbuilt entity into an informative WARN that hands over the
  # pinned list to build toward - and stays silent when there is no model or no drift, so it never nags.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $designWithModel = @(
      '# Design', '', 'Status: LOCKED', '', '## Contracts', '### C1: x', '- **Worked example:** x', '',
      '## Domain model', '### Page', '- **Fields:** Id: int, Slug: string', '### User', '- **Fields:** Id: int', '',
      '## Out of scope')
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 $designWithModel
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 @('# Stories', '', '### Story S1: one   <!-- Status: DOING -->')
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 @('# Tasks', '', '## Build order', '', '### [ ] T1.1 - x   (Story S1)', '- **Goal:** x')
    # API-SURFACE has Page but NOT User -> User is pinned-but-unbuilt
    Set-Content "$p\docs\API-SURFACE.md" -Encoding UTF8 @('# API surface', '', '## This solution', '', '### App', '', '`class Page`', '  - `int Id`')
    $ds = Join-Path $kit "doc-stats.ps1"

    # 1) drift: User pinned but not built -> [domain] fires, NAMES User, and lists the pinned set as the target
    $flat = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) -replace '\s+',' ')
    Assert ($flat -match '\[domain\]') "doc-stats did not flag the pinned-but-unbuilt entity"
    Assert ($flat -match 'surface: User') "[domain] did not name the unbuilt entity (User)"
    Assert ($flat -match 'Pinned: Page, User') "[domain] did not list the pinned entities to build toward"

    # 2) 'None (no persisted domain).' suppresses it even though User is still unbuilt (the stateless escape)
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 @(
      '# Design', '', 'Status: LOCKED', '', '## Contracts', '### C1: x', '- **Worked example:** x', '',
      '## Domain model', 'None (no persisted domain).', '', '## Out of scope')
    $none = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($none -notmatch '\[domain\]') "[domain] fired on a project that declared None (no persisted domain)"

    # 3) restore the model and build User too -> no drift -> silent (a finding on good input is noise)
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 $designWithModel
    Add-Content "$p\docs\API-SURFACE.md" -Encoding UTF8 -Value '`class User`'
    $built = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($built -notmatch '\[domain\]') "[domain] still fired after every pinned entity was built"
  } finally { Remove-Sandbox $sb }
}

Test-Case "[research] flags an opinion-heavy or [research]-tagged task with no pinned Refs, silent when grounded" {
  # run9 measured the cost: a small model spiralled 26h reinventing antiforgery-in-tests that NO task pinned.
  # An opinion-heavy task (oauth/antiforgery/jwt/payments/migrations/identity) - or one tagged [research] -
  # must carry a `Refs:` line pointing at the contract/SOURCE/RECIPE that decides the how. doc-stats WARNs
  # when it does not, names those tasks, and stays silent for a plain task or once Refs is filled.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 @('# Design', '', 'Status: LOCKED', '', '## Contracts', '### C1: x', '- **Worked example:** x')
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 @('# Stories', '', '### Story S1: one   <!-- Status: DOING -->')
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 @(
      '# Tasks', '', '## Build order', '', '## Tasks', '',
      '### [ ] T1.1 - Home page list   (Story S1)', '- **Goal:** show pages', '',
      '### [ ] T1.2 - Antiforgery on admin forms   (Story S1)', '- **Goal:** protect POSTs', '',
      '### [ ] T1.3 - OAuth login [research]   (Story S1)', '- **Goal:** external sign-in')
    $ds = Join-Path $kit "doc-stats.ps1"

    # T1.2 (keyword) + T1.3 (tag) ungrounded; T1.1 plain must NOT flag
    $flat = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) -replace '\s+',' ')
    Assert ($flat -match '\[research\] 2 opinion-heavy') "[research] did not flag exactly the two ungrounded opinion-heavy tasks (T1.1 must be excluded)"
    Assert ($flat -match '\[research\][^\[]*T1\.2') "[research] did not name the antiforgery task (keyword match)"
    Assert ($flat -match '\[research\][^\[]*T1\.3') "[research] did not name the [research]-tagged OAuth task"

    # ground with a Refs line -> silent (a finding on grounded input is noise)
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 @(
      '# Tasks', '', '## Build order', '', '## Tasks', '',
      '### [ ] T1.2 - Antiforgery on admin forms   (Story S1)', '- **Goal:** protect POSTs', '- **Refs:** C1, R3', '')
    $flat2 = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) -replace '\s+',' ')
    Assert ($flat2 -notmatch '\[research\]') "[research] still fired after the opinion-heavy task was given a Refs line"
  } finally { Remove-Sandbox $sb }
}

# --- T46.21: three doc-stats findings that misread FINISHED work ------------------------------------
# Seen on this kit after the S38-S45 back-fill closes: [research] named a task that was [x] (its Refs line
# had moved to docs/archive with its body), the no-tasks [taskmap] finding named two stories that were
# DONE, and "no commit mentions it" missed T46.1 and T46.2 because 'T46.15' and 'T46.20' contain them.
function Invoke-T4621Findings([string]$p) {
  return (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String)
}
# One more commit in a fixture repo: a real (non-doc) file changes too, so the doc-only-commit check stays out of it.
function Add-T4621Commit([string]$p, [string]$subject) {
  $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try {
    if (-not (Test-Path "$p\src")) { New-Item -ItemType Directory -Force "$p\src" | Out-Null }
    Add-Content "$p\src\a.cs" -Encoding UTF8 -Value "// $subject"
    git -C $p add -A 2>&1 | Out-Null
    git -C $p -c user.name=t -c user.email=t@t commit -q -m $subject 2>&1 | Out-Null
    if ($LASTEXITCODE -ne 0) { throw "fixture commit '$subject' failed (git exit $LASTEXITCODE)" }
  } finally { $ErrorActionPreference = $prev }
}

Test-Case "T46.21 (a): [research] skips a task that is [x] (its Refs line went to the archive with its body); the same task as [ ] still raises it" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 @('# Design', '', 'Status: LOCKED', '', '## Contracts', '### C1: x', '- **Worked example:** x')
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 @('# Stories', '', '### Story S1: one   <!-- Status: DOING -->')
    # T1.2: keyword in the heading, body archived (no Refs line left). T1.3: tagged, a keyword in its body.
    $doneTasks = @(
      '# Tasks', '', '## Build order', '', '## Tasks', '',
      '### [ ] T1.1 - Home page list   (Story S1)', '- **Goal:** show pages', '',
      '### [x] T1.2 - Migrate the content store   (Story S1)', '- archived: docs/archive/TASKS-S1.md (commit abc1234)', '',
      '### [x] T1.3 - External sign-in [research]   (Story S1)', '- **Goal:** oauth login', '')
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 $doneTasks
    $flat = ((Invoke-T4621Findings $p) -replace '\s+',' ')
    Assert ($flat -match 'STATE FINDINGS') "doc-stats -Findings did not run on the fixture: $flat"
    Assert ($flat -notmatch '\[research\]') "[research] fired on tasks that are [x] - finished work has no 'how' left to invent: $flat"

    # the same T1.2 as [ ] is work still to be built -> named; T1.3 stays [x] -> not named
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 ($doneTasks | ForEach-Object { $_ -replace '^### \[x\] T1\.2 ', '### [ ] T1.2 ' })
    $flat2 = ((Invoke-T4621Findings $p) -replace '\s+',' ')
    Assert ($flat2 -match '\[research\] 1 opinion-heavy') "[research] did not flag exactly the one OPEN opinion-heavy task: $flat2"
    Assert ($flat2 -match '\[research\][^\[]*T1\.2') "[research] did not name the open task T1.2"
    Assert ($flat2 -notmatch '\[research\][^\[]*T1\.3') "[research] named T1.3, which is [x]"

    # an open ungrounded task is still reported when the NEXT heading is a done task, and the done task's
    # own Refs line does not ground the open one before it
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 @(
      '# Tasks', '', '## Build order', '', '## Tasks', '',
      '### [ ] T1.4 - JWT bearer tokens   (Story S1)', '- **Goal:** sign requests', '',
      '### [x] T1.5 - Payment page   (Story S1)', '- **Goal:** take a card', '- **Refs:** C1', '')
    $flat3 = ((Invoke-T4621Findings $p) -replace '\s+',' ')
    Assert ($flat3 -match '\[research\] 1 opinion-heavy[^\[]*T1\.4') "an open ungrounded task followed by a done task was not reported: $flat3"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T46.21 (b): the [taskmap] no-tasks finding leaves out a DONE story and still names an open story with no tasks" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 @('# Design', '', 'Status: LOCKED', '', '## Contracts', '### C1: x', '- **Worked example:** x')
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 @(
      '# Tasks', '', '## Build order', '', '## Tasks', '',
      '### [ ] T1.1 - Home page list   (Story S1)', '- **Goal:** show pages', '')
    # S2 was closed by close-unit before a task map covered it: DONE, no tasks -> nothing left for /build to miss
    $twoStories = @('# Stories', '', '### Story S1: one   <!-- Status: DOING -->', '',
                    '### Story S2: two   <!-- Status: DONE closed:close-unit -->')
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 $twoStories
    $out = Invoke-T4621Findings $p
    Assert ($out -match 'STATE FINDINGS') "doc-stats -Findings did not run on the fixture: $out"
    Assert ($out -notmatch 'have NO tasks') "the no-tasks finding fired for a story that is DONE: $out"

    # an OPEN story with no tasks is exactly what the finding is for - and the numbers in it stay true
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 ($twoStories + @('', '### Story S3: three   <!-- Status: TODO -->'))
    $noTasks = @((Invoke-T4621Findings $p) -split "`r?`n" | Where-Object { $_ -match 'have NO tasks' })
    Assert ($noTasks.Count -eq 1) "expected one no-tasks finding for the open story S3, got $($noTasks.Count)"
    Assert ($noTasks[0] -match '\[taskmap\] 1 of 2 open stories have NO tasks \(S3\)') "the no-tasks finding does not read '1 of 2 open stories ... (S3)': $($noTasks[0])"
    Assert ($noTasks[0] -notmatch '\bS2\b') "the no-tasks finding names S2, which is DONE: $($noTasks[0])"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T46.21 (c): a commit subject naming only T1.10 does not cover a ticked T1.1 ([dev], the UNVERIFIED count and a hand-ticked story's commit test match an id with boundaries)" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\src" | Out-Null
    Set-Content "$p\docs\DESIGN.md" -Encoding UTF8 @('# Design', '', 'Status: LOCKED', '', '## Contracts', '### C1: x', '- **Worked example:** x')
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 @('# Stories', '', '### Story S1: one   <!-- Status: DOING -->')
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8 @(
      '# Tasks', '', '## Build order', '', '## Tasks', '',
      '### [x] T1.1 - first   (Story S1)', '- **Goal:** x', '',
      '### [x] T1.10 - tenth   (Story S1)', '- **Goal:** y', '')
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git -C $p init -q 2>&1 | Out-Null; git -C $p config core.autocrlf false
    $ErrorActionPreference = $prev
    Add-T4621Commit $p "T1.10: tenth"

    # the only subject is 'T1.10: tenth' - it contains the text 'T1.1' but does not name that task
    $out = Invoke-T4621Findings $p
    Assert ($out -match '\[dev\] T1\.1 is done but no commit mentions it') "T1.1 (ticked, no commit of its own) was hidden by 'T1.10' in another subject: $out"
    Assert ($out -notmatch '\[dev\] T1\.10 is done') "T1.10 is named by a commit subject and was still reported: $out"
    Assert ($out -match '2/2 \[x\] \(1 committed, 1 UNVERIFIED\)') "STATE FACTS does not count T1.1 as UNVERIFIED: $out"

    # a subject that names T1.1 itself clears both
    Add-T4621Commit $p "T1.1: first"
    $out2 = Invoke-T4621Findings $p
    Assert ($out2 -notmatch '\[dev\] T1\.1 is done') "T1.1 is still reported after a commit named it: $out2"
    Assert ($out2 -notmatch 'UNVERIFIED') "STATE FACTS still shows an UNVERIFIED task after every ticked task was named by a commit: $out2"

    # the hand-ticked STORY check asks the same question: S1 is DONE with no stamp and all its tasks [x], and
    # the only subject that contains 'S1' has it inside 'ps1' and 'S10' -> not a commit for S1 -> flagged
    Set-Content "$p\docs\STORIES.md" -Encoding UTF8 @('# Stories', '', '### Story S1: one   <!-- Status: DONE -->')
    Add-T4621Commit $p "tidy close-unit.ps1 notes ahead of S10"
    $out3 = Invoke-T4621Findings $p
    Assert ($out3 -match 'story S1 is marked DONE but has NO close-unit stamp') "a hand-ticked S1 passed as committed because 'ps1' / 'S10' contain its id: $out3"
    Add-T4621Commit $p "S1: one"
    $out4 = Invoke-T4621Findings $p
    Assert ($out4 -notmatch 'story S1 is marked DONE') "a stamp-less S1 with all tasks [x] and a commit naming S1 was flagged: $out4"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats flags a default-scaffold entry point (the bare home page cms3 shipped)" {
  # The front door fell through every UI check: the home view was never a [ui] task, so ux-agent never looked,
  # and the nav-links check passed because links existed (just auth-gated). A stock-scaffold home is greppable.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "web"; New-Item -ItemType Directory -Force "$p\docs","$p\src\CMS\Views\Home" | Out-Null
    "# Design`n`nStatus: LOCKED`n`n## Contracts`n### C1`nx" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: one   <!-- Status: DOING -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Tasks`n`n## Build order`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    ('@{ ViewData["Title"] = "Home Page"; }' + "`n<h1>Welcome</h1>`n<p>Learn about building Web apps with ASP.NET Core.</p>") | Set-Content "$p\src\CMS\Views\Home\Index.cshtml" -Encoding UTF8

    $ds = Join-Path $kit "doc-stats.ps1"
    $flat = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) -replace '\s+',' ')
    Assert ($flat -match '(?i)\[ui\].*DEFAULT SCAFFOLD') "doc-stats did not flag the default-scaffold entry point"

    # a real home view -> silent
    ('@{ ViewData["Title"] = "Home"; }' + "`n<h1>My CMS</h1>`n<a asp-controller='Pages' asp-action='Index'>Browse pages</a>") | Set-Content "$p\src\CMS\Views\Home\Index.cshtml" -Encoding UTF8
    $flat2 = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) -replace '\s+',' ')
    Assert ($flat2 -notmatch '(?i)DEFAULT SCAFFOLD') "doc-stats flagged a real home view as scaffold"
  } finally { Remove-Sandbox $sb }
}

Test-Case "only close-unit may close a story: it stamps, a hand-tick is flagged, dad tidy cleans" {
  # Measured, cms3: 5/5 stories marked DONE with 21 tasks still open and 4 commits - the DONE markers were
  # written by hand, not by close-unit. Now close-unit stamps 'closed:close-unit' when it rolls a story up,
  # and doc-stats flags a DONE marker lacking that stamp UNLESS the story also looks genuinely closed (all
  # tasks [x] AND a commit mentions it) - so a legit legacy close stays silent, a fabricated one lights up.
  if (-not $haveGit) { Skip-Case "git is not installed" }

  # close-unit stamps the provenance token
  Assert ((Get-Content (Join-Path $kit "close-unit.ps1") -Raw) -match 'closed:close-unit') "close-unit does not stamp story-close provenance"

  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED`nSecurity review: NOT-REQUIRED (test)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    # S1 hand-ticked DONE, tasks NOT all done, no commit  -> flagged
    # S2 hand-ticked DONE but all tasks [x] and a commit mentions it  -> legit-looking, NOT flagged
    "# Stories`n`n### Story S1: one   <!-- Status: DONE -->`n`n### Story S2: two   <!-- Status: DONE -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Tasks`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [x] T2.1 - b   (Story S2)`n- **Goal:** y" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m "work on S2 done"
    $ErrorActionPreference = $prev; Pop-Location
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out -match '(?i)story S1 is marked DONE but has NO close-unit stamp') "a hand-ticked, incomplete DONE was not flagged"
    Assert ($out -notmatch '(?i)story S2 is marked DONE') "a story that looks genuinely closed (all tasks [x] + commit) was wrongly flagged"

    # dad tidy: lists junk by default, removes with -Fix, empties _tmp, preserves real files
    New-Item -ItemType Directory -Force "$p\_tmp","$p\src" | Out-Null
    "keep" | Set-Content "$p\src\Program.cs" -Encoding UTF8
    "x" | Set-Content "$p\IMPLEMENTATION_SUMMARY.md" -Encoding UTF8
    "x" | Set-Content "$p\build.binlog" -Encoding UTF8
    "scratch" | Set-Content "$p\_tmp\note.txt" -Encoding UTF8
    $tidy = Join-Path $kit "tidy.ps1"
    Assert (Test-Path $tidy) "tidy.ps1 is missing"
    $list = & powershell -NoProfile -ExecutionPolicy Bypass -File $tidy -ProjectDir $p 2>&1 | Out-String
    Assert ($list -match '(?i)WOULD remove') "tidy did not list junk in the default (no -Fix) mode"
    Assert (Test-Path "$p\IMPLEMENTATION_SUMMARY.md") "tidy removed a file WITHOUT -Fix - default must be safe"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $tidy -ProjectDir $p -Fix 2>&1 | Out-Null
    Assert (-not (Test-Path "$p\IMPLEMENTATION_SUMMARY.md")) "tidy -Fix did not remove the ad-hoc summary"
    Assert (-not (Test-Path "$p\build.binlog")) "tidy -Fix did not remove the binlog"
    Assert (@(Get-ChildItem "$p\_tmp" -Force).Count -eq 0) "tidy -Fix did not empty _tmp/"
    Assert (Test-Path "$p\src\Program.cs") "tidy -Fix removed real source - it must only touch junk"
    Assert (Test-Path "$p\docs\DESIGN.md") "tidy -Fix removed docs"
    # tidy refuses a non-project path (same guard as free-locks)
    & powershell -NoProfile -ExecutionPolicy Bypass -File $tidy -ProjectDir $env:SystemRoot 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 2) "tidy operated on a system path - the guard failed"
  } finally { Remove-Sandbox $sb }

  # scaffold gitignores _tmp/ and *.binlog so scratch and build logs never get committed
  $sb2 = New-Sandbox
  try {
    $pj = Join-Path $sb2 "np"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $pj 2>&1 | Out-Null
    $gi = Get-Content (Join-Path $pj ".gitignore") -Raw
    Assert ($gi -match '(?m)^_tmp/') "scaffold does not gitignore _tmp/"
    Assert ($gi -match '(?m)^\*\.binlog') "scaffold does not gitignore *.binlog"
  } finally { Remove-Sandbox $sb2 }
}

Test-Case "doc-stats flags a hand-ticked task committed WITHOUT close-unit (doc-only commit, wrong shape)" {
  # A.3: haiku's real repo (ModelTest bake-off) never marked its story DONE (so the story hand-tick check
  # above never fires) and EVERY hand-ticked task WAS mentioned by some commit (so the "no commit mentions
  # it" [integrity] check stays silent too) - it just hand-committed docs\TASKS.md ALONE with messages like
  # "Mark T1.1 complete", a shape close-unit never writes and a file set close-unit never commits standalone.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $before = "# Task map`n`n## Tasks`n`n### [ ] T1.1 - hand ticked   (Story S1)`n- **Goal:** x`n" +
              "### [ ] T2.1 - real close   (Story S2)`n- **Goal:** y`n### [ ] T2.2 - stays open   (Story S2)`n- **Goal:** z"
    $before | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->`n`n### Story S2: Two   <!-- Status: TODO -->" |
      Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Project: t`n`n## Build / test`n- Build: ``exit 0``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base

    # hand-tick T1.1 directly (bypassing close-unit.ps1 entirely) and commit ONLY docs\TASKS.md
    ($before -replace '\[ \] T1\.1', '[x] T1.1') | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    git add docs\TASKS.md
    git -c user.name=t -c user.email=t@t commit -q -m "Mark T1.1 complete"
    $ErrorActionPreference = $prev; Pop-Location

    $ds = Join-Path $kit "doc-stats.ps1"
    $out1 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out1 -match '(?i)\[integrity\].*DOC-ONLY commit close-unit never made') "the hand-committed, wrong-shape tick was not flagged"
    Assert ($out1 -match 'T1\.1') "the finding did not name T1.1"

    # T2.1 closes for real, through close-unit - same doc-only file set (no code files in this fixture),
    # but the RIGHT message shape ("T2.1: real close") must clear it
    $cu = Join-Path $kit "close-unit.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T2.1 -Title "real close" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "close-unit failed to close T2.1"

    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out2 -notmatch "T2\.1 \(commit") "a real close-unit commit ('T2.1: real close') was wrongly flagged as hand-ticked"
    Assert ($out2 -match 'T1\.1') "the still-hand-ticked T1.1 finding disappeared after an unrelated close"

    # FALSE POSITIVE #1 (measured on this kit's own history, commits 7c99183/70a383f/d12d844): a
    # scribe-agent/taskmap-agent commit that SHARDS a new task into the backlog is ALSO a doc-only commit
    # naming the id - but it ADDS the task as [ ], it never ticks it, so it must NOT be flagged.
    $withNew = (Get-Content "$p\docs\TASKS.md" -Raw) + "`n### [ ] T3.1 - new work   (Story S3)`n- **Goal:** w"
    $withNew | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git add docs\TASKS.md
    git -c user.name=t -c user.email=t@t commit -q -m "TASKS: shard S3 into T3.1"
    $ErrorActionPreference = $prev; Pop-Location
    $out3 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out3 -notmatch "T3\.1 \(commit") "a sharding commit that ADDED a task (never ticked it) was wrongly flagged as hand-ticked"

    # FALSE POSITIVE #2 (measured on this kit's own history, commit 9afc835): close-unit's own STORY
    # roll-up commit is shaped around the TASK it closed ("T2.2: ...", never "S2: ..."), so a plain
    # substring/shape check on the STORY id never excludes it - and the diff legitimately shows the
    # story's Status:DONE line changing. Stories have their own dedicated stamp-based detector (the
    # hand-tick check above), so this mechanism must not ALSO fire on the story id here.
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T2.2 -Title "close the story" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "close-unit failed to close T2.2 (the last task of S2)"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S2.*Status: DONE closed:close-unit' -Quiet) "S2 did not roll up via close-unit as expected (test setup problem, not the fix)"
    $out4 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out4 -notmatch "S2 \(commit") "a close-unit story roll-up (commit shaped around the TASK id) was wrongly flagged as a hand-ticked STORY"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats flags project-root JUNK and a nav-less layout" {
  # Measured, cms3: the root was littered with ELEVEN ad-hoc SUMMARY/COMPLETE/IMPLEMENTATION files (which
  # CLAUDE.md forbids), FOUR path-mangled directories (a Windows path passed to bash, backslashes eaten, so
  # mkdir made one literal dir named DprojectsClaudeprojectscms3srcCMS), a committed .binlog, a duplicate
  # solution file, AND a shared layout that linked to none of the 5 controllers - the app had no nav. All
  # of it was the librarian's remit in PROSE and none of it held, so it is computed now.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "cms"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED`nSecurity review: NOT-REQUIRED (test)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $ds = Join-Path $kit "doc-stats.ps1"

    # plant each junk class
    "done stuff"           | Set-Content "$p\IMPLEMENTATION_SUMMARY.md" -Encoding UTF8
    "S2 done"              | Set-Content "$p\STORY_S2_COMPLETE.md" -Encoding UTF8
    "x"                    | Set-Content "$p\completed_tasks.txt" -Encoding UTF8
    "binlog"              | Set-Content "$p\msbuild.binlog" -Encoding UTF8
    "sln1" | Set-Content "$p\App.sln" -Encoding UTF8; "sln2" | Set-Content "$p\App.slnx" -Encoding UTF8
    New-Item -ItemType Directory -Force (Join-Path $p "DprojectsClaudeprojectscmssrcApp") | Out-Null   # mangled

    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out -match '(?i)ad-hoc status/summary file') "stray summary files were not flagged"
    # S15 AC2: the exemption is kit-root-only, so in this NON-kit root dad-run-summary.ps1 AND dad-notes.md are stray
    "x" | Set-Content "$p\dad-run-summary.ps1" -Encoding UTF8
    "x" | Set-Content "$p\dad-notes.md" -Encoding UTF8
    $outS15 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    $hyg = @($outS15 -split "`r?`n" | Where-Object { $_ -match 'ad-hoc status/summary file' }) -join ' '
    Assert ($hyg -match 'IMPLEMENTATION_SUMMARY\.md') "the stray finding does not name IMPLEMENTATION_SUMMARY.md"
    Assert ($hyg -match 'dad-run-summary') "a user project's own dad-run-summary.ps1 was exempt (the exemption must be kit-root-only)"
    Assert ($hyg -match 'dad-notes\.md') "the stray finding does not name dad-notes.md"
    Assert ($out -match '(?i)MANGLED path') "the mangled path directory was not flagged"
    Assert ($out -match '(?i)\.binlog') "the committed .binlog was not flagged"
    Assert ($out -match '(?i)2 solution files') "duplicate solution files were not flagged"
    # the user's own run exports must NOT be scolded
    "transcript" | Set-Content "$p\S5run.txt" -Encoding UTF8
    "transcript" | Set-Content "$p\run.txt" -Encoding UTF8
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out2 -notmatch 'S5run\.txt|(^|[^a-z])run\.txt') "a user run-export was wrongly flagged as junk"

    # NAVIGABILITY: controllers with a nav-less layout -> WARN; a layout that links them -> silent
    New-Item -ItemType Directory -Force "$p\src\App\Controllers","$p\src\App\Views\Shared" | Out-Null
    "public class HomeController {}"    | Set-Content "$p\src\App\Controllers\HomeController.cs" -Encoding UTF8
    "public class PagesController {}"   | Set-Content "$p\src\App\Controllers\PagesController.cs" -Encoding UTF8
    "public class AccountController {}" | Set-Content "$p\src\App\Controllers\AccountController.cs" -Encoding UTF8
    "<html><body>@RenderBody()</body></html>" | Set-Content "$p\src\App\Views\Shared\_Layout.cshtml" -Encoding UTF8
    $out3 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out3 -match '(?i)\[ui\].*links to NONE') "a nav-less layout with 3 controllers was not flagged"
    # now give the layout real nav links -> the [ui] finding clears
    '<html><body><nav><a asp-controller="Home" asp-action="Index">Home</a><a asp-controller="Pages">Pages</a><a asp-controller="Account">Login</a></nav>@RenderBody()</body></html>' |
      Set-Content "$p\src\App\Views\Shared\_Layout.cshtml" -Encoding UTF8
    $out4 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out4 -notmatch '(?i)\[ui\]') "a layout that links every controller still warned - false positive"

    # navigability is a WARN, never a hard FAIL (navigation design varies)
    Assert ($LASTEXITCODE -eq 0 -or $LASTEXITCODE -eq $null) "navigability must not hard-fail the run"
  } finally { Remove-Sandbox $sb }

  # prevention guidance is present where the junk is created
  $dv = Get-Content (Join-Path $kit "global\agents\dev-agent.md") -Raw
  Assert ($dv -match '(?i)backslash') "dev-agent does not warn against backslash paths under bash"
  Assert ($dv -match '(?i)ad-hoc status|summary') "dev-agent does not warn against ad-hoc summary files"
}

Test-Case "doc-stats -Junk exempts the kit's own dad-*.ps1/.cmd scripts but still flags real junk (S15)" {
  # Regression: dad-run-summary.ps1 matched the *summary* junk pattern and was reported as stray. Only
  # script extensions of dad-* are exempt; dad-notes.md / dad-summary.txt stay junk.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED`nSecurity review: NOT-REQUIRED (test)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $ds = Join-Path $kit "doc-stats.ps1"
    foreach ($n in "dad-run-summary.ps1","dad-run-summary.cmd","dad-other-notes.ps1",
                   "IMPLEMENTATION_SUMMARY.md","dad-notes.md","dad-summary.txt") {
      "x" | Set-Content (Join-Path $p $n) -Encoding UTF8
    }
    $raw = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Junk 2>&1 | Out-String
    $j = $raw | ConvertFrom-Json
    $stray = @($j.StrayFiles)
    # (a) NON-kit root: the exemption is kit-root-only, so a user project's own dad-*.ps1/.cmd IS stray
    Assert ($stray -contains "dad-run-summary.ps1") "a user project's dad-run-summary.ps1 was exempt (must be kit-root-only)"
    Assert ($stray -contains "dad-run-summary.cmd") "a user project's dad-run-summary.cmd was exempt (must be kit-root-only)"
    Assert ($stray -contains "dad-other-notes.ps1") "a user project's dad-other-notes.ps1 was exempt (must be kit-root-only)"
    Assert ($stray -contains "IMPLEMENTATION_SUMMARY.md") "IMPLEMENTATION_SUMMARY.md was not flagged as stray"
    Assert ($stray -contains "dad-notes.md") "dad-notes.md (non-script dad-*) was not flagged as stray"
    Assert ($stray -contains "dad-summary.txt") "dad-summary.txt (non-script dad-*) was not flagged as stray"
  } finally { Remove-Sandbox $sb }

  # (b) a sandbox COPY of doc-stats.ps1 that IS its own kit root: scripts exempt, non-script dad-* and real junk not
  $sb = New-Sandbox
  try {
    $kc = Join-Path $sb "kitcopy"; New-Item -ItemType Directory -Force $kc | Out-Null
    Copy-Item (Join-Path $kit "doc-stats.ps1") (Join-Path $kc "doc-stats.ps1")
    foreach ($n in "dad-run-summary.ps1","dad-run-summary.cmd","dad-other-notes.ps1",
                   "IMPLEMENTATION_SUMMARY.md","dad-notes.md","dad-summary.txt") {
      "x" | Set-Content (Join-Path $kc $n) -Encoding UTF8
    }
    $rawK = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kc "doc-stats.ps1") -ProjectDir $kc -Junk 2>&1 | Out-String
    $strayK = @(($rawK | ConvertFrom-Json).StrayFiles)
    Assert ($strayK -notcontains "dad-run-summary.ps1") "kit root: dad-run-summary.ps1 was flagged as stray"
    Assert ($strayK -notcontains "dad-run-summary.cmd") "kit root: dad-run-summary.cmd was flagged as stray"
    Assert ($strayK -notcontains "dad-other-notes.ps1") "kit root: dad-other-notes.ps1 was flagged as stray"
    Assert ($strayK -contains "IMPLEMENTATION_SUMMARY.md") "kit root: IMPLEMENTATION_SUMMARY.md was not flagged as stray"
    Assert ($strayK -contains "dad-notes.md") "kit root: dad-notes.md was not flagged as stray"
    Assert ($strayK -contains "dad-summary.txt") "kit root: dad-summary.txt was not flagged as stray"
    # trailing slash + different case on -ProjectDir still resolves to the kit root
    $rawK2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kc "doc-stats.ps1") -ProjectDir ($kc.ToUpper() + "\") -Junk 2>&1 | Out-String
    Assert (@(($rawK2 | ConvertFrom-Json).StrayFiles) -notcontains "dad-run-summary.ps1") "kit root (upper-case, trailing slash) was not recognised as the kit root"
  } finally { Remove-Sandbox $sb }

  # (c) hardening: root spelled differently from $PSScriptRoot (a DIFFERENT doc-stats scans another kit copy):
  # holding doc-stats.ps1 makes it the kit root regardless of path spelling; dad-notes.md still flagged
  $sb = New-Sandbox
  try {
    $kc = Join-Path $sb "kitcopy2"; New-Item -ItemType Directory -Force $kc | Out-Null
    Copy-Item (Join-Path $kit "doc-stats.ps1") (Join-Path $kc "doc-stats.ps1")
    foreach ($n in "dad-run-summary.ps1","dad-run-summary.cmd","dad-notes.md") { "x" | Set-Content (Join-Path $kc $n) -Encoding UTF8 }
    $rawH = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir ($kc.Replace('\','/') + "/") -Junk 2>&1 | Out-String
    $strayH = @(($rawH | ConvertFrom-Json).StrayFiles)
    Assert ($strayH -notcontains "dad-run-summary.ps1") "hardening: a root holding doc-stats.ps1 (scanned by another doc-stats) flagged dad-run-summary.ps1"
    Assert ($strayH -notcontains "dad-run-summary.cmd") "hardening: a root holding doc-stats.ps1 flagged dad-run-summary.cmd"
    Assert ($strayH -contains "dad-notes.md") "hardening: dad-notes.md was not flagged in a kit-root copy"
  } finally { Remove-Sandbox $sb }

  # AC1: in a NON-kit project the same files are flagged and tidy (dry run) names them; the kit root is clean
  $sb = New-Sandbox
  try {
    $ds = Join-Path $kit "doc-stats.ps1"
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED`nSecurity review: NOT-REQUIRED (test)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "x" | Set-Content "$p\dad-run-summary.ps1" -Encoding UTF8
    "x" | Set-Content "$p\dad-run-summary.cmd" -Encoding UTF8
    $f1 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($f1 -match 'ad-hoc status/summary file') "a user project's dad-run-summary.* did not trigger the ad-hoc summary finding"
    $t1 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "tidy.ps1") -ProjectDir $p 2>&1 | Out-String
    Assert ($t1 -match 'dad-run-summary') "tidy (dry run) does not list a user project's dad-run-summary"
    Assert ((Test-Path "$p\dad-run-summary.ps1") -and (Test-Path "$p\dad-run-summary.cmd")) "dry-run tidy removed files"
  } finally { Remove-Sandbox $sb }

  # AC3: the kit repo itself has no stray-summary finding, -Junk, or tidy listing for its own scripts
  $ds = Join-Path $kit "doc-stats.ps1"
  $fk = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $kit -Findings 2>&1 | Out-String
  Assert ($fk -notmatch 'ad-hoc status/summary') "the kit repo itself is flagged for ad-hoc status/summary files"
  $jk = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $kit -Junk 2>&1 | Out-String
  $strayKit = @(($jk | ConvertFrom-Json).StrayFiles)
  Assert (-not (@($strayKit | Where-Object { $_ -match '^dad-.+\.(ps1|cmd)$' }).Count)) "the kit root -Junk StrayFiles names a kit dad-* script: $($strayKit -join ', ')"
  $tk = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "tidy.ps1") -ProjectDir $kit 2>&1 | Out-String
  Assert ($tk -notmatch 'dad-run-summary') "tidy (dry run) on the kit root names dad-run-summary"
}

Test-Case "data-stats gates DATASET integrity, and the corpus indexes data files" {
  # /research captures SOURCES (documents with provenance). A research SITE also needs DATA - the rows it
  # charts - and nothing here knew what a dataset was. A column can vanish, a unit can change from kg to
  # lb, a scrape can return 3 rows instead of 300, and the code still compiles, the tests still pass, and
  # every gate stays green. A chart drawn from that is confidently wrong, which is worse than one that is
  # obviously broken. Same declare-then-verify shape as SOURCES.md/source-stats.
  $ds = Join-Path $kit "data-stats.ps1"
  Assert (Test-Path $ds) "data-stats.ps1 is missing"
  Assert (Test-Path (Join-Path $kit "data-stats.cmd")) "data-stats.cmd wrapper is missing"
  Assert (Test-Path (Join-Path $kit "templates\_common\docs\DATASETS.md")) "the DATASETS.md template is missing"

  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"
    New-Item -ItemType Directory -Force "$p\docs","$p\data" | Out-Null
    @'
# Datasets

## D001: harvest-log
- **File:** `data/harvest-log.csv`
- **Key:** date+bed
- **Min rows:** 3
- **Columns:**
  | column | type | required | range |
  |---|---|---|---|
  | date | date | yes | 2020-01-01..2035-12-31 |
  | bed | text | yes | |
  | kg | number | yes | 0..500 |
  | method | text | no | broadfork;no-dig;mulch |
'@ | Set-Content "$p\docs\DATASETS.md" -Encoding UTF8

    # every defect class at once
    @'
date,bed,kg,method,notes
2026-06-01,B1,12.4,no-dig,ok
2026-06-08,B2,,mulch,
2026-06-15,B1,880,no-dig,
2026-06-22,B3,4.2,hugelkultur,
2026-06-01,B1,12.4,no-dig,dupe
'@ | Set-Content "$p\data\harvest-log.csv" -Encoding UTF8
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 1) "a dataset full of defects exited $LASTEXITCODE - it must FAIL"
    Assert ($out -match "(?i)required but empty")        "an empty required value was not caught"
    Assert ($out -match "(?i)880 outside")               "an out-of-range value was not caught"
    Assert ($out -match "(?i)hugelkultur.*not one of")   "a value outside the allowed SET was not caught - note the set separator is ';' because '|' would end the markdown table cell"
    Assert ($out -match "(?i)duplicate key")             "a duplicate key row was not caught"
    Assert ($out -match "(?i)WARN.*notes")               "an undeclared column was not reported as drift"

    # a CLEAN dataset must be silent and exit 0 - a gate that fires on good data gets switched off
    @'
date,bed,kg,method
2026-06-01,B1,12.4,no-dig
2026-06-08,B2,7.5,mulch
2026-06-15,B3,4.2,broadfork
'@ | Set-Content "$p\data\harvest-log.csv" -Encoding UTF8
    $ok = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 0) "a clean dataset failed: $ok"
    Assert ($ok -notmatch 'FAIL') "a clean dataset produced a FAIL"

    # a missing file, and a short load - the silent killers
    Remove-Item "$p\data\harvest-log.csv" -Force
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 1) "a MISSING declared file did not fail"
    "date,bed,kg,method`n2026-06-01,B1,1,no-dig" | Set-Content "$p\data\harvest-log.csv" -Encoding UTF8
    $short = & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p 2>&1 | Out-String
    Assert ($short -match '(?i)declared minimum') "1 row against a declared minimum of 3 was accepted - a partial load looks exactly like this"

    # no ledger at all = not a data project, stay silent
    Remove-Item "$p\docs\DATASETS.md" -Force
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "a project with no DATASETS.md was failed - it simply declares no data"
  } finally { Remove-Sandbox $sb }

  # the corpus must actually INDEX data files, or the model cannot answer "what columns does this have?"
  $rag = Get-Content (Join-Path $kit "local-tools\Rag.cs") -Raw
  Assert ($rag -match '"\.csv"') "the corpus does not index .csv - a dataset would be invisible to search"
  Assert ($rag -match '"\.json"') "the corpus does not index .json"
  # the header must be repeated per chunk, or chunk 7 is a wall of anonymous numbers
  Assert ($rag -match '(?s)ext == "\.csv".{0,1200}header') "CSV chunks do not carry the header - rows without column names are unsearchable"

  # and it must be honest about what it does NOT do
  $src = Get-Content $ds -Raw
  Assert ($src -match '(?i)not.{0,20}TRUE|traceability, not truth|SHAPE, NOT TRUTH') "data-stats does not state that it checks shape, not truth"
}

Test-Case "source-stats gates citation integrity" {
  # Research has no compiler. It DOES have something checkable: whether the design doc's claims trace to
  # sources that exist and were actually assessed. Verifies traceability, not truth.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs\sources" | Out-Null
    $script = Join-Path $kit "source-stats.ps1"

    # a project with no ledger is not a research project - must pass, not nag
    & powershell -NoProfile -ExecutionPolicy Bypass -File $script -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "it failed a project that has no SOURCES.md"

    $ledger = "# Sources`n`n| id | tier | fetched | title | url |`n|---|---|---|---|---|`n"
    # S001: real, tiered, cited.  S002: in the ledger but its file is MISSING.
    ($ledger + "| S001 | primary | 2026-08-01 | A standard | https://example.invalid/a |`n" +
               "| S002 | primary | 2026-08-01 | Lost one | https://example.invalid/b |`n") |
      Set-Content "$p\docs\SOURCES.md" -Encoding UTF8
    "captured" | Set-Content "$p\docs\sources\S001-a-standard.md" -Encoding UTF8
    # cites S001 (fine) and S003 (nothing behind it)
    "# Design`n`nStatus: DRAFT`n`nThe thing is 14% [S001] and also [S003]." | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8

    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "it passed a doc citing a source that does not exist"
    Assert ($out -match '\[S003\].*NO row') "an unbacked citation was not reported:`n$out"
    Assert ($out -match 'S002 is in the ledger but') "a ledger row with no file was not reported:`n$out"

    # fix both -> passes
    "captured" | Set-Content "$p\docs\sources\S002-lost-one.md" -Encoding UTF8
    "# Design`n`nStatus: DRAFT`n`nThe thing is 14% [S001]. Also [S002]." | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $script -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "it still failed after both problems were fixed"

    # untiered sources are a WARN, never a silent pass - the human has to assess them
    ($ledger + "| S001 | unknown | 2026-08-01 | A standard | https://example.invalid/a |`n") |
      Set-Content "$p\docs\SOURCES.md" -Encoding UTF8
    "# Design`n`nStatus: DRAFT`n`n14% [S001]." | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $out2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "an untiered source should warn, not fail"
    Assert ($out2 -match 'no tier yet') "an untiered source was not flagged:`n$out2"
    # and a hoarded source (captured, never cited) gets reported
    "captured" | Set-Content "$p\docs\sources\S009-never-used.md" -Encoding UTF8
    $out3 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script -ProjectDir $p 2>&1 | Out-String)
    Assert ($out3 -match 'S009.*no ledger row') "an unrecorded source file was not reported:`n$out3"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the security gate cannot DEADLOCK when the MCP server is down" {
  # The gate as shipped in 0.19.0 had one exit: run /design, which spawns security-agent. But every tool
  # security-agent has is an MCP tool, and `search_datasheets` was called ZERO times across nine graded
  # runs - decent evidence the server is not always connected. Unconnected server -> the agent cannot
  # work -> the header stays REQUIRED -> Gate 2b STOPs /build. The project is wedged by missing plumbing,
  # and the gate's own advice is to run the thing that does not work. Fail-closed on infrastructure is how
  # a gate gets deleted, so there must always be a HUMAN route out, and it must be stated at the stop.
  $build  = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  $design = Get-Content (Join-Path $kit "global\commands\design.md") -Raw
  $agent  = Get-Content (Join-Path $kit "global\agents\security-agent.md") -Raw

  $gate = [regex]::Match($build, '(?s)Gate 2b.*?(?=\*\*Gate 3)').Value
  Assert ($gate.Length -gt 200) "Gate 2b is missing from build.md"
  Assert ($gate -match 'NOT-REQUIRED') "the STOP does not name the route that does not depend on the MCP server"
  Assert ($gate -match '/mcp|dad-doctor') "the STOP does not say how to find out the server is the problem"
  Assert ($gate -match 'may not|do not|not take') "nothing stops the model taking the human's escape hatch itself"

  # /design must not quietly leave REQUIRED standing when the agent came back empty - that is the wedge.
  Assert ($design -match '(?is)could\s+not\s+search|not\s+connected|unconnected') "/design has no branch for the agent being unable to search"
  Assert ($design -match '(?s)security-agent.*?(?:from memory|not relay|Do not relay)') "/design does not refuse a security review produced from memory"

  # And the agent itself must say so rather than improvising, because a plausible undated review is worse
  # than none: /design pins it, and everything downstream treats it as decided.
  # \s+ not a literal space: these files are hard-wrapped at ~100 chars, so any asserted phrase can land
  # with a newline in the middle of it. This assertion failed exactly that way on "from\nmemory".
  Assert ($agent -match '(?is)could\s+not\s+search') "security-agent has no defined behaviour when its tools do not answer"
  Assert ($agent -match '(?is)from\s+memory') "security-agent is not forbidden from answering from memory - the exact thing it exists to replace"
}

Test-Case "the loop guard breaks a repeated command, and rejects 2>nul outright" {
  # Measured, CMS run: a taskmap subagent ran `dir "D:\...\cms\src" 2>nul` NINE HUNDRED AND TWENTY times
  # in a row and the session had to be killed by hand. Two causes, both fixed here.
  #   1. `2>nul` is cmd.exe. Under Bash it writes stderr to a FILE named `nul`, so the model got empty
  #      output and NO error - nothing to learn from, so it retried forever. (Reproduced: exit 2, no
  #      stdout, a 'nul' file created.) It also left 28 such files, including in .git\objects.
  #   2. Nothing noticed the repetition. The agent's `tools:` frontmatter did NOT include Bash and it ran
  #      Bash anyway, so per-agent tool restriction cannot be the guard. A HOOK is enforced by the harness.
  $lg = Join-Path $kit "dad-loopguard.ps1"
  Assert (Test-Path $lg) "dad-loopguard.ps1 is missing"

  function Invoke-Guard($cmd, $session) {
    $j = @{ session_id = $session; tool_name = "Bash"; tool_input = @{ command = $cmd } } | ConvertTo-Json -Compress
    $out = ($j | & powershell -NoProfile -ExecutionPolicy Bypass -File $lg 2>&1 | Out-String)
    return @{ Code = $LASTEXITCODE; Text = $out }
  }
  $sid = "testkit-$PID-$(Get-Random)"
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null

  # the exact command from the incident: blocked on the FIRST call, not the fourth
  $r = Invoke-Guard 'dir "D:\projects\Claude\projects\cms\src" 2>nul' $sid
  Assert ($r.Code -eq 2) "2>nul was allowed (exit $($r.Code)) - the invisible-failure shape must be refused"
  Assert ($r.Text -match '(?is)2>/dev/null|Test-Path') "the block does not say what to use instead"

  # legitimate commands are untouched, however often they repeat NON-consecutively
  foreach ($ok in @('ls -la src 2>/dev/null', 'dotnet build', 'git status --porcelain')) {
    $r2 = Invoke-Guard $ok $sid
    Assert ($r2.Code -eq 0) "'$ok' was blocked (exit $($r2.Code)) - false positives make a guard get deleted"
  }

  # WORK COMMANDS ARE EXEMPT, even back to back. This hook only sees SHELL calls, so a build-fix-build-fix
  # cycle reaches it as four consecutive identical `dotnet build` calls - the Edit calls in between are
  # invisible to it. Found by benchmarking the guard: it blocked `dotnet build`. For a build, a test, or
  # anything else whose result changes when the workspace changes, "you will get the same result" is FALSE,
  # and a guard that interrupts a compile-error fix loop is one somebody switches off within the hour.
  foreach ($work in @('dotnet build', 'dotnet test --nologo', 'npm run build', 'git status --porcelain',
                      'powershell -File "C:\k\close-unit.ps1" -Id T1.1')) {
    for ($i = 1; $i -le 6; $i++) {
      $a = Invoke-Guard $work $sid
      Assert ($a.Code -eq 0) "'$work' was BLOCKED on consecutive call $i - work commands must never be throttled"
    }
  }
  # Probes are the opposite: on an unchanged tree they really do return the same thing, and every loop this
  # kit has actually suffered was a probe.
  foreach ($probe in @('cat docs/DESIGN.md', 'find . -name Foo.cs')) {
    $hit = $false
    for ($i = 1; $i -le 5; $i++) { if ((Invoke-Guard $probe $sid).Code -eq 2) { $hit = $true; break } }
    Assert $hit "repeating the probe '$probe' was never blocked"
  }

  # but four IDENTICAL calls back to back, with nothing between, is a loop
  $blocked = $false
  for ($i = 1; $i -le 4; $i++) {
    $r3 = Invoke-Guard 'ls -la nowhere-at-all' $sid
    if ($r3.Code -eq 2) { $blocked = $true; Assert ($i -ge 3) "blocked too early (attempt $i) - a couple of retries is normal"; break }
  }
  Assert $blocked "four consecutive identical commands were never blocked - this is the 920-call loop"

  # and it must FAIL OPEN: garbage in, allow. A PreToolUse hook sits in front of EVERY tool call, so one
  # that errors on its own bugs makes the session unusable and gets switched off within the hour.
  foreach ($junk in @('', 'not json at all', '{"tool_name":"Bash"}', '{"tool_input":{}}')) {
    $out = ($junk | & powershell -NoProfile -ExecutionPolicy Bypass -File $lg 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "malformed hook input returned $LASTEXITCODE - the guard must fail OPEN"
  }
  # A non-shell tool is now very much its business - see "the loop guard sees EVERY tool". What must NOT
  # happen is a FIRST-time call being blocked: only a repeat or a spiral blocks.
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
  $j2 = '{"session_id":"firsttime","tool_name":"Read","tool_input":{"file_path":"once.md"}}'
  $j2 | & powershell -NoProfile -ExecutionPolicy Bypass -File $lg 2>&1 | Out-Null
  Assert ($LASTEXITCODE -eq 0) "a first-time non-shell tool call was blocked"

  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
}

Test-Case "the loop guard sees EVERY tool, and catches a search spiral" {
  # Measured, CMS2 run: a scribe subagent made NINE HUNDRED AND FORTY-SEVEN tool calls and produced NO
  # STORIES.md at all, then had to be killed by hand. The guard could not see one of them: it was matched
  # on "Bash", and scribe-agent's tool list is Read/Grep/Edit/Write plus MCP search - no Bash anywhere.
  # A loop breaker that watches one tool is not a loop breaker.
  #
  # And the identical-call rule alone would still have missed it: an agent searching with a DIFFERENT
  # query each time never forms a streak. That is what "lost in search" means, so there is a second rule -
  # many reads, nothing written.
  $lg = Join-Path $kit "dad-loopguard.ps1"
  $s = Get-Content (Join-Path $kit "settings.json") -Raw | ConvertFrom-Json
  $matchers = @($s.hooks.PreToolUse | ForEach-Object { $_.matcher })
  Assert ($matchers -contains "") "the PreToolUse matcher is narrowed to specific tools - a non-Bash subagent loop is invisible again"

  # -SpiralLimit 5 keeps this test to a handful of invocations. The hook costs ~1.7 s per call on a machine
  # with slow process launch, so a 25-deep test would add a minute to the suite for no extra coverage.
  function Fire($tool, $inp, $sess) {
    (@{ session_id = $sess; tool_name = $tool; tool_input = $inp } | ConvertTo-Json -Compress) |
      & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -SpiralLimit 5 2>$null | Out-Null
    return $LASTEXITCODE
  }
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null

  # a NON-shell tool repeated identically is now caught
  $hit = 0
  for ($i = 1; $i -le 6; $i++) { if ((Fire "Read" @{ file_path = "same.md" } "t1") -eq 2) { $hit = $i; break } }
  Assert ($hit -eq 4) "an identical non-shell tool call was not blocked on the 4th (got $hit)"

  # a VARYING search spiral with nothing written is caught by the second rule
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
  $hit2 = 0
  for ($i = 1; $i -le 7; $i++) {
    if ((Fire "mcp__local-tools__search_datasheets" @{ query = "reworded query $i" } "t2") -eq 2) { $hit2 = $i; break }
  }
  Assert ($hit2 -eq 5) "differently-worded searches with nothing written were not blocked at the limit (got $hit2)"

  # but a WRITE resets it: real work reads a lot before it writes, and a guard that punishes that gets removed
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
  $falsePositive = $false
  for ($round = 1; $round -le 3; $round++) {
    for ($i = 1; $i -le 4; $i++) { if ((Fire "Read" @{ file_path = "r$round-$i.md" } "t3") -eq 2) { $falsePositive = $true } }
    Fire "Write" @{ file_path = "STORIES.md"; content = "a story" } "t3" | Out-Null
  }
  Assert (-not $falsePositive) "reads with a write before the limit was blocked - legitimate work must not trip this"

  # JSON escaping must not defeat the 2>nul check. PowerShell's ConvertTo-Json encodes '>' as \u003e while
  # Node emits it literally; a guard that only handles one encoding silently stops working.
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
  Assert ((Fire "Bash" @{ command = 'dir "D:\p\src" 2>nul' } "t4") -eq 2) "2>nul escaped as \u003e was not caught"
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
  '{"session_id":"t5","tool_name":"Bash","tool_input":{"command":"dir \"D:\\p\" 2>nul"}}' |
    & powershell -NoProfile -ExecutionPolicy Bypass -File $lg 2>$null | Out-Null
  Assert ($LASTEXITCODE -eq 2) "2>nul in literal (Node-style) JSON was not caught"

  # -Bench must exist: this hook's cost is multiplied by every tool call, and it is dominated by how fast
  # the MACHINE starts a process - so the number cannot be assumed, it has to be measured where it runs.
  $bench = (& powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Bench 2>&1 | Out-String)
  Assert ($bench -match '(?i)per\s+call') "-Bench does not report per-call overhead"
  Assert ($bench -match '(?i)300\s+tool\s+calls') "-Bench does not translate the cost into a whole run"
  & powershell -NoProfile -ExecutionPolicy Bypass -File $lg -Reset | Out-Null
}

Test-Case "iterative work is ONE AGENT PER UNIT, verified between, retry-limited" {
  # Three consecutive runs died inside a subagent and nowhere else: taskmap-agent 920 identical
  # `dir ... 2>nul` calls; scribe-agent 947 calls with STORIES.md never written; scribe-agent 1023 identical
  # `Search **/STORIES.md` calls. Eleven graded runs in the main loop: zero loops.
  #
  # The 1023-call run SETTLED the question two releases had left open: the PreToolUse hook does not fire for
  # a subagent's tool calls. It was the ideal case - identical, consecutive, non-shell, matcher set to every
  # tool - and not one call was blocked. The tools: frontmatter does not restrain it either; it looped on
  # Glob, which scribe-agent does not list. So a subagent is a region where NO gate applies, and the two
  # commands that ITERATE over many items must not run there.
  # NOT "never delegate" - that was an overcorrection from three failures without looking at the successes.
  # Bounded spawns finish in single digits (S1.2-S1.5 -> 5 calls, S2.1-S2.8 -> 9). What fails is ONE agent
  # asked to manage the WHOLE job. So: one agent per unit, control back between them, and a retry limit so
  # the ORCHESTRATOR cannot become the same loop one level up.
  foreach ($c in @("stories","taskmap")) {
    $t = Get-Content (Join-Path $kit "global\commands\$c.md") -Raw
    Assert ($t -match '(?is)ONE\s+AGENT\s+PER\s+(UNIT|STORY|EPIC)') "/$c does not state the one-agent-per-unit rule"
    Assert ($t -match '(?is)exactly\s+one\s+(epic|story)') "/$c does not scope each spawn to a single unit"
    Assert ($t -match '(?is)RETRY\s+LIMIT') "/$c has no retry limit - an orchestrator that re-spawns forever is the same loop"
    Assert ($t -match '1023') "/$c does not carry the measurement, so a later editor will widen the scope again"
    Assert ($t -match 'doc-stats -Findings') "/$c does not verify between units"
    Assert ($t -match '(?i)(DIRECTLY with Read|Read.{0,40}(design doc|STORIES\.md).{0,40}direct)') "/$c does not say to read the doc directly"
    Assert ($t -match 'dad watch') "/$c does not point at the watchdog - detection is the only remaining control"
    # the evidence table is what stops a later editor 'simplifying' this back to one big spawn
    Assert ($t -match '(?s)\|\s*5\s*\*{0,2}\s*-?\s*fine|5\*{0,2} - fine') "/$c does not show that SMALL spawns succeed - without it the rule reads as anti-agent"
  }
  # The one-shot delegations have never looped and stay. If this list ever empties, the kit has lost its
  # subagents entirely - which is NOT the finding; the finding is about iteration.
  $oneShot = 0
  foreach ($c in @("design","document","audit","grade","research")) {
    $p = Join-Path $kit "global\commands\$c.md"
    if ((Test-Path $p) -and ((Get-Content $p -Raw) -match 'subagent_type')) { $oneShot++ }
  }
  Assert ($oneShot -ge 4) "the one-shot agent delegations disappeared - only ITERATIVE generation was supposed to move"
  # R32 must record why, or the next maintainer re-delegates it
  $design = Get-Content (Join-Path $kit "docs\DESIGN.md") -Raw
  Assert ($design -match '(?s)R32.*?UNOBSERVABLE') "R32 does not record the subagent finding"
  Assert ($design -match '(?s)R32.*?1023') "R32 does not carry the measurement"
}

Test-Case "the watchdog makes a spiral loud in minutes, and never writes to the project" {
  # Nothing can interrupt a spiralling subagent: hooks do not fire there, the tools list does not restrain
  # it, and while a Task runs the orchestrator is SUSPENDED so it cannot poll or cut the call short. Two
  # runs therefore burned HOURS before a human noticed. Prevention is unavailable; detection is not. A
  # spiral writes NOTHING, so silence on disk is the signal.
  $w = Join-Path $kit "dad-watch.ps1"
  Assert (Test-Path $w) "dad-watch.ps1 is missing"
  Assert (Test-Path (Join-Path $kit "dad-watch.cmd")) "dad-watch.cmd wrapper is missing"
  $src = Get-Content $w -Raw
  # It must never write into what it watches - a watcher that changes the thing it watches is useless,
  # and would also reset its own idle timer forever.
  Assert ($src -notmatch 'WriteAllText|Set-Content|New-Item|Out-File|Add-Content') "dad-watch WRITES - it would reset its own idle timer and never alarm"
  # a bad path must fail loudly, like every other script
  & powershell -NoProfile -ExecutionPolicy Bypass -File $w -ProjectDir (Join-Path $kit "_no_such_dir_zz") 2>&1 | Out-Null
  Assert ($LASTEXITCODE -ne 0) "dad-watch accepted a project dir that does not exist"

  # END TO END: it must report progress, then alarm on silence. Run it against a sandbox with a tiny
  # idle window so the test takes seconds rather than minutes.
  $sb = New-Sandbox
  try {
    $proj = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$proj\docs" | Out-Null
    "# D" | Set-Content "$proj\docs\DESIGN.md" -Encoding UTF8
    $job = Start-Job -ScriptBlock { param($ps1, $dir)
      & powershell -NoProfile -ExecutionPolicy Bypass -File $ps1 -ProjectDir $dir -IdleMinutes 0.2 -PollSeconds 2 -NoBeep
    } -ArgumentList $w, $proj
    try {
      Start-Sleep -Seconds 5
      "s" | Set-Content "$proj\docs\STORIES.md" -Encoding UTF8      # progress
      Start-Sleep -Seconds 22                                        # then silence
      $out = (Receive-Job $job) -join "`n"
    } finally { Stop-Job $job -ErrorAction SilentlyContinue; Remove-Job $job -Force -ErrorAction SilentlyContinue }
    Assert ($out -match 'wrote docs\\STORIES\.md') "the watchdog did not notice a write - it would alarm during healthy work"
    Assert ($out -match '(?i)QUIET') "the watchdog never alarmed on silence - that is its whole job"
    Assert ($out -match '(?i)doc-stats') "the alarm does not tell the human what to run next"
    # after the first full alarm, repeats must be COMPACT dotted ticks, not the whole banner again -
    # a warning that re-bangs in full every poll buries the log (the reason for this change)
    Assert ($out -match '(?im)^\s*\.\s*\[\d\d:\d\d:\d\d\]\s*still quiet') "repeats are not compact ticks - the banner is re-printing in full"
    $fullAlarms = ([regex]::Matches($out, 'GO LOOK')).Count
    Assert ($fullAlarms -le 2) "the full alarm printed $fullAlarms times in a short window - it should fire once, then tick"
  } finally { Remove-Sandbox $sb }
}

Test-Case "corpus-consuming agents are told to READ the doc, not search for it" {
  # Seven agents have MCP search as their ONLY corpus door and no shell, so when local-tools is not
  # answering they have no second door - and rewording the query cannot help. One of them burned 947 calls
  # and produced an empty file. The design doc is ONE file of 10-20 KB and every one of these agents has
  # Read: searching a corpus for a document you can simply open is pure overhead even when it works.
  foreach ($a in @("scribe-agent","taskmap-agent","architect-agent","requirements-agent","grade-agent")) {
    $t = Get-Content (Join-Path $kit "global\agents\$a.md") -Raw
    Assert ($t -match '(?is)Read\s+the\s+document;\s+do\s+not\s+search\s+for\s+it') "$a is not told to read the doc directly"
    Assert ($t -match '(?is)give\s+up\s+after') "$a has no bound on failed searches - rewording forever is the failure mode"
    Assert ($t -match '947') "$a does not carry the measurement, so a later editor will soften the rule"
  }
  # and none of them should be told a shell path for an MCP tool - one run invented docs/search_datasheets.ps1
  foreach ($f in (Get-ChildItem (Join-Path $kit "global\agents") -Filter *.md)) {
    $t = Get-Content $f.FullName -Raw
    Assert ($t -notmatch 'search_datasheets\.ps1') "$($f.Name) names a search_datasheets script, which does not exist"
  }
}

Test-Case "an UNREADABLE task ledger is an error, not a count of zero" {
  # Measured, same CMS run: a 41 KB TASKS.md whose blocks were headed `### S1.1: Dashboard Overview` with
  # anonymous `- [ ]` bullets, and whose Build order sequenced 19 `T` ids defined NOWHERE in the file.
  # doc-stats printed "tasks 0/0" - a NUMBER - so it read as "no tasks yet" rather than "I cannot parse
  # your ledger". close-unit could tick nothing; /build could select no unit. A day of planning, unusable.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED`nSecurity review: NOT-REQUIRED (test)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    # the real shape that produced 0/0
    $body = "# Tasks`r`n`r`n## Build order (dependency-sorted)`r`nT1.1 -> T1.2 -> T2.1`r`n`r`n## E1: Admin`r`n"
    foreach ($n in 1..40) {
      $body += "### S1.$n`: Story-numbered heading, no checkbox and no T id`r`n- [ ] do a thing in ``src/A$n.cs```r`n- [ ] do another thing`r`n`r`n"
    }
    Set-Content "$p\docs\TASKS.md" $body -Encoding UTF8
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out -match '(?is)NOT\s+ONE\s+task\s+id\s+is\s+parseable') "a 40-block TASKS.md that parses to zero was reported as a plain count"
    Assert ($out -match '(?is)###\s*\[\s*\]\s*T') "the finding does not state the heading shape that would work"
    Assert ($out -match '(?is)Build\s+order\s+sequences\s+3\s+id') "dangling Build-order ids went unreported: /build walks that list"

    # A CORRECT ledger must stay silent - a finding that fires on good input is noise, and noise gets ignored.
    $good = "# Tasks`r`n`r`n## Build order`r`nT1.1 -> T1.2`r`n`r`n## Tasks`r`n`r`n### [ ] T1.1 - first   (Story S1.1)`r`n- **Goal:** x`r`n`r`n### [x] T1.2 - second   (Story S1.1)`r`n- **Goal:** y`r`n"
    Set-Content "$p\docs\TASKS.md" $good -Encoding UTF8
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out2 -notmatch '(?is)NOT\s+ONE\s+task\s+id') "a well-formed ledger was flagged as unparseable"
    Assert ($out2 -notmatch '(?is)DEFINED\s+NOWHERE') "ids that ARE defined were reported as dangling"

    # A TRUNCATED task map: stories that were never planned at all. This is how the CMS run lost 13
    # stories - the agent hung partway through E4, the totals still looked plausible, and nothing said
    # that E4 and E5 had never been mapped. /build would simply never reach that work.
    $st = "# Stories`r`n`r`n### Story S1.1: mapped   <!-- Status: TODO -->`r`n`r`n### Story S4.1: never mapped   <!-- Status: TODO -->`r`n`r`n### Story S4.2: also never mapped   <!-- Status: TODO -->`r`n"
    Set-Content "$p\docs\STORIES.md" $st -Encoding UTF8
    Set-Content "$p\docs\TASKS.md" $good -Encoding UTF8      # only S1.1 has tasks
    $out4 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out4 -match '(?is)2\s+of\s+3\s+stories\s+have\s+NO\s+tasks') "stories with no tasks went unreported - a truncated taskmap looks complete"
    Assert ($out4 -match 'S4\.1') "the finding does not name which stories were skipped"

    # And a freshly scaffolded template (small, legitimately empty) must not be flagged either.
    Copy-Item (Join-Path $kit "templates\_common\docs\STORIES.md") "$p\docs\STORIES.md" -Force
    Remove-Item "$p\docs\TASKS.md" -Force
    $out3 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out3 -notmatch '(?is)NOT\s+ONE\s+story\s+id') "the shipped template was flagged - a new project would start with a false alarm"
  } finally { Remove-Sandbox $sb }
}

Test-Case "a one-word edit cannot satisfy the LOCK or the SECURITY gate" {
  # Both gates cost the model exactly one word to pass, and both then report green forever.
  #   LOCKED: /build Gate 2 reads only the WORD "LOCKED". A design locked with an EMPTY '## Contracts'
  #     section is the same unfinished state the gate exists to refuse - /design step 5 never landed - and
  #     every dev-agent downstream improvises the semantics that were supposed to be pinned.
  #   Security review: NOT-REQUIRED is the escape from a gate that STOPS the build. Written without a
  #     reason it is indistinguishable from an omission. DONE is likewise one word, and what makes it TRUE
  #     is security-agent having written CITED decisions into the doc.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    function Set-Design($header, $extra) {
      $body = "# Design`r`n`r`nStatus: LOCKED`r`n$header`r`n`r`n## Requirements`r`n- R1: a`r`n`r`n## Contracts`r`n$extra`r`n"
      Set-Content "$p\docs\DESIGN.md" $body -Encoding UTF8
    }
    function Findings() { return (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) }

    # LOCKED + empty Contracts section -> flagged
    Set-Design "Security review: NOT-REQUIRED (local-only tool, no auth)" "<!-- nothing pinned yet -->"
    $o = Findings
    Assert ($o -match "(?is)LOCKED and its '## Contracts' section is EMPTY") "a design locked with nothing pinned was accepted"
    # ...and a real contract silences it
    Set-Design "Security review: NOT-REQUIRED (local-only tool, no auth)" "### C1: File naming`r`n- **Decision:** slug"
    $o2 = Findings
    Assert ($o2 -notmatch "(?is)Contracts' section is EMPTY") "a pinned contract did not clear the finding"

    # NOT-REQUIRED with no reason -> flagged; with a reason -> silent (already asserted above)
    Set-Design "Security review: NOT-REQUIRED" "### C1: x`r`n- **Decision:** y"
    Assert ((Findings) -match '(?is)NOT-REQUIRED with no stated reason') "NOT-REQUIRED with no reason was accepted - that is the gate waved through"
    Set-Design "Security review: NOT-REQUIRED ()" "### C1: x`r`n- **Decision:** y"
    Assert ((Findings) -match '(?is)NOT-REQUIRED with no stated reason') "an EMPTY parenthetical counted as a reason"

    # DONE with no decisions section -> flagged
    Set-Design "Security review: DONE 2026-08-22" "### C1: x`r`n- **Decision:** y"
    Assert ((Findings) -match '(?is)no .## Security decisions. section') "DONE was accepted with nothing recorded"
    # DONE with an UNCITED decisions section -> flagged
    $body = "# Design`r`n`r`nStatus: LOCKED`r`nSecurity review: DONE 2026-08-22`r`n`r`n## Contracts`r`n### C1: x`r`n- **Decision:** y`r`n`r`n## Security decisions`r`n- Use the framework's built-in auth.`r`n"
    Set-Content "$p\docs\DESIGN.md" $body -Encoding UTF8
    Assert ((Findings) -match '(?is)cites no sources') "DONE was accepted over decisions that cite nothing"
    # DONE with a cited decision -> silent
    $body2 = $body.Replace("- Use the framework's built-in auth.", "- Use the framework's built-in auth. [S007]")
    Set-Content "$p\docs\DESIGN.md" $body2 -Encoding UTF8
    $o3 = Findings
    Assert ($o3 -notmatch '(?is)cites no sources') "a properly cited decision was still flagged"
    Assert ($o3 -notmatch '(?is)Security review') "a correctly completed review produced noise"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S22: doc-stats flags contract ids REFERENCED but never PINNED (AC1-AC4)" {
  # Observed 2026-10-01: a design promised a new contract from a spike, the spike closed, and the contract
  # was never written into '## Contracts' - only a prose read noticed. "Does the heading exist" is a grep
  # (R24), so doc-stats -Findings computes it. Fixtures are line ARRAYS so the reported line numbers are exact.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    function Set-S22Doc([string]$name, [string[]]$lines) {
      $path = Join-Path "$p\docs" $name
      if ($null -eq $lines) { Remove-Item -LiteralPath $path -Force -ErrorAction SilentlyContinue; return }
      Set-Content -LiteralPath $path -Value $lines -Encoding UTF8
    }
    function Findings() { return (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) }
    $hdrDraft  = @('# Design', '', 'Status: DRAFT',  'Security review: NOT-REQUIRED (test fixture, offline)', '')
    $hdrLocked = @('# Design', '', 'Status: LOCKED', 'Security review: NOT-REQUIRED (test fixture, offline)', '')
    $tag = 'REFERENCED but never PINNED'

    # AC1: exact locations, first line per file only (DESIGN.md:9 is not listed)
    $ac1Body = @('## Contracts', '### C1: x', '- **Decision:** see C5.', 'C5 again.')
    Set-S22Doc "DESIGN.md" ($hdrDraft + $ac1Body)
    Set-S22Doc "STORIES.md" @('# Stories', '', '### Story S1: one   <!-- Status: TODO -->', '- **Goal:** implement C5.')
    Set-S22Doc "TASKS.md" @('# Tasks', '', '## Tasks', '', '### [ ] T1.1 - do C5   (Story S1)')
    $want = '[design] 1 contract id(s) are REFERENCED but never PINNED in DESIGN.md: C5 (DESIGN.md:8, STORIES.md:4, TASKS.md:5)'
    $o = Findings
    Assert ($o.Contains($want)) "AC1 (DRAFT): the finding is missing or its locations are wrong. Output: $o"
    # ...fires in LOCKED as well
    Set-S22Doc "DESIGN.md" ($hdrLocked + $ac1Body)
    $o = Findings
    Assert ($o.Contains($want)) "AC1 (LOCKED): the finding did not fire under LOCKED. Output: $o"
    # ...and pinning the id clears it
    Set-S22Doc "DESIGN.md" ($hdrLocked + @('## Contracts', '### C1: x', '### C5: y', '- **Decision:** see C5.', 'C5 again.'))
    $o = Findings
    Assert (-not $o.Contains($tag)) "AC1: pinning the referenced contract did not clear the finding. Output: $o"

    # AC2: a sub-contract id resolves via its pinned parent (C4a -> C4, C3-b -> C3)
    Set-S22Doc "DESIGN.md" ($hdrDraft + @('## Contracts', '### C3: a', '### C4: b', '', 'The parser follows C4a and the writer C3-b.'))
    Set-S22Doc "STORIES.md" @('# Stories', '', '### Story S1: one   <!-- Status: TODO -->', '- **Goal:** implement C4a and C3-b.')
    Set-S22Doc "TASKS.md" $null
    $o = Findings
    Assert (-not $o.Contains($tag)) "AC2: a sub-contract id (C4a / C3-b) was not resolved via its pinned parent. Output: $o"

    # T22.3: an uppercase hyphen suffix parses the same in heading and reference (id built by concatenation)
    $id = 'C' + '7-API'
    Set-S22Doc "DESIGN.md" ($hdrDraft + @('## Contracts', "### ${id}: x", '', "The client follows $id."))
    Set-S22Doc "STORIES.md" $null
    $o = Findings
    Assert (-not $o.Contains($tag)) "T22.3 (a): a pinned uppercase-suffix id was reported as unpinned. Output: $o"
    Set-S22Doc "DESIGN.md" ($hdrDraft + @('## Contracts', '### C1: x', '', "The client follows $id."))
    $o = Findings
    Assert ($o.Contains($tag) -and $o.Contains($id + ' (')) "T22.3 (b): an unpinned uppercase-suffix id was not named in the finding. Output: $o"

    # AC3: C2PA, C# and C++ are not contract ids, and matching is case-SENSITIVE (a lowercase c<n> is prose, not an id)
    Set-S22Doc "DESIGN.md" ($hdrDraft + @('## Contracts', '### C1: x', '', 'signed with C2PA, written in C# and C++.', ('see c' + 9 + ' and c' + 12 + '.')))
    Set-S22Doc "STORIES.md" @('# Stories', '', '### Story S1: one   <!-- Status: TODO -->', '- **Goal:** signed with C2PA, written in C# and C++.')
    $o = Findings
    Assert (-not $o.Contains($tag)) "AC3: C2PA / C# / C++ or a lowercase c<n> were read as contract ids. Output: $o"

    # AC4: no '## Contracts' section -> silent, even with unpinned references (ids built, not literal)
    $u1 = "C" + 7; $u2 = "C" + 8
    Set-S22Doc "DESIGN.md" ($hdrLocked + @('## Requirements', "- R1: follows $u1."))
    Set-S22Doc "STORIES.md" @('# Stories', '', '### Story S1: one   <!-- Status: TODO -->', "- **Goal:** implement $u2.")
    $o = Findings
    Assert (-not $o.Contains($tag)) "AC4: fired on a design with no '## Contracts' section. Output: $o"

    # Cap: ten unpinned ids -> the count says 10, the list shows exactly 8 entries and ' ...'
    $many = @(11..20 | ForEach-Object { "see " + ("C" + $_) + "." })
    Set-S22Doc "DESIGN.md" ($hdrDraft + @('## Contracts', '### C1: x') + $many)
    Set-S22Doc "STORIES.md" $null
    $o = Findings
    $line = [regex]::Match($o, '(?m)^.*REFERENCED but never PINNED.*$').Value
    Assert ($line -match '\[design\] 10 contract id\(s\) are REFERENCED but never PINNED') "cap: the finding does not count all 10 ids. Line: $line"
    $shown = [regex]::Matches($line, 'C\d+ \(').Count
    Assert ($shown -eq 8) "cap: expected exactly 8 listed entries, got $shown. Line: $line"
    Assert ($line.Contains(' ...')) "cap: the truncated list does not end its entries with ' ...'. Line: $line"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats flags a NOT-REQUIRED security waiver contradicted by the design's own auth content" {
  # A.4: the existence check above (previous Test-Case) only asks "is there a parenthetical >=4 chars" -
  # it never asks whether the reason is CREDIBLE. A real run waived the review as
  # "NOT-REQUIRED (small personal project...)" on an app that demonstrably shipped bcrypt + JWT auth
  # (ModelTest bake-off, haiku/docs/DESIGN.md:9) - this doc's own rule keeps auth-handling projects REQUIRED,
  # and the gate stayed silent because the reason merely EXISTED. Grep for the auth-shaped keywords instead.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    function Set-SecurityDesign($extraDesign, $storiesContent) {
      $body = "# Design`r`n`r`nStatus: LOCKED`r`nSecurity review: NOT-REQUIRED (small personal project, low risk)`r`n`r`n" +
              "## Requirements`r`n- R1: a`r`n`r`n## Contracts`r`n### C1: x`r`n- **Decision:** y`r`n$extraDesign`r`n"
      Set-Content "$p\docs\DESIGN.md" $body -Encoding UTF8
      if ($storiesContent) { Set-Content "$p\docs\STORIES.md" $storiesContent -Encoding UTF8 }
      elseif (Test-Path "$p\docs\STORIES.md") { Remove-Item "$p\docs\STORIES.md" }
    }
    function Findings() { return (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) }

    # a NOT-REQUIRED waiver with a plausible reason, but the design itself pins a JWT login requirement
    Set-SecurityDesign "`r`n## Requirements`r`n- R2: users log in with a password and get a JWT token" $null
    Assert ((Findings) -match '(?is)NOT-REQUIRED, but .*(mentions|DESIGN).*auth') "an auth-shaped design contradicting its own NOT-REQUIRED waiver was not flagged"

    # the same waiver on a genuinely auth-free project (a CLI tool) must stay silent - no false positive
    Set-SecurityDesign "" $null
    $o = Findings
    Assert ($o -notmatch '(?is)NOT-REQUIRED, but') "an auth-free project was flagged for a waiver it is entitled to"

    # the keyword can also live in STORIES.md, not just DESIGN.md
    Set-SecurityDesign "" "# Stories`r`n`r`n### Story S1: sign in   <!-- Status: TODO -->`r`n- **Goal:** add a login form"
    Assert ((Findings) -match '(?is)NOT-REQUIRED, but') "an auth-shaped STORY was not enough to flag the waiver"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S23: an acknowledged security waiver silences the auth-keyword WARN until NEW mentions appear (AC1-AC6)" {
  # S23: the NOT-REQUIRED admissibility WARN above fired on every audit of settled input (noise). A human-dated
  # 'Security waiver confirmed: <date> (human; auth-keyword hits: <N>)' line silences it while the hit count
  # M <= N, and it re-fires (with the delta) when M grows; a malformed line is never honoured; REQUIRED ignores it.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    function Set-WaiverDesign($secValue, $confirmLine, $extraDesign, $storiesContent) {
      $hdr = "# Design`r`n`r`nStatus: LOCKED`r`nSecurity review: $secValue`r`n"
      if ($confirmLine) { $hdr += "$confirmLine`r`n" }
      $body = $hdr + "`r`n## Requirements`r`n- R1: a`r`n`r`n## Contracts`r`n### C1: x`r`n- **Decision:** y`r`n$extraDesign`r`n"
      Set-Content "$p\docs\DESIGN.md" $body -Encoding UTF8
      if ($storiesContent) { Set-Content "$p\docs\STORIES.md" $storiesContent -Encoding UTF8 }
      elseif (Test-Path "$p\docs\STORIES.md") { Remove-Item "$p\docs\STORIES.md" }
    }
    function Findings() { return (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) }

    $notReq = "NOT-REQUIRED (small personal project, low risk)"
    # 3 hits: design 'login' + 'password' (2) + STORIES.md 'token' (1) - proves M sums both files.
    # 5 hits: the same plus design 'session' + 'auth' (+2). ('tokens'/'sessions' would NOT match: \b.)
    $d3 = "- R2: login with a password"
    $d5 = "- R2: login with a password`r`n- R3: session auth"
    $st = "# Stories`r`n`r`n- **Goal:** add a token"

    # AC1: no confirmation line, 3 hits -> the WARN fires and carries the exact line to add
    Set-WaiverDesign $notReq $null $d3 $st
    $o = Findings
    Assert ($o -match 'NOT-REQUIRED, but') "AC1: no confirmation line + 3 hits did not raise the WARN. Output: $o"
    Assert ($o -match 'auth-keyword hits: 3') "AC1: the WARN does not report M = 3 (design + STORIES.md). Output: $o"
    Assert ($o -match 'Security waiver confirmed: \d{4}-\d{2}-\d{2} \(human; auth-keyword hits: 3\)') "AC1: the WARN does not carry the confirmation line to add. Output: $o"
    # the line AC2+ add is the one AC1's WARN printed, verbatim (round trip), not a literal
    $vm = [regex]::Match($o, 'Security waiver confirmed: (\d{4}-\d{2}-\d{2}) \(human; auth-keyword hits: 3\)')
    $valid = $vm.Value; $vdate = $vm.Groups[1].Value
    Assert ($vm.Success) "AC1: could not harvest the confirmation line from the WARN. Output: $o"

    # AC2: a valid line at N = 3 with M = 3 -> silenced; STATE FACTS says so ('now 3' also proves the
    # confirmation line's own 'auth-keyword' text is not counted)
    Set-WaiverDesign $notReq $valid $d3 $st
    $o = Findings
    Assert ($o -notmatch 'NOT-REQUIRED, but') "AC2: a valid waiver at M <= N still raised the WARN. Output: $o"
    Assert ($o.Contains("security waiver: confirmed $vdate at 3 auth-keyword hits (now 3) - not re-raised")) "AC2: the STATE FACTS waiver line is missing or wrong. Output: $o"

    # AC3: the same line, 5 hits -> re-fires with the delta and the refreshed line
    Set-WaiverDesign $notReq $valid $d5 $st
    $o = Findings
    # anchored on the WARN's preceding text so a sign-flipped delta ('- -2 new ...') cannot match
    Assert ($o -match ('still holds here\. - 2 new auth-keyword mention\(s\) since the ' + $vdate + ' confirmation')) "AC3: growth M = 5 > N = 3 did not re-fire with the delta. Output: $o"
    Assert ($o -match 'auth-keyword hits: 5\)') "AC3: the re-confirm line does not carry M = 5. Output: $o"

    # AC4: malformed lines (impossible date; missing N) are never honoured, regardless of M
    foreach ($bad in @("Security waiver confirmed: 2026-13-45 (human; auth-keyword hits: 3)", "Security waiver confirmed: 2026-10-01 (human)")) {
      Set-WaiverDesign $notReq $bad $d3 $st
      $o = Findings
      Assert ($o -match 'malformed') "AC4: malformed line '$bad' was not reported as malformed. Output: $o"
      Assert ($o -match 'NOT-REQUIRED, but') "AC4: malformed line '$bad' did not keep the WARN. Output: $o"
      Assert ($o -notmatch 'not re-raised') "AC4: malformed line '$bad' was honoured. Output: $o"
    }

    # T23.5: malformed line with ZERO auth keywords -> still not honoured, but no false 'mentions auth/login' claim
    Set-WaiverDesign $notReq "Security waiver confirmed: someday (human; auth-keyword hits: N)" "- R2: a plain thing" "# Stories`r`n`r`n- **Goal:** add a widget"
    $o = Findings
    Assert ($o -match 'NOT-REQUIRED, but') "T23.5: malformed line + 0 keywords did not keep the WARN. Output: $o"
    Assert ($o -match 'malformed') "T23.5: malformed line + 0 keywords was not reported as malformed. Output: $o"
    Assert ($o -notmatch 'mentions auth/login') "T23.5: WARN claims keyword mentions when there are none. Output: $o"

    # (a) T23.3: a BODY line with the confirmation prefix is ordinary text - not honoured, not malformed, counted
    $bodyDoc = @("# Design", "", "Status: LOCKED", "Security review: $notReq", "", "## Requirements", "- R1: a",
      "Security waiver confirmed: YYYY-MM-DD (human; auth-keyword hits: N)", "- R2: login with a password", "",
      "## Contracts", "### C1: x", "- **Decision:** y") -join "`r`n"
    Set-Content "$p\docs\DESIGN.md" $bodyDoc -Encoding UTF8
    Set-Content "$p\docs\STORIES.md" $st -Encoding UTF8
    $o = Findings
    Assert ($o -match 'NOT-REQUIRED, but') "T23.3(a): a body confirmation-prefix line silenced the WARN. Output: $o"
    Assert ($o.Contains('To acknowledge it')) "T23.3(a): the WARN lacks the acknowledge hint. Output: $o"
    Assert ($o -notmatch 'malformed') "T23.3(a): a body line was reported as a malformed confirmation. Output: $o"
    Assert ($o -notmatch 'not re-raised') "T23.3(a): a body line was honoured as the confirmation. Output: $o"
    Assert ($o -match 'auth-keyword hits: 4\)') "T23.3(a): the body line was not counted in M (expected 4). Output: $o"

    # AC5: REQUIRED ignores a confirmation line entirely
    Set-WaiverDesign "REQUIRED" $valid $d3 $st
    $o = Findings
    Assert ($o.Contains('Security review: REQUIRED and not done')) "AC5: REQUIRED + a confirmation line lost the REQUIRED finding. Output: $o"
    Assert ($o -notmatch 'not re-raised') "AC5: a confirmation line was honoured under REQUIRED. Output: $o"
    Assert ($o -notmatch 'malformed') "AC5: a confirmation line was parsed under REQUIRED. Output: $o"

    # (b) T23.3: DONE + a body-only confirmation-prefix line (under ## Security decisions) -> no waiver reading
    Set-WaiverDesign "DONE 2026-10-01" $valid ("## Security decisions`r`n- D1: local only, no network listener [S001]") $st
    $o = Findings
    Assert ($o -notmatch 'not re-raised') "T23.3(b): DONE branch honoured a waiver line. Output: $o"
    Assert ($o -notmatch 'malformed') "T23.3(b): DONE branch reported a malformed waiver. Output: $o"
    Assert (-not $o.Contains('Security review: DONE but')) "T23.3(b): DONE branch raised its finding. Output: $o"

    # AC6: on the AC2 fixture the untagged STATE FACTS line is NOT counted as a finding by dad-run-summary
    Set-WaiverDesign $notReq $valid $d3 $st
    $dsOut = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>$null)
    $direct = @($dsOut | Where-Object { ([string]$_) -match '^\s*\[[a-z]+\]' }).Count
    $factLine = @($dsOut | Where-Object { ([string]$_).Contains('not re-raised') })
    Assert ($factLine.Count -eq 1) "AC6: expected exactly one 'not re-raised' line, got $($factLine.Count)"
    Assert (([string]$factLine[0]) -notmatch '^\s*\[[a-z]+\]') "AC6: the waiver STATE FACTS line is [tag]-shaped and would count as a finding: $($factLine[0])"
    $rs = (& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-run-summary.ps1") -ProjectDir $p 2>&1 | Out-String)
    $rsExit = $LASTEXITCODE
    Assert ($rsExit -eq 0) "AC6: dad-run-summary exited $rsExit on the sandbox. Output: $rs"
    $fm = [regex]::Match($rs, '\[run-summary\] findings: (\d+)')
    Assert ($fm.Success) "AC6: dad-run-summary printed no findings count. Output: $rs"
    Assert ($fm.Success -and [int]$fm.Groups[1].Value -eq $direct) "AC6: run-summary findings ($($fm.Groups[1].Value)) != direct [tag] count ($direct). Output: $rs"
  } finally { Remove-Sandbox $sb }
}

Test-Case "grade cards are demanded for STORIES only, not for every task" {
  # doc-stats demanded a card for every done TASK as well as every done story, contradicting /build:2
  # ("grade + hygiene per story"), /build:98, DESIGN R18 and close-unit (which only asks under
  # -RequireGrade, on a story close). On any project with a task map that meant a permanent [grade]
  # finding for every closed task - findings that can never be resolved, which is exactly how a model
  # learns that the findings list is noise and stops reading it.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`r`n`r`nStatus: LOCKED`r`nSecurity review: NOT-REQUIRED (test fixture)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`r`n`r`n### Story S1: one   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Tasks`r`n`r`n## Tasks`r`n`r`n### [x] T1.1 - done task   (Story S1)`r`n- **Goal:** x`r`n" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out -notmatch '\[grade\] T1\.1') "a closed TASK was reported as missing a grade card - grading is per STORY"
    # a DONE story with no card SHOULD still be reported
    "# Stories`r`n`r`n### Story S1: one   <!-- Status: DONE -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String
    Assert ($out2 -match '\[grade\] S1') "a DONE story with no grade card went unreported - that check must stay"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats fires [ratchet] per C1a's worked mass/doneRatio table, silent below the floor or above the ratio" {
  # T6.1 added a WARN-only [ratchet] finding: mass = storiesTotal + tasksTotal, doneRatio = doneMass/mass,
  # fires when mass >= 15 AND doneRatio < 0.15 (C1a). This mechanically drives doc-stats.ps1 -Findings
  # through DESIGN.md C1a's four worked-example rows (docs/TASKS.md T6.2) - the exact regression fixture
  # for the real Opus/ModelTest incident (28 stories/0 done, 35 tasks/0 done, mass 63) that motivated R36b.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    "# Design`r`n`r`nStatus: LOCKED`r`nSecurity review: NOT-REQUIRED (test fixture)" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8

    # Builds a STORIES.md/TASKS.md pair with exactly $storiesTotal story headings ($storiesDone of them
    # carrying '<!-- Status: DONE -->' ON THE HEADING LINE - doc-stats.ps1:132 only counts DONE when the
    # marker is on the same line as the heading) and $tasksTotal '### [ ]'/'### [x]' task blocks.
    function Set-Fixture([int]$storiesTotal, [int]$storiesDone, [int]$tasksTotal, [int]$tasksDone) {
      $storyLines = @("# Stories", "")
      for ($i = 1; $i -le $storiesTotal; $i++) {
        $marker = if ($i -le $storiesDone) { "<!-- Status: DONE -->" } else { "<!-- Status: TODO -->" }
        $storyLines += "### Story S${i}: story $i   $marker"
      }
      Set-Content "$p\docs\STORIES.md" ($storyLines -join "`r`n") -Encoding UTF8

      $taskLines = @("# Tasks", "", "## Tasks", "")
      for ($i = 1; $i -le $tasksTotal; $i++) {
        $box = if ($i -le $tasksDone) { "x" } else { " " }
        $taskLines += "### [$box] T1.$i - task $i   (Story S1)"
        $taskLines += "- **Goal:** x"
        $taskLines += ""
      }
      Set-Content "$p\docs\TASKS.md" ($taskLines -join "`r`n") -Encoding UTF8
    }
    function Findings() { return (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String) }

    # AC1/AC4: the Opus-incident regression numbers - 28/0 stories, 35/0 tasks -> mass=63, doneRatio=0%
    Set-Fixture 28 0 35 0
    $o1 = Findings
    Assert ($o1 -match '\[ratchet\]') "the Opus-incident numbers (28 stories/0 done, 35 tasks/0 done, mass 63) did not fire [ratchet]"
    Assert ($o1 -match [regex]::Escape('(28 stories + 35 tasks = 63)')) "mass was not substituted as '(28 stories + 35 tasks = 63)'"
    Assert ($o1 -match [regex]::Escape('(0 stories + 0 tasks = 0 done, 0% of mass)')) "doneRatio was not substituted as '0 stories + 0 tasks = 0 done, 0% of mass'"
    # C1b's pinned message shape: names the mechanism and states the two pinned floors
    Assert ($o1 -match '(?i)walking-skeleton ratchet \(R36b/C1\)') "message does not name the walking-skeleton ratchet per C1b"
    Assert ($o1 -match 'mass >= 15 and the done ratio stays under 15%') "message does not state the pinned mass/doneRatio floors"

    # AC2: early small project - 3/0 stories, 0/0 tasks -> mass=3 < 15 -> SILENT, no false positive
    Set-Fixture 3 0 0 0
    $o2 = Findings
    Assert ($o2 -notmatch '\[ratchet\]') "an early 3-story/0-task project (mass 3 < 15) falsely fired [ratchet]"

    # AC3: healthy large project - 50/10 stories, 80/40 tasks -> mass=130, doneRatio=38.5% >= 15% -> SILENT
    Set-Fixture 50 10 80 40
    $o3 = Findings
    Assert ($o3 -notmatch '\[ratchet\]') "a healthy large project (mass 130, 38.5% done) falsely fired [ratchet]"

    # AC5: stalled large project - 50/3 stories, 80/5 tasks -> mass=130, doneRatio=6.2% < 15% -> FIRES
    # (the case a story-only ratio would have missed, since it is a large mostly-scoped project that just
    # stalled, not an early one)
    Set-Fixture 50 3 80 5
    $o4 = Findings
    Assert ($o4 -match '\[ratchet\]') "a stalled large project (mass 130, 6.2% done) did not fire [ratchet]"
    Assert ($o4 -match [regex]::Escape('(50 stories + 80 tasks = 130)')) "mass was not substituted as '(50 stories + 80 tasks = 130)' for the stalled-project case"
    Assert ($o4 -match [regex]::Escape('(3 stories + 5 tasks = 8 done, 6.2% of mass)')) "doneRatio was not substituted as '3 stories + 5 tasks = 8 done, 6.2% of mass' for the stalled-project case"
  } finally { Remove-Sandbox $sb }
}

Test-Case "a corpus that nothing cites is ONE finding, said loudly" {
  # Measured on the CMS run: 11 source files, a 17-contract design doc, and `cited in docs: 0`. The whole
  # research phase produced files and changed nothing downstream. Two failures at once: the count printed
  # as a bare number (reads like "not citing YET"), and the per-source "hoarded" warning fired ELEVEN
  # times, burying the three real FAILs underneath it.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs\sources" | Out-Null
    $rows = "# Sources`r`n`r`n| id | tier | fetched | title | url | published |`r`n|--|--|--|--|--|--|`r`n"
    foreach ($n in 1..5) {
      $id = "S00$n"
      $rows += "| $id | primary | 2026-08-22 | doc $n | https://e$n.example | 2026-08-01 |`r`n"
      "x" | Set-Content "$p\docs\sources\$id-x.md" -Encoding UTF8
    }
    Set-Content "$p\docs\SOURCES.md" $rows -Encoding UTF8
    "# D`r`n`r`nStatus: DRAFT`r`n`r`nA design that cites nothing it gathered." | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8

    $ss = Join-Path $kit "source-stats.ps1"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p 2>&1 | Out-String
    Assert ($out -match '(?is)NOT\s+ONE\s+is\s+cited') "a corpus with zero citations was reported only as the number 0"
    Assert ($LASTEXITCODE -eq 0) "zero citations must WARN, not FAIL - sources may legitimately be cited later"
    $hoarded = ([regex]::Matches($out, 'hoarded')).Count
    Assert ($hoarded -eq 0) "the per-source 'hoarded' warning fired $hoarded times on top of the aggregate - that noise buried the real FAILs"

    # But once SOME are cited, an uncited one is genuinely worth naming individually again.
    "# D`r`n`r`nStatus: DRAFT`r`n`r`nCites [S001] only." | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p 2>&1 | Out-String
    Assert ($out2 -notmatch '(?is)NOT\s+ONE\s+is\s+cited') "the aggregate fired even though a source WAS cited"
    Assert ($out2 -match 'hoarded') "an individually uncited source stopped being reported"
  } finally { Remove-Sandbox $sb }
}

Test-Case "recency is checked on PUBLICATION date, and old ledgers still parse" {
  # 0.19.0 claimed security guidance was held to "under ~6 months old" and gated it with -StaleDays 180.
  # But StaleDays measured the FETCHED date, and in a fresh run everything was fetched today - so the flag
  # could not catch anything on the first pass, which is the only pass that matters. A 2019 article pulled
  # this morning looked current. The claim was enforced by prose. So the ledger gained a 'published' column.
  # It is the LAST column deliberately: parsing is positional, and inserting it beside 'fetched' would make
  # every pre-existing ledger read its TITLE as a date. That regression is the second half of this test.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs\sources" | Out-Null
    @'
# Sources

| id | tier | fetched | title | url | published |
|--|--|--|--|--|--|
| S001 | primary | 2026-08-21 | Old five-column row | https://a.example |
| S002 | primary | 2026-08-21 | Fetched today, written years ago | https://b.example | 2019-03-04 |
| S003 | primary | 2026-08-21 | Honestly undated page | https://c.example | undated |
'@ | Set-Content "$p\docs\SOURCES.md" -Encoding UTF8
    foreach ($id in @("S001","S002","S003")) { "x" | Set-Content "$p\docs\sources\$id-x.md" -Encoding UTF8 }
    "# D`n`nStatus: DRAFT`n`nCites [S001] [S002] [S003]." | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8

    $ss = Join-Path $kit "source-stats.ps1"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p -StaleDays 180 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 0) "an old publication date must WARN, never FAIL - a blocking recency gate gets switched off"
    Assert ($out -match 'S002 was PUBLISHED') "a source published years before it was fetched went unnoticed - the whole point of the column"
    Assert ($out -notmatch 'S003 (was PUBLISHED|has an unparsable)') "'undated' is an honest answer and must not be nagged about"
    # BACKWARD COMPATIBILITY: the five-column row must still parse its own tier, or appending the column
    # silently corrupted every ledger in existence.
    Assert ($out -notmatch 'S001 has no tier') "a pre-0.19.1 five-column row lost its tier - the columns shifted"
    Assert ($out -match 'no published date in the ledger') "the missing-date report did not mention the old row"
    Assert ($out -notmatch 'S001.*S002.*S003') "missing dates must be reported ONCE in aggregate, not per source"

    # And the agents that WRITE rows must agree with the reader on the column order, or the gate polices a
    # format nothing produces.
    foreach ($a in @("research-agent.md","security-agent.md")) {
      $t = Get-Content (Join-Path $kit "global\agents\$a") -Raw
      Assert ($t -match 'published') "$a never mentions the published column it is supposed to fill"
      Assert ($t -match '(?i)undated') "$a is not told what to write when a page has no date, so it will guess one"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "/research is wired, online, and owns only the corpus" {
  $r = Get-Content (Join-Path $kit "global\commands\research.md") -Raw
  Assert ($r -match 'research-agent') "/research does not spawn its agent"
  Assert ($r -match 'Task tool') "/research does not name the Task tool"
  Assert ($r -match '(?i)(source-stats\.ps1|dad source-stats)') "/research has no gate"
  Assert ($r -match 'ONLINE') "/research does not flag that it is the online mode"
  $a = Get-Content (Join-Path $kit "global\agents\research-agent.md") -Raw
  Assert ($a -match 'web_search' -and $a -match 'ingest_url') "research-agent lacks the web tools"
  # the human tiers sources - that judgement is the one thing no model should make here
  Assert ($a -match 'unknown.*Always|Always.*unknown') "research-agent is not forced to leave tier unknown"
  Assert ($a -match 'Never write to the design doc') "research-agent is not held to one-writer-per-doc"
  Assert ($a -match 'credentials or personal data') "research-agent has no rule about capturing secrets/PII"
  # doc-researcher must stay OFFLINE - two agents, two jobs
  $d = Get-Content (Join-Path $kit "global\agents\doc-researcher.md") -Raw
  Assert ($d -notmatch 'web_search') "doc-researcher gained web access - it is the offline corpus reader"
  # scaffold lays the corpus down so /research has somewhere to write
  Assert ((Get-Content (Join-Path $kit "new-project.ps1") -Raw) -match 'SOURCES\.md') "scaffold does not create SOURCES.md"
  Assert ((Get-Content (Join-Path $kit "new-project.ps1") -Raw) -match 'docs\\sources') "scaffold does not create docs\sources\"
  # and /design points back at it rather than inventing evidence
  Assert ((Get-Content (Join-Path $kit "global\commands\design.md") -Raw) -match '/research') "/design never mentions /research"
}

Test-Case "close-unit REFUSES to bank new work under an already-closed id" {
  # A real run produced a commit titled "T8.1: Implement ObjectStore" whose diff was VariantProcessor.cs
  # (T7.1's work), because close-unit does `git add -A` and banks whatever is dirty under whatever id it
  # is given. Then `t8.1` matched the already-ticked `T8.1`, took the idempotent path, and committed
  # T8.2's MetadataStore under a no-op close - leaving T8.2 open with its code already in history.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Task map`n`n## Tasks`n`n### [x] T8.1 - done thing   (Story S8)`n- **Goal:** x`n`n### [ ] T8.2 - other thing   (Story S8)`n- **Goal:** y" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S8: Eight   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    # T8.2's work, offered up under the closed id T8.1
    "public class Other { }" | Set-Content "$p\src\Other.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") `
      -Id T8.1 -Title "wrong unit" -ProjectDir $p -NoReindex 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "it banked new code under an already-closed id"
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $log = (git log --oneline | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($log -notmatch 'wrong unit') "it committed anyway"

    # lower-case id must not sneak past either - matching is case-insensitive
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") `
      -Id t8.1 -Title "wrong unit lower" -ProjectDir $p -NoReindex 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "a lower-cased id got past the already-closed check"

    # closing it under the id that OWNS the work must still work
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") `
      -Id T8.2 -Title "other thing" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the correct id was refused too"
    Assert (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T8\.2' -Quiet) "T8.2 was not ticked"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the stack is decided EARLY, and the record says so" {
  # Reversed 2026-08-13: 'late architecture' only deferred the blockers - no Build command means /build
  # Gate 1 refuses, close-unit verifies nothing, and library docs cannot be ingested before the libraries
  # are known (which is how 16 guessed Magick.NET calls shipped).
  $d = Get-Content (Join-Path $kit "global\commands\design.md") -Raw
  $steps = [regex]::Matches($d, '(?m)^(\d+)\. \*\*([^*]+)\*\*')
  Assert ($steps.Count -ge 5) "design.md no longer has numbered steps"
  $archStep = ($steps | Where-Object { $_.Groups[2].Value -match 'architecture' } | Select-Object -First 1)
  $reqStep  = ($steps | Where-Object { $_.Groups[2].Value -match 'requirements' } | Select-Object -First 1)
  Assert ($archStep -and $reqStep) "could not find the architecture and requirements steps"
  Assert ([int]$archStep.Groups[1].Value -lt [int]$reqStep.Groups[1].Value) `
    "architecture is step $($archStep.Groups[1].Value) but requirements is $($reqStep.Groups[1].Value) - stack must come FIRST"
  Assert ($d -notmatch '(?i)decided?\s+LATE') "design.md still says the stack is decided late"
  # Every surface, not just design.md. The reversal in 0.13.0 left the claim standing in FIVE other places
  # - new-project's closing advice, the README's mode table, /scaffold, /design's own frontmatter
  # description, and the heading of the very section the model fills in ("decide LATE - once requirements
  # are stable"). A rule reversed in one file and restated in six is not reversed.
  # EVERY markdown and script in the kit, not a hand-picked list. The previous version of this test named
  # six surfaces - and the reversed rule was then found in THREE MORE places it did not look
  # (templates/README.md twice, and the kit's own LOCKED docs/DESIGN.md). A regression test with a
  # hardcoded list of places to check is a test that only ever catches the bug you already found.
  $stale = @()
  $sweep = @(Get-KitFiles @("*.md","*.ps1")) + @(Get-ChildItem (Join-Path $kit "global") -Recurse -Filter *.md -File) +
           @(Get-ChildItem (Join-Path $kit "templates") -Recurse -Filter *.md -File)
  foreach ($p in ($sweep | Sort-Object FullName -Unique)) {
    if ($p.Name -eq "CHANGELOG.md") { continue }   # history: "decided late" WAS true before 0.13.0
    if ($p.Name -eq "test-kit.ps1") { continue }   # this test's own pattern strings
    foreach ($m in [regex]::Matches((Get-Content $p.FullName -Raw),
        '(?i)(decided?|choose|chosen|chooses|pick|picked|emerges?)\s+(the\s+)?(stack\s+|platform\s+|architecture\s+)?(LATE|later)\b')) {
      $stale += "$($p.Name) -> '$($m.Value)'"
    }
  }
  Assert ($stale.Count -eq 0) "the stack is decided FIRST, but these still say otherwise: $($stale -join '; ')"
  $des = Get-Content (Join-Path $kit "docs\DESIGN.md") -Raw
  Assert ($des -match 'EARLY architecture') "R7 still records late architecture"
  Assert ($des -notmatch 'late architecture') "R7 still contains the old 'late architecture' wording"
}

Test-Case "the API surface generator produces real signatures" {
  # The registry is only worth having if it carries EXACT signatures including generics - that is the whole
  # difference between it and grepping source. Generate it for the kit's OWN server and check the shape.
  if ($SkipBuild) { Skip-Case "-SkipBuild: needs the built local-tools.exe" }
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  try {
    $out = Join-Path $sb "API-SURFACE.md"
    & $exe --api-surface $kit $out | Out-Null
    Assert ($LASTEXITCODE -eq 0) "--api-surface exited $LASTEXITCODE"
    Assert (Test-Path $out) "no file written"
    $s = Get-Content $out -Raw
    Assert ($s -match '# API surface \(generated') "missing the generated header"
    Assert ($s -match '(?m)^### local-tools') "the kit's own assembly is missing"
    # its own public API must be there, with a real signature
    Assert ($s -match 'ApiSurface') "the ApiSurface type is missing from its own surface"
    Assert ($s -match 'Generate\(string projectDir') "signatures carry no parameter types"
    # generics must survive - the thing that cost 4h25m was generic type parameters
    Assert ($s -match '<') "no generic signatures at all - suspicious"
    Assert ($s -notmatch '(?m)^### System\.') "framework assemblies leaked in (index would be swamped)"
    # lookup mode must find a member and name its owner
    $hit = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "api-surface.ps1") `
             -ProjectDir $sb -Lookup "Generate" 2>&1 | Out-String
    # -ProjectDir $sb has no docs\ - point it at the file we just made instead
    New-Item -ItemType Directory -Force (Join-Path $sb "docs") | Out-Null
    Copy-Item $out (Join-Path $sb "docs\API-SURFACE.md") -Force
    $hit = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "api-surface.ps1") `
             -ProjectDir $sb -Lookup "Generate" 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 0) "lookup found nothing for a member that exists"
    Assert ($hit -match 'Generate') "lookup output does not contain the member"
  } finally { Remove-Sandbox $sb }
}

Test-Case "a build failure hands over the real signatures" {
  # runA made ZERO search_datasheets calls, so a registry the model must REMEMBER to consult is worth
  # nothing. The compiler already names what it could not resolve; close-unit looks those up and prints
  # them in the failure, so the answer arrives without anyone choosing to ask for it.
  $cu = Get-Content (Join-Path $kit "close-unit.ps1") -Raw
  Assert ($cu -match 'function Show-Signatures') "close-unit has no signature lookup"
  Assert ($cu -match 'Show-Signatures \$r\.Output') "Show-Signatures is never called on a build failure"
  Assert ($cu -match 'CS\(\?:1501') "it does not key off the compiler's unresolved-symbol errors"
  Assert ($cu -match 'api-surface\.ps1') "close-unit does not regenerate the surface after a good build"
  # and the agent that writes the code has to be told it exists
  $dev = Get-Content (Join-Path $kit "global\agents\dev-agent.md") -Raw
  Assert ($dev -match 'API-SURFACE\.md') "dev-agent is not told about the API surface"
  Assert ($dev -match '(?i)(api-surface\.ps1|dad api-surface)') "dev-agent has no command to look a signature up"
}

Test-Case "scaffold and upgrade ignore .claude/ (agent worktrees are not source)" {
  # One project showed 313 changed paths, 247 of them agent worktrees under .claude/.
  foreach ($f in @("new-project.ps1","upgrade-project.ps1")) {
    $s = Get-Content (Join-Path $kit $f) -Raw
    Assert ($s -match '\.claude/') "$f does not add .claude/ to .gitignore"
  }
}

Test-Case "a stale pre-commit hook is REPAIRED, not reported healthy" {
  # The worst failure yet, because it fails CLOSED: a hook naming a scanner in a moved/renamed kit
  # aborts every commit in the project. install-hooks saw the string "scan-secrets.ps1" and returned
  # "already installed" without checking the path resolved - so upgrade-project never fixed it, and
  # dad-doctor reported [OK]. Three things agreed the project was fine while no commit could be made.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force $p | Out-Null
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q
    $ErrorActionPreference = $prev; Pop-Location

    # a hook from a kit that no longer lives there
    $hookPath = Join-Path $p ".git\hooks\pre-commit"
    New-Item -ItemType Directory -Force (Split-Path $hookPath) | Out-Null
    $stale = "#!/bin/sh`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"D:\gone\OLD-kit\scan-secrets.ps1`" -Staged -Quiet`n"
    [System.IO.File]::WriteAllText($hookPath, $stale, (New-Object System.Text.UTF8Encoding($false)))

    # NO -Force: repair must happen on the ordinary path, because that is what upgrade-project calls
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "install-hooks.ps1") -ProjectDir $p | Out-Null
    $now = Get-Content $hookPath -Raw
    Assert ($now -notmatch 'OLD-kit') "the stale hook was left pointing at a missing scanner"
    # 0.60.0: the repaired hook is v2 - it finds the kit through DAD_HOME, with this kit as the fallback
    Assert ($now -match 'dad-hook-version: 2' -and $now -match 'DAD_HOME') "the repaired hook is not the v2 (DAD_HOME) form"
    Assert ($now.Contains("fallback='" + $kit.Replace('\', '/').TrimEnd('/') + "'")) "the hook fallback does not name this kit"

    # a HEALTHY hook must be left alone (no needless rewrites)
    $before = Get-Content $hookPath -Raw
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "install-hooks.ps1") -ProjectDir $p | Out-Null
    Assert ((Get-Content $hookPath -Raw) -eq $before) "a healthy hook was rewritten"

    # and a FOREIGN hook is still never hijacked
    [System.IO.File]::WriteAllText($hookPath, "#!/bin/sh`necho mine`n", (New-Object System.Text.UTF8Encoding($false)))
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "install-hooks.ps1") -ProjectDir $p | Out-Null
    Assert ((Get-Content $hookPath -Raw) -match 'echo mine') "a foreign pre-commit hook was overwritten"

    # dad-doctor must call a broken hook a FAILURE, not an OK
    $doc = Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw
    Assert ($doc -match 'points at a MISSING scanner') "dad-doctor still reports any pre-commit file as healthy"
  } finally { Remove-Sandbox $sb }
}

Test-Case "upgrade-project repoints a project's .mcp.json at THIS kit" {
  # Nothing used to do this. install.ps1 rewrites only the .mcp.json files inside the KIT folder, so
  # moving or renaming the kit left every existing project launching local-tools.exe from a path that
  # might not exist - silently, because a dead MCP server just looks like "no search_datasheets".
  # Observed for real: a project still pointed at the pre-rename kit folder. DAD-RENAME-OK
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $stale = 'D:\somewhere\OLD-kit\local-tools\bin\Release\net8.0\local-tools.exe'
    $mcp = @{ mcpServers = @{ 'local-tools' = @{
      command = $stale; args = @(); env = @{ LOCALTOOLS_DOCS_DIR = "$p\docs" } } } } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText("$p\.mcp.json", $mcp, (New-Object System.Text.UTF8Encoding($false)))

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") $p 2>$null | Out-Null
    $j = Get-Content "$p\.mcp.json" -Raw | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.command -ne $stale) ".mcp.json still points at the old kit"
    # 0.60.0: repointed to the PORTABLE form, not to this machine's absolute kit path
    Assert ($j.mcpServers.'local-tools'.command -eq '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe') "exe path was not made portable: $($j.mcpServers.'local-tools'.command)"
    # the corpus is the PROJECT's own docs - written relative so the file is the same on every machine
    Assert ($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq "docs") "the project's own docs dir was not made relative: $($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR)"
    # no BOM: Node reads this file
    $bytes = [System.IO.File]::ReadAllBytes("$p\.mcp.json")
    Assert (-not ($bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB)) ".mcp.json was written with a BOM"
  } finally { Remove-Sandbox $sb }
}

# S26: upgrade-project must refuse a DrDad kit checkout (install.ps1 + VERSION + global\commands\) before
# any write. FIXTURES ONLY - these cases never pass the real kit ($kit) as -ProjectDir (S26 AC4); $kit is
# used solely to locate the script under test.
function New-S26KitSandbox([string]$dir, [switch]$NoGlobalCommands, [switch]$NoInstall, [switch]$NoVersion) {
  New-Item -ItemType Directory -Force $dir | Out-Null
  if (-not $NoInstall) { "# stub" | Set-Content "$dir\install.ps1" -Encoding ASCII }
  if (-not $NoVersion) { "0.0.0" | Set-Content "$dir\VERSION" -Encoding ASCII }
  if (-not $NoGlobalCommands) {
    New-Item -ItemType Directory -Force "$dir\global\commands" | Out-Null
    "# x" | Set-Content "$dir\global\commands\x.md" -Encoding ASCII
  }
  "# Project: t`n`n## Stack`n- x" | Set-Content "$dir\CLAUDE.md" -Encoding UTF8
  # a stale local-tools path, so a missing guard WOULD repoint (rewrite) it
  $stale = 'D:\gone\OLD-kit\local-tools\bin\Release\net8.0\local-tools.exe'
  $mcp = @{ mcpServers = @{ 'local-tools' = @{
    command = $stale; args = @(); env = @{ LOCALTOOLS_DOCS_DIR = "$dir\docs" } } } } | ConvertTo-Json -Depth 10
  [System.IO.File]::WriteAllText("$dir\.mcp.json", $mcp, (New-Object System.Text.UTF8Encoding($false)))
}
# Every file AND folder under $dir, hidden included, files with their SHA256: catches new files, new
# folders (docs\, .git) and changed bytes alike.
function Get-S26Snapshot([string]$dir) {
  @(Get-ChildItem -LiteralPath $dir -Recurse -Force | Sort-Object FullName | ForEach-Object {
    if ($_.PSIsContainer) { "D " + $_.FullName } else { "F " + $_.FullName + " " + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }
  }) -join "`n"
}
$script:S26Msg = "is a DrDad kit checkout, not a project - upgrade-project does not retrofit the kit; use install.cmd to deploy it"

Test-Case "S26 AC1: upgrade-project refuses a kit checkout - exit 2, one message line, every file byte-identical" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-S26KitSandbox $p
    Assert ($p -like "$env:TEMP*") "fixture is not under %TEMP%: $p"
    $up = Join-Path $kit "upgrade-project.ps1"
    $expected = "$p $script:S26Msg"
    $before = Get-S26Snapshot $p
    Assert ($before -match '\.mcp\.json' -and $before -match 'global\\commands\\x\.md') "snapshot did not cover the fixture files"

    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 2) "expected exit 2 (refused, kit checkout), got $code. Output: $o"
    $lines = @($o -split "`r?`n" | Where-Object { $_.Trim() -ne "" })
    Assert ($lines.Count -eq 1) "expected exactly ONE output line, got $($lines.Count): $o"
    Assert ($lines[0].Trim() -ceq $expected) "message mismatch.`n expected: $expected`n actual:   $($lines[0].Trim())"
    Assert ((Get-S26Snapshot $p) -ceq $before) "the kit sandbox changed (a file/folder was added or rewritten)"
    Assert (-not (Test-Path -LiteralPath "$p\.dad-kit-version")) ".dad-kit-version was stamped"
    Assert (-not (Test-Path -LiteralPath "$p\.git")) "git was initialised in the kit sandbox"
    Assert (-not (Test-Path -LiteralPath "$p\docs")) "docs\ was created in the kit sandbox"
    Assert (-not (Test-Path -LiteralPath "$p\.gitignore")) ".gitignore was written in the kit sandbox"

    # a target given WITH a trailing backslash: same refusal, path shown WITHOUT the trailing '\'
    $o2 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir "$p\" 2>&1 | Out-String); $code2 = $LASTEXITCODE
    Assert ($code2 -eq 2) "trailing-backslash target: expected exit 2, got $code2. Output: $o2"
    $lines2 = @($o2 -split "`r?`n" | Where-Object { $_.Trim() -ne "" })
    Assert ($lines2.Count -eq 1) "trailing-backslash target: expected exactly ONE output line, got $($lines2.Count): $o2"
    Assert ($lines2[0].Trim() -ceq $expected) "trailing-backslash target: message mismatch.`n expected: $expected`n actual:   $($lines2[0].Trim())"
    Assert ((Get-S26Snapshot $p) -ceq $before) "trailing-backslash target: the kit sandbox changed"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S26 AC2: the refusal keys on the TARGET - same result run from another working directory" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-S26KitSandbox $p
    $up = Join-Path $kit "upgrade-project.ps1"
    $expected = "$p $script:S26Msg"
    $before = Get-S26Snapshot $p
    New-Item -ItemType Directory -Force "$sb\elsewhere" | Out-Null
    # script root = $kit, cwd = elsewhere, target = $p: the installed-copy case
    Push-Location "$sb\elsewhere"
    try {
      $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-String); $code = $LASTEXITCODE
    } finally { Pop-Location }
    Assert ($code -eq 2) "from another cwd: expected exit 2, got $code. Output: $o"
    $lines = @($o -split "`r?`n" | Where-Object { $_.Trim() -ne "" })
    Assert ($lines.Count -eq 1) "from another cwd: expected exactly ONE output line, got $($lines.Count): $o"
    Assert ($lines[0].Trim() -ceq $expected) "from another cwd: message mismatch.`n expected: $expected`n actual:   $($lines[0].Trim())"
    Assert ((Get-S26Snapshot $p) -ceq $before) "from another cwd: the kit sandbox changed"
    Assert (@(Get-ChildItem -LiteralPath "$sb\elsewhere" -Force).Count -eq 0) "the working directory was written to"

    # all three markers are required: drop ANY one of them and the folder is a project that upgrades
    # normally (exit 0 - a crash with exit 1 must not pass), with no refusal message
    foreach ($partial in @(
        @{ name = "no-globalcommands"; what = "global\commands\"; args = @{ NoGlobalCommands = $true } },
        @{ name = "no-install";        what = "install.ps1";      args = @{ NoInstall = $true } },
        @{ name = "no-version";        what = "VERSION";          args = @{ NoVersion = $true } })) {
      $q = Join-Path $sb $partial.name; $pa = $partial.args; New-S26KitSandbox $q @pa
      $o3 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $q 2>&1 | Out-String); $code3 = $LASTEXITCODE
      Assert ($code3 -eq 0) "a folder without $($partial.what) did not upgrade normally (expected exit 0, got $code3). Output: $o3"
      Assert (-not $o3.Contains($script:S26Msg)) "a folder without $($partial.what) printed the kit-refusal message: $o3"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "S26 AC3: a normal project (no kit markers) still upgrades" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force $p | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $up = Join-Path $kit "upgrade-project.ps1"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "a normal project did not upgrade: exit $code. Output: $o"
    Assert (-not $o.Contains($script:S26Msg)) "a normal project printed the kit-refusal message: $o"
    Assert (Test-Path -LiteralPath "$p\.dad-kit-version") "the normal project was not stamped (.dad-kit-version missing)"
  } finally { Remove-Sandbox $sb }
}

# S27: files upgrade-project rewrites keep their existing line ending; fresh files follow .gitattributes
# eol, else LF. Byte-level checks only (Get-Content strips endings). FIXTURES ONLY - $kit locates the
# script under test and is never passed as -ProjectDir.
$script:S27Lines = @("# Project: t", "## Stack", "- x", "## Modes", "- old modes text")
function Write-S27File([string]$path, [string]$text) {
  [System.IO.File]::WriteAllText($path, $text, (New-Object System.Text.UTF8Encoding($false)))
}
function Test-S27Crlf([string]$path) {
  $raw = [System.IO.File]::ReadAllText($path)
  return ($raw.Contains("`r`n") -and -not ($raw -match "(?<!`r)`n"))
}

Test-Case "S27 AC1: upgrade-project keeps an LF CLAUDE.md LF and still refreshes kit sections" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force $p | Out-Null
    Write-S27File "$p\CLAUDE.md" (($script:S27Lines -join "`n") + "`n")
    $up = Join-Path $kit "upgrade-project.ps1"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "upgrade-project failed: exit $code. Output: $o"
    $b = [System.IO.File]::ReadAllBytes("$p\CLAUDE.md")
    Assert ($b -notcontains 13) "CR bytes found in an LF project's CLAUDE.md after upgrade"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert (-not $raw.Contains("- old modes text")) "the old ## Modes body was not refreshed from the template"
    Assert ($raw -match '(?m)^## Stack$' -and $raw -match '(?m)^- x$') "the user's ## Stack section was not preserved"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S27 AC2: upgrade-project keeps a CRLF CLAUDE.md CRLF throughout" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force $p | Out-Null
    Write-S27File "$p\CLAUDE.md" (($script:S27Lines -join "`r`n") + "`r`n")
    $up = Join-Path $kit "upgrade-project.ps1"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "upgrade-project failed: exit $code. Output: $o"
    Assert (Test-S27Crlf "$p\CLAUDE.md") "a CRLF project's CLAUDE.md is not CRLF throughout after upgrade (bare LF found)"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert (-not $raw.Contains("- old modes text")) "the old ## Modes body was not refreshed from the template"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S27 AC3: .mcp.json repoint and .dad-kit-version follow the same rule" {
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    $exe = '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe'   # 0.60.0: the repoint writes the portable form
    $kitVer = ([System.IO.File]::ReadAllText((Join-Path $kit "VERSION"))).Trim()
    $stale = 'D:\gone\OLD-kit\local-tools\bin\Release\net8.0\local-tools.exe'

    # (a)+(c): LF .mcp.json, no stamp, no .gitattributes
    $pa = Join-Path $sb "lf"; New-Item -ItemType Directory -Force "$pa\docs" | Out-Null
    Write-S27File "$pa\CLAUDE.md" (($script:S27Lines -join "`n") + "`n")
    $mcp = @{ mcpServers = @{ 'local-tools' = @{
      command = $stale; args = @(); env = @{ LOCALTOOLS_DOCS_DIR = "$pa\docs" } } } } | ConvertTo-Json -Depth 10
    Write-S27File "$pa\.mcp.json" ((($mcp -replace "`r?`n", "`n")) + "`n")
    Assert ([System.IO.File]::ReadAllBytes("$pa\.mcp.json") -notcontains 13) "fixture error: LF .mcp.json has CR"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pa 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(a) upgrade-project failed: exit $code. Output: $o"
    $j = [System.IO.File]::ReadAllText("$pa\.mcp.json") | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.command -eq $exe) "(a) .mcp.json not repointed at this kit: $($j.mcpServers.'local-tools'.command)"
    Assert ([System.IO.File]::ReadAllBytes("$pa\.mcp.json") -notcontains 13) "(a) CR bytes found in an LF .mcp.json after repoint"
    Assert ([System.IO.File]::ReadAllBytes("$pa\.dad-kit-version") -notcontains 13) "(c) fresh stamp with no .gitattributes has CR bytes"

    # (b)+(d): CRLF .mcp.json, no stamp, .gitattributes eol=crlf
    $pb = Join-Path $sb "crlf"; New-Item -ItemType Directory -Force "$pb\docs" | Out-Null
    Write-S27File "$pb\CLAUDE.md" (($script:S27Lines -join "`r`n") + "`r`n")
    Write-S27File "$pb\.gitattributes" "* text=auto eol=crlf`r`n"
    $mcp = @{ mcpServers = @{ 'local-tools' = @{
      command = $stale; args = @(); env = @{ LOCALTOOLS_DOCS_DIR = "$pb\docs" } } } } | ConvertTo-Json -Depth 10
    Write-S27File "$pb\.mcp.json" ((($mcp -replace "`r?`n", "`r`n")) + "`r`n")
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pb 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(b) upgrade-project failed: exit $code. Output: $o"
    $j = [System.IO.File]::ReadAllText("$pb\.mcp.json") | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.command -eq $exe) "(b) .mcp.json not repointed at this kit: $($j.mcpServers.'local-tools'.command)"
    Assert (Test-S27Crlf "$pb\.mcp.json") "(b) a CRLF .mcp.json is not CRLF throughout after repoint"
    Assert ([System.IO.File]::ReadAllText("$pb\.dad-kit-version").EndsWith("`r`n")) "(d) fresh stamp under eol=crlf does not end CRLF"

    # (e): an existing CRLF stamp is rewritten CRLF with the current kit version
    $pe = Join-Path $sb "stamp"; New-Item -ItemType Directory -Force $pe | Out-Null
    Write-S27File "$pe\CLAUDE.md" (($script:S27Lines -join "`n") + "`n")
    Write-S27File "$pe\.dad-kit-version" "0.0.0`r`n"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pe 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(e) upgrade-project failed: exit $code. Output: $o"
    $st = [System.IO.File]::ReadAllText("$pe\.dad-kit-version")
    Assert ($st.EndsWith("`r`n")) "(e) an existing CRLF stamp was not rewritten CRLF"
    Assert ($st.Trim() -eq $kitVer) "(e) stamp does not hold the current kit version ($kitVer): '$($st.Trim())'"
  } finally { Remove-Sandbox $sb }
}

# S27 follow-up: AC3 (b) puts a CRLF file under eol=crlf, so it cannot tell which rule won. Here the
# existing ending and the .gitattributes eol DISAGREE: the existing file must win; only the FRESH stamp
# follows the attribute (the control that proves .gitattributes is read at all).
Test-Case "S27 AC3 follow-up: an existing file's line ending beats a conflicting .gitattributes eol" {
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    $exe = '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe'   # 0.60.0: the repoint writes the portable form
    $stale = 'D:\gone\OLD-kit\local-tools\bin\Release\net8.0\local-tools.exe'

    # (a): LF CLAUDE.md + LF .mcp.json under eol=crlf -> both stay LF
    $pa = Join-Path $sb "lf-vs-crlf"; New-Item -ItemType Directory -Force "$pa\docs" | Out-Null
    Write-S27File "$pa\.gitattributes" "* text=auto eol=crlf`n"
    Write-S27File "$pa\CLAUDE.md" (($script:S27Lines -join "`n") + "`n")
    $mcp = @{ mcpServers = @{ 'local-tools' = @{
      command = $stale; args = @(); env = @{ LOCALTOOLS_DOCS_DIR = "$pa\docs" } } } } | ConvertTo-Json -Depth 10
    Write-S27File "$pa\.mcp.json" ((($mcp -replace "`r?`n", "`n")) + "`n")
    Assert ([System.IO.File]::ReadAllBytes("$pa\.mcp.json") -notcontains 13) "fixture error: LF .mcp.json has CR"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pa 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(a) upgrade-project failed: exit $code. Output: $o"
    $j = [System.IO.File]::ReadAllText("$pa\.mcp.json") | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.command -eq $exe) "(a) .mcp.json not repointed at this kit: $($j.mcpServers.'local-tools'.command)"
    Assert ([System.IO.File]::ReadAllBytes("$pa\.mcp.json") -notcontains 13) "(a) CR bytes found in an LF .mcp.json under eol=crlf (.gitattributes beat the existing ending)"
    Assert ([System.IO.File]::ReadAllBytes("$pa\CLAUDE.md") -notcontains 13) "(a) CR bytes found in an LF CLAUDE.md under eol=crlf (.gitattributes beat the existing ending)"
    Assert (-not ([System.IO.File]::ReadAllText("$pa\CLAUDE.md")).Contains("- old modes text")) "(a) the old ## Modes body was not refreshed from the template"
    Assert ([System.IO.File]::ReadAllText("$pa\.dad-kit-version").EndsWith("`r`n")) "(a) control: fresh stamp under eol=crlf does not end CRLF (.gitattributes not read)"

    # (b): CRLF CLAUDE.md under eol=lf -> stays CRLF throughout
    $pb = Join-Path $sb "crlf-vs-lf"; New-Item -ItemType Directory -Force $pb | Out-Null
    Write-S27File "$pb\.gitattributes" "* text=auto eol=lf`n"
    Write-S27File "$pb\CLAUDE.md" (($script:S27Lines -join "`r`n") + "`r`n")
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pb 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(b) upgrade-project failed: exit $code. Output: $o"
    Assert (Test-S27Crlf "$pb\CLAUDE.md") "(b) a CRLF CLAUDE.md under eol=lf is not CRLF throughout (bare LF found - .gitattributes beat the existing ending)"
    Assert (-not ([System.IO.File]::ReadAllText("$pb\CLAUDE.md")).Contains("- old modes text")) "(b) the old ## Modes body was not refreshed from the template"
    Assert ([System.IO.File]::ReadAllBytes("$pb\.dad-kit-version") -notcontains 13) "(b) control: fresh stamp under eol=lf has CR bytes (.gitattributes not read)"
  } finally { Remove-Sandbox $sb }
}

# T27.4: the .gitignore writes (step 2, only when git is on PATH) follow the same S27 rule. Before, the
# fresh file was joined with CRLF and Add-Content appended CRLF lines, so an LF project got mixed endings.
Test-Case "S27 follow-up: .gitignore keeps its line ending" {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git not on PATH - upgrade-project only writes .gitignore when git is present" }
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    $claudeLf = ($script:S27Lines -join "`n") + "`n"

    # (a): existing LF .gitignore with no .env and no bin/ -> both appends fire, all LF
    $pa = Join-Path $sb "lf"; New-Item -ItemType Directory -Force $pa | Out-Null
    Write-S27File "$pa\CLAUDE.md" $claudeLf
    Write-S27File "$pa\.gitignore" "node_modules/`ncustom/`n"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pa 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(a) upgrade-project failed: exit $code. Output: $o"
    Assert ([System.IO.File]::ReadAllBytes("$pa\.gitignore") -notcontains 13) "(a) CR bytes found in an LF .gitignore after upgrade"
    $raw = [System.IO.File]::ReadAllText("$pa\.gitignore")
    Assert ($raw.StartsWith("node_modules/`ncustom/`n")) "(a) the user's existing .gitignore lines were not kept as-is: $raw"
    Assert ($raw -match '(?m)^\.env$' -and $raw -match '(?m)^\.claude/$') "(a) the secret/noise append is missing (.env / .claude/): $raw"
    Assert ($raw -match '(?m)^bin/$' -and $raw -match '(?m)^docs/\.index/$') "(a) the build-output append is missing (bin/ / docs/.index/): $raw"
    Assert ($raw.EndsWith("`n")) "(a) the .gitignore does not end with a newline after upgrade"

    # (b): existing CRLF .gitignore -> stays CRLF throughout, appends included
    $pb = Join-Path $sb "crlf"; New-Item -ItemType Directory -Force $pb | Out-Null
    Write-S27File "$pb\CLAUDE.md" $claudeLf
    Write-S27File "$pb\.gitignore" "node_modules/`r`ncustom/`r`n"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pb 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(b) upgrade-project failed: exit $code. Output: $o"
    Assert (Test-S27Crlf "$pb\.gitignore") "(b) a CRLF .gitignore is not CRLF throughout after upgrade (bare LF found)"
    $raw = [System.IO.File]::ReadAllText("$pb\.gitignore")
    Assert ($raw.StartsWith("node_modules/`r`ncustom/`r`n")) "(b) the user's existing .gitignore lines were not kept as-is"
    Assert ($raw.Contains("`r`n.env`r`n") -and $raw.Contains("`r`nbin/`r`n")) "(b) the appended .env / bin/ lines are missing or not CRLF"

    # (c): fresh .gitignore, no .gitattributes -> LF
    $pc = Join-Path $sb "fresh-lf"; New-Item -ItemType Directory -Force $pc | Out-Null
    Write-S27File "$pc\CLAUDE.md" $claudeLf
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pc 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(c) upgrade-project failed: exit $code. Output: $o"
    Assert (Test-Path -LiteralPath "$pc\.gitignore" -PathType Leaf) "(c) no .gitignore was created. Output: $o"
    Assert ([System.IO.File]::ReadAllBytes("$pc\.gitignore") -notcontains 13) "(c) CR bytes found in a fresh .gitignore with no .gitattributes"
    $raw = [System.IO.File]::ReadAllText("$pc\.gitignore")
    Assert ($raw -match '(?m)^bin/$' -and $raw -match '(?m)^\.env$' -and $raw -match '(?m)^\.claude/$') "(c) the fresh .gitignore is missing bin/ / .env / .claude/: $raw"

    # (d): fresh .gitignore under eol=crlf -> CRLF throughout
    $pd = Join-Path $sb "fresh-crlf"; New-Item -ItemType Directory -Force $pd | Out-Null
    Write-S27File "$pd\CLAUDE.md" $claudeLf
    Write-S27File "$pd\.gitattributes" "* text=auto eol=crlf`n"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pd 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(d) upgrade-project failed: exit $code. Output: $o"
    Assert (Test-S27Crlf "$pd\.gitignore") "(d) a fresh .gitignore under eol=crlf is not CRLF throughout"
  } finally { Remove-Sandbox $sb }
}

# T27.5: AppendAllText wrote right after the last byte, so an existing .gitignore whose last line had no
# final newline got the first appended entry glued onto it ('custom/' + '.env' -> 'custom/.env'), and .env
# was NOT ignored. An append onto an unterminated last line now starts with one line break in the file's ending.
Test-Case "S27 follow-up: an appended .gitignore entry is never glued onto an unterminated last line" {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git not on PATH - upgrade-project only writes .gitignore when git is present" }
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    $claudeLf = ($script:S27Lines -join "`n") + "`n"

    # (a): LF .gitignore, last line unterminated
    $pa = Join-Path $sb "lf-unterminated"; New-Item -ItemType Directory -Force $pa | Out-Null
    Write-S27File "$pa\CLAUDE.md" $claudeLf
    Write-S27File "$pa\.gitignore" "node_modules/`ncustom/"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pa 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(a) upgrade-project failed: exit $code. Output: $o"
    $rawA = [System.IO.File]::ReadAllText("$pa\.gitignore")

    # (b): CRLF .gitignore, last line unterminated
    $pb = Join-Path $sb "crlf-unterminated"; New-Item -ItemType Directory -Force $pb | Out-Null
    Write-S27File "$pb\CLAUDE.md" $claudeLf
    Write-S27File "$pb\.gitignore" "node_modules/`r`ncustom/"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pb 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(b) upgrade-project failed: exit $code. Output: $o"
    $rawB = [System.IO.File]::ReadAllText("$pb\.gitignore")

    # (c): LF .gitignore that already ends in a newline -> no separator, no blank line
    $pc = Join-Path $sb "lf-terminated"; New-Item -ItemType Directory -Force $pc | Out-Null
    Write-S27File "$pc\CLAUDE.md" $claudeLf
    $origC = "node_modules/`ncustom/`n"
    Write-S27File "$pc\.gitignore" $origC
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pc 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(c) upgrade-project failed: exit $code. Output: $o"
    $rawC = [System.IO.File]::ReadAllText("$pc\.gitignore")

    # Glue check first, so one message names every glued sub-case.
    $glued = @(); if ($rawA.Contains("custom/.env")) { $glued += "(a) LF" }; if ($rawB.Contains("custom/.env")) { $glued += "(b) CRLF" }
    Assert ($glued.Count -eq 0) "appended entry glued onto an unterminated last line ('custom/.env') in: $($glued -join ', ')"

    Assert ([System.IO.File]::ReadAllBytes("$pa\.gitignore") -notcontains 13) "(a) CR bytes found in an LF .gitignore after upgrade"
    Assert ($rawA -match '(?m)^custom/$' -and $rawA -match '(?m)^\.env$') "(a) 'custom/' and '.env' are not each on their own line: $rawA"
    Assert ($rawA.StartsWith("node_modules/`ncustom/`n.env`n")) "(a) the first appended entry (.env) does not start on the line after 'custom/': $rawA"
    Assert (-not $rawA.Contains("`n`n")) "(a) blank line found (separator added twice?): $rawA"
    Assert ($rawA -match '(?m)^bin/$') "(a) the build-output append is missing (bin/): $rawA"

    Assert (Test-S27Crlf "$pb\.gitignore") "(b) a CRLF .gitignore is not CRLF throughout after upgrade (bare LF found)"
    Assert ($rawB.StartsWith("node_modules/`r`ncustom/`r`n.env`r`n")) "(b) the first appended entry (.env) does not start on the line after 'custom/' with CRLF"
    Assert (-not $rawB.Contains("`r`n`r`n")) "(b) blank line found (separator added twice?)"

    Assert ($rawC.StartsWith($origC)) "(c) the user's existing .gitignore lines were not kept as-is: $rawC"
    Assert ($rawC.Substring($origC.Length).StartsWith(".env")) "(c) a separator was added to a .gitignore that already ends in a newline: $rawC"
    Assert (-not $rawC.Contains("`n`n")) "(c) blank line found in a .gitignore that already ended in a newline: $rawC"
  } finally { Remove-Sandbox $sb }
}

# T27.6: three S27 Behavior rules that had no test - a mixed CLAUDE.md comes out uniformly CRLF (any CRLF
# wins); a no-newline CLAUDE.md follows the fresh-file rule (.gitattributes eol, else LF); an empty
# .gitignore gets no separator before its first appended entry.
Test-Case "S27 follow-up: mixed endings, a no-newline file and an empty .gitignore follow the rule" {
  if (-not (Get-Command git -ErrorAction SilentlyContinue)) { Skip-Case "git not on PATH - upgrade-project only writes .gitignore when git is present" }
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    $claudeLf = ($script:S27Lines -join "`n") + "`n"

    # (a): mixed CLAUDE.md (one CRLF line, the rest bare LF), no .gitattributes -> uniformly CRLF
    $pa = Join-Path $sb "mixed"; New-Item -ItemType Directory -Force $pa | Out-Null
    Write-S27File "$pa\CLAUDE.md" ($script:S27Lines[0] + "`r`n" + (($script:S27Lines[1..4]) -join "`n") + "`n")
    $fx = [System.IO.File]::ReadAllText("$pa\CLAUDE.md")
    Assert (([regex]::Matches($fx, "`r`n").Count -eq 1) -and ($fx -match "(?<!`r)`n")) "(a) fixture error: the mixed CLAUDE.md must hold exactly one CRLF and some bare LF"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pa 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(a) upgrade-project failed: exit $code. Output: $o"
    Assert (Test-S27Crlf "$pa\CLAUDE.md") "(a) a mixed CLAUDE.md (one CRLF line, the rest LF) is not CRLF throughout after upgrade - any CRLF must win"
    $rawA = [System.IO.File]::ReadAllText("$pa\CLAUDE.md")
    Assert (-not $rawA.Contains("- old modes text")) "(a) the old ## Modes body was not refreshed from the template"
    Assert ($rawA.Contains("## Stack`r`n- x`r`n")) "(a) the user's ## Stack section was not kept (as CRLF) after upgrade"

    # (b1): CLAUDE.md with no newline at all, no .gitattributes -> fresh-file rule -> LF
    $pb1 = Join-Path $sb "nonl-lf"; New-Item -ItemType Directory -Force $pb1 | Out-Null
    Write-S27File "$pb1\CLAUDE.md" "# Project: t"
    $fb = [System.IO.File]::ReadAllBytes("$pb1\CLAUDE.md")
    Assert (($fb -notcontains 10) -and ($fb -notcontains 13)) "(b1) fixture error: the no-newline CLAUDE.md holds a line break"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pb1 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(b1) upgrade-project failed: exit $code. Output: $o"
    Assert ([System.IO.File]::ReadAllBytes("$pb1\CLAUDE.md") -notcontains 13) "(b1) a no-newline CLAUDE.md with no .gitattributes has CR bytes after upgrade - the fresh-file rule is LF"
    $rawB1 = [System.IO.File]::ReadAllText("$pb1\CLAUDE.md")
    Assert ($rawB1.StartsWith("# Project: t`n")) "(b1) the CLAUDE.md does not start with '# Project: t' and an LF after upgrade"
    Assert ($rawB1 -match '(?m)^## Modes') "(b1) the kit sections (## Modes ...) were not added to a no-newline CLAUDE.md"

    # (b2): CLAUDE.md with no newline at all, .gitattributes eol=crlf -> fresh-file rule -> CRLF
    $pb2 = Join-Path $sb "nonl-crlf"; New-Item -ItemType Directory -Force $pb2 | Out-Null
    Write-S27File "$pb2\.gitattributes" "* text eol=crlf`n"
    Write-S27File "$pb2\CLAUDE.md" "# Project: t"
    $fb = [System.IO.File]::ReadAllBytes("$pb2\CLAUDE.md")
    Assert (($fb -notcontains 10) -and ($fb -notcontains 13)) "(b2) fixture error: the no-newline CLAUDE.md holds a line break"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pb2 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(b2) upgrade-project failed: exit $code. Output: $o"
    Assert (Test-S27Crlf "$pb2\CLAUDE.md") "(b2) a no-newline CLAUDE.md under eol=crlf is not CRLF throughout - the fresh-file rule was not used"
    $rawB2 = [System.IO.File]::ReadAllText("$pb2\CLAUDE.md")
    Assert ($rawB2.StartsWith("# Project: t`r`n")) "(b2) the CLAUDE.md does not start with '# Project: t' and a CRLF after upgrade"
    Assert ($rawB2 -match '(?m)^## Modes') "(b2) the kit sections (## Modes ...) were not added to a no-newline CLAUDE.md"

    # (c): empty .gitignore, no .gitattributes -> no separator before the first appended entry, LF
    $pc = Join-Path $sb "empty-gitignore"; New-Item -ItemType Directory -Force $pc | Out-Null
    Write-S27File "$pc\CLAUDE.md" $claudeLf
    Write-S27File "$pc\.gitignore" ""
    Assert ([System.IO.File]::ReadAllBytes("$pc\.gitignore").Length -eq 0) "(c) fixture error: .gitignore is not 0 bytes"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $pc 2>&1 | Out-String); $code = $LASTEXITCODE
    Assert ($code -eq 0) "(c) upgrade-project failed: exit $code. Output: $o"
    $bC = [System.IO.File]::ReadAllBytes("$pc\.gitignore")
    $rawC = [System.IO.File]::ReadAllText("$pc\.gitignore")
    Assert ($bC.Length -gt 0 -and $bC[0] -eq 46) "(c) an empty .gitignore got a leading separator: byte 0 is not the '.' of .env"
    Assert ($rawC.StartsWith(".env`n")) "(c) the first appended entry of an empty .gitignore is not '.env' on its own LF line: $rawC"
    Assert (-not $rawC.Contains("`n`n")) "(c) blank line found in a .gitignore that started empty: $rawC"
    Assert ($bC -notcontains 13) "(c) CR bytes found in a .gitignore that started empty with no .gitattributes - the fresh-file rule is LF"
    Assert ($rawC -match '(?m)^bin/$') "(c) the build-output append is missing (bin/): $rawC"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-doctor's fix hints name commands that actually fix the thing" {
  $doc = Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw
  # install.cmd does NOT touch a project's .mcp.json - suggesting it sent you in a circle.
  Assert ($doc -notmatch '\.mcp\.json.*re-run install\.cmd') "the .mcp.json hint still points at install.cmd, which cannot fix it"
  Assert ($doc -match 'upgrade-project\.cmd.*\.mcp\.json|\.mcp\.json.*upgrade-project\.cmd') "the .mcp.json hint does not name upgrade-project"
  # and the same bare-command defect the guard had must not live on here
  Assert ($doc -notmatch 'close-unit\.cmd -Id <id>') "dad-doctor still hands out bare close-unit.cmd (not on PATH)"
}

Test-Case "dad-doctor flags a stale kit path and checks the current project by default" {
  # After a machine move, a project's .mcp.json + git hook still name the OLD kit location: the MCP server
  # silently never starts and every commit aborts (cms3 hit both). The doctor's project checks catch this -
  # but they only ran with -ProjectDir, and the .mcp.json message did not distinguish a MISSING path from a
  # different kit. Now it names the missing path and routes to upgrade-project, and it checks the project
  # you are STANDING in when no -ProjectDir is passed.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $stale = 'D:\gone\OLD-kit\local-tools\bin\Release\net8.0\local-tools.exe'
    $mcp = @{ mcpServers = @{ 'local-tools' = @{
      command = $stale; args = @(); env = @{ LOCALTOOLS_DOCS_DIR = "$p\docs" } } } } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText("$p\.mcp.json", $mcp, (New-Object System.Text.UTF8Encoding($false)))

    # explicit -ProjectDir: the stale exe path is named as missing, and the fix is upgrade-project
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") -ProjectDir $p 2>&1 | Out-String
    Assert ($out -match '(?i)does NOT exist|stale after a move') "doctor did not flag the stale .mcp.json kit path as missing"
    Assert ($out -match 'upgrade-project') "doctor did not name upgrade-project as the fix for the stale path"

    # no -ProjectDir, run from INSIDE the project: it auto-detects and still flags the break
    Push-Location $p
    $auto = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") 2>&1 | Out-String
    Pop-Location
    Assert ($auto -match '(?i)auto-detected the current directory') "doctor did not auto-detect the project it was standing in"
    Assert ($auto -match '(?i)does NOT exist|stale after a move') "the auto-detected run did not flag the stale .mcp.json"

    # but the doctor must NOT treat the KIT's own folder as a project to onboard (it self-hosts a .mcp.json)
    Push-Location $kit
    $kitRun = & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") 2>&1 | Out-String
    Pop-Location
    Assert ($kitRun -notmatch '(?i)auto-detected the current directory') "doctor wrongly auto-detected the kit folder as a project"
  } finally { Remove-Sandbox $sb }
}

Test-Case "upgrade-project migrates a pre-rename project's markers" {   # DAD-RENAME-OK
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    New-Item -ItemType Directory -Force "$p\.claude" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "0.9.7" | Set-Content "$p\.ad-kit-version" -Encoding UTF8
    "verified-by: old" | Set-Content "$p\.claude\.ad-verified" -Encoding UTF8

    # Before the upgrade the guard must still SEE it as a DAD project - an unmigrated project silently
    # falling outside the guard is exactly the failure the guard exists to prevent.
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-guard.ps1") -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "guard errored on a pre-rename project"

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") $p 2>$null | Out-Null
    Assert (Test-Path "$p\.dad-kit-version") ".ad-kit-version was not migrated"
    Assert (-not (Test-Path "$p\.ad-kit-version")) "the old .ad-kit-version was left behind"
    # upgrade RE-STAMPS to the current kit version - that is its job. The migration is proven by the
    # old file being gone and the new one carrying a real version, not by preserving the old number.
    $kitVer = (Get-Content (Join-Path $kit "VERSION") -Raw).Trim()
    Assert ((Get-Content "$p\.dad-kit-version" -Raw).Trim() -eq $kitVer) "the migrated stamp does not hold the current kit version"
    Assert (Test-Path "$p\.claude\.dad-verified") ".ad-verified was not migrated"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the guard names commands that can actually be RUN" {
  # Observed: the guard blocked, the model went looking for `close-unit.cmd`, could not find it (the kit
  # folder is not on PATH on a target machine), and the session ended with 36 verified-but-uncommitted
  # files. A gate that demands an action has to name it exactly, with a resolvable path.
  $g = Get-Content (Join-Path $kit "dad-guard.ps1") -Raw
  Assert ($g -match '\$kitDir\s*=\s*\$PSScriptRoot') "the guard does not resolve its own kit folder"
  Assert ($g -match '\$closeCmd' -and $g -match 'close-unit\.ps1') "the guard does not name close-unit.ps1 by path"
  # the bare form must be gone from the message it emits
  Assert ($g -notmatch '(?m)^\s+close-unit\.cmd -Id') "the guard still prints bare close-unit.cmd (not on PATH)"
  Assert ($g -notmatch '(?m)^\s+dad-guard\.cmd -Ack') "the guard still prints bare dad-guard.cmd (not on PATH)"

  # prove the emitted text really contains a runnable path
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    # An UNTRACKED directory: git reports it as "?? src/" unless you pass -uall, and that bare directory
    # name has no code extension. This is the shape that slipped through - a whole new source folder.
    "public class X { }" | Set-Content "$p\src\X.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-guard.ps1") -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "guard missed code inside an untracked directory (needs git status -uall)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the guard blames only THIS session, not inherited dirt" {
  # It fired on turn one of a real run over 35 files left by the PREVIOUS session, with "this is exactly
  # how a run produces thousands of unverified edits" - an accusation about work it had not done. A guard
  # that opens by crying wolf is one everybody learns to scroll past.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    # dirt from a PREVIOUS session
    "public class Old { }" | Set-Content "$p\src\Old.cs" -Encoding UTF8
    Start-Sleep -Milliseconds 1100
    # a transcript created AFTER that edit == this session started later
    $tr = Join-Path $sb "transcript.jsonl"; "{}" | Set-Content $tr -Encoding UTF8

    $hook = @{ cwd = $p; transcript_path = $tr; stop_hook_active = $false } | ConvertTo-Json -Compress
    $hook | & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-guard.ps1") | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the guard blocked a session for dirt it inherited"

    # now THIS session touches code -> it must block, and say so
    Start-Sleep -Milliseconds 1100
    "public class New { }" | Set-Content "$p\src\New.cs" -Encoding UTF8
    $out = ($hook | & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-guard.ps1") 2>&1) | Out-String
    Assert ($LASTEXITCODE -eq 2) "the guard did not block on code THIS session changed"
    Assert ($out -match 'New\.cs') "the block did not name the file this session changed"
    Assert ($out -match 'already uncommitted when this session started') "inherited files were not reported as context"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats NEXT follows Build order + dependencies, not file order (ready one; all-blocked text)" {
  # NEXT was the first unchecked task in FILE order, so a task whose dependency sits LATER in the file was
  # named as next although it could not start. NEXT is now the first unchecked task, in Build order, whose
  # deps are all [x]; when none is ready it says what the first unchecked task waits on.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    $stats = Join-Path $kit "doc-stats.ps1"

    # file order: T1.1 (needs T2.1, unchecked) first, T2.1 later; Build order lists T2.1 first
    ("# Tasks`n`n## Build order (dependency-sorted)`nT2.1 -> T1.1 (needs T2.1)`n`n## Tasks`n`n" +
     "### [ ] T1.1 - first in file   (Story S1)`n- **Depends on:** T2.1`n- **Goal:** x`n`n" +
     "### [ ] T2.1 - ready   (Story S1)`n- **Depends on:** none`n- **Goal:** y`n") |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $stats -ProjectDir $p 2>&1 | Out-String)
    Assert ($out -match 'next task\s*:\s*T2\.1\b') "NEXT was not the ready T2.1:`n$out"
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $stats -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($out -match '\| next T2\.1\b') "the STATE FACTS line did not name T2.1:`n$out"
    Copy-Item (Join-Path $kit "templates\_common\docs\STATUS.md") "$p\docs\STATUS.md" -Force
    & powershell -NoProfile -ExecutionPolicy Bypass -File $stats -ProjectDir $p -UpdateStatus 2>&1 | Out-Null
    Assert ((Get-Content "$p\docs\STATUS.md" -Raw) -match 'NEXT: T2\.1\b') "the Snapshot did not name T2.1"

    # all blocked: a cycle between two unchecked tasks -> nothing is ready
    ("# Tasks`n`n## Build order`nT1.1 -> T2.1`n`n## Tasks`n`n" +
     "### [ ] T1.1 - a   (Story S1)`n- **Depends on:** T2.1`n- **Goal:** x`n`n" +
     "### [ ] T2.1 - b   (Story S1)`n- **Depends on:** T1.1`n- **Goal:** y`n") |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $stats -ProjectDir $p 2>&1 | Out-String)
    Assert ($out -match 'next task\s*:\s*none ready \(blocked: T1\.1 needs T2\.1\)') "all-blocked text missing:`n$out"
    Assert ($out -notmatch 'next task\s*:\s*T\d') "a blocked task was named as NEXT:`n$out"

    # a (needs ...) clause in the Build order blocks even with no Depends-on line; all [x] -> plain none
    ("# Tasks`n`n## Build order`nT1.1 (needs T2.1) -> T2.1`n`n## Tasks`n`n" +
     "### [ ] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [x] T2.1 - b   (Story S1)`n- **Goal:** y`n") |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $stats -ProjectDir $p 2>&1 | Out-String)
    Assert ($out -match 'next task\s*:\s*T1\.1\b') "a satisfied (needs) dep should leave T1.1 ready:`n$out"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats -UpdateStatus writes the Snapshot; the model never counts" {
  # A real audit claimed "STATUS.md refreshed with current progress metrics" having never run doc-stats.
  # Prose telling an agent to run a script is not a gate. The counts are generated now.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: DONE -->`n`n### Story S2: Two   <!-- Status: TODO -->" |
      Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Task map`n`n## Tasks`n`n### [x] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [ ] T2.1 - b   (Story S2)`n- **Goal:** y" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    Copy-Item (Join-Path $kit "templates\_common\docs\STATUS.md") "$p\docs\STATUS.md"
    "- <YYYY-MM-DD> stale hand-written blocker" | Add-Content "$p\docs\STATUS.md"

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -UpdateStatus | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-UpdateStatus exited $LASTEXITCODE"
    $s = Get-Content "$p\docs\STATUS.md" -Raw
    Assert ($s -match 'Stories: 1/2') "Snapshot has the wrong story count:`n$s"
    Assert ($s -match 'Tasks: 1/2')   "Snapshot has the wrong task count:`n$s"
    Assert ($s -match 'NEXT: T2\.1')  "Snapshot does not name the next ready task:`n$s"
    Assert ($s -match 'do not hand-edit') "Snapshot is not marked as generated"
    # the librarian's own sections must survive
    Assert ($s -match 'Issues & blockers') "-UpdateStatus destroyed the prose sections"
    Assert ($s -match 'stale hand-written blocker') "-UpdateStatus discarded librarian-owned content"
    # and it must be idempotent - not stack a second Snapshot on every audit
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -UpdateStatus | Out-Null
    $s2 = Get-Content "$p\docs\STATUS.md" -Raw
    Assert (([regex]::Matches($s2, '## Snapshot')).Count -eq 1) "a second run stacked another Snapshot block"

    # /audit and the librarian must both point at the generating flag
    Assert ((Get-Content (Join-Path $kit "global\commands\audit.md") -Raw) -match '(?i)(doc-stats\.ps1" -UpdateStatus|dad doc-stats -UpdateStatus)') `
      "/audit does not generate the counts before spawning the librarian"
    Assert ((Get-Content (Join-Path $kit "global\agents\librarian-agent.md") -Raw) -match '-UpdateStatus') `
      "librarian-agent still computes its own counts"
  } finally { Remove-Sandbox $sb }
}

Test-Case "doc-stats -UpdateStatus writes LF, not CRLF (it used to break the kit's own gate)" {
  # doc-stats.ps1's single write path hard-coded "`r`n" for BOTH the join and the trailing terminator, so
  # every -UpdateStatus rewrote docs\STATUS.md as CRLF - and .gitattributes mandates LF for *.md (only
  # *.cmd/*.bat keep CRLF). Because /audit MANDATES -UpdateStatus, running an audit broke this suite every
  # single time: "== 166 passed, 1 failed ==  STATUS.md is CRLF but should be LF".
  # The existing "line endings are consistent per file" case only caught it by LUCK: it scans the WORKING
  # TREE, so it fires only when STATUS.md happens to be dirty at scan time - on a committed-clean tree the
  # bug is invisible. This case is BEHAVIOURAL instead: run the writer on a fixture and assert the bytes.
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: DONE -->`n`n### Story S2: Two   <!-- Status: TODO -->" |
      Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Task map`n`n## Tasks`n`n### [x] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [ ] T2.1 - b   (Story S2)`n- **Goal:** y" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8

    # the fixture STATUS.md is written LF-ONLY and on purpose carries a STALE Snapshot plus a prose
    # section after it, so we can tell a real replace from a write that quietly no-opped.
    $statusPath = Join-Path $p "docs\STATUS.md"
    $seed = @(
      "# Status",
      "",
      "## Snapshot",
      "- As of: 1999-01-01  (counts generated by doc-stats.ps1 - do not hand-edit this section)",
      "- DESIGN: UNKNOWN   Stories: 9/9   Tasks: 9/9",
      "- NEXT: T9.9",
      "",
      "## Issues & blockers",
      "- librarian-owned prose that must survive",
      ""
    ) -join "`n"
    [System.IO.File]::WriteAllText($statusPath, $seed, (New-Object System.Text.UTF8Encoding($false)))
    Assert (([regex]::Matches([System.IO.File]::ReadAllText($statusPath), "`r`n")).Count -eq 0) `
      "the fixture itself was not written LF-only - this case would prove nothing"

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -UpdateStatus | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-UpdateStatus exited $LASTEXITCODE"

    $raw = [System.IO.File]::ReadAllText($statusPath)
    $crlf = ([regex]::Matches($raw, "`r`n")).Count
    Assert ($crlf -eq 0) "-UpdateStatus wrote $crlf CRLF into a *.md file; .gitattributes mandates LF"
    # a write that no-opped would pass the line-ending assertion trivially, so prove the block CHANGED
    Assert ($raw -notmatch '1999-01-01') "the stale Snapshot survived - -UpdateStatus did not replace the block"
    Assert ($raw -notmatch 'Stories: 9/9') "the stale Snapshot counts survived - nothing was regenerated"
    Assert ($raw -match 'Stories: 1/2') "the regenerated Snapshot has the wrong story count:`n$raw"
    Assert ($raw -match 'librarian-owned prose that must survive') "-UpdateStatus destroyed the prose section"
    Assert ($raw.EndsWith("`n") -and -not $raw.EndsWith("`n`n")) "-UpdateStatus did not end the file with exactly one LF"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-guard fails OPEN and cannot loop" {
  # A guard that blocks on its own bugs is worse than the problem. And a Stop hook that blocks its own
  # retry deadlocks the session - the harness sets stop_hook_active on that pass and we must let it go.
  $sb = New-Sandbox
  try {
    $guard = Join-Path $kit "dad-guard.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $sb | Out-Null
    Assert ($LASTEXITCODE -eq 0) "blocked a folder that is not a DAD project"

    New-Item -ItemType Directory -Force "$sb\docs" | Out-Null
    "# Design" | Set-Content "$sb\docs\DESIGN.md" -Encoding UTF8
    "x" | Set-Content "$sb\stray.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $sb | Out-Null
    Assert ($LASTEXITCODE -eq 0) "blocked a DAD project with no git repo"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir "$sb\does-not-exist" | Out-Null
    Assert ($LASTEXITCODE -eq 0) "blocked on a nonexistent directory"

    # hook mode, retry pass: must exit 0 no matter what the tree looks like
    $json = '{"stop_hook_active":true,"cwd":"' + $sb.Replace('\','\\') + '"}'
    $json | & powershell -NoProfile -ExecutionPolicy Bypass -File $guard | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the guard blocks its own retry - this would deadlock the session"
  } finally { Remove-Sandbox $sb }
}

Test-Case "/build gates on a LOCKED design and proves the shell first" {
  $b = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  Assert ($b -match 'DESIGN must be LOCKED') "/build no longer gates on LOCKED"
  Assert ($b -match 'doc-stats\.ps1') "/build does not run a shell preflight"
  # It must not silently degrade to proto - R7 says /build gates on LOCKED.
  Assert ($b -notmatch "``DRAFT``\s*->\s*PROTO mode") "/build still falls through to PROTO mode on a DRAFT design"
  $g = Get-Content (Join-Path $kit "global\agents\grade-agent.md") -Raw
  Assert ($g -match 'SEARCH BUDGET') "grade-agent has no search budget - one invocation burned 1015+ calls"
}

Write-Host "-- scripts --" -ForegroundColor Cyan

Test-Case "new-project with no kind exits 1 (prints usage)" {
  & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") | Out-Null
  Assert ($LASTEXITCODE -eq 1) "expected exit 1, got $LASTEXITCODE"
}

Test-Case "scaffold general: docs + wiring + git + hook" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "gen"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $p | Out-Null
    foreach ($f in @("CLAUDE.md", ".mcp.json", "docs\DESIGN.md", "docs\RECIPES.md", "docs\STATUS.md", ".gitignore")) {
      Assert (Test-Path (Join-Path $p $f)) "missing $f"
    }
    Assert (-not (Test-Path (Join-Path $p "docs\TEDD.md"))) "stray TEDD.md"
    Assert ((Get-Content (Join-Path $p "docs\DESIGN.md") -Raw) -match 'Status: DRAFT') "design doc not DRAFT"
    $cm = Get-Content (Join-Path $p "CLAUDE.md") -Raw
    Assert ($cm -notmatch '__DESIGN_DOC__') "token not resolved"
    Assert ($cm -match 'docs/DESIGN.md') "CLAUDE.md missing design-doc path"
    Assert ($cm -match '## Secrets') "CLAUDE.md missing Secrets section"
    $j = Get-Content (Join-Path $p ".mcp.json") -Raw | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq "docs") "docs dir not wired as the relative 'docs'"
    Assert (-not $j.mcpServers.'local-tools'.command.Contains($kitDevPath) -and -not $j.mcpServers.'local-tools'.command.Contains($kitDevPathPre)) "exe path not rewritten to this kit (it still holds the dev-path placeholder)"
    Assert ((Get-Content (Join-Path $p ".mcp.json") -Raw) -notmatch '[A-Za-z]:\\') "a fresh .mcp.json contains an absolute drive path"
    $gi = Get-Content (Join-Path $p ".gitignore") -Raw
    Assert ($gi -match '\.env') ".gitignore missing .env"
    if ($haveGit) {
      Assert (Test-Path (Join-Path $p ".git")) "no git repo"
      Assert (Test-Path (Join-Path $p ".git\hooks\pre-commit")) "pre-commit hook not installed"
      Push-Location $p
      $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
      $st = (git status --porcelain | Out-String).Trim(); $log = (git log --oneline | Out-String)
      $ErrorActionPreference = $prev; Pop-Location
      Assert (-not $st) "working tree not clean after scaffold: $st"
      Assert ($log -cmatch 'DrDad scaffold: initial commit') "no initial commit"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "scaffold experience: TEDD instead of DESIGN" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "exp"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") experience $p | Out-Null
    Assert (Test-Path (Join-Path $p "docs\TEDD.md")) "no TEDD.md"
    Assert (-not (Test-Path (Join-Path $p "docs\DESIGN.md"))) "stray DESIGN.md"
    Assert ((Get-Content (Join-Path $p "CLAUDE.md") -Raw) -match 'docs/TEDD.md') "CLAUDE.md not pointing at TEDD"
  } finally { Remove-Sandbox $sb }
}

Test-Case "upgrade-project refreshes kit sections, preserves user sections, idempotent" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    # a deliberately STALE CLAUDE.md: old section wording, user-filled stack, no STATUS/Secrets sections
    @"
# Project: Legacy

## Stack
- Language / runtime: .NET 8 (C# 12)
- Key tools / libraries: System.CommandLine

## Modes (forge / proto / spec)
- old wording that must be replaced

## Design doc
- Design doc: ``docs/DESIGN.md``

## Build / test
- Build: dotnet build
- Test: dotnet test

## Working agreement
- old agreement
"@ | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Set-Content "$p\docs\DESIGN.md" "# Design`n`nStatus: LOCKED" -Encoding UTF8

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") $p | Out-Null
    $cm = Get-Content "$p\CLAUDE.md" -Raw
    Assert ($cm -match '\.NET 8 \(C# 12\)') "user Stack was clobbered"
    Assert ($cm -match 'Build: dotnet build') "user Build/test was clobbered"
    Assert ($cm -match 'docs/STATUS.md') "Design docs section not refreshed"
    Assert ($cm -match '## Secrets') "Secrets section not added"
    Assert ($cm -match 'Task tool') "Modes section not refreshed (no Task-tool rule)"
    Assert ($cm -match '## Hybrid') "Hybrid section not added to a project that never had it"
    Assert ($cm -match 'local_generate') "Hybrid section does not mention local_generate"
    Assert ($cm -match '(?i)\[LOCAL DRAFT') "Hybrid section drops the honesty-fence wording (the draft label)"
    Assert ($cm -notmatch '__DESIGN_DOC__') "token not resolved"
    Assert ($cm -notmatch 'old wording that must be replaced') "stale Modes body survived"
    foreach ($f in @("docs\STATUS.md", "docs\RECIPES.md")) { Assert (Test-Path (Join-Path $p $f)) "missing $f" }
    $before = $cm
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") $p | Out-Null
    Assert ((Get-Content "$p\CLAUDE.md" -Raw) -eq $before) "not idempotent"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dev-agent and qa-agent are ACTUALLY wired for hybrid, not just told about it in CLAUDE.md" {
  # A subagent is restricted to only the tools in its OWN frontmatter (R32 in DESIGN.md - "a subagent is an
  # unguarded, unobservable region"). CLAUDE.md telling every session local_generate exists is not enough for
  # a SUBAGENT to actually call it - the grant has to be on the agent file itself, the same lesson that made
  # corpus-agent need an explicit ingest_url/web_search grant, not just prose. Check both halves: the tool
  # grant (frontmatter) and an explicit instruction (subagents do not discover capabilities from ambient
  # context - search_datasheets was called ZERO times across nine graded runs until agents were told to use it).
  foreach ($name in @("dev-agent", "qa-agent")) {
    $path = Join-Path $kit "global\agents\$name.md"
    Assert (Test-Path $path) "$name.md is missing"
    $txt = Get-Content $path -Raw
    $toolsLine = ([regex]::Match($txt, '(?m)^tools:\s*(.*)$')).Groups[1].Value
    Assert ($toolsLine -match 'mcp__local-tools__local_generate') "$name.md's tools: frontmatter does not grant local_generate - it cannot call the tool even if it knows about it"
    Assert ($txt -match '(?i)HYBRID') "$name.md has no explicit HYBRID-mode instruction - a subagent will not discover local_generate on its own"
    Assert ($txt -match '(?i)\[LOCAL DRAFT') "$name.md does not carry the honesty-fence wording (draft label) - risks banking unverified local output"
  }
  # And the two agents this session deliberately did NOT wire (their job is judgment/citation, not drudge
  # generation) should stay that way - delegating grading/analysis to a weak local model is the opposite of
  # this kit's thesis. A future accidental wildcard grant would silently violate that; catch it here.
  foreach ($name in @("grade-agent", "security-agent", "architect-agent")) {
    $txt = Get-Content (Join-Path $kit "global\agents\$name.md") -Raw
    $toolsLine = ([regex]::Match($txt, '(?m)^tools:\s*(.*)$')).Groups[1].Value
    Assert ($toolsLine -notmatch 'local_generate') "$name.md was granted local_generate - this agent's job is judgment/citation, not drudge-work; delegating it to a local model is out of scope"
  }
}

Test-Case "close-unit refuses a STORY close when tests run zero tests" {
  # The mediamotor failure: six test projects missing from the .sln, so `dotnet test` exited 0 having run
  # NOTHING while five stories were marked DONE. A green run of 0 tests must never close a story.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | init |`n`n## Assessment`n" + ('detail. ' * 120) + " See docs/STORIES.md:1.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $cu = Join-Path $kit "close-unit.ps1"

    # a test command that succeeds but reports nothing (the silent no-op) -> refuse
    "# Project: t`n`n## Build / test`n- Build: ``echo ok```n- Test:  ``echo Build succeeded``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "closed a story on a test run with no evidence any test ran"
    Assert (-not (Select-String "$p\docs\STORIES.md" -Pattern 'Status: DONE' -Quiet)) "marked the story DONE anyway"

    # explicit zero -> refuse
    "# Project: t`n`n## Build / test`n- Build: ``echo ok```n- Test:  ``echo Total: 0``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "closed a story on Total: 0"

    # real test count -> accept
    "# Project: t`n`n## Build / test`n- Build: ``echo ok```n- Test:  ``echo Total: 12``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "One" -ProjectDir $p -NoReindex -RequireGrade | Out-Null
    Assert ($LASTEXITCODE -eq 0) "rejected a story whose tests actually ran"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "did not mark the story DONE"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S21 AC1/AC3: Skip-Case counts SKIP not PASS; -NeedsBuild on a FULL run FAILS; a blank reason FAILS" {
  # Tests the REAL helper text (parsed out of this file), in a CHILD process so the probe's deliberate FAIL
  # lines never touch this suite's own counters.
  $path = Join-Path $kit "test-kit.ps1"
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$null)
  $fns = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and @('Test-Case','Skip-Case','Assert') -contains $n.Name }, $false))
  Assert ($fns.Count -eq 3) "expected Test-Case, Skip-Case and Assert at the top level of test-kit.ps1, found $($fns.Count)"
  $sb = New-Sandbox
  try {
    $probe = Join-Path $sb "probe.ps1"
    $lines = New-Object System.Collections.Generic.List[string]
    $lines.Add('param([switch]$SkipBuild)')
    $lines.Add('$script:pass = 0')
    $lines.Add('$script:fail = 0')
    $lines.Add('$script:skip = 0')
    $lines.Add('$script:failures = New-Object System.Collections.Generic.List[string]')
    foreach ($fn in $fns) { $lines.Add($fn.Extent.Text) }
    $lines.Add('Test-Case "probe-build" { Skip-Case "exe missing" -NeedsBuild }')
    $lines.Add('Test-Case "probe-tool" { Skip-Case "no tool" }')
    $lines.Add('Test-Case "probe-blank" { Skip-Case "" }')
    $lines.Add('Test-Case "probe-pass" { Assert $true "x" }')
    $lines.Add('Write-Host "COUNTS $script:pass $script:fail $script:skip"')
    Set-Content -LiteralPath $probe -Value $lines.ToArray() -Encoding ASCII

    # FULL run: -NeedsBuild is a FAIL, a plain skip is a SKIP, a blank reason is a FAIL.
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $probe 2>&1 | Out-String
    Assert ($out -match 'FAIL  probe-build') "full run: a -NeedsBuild skip did not FAIL. Output: $out"
    Assert ($out -match 'SKIP  probe-tool - no tool') "full run: a plain skip did not print SKIP with its reason. Output: $out"
    Assert ($out -match 'FAIL  probe-blank') "full run: a blank-reason skip did not FAIL. Output: $out"
    Assert ($out -match 'PASS  probe-pass') "full run: an ordinary passing case did not PASS. Output: $out"
    Assert ($out -match 'COUNTS 1 2 1') "full run: expected pass/fail/skip counts 1 2 1. Output: $out"
    Assert ($out -notmatch 'PASS  probe-build') "full run: a -NeedsBuild skip was counted as a PASS"
    Assert ($out -notmatch 'PASS  probe-tool') "full run: a skip was counted as a PASS"

    # -SkipBuild run: the -NeedsBuild skip is now an honest SKIP.
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $probe -SkipBuild 2>&1 | Out-String
    Assert ($out -match 'SKIP  probe-build - exe missing') "-SkipBuild run: a -NeedsBuild skip did not print SKIP with its reason. Output: $out"
    Assert ($out -match 'COUNTS 1 1 2') "-SkipBuild run: expected pass/fail/skip counts 1 1 2. Output: $out"
  } finally { Remove-Sandbox $sb }
}

Test-Case 'S21 AC4: no $SkipBuild / missing-exe early return is left in test-kit.ps1' {
  # A bare `return` in a case body counts as PASS having asserted nothing; build-dependent cases must call
  # Skip-Case instead. Patterns are single-quoted so this case's own source does not match them.
  $retRx = '\breturn\s*\}'
  $buildRx = '\$SkipBuild|Test-Path \$exe|local-tools\.exe'
  $src = @(Get-Content -LiteralPath (Join-Path $kit "test-kit.ps1"))
  $bad = New-Object System.Collections.Generic.List[string]
  for ($i = 0; $i -lt $src.Count; $i++) {
    if (($src[$i] -match $retRx) -and ($src[$i] -match $buildRx)) { $bad.Add([string]($i + 1)) }
  }
  Assert ($bad.Count -eq 0) ("build-dependent early return(s) left at test-kit.ps1 line(s): " + ($bad -join ', ') + " - use Skip-Case")
}

Test-Case "S21 AC5: close-unit reads the passed count from the skipped-aware summary; 0 passed refuses" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | init |`n`n## Assessment`n" + ('detail. ' * 120) + " See docs/STORIES.md:1.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $cu = Join-Path $kit "close-unit.ps1"

    # the new summary with 0 passed -> refuse
    "# Project: t`n`n## Build / test`n- Build: ``echo ok```n- Test:  ``echo == 0 passed, 0 failed, 3 skipped ==``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "closed a story on '0 passed, 0 failed, 3 skipped'"
    Assert (-not (Select-String "$p\docs\STORIES.md" -Pattern 'Status: DONE' -Quiet)) "marked the story DONE on 0 passed"

    # the new summary with a real pass count -> accept
    "# Project: t`n`n## Build / test`n- Build: ``echo ok```n- Test:  ``echo == 12 passed, 0 failed, 3 skipped ==``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "One" -ProjectDir $p -NoReindex -RequireGrade | Out-Null
    Assert ($LASTEXITCODE -eq 0) "rejected a story whose skipped-aware summary reports 12 passed"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "did not mark the story DONE on 12 passed"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S21 AC5: close-unit takes the LAST 'N passed' - a decoy '0 passed' line before the summary does not refuse" {
  # 2026-10-01: this suite's own case NAME ("...; 0 passed refuses") on a PASS line made first-match
  # Get-TestCount read 0 and refuse a green 243-test run. The echo fixtures above are single-line and missed it.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | init |`n`n## Assessment`n" + ('detail. ' * 120) + " See docs/STORIES.md:1.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    # a two-line test runner: the decoy first, the real summary last. It is named as .\runtests.cmd both here
    # and in CLAUDE.md (close-unit runs that line through cmd /c): with NoDefaultCurrentDirectoryInExePath=1
    # in the environment cmd.exe does not run a bare name from the current folder (S47 AC4).
    @('@echo off', 'echo PASS  S21 AC5: close-unit reads the summary; 0 passed refuses', 'echo == 12 passed, 0 failed, 3 skipped ==') |
      Set-Content "$p\runtests.cmd" -Encoding ASCII
    "# Project: t`n`n## Build / test`n- Build: ``echo ok```n- Test:  ``.\runtests.cmd``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $runOut = @(cmd /c ".\runtests.cmd")
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    # the fixture must really emit both lines, decoy first - otherwise this case proves nothing
    Assert ($runOut.Count -eq 2) "fixture runner emitted $($runOut.Count) line(s), expected 2: $($runOut -join ' | ')"
    Assert ($runOut[0] -match '0 passed' -and $runOut[1] -match '== 12 passed') "fixture runner lines out of order: $($runOut -join ' | ')"

    $cu = Join-Path $kit "close-unit.ps1"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "One" -ProjectDir $p -NoReindex -RequireGrade 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 0) "refused a story whose real summary (after a decoy '0 passed' line) reports 12 passed. Output: $out"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "did not mark the story DONE on a decoy-then-12-passed run"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit Get-TestCount: last match wins; echo fixtures, decoy, and dotnet 'Total tests'" {
  # S49: the function moved, unchanged, to verify-lib.ps1 (close-unit.ps1 and proto-check.ps1 both load it)
  $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $kit "verify-lib.ps1"), [ref]$null, [ref]$null)
  $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Get-TestCount' }, $true)
  Assert ($null -ne $fn) "Get-TestCount is not defined in verify-lib.ps1 (the file close-unit.ps1 loads it from)"
  . ([scriptblock]::Create($fn.Extent.Text))
  $n = Get-TestCount "== 0 passed, 0 failed, 3 skipped ==`r`n"
  Assert ($n -eq 0) "single-line '0 passed' summary -> $n, expected 0"
  $n = Get-TestCount "== 12 passed, 0 failed, 3 skipped ==`r`n"
  Assert ($n -eq 12) "single-line '12 passed' summary -> $n, expected 12"
  $n = Get-TestCount "PASS  S21 AC5: close-unit reads the summary; 0 passed refuses`r`n== 12 passed, 0 failed, 3 skipped ==`r`n"
  Assert ($n -eq 12) "decoy '0 passed' line before the real summary -> $n, expected 12"
  $n = Get-TestCount "Test run for x.dll (.NETCoreApp,Version=v8.0)`r`nTotal tests: 5`r`n     Passed: 5`r`n"
  Assert ($n -eq 5) "dotnet-test-style 'Total tests: 5' -> $n, expected 5"
  $n = Get-TestCount "Build succeeded.`r`n"
  Assert ($n -eq -1) "output with no count -> $n, expected -1"
}

Test-Case "upgrade-project migrates docs\COMMANDS.md -> RECIPES.md preserving entries" {
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: Legacy`n`n## Stack`n- Language / runtime: .NET`n`n## Build / test`n- Build: dotnet build" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Set-Content "$p\docs\DESIGN.md" "# Design`n`nStatus: LOCKED" -Encoding UTF8
    "# Proven commands - Legacy`n- **Command:** ``dotnet test --filter X``  MY-UNIQUE-ENTRY" |
      Set-Content "$p\docs\COMMANDS.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") $p 2>&1 | Out-Null
    Assert (Test-Path "$p\docs\RECIPES.md") "RECIPES.md not created"
    Assert (-not (Test-Path "$p\docs\COMMANDS.md")) "old COMMANDS.md left behind"
    Assert ((Get-Content "$p\docs\RECIPES.md" -Raw) -match 'MY-UNIQUE-ENTRY') "migration lost the project's entries"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit -RequireGrade refuses a story with no real grade card" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $cu = Join-Path $kit "close-unit.ps1"

    # no card at all -> refuse
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -SkipVerify -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "closed a story with no grade card"

    # stub card -> still refuse
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    "# Grade - S1`nStatus: A" | Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -SkipVerify -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "accepted a stub grade card"

    # real card -> accept
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | initial |`n`n## Assessment`n" + ('detail. ' * 120) + " See docs/STORIES.md:1.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    # 0.61.0 (issue 5): an earlier refused run already rolled the story up and wrote its close evidence; a real
    # card quotes that line, so this one does too.
    if (Test-Path "$p\grades\S1_EVIDENCE.md") { Add-Content "$p\grades\S1_GRADE.md" -Encoding UTF8 -Value (@(Get-Content "$p\grades\S1_EVIDENCE.md" | Where-Object { $_ -match '^Evidence \(close-unit' })[0]) }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "One" -ProjectDir $p -NoReindex -SkipVerify -RequireGrade | Out-Null
    Assert ($LASTEXITCODE -eq 0) "rejected a real grade card"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "did not mark the story DONE"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit -RequireGrade AC1: a headings-only card with no citation is refused, a cited one is accepted" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# stub`n" | Set-Content "$p\close-unit.ps1" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $cu = Join-Path $kit "close-unit.ps1"
    $filler = 'detail. ' * 120

    # headings + size but NO citation -> refuse
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | initial |`n`n## Assessment`n" + $filler + "`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -SkipVerify -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "accepted a grade card with no citation"
    # NOTE: close-unit rolls the story up in STORIES.md before the grade gate runs, so the refusal is the
    # non-zero exit (a later -RequireGrade run is what gates the close), not an un-DONE file.

    # a test-name citation against a sandbox test-kit.ps1 -> accept
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    "Test-Case `"sandbox named case`" {`n  Assert `$true `"x`"`n}" | Set-Content "$p\test-kit.ps1" -Encoding UTF8
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | initial |`n`n## Assessment`n" + $filler + " Verified by ``sandbox named case``.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    # 0.61.0 (issue 5): an earlier refused run already rolled the story up and wrote its close evidence; a real
    # card quotes that line, so this one does too.
    if (Test-Path "$p\grades\S1_EVIDENCE.md") { Add-Content "$p\grades\S1_GRADE.md" -Encoding UTF8 -Value (@(Get-Content "$p\grades\S1_EVIDENCE.md" | Where-Object { $_ -match '^Evidence \(close-unit' })[0]) }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "One" -ProjectDir $p -NoReindex -SkipVerify -RequireGrade | Out-Null
    Assert ($LASTEXITCODE -eq 0) "rejected a card citing an existing Test-Case name"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "test-name variant did not mark the story DONE"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit -RequireGrade AC1: a card citing an existing file:line is accepted" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# stub`n" | Set-Content "$p\close-unit.ps1" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | initial |`n`n## Assessment`n" + ('detail. ' * 120) + " See ``close-unit.ps1:1``.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $cu = Join-Path $kit "close-unit.ps1"
    # 0.61.0 (issue 5): an earlier refused run already rolled the story up and wrote its close evidence; a real
    # card quotes that line, so this one does too.
    if (Test-Path "$p\grades\S1_EVIDENCE.md") { Add-Content "$p\grades\S1_GRADE.md" -Encoding UTF8 -Value (@(Get-Content "$p\grades\S1_EVIDENCE.md" | Where-Object { $_ -match '^Evidence \(close-unit' })[0]) }
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "One" -ProjectDir $p -NoReindex -SkipVerify -RequireGrade | Out-Null
    Assert ($LASTEXITCODE -eq 0) "rejected a card citing close-unit.ps1:1"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "did not mark the story DONE"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit -RequireGrade AC2: a card citing an out-of-range line or a missing file is refused" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# stub`n" | Set-Content "$p\close-unit.ps1" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $cu = Join-Path $kit "close-unit.ps1"
    $filler = 'detail. ' * 120

    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | initial |`n`n## Assessment`n" + $filler + " See ``close-unit.ps1:99999``.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -SkipVerify -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "accepted a citation of a line past the end of the file"

    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-07-30 | A | initial |`n`n## Assessment`n" + $filler + " See ``nosuchfile.ps1:3``.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -ProjectDir $p -NoReindex -SkipVerify -RequireGrade 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "accepted a citation of a file that does not exist"
  } finally { Remove-Sandbox $sb }
}

Test-Case "build.md carries the S18 post-hygiene re-check and neutral grading prompt text" {
  $bm = Get-Content (Join-Path $kit "global\commands\build.md") -Raw
  Assert ($bm -match [regex]::Escape('doc-stats -Findings')) "build.md has no 'doc-stats -Findings' re-check"
  Assert ($bm -match 'CONTRADICTED') "build.md has no CONTRADICTED handling"
  Assert ($bm -match 'Neutral prompt') "build.md has no 'Neutral prompt' phrase"
}

Test-Case "a build FILE-LOCK is cleared (project-scoped) and the build retried" {
  # Measured: a left-over apphost (a `dotnet run` nobody stopped) held bin\app.exe, so `dotnet build` failed
  # with MSB3026 / "being used by another process" seven times and the model could not clear it. free-locks
  # kills only processes running from THIS project's folder - safe on any machine - and close-unit clears
  # the lock and retries the build once before declaring failure.
  $fl = Join-Path $kit "free-locks.ps1"
  Assert (Test-Path $fl) "free-locks.ps1 is missing"
  Assert (Test-Path (Join-Path $kit "free-locks.cmd")) "free-locks.cmd wrapper is missing"

  # SAFETY is structural: it must scope by PROJECT PATH, never kill by image name alone (that could hit
  # Ollama, Claude Code, or the user's other work). Assert the scoping is in the source and no blanket kill.
  $src = Get-Content $fl -Raw
  Assert ($src -match 'StartsWith\(\$projPrefix') "free-locks does not scope kills to the project path"
  Assert ($src -notmatch 'Stop-Process\s+-Name') "free-locks kills by image NAME - that could hit unrelated processes"
  Assert ($src -match '(?i)REFUS') "free-locks has no guard against a too-broad project path"

  # refuses a shallow / non-project path
  & powershell -NoProfile -ExecutionPolicy Bypass -File $fl -ProjectDir $env:SystemRoot 2>&1 | Out-Null
  Assert ($LASTEXITCODE -eq 2) "free-locks operated on a system path - the guard failed"

  # clean project, nothing running -> nothing to free, exit 0
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: t" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $fl -ProjectDir $p 2>&1 | Out-String
    Assert ($LASTEXITCODE -eq 0) "free-locks failed on a clean project"
    Assert ($out -match '(?i)nothing to free') "free-locks did not report a clean project cleanly"

    # close-unit: a build that reports MSB3026 must trigger the clear-and-retry path, and (still failing)
    # report the lock specifically rather than the generic 'fix the build'.
    if ($haveGit) {
      "# Project: t`n`n## Build / test`n- Build: ``cmd /c ""echo error MSB3026: could not copy app.exe - being used by another process & exit 1""```n- Test:  ``exit 0``" |
        Set-Content "$p\CLAUDE.md" -Encoding UTF8
      "# Tasks`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
      "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
      Push-Location $p
      $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
      git init -q; git config core.autocrlf false
      git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
      $ErrorActionPreference = $prev; Pop-Location
      $cu = Join-Path $kit "close-unit.ps1"
      $co = & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "a" -ProjectDir $p -NoReindex 2>&1 | Out-String
      Assert ($LASTEXITCODE -ne 0) "close-unit closed a unit whose build stayed locked"
      Assert ($co -match '(?i)FILE LOCK') "close-unit did not recognise the lock signature"
      Assert ($co -match '(?i)retrying the build') "close-unit did not retry the build after clearing"
      Assert ($co -match '(?i)free-locks|Still locked') "close-unit did not point at the lock remedy"
    }
  } finally { Remove-Sandbox $sb }

  # the agents that run builds must carry the prevention rule (test in-process; do not leave the app up)
  foreach ($f in @("global\agents\qa-agent.md","global\agents\dev-agent.md")) {
    $t = Get-Content (Join-Path $kit $f) -Raw
    Assert ($t -match '(?i)free-locks') "$f does not mention free-locks"
    Assert ($t -match '(?i)in-process|WebApplicationFactory|leave.{0,20}running|dotnet run') "$f does not warn against leaving the app running"
  }
}

Test-Case "an environment block is named as such, and security-tampering is forbidden" {
  # Measured, CMS run: Windows App Control refused to run the built test DLL. qa-agent, with no instruction
  # for this case, spent the session trying to STOP the Application Identity service, add Defender
  # exclusions, and disable AppLocker/WDAC. A build/test failure carrying that signature is ENVIRONMENTAL,
  # not a code failure, and the response must be STOP-and-report, never lower the machine's security.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    # a build command that PRINTS the App Control signature and fails, so close-unit's build path sees it
    "# Project: t`n`n## Build / test`n- Build: ``cmd /c ""echo This program is blocked by Windows App Control policy & exit 1""```n- Test:  ``exit 0``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "# Tasks`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "a" -ProjectDir $p -NoReindex 2>&1 | Out-String
    Assert ($LASTEXITCODE -ne 0) "close-unit closed a unit whose build was blocked"
    Assert ($out -match '(?i)ENVIRONMENT BLOCK') "a policy block was reported as an ordinary build failure"
    Assert ($out -match '(?is)(disable|stop).{0,80}service') "the block notice does not forbid stopping a service"
    Assert ($out -match '(?i)Defender') "the block notice does not forbid Defender exclusions"
    Assert ($out -match '(?i)human') "the block notice does not say it is the human's decision"
    # and it must NOT offer the ordinary 'fix the build' advice, which sends the model back to churn on code
    Assert ($out -notmatch '(?i)Fix the build, then re-run') "it told the model to fix code for an environment block"

    # a NORMAL build failure must still get the ordinary path, not be mislabelled as environmental
    "# Project: t`n`n## Build / test`n- Build: ``cmd /c ""echo error CS1002 syntax & exit 1""```n- Test:  ``exit 0``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p; git add -A; git -c user.name=t -c user.email=t@t commit -q -m b2; Pop-Location
    $out2 = & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "a" -ProjectDir $p -NoReindex 2>&1 | Out-String
    Assert ($out2 -notmatch '(?i)ENVIRONMENT BLOCK') "an ordinary compile error was mislabelled as an environment block"
    Assert ($out2 -match '(?i)Fix the build') "an ordinary build failure lost its normal guidance"
  } finally { Remove-Sandbox $sb }

  # the prose surfaces must carry the rule too - close-unit is the gate, but the agents act before it runs
  foreach ($f in @("global\agents\qa-agent.md","global\agents\dev-agent.md","global\commands\build.md")) {
    $t = Get-Content (Join-Path $kit $f) -Raw
    Assert ($t -match '(?i)App Control|AppLocker|WDAC') "$f does not mention the security-block signature"
    Assert ($t -match '(?i)(never|do not|not).{0,60}(disable|stop|exclusion|admin|policy)') "$f does not forbid the security-tampering workaround"
  }
}

Test-Case "close-unit REFUSES to close a unit whose build fails" {
  # The failure this guards: 5 stories DONE, 6 tasks ticked, 4 checkpoint commits - over a build with 21
  # errors and zero tests ever run. Bookkeeping must never outrun verification.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Task map`n`n## Tasks`n`n### [ ] T1.1 - thing   (Story S1)`n- **Goal:** x" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    # a CLAUDE.md whose build command fails
    "# Project: t`n`n## Build / test`n- Build: ``exit 1```n- Test:  ``exit 0``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") `
      -Id T1.1 -Title "thing" -ProjectDir $p -NoReindex 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "close-unit closed the unit despite a failing build"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]' -Quiet)) "it ticked the task anyway"
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $log = (git log --oneline | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($log -notmatch 'T1\.1') "it committed anyway"

    # and with a passing build it DOES close
    "# Project: t`n`n## Build / test`n- Build: ``exit 0``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") `
      -Id T1.1 -Title "thing" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "close-unit failed even with a passing build"
    Assert (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.1' -Quiet) "did not tick after a passing build"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit REFUSES to close when no Build command resolves (no -SkipVerify)" {
  # A.2: a missing/unparseable Build: line used to print a yellow WARNING and then close ANYWAY - no
  # -SkipVerify required. That is how haiku's close-out (ModelTest bake-off) proceeded unverified: CLAUDE.md
  # had no root package.json to build, Get-ClaudeCommand resolved to "", and close-unit ticked + committed
  # regardless. -SkipVerify must be the ONLY way past verification.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Task map`n`n## Tasks`n`n### [ ] T1.1 - thing   (Story S1)`n- **Goal:** x" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    # the unfilled placeholder the template ships - Get-ClaudeCommand rejects it and returns ""
    "# Project: t`n`n## Build / test`n- Build: ``<set in /design's architecture step>```n- Test:  ``<set in /design's architecture step>``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "thing" -ProjectDir $p -NoReindex 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "close-unit closed with no Build command resolved and no -SkipVerify"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]' -Quiet)) "it ticked the task anyway"
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $log = (git log --oneline | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($log -notmatch 'T1\.1') "it committed anyway"

    # -SkipVerify remains the deliberate, explicit escape hatch and still works
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "thing" -ProjectDir $p -NoReindex -SkipVerify | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-SkipVerify did not close the unit"
    Assert (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.1' -Quiet) "-SkipVerify did not tick the task"
  } finally { Remove-Sandbox $sb }
}

Test-Case "Get-ClaudeCommand extracts a backtick-quoted Build command even with trailing prose" {
  # A.1: the old regex required ONLY whitespace after the closing backtick, so a realistic line like
  # "- Build: `npm run build` (root workspace)" failed to match AT ALL and returned "" - verified against
  # both bake-off projects (haiku/CLAUDE.md, opus/CLAUDE.md), which both pin commands shaped exactly like
  # this. Prove the REAL close-unit.ps1 now extracts the bare command and ignores the trailing parenthetical.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Task map`n`n## Tasks`n`n### [ ] T1.1 - thing   (Story S1)`n- **Goal:** x" |
      Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    # benign commands (exit 0 / a fake test count) so build+test trivially pass - only the PARSING is under
    # test. This is the LAST task of its only story, so the close also verifies tests - Test: needs a
    # parseable count, not just an exit code.
    "# Project: t`n`n## Build / test`n- Build: ``exit 0`` (root workspace)`n- Test:  ``cmd /c echo Total: 1`` (root workspace)" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "thing" -ProjectDir $p -NoReindex 2>&1 | Out-String
    Assert ($out -notmatch '(?i)no build command found') "trailing prose after the backtick still defeats extraction"
    Assert ($out -match '(?im)^\[close-unit\] build: exit 0\s*$') "extracted command is not the bare 'exit 0' (trailing parenthetical leaked into it)"
    Assert ($LASTEXITCODE -eq 0) "close-unit did not close even though the extracted build command passes"
    Assert (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.1' -Quiet) "did not tick after a passing build extracted from a trailing-prose line"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit: tick, roll-up timing, idempotent, commit, loud failure" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    @"
# Task map

## Build order
T1.1 -> T1.2 -> T2.1

## Tasks

### [ ] T1.1 - first   (Story S1)
- **Goal:** a
### [ ] T1.2 - second   (Story S1)
- **Goal:** b
### [ ] T2.1 - third   (Story S2)
- **Goal:** c
"@ | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    @"
# Stories

### Story S1: First story   (Epic E1)   <!-- Status: TODO -->
- **Goal:** one

# Story S2 - Second story
- **Goal:** two
"@ | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    # Build/Test must resolve here: A.2 made an unresolved Build: line FATAL, and two of these closes
    # (T1.2 -> S1 roll-up, T2.1 -> S2 roll-up) are story closes, which also demand a parseable test count.
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "first" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "T1.1 close failed"
    Assert (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.1' -Quiet) "T1.1 not ticked"
    Assert (-not (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet)) "S1 rolled up too early"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.2 -Title "second" -ProjectDir $p -NoReindex | Out-Null
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "S1 did not roll up when all tasks done"

    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "re-run not idempotent"

    # 0.60.0 (issue 14): S1 rolled up, so it owes its story-level close before a task of S2 may close
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T2.1 -Title "third" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 1) "a task of S2 closed while S1 still owed its story-level close"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id S1 -Title "first story closed" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the story-level close of S1 failed"

    # heading with no Status comment must get one appended
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T2.1 -Title "third" -ProjectDir $p -NoReindex | Out-Null
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S2.*Status: DONE' -Quiet) "S2 status not appended"

    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $log = (git log --oneline | Out-String)
    $ErrorActionPreference = $prev; Pop-Location
    foreach ($id in @("T1.1","T1.2","T2.1")) { Assert ($log -match [regex]::Escape($id)) "no commit for $id" }

    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T9.9 -ProjectDir $p -NoReindex 2>$null | Out-Null
    Assert ($LASTEXITCODE -ne 0) "bogus id did not fail"
  } finally { Remove-Sandbox $sb }
}

Test-Case "the KIT's OWN CLAUDE.md satisfies close-unit's Get-ClaudeCommand 'Build' parser" {
  # All other close-unit fixtures use a synthetic CLAUDE.md shaped exactly right - none ever checked the
  # KIT's own root CLAUDE.md, which is why its "- C# server: ..." bullet (not "- Build:") went undetected:
  # every unit closed against this repo (T4.1-T5.1, S4, S5) silently skipped build verification. Copy the
  # REAL file into a sandbox and assert Get-ClaudeCommand actually finds it - not a re-implementation of
  # the regex, the real close-unit.ps1 run against the kit's real CLAUDE.md text.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    Copy-Item (Join-Path $kit "CLAUDE.md") (Join-Path $p "CLAUDE.md")
    @"
# Task map

## Build order
T1.1

## Tasks

### [ ] T1.1 - first   (Story S1)
- **Goal:** a
"@ | Set-Content "$p\docs\TASKS.md" -Encoding UTF8 -NoNewline
    @"
# Stories

### Story S1: First story   (Epic E1)   <!-- Status: TODO -->
- **Goal:** one
"@ | Set-Content "$p\docs\STORIES.md" -Encoding UTF8 -NoNewline
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    $out = & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "first" -ProjectDir $p -NoReindex 2>&1 | Out-String
    Assert ($out -notmatch 'no build command found') "close-unit still cannot find a Build command in the kit's own real CLAUDE.md"
    Assert ($out -match '(?i)build:\s*dotnet build') "close-unit did not extract the real 'dotnet build ...' command from the kit's own CLAUDE.md"
  } finally { Remove-Sandbox $sb }
}

Test-Case "close-unit writes TASKS.md/STORIES.md back as LF, never CRLF" {
  # Save-Text used to hardcode `r`n regardless of the target file's .gitattributes convention (both
  # TASKS.md and STORIES.md are `* text=auto eol=lf`). git's own status/diff never caught it - the
  # eol=lf clean filter normalizes CRLF away when computing the staged/committed blob, so the commit
  # looked fine while the WORKING TREE copy was silently re-CRLF'd on every tick. Found via self-hosting
  # (dogfooding /build against this kit's own docs/TASKS.md). Assert on raw bytes, not git's view.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    @"
# Task map

## Build order
T1.1

## Tasks

### [ ] T1.1 - first   (Story S1)
- **Goal:** a
"@ | Set-Content "$p\docs\TASKS.md" -Encoding UTF8 -NoNewline
    @"
# Stories

### Story S1: First story   (Epic E1)   <!-- Status: TODO -->
- **Goal:** one
"@ | Set-Content "$p\docs\STORIES.md" -Encoding UTF8 -NoNewline
    # T1.1 is the last task of the only story, so this close also verifies tests (needs a parseable count).
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location

    $cu = Join-Path $kit "close-unit.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $cu -Id T1.1 -Title "first" -ProjectDir $p -NoReindex | Out-Null
    Assert ($LASTEXITCODE -eq 0) "T1.1 close failed"

    foreach ($f in @("$p\docs\TASKS.md", "$p\docs\STORIES.md")) {
      $t = [System.IO.File]::ReadAllText($f)
      $crlf = ([regex]::Matches($t, "`r`n")).Count
      $lf = ([regex]::Matches($t, "(?<!`r)`n")).Count
      Assert ($crlf -eq 0) "$(Split-Path $f -Leaf) has $crlf CRLF line ending(s) after close-unit wrote it - Save-Text regressed"
      Assert ($lf -gt 0) "$(Split-Path $f -Leaf) has no line endings at all after close-unit wrote it - something else broke"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "the hybrid local_generate tool is GATED on LOCALTOOLS_HYBRID (Program.cs), and labels its output a draft" {
  # The whole point of hybrid: the local drudge tool exists ONLY when the flag is on. If Program.cs ever went
  # back to assembly scanning, HybridTools would be exposed unconditionally - handing the weak local model a job
  # that local/cloud mode deliberately keeps on the cloud brain. Guard that statically (no build needed).
  $prog = Get-Content (Join-Path $kit "local-tools\Program.cs") -Raw
  Assert ($prog -match 'Rag\.HybridEnabled') "Program.cs does not gate registration on Rag.HybridEnabled"
  Assert ($prog -match 'WithTools<HybridTools>') "Program.cs does not conditionally register HybridTools"
  Assert ($prog -notmatch 'WithToolsFromAssembly') "Program.cs uses assembly scanning - that would expose HybridTools UNconditionally"
  $hy = Get-Content (Join-Path $kit "local-tools\HybridTools.cs") -Raw
  Assert ($hy -match '(?i)DRAFT') "HybridTools.cs does not label local_generate output a DRAFT (the honesty fence)"
  $rag = Get-Content (Join-Path $kit "local-tools\Rag.cs") -Raw
  Assert ($rag -match 'LOCALTOOLS_HYBRID') "Rag.cs does not read LOCALTOOLS_HYBRID for HybridEnabled"
}

Test-Case "install + doctor wire three modes (local / cloud / hybrid) and toggle LOCALTOOLS_HYBRID cleanly" {
  # local = Ollama redirect; cloud = Anthropic loop, GPU still runs RAG (support models VERIFIED); hybrid = cloud
  # loop PLUS LOCALTOOLS_HYBRID=1 (local_generate). The flag must be SET for hybrid and CLEARED otherwise, so
  # re-installing as cloud/local turns the local tool off instead of leaving a stale marker.
  $inst = Get-Content (Join-Path $kit "install.ps1") -Raw
  Assert ($inst -match '\[switch\]\$Hybrid') "install.ps1 has no -Hybrid switch"
  Assert ($inst -match '\$cloudLoop\s*=\s*\$Cloud\s*-or\s*\$Hybrid') "install.ps1 does not run the cloud agent loop for -Hybrid"
  Assert ($inst -match 'Add-Member\s+-NotePropertyName\s+"LOCALTOOLS_HYBRID"\s+-NotePropertyValue\s+"1"') "install.ps1 -Hybrid does not SET LOCALTOOLS_HYBRID=1 via Add-Member"
  Assert ($inst -notmatch '\$s\.env\.LOCALTOOLS_HYBRID\s*=\s*"1"') "install.ps1 uses plain dot-assignment to CREATE LOCALTOOLS_HYBRID - throws on a fresh settings.json (0.48.0's actual shipped bug); use Add-Member -Force"
  Assert ($inst -match 'Remove\("LOCALTOOLS_HYBRID"\)') "install.ps1 does not CLEAR a stale LOCALTOOLS_HYBRID for cloud/local"
  Assert ($inst -match 'Ensure-OllamaModel') "install.ps1 cloud/hybrid does not verify the Ollama support models are pulled"
  $doc = Get-Content (Join-Path $kit "dad-doctor.ps1") -Raw
  Assert ($doc -match '\$hybridMode') "dad-doctor does not detect hybrid mode"
  Assert ($doc -match 'local_generate') "dad-doctor does not report / verify the local_generate co-processor"
  Assert ($doc -match '\$env:LOCALTOOLS_HYBRID\s*=\s*"1"') "dad-doctor does not set the flag to VERIFY the tool is exposed (not just that the marker is set)"
}

Test-Case "settings.json env can gain LOCALTOOLS_HYBRID (a NEW key) without throwing - 0.48.0's real install bug" {
  # 0.48.0 shipped `$s.env.LOCALTOOLS_HYBRID = "1"`. Plain dot-assignment on a ConvertFrom-Json PSCustomObject
  # can only OVERWRITE an EXISTING property - it cannot CREATE one, and throws "The property 'X' cannot be
  # found on this object. Verify that the property exists and can be set." settings.json's env block has no
  # LOCALTOOLS_HYBRID key by default (by design - -Hybrid is what adds it), so every real -Hybrid install hit
  # this. A text-match test ('LOCALTOOLS_HYBRID\s*=\s*"1"') PASSED anyway, because the broken line matched its
  # own regex - a grep cannot catch a runtime exception. This test actually RUNS the mutation, against the
  # REAL settings.json (not a hand-built fixture, which could accidentally include the key and hide the bug).
  $settingsPath = Join-Path $kit "settings.json"
  Assert (Test-Path $settingsPath) "settings.json is missing"
  $s = Get-Content $settingsPath -Raw | ConvertFrom-Json
  Assert (-not ($s.env.PSObject.Properties.Name -contains "LOCALTOOLS_HYBRID")) `
    "settings.json already has a LOCALTOOLS_HYBRID key - this test needs a key that does NOT exist yet to prove the fix path"

  $threw = $false; $errMsg = ""
  try { $s.env | Add-Member -NotePropertyName "LOCALTOOLS_HYBRID" -NotePropertyValue "1" -Force -ErrorAction Stop }
  catch { $threw = $true; $errMsg = $_.Exception.Message }
  Assert (-not $threw) "Add-Member threw creating a new property on the real settings.json env object: $errMsg"
  Assert ($s.env.LOCALTOOLS_HYBRID -eq "1") "the property was added but is not readable back as '1'"

  # Round-trip through JSON too - Add-Member's NoteProperty must actually serialize (it does; ConvertTo-Json
  # walks NoteProperties same as any other), so a future refactor that swaps in a non-serializing trick is caught.
  $rt = ($s | ConvertTo-Json -Depth 10 | ConvertFrom-Json)
  Assert ($rt.env.LOCALTOOLS_HYBRID -eq "1") "LOCALTOOLS_HYBRID did not survive a ConvertTo-Json/ConvertFrom-Json round-trip"
}

Test-Case "S7's pricing-sentence language landed in both stories.md and design.md" {
  # T7.1/T7.2 added a pricing ask to /stories (per-epic expand loop) and /design (new requirement/epic with
  # no stories yet), mirroring the existing 4b pricing sentence shape. Presence/shape check on prose content
  # only - not a behavioral test - same pattern as the other prompt-content Test-Cases in this file.
  $stories = Get-Content (Join-Path $kit "global\commands\stories.md") -Raw
  Assert ($stories -match "keep scoping the next") "stories.md is missing the T7.1 pricing sentence's 'keep scoping the next' phrasing"
  Assert ($stories -match "Build what's already\s+scoped") "stories.md is missing the T7.1 pricing sentence's 'Build what's already scoped' phrasing"

  $design = Get-Content (Join-Path $kit "global\commands\design.md") -Raw
  Assert ($design -match "aren't\s+priced yet") "design.md is missing the T7.2 pricing sentence's 'aren't priced yet' phrasing"
}

# ---------------------------------------------------------------- gates log (T9.1, C3)
Write-Host "-- gates log --" -ForegroundColor Cyan

function Invoke-GatesLog([string[]]$ArgList) {
  # Runs dad-gates-log.ps1 as a child process; returns exit code + raw stdout + raw stderr.
  $so = [System.IO.Path]::GetTempFileName(); $se = [System.IO.Path]::GetTempFileName()
  try {
    $a = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ('"' + (Join-Path $kit "dad-gates-log.ps1") + '"')) + $ArgList
    $pr = Start-Process powershell -ArgumentList $a -Wait -PassThru -NoNewWindow -RedirectStandardOutput $so -RedirectStandardError $se
    return [pscustomobject]@{ Exit = $pr.ExitCode; Out = [System.IO.File]::ReadAllText($so); Err = [System.IO.File]::ReadAllText($se) }
  } finally { Remove-Item $so, $se -Force -ErrorAction SilentlyContinue }
}
function Test-GenesisLine([string]$line) {
  # C3d genesis: gate "gates-log", reason begins "log created".
  try { $o = $line | ConvertFrom-Json } catch { return $false }
  return (([string]$o.gate -eq "gates-log") -and ([string]$o.reason).StartsWith("log created"))
}
function Get-CallerLines([string]$log) {
  # Raw non-empty log lines with the C3d genesis line filtered out (callers' own lines only).
  if (-not (Test-Path -LiteralPath $log)) { return @() }
  return @([System.IO.File]::ReadAllLines($log) | Where-Object { $_ -and -not (Test-GenesisLine $_) })
}
function New-GatesSandbox {
  $root = Join-Path $kit "_tmp"; New-Item -ItemType Directory -Force $root | Out-Null
  $p = Join-Path $root ("gl_" + [guid]::NewGuid().ToString("N").Substring(0,8)); New-Item -ItemType Directory -Force $p | Out-Null
  return $p
}

Test-Case "dad-gates-log: acceptance scenario (append, schema, order, ts, second append, -Gate filter, -Count on missing log)" {
  $sb = New-GatesSandbox
  try {
    $r = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Gate", "loop-guard", "-Decision", "block", "-Tool", "Bash", "-Reason", "`"test block`"", "-Session", "s1")
    Assert ($r.Exit -eq 0) "append exit $($r.Exit)"
    $log = Join-Path $sb "grades\gates-log.jsonl"
    Assert (Test-Path $log) "grades\gates-log.jsonl not created"
    Assert (@([System.IO.File]::ReadAllLines($log)).Count -eq 2) "expected genesis + 1 caller line"
    $lines = @(Get-CallerLines $log)
    Assert ($lines.Count -eq 1) "expected 1 caller line, got $($lines.Count)"
    $o = $lines[0] | ConvertFrom-Json
    $keys = @($o.PSObject.Properties.Name) -join ","
    Assert ($keys -eq "v,ts,gate,decision,tool,reason,session") "keys/order wrong: $keys"
    Assert ($o.v -eq 1) "v != 1"
    Assert ($o.ts -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$') "ts format: $($o.ts)"
    Assert (($o.gate -eq "loop-guard") -and ($o.decision -eq "block") -and ($o.tool -eq "Bash") -and ($o.reason -eq "test block") -and ($o.session -eq "s1")) "field values wrong: $($lines[0])"
    $raw = [System.IO.File]::ReadAllBytes($log)
    Assert (-not ($raw.Length -ge 3 -and $raw[0] -eq 0xEF -and $raw[1] -eq 0xBB -and $raw[2] -eq 0xBF)) "log has a UTF-8 BOM"
    Assert ($raw[$raw.Length - 1] -eq 10) "line does not end in LF"
    Assert (-not ($raw -contains 13)) "log contains CR"

    $r = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Gate", "ratchet", "-Decision", "allow", "-Tool", "`"`"", "-Reason", "`"ok`"", "-Session", "s1")
    $lines = @(Get-CallerLines $log)
    Assert ($lines.Count -eq 2) "second append: expected 2 caller lines, got $($lines.Count)"

    $q = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Query", "-Gate", "loop-guard")
    Assert ($q.Exit -eq 0) "query exit $($q.Exit)"
    $ql = @($q.Out -split "`r?`n" | Where-Object { $_ })
    Assert ($ql.Count -eq 1) "-Query -Gate loop-guard returned $($ql.Count) lines"
    Assert ($ql[0] -eq $lines[0]) "query line not verbatim"

    $fresh = New-GatesSandbox
    try {
      $c = Invoke-GatesLog @("-ProjectDir", "`"$fresh`"", "-Query", "-Count")
      Assert ($c.Exit -eq 0) "count exit $($c.Exit)"
      Assert ($c.Out -eq "0`r`n" -or $c.Out -eq "0`n") "stdout not exactly 0: [$($c.Out)]"
      Assert ($c.Err -match "no gate log yet") "stderr lacks the 'no gate log yet' note: [$($c.Err)]"
    } finally { Remove-Sandbox $fresh }
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-gates-log: redacts a structural token inside a curl reason (C3a worked example)" {
  $sb = New-GatesSandbox
  try {
    $tok = "gh" + "p_" + ('a' * 40)
    $reason = 'curl   -H "Authorization: Bearer ' + $tok + '"   https://api.example.com/v1/x'
    $r = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Gate", "loop-guard", "-Decision", "block", "-Tool", "Bash", "-Reason", ('"' + ($reason -replace '"', '\"') + '"'), "-Session", "s1")
    $log = Join-Path $sb "grades\gates-log.jsonl"
    Assert (Test-Path $log) "no log written"
    $txt = [System.IO.File]::ReadAllText($log)
    Assert ($txt -notmatch [regex]::Escape($tok)) "the raw token reached the log"
    $cl = @(Get-CallerLines $log)
    Assert ($cl.Count -eq 1) "expected 1 caller line, got $($cl.Count)"
    $o = ($cl[0] | ConvertFrom-Json)
    $want = 'curl -H "Authorization: Bearer [REDACTED]" https://api.example.com/v1/x'
    Assert ($o.reason -eq $want) "reason was [$($o.reason)], wanted [$want]"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-gates-log: two concurrent writers lose no lines" {
  $sb = New-GatesSandbox
  try {
    $script = Join-Path $kit "dad-gates-log.ps1"
    $n = 12
    $procs = @()
    foreach ($w in @("wa", "wb")) {
      $cmd = "for (`$i = 0; `$i -lt $n; `$i++) { & '$script' -ProjectDir '$sb' -Gate $w -Decision block -Tool Bash -Reason ('r' + `$i) -Session s }"
      $procs += Start-Process powershell -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ('"' + $cmd + '"')) -PassThru -WindowStyle Hidden
    }
    foreach ($p in $procs) { $p.WaitForExit() }
    $log = Join-Path $sb "grades\gates-log.jsonl"
    $all = @([System.IO.File]::ReadAllLines($log) | Where-Object { $_ })
    Assert (Test-GenesisLine $all[0]) "line 1 is not the genesis line"
    $lines = @(Get-CallerLines $log)
    Assert ($lines.Count -eq (2 * $n)) "expected $(2 * $n) caller lines, got $($lines.Count) - a concurrent line was lost"
    Assert ($all.Count -eq (2 * $n + 1)) "expected exactly 1 genesis + $(2 * $n) lines, got $($all.Count) total"
    foreach ($l in $all) { $null = $l | ConvertFrom-Json }
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.4: all four gate ids in one sandbox -> 4 lines/7 keys; -Query -Gate/-Decision/-Count; 4096-byte invariant with a huge -Reason" {
  $sb = New-GatesSandbox
  try {
    $ids = @("loop-guard", "ratchet", "dad-guard-stop", "close-unit-refusal")
    foreach ($g in $ids) {
      $dec = if ($g -eq "ratchet") { "allow" } else { "block" }
      $r = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Gate", $g, "-Decision", $dec, "-Tool", "Bash", "-Reason", "`"r-$g`"", "-Session", "s1")
      Assert ($r.Exit -eq 0) "append $g exit $($r.Exit)"
    }
    $log = Join-Path $sb "grades\gates-log.jsonl"
    $lines = @(Get-CallerLines $log)
    Assert ($lines.Count -eq 4) "expected 4 caller lines, got $($lines.Count)"
    $want = @("v", "ts", "gate", "decision", "tool", "reason", "session")
    for ($i = 0; $i -lt 4; $i++) {
      $o = $lines[$i] | ConvertFrom-Json
      $names = @($o.PSObject.Properties.Name)
      foreach ($k in $want) { Assert ($names -contains $k) "line $i missing key $k" }
      Assert ($o.v -eq 1) "line $i v != 1"
      Assert ($o.ts -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$') "line $i ts format: $($o.ts)"
      Assert ($o.gate -eq $ids[$i]) "line $i gate $($o.gate)"
    }
    $q = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Query", "-Gate", "loop-guard")
    $ql = @($q.Out -split "`r?`n" | Where-Object { $_ })
    Assert ($ql.Count -eq 1 -and $ql[0] -eq $lines[0]) "-Query -Gate loop-guard did not return only the loop-guard line: [$($q.Out)]"
    foreach ($l in $ql) { Assert ($l.StartsWith("{")) "prose in query stdout: $l" }
    $q = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Query", "-Decision", "block")
    $ql = @($q.Out -split "`r?`n" | Where-Object { $_ })
    Assert ($ql.Count -eq 3) "-Query -Decision block returned $($ql.Count) lines, expected 3"
    foreach ($l in $ql) { Assert (($l | ConvertFrom-Json).decision -eq "block") "non-block line in -Decision block: $l" }
    $q = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Query", "-Count")
    Assert ($q.Exit -eq 0) "count exit $($q.Exit)"
    Assert ($q.Out.Trim() -eq "5") "-Query -Count not bare 5 (genesis + 4): [$($q.Out)]"
    $q = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Query", "-Count", "-Gate", "gates-log")
    Assert ($q.Out.Trim() -eq "1") "-Query -Gate gates-log -Count not bare 1: [$($q.Out)]"
    # C3c invariant: huge reason -> line still under 4096 bytes (300-char truncation)
    $huge = 'x' * 20000
    $r = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Gate", "loop-guard", "-Decision", "block", "-Tool", "Bash", "-Reason", "`"$huge`"", "-Session", "s1")
    $lines = @(Get-CallerLines $log)
    Assert ($lines.Count -eq 5) "huge-reason append: expected 5 caller lines, got $($lines.Count)"
    foreach ($l in @([System.IO.File]::ReadAllLines($log) | Where-Object { $_ })) { Assert ([System.Text.Encoding]::UTF8.GetByteCount($l) -lt 4096) "a line is >= 4096 bytes" }
    $o = $lines[4] | ConvertFrom-Json
    Assert ($o.reason.Length -le 300) "huge reason not truncated to 300: $($o.reason.Length)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "dad-gates-log: missing -ProjectDir exits 0 silently and creates nothing" {
  $ghost = Join-Path $kit ("_tmp\gl_missing_" + [guid]::NewGuid().ToString("N").Substring(0,8))
  $r = Invoke-GatesLog @("-ProjectDir", "`"$ghost`"", "-Gate", "loop-guard", "-Decision", "block", "-Reason", "x")
  Assert ($r.Exit -eq 0) "exit $($r.Exit)"
  Assert ($r.Out -eq "" -and $r.Err -eq "") "not silent: out=[$($r.Out)] err=[$($r.Err)]"
  Assert (-not (Test-Path $ghost)) "created the missing project dir"
}

Test-Case "dad-gates-log: .cmd wrapper exists and scan-secrets -PatternsOnly leaves normal scanning unchanged" {
  $cmdTxt = Get-Content (Join-Path $kit "dad-gates-log.cmd") -Raw
  Assert ($cmdTxt -match 'dad-gates-log\.ps1') "dad-gates-log.cmd does not call the .ps1"
  $sb = New-Sandbox
  try {
    Set-Content "$sb\f.txt" ("gh" + "p_" + ('a' * 40)) -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb -Quiet | Out-Null
    Assert ($LASTEXITCODE -eq 1) "scan-secrets no longer flags a planted token (exit $LASTEXITCODE)"
    Set-Content "$sb\f.txt" "nothing secret here" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "scan-secrets.ps1") -Path $sb -Quiet | Out-Null
    Assert ($LASTEXITCODE -eq 0) "scan-secrets flags a clean file (exit $LASTEXITCODE)"
  } finally { Remove-Sandbox $sb }
}

# ---------------------------------------------------------------- server
if (-not $SkipBuild) {
  Write-Host "-- server --" -ForegroundColor Cyan

  Test-Case "local-tools builds (Release)" {
    $out = dotnet build (Join-Path $kit "local-tools\local-tools.csproj") -c Release --nologo -v q 2>&1 | Out-String
    Assert ($out -match "Build succeeded") "build failed: $($out.Trim())"
  }

  # Launch the MCP server, ask tools/list, return the tool-name array. `$childEnv` overrides go to the CHILD
  # only (via ProcessStartInfo), and LOCALTOOLS_HYBRID is cleared unless the caller sets it - so the base tool
  # list is deterministic even when the suite runs in a hybrid shell.
  function Get-McpToolList([string]$exe, [hashtable]$childEnv = @{}) {
    $psi = New-Object System.Diagnostics.ProcessStartInfo
    $psi.FileName = $exe; $psi.UseShellExecute = $false
    $psi.RedirectStandardInput = $true; $psi.RedirectStandardOutput = $true; $psi.RedirectStandardError = $true
    $psi.EnvironmentVariables.Remove("LOCALTOOLS_HYBRID") | Out-Null
    foreach ($k in $childEnv.Keys) { $psi.EnvironmentVariables[$k] = [string]$childEnv[$k] }
    $proc = [System.Diagnostics.Process]::Start($psi)
    try {
      $proc.StandardInput.WriteLine('{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"protocolVersion":"2024-11-05","capabilities":{},"clientInfo":{"name":"test","version":"1"}}}')
      $proc.StandardInput.WriteLine('{"jsonrpc":"2.0","method":"notifications/initialized"}')
      $proc.StandardInput.WriteLine('{"jsonrpc":"2.0","id":2,"method":"tools/list"}')
      $proc.StandardInput.Flush()
      $tools = @()
      $deadline = [DateTime]::Now.AddSeconds(30)
      while ([DateTime]::Now -lt $deadline -and $tools.Count -eq 0) {
        $t = $proc.StandardOutput.ReadLineAsync()
        if (-not $t.Wait(8000)) { break }
        $line = $t.Result; if ($null -eq $line) { break }
        if ($line -match '"id":2') { $tools = @(($line | ConvertFrom-Json).result.tools | ForEach-Object { $_.name }) }
      }
      return ,$tools
    } finally { try { $proc.Kill() } catch {} }
  }

  Test-Case "MCP server advertises the expected tools" {
    $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
    Assert (Test-Path $exe) "exe not found"
    $expected = @("describe_image","detect_objects","index_datasheets","ingest_url","list_datasheets",
                  "search_datasheets","transcribe_audio","web_search")
    $tools = Get-McpToolList $exe                    # hybrid OFF (helper clears LOCALTOOLS_HYBRID)
    $diff = Compare-Object ($tools | Sort-Object) $expected
    Assert (-not $diff) "tools mismatch. got: $($tools -join ', ')"
  }

  Test-Case "HYBRID mode exposes local_generate; it is ABSENT in local/cloud" {
    # The 5080-as-a-drudge-tool for the cloud model. It must appear ONLY when LOCALTOOLS_HYBRID is set (which
    # install.ps1 -Hybrid does), and must NOT leak into the default tool set - so a local/cloud install cannot
    # accidentally hand the weak local model a job the mode exists to keep on the cloud brain.
    $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
    Assert (Test-Path $exe) "exe not found"
    $off = Get-McpToolList $exe
    Assert ($off -notcontains 'local_generate') "local_generate leaked into the default (non-hybrid) tool set: $($off -join ', ')"
    Assert ($off.Count -eq 8) "expected 8 base tools without hybrid, got $($off.Count)"
    $on = Get-McpToolList $exe @{ LOCALTOOLS_HYBRID = "1" }
    Assert ($on -contains 'local_generate') "LOCALTOOLS_HYBRID=1 did not expose local_generate. got: $($on -join ', ')"
    Assert ($on.Count -eq 9) "expected 9 tools with hybrid on, got $($on.Count)"
  }

  Test-Case "CLI --reindex on an empty folder exits 0" {
    $sb = New-Sandbox
    try {
      & (Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe") --reindex $sb | Out-Null
      Assert ($LASTEXITCODE -eq 0) "exit $LASTEXITCODE"
    } finally { Remove-Sandbox $sb }
  }

  Test-Case "CLI --ingest targets the GIVEN root, not the open project (corpus scope)" {
    # The bug: the ingest_url MCP tool writes to whatever root the server STARTED in (a project's docs\web\),
    # because WebDir is fixed from LOCALTOOLS_DOCS_DIR at startup and a per-call env change cannot move it - so
    # a /corpus refresh landed its fetches in whatever project was open, not the corpus. --ingest <url> <root>
    # is the shell door 'dad corpus ingest' uses to route the fetch (and reindex) to the CHOSEN root. Proof
    # without a network: IngestUrlAsync creates <root>\web BEFORE fetching, so an offline .invalid URL shows
    # web\ appearing under the corpus even while LOCALTOOLS_DOCS_DIR points at a 'project'.
    $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
    if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
    & $exe --ingest 2>&1 | Out-Null
    Assert ($LASTEXITCODE -ne 0) "--ingest with no url should print usage and exit non-zero"
    $sb = New-Sandbox
    $prev = $env:LOCALTOOLS_DOCS_DIR
    try {
      $project = Join-Path $sb "project-docs"; $corpus = Join-Path $sb "corpus"
      New-Item -ItemType Directory -Force $project, $corpus | Out-Null
      $env:LOCALTOOLS_DOCS_DIR = $project           # stand in for the project the MCP server started in
      & $exe --ingest "http://drdad-nonexistent.invalid/page" $corpus | Out-Null
      Assert (Test-Path (Join-Path $corpus "web")) "--ingest did not route the fetch into the GIVEN corpus root"
      Assert (-not (Test-Path (Join-Path $project "web"))) "--ingest wrote into the open PROJECT, not the corpus (the bug)"
    } finally {
      if ($null -ne $prev) { $env:LOCALTOOLS_DOCS_DIR = $prev } else { Remove-Item Env:\LOCALTOOLS_DOCS_DIR -ErrorAction SilentlyContinue }
      Remove-Sandbox $sb
    }
  }

  Test-Case "this suite's expected tool list matches Tools.cs" {
    # Catches "added a tool but forgot the test" drift in the other direction.
    $declared = ([regex]::Matches((Get-Content (Join-Path $kit "local-tools\Tools.cs") -Raw),
                 'McpServerTool\(Name\s*=\s*"([^"]+)"')).ForEach({ $_.Groups[1].Value }) | Sort-Object
    $expected = @("describe_image","detect_objects","index_datasheets","ingest_url","list_datasheets",
                  "search_datasheets","transcribe_audio","web_search") | Sort-Object
    $diff = Compare-Object $declared $expected
    Assert (-not $diff) "Tools.cs declares: $($declared -join ', ')"
    # The hybrid drudge tool lives in its OWN file (HybridTools.cs), so the base list above stays clean and the
    # gated tool cannot silently join it. That file must declare exactly local_generate.
    $hy = ([regex]::Matches((Get-Content (Join-Path $kit "local-tools\HybridTools.cs") -Raw),
                 'McpServerTool\(Name\s*=\s*"([^"]+)"')).ForEach({ $_.Groups[1].Value }) | Sort-Object
    Assert (-not (Compare-Object $hy @("local_generate"))) "HybridTools.cs declares: $($hy -join ', ')"
  }

  Test-Case "kit CLAUDE.md points its validation gate at this suite" {
    $claude = Get-Content (Join-Path $kit "CLAUDE.md") -Raw
    Assert ($claude -match 'test-kit\.ps1') "CLAUDE.md's validation gate does not reference test-kit.ps1"
  }

  Test-Case "docs\ holds no stray HTML - it is markdown, and local-tools indexes it PLAINTEXT" {
    # 0.48.2 accidentally shipped docs/index.html and docs/series.html (36KB + 23KB) - standalone exports
    # of the Field Manual / Video Series artifacts, written there by a working-directory mixup during an
    # unrelated task, then swept into the commit by `git add -A` without being scrutinized. Two real costs:
    # they would have bloated/polluted the kit's OWN RAG corpus (search_datasheets chunks docs/ as plain
    # text - a 36KB marketing page is pure noise there), and they shipped inside the distributable package
    # kit source (docs\ is never excluded by package-kit.ps1). The kit's docs are markdown by design; an
    # .html file under docs\ is always a foreign artifact that does not belong in version control here.
    $strayHtml = @(Get-ChildItem (Join-Path $kit "docs") -Recurse -Filter "*.html" -ErrorAction SilentlyContinue)
    Assert ($strayHtml.Count -eq 0) "stray .html file(s) under docs\: $($strayHtml.FullName -join ', ') - these do not belong in the kit's own docs (markdown only); move them out and re-commit"
  }

  Test-Case "examples\cms3 ships a README but NOT the compiled binaries into git history" {
    # examples/cms3 is a dotnet-publish BUILD ARTIFACT from a separate, private project (cms3) - copied onto
    # this machine, never authored here. Committing ~57MB of DLLs would bloat git history permanently and
    # every republish would duplicate another full copy - staying gitignored is trivially reversible the
    # other way, committing it is not. package-kit.ps1 still ships it correctly (it copies the live
    # filesystem, not git), so distribution does not depend on git tracking it at all.
    $gi = Get-Content (Join-Path $kit ".gitignore") -Raw
    Assert ($gi -match '(?m)^examples/cms3/\*\s*$') ".gitignore does not blanket-ignore examples/cms3/* - a future publish could accidentally commit binaries"
    Assert ($gi -match '(?m)^!examples/cms3/README\.md\s*$') ".gitignore does not carve out an exception for examples/cms3/README.md - the one file that SHOULD be tracked"
    $readme = Join-Path $kit "examples\cms3\README.md"
    if (Test-Path $readme) {
      $ignored = $true
      try { & git -C $kit check-ignore -q "examples/cms3/README.md" 2>$null; $ignored = ($LASTEXITCODE -eq 0) } catch { }
      Assert (-not $ignored) "examples/cms3/README.md IS matched by gitignore - the exception rule is not working"
    }
    # If a build artifact happens to be present on THIS machine (it will not be on a fresh clone or CI -
    # that is the whole point), sanity-check its shape rather than requiring it.
    $dll = Join-Path $kit "examples\cms3\CMS.dll"
    if (Test-Path $dll) {
      Assert (-not (Test-Path (Join-Path $kit "examples\cms3\cms.db"))) "a runtime cms.db is sitting in examples\cms3 - clean up before shipping (it would be gitignored anyway, but package-kit.ps1 would still stage it into the distributable zip)"
      $roslyn = @(Get-ChildItem (Join-Path $kit "examples\cms3") -Filter "Microsoft.CodeAnalysis*.dll" -ErrorAction SilentlyContinue)
      Assert ($roslyn.Count -eq 0) "examples\cms3 contains Roslyn DLLs - the RuntimeCompilation bloat fix (S21) regressed, or this was republished from an unfixed cms3"
    }
  }
}

# ---------------------------------------------------------------- gates log wiring (T9.2, C3b)
Write-Host "-- gates log wiring (loop-guard, dad-guard-stop) --" -ForegroundColor Cyan

function Invoke-HookScript([string]$script, [string]$json, [string[]]$extra = @()) {
  # Pipes $json to a hook script on stdin in a child powershell; returns the exit code.
  $json | & powershell -NoProfile -ExecutionPolicy Bypass -File $script @extra 2>$null | Out-Null
  return $LASTEXITCODE
}
function Get-GateLines([string]$proj) {
  $l = Join-Path $proj "grades\gates-log.jsonl"
  if (-not (Test-Path -LiteralPath $l)) { return @() }
  # the C3d genesis line is filtered: these cases count the gate's own lines
  return @([System.IO.File]::ReadAllLines($l) | Where-Object { $_ -and -not (Test-GenesisLine $_) } | ForEach-Object { $_ | ConvertFrom-Json })
}
function New-GuardFixture {
  $p = New-GatesSandbox
  New-Item -ItemType Directory -Force (Join-Path $p "docs") | Out-Null
  [System.IO.File]::WriteAllText((Join-Path $p "docs\DESIGN.md"), "# d`n")
  & git -C $p init -q 2>$null | Out-Null
  & git -C $p config user.email t@t.t 2>$null | Out-Null
  & git -C $p config user.name t 2>$null | Out-Null
  & git -C $p add -A 2>$null | Out-Null
  & git -C $p commit -q -m init 2>$null | Out-Null
  [System.IO.File]::WriteAllText((Join-Path $p "a.cs"), "class A {}`n")
  return $p
}

Test-Case "T9.2 (a): loop-guard 4 identical calls with payload cwd -> exactly 2 log lines (armed allow, block); subdir cwd resolves to project" {
  $lg = Join-Path $kit "dad-loopguard.ps1"
  $sids = @()
  try {
    foreach ($variant in @("root", "subdir")) {
      $sb = New-GatesSandbox
      New-Item -ItemType Directory -Force (Join-Path $sb "docs") | Out-Null
      $cwd = $sb
      if ($variant -eq "subdir") { $cwd = Join-Path $sb "src\deep"; New-Item -ItemType Directory -Force $cwd | Out-Null }
      $sid = "t92a-" + [guid]::NewGuid().ToString("N").Substring(0,8); $sids += $sid
      $esc = $cwd.Replace('\', '\\')
      $json = '{"session_id":"' + $sid + '","cwd":"' + $esc + '","tool_name":"Read","tool_input":{"file_path":"same.md"}}'
      $codes = @(); for ($i = 1; $i -le 4; $i++) { $codes += (Invoke-HookScript $lg $json) }
      Assert (($codes -join ",") -eq "0,0,0,2") "$variant exit codes changed by logging: $($codes -join ',')"
      $rows = Get-GateLines $sb
      Assert ($rows.Count -eq 2) "$variant expected exactly 2 lines, got $($rows.Count)"
      Assert (($rows[0].gate -eq "loop-guard") -and ($rows[0].decision -eq "allow") -and ($rows[0].reason -eq "armed") -and ($rows[0].session -eq $sid)) "$variant line 1 not the armed allow"
      Assert (($rows[1].gate -eq "loop-guard") -and ($rows[1].decision -eq "block") -and ($rows[1].tool -eq "Read")) "$variant line 2 not the block"
      if ($variant -eq "subdir") { Assert (-not (Test-Path (Join-Path $cwd "grades"))) "subdir got its own grades\ instead of the project's" }
      Remove-Item $sb -Recurse -Force -ErrorAction SilentlyContinue
    }
  } finally {
    foreach ($sid in $sids) { Get-ChildItem (Join-Path $env:TEMP "dad-loopguard") -Filter "$sid*" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
  }
}

Test-Case "T9.2 (a): loop-guard empty/missing cwd -> no log, exit codes unchanged; helper missing or grades unwritable -> still exit 2" {
  $lg = Join-Path $kit "dad-loopguard.ps1"
  $sids = @()
  try {
    $sb = New-GatesSandbox; New-Item -ItemType Directory -Force (Join-Path $sb "docs") | Out-Null
    $sid = "t92n-" + [guid]::NewGuid().ToString("N").Substring(0,8); $sids += $sid
    $json = '{"session_id":"' + $sid + '","tool_name":"Read","tool_input":{"file_path":"nocwd.md"}}'
    $codes = @(); for ($i = 1; $i -le 4; $i++) { $codes += (Invoke-HookScript $lg $json) }
    Assert (($codes -join ",") -eq "0,0,0,2") "no-cwd exit codes: $($codes -join ',')"
    Assert (-not (Test-Path (Join-Path $sb "grades"))) "a log was written with no cwd"
    $sid = "t92e-" + [guid]::NewGuid().ToString("N").Substring(0,8); $sids += $sid
    $json = '{"session_id":"' + $sid + '","cwd":"","tool_name":"Read","tool_input":{"file_path":"emptycwd.md"}}'
    $codes = @(); for ($i = 1; $i -le 4; $i++) { $codes += (Invoke-HookScript $lg $json) }
    Assert (($codes -join ",") -eq "0,0,0,2") "empty-cwd exit codes: $($codes -join ',')"

    # helper missing: copy the guard alone into a folder with no dad-gates-log.ps1
    $iso = New-GatesSandbox; Copy-Item $lg $iso
    $sid = "t92m-" + [guid]::NewGuid().ToString("N").Substring(0,8); $sids += $sid
    $json = '{"session_id":"' + $sid + '","cwd":"' + $sb.Replace('\','\\') + '","tool_name":"Read","tool_input":{"file_path":"nohelper.md"}}'
    $codes = @(); for ($i = 1; $i -le 4; $i++) { $codes += (Invoke-HookScript (Join-Path $iso "dad-loopguard.ps1") $json) }
    Assert (($codes -join ",") -eq "0,0,0,2") "helper-missing exit codes: $($codes -join ',')"

    # grades\ unwritable: a FILE named grades blocks directory creation
    [System.IO.File]::WriteAllText((Join-Path $sb "grades"), "x")
    $sid = "t92u-" + [guid]::NewGuid().ToString("N").Substring(0,8); $sids += $sid
    $json = '{"session_id":"' + $sid + '","cwd":"' + $sb.Replace('\','\\') + '","tool_name":"Read","tool_input":{"file_path":"unwritable.md"}}'
    $codes = @(); for ($i = 1; $i -le 4; $i++) { $codes += (Invoke-HookScript $lg $json) }
    Assert (($codes -join ",") -eq "0,0,0,2") "unwritable-grades exit codes: $($codes -join ',')"
    Remove-Item $sb, $iso -Recurse -Force -ErrorAction SilentlyContinue
  } finally {
    foreach ($sid in $sids) { Get-ChildItem (Join-Path $env:TEMP "dad-loopguard") -Filter "$sid*" -ErrorAction SilentlyContinue | Remove-Item -Force -ErrorAction SilentlyContinue }
  }
}

Test-Case "T9.2 (b): dad-guard real hook mode -> armed allow + block; second Stop adds only a block; retry pass logs nothing" {
  $dg = Join-Path $kit "dad-guard.ps1"
  $fx = New-GuardFixture
  try {
    $esc = $fx.Replace('\', '\\')
    $json = '{"session_id":"t92b-sess","cwd":"' + $esc + '","stop_hook_active":false}'
    $c1 = Invoke-HookScript $dg $json
    Assert ($c1 -eq 2) "first Stop exit $c1 (block must stay 2)"
    $rows = Get-GateLines $fx
    Assert ($rows.Count -eq 2) "after 1st Stop expected 2 lines, got $($rows.Count)"
    Assert (($rows[0].gate -eq "dad-guard-stop") -and ($rows[0].decision -eq "allow") -and ($rows[0].reason -eq "armed") -and ($rows[0].session -eq "t92b-sess")) "line 1 not armed allow"
    Assert (($rows[1].gate -eq "dad-guard-stop") -and ($rows[1].decision -eq "block")) "line 2 not block"
    # the block reason embeds double quotes (close-unit command) and newlines - it must have logged anyway
    Assert ($rows[1].reason.Length -gt 10) "block reason empty"
    $c2 = Invoke-HookScript $dg $json
    Assert ($c2 -eq 2) "second Stop exit $c2"
    $rows = Get-GateLines $fx
    Assert ($rows.Count -eq 3) "after 2nd Stop expected 3 lines (one more block only), got $($rows.Count)"
    Assert (@($rows | Where-Object { $_.reason -eq "armed" }).Count -eq 1) "a second armed line was written"
    Assert ($rows[2].decision -eq "block") "third line not a block"
    # stop_hook_active retry: exits 0, logs nothing
    $c3 = Invoke-HookScript $dg ('{"session_id":"t92b-sess","cwd":"' + $esc + '","stop_hook_active":true}')
    Assert ($c3 -eq 0) "stop_hook_active retry exit $c3"
    Assert ((Get-GateLines $fx).Count -eq 3) "retry pass wrote a line"
  } finally { Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case "T9.2 (b): dad-guard -Check and -Ack write nothing; empty cwd -> no log in fixture; unwritable grades -> exit still 2" {
  $dg = Join-Path $kit "dad-guard.ps1"
  $fx = New-GuardFixture
  try {
    & powershell -NoProfile -ExecutionPolicy Bypass -File $dg -Check -ProjectDir $fx 2>$null | Out-Null
    Assert ($LASTEXITCODE -eq 1) "-Check on dirty fixture exit $LASTEXITCODE (expected 1)"
    Assert (-not (Test-Path (Join-Path $fx "grades"))) "-Check wrote a gate log"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $dg -Ack -ProjectDir $fx -Reason "t92 test" 2>$null | Out-Null
    Assert (-not (Test-Path (Join-Path $fx "grades\gates-log.jsonl"))) "-Ack wrote a gate log"
    Remove-Item (Join-Path $fx ".dad-verified") -Force -ErrorAction SilentlyContinue
    Remove-Item (Join-Path $fx ".claude") -Recurse -Force -ErrorAction SilentlyContinue

    # empty cwd: falls back to the process cwd - only assert nothing lands in the fixture
    $empty = New-GatesSandbox; Push-Location $empty   # empty cwd falls back to the PROCESS cwd - keep that out of the kit's own repo
    try { $c = Invoke-HookScript $dg '{"session_id":"t92b-empty","cwd":"","stop_hook_active":false}' } finally { Pop-Location; Remove-Item $empty -Recurse -Force -ErrorAction SilentlyContinue }
    Assert (($c -eq 0) -or ($c -eq 2)) "empty-cwd exit $c"
    Assert (-not (Test-Path (Join-Path $fx "grades\gates-log.jsonl"))) "empty-cwd payload wrote into the fixture"

    # unwritable grades: a FILE named grades
    [System.IO.File]::WriteAllText((Join-Path $fx "grades"), "x")
    $c = Invoke-HookScript $dg ('{"session_id":"t92b-unw","cwd":"' + $fx.Replace('\','\\') + '","stop_hook_active":false}')
    Assert ($c -eq 2) "unwritable grades changed the block exit to $c"
  } finally { Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue }
}

# ---------------------------------------------------------------- session pointer (T10.5, C4b)
Write-Host "-- session pointer (dad-guard Stop hook) --" -ForegroundColor Cyan

function New-StopPayload([string]$cwd, [string]$sid, [string]$tp, [bool]$active = $false) {
  $o = [ordered]@{}
  if ($sid) { $o.session_id = $sid }
  if ($tp) { $o.transcript_path = $tp }
  $o.cwd = $cwd
  $o.stop_hook_active = $active
  return ($o | ConvertTo-Json -Compress)
}

Test-Case "T10.5 (C4b): Stop writes .dad-session.json (3 keys in order, no BOM); same session keeps first_seen_utc; new session replaces; exit code unchanged; no leftovers" {
  $dg = Join-Path $kit "dad-guard.ps1"
  $fx = New-GuardFixture
  try {
    $tp = "C:\Users\me\.claude\projects\D--x\abc123.jsonl"
    $ptr = Join-Path $fx ".claude\.dad-session.json"
    $c1 = Invoke-HookScript $dg (New-StopPayload $fx "t105-a" $tp)
    Assert ($c1 -eq 2) "dirty fixture Stop exit $c1 (must stay 2)"
    Assert (Test-Path -LiteralPath $ptr) "pointer not written"
    $b = [System.IO.File]::ReadAllBytes($ptr)
    Assert (-not (($b.Length -ge 3) -and ($b[0] -eq 0xEF) -and ($b[1] -eq 0xBB) -and ($b[2] -eq 0xBF))) "pointer has a BOM"
    $raw1 = [System.IO.File]::ReadAllText($ptr)
    $o = $raw1 | ConvertFrom-Json
    $names = @($o.PSObject.Properties | ForEach-Object { $_.Name })
    Assert (($names -join ",") -eq "session_id,transcript_path,first_seen_utc") "keys/order: $($names -join ',')"
    Assert ($o.session_id -eq "t105-a") "session_id $($o.session_id)"
    Assert ($o.transcript_path -eq $tp) "transcript_path $($o.transcript_path)"
    Assert ($o.first_seen_utc -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$') "first_seen_utc format: $($o.first_seen_utc)"
    Start-Sleep -Milliseconds 120
    $c2 = Invoke-HookScript $dg (New-StopPayload $fx "t105-a" $tp)
    Assert ($c2 -eq 2) "second Stop exit $c2"
    Assert ([System.IO.File]::ReadAllText($ptr) -ceq $raw1) "same-session second Stop changed the pointer"
    Start-Sleep -Milliseconds 120
    $tp2 = "C:\other\def456.jsonl"
    $c3 = Invoke-HookScript $dg (New-StopPayload $fx "t105-b" $tp2)
    Assert ($c3 -eq 2) "new-session Stop exit $c3"
    $o2 = [System.IO.File]::ReadAllText($ptr) | ConvertFrom-Json
    Assert (($o2.session_id -eq "t105-b") -and ($o2.transcript_path -eq $tp2)) "different session did not replace the pointer"
    Assert (($o2.first_seen_utc -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$') -and ($o2.first_seen_utc -ne $o.first_seen_utc)) "new session first_seen_utc not fresh"
    $left = @(Get-ChildItem -LiteralPath (Join-Path $fx ".claude") -Force | Where-Object { $_.Name -ne ".dad-session.json" -and $_.Name -match '\.(tmp|bak)$' })
    Assert ($left.Count -eq 0) "leftover tmp/bak: $($left.Name -join ',')"
    # clean fixture still exits 0
    Remove-Item (Join-Path $fx "a.cs") -Force
    $c4 = Invoke-HookScript $dg (New-StopPayload $fx "t105-b" $tp2)
    Assert ($c4 -eq 0) "clean fixture Stop exit $c4 (must stay 0)"
  } finally { Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case "T10.5 (C4b): no pointer for -Check, -Ack, missing transcript_path, missing session_id, stop_hook_active retry" {
  $dg = Join-Path $kit "dad-guard.ps1"
  $fx = New-GuardFixture
  try {
    $ptr = Join-Path $fx ".claude\.dad-session.json"
    $tp = "C:\t\x.jsonl"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $dg -Check -ProjectDir $fx 2>$null | Out-Null
    Assert (-not (Test-Path -LiteralPath $ptr)) "-Check wrote pointer"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $dg -Ack -ProjectDir $fx -Reason "t105" 2>$null | Out-Null
    Assert (-not (Test-Path -LiteralPath $ptr)) "-Ack wrote pointer"
    Remove-Item (Join-Path $fx ".dad-verified") -Force -ErrorAction SilentlyContinue
    [void](Invoke-HookScript $dg (New-StopPayload $fx "t105-nt" ""))
    Assert (-not (Test-Path -LiteralPath $ptr)) "missing transcript_path wrote pointer"
    [void](Invoke-HookScript $dg (New-StopPayload $fx "" $tp))
    Assert (-not (Test-Path -LiteralPath $ptr)) "missing session_id wrote pointer"
    $c = Invoke-HookScript $dg (New-StopPayload $fx "t105-r" $tp $true)
    Assert ($c -eq 0) "retry pass exit $c"
    Assert (-not (Test-Path -LiteralPath $ptr)) "stop_hook_active retry wrote pointer"
  } finally { Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case "T10.5 (C4b): non-DAD dir gets no .claude; .claude occupied by a FILE -> exit code unchanged; .claude/ is gitignored by new-project and upgrade-project" {
  $dg = Join-Path $kit "dad-guard.ps1"
  $nd = New-GatesSandbox
  try {
    & git -C $nd init -q 2>$null | Out-Null
    [void](Invoke-HookScript $dg (New-StopPayload $nd "t105-nd" "C:\t\x.jsonl"))
    Assert (-not (Test-Path -LiteralPath (Join-Path $nd ".claude"))) "non-DAD dir got a .claude"
  } finally { Remove-Item $nd -Recurse -Force -ErrorAction SilentlyContinue }
  $fx = New-GuardFixture
  try {
    [System.IO.File]::WriteAllText((Join-Path $fx ".claude"), "x")
    $c = Invoke-HookScript $dg (New-StopPayload $fx "t105-f" "C:\t\x.jsonl")
    Assert ($c -eq 2) ".claude-as-file changed the block exit to $c"
    Assert ((Get-Item -LiteralPath (Join-Path $fx ".claude")).PSIsContainer -eq $false) ".claude file was clobbered"
  } finally { Remove-Item $fx -Recurse -Force -ErrorAction SilentlyContinue }
  $np = Get-Content -Raw (Join-Path $kit "new-project.ps1")
  Assert ($np -match '"\.claude/"') "new-project.ps1 .gitignore template lacks .claude/"
  $up = Get-Content -Raw (Join-Path $kit "upgrade-project.ps1")
  Assert ($up -match '\$noiseIgnores\s*=\s*@\("\.claude/"\)') "upgrade-project.ps1 does not add .claude/"
}

# ---------------------------------------------------------------- gates log genesis (T9.6, C3d)
Write-Host "-- gates log genesis --" -ForegroundColor Cyan

function New-PriorLog([string]$sb, [string]$name, [int]$n, [string]$d1, [string]$d2) {
  # A predecessor log with $n lines whose first ts is $d1 and last ts is $d2.
  $g = Join-Path $sb "grades"; New-Item -ItemType Directory -Force $g | Out-Null
  $sbld = New-Object System.Text.StringBuilder
  for ($i = 0; $i -lt $n; $i++) {
    $d = if ($i -eq ($n - 1)) { $d2 } else { $d1 }
    [void]$sbld.Append('{"v":1,"ts":"' + $d + 'T10:00:00.000Z","gate":"loop-guard","decision":"block","tool":"Bash","reason":"r","session":"s"}' + "`n")
  }
  [System.IO.File]::WriteAllText((Join-Path $g $name), $sbld.ToString(), (New-Object System.Text.UTF8Encoding($false)))
}
function Add-GateLine([string]$sb, [string]$reason = "x") {
  return (Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Gate", "loop-guard", "-Decision", "block", "-Tool", "Bash", "-Reason", "`"$reason`"", "-Session", "s1"))
}

Test-Case "T9.6 (C3d worked example 1): predecessor of 12,481 lines -> genesis names it exactly; caller's line is line 2" {
  $sb = New-GatesSandbox
  try {
    New-PriorLog $sb "gates-log-2026-04-02.jsonl" 12481 "2026-04-02" "2026-09-29"
    $r = Add-GateLine $sb "first"
    Assert ($r.Exit -eq 0) "append exit $($r.Exit)"
    $lines = @([System.IO.File]::ReadAllLines((Join-Path $sb "grades\gates-log.jsonl")))
    Assert ($lines.Count -eq 2) "expected genesis + 1 caller line, got $($lines.Count)"
    $o = $lines[0] | ConvertFrom-Json
    $want = "log created; prior history in grades/gates-log-2026-04-02.jsonl (12,481 lines, 2026-04-02..2026-09-29)"
    Assert ($o.reason -ceq $want) "genesis reason was [$($o.reason)], wanted [$want]"
    Assert (($lines[1] | ConvertFrom-Json).reason -eq "first") "caller's line is not line 2: $($lines[1])"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.6 (C3d): brand-new sandbox -> 'no prior history' genesis, normal 7-key line, written once, -Query parseable from line 1" {
  $sb = New-GatesSandbox
  try {
    $log = Join-Path $sb "grades\gates-log.jsonl"
    $r = Add-GateLine $sb "one"
    Assert ($r.Exit -eq 0) "append exit $($r.Exit)"
    $lines = @([System.IO.File]::ReadAllLines($log))
    Assert ($lines.Count -eq 2) "expected 2 lines, got $($lines.Count)"
    $o = $lines[0] | ConvertFrom-Json
    Assert ($o.reason -ceq "log created; no prior history found - this log begins here") "genesis reason: [$($o.reason)]"
    $keys = @($o.PSObject.Properties.Name) -join ","
    Assert ($keys -eq "v,ts,gate,decision,tool,reason,session") "genesis keys/order: $keys"
    Assert ($o.v -eq 1) "genesis v != 1"
    Assert ($o.ts -match '^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}\.\d{3}Z$') "genesis ts: $($o.ts)"
    Assert (($o.gate -eq "gates-log") -and ($o.decision -eq "allow") -and ($o.tool -eq "") -and ($o.session -eq "")) "genesis fields: $($lines[0])"
    $r = Add-GateLine $sb "two"
    $lines = @([System.IO.File]::ReadAllLines($log))
    Assert ($lines.Count -eq 3) "second append: expected 3 lines, got $($lines.Count)"
    Assert (@($lines | Where-Object { Test-GenesisLine $_ }).Count -eq 1) "a second genesis was written"
    $q = Invoke-GatesLog @("-ProjectDir", "`"$sb`"", "-Query")
    $ql = @($q.Out -split "`r?`n" | Where-Object { $_ })
    Assert ($ql.Count -eq 3) "-Query returned $($ql.Count) lines, expected 3"
    Assert ($ql[0] -eq $lines[0]) "-Query line 1 is not the verbatim genesis"
    foreach ($l in $ql) { $null = $l | ConvertFrom-Json }
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.6 (C3d): several predecessors -> the newest by name date is named" {
  $sb = New-GatesSandbox
  try {
    New-PriorLog $sb "gates-log-2026-09-01.jsonl" 3 "2026-09-01" "2026-09-02"
    New-PriorLog $sb "gates-log-2026-04-02.jsonl" 5 "2026-04-02" "2026-05-01"
    New-PriorLog $sb "gates-log-2026-07-15.jsonl" 4 "2026-07-15" "2026-08-01"
    # make the OLDEST-by-name file the newest by mtime: the name must win
    (Get-Item (Join-Path $sb "grades\gates-log-2026-04-02.jsonl")).LastWriteTimeUtc = [datetime]::UtcNow.AddDays(1)
    $null = Add-GateLine $sb
    $o = @([System.IO.File]::ReadAllLines((Join-Path $sb "grades\gates-log.jsonl")))[0] | ConvertFrom-Json
    Assert ($o.reason -ceq "log created; prior history in grades/gates-log-2026-09-01.jsonl (3 lines, 2026-09-01..2026-09-02)") "newest by name not chosen: [$($o.reason)]"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.6 (C3d): a live log that already exists (no genesis) gets none inserted" {
  $sb = New-GatesSandbox
  try {
    $g = Join-Path $sb "grades"; New-Item -ItemType Directory -Force $g | Out-Null
    $pre = '{"v":1,"ts":"2026-01-01T00:00:00.000Z","gate":"ratchet","decision":"allow","tool":"","reason":"old","session":"s"}'
    [System.IO.File]::WriteAllText((Join-Path $g "gates-log.jsonl"), $pre + "`n", (New-Object System.Text.UTF8Encoding($false)))
    New-PriorLog $sb "gates-log-2026-04-02.jsonl" 2 "2026-04-02" "2026-04-03"
    $null = Add-GateLine $sb "new"
    $lines = @([System.IO.File]::ReadAllLines((Join-Path $g "gates-log.jsonl")))
    Assert ($lines.Count -eq 2) "expected 2 lines, got $($lines.Count)"
    Assert ($lines[0] -ceq $pre) "line 1 was altered"
    Assert (@($lines | Where-Object { Test-GenesisLine $_ }).Count -eq 0) "a genesis was inserted into an existing log"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.6 (C3d): 2-process burst x5 -> exactly one genesis, and it is line 1" {
  $script = Join-Path $kit "dad-gates-log.ps1"
  for ($rep = 1; $rep -le 5; $rep++) {
    $sb = New-GatesSandbox
    try {
      $n = 3
      $procs = @()
      foreach ($w in @("wa", "wb")) {
        $cmd = "for (`$i = 0; `$i -lt $n; `$i++) { & '$script' -ProjectDir '$sb' -Gate $w -Decision block -Tool Bash -Reason ('r' + `$i) -Session s }"
        $procs += Start-Process powershell -ArgumentList @("-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", ('"' + $cmd + '"')) -PassThru -WindowStyle Hidden
      }
      foreach ($p in $procs) { $p.WaitForExit() }
      $all = @([System.IO.File]::ReadAllLines((Join-Path $sb "grades\gates-log.jsonl")) | Where-Object { $_ })
      Assert ($all.Count -eq (2 * $n + 1)) "burst $rep : expected $(2 * $n + 1) lines, got $($all.Count)"
      Assert (@($all | Where-Object { Test-GenesisLine $_ }).Count -eq 1) "burst $rep : not exactly one genesis"
      Assert (Test-GenesisLine $all[0]) "burst $rep : genesis is not line 1"
    } finally { Remove-Sandbox $sb }
  }
}

Test-Case "T9.6 (C3a-i): creating the gates log leaves ratchet's counts (incl. gradeBytes) unchanged" {
  $sb = New-GatesSandbox
  try {
    New-Item -ItemType Directory -Force (Join-Path $sb "grades") | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $sb "grades\S1_GRADE.md"), "grade card`n")
    $rt = Join-Path $kit "ratchet.ps1"
    $before = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -ProjectDir $sb -Json 2>$null) -join "`n" | ConvertFrom-Json).current
    $null = Add-GateLine $sb
    Assert (Test-Path (Join-Path $sb "grades\gates-log.jsonl")) "log not created"
    $after = ((& powershell -NoProfile -ExecutionPolicy Bypass -File $rt -ProjectDir $sb -Json 2>$null) -join "`n" | ConvertFrom-Json).current
    Assert ($before.gradeBytes -gt 0) "fixture grade card not counted"
    foreach ($k in @("tests","requirements","contracts","stories","tasks","sources","gradeBytes","hasBuildCommand","hasTestCommand")) {
      Assert ($before.$k -eq $after.$k) "ratchet $k changed after log creation: $($before.$k) -> $($after.$k)"
    }
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.2 (characterization): dad-loopguard Unescape-Json replaces \t before \\ (known pre-existing bug; flips when fixed)" {
  $src = Get-Content (Join-Path $kit "dad-loopguard.ps1") -Raw
  $iT = $src.IndexOf(".Replace('\t'")
  $iBs = $src.IndexOf(".Replace('\\'")
  Assert (($iT -ge 0) -and ($iBs -ge 0)) "could not locate the Unescape-Json replacement chain"
  Assert ($iT -lt $iBs) "Unescape-Json now handles \\ before \t - the known bug looks FIXED; update this characterization"
}

# ---------------------------------------------------------------- T9.3: ratchet + close-unit gate-log wiring
function New-CuGateFixture([string]$sb, [string]$buildCmd = "exit 0") {
  $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\tests" | Out-Null
  "# Task map`n`n## Tasks`n`n### [ ] T1.1 - a   (Story S1)`n- **Goal:** x`n`n### [ ] T1.2 - b   (Story S1)`n- **Goal:** y`n`n### [ ] T1.3 - c   (Story S1)`n- **Goal:** z" |
    Set-Content "$p\docs\TASKS.md" -Encoding UTF8
  "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
  "# Project: t`n`n## Build / test`n- Build: ``$buildCmd```n- Test:  ``exit 0``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
  $tests = (1..10 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
  "public class T {`r`n$tests`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
  Push-Location $p
  $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  git init -q; git config core.autocrlf false
  git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
  $ErrorActionPreference = $prev; Pop-Location
  return $p
}
function Get-GL([string]$p, [string]$gate = "") {
  $l = Join-Path $p "grades\gates-log.jsonl"
  if (-not (Test-Path -LiteralPath $l -PathType Leaf)) { return @() }
  $rows = @([System.IO.File]::ReadAllLines($l) | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
  if ($gate) { $rows = @($rows | Where-Object { $_.gate -eq $gate }) }
  return $rows
}
function Invoke-Cu([string]$script, [string]$p, [string[]]$more) {
  $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File $script -ProjectDir $p -NoReindex @more 2>&1 | Out-String)
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}

Test-Case "T9.3 (a): ratchet logs one block line on a shrink and one allow line (with counts) on a clean run" {
  $sb = New-Sandbox
  try {
    $p = New-CuGateFixture $sb
    $r = Join-Path $kit "ratchet.ps1"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Update | Out-Null
    $n0 = @(Get-GL $p "ratchet").Count
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "clean ratchet exit $LASTEXITCODE"
    $l = @(Get-GL $p "ratchet")
    Assert ($l.Count -eq $n0 + 1) "clean run added $($l.Count - $n0) ratchet lines, expected 1"
    Assert ($l[-1].decision -eq "allow") "clean run decision '$($l[-1].decision)'"
    Assert ($l[-1].reason -match '^no shrink \(tests \d+, stories \d+, tasks \d+\)$') "allow reason '$($l[-1].reason)'"
    Assert ($l[-1].reason -match 'tests 10, stories 1, tasks 3') "allow reason counts wrong: '$($l[-1].reason)'"
    # -Json mode also logs exactly once
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p -Json | Out-Null
    Assert (@(Get-GL $p "ratchet").Count -eq $n0 + 2) "-Json clean run did not log exactly once"

    "public class T {`r`n    [Fact]`r`n    public void One() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $n1 = @(Get-GL $p "ratchet").Count
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "shrink exit $LASTEXITCODE"
    $l = @(Get-GL $p "ratchet")
    Assert ($l.Count -eq $n1 + 1) "shrink added $($l.Count - $n1) lines, expected 1"
    Assert ($l[-1].decision -eq "block") "shrink decision '$($l[-1].decision)'"
    Assert ($l[-1].reason -match 'tests: 10->1') "block reason '$($l[-1].reason)'"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.3 (b): close-unit refusals (failing build, unknown id, quoted/newline id) log block; exit codes stay 1" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $cu = Join-Path $kit "close-unit.ps1"
  $sb = New-Sandbox
  try {
    $p = New-CuGateFixture $sb "exit 1"
    $x = Invoke-Cu $cu $p @("-Id","T1.1","-Title","a")
    Assert ($x.Code -eq 1) "failing build exit $($x.Code)"
    $l = @(Get-GL $p "close-unit-refusal")
    Assert ($l.Count -eq 1) "failing build wrote $($l.Count) close-unit-refusal lines"
    Assert ($l[0].decision -eq "block" -and $l[0].reason -match 'T1\.1' -and $l[0].reason -match 'build failed') "build-fail line wrong: $($l[0] | ConvertTo-Json -Compress)"
    Assert ($l[0].tool -eq "" -and $l[0].session -eq "") "tool/session not empty"
  } finally { Remove-Sandbox $sb }
  $sb = New-Sandbox
  try {
    $p = New-CuGateFixture $sb
    $x = Invoke-Cu $cu $p @("-Id","T9.9")
    Assert ($x.Code -eq 1) "unknown id exit $($x.Code)"
    $l = @(Get-GL $p "close-unit-refusal")
    Assert (($l.Count -eq 1) -and ($l[0].decision -eq "block") -and ($l[0].reason -match 'T9\.9 not found')) "unknown-id line wrong (count $($l.Count))"
    # (i) confirm: -SkipVerify + unknown id is unlogged
    $x = Invoke-Cu $cu $p @("-Id","T9.8","-SkipVerify")
    Assert ($x.Code -eq 1) "skipverify unknown id exit $($x.Code)"
    Assert (@(Get-GL $p "close-unit-refusal").Count -eq 1) "(i) -SkipVerify + unknown id was logged"
    # quotes + newline in the refusal reason: still logged, still exit 1, valid JSON line
    $bad = "T`"7`"`nX"
    $x = Invoke-Cu $cu $p @("-Id",$bad)
    Assert ($x.Code -eq 1) "quoted id exit $($x.Code)"
    $l = @(Get-GL $p "close-unit-refusal")
    Assert ($l.Count -eq 2) "quoted/newline refusal was not logged (count $($l.Count))"
    Assert ($l[-1].decision -eq "block" -and $l[-1].reason -match 'not found') "quoted line reason '$($l[-1].reason)'"
    Assert ($l[-1].reason -notmatch "[\r\n]") "reason still contains a newline"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.3 (b): clean close logs allow INTO its own commit; ratchet logs once per close; -SkipVerify logs nothing; -AcceptShrink characterized" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $cu = Join-Path $kit "close-unit.ps1"
  $sb = New-Sandbox
  try {
    $p = New-CuGateFixture $sb
    $x = Invoke-Cu $cu $p @("-Id","T1.1","-Title","a")
    Assert ($x.Code -eq 0) "clean close exit $($x.Code):`n$($x.Out)"
    $l = @(Get-GL $p "close-unit-refusal")
    Assert (($l.Count -eq 1) -and ($l[0].decision -eq "allow") -and ($l[0].reason -eq "clean close: T1.1")) "allow line wrong (count $($l.Count))"
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    $tree = (& git -C $p ls-tree -r --name-only HEAD 2>&1 | Out-String)
    $show = (& git -C $p show --stat --format=%s HEAD 2>&1 | Out-String)
    $status = (& git -C $p status --porcelain 2>&1 | Out-String)
    $ErrorActionPreference = $prev
    Assert ($tree -match 'grades/gates-log\.jsonl') "gates-log.jsonl not in HEAD tree"
    Assert ($show -match 'gates-log\.jsonl') "gates-log.jsonl not in the unit's own commit stat:`n$show"
    Assert ($status -notmatch 'gates-log') "gates-log.jsonl left dirty after the close:`n$status"
    # characterization: with NO baseline yet ratchet measures nothing and logs nothing on the first close
    Assert (@(Get-GL $p "ratchet").Count -eq 0) "first close (no baseline) now logs a ratchet line - update this characterization"
    $x = Invoke-Cu $cu $p @("-Id","T1.2","-Title","b")
    Assert ($x.Code -eq 0) "second close exit $($x.Code)"
    $rat = @(Get-GL $p "ratchet")
    Assert ($rat.Count -eq 1) "ratchet logged $($rat.Count) times for one baselined close (expected exactly 1)"
    Assert ($rat[0].decision -eq "allow") "ratchet line via close-unit decision $($rat[0].decision)"

    # -SkipVerify: no log lines at all (allow path included)
    $before = @(Get-GL $p).Count
    $x = Invoke-Cu $cu $p @("-Id","T1.3","-Title","c","-SkipVerify")
    Assert ($x.Code -eq 0) "skipverify close exit $($x.Code):`n$($x.Out)"
    Assert (@(Get-GL $p).Count -eq $before) "-SkipVerify wrote log lines ($before -> $(@(Get-GL $p).Count))"
  } finally { Remove-Sandbox $sb }

  # (ii) -AcceptShrink characterization: ratchet does not know the flag, so a shrink block line is still written
  $sb = New-Sandbox
  try {
    $p = New-CuGateFixture $sb
    $x = Invoke-Cu $cu $p @("-Id","T1.1","-Title","a")
    Assert ($x.Code -eq 0) "setup close exit $($x.Code)"
    "public class T {`r`n    [Fact]`r`n    public void One() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $x = Invoke-Cu $cu $p @("-Id","T1.2","-Title","b","-AcceptShrink","-Reason","characterization run, reason required since 0.60.0")
    Assert ($x.Code -eq 0) "-AcceptShrink close exit $($x.Code)"
    $rb = @(Get-GL $p "ratchet" | Where-Object { $_.decision -eq "block" })
    Assert ($rb.Count -eq 1) "(ii) characterization changed: ratchet block lines under -AcceptShrink = $($rb.Count) (was 1)"
    $ca = @(Get-GL $p "close-unit-refusal" | Where-Object { $_.reason -eq "clean close: T1.2 - shrink accepted: characterization run, reason required since 0.60.0" })
    Assert ($ca.Count -eq 1) "-AcceptShrink close did not log its clean-close allow"
  } finally { Remove-Sandbox $sb }
}

Test-Case "T9.3: gate-log failure never changes ratchet/close-unit exit codes (helper missing; grades is a file)" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  # helper missing: run a COPY of the kit scripts without dad-gates-log.ps1
  $sb = New-Sandbox
  try {
    $k2 = Join-Path $sb "kit"; New-Item -ItemType Directory -Force $k2 | Out-Null
    Get-ChildItem $kit -File -Filter *.ps1 | Where-Object { $_.Name -ne "dad-gates-log.ps1" } | Copy-Item -Destination $k2
    $p = New-CuGateFixture $sb
    $x = Invoke-Cu (Join-Path $k2 "close-unit.ps1") $p @("-Id","T9.9")
    Assert ($x.Code -eq 1) "helper missing: refusal exit $($x.Code)"
    $x = Invoke-Cu (Join-Path $k2 "close-unit.ps1") $p @("-Id","T1.1","-Title","a")
    Assert ($x.Code -eq 0) "helper missing: clean close exit $($x.Code):`n$($x.Out)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $k2 "ratchet.ps1") -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "helper missing: clean ratchet exit $LASTEXITCODE"
    "public class T {`r`n    [Fact]`r`n    public void One() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $k2 "ratchet.ps1") -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "helper missing: shrink ratchet exit $LASTEXITCODE"
    Assert (@(Get-GL $p).Count -eq 0) "lines appeared with no helper"
  } finally { Remove-Sandbox $sb }
  # grades is a FILE: unwritable log path
  $sb = New-Sandbox
  try {
    $p = New-CuGateFixture $sb
    [System.IO.File]::WriteAllText((Join-Path $p "grades"), "x")
    $x = Invoke-Cu (Join-Path $kit "close-unit.ps1") $p @("-Id","T9.9")
    Assert ($x.Code -eq 1) "grades-file: refusal exit $($x.Code)"
    $x = Invoke-Cu (Join-Path $kit "close-unit.ps1") $p @("-Id","T1.1","-Title","a")
    Assert ($x.Code -eq 0) "grades-file: clean close exit $($x.Code):`n$($x.Out)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "ratchet.ps1") -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "grades-file: clean ratchet exit $LASTEXITCODE"
    "public class T {`r`n    [Fact]`r`n    public void One() { }`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "ratchet.ps1") -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "grades-file: shrink ratchet exit $LASTEXITCODE"
  } finally { Remove-Sandbox $sb }
}

# ---------------------------------------------------------------- C3a adjacent globs stay narrow (T9.7)
function Get-RatchetGradeFilterProblem([string]$text) {
  # Finds the grade-card byte total (Get-ChildItem ... -Filter X ... $gradeBytes) and requires X = *_GRADE.md.
  $m = [regex]::Matches($text, '(?m)^[^#\r\n]*\$gradeBytes\s*=.*$')
  if ($m.Count -eq 0) { return "no gradeBytes assignment found in ratchet.ps1" }
  foreach ($x in $m) {
    if ($x.Value -match 'Get-ChildItem') {
      if ($x.Value -match '-Filter\s+\*_GRADE\.md(\s|\))') { return $null }
      return "ratchet.ps1 gradeBytes no longer uses the narrow -Filter *_GRADE.md: widening it to all of grades/ would put gates-log.jsonl in the byte total, so a deliberate manual roll (C3d) would read as a SHRINK and REFUSE the next close (R28)"
    }
  }
  return "no Get-ChildItem grade-card total found for gradeBytes in ratchet.ps1"
}
function Get-GuardCodeExtProblem([string]$text) {
  $lines = $text -split "\r?\n"
  $start = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -match '^\s*\$codeExt\s*=\s*@\(') { $start = $i; break } }
  if ($start -lt 0) { return "no `$codeExt list found in dad-guard.ps1" }
  $exts = New-Object System.Collections.Generic.List[string]
  for ($i = $start; $i -lt $lines.Count; $i++) {
    $code = ($lines[$i] -replace '^\s*#.*$', '') -replace '\s#.*$', ''
    foreach ($q in [regex]::Matches($code, '"(\.[^"]*)"')) { $exts.Add($q.Groups[1].Value.ToLowerInvariant()) }
    if ($code -match '\)\s*$') { break }
  }
  if ($exts -notcontains ".json") { return "dad-guard.ps1 `$codeExt no longer lists .json (list parse sanity check failed)" }
  if ($exts -contains ".jsonl") { return "dad-guard.ps1 `$codeExt now lists .jsonl: that creates a feedback loop in which the Stop hook blocks on the gate-log line it just wrote, on the very turn it reports (C3a/R22)" }
  if ($text -notmatch '\$codeExt\s+-(not)?contains\s+\[System\.IO\.Path\]::GetExtension\(') { return "dad-guard.ps1 no longer matches `$codeExt on GetExtension (exact extension match is what keeps .jsonl out)" }
  return $null
}
Write-Host "-- C3a adjacent globs (T9.7) --"
Test-Case "C3a: ratchet.ps1 grade-card total keeps narrow -Filter *_GRADE.md (gates-log.jsonl excluded)" {
  $t = [System.IO.File]::ReadAllText((Join-Path $kit "ratchet.ps1"))
  $r = Get-RatchetGradeFilterProblem $t
  Assert ($null -eq $r) $r
  # prove the check FAILS when widened (in-memory copy; real script never touched)
  $wide = $t -replace '-Filter\s+\*_GRADE\.md', '-Filter *.md'
  Assert ($wide -ne $t) "widen mutation did not change the text (check is not anchored to the real filter)"
  Assert ($null -ne (Get-RatchetGradeFilterProblem $wide)) "check did NOT fail when the filter was widened to *.md"
}
Test-Case "C3a: dad-guard.ps1 keeps .jsonl out of `$codeExt (no Stop-hook feedback loop)" {
  $t = [System.IO.File]::ReadAllText((Join-Path $kit "dad-guard.ps1"))
  $r = Get-GuardCodeExtProblem $t
  Assert ($null -eq $r) $r
  $wide = $t -replace '(\$codeExt\s*=\s*@\()', '$1".jsonl",'
  Assert ($wide -ne $t) "widen mutation did not change the text"
  Assert ($null -ne (Get-GuardCodeExtProblem $wide)) "check did NOT fail when .jsonl was added to `$codeExt"
}

# ---------------------------------------------------------------- run summary (T10.1, C4)
Write-Host "-- run summary (dad-run-summary) --" -ForegroundColor Cyan

function Invoke-RunSummary([string[]]$ArgList) {
  $so = [System.IO.Path]::GetTempFileName(); $se = [System.IO.Path]::GetTempFileName()
  try {
    $a = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ('"' + (Join-Path $kit "dad-run-summary.ps1") + '"')) + $ArgList
    $pr = Start-Process powershell -ArgumentList $a -Wait -PassThru -NoNewWindow -RedirectStandardOutput $so -RedirectStandardError $se
    return [pscustomobject]@{ Exit = $pr.ExitCode; Out = [System.IO.File]::ReadAllText($so); Err = [System.IO.File]::ReadAllText($se) }
  } finally { Remove-Item $so, $se -Force -ErrorAction SilentlyContinue }
}
function Get-RsLine([string]$out, [string]$label) {
  return @($out -split "`r?`n" | Where-Object { $_ -match ('^\[run-summary\] ' + [regex]::Escape($label) + ':') })
}
function Invoke-RsGit([string]$dir, [string[]]$gitArgs) {
  $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  try { $o = @(& git -C $dir -c core.autocrlf=false -c user.name=t -c user.email=t@example.com @gitArgs 2>&1) } finally { $ErrorActionPreference = $old }
  return $o
}
function Write-RsFile([string]$dir, [string]$rel, [string]$text) {
  $full = Join-Path $dir $rel
  New-Item -ItemType Directory -Force (Split-Path $full -Parent) | Out-Null
  [System.IO.File]::WriteAllText($full, $text, (New-Object System.Text.UTF8Encoding($false)))
}
function Add-RsGateLine([string]$dir, [string]$gate, [string]$decision, [string]$reason) {
  $a = @("-NoProfile", "-ExecutionPolicy", "Bypass", "-File", ('"' + (Join-Path $kit "dad-gates-log.ps1") + '"'),
         "-ProjectDir", ('"' + $dir + '"'), "-Gate", $gate, "-Decision", $decision, "-Tool", '""', "-Reason", ('"' + $reason + '"'), "-Session", "rs1")
  $pr = Start-Process powershell -ArgumentList $a -Wait -PassThru -NoNewWindow
  if ($pr.ExitCode -ne 0) { throw "dad-gates-log append exit $($pr.ExitCode)" }
}
# Fixture: baseline commit dated 2h ago; 11 distinct files committed after it; 3 uncommitted (2 tracked-modified,
# 1 untracked); docs\DESIGN.md is LOCKED with an empty Contracts section and no Security review header, so
# doc-stats -Findings reports 2 [design] findings. grades/ and .claude/ are excluded via .git/info/exclude
# (unless -TrackLog: then the genesis-only gate log is COMMITTED in the baseline and only .claude is excluded).
# Gate log: genesis + 1 block + 2 armed + 1 non-armed allow ("clean close: T1.1").
function New-RsFixture([switch]$TrackLog) {
  $d = New-Sandbox
  $utc2h = (Get-Date).ToUniversalTime().AddHours(-2).ToString("yyyy-MM-ddTHH:mm:ss") + "Z"
  Invoke-RsGit $d @("init", "-q") | Out-Null
  $ex = if ($TrackLog) { ".claude/`n" } else { "grades/`n.claude/`n" }
  [System.IO.File]::WriteAllText((Join-Path $d ".git\info\exclude"), $ex, (New-Object System.Text.UTF8Encoding($false)))
  Write-RsFile $d "base.txt" "base`n"
  Write-RsFile $d "tracked1.txt" "one`n"
  Write-RsFile $d "tracked2.txt" "two`n"
  Write-RsFile $d "docs\DESIGN.md" "# Design`n`nStatus: LOCKED`n`n## Contracts`n`n(none pinned)`n"
  if ($TrackLog) { Add-RsGateLine $d "gates-log" "allow" "seed genesis" }
  $env:GIT_AUTHOR_DATE = $utc2h; $env:GIT_COMMITTER_DATE = $utc2h
  try {
    Invoke-RsGit $d @("add", "-A") | Out-Null
    Invoke-RsGit $d @("commit", "-q", "-m", "baseline") | Out-Null
  } finally { Remove-Item Env:\GIT_AUTHOR_DATE, Env:\GIT_COMMITTER_DATE -ErrorAction SilentlyContinue }
  $base = [string](@(Invoke-RsGit $d @("rev-parse", "HEAD"))[0])
  1..11 | ForEach-Object { Write-RsFile $d ("c{0:00}.txt" -f $_) "c$_`n" }
  Invoke-RsGit $d @("add", "-A") | Out-Null
  Invoke-RsGit $d @("commit", "-q", "-m", "eleven files") | Out-Null
  Write-RsFile $d "tracked1.txt" "one modified`n"
  Write-RsFile $d "tracked2.txt" "two modified`n"
  Write-RsFile $d "untracked-new.txt" "new`n"
  Add-RsGateLine $d "loop-guard" "block" "blocked once"
  Add-RsGateLine $d "dad-guard" "allow" "armed"
  Add-RsGateLine $d "dad-guard" "allow" "armed"
  Add-RsGateLine $d "close-unit" "allow" "clean close: T1.1"
  return [pscustomobject]@{ Dir = $d; Base = $base; Start1h = ((Get-Date).ToUniversalTime().AddHours(-1).ToString("yyyy-MM-ddTHH:mm:ss") + "Z") }
}
function Write-RsSession([string]$dir, [string]$transcript) {
  $o = [ordered]@{ session_id = "s1"; first_seen_utc = (Get-Date).ToUniversalTime().AddHours(-1).ToString("yyyy-MM-ddTHH:mm:ss.fffZ") }
  if ($transcript) { $o["transcript_path"] = $transcript }
  Write-RsFile $dir ".claude\.dad-session.json" (($o | ConvertTo-Json))
}
function Get-RsOverrideArgs($fx) { return @("-ProjectDir", ('"' + $fx.Dir + '"'), "-SinceCommit", $fx.Base, "-StartTime", $fx.Start1h) }

Test-Case "dad-run-summary: acceptance scenario (14 files 11+3, gate 1 block 2 armed, findings, tokens reason, every figure has (source:)" {
  $fx = New-RsFixture
  try {
    $r = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    Assert ($r.Exit -eq 0) "exit $($r.Exit); stderr: $($r.Err)"
    Assert ($r.Out -match 'files touched: 14 \(11 committed, 3 uncommitted\)') "files touched line wrong:`n$($r.Out)"
    Assert ($r.Out -match 'gate interventions: 1 block, 2 armed') "gate interventions line wrong (genesis or non-armed allow counted?):`n$($r.Out)"
    Assert (@(Get-RsLine $r.Out "findings").Count -eq 1) "no findings line:`n$($r.Out)"
    $tk = @(Get-RsLine $r.Out "tokens")
    Assert ($tk.Count -eq 1) "no tokens line"
    Assert ($tk[0] -match 'not available \(.{8,}\)') "tokens line does not name a reason: $($tk[0])"
    $fig = @($r.Out -split "`r?`n" | Where-Object { $_ -match '^\[run-summary\] (wall-clock|files touched|findings|gate interventions): \d' })
    Assert ($fig.Count -eq 4) "expected 4 numeric figure lines, got $($fig.Count):`n$($r.Out)"
    foreach ($l in $fig) { Assert ($l -match '\(source:') "numeric figure without (source: -> $l" }
    Assert ($r.Out -match 'caller-supplied') "override labels do not say caller-supplied"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: findings figure equals a direct count of [tag] lines from doc-stats -Findings (and 2 seeded)" {
  $fx = New-RsFixture
  try {
    $old = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    try { $ds = @(& powershell.exe -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $fx.Dir -Findings 2>$null) } finally { $ErrorActionPreference = $old }
    $direct = @($ds | Where-Object { ([string]$_) -match '^\s*\[[a-z]+\]' }).Count
    Assert ($direct -ge 2) "fixture did not seed 2 findings (direct count $direct): $($ds -join ' | ')"
    $r = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    $fl = @(Get-RsLine $r.Out "findings")
    Assert ($fl.Count -eq 1 -and $fl[0] -match ('^\[run-summary\] findings: ' + $direct + '\s')) "findings line != direct count $direct : $($fl -join ' / ')"
    Assert ($fl[0] -match '\(source:') "findings line lacks (source:"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: overrides omitted + .dad-session.json -> same figures, labels say session start, no error" {
  $fx = New-RsFixture
  try {
    $a = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    Write-RsSession $fx.Dir ""
    $b = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'))
    Assert ($b.Exit -eq 0) "exit $($b.Exit); stderr: $($b.Err)"
    Assert ([string]::IsNullOrWhiteSpace($b.Err)) "stderr not empty: $($b.Err)"
    foreach ($lab in @("files touched", "findings", "gate interventions")) {
      $va = (@(Get-RsLine $a.Out $lab)[0] -replace '\s*\(source:.*$', '')
      $vb = (@(Get-RsLine $b.Out $lab)[0] -replace '\s*\(source:.*$', '')
      Assert ($va -eq $vb) "$lab figure differs: override [$va] vs session [$vb]"
    }
    foreach ($lab in @("wall-clock", "files touched", "gate interventions")) {
      $l = @(Get-RsLine $b.Out $lab)[0]
      Assert ($l -match 'session start') "$lab label does not say session start: $l"
    }
    Assert ($b.Out -match 'files touched: 14 \(11 committed, 3 uncommitted\)') "session-derived files touched wrong:`n$($b.Out)"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: neither overrides nor session file -> labelled 'not available (no window', exit 0, no crash" {
  $fx = New-RsFixture
  try {
    $r = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'))
    Assert ($r.Exit -eq 0) "exit $($r.Exit); stderr: $($r.Err)"
    foreach ($lab in @("wall-clock", "files touched", "gate interventions")) {
      $l = @(Get-RsLine $r.Out $lab)
      Assert ($l.Count -eq 1 -and $l[0] -match 'not available \(no window') "$lab not labelled 'not available (no window': $($l -join ' / ')"
    }
    Assert (@(Get-RsLine $r.Out "tokens").Count -eq 1) "tokens line missing"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: a path both committed and dirty is counted once" {
  $fx = New-RsFixture
  try {
    Write-RsFile $fx.Dir "c01.txt" "c1 dirtied again`n"   # committed in the range AND now modified
    $r = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    Assert ($r.Out -match 'files touched: 14 \(11 committed, 3 uncommitted\)') "duplicate path double-counted (want 14 = 11+3):`n$($r.Out)"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: a COMMITTED gates-log.jsonl that is dirty counts as one uncommitted file" {
  $fx = New-RsFixture -TrackLog
  try {
    $r = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    Assert ($r.Exit -eq 0) "exit $($r.Exit)"
    Assert ($r.Out -match 'files touched: 15 \(11 committed, 4 uncommitted\)') "dirty tracked gate log not counted as one uncommitted file:`n$($r.Out)"
    Assert ($r.Out -match 'gate interventions: 1 block, 2 armed') "gate counts wrong with tracked log:`n$($r.Out)"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: gate log window excludes lines older than the window start" {
  $fx = New-RsFixture
  try {
    $log = Join-Path $fx.Dir "grades\gates-log.jsonl"
    $old = '{"v":1,"ts":"2020-01-01T00:00:00.000Z","gate":"loop-guard","decision":"block","tool":"","reason":"ancient","session":"x"}' + "`n" +
           '{"v":1,"ts":"2020-01-01T00:00:01.000Z","gate":"dad-guard","decision":"allow","tool":"","reason":"armed","session":"x"}' + "`n"
    [System.IO.File]::AppendAllText($log, $old, (New-Object System.Text.UTF8Encoding($false)))
    $r = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    Assert ($r.Out -match 'gate interventions: 1 block, 2 armed') "old lines leaked into the window:`n$($r.Out)"
    # and a start time before them DOES include them (proves the lines are seen at all)
    $r2 = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'), "-SinceCommit", $fx.Base, "-StartTime", "2019-12-31T00:00:00Z")
    Assert ($r2.Out -match 'gate interventions: 2 block, 3 armed') "wide window did not include the 2020 lines:`n$($r2.Out)"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: tokens has three reasoned states; 'does not expose' never appears (output or source)" {
  $fx = New-RsFixture
  try {
    $args1 = Get-RsOverrideArgs $fx
    $r1 = Invoke-RunSummary $args1                       # no pointer
    $t1 = @(Get-RsLine $r1.Out "tokens")[0]
    Assert ($t1 -match 'not available \(.*(no session pointer|absent)') "state 1 (no pointer) reason missing: $t1"
    $missing = Join-Path $fx.Dir "no-such-transcript.jsonl"
    Write-RsSession $fx.Dir $missing                     # pointer, transcript missing
    $r2 = Invoke-RunSummary $args1
    $t2 = @(Get-RsLine $r2.Out "tokens")[0]
    Assert ($t2 -match 'not available \(.*missing') "state 2 (missing transcript) reason missing: $t2"
    $real = Join-Path $fx.Dir "transcript.jsonl"
    Write-RsFile $fx.Dir "transcript.jsonl" ('{"type":"user"}' + "`n")
    Write-RsSession $fx.Dir $real                        # transcript exists
    $r3 = Invoke-RunSummary $args1
    $t3 = @(Get-RsLine $r3.Out "tokens")[0]
    Assert ($t3 -match 'not available \(.*\)|tokens: \d') "state 3 (transcript exists) neither a figure nor a reasoned fallback: $t3"
    Assert ($t3 -ne $t1 -and $t3 -ne $t2) "state 3 line identical to another state: $t3"
    foreach ($o in @($r1.Out, $r2.Out, $r3.Out)) { Assert ($o -notmatch '(?i)does not expose') "superseded phrase in output: $o" }
    $src = [System.IO.File]::ReadAllText((Join-Path $kit "dad-run-summary.ps1"))
    Assert ($src -notmatch '(?i)does not expose') "superseded phrase 'does not expose' is in dad-run-summary.ps1"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: tokens measured branch dedupes by message.id, windows, and names source+version; unmeasured model falls back (T10.6)" {
  $fx = New-RsFixture
  try {
    $a = '{"type":"assistant","version":"2.1.285","sessionId":"s1","timestamp":"{T}","message":{"id":"{I}","model":"{M}","usage":{"input_tokens":{X},"output_tokens":{Y},"cache_read_input_tokens":{Z}}}}'
    $now = (Get-Date).ToUniversalTime()
    function Mk($id, $model, $x, $y, $z, $t) { return $a.Replace("{T}", $t.ToString("yyyy-MM-ddTHH:mm:ss.fffZ")).Replace("{I}", $id).Replace("{M}", $model).Replace("{X}", "$x").Replace("{Y}", "$y").Replace("{Z}", "$z") }
    $lines = @((Mk "old" "claude-sonnet-5-5" 900 900 900 $now.AddHours(-3)), (Mk "m1" "claude-sonnet-5-5" 10 20 1000 $now.AddMinutes(-30)),
               (Mk "m1" "claude-sonnet-5-5" 10 20 1000 $now.AddMinutes(-30)), (Mk "m2" "claude-sonnet-5-5" 5 7 2000 $now.AddMinutes(-20)))
    Write-RsFile $fx.Dir "t.jsonl" (($lines -join "`n") + "`n")
    Write-RsFile $fx.Dir "u.jsonl" ((Mk "z" "some-other-model" 1 1 1 $now.AddMinutes(-5)) + "`n")
    $r = Invoke-RunSummary ((Get-RsOverrideArgs $fx) + @("-TranscriptPath", ('"' + (Join-Path $fx.Dir "t.jsonl") + '"')))
    $t = @(Get-RsLine $r.Out "tokens")[0]
    Assert ($t -match 'tokens: 15 in / 27 out / 3,000 cache read\s+\(source: transcript t\.jsonl, 2 assistant entries, Claude Code \d') "measured line wrong (dedupe/window/source): $t"
    $r2 = Invoke-RunSummary ((Get-RsOverrideArgs $fx) + @("-TranscriptPath", ('"' + (Join-Path $fx.Dir "u.jsonl") + '"')))
    $t2 = @(Get-RsLine $r2.Out "tokens")[0]
    Assert ($t2 -match 'not available \(backend UNMEASURED') "unmeasured model did not fall back with a reason: $t2"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: the stamped Claude Code version constant cannot drift from DESIGN C4a (T10.6, C2f device)" {
  $src = [System.IO.File]::ReadAllText((Join-Path $kit "dad-run-summary.ps1"))
  $m = [regex]::Match($src, '\$MeasuredClaudeCodeVersion\s*=\s*"([0-9][0-9.]*)"')
  Assert $m.Success "dad-run-summary.ps1 has no `$MeasuredClaudeCodeVersion constant (C4a requires one)"
  $design = [System.IO.File]::ReadAllText((Join-Path $kit "docs\DESIGN.md"))
  $c4a = [regex]::Match($design, '(?s)#### C4a:.*?(?=\r?\n#### C4b:)')
  Assert $c4a.Success "DESIGN.md has no C4a section"
  $d = [regex]::Match($c4a.Value, 'MEASURED\s+\d{4}-\d{2}-\d{2}\s+against\s+Claude\s+Code\s+([0-9][0-9.]*)')
  if ($d.Success) {
    Assert ($m.Groups[1].Value -eq $d.Groups[1].Value) "dad-run-summary.ps1 says Claude Code $($m.Groups[1].Value) but DESIGN C4a is stamped $($d.Groups[1].Value) - re-measure, then update BOTH"
  } else {
    # PENDING (T10.6): C4a is LOCKED and does not yet carry a 'MEASURED <date> against Claude Code <version>'
    # line; that is a /design amendment. Until it lands this case only checks the constant is well-formed
    # and FAILS the moment the stamp appears and differs - then the comparison above takes over.
    Write-Host "    (pending: DESIGN C4a has no 'MEASURED <date> against Claude Code <version>' stamp yet - /design amendment)" -ForegroundColor Yellow
  }
}

# ---- T10.6 hardening: measured-tokens branch (C4a) ----
function New-RsEntry([string]$type, [string]$id, [string]$model, $usage, [string]$ts, [switch]$NoStamp) {
  $st = if ($NoStamp) { "" } else { '"version":"2.1.285","sessionId":"s1",' }
  $u = if ($null -ne $usage) { ',"usage":{' + $usage + '}' } else { "" }
  return ('{"type":"' + $type + '",' + $st + '"timestamp":"' + $ts + '","message":{"id":"' + $id + '","model":"' + $model + '"' + $u + '}}')
}
function Get-RsTokenLine($fx, [string]$file, [string]$start = "2026-01-01T12:00:00Z") {
  $r = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'), "-SinceCommit", $fx.Base, "-StartTime", $start, "-TranscriptPath", ('"' + (Join-Path $fx.Dir $file) + '"'))
  return [pscustomobject]@{ R = $r; Line = [string]@(Get-RsLine $r.Out "tokens")[0] }
}
function Get-RsSnap($d) {
  return (@(Get-ChildItem $d -Recurse -File -Force -ErrorAction SilentlyContinue | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } | Sort-Object FullName | ForEach-Object { $_.FullName + "|" + $_.Length + "|" + (Get-FileHash $_.FullName).Hash }) -join "`n")
}

Test-Case "dad-run-summary: tokens dedupe (3x identical, growing output = max), window boundary, absent cache_read, synthetic/user/corrupt/usage-less skipped, read-only (T10.6)" {
  $fx = New-RsFixture
  try {
    $c = "claude-sonnet-5-5"
    $L = @(
      (New-RsEntry "assistant" "before" $c '"input_tokens":900,"output_tokens":900,"cache_read_input_tokens":900' "2026-01-01T11:59:59.999Z"),
      (New-RsEntry "assistant" "eq"     $c '"input_tokens":1,"output_tokens":2,"cache_read_input_tokens":3' "2026-01-01T12:00:00.000Z"),
      (New-RsEntry "assistant" "a1"     $c '"input_tokens":10,"output_tokens":20,"cache_read_input_tokens":1000' "2026-01-01T12:00:05.000Z"),
      (New-RsEntry "assistant" "a1"     $c '"input_tokens":10,"output_tokens":20,"cache_read_input_tokens":1000' "2026-01-01T12:00:05.000Z"),
      '{"type":"assistant","version":"2.1.285","sessionId":"s1","timestamp":"2026-01-01T12:00:06.000Z","message":{"id":"broken","model":"claude-sonnet-5-5","usage":{"input_tokens":99,',
      (New-RsEntry "assistant" "a1"     $c '"input_tokens":10,"output_tokens":20,"cache_read_input_tokens":1000' "2026-01-01T12:00:05.000Z"),
      (New-RsEntry "assistant" "g"      $c '"input_tokens":4,"output_tokens":5' "2026-01-01T12:00:10.000Z"),
      (New-RsEntry "assistant" "g"      $c '"input_tokens":4,"output_tokens":12,"cache_read_input_tokens":50' "2026-01-01T12:00:10.000Z"),
      (New-RsEntry "assistant" "g"      $c '"input_tokens":4,"output_tokens":30,"cache_read_input_tokens":50' "2026-01-01T12:00:10.000Z"),
      (New-RsEntry "assistant" "nc"     $c '"input_tokens":2,"output_tokens":3' "2026-01-01T12:00:11.000Z"),
      (New-RsEntry "assistant" "syn"    "<synthetic>" '"input_tokens":7777,"output_tokens":7777,"cache_read_input_tokens":7777' "2026-01-01T12:00:12.000Z"),
      (New-RsEntry "user"      "usr"    $c '"input_tokens":5555,"output_tokens":5555' "2026-01-01T12:00:13.000Z"),
      (New-RsEntry "assistant" "nou"    $c $null "2026-01-01T12:00:14.000Z"),
      'this line is not json at all'
    )
    Write-RsFile $fx.Dir "t.jsonl" (($L -join "`n") + "`n")
    $before = Get-RsSnap $fx.Dir
    $x = Get-RsTokenLine $fx "t.jsonl"
    Assert ($x.R.Exit -eq 0) "exit $($x.R.Exit) with corrupt lines; stderr: $($x.R.Err)"
    # eq + a1 + g + nc = 4 messages: in 1+10+4+2=17, out 2+20+30+3=55, cache 3+1000+50+0=1053
    Assert ($x.Line -match 'tokens: 17 in / 55 out / 1,053 cache read') "wrong totals (want 17/55/1,053): $($x.Line)"
    Assert ($x.Line -match 'source: transcript t\.jsonl, 4 assistant entries, Claude Code 2\.1\.285') "label wrong (file/count/version): $($x.Line)"
    Assert ($x.Line -notmatch '\(local model\)') "cloud model labelled local: $($x.Line)"
    $after = Get-RsSnap $fx.Dir
    Assert ($before -eq $after) "run-summary modified files in the project dir (must be read-only)"
    $y = Get-RsTokenLine $fx "t.jsonl" "2026-01-01T12:00:06Z"
    Assert ($y.Line -match 'tokens: 6 in / 33 out / 50 cache read' -and $y.Line -match ', 2 assistant entries,') "later window wrong (want g+nc = 6/33/50, 2 entries): $($y.Line)"
    $z = Get-RsTokenLine $fx "t.jsonl" "2026-01-01T12:00:05Z"
    Assert ($z.Line -match 'tokens: 16 in / 53 out / 1,050 cache read') "boundary (a1 at exactly window start) not included once: $($z.Line)"
    $w = Get-RsTokenLine $fx "t.jsonl" "2027-01-01T00:00:00Z"
    Assert ($w.R.Exit -eq 0 -and $w.Line -match 'not available \(transcript has no assistant entries at or after window start') "empty window fallback wrong: $($w.Line)"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: tokens label picks the right version constant for cloud vs local -cc model; unknown model UNMEASURED; no version/sessionId -> not-a-Claude-Code-transcript; no bare 'not available' (T10.6)" {
  $fx = New-RsFixture
  try {
    $mj = [System.IO.File]::ReadAllText((Join-Path $kit "models.json"))
    $ln = [regex]::Match($mj, '"name"\s*:\s*"([^"]+-cc)"').Groups[1].Value
    Assert ($ln) "no -cc model name found in models.json"
    $src = [System.IO.File]::ReadAllText((Join-Path $kit "dad-run-summary.ps1"))
    $vc = [regex]::Match($src, '\$MeasuredClaudeCodeVersion\s*=\s*"([0-9][0-9.]*)"').Groups[1].Value
    $vl = [regex]::Match($src, '\$MeasuredLocalClaudeCodeVersion\s*=\s*"([0-9][0-9.]*)"').Groups[1].Value
    Assert ($vc -and $vl -and $vc -ne $vl) "cloud/local version constants missing or identical ($vc / $vl)"
    $ts = "2026-01-01T12:30:00.000Z"; $u = '"input_tokens":3,"output_tokens":4,"cache_read_input_tokens":5'
    Write-RsFile $fx.Dir "cloud.jsonl" ((New-RsEntry "assistant" "c1" "claude-opus-5-5" $u $ts) + "`n")
    Write-RsFile $fx.Dir "local.jsonl" ((New-RsEntry "assistant" "l1" $ln $u $ts) + "`n")
    Write-RsFile $fx.Dir "unk.jsonl"   ((New-RsEntry "assistant" "u1" "mystery-model-9" $u $ts) + "`n")
    Write-RsFile $fx.Dir "foreign.jsonl" ((New-RsEntry "assistant" "f1" "claude-opus-5-5" $u $ts -NoStamp) + "`n")
    Write-RsFile $fx.Dir "empty.jsonl" ""
    $all = @()
    $c = Get-RsTokenLine $fx "cloud.jsonl";  $all += $c
    Assert ($c.Line -match 'tokens: 3 in / 4 out / 5 cache read' -and $c.Line -match ('source: transcript cloud\.jsonl, 1 assistant entries, Claude Code ' + [regex]::Escape($vc) + '\)?\s*$') -and $c.Line -notmatch [regex]::Escape($vl)) "cloud label wrong (want $vc only): $($c.Line)"
    $l = Get-RsTokenLine $fx "local.jsonl";  $all += $l
    Assert ($l.Line -match 'tokens: 3 in / 4 out / 5 cache read' -and $l.Line -match ('Claude Code ' + [regex]::Escape($vl) + ' \(local model\)') -and $l.Line -notmatch ('Claude Code ' + [regex]::Escape($vc) + '\b')) "local label wrong for $ln (want $vl local only): $($l.Line)"
    $k = Get-RsTokenLine $fx "unk.jsonl";    $all += $k
    Assert ($k.Line -match 'not available \(backend UNMEASURED for model mystery-model-9') "unknown model line wrong: $($k.Line)"
    Assert ($k.Line -notmatch 'tokens: \d') "unknown model printed a number: $($k.Line)"
    $f = Get-RsTokenLine $fx "foreign.jsonl"; $all += $f
    Assert ($f.Line -match 'not available \(transcript is not a Claude Code transcript') "no version/sessionId fallback wrong: $($f.Line)"
    $e = Get-RsTokenLine $fx "empty.jsonl";  $all += $e
    $m = Get-RsTokenLine $fx "nope.jsonl";   $all += $m
    $nw = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'), "-TranscriptPath", ('"' + (Join-Path $fx.Dir "cloud.jsonl") + '"'))
    $all += [pscustomobject]@{ R = $nw; Line = [string]@(Get-RsLine $nw.Out "tokens")[0] }
    foreach ($a in $all) {
      Assert ($a.R.Exit -eq 0) "exit $($a.R.Exit) (want 0): $($a.Line)"
      Assert ($a.Line) "no tokens line emitted"
      Assert ($a.Line -notmatch '(?i)does not expose') "superseded phrase: $($a.Line)"
      if ($a.Line -match 'tokens: not available') {
        Assert ($a.Line -match 'not available \([^)\s][^)]{9,}\)') "fallback without a named reason: $($a.Line)"
      } else { Assert ($a.Line -match 'tokens: \d' -and $a.Line -match '\(source: transcript ') "figure without source: $($a.Line)" }
    }
    Assert ($e.Line -match 'not available \(transcript has no assistant entries') "empty transcript reason wrong: $($e.Line)"
    Assert ($m.Line -match 'not available \(transcript path recorded but file missing') "missing transcript reason wrong: $($m.Line)"
    Assert ($nw.Out -match 'tokens: not available \(no window') "no-window reason wrong: $($nw.Out)"
    $bare = @($src -split "`r?`n" | Where-Object { $_ -match 'Emit "tokens" "not available"' -or $_ -match 'Emit "tokens" "not available\s*"' })
    Assert ($bare.Count -eq 0) "script emits a bare 'not available': $($bare -join ' | ')"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: tokens branch streams the transcript (code inspection) and a 20k-entry transcript finishes in < 20 s (T10.6)" {
  $src = [System.IO.File]::ReadAllText((Join-Path $kit "dad-run-summary.ps1"))
  $fn = [regex]::Match($src, '(?s)function Get-TranscriptTokens.*?\r?\ntry \{')
  Assert $fn.Success "Get-TranscriptTokens not found"
  Assert ($fn.Value -match 'StreamReader|ReadLines') "Get-TranscriptTokens does not stream (no StreamReader/ReadLines)"
  Assert ($fn.Value -notmatch 'ReadAllText|ReadAllLines|Get-Content') "Get-TranscriptTokens loads the whole transcript (ReadAllText/ReadAllLines/Get-Content)"
  $fx = New-RsFixture
  try {
    $sb = New-Object System.Text.StringBuilder
    for ($i = 0; $i -lt 20000; $i++) {
      [void]$sb.Append((New-RsEntry "assistant" ("id$i") "claude-sonnet-5-5" '"input_tokens":1,"output_tokens":2,"cache_read_input_tokens":3' "2026-01-01T13:00:00.000Z")).Append("`n")
      if ($i % 5000 -eq 2500) { [void]$sb.Append("{ corrupt partial line`n") }
    }
    Write-RsFile $fx.Dir "big.jsonl" $sb.ToString()
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $x = Get-RsTokenLine $fx "big.jsonl"
    $sw.Stop()
    Assert ($x.R.Exit -eq 0) "exit $($x.R.Exit) on big transcript"
    Assert ($x.Line -match 'tokens: 20,000 in / 40,000 out / 60,000 cache read' -and $x.Line -match '20000 assistant entries') "big transcript totals wrong: $($x.Line)"
    Assert ($sw.Elapsed.TotalSeconds -lt 20) "20k-entry transcript took $([int]$sw.Elapsed.TotalSeconds) s (limit 20)"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: exit 2 for a nonexistent -ProjectDir, exit 0 otherwise" {
  $r = Invoke-RunSummary @("-ProjectDir", ('"' + (Join-Path $env:TEMP ("dadkit_nope_" + [guid]::NewGuid().ToString("N"))) + '"'))
  Assert ($r.Exit -eq 2) "nonexistent -ProjectDir exit $($r.Exit), want 2"
  Assert ($r.Err -match 'does not exist') "no loud error on stderr: $($r.Err)"
  $d = New-Sandbox   # not even a git repo: still exit 0
  try {
    $r2 = Invoke-RunSummary @("-ProjectDir", ('"' + $d + '"'))
    Assert ($r2.Exit -eq 0) "plain empty dir exit $($r2.Exit); stderr: $($r2.Err)"
  } finally { Remove-Sandbox $d }
}

Test-Case "dad-run-summary: read-only (tracked contents, git status and gate log byte-identical before/after)" {
  $fx = New-RsFixture
  try {
    Write-RsSession $fx.Dir ""
    $snap = {
      param($dir)
      $h = @(Get-ChildItem $dir -Recurse -File -Force | Where-Object { $_.FullName -notmatch '[\\/]\.git[\\/]' } |
             Sort-Object FullName | ForEach-Object { $_.FullName.Substring($dir.Length) + "=" + (Get-FileHash -LiteralPath $_.FullName -Algorithm SHA256).Hash }) -join "`n"
      $st = (@(Invoke-RsGit $dir @("status", "--porcelain", "--ignored")) -join "`n")
      return $h + "`n--`n" + $st
    }
    $before = & $snap $fx.Dir
    $r1 = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    $r2 = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'))
    Assert ($r1.Exit -eq 0 -and $r2.Exit -eq 0) "runs failed"
    $after = & $snap $fx.Dir
    Assert ($before -ceq $after) "fixture changed during a run:`nBEFORE:`n$before`nAFTER:`n$after"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "dad-run-summary: dad.cmd usage lists run-summary; .cmd wrapper has the same CRLF shape as dad-gates-log.cmd" {
  $dad = [System.IO.File]::ReadAllText((Join-Path $kit "dad.cmd"))
  Assert ($dad -match 'dad run-summary') "dad.cmd usage does not list 'dad run-summary'"
  $rs = [System.IO.File]::ReadAllText((Join-Path $kit "dad-run-summary.cmd"))
  $gl = [System.IO.File]::ReadAllText((Join-Path $kit "dad-gates-log.cmd"))
  Assert ($rs -match 'dad-run-summary\.ps1') "dad-run-summary.cmd does not call the .ps1"
  Assert (-not ($rs -match "(?<!`r)`n")) "dad-run-summary.cmd has bare LF (not CRLF)"
  Assert ($rs.EndsWith("`r`n")) "dad-run-summary.cmd does not end in CRLF"
  $norm = { param($t, $n) (($t -replace $n, 'NAME') -split "`r`n" | Where-Object { $_ -notmatch '^REM ' }) -join "|" }
  $sh1 = & $norm $rs 'dad-run-summary'
  $sh2 = & $norm $gl 'dad-gates-log'
  Assert ($sh1 -ceq $sh2) "wrapper shape differs:`n$sh1`nvs`n$sh2"
}

Test-Case "T10.2: build.md records the scope baseline after Gate 3 and runs dad run-summary in End of scope (C4c)" {
  $p = Join-Path $kit "global\commands\build.md"
  $bytes = [System.IO.File]::ReadAllBytes($p)
  Assert (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) "build.md has a BOM"
  Assert (-not (@($bytes | Where-Object { $_ -gt 127 }).Count)) "build.md has non-ASCII bytes"
  $t = [System.IO.File]::ReadAllText($p)
  $g3 = $t.IndexOf("Gate 3 - PROVE THE SHELL WORKS")
  $bl = $t.IndexOf("Record the scope baseline")
  $env = $t.IndexOf("ENVIRONMENT BLOCK")
  $pt = $t.IndexOf("## Per TASK")
  Assert ($g3 -ge 0 -and $bl -gt $g3) "baseline instruction is not after the Gate 3 text"
  Assert ($env -gt $bl) "baseline instruction is not before the ENVIRONMENT BLOCK paragraph"
  Assert ($pt -gt $bl) "baseline instruction is not before '## Per TASK'"
  $blk = $t.Substring($bl, $env - $bl)
  Assert ($blk -match 'git rev-parse HEAD') "baseline block lacks 'git rev-parse HEAD'"
  Assert ($blk -match 'ToUniversalTime\(\)\.ToString\(''yyyy-MM-ddTHH:mm:ss\.fffZ''\)') "baseline block lacks the ISO UTC ...fffZ command"
  $eos = $t.IndexOf("## End of scope")
  Assert ($eos -gt $pt) "no '## End of scope' section after Per TASK"
  $tail = $t.Substring($eos)
  $once = $tail.IndexOf("build command once more")
  $rsx = [regex]::Match($tail, 'dad run-summary[^`]*-SinceCommit[^`]*-StartTime')
  $lib = $tail.IndexOf("librarian-agent")
  Assert ($once -ge 0) "End of scope lost 'build command once more'"
  Assert ($rsx.Success) "End of scope lacks 'dad run-summary ... -SinceCommit ... -StartTime'"
  Assert ($rsx.Index -gt $once) "run-summary is not after the build re-run"
  Assert ($lib -gt $rsx.Index) "run-summary is not before the librarian-agent spawn"
  Assert ($tail -match 'source: session start') "End of scope lacks the 'source: session start' fallback label"
  Assert ($tail -match 'never a gate') "End of scope lacks 'never a gate'"
  Assert ($t -notmatch '5-line') "build.md makes a literal '5-line' claim"
}

Test-Case "T10.3: audit.md records the baseline before the first doc-stats step and runs dad run-summary after UpdateStatus, before the librarian (C4c)" {
  $p = Join-Path $kit "global\commands\audit.md"
  $bytes = [System.IO.File]::ReadAllBytes($p)
  Assert (-not ($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF)) "audit.md has a BOM"
  Assert (-not (@($bytes | Where-Object { $_ -gt 127 }).Count)) "audit.md has non-ASCII bytes"
  $t = [System.IO.File]::ReadAllText($p)
  $bl = $t.IndexOf("Record this audit's baseline")
  $f1 = $t.IndexOf("dad doc-stats -Findings")
  $us = $t.IndexOf("dad doc-stats -UpdateStatus")
  $rsx = [regex]::Match($t, 'dad run-summary[^`]*-SinceCommit[^`]*-StartTime')
  $lib = $t.IndexOf("Run the **librarian-agent**")
  Assert ($bl -ge 0) "audit.md lacks the baseline-capture paragraph"
  Assert ($f1 -gt $bl) "baseline is not before the first 'dad doc-stats -Findings' step"
  Assert ($us -gt $f1) "no 'dad doc-stats -UpdateStatus' after the Findings step"
  Assert ($rsx.Success) "audit.md lacks 'dad run-summary ... -SinceCommit ... -StartTime'"
  Assert ($rsx.Index -gt $us) "run-summary is not after the UpdateStatus paragraph"
  Assert ($lib -gt $rsx.Index) "run-summary is not before the librarian-agent paragraph"
  $blk = $t.Substring($bl, $f1 - $bl)
  Assert ($blk -match 'git rev-parse HEAD') "baseline block lacks 'git rev-parse HEAD'"
  Assert ($blk -match 'ToUniversalTime\(\)\.ToString\(''yyyy-MM-ddTHH:mm:ss\.fffZ''\)') "baseline block lacks the ISO UTC ...fffZ command"
  Assert ($blk -match 'now') "baseline block does not say the baseline is 'now'"
  Assert ($blk -match 'only what happens DURING this audit') "baseline block does not scope the summary to the audit run"
  Assert ($t.Substring($rsx.Index) -match 'source: session start') "audit.md lacks the 'source: session start' fallback label"
  Assert ($t.Substring($rsx.Index) -match 'never a gate') "audit.md lacks 'never a gate'"
  Assert ($t -match 'verbatim') "audit.md lacks verbatim relay wording"
  Assert ($t -notmatch '5-line') "audit.md makes a literal '5-line' claim"
  $cmdRe = 'powershell -NoProfile -Command "\(Get-Date\)[^"]*"'
  $ma = [regex]::Match($t, $cmdRe)
  $mb = [regex]::Match([System.IO.File]::ReadAllText((Join-Path $kit "global\commands\build.md")), $cmdRe)
  Assert ($ma.Success -and $mb.Success) "could not extract the baseline time command from both audit.md and build.md"
  Assert ($ma.Value -ceq $mb.Value) "baseline command differs:`naudit: $($ma.Value)`nbuild: $($mb.Value)"
}

Test-Case "T10.2: the baseline shell command exactly as written in build.md yields values dad-run-summary accepts (caller-supplied)" {
  $t = [System.IO.File]::ReadAllText((Join-Path $kit "global\commands\build.md"))
  $m = [regex]::Match($t, 'powershell -NoProfile -Command "\(Get-Date\)[^"]*"')
  Assert $m.Success "could not extract the baseline time command from build.md"
  $fx = New-RsFixture
  try {
    $time = [string](@(Invoke-Expression $m.Value)[0])
    Assert ($time -match '^\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d\.\d{3}Z$') "baseline time not ISO ...fffZ: '$time'"
    $sha = [string](@(Invoke-RsGit $fx.Dir @("rev-parse", "HEAD"))[0])
    Assert ($sha -match '^[0-9a-f]{40}$') "git rev-parse HEAD gave '$sha'"
    $r = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'), "-SinceCommit", $sha, "-StartTime", $time)
    Assert ($r.Exit -eq 0) "run-summary exit $($r.Exit): $($r.Err)"
    Assert ($r.Out -match 'caller-supplied') "output lacks caller-supplied labels: $($r.Out)"
    Assert ($r.Out -match '\[run-summary\] wall-clock: ') "no wall-clock figure: $($r.Out)"
    Assert ($r.Out -match '\[run-summary\] files touched: ') "no files touched figure: $($r.Out)"
  } finally { Remove-Item $fx.Dir -Recurse -Force -ErrorAction SilentlyContinue }
}

Test-Case "T10.4: every numeric figure's (source: ...) label starts with a member of C4c's fixed set (override run and session-fallback run)" {
  $fx = New-RsFixture
  try {
    $set = @("caller-supplied", "session start", "git range", "gate log", "transcript", "doc-stats -Findings")
    $chk = {
      param($out, $tag)
      $fig = @($out -split "`r?`n" | Where-Object { $_ -match '^\[run-summary\] (wall-clock|files touched|findings|gate interventions): \d' })
      Assert ($fig.Count -eq 4) "$tag : expected 4 numeric figure lines, got $($fig.Count):`n$out"
      foreach ($l in $fig) {
        $m = [regex]::Match($l, '\(source: (.*)\)\s*$')
        Assert $m.Success "$tag : no trailing (source: ...) -> $l"
        $s = $m.Groups[1].Value
        $ok = @($set | Where-Object { $s.StartsWith($_) }).Count -gt 0
        Assert $ok "$tag : source '$s' is not in C4c's fixed set -> $l"
      }
    }
    $a = Invoke-RunSummary (Get-RsOverrideArgs $fx)
    Assert ($a.Exit -eq 0) "override run exit $($a.Exit)"
    & $chk $a.Out "override"
    Write-RsSession $fx.Dir ""
    $b = Invoke-RunSummary @("-ProjectDir", ('"' + $fx.Dir + '"'))
    Assert ($b.Exit -eq 0) "no-override run exit $($b.Exit)"
    & $chk $b.Out "no-override"
  } finally { Remove-Sandbox $fx.Dir }
}

Test-Case "T10.4: C4d regression - 12 files changed, NOTHING committed since baseline -> 'files touched: 12 (0 committed, 12 uncommitted)', never 0" {
  $d = New-Sandbox
  try {
    $utc2h = (Get-Date).ToUniversalTime().AddHours(-2).ToString("yyyy-MM-ddTHH:mm:ss") + "Z"
    Invoke-RsGit $d @("init", "-q") | Out-Null
    [System.IO.File]::WriteAllText((Join-Path $d ".git\info\exclude"), "grades/`n.claude/`n", (New-Object System.Text.UTF8Encoding($false)))
    1..5 | ForEach-Object { Write-RsFile $d ("t{0:00}.txt" -f $_) "t$_`n" }
    $env:GIT_AUTHOR_DATE = $utc2h; $env:GIT_COMMITTER_DATE = $utc2h
    try {
      Invoke-RsGit $d @("add", "-A") | Out-Null
      Invoke-RsGit $d @("commit", "-q", "-m", "baseline") | Out-Null
    } finally { Remove-Item Env:\GIT_AUTHOR_DATE, Env:\GIT_COMMITTER_DATE -ErrorAction SilentlyContinue }
    $base = [string](@(Invoke-RsGit $d @("rev-parse", "HEAD"))[0])
    1..5 | ForEach-Object { Write-RsFile $d ("t{0:00}.txt" -f $_) "modified $_`n" }   # 5 tracked-modified
    1..7 | ForEach-Object { Write-RsFile $d ("new{0:00}.txt" -f $_) "n$_`n" }        # 7 untracked
    $start = (Get-Date).ToUniversalTime().AddHours(-1).ToString("yyyy-MM-ddTHH:mm:ss") + "Z"
    $r = Invoke-RunSummary @("-ProjectDir", ('"' + $d + '"'), "-SinceCommit", $base, "-StartTime", $start)
    Assert ($r.Exit -eq 0) "exit $($r.Exit); stderr: $($r.Err)"
    Assert ($r.Out -match 'files touched: 12 \(0 committed, 12 uncommitted\)') "want 'files touched: 12 (0 committed, 12 uncommitted)':`n$($r.Out)"
    Assert ($r.Out -notmatch 'files touched: 0\b') "reported 'files touched: 0' for a dirty tree with no commits (R22 regression):`n$($r.Out)"
  } finally { Remove-Sandbox $d }
}

Test-Case "T10.4: static wiring - build.md '## End of scope' contains run-summary; audit.md run-summary sits after the UpdateStatus step, near it" {
  $b = [System.IO.File]::ReadAllText((Join-Path $kit "global\commands\build.md"))
  $eos = $b.IndexOf("## End of scope")
  Assert ($eos -ge 0) "build.md has no '## End of scope'"
  $rest = $b.Substring($eos + 5)
  $nx = $rest.IndexOf("`n## ")
  $sec = if ($nx -ge 0) { $rest.Substring(0, $nx) } else { $rest }
  Assert ($sec -match 'run-summary') "build.md '## End of scope' section does not mention run-summary"
  $a = [System.IO.File]::ReadAllText((Join-Path $kit "global\commands\audit.md"))
  $us = $a.IndexOf("dad doc-stats -UpdateStatus")
  Assert ($us -ge 0) "audit.md lacks the -UpdateStatus step"
  $rs = $a.IndexOf("run-summary", $us)
  Assert ($rs -gt $us) "audit.md has no run-summary after the -UpdateStatus step"
  Assert (($rs - $us) -lt 1500) "audit.md run-summary is not near the -UpdateStatus step ($($rs - $us) chars away)"
}

# ---------------------------------------------------------------- 0.60.0: process fixes (GDN review 2026-11-09)
# One block per issue number of the review. Each case is the automated form of a reproduction that is
# written up in VERIFICATION.md.
Write-Host "-- 0.60.0 process fixes --" -ForegroundColor Cyan

# A scaffolded-looking project with two stories of two tasks each. The test command fails while fail.flag
# exists and the fast test fails while scan.flag exists, so a case can turn the suite red and green.
function New-PfFixture([string]$sb, [switch]$FastTest, [switch]$WithHook) {
  $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\tests","$p\tools" | Out-Null
  $t = @("# Task map","","## Tasks","")
  foreach ($s in 1..2) { foreach ($n in 1..2) { $t += @("### [ ] T$s.$n - unit $s.$n   (Story S$s)","- **Goal:** x","") } }
  [System.IO.File]::WriteAllText("$p\docs\TASKS.md", (($t -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
  [System.IO.File]::WriteAllText("$p\docs\STORIES.md", "# Stories`n`n### Story S1: One   <!-- Status: TODO -->`n- x`n`n### Story S2: Two   <!-- Status: TODO -->`n- y`n", (New-Object System.Text.UTF8Encoding($false)))
  "@echo off`r`necho Total: 3`r`nif exist fail.flag exit /b 1`r`nexit /b 0" | Set-Content "$p\tools\fake-test.cmd" -Encoding ASCII
  "@echo off`r`necho Total: 1`r`nif exist scan.flag exit /b 1`r`nexit /b 0" | Set-Content "$p\tools\fake-scan.cmd" -Encoding ASCII
  $cm = "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``tools\fake-test.cmd``"
  if ($FastTest) { $cm += "`n- Fast test: ``tools\fake-scan.cmd``" }
  $cm | Set-Content "$p\CLAUDE.md" -Encoding UTF8
  ".claude/`n_tmp/`n*.flag" | Set-Content "$p\.gitignore" -Encoding ASCII
  $tests = (1..10 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
  "public class T {`r`n$tests`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
  Push-Location $p
  $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
  git init -q; git config core.autocrlf false
  git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
  $ErrorActionPreference = $prev; Pop-Location
  if ($WithHook) { & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "install-hooks.ps1") -ProjectDir $p | Out-Null }
  return $p
}
function Invoke-Pf([string]$p, [string[]]$more) {
  $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") -ProjectDir $p -NoReindex @more 2>&1 | Out-String)
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
# S49: the same fixture, through /proto's check. $p may be the long or the 8.3 short spelling of the folder.
function Invoke-ProtoCheck([string]$p, [string]$title) {
  $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "proto-check.ps1") -ProjectDir $p -Title $title 2>&1 | Out-String)
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
function Get-PfCommitCount([string]$p) { return [int]((git -C $p rev-list --count HEAD | Out-String).Trim()) }
function Get-PfSubject([string]$p) { return (git -C $p log -1 --format=%s | Out-String).Trim() }
function Get-PfDirty([string]$p) { return (git -C $p status --porcelain -uall | Out-String).Trim() }

Test-Case "0.60.0 #1: new-project writes a PORTABLE .mcp.json (no absolute path) and a v2 hook that finds the kit through DAD_HOME" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "gen"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $p | Out-Null
    $raw = [System.IO.File]::ReadAllText("$p\.mcp.json")
    $j = $raw | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.command -eq '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe') "command is not the portable form: $($j.mcpServers.'local-tools'.command)"
    Assert ($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq "docs") "docs dir is not relative: $($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR)"
    Assert ($raw -notmatch '[A-Za-z]:\\\\') ".mcp.json still carries an absolute drive path"
    Assert ($raw -notmatch [regex]::Escape((Split-Path -Leaf $sb))) ".mcp.json carries the project's own location"
    # the kit scripts still find the docs folder, from ANY current directory
    . (Join-Path $kit "docs-dir.ps1")
    Push-Location $env:TEMP
    try { $rd = Resolve-DocsDir $p -Quiet } finally { Pop-Location }
    Assert ($rd.TrimEnd('\') -ieq (Join-Path $p "docs")) "Resolve-DocsDir did not resolve the relative docs dir against the project: $rd"
    # the hook: v2, no hard dependency on one absolute path, and a commit goes through it
    $hook = [System.IO.File]::ReadAllText("$p\.git\hooks\pre-commit")
    Assert ($hook -match 'dad-hook-version: 2' -and $hook -match 'kit="\$DAD_HOME"') "the hook does not resolve the kit through DAD_HOME"
    Assert ($hook -notmatch '-File\s+"[A-Za-z]:') "the hook still names the scanner by a fixed absolute path"
    "n" | Set-Content "$p\docs\note.md" -Encoding ASCII
    git -C $p add -A 2>&1 | Out-Null
    git -C $p -c user.name=t -c user.email=t@t commit -q -m "note" 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "a commit through the v2 hook failed with DAD_HOME set"
    # DAD_HOME stale: the fallback (the kit that wrote the hook) keeps commits working
    $keep = $env:DAD_HOME
    try {
      $env:DAD_HOME = Join-Path $sb "no-such-kit"
      "n2" | Set-Content "$p\docs\note.md" -Encoding ASCII
      git -C $p add -A 2>&1 | Out-Null
      git -C $p -c user.name=t -c user.email=t@t commit -q -m "note2" 2>&1 | Out-Null
      Assert ($LASTEXITCODE -eq 0) "a commit failed when DAD_HOME was stale although the fallback kit exists"
    } finally { $env:DAD_HOME = $keep }
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #1 upgrade path: upgrade-project rewrites an absolute .mcp.json and a v1 hook, and leaves an external docs dir alone" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    # (a) the shape every pre-0.60.0 project has: this machine's kit exe, this project's absolute docs dir,
    #     and a v1 hook whose fixed scanner path still EXISTS (so the old "repair if missing" never fired)
    $p = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "# Design`nStatus: DRAFT" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $abs = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
    $mcp = @{ mcpServers = @{ 'local-tools' = @{ command = $abs; env = @{ LOCALTOOLS_DOCS_DIR = "$p\docs"; OLLAMA_HOST = "http://localhost:11434" } } } } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText("$p\.mcp.json", $mcp, (New-Object System.Text.UTF8Encoding($false)))
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    # the header a hook written before 0.62.0 carries; the previous name is built by concatenation (S52 AC1)
    $v1 = "#!/bin/sh`n# " + ('DAD' + '-kit') + " pre-commit`npowershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $kit 'scan-secrets.ps1')`" -Staged -Quiet`nexit `$?`n"
    [System.IO.File]::WriteAllText("$p\.git\hooks\pre-commit", $v1, (New-Object System.Text.UTF8Encoding($false)))
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "upgrade-project failed:`n$o"
    $j = [System.IO.File]::ReadAllText("$p\.mcp.json") | ConvertFrom-Json
    Assert ($j.mcpServers.'local-tools'.command -eq '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe') "(a) command not made portable: $($j.mcpServers.'local-tools'.command)"
    Assert ($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq "docs") "(a) own docs dir not made relative: $($j.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR)"
    Assert ($j.mcpServers.'local-tools'.env.OLLAMA_HOST -eq "http://localhost:11434") "(a) another env value was lost"
    Assert ([System.IO.File]::ReadAllText("$p\.git\hooks\pre-commit") -match 'dad-hook-version: 2') "(a) the v1 hook was not rewritten to v2:`n$o"
    Assert ([System.IO.File]::ReadAllText("$p\.dad-kit-version").Trim() -eq ([System.IO.File]::ReadAllText((Join-Path $kit "VERSION"))).Trim()) "(a) version stamp not updated"
    # idempotent
    $before = [System.IO.File]::ReadAllText("$p\.mcp.json")
    & powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-Null
    Assert ([System.IO.File]::ReadAllText("$p\.mcp.json") -eq $before) "(a) a second upgrade rewrote an already-portable .mcp.json"

    # (b) a deliberate EXTERNAL corpus (it exists and is not this project's docs) is not touched
    $ext = Join-Path $sb "shared-corpus"; New-Item -ItemType Directory -Force $ext | Out-Null
    "# Design`nStatus: DRAFT" | Set-Content "$ext\DESIGN.md" -Encoding UTF8
    $p2 = Join-Path $sb "ext"; New-Item -ItemType Directory -Force "$p2\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p2\CLAUDE.md" -Encoding UTF8
    $mcp2 = @{ mcpServers = @{ 'local-tools' = @{ command = $abs; env = @{ LOCALTOOLS_DOCS_DIR = $ext } } } } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText("$p2\.mcp.json", $mcp2, (New-Object System.Text.UTF8Encoding($false)))
    & powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p2 2>&1 | Out-Null
    $j2 = [System.IO.File]::ReadAllText("$p2\.mcp.json") | ConvertFrom-Json
    Assert ($j2.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq $ext) "(b) an external docs dir was rewritten: $($j2.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR)"
    Assert ($j2.mcpServers.'local-tools'.command -eq '${DAD_HOME}\local-tools\bin\Release\net8.0\local-tools.exe') "(b) command not made portable"

    # (c) a project MOVED from another machine: its absolute docs dir no longer exists -> it meant this project's docs
    $p3 = Join-Path $sb "moved"; New-Item -ItemType Directory -Force "$p3\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p3\CLAUDE.md" -Encoding UTF8
    $mcp3 = @{ mcpServers = @{ 'local-tools' = @{ command = 'Q:\gone\kit\local-tools.exe'; env = @{ LOCALTOOLS_DOCS_DIR = 'Q:\other-machine\moved\docs' } } } } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText("$p3\.mcp.json", $mcp3, (New-Object System.Text.UTF8Encoding($false)))
    & powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p3 2>&1 | Out-Null
    $j3 = [System.IO.File]::ReadAllText("$p3\.mcp.json") | ConvertFrom-Json
    Assert ($j3.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq "docs") "(c) a dead absolute docs dir was not repaired: $($j3.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR)"

    # (d) a missing docs dir under ANOTHER name (an offline share holding a deliberate external corpus) is left alone, and named
    $p4 = Join-Path $sb "offline"; New-Item -ItemType Directory -Force "$p4\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p4\CLAUDE.md" -Encoding UTF8
    $mcp4 = @{ mcpServers = @{ 'local-tools' = @{ command = $abs; env = @{ LOCALTOOLS_DOCS_DIR = 'Q:\shared-research\docs' } } } } | ConvertTo-Json -Depth 10
    [System.IO.File]::WriteAllText("$p4\.mcp.json", $mcp4, (New-Object System.Text.UTF8Encoding($false)))
    $o4 = (& powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p4 2>&1 | Out-String)
    $j4 = [System.IO.File]::ReadAllText("$p4\.mcp.json") | ConvertFrom-Json
    Assert ($j4.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR -eq 'Q:\shared-research\docs') "(d) an offline external docs dir was rewritten: $($j4.mcpServers.'local-tools'.env.LOCALTOOLS_DOCS_DIR)"
    Assert ($o4 -match 'NOT changed') "(d) the unresolvable docs dir was not called out:`n$o4"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #2: a story marked DONE by hand is refused - by close-unit for another unit, and by the pre-commit hook; the human override works" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -WithHook
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0) "setup close failed:`n$($x.Out)"
    # the story close fails its tests: nothing may change
    "x" | Set-Content "$p\fail.flag" -Encoding ASCII
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'TESTS FAILED') "a story close over a red suite was not refused:`n$($x.Out)"
    # the agent forges the marker, stamp included
    $forged = [System.IO.File]::ReadAllText("$p\docs\STORIES.md").Replace("### Story S1: One   <!-- Status: TODO -->", "### Story S1: One   <!-- Status: DONE closed:close-unit -->")
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $forged, (New-Object System.Text.UTF8Encoding($false)))
    $head0 = (git -C $p rev-parse HEAD | Out-String).Trim()
    # (a) a close for a task of ANOTHER story must not bank it
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 1) "close-unit banked a hand-written DONE marker under T2.1:`n$($x.Out)"
    Assert ($x.Out -match 'MARKED DONE BY HAND' -and $x.Out -match '\bS1\b') "the refusal does not name the hand-marked story:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T2\.1' -Quiet)) "T2.1 was ticked although the close was refused"
    Assert (((git -C $p rev-parse HEAD | Out-String).Trim()) -eq $head0) "a commit was made although the close was refused"
    $gl = @([System.IO.File]::ReadAllLines("$p\grades\gates-log.jsonl") | Where-Object { $_ -match 'outside close-unit' })
    Assert ($gl.Count -ge 1) "the refusal was not written to the gate log"
    # (b) a hand commit must not bank it either
    git -C $p add -A 2>&1 | Out-Null
    $o = (git -C $p -c user.name=a -c user.email=a@a commit -m "T1.2: u; S1 DONE" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -ne 0) "the pre-commit hook let a hand-written DONE marker through:`n$o"
    Assert (((git -C $p show HEAD:docs/STORIES.md | Out-String)) -notmatch 'Story S1.*Status: DONE') "S1 is DONE in HEAD"
    # (c) a human who means it can still do it, by saying so
    $env:DAD_ALLOW_STATUS_EDIT = '1'
    try { git -C $p -c user.name=h -c user.email=h@h commit -q -m "human: S1 imported as done" 2>&1 | Out-Null; $code = $LASTEXITCODE }
    finally { Remove-Item Env:\DAD_ALLOW_STATUS_EDIT -ErrorAction SilentlyContinue }
    Assert ($code -eq 0) "DAD_ALLOW_STATUS_EDIT=1 did not let a human commit the marker"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #2: a real story close still lands through the hook, and a re-run of an already-ticked task is not treated as a story close" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -WithHook
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1:`n$($x.Out)"
    # re-run of T1.1 while T1.2 is still open: NOT a story close, so the story suite must not run
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -notmatch 'tests \(story') "a re-run of a ticked task with another task open ran the story suite:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "the real story close failed:`n$($x.Out)"
    Assert (((git -C $p show HEAD:docs/STORIES.md | Out-String)) -match 'Story S1.*Status: DONE closed:close-unit') "the DONE marker did not land in the close commit (hook refused close-unit itself?)"
    Assert (-not $env:DAD_CLOSE_UNIT_STORY) "DAD_CLOSE_UNIT_STORY leaked out of close-unit"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #2: when the commit does not land, the tick and the DONE stamp are rolled back (nothing is left on disk to bank later)" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1:`n$($x.Out)"
    New-Item -ItemType Directory -Force "$p\.git\hooks" | Out-Null
    [System.IO.File]::WriteAllText("$p\.git\hooks\pre-commit", "#!/bin/sh`necho hook says no`nexit 1`n", (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 1) "a close whose commit failed exited 0:`n$($x.Out)"
    Assert ($x.Out -match 'ROLLED BACK') "no roll-back was reported:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.2' -Quiet)) "T1.2 is still ticked on disk after the commit failed"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1: One\s+<!-- Status: TODO -->' -Quiet) "the DONE stamp is still on disk after the commit failed"
    Assert (-not ((git -C $p diff --cached --name-only | Out-String).Trim())) "files were left staged after the failed commit"
    Assert (-not (Test-Path "$p\.claude\.dad-verified") -or ((Get-Content "$p\.claude\.dad-verified" -Raw) -notmatch 'T1\.2')) "a failed close wrote the verified stamp"
    # with the hook fixed, the same close now completes
    Remove-Item "$p\.git\hooks\pre-commit" -Force
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "the close did not complete after the commit problem was fixed:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #2: dad-status-guard reads HEADINGS only, allows a brand-new STORIES.md, and has a .cmd wrapper" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $g = Join-Path $kit "dad-status-guard.ps1"
    Assert (Test-Path (Join-Path $kit "dad-status-guard.cmd")) "dad-status-guard.cmd wrapper is missing"
    $p = Join-Path $sb "g"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    "x" | Set-Content "$p\a.txt"; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    # a NEW file that already holds DONE stories is an import, not a forged close
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", "# Stories`n`n### Story S1: One   <!-- Status: DONE -->`n", (New-Object System.Text.UTF8Encoding($false)))
    git -C $p add -A 2>&1 | Out-Null
    & powershell -NoProfile -ExecutionPolicy Bypass -File $g -ProjectDir $p -Staged | Out-Null
    Assert ($LASTEXITCODE -eq 0) "a brand-new STORIES.md was refused"
    git -C $p -c user.name=t -c user.email=t@t commit -q -m stories 2>&1 | Out-Null
    # prose quoting the marker is not a story heading
    [System.IO.File]::AppendAllText("$p\docs\STORIES.md", "`n### Story S2: Two   <!-- Status: TODO -->`n- the marker reads <!-- Status: DONE closed:close-unit --> when S2 closes`n")
    & powershell -NoProfile -ExecutionPolicy Bypass -File $g -ProjectDir $p -WorkingTree | Out-Null
    Assert ($LASTEXITCODE -eq 0) "prose that quotes the marker was treated as a hand-closed story"
    # the heading itself is
    $t = [System.IO.File]::ReadAllText("$p\docs\STORIES.md").Replace("### Story S2: Two   <!-- Status: TODO -->", "### Story S2: Two   <!-- Status: DONE -->")
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $t, (New-Object System.Text.UTF8Encoding($false)))
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $g -ProjectDir $p -WorkingTree | Out-String)
    Assert ($LASTEXITCODE -eq 1 -and $o -match '\bS2\b') "a hand-marked heading was not refused:`n$o"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $g -ProjectDir $p -WorkingTree -AllowStory S2 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-AllowStory did not exempt the story close-unit is rolling up"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S48 AC9: a status-guard refusal leaves one block line in the gate log, and an allowed run leaves none" {
  # The guard refused in two places - the pre-commit hook and close-unit's start-up check - and wrote to the
  # gate log in neither, so a refused hand commit left no trace. Only a REFUSAL is logged: the guard runs on
  # every commit, and an allow line in a tracked log would leave the tree dirty after each one.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -WithHook
    $utf8 = New-Object System.Text.UTF8Encoding($false)
    # one clean close first: it creates the gate log AND commits it, so the log is TRACKED from here on (as in
    # a scaffolded project) and a stray line would show up in git status
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0) "setup close failed:`n$($x.Out)"
    Assert ((git -C $p ls-files grades/gates-log.jsonl | Out-String).Trim()) "setup: the gate log is not tracked after a clean close"
    Assert (@(Get-GL $p "status-guard").Count -eq 0) "close-unit's own commit (allowed by the guard) wrote a status-guard line"

    # (1) a normal commit through the hook: allowed, nothing logged, the log is not left dirty
    "n" | Set-Content "$p\note.txt" -Encoding ASCII
    git -C $p add -A 2>&1 | Out-Null
    $o = (git -C $p -c user.name=a -c user.email=a@a commit -q -m "plain" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "a plain commit was refused:`n$o"
    Assert (@(Get-GL $p "status-guard").Count -eq 0) "an ALLOWED commit wrote a status-guard line"
    Assert ((git -C $p status --porcelain | Out-String) -notmatch 'gates-log') "an allowed commit left the gate log dirty"

    # (2) a hand-marked DONE, staged and committed by hand: refused by the hook, ONE block line
    $forged = [System.IO.File]::ReadAllText("$p\docs\STORIES.md").Replace("### Story S1: One   <!-- Status: TODO -->", "### Story S1: One   <!-- Status: DONE closed:close-unit -->")
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $forged, $utf8)
    $head0 = (git -C $p rev-parse HEAD | Out-String).Trim()
    git -C $p add -A 2>&1 | Out-Null
    $o = (git -C $p -c user.name=a -c user.email=a@a commit -m "T1.2: u; S1 DONE" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -ne 0) "the pre-commit hook let a hand-written DONE marker through:`n$o"
    Assert (((git -C $p rev-parse HEAD | Out-String).Trim()) -eq $head0) "a commit landed although the hook refused"
    $sg = @(Get-GL $p "status-guard")
    Assert ($sg.Count -eq 1) "the refused commit left $($sg.Count) status-guard line(s) in the gate log, expected exactly 1:`n$o"
    Assert ($sg[0].decision -eq "block") "the status-guard line is not a block: $($sg[0].decision)"
    Assert ($sg[0].reason -match '^story marked DONE outside close-unit \(staged\): ' -and $sg[0].reason -match '\bS1\b') "the reason does not name the story and 'staged': $($sg[0].reason)"
    # the refused commit leaves the index as it was: the marker is still staged, the new log line is NOT
    $staged = @(git -C $p diff --cached --name-only | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    Assert ($staged.Count -eq 1 -and $staged[0] -eq "docs/STORIES.md") "the refusal changed what is staged: $($staged -join ', ')"
    Assert ((git -C $p show ":docs/STORIES.md" | Out-String) -match 'Story S1.*Status: DONE') "the staged STORIES.md was changed by the refusal"

    # (3) the human override: allowed, and silent in the log; the commit holds what was staged and no more
    $env:DAD_ALLOW_STATUS_EDIT = '1'
    try { git -C $p -c user.name=h -c user.email=h@h commit -q -m "human: S1 imported as done" 2>&1 | Out-Null; $code = $LASTEXITCODE }
    finally { Remove-Item Env:\DAD_ALLOW_STATUS_EDIT -ErrorAction SilentlyContinue }
    Assert ($code -eq 0) "DAD_ALLOW_STATUS_EDIT=1 did not let a human commit the marker"
    Assert (@(Get-GL $p "status-guard").Count -eq 1) "the overridden commit wrote a status-guard line"
    $inCommit = @(git -C $p diff-tree --no-commit-id --name-only -r HEAD | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    Assert ($inCommit.Count -eq 1 -and $inCommit[0] -eq "docs/STORIES.md") "the override commit holds more than the staged marker: $($inCommit -join ', ')"

    # (4) close-unit mode: a hand-set DONE sits in the working tree while ANOTHER story's task is closed
    $forged = [System.IO.File]::ReadAllText("$p\docs\STORIES.md").Replace("### Story S2: Two   <!-- Status: TODO -->", "### Story S2: Two   <!-- Status: DONE closed:close-unit -->")
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $forged, $utf8)
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'MARKED DONE BY HAND') "close-unit banked a hand-written DONE marker under T1.2:`n$($x.Out)"
    $sg = @(Get-GL $p "status-guard")
    Assert ($sg.Count -eq 2) "the close-unit refusal left $($sg.Count) status-guard line(s) in all, expected 2 (one per refusal):`n$($x.Out)"
    Assert ($sg[1].decision -eq "block" -and $sg[1].reason -match '^story marked DONE outside close-unit \(working tree\): ' -and $sg[1].reason -match '\bS2\b') "the second line is not a working-tree block naming S2: $($sg[1].decision) / $($sg[1].reason)"
    # close-unit logs the same refusal under its OWN gate id too: two lines, one per gate - known and accepted
    $cu = @(Get-GL $p "close-unit-refusal" | Where-Object { $_.decision -eq "block" -and $_.reason -match 'outside close-unit' })
    Assert ($cu.Count -eq 1) "close-unit's own refusal line is missing or doubled ($($cu.Count))"

    # (5) logging FAILS OPEN: the guard alone in a folder (no dad-gates-log.ps1 beside it) still refuses
    $lonely = Join-Path $sb "lonely"; New-Item -ItemType Directory -Force $lonely | Out-Null
    Copy-Item (Join-Path $kit "dad-status-guard.ps1") $lonely
    Assert (-not (Test-Path "$lonely\dad-gates-log.ps1")) "the sandbox must not contain the log writer"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$lonely\dad-status-guard.ps1" -ProjectDir $p -WorkingTree 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "with no log writer beside it the guard did not refuse (exit $LASTEXITCODE):`n$o"
    Assert ($o -match 'REFUSED' -and $o -match '\bS2\b') "with no log writer the refusal lost its message:`n$o"
    Assert (@(Get-GL $p "status-guard").Count -eq 2) "a status-guard line appeared with no log writer to write it"
    # ... and a log writer that is there but BROKEN changes neither the verdict nor the message
    "[Console]::Error.WriteLine('logger broke'); Write-Output 'logger broke'; throw 'logger broke'" | Set-Content "$lonely\dad-gates-log.ps1" -Encoding ASCII
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File "$lonely\dad-status-guard.ps1" -ProjectDir $p -WorkingTree 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "a broken log writer changed the verdict (exit $LASTEXITCODE):`n$o"
    Assert ($o -match 'REFUSED' -and $o -notmatch 'logger broke') "a broken log writer leaked into the refusal message:`n$o"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #3: a ratchet block stops the close; -AcceptShrink alone is refused; with a reason it closes and the reason is in the commit and the gate log" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "baseline close:`n$($x.Out)"
    $four = (1..4 | ForEach-Object { "    [Fact]`r`n    public void Case$_() { }" }) -join "`r`n"
    "public class T {`r`n$four`r`n}" | Set-Content "$p\tests\ApiTests.cs" -Encoding UTF8
    $head0 = (git -C $p rev-parse HEAD | Out-String).Trim()
    # 1) the block stops the close
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'SHRANK') "the shrink did not stop the close:`n$($x.Out)"
    Assert ($x.Out -match '-AcceptShrink -Reason') "the refusal does not say a reason is required:`n$($x.Out)"
    # 2) the flag alone does not get past it (the exact sequence in the reviewed project's gate log)
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u","-AcceptShrink")
    Assert ($x.Code -eq 1 -and $x.Out -match 'NEEDS A REASON') "-AcceptShrink without -Reason closed the unit:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T2\.1' -Quiet)) "T2.1 was ticked without a reason"
    Assert (((git -C $p rev-parse HEAD | Out-String).Trim()) -eq $head0) "a commit landed without a reason"
    Assert ((Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json).tests -eq 10) "the baseline was lowered without a reason"
    # 3) with the human's reason it closes, and the reason is on record twice
    $why = "Kristen approved 2026-11-09: cases 5-10 duplicated the contract test"
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u","-AcceptShrink","-Reason",$why)
    Assert ($x.Code -eq 0) "-AcceptShrink -Reason did not close:`n$($x.Out)"
    Assert ((git -C $p log -1 --format=%B | Out-String) -match [regex]::Escape("Shrink-accepted: $why (human)")) "the reason is not in the commit"
    $last = @([System.IO.File]::ReadAllLines("$p\grades\gates-log.jsonl") | Where-Object { $_ -match '"gate":"close-unit-refusal"' })[-1]
    Assert ($last -match '"decision":"allow"' -and $last -match 'shrink accepted' -and $last -match 'duplicated the contract test') "the gate log allow line does not carry the reason: $last"
    Assert ((Get-Content "$p\.claude\.dad-ratchet.json" -Raw | ConvertFrom-Json).tests -eq 4) "the baseline was not lowered by the reasoned acceptance"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #4: every close regenerates the STATUS.md Snapshot in its own commit; a re-run does not; doc-stats -Findings flags a stale dashboard" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    Copy-Item (Join-Path $kit "templates\_common\docs\STATUS.md") "$p\docs\STATUS.md"
    "# Design`nStatus: DRAFT" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    git -C $p add -A 2>&1 | Out-Null; git -C $p -c user.name=t -c user.email=t@t commit -q -m status 2>&1 | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"
    # a template dashboard on a project with nothing done is not "stale"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($o -notmatch '\[status\]') "a fresh project's template STATUS.md was called stale:`n$o"

    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1:`n$($x.Out)"
    $st = [System.IO.File]::ReadAllText("$p\docs\STATUS.md")
    Assert ($st -match 'Stories: 0/2\s+Tasks: 1/4') "the Snapshot was not regenerated by the close:`n$st"
    Assert ($st -match 'NEXT: T1\.2') "the Snapshot does not name the next task:`n$st"
    Assert ($st -match 'units closed since: 1') "the narrative-age counter did not start:`n$st"
    Assert ($st -notmatch "`r") "the regenerated STATUS.md has CR bytes"
    Assert ((git -C $p show --stat --format= HEAD | Out-String) -match 'docs/STATUS\.md') "STATUS.md is not part of the close commit"
    Assert (-not ((git -C $p status --porcelain -- docs/STATUS.md | Out-String).Trim())) "STATUS.md was left dirty after the close"

    # a second close counts up; a RE-RUN of a closed unit leaves the file alone
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u"); Assert ($x.Code -eq 0) "T2.1:`n$($x.Out)"
    Assert ([System.IO.File]::ReadAllText("$p\docs\STATUS.md") -match 'Tasks: 2/4') "second close did not refresh the counts"
    Assert ([System.IO.File]::ReadAllText("$p\docs\STATUS.md") -match 'units closed since: 2') "second close did not count up"
    $before = [System.IO.File]::ReadAllText("$p\docs\STATUS.md")
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u"); Assert ($x.Code -eq 0) "re-run:`n$($x.Out)"
    Assert ([System.IO.File]::ReadAllText("$p\docs\STATUS.md") -eq $before) "a re-run of a closed unit rewrote STATUS.md"

    # the librarian's refresh (plain -UpdateStatus) resets the narrative age
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -UpdateStatus | Out-Null
    Assert ([System.IO.File]::ReadAllText("$p\docs\STATUS.md") -match 'units closed since: 0') "a plain -UpdateStatus did not reset the narrative age"

    # freshness check: fresh -> silent; hand-set stale counts -> [status]; old narrative -> [status]
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($o -notmatch '\[status\]') "a current dashboard was called stale:`n$o"
    $stale = [System.IO.File]::ReadAllText("$p\docs\STATUS.md") -replace 'Tasks: \d+/\d+', 'Tasks: 0/4'
    [System.IO.File]::WriteAllText("$p\docs\STATUS.md", $stale, (New-Object System.Text.UTF8Encoding($false)))
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($o -match '\[status\].*STALE' -and $o -match 'Tasks: 0/4' -and $o -match 'Tasks: 2/4') "a stale Snapshot was not flagged with both numbers:`n$o"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -UpdateStatus | Out-Null
    $old = [System.IO.File]::ReadAllText("$p\docs\STATUS.md") -replace 'units closed since: \d+', 'units closed since: 14'
    [System.IO.File]::WriteAllText("$p\docs\STATUS.md", $old, (New-Object System.Text.UTF8Encoding($false)))
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($o -match '\[status\].*narrative' -and $o -match '14 unit') "an old narrative was not flagged:`n$o"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #10: the API surface skips TEST projects, is written to .claude\ (not docs\), and is never committed" {
  if ($SkipBuild) { Skip-Case "-SkipBuild: needs the built local-tools.exe and a dotnet build of a fixture" }
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\src\App","$p\tests\App.IntegrationTests","$p\docs" | Out-Null
    $lib = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net8.0</TargetFramework><RollForward>LatestMajor</RollForward></PropertyGroup></Project>'
    # NOT marked IsTestProject and no test package: the NAME alone (*.IntegrationTests) must be enough,
    # because that is exactly the project the old ".Tests"-suffix rule let through.
    $tst = '<Project Sdk="Microsoft.NET.Sdk"><PropertyGroup><TargetFramework>net8.0</TargetFramework><RollForward>LatestMajor</RollForward></PropertyGroup><ItemGroup><ProjectReference Include="..\..\src\App\App.csproj" /></ItemGroup></Project>'
    $lib | Set-Content "$p\src\App\App.csproj" -Encoding UTF8
    "namespace App; public class Greeter { public string Hello(string name) => name; }" | Set-Content "$p\src\App\Greeter.cs" -Encoding UTF8
    $tst | Set-Content "$p\tests\App.IntegrationTests\App.IntegrationTests.csproj" -Encoding UTF8
    "namespace App.IntegrationTests; public class GreeterTestHelper { public void Check_hello() { } }" | Set-Content "$p\tests\App.IntegrationTests\GreeterTestHelper.cs" -Encoding UTF8
    "bin/`nobj/" | Set-Content "$p\.gitignore" -Encoding ASCII      # deliberately WITHOUT .claude/ (an old project)
    # a legacy, generated, TRACKED docs\API-SURFACE.md - what every pre-0.60.0 .NET project has
    "# API surface (generated - do not edit)`n`nold" | Set-Content "$p\docs\API-SURFACE.md" -Encoding UTF8
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $b = (dotnet build "tests\App.IntegrationTests\App.IntegrationTests.csproj" -nologo -v q 2>&1 | Out-String); $bc = $LASTEXITCODE
    $ErrorActionPreference = $prev; Pop-Location
    Assert ($bc -eq 0) "fixture build failed:`n$b"

    # before regeneration, -Lookup still answers from the legacy copy (no crash, a clean 'no match')
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "api-surface.ps1") -ProjectDir $p -Lookup "Nothing" 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 1) "lookup against a legacy-only surface did not exit 1 for a miss"

    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "api-surface.ps1") -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "api-surface failed:`n$o"
    $new = "$p\.claude\API-SURFACE.md"
    Assert (Test-Path $new) "no .claude\API-SURFACE.md was written:`n$o"
    $s = [System.IO.File]::ReadAllText($new)
    Assert ($s -match 'class Greeter\b') "the product type is missing from the surface"
    Assert ($s -notmatch 'GreeterTestHelper' -and $s -notmatch 'App\.IntegrationTests') "a TEST assembly is in the API surface"
    Assert (-not (Test-Path "$p\docs\API-SURFACE.md")) "the legacy docs\API-SURFACE.md was left in docs\"
    Assert (-not ((git -C $p ls-files -- docs/API-SURFACE.md | Out-String).Trim())) "docs/API-SURFACE.md is still tracked"
    git -C $p check-ignore -q -- ".claude/API-SURFACE.md" 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) ".claude/API-SURFACE.md is not git-ignored - close-unit would commit it"
    git -C $p add -A 2>&1 | Out-Null
    Assert ((git -C $p diff --cached --name-only | Out-String) -notmatch '\.claude/API-SURFACE') "the new surface got staged by git add -A"
    # lookup reads the new location
    $hit = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "api-surface.ps1") -ProjectDir $p -Lookup "Greeter" 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0 -and $hit -match 'Hello\(string name\)') "lookup did not find the product type in the new location:`n$hit"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #10 upgrade path: upgrade-project moves a generated docs\API-SURFACE.md out of docs\ and git; a hand-written one stays; IsTestProject rules" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $up = Join-Path $kit "upgrade-project.ps1"
    foreach ($case in @(@{ n = "gen"; head = "# API surface (generated - do not edit)"; moved = $true }, @{ n = "hand"; head = "# API surface notes (mine)"; moved = $false })) {
      $p = Join-Path $sb $case.n; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
      "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
      "$($case.head)`n`nbody" | Set-Content "$p\docs\API-SURFACE.md" -Encoding UTF8
      Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
      git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
      $ErrorActionPreference = $prev; Pop-Location
      & powershell -NoProfile -ExecutionPolicy Bypass -File $up -ProjectDir $p 2>&1 | Out-Null
      if ($case.moved) {
        Assert (-not (Test-Path "$p\docs\API-SURFACE.md")) "[$($case.n)] generated file was left in docs\"
        Assert (Test-Path "$p\.claude\API-SURFACE.md") "[$($case.n)] generated file was not moved to .claude\"
        Assert (-not ((git -C $p ls-files -- docs/API-SURFACE.md | Out-String).Trim())) "[$($case.n)] still tracked"
      } else {
        Assert (Test-Path "$p\docs\API-SURFACE.md") "[$($case.n)] a hand-written file was removed"
        Assert ((git -C $p ls-files -- docs/API-SURFACE.md | Out-String).Trim()) "[$($case.n)] a hand-written file was untracked"
      }
    }
    # the test-project rule, straight from the source (text in, verdict out)
    $cs = [System.IO.File]::ReadAllText((Join-Path $kit "local-tools\ApiSurface.cs"))
    Assert ($cs -match 'IsTestProject\(projName, projText\)') "the generator does not skip test projects"
    Assert ($cs -match 'Path\.Combine\(projectDir, "\.claude", "API-SURFACE\.md"\)') "the generator's default output is not .claude\"
    $nameRx = '(^|[._-])(Unit|Integration|Functional|Acceptance|E2E|EndToEnd)?(Tests?|Specs?)$'
    Assert ($cs.Contains($nameRx)) "the name rule in ApiSurface.cs changed - update this case"
    foreach ($yes in @("Gdn.IntegrationTests", "App.Tests", "App.UnitTests", "App.Test", "Tests", "My_E2ETests")) { Assert ($yes -match $nameRx) "$yes should be a test project" }
    foreach ($no in @("Gdn.Cli", "Latest", "Contest.Core", "App.Testing.Tools", "Attestation")) { Assert ($no -notmatch $nameRx) "$no should NOT be a test project" }
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #12: CLAUDE.md's optional 'Fast test:' runs on EVERY task close and blocks it; no line = unchanged; a story close runs the full suite instead" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -FastTest
    # a failing fast test stops an ordinary TASK close (the old kit ran no tests at all here)
    "x" | Set-Content "$p\scan.flag" -Encoding ASCII
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'FAST TESTS FAILED') "a failing fast test did not stop a task close:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.1' -Quiet)) "T1.1 was ticked over a failing fast test"
    $gl = @([System.IO.File]::ReadAllLines("$p\grades\gates-log.jsonl") | Where-Object { $_ -match 'fast tests failed' })
    Assert ($gl.Count -eq 1) "the fast-test refusal was not logged"
    Remove-Item "$p\scan.flag" -Force
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'fast tests verified \(1 test') "a passing fast test did not close the task:`n$($x.Out)"
    # the STORY close runs the full Test command, not the subset
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'tests verified \(3 test' -and $x.Out -notmatch 'fast tests') "the story close did not run the full suite (or ran the subset too):`n$($x.Out)"
    # (S1 rolled up above: give it its story-level close so a task of S2 may close - issue 14)
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 closed"); Assert ($x.Code -eq 0) "story-level close of S1:`n$($x.Out)"
    # a filter that selects nothing is a refusal, not a pass
    "@echo off`r`necho No test matches the given testcase filter`r`nexit /b 0" | Set-Content "$p\tools\fake-scan.cmd" -Encoding ASCII
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'RAN ZERO TESTS') "a fast test that selected nothing was accepted:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  # no 'Fast test:' line: a task close behaves exactly as before
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -notmatch '(?i)fast test') "a project with no Fast test line was affected:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  # the scaffold's placeholder is not a command, and it must not trip /build's Gate 1 grep
  $tmpl = [System.IO.File]::ReadAllText((Join-Path $kit "templates\generic\CLAUDE.md"))
  $line = [regex]::Match($tmpl, '(?m)^- Fast test: `([^`]+)`').Groups[1].Value
  Assert ($line.StartsWith('<optional')) "the template's Fast test placeholder is not an '<optional' placeholder: $line"
  Assert ($line -notmatch '<set in|<decided in|<how to stub') "the Fast test placeholder would trip /build Gate 1"
}

Test-Case "0.60.0 #14: a title that already starts with the id is not doubled, and a re-run makes no duplicate commit" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    # a scaffolded project has docs\RECIPES.md, which the first clean close appends its verified commands to
    Copy-Item (Join-Path $kit "templates\_common\docs\RECIPES.md") "$p\docs\RECIPES.md"
    git -C $p add -A 2>&1 | Out-Null; git -C $p -c user.name=t -c user.email=t@t commit -q -m recipes 2>&1 | Out-Null
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","T1.1: unit one")
    Assert ($x.Code -eq 0) "close failed:`n$($x.Out)"
    Assert ((git -C $p show --stat --format= HEAD | Out-String) -match 'docs/RECIPES\.md') "the verified-commands rows are not in the unit's own commit"
    Assert (-not ((git -C $p status --porcelain | Out-String).Trim())) "the first close left the tree dirty: $((git -C $p status --porcelain | Out-String).Trim())"
    $subj = (git -C $p log -1 --format=%s | Out-String).Trim()
    Assert ($subj -ceq "T1.1: unit one") "the subject is '$subj' (expected 'T1.1: unit one')"
    # other shapes agents pass: lower-case id, dash separator, the prefix twice
    foreach ($case in @(@{ id = "T2.1"; title = "t2.1 - unit two"; want = "T2.1: unit two" })) {
      $x = Invoke-Pf $p @("-Id",$case.id,"-Title",$case.title)
      Assert ($x.Code -eq 0) "close $($case.id) failed:`n$($x.Out)"
      $subj = (git -C $p log -1 --format=%s | Out-String).Trim()
      Assert ($subj -ceq $case.want) "the subject is '$subj' (expected '$($case.want)')"
    }
    # a title that merely MENTIONS the id later is left alone
    $n0 = [int]((git -C $p rev-list --count HEAD | Out-String).Trim())
    # re-run of an already-closed unit: exit 0, and NO second commit holding only gate-log lines
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","T1.1: unit one")
    Assert ($x.Code -eq 0) "the re-run failed:`n$($x.Out)"
    Assert ($x.Out -match 'no duplicate commit') "the re-run did not say it skipped the commit:`n$($x.Out)"
    $n1 = [int]((git -C $p rev-list --count HEAD | Out-String).Trim())
    Assert ($n1 -eq $n0) "a re-run of a closed unit made a commit ($n0 -> $n1): $((git -C $p log -1 --format=%s | Out-String).Trim())"
    Assert (-not ((git -C $p diff --cached --name-only | Out-String).Trim())) "the re-run left files staged"
    # ...and the gate-log lines it wrote are picked up by the next real close, not lost
    $x = Invoke-Pf $p @("-Id","T2.2","-Title","T2.2-compatible storage layer")
    Assert ($x.Code -eq 0) "next close failed:`n$($x.Out)"
    # a title that merely STARTS with the id followed by a hyphen is a title, not a doubled prefix
    Assert (((git -C $p log -1 --format=%s | Out-String).Trim()) -ceq "T2.2: T2.2-compatible storage layer") "a title beginning '<id>-' lost its first word: $((git -C $p log -1 --format=%s | Out-String).Trim())"
    Assert (-not ((git -C $p status --porcelain -- grades | Out-String).Trim())) "gate-log lines were left uncommitted after the next close"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #14: a story that rolled up to DONE owes its story-level close; tasks of other stories wait for it; the close always leaves a story commit" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "roll-up:`n$($x.Out)"
    Assert ($x.Out -match 'owes its story-level close') "the roll-up did not say what S1 still owes:`n$($x.Out)"
    Assert ((Get-Content "$p\.claude\.dad-story-open" -Raw) -match '(?m)^S1\s*$') "S1 was not recorded as open"
    # straight on to another story: refused, nothing ticked
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'STORY S1 IS DONE BUT NOT CLOSED') "a task of another story closed while S1 owed its close:`n$($x.Out)"
    Assert ($x.Out -match 'close-unit -Id S1') "the refusal does not give the command:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T2\.1' -Quiet)) "T2.1 was ticked anyway"
    # the story-level close: makes a commit "S1: ..." and clears the debt
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish")
    Assert ($x.Code -eq 0) "story-level close failed:`n$($x.Out)"
    Assert (@((git -C $p log --format=%s | Out-String) -split "`r?`n" | Where-Object { $_ -match '^S1: ' }).Count -eq 1) "there is not exactly one 'S1:' commit"
    Assert (-not (Test-Path "$p\.claude\.dad-story-open")) "S1 is still recorded as open after its story-level close"
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 0) "T2.1 still refused after S1 was closed:`n$($x.Out)"
    # a second story-level close of S1 does not add another commit
    $n0 = (git -C $p rev-list --count HEAD | Out-String).Trim()
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish")
    Assert ($x.Code -eq 0 -and ((git -C $p rev-list --count HEAD | Out-String).Trim()) -eq $n0) "a repeated story-level close made another commit"
  } finally { Remove-Sandbox $sb }

  # evidence beats the list: if the story commit exists (made elsewhere), a stale entry is dropped, not enforced
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    New-Item -ItemType Directory -Force "$p\.claude" | Out-Null
    "x" | Set-Content "$p\x.txt"; git -C $p add -A 2>&1 | Out-Null; git -C $p -c user.name=t -c user.email=t@t commit -q -m "S1: closed on another machine" 2>&1 | Out-Null
    [System.IO.File]::WriteAllText("$p\.claude\.dad-story-open", "S1`n")
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 0) "a stale open-story entry blocked a close although the story commit exists:`n$($x.Out)"
    Assert (-not (Test-Path "$p\.claude\.dad-story-open")) "the stale entry was not dropped"
  } finally { Remove-Sandbox $sb }

  # a clean tree at the story-level close still records the story (the -SkipVerify path writes no gate log)
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u","-SkipVerify"); $x = Invoke-Pf $p @("-Id","T1.2","-Title","u","-SkipVerify")
    Assert ($x.Code -eq 0) "setup:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 closed","-SkipVerify")
    # (0.61.0: this close also archives the story's task bodies, so the tree is no longer clean here and the
    #  ordinary commit path makes the story commit; the empty-commit path stays for a story with nothing to archive)
    Assert ($x.Code -eq 0 -and $x.Out -match 'story commit recorded|committed: \S+ S1: S1 closed') "a story-level close left no story commit:`n$($x.Out)"
    Assert ((git -C $p log -1 --format=%s | Out-String).Trim() -ceq "S1: S1 closed") "the story commit subject is wrong"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #15: scaffold creates grades\gates-log.jsonl in the initial commit; upgrade-project adds it to an older project" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "gen"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $p | Out-Null
    $log = "$p\grades\gates-log.jsonl"
    Assert (Test-Path $log) "new-project did not create grades\gates-log.jsonl"
    $rows = @([System.IO.File]::ReadAllLines($log) | Where-Object { $_ } | ForEach-Object { $_ | ConvertFrom-Json })
    Assert ($rows.Count -eq 2) "expected the genesis line plus the scaffold line, found $($rows.Count)"
    Assert ($rows[0].gate -eq "gates-log" -and $rows[0].reason -match 'log created') "line 1 is not the genesis line: $($rows[0].reason)"
    Assert ($rows[1].gate -eq "gates-log" -and $rows[1].decision -eq "allow" -and $rows[1].reason -match 'project scaffolded \(general, kit \d+\.\d+\.\d+\)') "line 2 is not the scaffold line: $($rows[1].reason)"
    $root = (git -C $p rev-list --max-parents=0 HEAD | Out-String).Trim()
    Assert ((git -C $p show --stat --format= $root | Out-String) -match 'grades/gates-log\.jsonl') "the gate log is not part of the scaffold's initial commit"
    Assert (-not ((git -C $p status --porcelain | Out-String).Trim())) "the scaffold left the tree dirty"
    # the scaffold line does not count as a gate decision in the ratchet's eyes (grade bytes unchanged) nor as a block
    Assert (@($rows | Where-Object { $_.decision -eq "block" }).Count -eq 0) "the scaffold wrote a block line"
  } finally { Remove-Sandbox $sb }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p 2>&1 | Out-Null
    Assert (Test-Path "$p\grades\gates-log.jsonl") "upgrade-project did not add the gate log to an older project"
    $before = [System.IO.File]::ReadAllText("$p\grades\gates-log.jsonl")
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p 2>&1 | Out-Null
    Assert ([System.IO.File]::ReadAllText("$p\grades\gates-log.jsonl") -eq $before) "a second upgrade appended to an existing gate log"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #18: a STORY close sweeps old scratch out of _tmp\ (a task close does not; recent files and git-tracked files stay)" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    New-Item -ItemType Directory -Force "$p\_tmp\bak" | Out-Null
    "old" | Set-Content "$p\_tmp\old-log.txt"; "old" | Set-Content "$p\_tmp\bak\old.orig"; "new" | Set-Content "$p\_tmp\in-flight.txt"
    $then = (Get-Date).AddHours(-5)
    foreach ($of in "$p\_tmp\old-log.txt", "$p\_tmp\bak\old.orig") { (Get-Item $of).LastWriteTime = $then; (Get-Item $of).CreationTime = $then }
    # a backup just COPIED from an old file: its write time is old, but it was created now - it must survive
    "copied" | Set-Content "$p\_tmp\just-copied.bak"; (Get-Item "$p\_tmp\just-copied.bak").LastWriteTime = $then
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1:`n$($x.Out)"
    Assert ((Test-Path "$p\_tmp\old-log.txt") -and (Test-Path "$p\_tmp\bak\old.orig")) "a TASK close swept _tmp\ (only a story close should)"
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "story close:`n$($x.Out)"
    Assert (-not (Test-Path "$p\_tmp\old-log.txt")) "old scratch survived the story close"
    Assert (-not (Test-Path "$p\_tmp\bak")) "an emptied scratch sub-folder was left behind"
    Assert (Test-Path "$p\_tmp\in-flight.txt") "a file written minutes ago was swept (another agent may be using it)"
    Assert (Test-Path "$p\_tmp\just-copied.bak") "a file created just now was swept because its WRITE time was old (a fresh copy of an old file)"
    Assert (Test-Path "$p\_tmp") "_tmp\ itself was removed"
    Assert ($x.Out -match '_tmp\\ swept at story close: 2 scratch file') "the sweep was not reported:`n$($x.Out)"
    Assert (-not ((git -C $p status --porcelain | Out-String).Trim())) "the sweep left the tree dirty"
  } finally { Remove-Sandbox $sb }

  # tidy -TmpOnly on its own: a dry run removes nothing; files git TRACKS under _tmp are never swept
  $sb = New-Sandbox
  try {
    $td = Join-Path $kit "tidy.ps1"
    $p = Join-Path $sb "p"; New-Item -ItemType Directory -Force "$p\docs","$p\_tmp" | Out-Null
    "# Project: t" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "a" | Set-Content "$p\_tmp\a.txt"; (Get-Item "$p\_tmp\a.txt").LastWriteTime = (Get-Date).AddHours(-9); (Get-Item "$p\_tmp\a.txt").CreationTime = (Get-Date).AddHours(-9)
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $td -ProjectDir $p -TmpOnly -OlderThanHours 1 | Out-String)
    Assert ((Test-Path "$p\_tmp\a.txt") -and $o -match 'dry run') "a dry run removed a file or did not say it was one:`n$o"
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m "tracks _tmp"
    $ErrorActionPreference = $prev; Pop-Location
    # one tracked file must not switch the whole sweep off: the untracked old file beside it still goes
    "b" | Set-Content "$p\_tmp\b.txt"; (Get-Item "$p\_tmp\b.txt").LastWriteTime = (Get-Date).AddHours(-9); (Get-Item "$p\_tmp\b.txt").CreationTime = (Get-Date).AddHours(-9)
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $td -ProjectDir $p -Fix -TmpOnly -OlderThanHours 1 | Out-String)
    Assert ((Test-Path "$p\_tmp\a.txt") -and $o -match 'tracked by git and were left alone') "a git-tracked file under _tmp\ was swept, or the skip was silent:`n$o"
    Assert (-not (Test-Path "$p\_tmp\b.txt")) "an untracked old file was kept because another file in _tmp\ is tracked:`n$o"
  } finally { Remove-Sandbox $sb }
}

# Review of 2026-11-24: a project path in 8.3 SHORT form (C:\Users\KOVERM~1\...) made the tracked-file list
# miss. Resolve-Path keeps the short form, Get-ChildItem's FullName is always the long one, so no swept file
# ever matched a tracked one and tidy deleted a file git tracks. The case above only ever used a long path.
Test-Case "S47 AC1: tidy -TmpOnly given an 8.3 short project path keeps the git-tracked file under _tmp\ and sweeps the untracked one" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  # longer than 8 characters and with a space, so the volume has to generate a short name for it
  $long = Join-Path $sb "short path project"; New-Item -ItemType Directory -Force "$long\docs","$long\_tmp" | Out-Null
  "# Project: t" | Set-Content "$long\CLAUDE.md" -Encoding UTF8
  $longFull = (Get-Item -LiteralPath $long).FullName
  $short = [string](cmd /c "for %I in (`"$long`") do @echo %~sI" | Select-Object -First 1)
  $short = $short.Trim()
  # Skip-Case travels as an exception, so it is called BEFORE the case's own try
  if (-not $short -or -not (Test-Path -LiteralPath $short) -or $short -eq $longFull) {
    Remove-Sandbox $sb
    Skip-Case "8.3 short names are disabled on the volume that holds TEMP"
  }
  try {
    $then = (Get-Date).AddHours(-9)
    "a" | Set-Content "$long\_tmp\a.txt"; (Get-Item "$long\_tmp\a.txt").LastWriteTime = $then; (Get-Item "$long\_tmp\a.txt").CreationTime = $then
    Push-Location $long; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m "tracks _tmp"
    $ErrorActionPreference = $prev; Pop-Location
    "b" | Set-Content "$long\_tmp\b.txt"; (Get-Item "$long\_tmp\b.txt").LastWriteTime = $then; (Get-Item "$long\_tmp\b.txt").CreationTime = $then
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "tidy.ps1") -ProjectDir $short -Fix -TmpOnly -OlderThanHours 1 | Out-String)
    Assert (Test-Path "$long\_tmp\a.txt") "a git-tracked file under _tmp\ was swept when -ProjectDir was the short form '$short':`n$o"
    Assert (-not (Test-Path "$long\_tmp\b.txt")) "the untracked old file beside the tracked one was kept:`n$o"
    Assert ($o -match 'tracked by git and were left alone') "the tracked file was kept but tidy did not say so:`n$o"
  } finally { Remove-Sandbox $sb }
}

# The same review, through the real entry point: close-unit.ps1 kept the short form in $proj (Resolve-Path),
# handed it to tidy at the story close and sliced long FullNames with its length.
Test-Case "S47 AC2: a story close with -ProjectDir in 8.3 short form keeps tracked scratch, sweeps untracked scratch and leaves the tree clean" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  # the fixture lands in <sandbox>\long fixture folder\proj: a parent the volume has to give a short name
  $p = New-PfFixture (Join-Path $sb "long fixture folder")
  $pFull = (Get-Item -LiteralPath $p).FullName
  $short = [string](cmd /c "for %I in (`"$p`") do @echo %~sI" | Select-Object -First 1)
  $short = $short.Trim()
  # Skip-Case travels as an exception, so it is called BEFORE the case's own try
  if (-not $short -or -not (Test-Path -LiteralPath $short) -or $short -eq $pFull) {
    Remove-Sandbox $sb
    Skip-Case "8.3 short names are disabled on the volume that holds TEMP"
  }
  try {
    New-Item -ItemType Directory -Force "$p\_tmp" | Out-Null
    "keep" | Set-Content "$p\_tmp\keep.txt"
    # the fixture's .gitignore lists _tmp/, so the tracked scratch file has to be forced in
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git -C $p add -f _tmp/keep.txt; git -C $p -c user.name=t -c user.email=t@t commit -q -m "tracks scratch"
    $ErrorActionPreference = $prev
    Assert ((git -C $p ls-files _tmp/keep.txt | Out-String).Trim()) "fixture: _tmp/keep.txt did not become a tracked file"
    "old" | Set-Content "$p\_tmp\old-log.txt"
    $then = (Get-Date).AddHours(-5)
    foreach ($of in "$p\_tmp\keep.txt", "$p\_tmp\old-log.txt") { (Get-Item $of).LastWriteTime = $then; (Get-Item $of).CreationTime = $then }
    $x = Invoke-Pf $short @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1 with -ProjectDir '$short':`n$($x.Out)"
    $x = Invoke-Pf $short @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "story close with -ProjectDir '$short':`n$($x.Out)"
    Assert (-not (Test-Path "$p\_tmp\old-log.txt")) "old untracked scratch survived a story close given the short path '$short':`n$($x.Out)"
    Assert (Test-Path "$p\_tmp\keep.txt") "a git-tracked file under _tmp\ was swept by a story close given the short path '$short':`n$($x.Out)"
    Assert (-not ((git -C $p status --porcelain | Out-String).Trim())) "the story close left the tree dirty"
  } finally { Remove-Sandbox $sb }
}

# The same review, close-unit's own arithmetic. With the short form in $root / $proj, FullName.Substring(<short
# length>) starts INSIDE the long project path, so the end of that path was read as the start of the file's
# relative path. For a project under a folder named _tmp (or bin, obj, .git) every file then looked like
# scratch or build output: a lock-blocked build counted as current although a source was newer, and a grade
# card's citation of a real file was refused as missing. The AC2 case above cannot see either (tidy
# normalises its own input), so this one fails when close-unit.ps1 goes back to Resolve-Path.
Test-Case "S47: with a short-form project path under a folder named _tmp, a newer source still makes a locked build output stale and a grade-card citation still resolves" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  # "\_tmp\proj" is shorter than what the long folder name loses in its short form, so the slice lands before it
  $p = Join-Path $sb "long fixture folder\_tmp\proj"
  New-Item -ItemType Directory -Force "$p\docs","$p\src","$p\bin\Release","$p\tools","$p\grades" | Out-Null
  $pFull = (Get-Item -LiteralPath $p).FullName
  $short = [string](cmd /c "for %I in (`"$p`") do @echo %~sI" | Select-Object -First 1)
  $short = $short.Trim()
  # Skip-Case travels as an exception, so it is called BEFORE the case's own try
  if (-not $short -or -not (Test-Path -LiteralPath $short) -or $short -eq $pFull) {
    Remove-Sandbox $sb
    Skip-Case "8.3 short names are disabled on the volume that holds TEMP"
  }
  try {
    # the slice has to start at or before the "\" in front of "_tmp" ("\_tmp\proj" is 10 characters)
    Assert ($pFull.Length - $short.Length -ge 10) "fixture: short form is not short enough to expose the slice ('$short' against '$pFull')"
    # Test-BuildOutputCurrent, called the way close-unit calls it (locked output, project dir)
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $kit "close-unit.ps1"), [ref]$null, [ref]$null)
    $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Test-BuildOutputCurrent' }, $true)
    Assert ($null -ne $fn) "Test-BuildOutputCurrent is not defined in close-unit.ps1"
    . ([scriptblock]::Create($fn.Extent.Text))
    "class A {}" | Set-Content "$p\src\a.cs"; "x" | Set-Content "$p\bin\Release\app.exe"
    (Get-Item "$p\src\a.cs").LastWriteTime = (Get-Date).AddMinutes(-10)
    (Get-Item "$p\bin\Release\app.exe").LastWriteTime = (Get-Date).AddMinutes(-5)
    Assert (Test-BuildOutputCurrent "$p\bin\Release\app.exe" $short) "older sources should mean current (short project path '$short')"
    "class B {}" | Set-Content "$p\src\b.cs"   # now, newer than the exe
    Assert (-not (Test-BuildOutputCurrent "$p\bin\Release\app.exe" $short)) "a newer .cs was ignored: with the short project path '$short' every source looked as if it were under _tmp\"

    # Test-GradeCard through the real entry point: the card cites a file by its leaf name; it exists once, in tools\
    "# Stories`n`n### Story S1: One   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# stub`n" | Set-Content "$p\tools\helper.ps1" -Encoding UTF8
    ("# Grade - S1`n`n## Grade history`n| 1 | 2026-11-24 | A | initial |`n`n## Assessment`n" + ('detail. ' * 120) + " See ``helper.ps1:1``.`n## Suggestions`n1. none") |
      Set-Content "$p\grades\S1_GRADE.md" -Encoding UTF8
    Push-Location $p
    $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "close-unit.ps1") -Id S1 -Title "One" -ProjectDir $short -NoReindex -SkipVerify -RequireGrade 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "a card citing helper.ps1:1 (it exists, in tools\) was refused with the short project path '$short':`n$out"
    Assert (Select-String "$p\docs\STORIES.md" -Pattern 'Story S1.*Status: DONE' -Quiet) "did not mark the story DONE"
  } finally { Remove-Sandbox $sb }
}

# The same review, second round: the long-form line first trimmed every trailing "\", which turned a drive
# root (C:\) into 'C:' - drive-RELATIVE, so Push-Location, git -C and every child script given -ProjectDir
# would act on the cwd of that drive. A real drive-root project needs a root or a subst mapping (a machine
# change), so the guard is held at source level, and by tidy's refusal, which prints the path it took.
Test-Case "S47: a drive-root project path is not trimmed to a drive-relative 'C:' (close-unit, tidy, ratchet)" {
  foreach ($f in "close-unit.ps1", "tidy.ps1", "ratchet.ps1") {
    $ln = @([System.IO.File]::ReadAllLines((Join-Path $kit $f)) | Where-Object { $_ -match '^\s*\$proj\s*=\s*\(Get-Item -LiteralPath \$ProjectDir' })
    Assert ($ln.Count -eq 1) "$f : expected ONE line assigning `$proj from Get-Item -LiteralPath `$ProjectDir, found $($ln.Count)"
    Assert ($ln[0].Contains('GetPathRoot(')) "$f : the trim of `$proj is not guarded by the path root: $($ln[0])"
    Assert (-not $ln[0].Contains(".FullName.TrimEnd('\')")) "$f : `$proj is trimmed unguarded, so a drive root becomes drive-relative: $($ln[0])"
  }
  # the same guard on the fourth normalising line: $root inside Test-BuildOutputCurrent (close-unit.ps1)
  $rl = @([System.IO.File]::ReadAllLines((Join-Path $kit "close-unit.ps1")) | Where-Object { $_ -match '^\s*\$root\s*=\s*\(Get-Item -LiteralPath \$projDir' })
  Assert ($rl.Count -eq 1) "close-unit.ps1 : expected ONE line assigning `$root from Get-Item -LiteralPath `$projDir, found $($rl.Count)"
  Assert ($rl[0].Contains('GetPathRoot(')) "close-unit.ps1 : the trim of `$root is not guarded by the path root: $($rl[0])"
  Assert (-not $rl[0].Contains(".FullName.TrimEnd(")) "close-unit.ps1 : `$root is trimmed unguarded, so a drive root becomes drive-relative: $($rl[0])"
  # a dry run (no -Fix) that must be refused before it looks at anything; the refusal quotes the path as taken
  $rootDir = $env:SystemDrive + '\'
  $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "tidy.ps1") -ProjectDir $rootDir -TmpOnly 2>&1 | Out-String)
  Assert ($LASTEXITCODE -eq 2 -and $o -match 'REFUSING') "tidy did not refuse the drive root '$rootDir' (exit $LASTEXITCODE):`n$o"
  Assert ($o -match [regex]::Escape("REFUSING: '$rootDir'")) "tidy took the drive root as something other than '$rootDir':`n$o"
}

# The same review, the suite's own check: the S29 and S33 conflict cases compared Get-ChildItem's long
# FullName against a profile path built from a short-form TEMP, so the AppData\Roaming that the host creates
# was reported as an install write. Both now go through Get-SandboxWrites; this proves it on a real short path.
Test-Case "S47 AC3: the sandbox-write check ignores the host's AppData when the profile path is in 8.3 short form, and still reports a real write" {
  $sb = New-Sandbox
  # longer than 8 characters and with spaces, so the volume has to generate a short name for it
  $h = Join-Path $sb "home profile dir"; New-Item -ItemType Directory -Force "$h\AppData\Roaming" | Out-Null
  $hFull = (Get-Item -LiteralPath $h).FullName
  $short = [string](cmd /c "for %I in (`"$h`") do @echo %~sI" | Select-Object -First 1)
  $short = $short.Trim()
  # Skip-Case travels as an exception, so it is called BEFORE the case's own try
  if (-not $short -or -not (Test-Path -LiteralPath $short) -or $short -eq $hFull) {
    Remove-Sandbox $sb
    Skip-Case "8.3 short names are disabled on the volume that holds TEMP"
  }
  try {
    $w = @(Get-SandboxWrites $short)
    Assert ($w.Count -eq 0) "the host's AppData under the short profile path '$short' was reported as a write: $(($w | ForEach-Object { $_.FullName }) -join ', ')"
    "{}" | Set-Content "$h\settings.json" -Encoding ASCII
    $w = @(Get-SandboxWrites $short)
    Assert ($w.Count -eq 1) "expected the ONE seeded write under '$short', got $($w.Count): $(($w | ForEach-Object { $_.FullName }) -join ', ')"
    Assert ($w[0].Name -eq 'settings.json') "the reported write is not settings.json: $($w[0].FullName)"
    # a write INSIDE AppData stays out of the list (the documented exemption), and the long form answers the same
    "x" | Set-Content "$h\AppData\Roaming\host.txt" -Encoding ASCII
    Assert (@(Get-SandboxWrites $short).Count -eq 1) "a file under AppData was counted as a write through the short path '$short'"
    Assert (@(Get-SandboxWrites $hFull).Count -eq 1) "the long profile path '$hFull' did not report the same single write"
  } finally { Remove-Sandbox $sb }
}

# The same review, the ratchet's .ps1 scan (T47.4): it leaves out _tmp, bin, obj ... BELOW the project by
# cutting the project path off each file's FullName. ratchet.ps1 kept the short form in $proj (Resolve-Path)
# while FullName is long, so nothing was cut, the "_tmp" in the path that LEADS to the project counted as a
# scratch folder, and the whole suite read 0.
Test-Case "S47 AC6: the ratchet counts a .ps1 suite when -ProjectDir is in 8.3 short form and the project sits under a folder named _tmp" {
  $sb = New-Sandbox
  # a parent the volume has to give a short name, then the folder name the scan leaves out
  $p = Join-Path $sb "long fixture folder\_tmp\proj"
  New-Item -ItemType Directory -Force "$p\docs" | Out-Null
  $pFull = (Get-Item -LiteralPath $p).FullName
  $short = [string](cmd /c "for %I in (`"$p`") do @echo %~sI" | Select-Object -First 1)
  $short = $short.Trim()
  # Skip-Case travels as an exception, so it is called BEFORE the case's own try
  if (-not $short -or -not (Test-Path -LiteralPath $short) -or $short -eq $pFull) {
    Remove-Sandbox $sb
    Skip-Case "8.3 short names are disabled on the volume that holds TEMP"
  }
  try {
    @("# Project: t","","## Build / test","- Build: ``exit 0``","- Test:  ``exit 0``") |
      Set-Content "$p\CLAUDE.md" -Encoding UTF8
    (1..3 | ForEach-Object { 'Test-Case "case ' + $_ + '" { }' }) | Set-Content "$p\tests.ps1" -Encoding ASCII
    $r = Join-Path $kit "ratchet.ps1"
    $now = { param([string]$dir) [int]((& powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $dir -Json 2>$null) -join "`n" | ConvertFrom-Json).current.tests }
    $n = & $now $pFull
    Assert ($n -eq 3) "fixture: the long project path '$pFull' did not count the 3 definitions (got $n)"
    $n = & $now $short
    Assert ($n -eq 3) "the short project path '$short' counted $n of the 3 definitions - the _tmp folder ABOVE the project was taken for a scratch folder inside it"
    # the baseline lands in the project whichever spelling names it
    & powershell -NoProfile -ExecutionPolicy Bypass -File $r -ProjectDir $short -Update | Out-Null
    Assert (Test-Path -LiteralPath "$p\.claude\.dad-ratchet.json") "-Update with the short project path did not write the baseline into the project"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.60.0 #16 (warning part): close-unit and dad-doctor WARN when the shell is elevated, and stay quiet when it is not" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  $keep = $env:DAD_ASSUME_ELEVATED
  try {
    $p = New-PfFixture $sb
    $env:DAD_ASSUME_ELEVATED = '1'
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0) "an elevated shell must WARN, not block:`n$($x.Out)"
    Assert ($x.Out -match 'WARN this shell is ELEVATED') "close-unit did not warn about an elevated shell:`n$($x.Out)"
    Push-Location $p
    try { $d = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") 2>&1 | Out-String) } finally { Pop-Location }
    Assert ($d -match '(?m)WARN.*shell\s+ELEVATED') "dad-doctor did not warn about an elevated shell"
    $env:DAD_ASSUME_ELEVATED = '0'
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -notmatch '(?i)elevated') "close-unit mentioned elevation in a normal shell:`n$($x.Out)"
    Push-Location $p
    try { $d = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "dad-doctor.ps1") 2>&1 | Out-String) } finally { Pop-Location }
    Assert ($d -match '(?m)OK.*shell\s+not elevated') "dad-doctor did not report a normal shell as OK"
  } finally { $env:DAD_ASSUME_ELEVATED = $keep; Remove-Sandbox $sb }
}

# ---------------------------------------------------------------- S49 AC2: /proto's one check (proto-check.ps1)
# /proto had no build, no test and no commit anywhere, so a pass could end on code nobody had run. It has no
# task or story id either, so close-unit cannot be its check. proto-check.ps1 is "build, test, commit on
# green" and nothing else: the cases below run the real entry point on the close-unit fixture project.
Test-Case "S49 AC2: dad proto-check builds, tests and commits on green, and commits nothing on red" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $guard = Join-Path $kit "dad-guard.ps1"
  $lastPc = { param($d) $l = @(Get-GL $d "proto-check"); if ($l.Count) { $l[$l.Count - 1] } else { $null } }
  $staged = { param($d) (git -C $d diff --cached --name-only | Out-String).Trim() }

  # --- one project through whole passes: red tests, green, nothing changed (twice), a second pass ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $tasks0 = [System.IO.File]::ReadAllText("$p\docs\TASKS.md"); $stories0 = [System.IO.File]::ReadAllText("$p\docs\STORIES.md")
    $n0 = Get-PfCommitCount $p
    # what a /proto pass leaves behind: a DRAFT design with a dated decision, and code
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: DRAFT`n`n- 2026-11-24: csv export writes to stdout" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "public class Tool { }" | Set-Content "$p\src\Tool.cs" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "fixture: the stop guard does not block the uncommitted code this pass wrote"

    # (c) red tests: no commit, exit 1, a block line - and the stop guard keeps blocking
    "x" | Set-Content "$p\fail.flag"
    $x = Invoke-ProtoCheck $p "csv export"
    Assert ($x.Code -eq 1) "(c) red tests: exit $($x.Code), expected 1:`n$($x.Out)"
    Assert ((Get-PfCommitCount $p) -eq $n0) "(c) red tests: a commit was made:`n$($x.Out)"
    Assert ($x.Out -match '(?i)tests\s+failed' -and $x.Out -match '(?i)nothing\s+was\s+committed') "(c) red tests: the output does not say the tests failed and nothing was committed:`n$($x.Out)"
    Assert ($x.Out -match 'Total: 3') "(c) red tests: the tail of the failing output was not printed:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "block" -and $g.reason -match 'tests failed') "(c) red tests: the last proto-check gate line is not a block naming the tests: $($g | ConvertTo-Json -Compress)"
    Assert (-not (& $staged $p)) "(c) red tests: something was left staged: $(& $staged $p)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 1) "(c) a RED proto-check satisfied the stop guard"
    Remove-Item "$p\fail.flag" -Force

    # (a) green with a Test: line: exactly ONE commit, 'proto: <title>', a clean tree, the allow line INSIDE it
    $x = Invoke-ProtoCheck $p "csv export"
    Assert ($x.Code -eq 0) "(a) green: exit $($x.Code), expected 0:`n$($x.Out)"
    Assert ((Get-PfCommitCount $p) -eq ($n0 + 1)) "(a) green: expected exactly ONE new commit, got $((Get-PfCommitCount $p) - $n0):`n$($x.Out)"
    Assert ((Get-PfSubject $p) -ceq "proto: csv export") "(a) green: the commit subject is '$(Get-PfSubject $p)', expected 'proto: csv export'"
    Assert (-not (Get-PfDirty $p)) "(a) green: the tree is not clean after the commit:`n$(Get-PfDirty $p)"
    $sha = (git -C $p rev-parse --short HEAD | Out-String).Trim()
    Assert ($x.Out.Contains($sha)) "(a) green: the output does not print the short sha ${sha}:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "allow" -and $g.reason -match 'build ok' -and $g.reason -match '3 test\(s\) ran') "(a) green: the last proto-check gate line is not an allow naming the build and the 3 tests: $($g | ConvertTo-Json -Compress)"
    $inHead = @((git -C $p show "HEAD:grades/gates-log.jsonl" | Out-String) -split "`r?`n" | Where-Object { $_.Trim() })
    Assert ($inHead.Count -gt 0) "(a) green: grades/gates-log.jsonl is not in the commit"
    $lastInHead = $inHead[$inHead.Count - 1] | ConvertFrom-Json
    Assert ($lastInHead.gate -eq "proto-check" -and $lastInHead.decision -eq "allow" -and $lastInHead.ts -eq $g.ts) "(a) green: the allow line is not INSIDE the commit (the committed log ends with: $($inHead[$inHead.Count - 1]))"
    $stat = (git -C $p show --stat --format=%s HEAD | Out-String)
    Assert ($stat -match 'src/Tool\.cs' -and $stat -match 'docs/DESIGN\.md' -and $stat -match 'gates-log\.jsonl') "(a) green: the commit does not hold the pass's files and the gate log:`n$stat"
    # the Stop hook: the same evidence a close-unit close leaves (a commit, and the stamp)
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "(a) the stop guard still blocks after a green proto-check"
    Assert (Test-Path "$p\.claude\.dad-verified") "(a) a green proto-check did not write the .dad-verified stamp close-unit writes"

    # (g) nothing changed: exit 0 and NO new commit. The run's own gate-log line is all it leaves, and that
    #     line alone is never a reason to commit - so the second round still commits nothing.
    foreach ($round in 1..2) {
      $x = Invoke-ProtoCheck $p "csv export"
      Assert ($x.Code -eq 0) "(g) round ${round}: exit $($x.Code), expected 0:`n$($x.Out)"
      Assert ((Get-PfCommitCount $p) -eq ($n0 + 1)) "(g) round ${round}: a run with nothing changed made a commit:`n$($x.Out)"
      Assert ($x.Out -match '(?i)nothing\s+to\s+commit') "(g) round ${round}: the output does not say there was nothing to commit:`n$($x.Out)"
      $d = Get-PfDirty $p
      Assert (-not $d -or $d -match '^M\s+grades/gates-log\.jsonl$') "(g) round ${round}: the run left more than its own gate-log line: $d"
    }
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "allow" -and $g.reason -match 'nothing to commit') "(g) the last proto-check gate line is not an allow saying nothing to commit: $($g | ConvertTo-Json -Compress)"

    # (h) a leading 'proto:' in -Title is not doubled; the lines (g) left ride along, so the tree is clean again
    "public class Tool2 { }" | Set-Content "$p\src\Tool2.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "proto: second pass"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 2)) "(h) second pass: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s):`n$($x.Out)"
    Assert ((Get-PfSubject $p) -ceq "proto: second pass") "(h) the commit subject is '$(Get-PfSubject $p)', expected 'proto: second pass'"
    Assert (-not (Get-PfDirty $p)) "(h) the tree is not clean after the second pass:`n$(Get-PfDirty $p)"
    # a title with nothing in it after the prefix is a usage error, not a commit named 'proto:'
    "public class Tool3 { }" | Set-Content "$p\src\Tool3.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "proto:"
    Assert ($x.Code -ne 0 -and (Get-PfCommitCount $p) -eq ($n0 + 2)) "a -Title that is empty once 'proto:' is stripped was accepted (exit $($x.Code)):`n$($x.Out)"

    # (i) NOT a unit close: headings untouched, no evidence file, nothing new in docs\, no ratchet, no close line
    Assert ([System.IO.File]::ReadAllText("$p\docs\TASKS.md") -ceq $tasks0) "(i) proto-check changed docs\TASKS.md"
    Assert ([System.IO.File]::ReadAllText("$p\docs\STORIES.md") -ceq $stories0) "(i) proto-check changed docs\STORIES.md"
    $gradeFiles = (@(Get-ChildItem "$p\grades" -File -Recurse | ForEach-Object { $_.Name }) | Sort-Object) -join ","
    Assert ($gradeFiles -eq "gates-log.jsonl") "(i) grades\ holds more than the gate log (an evidence file?): $gradeFiles"
    $docFiles = (@(Get-ChildItem "$p\docs" -File -Recurse | ForEach-Object { $_.Name }) | Sort-Object) -join ","
    Assert ($docFiles -eq "DESIGN.md,STORIES.md,TASKS.md") "(i) proto-check wrote into docs\ (a STATUS snapshot, RECIPES, an archive?): $docFiles"
    Assert (-not (Test-Path "$p\.claude\.dad-ratchet.json")) "(i) proto-check ran the ratchet (a baseline file appeared)"
    Assert (@(Get-GL $p "ratchet").Count -eq 0 -and @(Get-GL $p "close-unit-refusal").Count -eq 0) "(i) proto-check logged under the ratchet's or close-unit's gate id"
  } finally { Remove-Sandbox $sb }

  # --- (b) red build, then no Build: line at all ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    "@echo off`r`necho widget.cs(3,1): error XY1234: widget broke`r`nexit /b 1" | Set-Content "$p\tools\fake-build.cmd" -Encoding ASCII
    $cm = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert ($cm.Contains('`exit 0`')) "fixture: New-PfFixture's Build line changed shape"
    [System.IO.File]::WriteAllText("$p\CLAUDE.md", $cm.Replace('`exit 0`', '`tools\fake-build.cmd`'), (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-ProtoCheck $p "widget"
    Assert ($x.Code -eq 1) "(b) red build: exit $($x.Code), expected 1:`n$($x.Out)"
    Assert ((Get-PfCommitCount $p) -eq $n0) "(b) red build: a commit was made:`n$($x.Out)"
    Assert ($x.Out -match 'widget broke') "(b) red build: the tail of the failing build output was not printed:`n$($x.Out)"
    Assert ($x.Out -notmatch 'fake-test') "(b) red build: the tests ran although the build was red:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "block" -and $g.reason -match 'build failed') "(b) red build: the last proto-check gate line is not a block naming the build: $($g | ConvertTo-Json -Compress)"
    Assert (-not (& $staged $p)) "(b) red build: something was left staged: $(& $staged $p)"
    Assert (-not (Test-Path "$p\.claude\.dad-verified")) "(b) a red build wrote the .dad-verified stamp"

    "# Project: t`n`n## Build / test`n- Test:  ``tools\fake-test.cmd``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "widget"
    Assert ($x.Code -eq 1 -and (Get-PfCommitCount $p) -eq $n0) "no Build: line: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - expected 1 and none:`n$($x.Out)"
    Assert ($x.Out -match '(?i)no\s+build\s+command' -and $x.Out -notmatch 'fake-test') "no Build: line: the output does not say so, or the tests ran anyway:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "block" -and $g.reason -match 'no build command') "no Build: line: no block line saying so: $($g | ConvertTo-Json -Compress)"
  } finally { Remove-Sandbox $sb }

  # --- (d) a test command that reports ZERO tests is red ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    "@echo off`r`necho Total: 0`r`nexit /b 0" | Set-Content "$p\tools\fake-test.cmd" -Encoding ASCII
    $x = Invoke-ProtoCheck $p "zero"
    Assert ($x.Code -eq 1 -and (Get-PfCommitCount $p) -eq $n0) "(d) zero tests: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - expected 1 and none:`n$($x.Out)"
    Assert ($x.Out -match '(?i)zero\s+tests') "(d) zero tests: the output does not say zero tests ran:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "block" -and $g.reason -match 'zero tests') "(d) zero tests: no block line saying so: $($g | ConvertTo-Json -Compress)"
  } finally { Remove-Sandbox $sb }

  # --- (e) a Fast test: line runs INSTEAD of Test: (Test: would fail here; the scan reports 1 test, not 3) ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -FastTest
    $n0 = Get-PfCommitCount $p
    "x" | Set-Content "$p\fail.flag"
    "public class More { }" | Set-Content "$p\tests\More.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "fast"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) "(e) Fast test present: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - the failing Test: command ran instead of Fast test:?`n$($x.Out)"
    Assert ($x.Out -match 'fake-scan' -and $x.Out -notmatch 'fake-test') "(e) the output does not show the Fast test command alone:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "allow" -and $g.reason -match '1 test\(s\) ran') "(e) the allow line does not carry the Fast test's count (1): $($g | ConvertTo-Json -Compress)"
    # and a red Fast test is red
    "x" | Set-Content "$p\scan.flag"
    "public class More2 { }" | Set-Content "$p\tests\More2.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "fast"
    Assert ($x.Code -eq 1 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) "(e) a red Fast test: exit $($x.Code), $((Get-PfCommitCount $p) - $n0 - 1) new commit(s) - expected 1 and none:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }

  # --- (f) no test line: build only is YELLOW, by the rule of the no-count case below (S49 grade card: a run
  #     that tested nothing was reported 'proto-check OK' and stamped verified, BETTER than a run whose tests
  #     printed no count). Exit 0, one commit, ONE warning, the reason on the result line, no stamp.
  #     And a folder that is no repository. ---
  # the lines of an output that say nothing was tested, apart from the result line (which repeats the reason)
  $untestedLines = { param($o) @(($o -split "`r?`n") | Where-Object { $_ -match '(?i)nothing\s+(was\s+)?tested' -and $_ -notmatch '^proto-check ' }) }
  # the lines that say "verified" about anything but the build
  $verifiedLines = { param($o) @(($o -split "`r?`n") | Where-Object { $_ -match '(?i)verified' -and $_ -notmatch '^\s*ok\s+build verified\b' }) }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    "# Project: t`n`n## Build / test`n- Build: ``exit 0``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "public class B { }" | Set-Content "$p\src\B.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "build only"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) "(f) no test line: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - expected 0 and one:`n$($x.Out)"
    Assert ((Get-PfSubject $p) -ceq "proto: build only" -and -not (Get-PfDirty $p)) "(f) no test line: subject '$(Get-PfSubject $p)', dirty: $(Get-PfDirty $p)"
    $said = @(& $untestedLines $x.Out)
    Assert ($said.Count -eq 1 -and $said[0] -cmatch '^\s*WARN\b.*NOTHING WAS TESTED') "(f) no test line: expected ONE line saying nothing was tested, a WARN - got $($said.Count):`n$($x.Out)"
    Assert ($x.Out -cmatch '(?m)^proto-check YELLOW - the build ran and NOTHING WAS TESTED' -and $x.Out -cnotmatch '(?m)^proto-check OK') "(f) no test line: the result line is not 'proto-check YELLOW - the build ran and NOTHING WAS TESTED ...' (or still says OK):`n$($x.Out)"
    $flat = $x.Out -replace '\s+', ' '
    Assert ($flat.Contains("'Fast test:'") -and $flat.Contains("'Test:'")) "(f) no test line: the output does not name the two CLAUDE.md lines that are missing:`n$($x.Out)"
    $v = @(& $verifiedLines $x.Out)
    Assert ($v.Count -eq 0) "(f) no test line: the output says 'verified' about more than the build: $($v -join ' | ')"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "allow" -and $g.reason -cmatch 'build ok, NOTHING TESTED - no test command \(yellow\)' -and $g.reason -cmatch 'committing as proto: build only') "(f) the allow line does not carry 'build ok, NOTHING TESTED - no test command (yellow)': $($g | ConvertTo-Json -Compress)"
    Assert (-not (Test-Path "$p\.claude\.dad-verified")) "(f) no test line: a run that tested nothing wrote the .dad-verified stamp"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
    Assert ($LASTEXITCODE -eq 0) "(f) no test line: the stop guard blocks after the yellow run although its commit left no uncommitted code"
    # build only with nothing to commit is still yellow, and still no stamp
    $x = Invoke-ProtoCheck $p "build only again"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) "(f) no test line, nothing changed: exit $($x.Code), $((Get-PfCommitCount $p) - $n0 - 1) new commit(s):`n$($x.Out)"
    Assert ($x.Out -cmatch '(?m)^proto-check YELLOW - ' -and $x.Out -match '(?i)nothing\s+to\s+commit') "(f) no test line, nothing changed: the output does not say YELLOW and nothing to commit:`n$($x.Out)"
    Assert (-not (Test-Path "$p\.claude\.dad-verified")) "(f) no test line, nothing changed: the .dad-verified stamp was written"

    $np = Join-Path $sb "plain"; New-Item -ItemType Directory -Force $np | Out-Null
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 2``" | Set-Content "$np\CLAUDE.md" -Encoding UTF8
    $x = Invoke-ProtoCheck $np "no repo"
    Assert ($x.Code -eq 0) "no repository: a green check exited $($x.Code), expected 0:`n$($x.Out)"
    Assert ($x.Out -match '(?i)no\s+git\s+repository' -and -not (Test-Path "$np\.git")) "no repository: the output does not say there is no repository to commit to (or one was created):`n$($x.Out)"
    Assert ($x.Out -cmatch '(?m)^proto-check OK \(not committed\)' -and (Test-Path "$np\.claude\.dad-verified")) "no repository: a green check does not end 'proto-check OK (not committed)', or left no stamp:`n$($x.Out)"
    # no repository AND no test line: yellow there too, one warning, and no stamp (the green run's is removed first)
    Remove-Item "$np\.claude\.dad-verified" -Force
    "# Project: t`n`n## Build / test`n- Build: ``exit 0``" | Set-Content "$np\CLAUDE.md" -Encoding UTF8
    $x = Invoke-ProtoCheck $np "no repo"
    Assert ($x.Code -eq 0 -and -not (Test-Path "$np\.git")) "no repository, no test line: exit $($x.Code), expected 0 (or a repository was created):`n$($x.Out)"
    Assert ($x.Out -cmatch '(?m)^proto-check YELLOW \(not committed\) - the build ran and NOTHING WAS TESTED' -and $x.Out -cnotmatch '(?m)^proto-check OK') "no repository, no test line: the result line is not 'proto-check YELLOW (not committed) - ...':`n$($x.Out)"
    $said = @(& $untestedLines $x.Out)
    Assert ($said.Count -eq 1 -and $said[0] -cmatch '^\s*WARN\b.*NOTHING WAS TESTED') "no repository, no test line: expected ONE WARN line saying nothing was tested, got $($said.Count):`n$($x.Out)"
    $g = & $lastPc $np
    Assert ($g -and $g.decision -eq "allow" -and $g.reason -cmatch 'NOTHING TESTED - no test command \(yellow\)' -and $g.reason -match 'nothing committed') "no repository, no test line: the allow line does not carry the condition: $($g | ConvertTo-Json -Compress)"
    Assert (-not (Test-Path "$np\.claude\.dad-verified")) "no repository, no test line: a run that tested nothing wrote the .dad-verified stamp"
    "# Project: t`n`n## Build / test`n- Build: ``exit 5``" | Set-Content "$np\CLAUDE.md" -Encoding UTF8
    $x = Invoke-ProtoCheck $np "no repo"
    Assert ($x.Code -eq 1) "no repository: a red build exited $($x.Code), expected 1:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }

  # --- YELLOW (owner's decision, 2026-11-24): a test command that exits 0 and prints NO test count. It passes
  #     and commits (exit 0), but nothing confirms a test ran: a WARN instead of "tests verified", the result
  #     line says YELLOW, the allow line carries the condition, and no "verified" stamp is written. The commit
  #     alone satisfies the stop guard. Both commands: Test:, then Fast test:. ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: DRAFT" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $round = 0
    foreach ($cm in @("- Build: ``exit 0```n- Test:  ``cmd /c echo all good``",
                      "- Build: ``exit 0```n- Test:  ``tools\fake-test.cmd```n- Fast test: ``cmd /c echo all good``")) {
      $round++
      $kind = if ($round -eq 1) { "Test:" } else { "Fast test:" }
      "# Project: t`n`n## Build / test`n$cm" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
      "public class Y$round { }" | Set-Content "$p\src\Y$round.cs" -Encoding UTF8
      & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
      Assert ($LASTEXITCODE -eq 1) "yellow ($kind) fixture: the stop guard does not block the uncommitted code"
      $x = Invoke-ProtoCheck $p "yellow $round"
      Assert ($x.Code -eq 0) "yellow ($kind): exit $($x.Code), expected 0 - no count is a warning, not a refusal:`n$($x.Out)"
      Assert ((Get-PfCommitCount $p) -eq ($n0 + $round)) "yellow ($kind): expected exactly one new commit, got $((Get-PfCommitCount $p) - $n0 - $round + 1):`n$($x.Out)"
      Assert ((Get-PfSubject $p) -ceq "proto: yellow $round") "yellow ($kind): the commit subject is '$(Get-PfSubject $p)'"
      Assert ($x.Out -cmatch '(?m)^\s*WARN\b.*NO TEST COUNT') "yellow ($kind): no WARN line saying NO TEST COUNT:`n$($x.Out)"
      Assert ($x.Out -cmatch 'proto-check YELLOW' -and $x.Out -cnotmatch '(?m)^proto-check OK') "yellow ($kind): the result line does not say 'proto-check YELLOW' (or still says OK):`n$($x.Out)"
      Assert ($x.Out -notmatch '(?i)tests\s+verified') "yellow ($kind): the output still calls the tests verified:`n$($x.Out)"
      Assert (($x.Out -replace '\s+', ' ').Contains("'$kind'")) "yellow ($kind): the warning does not name the CLAUDE.md line that ran ('$kind'):`n$($x.Out)"
      $g = & $lastPc $p
      Assert ($g -and $g.decision -eq "allow" -and $g.reason -cmatch 'NO TEST COUNT' -and $g.reason -match 'build ok') "yellow ($kind): the gate line is not an allow whose reason carries NO TEST COUNT: $($g | ConvertTo-Json -Compress)"
      Assert (-not (Test-Path "$p\.claude\.dad-verified")) "yellow ($kind): a run nothing verified wrote the .dad-verified stamp"
      Assert (-not (Get-PfDirty $p)) "yellow ($kind): the tree is not clean after the commit:`n$(Get-PfDirty $p)"
      & powershell -NoProfile -ExecutionPolicy Bypass -File $guard -Check -ProjectDir $p | Out-Null
      Assert ($LASTEXITCODE -eq 0) "yellow ($kind): the stop guard blocks after a yellow run although its commit left no uncommitted code"
    }
    # yellow with nothing to commit is still yellow, and still no stamp
    $x = Invoke-ProtoCheck $p "yellow again"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 2)) "yellow, nothing changed: exit $($x.Code), $((Get-PfCommitCount $p) - $n0 - 2) new commit(s):`n$($x.Out)"
    Assert ($x.Out -cmatch 'proto-check YELLOW' -and $x.Out -match '(?i)nothing\s+to\s+commit') "yellow, nothing changed: the output does not say YELLOW and nothing to commit:`n$($x.Out)"
    Assert (-not (Test-Path "$p\.claude\.dad-verified")) "yellow, nothing changed: the .dad-verified stamp was written"
  } finally { Remove-Sandbox $sb }

  # --- a project whose .gitignore does NOT list .claude/: the stamp is session state and is never committed,
  #     and it is never a reason to commit (run 2 used to commit the stamp run 1 had left) ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    "_tmp/`n*.flag" | Set-Content "$p\.gitignore" -Encoding ASCII
    "public class More { }" | Set-Content "$p\tests\More.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "no ignore"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) ".claude not ignored, run 1: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s):`n$($x.Out)"
    Assert (Test-Path "$p\.claude\.dad-verified") ".claude not ignored: fixture - the green run wrote no stamp, so run 2 proves nothing"
    $x = Invoke-ProtoCheck $p "no ignore"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) ".claude not ignored, run 2 (nothing changed): $((Get-PfCommitCount $p) - $n0 - 1) more commit(s) - the stamp was taken for a change:`n$($x.Out)"
    Assert ($x.Out -match '(?i)nothing\s+to\s+commit') ".claude not ignored, run 2: the output does not say nothing to commit:`n$($x.Out)"
    # and a real change beside it commits the change, not the stamp
    "public class More2 { }" | Set-Content "$p\tests\More2.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "no ignore 2"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 2)) ".claude not ignored, run 3 (a real change): exit $($x.Code), $((Get-PfCommitCount $p) - $n0 - 1) more commit(s):`n$($x.Out)"
    $tracked = (git -C $p ls-files .claude | Out-String).Trim()
    Assert (-not $tracked) ".claude not ignored: proto-check committed session state: $tracked"
    Assert ((git -C $p ls-files tests/More2.cs | Out-String).Trim()) ".claude not ignored: the real change was not committed"
    # only the KIT's state files (.claude\.dad-*) are held back: a file the project keeps under .claude\ on
    # purpose - its own settings, its own agents - is a real change and is committed like any other
    '{ "note": "project settings" }' | Set-Content "$p\.claude\settings.json" -Encoding ASCII
    $x = Invoke-ProtoCheck $p @("-Title","project settings")
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 3)) ".claude not ignored, run 4 (a project file under .claude\): exit $($x.Code), $((Get-PfCommitCount $p) - $n0 - 2) more commit(s):`n$($x.Out)"
    $tracked = @(git -C $p ls-files .claude | ForEach-Object { "$_".Trim() } | Where-Object { $_ })
    Assert (($tracked.Count -eq 1) -and ($tracked[0] -eq '.claude/settings.json')) ".claude not ignored, run 4: expected exactly .claude/settings.json tracked, got: $($tracked -join ', ')"
  } finally { Remove-Sandbox $sb }

  # --- the project's pre-commit hook still runs on this commit: a refusal is reported, exit 1, nothing staged ---
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -WithHook
    $n0 = Get-PfCommitCount $p
    ("aws_access_key_id = AKIA" + ("Q" * 16)) | Set-Content "$p\tools\settings.txt" -Encoding ASCII
    $x = Invoke-ProtoCheck $p "leak"
    Assert ($x.Code -eq 1 -and (Get-PfCommitCount $p) -eq $n0) "hook refusal: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - expected 1 and none:`n$($x.Out)"
    Assert ($x.Out -match '(?i)pre-commit\s+hook') "hook refusal: the output does not name the pre-commit hook:`n$($x.Out)"
    $g = & $lastPc $p
    Assert ($g -and $g.decision -eq "block" -and $g.reason -match 'commit') "hook refusal: the last proto-check gate line is not a block naming the commit: $($g | ConvertTo-Json -Compress)"
    Assert (-not (& $staged $p)) "hook refusal: the refused files were left staged: $(& $staged $p)"
    # a refused commit leaves TWO lines, not one: the allow that had to be written before the commit, then the block
    $pcl = @(Get-GL $p "proto-check")
    Assert ($pcl.Count -eq 2 -and $pcl[0].decision -eq "allow" -and $pcl[0].reason -match 'committing as proto: leak' -and $pcl[1].decision -eq "block") "hook refusal: expected an allow '... committing as proto: leak' and then the block that corrects it, got $($pcl.Count) line(s): $($pcl | ConvertTo-Json -Compress)"
    Remove-Item "$p\tools\settings.txt" -Force
    "ok" | Set-Content "$p\tools\settings.txt" -Encoding ASCII
    $x = Invoke-ProtoCheck $p "no leak"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq ($n0 + 1)) "with the hook installed a clean pass did not commit (exit $($x.Code)):`n$($x.Out)"
  } finally { Remove-Sandbox $sb }

  # --- git itself fails ONE step: a git.cmd shim, first on PATH for the script's process only, in front of the
  #     real git. (1) the reset that takes .claude\.dad-* back out of the index exits 3: red, and the message
  #     names git reset (it used to say "git add exited 3"). (2) the staged-files query comes back empty, as
  #     when status lists a change git add stages none of: exit 0 and no commit, and the "committing as" allow
  #     line is followed by a second line that corrects it. ---
  $sb = New-Sandbox
  $keepPath = $env:PATH
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    $realGit = (Get-Command git -CommandType Application | Select-Object -First 1).Source
    $shim = Join-Path $sb "shim"; New-Item -ItemType Directory -Force $shim | Out-Null
    $writeShim = { param($rule) [System.IO.File]::WriteAllText((Join-Path $shim "git.cmd"), "@echo off`r`n$rule`r`n`"$realGit`" %*`r`nexit /b %ERRORLEVEL%`r`n", [System.Text.Encoding]::ASCII) }
    "public class More { }" | Set-Content "$p\tests\More.cs" -Encoding UTF8

    & $writeShim 'if "%~1"=="reset" if "%~3"=="--" exit /b 3'
    $env:PATH = "$shim;$keepPath"
    try { $x = Invoke-ProtoCheck $p "reset fails" } finally { $env:PATH = $keepPath }
    $flat = $x.Out -replace '\s+', ' '
    Assert ($x.Code -eq 1 -and (Get-PfCommitCount $p) -eq $n0) "git reset fails: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - expected 1 and none:`n$($x.Out)"
    Assert ($flat -match 'git reset \(.*\) exited 3' -and $flat -notmatch 'git add( -A)? exited') "git reset fails: the message does not name git reset as the command that exited 3 (or blames git add):`n$($x.Out)"
    Assert (-not (& $staged $p)) "git reset fails: the files were left staged: $(& $staged $p)"
    $pcl = @(Get-GL $p "proto-check")
    Assert ($pcl.Count -eq 2 -and $pcl[1].decision -eq "block" -and $pcl[1].reason -match 'git reset') "git reset fails: the second gate line is not a block naming git reset: $($pcl | ConvertTo-Json -Compress)"

    & $writeShim 'if "%~1"=="diff" exit /b 0'
    $env:PATH = "$shim;$keepPath"
    try { $x = Invoke-ProtoCheck $p "nothing staged" } finally { $env:PATH = $keepPath }
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq $n0) "nothing could be staged: exit $($x.Code), $((Get-PfCommitCount $p) - $n0) commit(s) - expected 0 and none:`n$($x.Out)"
    $pcl = @(Get-GL $p "proto-check" | Select-Object -Skip 2)
    Assert ($pcl.Count -eq 2 -and $pcl[0].decision -eq "allow" -and $pcl[0].reason -match 'committing as proto: nothing staged') "nothing could be staged: fixture - the run did not take the path that writes 'committing as' first: $($pcl | ConvertTo-Json -Compress)"
    Assert ($pcl[1].decision -eq "allow" -and $pcl[1].reason -match 'nothing could be staged - no commit made' -and $pcl[1].reason -match '3 test\(s\) ran') "nothing could be staged: the 'committing as' line is not corrected by a second line saying no commit was made: $($pcl | ConvertTo-Json -Compress)"
  } finally { $env:PATH = $keepPath; Remove-Sandbox $sb }
}

# (j) The S47 shape: $proj must be the LONG form, or git's paths and FullName-based work disagree about one folder.
Test-Case "S49 AC2: dad proto-check commits when -ProjectDir is given in 8.3 short form" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  # the fixture lands in <sandbox>\long fixture folder\proj: a parent the volume has to give a short name
  $p = New-PfFixture (Join-Path $sb "long fixture folder")
  $pFull = (Get-Item -LiteralPath $p).FullName
  $short = [string](cmd /c "for %I in (`"$p`") do @echo %~sI" | Select-Object -First 1)
  $short = $short.Trim()
  # Skip-Case travels as an exception, so it is called BEFORE the case's own try
  if (-not $short -or -not (Test-Path -LiteralPath $short) -or $short -eq $pFull) {
    Remove-Sandbox $sb
    Skip-Case "8.3 short names are disabled on the volume that holds TEMP"
  }
  try {
    $n0 = Get-PfCommitCount $p
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "public class Tool { }" | Set-Content "$p\src\Tool.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $short "short path"
    Assert ($x.Code -eq 0) "proto-check with -ProjectDir '$short': exit $($x.Code):`n$($x.Out)"
    Assert ((Get-PfCommitCount $p) -eq ($n0 + 1) -and (Get-PfSubject $p) -ceq "proto: short path") "with -ProjectDir '$short': $((Get-PfCommitCount $p) - $n0) commit(s), subject '$(Get-PfSubject $p)'"
    Assert (-not (Get-PfDirty $p)) "with -ProjectDir '$short' the tree is not clean after the commit:`n$(Get-PfDirty $p)"
    # the project line shows which spelling the script worked with (whitespace dropped: captured output may wrap)
    Assert (($x.Out -replace '\s', '').Contains(($pFull -replace '\s', '')) -and $x.Out -notmatch '~\d') "the output does not name the project by its LONG path '$pFull' (the short form was not normalised):`n$($x.Out)"
    $g = @(Get-GL $p "proto-check")
    Assert ($g.Count -eq 1 -and $g[0].decision -eq "allow") "with -ProjectDir '$short' the gate log did not land in the project (lines: $($g.Count))"
  } finally { Remove-Sandbox $sb }
}

# The price of one definition: both scripts now need verify-lib.ps1 beside them. An incomplete kit copy used
# to die on the dot-source with a raw CommandNotFoundException; it must say what is missing and change nothing.
Test-Case "S49: close-unit and proto-check name a missing verify-lib.ps1, exit 1 and change nothing" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $n0 = Get-PfCommitCount $p
    $tasks0 = [System.IO.File]::ReadAllText("$p\docs\TASKS.md")
    "public class More { }" | Set-Content "$p\tests\More.cs" -Encoding UTF8
    $dirty0 = Get-PfDirty $p
    foreach ($name in "close-unit.ps1", "proto-check.ps1") {
      $alone = Join-Path $sb ("alone-" + $name.Replace(".ps1", "")); New-Item -ItemType Directory -Force $alone | Out-Null
      Copy-Item (Join-Path $kit $name) $alone
      $more = if ($name -eq "close-unit.ps1") { @("-Id", "T1.1", "-Title", "u", "-NoReindex") } else { @("-Title", "u") }
      $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $alone $name) -ProjectDir $p @more 2>&1 | Out-String)
      $code = $LASTEXITCODE
      $flat = $out -replace '\s+', ' '
      Assert ($code -eq 1) "$name without verify-lib.ps1: exit $code, expected 1:`n$out"
      Assert ($flat -match 'ERROR: verify-lib\.ps1 is missing next to ' + [regex]::Escape($name)) "$name without verify-lib.ps1 does not say 'ERROR: verify-lib.ps1 is missing next to $name':`n$out"
      Assert ($flat -match 'install\.cmd') "$name without verify-lib.ps1 does not say how to repair the kit copy (install.cmd):`n$out"
      Assert ($out -notmatch 'CommandNotFoundException|is not recognized as the name') "$name without verify-lib.ps1 still shows the raw PowerShell error:`n$out"
      Assert ((Get-PfCommitCount $p) -eq $n0) "$name without verify-lib.ps1 made a commit"
      Assert ([System.IO.File]::ReadAllText("$p\docs\TASKS.md") -ceq $tasks0) "$name without verify-lib.ps1 changed docs\TASKS.md"
      Assert ((Get-PfDirty $p) -ceq $dirty0) "$name without verify-lib.ps1 changed the working tree: $(Get-PfDirty $p)"
    }
  } finally { Remove-Sandbox $sb }
}

# The prose half: proto.md sends a pass through the check, dad lists it, and the three verify functions have
# ONE definition. Takes TEXT so a seeded violation can be tested; returns one string per problem.
function Find-ProtoCheckStepProblems([string]$text) {
  $out = New-Object System.Collections.Generic.List[string]
  $lines = @($text -split "\r?\n")
  $cmdLines = @(0..($lines.Count - 1) | Where-Object { $lines[$_].Contains('dad proto-check') })
  if ($cmdLines.Count -eq 0 -or -not $lines[$cmdLines[0]].Contains('dad proto-check -Title')) { $out.Add("does not name 'dad proto-check -Title'"); return $out.ToArray() }
  if ($cmdLines.Count -gt 1) { $out.Add("names 'dad proto-check' on more than one line - the check is ONE step") }
  # A step is the line that starts 'N. ' plus the lines below it, up to the next step or a blank line.
  # -> (first line, last line) of the numbered step that holds line $i; nothing when $i is in no step.
  $stepOf = { param([int]$i)
    $s = $i
    while ($s -ge 0 -and $lines[$s].Trim() -ne '' -and $lines[$s] -notmatch '^\d+\. ') { $s-- }
    if ($s -lt 0 -or $lines[$s] -notmatch '^\d+\. ') { return }
    $e = $s
    while (($e + 1) -lt $lines.Count -and $lines[$e + 1].Trim() -ne '' -and $lines[$e + 1] -notmatch '^\d+\. ') { $e++ }
    $s; $e
  }
  # (round 2, qa) The check used to be a paragraph AFTER the loop: a small model ends its turn at the last
  # numbered step, the "look at this" note, before anything was built. It is a loop step now: after the
  # prototype step, before the note - and the note carries its result.
  $check = @(& $stepOf $cmdLines[0])
  if ($check.Count -ne 2) { $out.Add("the check is not inside a numbered loop step - a model that stops at the last numbered step never runs it"); return $out.ToArray() }
  $protoAt = -1; $lookAt = -1
  for ($i = 0; $i -lt $lines.Count; $i++) {
    if ($protoAt -lt 0 -and $lines[$i] -cmatch '^\d+\. Prototype\b') { $protoAt = $i }
    if ($lookAt -lt 0 -and $lines[$i] -match 'look at this') { $lookAt = $i }
  }
  $look = @(); if ($lookAt -ge 0) { $look = @(& $stepOf $lookAt) }
  if ($protoAt -lt 0) { $out.Add("no step starts with 'Prototype'") }
  elseif ($check[0] -le $protoAt) { $out.Add("the check step is not AFTER the prototype step - there is nothing to build yet") }
  if ($look.Count -ne 2) { $out.Add("no numbered step carries the 'look at this' note") }
  elseif ($check[0] -ge $look[0]) { $out.Add("the check step is not BEFORE the 'look at this' step - the note would be written before anything was built or tested") }
  $step = ($lines[$check[0]..$check[1]]) -join "`n"
  foreach ($need in @(@('a pass that changed code', '(?i)changed\s+code'),
                      @('one check per pass', '(?i)\bone\b[^.]*\bper\s+pass\b'),
                      @('after a red check: fix, then re-run', '(?is)\bred\b.*\bfix\b.*\bre-run\b'),
                      @('still red after two fixes: stop and show the red output', '(?is)still\s+red\s+after\s+two\s+fixes.*\bstop\b.*\bshow\b'))) {
    if ($step -notmatch $need[1]) { $out.Add("the check step does not say: $($need[0])") }
  }
  if ($step -cmatch '\bONCE\b') { $out.Add("the check step says ONCE beside 're-run' - a small model reads that as a contradiction; say 'one check per pass'") }
  if ($look.Count -eq 2) {
    $note = ($lines[$look[0]..$look[1]]) -join "`n"
    foreach ($need in @(@("the check's result, verbatim", '(?i)verbatim'), @('green / yellow / red', '(?is)\bgreen\b.*\byellow\b.*\bred\b'),
                        @('never ... done on a red check', '(?is)\bnever\b.*\bdone\b.*\bred\b'))) {
      if ($note -notmatch $need[1]) { $out.Add("the 'look at this' step does not say: $($need[0])") }
    }
  }
  # A fresh scaffold's CLAUDE.md still has '<set in /design ...>' on its Build / Test lines, so the first check
  # would be red. The paragraph that says to read CLAUDE.md says to fill them in first - by asking.
  $readAt = -1
  for ($i = 0; $i -lt $lines.Count; $i++) { if ($lines[$i] -cmatch '^Read\s+`CLAUDE\.md`') { $readAt = $i; break } }
  if ($readAt -lt 0) { $out.Add("no paragraph starts with: Read ``CLAUDE.md``") }
  else {
    $e = $readAt; while (($e + 1) -lt $lines.Count -and $lines[$e + 1].Trim() -ne '') { $e++ }
    $para = ($lines[$readAt..$e]) -join "`n"
    foreach ($need in @(@('the Build: line', 'Build:'), @('the Test: line', 'Test:'), @('placeholder', '(?i)placeholder'),
                        @('ASK (upper case - ask, never guess)', '\bASK\b'), @('before the first prototype', '(?i)before\s+the\s+first\s+prototype'))) {
      if ($para -cnotmatch $need[1]) { $out.Add("the 'Read CLAUDE.md' paragraph does not name: $($need[0])") }
    }
  }
  $n = @($text.TrimEnd() -split "\r?\n").Count
  if ($n -gt 44) { $out.Add("the file is $n lines - small models read it; keep it to 44 lines or fewer") }
  return $out.ToArray()
}

Test-Case "S49 AC2: /proto names the check, and dad lists it" {
  $text = ([System.IO.File]::ReadAllText((Join-Path $kit "global\commands\proto.md"))) -replace "`r`n", "`n"
  $r = @(Find-ProtoCheckStepProblems $text)
  Assert ($r.Count -eq 0) ("global\commands\proto.md: " + ($r -join "; "))
  # Seeds, cut from the real file: the check step removed; moved below the 'look at this' step; turned back
  # into a paragraph after the loop (the shape a small model stops short of); and the placeholder sentence gone.
  $m = [regex]::Match($text, '(?m)^\d+\. .*dad proto-check -Title.*\n(?:[ \t]+.*\n)*')
  Assert $m.Success "seed: could not cut the check step out of proto.md"
  $without = $text.Remove($m.Index, $m.Length)
  $r = @(Find-ProtoCheckStepProblems $without)
  Assert ($r.Count -eq 1 -and $r[0] -like "does not name*") ("seed: proto.md without the step must report it missing, got: [" + ($r -join '; ') + "]")
  $lk = [regex]::Match($without, '(?m)^\d+\. .*look at this.*\n(?:[ \t]+.*\n)*')
  Assert $lk.Success "seed: could not find the 'look at this' step in proto.md"
  $r = @(Find-ProtoCheckStepProblems ($without.Insert($lk.Index + $lk.Length, $m.Value)))
  Assert (@($r | Where-Object { $_ -like "*not BEFORE the 'look at this' step*" }).Count -eq 1) ("seed: the check step moved below the 'look at this' step must be reported, got: [" + ($r -join '; ') + "]")
  $r = @(Find-ProtoCheckStepProblems ($without.Insert($lk.Index + $lk.Length, "`n" + ($m.Value -replace '^\d+\. ', ''))))
  Assert ($r.Count -eq 1 -and $r[0] -like "*not inside a numbered loop step*") ("seed: the check as a paragraph after the loop must be reported, got: [" + ($r -join '; ') + "]")
  $r = @(Find-ProtoCheckStepProblems ($text -replace '(?i)placeholders?', 'values'))
  Assert (@($r | Where-Object { $_ -like "*'Read CLAUDE.md' paragraph does not name: placeholder*" }).Count -eq 1) ("seed: proto.md that no longer mentions the placeholders must be reported, got: [" + ($r -join '; ') + "]")

  # dad lists it under "Closing work out", and the line PRINTS as written (an unescaped < or > in an echo is
  # read as a redirect: the line vanishes and cmd prints an error instead).
  $dadCmd = Join-Path $kit "dad.cmd"
  $src = @([System.IO.File]::ReadAllLines($dadCmd) | Where-Object { $_ -match '^echo\s+dad proto-check -Title ' })
  Assert ($src.Count -eq 1) "dad.cmd has $($src.Count) usage line(s) starting 'dad proto-check -Title' (expected 1)"
  Assert ($src[0] -notmatch '[<>^|&%!]') "dad.cmd's proto-check usage line carries a character cmd treats specially: $($src[0])"
  $usage = @((& cmd /c "`"$dadCmd`" 2>&1" | Out-String) -split "`r?`n")
  $at = -1; $closing = -1; $lifecycle = -1
  for ($i = 0; $i -lt $usage.Count; $i++) {
    if ($usage[$i] -match '^\s+dad proto-check -Title ') { $at = $i }
    if ($usage[$i] -match '^\s+Closing work out') { $closing = $i }
    if ($usage[$i] -match '^\s+Project lifecycle') { $lifecycle = $i }
  }
  Assert ($at -ge 0) "dad's printed usage has no 'dad proto-check -Title' line"
  Assert ($closing -ge 0 -and $closing -lt $at -and $at -lt $lifecycle) "dad's usage lists proto-check outside 'Closing work out' (line $at; section $closing..$lifecycle)"
  Assert ($usage[$at].TrimEnd() -ceq ($src[0] -replace '^echo ', '').TrimEnd()) "dad's proto-check usage line does not print as written:`n$($usage[$at])`nvs`n$($src[0])"

  # THE ROUTE proto.md tells a model to type: 'dad proto-check ...'. Every other case calls proto-check.ps1
  # directly, so one real call goes through dad.cmd -> proto-check.cmd -> proto-check.ps1. No -Title is the
  # script's own usage error: its message proves the dispatch reached the script, and exit 2 (not 1, not 0)
  # that both wrappers pass the code through. Run from an empty sandbox: the script stops before it reads or
  # writes anything, and the folder must still be empty afterwards.
  $sb = New-Sandbox
  try {
    Push-Location $sb
    try {
      $routeOut = (& cmd /c "`"$dadCmd`" proto-check 2>&1" | Out-String)
      $routeCode = $LASTEXITCODE
    } finally { Pop-Location }
    Assert ($routeCode -eq 2) "'dad proto-check' with no -Title: exit $routeCode through dad.cmd, expected the script's usage code 2:`n$routeOut"
    Assert (($routeOut -replace '\s+', ' ') -match 'ERROR: -Title is required') "'dad proto-check' with no -Title did not print the script's '-Title is required' message - the dispatch did not reach proto-check.ps1:`n$routeOut"
    $left = @(Get-ChildItem -LiteralPath $sb -Force | ForEach-Object { $_.Name })
    Assert ($left.Count -eq 0) "'dad proto-check' with no -Title wrote into the folder it was run from: $($left -join ', ')"
  } finally { Remove-Sandbox $sb }

  # the wrapper: close-unit.cmd's shape, CRLF throughout
  $pc = [System.IO.File]::ReadAllText((Join-Path $kit "proto-check.cmd"))
  $cu = [System.IO.File]::ReadAllText((Join-Path $kit "close-unit.cmd"))
  Assert (-not ($pc -match "(?<!`r)`n")) "proto-check.cmd has bare LF (not CRLF)"
  Assert ($pc.EndsWith("`r`n")) "proto-check.cmd does not end in CRLF"
  $norm = { param($t, $n) (($t -replace $n, 'NAME') -split "`r`n" | Where-Object { $_ -notmatch '^REM ' }) -join "|" }
  Assert ((& $norm $pc 'proto-check') -ceq (& $norm $cu 'close-unit')) "proto-check.cmd's shape differs from close-unit.cmd's:`n$(& $norm $pc 'proto-check')`nvs`n$(& $norm $cu 'close-unit')"

  # ONE definition of the three verify functions: verify-lib.ps1 holds them, both scripts load it, neither
  # carries a copy (a second copy of the test-count patterns is the drift the shared file exists to prevent).
  $defs = @{}
  foreach ($n in "verify-lib.ps1", "close-unit.ps1", "proto-check.ps1") {
    $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $kit $n), [ref]$null, [ref]$null)
    $defs[$n] = @($ast.FindAll({ param($a) $a -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $a.Name -in 'Get-ClaudeCommand','Invoke-Verify','Get-TestCount' }, $true) | ForEach-Object { $_.Name })
  }
  Assert ((($defs["verify-lib.ps1"] | Sort-Object) -join ",") -eq "Get-ClaudeCommand,Get-TestCount,Invoke-Verify") "verify-lib.ps1 does not define exactly the three verify functions: $($defs['verify-lib.ps1'] -join ',')"
  foreach ($n in "close-unit.ps1", "proto-check.ps1") {
    Assert ($defs[$n].Count -eq 0) "$n carries its own copy of: $($defs[$n] -join ', ')"
    Assert ([System.IO.File]::ReadAllText((Join-Path $kit $n)) -match '(?m)^\. \(Join-Path \$PSScriptRoot "verify-lib\.ps1"\)') "$n does not dot-source verify-lib.ps1"
  }
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "proto-check.ps1")) -match '-Gate "proto-check"') "proto-check.ps1 does not log under gate id 'proto-check' (DESIGN C3)"
}

# ---------------------------------------------------------------- 0.61.0: Tier 2 of the GDN review
# The options the owner chose in PROPOSALS.md: 5A, 6A+C, 7B, 8B, 9A, 11A, 13A, 16B, 17B.
Write-Host "-- 0.61.0 tier 2 --" -ForegroundColor Cyan

Test-Case "0.61.0 #13: qa-agent lists existing tests first and adds only uncovered ones; both agents share one fixtures folder" {
  $qa = [System.IO.File]::ReadAllText((Join-Path $kit "global\agents\qa-agent.md"))
  $dev = [System.IO.File]::ReadAllText((Join-Path $kit "global\agents\dev-agent.md"))
  Assert ($qa -match 'FIRST list what is already tested') "qa-agent is not told to list the existing tests first"
  Assert ($qa -match '(?s)ADD tests only for acceptance criteria or contract examples\s+those tests do NOT already cover') "qa-agent is not limited to uncovered criteria"
  Assert ($qa -match 'XTests.{0,20}XQaTests') "qa-agent does not name the mirrored-suite defect"
  Assert ($qa -match 'tests/\*\*/Fixtures' -and $dev -match 'tests/\*\*/Fixtures') "the shared fixtures folder is not named in both agents"
  # the rule must come BEFORE the instruction to write tests, or it is read too late
  Assert ($qa.IndexOf('FIRST list what is already tested') -lt $qa.IndexOf('Write or extend tests covering the acceptance criteria')) "the list-first rule comes after the write-tests instruction"
}

Test-Case "0.61.0 index: a reindex reuses unchanged chunks, skips an unchanged corpus, stores vectors in binary, and still reads a pre-0.61.0 index" {
  if ($SkipBuild) { Skip-Case "-SkipBuild: needs the built local-tools.exe" }
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  $keepModel = $env:RAG_EMBED_MODEL
  try {
    # the test-only embedding (a hash of the text) makes this runnable with no Ollama
    $env:RAG_EMBED_MODEL = "test-hash-embedding"
    $d = Join-Path $sb "docs"; New-Item -ItemType Directory -Force $d | Out-Null
    "# Design`nStatus: DRAFT`n`n## Goal`nstore files`n`n## Requirements`n- R1: put a file" | Set-Content "$d\DESIGN.md" -Encoding UTF8
    "alpha bravo charlie" | Set-Content "$d\note.txt" -Encoding ASCII
    "delta echo foxtrot" | Set-Content "$d\other.txt" -Encoding ASCII
    $ix = "$d\.index"

    $o1 = (& $exe --reindex $d | Out-String)
    Assert ($LASTEXITCODE -eq 0 -and $o1 -match 'Indexed (\d+) chunks') "first index failed: $o1"
    $total = [int]$Matches[1]
    Assert ($o1 -match "embedded $total new, reused 0") "a first index did not embed everything: $o1"
    Assert ((Test-Path "$ix\vectors.bin") -and (Test-Path "$ix\chunks.json")) "vectors.bin / chunks.json missing"
    Assert (@([System.IO.File]::ReadAllLines("$ix\index.meta"))[0].Trim() -eq "test-hash-embedding") "index.meta line 1 does not name the embedding model"
    Assert ([System.IO.File]::ReadAllText("$ix\chunks.json") -notmatch '"Vector"') "vectors are still written into chunks.json"
    $vb = [System.IO.File]::ReadAllBytes("$ix\vectors.bin")
    Assert ([BitConverter]::ToInt32($vb, 0) -eq $total) "vectors.bin header count is not the chunk count"
    $dim = [BitConverter]::ToInt32($vb, 4)
    Assert ($vb.Length -eq 8 + $total * $dim * 4) "vectors.bin is not count * dim float32"

    # nothing changed -> no work at all
    $o2 = (& $exe --reindex $d | Out-String)
    Assert ($o2 -match 'Index up to date') "an unchanged corpus was reindexed: $o2"

    # ...but a changed setting (here: audio transcription switched on) is NOT "nothing changed"
    $env:LOCALTOOLS_TRANSCRIBE_AUDIO = "1"
    try { $o2b = (& $exe --reindex $d | Out-String) } finally { Remove-Item Env:\LOCALTOOLS_TRANSCRIBE_AUDIO -ErrorAction SilentlyContinue }
    Assert ($o2b -notmatch 'Index up to date' -and $o2b -match "embedded 0 new, reused $total") "a settings change was hidden by the up-to-date shortcut: $o2b"
    $o2c = (& $exe --reindex $d | Out-String)      # back to the default settings: differs again from what was indexed
    Assert ($o2c -notmatch 'Index up to date') "the settings recorded in index.meta are not compared: $o2c"
    $o2d = (& $exe --reindex $d | Out-String)
    Assert ($o2d -match 'Index up to date') "an unchanged corpus under unchanged settings was reindexed: $o2d"

    # one file edited -> only its chunk is embedded
    "alpha bravo charlie EDITED" | Set-Content "$d\note.txt" -Encoding ASCII
    $o3 = (& $exe --reindex $d | Out-String)
    Assert ($o3 -match "embedded 1 new, reused $($total - 1)") "an edit to one small file did not reuse the rest: $o3"

    # search finds the exact text (score 1.00 with the hash embedding) through the binary vectors
    $env:LOCALTOOLS_DOCS_DIR = $d
    $s1 = (& $exe --search "delta echo foxtrot" 1 | Out-String)
    Assert ($s1 -match '\[other\.txt\] \(score 1\.00\)') "search did not return the exact chunk first: $s1"

    # a PRE-0.61.0 index (vectors inside chunks.json, no vectors.bin, no index.meta) is still searchable...
    $chunks = [System.IO.File]::ReadAllText("$ix\chunks.json") | ConvertFrom-Json
    $vb = [System.IO.File]::ReadAllBytes("$ix\vectors.bin"); $dim = [BitConverter]::ToInt32($vb, 4)
    $legacy = @()
    for ($i = 0; $i -lt $chunks.Count; $i++) {
      $v = @(); for ($k = 0; $k -lt $dim; $k++) { $v += [BitConverter]::ToSingle($vb, 8 + ($i * $dim + $k) * 4) }
      $legacy += [pscustomobject]@{ Source = $chunks[$i].Source; Page = $chunks[$i].Page; Text = $chunks[$i].Text; Vector = $v }
    }
    [System.IO.File]::WriteAllText("$ix\chunks.json", (ConvertTo-Json -InputObject @($legacy) -Depth 5 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    Remove-Item "$ix\vectors.bin","$ix\index.meta" -Force
    $s2 = (& $exe --search "delta echo foxtrot" 1 | Out-String)
    Assert ($s2 -match '\[other\.txt\] \(score 1\.00\)') "a pre-0.61.0 index is no longer searchable: $s2"
    # ...and the next reindex converts it, REUSING its vectors instead of re-embedding the corpus
    "golf hotel india" | Set-Content "$d\third.txt" -Encoding ASCII
    $o4 = (& $exe --reindex $d | Out-String)
    Assert ($o4 -match "embedded 1 new, reused $total") "converting an old index re-embedded chunks it already had: $o4"
    Assert (Test-Path "$ix\vectors.bin") "the old index was not converted to the binary format"

    # an UNLABELLED old index whose vectors come from a different model (another length), corpus unchanged:
    # every chunk "matches" by text, so only a probe can tell - it must be re-embedded, not stamped as current
    $cur = [System.IO.File]::ReadAllText("$ix\chunks.json") | ConvertFrom-Json
    $foreign = @($cur | ForEach-Object { [pscustomobject]@{ Source = $_.Source; Page = $_.Page; Text = $_.Text; Vector = @(0.1, 0.2, 0.3, 0.4) } })
    [System.IO.File]::WriteAllText("$ix\chunks.json", (ConvertTo-Json -InputObject @($foreign) -Depth 5 -Compress), (New-Object System.Text.UTF8Encoding($false)))
    Remove-Item "$ix\vectors.bin","$ix\index.meta","$ix\manifest.sig" -Force
    $o5 = (& $exe --reindex $d | Out-String)
    Assert ($o5 -match "embedded $($cur.Count) new, reused 0") "an unlabelled index from another model was reused as if it were current: $o5"
    $s3 = (& $exe --search "delta echo foxtrot" 1 | Out-String)
    Assert ($s3 -match '\[other\.txt\] \(score 1\.00\)') "search fails after re-embedding a foreign index: $s3"
  } finally {
    $env:RAG_EMBED_MODEL = $keepModel
    Remove-Item Env:\LOCALTOOLS_DOCS_DIR -ErrorAction SilentlyContinue
    Remove-Sandbox $sb
  }
}

Test-Case "0.61.0 #8: every epic names the Goal clause it serves; doc-stats flags a missing or unquoted Serves and a clause that is not in the Goal; old designs stay quiet" {
  $sb = New-Sandbox
  try {
    $ds = Join-Path $kit "doc-stats.ps1"
    $p = Join-Path $sb "p"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $head = "# Design`nStatus: DRAFT`nSecurity review: NOT-REQUIRED (test fixture, never deployed)`n`n## Goal`nA command-line tool that stores files on a private swarm and gets them back.`n- Amended 2026-11-01 (human): share a folder on the LAN - asked for by the owner`n`n"
    function Find([string]$epics) {
      [System.IO.File]::WriteAllText("$p\docs\DESIGN.md", ($head + $epics), (New-Object System.Text.UTF8Encoding($false)))
      return (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    }
    # an OLD design (no Serves anywhere, no Deferred section) is not flagged
    $o = Find "## Epics`n### E1: Put and get`n- Scope: x`n### E2: Kiosk`n- Scope: y`n"
    Assert ($o -notmatch "Serves") "an older design with no Serves lines was flagged:`n$o"
    # adopted: E1 quotes the Goal, E2 quotes the dated amendment, E3 has none, E4 quotes words not in the Goal, E5 does not quote
    $o = Find ("## Epics`n### E1: Put and get`n- Scope: x`n- Serves: `"stores files on a private swarm`"`n" +
               "### E2: LAN share`n- Serves: `"share a folder on the LAN`"`n" +
               "### E3: Kiosk playback`n- Scope: y`n" +
               "### E4: App framework`n- Serves: `"self-maintaining apps for everyone`"`n" +
               "### E5: Hubs`n- Serves: the storage goal`n`n## Deferred (outside the Goal - recorded, not built)`n- SDK - not in the brief (2026-11-01)`n")
    Assert ($o -notmatch 'epic E1 ' -and $o -notmatch 'epic E2 ') "an epic that quotes the Goal (or its dated amendment) was flagged:`n$o"
    Assert ($o -match "\[design\] epic E3 has no 'Serves:' line") "an epic with no Serves line was not flagged:`n$o"
    Assert ($o -match '\[design\] epic E4 says it serves "self-maintaining apps for everyone" but those words are NOT') "a clause that is not in the Goal was not flagged:`n$o"
    Assert ($o -match "\[design\] epic E5 'Serves:' does not QUOTE") "an unquoted Serves was not flagged:`n$o"
    # the template itself is consistent with the rule, and /design carries the step
    $tmpl = [System.IO.File]::ReadAllText((Join-Path $kit "templates\_common\docs\DESIGN.md"))
    Assert ($tmpl -match '(?m)^- Serves: "<' -and $tmpl -match '(?m)^## Deferred \(outside the Goal') "the DESIGN template lacks the Serves line or the Deferred section"
    $dm = [System.IO.File]::ReadAllText((Join-Path $kit "global\commands\design.md"))
    Assert ($dm -match '4a\. \*\*Check EVERY new epic against' -and $dm -match 'WAIT for my confirmation') "/design has no Goal check for new epics"
    # a freshly scaffolded project (template placeholders) is not flagged for its placeholder epic... it IS adopted, so E1's placeholder Serves must read as missing only once there is a real epic title
    $np = Join-Path $sb "gen"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $np | Out-Null
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $np -Findings 2>&1 | Out-String)
    Assert ($o -notmatch "Serves") "a fresh scaffold (placeholder epic) was flagged:`n$o"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.61.0 #9: a story does not roll up without an [e2e] task (where the rule is on); exempt and old projects are untouched; upgrade exempts stories under way" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    # rule OFF (no grades\e2e-exempt.txt): the story rolls up as before
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "a project without the exempt file was held to the [e2e] rule:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  $sb = New-Sandbox
  try {
    # rule ON, S1 has no [e2e] task: the LAST task of S1 is refused; an earlier task is not
    $p = New-PfFixture $sb
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    "# exempt stories`nS2   # under way before the rule" | Set-Content "$p\grades\e2e-exempt.txt" -Encoding ASCII
    git -C $p add -A 2>&1 | Out-Null; git -C $p -c user.name=t -c user.email=t@t commit -q -m exempt 2>&1 | Out-Null
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "a non-final task was refused:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'STORY S1 HAS NO \[e2e\] TASK') "a story with no [e2e] task rolled up:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T1\.2' -Quiet)) "T1.2 was ticked although the roll-up was refused"
    Assert (@([System.IO.File]::ReadAllLines("$p\grades\gates-log.jsonl") | Where-Object { $_ -match 'no \[e2e\] task' }).Count -eq 1) "the refusal was not logged"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($o -match '\[taskmap\] 1 stor\(y/ies\) have tasks but NO \[e2e\] task \(S1\)') "doc-stats did not report S1 (and only S1; S2 is exempt):`n$o"
    # /taskmap tags the end-to-end task: now it rolls up
    $t = [System.IO.File]::ReadAllText("$p\docs\TASKS.md").Replace("### [ ] T1.2 - unit 1.2", "### [ ] T1.2 - [e2e] unit 1.2")
    [System.IO.File]::WriteAllText("$p\docs\TASKS.md", $t, (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "a story WITH an [e2e] task did not roll up:`n$($x.Out)"
    # the exempt story rolls up with no [e2e] task
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 closed"); Assert ($x.Code -eq 0) "story-level close of S1:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","T2.1","-Title","u"); $x = Invoke-Pf $p @("-Id","T2.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S2 -> DONE') "an exempt story was held to the rule:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  $sb = New-Sandbox
  try {
    # new-project turns the rule on with an empty list; upgrade-project exempts what is already under way
    $np = Join-Path $sb "gen"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $np | Out-Null
    Assert (Test-Path "$np\grades\e2e-exempt.txt") "new-project did not create grades\e2e-exempt.txt"
    Assert (@([System.IO.File]::ReadAllLines("$np\grades\e2e-exempt.txt") | Where-Object { $_ -and $_ -notmatch '^\s*#' }).Count -eq 0) "a new project starts with exempt stories"
    Assert (-not ((git -C $np status --porcelain | Out-String).Trim())) "the scaffold left the tree dirty"
    $p = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "# Stories`n`n### Story S1: a   <!-- Status: DONE closed:close-unit -->`n### Story S2: b   <!-- Status: TODO -->`n### Story S3: c   <!-- Status: TODO -->" | Set-Content "$p\docs\STORIES.md" -Encoding UTF8
    "# Task map`n`n## Tasks`n`n### [x] T1.1 - a   (Story S1)`n### [x] T2.1 - b   (Story S2)`n### [ ] T2.2 - b2   (Story S2)`n### [ ] T3.1 - c   (Story S3)" | Set-Content "$p\docs\TASKS.md" -Encoding UTF8
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p 2>&1 | Out-Null
    $ex = @([System.IO.File]::ReadAllLines("$p\grades\e2e-exempt.txt") | Where-Object { $_ -and $_ -notmatch '^\s*#' })
    Assert (($ex -join ',') -eq 'S1,S2') "upgrade-project exempted '$($ex -join ',')' (expected S1,S2: done or under way; S3 not started)"
    $before = [System.IO.File]::ReadAllText("$p\grades\e2e-exempt.txt")
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p 2>&1 | Out-Null
    Assert ([System.IO.File]::ReadAllText("$p\grades\e2e-exempt.txt") -eq $before) "a second upgrade rewrote the exempt list"
  } finally { Remove-Sandbox $sb }
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "global\agents\taskmap-agent.md")) -match 'exactly ONE task tagged `\[e2e\]`') "taskmap-agent is not told to tag one [e2e] task per story"
}

Test-Case "0.61.0 #7: over the project's human-gate WIP limit, close-unit will not START a new story; started stories and projects with no limit are untouched" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    # S1, S2: built, each waiting only on a human task (one tagged, one old-style title). S3: started. S4, S5: not started.
    # T3.2's lower-case "human-readable" must NOT count as a gate.
    $t = @("# Task map","","## Tasks","",
      "### [x] T1.1 - build it   (Story S1)","### [ ] T1.2 - [human] smoke test in a real terminal   (Story S1)",
      "### [x] T2.1 - build it   (Story S2)","### [ ] T2.2 - Human smoke check: playback   (Story S2)",
      "### [x] T3.1 - part one   (Story S3)","### [ ] T3.2 - human-readable sizes   (Story S3)",
      "### [ ] T4.1 - first task   (Story S4)","### [ ] T4.2 - second   (Story S4)",
      "### [ ] T5.1 - first task   (Story S5)",
      "### [ ] T6.1 - first task   (Story S6)")
    [System.IO.File]::WriteAllText("$p\docs\TASKS.md", (($t -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    $st = "# Stories`n`n" + ((1..6 | ForEach-Object { "### Story S${_}: s$_   <!-- Status: TODO -->" }) -join "`n") + "`n"
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $st, (New-Object System.Text.UTF8Encoding($false)))
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1```n`n## Human-in-loop`n- Human-gate WIP limit: 1" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    ".claude/" | Set-Content "$p\.gitignore" -Encoding ASCII
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    $ds = Join-Path $kit "doc-stats.ps1"
    $j = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Json | Out-String | ConvertFrom-Json)
    Assert ((@($j.humanGateStories) -join ',') -eq 'S1,S2') "stories waiting on a human = '$(@($j.humanGateStories) -join ',')' (expected S1,S2; S3's 'human-readable' is not a gate)"
    Assert ($j.humanGateLimit -eq 1) "the limit was not read from CLAUDE.md"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Findings 2>&1 | Out-String)
    Assert ($o -match '\[wip\] 2 stories are built and waiting ONLY on a human gate \(S1, S2\) - over the project.s limit of 1') "no [wip] finding:`n$o"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -HumanGates 2>&1 | Out-String)
    Assert ($o -match '\[ \] \* T1\.2' -and $o -match '\[ \] \* T2\.2' -and $o -notmatch 'T3\.2') "the human-gate checklist is wrong:`n$o"

    # starting S4 is refused; continuing S3 (already started) is not
    $x = Invoke-Pf $p @("-Id","T4.1","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'HUMAN-GATE WIP LIMIT REACHED') "a new story was started over the limit:`n$($x.Out)"
    Assert ($x.Out -match 'T1\.2' ) "the refusal does not list the open gates:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T4\.1' -Quiet)) "T4.1 was ticked anyway"
    $x = Invoke-Pf $p @("-Id","T3.2","-Title","u")
    Assert ($x.Code -eq 0) "a task of a story already under way was refused:`n$($x.Out)"
    # the human raises the limit: the new story may start
    $cm = [System.IO.File]::ReadAllText("$p\CLAUDE.md").Replace("Human-gate WIP limit: 1", "Human-gate WIP limit: 2")
    [System.IO.File]::WriteAllText("$p\CLAUDE.md", $cm, (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-Pf $p @("-Id","S3","-Title","S3 closed"); Assert ($x.Code -eq 0) "story-level close of S3:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","T4.1","-Title","u")
    Assert ($x.Code -eq 0) "the new story was still refused after the limit was raised:`n$($x.Out)"
    # no limit line: nothing is enforced
    $cm = [System.IO.File]::ReadAllText("$p\CLAUDE.md") -replace '(?m)^- Human-gate WIP limit: \d+\r?\n?', ''
    [System.IO.File]::WriteAllText("$p\CLAUDE.md", $cm, (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-Pf $p @("-Id","T5.1","-Title","u")
    Assert ($x.Code -eq 0) "a project with no limit line was blocked:`n$($x.Out)"
    # S50: 'off' is a line without a number - declined, so nothing is enforced (S1 and S2 still wait:
    # reading 'off' as 0 or 1 would refuse S6) and nothing errors
    $cm = [System.IO.File]::ReadAllText("$p\CLAUDE.md").TrimEnd() + "`n- Human-gate WIP limit: off`n"
    [System.IO.File]::WriteAllText("$p\CLAUDE.md", $cm, (New-Object System.Text.UTF8Encoding($false)))
    # T5.1 was S5's only task, so S5 rolled up: its story-level close comes before another story starts
    $x = Invoke-Pf $p @("-Id","S5","-Title","S5 closed"); Assert ($x.Code -eq 0) "story-level close of S5:`n$($x.Out)"
    $x = Invoke-Pf $p @("-Id","T6.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -notmatch 'HUMAN-GATE WIP LIMIT') "a project whose limit is 'off' was blocked:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "templates\generic\CLAUDE.md")) -match '(?m)^- Human-gate WIP limit: 3\s*$') "the project template does not set the default limit of 3"
}

# S50: upgrade-project ADDS '- Human-gate WIP limit: 10' when the project's CLAUDE.md has no such line (the
# owner's decision of 2026-11-24; new projects keep the template's 3). A line that is already there - a
# number, or 'off' to decline - is never changed. FIXTURES ONLY, under the temp folder (S26).
function New-S50Project([string]$sb, [string]$name, [string[]]$humanSection, [string]$eol = "`n") {
  $p = Join-Path $sb $name; New-Item -ItemType Directory -Force $p | Out-Null
  $lines = @("# Project: t", "", "## Stack", "- x", "", "## Build / test", "- Build: ``exit 0``", "- Test:  ``cmd /c echo Total: 1``", "")
  if ($humanSection.Count -gt 0) { $lines += $humanSection; $lines += "" }
  $lines += @("## Notes", "- mine")
  Write-S27File "$p\CLAUDE.md" (($lines -join $eol) + $eol)
  return $p
}
function Invoke-S50Upgrade([string]$p) {
  $out = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p 2>&1 | Out-String)
  return [pscustomobject]@{ Code = $LASTEXITCODE; Out = $out }
}
function Get-S50Bytes([string]$p) { return [System.Convert]::ToBase64String([System.IO.File]::ReadAllBytes("$p\CLAUDE.md")) }
function Get-S50LimitLineCount([string]$p) {
  # the bullet is optional (- * + or none), as in the readers and in upgrade-project.ps1
  return [regex]::Matches([System.IO.File]::ReadAllText("$p\CLAUDE.md"), '(?im)^\s*(?:[-*+]\s*)?\*{0,2}Human-gate WIP limit').Count
}
# The human-in-loop section as raw text: its heading line up to the next heading (or the end of the file).
function Get-S50HumanSection([string]$p) {
  $m = [regex]::Match([System.IO.File]::ReadAllText("$p\CLAUDE.md"), '(?ims)^#{1,6}[ \t]*Human[ \t-]+in[^\n]*\n.*?(?=^#{1,6}[ \t]|\z)')
  if ($m.Success) { return $m.Value } else { return "" }
}
function Invoke-S50DocStats([string]$p, [string]$mode) {
  return (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p $mode 2>&1 | Out-String)
}

Test-Case "S50 AC1: upgrade-project adds the human-gate WIP limit at 10 when the project has none" {
  $sb = New-Sandbox
  try {
    # (a) the template's heading, two steps of the project's own, no limit line
    $p = New-S50Project $sb "a" @("## Human-in-loop", "- step one", "- step two")
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(a) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert ((Get-S50LimitLineCount $p) -eq 1) "(a) expected exactly one 'Human-gate WIP limit' line after the upgrade, found $(Get-S50LimitLineCount $p):`n$raw"
    Assert ($raw.Contains("## Human-in-loop`n- step one`n- step two`n- Human-gate WIP limit: 10`n`n## Notes`n")) "(a) '- Human-gate WIP limit: 10' is not the LAST bullet of the human-in-loop section:`n$raw"
    Assert ($r.Out -match 'Human-gate WIP limit: 10') "(a) the upgrade does not say which line it added:`n$($r.Out)"
    Assert ($r.Out -match 'more than 10 stories') "(a) the upgrade does not say what the limit now refuses:`n$($r.Out)"
    Assert ($r.Out -match 'doc-stats -HumanGates') "(a) the upgrade does not name 'doc-stats -HumanGates':`n$($r.Out)"
    Assert ($r.Out -match 'Human-gate WIP limit: off') "(a) the upgrade does not say that 'off' declines the limit:`n$($r.Out)"
    Assert ($r.Out -notmatch 'OPTIONAL: stop new stories') "(a) the old OPTIONAL note about the limit is still printed:`n$($r.Out)"
    Assert ($r.Out -match 'OPTIONAL: close-unit can run a QUICK test subset') "(a) the optional 'Fast test:' note is gone - that one stays optional:`n$($r.Out)"
    $o = Invoke-S50DocStats $p "-HumanGates"
    Assert ($o -match "limit \(CLAUDE\.md 'Human-gate WIP limit'\): 10") "(a) doc-stats -HumanGates does not print the limit 10 after the upgrade:`n$o"
    $before = Get-S50Bytes $p
    $r2 = Invoke-S50Upgrade $p
    Assert ($r2.Code -eq 0) "(a) the second upgrade failed: exit $($r2.Code). Output: $($r2.Out)"
    Assert ((Get-S50Bytes $p) -eq $before) "(a) a second upgrade changed CLAUDE.md:`n$([System.IO.File]::ReadAllText("$p\CLAUDE.md"))"
    Assert ($r2.Out -notmatch 'Human-gate WIP limit: 10') "(a) the second upgrade reports adding the line again:`n$($r2.Out)"

    # (b) another level and spelling of the heading; a wrapped step; a comment below the list
    $p = New-S50Project $sb "b" @("### Human in the Loop (manual checks)", "- flash the board", "  and wait for the green LED", "<!-- mine -->")
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(b) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert ((Get-S50LimitLineCount $p) -eq 1) "(b) expected exactly one 'Human-gate WIP limit' line, found $(Get-S50LimitLineCount $p):`n$raw"
    Assert ($raw.Contains("### Human in the Loop (manual checks)`n- flash the board`n  and wait for the green LED`n- Human-gate WIP limit: 10`n<!-- mine -->`n`n## Notes`n")) "(b) the line did not land after the last step (and its wrapped line) of a '### Human in the Loop' section:`n$raw"
    Assert ($raw -notmatch '(?m)^## Human-in-loop') "(b) a second human-in-loop heading was appended although the project has one:`n$raw"
    $before = Get-S50Bytes $p
    $r2 = Invoke-S50Upgrade $p
    Assert ((Get-S50Bytes $p) -eq $before) "(b) a second upgrade changed CLAUDE.md"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S50 AC2: an existing limit - a number or off - is never changed, and a project with no human-in-loop heading gets one" {
  $sb = New-Sandbox
  try {
    # (i) a number of the project's own
    $p = New-S50Project $sb "three" @("## Human-in-loop", "- none", "- Human-gate WIP limit: 3")
    $secBefore = Get-S50HumanSection $p
    Assert ($secBefore.Contains("- Human-gate WIP limit: 3`n")) "(i) fixture error: the human-in-loop section was not found"
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(i) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    Assert ((Get-S50HumanSection $p) -ceq $secBefore) "(i) the human-in-loop section changed although it already had a limit:`n$(Get-S50HumanSection $p)"
    Assert ((Get-S50LimitLineCount $p) -eq 1) "(i) a second 'Human-gate WIP limit' line was added"
    Assert ($r.Out -notmatch 'Human-gate WIP limit: 10') "(i) the upgrade reports adding a limit to a project that has one:`n$($r.Out)"
    $before = Get-S50Bytes $p
    $r2 = Invoke-S50Upgrade $p
    Assert ((Get-S50Bytes $p) -eq $before) "(i) a second upgrade changed CLAUDE.md"

    # (i-b) a limit typed WITHOUT the dash, and with * as the bullet: the upgrade leaves it alone, so the
    # readers must read it too - otherwise the line is respected and enforces nothing (S50 grade card).
    foreach ($shape in @(@{ N = "nodash"; L = "Human-gate WIP limit: 5"; V = "5" }, @{ N = "star"; L = "* Human-gate WIP limit: 6"; V = "6" })) {
      $p = New-S50Project $sb $shape.N @("## Human-in-loop", "- none", $shape.L)
      $r = Invoke-S50Upgrade $p
      Assert ($r.Code -eq 0 -and (Get-S50LimitLineCount $p) -eq 1) "(i-b $($shape.N)) the upgrade added a second limit line or failed: exit $($r.Code)"
      $hg = Invoke-S50DocStats $p "-HumanGates"
      Assert ($hg -match ("limit \(CLAUDE\.md 'Human-gate WIP limit'\):\s*" + $shape.V + "\b")) "(i-b $($shape.N)) doc-stats does not read the limit $($shape.V) from '$($shape.L)' - the upgrade respects that line, so the readers must enforce it:`n$hg"
      $cuText = Get-Content (Join-Path $kit "close-unit.ps1") -Raw
      $dsText = Get-Content (Join-Path $kit "doc-stats.ps1") -Raw
      foreach ($pair in @(@{ F = "close-unit.ps1"; T = $cuText }, @{ F = "doc-stats.ps1"; T = $dsText })) {
        Assert ($pair.T.Contains("(?:[-*+]\s*)?\*{0,2}Human-gate WIP limit")) "(i-b) $($pair.F) reads the limit line with a fixed '- ' bullet again - it must accept the shapes upgrade-project.ps1 respects"
      }
    }

    # (ii) 'off' - declined. Four stories wait only on a human task, so the count is over every default.
    $p = New-S50Project $sb "off" @("## Human-in-loop", "- none", "- Human-gate WIP limit: off")
    New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $t = @("# Task map", "", "## Tasks", "")
    foreach ($n in 1..4) { $t += @("### [x] T$n.1 - build it   (Story S$n)", "### [ ] T$n.2 - [human] try it   (Story S$n)") }
    Write-S27File "$p\docs\TASKS.md" (($t -join "`n") + "`n")
    Write-S27File "$p\docs\STORIES.md" ("# Stories`n`n" + ((1..4 | ForEach-Object { "### Story S${_}: s$_   <!-- Status: TODO -->" }) -join "`n") + "`n")
    $secBefore = Get-S50HumanSection $p
    Assert ($secBefore.Contains("- Human-gate WIP limit: off`n")) "(ii) fixture error: the human-in-loop section was not found"
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(ii) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    Assert ((Get-S50HumanSection $p) -ceq $secBefore) "(ii) the human-in-loop section changed although the limit was declined with 'off':`n$(Get-S50HumanSection $p)"
    Assert ((Get-S50LimitLineCount $p) -eq 1) "(ii) a second 'Human-gate WIP limit' line was added next to 'off'"
    Assert ($r.Out -notmatch 'Human-gate WIP limit: 10') "(ii) the upgrade reports adding a limit to a project that declined it:`n$($r.Out)"
    $before = Get-S50Bytes $p
    $r2 = Invoke-S50Upgrade $p
    Assert ((Get-S50Bytes $p) -eq $before) "(ii) a second upgrade changed CLAUDE.md"
    $j = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Json | Out-String | ConvertFrom-Json)
    Assert ($j.humanGateLimit -eq -1) "(ii) doc-stats read 'off' as the limit $($j.humanGateLimit) (expected -1: no limit)"
    Assert ((@($j.humanGateStories) -join ',') -eq 'S1,S2,S3,S4') "(ii) fixture error: stories waiting on a human = '$(@($j.humanGateStories) -join ',')'"
    $o = Invoke-S50DocStats $p "-HumanGates"
    Assert ($o -match 'switched off' -and $o -match 'nothing is enforced') "(ii) doc-stats -HumanGates does not say the limit is switched off:`n$o"
    Assert ($o -notmatch "no 'Human-gate WIP limit' line") "(ii) doc-stats -HumanGates says there is no line, but the line says 'off':`n$o"
    $o = Invoke-S50DocStats $p "-Findings"
    Assert ($o -match '\[wip\] 4 stories' -and $o -match 'switched off') "(ii) the [wip] finding does not say the limit is switched off:`n$o"
    Assert ($o -notmatch "Add '- Human-gate WIP limit") "(ii) the [wip] finding tells a project that declined the limit to add the line:`n$o"

    # (iii) no human-in-loop heading at all: the heading and the line go at the end of the file
    $p = New-S50Project $sb "nohead" @()
    Assert ((Get-S50HumanSection $p) -eq "") "(iii) fixture error: the project has a human-in-loop heading"
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(iii) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert ($raw.EndsWith("`n`n## Human-in-loop`n- Human-gate WIP limit: 10`n")) "(iii) the heading and the line were not appended at the end of the file:`n$raw"
    Assert ((Get-S50LimitLineCount $p) -eq 1 -and [regex]::Matches($raw, '(?m)^## Human-in-loop').Count -eq 1) "(iii) expected one heading and one line:`n$raw"
    Assert ($raw.Contains("## Notes`n- mine`n")) "(iii) the project's own last section was not kept:`n$raw"
    Assert ($r.Out -match 'Human-gate WIP limit: 10') "(iii) the upgrade does not say which line it added:`n$($r.Out)"
    $j = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "doc-stats.ps1") -ProjectDir $p -Json | Out-String | ConvertFrom-Json)
    Assert ($j.humanGateLimit -eq 10) "(iii) doc-stats reads the limit $($j.humanGateLimit) from the appended line (expected 10)"
    $before = Get-S50Bytes $p
    $r2 = Invoke-S50Upgrade $p
    Assert ((Get-S50Bytes $p) -eq $before) "(iii) a second upgrade changed CLAUDE.md:`n$([System.IO.File]::ReadAllText("$p\CLAUDE.md"))"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S50 AC3: the added line keeps the file's line endings" {
  $sb = New-Sandbox
  try {
    $sec = @("## Human-in-loop", "- step one", "- step two")
    # LF stays LF
    $p = New-S50Project $sb "lf" $sec
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(lf) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    $b = [System.IO.File]::ReadAllBytes("$p\CLAUDE.md")
    Assert ((Get-S50LimitLineCount $p) -eq 1) "(lf) the limit line was not added"
    Assert ($b -notcontains 13) "(lf) CR bytes found in an LF project's CLAUDE.md after the limit line was added"
    Assert ($b[0] -eq 35) "(lf) the file no longer starts with '#' - a byte order mark was added"

    # CRLF stays CRLF, and the added line ends CRLF
    $p = New-S50Project $sb "crlf" $sec "`r`n"
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(crlf) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert (Test-S27Crlf "$p\CLAUDE.md") "(crlf) a bare LF was found in a CRLF project's CLAUDE.md after the limit line was added"
    Assert ($raw.Contains("- step two`r`n- Human-gate WIP limit: 10`r`n`r`n## Notes`r`n")) "(crlf) the added line does not end CRLF inside the section:`n$raw"
    Assert ([System.IO.File]::ReadAllBytes("$p\CLAUDE.md")[0] -eq 35) "(crlf) the file no longer starts with '#' - a byte order mark was added"
    $before = Get-S50Bytes $p
    $r2 = Invoke-S50Upgrade $p
    Assert ((Get-S50Bytes $p) -eq $before) "(crlf) a second upgrade changed CLAUDE.md"

    # CRLF, no heading: the appended heading and line are CRLF too
    $p = New-S50Project $sb "crlf-nohead" @() "`r`n"
    $r = Invoke-S50Upgrade $p
    Assert ($r.Code -eq 0) "(crlf-nohead) upgrade-project failed: exit $($r.Code). Output: $($r.Out)"
    $raw = [System.IO.File]::ReadAllText("$p\CLAUDE.md")
    Assert (Test-S27Crlf "$p\CLAUDE.md") "(crlf-nohead) a bare LF was found after the heading and the line were appended"
    Assert ($raw.EndsWith("`r`n`r`n## Human-in-loop`r`n- Human-gate WIP limit: 10`r`n")) "(crlf-nohead) the appended heading and line are not CRLF at the end of the file:`n$raw"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S50 AC4: a document says that an upgrade adds the limit at 10 and that off declines it" {
  $said = @()
  foreach ($d in @("README.md", "docs\GUIDE.md", "CHEATSHEET.md")) {
    $t = ([System.IO.File]::ReadAllText((Join-Path $kit $d)) -replace '\s+', ' ')
    foreach ($m in [regex]::Matches($t, 'Human-gate WIP limit')) {
      $from = [Math]::Max(0, $m.Index - 300); $len = [Math]::Min($t.Length - $from, 600)
      $w = $t.Substring($from, $len)
      if ($w -match '(?i)upgrade' -and $w -match '\b10\b' -and $w -cmatch '\boff\b') { $said += $d; break }
    }
  }
  Assert ($said.Count -ge 1) "none of README.md, docs\GUIDE.md and CHEATSHEET.md says, where it names 'Human-gate WIP limit', that an upgrade adds it at 10 and that 'off' declines it"
}

Test-Case "0.61.0 #5: a roll-up writes machine-made close evidence; the grade card must quote it and may not exceed its cap" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    # a card good enough for the existing checks (size, history, a resolvable citation), graded $g, with extra text $x
    function Card([string]$g, [string]$x) {
      $body = "# Story S1 - one : report card`n`n**Current grade: $g**  (as of 2026-11-10, iteration 1)`n`n## Grade history`n| Iter | Date (YYYY-MM-DD) | Grade | Delta |`n|---|---|---|---|`n| 1 | 2026-11-10 | $g | initial |`n`n## Assessment (this iteration)`n- Correctness: read tests/ApiTests.cs:1 and the ten cases in it. Acceptance: covered. Design: n/a.`n$x`n- Quality: fine. Hygiene: fine.`n`n## Suggestions (prioritized; tag each so the team knows who acts)`n1. [mechanical] nothing to do here beyond the usual tidy.`n" + ("padding so the card is not a stub. " * 20) + "`n"
      New-Item -ItemType Directory -Force "$p\grades" | Out-Null
      [System.IO.File]::WriteAllText("$p\grades\S1_GRADE.md", $body, (New-Object System.Text.UTF8Encoding($false)))
    }
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); Assert ($x.Code -eq 0) "T1.1:`n$($x.Out)"
    # the story close fails its tests twice before it passes: that history must reach the grader
    "x" | Set-Content "$p\fail.flag" -Encoding ASCII
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u"); $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 1) "setup: the red closes were not refused"
    Assert (-not (Test-Path "$p\grades\S1_EVIDENCE.md")) "evidence was written for a close that did not happen"
    Remove-Item "$p\fail.flag" -Force
    $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "roll-up:`n$($x.Out)"
    $ev = "$p\grades\S1_EVIDENCE.md"
    Assert (Test-Path $ev) "no evidence file after the roll-up:`n$($x.Out)"
    $line = @([System.IO.File]::ReadAllLines($ev) | Where-Object { $_ -match '^Evidence \(close-unit' })[0]
    Assert ($line -match 'tests exit 0, 3 ran; closes blocked for failing tests: 2; build-failure blocks: 0; open findings naming S1: \d+; grade cap: B$') "the evidence line is wrong: $line"
    Assert ((git -C $p show --stat --format= HEAD | Out-String) -match 'grades/S1_EVIDENCE\.md') "the evidence file is not in the roll-up commit"

    # 1) a card that does not quote the evidence is rejected
    Card "B" ""
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish","-RequireGrade")
    Assert ($x.Code -eq 1 -and $x.Out -match 'does not quote the close evidence') "a card without the evidence line was accepted:`n$($x.Out)"
    # 2) quoting it but grading above the cap is rejected
    Card "A-" "- $line"
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish","-RequireGrade")
    Assert ($x.Code -eq 1 -and $x.Out -match 'grade A- is above the cap B') "a grade above the cap was accepted:`n$($x.Out)"
    # 2b) a card with no readable 'Current grade' line cannot slip under the cap
    Card "B" "- $line"
    $nc = [System.IO.File]::ReadAllText("$p\grades\S1_GRADE.md").Replace("**Current grade: B**", "Overall: fine")
    [System.IO.File]::WriteAllText("$p\grades\S1_GRADE.md", $nc, (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish","-RequireGrade")
    Assert ($x.Code -eq 1 -and $x.Out -match "no readable '\*\*Current grade") "a card with no Current grade line passed a capped story:`n$($x.Out)"
    # 3) quoting it at the cap passes
    Card "B" "- $line"
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish","-RequireGrade")
    Assert ($x.Code -eq 0) "a card that quotes the evidence and respects the cap was rejected:`n$($x.Out)"
    Assert ([System.IO.File]::ReadAllText($ev).Contains($line)) "the evidence file changed after the roll-up (the card's quote would go stale)"
  } finally { Remove-Sandbox $sb }

  # a clean story: no cap; a story with NO evidence file (closed by an older kit) is judged as before
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    $line = @([System.IO.File]::ReadAllLines("$p\grades\S1_EVIDENCE.md") | Where-Object { $_ -match '^Evidence \(close-unit' })[0]
    Assert ($line -match 'closes blocked for failing tests: 0; .*grade cap: none$') "a clean story got a cap: $line"
    $body = "# Story S1 : report card`n`n**Current grade: A**`n`n## Grade history`n| 1 | 2026-11-10 | A | initial |`n`n## Assessment`n- read tests/ApiTests.cs:1`n- $line`n`n## Suggestions`n1. [mechanical] none`n" + ("padding so the card is not a stub. " * 24)
    [System.IO.File]::WriteAllText("$p\grades\S1_GRADE.md", $body, (New-Object System.Text.UTF8Encoding($false)))
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish","-RequireGrade")
    Assert ($x.Code -eq 0) "an uncapped A that quotes the evidence was rejected:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  # a story that was already DONE before this kit (no evidence file) and its card are judged as before
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    $st = [System.IO.File]::ReadAllText("$p\docs\STORIES.md").Replace("### Story S1: One   <!-- Status: TODO -->", "### Story S1: One   <!-- Status: DONE closed:close-unit -->")
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $st, (New-Object System.Text.UTF8Encoding($false)))
    $tk = [System.IO.File]::ReadAllText("$p\docs\TASKS.md").Replace("### [ ] T1.1", "### [x] T1.1").Replace("### [ ] T1.2", "### [x] T1.2")
    [System.IO.File]::WriteAllText("$p\docs\TASKS.md", $tk, (New-Object System.Text.UTF8Encoding($false)))
    New-Item -ItemType Directory -Force "$p\grades" | Out-Null
    $old = "# Story S1 : report card`n`n**Current grade: A**`n`n## Grade history`n| 1 | 2026-10-01 | A | initial |`n`n## Assessment`n- read tests/ApiTests.cs:1`n`n## Suggestions`n1. [mechanical] none`n" + ("padding so the card is not a stub. " * 24)
    [System.IO.File]::WriteAllText("$p\grades\S1_GRADE.md", $old, (New-Object System.Text.UTF8Encoding($false)))
    $env:DAD_ALLOW_STATUS_EDIT = '1'
    try { git -C $p add -A 2>&1 | Out-Null; git -C $p -c user.name=t -c user.email=t@t commit -q -m "state from an older kit" 2>&1 | Out-Null }
    finally { Remove-Item Env:\DAD_ALLOW_STATUS_EDIT -ErrorAction SilentlyContinue }
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 polish","-RequireGrade")
    Assert ($x.Code -eq 0) "a story with no evidence file (closed by an older kit) was held to the evidence rule:`n$($x.Out)"
    Assert (-not (Test-Path "$p\grades\S1_EVIDENCE.md")) "evidence was written for a story this run did not roll up"
  } finally { Remove-Sandbox $sb }
  $ga = [System.IO.File]::ReadAllText((Join-Path $kit "global\agents\grade-agent.md"))
  Assert ($ga -match 'THE CLOSE EVIDENCE COMES FIRST' -and $ga -match 'grade cap: B') "grade-agent is not told to read and quote the close evidence"
}

Test-Case "0.61.0 #6: suggestions recurring on 3+ cards are listed at every roll-up, and hold the story close once 5 stories closed without a retro; no recurrence = no gate" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $gt = Join-Path $kit "grade-trends.ps1"
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\grades" | Out-Null
    # eight one-task stories; S1..S6 will be closed here
    $t = @("# Task map","","## Tasks",""); $st = @("# Stories","")
    foreach ($s in 1..8) { $t += "### [ ] T$s.1 - unit   (Story S$s)"; $st += "### Story S${s}: s   <!-- Status: TODO -->" }
    [System.IO.File]::WriteAllText("$p\docs\TASKS.md", (($t -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", (($st -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    ".claude/" | Set-Content "$p\.gitignore" -Encoding ASCII
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    function Card([string]$id, [string]$sug) {
      $body = "# Story $id : report card`n`n**Current grade: B**`n`n## Grade history`n| 1 | 2026-11-10 | B | initial |`n`n## Assessment`n- error handling is discussed here in prose only, which must NOT count as a suggestion`n`n## Suggestions`n$sug`n"
      [System.IO.File]::WriteAllText("$p\grades\$($id)_GRADE.md", $body, (New-Object System.Text.UTF8Encoding($false)))
    }
    function CloseStory([int]$n) {
      $x = Invoke-Pf $p @("-Id","T$n.1","-Title","u"); if ($x.Code -ne 0) { return $x }
      return (Invoke-Pf $p @("-Id","S$n","-Title","S$n closed"))
    }
    # two cards with the same suggestion: not yet recurring (needs 3) -> no warning, baseline log appears
    Card "S1" "1. [dev] extract the duplicated content-type guessing into one helper"
    Card "S2" "1. [dev] the same duplicate logic appears again in UpdateCommand"
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -notmatch 'recur on 3\+ cards') "two cards were treated as a recurring suggestion:`n$($x.Out)"
    Assert ((Test-Path "$p\grades\retro-log.md") -and ([System.IO.File]::ReadAllText("$p\grades\retro-log.md") -match 'baseline.*stories DONE: 0')) "no baseline line was written to grades\retro-log.md"
    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 closed"); Assert ($x.Code -eq 0) "S1 story-level close:`n$($x.Out)"
    # a third card makes it recurring: WARN at the next roll-up, listed by grade-trends, but no block yet
    Card "S3" "1. [mechanical] tidy imports`n2. [dev] DRY: third copy of the content-type guess"
    $j = (& powershell -NoProfile -ExecutionPolicy Bypass -File $gt -ProjectDir $p -Json | Out-String | ConvertFrom-Json)
    Assert (@($j.recurringSuggestions).Count -eq 1 -and $j.recurringSuggestions[0] -match '^\[dev\] duplication - 3 cards \(S1, S2, S3\)') "recurring suggestions = '$(@($j.recurringSuggestions) -join ' ; ')'"
    Assert (-not $j.retroDue) "retro reported due after one story close"
    $x = CloseStory 2
    Assert ($x.Code -eq 0) "S2:`n$($x.Out)"
    foreach ($n in 3..5) { $x = CloseStory $n; Assert ($x.Code -eq 0) "S${n}:`n$($x.Out)" }
    Assert ((Get-Content "$p\docs\STORIES.md" | Where-Object { $_ -match 'Status: DONE' }).Count -eq 5) "setup: five stories should be DONE"
    # five stories closed since the baseline, suggestion still recurring -> the 6th roll-up is held
    $x = Invoke-Pf $p @("-Id","T6.1","-Title","u")
    Assert ($x.Code -eq 1 -and $x.Out -match 'RETRO DUE') "the 6th story close was not held for a retro:`n$($x.Out)"
    Assert ($x.Out -match '\[dev\] duplication - 3 cards') "the refusal does not list the recurring suggestion:`n$($x.Out)"
    Assert (-not (Select-String "$p\docs\TASKS.md" -Pattern '^###\s*\[x\]\s*T6\.1' -Quiet)) "T6.1 was ticked anyway"
    # /retro records itself -> the close goes through, with the suggestion still shown as a warning
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $gt -ProjectDir $p -RecordRetro -Note "duplication: task T9.9 created" | Out-String)
    Assert ([System.IO.File]::ReadAllText("$p\grades\retro-log.md") -match 'retro recorded; stories DONE: 5; duplication: task T9\.9 created') "the retro was not recorded:`n$o"
    $x = Invoke-Pf $p @("-Id","T6.1","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'WARN 1 grader suggestion\(s\) recur on 3\+ cards') "after the retro the close did not go through with a warning:`n$($x.Out)"
  } finally { Remove-Sandbox $sb }
  # no recurring suggestion: six closes in a row, never held
  $sb = New-Sandbox
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs" | Out-Null
    $t = @("# Task map","","## Tasks",""); $st = @("# Stories","")
    foreach ($s in 1..6) { $t += "### [ ] T$s.1 - unit   (Story S$s)"; $st += "### Story S${s}: s   <!-- Status: TODO -->" }
    [System.IO.File]::WriteAllText("$p\docs\TASKS.md", (($t -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    [System.IO.File]::WriteAllText("$p\docs\STORIES.md", (($st -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))
    "# Project: t`n`n## Build / test`n- Build: ``exit 0```n- Test:  ``cmd /c echo Total: 1``" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    ".claude/" | Set-Content "$p\.gitignore" -Encoding ASCII
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false; git add -A; git -c user.name=t -c user.email=t@t commit -q -m base
    $ErrorActionPreference = $prev; Pop-Location
    foreach ($n in 1..6) {
      $x = Invoke-Pf $p @("-Id","T$n.1","-Title","u"); Assert ($x.Code -eq 0) "close $n was held although nothing recurs:`n$($x.Out)"
      $x = Invoke-Pf $p @("-Id","S$n","-Title","closed"); Assert ($x.Code -eq 0) "story-level close ${n}:`n$($x.Out)"
    }
  } finally { Remove-Sandbox $sb }
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "global\commands\retro.md")) -match 'dad grade-trends -RecordRetro') "/retro does not record itself"
}

Test-Case "0.61.0 #16: dad doctor names BROAD allow rules; -PrunePermissions plans the removal, changes nothing without a human at a console" {
  $sb = New-Sandbox
  try {
    $dd = Join-Path $kit "dad-doctor.ps1"
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs","$p\.claude" | Out-Null
    "# Project: t" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    "{}" | Set-Content "$p\.mcp.json" -Encoding ASCII
    $rules = @('Bash(dotnet:*)', 'Bash(git:*)', 'Bash(curl *)', 'Bash(cmd.exe *)', 'Bash(wsl *)', 'Bash(rm -rf *)', 'Read(//d//**)',
               'Bash(echo "exit:$?")', 'Bash(ls src/Gdn.Cli)', 'Bash(find . -iname "*.csproj")', 'Read(//c/Users/me/.nuget/packages/system.commandline/**)', 'Bash(ipfs version *)')
    $settings = [pscustomobject]@{ permissions = [pscustomobject]@{ allow = $rules; deny = @('Bash(shutdown:*)') }; other = "kept" }
    $sf = "$p\.claude\settings.local.json"
    [System.IO.File]::WriteAllText($sf, ($settings | ConvertTo-Json -Depth 6), (New-Object System.Text.UTF8Encoding($false)))
    $orig = [System.IO.File]::ReadAllText($sf)

    # doctor (run in the project) warns and names the broad rules
    Push-Location $p
    try { $d = (& powershell -NoProfile -ExecutionPolicy Bypass -File $dd 2>&1 | Out-String) } finally { Pop-Location }
    Assert ($d -match '(?s)WARN.{0,40}project allow list\s+5 BROAD rule') "dad doctor did not warn about the broad rules:`n$(($d -split "`n" | Where-Object { $_ -match 'allow list' }) -join "`n")"
    Assert ($d -match 'Bash\(cmd\.exe \*\)' -and $d -match 'dad doctor -PrunePermissions') "the warning does not name the rules or the fix"

    # the plan: broad and one-off rules go, durable tool rules and narrow reads stay; other keys untouched
    $planFile = Join-Path $sb "pruned.json"
    $o = ('' | & powershell -NoProfile -ExecutionPolicy Bypass -File $dd -ProjectDir $p -PrunePermissions -PlanOut $planFile 2>&1 | Out-String)
    Assert (Test-Path $planFile) "no plan file was written:`n$o"
    $pr = [System.IO.File]::ReadAllText($planFile) | ConvertFrom-Json
    $kept = @($pr.permissions.allow)
    Assert (($kept -join '|') -eq 'Bash(dotnet:*)|Bash(git:*)|Read(//c/Users/me/.nuget/packages/system.commandline/**)') "kept rules = '$($kept -join '|')'"
    Assert (@($pr.permissions.deny).Count -eq 1 -and $pr.other -eq "kept") "the plan dropped other settings"
    Assert ($o -match 'REMOVE \(broad\)\s+Bash\(curl \*\)' -and $o -match 'REMOVE \(one-off\)\s+Bash\(ls src/Gdn\.Cli\)') "the listing does not show what goes and why:`n$o"
    Assert ([System.IO.File]::ReadAllText($sf) -eq $orig) "-PlanOut changed the real settings file"

    # without a console (an agent's shell) it refuses to change anything
    $o = ('y' | & powershell -NoProfile -ExecutionPolicy Bypass -File $dd -ProjectDir $p -PrunePermissions 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 3 -and $o -match 'NOT changed') "it did not refuse with redirected input (exit $LASTEXITCODE):`n$o"
    Assert ([System.IO.File]::ReadAllText($sf) -eq $orig) "the settings file was changed without a human at a console"
    Assert (@(Get-ChildItem "$p\.claude" -Filter "settings.local.json.bak-*").Count -eq 0) "a backup was written although nothing was changed"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.61.0 #17: only a human-stamped tier counts; an unstamped tier FAILS source-stats; -LockCheck blocks on cited unknown/unstamped sources; upgrade marks old tiers 'legacy'" {
  $sb = New-Sandbox
  try {
    $ss = Join-Path $kit "source-stats.ps1"; $stp = Join-Path $kit "source-tier.ps1"
    Assert (Test-Path (Join-Path $kit "source-tier.cmd")) "source-tier.cmd wrapper is missing"
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force "$p\docs\sources" | Out-Null
    "# Project: t" | Set-Content "$p\CLAUDE.md" -Encoding UTF8
    foreach ($n in 1..4) { "x" | Set-Content "$p\docs\sources\S00$n-a.md" -Encoding ASCII }
    "# Design`nStatus: DRAFT`n`n## Goal`nx [S001] [S002] [S003] [S004]`n" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    $today = (Get-Date -Format 'yyyy-MM-dd')
    $ledger = @("# Sources","",
      "| id | tier | fetched | title | url | published | tiered |",
      "|---|---|---|---|---|---|---|",
      "| S001 | unknown | $today | the spec | https://example.org/a | $today | |",
      "| S002 | primary | $today | vendor reference | https://example.org/b | $today | human $today |",
      "| S003 | primary | $today | some wiki | https://example.org/c | $today | |",
      "| S004 | secondary | $today | old explainer | https://example.org/d | $today | legacy |")
    [System.IO.File]::WriteAllText("$p\docs\SOURCES.md", (($ledger -join "`n") + "`n"), (New-Object System.Text.UTF8Encoding($false)))

    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1) "source-stats passed although S003 is tiered with no stamp:`n$o"
    Assert ($o -match "FAIL S003 is tiered 'primary' but nobody stamped it") "the unstamped tier was not named:`n$o"
    Assert ($o -notmatch 'FAIL S002' -and $o -notmatch 'FAIL S004') "a human-stamped or legacy tier was failed:`n$o"
    Assert ($o -match 'WARN 1 source\(s\) were tiered before human stamping existed') "the legacy tier was not warned about:`n$o"
    $j = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p -Json 2>$null | Out-String | ConvertFrom-Json)
    Assert ($j.tierUnstamped -eq 1 -and $j.tierLegacy -eq 1 -and $j.untiered -eq 1) "the -Json counts are wrong: unstamped=$($j.tierUnstamped) legacy=$($j.tierLegacy) untiered=$($j.untiered)"

    # the lock gate: cited S001 (unknown) and S003 (unstamped) block; S004 (legacy) only warns
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p -LockCheck 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1 -and $o -match 'DO NOT LOCK: 2 source' -and $o -match 'S001' -and $o -match 'S003' -and $o -notmatch '(?m)^\s+S004') "-LockCheck is wrong:`n$o"

    # a citation with NO ledger row, and an invented tier, must both stop the lock
    $des = [System.IO.File]::ReadAllText("$p\docs\DESIGN.md")
    [System.IO.File]::WriteAllText("$p\docs\DESIGN.md", $des + "also [S099]`n", (New-Object System.Text.UTF8Encoding($false)))
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p -LockCheck 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1 -and $o -match 'NO row in SOURCES\.md: S099') "-LockCheck let a citation with no ledger row through:`n$o"
    [System.IO.File]::WriteAllText("$p\docs\DESIGN.md", $des, (New-Object System.Text.UTF8Encoding($false)))
    $led = [System.IO.File]::ReadAllText("$p\docs\SOURCES.md")
    [System.IO.File]::WriteAllText("$p\docs\SOURCES.md", $led.Replace("| S002 | primary |", "| S002 | primary-ish |"), (New-Object System.Text.UTF8Encoding($false)))
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p -LockCheck 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 1 -and $o -match '(?m)^\s+S002\s+primary-ish') "-LockCheck let an invented tier through:`n$o"
    [System.IO.File]::WriteAllText("$p\docs\SOURCES.md", $led, (New-Object System.Text.UTF8Encoding($false)))

    # source-tier: lists what waits; refuses to stamp when no human is at a console; changes nothing
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $stp -ProjectDir $p -List 2>&1 | Out-String)
    Assert ($o -match 'S001\s+unknown' -and $o -match "S003\s+'primary' with no human stamp" -and $o -match "S004\s+'secondary' with no human stamp \(legacy\)" -and $o -notmatch '(?m)^\s+S002') "source-tier -List is wrong:`n$o"
    $before = [System.IO.File]::ReadAllText("$p\docs\SOURCES.md")
    $o = ('y' | & powershell -NoProfile -ExecutionPolicy Bypass -File $stp S001,S003-S004 primary -ProjectDir $p 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 3 -and $o -match 'NOT changed') "source-tier stamped (or did not refuse) without a console (exit $LASTEXITCODE):`n$o"
    Assert ($o -match '3 source\(s\)') "the id list and range were not resolved to 3 sources:`n$o"
    Assert ([System.IO.File]::ReadAllText("$p\docs\SOURCES.md") -eq $before) "the ledger was changed without a human"

    # once the human has stamped them (the rows as source-tier writes them), the lock gate opens
    $stamped = $before.Replace("| S001 | unknown | $today | the spec | https://example.org/a | $today | |", "| S001 | primary | $today | the spec | https://example.org/a | $today | human $today |").Replace("| S003 | primary | $today | some wiki | https://example.org/c | $today | |", "| S003 | secondary | $today | some wiki | https://example.org/c | $today | human $today |")
    [System.IO.File]::WriteAllText("$p\docs\SOURCES.md", $stamped, (New-Object System.Text.UTF8Encoding($false)))
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p -LockCheck 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "-LockCheck still blocks after every cited source was stamped (or is legacy)"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "source-stats still fails after stamping"

    # UPGRADE: an older ledger (no tiered column) gets the column; set tiers become 'legacy', unknown stays empty; nothing FAILS
    $p2 = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p2\docs\sources" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p2\CLAUDE.md" -Encoding UTF8
    foreach ($n in 1..2) { "x" | Set-Content "$p2\docs\sources\S00$n-a.md" -Encoding ASCII }
    "# Design`nStatus: DRAFT`n`nx [S001] [S002]`n" | Set-Content "$p2\docs\DESIGN.md" -Encoding UTF8
    $oldLedger = "# Sources`n`n| id | tier | fetched | title | url | published |`n|---|---|---|---|---|---|`n| S001 | primary | $today | a | https://example.org/a | $today |`n| S002 | unknown | $today | b | https://example.org/b | $today |`n"
    [System.IO.File]::WriteAllText("$p2\docs\SOURCES.md", $oldLedger, (New-Object System.Text.UTF8Encoding($false)))
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p2 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "an old ledger (no tiered column) fails source-stats under the new kit, before any upgrade"
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p2 2>&1 | Out-Null
    $up = [System.IO.File]::ReadAllText("$p2\docs\SOURCES.md")
    Assert ($up -match '(?m)^\| id \| tier \| fetched \| title \| url \| published \| tiered \|') "upgrade did not add the tiered column header:`n$up"
    Assert ($up -match '(?m)^\| S001 \| primary \|.*\| legacy \|$' -and $up -match '(?m)^\| S002 \| unknown \|.*\|  \|$') "upgrade did not mark the set tier legacy / leave unknown empty:`n$up"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $ss -ProjectDir $p2 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the upgraded ledger FAILS source-stats (an upgrade must not break a project)"
    $again = [System.IO.File]::ReadAllText("$p2\docs\SOURCES.md")
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p2 2>&1 | Out-Null
    Assert ([System.IO.File]::ReadAllText("$p2\docs\SOURCES.md") -eq $again) "a second upgrade rewrote the ledger"
  } finally { Remove-Sandbox $sb }
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "global\commands\design.md")) -match 'dad source-stats -LockCheck') "/design does not run the lock check before offering LOCKED"
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "global\agents\research-agent.md")) -match 'a caller is not the human') "research-agent may still take a tier from its caller"
}

Test-Case "0.61.0 #11: the story-level close archives the story's task BODIES (headings and every count stay); open stories are untouched; the archive is not indexed" {
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    # give the tasks real bodies, as taskmap writes them
    $t = [System.IO.File]::ReadAllText("$p\docs\TASKS.md").Replace("- **Goal:** x", "- **Goal:** deliver the thing`n- **Touches:** src/A.cs`n- **Do:** " + ("a long outline. " * 30) + "`n- **Acceptance:** it works`n- **Depends on:** none")
    [System.IO.File]::WriteAllText("$p\docs\TASKS.md", $t, (New-Object System.Text.UTF8Encoding($false)))
    git -C $p add -A 2>&1 | Out-Null; git -C $p -c user.name=t -c user.email=t@t commit -q -m bodies 2>&1 | Out-Null
    $ds = Join-Path $kit "doc-stats.ps1"; $rt = Join-Path $kit "ratchet.ps1"
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u"); $x = Invoke-Pf $p @("-Id","T2.1","-Title","u"); $x = Invoke-Pf $p @("-Id","T1.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S1 -> DONE') "roll-up:`n$($x.Out)"
    Assert (-not (Test-Path "$p\docs\archive")) "task bodies were archived at the roll-up (the grader still needs them)"
    $sizeBefore = (Get-Item "$p\docs\TASKS.md").Length
    $jBefore = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Json | Out-String | ConvertFrom-Json)

    $x = Invoke-Pf $p @("-Id","S1","-Title","S1 closed")
    Assert ($x.Code -eq 0 -and $x.Out -match 'archived 2 task bod') "the story-level close did not archive S1's tasks:`n$($x.Out)"
    $tasks = [System.IO.File]::ReadAllText("$p\docs\TASKS.md")
    $arch = [System.IO.File]::ReadAllText("$p\docs\archive\TASKS-S1.md")
    Assert ($tasks -match '(?m)^### \[x\] T1\.1 - unit 1\.1   \(Story S1\)\r?\n- archived: docs/archive/TASKS-S1\.md \(commit [0-9a-f]{7,}\)') "T1.1 is not a heading plus an archive pointer with its commit:`n$($tasks.Substring(0, [Math]::Min(500, $tasks.Length)))"
    Assert ($tasks -notmatch 'T1\.1[^#]*a long outline') "T1.1's body is still in TASKS.md"
    Assert ($arch -match '### \[x\] T1\.1' -and $arch -match '### \[x\] T1\.2' -and ([regex]::Matches($arch, 'a long outline')).Count -eq 60) "the archive does not hold both bodies verbatim"
    # S2 is still open: its ticked task T2.1 keeps its body
    Assert ($tasks -match '(?s)### \[x\] T2\.1.*?a long outline') "a ticked task of a story that is still OPEN lost its body"
    Assert ((Get-Item "$p\docs\TASKS.md").Length -lt $sizeBefore - 800) "TASKS.md did not get smaller"
    # nothing the gates count has changed
    $jAfter = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ds -ProjectDir $p -Json | Out-String | ConvertFrom-Json)
    Assert ($jAfter.tasksTotal -eq $jBefore.tasksTotal -and $jAfter.tasksDone -eq $jBefore.tasksDone -and $jAfter.nextTask -eq $jBefore.nextTask) "doc-stats counts changed: $($jBefore.tasksDone)/$($jBefore.tasksTotal) next $($jBefore.nextTask) -> $($jAfter.tasksDone)/$($jAfter.tasksTotal) next $($jAfter.nextTask)"
    Assert ((git -C $p show --stat --format= HEAD | Out-String) -match 'docs/archive/TASKS-S1\.md') "the archive is not in the story commit"
    Assert (-not ((git -C $p status --porcelain | Out-String).Trim())) "the close left the tree dirty"
    & powershell -NoProfile -ExecutionPolicy Bypass -File $rt -ProjectDir $p | Out-Null      # (writes a gate-log line, so it runs after the clean-tree check)
    Assert ($LASTEXITCODE -eq 0) "the ratchet reads the archived tasks as a shrink"
    # idempotent, and the open story still closes normally afterwards
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "archive-tasks.ps1") -ProjectDir $p -AllDone | Out-String)
    Assert ($o -match 'moved=0') "a second archive pass moved something: $o"
    $x = Invoke-Pf $p @("-Id","T2.2","-Title","u")
    Assert ($x.Code -eq 0 -and $x.Out -match 'story S2 -> DONE') "the next story did not close after the archive:`n$($x.Out)"
    # -DryRun changes nothing
    $before = [System.IO.File]::ReadAllText("$p\docs\TASKS.md")
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "archive-tasks.ps1") -ProjectDir $p -AllDone -DryRun | Out-String)
    Assert ($o -match 'WOULD move 2 task' -and [System.IO.File]::ReadAllText("$p\docs\TASKS.md") -eq $before) "-DryRun is wrong or changed the file: $o"
    Assert (Test-Path (Join-Path $kit "archive-tasks.cmd")) "archive-tasks.cmd wrapper is missing"
  } finally { Remove-Sandbox $sb }
  # prompts: one security entry per decision; /design proposes compaction and waits
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "global\agents\security-agent.md")) -match 'REPLACE, never append') "security-agent still appends review blocks"
  Assert ([System.IO.File]::ReadAllText((Join-Path $kit "global\commands\design.md")) -match '3b\. \*\*Keep the design readable') "/design has no compaction step"
}

Test-Case "0.61.0 #11: local-tools does not index docs\archive\ (the live documents are what search returns)" {
  if ($SkipBuild) { Skip-Case "-SkipBuild: needs the built local-tools.exe" }
  $exe = Join-Path $kit "local-tools\bin\Release\net8.0\local-tools.exe"
  if (-not (Test-Path $exe)) { Skip-Case "local-tools.exe not built" -NeedsBuild }
  $sb = New-Sandbox
  try {
    $d = Join-Path $sb "docs"; New-Item -ItemType Directory -Force "$d\archive","$d\notes\archive" | Out-Null
    "# Design`nStatus: DRAFT" | Set-Content "$d\DESIGN.md" -Encoding UTF8
    "old task bodies" | Set-Content "$d\archive\TASKS-S1.md" -Encoding UTF8
    "a nested folder that merely happens to be called archive is still indexed" | Set-Content "$d\notes\archive\keep.md" -Encoding UTF8
    $o = (& $exe --corpus $d | Out-String)
    Assert ($o -match 'DESIGN\.md' -and $o -match 'keep\.md') "live files are missing from the corpus:`n$o"
    Assert ($o -notmatch 'TASKS-S1\.md') "docs\archive\ is still indexed:`n$o"
  } finally { Remove-Sandbox $sb }
}

Test-Case "0.61.0 hook: the v2 pre-commit hook really runs the kit DAD_HOME names, and says 'kit not found' when neither path resolves" {
  # From the S38 grade card: the suite sets DAD_HOME to the kit under test, which is also the hook's fallback,
  # so "finds the kit through DAD_HOME" was only ever asserted as text. Here DAD_HOME names a DIFFERENT folder
  # whose scanner leaves a marker, and the fallback is the real kit - the marker proves which one ran.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $sb = New-Sandbox
  $keep = $env:DAD_HOME
  try {
    $p = Join-Path $sb "proj"; New-Item -ItemType Directory -Force $p | Out-Null
    Push-Location $p; $prev = $ErrorActionPreference; $ErrorActionPreference = "Continue"
    git init -q; git config core.autocrlf false
    $ErrorActionPreference = $prev; Pop-Location
    & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "install-hooks.ps1") -ProjectDir $p | Out-Null
    $other = Join-Path $sb "other-kit"; New-Item -ItemType Directory -Force $other | Out-Null
    $marker = Join-Path $sb "ran-from-dad-home.txt"
    "param([switch]`$Staged, [switch]`$Quiet)`n'ran' | Set-Content -LiteralPath '$marker'`nexit 0" | Set-Content "$other\scan-secrets.ps1" -Encoding ASCII
    $env:DAD_HOME = $other
    "a" | Set-Content "$p\a.txt"; git -C $p add -A 2>&1 | Out-Null
    git -C $p -c user.name=t -c user.email=t@t commit -q -m one 2>&1 | Out-Null
    Assert ($LASTEXITCODE -eq 0) "the commit failed with DAD_HOME pointing at a working kit"
    Assert (Test-Path $marker) "the hook did not run the scanner DAD_HOME names (it used its fallback path instead)"

    # neither DAD_HOME nor the fallback resolves: a clear refusal, not a misleading 'secret scan failed'
    $hookPath = "$p\.git\hooks\pre-commit"
    $h = [System.IO.File]::ReadAllText($hookPath)
    $h = [regex]::Replace($h, "(?m)^fallback='[^']*'", "fallback='" + ($sb -replace '\\', '/') + "/no-kit-here'")
    [System.IO.File]::WriteAllText($hookPath, $h, (New-Object System.Text.UTF8Encoding($false)))
    $env:DAD_HOME = Join-Path $sb "also-not-a-kit"
    "b" | Set-Content "$p\a.txt"; git -C $p add -A 2>&1 | Out-Null
    $o = (git -C $p -c user.name=t -c user.email=t@t commit -m two 2>&1 | Out-String)
    Assert ($LASTEXITCODE -ne 0) "a commit went through with no kit to run the scan"
    Assert ($o -match 'DrDad kit not found') "the refusal does not say the kit was not found:`n$o"
    Assert ($o -notmatch 'secret scan failed') "the refusal still blames the secret scan:`n$o"
  } finally { $env:DAD_HOME = $keep; Remove-Sandbox $sb }
}

Test-Case "S52 AC3: the kit commits as DrDad <drdad@local>, and its scaffold and upgrade subjects start DrDad" {
  # DESIGN R8 names the commit identity. Checks (1)-(5) each read a REAL commit made by the script on a
  # fixture under %TEMP%; (6) reads the scripts' source. This case stands here and not beside 'S52 AC2' because it uses New-PfFixture /
  # Invoke-Pf / Invoke-ProtoCheck, which are defined in the '0.60.0 process fixes' section: a case runs
  # where it stands, so above that section those helpers do not exist yet.
  # Nothing in the kit recognises its own commits by author or by the scaffold / upgrade subject (units are
  # found by '<id>:' in the subject), so commits made under the previous identity need no special handling.
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $want = 'DrDad <drdad@local>'
  $who = { param([string]$d, [string]$rev = 'HEAD') (git -C $d log -1 '--format=%an <%ae>' $rev | Out-String).Trim() }
  $subject = { param([string]$d, [string]$rev = 'HEAD') (git -C $d log -1 --format=%s $rev | Out-String).Trim() }
  $roots = { param([string]$d) @((git -C $d rev-list --max-parents=0 HEAD | Out-String) -split "`r?`n" | Where-Object { $_.Trim() }) }

  # (1) a close-unit task close. The fixture repository has an identity of its OWN configured (repository
  # config, under %TEMP%): the kit's '-c' identity must win over it, as it does over a machine's.
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    git -C $p config user.name "Some Human" | Out-Null; git -C $p config user.email "human@example.com" | Out-Null
    $n0 = Get-PfCommitCount $p
    $x = Invoke-Pf $p @("-Id","T1.1","-Title","u")
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq $n0 + 1) "(1) close-unit: the task close did not make its commit (exit $($x.Code)):`n$($x.Out)"
    Assert ((& $subject $p) -cmatch '^T1\.1:') "(1) close-unit: the last commit is not the unit's: $(& $subject $p)"
    Assert ((& $who $p) -ceq $want) "(1) close-unit: the unit's commit is authored '$(& $who $p)', expected '$want'"
  } finally { Remove-Sandbox $sb }

  # (2) a green proto-check pass (the fixture is the one 'S49 AC2' uses: a DRAFT design plus new code)
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb
    git -C $p config user.name "Some Human" | Out-Null; git -C $p config user.email "human@example.com" | Out-Null
    $n0 = Get-PfCommitCount $p
    New-Item -ItemType Directory -Force "$p\src" | Out-Null
    "# Design`n`nStatus: DRAFT`n`n- 2026-11-25: csv export writes to stdout" | Set-Content "$p\docs\DESIGN.md" -Encoding UTF8
    "public class Tool { }" | Set-Content "$p\src\Tool.cs" -Encoding UTF8
    $x = Invoke-ProtoCheck $p "csv export"
    Assert ($x.Code -eq 0 -and (Get-PfCommitCount $p) -eq $n0 + 1) "(2) proto-check: the green pass did not make its commit (exit $($x.Code)):`n$($x.Out)"
    Assert ((& $who $p) -ceq $want) "(2) proto-check: the pass's commit is authored '$(& $who $p)', expected '$want'"
  } finally { Remove-Sandbox $sb }

  $sb = New-Sandbox
  try {
    # (3) a scaffold: the root commit
    $p = Join-Path $sb "gen"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "new-project.ps1") general $p 2>&1 | Out-String)
    Assert (Test-Path (Join-Path $p ".git")) "(3) scaffold: new-project made no repository:`n$o"
    $r = @(& $roots $p)
    Assert ($r.Count -eq 1) "(3) scaffold: expected one root commit, found $($r.Count):`n$o"
    Assert ((& $who $p $r[0]) -ceq $want) "(3) scaffold: the initial commit is authored '$(& $who $p $r[0])', expected '$want'"
    Assert ((& $subject $p $r[0]).StartsWith('DrDad scaffold:', [StringComparison]::Ordinal)) "(3) scaffold: the initial commit's subject is '$(& $subject $p $r[0])', expected it to start 'DrDad scaffold:'"

    # (4) an upgrade of a project that has NO repository yet: that is when upgrade-project makes a baseline
    $p2 = Join-Path $sb "old"; New-Item -ItemType Directory -Force "$p2\docs" | Out-Null
    "# Project: t`n`n## Stack`n- x" | Set-Content "$p2\CLAUDE.md" -Encoding UTF8
    "# Design`nStatus: DRAFT`n" | Set-Content "$p2\docs\DESIGN.md" -Encoding UTF8
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "upgrade-project.ps1") -ProjectDir $p2 2>&1 | Out-String)
    Assert (Test-Path (Join-Path $p2 ".git")) "(4) upgrade: upgrade-project made no repository for a project that had none (exit $LASTEXITCODE):`n$o"
    $r = @(& $roots $p2)
    Assert ($r.Count -eq 1) "(4) upgrade: expected one root commit, found $($r.Count):`n$o"
    Assert ((& $who $p2 $r[0]) -ceq $want) "(4) upgrade: the baseline commit is authored '$(& $who $p2 $r[0])', expected '$want'"
    Assert ((& $subject $p2 $r[0]).StartsWith('DrDad upgrade:', [StringComparison]::Ordinal)) "(4) upgrade: the baseline commit's subject is '$(& $subject $p2 $r[0])', expected it to start 'DrDad upgrade:'"

    # (5) publish-run's local commit (the fixture is the one the 'publish-run secret-scans ...' case uses;
    # with no -RunsRepo the run is committed into the fixture project itself)
    $p3 = Join-Path $sb "pub"; New-Item -ItemType Directory -Force "$p3\docs" | Out-Null
    "# Design`n`nStatus: LOCKED" | Set-Content "$p3\docs\DESIGN.md" -Encoding UTF8
    "# Tasks`n`n## Tasks`n`n### [x] T1.1 - a   (Story S1)`n- **Goal:** x" | Set-Content "$p3\docs\TASKS.md" -Encoding UTF8
    git -C $p3 init -q 2>&1 | Out-Null; git -C $p3 config core.autocrlf false | Out-Null
    git -C $p3 add -A 2>&1 | Out-Null; git -C $p3 -c user.name=t -c user.email=t@t commit -q -m base 2>&1 | Out-Null
    $good = Join-Path $sb "good.txt"; "/build`nT1.1 closed, tests green." | Set-Content $good -Encoding UTF8
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "publish-run.ps1") -Transcript $good -ProjectDir $p3 -Label s1 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0 -and (& $subject $p3) -cmatch '^run: ') "(5) publish-run: the run was not committed (exit $LASTEXITCODE, last subject '$(& $subject $p3)'):`n$o"
    Assert ((& $who $p3) -ceq $want) "(5) publish-run: the run's commit is authored '$(& $who $p3)', expected '$want'"
  } finally { Remove-Sandbox $sb }

  # (6) from source: no kit script still commits under the previous identity. The two strings are built by
  # concatenation so that this case adds no occurrence of them to the kit's text.
  $oldEmail = 'dad' + '-kit' + '@local'; $oldUser = 'user.name="' + 'DAD' + '-kit"'
  $stale = @(Get-ChildItem -LiteralPath $kit -Filter *.ps1 -File | Where-Object { $_.Name -ne 'test-kit.ps1' } |
             Where-Object { $t = [System.IO.File]::ReadAllText($_.FullName); $t.Contains($oldEmail) -or $t.Contains($oldUser) } |
             ForEach-Object { $_.Name })
  Assert ($stale.Count -eq 0) "(6) $($stale.Count) kit script(s) still commit under the previous identity: $($stale -join ', ')"
}

Test-Case "S52 AC4: old-name markers are recognised - one bashrc block after install, either name stripped by uninstall, an old-header hook upgraded in place" {
  # DESIGN R8: markers written under the previous product name are recognised and replaced, never stacked
  # or refused. Three parts, every one on a sandbox under %TEMP% (R35):
  #   A. install.ps1, run for real through Invoke-SandboxInstall (its .bashrc is <machine dir>\.bashrc);
  #   B. uninstall.ps1's strip, called as a FUNCTION on text: the script skips its whole cross-shell section
  #      under -ClaudeDir (S1), so there is no sandboxed run of that section to observe;
  #   C. install-hooks.ps1 on a fixture repository, followed by real commits through the hook it wrote.
  # The previous name is built by concatenation so that this case adds no occurrence of it to the kit's text
  # (same idiom as 'S52 AC3' (6)). It stands here because it uses New-PfFixture (see the note in 'S52 AC3').
  if (-not $haveGit) { Skip-Case "git is not installed" }
  $oldName = 'DAD' + '-kit'
  $enc = New-Object System.Text.UTF8Encoding($false)
  $oldB = '# >>> ' + $oldName + ' >>>'; $oldE = '# <<< ' + $oldName + ' <<<'
  $newB = '# >>> DrDad >>>'; $newE = '# <<< DrDad <<<'
  $beginCount = { param([string]$t) ([regex]::Matches($t, '(?m)^# >>> .+ >>>\r?$')).Count }
  $userA = "export FOO=1`nalias ll='ls -l'`n"
  $userB = "# my own tail`nexport BAR=2`n"
  $userM = "export MID=3`n"
  $oldBlock = $oldB + "`n" + 'export DAD_HOME="/c/old/place"' + "`n" + 'export PATH="$DAD_HOME:$PATH"' + "`n" + $oldE + "`n"
  $newBlock = $newB + "`n" + 'export DAD_HOME="/c/half/finished"' + "`n" + $newE + "`n"

  # ---- A. install over a profile that holds an old-name block
  $sb = New-Sandbox
  $real = Get-RealMachineSnapshot
  try {
    $h = Join-Path $sb "home"; $m = Join-Path $sb "machine"
    New-Item -ItemType Directory -Force $h | Out-Null; New-Item -ItemType Directory -Force $m | Out-Null
    $rc = Join-Path $m ".bashrc"
    $kitBash = '/' + $kit.Substring(0, 1).ToLower() + ($kit.Substring(2) -replace '\\', '/')
    # (i) user lines + an OLD-name block + more user lines
    [System.IO.File]::WriteAllText($rc, ($userA + $oldBlock + $userB), $enc)
    $o = Invoke-SandboxInstall $h $m @()
    Assert ($script:LastInstallExit -eq 0) "(i) the sandboxed install failed (exit $($script:LastInstallExit)):`n$o"
    $t1 = [System.IO.File]::ReadAllText($rc)
    Assert ((& $beginCount $t1) -eq 1) "(i) expected exactly ONE managed block after installing over an old-name block, found $(& $beginCount $t1):`n$t1"
    Assert (-not $t1.Contains($oldName)) "(i) the old-name block is still in .bashrc (stacked, not replaced):`n$t1"
    Assert ($t1.StartsWith(($userA + $userB + "`n" + $newB + "`n"), [StringComparison]::Ordinal)) "(i) the user's lines are not byte-identical and in place ahead of one new-name block:`n$t1"
    Assert ($t1.EndsWith(("`n" + $newE + "`n"), [StringComparison]::Ordinal)) "(i) .bashrc does not end with the new end marker:`n$t1"
    Assert ($t1.Contains('export DAD_HOME="' + $kitBash + '"') -and -not $t1.Contains('/c/old/place')) "(i) the block does not carry the current content (DAD_HOME=$kitBash):`n$t1"
    # (ii) a second install changes nothing
    $o = Invoke-SandboxInstall $h $m @()
    Assert ($script:LastInstallExit -eq 0) "(ii) the second sandboxed install failed (exit $($script:LastInstallExit)):`n$o"
    Assert ([System.IO.File]::ReadAllText($rc) -ceq $t1) "(ii) a second install changed .bashrc:`n$([System.IO.File]::ReadAllText($rc))"
    # (iii) BOTH an old and a new block (a half-finished run) -> one new block
    [System.IO.File]::WriteAllText($rc, ($userA + $oldBlock + $userB + "`n" + $newBlock), $enc)
    $o = Invoke-SandboxInstall $h $m @()
    Assert ($script:LastInstallExit -eq 0) "(iii) the sandboxed install failed (exit $($script:LastInstallExit)):`n$o"
    $t3 = [System.IO.File]::ReadAllText($rc)
    Assert ((& $beginCount $t3) -eq 1 -and -not $t3.Contains($oldName)) "(iii) a file holding an old AND a new block did not end with one new block:`n$t3"
    Assert ($t3 -ceq $t1) "(iii) the result differs from a clean install over the same user lines:`n$t3"
    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed installs" }
  } finally { Remove-Sandbox $sb }

  # ---- B. (iv) uninstall's strip, without running a teardown
  $unPath = Join-Path $kit "uninstall.ps1"
  $tok = $null; $perr = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseFile($unPath, [ref]$tok, [ref]$perr)
  $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Remove-KitBashrcBlock' }, $true)
  Assert ($fn) "(iv) uninstall.ps1 has no Remove-KitBashrcBlock function (the strip of the managed .bashrc block, callable on text without a teardown)"
  . ([scriptblock]::Create($fn.Extent.Text))
  Assert ([regex]::Matches([System.IO.File]::ReadAllText($unPath), 'Remove-KitBashrcBlock').Count -ge 2) "(iv) uninstall.ps1 defines Remove-KitBashrcBlock but its .bashrc cleanup does not call it"
  $rows = @(
    @{ n = "an old-name block";        t = $userA + $oldBlock + $userB;                     want = $userA + $userB },
    @{ n = "a new-name block";         t = $userA + $newBlock + $userB;                     want = $userA + $userB },
    @{ n = "an old and a new block";   t = $userA + $oldBlock + $userM + $newBlock + $userB; want = $userA + $userM + $userB },
    @{ n = "no block";                 t = $userA + $userB;                                 want = $userA + $userB }
  )
  foreach ($r in $rows) {
    $got = Remove-KitBashrcBlock $r.t
    Assert (-not $got.Contains('>>>') -and -not $got.Contains('<<<')) "(iv) $($r.n): a marker is left after uninstall's strip:`n$got"
    Assert ($got -ceq $r.want) "(iv) $($r.n): what is left is not byte-identical to the user's lines:`n$got"
  }
  # the shape install leaves (block last, one blank line ahead of it): the user's lines survive, nothing else does
  $got = Remove-KitBashrcBlock ($userA + $userB + "`n" + $newBlock)
  Assert ($got.StartsWith(($userA + $userB), [StringComparison]::Ordinal) -and $got.Substring(($userA + $userB).Length).Trim("`n").Length -eq 0) "(iv) block at the end of the file: more than newlines is left after the user's lines:`n$got"
  # a begin marker with NO end of its own name (a hand-damaged file) must not swallow the user's lines up to
  # the end of the next block: a block ends at the end marker of its own name
  $got = Remove-KitBashrcBlock ($userA + $oldB + "`n" + $userM + $newBlock + $userB)
  Assert ($got -ceq ($userA + $oldB + "`n" + $userM + $userB)) "(iv) a dangling old begin marker: the strip removed more than the one complete block:`n$got"
  # A marker is a WHOLE LINE (trailing blanks and a CR allowed). Marker text that is only MENTIONED inside a
  # line - in an echo, in a comment - is not a marker, and the line it sits in is the user's.
  $mention = 'echo "see ' + $oldB + ' in your bashrc"' + "`n"
  $got = Remove-KitBashrcBlock ($userA + $mention + $userM + $oldBlock + $userB)
  Assert ($got -ceq ($userA + $mention + $userM + $userB)) "(iv) a begin marker mentioned mid-line ahead of a real block: the strip removed more than the real block:`n$got"
  $bothInOne = 'echo "' + $oldB + ' ... ' + $oldE + '"' + "`n"
  $got = Remove-KitBashrcBlock ($userA + $bothInOne + $userB)
  Assert ($got -ceq ($userA + $bothInOne + $userB)) "(iv) one line that mentions both markers was treated as a block:`n$got"
  $padded = $oldB + "  `n" + 'export DAD_HOME="/c/old/place"' + "`n" + $oldE + " `t`n"
  $got = Remove-KitBashrcBlock ($userA + $padded + $userB)
  Assert ($got -ceq ($userA + $userB)) "(iv) a block whose marker lines end in blanks was not removed:`n$got"
  # a CRLF file: the block goes, and no two of the user's lines are glued together
  $got = Remove-KitBashrcBlock (($userA + $oldBlock + $userB).Replace("`n", "`r`n"))
  Assert (-not $got.Contains($oldName)) "(iv) CRLF file: the block was not removed:`n$got"
  Assert (((@($got -split "\r?\n")) -join "|") -ceq ((@(($userA + $userB) -split "`n")) -join "|")) "(iv) CRLF file: the user's lines are not intact, line by line, after the strip:`n$got"
  # the block at the very start of the file, and as the entire file: gone; at most one newline stands in for it
  $got = Remove-KitBashrcBlock ($oldBlock + $userB)
  Assert ($got.TrimStart("`n") -ceq $userB -and $got.Length -le ($userB.Length + 1)) "(iv) block at the very start of the file: expected the user's lines after at most one newline:`n$got"
  $got = "" + (Remove-KitBashrcBlock $oldBlock)
  Assert ($got.Length -le 1 -and $got.Trim("`n").Length -eq 0) "(iv) the block as the entire file: expected nothing or one newline, got $($got.Length) characters:`n$got"
  # install.ps1 and uninstall.ps1 each carry the block pattern; it must be the same text in both
  $patLit = '(["''])\(\?ms\)[^"'']*>>>[^"'']*<<<[^"'']*\1'
  $patI = [regex]::Match([System.IO.File]::ReadAllText((Join-Path $kit "install.ps1")), $patLit).Value
  $patU = [regex]::Match([System.IO.File]::ReadAllText($unPath), $patLit).Value
  Assert ($patI -and $patI -ceq $patU) "(iv) install.ps1 and uninstall.ps1 do not use the same managed-block pattern:`n  install:   $patI`n  uninstall: $patU"

  # ---- C. the pre-commit hook
  $sb = New-Sandbox
  try {
    $p = New-PfFixture $sb -WithHook
    $ih = Join-Path $kit "install-hooks.ps1"
    $hookPath = Join-Path $p ".git\hooks\pre-commit"
    $newHdr = '# DrDad pre-commit (dad-hook-version: 2)'
    $cur = [System.IO.File]::ReadAllText($hookPath)
    Assert ($cur.Contains("`n" + $newHdr)) "install-hooks does not write the header '$newHdr':`n$(($cur -split "`n" | Select-Object -First 3) -join "`n")"
    Assert (-not $cur.Contains($oldName)) "the hook install-hooks writes still carries the old name"
    $refused = {
      param([string]$label, [string]$why)
      git -C $p add -A 2>&1 | Out-Null
      $co = (git -C $p -c user.name=a -c user.email=a@a commit -m "by hand" 2>&1 | Out-String)
      $code = $LASTEXITCODE
      Assert ($code -ne 0) "$label the upgraded hook let the commit through:`n$co"
      Assert ($co -match $why) "$label the commit was refused, but not with '$why':`n$co"
      git -C $p reset -q --hard 2>&1 | Out-Null
    }
    $proveHook = {
      param([string]$label)
      # the scanner: a fake token, built at run time (never a real credential, never present in the kit's text)
      ("gh" + "p_" + ('d' * 36)) | Set-Content "$p\leak.md" -Encoding ASCII
      & $refused $label 'secret scan failed'
      Remove-Item "$p\leak.md" -Force -ErrorAction SilentlyContinue
      # the status guard: a story marked DONE by hand
      $forged = [System.IO.File]::ReadAllText("$p\docs\STORIES.md").Replace("### Story S1: One   <!-- Status: TODO -->", "### Story S1: One   <!-- Status: DONE closed:close-unit -->")
      [System.IO.File]::WriteAllText("$p\docs\STORIES.md", $forged, $enc)
      & $refused $label 'story status guard refused'
      # and an ordinary commit still goes through it
      "n" | Set-Content "$p\docs\note-$([guid]::NewGuid().ToString('N').Substring(0,6)).md" -Encoding ASCII
      git -C $p add -A 2>&1 | Out-Null
      $co = (git -C $p -c user.name=a -c user.email=a@a commit -m "note" 2>&1 | Out-String)
      Assert ($LASTEXITCODE -eq 0) "$label an ordinary commit failed through the upgraded hook:`n$co"
      $co   # what the ordinary commit printed (the hook's own output included)
    }

    # (v) the v2 hook an older kit wrote: today's hook with the old name in its header
    $oldV2 = [regex]::Replace($cur, '(?m)^# \S+ pre-commit', ('# ' + $oldName + ' pre-commit'))
    Assert ($oldV2.Contains('# ' + $oldName + ' pre-commit (dad-hook-version: 2)')) "fixture: could not build the old v2 header"
    [System.IO.File]::WriteAllText($hookPath, $oldV2, $enc)
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ih -ProjectDir $p 2>&1 | Out-String)
    $now = [System.IO.File]::ReadAllText($hookPath)
    Assert ($o -notmatch 'leaving it alone') "(v) a hook with the old v2 header was refused as foreign:`n$o"
    Assert ($now.Contains($newHdr) -and -not $now.Contains($oldName)) "(v) a hook with the old v2 header was not upgraded in place:`n$o`n$(($now -split "`n" | Select-Object -First 3) -join "`n")"
    Assert ($now -ceq $cur) "(v) the upgraded hook differs from a freshly written one"
    $null = & $proveHook "(v)"
    # a second run leaves the upgraded hook alone
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ih -ProjectDir $p 2>&1 | Out-String)
    Assert ([System.IO.File]::ReadAllText($hookPath) -ceq $cur -and $o -match 'already installed') "(v) a second run did not report the upgraded hook as already installed:`n$o"

    # (v-b) the same old-header v2 hook, CUSTOMISED by its owner (a line of their own ahead of the kit's):
    # only the product name in the header may change - a full rewrite would drop the owner's line, unbacked
    $at = $oldV2.IndexOf('kit="$DAD_HOME"')
    Assert ($at -gt 0) "fixture: the v2 hook has no kit= line to put the owner's line ahead of"
    # (the owner's comment holds one non-ASCII letter, built at run time: it must come back as the same bytes)
    $custom = $oldV2.Insert($at, ("# owner: caf" + [char]0xE9 + "`necho MY-OWN-CHECK`n"))
    $wantCustom = $custom.Replace(('# ' + $oldName + ' pre-commit'), '# DrDad pre-commit')
    [System.IO.File]::WriteAllText($hookPath, $custom, $enc)
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ih -ProjectDir $p 2>&1 | Out-String)
    $now = [System.IO.File]::ReadAllText($hookPath)
    Assert ($now.Contains($newHdr) -and -not $now.Contains($oldName)) "(v-b) the customised old-header hook does not carry the DrDad header:`n$o"
    Assert ($now.Contains("echo MY-OWN-CHECK`n")) "(v-b) the owner's own line was lost when the old-header hook was upgraded:`n$o"
    Assert ($now -ceq $wantCustom) "(v-b) the upgraded hook differs from the original in more than the header's product name:`n$o`n$now"
    $co = "" + (& $proveHook "(v-b)")
    Assert ($co -match 'MY-OWN-CHECK') "(v-b) an ordinary commit through the upgraded hook did not run the owner's own line:`n$co"
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ih -ProjectDir $p 2>&1 | Out-String)
    Assert ([System.IO.File]::ReadAllText($hookPath) -ceq $wantCustom -and $o -match 'already installed') "(v-b) a second run did not leave the customised hook alone as already installed:`n$o"

    # (vi) the v1 hook (before 0.60.0): old header, the scanner named by one fixed path that still exists
    $v1 = "#!/bin/sh`n# " + $oldName + " pre-commit: block credentials from entering history. Bypass (rarely): git commit --no-verify`n" +
          "powershell.exe -NoProfile -ExecutionPolicy Bypass -File `"$(Join-Path $kit 'scan-secrets.ps1')`" -Staged -Quiet`n" +
          "status=`$?`nif [ `$status -ne 0 ]; then`n  echo `"pre-commit: secret scan failed - commit aborted.`"`n  exit 1`nfi`nexit 0`n"
    [System.IO.File]::WriteAllText($hookPath, $v1, $enc)
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ih -ProjectDir $p 2>&1 | Out-String)
    $now = [System.IO.File]::ReadAllText($hookPath)
    Assert ($o -notmatch 'leaving it alone') "(vi) a v1 hook with the old header was refused as foreign:`n$o"
    Assert ($now.Contains($newHdr) -and -not $now.Contains($oldName)) "(vi) a v1 hook with the old header was not upgraded in place:`n$o"
    Assert ($now -ceq $cur) "(vi) the upgraded v1 hook differs from a freshly written one"
    $null = & $proveHook "(vi)"

    # (vii) a hook that is not the kit's: left byte-identical, and the script says so
    $foreign = "#!/bin/sh`n# my team's own checks`nnpm test`nexit `$?`n"
    [System.IO.File]::WriteAllText($hookPath, $foreign, $enc)
    $o = (& powershell -NoProfile -ExecutionPolicy Bypass -File $ih -ProjectDir $p 2>&1 | Out-String)
    Assert ([System.IO.File]::ReadAllText($hookPath) -ceq $foreign) "(vii) a foreign pre-commit hook was changed:`n$o"
    Assert ($o -match 'leaving it alone') "(vii) install-hooks did not say it left the foreign hook alone:`n$o"
  } finally { Remove-Sandbox $sb }
}

Test-Case "S52 AC5: the installer rewrites the new and the old dev-path placeholder, and the package carries the new one" {
  # DESIGN R8: the placeholder is C:\Projects\Claude\MCP\DrDad, and one written under the previous product
  # name is still recognised and replaced. Four parts, every write under %TEMP% (R35):
  #   (1) the REPOSITORY's install.ps1, through Invoke-SandboxInstall: nothing installed holds a placeholder;
  #   (2) package-kit.ps1 into the sandbox: the packaged config files carry the new placeholder, none the old;
  #   (3) that package patched back to the OLD placeholder - what a copy made before 0.62.0 carries - and
  #       installed by ITS OWN install.ps1 through the same seam: again nothing installed holds a placeholder;
  #       the copy's package-kit.ps1 then refuses to package a tree that holds the previous placeholder;
  #   (4) the rewrite as a FUNCTION on text: both forms in one pass, and a kit folder whose own path begins
  #       with a placeholder (a second pass over the result would rewrite the path that was just written).
  # The previous name is built by concatenation ($kitDevPathPre too), so this case adds no occurrence of it.
  $oldName = 'DAD' + '-kit'
  $enc = New-Object System.Text.UTF8Encoding($false)
  $json = { param([string]$s) $s.Replace('\', '\\') }      # a path as JSON text holds it: backslashes doubled
  $forms = @($kitDevPath, $kitDevPathPre, (& $json $kitDevPath), (& $json $kitDevPathPre))
  $flags = @('-Cloud', '-CopilotCli')
  # What one sandboxed install left behind; returns the kit folder the installer ran from. That folder is
  # read from the installer's own record (machine-env.txt, DAD_HOME=<root>) and masked before the search: a
  # kit that itself lives at the placeholder path is installed correctly when its files name that path.
  $checkInstall = {
    param([string]$label, [string]$h, [string]$m, [string]$o)
    Assert ($script:LastInstallExit -eq 0) "$label the sandboxed install exited $($script:LastInstallExit):`n$o"
    $rec = Join-Path $m "machine-env.txt"
    Assert (Test-Path -LiteralPath $rec) "$label $rec was not written (the sandbox branch did not run):`n$o"
    $root = [regex]::Match([System.IO.File]::ReadAllText($rec), '(?m)^DAD_HOME=(.+?)\r?$').Groups[1].Value
    Assert ($root) "$label machine-env.txt holds no DAD_HOME line"
    $settings = Join-Path $h ".claude\settings.json"; $copilot = Join-Path $h ".copilot\hooks\dad.json"
    foreach ($f in @($settings, $copilot)) { Assert (Test-Path -LiteralPath $f) "$label the install did not write $f" }
    $files = @($settings, $copilot) +
             @(Get-ChildItem -LiteralPath (Join-Path $h ".claude\commands") -Filter *.md -File | ForEach-Object { $_.FullName }) +
             @(Get-ChildItem -LiteralPath (Join-Path $h ".claude\agents") -Filter *.md -File | ForEach-Object { $_.FullName })
    Assert ($files.Count -ge 20) "$label only $($files.Count) installed file(s) found to inspect"
    foreach ($f in $files) {
      $t = [System.IO.File]::ReadAllText($f).Replace((& $json $root), '<kit>').Replace($root, '<kit>')
      $left = @($forms | Where-Object { $t.Contains($_) })
      Assert ($left.Count -eq 0) "$label installed $(Split-Path $f -Leaf) still holds a dev-path placeholder: $($left -join ' | ')"
    }
    $s = [System.IO.File]::ReadAllText($settings) | ConvertFrom-Json
    $cmds = @($s.hooks.PSObject.Properties.Name | ForEach-Object { $s.hooks.$_ } | ForEach-Object { $_.hooks } | ForEach-Object { $_.command } | Where-Object { $_ })
    Assert ($cmds.Count -ge 2) "$label settings.json holds $($cmds.Count) hook command(s), expected the Stop and the PreToolUse hook"
    $cj = [System.IO.File]::ReadAllText($copilot) | ConvertFrom-Json
    $ccmds = @($cj.hooks.PSObject.Properties.Name | ForEach-Object { $cj.hooks.$_ } | ForEach-Object { @($_.bash) + @($_.powershell) } | Where-Object { $_ })
    Assert ($ccmds.Count -ge 4) "$label dad.json holds $($ccmds.Count) hook command(s), expected bash and powershell for the Stop and the PreToolUse hook"
    foreach ($c in @($cmds + $ccmds)) {
      Assert ($c.Contains('"' + $root + '\dad-')) "$label a hook command does not run a script in the kit folder ${root}: $c"
    }
    $sc = [System.IO.File]::ReadAllText((Join-Path $h ".claude\commands\scaffold.md"))
    Assert ($sc.Contains('Kit path: `' + $root + '`')) "$label the installed /scaffold does not name the kit folder $root"
    $root
  }

  $sb = New-Sandbox
  $real = Get-RealMachineSnapshot
  try {
    # (1) the repository as it stands
    $h1 = Join-Path $sb "home1"; $m1 = Join-Path $sb "machine1"
    New-Item -ItemType Directory -Force $h1 | Out-Null; New-Item -ItemType Directory -Force $m1 | Out-Null
    $o = Invoke-SandboxInstall $h1 $m1 $flags
    $null = & $checkInstall "(1)" $h1 $m1 $o

    # (2) the package
    $out = Join-Path $sb "out"
    $po = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $kit "package-kit.ps1") -OutDir $out -Folder 2>&1 | Out-String)
    Assert ($LASTEXITCODE -eq 0) "(2) package-kit exited $LASTEXITCODE :`n$po"
    $pkg = Join-Path $out ("DrDad-v" + (Get-Content (Join-Path $kit "VERSION") -Raw).Trim())
    Assert (Test-Path -LiteralPath (Join-Path $pkg "install.ps1")) "(2) the package folder $pkg holds no install.ps1"
    $carriers = @("settings.json", "copilot-hooks.json", ".mcp.json", "templates\_common\.mcp.json", "templates\unity\.mcp.json", "global\commands\scaffold.md")
    foreach ($rel in $carriers) {
      $t = [System.IO.File]::ReadAllText((Join-Path $pkg $rel))
      $want = if ($rel -like '*.json') { & $json $kitDevPath } else { $kitDevPath }
      Assert ($t.Contains($want + $(if ($rel -like '*.json') { '\\' } else { '`' }))) "(2) packaged $rel does not carry the new placeholder $want"
      Assert ($t.IndexOf($oldName, [StringComparison]::OrdinalIgnoreCase) -lt 0) "(2) packaged $rel still says $oldName"
    }

    # (3) the package as a copy made before 0.62.0 would be: every placeholder under the previous name
    $toOld = {
      param([string]$rel)
      $p = Join-Path $pkg $rel
      $from = if ($rel -like '*.json') { & $json $kitDevPath } else { $kitDevPath }
      $to = if ($rel -like '*.json') { & $json $kitDevPathPre } else { $kitDevPathPre }
      $t = [System.IO.File]::ReadAllText($p)
      Assert ($t.Contains($from)) "(3) fixture: packaged $rel holds no new placeholder to turn back"
      $t = $t.Replace($from, $to)
      Assert ($t.Contains($to) -and -not $t.Contains($from)) "(3) fixture: packaged $rel was not turned back to the previous placeholder"
      [System.IO.File]::WriteAllText($p, $t, $enc)
    }
    foreach ($rel in @("settings.json", "copilot-hooks.json", "global\commands\scaffold.md")) { & $toOld $rel }
    # No agent file carries the placeholder today, so the agents copy would go unobserved: one agent in the
    # COPY gets a line of each form.
    [System.IO.File]::AppendAllText((Join-Path $pkg "global\agents\dev-agent.md"), "`nprobe-pre: $kitDevPathPre\probe-pre.ps1`nprobe-new: $kitDevPath\probe-new.ps1`n", $enc)
    $h3 = Join-Path $sb "home3"; $m3 = Join-Path $sb "machine3"
    New-Item -ItemType Directory -Force $h3 | Out-Null; New-Item -ItemType Directory -Force $m3 | Out-Null
    $o = Invoke-SandboxInstall $h3 $m3 $flags $pkg
    $root3 = & $checkInstall "(3)" $h3 $m3 $o
    Assert ((Get-Item -LiteralPath $root3).FullName -eq (Get-Item -LiteralPath $pkg).FullName) "(3) the install did not run from the kit copy $pkg (DAD_HOME=$root3)"
    $ag = [System.IO.File]::ReadAllText((Join-Path $h3 ".claude\agents\dev-agent.md"))
    Assert ($ag.Contains("probe-pre: $root3\probe-pre.ps1") -and $ag.Contains("probe-new: $root3\probe-new.ps1")) "(3) the installed agent file does not name the kit folder in both probe lines:`n$(($ag -split "`n" | Select-Object -Last 3) -join "`n")"
    # ... and package-kit's move-safety check does not take the previous placeholder for the current one: the
    # COPY's package-kit.ps1, run on the copy once a template is turned back as well, refuses to package it.
    & $toOld "templates\_common\.mcp.json"
    $po = (& powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $pkg "package-kit.ps1") -OutDir (Join-Path $sb "out2") -Folder 2>&1 | Out-String)
    $pcode = $LASTEXITCODE
    Assert ($pcode -eq 1 -and $po.Contains('templates\_common\.mcp.json lost the dev-path placeholder')) "(3) package-kit did not refuse a tree whose template carries the previous placeholder (exit $pcode):`n$po"
    $after = Get-RealMachineSnapshot
    foreach ($k in $real.Keys) { Assert ("$($real[$k])" -ceq "$($after[$k])") "untouched: real $k changed during the sandboxed installs" }
  } finally { Remove-Sandbox $sb }

  # (4) the rewrite itself, without an install
  $tok = $null; $perr = $null
  $ast = [System.Management.Automation.Language.Parser]::ParseFile((Join-Path $kit "install.ps1"), [ref]$tok, [ref]$perr)
  $fn = $ast.Find({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -and $n.Name -eq 'Convert-DevPath' }, $true)
  Assert ($fn) "(4) install.ps1 has no Convert-DevPath function (the placeholder rewrite, callable on text without an install)"
  $consts = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.AssignmentStatementAst] -and @('$old', '$oldPre') -contains $n.Left.Extent.Text }, $false))
  Assert ($consts.Count -eq 2) "(4) install.ps1 does not assign `$old and `$oldPre once each at its top level (found $($consts.Count) assignment(s))"
  $old = $null; $oldPre = $null   # declared here; the dot-sourced lines lifted from install.ps1 assign both
  . ([scriptblock]::Create(((@($consts | ForEach-Object { $_.Extent.Text }) + $fn.Extent.Text) -join "`n")))
  Assert ($old -ceq $kitDevPath) "(4) install.ps1's `$old is '$old', expected the placeholder $kitDevPath"
  Assert ($oldPre -ceq $kitDevPathPre) "(4) install.ps1's `$oldPre is '$oldPre', expected the previous placeholder"
  $to = 'D:\kits\here'
  $both = "a `"$kitDevPathPre\one.ps1`" b `"$kitDevPath\two.ps1`" c"
  $rows = @(
    @{ n = "the new placeholder";      to = $to; t = "run `"$kitDevPath\dad-guard.ps1`" now";    want = "run `"$to\dad-guard.ps1`" now" },
    @{ n = "the previous placeholder"; to = $to; t = "run `"$kitDevPathPre\dad-guard.ps1`" now"; want = "run `"$to\dad-guard.ps1`" now" },
    @{ n = "both in one text";         to = $to; t = $both;                                      want = "a `"$to\one.ps1`" b `"$to\two.ps1`" c" },
    @{ n = "no placeholder";           to = $to; t = 'C:\Projects\Claude\other\x.ps1 stays';     want = 'C:\Projects\Claude\other\x.ps1 stays' },
    @{ n = "a kit folder whose path begins with the previous placeholder"; to = ($kitDevPathPre + '-0.61'); t = $both; want = "a `"$kitDevPathPre-0.61\one.ps1`" b `"$kitDevPathPre-0.61\two.ps1`" c" },
    @{ n = "a kit folder whose path begins with the new placeholder";      to = ($kitDevPath + '\current'); t = $both; want = "a `"$kitDevPath\current\one.ps1`" b `"$kitDevPath\current\two.ps1`" c" },
    @{ n = "a kit folder with a dollar sign in its name";                  to = 'D:\kits\a$1b$&c';          t = $both; want = 'a "D:\kits\a$1b$&c\one.ps1" b "D:\kits\a$1b$&c\two.ps1" c' }
  )
  foreach ($r in $rows) {
    $got = Convert-DevPath $r.t $r.to
    Assert ($got -ceq $r.want) "(4) $($r.n): got '$got', expected '$($r.want)'"
  }
}

Test-Case "S52 AC1: nothing outside history says the old product name, except lines marked as matching it on purpose" {
  # The product is DrDad (DESIGN R8). The previous name may stand in two kinds of place only:
  #   - HISTORY, which stays as written: the changelog, the story and task maps, the archive, the grade cards,
  #     the design document (its amendments say when the name changed), the verification and proposal records,
  #     the examples, and the search index built from all of those;
  #   - a line that exists to RECOGNISE the previous name - an install, a hook or a placeholder written before
  #     0.62.0 - which says so in a comment containing 'pre-0.62.0' ON THAT LINE, and which $allowed lists.
  # The search ignores case, so the previous commit e-mail and any lowercase form count as well. One name is
  # not the product's: the project stamp file '.dad-kit-version' is a '.dad-*' state file - the TOOL's name,
  # which the story leaves alone - so that exact token is taken out of a line before the search.
  # The previous name is built by concatenation: this case's own source is swept like any other file.
  $oldName = 'DAD' + '-kit'
  $mark = 'pre-0.62.0'
  $stamp = '.' + $oldName.ToLower() + '-version'
  $historyFiles = @('CHANGELOG.md', 'VERIFICATION.md', 'PROPOSALS.md', 'docs\STORIES.md', 'docs\TASKS.md', 'docs\DESIGN.md')
  $historyDirs = @('docs\archive\', 'docs\.index\', 'grades\', 'examples\')
  # The allowed lines: the file, a fragment that picks out the line, and what the line recognises.
  $allowed = @(
    @{ f = 'install.ps1';       has = '$oldPre = ';               why = 'the placeholder of a kit copy made before 0.62.0 is still rewritten' },
    @{ f = 'install.ps1';       has = '$anyBlock = ';             why = 'a .bashrc block written under the previous name is replaced, not stacked' },
    @{ f = 'uninstall.ps1';     has = '[regex]::Replace($Text, '; why = 'a .bashrc block written under the previous name is removed' },
    @{ f = 'install-hooks.ps1'; has = '$kitHeader = ';            why = 'a pre-commit hook written under the previous name is upgraded, not refused as foreign' },
    @{ f = 'dad-doctor.ps1';    has = '$devRoots = ';             why = 'an unrewritten placeholder of either name is reported as one' }
  )
  $files = @(Get-KitFiles @('*.ps1', '*.cmd', '*.md', '*.json', '*.py', '*.yml', '*.cs', '*.csproj', '*.html', 'dad', 'LICENSE', 'VERSION', '.gitignore', '.gitattributes'))
  $scanned = 0; $offenders = @(); $marked = @()
  foreach ($f in $files) {
    $rel = $f.FullName.Substring($kit.Length + 1)
    if ($historyFiles -contains $rel) { continue }
    if (@($historyDirs | Where-Object { $rel.StartsWith($_, [StringComparison]::OrdinalIgnoreCase) }).Count) { continue }
    $scanned++
    $n = 0
    foreach ($line in [System.IO.File]::ReadAllLines($f.FullName)) {
      $n++
      if ($line.Replace($stamp, '').IndexOf($oldName, [StringComparison]::OrdinalIgnoreCase) -lt 0) { continue }
      if ($line.Contains($mark)) { $marked += [pscustomobject]@{ Rel = $rel; N = $n; Line = $line }; continue }
      $offenders += "${rel}:$n  $($line.Trim())"
    }
  }
  Assert ($scanned -ge 80) "the sweep read only $scanned file(s) - it is not looking at the kit"
  Assert ($offenders.Count -eq 0) "$($offenders.Count) line(s) outside history still say the previous product name ($oldName) and are not marked '$mark':`n$($offenders -join "`n")"
  foreach ($a in $allowed) {
    $hit = @($marked | Where-Object { $_.Rel -eq $a.f -and $_.Line.Contains($a.has) })
    Assert ($hit.Count -eq 1) "expected exactly one line marked '$mark' in $($a.f) containing '$($a.has)' ($($a.why)); found $($hit.Count)"
  }
  $unlisted = @($marked | Where-Object { $ml = $_; @($allowed | Where-Object { $ml.Rel -eq $_.f -and $ml.Line.Contains($_.has) }).Count -eq 0 } | ForEach-Object { "$($_.Rel):$($_.N)  $($_.Line.Trim())" })
  Assert ($unlisted.Count -eq 0) "$($unlisted.Count) line(s) name the previous product name under a '$mark' marker but are not on this case's list of allowed lines:`n$($unlisted -join "`n")"
}

# ---------------------------------------------------------------- summary
Write-Host ""
Write-Host "== $script:pass passed, $script:fail failed, $script:skip skipped ==" -ForegroundColor $(if ($script:fail) { "Red" } else { "Green" })
if ($script:fail) {
  Write-Host ""
  foreach ($f in $script:failures) { Write-Host "  - $f" -ForegroundColor Red }
  exit 1
}
exit 0
