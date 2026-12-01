"""Validate the packaged place, without claiming a Roblox engine playtest."""
from pathlib import Path
import xml.etree.ElementTree as ET
root = ET.parse("dist/StormHatchers.rbxlx").getroot()
expected = {
    "StormRules": "ModuleScript",
    "StormProfiles": "ModuleScript",
    "StormWorld": "ModuleScript",
    "StormGame": "Script",
    "StormHUD": "LocalScript",
}
found = {}
for item in root.iter("Item"):
    props = item.find("Properties")
    if props is None:
        continue
    name = props.find("string[@name='Name']")
    if name is not None and name.text in expected:
        assert item.attrib["class"] == expected[name.text], name.text
        source = props.find("ProtectedString[@name='Source']")
        assert source is not None and source.text and len(source.text) > 500, name.text
        found[name.text] = True
assert set(found) == set(expected), f"Missing scripts: {set(expected) - set(found)}"
print("PASS: Roblox XML and all five executable script/module sources packaged")
