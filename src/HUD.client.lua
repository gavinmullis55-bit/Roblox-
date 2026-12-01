local Players=game:GetService("Players")
local RS=game:GetService("ReplicatedStorage")
local CAS=game:GetService("ContextActionService")
local RunService=game:GetService("RunService")
local TweenService=game:GetService("TweenService")
local TextService=game:GetService("TextService")
local GuiService=game:GetService("GuiService")
local StarterGui=game:GetService("StarterGui")
local UIS=game:GetService("UserInputService")
local p=Players.LocalPlayer
local Rules=require(RS:WaitForChild("StormRules"))
local remote=RS:WaitForChild("StormRemote")
local gui=Instance.new("ScreenGui")
gui.Name="StormHatchersHUD"; gui.ResetOnSpawn=false; gui.IgnoreGuiInset=false
-- Keep modal content above the default touch controls. The transparent base
-- canvas stays inactive, so movement/jump still receive input outside buttons.
gui.DisplayOrder=10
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
 local b=Instance.new("TextButton"); b.Text=text; b.Size=size; b.Position=pos
 b.BackgroundColor3=color or colors.mint; b.TextColor3=colors.dark
 b.Font=Enum.Font.GothamBold; b.TextSize=15; b.TextWrapped=true; b.BorderSizePixel=0
 b.Active=true; b.Selectable=true; b.AutoButtonColor=true; b.Parent=parent
 round(b,10); return b
end
local function numberText(n)
 if n>=1000000 then return string.format("%.1fM",n/1000000) end
 if n>=10000 then return string.format("%.1fK",n/1000) end
 return tostring(math.floor(n))
end
-- This canvas measures the usable GUI area, including Roblox's safe insets.
local canvas=Instance.new("Frame"); canvas.Name="HUDCanvas"; canvas.Size=UDim2.fromScale(1,1)
canvas.BackgroundTransparency=1; canvas.BorderSizePixel=0; canvas.Parent=gui
canvas.Active=false
local top=frame(canvas,UDim2.fromOffset(640,84),UDim2.new(0.5,0,0,8),colors.dark)
top.Name="TopPanel"; top.AnchorPoint=Vector2.new(0.5,0)
local title=label(top,"STORM HATCHERS",UDim2.new(0.6,0,0,25),UDim2.fromOffset(12,7),18,colors.mint)
title.TextXAlignment=Enum.TextXAlignment.Left
local timer=label(top,"LOADING",UDim2.fromOffset(140,25),UDim2.new(1,-152,0,7),16,colors.gold)
timer.TextXAlignment=Enum.TextXAlignment.Right
local objective=label(top,"Connecting to your sanctuary...",UDim2.new(1,-24,0,38),UDim2.fromOffset(12,36),14,colors.muted)
objective.Name="ObjectiveLabel"; objective.TextXAlignment=Enum.TextXAlignment.Left
local stats=frame(canvas,UDim2.fromOffset(192,110),UDim2.fromOffset(12,102),colors.dark)
stats.Name="StatsPanel"
local coins=label(stats,"0 COINS",UDim2.new(1,-20,0,30),UDim2.fromOffset(10,7),20,colors.gold)
coins.TextXAlignment=Enum.TextXAlignment.Left
local bag=label(stats,"PACK 0 / 1",UDim2.new(1,-20,0,22),UDim2.fromOffset(10,42),14)
bag.TextXAlignment=Enum.TextXAlignment.Left
local income=label(stats,"+0 / sec",UDim2.new(1,-20,0,32),UDim2.fromOffset(10,68),12,colors.mint)
income.TextXAlignment=Enum.TextXAlignment.Left
local status=label(canvas,"",UDim2.new(0.9,0,0,28),UDim2.new(0.5,0,0,218),12,colors.gold)
status.Name="StatusLabel"; status.AnchorPoint=Vector2.new(0.5,0)
local menu=frame(canvas,UDim2.fromOffset(134,110),UDim2.new(1,-146,0,102),colors.dark)
menu.Name="MenuPanel"
local collectionButton=button(menu,"CREATURES",UDim2.new(1,-16,0,44),UDim2.fromOffset(8,8),colors.mint)
local shopButton=button(menu,"UPGRADES",UDim2.new(1,-16,0,44),UDim2.fromOffset(8,58),colors.gold)
collectionButton.Name="CollectionButton"; shopButton.Name="ShopButton"
collectionButton.TextSize=14; shopButton.TextSize=14
local shieldButton=button(canvas,"SHIELD [Q]",UDim2.fromOffset(144,48),UDim2.new(0.5,0,1,-64),colors.mint)
shieldButton.Name="ShieldButton"; shieldButton.AnchorPoint=Vector2.new(0.5,0)
local toast=frame(canvas,UDim2.new(0.9,0,0,62),UDim2.new(0.5,0,1,-138),colors.dark)
toast.Name="ToastPanel"; toast.AnchorPoint=Vector2.new(0.5,0); toast.Visible=false; toast.ZIndex=3
local toastText=label(toast,"",UDim2.new(1,-24,1,-12),UDim2.fromOffset(12,6),16)
-- A full-screen input sink prevents clicks/taps from reaching the HUD or world.
local blocker=Instance.new("Frame"); blocker.Name="ModalBlocker"
blocker.Size=UDim2.fromScale(1,1); blocker.BackgroundColor3=Color3.new(0,0,0)
blocker.BackgroundTransparency=0.3; blocker.BorderSizePixel=0
blocker.Active=true; blocker.InputSink=Enum.InputSink.All
blocker.Visible=false; blocker.ZIndex=10; blocker.Parent=gui
local overlay=frame(blocker,UDim2.fromOffset(640,560),UDim2.fromScale(0.5,0.5),colors.dark)
overlay.Name="ModalPanel"; overlay.AnchorPoint=Vector2.new(0.5,0.5); overlay.Active=true; overlay.InputSink=Enum.InputSink.All
overlay.SelectionGroup=true
overlay.SelectionBehaviorUp=Enum.SelectionBehavior.Stop
overlay.SelectionBehaviorDown=Enum.SelectionBehavior.Stop
overlay.SelectionBehaviorLeft=Enum.SelectionBehavior.Stop
overlay.SelectionBehaviorRight=Enum.SelectionBehavior.Stop
local header=label(overlay,"YOUR CREATURES",UDim2.new(1,-88,0,48),UDim2.fromOffset(16,8),20,colors.mint)
header.TextXAlignment=Enum.TextXAlignment.Left
local close=button(overlay,"X",UDim2.fromOffset(48,48),UDim2.new(1,-60,0,8),colors.panel)
close.Name="CloseButton"; close.TextColor3=colors.white; close.SelectionOrder=1
local subtitle=label(overlay,"",UDim2.new(1,-32,0,44),UDim2.fromOffset(16,58),14,colors.muted)
subtitle.TextXAlignment=Enum.TextXAlignment.Left
local body=Instance.new("ScrollingFrame"); body.Name="PanelScroller"
body.Position=UDim2.fromOffset(16,110); body.Size=UDim2.new(1,-32,1,-176)
body.BackgroundTransparency=1; body.BorderSizePixel=0
body.ScrollBarThickness=6; body.ScrollBarImageColor3=colors.muted
body.ScrollingDirection=Enum.ScrollingDirection.Y; body.ClipsDescendants=true
body.Active=true; body.InputSink=Enum.InputSink.All; body.Parent=overlay
local collectionContent=Instance.new("Frame"); collectionContent.BackgroundTransparency=1
collectionContent.BorderSizePixel=0; collectionContent.Parent=body
local shopContent=Instance.new("Frame"); shopContent.BackgroundTransparency=1
shopContent.BorderSizePixel=0; shopContent.Visible=false; shopContent.Parent=body
local feedback=label(overlay,"",UDim2.new(1,-32,0,48),UDim2.new(0,16,1,-58),13,colors.muted)
local scrollUp=button(overlay,"UP",UDim2.fromOffset(64,44),UDim2.fromOffset(0,0),colors.mint)
local scrollDown=button(overlay,"DOWN",UDim2.fromOffset(64,44),UDim2.fromOffset(0,0),colors.mint)
scrollUp.Name="ScrollUpButton"; scrollDown.Name="ScrollDownButton"
scrollUp.Visible=false; scrollDown.Visible=false
scrollUp.SelectionOrder=2; scrollDown.SelectionOrder=3
local data=nil
local mode="Collection"
local toastId=0
local previousSelection=nil
local previousPlayerList=nil
local playerListRequest=0
local playerListWanted=nil
local cards={}
local upgrades={}
local selectedBounds={}
local viewportSize=Vector2.new(0,0)
local compactHUD=false
local layout
local updatePlayerListPolicy
local bodyHeight=1
local contentHeight=0
local descriptions={
 Speed="Run faster to reach rare eggs and escape danger.",
 Pack="Carry one more egg per rescue trip.",
 Shield="Recharge your 4-second shield faster."
}
local function gamepadInput()
 return UIS:GetLastInputType().Name:match("^Gamepad")~=nil
end
local function hint()
 if gamepadInput() then return "LB: creatures   RB: upgrades   B: close" end
 return UIS.TouchEnabled and "Swipe to see more. Tap X to close." or "Scroll to see more. Use X to close."
end
local function refreshStatsText()
 if not data then return end
 bag.Text="PACK "..#data.bag..(compactHUD and "/" or " / ")..data.capacity
 income.Text=compactHUD and ("+"..numberText(data.income).."/s")
  or ("+"..data.income.." / sec  |  "..numberText(data.storms).." storms")
 -- On short screens the save/practice notice shares the branding line, leaving
 -- the objective, gameplay buttons and shield visible at the same time.
 title.Visible=not (compactHUD and status.Text~="")
end
local function announce(text,color)
 toastId=toastId+1; local this=toastId
 if blocker.Visible then
  feedback.Text=text; feedback.TextColor3=color or colors.white
 else
  toast.Visible=true; toastText.Text=text; toastText.TextColor3=color or colors.white
 end
 if layout then layout() end
 task.delay(5,function()
  if this==toastId then
   toast.Visible=false
   feedback.Text=hint(); feedback.TextColor3=colors.muted
   if layout then layout() end
  end
 end)
end
local function ensureVisible(target)
 local bounds=selectedBounds[target]
 if not bounds then return end
 local current=body.CanvasPosition.Y
 local wanted=current
 if bounds.y<current then wanted=bounds.y
 elseif bounds.y+bounds.height>current+bodyHeight then wanted=bounds.y+bounds.height-bodyHeight end
 body.CanvasPosition=Vector2.new(0,math.clamp(wanted,0,math.max(0,contentHeight-bodyHeight)))
end
local function updateScrollButtons()
 local maximum=math.max(0,contentHeight-bodyHeight)
 for _,entry in ipairs({{scrollUp,body.CanvasPosition.Y>0.5},{scrollDown,body.CanvasPosition.Y<maximum-0.5}}) do
  local b,enabled=entry[1],entry[2]
  b.Active=enabled; b.Selectable=b.Visible and enabled; b.AutoButtonColor=enabled
  b.BackgroundColor3=enabled and colors.mint or colors.muted
 end
 close.NextSelectionLeft=scrollUp.Selectable and scrollUp or close
 close.NextSelectionRight=scrollDown.Selectable and scrollDown or close
 if GuiService.SelectedObject==scrollUp and not scrollUp.Selectable then
  GuiService.SelectedObject=scrollDown.Selectable and scrollDown or close
 elseif GuiService.SelectedObject==scrollDown and not scrollDown.Selectable then
  GuiService.SelectedObject=scrollUp.Selectable and scrollUp or close
 end
end
local function pageScroll(direction)
 -- Retain a full touch target's worth of overlap so no button falls between pages.
 local step=math.max(1,bodyHeight-44)
 body.CanvasPosition=Vector2.new(0,math.clamp(body.CanvasPosition.Y+direction*step,0,math.max(0,contentHeight-bodyHeight)))
end
scrollUp.Activated:Connect(function() pageScroll(-1) end)
scrollDown.Activated:Connect(function() pageScroll(1) end)
body:GetPropertyChangedSignal("CanvasPosition"):Connect(updateScrollButtons)
-- Build controls once. Profile updates never destroy a focused button.
for i,species in ipairs(Rules.Species) do
 local cell=frame(collectionContent,UDim2.fromOffset(260,110),UDim2.fromOffset(0,0),colors.panel)
 cell.Name="Creature"..i; cell.Selectable=true; cell.SelectionOrder=10+i
 local icon=frame(cell,UDim2.fromOffset(34,34),UDim2.fromOffset(14,16),colors.muted)
 round(icon,17)
 local name=label(cell,species.name,UDim2.new(1,-78,0,27),UDim2.fromOffset(64,10),17,colors.muted)
 name.TextXAlignment=Enum.TextXAlignment.Left
 local rarity=label(cell,species.rarity,UDim2.new(1,-78,0,22),UDim2.fromOffset(64,39),14,colors.muted)
 rarity.TextXAlignment=Enum.TextXAlignment.Left
 local count=label(cell,"Follow its trail to rescue",UDim2.new(1,-28,0,32),UDim2.fromOffset(14,70),14)
 count.TextXAlignment=Enum.TextXAlignment.Left
 cards[i]={cell=cell,icon=icon,name=name,count=count}
 cell.SelectionGained:Connect(function() ensureVisible(cell) end)
end
for i,key in ipairs({"Speed","Pack","Shield"}) do
 local cell=frame(shopContent,UDim2.fromOffset(540,112),UDim2.fromOffset(0,0),colors.panel)
 local heading=label(cell,key:upper(),UDim2.fromOffset(330,28),UDim2.fromOffset(12,8),17,colors.mint)
 heading.TextXAlignment=Enum.TextXAlignment.Left
 local description=label(cell,descriptions[key],UDim2.fromOffset(330,50),UDim2.fromOffset(12,40),14,colors.muted)
 description.TextXAlignment=Enum.TextXAlignment.Left
 local buy=button(cell,"LOADING",UDim2.fromOffset(156,44),UDim2.fromOffset(0,0),colors.gold)
 buy.Name=key.."Upgrade"; buy.SelectionOrder=10+i
 upgrades[i]={key=key,cell=cell,heading=heading,description=description,buy=buy}
 buy.SelectionGained:Connect(function() ensureVisible(buy) end)
 buy.Activated:Connect(function()
  if not data then return end
  if data.costs[key]==-1 then announce(key.." is already at maximum level."); return end
  remote:FireServer("Buy",key)
 end)
end
local function refreshPanels()
 header.Text=mode=="Collection" and "YOUR CREATURES" or "CAMP UPGRADES"
 if mode=="Collection" then
  subtitle.Text="Collect all 6 + survive 3 storms. First 5 of each species earn coins."
 else
  subtitle.Text="Upgrade at camp using earned coins. Balance: "..numberText(data and data.coins or 0)
 end
 for i,species in ipairs(Rules.Species) do
  local n=data and data.pets[i] or 0
  local c=n>0 and Color3.fromRGB(unpack(species.color)) or colors.muted
  cards[i].icon.BackgroundColor3=c; cards[i].name.TextColor3=c
  cards[i].count.Text=n>0 and ("Owned: "..n.."  |  +"..species.income.."/s each") or "Follow its trail to rescue"
 end
 for _,entry in ipairs(upgrades) do
  local key=entry.key
  local level=data and data.upgrades[key] or 0
  local cost=data and data.costs[key]
  entry.heading.Text=key:upper().."  "..level.."/"..Rules.Upgrades[key].max
  entry.buy.Text=not cost and "LOADING" or (cost==-1 and "MAXED" or cost.." COINS")
  entry.buy.BackgroundColor3=cost==-1 and colors.muted or colors.gold
  entry.buy.AutoButtonColor=cost~=nil and cost~=-1
 end
end
local function layoutPanel(width,height)
 local panelW=math.min(640,math.max(240,width-24))
 local panelH=math.min(560,math.max(240,height-24))
 overlay.Size=UDim2.fromOffset(panelW,panelH)
 local short=panelH<340
 local bodyTop=short and 90 or 110
 subtitle.Size=UDim2.fromOffset(panelW-32,short and 28 or 44)
 local contentW=panelW-44
 local columns=contentW>=500 and 2 or 1
 local gap=10
 local cardW=(contentW-(columns-1)*gap)/columns
 local collectionH=math.ceil(#cards/columns)*120-10
 selectedBounds={}
 for i,entry in ipairs(cards) do
  local x=((i-1)%columns)*(cardW+gap)
  local y=math.floor((i-1)/columns)*120
  entry.cell.Position=UDim2.fromOffset(x,y); entry.cell.Size=UDim2.fromOffset(cardW,110)
  selectedBounds[entry.cell]={y=y,height=110}
  entry.cell.NextSelectionUp=cards[i-columns] and cards[i-columns].cell or close
  entry.cell.NextSelectionDown=cards[i+columns] and cards[i+columns].cell or close
  entry.cell.NextSelectionLeft=(columns==2 and i%2==0) and cards[i-1].cell or entry.cell
  entry.cell.NextSelectionRight=(columns==2 and i%2==1 and cards[i+1]) and cards[i+1].cell or entry.cell
 end
 local narrow=contentW<430
 local rowH=narrow and 150 or 112
 local shopH=#upgrades*(rowH+10)-10
 for i,entry in ipairs(upgrades) do
  local y=(i-1)*(rowH+10)
  entry.cell.Position=UDim2.fromOffset(0,y); entry.cell.Size=UDim2.fromOffset(contentW,rowH)
  entry.heading.Size=UDim2.fromOffset(narrow and contentW-24 or contentW-192,28)
  entry.description.Size=UDim2.fromOffset(narrow and contentW-24 or contentW-192,narrow and 42 or 54)
  entry.description.Position=UDim2.fromOffset(12,38)
  entry.buy.Size=UDim2.fromOffset(narrow and contentW-24 or 156,44)
  entry.buy.Position=UDim2.fromOffset(narrow and 12 or contentW-168,narrow and 94 or 34)
  selectedBounds[entry.buy]={y=y,height=rowH}
  entry.buy.NextSelectionUp=upgrades[i-1] and upgrades[i-1].buy or close
  entry.buy.NextSelectionDown=upgrades[i+1] and upgrades[i+1].buy or close
  entry.buy.NextSelectionLeft=entry.buy; entry.buy.NextSelectionRight=entry.buy
 end
 collectionContent.Size=UDim2.fromOffset(contentW,collectionH)
 shopContent.Size=UDim2.fromOffset(contentW,shopH)
 collectionContent.Visible=mode=="Collection"; shopContent.Visible=mode=="Shop"
 contentHeight=mode=="Collection" and collectionH or shopH
 local footerText=TextService:GetTextSize(feedback.Text,feedback.TextSize,feedback.Font,Vector2.new(panelW-32,1000))
 local footerH=math.max(short and 34 or 48,math.ceil(footerText.Y)+8)
 local overflow=contentHeight>math.max(48,panelH-bodyTop-footerH-20)
 local feedbackW=overflow and panelW-176 or panelW-32
 if overflow then
  footerText=TextService:GetTextSize(feedback.Text,feedback.TextSize,feedback.Font,Vector2.new(feedbackW,1000))
  footerH=math.max(48,math.ceil(footerText.Y)+8)
 end
 bodyHeight=math.max(48,panelH-bodyTop-footerH-20)
 body.Position=UDim2.fromOffset(16,bodyTop)
 body.Size=UDim2.fromOffset(panelW-32,bodyHeight)
 feedback.Size=UDim2.fromOffset(feedbackW,footerH)
 feedback.Position=UDim2.fromOffset(overflow and 88 or 16,panelH-footerH-10)
 scrollUp.Visible=overflow; scrollDown.Visible=overflow
 local pagerY=panelH-footerH-10+(footerH-44)/2
 scrollUp.Position=UDim2.fromOffset(16,pagerY)
 scrollDown.Position=UDim2.fromOffset(panelW-80,pagerY)
 body.CanvasSize=UDim2.fromOffset(0,contentHeight)
 body.CanvasPosition=Vector2.new(0,math.clamp(body.CanvasPosition.Y,0,math.max(0,contentHeight-bodyHeight)))
 close.NextSelectionDown=mode=="Collection" and cards[1].cell or upgrades[1].buy
 close.NextSelectionUp=mode=="Collection" and cards[#cards].cell or upgrades[#upgrades].buy
 scrollUp.NextSelectionUp=close; scrollDown.NextSelectionUp=close
 scrollUp.NextSelectionDown=close.NextSelectionDown; scrollDown.NextSelectionDown=close.NextSelectionUp
 scrollUp.NextSelectionLeft=scrollUp; scrollUp.NextSelectionRight=scrollDown
 scrollDown.NextSelectionLeft=scrollUp; scrollDown.NextSelectionRight=scrollDown
 updateScrollButtons()
 local selected=GuiService.SelectedObject
 if selected then ensureVisible(selected) end
end
layout=function()
 local v=canvas.AbsoluteSize
 if v.X<1 or v.Y<1 then return end
 viewportSize=v
 compactHUD=v.Y<400
 local narrow=v.X<500
 local topW=math.min(640,v.X-24)
 local topH=compactHUD and 58 or (narrow and 94 or 84)
 top.Size=UDim2.fromOffset(topW,topH)
 local smallTitle=narrow or compactHUD
 title.TextSize=smallTitle and 16 or 18
 title.Size=UDim2.fromOffset(topW-(smallTitle and 136 or 172),25)
 title.Position=UDim2.fromOffset(12,compactHUD and 2 or 7)
 timer.Size=UDim2.fromOffset(smallTitle and 104 or 140,25)
 timer.Position=UDim2.fromOffset(topW-(smallTitle and 116 or 152),compactHUD and 2 or 7)
 timer.TextSize=smallTitle and 14 or 16
 objective.Position=UDim2.fromOffset(12,compactHUD and 28 or 36)
 objective.Size=UDim2.fromOffset(topW-24,compactHUD and 28 or (narrow and 48 or 38))
 local usable=v.X-24
 local statsW=math.min(192,math.floor((usable-8)*0.52))
 local menuW=math.min(compactHUD and 248 or (narrow and 150 or 134),usable-statsW-8)
 local rowY=topH+(compactHUD and 12 or 18)
 stats.Size=UDim2.fromOffset(statsW,compactHUD and 44 or 110); stats.Position=UDim2.fromOffset(12,rowY)
 menu.Size=UDim2.fromOffset(menuW,compactHUD and 44 or 110); menu.Position=UDim2.fromOffset(v.X-12-menuW,rowY)
 coins.TextSize=compactHUD and 17 or (narrow and 18 or 20)
 coins.Position=UDim2.fromOffset(compactHUD and 8 or 10,compactHUD and 0 or 7)
 coins.Size=UDim2.fromOffset(statsW-(compactHUD and 16 or 20),compactHUD and 22 or 30)
 bag.Position=UDim2.fromOffset(compactHUD and 8 or 10,compactHUD and 22 or 42)
 bag.Size=UDim2.fromOffset(compactHUD and 70 or statsW-20,compactHUD and 20 or 22)
 bag.TextSize=compactHUD and 12 or 14
 income.Position=UDim2.fromOffset(compactHUD and 78 or 10,compactHUD and 22 or 68)
 income.Size=UDim2.fromOffset(compactHUD and statsW-86 or statsW-20,compactHUD and 20 or 32)
 local menuButtonW=compactHUD and (menuW-8)/2 or menuW-16
 collectionButton.Size=UDim2.fromOffset(menuButtonW,44)
 shopButton.Size=UDim2.fromOffset(menuButtonW,44)
 collectionButton.Position=UDim2.fromOffset(compactHUD and 0 or 8,compactHUD and 0 or 8)
 shopButton.Position=UDim2.fromOffset(compactHUD and menuButtonW+8 or 8,compactHUD and 0 or 58)
 status.AnchorPoint=Vector2.new(compactHUD and 0 or 0.5,0)
 status.Position=compactHUD and UDim2.new(0.5,-topW/2+12,0,10) or UDim2.new(0.5,0,0,topH+134)
 status.Size=compactHUD and UDim2.fromOffset(topW-136,25) or UDim2.new(0.9,0,0,28)
 status.TextXAlignment=compactHUD and Enum.TextXAlignment.Left or Enum.TextXAlignment.Center
 refreshStatsText()
 local toastW=math.min(620,v.X-24)
 local toastBounds=TextService:GetTextSize(toastText.Text,toastText.TextSize,toastText.Font,Vector2.new(toastW-24,1000))
 local toastH=math.max(compactHUD and 48 or 62,math.ceil(toastBounds.Y)+12)
 toast.Size=UDim2.fromOffset(toastW,toastH)
 -- Keep its bottom twelve pixels above the shield; grow upward for long text.
 toast.Position=UDim2.new(0.5,0,1,-76-toastH)
 layoutPanel(v.X,v.Y)
 if updatePlayerListPolicy then updatePlayerListPolicy() end
end
local hudButtons={collectionButton,shopButton,shieldButton}
local function setHUDEnabled(enabled)
 for _,b in ipairs(hudButtons) do b.Active=enabled; b.Selectable=enabled; b.AutoButtonColor=enabled end
end
updatePlayerListPolicy=function()
 local hidden=blocker.Visible or compactHUD
 if hidden==playerListWanted then return end
 playerListWanted=hidden
 playerListRequest=playerListRequest+1
 local request=playerListRequest
 task.spawn(function()
  for _=1,5 do
   if request~=playerListRequest then return end
   local ok=pcall(function()
    if hidden then
     if previousPlayerList==nil then previousPlayerList=StarterGui:GetCoreGuiEnabled(Enum.CoreGuiType.PlayerList) end
     StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,false)
    elseif previousPlayerList~=nil then
     StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList,previousPlayerList)
     previousPlayerList=nil
    end
   end)
   if ok then return end
   task.wait(0.2) -- CoreGui may still be initializing during an early modal open.
  end
  if request==playerListRequest then playerListWanted=nil end
 end)
end
local function openPanel(newMode,fromGamepad)
 local usingGamepad=fromGamepad or gamepadInput()
 if not blocker.Visible then
  previousSelection=GuiService.SelectedObject
 end
 -- Clear focus before disabling any underlying selectable.
 GuiService.SelectedObject=nil
 mode=newMode; blocker.Visible=true; toast.Visible=false
 setHUDEnabled(false)
 body.CanvasPosition=Vector2.new(0,0)
 feedback.Text=hint(); feedback.TextColor3=colors.muted
 refreshPanels(); layout()
 if usingGamepad then
  local first=mode=="Collection" and cards[1].cell or upgrades[1].buy
  GuiService.SelectedObject=first; ensureVisible(first)
 end
end
local function closePanel()
 if not blocker.Visible then return end
 GuiService.SelectedObject=nil; blocker.Visible=false
 updatePlayerListPolicy()
 setHUDEnabled(true)
 if previousSelection and previousSelection.Parent and previousSelection.Visible and previousSelection.Selectable then
  GuiService.SelectedObject=previousSelection
 end
 previousSelection=nil
end
close.Activated:Connect(closePanel)
collectionButton.Activated:Connect(function() openPanel("Collection") end)
shopButton.Activated:Connect(function() openPanel("Shop") end)
local function useShield()
 if not blocker.Visible then remote:FireServer("Shield") end
end
shieldButton.Activated:Connect(useShield)
CAS:BindAction("StormShield",function(_,inputState)
 if inputState==Enum.UserInputState.Begin then useShield() end
 return Enum.ContextActionResult.Sink
end,false,Enum.KeyCode.Q,Enum.KeyCode.ButtonY)
CAS:BindAction("StormCollection",function(_,inputState)
 if inputState==Enum.UserInputState.Begin then openPanel("Collection",true) end
 return Enum.ContextActionResult.Sink
end,false,Enum.KeyCode.ButtonL1)
CAS:BindAction("StormShop",function(_,inputState)
 if inputState==Enum.UserInputState.Begin then openPanel("Shop",true) end
 return Enum.ContextActionResult.Sink
end,false,Enum.KeyCode.ButtonR1)
CAS:BindAction("StormClose",function(_,inputState)
 if blocker.Visible then
  if inputState==Enum.UserInputState.Begin then closePanel() end
  return Enum.ContextActionResult.Sink
 end
 return Enum.ContextActionResult.Pass
end,false,Enum.KeyCode.ButtonB)
remote.OnClientEvent:Connect(function(event,payload)
 if event=="State" then
  data=payload
  coins.Text=numberText(data.coins).." COINS"
  status.Text=data.sessionOnly and "STUDIO PRACTICE: progress will not save" or (not data.saved and "Save retry in progress..." or "")
  refreshStatsText()
  local unique=0; for _,n in ipairs(data.pets) do if n>0 then unique=unique+1 end end
  if data.complete then objective.Text="STORM KEEPER! Collection complete. Keep rescuing and upgrade your camp."
  elseif #data.bag>0 then objective.Text="Return to the glowing camp beacon and hatch your eggs. [E / tap / X]"
  elseif data.rescues==0 then objective.Text="Follow the short trail to a GREEN egg. Hold E, tap, or press X to rescue."
  else objective.Text=unique.."/6 creatures  |  "..math.min(3,data.storms).."/3 storms survived  |  Rescue > hatch > upgrade" end
  refreshPanels()
 elseif event=="Toast" then announce(payload)
 elseif event=="Shop" then openPanel("Shop")
 elseif event=="Hatch" then
  announce("HATCHED: "..payload.text.."  |  +"..payload.coins.." coins",colors.mint)
  TweenService:Create(top,TweenInfo.new(0.2),{BackgroundColor3=Color3.fromRGB(43,83,78)}):Play()
  task.delay(0.6,function() TweenService:Create(top,TweenInfo.new(0.4),{BackgroundColor3=colors.dark}):Play() end)
 elseif event=="Victory" then
  openPanel("Collection")
  announce("STORM KEEPER! All six creatures rescued and three storms survived.",colors.gold)
 end
end)
RunService.RenderStepped:Connect(function()
 if canvas.AbsoluteSize~=viewportSize then layout() end
 if data then
  local remaining=math.max(0,math.ceil(data.phaseEnd-workspace:GetServerTimeNow()))
  timer.Text=(data.phase=="STORM" and "STORM " or "STORM IN ")..remaining.."s"
  timer.TextColor3=data.phase=="STORM" and Color3.fromRGB(255,143,143) or colors.gold
  local cd=math.max(0,math.ceil(data.shieldReady-workspace:GetServerTimeNow()))
  shieldButton.Text=cd>0 and "SHIELD "..cd.."s" or (UIS.TouchEnabled and "SHIELD" or "SHIELD [Q / Y]")
  shieldButton.BackgroundColor3=cd>0 and colors.muted or colors.mint
 end
end)
refreshPanels(); layout()
-- Orient only the first ordinary spawn, after Roblox's default camera has a
-- character to follow. Subsequent frames, respawns and user camera input stay
-- under the default camera controller; no Scriptable camera mode is installed.
task.spawn(function()
 local character=p.Character or p.CharacterAdded:Wait()
 local root=character:WaitForChild("HumanoidRootPart",15)
 local humanoid=character:WaitForChild("Humanoid",15)
 if not root or not humanoid or p.Character~=character then return end
 local deadline=os.clock()+10
 local readyFrames=0
 while os.clock()<deadline and p.Character==character do
  RunService.RenderStepped:Wait()
  local camera=workspace.CurrentCamera
  if camera and camera.CameraType==Enum.CameraType.Custom and camera.CameraSubject==humanoid then
   readyFrames=readyFrames+1
   if readyFrames>=2 then
    RunService:BindToRenderStep("StormWelcomeCamera",Enum.RenderPriority.Camera.Value+1,function()
     RunService:UnbindFromRenderStep("StormWelcomeCamera")
     if p.Character~=character or workspace.CurrentCamera~=camera or camera.CameraType~=Enum.CameraType.Custom then return end
     local focus=root.Position+Vector3.new(0,2,0)
     camera.CFrame=CFrame.lookAt(root.Position+Vector3.new(0,8,-14),focus)
     camera.Focus=CFrame.new(focus)
    end)
    return
   end
  else readyFrames=0 end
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
