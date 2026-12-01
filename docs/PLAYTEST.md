# Roblox runtime acceptance checklist

These checks are **pending** until an authorized Roblox experience/engine is connected. Lua unit tests and Rojo packaging cannot verify rendering, physics, networking, touch layout, or live DataStores.

1. Start one client. Verify the camp, six trails, eggs, HUD, and tutorial appear without errors.
2. Reach the green egg in under 15 seconds, rescue it, return and hatch. Confirm the carried egg is visible and disappears after hatching.
3. Confirm coins increase, then buy all three upgrade types. Confirm capacity, speed, and shield cooldown changes.
4. Trigger a shield, stand near a sentinel, and verify no damage for four seconds, followed by normal damage.
5. Survive a full storm at camp. Verify one storm win and 75 coins. Join mid-storm or die during it: no win.
6. Remain outdoors during a storm. Verify red warning markers precede lightning and dodge movement avoids hits.
7. Die carrying eggs; carried eggs reset, owned creatures and earned coins remain. Respawn at camp and continue.
8. Collect all six and survive three storms. Confirm Storm Keeper celebration and continued gameplay.
9. Rejoin a published test server: verify save reload. Simulate save outage without replacing saved data. Rapidly rejoin; verify session lock retry is understandable.
10. Run two clients, contest the same egg, and ensure exactly one pickup. Each player must have their own inventory, HUD, rewards and displayed collection.
11. Verify server rejects out-of-range prompts, invalid upgrade names, rapid remote spam, and buying away from camp.
12. Test a narrow phone and landscape tablet: HUD, modal scaling, touch movement, jump and shield must remain usable.
13. Test gamepad: prompts, shield, UI navigation, and closing with B.
14. Verify more than 12 players cannot join through the experience configuration.
15. Confirm public audience, content maturity, supported devices, icon/thumbnail and start-place settings before release.
