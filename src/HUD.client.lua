local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local CAS=game:GetService("ContextActionService")
local RunService=game:GetService("RunService")
local TweenService=game:GetService("TweenService")
local p=Players.LocalPlayer
local Rules=require(RS:WaitForChild("StormRules"))
local remote=RS:WaitForChild("StormRemote")
local gui=Instance.new("ScreenGui"); gui.Name="StormHatchersHUD"; gui.ResetOnSpawn=false; gui.IgnoreGuiInset=false
gui.ZIndexBehavior=Enum.ZIndexBehavior.Sibling; gui.Parent=p:WaitForChild("PlayerGui")
local colors={dark=Color3.fromRGB(17,28,44),panel=Color3.fromRGB(28,44,62),mint=Color3.fromRGB(117,245,197),white=Color3.fromRGB(241,247,255),muted=Color3.fromRGB(177,198,215),gold=Color3.fromRGB(255,211,114)}
local function round(o,r)
 local c=Instance.new("UICorner"); c.CornerRadius=UDim.new(0,r or 12); c.Parent=o
end
local function frame(parent,size,pos,color)
 local f=Instance.new("Frame"); f.Size=size; f.Position=pos; f.BackgroundColor3=color or colors.panel
 f.BorderSizePixel=0; f.Parent=parent; round(f); return f
end
local function label(parent,text,size,pos,fontSize,color)
 local t=Instance.new("TextLabel"); t.Text=text; t.Size=size; t.Position=pos
 t.BackgroundTransparency=1; t.TextColor3=color or colors.white; t.Font=Enum.Font.GothamBold
 t.TextSize=fontSize or 17; t.TextWrapped=true; t.Parent=parent; return t
end
local function button(parent,text,size,pos,color)
 local b=Instance.new("TextButton"); b.Text=text; b.Size=size; b.Position=pos; b.BackgroundColor3=color or colors.mint
 b.TextColor3=colors.dark; b.Font=Enum.Font.GothamBold; b.TextSize=15; b.BorderSizePixel=0
 b.AutoButtonColor=true; b.Parent=parent; round(b,10); return b
end
local top=frame(gui,UDim2.new(0.94,0,0,84),UDim2.new(0.5,0,0,8),colors.dark); top.AnchorPoint=Vector2.new(0.5,0)
local limit=Instance.new("UISizeConstraint"); limit.MaxSize=Vector2.new(640,84); limit.Parent=top
local title=label(top,"STORM HATCHERS",UDim2.new(0.58,0,0,25),UDim2.fromOffset(14,7),18,colors.mint); title.TextXAlignment=Enum.TextXAlignment.Left
local timer=label(top,"LOADING",UDim2.new(0.4,-14,0,25),UDim2.new(0.6,0,0,7),16,colors.gold); timer.TextXAlignment=Enum.TextXAlignment.Right
local objective=label(top,"Connecting to your sanctuary...",UDim2.new(1,-28,0,38),UDim2.fromOffset(14,36),14,colors.muted)
objective.TextXAlignment=Enum.TextXAlignment.Left
local stats=frame(gui,UDim2.fromOffset(192,85),UDim2.fromOffset(12,102),colors.dark)
local coins=label(stats,"0 COINS",UDim2.new(1,-20,0,30),UDim2.fromOffset(10,6),20,colors.gold); coins.TextXAlignment=Enum.TextXAlignment.Left
local bag=label(stats,"PACK 0 / 1",UDim2.new(1,-20,0,22),UDim2.fromOffset(10,37),14); bag.TextXAlignment=Enum.TextXAlignment.Left
local income=label(stats,"+0 / sec",UDim2.new(1,-20,0,18),UDim2.fromOffset(10,61),12,colors.mint); income.TextXAlignment=Enum.TextXAlignment.Left
local status=label(gui,"",UDim2.new(0.9,0,0,22),UDim2.new(0.5,0,0,192),12,colors.gold); status.AnchorPoint=Vector2.new(0.5,0)
local menu=frame(gui,UDim2.fromOffset(134,94),UDim2.new(1,-146,0,102),colors.dark)
local collectionButton=button(menu,"CREATURES",UDim2.fromOffset(118,34),UDim2.fromOffset(8,8),colors.mint)
local shopButton=button(menu,"UPGRADES",UDim2.fromOffset(118,34),UDim2.fromOffset(8,51),colors.gold)
local shieldButton=button(gui,"SHIELD [Q]",UDim2.fromOffset(130,48),UDim2.new(1,-146,0.58,0),colors.mint)
local toast=frame(gui,UDim2.new(0.88,0,0,62),UDim2.new(0.5,0,1,-80),colors.dark); toast.AnchorPoint=Vector2.new(0.5,0); toast.Visible=false
local toastLimit=Instance.new("UISizeConstraint"); toastLimit.MaxSize=Vector2.new(620,62); toastLimit.Parent=toast
local toastText=label(toast,"",UDim2.new(1,-24,1,-12),UDim2.fromOffset(12,6),16)
local overlay=frame(gui,UDim2.fromOffset(580,410),UDim2.fromScale(0.5,0.5),colors.dark)
overlay.AnchorPoint=Vector2.new(0.5,0.5); overlay.Visible=false; overlay.ZIndex=4
local scale=Instance.new("UIScale"); scale.Parent=overlay
local header=label(overlay,"CREATURE COLLECTION",UDim2.fromOffset(460,42),UDim2.fromOffset(20,12),22,colors.mint)
header.TextXAlignment=Enum.TextXAlignment.Left
local close=button(overlay,"X",UDim2.fromOffset(38,34),UDim2.fromOffset(524,16),colors.panel); close.TextColor3=colors.white
local subtitle=label(overlay,"Rescue eggs. Hatch at camp. Build your collection.",UDim2.fromOffset(536,30),UDim2.fromOffset(22,56),14,colors.muted)
local body=frame(overlay,UDim2.fromOffset(540,286),UDim2.fromOffset(20,96),colors.dark)
local data=nil
local mode="Collection"
local toastId=0
local function announce(text,color)
 toastId=toastId+1; local this=toastId
 toast.Visible=true; toastText.Text=text; toastText.TextColor3=color or colors.white
 toast.BackgroundTransparency=0
 task.delay(5,function()
  if this==toastId then toast.Visible=false end
 end)
end
local upgradeDescriptions={
 Speed="Run faster to reach rare eggs and escape danger.",
 Pack="Carry one more egg per rescue trip.",
 Shield="Recharge your 4-second shield faster."
}
local function drawPanel()
 body:ClearAllChildren()
 if mode=="Collection" then
  header.Text="YOUR CREATURES"
  subtitle.Text="Collect all 6 + survive 3 storms. First 5 of each species earn coins."
  for i,species in ipairs(Rules.Species) do
   local n=data and data.pets[i] or 0
   local cell=frame(body,UDim2.fromOffset(172,132),UDim2.fromOffset(((i-1)%3)*184,math.floor((i-1)/3)*144),colors.panel)
   local c=Color3.fromRGB(unpack(species.color))
   local icon=frame(cell,UDim2.fromOffset(34,34),UDim2.fromOffset(69,9),n>0 and c or colors.muted); round(icon,17)
   label(cell,species.name,UDim2.fromOffset(160,25),UDim2.fromOffset(6,47),16,n>0 and c or colors.muted)
   label(cell,species.rarity,UDim2.fromOffset(160,19),UDim2.fromOffset(6,75),12,colors.muted)
   label(cell,n>0 and ("Owned: "..n.."  |  +"..species.income.."/s each") or "Follow its trail to rescue",UDim2.fromOffset(164,28),UDim2.fromOffset(4,98),12)
  end
 else
  header.Text="CAMP UPGRADES"
  subtitle.Text="Spend earned coins at camp. No Robux purchases."
  for i,key in ipairs({"Speed","Pack","Shield"}) do
   local cell=frame(body,UDim2.fromOffset(540,82),UDim2.fromOffset(0,(i-1)*94),colors.panel)
   local level=data and data.upgrades[key] or 0
   label(cell,key:upper().."  "..level.."/"..Rules.Upgrades[key].max,UDim2.fromOffset(330,28),UDim2.fromOffset(12,7),17,colors.mint).TextXAlignment=Enum.TextXAlignment.Left
   label(cell,upgradeDescriptions[key],UDim2.fromOffset(335,35),UDim2.fromOffset(12,37),13,colors.muted).TextXAlignment=Enum.TextXAlignment.Left
   local cost=data and data.costs[key] or -1
   local buy=button(cell,cost==-1 and "MAXED" or cost.." COINS",UDim2.fromOffset(145,46),UDim2.fromOffset(380,18),colors.gold)
   buy.Active=cost~=-1; buy.AutoButtonColor=cost~=-1
   buy.Activated:Connect(function() if cost~=-1 then remote:FireServer("Buy",key) end end)
  end
 end
end
local function openPanel(newMode)
 mode=newMode; drawPanel(); overlay.Visible=true
end
close.Activated:Connect(function() overlay.Visible=false end)
collectionButton.Activated:Connect(function() openPanel("Collection") end)
shopButton.Activated:Connect(function() openPanel("Shop") end)
local function useShield() remote:FireServer("Shield") end
shieldButton.Activated:Connect(useShield)
CAS:BindAction("StormShield",function(_,inputState)
 if inputState==Enum.UserInputState.Begin then useShield() end
 return Enum.ContextActionResult.Sink
end,false,Enum.KeyCode.Q,Enum.KeyCode.ButtonY)
CAS:BindAction("StormClose",function(_,inputState)
 if inputState==Enum.UserInputState.Begin and overlay.Visible then overlay.Visible=false; return Enum.ContextActionResult.Sink end
 return Enum.ContextActionResult.Pass
end,false,Enum.KeyCode.ButtonB)
remote.OnClientEvent:Connect(function(event,payload)
 if event=="State" then
  local panelChanged=data==nil
  if data then
   for i=1,6 do if data.pets[i]~=payload.pets[i] then panelChanged=true end end
   for key in pairs(Rules.Upgrades) do if data.upgrades[key]~=payload.upgrades[key] then panelChanged=true end end
  end
  data=payload
  coins.Text=math.floor(data.coins).." COINS"
  bag.Text="PACK "..#data.bag.." / "..data.capacity
  income.Text="+"..data.income.." / sec  |  "..data.storms.." storms"
  status.Text=data.sessionOnly and "STUDIO PRACTICE: progress will not save" or (not data.saved and "Save retry in progress..." or "")
  local unique=0; for _,n in ipairs(data.pets) do if n>0 then unique=unique+1 end end
  if data.complete then objective.Text="STORM KEEPER! Collection complete. Keep rescuing and upgrade your camp."
  elseif #data.bag>0 then objective.Text="Return to the glowing camp beacon and hatch your eggs. [E / tap / X]"
  elseif data.rescues==0 then objective.Text="Follow the short trail to a GREEN egg. Hold E, tap, or press X to rescue."
  else objective.Text=unique.."/6 creatures  |  "..math.min(3,data.storms).."/3 storms survived  |  Rescue > hatch > upgrade" end
  if overlay.Visible and panelChanged then drawPanel() end
 elseif event=="Toast" then announce(payload)
 elseif event=="Shop" then openPanel("Shop")
 elseif event=="Hatch" then
  announce("HATCHED: "..payload.text.."  |  +"..payload.coins.." coins",colors.mint)
  TweenService:Create(top,TweenInfo.new(0.2),{BackgroundColor3=Color3.fromRGB(43,83,78)}):Play()
  task.delay(0.6,function() TweenService:Create(top,TweenInfo.new(0.4),{BackgroundColor3=colors.dark}):Play() end)
 elseif event=="Victory" then
  announce("STORM KEEPER! All six creatures rescued and three storms survived.",colors.gold)
  openPanel("Collection")
 end
end)
RunService.RenderStepped:Connect(function()
 local camera=workspace.CurrentCamera
 if camera then
  local v=camera.ViewportSize
  scale.Scale=math.min(1,(v.X-24)/580,(v.Y-65)/410)
  local compact=v.X<500
  stats.Size=UDim2.fromOffset(compact and 170 or 192,85)
  title.TextSize=compact and 14 or 18
 end
 if data then
  local remaining=math.max(0,math.ceil(data.phaseEnd-workspace:GetServerTimeNow()))
  timer.Text=(data.phase=="STORM" and "STORM " or "NEXT STORM ")..remaining.."s"
  timer.TextColor3=data.phase=="STORM" and Color3.fromRGB(255,143,143) or colors.gold
  local cd=math.max(0,math.ceil(data.shieldReady-workspace:GetServerTimeNow()))
  shieldButton.Text=cd>0 and "SHIELD "..cd.."s" or "SHIELD [Q / Y]"
  shieldButton.BackgroundColor3=cd>0 and colors.muted or colors.mint
 end
end)
remote:FireServer("Sync")
task.spawn(function()
 for _=1,10 do
  if data then return end
  task.wait(2); remote:FireServer("Sync")
 end
 if not data then announce("Still connecting to the server. Rejoin if this continues.") end
end)
