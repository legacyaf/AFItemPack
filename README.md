# AF Item Pack

Original Allied Forces items for DayZ. Workshop item 3842419907. No other mods are needed.

| Item | Class | Folder |
|---|---|---|
| Jerrycan Hauler (backpack, 90 slots, jerrycan/shovel/long gun mounts) | `AF_JerrycanHauler` | `AFItemPack/JerrycanHauler` |
| Field Cape (belt slot) | `AF_Cape` | `AFItemPack/Cape` |
| Field Vest Pack (backpack slot, 60 slots) | `AF_VestPack` | `AFItemPack/VestPack` |
| AF Command Post (building, **not released**) | `Land_AF_CommandPost` | `AFItemPack/Structures/CommandPost` |

Each item folder has its own README.

## Building and releasing

- `tools\build.ps1` rebuilds the models in Blender and packs and signs `@AFItemPack`. `-PackOnly` skips the models.
- The Command Post is left out of every build. `-IncludeCommandPost` packs it for offline tests only, and the build stops if it ever lands in a normal build.
- `tools\release.ps1` runs before every Workshop upload. It checks you are on a clean `main` that matches GitHub, that `CfgMods` version (JerrycanHauler `config.cpp`) equals `server\mod.cpp`, and that `workshop\changenotes_<version>.txt` exists. Then it builds, checks the signature, and asks for the offline test.
- `server\` holds what ships in `@AFItemPack`: `mod.cpp`, and the loot entries and README for `ServerFiles`.
- The private signing key lives in `keys\` and is never committed.

## Testing

`testmission\` has offline missions (`run_test.bat`, `capture_tour.ps1`). Everything has been tested offline only, with standing characters.
