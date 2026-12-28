# AGENTS.md — RE8Trainer

Context file for AI coding agents. Read this before making any changes.

## Project overview

A single-file REFramework Lua script (Lua 5.4) that adds a trainer menu to Resident Evil Village (`re8.exe`, type database version 69). User-facing features are listed in [README.md](README.md).

## Repo layout

```
├── reframework/autorun/re8_trainer.lua   ← the trainer; the path mirrors the game folder
├── tests/run_tests.py, test_trainer.lua  ← mock engine and test cases
├── tools/re8sdk.py                       ← type dump, disassembly and callers, read from re8.exe
├── natives/                              ← scenes for "Play as", made by tools/make_player_scenes.py
├── deploy.py                             ← copies the script into the game folder
├── make_release.py                       ← builds RE8Trainer.zip
├── nexus_description.bbcode              ← Nexus mod page text
└── build/                                ← dumps and caches, ignored by git (game data)
```

The repo is the source of truth. Edit here and run `deploy.py`, not the copy in the game folder.

## Working on it

1. Find types and methods with `python tools/re8sdk.py dump <re8.exe>`, then search `build/sdk.txt`.
2. When names are not enough, read the code: `re8sdk.py dis <re8.exe> app.ItemCore.InstanceWork::makeCustomParameter`, or `calls` for direct callers.
3. Add a test, run `python tests/run_tests.py --sdk build/sdk.txt --exe <re8.exe>`.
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

- **Who the story loads:** chapters load `Character/Ch/Prefab/Pl/c01_player.scn`, `c02_player.scn` (all of 2_x), `c03_1_player.scn` (Chris) or `c03_2_player.scn`, with third-person copies under `_GE/`. The first three only point to `plNNNN.scn`, and c02 and c03_1 differ only in that path, the start position and GUIDs. c03_2 has Ethan built in. The Mercenaries characters are `_GE/GameFlow/Mercenaries/Player/MercenariesPl####.scn`. Lua cannot change which scene a folder loads. `SceneActiveController.startPlayer` activates `Scenes["Player"]` and `checkPlayer` waits for it, so "Play as" puts another folder there first. Those folders come from our replacement of the `Blank` scene, which only `SceneTransitionManager.requestBlank` (user logout) opens.
- **Characters outside their mode:** `PlayerUtility.findPlayerDefinition` looks for every character in any mode. The active inventory belongs to the chapter, not the character. The calls to Mercenaries managers that were checked (`setup` of Pl2001 and Pl6000, `Pl4000HammerCore.requestSlamAttack`) skip a missing manager. The Mercenaries item prefabs are listed in `MercenariesSystem.scn`, which the story does not load.
- **Saved player data:** `PlayerInfoProxy` has position, camera, right hand weapon and health twice, the second time as `...Pl2000`. `PlayerCore.restoreTransform` and `restorePlayerInfoImple` read the second set when the player is Pl2000. `ProxyToProxy` makes the copy they use, and copies only one set: called with false (position), `savePlayerID` decides which; with true (health, weapon), the current player does. `share_saved_player` fills the set that is missing. Mercenaries Chris has the Pl2000 ID too, so he needs the same (without it he also started at 0, 0, 0; measured in the running game).
- **Weapon lists:** each character's `ConstUserData` says how to hold each weapon. Without an entry, `EquipController.equipWeapon` stops halfway: the weapon is assigned but never attached. Story Chris only has his own, so `natives/` replaces `pl2000constuserdata.user.2` with his list plus the missing entries from Mercenaries Chris (pl2001).
- **Animations:** a `motbank` maps numbers to animation lists, and `getBankTypeByWeaponId` picks the number by weapon alone. Story Chris has other lists under the same numbers (his knife for Ethan's, for example), and `PlayerMelee.tryAttackCore` asks for Ethan's attack states when the weapon is Ethan's knife. So the swap uses `chris_story.scn`, a copy of his scene with Ethan's bank and states. The game's own Chris section keeps the original.
- **Mercenaries Chris and revolvers:** in the game's own `ch01_2001weapon.motfsm2`, the state `GunReloadRevolverLoop` plays animation 0x9CE, which the revolver lists do not have (Ethan's file: 0x9D0). The animation never ends and he is stuck reloading (measured on 2026-12-28 with ri3116: upper action 101, no reload event). `natives/` replaces the file with that one byte changed; untested in play. The file is shared, so it also applies in The Mercenaries. His `GunChangeMode` plays 0x9C4 instead of 0x9CE, which exists, so it is left alone.
- **Buttons:** each character has a command list (`*PlayerCommand.user`). `InputUpdater.isRequested` looks a command up by the hash of its name; each command has conditions, for the keyboard a `KeyBindCommandType` (the key the player chose in the options). The two hashes are different things: using one for the other made the first heal fix do nothing. Mercenaries Chris has no QuickUseItem and no SniperZoom, so `update_buttons` registers Ethan's with `registerCommand`. He has no Guard: that key (Space) is his left hook (JubAttackTriggr), so do not add a block. His punches need no power-up. Default keys, from `gameoptionmanagerdatax64.user.2`: hook Space, straight middle mouse, Onslaught left Alt, heal left Ctrl. On a controller the hook and healing have the same button.
- **Data files:** `sdk.create_userdata` returns an empty object and the game fills it in the background. Reading it at once silently finds nothing (this broke the first heal command: measured, the content was in memory later). Use `files.get`, which returns nil until the list is filled.
- **Damage:** `DamageController.createDamageRecord` handles every hit. `canDamage`, `calcDamage`, `canSubHealth`, `canDie`, `doDamage` and `doDie` are compiled into their callers: they exist, a hook on them attaches, and it never runs. Up to 1.0.0 god mode, ignore hits, one-hit kills and the damage multiplier hooked those. Before hooking a method that is not virtual, check that `re8sdk.py calls` finds a caller; `run_tests.py --sdk build/sdk.txt --exe <re8.exe>` checks all of them.
- **Abilities:** The Mercenaries' `MercenariesAbilityManager` needs that mode's managers, but its effects (`AbilityElementBase`) mostly do not. `AbilityBuilderBase.createElementList` builds them from `GEAbilityParamUserData.user`, and `abilities` in the script calls them as the manager would. Do not use `MercenariesAbilityContainer.registerAbility`: it counts the ability in the player's records. Effects that ask for `MercenariesUtility.CacheAbilityManager` (health, agility, explosions, guard damage) do nothing in the story and are left out. The Onslaught gauge (`PlayerAwakeningGaugeSystem`) checks for missing managers itself, but not for its bar: `start` creates it with `GUIManager.createGUI(0xE2E93FE2)`, which returns nothing in the story because the bar is only in `GUIPrefabHolderRogueGE.user`. `files.gauge_bar_ready` registers that before he loads.
- **Leftover player:** changing the view or chapter unloads the chapter's folder with the player in it. The swapped folders are under Blank, so the last one could stay behind (seen in play: a headless first person Chris next to the third person one). The main menu showed both of them. So they are unloaded when the game unloads its own (`SceneTransitionManager.deleteAllScene`, `GlobalService.msgPreChangeViewDeactivateWorkFolder`), and `prepare_swap` waits until they are gone, and unloads any that are still there, before the next player loads.
- **Scene files:** the third flag of a folder means it loads together with its parent. data after the RSZ header is aligned from the start of the file, and the RSZ block itself can start anywhere. Move it only by multiples of 16.

## Not verified yet

"Play as" with story Chris was run once (2026-12-27): the LooseFileLoader serves the new scenes and the swapped folder loads. The player was then "in the void" (a house visible in the distance) and could not use weapons. Measured in the running game: he was sent to 0, 0, 0, because `savePlayerID` was still Ethan. `share_saved_player` now sets it. The next try failed too, because loading again in the same chapter keeps `SceneActiveController` with Chris's folder in `Scenes["Player"]`; `usual_player` now finds the original next to the controller. With both fixes he stands where the save was made (confirmed in play), but could not use Ethan's guns. With the weapon list below the gun was in his hand, but his arms stayed in the state GunReadyStart and `PlayerWeaponChange.isUseItemRequested` stayed set, so every weapon button was ignored: he has no animations for Ethan's guns. With the missing animations added he drew and fired Ethan's guns (confirmed in play), but the knife only waggled. `chris_story.scn` replaced that; the user reported first person fine, and he appears and stands correctly in third person, weapons included, and the leftover player fix works (confirmed in play, 2026-12-28). Mercenaries Chris starts in the right place and both punches work on their default keys (confirmed in play). Healing and Onslaught failed on 2026-12-28; the fixes (`files.get`, registering the bar) and his zoom are untested in play. The scene writer reproduces two of the game's own scenes byte for byte, and the village scene changed to Chris equals the game's Chris scene except for GUIDs. Unknown: whether Ethan's guns work for Heisenberg and Dimitrescu, whether Heisenberg and Dimitrescu have their weapons, and which scripted events break.

`SPAWNABLE` holds the story copies. "Add item" adds one full stack at a time, up to `BasicSpec.get_maxStackSize`.

The abilities, and god mode, ignore hits, one-hit kills and the damage multiplier through `createDamageRecord`, are untested in play. Checked in the code: the call paths and the null checks. Checked in the running game: the Onslaught gauge exists in the story, but had no bar.

The shop and save menu from anywhere, discarding (used on weapons), and adding items and weapons are confirmed in play (2026-12-27). The fire rate, The Mercenaries options and the extra content unlock are unconfirmed in play. The user confirmed the aimbot and triggerbot in play on 2026-12-27, including firing without aiming. Hiding ESP in cutscenes and the animal options are confirmed too (first person). Other enemies' joint names in `HEAD_JOINTS` / `BODY_JOINTS`, the line-of-sight colours and third person are unconfirmed. Adding and removing weapon parts is confirmed in play on the S.T.A.K.E. (2026-12-27); other guns are untested. The game never removes parts; `detach_part` relies on `applyCustomMesh` and `makeCustomParameter` rebuilding everything from `CustomPartsWorks`.

## Releasing

The public name, on Nexus and in the README, is "Resident Evil Village Trainer ESP and Aimbot". The repo, zip, script and menu keep the short name RE8Trainer / RE8 Trainer.

1. Put the version and date in `CHANGELOG.md` (`## X.Y.Z — YYYY-MM-DD`, newest first). Keep `nexus_description.bbcode` (the Nexus page text) in step with the README.
2. Commit, then push a tag named exactly the version (`git tag X.Y.Z && git push origin X.Y.Z`).
3. `.github/workflows/release.yml` runs the tests, publishes a GitHub release with `RE8Trainer-X.Y.Z.zip` and the changelog section, then uploads to Nexus.

Nexus page: https://www.nexusmods.com/residentevilvillage/mods/967 (game id 3669). Its ids are in the workflow. The Nexus step needs the `NEXUS_API_KEY` repo secret, and a tag push skips it when Nexus already shows that version. 1.0.0 was uploaded by hand. To redo a release, use "Run workflow" with the tag, and tick "nexus" only if it should upload again. The page text is not uploaded: paste `nexus_description.bbcode` in by hand when it changes.
