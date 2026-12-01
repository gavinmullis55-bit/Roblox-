# Isolated Roblox-engine smoke test

This harness loads the real production Game, World, Rules, Profiles, Lifecycle and HUD. It does not replace gameplay logic or create test remotes.

## Build and run

From the repository root, build the separate project:

```powershell
.tools\rojo\rojo.exe build test.project.json -o dist/StormHatchers-Smoke.rbxlx
```

Open **StormHatchers-Smoke.rbxlx as a local unpublished file** in Studio, then use **Play / F5 with one client**. Do not publish it or connect it to a saved online experience. Do not provide manual movement input while the bot runs. Use Stop to abort.

The full default run naturally collects all six species and waits for at least three storm wins. Allow roughly 8–12 minutes. No timers are accelerated. The test-only `SmokeConfig.lua` can select `FullCollection=false` and `RequiredTotalStorms=1` for a shorter loop; that shorter run does not verify victory.

## Storage safety

The test project packages the unchanged production `StormGame` with `Disabled=true`. The only code enabling it is the test bootstrap, which refuses to run outside Studio or when either `game.PlaceId` or `game.GameId` is nonzero. An unpublished local place cannot access a live experience DataStore. The bot also requires the server's `State.sessionOnly=true` before acting. No Studio security settings are changed.

The default production project does not include these scripts, configuration or bootstrap.

## Inputs and evidence

- Real Humanoid `MoveTo` navigation after the normal client input render step; no CFrame/position, speed, health or inventory writes.
- Public [ProximityPrompt InputHoldBegin/InputHoldEnd](https://create.roblox.com/docs/reference/engine/classes/ProximityPrompt#InputHoldBegin) calls while in range and after the prompt becomes visible. These APIs are documented for custom client input; the harness still requires a subsequent server State change.
- Existing production `Buy` and `Shield` RemoteEvent actions.
- Death caused by walking over the actual island boundary, followed by normal server respawn.
- Actual CALM/STORM transitions, complete storm survival, rewards, and optional real Victory event.
- Production HUD existence and nonzero rendered canvas dimensions; this is not a complete visual/mobile/controller layout audit.

See [Humanoid MoveTo](https://create.roblox.com/docs/reference/engine/classes/Humanoid#MoveTo) for the movement API.

## Results

Client Output lines begin `[STORM_SMOKE][CLIENT ...]`:

- `PASS <step>` means that step was observed.
- `PASS SUITE COMPLETE ...` is the only full-run success marker.
- `FAIL <error/traceback>` means the test stopped without bypassing the failure.

The client script's `Status` attribute also becomes `PASS` or `FAIL`. Bootstrap `READY` only means the world and remote exist; it is not a pass.

The harness is compiled and packaged separately. It must actually run in Studio before any engine result is claimed. It does not verify live persistence, cross-server saves, multiplayer competition, touch input or gamepad input.
