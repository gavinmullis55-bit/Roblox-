local Rules=dofile("src/Rules.lua")
local function eq(a,b,message) assert(a==b,(message or "mismatch")..": "..tostring(a).." != "..tostring(b)) end
local d=Rules.fresh()
eq(Rules.capacity(d),1); eq(Rules.speed(d),18); eq(Rules.income(d),0)
eq(Rules.buy(d,"Speed"),false); eq(d.coins,0)
eq(Rules.reward(d,{1,2,3,4,5,6}),300)
eq(d.rescues,6); eq(Rules.income(d),41)
eq(Rules.complete(d),false); d.storms=3; eq(Rules.complete(d),true)
local original=d.coins
eq(Rules.buy(d,"Speed"),true); eq(d.coins,original-90); eq(Rules.speed(d),20)
eq(Rules.buy(d,"Unknown"),false)
d.coins=100000
for i=1,2 do eq(Rules.buy(d,"Pack"),true) end
eq(Rules.capacity(d),3); eq(Rules.buy(d,"Pack"),false)
for i=1,4 do eq(Rules.buy(d,"Shield"),true) end
eq(Rules.shieldCooldown(d),10); eq(Rules.buy(d,"Shield"),false)
for i=1,4 do eq(Rules.buy(d,"Speed"),true) end
eq(Rules.speed(d),28); eq(Rules.buy(d,"Speed"),false)
local bad=Rules.sanitize({coins=0/0,pets={-4,math.huge,"bad",1.9},upgrades={Pack=999,Speed=-10},storms=-1})
eq(bad.coins,0); eq(bad.pets[1],0); eq(bad.pets[2],0); eq(bad.pets[3],0); eq(bad.pets[4],1)
eq(bad.upgrades.Pack,2); eq(bad.upgrades.Speed,0); eq(bad.storms,0)
local saved=Rules.sanitize(d); saved.pets[1]=9999; eq(d.pets[1],1,"sanitize must copy")
eq(Rules.income(saved),45,"only five duplicates earn")
-- Normal sustained travel stays valid at every upgrade level.
for _,speed in ipairs({18,28}) do
 local move=Rules.newMovement(0,0,0)
 for step=1,300 do
  local t=step*0.2
  eq(Rules.validateMovement(move,speed*t,0,t,speed),true,"sustained travel")
 end
end
-- An action at a distant nest must be rejected before its reward is granted.
local move=Rules.newMovement(0,0,0)
local reward=Rules.fresh()
local bag={}
local pickup=Rules.validateMovement(move,154,0,0.01,18)
if pickup then table.insert(bag,6) else bag={} end
eq(pickup,false,"teleport pickup")
local hatch=Rules.validateMovement(move,0,0,0.02,18)
if hatch then Rules.reward(reward,bag) end
eq(reward.rescues,0,"out-and-back must not hatch")
eq(reward.coins,0); eq(reward.pets[6],0)
-- A modest accepted latency burst is spent, not recreated for the next action.
move=Rules.newMovement(0,0,0)
eq(Rules.validateMovement(move,20,0,0.1,18),true)
eq(Rules.validateMovement(move,0,0,0.2,18),false,"burst reused on return")
eq(move.x,20,"rejection must retain trusted position")
-- Waiting cannot bank enough travel credit for an island-spanning teleport.
move=Rules.newMovement(0,0,0)
eq(Rules.validateMovement(move,10000,0,100000,28),false,"idle credit is bounded")
move=Rules.newMovement(0,0,0)
eq(Rules.validateMovement(move,0,0,100000,28),true)
eq(move.credit,Rules.MoveBurst)
eq(Rules.validateMovement(move,100,0,100000.01,28),false)
-- Malformed positions and backwards timestamps never corrupt the anchor.
move=Rules.newMovement(2,3,10)
eq(Rules.validateMovement(move,0/0,0,11,18),false)
eq(Rules.validateMovement(move,2,math.huge,11,18),false)
eq(Rules.validateMovement(move,2,3,9,18),false)
eq(move.x,2); eq(move.z,3); eq(move.time,10)
print("PASS: progression, malformed data, movement budget, teleport rewards, bounded idle, sustained travel")
