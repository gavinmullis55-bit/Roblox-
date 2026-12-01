local Rules=dofile("src/Rules.lua")
local Profiles=dofile("src/Profiles.lua")
local stored={}
local store={}
function store:UpdateAsync(key,fn)
 local value=fn(stored[key]); if value~=nil then stored[key]=value end
 return value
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
print("PASS: save/reload, concurrent locks, release, stale writes, expiry, unavailable storage")
