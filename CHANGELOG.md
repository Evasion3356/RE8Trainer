# Changelog

## 1.4.1 — 2027-01-01

- The menu is in all languages of the game: French, Italian, German, Spanish (Spain and Latin America), Brazilian Portuguese, Polish, Russian, Arabic, Thai, Japanese, Korean, Simplified and Traditional Chinese. It follows the game's text language, or pick one under Status. The translations have not been checked by native speakers, so please tell me about mistakes.
- A few options have the same names as in my other trainers now.
- With "Unlimited items and reserve ammo" on, the ammo in reserve shows as the infinity symbol.
- Requires the latest nightly build of REFramework, at least 01481 (v1.5.9.1+759).

## 1.4.0 — 2027-01-01

- The pages are now the same as in my other Resident Evil trainers: saving and loading a position is on the new Teleport page, and the typewriter on the new World page.

## 1.3.1 — 2026-12-31

- Fixed the error "is not a managed object", which could turn off the aimbot, triggerbot and ESP. It most likely came from an object being destroyed while in the line of fire.
- Errors of the aimbot, triggerbot and ESP on the Status page now include the line of the script, for bug reports.

## 1.3.0 — 2026-12-31

- Silent aim, a switch under Aimbot: your view stays free, and shots go to the enemy nearest to the crosshair. Aim at something else that can be shot, such as an explosive barrel, a crate or an animal, and the shot goes there. With the triggerbot on too, it fires as soon as a visible enemy is in the area.

## 1.2.0 — 2026-12-30

- Crosshair: use one of 10 of the game's own crosshairs for every weapon, on the Combat page. It can always show its aiming or not aiming look, and stay at a fixed size.
- Custom crosshair: drawn by the trainer, with its own line width and height, thickness, gap, dot, circle and outline. The game's crosshairs can be stretched in width and height.
- Crosshair color: any color instead of the game's four, and a rave mode.
- No spread no longer changes the crosshair. For that, pick "Always aiming" and a fixed size of 0.
- Fixed ESP and the aimbot circle disappearing while looking through a rifle scope, when hit, and during other moves that limit the view, such as crouching and quick turns.
- ESP is now also hidden during full screen movies.

## 1.1.0 — 2026-12-30

- Play as (experimental): play the story as Chris, Mercenaries Chris, Heisenberg or Lady Dimitrescu. Needs LooseFileLoader turned on in REFramework. Not tested through the whole story, so expect scenes that break, and use a separate save.
- The Mercenaries characters bring their own weapons, which are stored in your saves. The Mercenaries page upgrades them, refills flashbangs and wine, and fills Lady Dimitrescu's Thrill gauge.
- Lady Dimitrescu cannot push shelves or ride the boat. She is of normal height during scripted scenes, and crouches where others crawl.
- Abilities: 38 abilities from The Mercenaries for the story, 14 of them for everyone.
- Fixed god mode, ignore hits, one-hit kills and the damage multiplier, which had no effect.
- Fixed an error while the game is loading.
- ESP, aimbot and triggerbot now ignore the Duke, who showed up as em4070.
- Added "Close the Duke's shop" for when the shop opened from the menu does not close by itself. It is also closed when the scripts are reset.

## 1.0.0 — 2026-12-27

First version. Requires [REFramework](https://github.com/praydog/REFramework), which is not included.

- Player: god mode, ignore hits, heal, save and load position, move speed, game speed.
- Combat: no reload, unlimited items and reserve ammo, no recoil, no spread, one-hit kills, damage multiplier, fire rate, freeze enemies.
- ESP and aimbot: enemy boxes, names, distance, health and lines (hidden in cutscenes), and an aimbot with aim point, area, smoothing and a line-of-sight check.
- Triggerbot: fires when an enemy is under the crosshair.
- The Mercenaries: infinite time, add time, endless combo, goal without kills, score multiplier, max score.
- Unlock everything the Extra Content Shop sells for CP.
- Inventory: add Lei, CP, items and weapons, change weapon upgrades, add or remove attachments, edit stack sizes, craft without materials, add all crafting recipes, unlock the Duke's permanent boosts and extra inventory space, discard items, open the save menu and the Duke's shop anywhere.
- Its own window with a page for each group of options, showing health, active options and hotkeys.
- Rebindable hotkeys, and a status page showing which hooks attached.
