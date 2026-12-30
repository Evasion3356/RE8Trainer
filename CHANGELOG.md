# Changelog

## Unreleased

- Fixed an error while the game is loading.
- Added "Close the Duke's shop" for when the shop opened from the menu does not close by itself. It is also closed when the scripts are reset.
- Fixed god mode, ignore hits, one-hit kills and the damage multiplier, which had no effect.
- Abilities: 38 abilities from The Mercenaries for the story, and an Onslaught gauge that stays full for Mercenaries Chris.
- Scripted scenes now find the character chosen with "Play as". Before, they looked for Ethan and you could walk around during them.
- Characters chosen with "Play as" keep their hands when the story injures Ethan.
- ESP, aimbot and triggerbot now ignore the Duke, who showed up as em4070.
- The Mercenaries characters get their weapons in the story: Chris's fists, handgun, rifle and knife, Heisenberg's hammer, scrap launcher, sawblades, flashbangs and Magnetic Field, Lady Dimitrescu's claws, vanity, insects and wine. These items are stored in your saves.
- The Mercenaries characters' gear can be upgraded on the Mercenaries page, with the stats and levels it has in The Mercenaries.
- Flashbangs and Lady Dimitrescu's wine come back one a minute, up to two. "Refill now" on the same page gives them at once.
- Fixed the empty world around characters that load slowly.
- Fixed Heisenberg getting stuck while turning on Magnetic Field.
- Fixed Heisenberg getting stuck some time after healing.
- Lady Dimitrescu is of normal height during scripted scenes, which put her in ceilings and walls, and lower while crouching. She has no animations for crawling and squeezing, so she crouches through low passages and walks through gaps. First Aid Meds heal her at once, also with the heal key when she has no wine left. "Normal height" keeps her at normal height all the time. The Mercenaries page can fill her Thrill gauge or keep it full.
- Fixed Heisenberg's abilities, which never applied, and Lady Dimitrescu's Thrill gauge.
- Play as (experimental): play the story as Chris, Mercenaries Chris, Heisenberg or Lady Dimitrescu. Needs LooseFileLoader turned on in REFramework.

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
