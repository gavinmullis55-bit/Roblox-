-- Execute the real Game.server.lua with injected service fixtures. This checks
-- its callbacks and registration (including setupSession), not Roblox rendering,
-- physics, networking, or the real DataStore. Lifecycle itself has separate tests.
local RealRules=dofile("src/Rules.lua")
local clock=0
local registrations={}
local function signal(name)
 local event={callbacks={}}
 function event:Connect(fn)
  table.insert(self.callbacks,fn)
  if name then table.insert(registrations,name) end
  return {Disconnect=function() end}
 end
 function event:Fire(...)
  for _,fn in ipairs(self.callbacks) do fn(...) end
 end
 return event
end
local remoteMessages={}
local function instance(class)
 local o={ClassName=class,Name=class,children={}}
 local methods={}
 function methods:FindFirstChild(name) return self.children[name] end
 function methods:Destroy()
  if self.Parent and self.Parent.children then self.Parent.children[self.Name]=nil end
  self.destroyed=true
 end
 setmetatable(o,{
  __index=function(self,key) return methods[key] or self.children[key] end,
  __newindex=function(self,key,value)
   rawset(self,key,value)
   if key=="Parent" and value and value.children then value.children[self.Name]=self end
  end,
 })
 if class=="RemoteEvent" then
  o.OnServerEvent=signal()
  function o:FireClient(player,event,payload)
   table.insert(remoteMessages,{player=player,event=event,payload=payload})
  end
 end
 return o
end
local Instance={new=instance}
local vectorMeta={}
local function vector(x,y,z) return setmetatable({X=x,Y=y,Z=z},vectorMeta) end
vectorMeta.__add=function(a,b) return vector(a.X+b.X,a.Y+b.Y,a.Z+b.Z) end
vectorMeta.__sub=function(a,b) return vector(a.X-b.X,a.Y-b.Y,a.Z-b.Z) end
vectorMeta.__index=function(v,key)
 if key=="Magnitude" then return math.sqrt(v.X*v.X+v.Y*v.Y+v.Z*v.Z) end
end
local Vector3={new=vector}
local Vector2={new=function(x,y) return vector(x,y,0) end}
local Color3={fromRGB=function(...) return {...} end}
local CFrame={new=function(...) return {...} end}
local Enum={DataStoreRequestType={StandardRead="StandardRead",StandardWrite="StandardWrite",UpdateAsync="UpdateAsync"}}
local Players={children={},PlayerAdded=signal("added"),PlayerRemoving=signal("removing")}
local function player(id)
 local p={UserId=id,DisplayName="Player"..id,Parent=Players,CharacterAdded=signal(),children={}}
 function p:FindFirstChild(name) return self.children[name] end
 function p:Kick(message) self.kicked=message end
 -- Player Instances do not expose arbitrary properties. This trap reproduces
 -- the slot-key regression that plain permissive Lua player tables miss.
 setmetatable(p,{__index=function(_,key)
  if key=="Character" then return nil end
  error(tostring(key).." is not a valid member of Player",0)
 end})
 return p
end
local existing=player(1)
function Players:GetPlayers() return {existing} end
local RS={children={}}
function RS:WaitForChild(name) return name end
local RunService={Heartbeat=signal()}
function RunService:IsStudio() return false end
local budgetRead,budgetWrite,budgetFails=8,5,false
local DSS={storeCalls=0}
function DSS:GetDataStore() self.storeCalls=self.storeCalls+1; return {} end
function DSS:GetRequestBudgetForRequestType(kind)
 if budgetFails then error("budget lookup unavailable") end
 if kind=="StandardRead" then return budgetRead end
 if kind=="StandardWrite" then return budgetWrite end
 error("Legacy/unknown budget category: "..tostring(kind))
end
local HttpService={}
function HttpService:GenerateGUID() return "fixture-guid" end
local Debris={AddItem=function() end}
local workspace={GetServerTimeNow=function() return clock end}
local warnings={}
local function warn(...) table.insert(warnings,{...}) end
local threads={}
local task={}
function task.spawn(fn,...)
 local co=coroutine.create(fn)
 local ok,delay=coroutine.resume(co,...); assert(ok,delay)
 table.insert(threads,{co=co,wake=clock+(delay or 0)})
end
function task.wait(seconds) return coroutine.yield(seconds or 0) end
function task.delay(seconds,fn)
 task.spawn(function() task.wait(seconds); fn() end)
end
local function advance(seconds)
 clock=clock+seconds
 for _,thread in ipairs(threads) do
  if coroutine.status(thread.co)=="suspended" and thread.wake<=clock then
   local ok,delay=coroutine.resume(thread.co); assert(ok,delay)
   thread.wake=clock+(delay or 0)
  end
 end
 RunService.Heartbeat:Fire(seconds)
end
local world={root=instance("Folder"),nests={},guards={},bank={Triggered=signal()},shop={Triggered=signal()}}
local World={build=function() return world end,label=function() end,setStorm=function() end}
World.part=function(parent,name,size,position)
 local part=instance("Part")
 part.Name=name; part.Size=size; part.Position=position; part.Parent=parent
 return part
end
World.pet=function() end
local Profiles={}
local savedProfiles={}
local captured,lifecycle
local Lifecycle={openStore=function(service,name) return service:GetDataStore(name) end}
function Lifecycle.new(env)
 captured=env
 lifecycle={joined={},left={},autosaves=0,sessions=env.sessions}
 function lifecycle:join(p)
  if self.sessions[p] then return end
  table.insert(self.joined,p)
  local s={data=savedProfiles[p.UserId] or RealRules.fresh(),sessionOnly=true,lastSaveOk=true,lastSaveAt=clock}
  self.sessions[p]=s
  env.onSession(p,s)
 end
 function lifecycle:leave(p)
  table.insert(self.left,p)
  local s=self.sessions[p]
  if s then s.closing=true; env.onLeaving(p,s); self.sessions[p]=nil end
 end
 function lifecycle:autosave() self.autosaves=self.autosaves+1 end
 function lifecycle:shutdown(seconds) self.shutdownSeconds=seconds end
 return lifecycle
end
local moduleValues={StormRules=RealRules,StormWorld=World,StormProfiles=Profiles,StormLifecycle=Lifecycle}
local function require(name) return assert(moduleValues[name],"unknown module "..name) end
local script={Parent={WaitForChild=function(_,name) return name end}}
local services={Players=Players,ReplicatedStorage=RS,RunService=RunService,DataStoreService=DSS,HttpService=HttpService,Debris=Debris}
local shutdownCallback
local game={JobId="fixture-job"}
function game:GetService(name) return assert(services[name],name) end
function game:BindToClose(fn) shutdownCallback=fn end

-- The runner inlines the entire real source here without changing its body.
dofile("src/Game.server.lua")

assert(registrations[1]=="removing" and registrations[2]=="added","removal must be bound before joins")
assert(lifecycle.joined[1]==existing,"existing player must run through lifecycle join")
local first=assert(lifecycle.sessions[existing])
assert(first.slot==0 and first.bag and first.remoteReady==0,"first setup must complete")
assert(existing.children.leaderstats and existing.children.leaderstats.Rescues,"actual setup creates leaderboard")
local second=player(2)
Players.PlayerAdded:Fire(second)
local secondSession=assert(lifecycle.sessions[second])
assert(secondSession.slot==1,"second player must receive a distinct slot")
local oldDisplay=first.display
Players.PlayerRemoving:Fire(existing)
assert(lifecycle.left[1]==existing and lifecycle.sessions[existing]==nil and oldDisplay.destroyed,"removal must invoke cleanup")
local third=player(3)
Players.PlayerAdded:Fire(third)
local closingSession=assert(lifecycle.sessions[third])
assert(closingSession.slot==0,"freed slot must be reusable")
assert(DSS.storeCalls==1,"only the primary store should be opened")
assert(captured.requestBudget()==5,"write budget must constrain UpdateAsync")
budgetRead,budgetWrite=2,9
assert(captured.requestBudget()==2,"read budget must constrain UpdateAsync")
budgetFails=true
assert(captured.requestBudget()==math.huge,"probe failure must not permanently disable saves")
budgetFails=false
assert(captured.isPresent(second) and captured.guid()=="fixture-guid")
captured.kick(second,"fixture kick"); assert(second.kicked=="fixture kick")
advance(4) -- Finish the startup notifications before testing closing-session silence.
local function aliveCharacter()
 local root={Position=vector(0,4,0)}
 local humanoid={Health=100}
 return {FindFirstChild=function() return root end,FindFirstChildOfClass=function() return humanoid end}
end
second.Character=aliveCharacter(); third.Character=aliveCharacter()
closingSession.closing=true; closingSession.stormEligible=true
local closingMessages=0
for _,message in ipairs(remoteMessages) do if message.player==third then closingMessages=closingMessages+1 end end
advance(RealRules.CalmSeconds)
assert(secondSession.stormEligible==true,"live player becomes eligible at storm start")
assert(closingSession.stormEligible==true,"closing session must not be mutated by storm start")
advance(RealRules.StormSeconds+1)
assert(secondSession.data.storms==1 and secondSession.data.coins==75,"live survivor gets one reward")
assert(closingSession.data.storms==0 and closingSession.data.coins==0 and closingSession.stormEligible==true,
 "phase transition must not mutate a session after its final-save snapshot")
local afterClosingMessages=0
for _,message in ipairs(remoteMessages) do if message.player==third then afterClosingMessages=afterClosingMessages+1 end end
assert(afterClosingMessages==closingMessages,"phase changes must not notify closing sessions")

local function victoryCount(p)
 local count=0
 for _,message in ipairs(remoteMessages) do
  if message.player==p and message.event=="Victory" then count=count+1 end
 end
 return count
end
local returning=player(4)
local completedProfile=RealRules.fresh()
for i in ipairs(RealRules.Species) do completedProfile.pets[i]=1 end
completedProfile.storms=3
assert(RealRules.complete(completedProfile))
savedProfiles[returning.UserId]=completedProfile
Players.PlayerAdded:Fire(returning)
advance(1)
assert(victoryCount(returning)==0,"a completed saved profile must not reopen the victory modal on rejoin")
assert(victoryCount(second)==0,"an unfinished session must not celebrate")
-- The live player earns the last required storm through the real phase callback.
for i in ipairs(RealRules.Species) do secondSession.data.pets[i]=1 end
secondSession.data.storms=2
advance(RealRules.CalmSeconds)
advance(RealRules.StormSeconds+1)
assert(RealRules.complete(secondSession.data) and victoryCount(second)==1,"new completion must celebrate once")
advance(1)
assert(victoryCount(second)==1 and victoryCount(returning)==0,"heartbeat must not replay either celebration")

-- Inspect actual display parts produced by setupSession for two full rings.
-- These clearance bounds come from World.lua: the 76-stud camp, six 10-stud
-- trails, 9-stud nests, and island surface at Y=1. This is geometry validation,
-- not a claim about rendered labels, trees, Roblox collision or streaming.
for id=5,25 do Players.PlayerAdded:Fire(player(id)) end
local pads={}
for _,session in pairs(lifecycle.sessions) do
 pads[session.slot+1]=assert(session.display:FindFirstChild("DisplayPad"))
end
assert(#pads==24,"fixture must cover slots 0 through 23")
local trailLengths={55,76,95,113,134,154}
for i,pad in ipairs(pads) do
 local pos=pad.Position
 local halfX,halfZ=pad.Size.X/2,pad.Size.Z/2
 assert(math.abs(pos.X)-halfX>39 or math.abs(pos.Z)-halfZ>39,
  "display must clear camp props and leave a one-stud gap from the camp")
 assert(math.abs(pos.Y-pad.Size.Y/2-1)<0.001,"display pad must sit on island ground")
 assert(math.abs(pos.X)+halfX<185 and math.abs(pos.Z)+halfZ<185,"display must stay on island")
 for trail,length in ipairs(trailLengths) do
  local angle=(trail-1)*math.pi/3
  local along=pos.X*math.sin(angle)+pos.Z*math.cos(angle)
  local extentAlong=halfX*math.abs(math.sin(angle))+halfZ*math.abs(math.cos(angle))
  if along+extentAlong>0 and along-extentAlong<length then
   local across=math.abs(pos.X*math.cos(angle)-pos.Z*math.sin(angle))
   local extentAcross=halfX*math.abs(math.cos(angle))+halfZ*math.abs(math.sin(angle))
   assert(across-extentAcross>6,"display must leave a one-stud gap beside each trail")
  end
  local nestX,nestZ=math.sin(angle)*length,math.cos(angle)*length
  assert(math.abs(pos.X-nestX)>halfX+5.5 or math.abs(pos.Z-nestZ)>halfZ+5.5,
   "display must leave a one-stud gap from each nest")
 end
 for j=1,i-1 do
  local other=pads[j]
  assert(math.abs(pos.X-other.Position.X)>(pad.Size.X+other.Size.X)/2+1
   or math.abs(pos.Z-other.Position.Z)>(pad.Size.Z+other.Size.Z)/2+1,
   "every active player needs a separate display with a one-stud gap")
 end
end
assert((pads[13].Position-pads[1].Position).Magnitude>10,"slot 12 must not wrap onto slot 0")
assert(lifecycle.autosaves>0,"autosave worker must call Lifecycle")
assert(shutdownCallback,"BindToClose must be installed")
shutdownCallback(); assert(lifecycle.shutdownSeconds==25,"BindToClose must call Lifecycle shutdown")
print("PASS: actual Game.server bindings, slot reuse and 24-pad clearance, completion/rejoin celebrations, modern budgets, closing-phase guards, autosave/shutdown routing (fixtures, not engine)")
