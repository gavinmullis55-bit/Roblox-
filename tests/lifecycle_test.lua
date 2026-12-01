-- Runs the real src/Lifecycle.lua + src/Profiles.lua + src/Rules.lua under a deterministic
-- cooperative scheduler (virtual clock, coroutines). Only the DataStore, Player objects and
-- task library are simulated; no Roblox engine is involved.
local Rules=dofile("src/Rules.lua")
local RealProfiles=dofile("src/Profiles.lua")
local Lifecycle=dofile("src/Lifecycle.lua")

local clock,entries,current=1000,{},nil
local function resume(entry,...)
 local previous=current
 current=entry
 local ok,err=coroutine.resume(entry.co,...)
 current=previous
 if not ok then error(err,0) end
end
local function spawn(fn,...)
 local entry={co=coroutine.create(fn),wake=clock}
 entries[#entries+1]=entry
 resume(entry,...)
end
local function wait(seconds)
 assert(current,"wait outside scheduler")
 current.wake=clock+(seconds or 0)
 coroutine.yield()
end
local function drain()
 for _=1,100000 do
  local nextEntry
  for _,e in ipairs(entries) do
   if coroutine.status(e.co)=="suspended" and (not nextEntry or e.wake<nextEntry.wake) then nextEntry=e end
  end
  if not nextEntry then entries={}; return end
  if nextEntry.wake>clock then clock=nextEntry.wake end
  resume(nextEntry)
 end
 error("scheduler did not settle")
end
local function scenario(name,body)
 clock,entries=1000,{}
 spawn(body)
 drain()
 print("  ok  "..name)
end
local function deepcopy(v)
 if type(v)~="table" then return v end
 local c={}; for k,x in pairs(v) do c[k]=deepcopy(x) end; return c
end
local function same(a,b)
 if type(a)~=type(b) then return false end
 if type(a)~="table" then return a==b end
 for k,v in pairs(a) do if not same(v,b[k]) then return false end end
 for k in pairs(b) do if a[k]==nil then return false end end
 return true
end
local function newStore()
 local st={data={},calls=0,setCalls=0,latency=0.2,fail=nil,setFail=nil,writes={}}
 function st:UpdateAsync(key,fn)
  self.calls=self.calls+1
  local n=self.calls
  if self.latency>0 then wait(self.latency) end
  if self.fail and self.fail(n) then error("503 DataStore request failed") end
  local value=fn(deepcopy(self.data[key]))
  if value~=nil then self.data[key]=deepcopy(value); table.insert(self.writes,{n=n,locked=value.lock~=nil,coins=value.data and value.data.coins}) end
  return deepcopy(value) -- like the engine, a cancelled transform returns nil
 end
 function st:SetAsync(key,value)
  self.setCalls=self.setCalls+1
  if self.setFail and self.setFail(self.setCalls) then error("503 DataStore request failed") end
  self.data[key]=deepcopy(value)
 end
 return st
end
local function backups(store,userId)
 local found={}
 local prefix="backup_player_"..userId.."_"
 for k,v in pairs(store.data) do
  if string.sub(k,1,#prefix)==prefix then table.insert(found,{key=k,value=v}) end
 end
 return found
end
local guidCounter=0
local function harness(store,options)
 options=options or {}
 local h={kicks={},warns={},setups=0,leaving=0,budget=100}
 h.env={
  Profiles={new=function(s,r,t) return RealProfiles.new(s,r,t,function() return clock end) end},
  Rules=Rules,dataStore=store,serverToken="job-1",isStudio=options.studio or false,
  guid=function() guidCounter=guidCounter+1; return "g"..guidCounter end,
  now=function() return clock end,clock=function() return clock end,wait=wait,spawn=spawn,
  kick=function(p,m) table.insert(h.kicks,{p=p,m=m}); p.present=false end,
  isPresent=function(p) return p.present end,
  onSession=function(p,s) h.setups=h.setups+1 end,
  onLeaving=function() h.leaving=h.leaving+1 end,
  warn=function(...) table.insert(h.warns,{...}) end,
  requestBudget=function() return h.budget end,
 }
 h.life=Lifecycle.new(h.env)
 return h
end
local function player(id) return {UserId=id,present=true} end
local function locked(token,expires,coins)
 return {version=1,data={coins=coins or 0,pets={0,0,0,0,0,0},upgrades={Speed=0,Pack=0,Shield=0},storms=0,rescues=0},lock={token=token,expires=expires}}
end
local KEY="player_"

print("Storm Hatchers lifecycle (real Lifecycle/Profiles/Rules code, simulated services)")

scenario("normal load: existing save, lease taken, autosave, final release",function()
 local store=newStore(); store.data[KEY.."5"]=locked("old-server",0,500)
 local h=harness(store); local p=player(5)
 h.life:join(p)
 local s=assert(h.life.sessions[p],"session created")
 assert(s.data.coins==500 and h.setups==1 and #h.kicks==0)
 assert(store.data[KEY.."5"].lock.token=="job-1:g"..guidCounter,"lease owned by this join")
 s.data.coins=650
 assert(h.life:autosave()==1); drain()
 assert(store.data[KEY.."5"].data.coins==650 and store.data[KEY.."5"].lock~=nil)
 s.data.coins=700
 h.life:leave(p)
 assert(store.data[KEY.."5"].data.coins==700 and store.data[KEY.."5"].lock==nil,"final save releases lease")
 assert(h.life.sessions[p]==nil and h.leaving==1)
end)

scenario("brand-new player gets defaults and a lease",function()
 local store=newStore(); local h=harness(store); local p=player(6)
 h.life:join(p)
 assert(h.life.sessions[p].data.coins==0 and store.data[KEY.."6"].lock~=nil)
end)

scenario("GetDataStore throws: openStore returns nil, live join is rejected with no writes",function()
 local service={GetDataStore=function() error("Studio access to APIs is not allowed") end}
 local logs={}
 local store=Lifecycle.openStore(service,"X",function(m) table.insert(logs,m) end)
 assert(store==nil and #logs==1)
 local h=harness(nil); local p=player(7)
 h.life:join(p)
 assert(h.life.sessions[p]==nil and #h.kicks==1 and h.kicks[1].m:find("Save service unavailable"))
 assert(clock==1000,"no pointless retry waits when there is no store")
end)

scenario("GetDataStore throws in Studio: unsaved practice session, nothing persisted",function()
 local h=harness(nil,{studio=true}); local p=player(8)
 h.life:join(p)
 local s=assert(h.life.sessions[p]); assert(s.sessionOnly)
 assert(#h.kicks==0)
 s.data.coins=99
 assert(h.life:autosave()==1); drain(); h.life:leave(p)
 assert(h.life:shutdown(1)==true)
end)

scenario("live load failure: player rejected, existing good save untouched, bounded waiting",function()
 local store=newStore(); store.data[KEY.."9"]=locked("old",0,1234); store.fail=function() return true end
 local before=deepcopy(store.data[KEY.."9"])
 local h=harness(store); local p=player(9)
 h.life:join(p)
 assert(h.life.sessions[p]==nil and #h.kicks==1)
 assert(store.calls==3,"three load attempts, no writes")
 assert(#store.writes==0 and same(store.data[KEY.."9"],before),"good data never overwritten")
 assert(clock-1000<=3+3*store.latency+0.001,"no useless wait after the final attempt, got "..(clock-1000))
end)

scenario("Studio load failure: unsaved fallback never writes, even on autosave/leave/shutdown",function()
 local store=newStore(); store.data[KEY.."10"]=locked("old",0,777); store.fail=function() return true end
 local before=deepcopy(store.data[KEY.."10"])
 local h=harness(store,{studio=true}); local p=player(10)
 h.life:join(p)
 local s=assert(h.life.sessions[p]); assert(s.sessionOnly and s.data.coins==0 and #h.kicks==0)
 local callsAfterLoad=store.calls
 s.data.coins=5; h.life:autosave(); drain(); h.life:leave(p); h.life:shutdown(1)
 assert(store.calls==callsAfterLoad,"no DataStore traffic after load")
 assert(same(store.data[KEY.."10"],before))
end)

scenario("transient failures recover and keep stored progress (not defaults)",function()
 local store=newStore(); store.data[KEY.."11"]=locked("old",0,321)
 store.fail=function(n) return n<=2 end
 local h=harness(store); local p=player(11)
 h.life:join(p)
 assert(h.life.sessions[p].data.coins==321 and #h.kicks==0)
end)

scenario("lease held by another server: rejected, then succeeds after release or expiry",function()
 local store=newStore(); store.data[KEY.."12"]=locked("other-server",clock+180,40)
 local h=harness(store); local p=player(12)
 h.life:join(p)
 assert(h.life.sessions[p]==nil and #h.kicks==1 and h.kicks[1].m:find("still saving"))
 assert(store.data[KEY.."12"].lock.token=="other-server" and #store.writes==0)
 -- other server releases while we are retrying
 store.data[KEY.."13"]=locked("other-server",clock+180,41)
 local q=player(13)
 spawn(function() wait(0.9); store.data[KEY.."13"].lock=nil end)
 h.life:join(q)
 assert(h.life.sessions[q] and h.life.sessions[q].data.coins==41,"second attempt succeeds after release")
 -- expiry
 store.data[KEY.."14"]=locked("crashed-server",clock+10,42)
 local r=player(14); wait(11); h.life:join(r)
 assert(h.life.sessions[r] and h.life.sessions[r].data.coins==42)
end)

scenario("newer-version record is left untouched and is not treated as corrupt",function()
 local store=newStore()
 store.data[KEY.."15"]=locked(nil,0,9); store.data[KEY.."15"].version=2; store.data[KEY.."15"].lock=nil
 -- Unfamiliar data shape under a newer version must still be left alone.
 store.data[KEY.."15"].data="future-blob"
 local before=deepcopy(store.data[KEY.."15"])
 local h=harness(store); local a=player(15)
 h.life:join(a)
 assert(h.life.sessions[a]==nil and #h.kicks==1 and h.kicks[1].m:find("newer version"))
 assert(store.calls==1,"newer-version refusals are not retried")
 assert(store.setCalls==0 and #backups(store,15)==0,"newer version must not be backed up")
 assert(same(store.data[KEY.."15"],before) and #store.writes==0)
 local hs=harness(store,{studio=true}); local c=player(15)
 hs.life:join(c); assert(hs.life.sessions[c].sessionOnly and store.data[KEY.."15"].data=="future-blob")
end)

scenario("corrupt records are refused unchanged; owner recovery is not automatic",function()
 local store=newStore(); local h=harness(store)
 local corrupt={
  "corrupted-blob",
  {version=1,data="not-a-table"},
  {version=1},
  {version=1,data=Rules.fresh(),lock="bad-lock"},
 }
 for index,raw in ipairs(corrupt) do
  local id=40+index; store.data[KEY..id]=raw
  local before=deepcopy(raw); local calls=store.calls; local p=player(id)
  h.life:join(p)
  assert(h.life.sessions[p]==nil and h.kicks[#h.kicks].m:find("left untouched"))
  assert(store.calls==calls+1,"corruption is not a transient retry")
  assert(same(store.data[KEY..id],before) and store.setCalls==0 and #store.writes==0)
 end
end)

scenario("Studio corrupt-data fallback remains unsaved and preserves the original record",function()
 local store=newStore(); store.data[KEY.."18"]="corrupted-blob"
 local h=harness(store,{studio=true}); local p=player(18)
 h.life:join(p)
 local s=assert(h.life.sessions[p]); assert(s.sessionOnly and s.data.coins==0)
 s.data.coins=500
 h.life:leave(p)
 assert(store.data[KEY.."18"]=="corrupted-blob" and store.setCalls==0 and #store.writes==0)
 assert(h.life:shutdown(1))
end)

scenario("transient load failure does not back up or overwrite a good save",function()
 local store=newStore(); store.data[KEY.."19"]=locked("old",0,1234); store.fail=function() return true end
 local before=deepcopy(store.data[KEY.."19"])
 local h=harness(store); local p=player(19)
 h.life:join(p)
 assert(h.life.sessions[p]==nil and #h.kicks==1)
 assert(store.setCalls==0 and #backups(store,19)==0,"transient errors must not create a backup")
 assert(same(store.data[KEY.."19"],before) and #store.writes==0)
end)

scenario("rapid same-server rejoin waits for the previous final save, then owns the lease",function()
 local store=newStore(); local h=harness(store)
 local first=player(20); h.life:join(first)
 local s1=h.life.sessions[first]; s1.data.coins=900
 local second=player(20)
 spawn(function() h.life:leave(first) end)
 h.life:join(second)
 local s2=assert(h.life.sessions[second],"rejoin session created")
 assert(s2.data.coins==900,"rejoin sees the previous final save")
 assert(s2.profile.token~=s1.profile.token)
 s2.data.coins=950; assert(h.life:save(second,s2,false))
 assert(store.data[KEY.."20"].data.coins==950 and store.data[KEY.."20"].lock.token==s2.profile.token)
 assert(s1.closed==true and h.life:save(first,s1,true)==true and store.data[KEY.."20"].data.coins==950,"old join cannot clobber")
end)

scenario("player leaves during load: lease acquired afterwards is released, no session, no kick",function()
 local store=newStore(); store.latency=1; local h=harness(store); local p=player(21)
 spawn(function() h.life:join(p) end)
 wait(0.5); p.present=false; h.life:leave(p)
 drain()
 assert(h.life.sessions[p]==nil and #h.kicks==0 and h.setups==0)
 assert(store.data[KEY.."21"].lock==nil,"lease released")
 assert(h.life.pending==0 and h.life.departed[p]==nil)
end)

scenario("release after mid-load leave is retried through a transient failure",function()
 local store=newStore(); local h=harness(store); local p=player(22)
 store.fail=function(n) return n==2 end -- load ok, first release fails
 spawn(function() h.life:join(p) end)
 wait(0.1); h.life:leave(p) -- departed flag only; join is still loading
 drain()
 assert(store.data[KEY.."22"].lock==nil and store.calls==3)
end)

scenario("overlapping autosave and shutdown/leave serialize and the last data wins",function()
 local store=newStore(); local h=harness(store); local p=player(23)
 h.life:join(p); local s=h.life.sessions[p]
 store.latency=1; s.data.coins=10
 assert(h.life:autosave()==1)           -- save in flight
 assert(h.life:autosave()==0,"no second queued autosave while one is running")
 s.data.coins=20
 local done=false
 spawn(function() h.life:leave(p) end)  -- PlayerRemoving
 spawn(function() done=h.life:shutdown(10) end) -- BindToClose
 drain()
 assert(done==true)
 assert(store.data[KEY.."23"].data.coins==20 and store.data[KEY.."23"].lock==nil)
 local releases=0; for _,w in ipairs(store.writes) do if not w.locked then releases=releases+1 end end
 assert(releases==1,"exactly one release write, got "..releases)
end)

scenario("shutdown waits for an in-flight join and releases its lease",function()
 local store=newStore(); store.latency=1; local h=harness(store); local p=player(24)
 spawn(function() h.life:join(p) end)
 wait(0.5)
 local ok=h.life:shutdown(10)
 assert(ok==true and h.life.sessions[p]==nil and store.data[KEY.."24"].lock==nil)
 local late=player(25); h.life:join(late); assert(h.life.sessions[late]==nil,"no joins during shutdown")
end)

scenario("failed final save stays retryable and shutdown completes it",function()
 local store=newStore(); local h=harness(store); local p=player(26)
 h.life:join(p); local s=h.life.sessions[p]; s.data.coins=123
 store.fail=function() return true end
 local before=store.calls
 assert(h.life:save(p,s,true)==false and s.closed~=true and s.lastSaveOk==false)
 assert(store.calls-before==Lifecycle.FinalSaveAttempts,"final save is retried")
 assert(store.data[KEY.."26"].lock~=nil,"lease still held")
 h.life.sessions[p]=nil; h.life.orphans[s]=p
 store.fail=nil
 assert(h.life:shutdown(10)==true)
 assert(store.data[KEY.."26"].data.coins==123 and store.data[KEY.."26"].lock==nil)
end)

scenario("leave() with total failure keeps the unsaved session for shutdown",function()
 local store=newStore(); local h=harness(store); local p=player(27)
 h.life:join(p); h.life.sessions[p].data.coins=55
 store.fail=function() return true end
 h.life:leave(p)
 local count=0; for _ in pairs(h.life.orphans) do count=count+1 end
 assert(count==1 and h.life.sessions[p]==nil)
 store.fail=nil; assert(h.life:shutdown(10)); assert(store.data[KEY.."27"].data.coins==55)
end)

scenario("double join for one player loads once",function()
 local store=newStore(); local h=harness(store); local p=player(28)
 spawn(function() h.life:join(p) end); h.life:join(p); drain()
 assert(store.calls==1 and h.setups==1)
end)

scenario("autosave respects budget, closing and unsaved sessions",function()
 local store=newStore(); local h=harness(store); local p=player(29); h.life:join(p)
 h.budget=2; assert(h.life:autosave()==0)
 h.budget=50; h.life.sessions[p].closing=true; assert(h.life:autosave()==0)
 h.life.sessions[p].closing=false; assert(h.life:autosave()==1); drain()
 local hs=harness(nil,{studio=true}); local q=player(30); hs.life:join(q)
 assert(hs.life:autosave()==1) -- spawns, but save() returns true without a store
end)

scenario("stale server cannot overwrite after its lease expired and another server took over",function()
 local store=newStore(); local a=harness(store); local p=player(31); a.life:join(p)
 local sa=a.life.sessions[p]; sa.data.coins=10
 wait(181)
 local b=harness(store); b.env.serverToken="job-2"; local q=player(31); b.life:join(q)
 local sb=assert(b.life.sessions[q]); sb.data.coins=500; assert(b.life:save(q,sb,false))
 sa.data.coins=11
 assert(a.life:save(p,sa,false)==false and sa.lastSaveOk==false,"stale save rejected")
 assert(store.data[KEY.."31"].data.coins==500)
end)

scenario("a departed player's final save retries during autosave before the next rejoin",function()
 local store=newStore(); local h=harness(store); local p=player(50); h.life:join(p)
 local s=h.life.sessions[p]; s.data.coins=123
 store.fail=function() return true end
 h.life:leave(p)
 assert(h.life.orphans[s]==p and not s.closed)
 store.fail=nil
 assert(h.life:autosave()==1); drain()
 assert(s.closed and h.life.orphans[s]==nil)
 local q=player(50); h.life:join(q)
 assert(h.life.sessions[q].data.coins==123,"latest final save survives the rejoin")
end)

scenario("setup exceptions release the acquired lease and reject the partial session",function()
 local store=newStore(); local h=harness(store); local p=player(51)
 h.env.onSession=function() error("world setup failed") end
 h.life:join(p)
 assert(h.life.sessions[p]==nil and h.life.acquired[p]==nil and h.life.pending==0)
 assert(store.data[KEY.."51"].lock==nil and h.leaving==1 and #h.kicks==1)
end)

scenario("cleanup exceptions cannot prevent the final save",function()
 local store=newStore(); local h=harness(store); local p=player(52); h.life:join(p)
 h.life.sessions[p].data.coins=432
 h.env.onLeaving=function() error("display cleanup failed") end
 h.life:leave(p)
 assert(h.life.sessions[p]==nil and store.data[KEY.."52"].lock==nil)
 assert(store.data[KEY.."52"].data.coins==432)
end)

scenario("unexpected save exceptions retry and always clear the serialization guard",function()
 local store=newStore(); local h=harness(store); local p=player(53); h.life:join(p)
 local s=h.life.sessions[p]; s.data.coins=654
 local original=s.profile.save; local calls=0
 s.profile.save=function(...)
  calls=calls+1
  if calls==1 then error("unexpected transport wrapper error") end
  return original(...)
 end
 assert(h.life:save(p,s,false))
 assert(calls==2 and s.saving==false and store.data[KEY.."53"].data.coins==654)
end)

scenario("shutdown reports failure when all final-save attempts fail",function()
 local store=newStore(); local h=harness(store); local p=player(54); h.life:join(p)
 local s=h.life.sessions[p]; s.data.coins=99; store.fail=function() return true end
 assert(h.life:shutdown(25)==false)
 assert(not s.closed and h.life.orphans[s]==p and s.saving==false)
 assert(store.data[KEY.."54"].data.coins==0,"failed final save must not be reported as persisted")
end)

scenario("shutdown deadline bounds retry sleeps and prevents additional requests",function()
 local store=newStore(); local h=harness(store); local p=player(55); h.life:join(p)
 store.fail=function() return true end
 local started=clock; local calls=store.calls
 assert(h.life:shutdown(1.5)==false)
 local returned=clock
 drain()
 assert(returned-started<=1.501,"shutdown wait exceeded its deadline")
 assert(store.calls-calls==2,"no third retry should start after the deadline")
 assert(h.life.sessions[p].saving==false)
end)

scenario("in-flight requests cannot be cancelled but no new retries begin after shutdown deadline",function()
 local store=newStore(); local h=harness(store); local p=player(56); h.life:join(p)
 store.latency=4; store.fail=function() return true end
 local calls=store.calls; local started=clock
 assert(h.life:autosave()==1)
 assert(h.life:shutdown(1)==false)
 assert(clock-started<=1.001)
 drain()
 assert(store.calls==calls+1,"must not launch a new request after deadline")
 assert(h.life.sessions[p].saving==false)
end)

scenario("mid-load departure with failed release retains an orphan for periodic recovery",function()
 local store=newStore(); local h=harness(store); local p=player(57)
 store.fail=function(n) return n>1 end
 spawn(function() h.life:join(p) end)
 wait(0.1); p.present=false; h.life:leave(p); drain()
 local s
 for candidate in pairs(h.life.orphans) do s=candidate end
 assert(s and not s.closed and h.life.sessions[p]==nil and h.life.pending==0)
 store.fail=nil
 assert(h.life:autosave()==1); drain()
 assert(s.closed and store.data[KEY.."57"].lock==nil and h.life.orphans[s]==nil)
end)

scenario("numeric-string newer versions fail closed without retry or downgrade",function()
 local store=newStore(); store.data[KEY.."58"]={version="2",data="future-blob"}
 local h=harness(store); local p=player(58); h.life:join(p)
 assert(h.life.sessions[p]==nil and #h.kicks==1 and store.calls==1)
 assert(h.kicks[1].m:find("newer version") and store.data[KEY.."58"].version=="2")
 assert(#store.writes==0 and store.setCalls==0)
end)

print("PASS: lifecycle regression scenarios (real modules with simulated services, not Roblox engine)")
