-- Observer-only UI diagnostics. Included only by ui.project.json, never release.
-- It does not fire gameplay remotes, simulate input, move the camera/character,
-- change GUI input properties, or set CanvasPosition to manufacture a scroll.
local RunService=game:GetService("RunService")
local RS=game:GetService("ReplicatedStorage")
local Players=game:GetService("Players")
local UIS=game:GetService("UserInputService")
local GuiService=game:GetService("GuiService")
local StarterGui=game:GetService("StarterGui")
local PREFIX="[STORM_UI]"
local function report(kind,message)
 print(PREFIX.." "..kind.." "..message)
end
if not RunService:IsStudio() or game.PlaceId~=0 or game.GameId~=0 then
 warn(PREFIX.." REFUSED: use only an unpublished local Studio place")
 return
end
local gate=RS:WaitForChild("StormSmokeGate",35)
if not gate or gate:GetAttribute("UnpublishedStudio")~=true then
 warn(PREFIX.." REFUSED: unpublished Studio bootstrap missing")
 return
end
local player=Players.LocalPlayer
local Rules=require(RS:WaitForChild("StormRules"))
local remote=RS:WaitForChild("StormRemote",35)
local previousPhase,stormObservation
local function atCamp(character)
 if not character or player.Character~=character then return false end
 local root=character:FindFirstChild("HumanoidRootPart")
 local humanoid=character:FindFirstChildOfClass("Humanoid")
 return root and humanoid and humanoid.Health>0
  and math.max(math.abs(root.Position.X),math.abs(root.Position.Z))<=Rules.SafeRadius
end
local function skipStorm(reason)
 if stormObservation then report("STORM_SKIP",reason); stormObservation=nil end
end
RunService.Heartbeat:Connect(function()
 if stormObservation and not atCamp(stormObservation.character) then skipStorm("character left camp, died, or respawned") end
end)
if remote then remote.OnClientEvent:Connect(function(event,state)
 if event~="State" then return end
 if stormObservation then
  local observation=stormObservation
  if state.income~=0 or state.rescues~=observation.rescues or not state.sessionOnly then
   skipStorm("income, rescue count, or practice mode changed")
  elseif state.phase=="CALM" and state.cycle==observation.cycle then
   local coinsDelta=state.coins-observation.coins
   local winsDelta=state.storms-observation.storms
   if atCamp(observation.character) and coinsDelta==75 and winsDelta==1 then
    report("PASS","exact storm reward: coins "..observation.coins.." -> "..state.coins
     .." (+75), storms "..observation.storms.." -> "..state.storms
     .." (+1); income=0, rescues unchanged, alive at camp for observed cycle "..state.cycle)
   else
    report("STORM_FAIL","expected +75 coins/+1 storm; observed "..coinsDelta.."/"..winsDelta)
   end
   stormObservation=nil
  elseif state.phase~="STORM" or state.cycle~=observation.cycle or state.coins~=observation.coins then
   skipStorm("cycle or coin balance changed before the survival reward")
  end
 end
 if previousPhase=="CALM" and state.phase=="STORM" and state.sessionOnly
  and state.income==0 and atCamp(player.Character) then
  stormObservation={coins=state.coins,storms=state.storms,rescues=state.rescues,
   cycle=state.cycle,character=player.Character}
  report("STORM_OBSERVE","zero-income full-storm candidate started; coins="..state.coins..", storms="..state.storms)
 end
 previousPhase=state.phase
end) end
local playerGui=player:WaitForChild("PlayerGui")
local hud=playerGui:WaitForChild("StormHatchersHUD",35)
if not hud then warn(PREFIX.." FAIL: production HUD missing"); return end
local canvas=hud:WaitForChild("HUDCanvas",10)
local blocker=hud:WaitForChild("ModalBlocker",10)
local panel=blocker and blocker:WaitForChild("ModalPanel",10)
local body=panel and panel:WaitForChild("PanelScroller",10)
if not canvas or not blocker or not panel or not body then
 warn(PREFIX.." FAIL: named HUD elements missing"); return
end
local function read(object,key)
 local ok,value=pcall(function() return object[key] end)
 return ok and tostring(value) or ("UNAVAILABLE: "..key)
end
local function visible(object)
 local current=object
 while current and current~=playerGui do
  if current:IsA("GuiObject") and not current.Visible then return false end
  if current:IsA("ScreenGui") and not current.Enabled then return false end
  current=current.Parent
 end
 return true
end
local function describe(object)
 local text=object:GetFullName().." ["..object.ClassName.."]"
 for _,key in ipairs({"AbsolutePosition","AbsoluteSize","ZIndex","Visible","Active","InputSink","Interactable"}) do
  text=text.." "..key.."="..read(object,key)
 end
 if object:IsA("TextLabel") or object:IsA("TextButton") then
  text=text.." TextFits="..read(object,"TextFits").." TextBounds="..read(object,"TextBounds")
   .." Text="..string.format("%q",object.Text)
 end
 report("GUI",text)
end
local named={HUDCanvas=true,TopPanel=true,StatsPanel=true,MenuPanel=true,StatusLabel=true,
 ToastPanel=true,ModalBlocker=true,ModalPanel=true,PanelScroller=true,ObjectiveLabel=true}
local function snapshot(reason)
 report("SNAPSHOT",reason.." LastInput="..tostring(UIS:GetLastInputType()).." TouchEnabled="..tostring(UIS.TouchEnabled))
 local camera=workspace.CurrentCamera
 if camera then report("VIEWPORT",read(camera,"ViewportSize")) end
 local ok,topLeft,bottomRight=pcall(function() return GuiService:GetGuiInset() end)
 report("INSETS",ok and (tostring(topLeft).." / "..tostring(bottomRight)) or "unavailable")
 local listOK,listEnabled=pcall(function() return StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) end)
 report("PLAYER_LIST",listOK and tostring(listEnabled) or "unavailable")
 for _,screen in ipairs(playerGui:GetChildren()) do
  if screen:IsA("ScreenGui") then
   report("SCREEN",screen.Name.." DisplayOrder="..read(screen,"DisplayOrder").." Enabled="..read(screen,"Enabled")
    .." AbsolutePosition="..read(screen,"AbsolutePosition").." AbsoluteSize="..read(screen,"AbsoluteSize"))
  end
 end
 for _,key in ipairs({"ScreenInsets","IgnoreGuiInset","SafeAreaCompatibility","ClipToDeviceSafeArea"}) do
  report("HUD",key.."="..read(hud,key))
 end
 for _,object in ipairs(hud:GetDescendants()) do
  if object:IsA("GuiObject") and visible(object) and
   (named[object.Name] or object:IsA("GuiButton") or object:IsA("TextLabel")) then describe(object) end
 end
 local details={}
 for _,key in ipairs({"CanvasPosition","CanvasSize","AbsoluteCanvasSize","AbsoluteWindowSize","ScrollingEnabled",
  "ScrollingDirection","AutomaticCanvasSize","ScrollBarThickness","ElasticBehavior"}) do
  table.insert(details,key.."="..read(body,key))
 end
 report("SCROLLER",table.concat(details," "))
 report("FOCUS",GuiService.SelectedObject and GuiService.SelectedObject:GetFullName() or "nil")
end
local function hitTest(position)
 local ok,objects=pcall(function() return playerGui:GetGuiObjectsAtPosition(position.X,position.Y) end)
 if not ok then report("HITTEST","unavailable"); return end
 local names={}
 for i=1,math.min(10,#objects) do
  local object=objects[i]
  table.insert(names,object:GetFullName().."("..read(object,"InputSink")..")")
 end
 report("HITTEST",tostring(position).." => "..table.concat(names," > "))
end
local lastChange={}
local function inputTrace(source,phase,input,processed)
 local kind=input.UserInputType
 local motion=kind==Enum.UserInputType.MouseMovement
 if motion and not UIS:IsMouseButtonPressed(Enum.UserInputType.MouseButton1) then return end
 if phase=="changed" and kind~=Enum.UserInputType.MouseWheel then
  local key=source..tostring(kind)
  if os.clock()-(lastChange[key] or 0)<0.15 then return end
  lastChange[key]=os.clock()
 end
 report("INPUT",source.." "..phase.." "..tostring(kind).." Key="..tostring(input.KeyCode)
  .." Pos="..tostring(input.Position).." Delta="..tostring(input.Delta)
  .." Processed="..tostring(processed).." Canvas="..tostring(body.CanvasPosition))
 if source=="UIS" and (phase=="began" or kind==Enum.UserInputType.MouseWheel) then hitTest(input.Position) end
end
UIS.InputBegan:Connect(function(input,processed) inputTrace("UIS","began",input,processed) end)
UIS.InputChanged:Connect(function(input,processed) inputTrace("UIS","changed",input,processed) end)
UIS.InputEnded:Connect(function(input,processed) inputTrace("UIS","ended",input,processed) end)
UIS.LastInputTypeChanged:Connect(function(kind) report("LAST_INPUT",tostring(kind)) end)
for _,object in ipairs({blocker,panel,body}) do
 object.InputBegan:Connect(function(input) inputTrace(object.Name,"began",input) end)
 object.InputChanged:Connect(function(input) inputTrace(object.Name,"changed",input) end)
 object.InputEnded:Connect(function(input) inputTrace(object.Name,"ended",input) end)
end
for _,object in ipairs(hud:GetDescendants()) do
 if object:IsA("GuiButton") then
  object.Activated:Connect(function(input)
   report("ACTIVATED",object:GetFullName().." "..(input and tostring(input.UserInputType) or "nil"))
  end)
 end
end
body:GetPropertyChangedSignal("CanvasPosition"):Connect(function()
 report("SCROLL_CHANGED",tostring(body.CanvasPosition).." Focus="..(GuiService.SelectedObject and GuiService.SelectedObject:GetFullName() or "nil"))
end)
body:GetPropertyChangedSignal("CanvasSize"):Connect(function() report("CANVAS_SIZE",tostring(body.CanvasSize)) end)
GuiService:GetPropertyChangedSignal("SelectedObject"):Connect(function()
 report("FOCUS_CHANGED",GuiService.SelectedObject and GuiService.SelectedObject:GetFullName() or "nil")
end)
blocker:GetPropertyChangedSignal("Visible"):Connect(function()
 task.delay(0.15,function() snapshot("modal Visible="..tostring(blocker.Visible)) end)
end)
canvas:GetPropertyChangedSignal("AbsoluteSize"):Connect(function()
 task.delay(0.15,function() snapshot("canvas resized") end)
end)
task.wait(1)
snapshot("observer ready")
report("READY","manual UI input only; no gameplay/GUI state has been changed by this probe")
