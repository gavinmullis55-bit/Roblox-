local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local RunService=game:GetService("RunService")
local DSS=game:GetService("DataStoreService")
local HttpService=game:GetService("HttpService")
local Debris=game:GetService("Debris")
local Rules=require(RS:WaitForChild("StormRules"))
local World=require(script.Parent:WaitForChild("StormWorld"))
local Profiles=require(script.Parent:WaitForChild("StormProfiles"))
local Lifecycle=require(script.Parent:WaitForChild("StormLifecycle"))
local remote=Instance.new("RemoteEvent"); remote.Name="StormRemote"; remote.Parent=RS
local world=World.build(Rules)
local sessions={}
local phase="CALM"
local phaseEnd=workspace:GetServerTimeNow()+Rules.CalmSeconds
local cycle=0
-- Unpublished Studio places can throw before any profile request is made.
local dataStore=Lifecycle.openStore(DSS,"StormHatchers_v1",warn)
local serverToken=game.JobId~="" and game.JobId or HttpService:GenerateGUID(false)
local function now() return workspace:GetServerTimeNow() end
local function notify(p,text) remote:FireClient(p,"Toast",text) end
local function living(p)
 local c=p.Character
 local h=c and c:FindFirstChildOfClass("Humanoid")
 local root=c and c:FindFirstChild("HumanoidRootPart")
 if h and root and h.Health>0 then return root,h end
 return nil,nil
end
local function near(p,position,distance)
 local root=living(p)
 return root and (root.Position-position).Magnitude<=distance
end
local function safe(root)
 return math.max(math.abs(root.Position.X),math.abs(root.Position.Z))<=Rules.SafeRadius
end
local function refreshSpeed(p,s)
 local _,h=living(p)
 if h then h.WalkSpeed=Rules.speed(s.data)-(#s.bag>0 and 2 or 0) end
end
local function state(p)
 local s=sessions[p]; if not s then return end
 local costs={}
 for key in pairs(Rules.Upgrades) do costs[key]=Rules.cost(s.data,key) or -1 end
 remote:FireClient(p,"State",{
  coins=s.data.coins,pets=s.data.pets,upgrades=s.data.upgrades,storms=s.data.storms,
  rescues=s.data.rescues,bag=s.bag,capacity=Rules.capacity(s.data),income=Rules.income(s.data),
  phase=phase,phaseEnd=phaseEnd,cycle=cycle,costs=costs,shieldReady=s.shieldReady,
  complete=Rules.complete(s.data),saved=s.lastSaveOk,sessionOnly=s.sessionOnly
 })
 local leader=p:FindFirstChild("leaderstats")
 if leader then leader.Rescues.Value=s.data.rescues; leader.Storms.Value=s.data.storms end
end
local function refreshCarry(p,s)
 if s.carryModel then s.carryModel:Destroy(); s.carryModel=nil end
 local root=living(p); if not root or #s.bag==0 then return end
 local model=Instance.new("Model"); model.Name="CarriedEggs"; model.Parent=p.Character; s.carryModel=model
 for n,id in ipairs(s.bag) do
  local egg=Instance.new("Part"); egg.Name="Egg"; egg.Size=Vector3.new(1.2,1.6,1.2)
  egg.Shape=Enum.PartType.Ball; egg.Color=Color3.fromRGB(unpack(Rules.Species[id].color))
  egg.Anchored=false; egg.Massless=true; egg.CanCollide=false; egg.CanTouch=false; egg.CanQuery=false
  egg.CFrame=root.CFrame*CFrame.new((n-1)*1.3-(#s.bag-1)*0.65,1.6,1.4); egg.Parent=model
  local weld=Instance.new("WeldConstraint"); weld.Part0=root; weld.Part1=egg; weld.Parent=egg
 end
end
local function trustedMovement(p,s)
 local root=living(p)
 if not root or not s.movement or not s.trustedPosition then return false end
 if Rules.validateMovement(s.movement,root.Position.X,root.Position.Z,now(),Rules.speed(s.data)) then
  s.trustedPosition=root.Position
  return true
 end
 -- Reject before rewards; put the character back at the last trusted sample.
 root.CFrame=CFrame.new(s.trustedPosition)
 root.AssemblyLinearVelocity=Vector3.new(0,0,0)
 s.bag={}; refreshCarry(p,s); refreshSpeed(p,s)
 return false
end
local function displayPets(p,s)
 if s.display then s.display:Destroy() end
 local folder=Instance.new("Folder"); folder.Name="Collection_"..p.UserId; folder.Parent=world.root; s.display=folder
 local slot=s.slot
 -- Keep displays outside the camp and between its six radial trails. Extra
 -- players receive a new ring instead of sharing an existing player's pad.
 local angle=(slot%12)*math.pi/6+math.pi/12
 local radius=62+math.floor(slot/12)*20
 local center=Vector3.new(math.sin(angle)*radius,2.2,math.cos(angle)*radius)
 local pad=World.part(folder,"DisplayPad",Vector3.new(9,0.4,7),center-Vector3.new(0,1,0),Color3.fromRGB(57,84,97))
 World.label(pad,p.DisplayName.."'s creatures",Vector3.new(0,5,0),180)
 for i,species in ipairs(Rules.Species) do
  if s.data.pets[i]>0 then
   World.pet(folder,species,center+Vector3.new(((i-1)%3-1)*2.7,0.5,math.floor((i-1)/3)*3-1.5),0.65)
  end
 end
end
local function damage(p,amount)
 local s=sessions[p]; if not s or s.closing or now()<s.shieldEnd then return end
 local _,h=living(p); if h then h:TakeDamage(amount) end
end
for id,nest in ipairs(world.nests) do
 nest.prompt.Triggered:Connect(function(p)
  local s=sessions[p]
  if not s or s.closing or not trustedMovement(p,s) or not near(p,nest.part.Position,12) or now()<s.actionReady then return end
  s.actionReady=now()+0.4
  if now()<nest.ready then return end
  if #s.bag>=Rules.capacity(s.data) then notify(p,"Pack full! Return to the glowing camp beacon."); return end
  table.insert(s.bag,id); nest.ready=now()+7
  nest.part.Transparency=0.8; nest.prompt.Enabled=false
  refreshCarry(p,s); refreshSpeed(p,s); state(p)
  notify(p,Rules.Species[id].name.." egg rescued! Bring it to camp.")
 end)
end
world.bank.Triggered:Connect(function(p)
 local s=sessions[p]
 if not s or s.closing or not trustedMovement(p,s) or not near(p,world.bank.Parent.Position,12) then return end
 if #s.bag==0 then notify(p,"Follow a sandy trail to an egg, then bring it here."); return end
 local names={}
 for _,id in ipairs(s.bag) do table.insert(names,Rules.Species[id].name) end
 local earned=Rules.reward(s.data,s.bag)
 s.bag={}; refreshCarry(p,s); refreshSpeed(p,s); displayPets(p,s); state(p)
 remote:FireClient(p,"Hatch",{text=table.concat(names,", "),coins=earned})
end)
world.shop.Triggered:Connect(function(p)
 if sessions[p] and near(p,world.shop.Parent.Position,12) then remote:FireClient(p,"Shop") end
end)
remote.OnServerEvent:Connect(function(p,action,arg)
 local s=sessions[p]; if not s or s.closing or type(action)~="string" then return end
 if now()<s.remoteReady then return end
 s.remoteReady=now()+0.15
 if action=="Sync" then state(p)
 elseif action=="Buy" then
  if type(arg)~="string" or not Rules.Upgrades[arg] then return end
  local root=living(p)
  if not root or not trustedMovement(p,s) or not safe(root) then notify(p,"Return to camp to buy upgrades."); return end
  local bought,message=Rules.buy(s.data,arg)
  notify(p,message)
  if bought then refreshSpeed(p,s); state(p) end
 elseif action=="Shield" then
  local root=living(p)
  if not root or now()<s.shieldReady then return end
  s.shieldEnd=now()+4; s.shieldReady=now()+Rules.shieldCooldown(s.data)
  local ff=Instance.new("ForceField"); ff.Name="StormShield"; ff.Parent=p.Character; Debris:AddItem(ff,4)
  notify(p,"Shield active for 4 seconds!"); state(p)
 end
end)
local function onCharacter(p,c)
 local s=sessions[p]; if not s then return end
 local h=c:WaitForChild("Humanoid",15)
 local root=c:WaitForChild("HumanoidRootPart",15)
 if not h or not root or p.Character~=c then return end
 s.bag={}; s.shieldEnd=now()+3
 s.deaths=s.deaths+1; s.stormEligible=false
 root.CFrame=CFrame.lookAt(Vector3.new(0,6,-15),Vector3.new(0,6,55))
 s.trustedPosition=root.Position
 s.movement=Rules.newMovement(root.Position.X,root.Position.Z,now())
 h.WalkSpeed=Rules.speed(s.data); h.UseJumpPower=true; h.JumpPower=50
 h.Died:Connect(function()
  if sessions[p]~=s then return end
  s.bag={}; s.stormEligible=false; refreshCarry(p,s); state(p)
  notify(p,"You dropped your carried eggs. Hatched creatures and coins are safe!")
 end)
 state(p)
end
local function setupSession(p,s)
 -- Called by Lifecycle once the profile is loaded (or Studio unsaved mode was chosen).
 local occupied={}
 for _,other in pairs(sessions) do if other.slot~=nil then occupied[other.slot]=true end end
 local slot=0; while occupied[slot] do slot=slot+1 end
 s.bag={}; s.slot=slot; s.actionReady=0; s.remoteReady=0; s.shieldReady=0; s.shieldEnd=0
 s.deaths=0; s.stormEligible=false
 -- Celebrate a newly earned completion, not an already completed saved profile.
 s.celebrated=Rules.complete(s.data)
 local stats=Instance.new("Folder"); stats.Name="leaderstats"; stats.Parent=p
 for _,name in ipairs({"Rescues","Storms"}) do local v=Instance.new("IntValue"); v.Name=name; v.Parent=stats end
 p.CharacterAdded:Connect(function(c) onCharacter(p,c) end)
 if p.Character then task.spawn(onCharacter,p,p.Character) end
 displayPets(p,s); state(p)
 task.delay(3,function()
  if sessions[p]==s then notify(p,"Rescue a green Mossbun egg, hatch it at camp, then earn coins every second!"); state(p) end
 end)
end
local lifecycle=Lifecycle.new({
 Profiles=Profiles,Rules=Rules,dataStore=dataStore,serverToken=serverToken,
 isStudio=RunService:IsStudio(),sessions=sessions,
 guid=function() return HttpService:GenerateGUID(false) end,
 now=now,clock=os.clock,wait=task.wait,spawn=task.spawn,warn=warn,
 kick=function(p,message) p:Kick(message) end,
 isPresent=function(p) return p.Parent==Players end,
 onSession=setupSession,
 onLeaving=function(_,s) if s.display then s.display:Destroy() end end,
 requestBudget=function()
  -- UpdateAsync spends both modern standard read and write budgets.
  local ok,budget=pcall(function()
   return math.min(DSS:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardRead),
    DSS:GetRequestBudgetForRequestType(Enum.DataStoreRequestType.StandardWrite))
  end)
  return ok and budget or math.huge
 end,
})
-- Connect PlayerRemoving first so no leave can be missed while joins are still loading.
Players.PlayerRemoving:Connect(function(p) lifecycle:leave(p) end)
Players.PlayerAdded:Connect(function(p) lifecycle:join(p) end)
for _,p in ipairs(Players:GetPlayers()) do task.spawn(lifecycle.join,lifecycle,p) end
local function lightning(position)
 local marker=World.part(world.root,"LightningWarning",Vector3.new(12,0.18,12),Vector3.new(position.X,1.3,position.Z),Color3.fromRGB(255,100,99),Enum.Material.Neon)
 marker.CanCollide=false; marker.Transparency=0.35
 World.label(marker,"MOVE!",Vector3.new(0,2,0),100)
 task.delay(1.8,function()
  if not marker.Parent then return end
  marker:Destroy()
  if phase~="STORM" then return end
  local flash=World.part(world.root,"Lightning",Vector3.new(1.5,80,1.5),Vector3.new(position.X,40,position.Z),Color3.fromRGB(225,238,255),Enum.Material.Neon)
  flash.CanCollide=false; Debris:AddItem(flash,0.25)
  for p in pairs(sessions) do
   local root=living(p)
   if root and not safe(root) and Vector2.new(root.Position.X-position.X,root.Position.Z-position.Z).Magnitude<7 then damage(p,32) end
  end
 end)
end
local tickAccumulator=0
local hitReady={}
RunService.Heartbeat:Connect(function(dt)
 local t=now()
 -- Sample every Heartbeat, not only once per income/weather tick.
 for p,s in pairs(sessions) do
  if not s.closing then trustedMovement(p,s) end
 end
 for _,guard in ipairs(world.guards) do
  guard.angle=guard.angle+dt*guard.speed
  guard.part.Position=guard.center+Vector3.new(math.cos(guard.angle)*10,3,math.sin(guard.angle)*10)
  for p,s in pairs(sessions) do
   if not s.closing and near(p,guard.part.Position,5) and t>(hitReady[p] or 0) then
    hitReady[p]=t+1; damage(p,18)
   end
  end
 end
 tickAccumulator=tickAccumulator+dt
 if tickAccumulator<1 then return end
 local elapsed=tickAccumulator; tickAccumulator=0
 if t>=phaseEnd then
  if phase=="CALM" then
   phase="STORM"; cycle=cycle+1; phaseEnd=t+Rules.StormSeconds
   for p,s in pairs(sessions) do
    if not s.closing then
     s.stormEligible=living(p)~=nil
     notify(p,"STORM INCOMING! Shelter at camp or dodge the red lightning marks.")
    end
   end
  else
   phase="CALM"; phaseEnd=t+Rules.CalmSeconds
   for p,s in pairs(sessions) do
    if not s.closing then
     if s.stormEligible and living(p) then
      s.data.storms=s.data.storms+1; s.data.coins=math.min(Rules.MaxCoins,s.data.coins+75)
      notify(p,"Storm survived! +75 coins")
     end
     s.stormEligible=false
    end
   end
  end
  World.setStorm(phase=="STORM")
 end
 for _,nest in ipairs(world.nests) do
  if nest.ready>0 and t>=nest.ready then
   nest.ready=0; nest.part.Transparency=0; nest.prompt.Enabled=true
  end
 end
 for p,s in pairs(sessions) do
  if not s.closing then
   s.data.coins=math.min(Rules.MaxCoins,s.data.coins+Rules.income(s.data)*math.min(2,math.floor(elapsed)))
   local root=living(p)
   if root then
    if root.Position.Y< -3 or math.abs(root.Position.X)>188 or math.abs(root.Position.Z)>188 then damage(p,100) end
    if phase=="STORM" and not safe(root) then
     damage(p,2)
     if math.floor(t)%4==0 then lightning(root.Position) end
    end
   end
   if Rules.complete(s.data) and not s.celebrated then
    s.celebrated=true; remote:FireClient(p,"Victory")
   end
   if not s.sessionOnly and t-s.lastSaveAt>120 and not s.lastSaveOk then
    s.closing=true
    p:Kick("Saving is unavailable. Your session was stopped to protect your last saved progress. Please rejoin shortly.")
   end
   state(p)
  end
 end
end)
task.spawn(function()
 while true do
  task.wait(45)
  lifecycle:autosave()
 end
end)
game:BindToClose(function() lifecycle:shutdown(25) end)
Players.PlayerRemoving:Connect(function(p) hitReady[p]=nil end)
