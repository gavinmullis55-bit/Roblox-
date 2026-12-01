# Verification status

## Current status — December 1, 2026

The first actual Roblox Studio playtest failed during world construction:
`Workspace.FallenPartsDestroyHeight` cannot be set by the running server Script
(capability `PluginOrOpenCloud`). The character fell without a map and the HUD
waited for a session. The property is now set in `default.project.json` and its
runtime setter removed. A complete successful Roblox-engine playtest is still
required; the latest source changes are not evidence of one.

Grok supplied a startup/save-lifecycle patch through Crosswalk. Codex reviewed it
before integration and found an additional first-join regression: the map of
Player keys to sessions was iterated as if the keys were session records.
The corrected implementation reads session values, and the regression suite
executes the actual game script with injected engine-service fixtures.

## Automated coverage

Codex reran the integrated revision locally on December 1: six sources compiled,
all four Luau suites passed (including 31 lifecycle scenarios), six mocked
publisher tests passed, profile/lifecycle analysis reported no diagnostics, and
the Rojo build and exact-source/package checks passed. Studio was not rerun.

- Official Luau 0.748 compiles all six production sources and runs portable rules,
  profile, lifecycle, and game-binding suites.
- Lifecycle tests inject DataStore failures, delays, player departures, and a
  deterministic scheduler into the real production modules.
- Game-binding tests use the actual `Game.server.lua` source with service fixtures.
  They are not Roblox-engine execution.
- Publisher tests mock network requests. Their example place ID 123 and
  "Published" output do not indicate an actual upload.
- Rojo 7.7.1 builds the place. Package checks compare every script's source and
  hierarchy and verify the restricted destroy-height property is serialized.

The historical cloud build at base commit
`9f562ae475f8be03b1027e3692a5755dc9e24180` passed:
[Build and test](https://github.com/gavinmullis55-bit/Roblox-/actions/runs/46697505297).
It predates the Studio failure and all lifecycle integration changes. For the
current revision, use the checks attached to its branch or pull request.

## Save safety decisions

A failed final save stays retryable. Overlapping saves are serialized, loading
players are tracked during shutdown, and departed sessions remain available for
retry. Studio can use clearly labeled unsaved practice mode; live servers reject
a player when their existing profile cannot safely load.

The submitted automatic corrupt-save reset is not included: its backup keys
could collide and it did not prove the reset value matched the backed-up value.
Unreadable or unsupported-version records remain intact. A separately reviewed
backup-and-recovery workflow may be added later.

No code can guarantee a save while Roblox storage is unavailable or after the
server is forcibly terminated. Bounded shutdown waits cannot cancel an already
running Roblox DataStore request.

## Runtime acceptance still pending

- Successful engine startup and egg → hatch → upgrade → storm gameplay.
- Character physics, death/respawn, and two-player contention.
- Phone/touch/controller layout and interaction.
- Live Roblox DataStore semantics and persistence across rejoining.
- Creation and publication of an owned experience, required audience/content
  settings, and a verified playable link.

See [PLAYTEST.md](PLAYTEST.md) for the full checklist and [PUBLISH.md](PUBLISH.md)
for the scoped publishing setup. No credentials belong in this public repository.
