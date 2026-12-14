# One-click BAT patchers (no Python required)

Windows-only alternatives to `tr2013_doublefree_patch.py` and `tr2013_load_patch.py`.
Same byte patches, same target build, no Python installation and no command line.

| File | Applies |
| --- | --- |
| `TR2013_Stability_Fixes.bat` | double-free freeze fix + crash-on-quit fix |
| `TR2013_Load_Patch.bat` | experimental load-speed / timer patch |
| `TR2013_Patch_All.bat` | stability fixes + experimental load-speed / timer patch (opt-in) |

All three launchers call the shared `TR2013_Patch.ps1` and pass a fixed patch-set
name. Keep the four files together.

## Usage

Close the game, double-click a launcher. It asks for the operation, shows the
resolved `TombRaider.exe`, and waits for confirmation before writing.

The script looks for the game next to itself, then via the Steam registry and
`libraryfolders.vdf`. If you pass an explicit path that cannot be resolved, it
stops with an error instead of searching for another copy.

Scripted use requires an explicit operation and path:

    powershell -File TR2013_Patch.ps1 -Set stability -Operation apply -Path "...\TombRaider.exe"
    powershell -File TR2013_Patch.ps1 -Set all -Operation apply -Path "...\TombRaider.exe" -IncludeLoad

`-Operation` is `apply`, `revert` or `status`. `revert` removes only the selected
patch set, not the whole file.

## Safety

- The exe is validated by normalizing every known patch site to its original
  bytes and comparing the SHA-256 against the supported stock build. Legitimate
  combinations of the published patches are accepted; anything else is refused.
- Linked sites (site + code cave, timer entry + caves) are validated as a unit;
  an inconsistent group is refused.
- For writes, all three launchers share an exclusive lock in the game
  directory. The exe is checked again under the lock before any staging or
  backup. The empty `TombRaider.exe.tr2013.lock` may remain; do not delete it
  while a patcher is running.
- Each replacement uses a unique staging file and a verified recovery copy
  beside the exe. The staged file is checked before replacement, and the new exe
  and the copy created by the replacement are both checked afterward. There is no
  fallback to direct overwrite.
- On failure, the patcher returns a nonzero code and retains the recovery copy
  for that attempt if one was made. Only a copy whose hash checks out is
  recommended for recovery. Automatic recovery only fills a missing exe;
  it does not overwrite a file of uncertain origin.
- No automatic elevation. A write requires permission to modify the game
  directory.

## Notes

- Before an apply that writes, `TombRaider.exe.orig` is created from the
  normalized stock image and checked against the stock SHA-256. An existing
  unverified or non-stock `.orig` is not overwritten. Preserve it under a
  different name before retrying.
- Only the Steam GOTY / Survival Edition 32-bit build `v1.1 build 0.0_32` is accepted.
- Steam "Verify integrity of game files" restores the original exe; run the
  patcher again afterwards.
- The load patch is experimental and untested in game; `Sleep(0)` keeps one core
  at 100% during load screens, so it is opt-in everywhere.

## Implementation

The byte tables were generated from `tr2013_doublefree_patch.py` and
`tr2013_load_patch.py` and are unchanged: same offsets, same original and
replacement bytes, same code caves. Applying them produces a byte-identical
executable. Requires Windows PowerShell 5.1 or later.

Original author: Borok93 — https://github.com/Borok93/tr2013-doublefree-fix