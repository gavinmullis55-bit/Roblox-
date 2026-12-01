local Rules=dofile("src/Rules.lua")
local Profiles=dofile("src/Profiles.lua")
local stored={}
local store={setCalls=0,setFail=false}
function store:UpdateAsync(key,fn)
 local value=fn(stored[key]); if value~=nil then stored[key]=value end
 return value
end
function store:SetAsync(key,value)
 self.setCalls=self.setCalls+1
 if self.setFail then error("503 DataStore request failed") end
 stored[key]=value
end
local time=1000
local a=Profiles.new(store,Rules,"server-a",function() return time end)
local b=Profiles.new(store,Rules,"server-b",function() return time end)
local d=assert(a:load(42)); assert(d.coins==0)
assert(b:load(42)==nil,"concurrent session must not acquire")
d.coins=765; assert(a:save(42,d,false))
assert(b:save(42,Rules.fresh(),true)==false,"wrong session must not overwrite")
assert(a:save(42,d,true))
local second=assert(b:load(42)); assert(second.coins==765)
assert(a:save(42,d,false)==false,"stale writer must be rejected")
time=1181
local recovered=assert(a:load(42)); assert(recovered.coins==765,"expired lease should recover")
assert(b:save(42,second,true)==false)
local broken={UpdateAsync=function() error("service unavailable") end}
local bad=Profiles.new(broken,Rules,"failed")
assert(bad:load(7)==nil,"load failure must not create a replacement save")
assert(bad:save(7,Rules.fresh(),false)==false)
-- Two joins to one server still need distinct session tokens.
local first=Profiles.new(store,Rules,"same-server:join-1",function() return time end)
local rejoin=Profiles.new(store,Rules,"same-server:join-2",function() return time end)
local firstData=assert(first:load(99)); firstData.coins=900
assert(rejoin:load(99)==nil,"same-server rejoin must wait for the previous final save")
assert(first:save(99,firstData,true))
local rejoined=assert(rejoin:load(99))
assert(rejoined.coins==900,"rejoin must see the previous final save")
rejoined.coins=1100
assert(first:save(99,firstData,true)==false,"previous join cannot release the new lease")
assert(rejoin:save(99,rejoined,false))
assert(stored["player_99"].data.coins==1100,"new session progress stays saved")
-- Existing malformed records are never reset or backed up automatically.
local reader=Profiles.new(store,Rules,"reader",function() return time end)
local function untouched(id,raw,expected)
 stored["player_"..id]=raw
 local calls=store.setCalls
 local value,message,reason=reader:load(id)
 assert(value==nil and reason==expected,tostring(reason))
 assert(stored["player_"..id]==raw,"stored record must remain byte-for-byte unmodified")
 assert(store.setCalls==calls,"no backup/reset writes are allowed")
 return message
end
assert(untouched(200,"corrupted-blob","corrupt"):find("left untouched"))
untouched(201,{version=1,data="bad-payload"},"corrupt")
untouched(202,{version=1},"corrupt")
untouched(203,{version="invalid",data=Rules.fresh()},"corrupt")
untouched(204,{version=2,data="future-blob"},"version")
untouched(205,{version="2",data="future-blob"},"version")
untouched(206,{version={},data=Rules.fresh()},"corrupt")
untouched(207,{version=1,data=Rules.fresh(),lock="malformed"},"corrupt")
untouched(208,{version=1,data=Rules.fresh(),lock={token="other",expires="9999"}},"corrupt")
local malformed=Rules.fresh(); malformed.coins=-5
untouched(209,{version=1,data=malformed},"corrupt")
malformed=Rules.fresh(); malformed.pets[3]=nil
untouched(210,{version=1,data=malformed},"corrupt")
-- Numeric string versions are compared as numbers, not to the original string.
stored.player_211={version="1",data=Rules.fresh()}
assert(reader:load(211)); assert(stored.player_211.version==1)
-- A corrupt payload under a live foreign lease must not be "recovered" by stealing it.
local leased={version=1,data="broken",lock={token="other",expires=time+180}}
untouched(212,leased,"corrupt")
-- Even a matching owner must not overwrite an unexpected newer/malformed record.
stored.player_213={version="2",data="future",lock={token="reader",expires=time+180}}
assert(reader:save(213,Rules.fresh(),true)==false)
assert(stored.player_213.version=="2" and stored.player_213.data=="future")
stored.player_214={version=1,data="broken",lock={token="reader",expires=time+180}}
assert(reader:save(214,Rules.fresh(),true)==false)
assert(stored.player_214.data=="broken")
assert(store.setCalls==0,"normal and refused operations never use SetAsync")
print("PASS: profile leases, same-server rejoin, stale writes, fail-closed malformed/newer records")
