-- Leased sessions prevent concurrent servers from overwriting the same save.
local Profiles={}
Profiles.__index=Profiles
function Profiles.new(store,rules,token,clock)
 return setmetatable({store=store,rules=rules,token=token,clock=clock or os.time},Profiles)
end
function Profiles:load(userId)
 local now=self.clock()
 local ok,result=pcall(function()
  return self.store:UpdateAsync("player_"..userId,function(old)
   old=type(old)=="table" and old or {}
   if old.lock and old.lock.token~=self.token and (tonumber(old.lock.expires) or 0)>now then return nil end
   return {version=1,data=self.rules.sanitize(old.data),lock={token=self.token,expires=now+180}}
  end)
 end)
 if not ok then return nil,"Save service unavailable. Please rejoin shortly." end
 if not result or not result.lock or result.lock.token~=self.token then
  return nil,"Your previous session is still saving. Please rejoin in a moment."
 end
 return self.rules.sanitize(result.data)
end
function Profiles:save(userId,data,release)
 local now=self.clock()
 local snapshot=self.rules.sanitize(data)
 local ok,result=pcall(function()
  return self.store:UpdateAsync("player_"..userId,function(old)
   if type(old)~="table" or type(old.lock)~="table" or old.lock.token~=self.token then return nil end
   local lock=nil
   if not release then lock={token=self.token,expires=now+180} end
   return {version=1,data=snapshot,lock=lock}
  end)
 end)
 return ok and result~=nil
end
return Profiles
