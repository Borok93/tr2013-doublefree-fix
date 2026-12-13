@echo off
setlocal EnableExtensions
title Tomb Raider 2013 - Stability Fixes + Load Patch
set "TR_BAT=%~f0"
set "TR_ARGS=%*"
set "TR_PS1=%TEMP%\tr2013_patch_%RANDOM%%RANDOM%.ps1"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$t=[IO.File]::ReadAllText($env:TR_BAT); $i=$t.LastIndexOf('#PSBEGIN'); if($i -lt 0){Write-Host 'Marker not found.' -ForegroundColor Red; exit 1}; [IO.File]::WriteAllText($env:TR_PS1,$t.Substring($i+8))"
if not exist "%TR_PS1%" (
  echo Failed to prepare the patch script.
  echo.
  pause
  exit /b 1
)
powershell -NoProfile -ExecutionPolicy Bypass -File "%TR_PS1%"
set "RC=%ERRORLEVEL%"
del "%TR_PS1%" >nul 2>&1
echo.
pause
exit /b %RC%

#PSBEGIN

$ErrorActionPreference = 'Stop'

# Tomb Raider (2013) binary patcher - one click, no Python needed.
# Byte tables generated from tr2013_doublefree_patch.py / tr2013_load_patch.py
# Source: https://github.com/Borok93/tr2013-doublefree-fix  (MIT License, (c) Borok93)
# Target build: Steam GOTY / Survival Edition, 32-bit, v1.1 build 0.0_32

$DO_FIX  = $true
$DO_LOAD = $true
$NOTE    = 'Load patch is experimental: one CPU core stays at 100% during load screens.'

# name | file offset (hex) | original bytes | patched bytes
$FIX_TABLE = @'
double-free-site|2E6824|8945F83B117549|E9D7433F009090
double-free-cave|6DAC00|CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC|8945F8F64204010F84C5BDC0FF3B110F855FBCC0FFE911BCC0FF
quit-crash-site|3328CC|E8437C5F00|E84B833A00
quit-crash-cave|6DAC1C|CCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCCC|6A006AFFE84BBA250083C408E9E7F82400
'@

$LOAD_TABLE = @'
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
    $s = $line.Trim()
    if ($s.Length -eq 0) { continue }
    $p = $s.Split('|')
    [void]$list.Add([pscustomobject]@{ Name=$p[0]; Off=[Convert]::ToInt32($p[1],16); Orig=$p[2]; New=$p[3] })
  }
  return ,$list.ToArray()
}

function CurHex([byte[]]$d, [int]$o, [int]$n) {
  $sb = New-Object System.Text.StringBuilder
  for ($i=0; $i -lt $n; $i++) { [void]$sb.Append($d[$o+$i].ToString('X2')) }
  return $sb.ToString()
}

function GroupState([byte[]]$d, $sites) {
  if ($sites.Count -eq 0) { return 'n/a' }
  $o=0; $p=0; $u=0
  foreach ($s in $sites) {
    $cur = CurHex $d $s.Off ([int]($s.Orig.Length/2))
    if ($cur -eq $s.Orig) { $o++ } elseif ($cur -eq $s.New) { $p++ } else { $u++ }
  }
  if ($u -gt 0) { return 'unknown' }
  if ($o -gt 0 -and $p -gt 0) { return 'partial' }
  if ($p -gt 0) { return 'patched' }
  return 'original'
}

function Write-Sites([byte[]]$d, $sites, [bool]$toNew) {
  foreach ($s in $sites) {
    if ($toNew) { $h = $s.New } else { $h = $s.Orig }
    $n = [int]($h.Length/2)
    for ($i=0; $i -lt $n; $i++) { $d[$s.Off+$i] = [Convert]::ToByte($h.Substring($i*2,2),16) }
  }
}

function Resolve-Exe([string]$hint) {
  if ($hint) {
    if (Test-Path -LiteralPath $hint -PathType Container) { $hint = Join-Path $hint 'TombRaider.exe' }
    if (Test-Path -LiteralPath $hint -PathType Leaf) { return (Resolve-Path -LiteralPath $hint).Path }
    Write-Host "Path not found: $hint" -ForegroundColor Yellow
  }
  $here = [IO.Path]::GetDirectoryName($env:TR_BAT)
  $c = Join-Path $here 'TombRaider.exe'
  if (Test-Path -LiteralPath $c -PathType Leaf) { return $c }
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
  Write-Host ''
  Write-Host 'TombRaider.exe was not found automatically.' -ForegroundColor Yellow
  Write-Host 'Paste the full path to TombRaider.exe or to the game folder, then press Enter.'
  Write-Host 'Tip: in Vortex use Open -> Open Game Folder and copy the address bar path.'
  $ans = (Read-Host 'Path').Trim('"')
  if ($ans) {
    if (Test-Path -LiteralPath $ans -PathType Container) { $ans = Join-Path $ans 'TombRaider.exe' }
    if (Test-Path -LiteralPath $ans -PathType Leaf) { return (Resolve-Path -LiteralPath $ans).Path }
  }
  return $null
}

$mode = 'apply'; $target = $null
if ($env:TR_ARGS) {
  foreach ($m in [regex]::Matches($env:TR_ARGS, '"([^"]+)"|(\S+)')) {
    $v = $m.Value.Trim('"')
    if ($v -match '^(apply|status|revert)$') { $mode = $v.ToLower() } elseif ($v) { $target = $v }
  }
}

$groups = New-Object System.Collections.ArrayList
if ($DO_FIX)  { [void]$groups.Add([pscustomobject]@{ Name='stability fixes'; Sites=(Parse-Table $FIX_TABLE) }) }
if ($DO_LOAD) { [void]$groups.Add([pscustomobject]@{ Name='load patch     '; Sites=(Parse-Table $LOAD_TABLE) }) }

Write-Host ''
Write-Host "  Tomb Raider 2013 - Stability Fixes + Load Patch" -ForegroundColor Cyan
Write-Host '  Steam GOTY / Survival Edition, 32-bit, v1.1 build 0.0_32' -ForegroundColor DarkGray
Write-Host '  Based on github.com/Borok93/tr2013-doublefree-fix (MIT)' -ForegroundColor DarkGray
if ($NOTE) { Write-Host "  $NOTE" -ForegroundColor Yellow }
Write-Host ''

$exe = Resolve-Exe $target
if (-not $exe) { Write-Host 'No executable selected. Nothing was changed.' -ForegroundColor Red; exit 1 }
if (([IO.Path]::GetFileName($exe)) -ne 'TombRaider.exe') { Write-Host "Not TombRaider.exe: $exe" -ForegroundColor Red; exit 1 }
Write-Host "Target: $exe"
if (Get-Process -Name 'TombRaider' -ErrorAction SilentlyContinue) {
  Write-Host 'The game is running. Close it first.' -ForegroundColor Red; exit 1
}

$data = [IO.File]::ReadAllBytes($exe)
$bad = $false
foreach ($g in $groups) {
  $st = GroupState $data $g.Sites
  Write-Host ("  {0} : {1}" -f $g.Name, $st)
  if ($st -eq 'unknown') { $bad = $true }
}
if ($bad) {
  Write-Host ''
  Write-Host 'Unsupported exe build. Only the Steam 32-bit build v1.1 build 0.0_32' -ForegroundColor Red
  Write-Host 'is supported. Nothing was changed.' -ForegroundColor Red
  exit 1
}
if ($mode -eq 'status') { exit 0 }

$toNew = ($mode -eq 'apply')
$out = [byte[]]$data.Clone()
$changed = $false
foreach ($g in $groups) {
  $st = GroupState $data $g.Sites
  if ($toNew) { if ($st -ne 'patched') { Write-Sites $out $g.Sites $true; $changed = $true } }
  else        { if ($st -ne 'original') { Write-Sites $out $g.Sites $false; $changed = $true } }
}
if (-not $changed) {
  Write-Host ''
  if ($toNew) { Write-Host 'Already patched. Nothing to do.' -ForegroundColor Green }
  else { Write-Host 'Already original. Nothing to do.' -ForegroundColor Green }
  exit 0
}
if ($toNew -and -not (Test-Path -LiteralPath "$exe.orig")) {
  Copy-Item -LiteralPath $exe -Destination "$exe.orig" -Force
}
try { [IO.File]::WriteAllBytes($exe, $out) }
catch {
  Write-Host ''
  Write-Host 'Access denied. Restarting with administrator rights...' -ForegroundColor Yellow
  Start-Process -FilePath $env:TR_BAT -ArgumentList ('"{0}" {1}' -f $exe, $mode) -Verb RunAs
  exit 0
}
$check = [IO.File]::ReadAllBytes($exe)
Write-Host ''
foreach ($g in $groups) { Write-Host ("  {0} : {1}" -f $g.Name, (GroupState $check $g.Sites)) -ForegroundColor Green }
Write-Host ''
if ($toNew) {
  Write-Host 'Done. Backup: TombRaider.exe.orig' -ForegroundColor Green
  Write-Host 'To undo: run this file with the "revert" argument, or verify game files in Steam.'
} else {
  Write-Host 'Reverted. The patches of this file were removed.' -ForegroundColor Green
}
exit 0