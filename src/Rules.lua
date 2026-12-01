-- Storm Hatchers: shared progression rules, with no engine dependencies.
local Rules = {}
Rules.Version = 1
Rules.CalmSeconds = 110
Rules.StormSeconds = 35
Rules.SafeRadius = 38
Rules.MaxCoins = 1000000000
Rules.Species = {
 {name="Mossbun", rarity="Common", income=1, color={121,224,143}},
 {name="Emberfox", rarity="Uncommon", income=2, color={255,164,91}},
 {name="Tidefin", rarity="Rare", income=4, color={94,210,255}},
 {name="Voltowl", rarity="Epic", income=7, color={191,145,255}},
 {name="Sunstag", rarity="Legendary", income=11, color={255,220,99}},
 {name="Stormwyrm", rarity="Mythic", income=16, color={245,131,215}},
}
Rules.Upgrades = {
 Speed={base=90,step=75,max=5},
 Pack={base=130,step=160,max=2},
 Shield={base=120,step=90,max=4},
}
function Rules.fresh()
 return {coins=0, pets={0,0,0,0,0,0}, upgrades={Speed=0,Pack=0,Shield=0}, storms=0, rescues=0}
end
local function integer(v, max)
 if type(v)~="number" or v~=v or v==math.huge or v==-math.huge then return 0 end
 return math.min(max, math.max(0, math.floor(v)))
end
function Rules.sanitize(raw)
 local d=Rules.fresh()
 if type(raw)~="table" then return d end
 d.coins=integer(raw.coins,Rules.MaxCoins)
 d.storms=integer(raw.storms,1000000)
 d.rescues=integer(raw.rescues,100000000)
 for i=1,6 do d.pets[i]=integer(type(raw.pets)=="table" and raw.pets[i],9999) end
 for k,u in pairs(Rules.Upgrades) do
  d.upgrades[k]=integer(type(raw.upgrades)=="table" and raw.upgrades[k],u.max)
 end
 return d
end
function Rules.cost(d,key)
 local u=Rules.Upgrades[key]
 if not u or d.upgrades[key]>=u.max then return nil end
 return u.base+u.step*d.upgrades[key]
end
function Rules.buy(d,key)
 local cost=Rules.cost(d,key)
 if not cost then return false,"Already at maximum level." end
 if d.coins<cost then return false,"Need "..cost.." coins." end
 d.coins=d.coins-cost
 d.upgrades[key]=d.upgrades[key]+1
 return true,key.." upgraded!"
end
function Rules.income(d)
 local income=0
 for i,s in ipairs(Rules.Species) do
  -- Duplicates earn a small bonus; the collection stays bounded.
  income=income+s.income*math.min(d.pets[i],5)
 end
 return income
end
-- Credit limits network jitter without allowing idle time to bank unlimited travel.
Rules.MoveBurst = 30
Rules.MoveMargin = 4
Rules.MoveAccrualWindow = 1
local function finite(v)
 return type(v)=="number" and v==v and v~=math.huge and v~=-math.huge
end
function Rules.newMovement(x,z,t)
 return {x=x,z=z,time=t,credit=Rules.MoveBurst}
end
function Rules.validateMovement(m,x,z,t,speed)
 if not finite(x) or not finite(z) or not finite(t) or not finite(speed) or t<m.time then return false end
 local elapsed=math.min(t-m.time,Rules.MoveAccrualWindow)
 local available=m.credit+(math.max(0,speed)+Rules.MoveMargin)*elapsed
 local dx,dz=x-m.x,z-m.z
 local distance=math.sqrt(dx*dx+dz*dz)
 m.time=t
 if distance>available+0.001 then
  m.credit=0
  return false
 end
 m.credit=math.min(Rules.MoveBurst,math.max(0,available-distance))
 m.x=x; m.z=z
 return true
end
function Rules.capacity(d) return 1+d.upgrades.Pack end
function Rules.speed(d) return 18+2*d.upgrades.Speed end
function Rules.shieldCooldown(d) return 22-3*d.upgrades.Shield end
function Rules.complete(d)
 for _,n in ipairs(d.pets) do if n<1 then return false end end
 return d.storms>=3
end
function Rules.reward(d,ids)
 local earned=0
 for _,id in ipairs(ids) do
  if Rules.Species[id] then
   d.pets[id]=math.min(9999,d.pets[id]+1)
   d.rescues=d.rescues+1
   earned=earned+15+id*10
  end
 end
 d.coins=math.min(Rules.MaxCoins,d.coins+earned)
 return earned
end
return Rules
