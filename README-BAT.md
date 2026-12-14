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
- The replacement is written to a staging file beside the exe and hash-verified
  before the original is touched. A verified recovery copy is kept during the
  swap; on any failure the tool exits nonzero and reports the recovery copy.
- A named mutex serializes the three launchers for the same target.
- No automatic elevation: if the file cannot be written, run the launcher as
  administrator yourself.

## Notes

- A pristine backup is written to `TombRaider.exe.orig` before the first change.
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