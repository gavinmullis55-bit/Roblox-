-- Player lifecycle with injected engine dependencies and retryable final saves.
-- Deadlines stop new retries/waits; an in-flight Roblox request cannot be cancelled.
local Lifecycle={}
Lifecycle.__index=Lifecycle
Lifecycle.LoadAttempts=3
Lifecycle.SaveAttempts=3
Lifecycle.FinalSaveAttempts=5
Lifecycle.ShutdownSeconds=25
Lifecycle.MinAutosaveBudget=3

function Lifecycle.openStore(service,name,log)
 local ok,store=pcall(function() return service:GetDataStore(name) end)
 if not ok or store==nil then
  if log then log("StormHatchers save service is unavailable: "..tostring(store)) end
  return nil
 end
 return store
end

-- env supplies Profiles, Rules, dataStore, serverToken, isStudio, guid, now,
-- clock, wait, spawn, kick, isPresent, onSession, onLeaving and warn.
function Lifecycle.new(env)
 return setmetatable({env=env,sessions=env.sessions or {},joining={},acquired={},departed={},orphans={},pending=0,shuttingDown=false},Lifecycle)
end
function Lifecycle:_gone(p)
 return self.departed[p]==true or self.shuttingDown or not self.env.isPresent(p)
end
function Lifecycle:_deadline(deadline)
 if self.shutdownDeadline and (not deadline or self.shutdownDeadline<deadline) then return self.shutdownDeadline end
 return deadline
end
function Lifecycle:_expired(deadline)
 deadline=self:_deadline(deadline)
 return deadline~=nil and self.env.clock()>=deadline
end
function Lifecycle:_wait(seconds,deadline)
 deadline=self:_deadline(deadline)
 if deadline then
  local remaining=deadline-self.env.clock()
  if remaining<=0 then return false end
  seconds=math.min(seconds,remaining)
 end
 self.env.wait(seconds)
 return not self:_expired(deadline)
end
function Lifecycle:_cleanup(p,s)
 if s.cleaned then return end
 s.cleaned=true
 local ok,err=pcall(self.env.onLeaving,p,s)
 if not ok then self.env.warn("StormHatchers session cleanup failed",tostring(err)) end
end

function Lifecycle:save(p,s,release,deadline)
 local env=self.env
 if s.sessionOnly then if release then s.closed=true end; return true end
 while s.saving do if not self:_wait(0.1,deadline) then return false end end
 if s.closed then return true end
 if self:_expired(deadline) then return false end
 s.saving=true
 local attempts=release and Lifecycle.FinalSaveAttempts or Lifecycle.SaveAttempts
 local success,reason=false,"unavailable"
 local ran,err=pcall(function()
  for attempt=1,attempts do
   if self:_expired(deadline) then reason="deadline"; break end
   local called,saved,detail=pcall(s.profile.save,s.profile,p.UserId,s.data,release)
   success=called and saved==true
   reason=called and detail or "unavailable"
   if success then break end
   if not called then env.warn("StormHatchers save request threw",tostring(saved)) end
   if reason=="lost" or reason=="version" or reason=="corrupt" then break end
   if attempt<attempts and not self:_wait(attempt,deadline) then reason="deadline"; break end
  end
 end)
 -- Always clear the serialization guard, including unexpected dependency errors.
 s.saving=false; s.lastSaveOk=success; s.saveReason=reason
 if not ran then success=false; s.lastSaveOk=false; env.warn("StormHatchers save failed",tostring(err)) end
 if success then s.lastSaveAt=env.now() end
 if release and success then s.closed=true; self.orphans[s]=nil end
 if not success then env.warn("StormHatchers save failed for user",p.UserId,reason) end
 return success
end

function Lifecycle:_finish(p,s,cleanup)
 s.closing=true
 if cleanup then self:_cleanup(p,s) end
 local ok=self:save(p,s,true)
 if self.sessions[p]==s then self.sessions[p]=nil end
 if not ok and not s.closed then self.orphans[s]=p end
 return ok
end

function Lifecycle:_join(p)
 local env=self.env
 local profile=env.dataStore and env.Profiles.new(env.dataStore,env.Rules,env.serverToken..":"..env.guid())
 local data,message,reason=nil,"Save service unavailable. Please rejoin shortly.","unavailable"
 if profile then
  for attempt=1,Lifecycle.LoadAttempts do
   local detail
   data,message,reason,detail=profile:load(p.UserId)
   if data then break end
   if detail then env.warn("StormHatchers load failed for user",p.UserId,detail) end
   if reason=="version" or reason=="corrupt" or self:_gone(p) then break end
   if attempt<Lifecycle.LoadAttempts and not self:_wait(attempt) then break end
  end
 end
 local sessionOnly=false
 if not data and env.isStudio then
  data=env.Rules.fresh(); sessionOnly=true
  env.warn("StormHatchers Studio unsaved mode:",message)
 end
 if not data then if not self:_gone(p) then env.kick(p,message) end; return end
 local s={profile=profile,data=data,sessionOnly=sessionOnly,lastSaveOk=not sessionOnly,lastSaveAt=env.now()}
 -- Retain a lease acquired before setup, so exceptions/departure can release it.
 self.acquired[p]=s
 if self:_gone(p) then self:_finish(p,s,false); return end
 self.sessions[p]=s
 env.onSession(p,s)
end

function Lifecycle:join(p)
 if self.sessions[p] or self.joining[p] or self.shuttingDown then return end
 self.joining[p]=true; self.pending=self.pending+1
 local ok,err=pcall(self._join,self,p)
 if not ok then
  self.env.warn("StormHatchers join failed for user",p.UserId,tostring(err))
  local s=self.acquired[p] or self.sessions[p]
  if s then self:_finish(p,s,true) end
  if not self:_gone(p) then self.env.kick(p,"Game setup failed. Please rejoin shortly.") end
 end
 self.acquired[p]=nil; self.joining[p]=nil; self.departed[p]=nil; self.pending=self.pending-1
end

function Lifecycle:leave(p)
 if self.joining[p] then self.departed[p]=true end
 local s=self.sessions[p]; if not s then return end
 self:_finish(p,s,true)
end

function Lifecycle:autosave()
 local env=self.env
 if self.shuttingDown then return 0 end
 if env.requestBudget and env.requestBudget()<Lifecycle.MinAutosaveBudget then return 0 end
 local started=0
 -- Retry departed players while this server still owns their lease, not only at shutdown.
 for s,p in pairs(self.orphans) do
  if s.closed then self.orphans[s]=nil
  elseif not s.saving and s.saveReason~="lost" and s.saveReason~="version" and s.saveReason~="corrupt" then
   started=started+1
   env.spawn(self.save,self,p,s,true)
  end
 end
 for p,s in pairs(self.sessions) do
  if not s.closing and not s.saving then started=started+1; env.spawn(self.save,self,p,s,false) end
 end
 return started
end

function Lifecycle:shutdown(seconds)
 local env=self.env
 self.shuttingDown=true
 self.shutdownDeadline=env.clock()+(seconds or Lifecycle.ShutdownSeconds)
 local remaining=0
 local visited={}
 local function run(p,s)
  if visited[s] then return end
  visited[s]=true; s.closing=true; remaining=remaining+1
  env.spawn(function()
   local ok,result=pcall(self.save,self,p,s,true,self.shutdownDeadline)
   if not ok then env.warn("StormHatchers shutdown save error",tostring(result)) end
   if not ok or not result then self.orphans[s]=p end
   remaining=remaining-1
  end)
 end
 for p,s in pairs(self.sessions) do run(p,s) end
 for s,p in pairs(self.orphans) do if not s.closed then run(p,s) end end
 while (remaining>0 or self.pending>0) and not self:_expired() do self:_wait(0.1) end
 if remaining>0 or self.pending>0 then return false end
 for _,s in pairs(self.sessions) do if not s.closed then return false end end
 for s in pairs(self.orphans) do if not s.closed then return false end end
 return true
end
return Lifecycle
