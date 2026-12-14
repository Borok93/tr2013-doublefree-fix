<#
Tomb Raider (2013) binary patcher - shared engine for the three BAT launchers.
Byte tables generated from tr2013_doublefree_patch.py / tr2013_load_patch.py.
Source: https://github.com/Borok93/tr2013-doublefree-fix  (MIT License, (c) Borok93)
Target: Steam GOTY / Survival Edition, 32-bit, v1.1 build 0.0_32.

Usage:
  Double-click a BAT launcher (interactive).
  Scripted: powershell -File TR2013_Patch.ps1 -Set stability -Operation apply -Path "...\TombRaider.exe"
            add -IncludeLoad to apply the experimental load patch with -Set all.
#>
[CmdletBinding()]
param(
  [ValidateSet('stability','load','all')][string]$Set = 'stability',
  [ValidateSet('apply','revert','status')][string]$Operation,
  [string]$Path,
  [switch]$IncludeLoad
)

$ErrorActionPreference = 'Stop'
$StockSha256 = 'F36B8DD2BD74D48C14BF910AD9BD4AC9F4024433523FFC7E46D5C85C3DD618F5'

# name | file offset (hex) | original bytes | patched bytes
$FixTable = @'
double-free-site|2E6824|8945F83B117549|E9D7433F009090
double-free-cave|6DAC00|CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC|8945F8F64204010F84C5BDC0FF3B110F855FBCC0FFE911BCC0FF
quit-crash-site|3328CC|E8437C5F00|E84B833A00
quit-crash-cave|6DAC1C|CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC|6A006AFFE84BBA250083C408E9E7F82400
'@
$LoadTable = @'
sleep1-344df8|3441F8|6A01FFD6|6A00FFD6
sleep1-344e3e|34423E|6A01FFD6|6A00FFD6
sleep1-344e5a|34425A|6A01FFD6|6A00FFD6
sleep1-3450a3|3444A3|6A01C605|6A00C605
sleep1-3450f3|3444F3|6A01C605|6A00C605
sleep1-345169|344569|6A01FFD6|6A00FFD6
sleep1-345191|344591|6A01FFD6|6A00FFD6
sleep5-31977d|318B7D|6A05FFD3|6A00FFD3
sleep5-324b85|323F85|6A05FFD3|6A00FFD3
sleep5-332dc7|3321C7|6A05FFD6|6A00FFD6
readcap-cmp|138F59|81F900000800|81F900001000
readcap-mov|138F61|B900000800|B900001000
sleep1-340946|33FD46|6A01FFD6|6A00FFD6
sleep1-3456c7|344AC7|6A01FFD6|6A00FFD6
sleep1-3478fe|346CFE|6A01FF15|6A00FF15
sleep1-3479f7|346DF7|6A01FFD6|6A00FFD6
sleep1-347a60|346E60|6A01FFD6|6A00FFD6
spin-2045c3|2039C3|8B0785C174FA|F390850F74FA
spin-2b50c0|2B44C0|B90100000033C0F00FB10B85C075F1|B801000000870385C07404F390EBF1
spin-2b8a57|2B7E57|B90100000033C0F00FB10F85C075F1|B801000000870785C07404F390EBF1
spin-da2c0|D96C0|8B0185C075FAC3CCCCCCCC|8B0185C07404F390EBF6C3
timer-entry|91162B|E850180000|E8A4CDDCFF
timer-cave-a|6DE3D4|CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC|538B5C24048D83F0840F0050FF93DC310400E9AADF090074696D65426567696E506572696F6400
timer-cave-b|77C395|CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC|8D8BBBCDDCFF5150FF93F831040085C074046A01FFD05BE9CF6A1900
'@

function Parse-Table([string]$t) {
  $list = New-Object System.Collections.ArrayList
  foreach ($line in $t.Split("`n")) {
    $s = $line.Trim(); if ($s.Length -eq 0) { continue }
    $p = $s.Split('|')
    [void]$list.Add([pscustomobject]@{ Name=$p[0]; Off=[Convert]::ToInt32($p[1],16); Orig=$p[2]; New=$p[3] })
  }
  return ,$list.ToArray()
}
$FixSites  = Parse-Table $FixTable
$LoadSites = Parse-Table $LoadTable

# Linked sites validated as a unit: site+cave for the fixes, entry+caveA+caveB for the timer.
$FixUnits = @(
  [pscustomobject]@{ Name='double-free'; Sites=@($FixSites[0], $FixSites[1]) }
  [pscustomobject]@{ Name='quit-crash';  Sites=@($FixSites[2], $FixSites[3]) }
)
$LoadUnits = @()
foreach ($s in $LoadSites) {
  if ($s.Name -like 'timer-*') { continue }
  $LoadUnits += [pscustomobject]@{ Name=$s.Name; Sites=@($s) }
}
$LoadUnits += [pscustomobject]@{ Name='timer'; Sites=@(($LoadSites | Where-Object { $_.Name -like 'timer-*' })) }

function CurHex([byte[]]$d, [int]$o, [int]$n) {
  $sb = New-Object System.Text.StringBuilder
  for ($i=0; $i -lt $n; $i++) { [void]$sb.Append($d[$o+$i].ToString('X2')) }
  return $sb.ToString()
}
function UnitState([byte[]]$d, $u) {
  $o=0; $p=0
  foreach ($s in $u.Sites) {
    $cur = CurHex $d $s.Off ([int]($s.Orig.Length/2))
    if ($cur -eq $s.Orig) { $o++ } elseif ($cur -eq $s.New) { $p++ } else { return 'foreign' }
  }
  if ($o -eq $u.Sites.Count) { return 'original' }
  if ($p -eq $u.Sites.Count) { return 'patched' }
  return 'mixed'
}
function Sha256([byte[]]$d) {
  $sha = [System.Security.Cryptography.SHA256]::Create()
  try { return ([BitConverter]::ToString($sha.ComputeHash($d))).Replace('-','').ToUpper() } finally { $sha.Dispose() }
}
function Get-StockImage([byte[]]$d) {
  $copy = [byte[]]$d.Clone()
  foreach ($s in ($FixSites + $LoadSites)) {
    $n = [int]($s.Orig.Length/2)
    for ($i=0; $i -lt $n; $i++) { $copy[$s.Off+$i] = [Convert]::ToByte($s.Orig.Substring($i*2,2),16) }
  }
  return ,$copy
}
function Write-Units([byte[]]$d, $units, [bool]$toNew) {
  foreach ($u in $units) {
    $st = UnitState $d $u
    if ($toNew -and $st -eq 'patched') { continue }
    if (-not $toNew -and $st -eq 'original') { continue }
    foreach ($s in $u.Sites) {
      if ($toNew) { $h = $s.New } else { $h = $s.Orig }
      $n = [int]($h.Length/2)
      for ($i=0; $i -lt $n; $i++) { $d[$s.Off+$i] = [Convert]::ToByte($h.Substring($i*2,2),16) }
    }
  }
}
function Find-Exe {
  $steam = $null
  try { $steam = (Get-ItemProperty 'HKCU:\Software\Valve\Steam' -Name SteamPath).SteamPath } catch {}
  if (-not $steam) { try { $steam = (Get-ItemProperty 'HKLM:\SOFTWARE\WOW6432Node\Valve\Steam' -Name InstallPath).InstallPath } catch {} }
  if ($steam) {
    $steam = $steam.Replace('/','\')
    $libs = New-Object System.Collections.ArrayList
    [void]$libs.Add($steam)
    $vdf = Join-Path $steam 'steamapps\libraryfolders.vdf'
    if (Test-Path -LiteralPath $vdf) {
      $txt = Get-Content -LiteralPath $vdf -Raw
      foreach ($m in [regex]::Matches($txt, '"path"\s*"([^"]+)"')) { [void]$libs.Add($m.Groups[1].Value.Replace('\\','\')) }
    }
    foreach ($l in $libs) {
      $c = Join-Path $l 'steamapps\common\Tomb Raider\TombRaider.exe'
      if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
    }
  }
  return $null
}
function Resolve-Target([string]$hint, [bool]$interactive) {
  if ($hint) {
    $h = $hint.Trim('"')
    if (Test-Path -LiteralPath $h -PathType Container) { $h = Join-Path $h 'TombRaider.exe' }
    if (Test-Path -LiteralPath $h -PathType Leaf) { return (Resolve-Path -LiteralPath $h).Path }
    throw "Target not found: $hint. Stopping without searching for another copy."
  }
  if (-not $interactive) { throw 'Scripted use requires an explicit -Path.' }
  $found = Find-Exe
  if ($found) { return $found }
  Write-Host 'TombRaider.exe was not found automatically.' -ForegroundColor Yellow
  Write-Host 'Paste the full path to TombRaider.exe or to the game folder.'
  $ans = (Read-Host 'Path').Trim('"')
  if ($ans) {
    if (Test-Path -LiteralPath $ans -PathType Container) { $ans = Join-Path $ans 'TombRaider.exe' }
    if (Test-Path -LiteralPath $ans -PathType Leaf) { return (Resolve-Path -LiteralPath $ans).Path }
  }
  throw 'No valid target provided.'
}

$interactive = -not $Operation
if (-not $interactive -and -not $Path) { Write-Host 'Scripted use requires -Path.' -ForegroundColor Red; exit 2 }
if ($Operation -and -not $interactive) { $op = $Operation } else { $op = $null }

Write-Host ''
Write-Host '  Tomb Raider (2013) patcher' -ForegroundColor Cyan
Write-Host ("  Patch set: {0}" -f $Set) -ForegroundColor DarkGray
Write-Host '  Steam GOTY / Survival Edition, 32-bit, v1.1 build 0.0_32' -ForegroundColor DarkGray
Write-Host '  Based on github.com/Borok93/tr2013-doublefree-fix (MIT)' -ForegroundColor DarkGray
Write-Host ''

try { $exe = Resolve-Target $Path $interactive } catch { Write-Host $_.Exception.Message -ForegroundColor Red; exit 2 }
if (([IO.Path]::GetFileName($exe)) -ne 'TombRaider.exe') { Write-Host "Not TombRaider.exe: $exe" -ForegroundColor Red; exit 2 }
Write-Host "Target: $exe"
if (Get-Process -Name 'TombRaider' -ErrorAction SilentlyContinue) { Write-Host 'The game is running. Close it first.' -ForegroundColor Red; exit 1 }

if ($interactive) {
  Write-Host ''
  Write-Host 'Operation: [1] apply  [2] revert  [3] status'
  $choice = Read-Host 'Choose 1/2/3'
  switch ($choice) { '1' { $op='apply' } '2' { $op='revert' } '3' { $op='status' } default { Write-Host 'Cancelled.'; exit 0 } }
}

$data = [IO.File]::ReadAllBytes($exe)
$bad = $false
Write-Host ''
Write-Host '  Stability fixes:'
foreach ($u in $FixUnits) { $st = UnitState $data $u; Write-Host ("    {0,-12}: {1}" -f $u.Name, $st); if ($st -eq 'mixed' -or $st -eq 'foreign') { $bad = $true } }
Write-Host '  Load patch:'
foreach ($u in $LoadUnits) { $st = UnitState $data $u; if ($st -eq 'mixed' -or $st -eq 'foreign') { Write-Host ("    {0,-14}: {1}" -f $u.Name, $st) -ForegroundColor Red; $bad = $true } }
$loadPatched = @($LoadUnits | Where-Object { (UnitState $data $_) -eq 'patched' }).Count
$loadTotal = $LoadUnits.Count
if ($loadPatched -eq $loadTotal) { Write-Host '    all sites     : patched' } elseif ($loadPatched -eq 0) { Write-Host '    all sites     : original' } else { Write-Host ("    {0}/{1} sites patched" -f $loadPatched, $loadTotal) }
if ($bad) { Write-Host ''; Write-Host 'Inconsistent or foreign patch state. Refusing to touch the exe.' -ForegroundColor Red; exit 1 }
$stock = Get-StockImage $data
if ((Sha256 $stock) -ne $StockSha256) { Write-Host ''; Write-Host 'This exe is not the supported stock build (SHA-256 mismatch after normalization).' -ForegroundColor Red; Write-Host 'Refusing to patch. Nothing was changed.' -ForegroundColor Red; exit 1 }
Write-Host '  Build check   : OK (supported stock build)' -ForegroundColor Green
if ($op -eq 'status') { exit 0 }

$units = @()
if ($Set -eq 'stability') { $units = $FixUnits }
elseif ($Set -eq 'load') { $units = $LoadUnits }
else {
  $units = $FixUnits
  $wantLoad = $false
  if ($op -eq 'apply') {
    if ($interactive) { $a = Read-Host 'Also apply the EXPERIMENTAL load/timer patch? One CPU core stays at 100% during loads. [y/N]'; $wantLoad = ($a -eq 'y' -or $a -eq 'Y') }
    else { $wantLoad = [bool]$IncludeLoad }
    if ($wantLoad) { $units = $FixUnits + $LoadUnits } else { Write-Host 'Load patch skipped (opt-in not confirmed). Applying stability fixes only.' -ForegroundColor Yellow }
  } else { $units = $FixUnits + $LoadUnits }
}

$toNew = ($op -eq 'apply')
$out = [byte[]]$data.Clone()
Write-Units $out $units $toNew
if ((Sha256 $out) -eq (Sha256 $data)) { Write-Host ''; Write-Host 'Already in the requested state. Nothing to do.' -ForegroundColor Green; exit 0 }

if ($interactive) {
  Write-Host ''
  Write-Host ("About to {0} the selected patches on:" -f $op)
  Write-Host "  $exe"
  $c = Read-Host 'Proceed? [y/N]'
  if ($c -ne 'y' -and $c -ne 'Y') { Write-Host 'Cancelled. Nothing was changed.'; exit 0 }
}


function Write-VerifiedNewFile([string]$name, [byte[]]$bytes, [string]$expectedHash) {
  # CreateNew never overwrites files left by another run.
  $stream = [IO.File]::Open($name, [IO.FileMode]::CreateNew, [IO.FileAccess]::Write, [IO.FileShare]::None)
  try {
    try {
      $stream.Write($bytes, 0, $bytes.Length)
      $stream.Flush($true)
    } finally { $stream.Dispose() }
    if ((Sha256 ([IO.File]::ReadAllBytes($name))) -ne $expectedHash) {
      throw "File failed verification: $name"
    }
  } catch {
    try { [IO.File]::Delete($name) } catch {}
    throw
  }
}

function Remove-WorkFile([string]$name) {
  if ($name) {
    try { [IO.File]::Delete($name) }
    catch { Write-Warning "Could not remove work file: $name" }
  }
}

$lock = $null
$stage = $null
$origStage = $null
$restoreStage = $null
$recovery = $null
$swapBackup = $null
$replaceAttempted = $false
$beforeHash = Sha256 $data
$expected = Sha256 $out
$id = [guid]::NewGuid().ToString('N')
$orig = $exe + '.orig'
try {
  # Keep the empty lock file after closing the handle. Removing the pathname
  # would allow a second lock file to be created while another handle is open.
  try {
    $lock = [IO.File]::Open(($exe + '.tr2013.lock'), [IO.FileMode]::OpenOrCreate,
                            [IO.FileAccess]::ReadWrite, [IO.FileShare]::None)
  } catch {
    throw "Cannot lock the target. Close other patchers and check folder permissions. $($_.Exception.Message)"
  }
  # The EXE may have changed while the confirmation prompt was open.
  if ((Sha256 ([IO.File]::ReadAllBytes($exe))) -ne $beforeHash) {
    throw 'The exe changed after selection. Nothing was written; run the patcher again.'
  }

  if ($toNew) {
    if ([IO.File]::Exists($orig)) {
      if ((Sha256 ([IO.File]::ReadAllBytes($orig))) -ne $StockSha256) {
        throw "Existing backup is not the supported stock exe: $orig. Preserve it under a different name before retrying."
      }
    } else {
      $candidate = $exe + ".tr2013-$id.stock"
      Write-VerifiedNewFile $candidate $stock $StockSha256
      $origStage = $candidate
      [IO.File]::Move($origStage, $orig)
      $origStage = $null
    }
  }

  $candidate = $exe + ".tr2013-$id.new"
  Write-VerifiedNewFile $candidate $out $expected
  $stage = $candidate
  $candidate = $exe + ".tr2013-$id.recovery"
  Write-VerifiedNewFile $candidate $data $beforeHash
  $recovery = $candidate

  if (Get-Process -Name 'TombRaider' -ErrorAction SilentlyContinue) {
    throw 'The game started before replacement. The exe was not changed.'
  }
  if ((Sha256 ([IO.File]::ReadAllBytes($exe))) -ne $beforeHash) {
    throw 'The exe changed during preparation. No replacement was attempted.'
  }

  # The verified snapshot remains separate from File.Replace's backup of the
  # actual destination. A failed replace must not consume our only recovery copy.
  $swapBackup = $exe + ".tr2013-$id.previous"
  if ([IO.File]::Exists($swapBackup)) {
    throw 'The replacement backup name already exists. No replacement was attempted.'
  }
  $replaceAttempted = $true
  [IO.File]::Replace($stage, $exe, $swapBackup)
  $stage = $null
  if ((Sha256 ([IO.File]::ReadAllBytes($swapBackup))) -ne $beforeHash -or
      (Sha256 ([IO.File]::ReadAllBytes($exe))) -ne $expected) {
    throw 'Replacement failed verification.'
  }
  Remove-WorkFile $swapBackup
  Remove-WorkFile $recovery
  Write-Host 'Done. Verified.' -ForegroundColor Green
  if ($toNew) {
    Write-Host "Verified stock backup: $orig"
    Write-Host 'To undo: run the matching launcher with revert, or verify game files in Steam.'
  } else {
    Write-Host 'Reverted: only the selected patch set was removed.'
  }
  exit 0
} catch {
  Write-Host ("FAILED: {0}" -f $_.Exception.Message) -ForegroundColor Red
  if ($recovery) {
    $verified = $false
    try { $verified = (Sha256 ([IO.File]::ReadAllBytes($recovery))) -eq $beforeHash } catch {}
    if (-not $verified) {
      Write-Warning 'The recovery snapshot could not be verified. Do not restore it.'
    } else {
      if ($replaceAttempted -and -not [IO.File]::Exists($exe)) {
        # Restore only to a missing path. Move is no-clobber, so a file
        # created by another process in the meantime is never overwritten.
        try {
          $candidate = $exe + ".tr2013-$id.restore"
          Write-VerifiedNewFile $candidate ([IO.File]::ReadAllBytes($recovery)) $beforeHash
          $restoreStage = $candidate
          [IO.File]::Move($restoreStage, $exe)
          $restoreStage = $null
          if ((Sha256 ([IO.File]::ReadAllBytes($exe))) -ne $beforeHash) {
            throw 'Restored file failed verification.'
          }
          Write-Host 'Restored the previous exe and verified it.' -ForegroundColor Yellow
        } catch {
          Write-Warning "Automatic restore did not complete: $($_.Exception.Message)"
        }
      }
      Write-Warning "Verified copy of the pre-operation exe: $recovery"
      if ($replaceAttempted) {
        Write-Warning 'If the exe still needs repair, inspect it first or verify game files in Steam. The verified snapshot was retained.'
      }
    }
  }
  if ($replaceAttempted -and $swapBackup -and [IO.File]::Exists($swapBackup)) {
    Write-Warning "Additional pre-replacement file retained (not necessarily verified): $swapBackup"
  }
  exit 1
} finally {
  Remove-WorkFile $restoreStage
  Remove-WorkFile $origStage
  Remove-WorkFile $stage
  if ($lock) { $lock.Dispose() }
}