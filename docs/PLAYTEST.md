# Roblox runtime acceptance checklist

Storm Hatchers now exists as a private creator/collaborator cloud experience,
Universe ID `10780252905`, starting Place ID `119210337968856`, created under
`YTBanapple` on December 1, 2026. Its [game page](https://www.roblox.com/games/119210337968856)
is linked, but successful live joining is not yet verified.
The six-script production artifact was uploaded; Computer, Phone and Tablet
were selected, with VR and Console off. Live saving/rejoining and public access
remain pending. See [publication record](PUBLISH.md) for the artifact hash.

The isolated solo run **passed** in Studio 0.749.0.7491426 on December 1, 2026:
438 seconds, 476 State events, 11 hatches, all six species, and three storm wins.
[Engine evidence and executed-source hashes](../reports/engine-2026-12-01/solo.txt)
pin this result to the tested artifact. It used real movement/prompts and natural
progression in an unpublished, unsaved practice session.

The [separate two-client test](../reports/engine-2026-12-01/multiplayer.txt) also
passed: one winner for a contested egg, then independent progression for both
players. Both clients and the server emitted `PASS SUITE COMPLETE`. Roblox's
default ChatScript logged `CoreGuiChatConnections` registration errors outside
the game scripts; these did not block the asserted sequence.

A focused [zero-income storm observation](../reports/engine-2026-12-01/storm-reward.txt)
also **passed**: the same living character remained at camp for an entire
storm, with no passive income or rescue changes; the result was exactly +75
coins and +1 storm win. This is separate from final UI acceptance.

The final HUD passed [targeted Studio simulator UI checks](../reports/engine-2026-12-01/ui.txt):
landscape compact layout, actual Touch taps through every upgrade/creature card,
end clamping, closing, readable insufficient-funds feedback, and compact
player-list hiding with desktop restoration. The initial desktop camera
visibly faced the green common-egg trail. A full solo rerun with this final HUD,
physical devices/gamepad, continuous swipe and touch gameplay remain pending.
Portable Luau tests and Rojo packaging supplement the engine checks; they do not
establish rendering, input, or live DataStore behavior.

| Check | Status and remaining acceptance |
| --- | --- |
| Solo startup | **PASS** for actual world, HUD, character and authoritative practice State. The restricted destroy-height setter was fixed. The final desktop spawn camera visibly faces the green common-egg trail; targeted final HUD checks are recorded separately below. |
| First rescue and hatch | **PASS** for walking to the common egg, prompt rescue, replicated carried model, return/hatch, permanent creature, coin reward and passive income. Visually confirm the carried model disappears after hatch. |
| Three upgrade types | **PASS** for purchases funded by earned coins, increased movement speed, two-egg pack rescue/hatch, and reduced shield cooldown. |
| Shield protection | **PARTIAL**: activation and four-second expiry passed. Still verify sentinel damage is prevented during the shield and resumes afterward. |
| Storm survival | **PARTIAL**: full CALM → STORM → CALM transition and camp survival passed. Still verify mid-storm join/death receives no win. |
| Exact storm bonus | **PASS**: a separate full storm with zero passive income and unchanged rescues awarded exactly 75 coins (0 → 75) and one win (0 → 1); the same character stayed alive at camp throughout. [Executed-artifact evidence](../reports/engine-2026-12-01/storm-reward.txt). |
| Outdoor storm hazards | **PENDING**: verify lightning warning markers appear before strikes and moving out of danger avoids damage. |
| Death and respawn | **PASS**: walking beyond the real island boundary caused death; carried eggs cleared; creatures, earned coins, upgrades and rescue totals remained; normal respawn returned the character to camp. |
| Completion | **PASS** for collecting all six species, reaching three storm wins, and receiving the real Victory event. Continue manual gameplay after dismissing the celebration. Saved-profile rejoin celebration behavior has fixture coverage, not live-save engine coverage. |
| Live persistence | **PENDING**: rejoin a published test server, verify reload, simulate an outage without replacing saved data, and check rapid-rejoin session-lock feedback. |
| Two clients | **PASS** for two local clients: simultaneous prompt holds awarded exactly one egg; the loser stayed empty; after the real cooldown both rescued/hatched with independent coins, pets, income and leaderstats, and distinct display slots. Full HUD/display visual acceptance, larger player counts and real-network latency remain pending. |
| Invalid input | **PENDING in engine**: out-of-range prompts, invalid upgrade names, remote spam and buying away from camp must be rejected. Portable tests do not replace these checks. |
| Phone/tablet UI | **PARTIAL**: final HUD passed Studio iPhone 17 Pro and iPhone 7 landscape layout checks. Actual simulated Touch taps on UP/DOWN reached all three upgrades and all six creatures, clamped at list ends, and Close worked. Unaffordable purchase feedback was readable; modal controls appeared above TouchGui; compact PlayerList stayed hidden and restored on desktop. Native continuous swipe, physical devices, broader tablet sizes and touch movement/jump/shield gameplay remain unverified. The automation's instantaneous drag does not establish a swipe failure. [UI evidence](../reports/engine-2026-12-01/ui.txt). |
| Gamepad | **PENDING**: prompts, shield, selection navigation, scrolling to focused controls, and B to close. |
| Experience capacity | **PENDING**: verify the owned experience configuration limits the server to 12 players. |
| Release settings | **PARTIAL**: new private creator/collaborator experience created, Universe ID `10780252905`, starting Place ID `119210337968856`; Studio logged `PublishSuccessful`. Production place uploaded; Computer/Phone/Tablet selected, VR/Console off. Public audience/access, content ratings, icon/thumbnail and successful live joining through the known game page remain pending. |

To reproduce the solo test, follow the
[isolated harness instructions](../tests/studio/README.md). Only
`PASS SUITE COMPLETE` is a full smoke success marker. A shorter configured run
does not establish the full collection/Victory result.
