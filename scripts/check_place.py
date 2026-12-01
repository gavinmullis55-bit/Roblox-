"""Check exact source and hierarchy in the generated Roblox XML package."""
from pathlib import Path
import base64
import xml.etree.ElementTree as ET

root = ET.parse("dist/StormHatchers.rbxlx").getroot()
expected = {
    "StormRules": ("ModuleScript", "src/Rules.lua", "ReplicatedStorage"),
    "StormProfiles": ("ModuleScript", "src/Profiles.lua", "ServerScriptService"),
    "StormLifecycle": ("ModuleScript", "src/Lifecycle.lua", "ServerScriptService"),
    "StormWorld": ("ModuleScript", "src/World.lua", "ServerScriptService"),
    "StormGame": ("Script", "src/Game.server.lua", "ServerScriptService"),
    "StormHUD": ("LocalScript", "src/HUD.client.lua", "StarterPlayerScripts"),
}
parents = {child: parent for parent in root.iter() for child in parent}
found = set()
for item in root.iter("Item"):
    props = item.find("Properties")
    if props is None:
        continue
    name = props.find("*[@name='Name']")
    if item.attrib["class"] in {"Script", "LocalScript", "ModuleScript"}:
        assert name is not None and name.text in expected, "Unexpected script in production place; test harnesses must stay isolated"
    if name is None or name.text not in expected:
        continue
    cls, path, parent_class = expected[name.text]
    assert item.attrib["class"] == cls, name.text
    assert parents[item].attrib["class"] == parent_class, name.text
    source = props.find("*[@name='Source']")
    assert source is not None, (name.text, [(x.tag, x.get("name")) for x in props])
    content = source.text or ""
    if source.tag == "BinaryString":
        content = base64.b64decode(content).decode()
    assert content.replace("\r\n", "\n") == Path(path).read_text().replace("\r\n", "\n"), f"Source mismatch: {name.text}"
    found.add(name.text)
assert found == set(expected), f"Missing scripts: {set(expected) - found}"
workspace = next(item for item in root.iter("Item") if item.get("class") == "Workspace")
destroy_height = workspace.find("Properties/*[@name='FallenPartsDestroyHeight']")
assert destroy_height is not None and float(destroy_height.text) == -65, "Place must set the restricted destroy-height property at build time"
print("PASS: Roblox XML hierarchy and all six script sources match the repository exactly")
