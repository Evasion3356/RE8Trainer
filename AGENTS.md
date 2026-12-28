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
├── nexus_description.bbcode              ← Nexus mod page text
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
- **Never call a method with a `ref` parameter from Lua** (shown in the dump, checked by `run_tests.py --sdk`). Passing the object makes the engine write over its type information, and the game crashes later, in the garbage collector.
- "caught (...) exception" comes from inside the engine. Do not catch it and carry on every frame: `targeting()` stops at the first one.
- **UI:** the window is drawn from `re.on_frame` while REFramework's menu is open. Close everything opened in imgui through `ui.scope`, also after an error. The bindings have no names for colour slots: use only numbers below 33, which are the same in imgui 1.90.1 (stable) and 1.92.0. The stable release lacks `get_window_draw_list` and `push_font_size`, so every drawn widget needs the plain fallback. The tests run on the plain one, with a short pass over the drawn one.
- Undo engine state (time scales, move speed) in `on_script_reset`.

## Verified in the game's code

- **Upgrades** (`InstanceWork.makeCustomParameter`): `CustomParameterWorks[i]` pairs with `CustomCostUnits[i]`. Index 0 is power, 1 burst speed (rate of fire), 2 charge speed (reload), 3 magazine size. Level 0 is stock, level N uses unit N-1, so the maximum is the number of units. `ItemCore.makeCustomParameter` applies a change.
- **Recoil and spread:** `PlayerGun*.shoot` reads `RecoilXAngle` / `RecoilYAngle` from the gun's `GunSpec`, and calls the weapon's `shoot`, where `createBullet` reads `Radius` and `setupDiffusion` reads `DiffusionRadius`. They are read as fields, not through getters, so hooking getters does nothing. Specs are shared by all guns of a model, so they are changed only during the call.
- **Item IDs** are hashes of `ri####` codes (`app.ObjectNames.ri*`), not the `it##_###` names, which are models. Each mode has its own copy of a gun under the same display name (W870 TAC: `ri3021` story, `ri3085` Mercenaries, `ri3037` unused). The script's `WEAPON_MODES` table maps them, from the item and shop tables in the game's paks.
- **Duke's upgrades:** the Kitchen boosts are `app.StatusUp` hashes: `PlayerOrder.customLevelUp(hash)`, checked with `PlayerStatus.isApplyCustomize(hash)`, saved in `PlayerInfo_SaveSection`. Inventory space is the hidden item ri5067 (max 3): the game recounts it on load, and `Inventory.addExtendLevel` grows the case at once. Confirmed in play (2026-12-27): higher health (1600) and the bigger case, both kept after a reload. The other boosts were not checked separately.
- **Guns without upgrades:** the story Dragoon (ri3125), USM-AI and GM 79 have 0 levels in every stat in the game's tables. The list shows them with a note.
- **Silent failures:** `obj:call()` on a method the type lacks returns nil without an error, so check the element type of every list in the dump.
- **What is a gun:** `WeaponSpec.get_IsGunSpec` is also true for materials. Check the item for `app.WeaponGunCore`.
- **Hidden items:** materials, attachments and baggage are kept outside the case with `InstanceWork.isHidden`. `createAndAddItem` does not set it and fails when the case is full, so `create_item` builds the work itself and calls `Inventory.addItem`.
- **Crafting:** `getItemCompoundList` returns `ItemCompoundData` files; recipes are in their `get_units`. Owning one means `FileManager.hasRecipe(keyItemID)`; `addRecipe` unlocks it and is saved. `GUIInventoryCraft` checks materials with `Inventory.getTotalStackSize` and ignores what `reduceItem` returns, so faking the count inside the menu's own functions is enough. `hasEmpty` (free slot) and recipe ownership stay real. Crafting without materials is confirmed in play (2026-12-27).
- **Weapon in hand:** `EquipController.get_equipWeaponRight` / `Left`. `WeaponGunCore.get_isPlayerEquip` is true for every gun the player owns, drawn or not.
- **Opening menus:** the shop follows `OpenShopMenuAction`, the save menu `InteractManualSave`. Both pause with `PauseType.InGamePartialNoMenu` and must release it when done. `ItemBox` has no menu; it only holds inventory during character swaps.
- **Crosshair:** animated by state through `GUIReticleOrder` (`setFiring`, `setHolding`, `setRoughHolding`), independent of the gun's spread values.
- **Attachments** (`GUIShopBuy.onEquipDecideDialog`): the part's inventory item is hidden, a `CustomPartsWork` is added to the gun's `CustomPartsWorks`, then `makeCustomParameter` and `onAttachment` run. The gun looks the part up in the inventory, so the hidden item must stay.
- **Turning the view:** `PlayerCamera` and `PlayerCameraTPS` have `AdditionalHorizontalRotation` / `AdditionalVerticalRotation`. `lateUpdate` copies them to the controller's parameters, applies them in degrees without sensitivity (positive yaw is left), then sets them to 0. `addVerticalRotation` subtracts its argument and recoil passes it a positive angle, so a negative field value is up. The rotations stored in the player's camera classes face the opposite way to the real camera. The aimbot assigns the fields: adding would build up while the game is paused.
- **Enemies:** `EnemyManager.getActiveEnemy()` returns a list of `EnemyConfigure`. Get an enemy's parts from `get_references()`: `getReferenceContainer()` creates a new, empty container on every call. The game's aim assist checks line of sight with `PlayerDefine.PlayerCastFilter.EffectCheckBullet` and compares the hit object with the enemy; `can_see` does the same.
- **Firing:** `PlayerComponent.isInputAttack` (pressed) and `isInputAttackDown` (held) check every rule that forbids firing, then ask `InputUpdater.isRequested` for `PlayerInputID.AttackRightTrigger` / `AttackRightDown`. The triggerbot answers only that last question. `EffectCheckBullet` rays find the world; enemies' hit areas need `CollisionManager.Filter.DamageCheckDefault`, as in `PlayerCamera.checkAimAtEnemy`.
- **Fire rate:** the "Rate of fire" upgrade (`CustomParameter.burstSpeed`) becomes `WeaponGunCore.ShootableTime`, the seconds between shots. Single shots and the automatic loops of all characters read it through `get_shootableTime`. `readyShootBySequence` and `isAttackAccepted` are the animation's own gates.
- **The Mercenaries:** `MercenariesUtility.get_Cache*` returns the managers. Time left is `TimeLimit + AdjustTimeSec` minus a `ContentTimer`. `ScoreDataContainer.execute` makes every award: it adds to the total and area score, but replaces the time and money bonuses. The goal shows when `AvailableEnemyCount` kills are reached (`GoalController.HideState.update`).
- **Extra Content Shop:** `CPManager.assortments()` lists it. `buy(id, priceless, dlc)`: `Free` price entries are granted for DLC (`DLCContentNotify`) and story progress, so leave them alone.
- **Animals:** `getActiveEnemy()` includes them, as em3xxx. em3081 is unidentified but has `ApproachPunch` and `Punch` actions, so `is_animal` leaves it out.
- **Enemy names:** `ENEMY_NAMES` comes from https://residentevilmodding.boards.net/thread/14758/re8-enemy-swapping-tutorial, kept only where the actions of the `app.Em####` class agree. That list calls em1250 a castle basement Lycan; it is the Moroaica. Left out as unconfirmed: em1001, em1110, em1120, em1150, em1281, em1290, em1300, em1303, em1330, em1360, em1371 and everything from em1390 up.
- **Player classes:** Ethan uses `PlayerGun`; other characters have `Pl1001`, `Pl2001`, `Pl3000`, `Pl4000` and `Pl6000` variants. All updaters derive from `PlayerUpdaterBase`.

## Not verified yet

Hooks are confirmed to attach in the real game, but features not listed as confirmed have only been tested against the mock. Least certain: move speed, freeze enemies. Update this section as they are confirmed in play.

`SPAWNABLE` holds the story copies. "Add item" adds one full stack at a time, up to `BasicSpec.get_maxStackSize`.

The shop and save menu from anywhere, discarding (used on weapons), and adding items and weapons are confirmed in play (2026-12-27). The fire rate, The Mercenaries options and the extra content unlock are unconfirmed in play. The user confirmed the aimbot and triggerbot in play on 2026-12-27, including firing without aiming. Hiding ESP in cutscenes and the animal options are confirmed too (first person). Other enemies' joint names in `HEAD_JOINTS` / `BODY_JOINTS`, the line-of-sight colours and third person are unconfirmed. Adding and removing weapon parts is confirmed in play on the S.T.A.K.E. (2026-12-27); other guns are untested. The game never removes parts; `detach_part` relies on `applyCustomMesh` and `makeCustomParameter` rebuilding everything from `CustomPartsWorks`.

## Releasing

The public name, on Nexus and in the README, is "Resident Evil Village Trainer ESP and Aimbot". The repo, zip, script and menu keep the short name RE8Trainer / RE8 Trainer.

1. Put the version and date in `CHANGELOG.md` (`## X.Y.Z — YYYY-MM-DD`, newest first). Keep `nexus_description.bbcode` (the Nexus page text) in step with the README.
2. Commit, then push a tag named exactly the version (`git tag X.Y.Z && git push origin X.Y.Z`).
3. `.github/workflows/release.yml` runs the tests, publishes a GitHub release with `RE8Trainer-X.Y.Z.zip` and the changelog section, then uploads to Nexus.

Nexus page: https://www.nexusmods.com/residentevilvillage/mods/967 (game id 3669). Its ids are in the workflow. The Nexus step needs the `NEXUS_API_KEY` repo secret, and a tag push skips it when Nexus already shows that version. 1.0.0 was uploaded by hand. To redo a release, use "Run workflow" with the tag, and tick "nexus" only if it should upload again. The page text is not uploaded: paste `nexus_description.bbcode` in by hand when it changes.
