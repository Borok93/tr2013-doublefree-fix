# One-click BAT patchers (no Python required)

Windows-only alternatives to `tr2013_doublefree_patch.py` and `tr2013_load_patch.py`.
Same byte patches, same target build, no Python installation and no command line.

| File | Applies |
| --- | --- |
| `TR2013_Stability_Fixes.bat` | double-free freeze fix + crash-on-quit fix |
| `TR2013_Load_Patch.bat` | experimental load-speed / timer patch |
| `TR2013_Patch_All.bat` | both of the above |

## Usage

Close the game, double-click the file. That is all.

The script looks for `TombRaider.exe` next to itself, then in the Steam install
folder taken from the registry and `libraryfolders.vdf`. If it cannot find the
game, it asks for the path. You can also drag `TombRaider.exe` onto the .bat file.

Arguments:

- `status` — report the state of each patch, change nothing
- `revert` — undo the patches applied by this file

`revert` is per-file: `TR2013_Load_Patch.bat revert` removes the load patch and
keeps the stability fixes, and the other way round.

## Notes

- A backup is written to `TombRaider.exe.orig` before the first change.
- Only the Steam GOTY / Survival Edition 32-bit build `v1.1 build 0.0_32` is
  accepted. Every byte is verified before writing; unknown builds are refused.
- If the file cannot be written, the script restarts itself elevated.
- Steam "Verify integrity of game files" restores the original exe. Run the
  patcher again afterwards.
- The load patch is experimental and untested in game; `Sleep(0)` keeps one core
  at 100% during load screens.

## Implementation

Each .bat carries its PowerShell part after a `#PSBEGIN` marker, extracts it to a
temporary .ps1 and runs it with `-File`. Requires Windows PowerShell 5.1 or later,
which ships with Windows 10/11.

The byte tables were generated from `tr2013_doublefree_patch.py` and
`tr2013_load_patch.py` and are unchanged: same offsets, same original and
replacement bytes, same code caves. Applying them produces a byte-identical
executable.

Original author: Borok93 — https://github.com/Borok93/tr2013-doublefree-fix