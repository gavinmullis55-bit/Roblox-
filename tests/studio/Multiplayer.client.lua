-- Two-client gameplay smoke test. No inventory, position, health, timer, or speed
-- writes. Test-only Coordination reports observations and synchronizes phases.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() or game.PlaceId~=0 or game.GameId~=0 then return end
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local PPS=game:GetService("ProximityPromptService")
local player=Players.LocalPlayer
local PREFIX="[STORM_MULTI][CLIENT "..player.Name.."]"
local started=os.clock()
local state,remote,gate,coordination,world,humanoid,root
local walking,motionError,lane
local shown,connections={},{}
local hatchEvents=0
local camera=workspace.CurrentCamera
local originalCameraType=camera and camera.CameraType
local function record(kind,message)
 print(PREFIX.." "..kind.." "..message)
 script:SetAttribute("LastStep",message)
end
local function check(condition,message) if not condition then error(message,0) end end
local function waitUntil(predicate,seconds,message)
 local deadline=os.clock()+seconds
 while os.clock()<deadline do
  check(os.clock()-started<180,"global two-client timeout")
  if motionError then error(motionError,0) end
  if gate and gate:GetAttribute("Status")=="FAIL" then error("coordinator failed: "..tostring(gate:GetAttribute("Error")),0) end
  local value=predicate()
  if value then return value end
  task.wait(0.03)
 end
 error(message or "condition timed out",0)
end
local function healthy()
 local c=player.Character
 local h=c and c:FindFirstChildOfClass("Humanoid")
 local r=c and c:FindFirstChild("HumanoidRootPart")
 if not h or not r or h.Health<=0 then return false end
 humanoid=h; root=r; return true
end
local function stopWalking()
 walking=nil
 if humanoid and humanoid.Parent and humanoid.Health>0 then humanoid:Move(Vector3.new(),false) end
end
local function walk(x,z)
 check(healthy(),"character died before walking")
 local c=player.Character
 walking=Vector3.new(x,root.Position.Y,z)
 waitUntil(function()
  check(c==player.Character and healthy(),"character died during walking")
  return Vector2.new(root.Position.X-x,root.Position.Z-z).Magnitude<1.5
 end,20,"MoveTo did not reach ("..x..", "..z..")")
 stopWalking(); task.wait(0.2)
end
local function orient(prompt)
 check(healthy(),"not alive at proximity prompt")
 local c=workspace.CurrentCamera
 c.CameraType=Enum.CameraType.Scriptable
 c.CFrame=CFrame.lookAt(root.Position+Vector3.new(0,9,-14),prompt.Parent.Position)
 check((root.Position-prompt.Parent.Position).Magnitude<=prompt.MaxActivationDistance,"outside prompt activation range")
 waitUntil(function() return prompt.Enabled and shown[prompt] end,15,"prompt unavailable or not visible")
end
local function hold(prompt,predicate,description)
 for attempt=1,3 do
  orient(prompt); task.wait(0.3)
  prompt:InputHoldBegin(); task.wait(prompt.HoldDuration+0.35); prompt:InputHoldEnd()
  local deadline=os.clock()+3
  repeat
   if predicate() then return end
   task.wait(0.05)
  until os.clock()>=deadline
  record("RETRY",description.." attempt "..attempt)
 end
 error(description.." did not produce authoritative State",0)
end
local function snapshot()
 local pets={}
 for i=1,6 do pets[i]=state.pets[i] end
 return {sessionOnly=state.sessionOnly,bag=#state.bag,coins=state.coins,pets=pets,rescues=state.rescues,income=state.income}
end
local function report(stage,extra)
 local payload=snapshot()
 if extra then for k,v in pairs(extra) do payload[k]=v end end
 coordination:FireServer(stage,payload)
end
local function waitPhase(phase,seconds)
 waitUntil(function() return gate:GetAttribute("Phase")==phase end,seconds or 35,"phase "..phase.." did not arrive")
end
local function hatch()
 walk(lane*10,35); walk(lane*10,7); walk(lane*5,5)
 local before=hatchEvents
 hold(world.Beacon:FindFirstChildOfClass("ProximityPrompt"),function()
  return #state.bag==0 and state.rescues==1 and hatchEvents>before
 end,"hatch carried common egg")
 check(state.pets[1]==1 and state.income==1 and state.coins>=25,"hatch rewards incorrect")
end
local function run()
 script:SetAttribute("Status","RUNNING")
 local bootstrapGate=RS:WaitForChild("StormSmokeGate",15)
 check(bootstrapGate and bootstrapGate:GetAttribute("UnpublishedStudio")==true,"unpublished Studio bootstrap missing")
 gate=RS:WaitForChild("StormMultiplayerGate",15)
 check(gate~=nil,"two-client coordinator missing")
 coordination=gate:WaitForChild("Coordination",10)
 remote=RS:WaitForChild("StormRemote",35)
 check(remote~=nil,"production gameplay remote missing")
 table.insert(connections,remote.OnClientEvent:Connect(function(event,payload)
  if event=="State" then state=payload
  elseif event=="Hatch" then hatchEvents=hatchEvents+1 end
 end))
 table.insert(connections,PPS.PromptShown:Connect(function(prompt) shown[prompt]=true end))
 table.insert(connections,PPS.PromptHidden:Connect(function(prompt) shown[prompt]=nil end))
 task.wait(0.3); remote:FireServer("Sync")
 waitUntil(function() return state~=nil end,50,"no authoritative State")
 check(state.sessionOnly==true,"persistent sessions are forbidden in this harness")
 check(#state.bag==0 and state.coins==0 and state.rescues==0,"practice session did not start clean")
 world=workspace:WaitForChild("StormHatchers",10)
 waitUntil(healthy,20,"character did not spawn")
 local hud=player:WaitForChild("PlayerGui"):WaitForChild("StormHatchersHUD",10)
 check(hud and hud:FindFirstChild("HUDCanvas"),"production HUD missing")
 RunService:BindToRenderStep("StormMultiplayerWalk",Enum.RenderPriority.Input.Value+1,function()
  if walking and humanoid and humanoid.Parent and humanoid.Health>0 then
   local ok,err=pcall(function()
    humanoid:MoveTo(walking)
    local c=workspace.CurrentCamera
    c.CameraType=Enum.CameraType.Scriptable
    c.CFrame=CFrame.lookAt(root.Position+Vector3.new(0,14,-22),root.Position)
   end)
   if not ok then motionError=tostring(err) end
  end
 end)
 report("Ready")
 record("WAIT","ready; waiting for second local client")
 waitPhase("Approach",90)
 waitUntil(function() return gate:GetAttribute("Player1")~=nil and gate:GetAttribute("Player2")~=nil end,4,"participant identities did not replicate")
 lane=gate:GetAttribute("Player1")==player.UserId and -1 or 1
 local otherId=gate:GetAttribute(lane==-1 and "Player2" or "Player1")
 local other=Players:GetPlayerByUserId(otherId)
 check(other and other~=player,"other client identity missing")
 local ownStats=player:WaitForChild("leaderstats",5)
 local otherStats=other:WaitForChild("leaderstats",5)
 check(ownStats~=otherStats,"both clients share one leaderstats container")
 walk(lane*10,35); walk(lane*5,49)
 local prompt=world.Egg1:FindFirstChildOfClass("ProximityPrompt")
 orient(prompt)
 report("Staged")
 waitUntil(function() return gate:GetAttribute("ContestAt")~=nil end,35,"contest timestamp missing")
 local contestAt=gate:GetAttribute("ContestAt")
 waitUntil(function() return workspace:GetServerTimeNow()>=contestAt end,8,"contest start did not arrive")
 check(healthy() and #state.bag==0,"not ready for contested egg")
 local holdStarted=workspace:GetServerTimeNow()
 prompt:InputHoldBegin(); task.wait(prompt.HoldDuration+0.35); prompt:InputHoldEnd()
 task.wait(1.5)
 report("Contest",{holdStarted=holdStarted})
 waitPhase("FirstHatch",10)
 waitUntil(function() return gate:GetAttribute("Winner")~=nil end,4,"winner identity did not replicate")
 local won=gate:GetAttribute("Winner")==player.UserId
 check(#state.bag==(won and 1 or 0),"coordinator winner disagrees with authoritative inventory")
 record("PASS",won and "won contested common egg" or "lost contest; no duplicate egg awarded")
 if won then hatch(); report("FirstHatch") end
 waitPhase("FirstIsolation",35)
 if won then
  check(state.pets[1]==1 and state.rescues==1 and state.income==1,"winner collection changed unexpectedly")
  check(otherStats.Rescues.Value==0,"loser incorrectly received winner's rescue")
 else
  check(#state.bag==0 and state.coins==0 and state.income==0 and state.rescues==0,"winner's rewards leaked into loser inventory")
  for i=1,6 do check(state.pets[i]==0,"winner's pet leaked into loser collection") end
  waitUntil(function() return otherStats.Rescues.Value==1 end,4,"winner's independent leaderstats missing")
 end
 report("FirstIsolation")
 waitPhase("SecondRescue",10)
 if not won then
  hold(prompt,function() return #state.bag==1 end,"loser rescue after shared cooldown")
  hatch(); report("SecondHatch")
 end
 waitPhase("Final",40)
 check(#state.bag==0 and state.rescues==1 and state.pets[1]==1 and state.income==1,"final collection not independent")
 local before=state.coins
 waitUntil(function() return state.coins>before end,6,"natural coin income did not tick")
 waitUntil(function() return ownStats.Rescues.Value==1 and otherStats.Rescues.Value==1 end,4,"replicated leaderstats not one rescue each")
 report("Final",{incomeGrew=true})
 waitUntil(function() return gate:GetAttribute("Status")=="PASS" end,10,"coordinator did not confirm all checks")
 record("PASS","SUITE COMPLETE; independent state, collection and income; elapsed="..math.floor(os.clock()-started).."s")
 script:SetAttribute("Status","PASS")
end
local ok,err=xpcall(run,debug.traceback)
stopWalking()
RunService:UnbindFromRenderStep("StormMultiplayerWalk")
for _,c in ipairs(connections) do c:Disconnect() end
if workspace.CurrentCamera then
 workspace.CurrentCamera.CameraType=originalCameraType or Enum.CameraType.Custom
 if healthy() then workspace.CurrentCamera.CameraSubject=humanoid end
end
if not ok then
 script:SetAttribute("Status","FAIL")
 warn(PREFIX.." FAIL "..tostring(err))
 if coordination then coordination:FireServer("Fail",{message=tostring(err)}) end
end
