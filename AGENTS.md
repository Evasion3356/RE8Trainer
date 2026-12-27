# AGENTS.md — RE8Trainer

Context file for AI coding agents. Read this before making any changes.

## Project overview

A single-file REFramework Lua script (Lua 5.4) that adds a trainer menu to Resident Evil Village (`re8.exe`, type database version 69). User-facing features are listed in [README.md](README.md).

## Repo layout

```
├── reframework/autorun/re8_trainer.lua   ← the trainer; the path mirrors the game folder
├── tests/run_tests.py, test_trainer.lua  ← mock engine and test cases
├── tools/re8sdk.py                       ← type dump, disassembly and callers, read from re8.exe
├── deploy.py                             ← copies the script into the game folder
├── make_release.py                       ← builds RE8Trainer.zip
└── build/                                ← dumps and caches, ignored by git (game data)
```

The repo is the source of truth. Edit here and run `deploy.py`, not the copy in the game folder.

## Working on it

1. Find types and methods with `python tools/re8sdk.py dump <re8.exe>`, then search `build/sdk.txt`.
2. When names are not enough, read the code: `re8sdk.py dis <re8.exe> app.ItemCore.InstanceWork::makeCustomParameter`, or `calls` for direct callers.
3. Add a test, run `python tests/run_tests.py --sdk build/sdk.txt`.
4. `python deploy.py`, then Reset Scripts in REFramework and check the Status section.

After a game update, dump again and run the tests with `--sdk`. Method names that vanished are listed. Hooks that fail to attach show as MISSING under Status.

## Rules for the script

- **Threads:** UI and hotkeys run on the render thread. They may only change `cfg` or `queue()` work. Anything that calls into the game runs from `UpdateBehavior`, and the UI draws from the `view` snapshot.
- **Post hooks must always return a value.** Returning nothing makes the game see 0.
- Use `thread.get_hook_storage()` to pass data from a pre hook to its post hook.
- Do not skip `Inventory.reduceItem`: callers use its `Result` object. The script sets the amount to 0 instead.
- Keep effects on the player where possible: compare against `player.damage_addr`, check `get_isPlayerEquip`, or hook a player-only class.
- Undo engine state (time scales, move speed) in `on_script_reset`.

## Verified in the game's code

- **Upgrades** (`InstanceWork.makeCustomParameter`): `CustomParameterWorks[i]` pairs with `CustomCostUnits[i]`. Index 0 is power, 1 burst speed (rate of fire), 2 charge speed (reload), 3 magazine size. Level 0 is stock, level N uses unit N-1, so the maximum is the number of units. `ItemCore.makeCustomParameter` applies a change.
- **Recoil and spread:** `PlayerGun*.shoot` reads `RecoilXAngle` / `RecoilYAngle` from the gun's `GunSpec`, and calls the weapon's `shoot`, where `createBullet` reads `Radius` and `setupDiffusion` reads `DiffusionRadius`. They are read as fields, not through getters, so hooking getters does nothing. Specs are shared by all guns of a model, so they are changed only during the call.
- **Player classes:** Ethan uses `PlayerGun`; other characters have `Pl1001`, `Pl2001`, `Pl3000`, `Pl4000` and `Pl6000` variants. All updaters derive from `PlayerUpdaterBase`.

## Not verified yet

Hooks are confirmed to attach in the real game, but the features have only been tested against the mock. Least certain: move speed, freeze enemies, adding items and weapons. Update this section as they are confirmed in play.

Weapon attachments (`CustomPartsWorks`) are not supported.

## Releasing

1. Put the version and date in `CHANGELOG.md` (`## X.Y.Z — YYYY-MM-DD`, newest first).
2. Commit, then push a tag named exactly the version (`git tag X.Y.Z && git push origin X.Y.Z`).
3. `.github/workflows/release.yml` runs the tests, publishes a GitHub release with `RE8Trainer-X.Y.Z.zip` and the changelog section, then uploads to Nexus.
4. The Nexus step is skipped until `NEXUS_MOD_ID` and `NEXUS_FILE_ID` are filled in. It also needs the `NEXUS_API_KEY` repo secret. The first Nexus upload is done by hand.
