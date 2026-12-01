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
print("PASS: rules, costs, progression, capacity, victory, malformed data, copy isolation")
