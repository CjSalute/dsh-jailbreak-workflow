# audit/verify.ps1 - verify upstream submodule worktree against audit/manifest.sha256
# usage: pwsh -NoProfile -File audit\verify.ps1
$ErrorActionPreference = 'Stop'
$root   = Split-Path -Parent $PSScriptRoot
$sub    = Join-Path $root 'upstream\dsh-jailbreak-workflow'
$man    = Join-Path $PSScriptRoot 'manifest.sha256'
$expect = '9422f8756f17ae892f93f5d8329a129ee864ec4b'

if (-not (Test-Path $sub)) { Write-Host "FAIL: submodule missing. run: git submodule update --init --recursive"; exit 1 }

$head = (git -C $sub rev-parse HEAD).Trim()
if ($head -ne $expect) { Write-Host "FAIL: pinned commit drift. expected $expect got $head"; exit 1 }
Write-Host "OK  pin: $head"

$bad = 0; $miss = 0; $ok = 0
$seen = New-Object System.Collections.Generic.HashSet[string]
foreach ($line in [System.IO.File]::ReadAllLines($man, [System.Text.Encoding]::UTF8)) {
  if ($line -notmatch '^([0-9a-f]{64})  (.+)$') { continue }
  $want = $Matches[1]; $rel = $Matches[2]
  [void]$seen.Add($rel.Replace('/', '\'))
  $p = Join-Path $sub $rel
  if (-not (Test-Path -LiteralPath $p)) { Write-Host "MISSING  $rel"; $miss++; continue }
  $got = (Get-FileHash -Algorithm SHA256 -LiteralPath $p).Hash.ToLower()
  if ($got -ne $want) { Write-Host "MISMATCH $rel`n  want $want`n  got  $got"; $bad++ } else { $ok++ }
}

$extra = 0
Get-ChildItem -Recurse -File -LiteralPath $sub | Where-Object { $_.FullName -notmatch '\\\.git(\\|$)' } | ForEach-Object {
  $r = $_.FullName.Substring($sub.Length + 1)
  if (-not $seen.Contains($r)) { Write-Host "EXTRA    $($r.Replace('\','/'))"; $script:extra++ }
}

Write-Host ""
Write-Host ("summary: ok={0} mismatch={1} missing={2} extra={3}" -f $ok, $bad, $miss, $extra)
if ($bad -or $miss) { exit 1 } else { exit 0 }