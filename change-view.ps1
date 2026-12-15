# change-view.ps1 - print a change proposal read-only (S84, R51).
#
#   dad change-view <name>        prints docs\changes\<name>\proposal.md
#
# It only READS: it writes nothing, stages nothing, prompts for nothing and never applies. A bad name or a
# missing proposal exits 1 with ONE line and no design text. (Applying is change-apply's job, the owner's.)

[CmdletBinding()]
param(
  [Parameter(Position = 0)][string]$Name,
  [string]$ProjectDir = "."
)
. (Join-Path $PSScriptRoot "change-lib.ps1")
$ErrorActionPreference = "Stop"

if (-not (Test-ChangeName $Name)) {
  Write-Host "change-view: '$Name' is not a change name: lowercase kebab-case (a-z, 0-9, single hyphens)"
  exit 1
}

$rel = "docs\changes\$Name\proposal.md"
$proposal = $null
if (Test-Path -LiteralPath $ProjectDir -PathType Container) {
  $proj = (Resolve-Path -LiteralPath $ProjectDir).Path
  $proposal = Join-Path $proj $rel
}
if (-not $proposal -or -not (Test-Path -LiteralPath $proposal -PathType Leaf)) {
  Write-Host "change-view: no proposal: $rel"
  exit 1
}

Write-Host "== proposal $rel =="
foreach ($line in ([System.IO.File]::ReadAllText($proposal) -split "`r?`n")) { Write-Host $line }
exit 0
