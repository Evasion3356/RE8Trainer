# RE8 Trainer

A trainer for Resident Evil Village, running as a [REFramework](https://github.com/praydog/REFramework) script.

## Install

1. Install REFramework for RE8 (`dinput8.dll` in the game folder).
2. Extract the release zip into the game folder, so the script ends up at `reframework/autorun/re8_trainer.lua`.
3. Start the game, load a save, press **Insert** and open **Script Generated UI → RE8 Trainer**.

Settings are saved in `reframework/data/re8_trainer.json`.

## Features

| Section | Options |
|---|---|
| Player | God mode, ignore hits, heal, save/load position, move speed, game speed |
| Combat | No reload, unlimited items and reserve ammo, no recoil, no spread, one-hit kills, damage multiplier, fire rate, freeze enemies |
| ESP and aimbot | Boxes, names, distance, health and lines for enemies, colored by whether they are in the open. Aimbot with aim point, area, smoothing and a line-of-sight check. Triggerbot that fires when an enemy is under the crosshair |
| The Mercenaries | Infinite time, add time, endless combo, goal without kills, score multiplier, max score |
| Inventory | Unlock everything the Extra Content Shop sells for CP. Add Lei, CP, items and weapons, change weapon upgrades, add or remove attachments, edit stacks, craft without materials, add all crafting recipes, unlock the Duke's permanent boosts and extra inventory space, discard items, open the save menu and the Duke's shop anywhere |
| Hotkeys | Rebind or disable the hotkeys |
| Status | Which hooks attached, and the last error |

Default hotkeys, on the numpad: **1** god mode, **2** no reload, **3** unlimited items, **4** one-hit kills, **5** freeze enemies, **6** heal, **7** save position, **8** load position, **9** ESP, **0** aimbot, **.** triggerbot.

## Good to know

- **Back up your save.** Lei, CP, items, weapons and upgrades become permanent once the game saves. CP is shared by all saves.
- Save from the menu only in calm moments, not in boss fights or scripted scenes: the save may load you back into a bad spot.
- Mercenaries scores are saved as records and may be sent to RE NET. Leave its options off if you want real records.
- One-hit kills can break boss fights that expect to go through phases.
- Loading a position from another area can drop you out of the world.
- God mode does not stop scripted deaths, and unlimited items does not cover key items.
- The aimbot works while you aim a gun, unless you turn on "Also when not aiming".
- The triggerbot fires while you aim a gun, unless you turn on "Fire when not aiming". It uses real ammo, and fires explosives even at close range.
- The aimbot and triggerbot leave crows, pigs and other animals alone, unless you turn on "Target animals".
- One-hit kills and the damage multiplier apply to all damage enemies take, not only yours.
- Fully upgrading a gun can unlock its infinite ammo in the CP shop, as it does in normal play.

## Development

```
pip install lupa capstone numpy
python tests/run_tests.py     # tests against a mock engine
python deploy.py              # copy the script into the game folder
python make_release.py        # build RE8Trainer.zip
```

See [AGENTS.md](AGENTS.md) for how it works and how to find things in the game's code.
