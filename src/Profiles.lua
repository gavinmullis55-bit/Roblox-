-- Leased profiles fail closed on unreadable records; recovery is never automatic.
local Profiles={}
Profiles.__index=Profiles
Profiles.Version=1
function Profiles.new(store,rules,token,clock)
 return setmetatable({store=store,rules=rules,token=token,clock=clock or os.time},Profiles)
end
local function finite(v)
 return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end
local function integer(v,max)
 return finite(v) and v>=0 and v==math.floor(v) and v<=max
end
local function versionOf(old)
 if type(old)~="table" then return nil end
 if type(old.version)~="number" and type(old.version)~="string" then return nil end
 return tonumber(old.version)
end
function Profiles._isNewer(old)
 local version=versionOf(old)
 return finite(version) and version>Profiles.Version
end
function Profiles:_recordReason(old)
 if old==nil then return nil end
 if Profiles._isNewer(old) then return "version" end
 if type(old)~="table" or versionOf(old)~=Profiles.Version or type(old.data)~="table" then return "corrupt" end
 local d=old.data
 if not integer(d.coins,self.rules.MaxCoins) or not integer(d.storms,1000000)
  or not integer(d.rescues,100000000) or type(d.pets)~="table" or type(d.upgrades)~="table" then return "corrupt" end
 for i=1,#self.rules.Species do if not integer(d.pets[i],9999) then return "corrupt" end end
 for key,upgrade in pairs(self.rules.Upgrades) do
  if not integer(d.upgrades[key],upgrade.max) then return "corrupt" end
 end
 if old.lock~=nil and (type(old.lock)~="table" or type(old.lock.token)~="string"
  or old.lock.token=="" or not finite(old.lock.expires) or old.lock.expires<0) then return "corrupt" end
 return nil
end
-- Nil means a genuinely new player. Existing malformed/newer data stays untouched.
function Profiles:load(userId)
 local now=self.clock()
 local refusal
 local ok,result=pcall(function()
  return self.store:UpdateAsync("player_"..userId,function(old)
   refusal=self:_recordReason(old)
   if refusal then return nil end
   if old and old.lock and old.lock.token~=self.token and old.lock.expires>now then refusal="locked"; return nil end
   return {version=Profiles.Version,data=self.rules.sanitize(old and old.data),lock={token=self.token,expires=now+180}}
  end)
 end)
 if not ok then return nil,"Save service unavailable. Please rejoin shortly.","unavailable",tostring(result) end
 if result and result.lock and result.lock.token==self.token then return self.rules.sanitize(result.data) end
 if refusal=="version" then
  return nil,"Your save was created by a newer version of Storm Hatchers. Please try again later.","version"
 end
 if refusal=="corrupt" then
  return nil,"Your save could not be read and was left untouched. Please contact the game owner.","corrupt"
 end
 return nil,"Your previous session is still saving. Please rejoin in a moment.","locked"
end
function Profiles:save(userId,data,release)
 local now=self.clock()
 local snapshot=self.rules.sanitize(data)
 local refusal
 local ok,result=pcall(function()
  return self.store:UpdateAsync("player_"..userId,function(old)
   refusal=self:_recordReason(old)
   if refusal then return nil end
   if not old or not old.lock or old.lock.token~=self.token then refusal="lost"; return nil end
   local lock=nil
   if not release then lock={token=self.token,expires=now+180} end
   return {version=Profiles.Version,data=snapshot,lock=lock}
  end)
 end)
 if not ok then return false,"unavailable" end
 if result~=nil then return true end
 return false,refusal or "unavailable"
end
return Profiles
