# Resident Evil Village Trainer ESP and Aimbot

A trainer for Resident Evil Village, running as a [REFramework](https://github.com/praydog/REFramework) script.

**Requires the [latest nightly build of REFramework](https://github.com/praydog/REFramework-nightly/releases)**, which is not included in the download. Only the latest nightly is supported.
Minimum: **nightly 01481 (v1.5.9.1+759)**, the build this trainer was developed on. Older nightlies and the stable release (1.5.9.1) are not supported. REFramework shows its version in the title bar of its window.

## Install

1. Install the latest [nightly build of REFramework](https://github.com/praydog/REFramework-nightly/releases) for RE8 (`dinput8.dll` in the game folder).
2. Extract the release zip into the game folder, so the script ends up at `reframework/autorun/re8_trainer.lua`.
3. Start the game, load a save, press **Insert**. The trainer has its own window next to REFramework's.

Closed the window? Open **Script Generated UI → RE8 Trainer** in REFramework and turn on "Show the trainer window".

Settings are saved in `reframework/data/re8_trainer.json`.

## Features

| Page | Options |
|---|---|
| Player | God mode, ignore hits, heal, move speed, game speed, the Duke's permanent boosts and extra inventory space, play the story as another character |
| Combat | No reload, unlimited items and reserve ammo, no recoil, no spread, one-hit kills, damage multiplier, fire rate, freeze enemies, choice of crosshair with its look, size and color, or a custom one |
| Abilities | The Mercenaries' abilities in the story, such as Blade Master, Magic Magazine or Gruesome Gourmet |
| Weapons | Add weapons, change upgrades, add or remove attachments |
| ESP and aimbot | Boxes, names, distance, health and lines for enemies, colored by whether they are in the open. Aimbot with aim point, area, smoothing and a line-of-sight check, and silent aim that turns your shots but not your view. Triggerbot that fires when an enemy is under the crosshair |
| Teleport | Save and load a position |
| Items | Add items, edit stacks, discard items, craft without materials, add all crafting recipes |
| World | Open the typewriter (save menu) anywhere |
| Money and shop | Add Lei and CP, open the Duke's shop anywhere, unlock everything the Extra Content Shop sells for CP |
| Mercenaries | Time stands still, add time, endless combo, goal without kills, score multiplier, max score. In the story: gear upgrades and supplies of the character you play as |
| Hotkeys | Rebind or disable the hotkeys |
| Status | Which hooks attached, and the last error |

The number next to a page counts its active options.

Default hotkeys, on the numpad: **1** god mode, **2** no reload, **3** unlimited items, **4** one-hit kills, **5** freeze enemies, **6** heal, **7** save position, **8** load position, **9** ESP, **0** aimbot, **.** triggerbot.

## Languages

English, French, Italian, German, Spanish (Spain and Latin America), Brazilian Portuguese, Polish, Russian, Arabic, Thai, Japanese, Korean, Simplified Chinese (简体中文) and Traditional Chinese (繁體中文). The menu follows the game's text language; **Status → Language** picks another. The translations have not been checked by native speakers, so corrections are welcome: see `reframework/autorun/re8_trainer/lang/`.

If you chose your own font in REFramework, it must have the characters of your language. Arabic and Thai use fonts from this download, parts of [DejaVu Sans](https://dejavu-fonts.github.io) and [Noto Sans Thai](https://github.com/google/fonts/tree/main/ofl/notosansthai); their licenses are next to them.

## Play as someone else (experimental)

**Player → Play as** lets you play the story as Chris, Mercenaries Chris, Heisenberg or Lady Dimitrescu. It is new, and nobody has played the whole story with it yet. Lady Dimitrescu shrinks to normal height for scripted scenes, and crouches through passages others crawl through. **Normal height** keeps her small all the time. She has no animations for pushing shelves or riding the boat, so play those parts as someone else.

1. In REFramework, open **LooseFileLoader**, turn on **Enable** and restart the game. This is needed once, so that the game sees the `natives` folder from the zip.
2. Back up your save, pick a character, then load a save.

It covers the village up to Heisenberg. "Whole story" adds the prologue, Chris's section and the ending. Cutscenes still show Ethan, and scripted moments made for him may get stuck. The Mercenaries characters are always in first person. If a character does not load, the usual one does.

The Mercenaries characters get their own weapons from that mode. All three have been tested with them, but only in parts of the story. The **Mercenaries** page upgrades them. Flashbangs and wine come back one a minute, up to two; **Refill now** on that page gives them at once. **They are stored in your saves**, so use a separate save: loading it without the trainer, or as someone else, may not work.

Mercenaries Chris punches instead of blocking, as in his own mode: **Space** is the left hook, **middle mouse** the straight punch, and **left Alt** starts Onslaught when its gauge is full. These are the default keys. On a controller the hook and healing share a button: he heals when hurt and carrying a First Aid Med, and punches otherwise.

Lady Dimitrescu slashes with the mouse buttons and throws her vanity with **R**. Hold **left Ctrl** to raise her pipe, then press **Space** for insects or **left Alt** for a daughter, who only comes when the Thrill gauge is full. **Mercenaries** in the menu can fill it. Left Ctrl also heals when she is hurt.

## Abilities

**Abilities** has 14 abilities that work for everyone, plus eight each for Mercenaries Chris, Heisenberg and Lady Dimitrescu, shown when you pick that character. They have the same names and strength as in The Mercenaries, and are new and untested in play. Left out, because they need parts only that mode has: All Brawn, Healthy, Agile, Lightning Speed, Assassination Dash, Slow Motion, Corpse Combustor and Super Guard. For speed, use the move speed slider.

## Good to know

- **Back up your save.** Lei, CP, items, weapons and upgrades become permanent once the game saves. CP is shared by all saves.
- Save from the menu only in calm moments, not in boss fights or scripted scenes: the save may load you back into a bad spot.
- Mercenaries scores are saved as records and may be sent to RE NET. Leave its options off if you want real records.
- One-hit kills can break boss fights that expect to go through phases.
- The crosshair's rave mode flashes very fast. Leave it off if you are sensitive to flashing lights.
- Loading a position from another area can drop you out of the world.
- God mode does not stop scripted deaths, and unlimited items does not cover key items.
- The aimbot works while you aim a gun, unless you turn on "Without aiming".
- With silent aim, a shot at an explosive barrel, crate or animal goes where you aim. Walls still stop shots. Together with the triggerbot, it fires as soon as you aim with a visible enemy in the area.
- The triggerbot fires while you aim a gun, unless you turn on "Also without aiming". It uses real ammo, and fires explosives even at close range.
- The aimbot and triggerbot leave crows, pigs and other animals alone, unless you turn on "Target animals".
- One-hit kills and the damage multiplier apply to all damage enemies take, not only yours.
- Fully upgrading a gun can unlock its infinite ammo in the CP shop, as it does in normal play.

## Development

```
pip install lupa capstone numpy
python tests/run_tests.py     # tests against a mock engine
python tests/test_player_scenes.py
python deploy.py              # copy the script into the game folder
python make_release.py        # build RE8Trainer.zip
```

See [AGENTS.md](AGENTS.md) for how it works and how to find things in the game's code.
