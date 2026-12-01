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
World.part=function() return instance("Part") end
local Profiles={}
local captured,lifecycle
local Lifecycle={openStore=function(service,name) return service:GetDataStore(name) end}
function Lifecycle.new(env)
 captured=env
 lifecycle={joined={},left={},autosaves=0,sessions=env.sessions}
 function lifecycle:join(p)
  if self.sessions[p] then return end
  table.insert(self.joined,p)
  local s={data=RealRules.fresh(),sessionOnly=true,lastSaveOk=true,lastSaveAt=clock}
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
assert(lifecycle.autosaves>0,"autosave worker must call Lifecycle")
assert(shutdownCallback,"BindToClose must be installed")
shutdownCallback(); assert(lifecycle.shutdownSeconds==25,"BindToClose must call Lifecycle shutdown")
print("PASS: actual Game.server bindings, two-player setup/slot reuse, modern budgets, closing-phase guards, autosave/shutdown routing (fixtures, not engine)")
