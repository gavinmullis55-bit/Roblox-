-- Studio client smoke test using actual gameplay inputs and replicated State events.
-- It never writes character position, health, coins, pets, upgrades or server state.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() then return end
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local PPS=game:GetService("ProximityPromptService")
local GuiService=game:GetService("GuiService")
local player=Players.LocalPlayer
local config=require(script.Parent:WaitForChild("StormSmokeConfig"))
local PREFIX="[STORM_SMOKE][CLIENT "..player.Name.."]"
local started=os.clock()
local state,remote,world,humanoid,root
local stateEvents,hatchEvents,victoryEvents=0,0,0
local shown={}
local walking
local motionError
local connections={}
local camera=workspace.CurrentCamera
local originalCameraType=camera and camera.CameraType
local function record(kind,message)
 print(PREFIX.." "..kind.." "..message)
 script:SetAttribute("LastStep",message)
end
local function check(condition,message)
 if not condition then error(message,0) end
end
local function waitUntil(predicate,seconds,message)
 local deadline=os.clock()+seconds
 while os.clock()<deadline do
  check(os.clock()-started<config.TotalTimeoutSeconds,"global harness timeout")
  if motionError then error(motionError,0) end
  local result=predicate()
  if result then return result end
  task.wait(0.1)
 end
 error(message or "condition timed out",0)
end
local function healthy()
 local character=player.Character
 if not character then return false end
 local h=character:FindFirstChildOfClass("Humanoid")
 local r=character:FindFirstChild("HumanoidRootPart")
 if not h or not r or h.Health<=0 then return false end
 humanoid=h; root=r
 return true
end
local function samePets(a,b)
 for i=1,6 do if a[i]~=b[i] then return false end end
 return true
end
local function stopWalking()
 walking=nil
 if humanoid and humanoid.Parent and humanoid.Health>0 then humanoid:Move(Vector3.new(),false) end
end
local function walk(x,z,seconds)
 check(healthy(),"character died before walking")
 local character=player.Character
 walking=Vector3.new(x,root.Position.Y,z)
 waitUntil(function()
  check(player.Character==character and healthy(),"character died while walking")
  return Vector2.new(root.Position.X-x,root.Position.Z-z).Magnitude<2.1
 end,seconds or 25,"MoveTo failed to reach ("..x..", "..z..")")
 stopWalking()
 task.wait(0.2)
end
local function camp()
 walk(10,35)
 walk(10,7)
 walk(0,7)
end
local function orientAt(position)
 local c=workspace.CurrentCamera
 if c and healthy() then
  c.CameraType=Enum.CameraType.Scriptable
  c.CFrame=CFrame.lookAt(root.Position+Vector3.new(0,9,-14),position)
 end
end
local function hold(prompt,predicate,description)
 for attempt=1,3 do
  waitUntil(function() return prompt.Enabled end,18,"egg/prompt did not become available")
  check(healthy(),"character is not alive at prompt")
  orientAt(prompt.Parent.Position)
  check((root.Position-prompt.Parent.Position).Magnitude<=prompt.MaxActivationDistance,"bot is outside prompt activation range")
  -- InputHoldBegin/End are documented ProximityPrompt methods for custom client input.
  -- The resulting server State, not a local Triggered signal, proves the interaction.
  task.wait(0.4)
  waitUntil(function() return shown[prompt] end,4,"prompt did not become visible for client input")
  prompt:InputHoldBegin()
  task.wait(prompt.HoldDuration+0.35)
  prompt:InputHoldEnd()
  local deadline=os.clock()+3
  repeat
   if predicate() then return end
   task.wait(0.1)
  until os.clock()>=deadline
  record("RETRY",description.." attempt "..attempt.." did not yield server State")
 end
 error(description.." failed through public ProximityPrompt input; no bypass was used",0)
end
local function commonEgg()
 local egg=world:WaitForChild("Egg1",10)
 check(egg~=nil,"missing common egg")
 walk(10,35)
 walk(0,48)
 local before=#state.bag
 hold(egg:FindFirstChildOfClass("ProximityPrompt"),function() return #state.bag==before+1 end,"rescue common egg")
end
local function hatch()
 camp()
 local count=#state.bag
 local beforeRescues=state.rescues
 local beforeHatch=hatchEvents
 check(count>0,"hatch requires actual carried eggs")
 hold(world.Beacon:FindFirstChildOfClass("ProximityPrompt"),function()
  return #state.bag==0 and state.rescues==beforeRescues+count and hatchEvents>beforeHatch
 end,"hatch at camp")
end
local function buy(key)
 camp()
 local level=state.upgrades[key]
 local cost=state.costs[key]
 check(cost>0,"upgrade unexpectedly maxed")
 record("WAIT","earning "..cost.." coins for "..key.." from owned creatures")
 waitUntil(function() return state.coins>=cost end,150,"natural income did not fund "..key)
 task.wait(0.25)
 remote:FireServer("Buy",key)
 waitUntil(function() return state.upgrades[key]==level+1 end,5,key.." purchase not acknowledged")
 record("PASS",key.." upgrade purchased with earned coins")
end
local function shield()
 check(healthy(),"shield requires a living character")
 waitUntil(function() return state.shieldReady<=workspace:GetServerTimeNow() end,30,"shield cooldown did not finish")
 local previous=state.shieldReady
 task.wait(0.25); remote:FireServer("Shield")
 waitUntil(function()
  return state.shieldReady>previous and player.Character:FindFirstChild("StormShield")~=nil
 end,5,"shield State/effect did not activate")
 local expires=state.shieldReady-workspace:GetServerTimeNow()
 check(expires>12 and expires<=23,"shield cooldown outside expected purchased range")
end
local function snapshot()
 local pets,upgrades={},{}
 for i=1,6 do pets[i]=state.pets[i] end
 for key,level in pairs(state.upgrades) do upgrades[key]=level end
 return {pets=pets,upgrades=upgrades,coins=state.coins,rescues=state.rescues}
end
local function diagnoseHud(hud)
 local c=workspace.CurrentCamera
 record("DIAG","Camera.ViewportSize="..tostring(c and c.ViewportSize))
 local function properties(instance,names)
  local values={}
  for _,name in ipairs(names) do
   local ok,value=pcall(function() return instance[name] end)
   table.insert(values,name.."="..(ok and tostring(value) or "unavailable"))
  end
  record("DIAG",instance:GetFullName().." "..table.concat(values," "))
 end
 properties(hud,{"AbsolutePosition","AbsoluteSize","ScreenInsets","IgnoreGuiInset","SafeAreaCompatibility","ClipToDeviceSafeArea","DisplayOrder"})
 for _,screen in ipairs(player.PlayerGui:GetChildren()) do
  if screen:IsA("ScreenGui") then properties(screen,{"DisplayOrder","Enabled","AbsoluteSize"}) end
 end
 local ok,topLeft,bottomRight=pcall(function() return GuiService:GetGuiInset() end)
 record("DIAG","GuiService.GetGuiInset topLeft="..(ok and tostring(topLeft) or "unavailable").." bottomRight="..tostring(bottomRight))
 local canvas=hud.HUDCanvas
 properties(canvas,{"AbsolutePosition","AbsoluteSize","Position","Size","AnchorPoint","ClipsDescendants"})
 for _,child in ipairs(canvas:GetChildren()) do
  if child:IsA("GuiObject") then properties(child,{"AbsolutePosition","AbsoluteSize","Visible","AnchorPoint"}) end
 end
 for _,child in ipairs(hud:GetDescendants()) do
  if child:IsA("GuiButton") or child.Name=="ModalPanel" or child.Name=="PanelScroller" then
   properties(child,{"AbsolutePosition","AbsoluteSize","Visible"})
  end
  if child:IsA("TextLabel") or child:IsA("TextButton") then
   properties(child,{"TextFits","TextBounds","TextWrapped","AbsoluteSize"})
  end
 end
end
local function oneFullStorm()
 camp()
 if state.phase=="STORM" then
  record("WAIT","current storm must end before observing a complete storm")
  waitUntil(function() return state.phase=="CALM" end,45,"storm did not end")
 end
 record("WAIT","waiting for the real 110-second calm period; no timer acceleration")
 waitUntil(function() return state.phase=="STORM" end,125,"storm did not start")
 local cycle=state.cycle
 local beforeWins,beforeCoins=state.storms,state.coins
 check(healthy(),"not alive at storm start")
 local beforeHealth=humanoid.Health
 record("PASS","CALM -> STORM replicated (cycle "..cycle..")")
 waitUntil(function() return state.phase=="CALM" and state.cycle==cycle end,45,"storm did not return to calm")
 check(state.storms==beforeWins+1,"full storm did not award exactly one win")
 check(state.coins>=beforeCoins+75,"storm survival did not award 75 coins")
 check(healthy() and humanoid.Health>=beforeHealth,"camp did not protect the character")
 record("PASS","full 35-second storm survived; win and reward replicated")
end
local function rareEgg(id)
 camp()
 -- Finish the cooldown inside camp, before committing to the calm-period trip.
 waitUntil(function() return state.shieldReady<=workspace:GetServerTimeNow() end,30,"shield did not recharge at camp")
 -- Stay at camp until a round trip fits inside the current calm period.
 if state.phase~="CALM" or state.phaseEnd-workspace:GetServerTimeNow()<45 then
  if state.phase=="CALM" then waitUntil(function() return state.phase=="STORM" end,50,"expected storm did not begin") end
  waitUntil(function() return state.phase=="CALM" end,45,"expected storm did not end")
 end
 local egg=world:WaitForChild("Egg"..id,10)
 check(egg~=nil,"missing species egg "..id)
 local pos=egg.Position
 local direction=Vector3.new(pos.X,0,pos.Z).Unit
 -- Follow an outside arc, avoiding the solid camp pillars and beacon.
 -- These are ordinary MoveTo waypoints, not character position writes.
 local startAngle=math.atan2(7,48)
 local destinationAngle=math.atan2(pos.Z,pos.X)
 local delta=(destinationAngle-startAngle+math.pi)%(2*math.pi)-math.pi
 local steps=math.max(1,math.ceil(math.abs(delta)/(math.pi/8)))
 walk(48,7)
 for step=1,steps do
  local angle=startAngle+delta*step/steps
  walk(math.cos(angle)*48,math.sin(angle)*48)
 end
 local staging=Vector3.new(pos.X,0,pos.Z)-direction*22
 walk(staging.X,staging.Z)
 shield()
 local approach=Vector3.new(pos.X,0,pos.Z)-direction*7
 walk(approach.X,approach.Z,10)
 local before=#state.bag
 hold(egg:FindFirstChildOfClass("ProximityPrompt"),function() return #state.bag==before+1 end,"rescue species "..id)
 walk(staging.X,staging.Z,10)
 -- Return along the same clear outside arc.
 for step=steps,0,-1 do
  local angle=startAngle+delta*step/steps
  walk(math.cos(angle)*48,math.sin(angle)*48)
 end
 walk(48,7)
 walk(10,7)
 walk(0,7)
 local old=state.pets[id]
 hatch()
 check(state.pets[id]==old+1,"hatched species mismatch")
 record("PASS","species "..id.." collected through walking, shield and real prompts")
end

local function run()
 script:SetAttribute("Status","RUNNING")
 local gate=RS:WaitForChild("StormSmokeGate",15)
 check(gate and gate:GetAttribute("UnpublishedStudio")==true,"safe unpublished Studio bootstrap missing")
 check(game.PlaceId==0 and game.GameId==0,"refusing any published experience")
 remote=RS:WaitForChild("StormRemote",35)
 check(remote~=nil,"production gameplay remote did not start")
 table.insert(connections,remote.OnClientEvent:Connect(function(event,payload)
  if event=="State" then state=payload; stateEvents=stateEvents+1
  elseif event=="Hatch" then hatchEvents=hatchEvents+1
  elseif event=="Victory" then victoryEvents=victoryEvents+1 end
 end))
 table.insert(connections,PPS.PromptShown:Connect(function(prompt) shown[prompt]=true end))
 table.insert(connections,PPS.PromptHidden:Connect(function(prompt) shown[prompt]=nil end))
 task.wait(0.3); remote:FireServer("Sync")
 waitUntil(function() return state~=nil end,config.InitialStateTimeoutSeconds,"no authoritative State received")
 check(state.sessionOnly==true,"refusing gameplay tests with persistent DataStore session")
 world=workspace:WaitForChild("StormHatchers",10)
 local hud=player:WaitForChild("PlayerGui"):WaitForChild("StormHatchersHUD",10)
 check(world and hud and hud:FindFirstChild("HUDCanvas"),"actual world/HUD missing")
 waitUntil(healthy,20,"character did not spawn")
 waitUntil(function() return hud.HUDCanvas.AbsoluteSize.X>0 and hud.HUDCanvas.AbsoluteSize.Y>0 end,10,"HUD has no rendered dimensions")
 task.wait(0.5)
 diagnoseHud(hud)
 check(state.rescues==0 and state.coins==0 and #state.bag==0,"practice session did not start clean")
 record("PASS","actual Game, World, HUD, character and unsaved authoritative State initialized")
 -- MoveTo is applied after Roblox's normal input step, rather than changing movement speed/position.
 RunService:BindToRenderStep("StormSmokeWalk",Enum.RenderPriority.Input.Value+1,function()
  if walking and humanoid and humanoid.Parent and humanoid.Health>0 then
   local ok,err=pcall(function()
    humanoid:MoveTo(walking)
    local c=workspace.CurrentCamera
    if c and root and root.Parent then
     c.CameraType=Enum.CameraType.Scriptable
     c.CFrame=CFrame.lookAt(root.Position+Vector3.new(0,14,-22),root.Position)
    end
   end)
   if not ok then motionError=tostring(err) end
  end
 end)
 commonEgg()
 check(state.bag[1]==1,"carried common egg species was incorrect")
 waitUntil(function() return player.Character:FindFirstChild("CarriedEggs")~=nil end,5,"carried common egg model did not replicate")
 record("PASS","egg rescue and carried model replicated")
 hatch()
 check(state.pets[1]==1 and state.income==1 and state.coins>=25,"first hatch/income reward incorrect")
 record("PASS","hatch event, permanent creature, coin reward and income replicated")
 local balance=state.coins
 waitUntil(function() return state.coins>balance end,6,"passive coin income did not tick")
 record("PASS","passive income earned naturally")
 shield()
 task.wait(4.5)
 check(not player.Character:FindFirstChild("StormShield"),"shield effect did not expire")
 record("PASS","existing Shield remote activates and expires the real effect")
 for _=1,4 do commonEgg(); hatch() end
 check(state.pets[1]==5 and state.income==5,"five common creatures did not earn expected income")
 buy("Speed")
 waitUntil(function() return healthy() and humanoid.WalkSpeed==20 end,5,"Speed upgrade did not change humanoid speed")
 buy("Pack")
 check(state.capacity==2,"Pack upgrade did not increase capacity")
 commonEgg(); commonEgg()
 check(#state.bag==2,"upgraded pack did not carry two eggs")
 hatch()
 record("PASS","two-egg rescue/hatch works at upgraded capacity")
 buy("Shield")
 shield()
 local cooldown=state.shieldReady-workspace:GetServerTimeNow()
 check(cooldown<=19 and cooldown>14,"Shield upgrade did not reduce cooldown")
 task.wait(4.5)
 -- Die to the real map boundary while carrying an egg; no test damage or health writes.
 commonEgg()
 local retained=snapshot()
 local oldCharacter=player.Character
 local oldHumanoid=humanoid
 walking=Vector3.new(10,root.Position.Y,200)
 waitUntil(function() return oldHumanoid.Health<=0 end,25,"walking beyond map boundary did not cause death")
 walking=nil
 waitUntil(function() return state and #state.bag==0 end,5,"death did not clear carried eggs")
 waitUntil(function() return player.Character~=oldCharacter and healthy() end,20,"character did not respawn")
 waitUntil(function()
  return Vector2.new(root.Position.X,root.Position.Z+15).Magnitude<7
 end,8,"respawn did not return to camp")
 check(samePets(retained.pets,state.pets) and state.rescues==retained.rescues,"death lost hatched collection or rescue totals")
 check(state.coins>=retained.coins,"death lost earned coins")
 for key,value in pairs(retained.upgrades) do check(state.upgrades[key]==value,"death lost "..key) end
 record("PASS","real boundary death clears bag; respawn retains creatures, coins and upgrades")
 if config.FullCollection then for id=2,6 do rareEgg(id) end end
 oneFullStorm()
 while state.storms<config.RequiredTotalStorms do oneFullStorm() end
 if config.FullCollection and config.RequiredTotalStorms>=3 then
  waitUntil(function() return state.complete and victoryEvents>0 end,5,"full collection/three storms did not trigger Victory")
  record("PASS","all six creatures, three storms and real Victory event completed")
 end
 record("PASS","SUITE COMPLETE; State events="..stateEvents..", hatches="..hatchEvents..", storms="..state.storms.."; elapsed="..math.floor(os.clock()-started).."s")
 script:SetAttribute("Status","PASS")
end

local ok,err=xpcall(run,debug.traceback)
stopWalking()
RunService:UnbindFromRenderStep("StormSmokeWalk")
for _,connection in ipairs(connections) do connection:Disconnect() end
if workspace.CurrentCamera then
 workspace.CurrentCamera.CameraType=originalCameraType or Enum.CameraType.Custom
 if healthy() then workspace.CurrentCamera.CameraSubject=humanoid end
end
if not ok then
 script:SetAttribute("Status","FAIL")
 warn(PREFIX.." FAIL "..tostring(err))
end
