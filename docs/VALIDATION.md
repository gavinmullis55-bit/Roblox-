# Verification status

## Current status — December 1, 2026

**Private cloud experience created:** Storm Hatchers, Universe ID
`10780252905`, under the signed-in Studio account `YTBanapple`. Studio uploaded
the production artifact `dist/StormHatchers.rbxlx`, SHA256
`4b1140ee2a1bfe8ca527fd4a6b5063282186d127d58eb05a723d14855283ba81`,
with exactly six production scripts and no test harness. Computer, Phone and
Tablet were selected; VR and Console were off. Access remains limited to the
creator/collaborators. Studio's publish log confirms starting Place ID
`119210337968856` and `PublishSuccessful` at 19:28:20 UTC;
[sanitized upload metadata](../reports/engine-2026-12-01/cloud-upload.txt) records
the IDs and production source hashes. The [game page](https://www.roblox.com/games/119210337968856)
is known, but live joining, saving/rejoining and public access remain unverified.
This upload does not extend the engine test coverage below.
The current browser Creator Hub session requires Roblox sign-in before its
release-verification workflow can continue.

The isolated solo smoke test **passed in Roblox Studio 0.749.0.7491426** on
December 1, 2026. The 438-second run observed 476 authoritative State events,
11 hatches, all six creature species, all three upgrade types, shield activation
and expiry, death/respawn, three storm wins, and the Victory event.

[Sanitized engine evidence](../reports/engine-2026-12-01/solo.txt) records the
result, artifact SHA256, and the exact production/test script hashes extracted
from the executed place. The bot used ordinary Humanoid movement, public prompt
input methods, and the existing gameplay remote. It earned currency naturally
and used real storm timings. The unpublished place ran in explicitly unsaved
Studio practice mode; this was not a live-persistence test.

The first engine attempt had failed because a runtime Script cannot set
`Workspace.FallenPartsDestroyHeight` (capability `PluginOrOpenCloud`). Moving that
property to the project configuration and removing its runtime setter fixed
startup. The successful run includes the collection-pad clearance, spawn-facing,
and completion-celebration changes. It predates the latest compact HUD/touch
layout changes: those changes do not inherit this full-run result.

A separate **two-client engine test passed** at 19:11:58 UTC. Both clients and
the server emitted `PASS SUITE COMPLETE`: simultaneous public prompt holds
awarded the shared egg to exactly one player; the other inventory stayed empty.
After the real cooldown both players could rescue and hatch, with independent
coins, creatures, income, leaderstats and distinct collection-display slots.
[Multiplayer evidence](../reports/engine-2026-12-01/multiplayer.txt) pins its
separate artifact and source hashes. Both clients also logged a Roblox default
ChatScript `CoreGuiChatConnections` registration error outside the game scripts;
it did not prevent these assertions. This is not a claim of globally error-free
Studio logs.

A focused **exact storm-reward check passed** at 19:20:04 UTC. The observer
tracked one entire storm with zero passive income, an unchanged rescue count,
and the same living character remaining at camp. Coins changed from 0 to 75 and
storm wins from 0 to 1. [Reward evidence](../reports/engine-2026-12-01/storm-reward.txt)
records both markers and the executed UI-probe artifact/source hashes. This
closes the exact-bonus gap in the solo run; it does not establish final UI
acceptance or mid-storm join/death eligibility.

The **final compact HUD passed targeted Studio simulator checks** between
19:23:58 and 19:26:21 UTC. On iPhone 17 Pro and iPhone 7 landscape presets,
the main agent observed readable HUD/modal layouts and tested actual simulated
Touch taps: UP/DOWN reached every upgrade and all six creature cards, clamped
at each list's end, and Close returned to the HUD. An unaffordable Shield
purchase produced readable feedback. Modal controls appeared above TouchGui;
the compact player list stayed hidden after closing and restored on desktop.
The initial desktop camera visibly faced the green common-egg trail.
[UI evidence](../reports/engine-2026-12-01/ui.txt) pins the final HUD source and
records selected input, scroll-position, viewport and player-list markers.

Native continuous swipe behavior remains unverified because the automation
produced an instantaneous single-move gesture; this is not classified as a game
swipe failure. Physical devices/gamepads and touch movement/jump/shield gameplay
remain untested. There has not been a complete solo smoke rerun with this final
HUD revision; its targeted UI result is separate from the earlier solo result.

Grok supplied a startup/save-lifecycle patch through Crosswalk. Codex reviewed it
before integration and found an additional first-join regression: the map of
Player keys to sessions was iterated as if the keys were session records.
The corrected implementation reads session values, and the regression suite
executes the actual game script with injected engine-service fixtures.

## Automated coverage

The code/evidence commit `5988a20dc66225194e7b1c98557fef76f5be97ee` passed
[GitHub Actions run 46727913498](https://github.com/gavinmullis55-bit/Roblox-/actions/runs/46727913498).
This CI result is separate from the actual Studio observations recorded above.

Local checks on December 1 passed all four Luau suites, including 31 lifecycle
scenarios. Six production sources compiled; the Studio harness scripts also
compiled. The checks additionally cover display-pad clearance and the distinction
between newly earned completion and a previously completed saved profile.

Earlier integration checks passed six mocked publisher tests, reported no
profile/lifecycle analysis diagnostics, and passed Rojo build and
exact-source/package checks. These checks and the engine result above are
different kinds of evidence; neither establishes successful live publication.

- Official Luau 0.748 compiles all six production sources and runs portable rules,
  profile, lifecycle, and game-binding suites.
- Lifecycle tests inject DataStore failures, delays, player departures, and a
  deterministic scheduler into the real production modules.
- Game-binding tests use the actual `Game.server.lua` source with service fixtures.
  They are not Roblox-engine execution.
- The isolated `test.project.json` includes the real production sources and a
  Studio-only smoke harness. It starts the game Script disabled and enables it
  only for an unpublished Studio place. Test scripts are excluded from the
  default production project. See [harness instructions](../tests/studio/README.md).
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

- A full solo run with the final HUD, native continuous swipe behavior, physical
  phone/tablet and gamepad checks, and touch movement/jump/shield gameplay.
  Targeted landscape simulator layout and tap navigation passed as recorded above.
- Wider multiplayer/load and real-network behavior beyond the two local clients
  tested; visual collection/HUD acceptance and the configured player limit.
- Focused shield-damage, lightning-dodge, invalid-input, and mid-storm eligibility
  checks. The exact 75-coin bonus is now isolated by the zero-income storm test
  recorded above.
- Live Roblox DataStore semantics and persistence across rejoining.
- Public release/access, required audience/content settings, and successful live
  joining through the known game page for the newly created private experience.

See [PLAYTEST.md](PLAYTEST.md) for the full checklist and [PUBLISH.md](PUBLISH.md)
for the scoped publishing setup. No credentials belong in this public repository.
