"""Static wiring check (text-level only): Game.server.lua must route all profile/save
lifecycle work through the tested Lifecycle module and the place must ship it.
This does NOT execute Game.server.lua; that needs the Roblox engine."""
from pathlib import Path
import json

game = Path("src/Game.server.lua").read_text()
for needle in ('require(script.Parent:WaitForChild("StormLifecycle"))', "Lifecycle.openStore(DSS,",
               "Lifecycle.new({", "lifecycle:join(p)", "lifecycle:leave(p)", "lifecycle:autosave()",
               "lifecycle:shutdown("):
    assert needle in game, f"Game.server.lua is missing {needle!r}"
for forbidden in ("Profiles.new(", "DSS:GetDataStore(", "profile:load(", ":save(p.UserId"):
    assert forbidden not in game, f"Game.server.lua bypasses Lifecycle with {forbidden!r}"
assert "backupStore" not in game, "Server must not configure automatic save reset/recovery"
# PlayerRemoving must be connected before PlayerAdded so a leave during load is never missed.
assert game.index("Players.PlayerRemoving:Connect(function(p) lifecycle:leave(p)") < game.index("Players.PlayerAdded:Connect(function(p) lifecycle:join(p)")
project = json.loads(Path("default.project.json").read_text())
assert project["tree"]["ServerScriptService"]["StormLifecycle"]["$path"] == "src/Lifecycle.lua"
assert project["tree"]["Workspace"]["$properties"]["FallenPartsDestroyHeight"] == -65
assert "FallenPartsDestroyHeight" not in Path("src/World.lua").read_text()
print("PASS: Game.server.lua wiring and project mapping (static text check, not an engine run)")
