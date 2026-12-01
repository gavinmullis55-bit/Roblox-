-- All scenery and creatures are built from original primitives.
local World={}
local Lighting=game:GetService("Lighting")
local function part(parent,name,size,pos,color,material)
 local p=Instance.new("Part")
 p.Name=name; p.Size=size; p.Position=pos; p.Color=color
 p.Material=material or Enum.Material.SmoothPlastic
 p.Anchored=true; p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
 p.Parent=parent
 return p
end
World.part=part
function World.label(parent,text,offset,width)
 local b=Instance.new("BillboardGui"); b.Name="Label"; b.Size=UDim2.fromOffset(width or 200,58)
 b.StudsOffset=offset or Vector3.new(0,4,0); b.AlwaysOnTop=false; b.MaxDistance=115; b.Parent=parent
 local t=Instance.new("TextLabel"); t.Size=UDim2.fromScale(1,1); t.BackgroundTransparency=1
 t.Text=text; t.TextColor3=Color3.new(1,1,1); t.TextStrokeTransparency=0.3
 t.Font=Enum.Font.GothamBold; t.TextSize=15; t.TextWrapped=true; t.Parent=b
 return t
end
function World.prompt(parent,action,object,hold)
 local p=Instance.new("ProximityPrompt"); p.ActionText=action; p.ObjectText=object
 p.HoldDuration=hold or 0.25; p.MaxActivationDistance=10; p.RequiresLineOfSight=false
 p.KeyboardKeyCode=Enum.KeyCode.E; p.GamepadKeyCode=Enum.KeyCode.ButtonX; p.Parent=parent
 return p
end
function World.pet(parent,species,position,scale)
 local model=Instance.new("Model"); model.Name=species.name; model.Parent=parent
 local c=Color3.fromRGB(unpack(species.color)); scale=scale or 1
 local body=part(model,"Body",Vector3.new(2.8,2.4,2.2)*scale,position,c)
 body.Shape=Enum.PartType.Ball; body.CanCollide=false
 for _,side in ipairs({-1,1}) do
  local ear=part(model,"Ear",Vector3.new(0.65,1.7,0.75)*scale,position+Vector3.new(side*0.8,1.55,0)*scale,c)
  ear.CFrame=ear.CFrame*CFrame.Angles(0,0,side*-0.22); ear.CanCollide=false
  local eye=part(model,"Eye",Vector3.new(0.35,0.42,0.22)*scale,position+Vector3.new(side*0.58,0.25,-1.03)*scale,Color3.fromRGB(22,29,49))
  eye.Shape=Enum.PartType.Ball; eye.CanCollide=false
 end
 local nose=part(model,"Nose",Vector3.new(0.35,0.28,0.22)*scale,position+Vector3.new(0,-0.25,-1.1)*scale,Color3.fromRGB(255,245,235))
 nose.CanCollide=false
 local function detail(name,size,offset,color)
  local p=part(model,name,size*scale,position+offset*scale,color or c)
  p.CanCollide=false; return p
 end
 if species.name=="Emberfox" then
  local tail=detail("FlameTail",Vector3.new(1.1,1.1,2.5),Vector3.new(0,0,2),Color3.fromRGB(255,224,170))
  tail.Shape=Enum.PartType.Ball
 elseif species.name=="Tidefin" then
  for _,side in ipairs({-1,1}) do
   local fin=detail("Fin",Vector3.new(1.5,0.3,1.7),Vector3.new(side*1.7,0,0),Color3.fromRGB(160,238,255))
   fin.CFrame=fin.CFrame*CFrame.Angles(0,0,side*0.3)
  end
 elseif species.name=="Voltowl" then
  for _,side in ipairs({-1,1}) do
   detail("Wing",Vector3.new(1.2,1.6,0.6),Vector3.new(side*1.5,0,0),Color3.fromRGB(134,96,211))
   local rim=detail("EyeRim",Vector3.new(0.9,0.95,0.15),Vector3.new(side*0.58,0.25,-0.98),Color3.fromRGB(247,239,182))
   rim.Shape=Enum.PartType.Ball
  end
 elseif species.name=="Sunstag" then
  for _,side in ipairs({-1,1}) do
   detail("Antler",Vector3.new(0.25,2.4,0.25),Vector3.new(side,2,0),Color3.fromRGB(255,244,197))
   detail("AntlerBranch",Vector3.new(1.1,0.25,0.25),Vector3.new(side*1.3,2.7,0),Color3.fromRGB(255,244,197))
  end
 elseif species.name=="Stormwyrm" then
  for _,side in ipairs({-1,1}) do
   local wing=detail("DragonWing",Vector3.new(3,0.4,2.1),Vector3.new(side*2.2,0.5,0.3),Color3.fromRGB(173,95,206))
   wing.CFrame=wing.CFrame*CFrame.Angles(0,side*0.3,side*0.35)
  end
  detail("DragonTail",Vector3.new(0.6,0.6,3),Vector3.new(0,-0.4,2.2),Color3.fromRGB(173,95,206))
 end
 model.PrimaryPart=body
 return model
end
function World.build(Rules)
 local old=workspace:FindFirstChild("StormHatchers")
 if old then old:Destroy() end
 local root=Instance.new("Folder"); root.Name="StormHatchers"; root.Parent=workspace
 local w={root=root,nests={},guards={},petDisplays={}}
 Lighting.ClockTime=14; Lighting.Brightness=2
 Lighting.Ambient=Color3.fromRGB(118,131,157); Lighting.OutdoorAmbient=Color3.fromRGB(140,155,176)
 Lighting.FogEnd=650; Lighting.FogColor=Color3.fromRGB(140,194,220)
 workspace.FallenPartsDestroyHeight=-65
 part(root,"Sea",Vector3.new(700,3,700),Vector3.new(0,-8,0),Color3.fromRGB(38,130,164))
 local floor=part(root,"Island",Vector3.new(370,10,370),Vector3.new(0,-4,0),Color3.fromRGB(86,158,103),Enum.Material.Grass)
 floor.Shape=Enum.PartType.Block
 part(root,"Camp",Vector3.new(76,1,76),Vector3.new(0,1,0),Color3.fromRGB(214,194,151),Enum.Material.Sand)
 for _,x in ipairs({-29,29}) do
  for _,z in ipairs({-29,29}) do
   part(root,"CanopyPillar",Vector3.new(2,17,2),Vector3.new(x,10,z),Color3.fromRGB(83,70,65),Enum.Material.Wood)
  end
 end
 local roof=part(root,"ShelterRoof",Vector3.new(66,2,66),Vector3.new(0,19,0),Color3.fromRGB(43,73,91))
 roof.Transparency=0.15
 local beacon=part(root,"Beacon",Vector3.new(3,5,3),Vector3.new(0,4,0),Color3.fromRGB(110,255,209),Enum.Material.Neon)
 World.label(beacon,"STORM HATCHERS\nBring eggs here to hatch!",Vector3.new(0,8,0),290)
 local light=Instance.new("PointLight"); light.Color=beacon.Color; light.Range=35; light.Brightness=2; light.Parent=beacon
 w.bank=World.prompt(beacon,"Hatch carried eggs","Sanctuary",0.35)
 local spawn=Instance.new("SpawnLocation"); spawn.Name="CampSpawn"; spawn.Size=Vector3.new(8,1,8)
 spawn.Position=Vector3.new(0,2,-15); spawn.Anchored=true; spawn.Neutral=true; spawn.Duration=2
 spawn.Color=Color3.fromRGB(102,224,198); spawn.Material=Enum.Material.Neon; spawn.Parent=root
 w.spawn=spawn
 local shop=part(root,"UpgradeBench",Vector3.new(9,3,4),Vector3.new(15,3,-14),Color3.fromRGB(245,190,92))
 World.label(shop,"CAMP UPGRADES",Vector3.new(0,4,0))
 w.shop=World.prompt(shop,"Open upgrades","Workshop",0)
 local welcome=part(root,"MissionBoard",Vector3.new(13,8,1),Vector3.new(-17,6,-23),Color3.fromRGB(37,50,73))
 World.label(welcome,"RESCUE > HATCH > UPGRADE\n6 creatures + 3 storms = Storm Keeper",Vector3.new(0,0,-0.7),300)
 local radii={55,76,95,113,134,154}
 for i,s in ipairs(Rules.Species) do
  local angle=(i-1)*math.pi/3
  local pos=Vector3.new(math.sin(angle)*radii[i],2,math.cos(angle)*radii[i])
  local path=part(root,"Trail"..i,Vector3.new(10,0.2,radii[i]),Vector3.new(pos.X/2,1.12,pos.Z/2),Color3.fromRGB(204,188,143),Enum.Material.Sand)
  path.CFrame=CFrame.lookAt(path.Position,Vector3.new(pos.X,1.12,pos.Z))
  local ring=part(root,"Nest"..i,Vector3.new(9,1,9),pos,Color3.fromRGB(108,80,61),Enum.Material.Wood)
  local egg=part(root,"Egg"..i,Vector3.new(3,4,3),pos+Vector3.new(0,2.5,0),Color3.fromRGB(unpack(s.color)),Enum.Material.SmoothPlastic)
  egg.Shape=Enum.PartType.Ball
  local label=World.label(egg,s.name.."\n"..s.rarity,Vector3.new(0,4,0))
  w.nests[i]={part=egg,prompt=World.prompt(egg,"Rescue egg",s.name,0.5),label=label,position=pos,ready=0}
  if i>1 then
   local orb=part(root,"Sentinel"..i,Vector3.new(4,4,4),pos+Vector3.new(10,3,0),Color3.fromRGB(250,105,111),Enum.Material.Neon)
   orb.Shape=Enum.PartType.Ball; orb.CanCollide=false
   World.label(orb,"SENTINEL",Vector3.new(0,3.4,0),140)
   table.insert(w.guards,{part=orb,center=pos,angle=angle,speed=0.5+i*0.07})
  end
  World.label(ring,"CAMP  "..math.floor(radii[i]).." studs",Vector3.new(0,0,0),160)
 end
 local rng=Random.new(4371)
 for n=1,65 do
  local x,z=rng:NextNumber(-172,172),rng:NextNumber(-172,172)
  local pos=Vector3.new(x,0,z)
  local clear=Vector2.new(x,z).Magnitude>48
  for _,nest in ipairs(w.nests) do if (nest.position-pos).Magnitude<16 then clear=false end end
  if clear then
   local trunk=part(root,"Trunk",Vector3.new(2,9,2),Vector3.new(x,5,z),Color3.fromRGB(111,78,52),Enum.Material.Wood)
   trunk.CanCollide=false
   local leaves=part(root,"Crown",Vector3.new(10,10,10),Vector3.new(x,13,z),Color3.fromRGB(51,rng:NextInteger(113,155),83),Enum.Material.Grass)
   leaves.Shape=Enum.PartType.Ball; leaves.CanCollide=false
  end
 end
 return w
end
function World.setStorm(active)
 Lighting.ClockTime=active and 20 or 14
 Lighting.Brightness=active and 1.2 or 2
 Lighting.FogEnd=active and 230 or 650
 Lighting.FogColor=active and Color3.fromRGB(65,76,108) or Color3.fromRGB(140,194,220)
end
return World
