-- Only test.project.json includes this bootstrap. Production scripts stay unchanged.
local RunService=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local gameScript=script.Parent:WaitForChild("StormGame")
local PREFIX="[STORM_SMOKE][SERVER]"
local function fail(message)
 warn(PREFIX.." FAIL "..message)
 error(message,0)
end
if not RunService:IsStudio() then fail("Studio-only harness. StormGame remains disabled."); return end
if game.PlaceId~=0 or game.GameId~=0 then
 fail("Open the generated test file as an unpublished local place (PlaceId=0, GameId=0). Never publish this harness.")
 return
end
if not gameScript.Disabled then fail("Test project must package StormGame Disabled=true."); return end
local gate=Instance.new("Folder")
gate.Name="StormSmokeGate"
gate:SetAttribute("UnpublishedStudio",true)
gate.Parent=RS
print(PREFIX.." START unpublished Studio verified; enabling the unchanged production Game script.")
gameScript.Disabled=false
task.delay(35,function()
 if not workspace:FindFirstChild("StormHatchers") or not RS:FindFirstChild("StormRemote") then
  fail("Production startup did not create its world and remote within 35 seconds.")
 end
 print(PREFIX.." READY world and existing gameplay remote found. Await client PASS/FAIL; this is not a test pass.")
end)
