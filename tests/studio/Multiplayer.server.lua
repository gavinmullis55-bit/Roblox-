-- Isolated two-client engine test. Only multiplayer.project.json includes this.
-- Build: .tools/rojo/rojo.exe build multiplayer.project.json -o dist/StormHatchers-Multiplayer.rbxlx
-- Open that local unpublished file; Studio Server & Clients with exactly TWO clients.
-- The reused bootstrap refuses published IDs before enabling the production Game.
-- This coordinator only writes its test gate/remote. It never grants items, moves
-- characters, changes health, touches DataStore, or modifies gameplay instances.
local RunService=game:GetService("RunService")
if not RunService:IsStudio() or game.PlaceId~=0 or game.GameId~=0 then return end
local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local PREFIX="[STORM_MULTI][SERVER]"
local started=os.clock()
local reports={}
local participants
local gate
local failure
local connection
local function record(kind,message)
 print(PREFIX.." "..kind.." "..message)
 script:SetAttribute("LastStep",message)
end
local function check(condition,message)
 if not condition then error(message,0) end
end
local function waitUntil(predicate,seconds,message)
 local deadline=os.clock()+seconds
 while os.clock()<deadline do
  check(os.clock()-started<180,"global two-client timeout (180 seconds)")
  if failure then error(failure,0) end
  local value=predicate()
  if value then return value end
  task.wait(0.05)
 end
 error(message or "condition timed out",0)
end
local function both(stage)
 if not participants then return false end
 for _,p in ipairs(participants) do
  if not reports[p] or not reports[p][stage] then return false end
 end
 return true
end
local function leader(p)
 local stats=p:FindFirstChild("leaderstats")
 return stats and stats:FindFirstChild("Rescues")
end
local function collection(world,p)
 return world:FindFirstChild("Collection_"..p.UserId)
end
local function carryCount(p)
 local model=p.Character and p.Character:FindFirstChild("CarriedEggs")
 return model and #model:GetChildren() or 0
end
local function cleanState(s)
 if type(s)~="table" or s.sessionOnly~=true or s.bag~=0 or s.coins~=0 or s.rescues~=0 then return false end
 for i=1,6 do if s.pets[i]~=0 then return false end end
 return true
end
local function oneHatched(s)
 if s.bag~=0 or s.rescues~=1 or s.pets[1]~=1 or s.income~=1 or s.coins<25 then return false end
 for i=2,6 do if s.pets[i]~=0 then return false end end
 return true
end
local function run()
 local bootstrapGate=RS:WaitForChild("StormSmokeGate",15)
 check(bootstrapGate and bootstrapGate:GetAttribute("UnpublishedStudio")==true,"unpublished bootstrap missing")
 gate=Instance.new("Folder")
 gate.Name="StormMultiplayerGate"
 gate:SetAttribute("Status","RUNNING")
 gate.Parent=RS
 local coordination=Instance.new("RemoteEvent")
 coordination.Name="Coordination"
 coordination.Parent=gate
 connection=coordination.OnServerEvent:Connect(function(p,stage,payload)
  if type(stage)~="string" or type(payload)~="table" then return end
  if stage=="Fail" then failure=p.Name..": "..tostring(payload.message); return end
  reports[p]=reports[p] or {}
  if not reports[p][stage] then reports[p][stage]=payload end
 end)
 record("WAIT","start exactly TWO local clients; allow roughly 60–90 seconds after they connect")
 waitUntil(function()
  local list=Players:GetPlayers()
  check(#list<=2,"expected exactly two clients, received more")
  if #list~=2 then return false end
  for _,p in ipairs(list) do if not reports[p] or not reports[p].Ready then return false end end
  participants=list
  table.sort(participants,function(a,b) return a.UserId<b.UserId end)
  return true
 end,90,"two initialized client bots did not join within 90 seconds")
 local world=workspace:WaitForChild("StormHatchers",10)
 local a,b=participants[1],participants[2]
 check(a.UserId~=b.UserId,"clients must have distinct UserIds")
 for _,p in ipairs(participants) do check(cleanState(reports[p].Ready),p.Name.." practice State did not start clean") end
 waitUntil(function()
  return leader(a) and leader(b) and collection(world,a) and collection(world,b)
 end,10,"per-player leaderstats/displays were not replicated")
 check(leader(a)~=leader(b) and leader(a).Value==0 and leader(b).Value==0,"leaderstats are not independent and clean")
 local padA=collection(world,a):FindFirstChild("DisplayPad")
 local padB=collection(world,b):FindFirstChild("DisplayPad")
 check(padA and padB and padA~=padB and (padA.Position-padB.Position).Magnitude>10,"player display slots overlap")
 record("PASS","two clean unsaved clients, separate leaderstats and distinct display slots")
 gate:SetAttribute("Player1",a.UserId)
 gate:SetAttribute("Player2",b.UserId)
 gate:SetAttribute("Phase","Approach")
 waitUntil(function() return both("Staged") end,30,"clients could not walk into range of common egg")
 gate:SetAttribute("ContestAt",workspace:GetServerTimeNow()+3)
 record("STEP","both clients staged; simultaneous public prompt holds scheduled")
 waitUntil(function() return both("Contest") end,10,"clients did not report contest result")
 local contestA,contestB=reports[a].Contest,reports[b].Contest
 check(math.abs(contestA.holdStarted-contestB.holdStarted)<=0.3,"client prompt holds were not sufficiently simultaneous")
 check((contestA.bag==0 or contestA.bag==1) and (contestB.bag==0 or contestB.bag==1),"invalid contest bag size")
 check(contestA.bag+contestB.bag==1,"one contested egg must produce exactly one winner")
 local winner=contestA.bag==1 and a or b
 local loser=winner==a and b or a
 waitUntil(function() return carryCount(winner)==1 and carryCount(loser)==0 end,4,"server carried models do not match the single winner")
 check(not world.Egg1:FindFirstChildOfClass("ProximityPrompt").Enabled,"contested nest did not enter shared cooldown")
 check(leader(a).Value==0 and leader(b).Value==0,"rescuing an unhatched egg prematurely counted as a hatch")
 record("PASS","shared egg awarded to exactly one client; loser inventory stayed empty; hold skew="..string.format("%.3f",math.abs(contestA.holdStarted-contestB.holdStarted)).."s")
 gate:SetAttribute("Winner",winner.UserId)
 gate:SetAttribute("Phase","FirstHatch")
 waitUntil(function() return reports[winner].FirstHatch end,30,"winner could not return and hatch")
 check(oneHatched(reports[winner].FirstHatch),"winner's actual hatch State is incorrect")
 waitUntil(function()
  return leader(winner).Value==1 and leader(loser).Value==0
   and collection(world,winner):FindFirstChild("Mossbun")~=nil
   and collection(world,loser):FindFirstChild("Mossbun")==nil
   and carryCount(winner)==0
 end,5,"server collection/leaderstats did not isolate winner's hatch")
 gate:SetAttribute("Phase","FirstIsolation")
 waitUntil(function() return both("FirstIsolation") end,8,"clients did not verify first-hatch isolation")
 check(oneHatched(reports[winner].FirstIsolation),"winner lost its first collection")
 check(cleanState(reports[loser].FirstIsolation),"winner hatch or income leaked into loser's State")
 record("PASS","winner hatch/income/collection did not alter losing client's coins, pets or leaderstats")
 gate:SetAttribute("Phase","SecondRescue")
 waitUntil(function() return reports[loser].SecondHatch end,35,"loser could not rescue after cooldown and hatch independently")
 check(oneHatched(reports[loser].SecondHatch),"second client's actual hatch State is incorrect")
 gate:SetAttribute("Phase","Final")
 waitUntil(function() return both("Final") end,10,"clients did not verify final independent income")
 for _,p in ipairs(participants) do
  check(oneHatched(reports[p].Final),p.Name.." final State is not exactly one common creature")
  check(reports[p].Final.incomeGrew==true,p.Name.." did not observe its natural passive income")
  check(leader(p).Value==1 and carryCount(p)==0,p.Name.." server hatch/carry state is incorrect")
  check(collection(world,p):FindFirstChild("Mossbun")~=nil,p.Name.." display lacks hatched creature")
 end
 padA=collection(world,a):FindFirstChild("DisplayPad")
 padB=collection(world,b):FindFirstChild("DisplayPad")
 check((padA.Position-padB.Position).Magnitude>10,"hatching moved displays onto the same slot")
 record("PASS","second client rescued after real cooldown; both collections and natural income remain independent")
 gate:SetAttribute("Status","PASS")
 script:SetAttribute("Status","PASS")
 record("PASS","SUITE COMPLETE; clients="..a.Name..","..b.Name.."; elapsed="..math.floor(os.clock()-started).."s")
end
local ok,err=xpcall(run,debug.traceback)
if connection then connection:Disconnect() end
if not ok then
 script:SetAttribute("Status","FAIL")
 if gate then gate:SetAttribute("Status","FAIL"); gate:SetAttribute("Error",tostring(err)) end
 warn(PREFIX.." FAIL "..tostring(err))
end
