# Storm Hatchers

An original Roblox creature-rescue and storm-survival game.

**Status:** automated checks and startup/save fixes are in progress. The first Studio playtest exposed a restricted-property startup error; a complete engine playtest and publication are still pending. See [verification status](docs/VALIDATION.md). Do not interpret a passing build as a completed Roblox playtest.

## Play loop

Follow the six sandy trails, rescue eggs while avoiding sentinels, and return to the glowing sanctuary beacon to hatch them. Creatures earn coins every second. Buy speed, pack, and shield upgrades using earned coins. Storms arrive every 110 seconds and last 35 seconds: stay at camp or dodge the marked lightning strikes. Collect all six species and survive three complete storms to earn Storm Keeper, then keep rescuing and upgrading.

- Solo and multiplayer; configure a maximum of 12 players.
- Original generated island, camp, creatures, nests, sentinels, and effects; no external model dependencies.
- Desktop, touch, and gamepad interactions.
- Saved coins, creatures, upgrades, rescue counts, and storm wins.
- Session leases reject stale saves. Published servers refuse to replace profiles when loading fails.
- Studio can run in clearly labeled practice mode when DataStore access is unavailable.
- No paid items, Robux purchases, trading, or randomized purchases.

## Controls

| Action | Desktop | Touch | Gamepad |
| --- | --- | --- | --- |
| Move / jump | Roblox default WASD / Space | Roblox movement controls | Left stick / A |
| Rescue / hatch | Hold E near egg or beacon | Tap prompt | X |
| Shield (4 sec) | Q | Shield button | Y |
| Shop / collection | HUD buttons | HUD buttons | RB / LB |
| Close panel | X button | X button | B |

## Cloud build

The **Build and test** GitHub Action compiles the game with Roblox Luau, runs behavioral tests in the Luau interpreter, performs a pinned/checksummed Rojo build, and place-package checks. The run produces **StormHatchers.rbxlx** as a downloadable artifact. No local commands or PC control are needed for these checks.

See [publishing setup](docs/PUBLISH.md) for the remaining Roblox account connection and [playtest checklist](docs/PLAYTEST.md) for runtime acceptance.

## Inspiration

The December 1, 2026 [Top Playing Now snapshot](https://stats.hextic.co.uk/charts/top-playing-now) featured Steal An Egg, Adopt Me!, and 99 Nights in the Forest near the top. Storm Hatchers combines the broad egg-rescue, creature-collection, progression, and survival loops. Names, code, map, creatures, and presentation here are original.

## Project layout

- `src/Rules.lua`: pure progression rules.
- `src/Profiles.lua`: leased persistence.
- `src/Lifecycle.lua`: join, save, leave and shutdown handling with injectable services for regression tests.
- `src/World.lua`: generated scenery and creatures.
- `src/Game.server.lua`: server-owned gameplay, rewards, hazards and validations.
- `src/HUD.client.lua`: responsive HUD, collection and shop.
- `tests/`: portable behavior tests.
- `scripts/`: cloud packaging and publishing utilities.
