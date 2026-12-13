-- NOVA Nature Studio v0.2.0 | MIT
-- Editor-only geometry generator. No external assets or runtime scripts.
if not plugin then return end
local Selection = game:GetService("Selection")
local History = game:GetService("ChangeHistoryService")
local RunService = game:GetService("RunService")
local Http = game:GetService("HttpService")
local CoreGui = game:GetService("CoreGui")
local V = Vector3.new
local C = Color3.fromRGB
local UP = V(0,1,0)
local LIMIT = 3500
local ROOT = "NOVA_Nature_Generations"
local MARK = "NOVA_Nature_v1"
local toolbar = plugin:CreateToolbar("NOVA Nature")
local tool = toolbar:CreateButton("NOVA Nature Studio", "Build paths and decorate your world", "")
tool.ClickableWhenViewportHidden = true
local widget = plugin:CreateDockWidgetPluginGuiAsync("NOVA_Nature_Studio_v1", DockWidgetPluginGuiInfo.new(Enum.InitialDockState.Right,false,false,350,650,290,360))
widget.Title = "NOVA Nature Studio"
tool.Click:Connect(function() widget.Enabled = not widget.Enabled end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function() tool:SetActive(widget.Enabled) end)
tool:SetActive(widget.Enabled)

local palette = {
  bg=C(22,28,26), card=C(35,45,41), input=C(48,60,54), white=C(235,245,237),
  muted=C(174,192,180), accent=C(126,215,162), dark=C(20,38,28),
  stone={C(131,139,124),C(159,164,146),C(116,128,116)},
  grass={C(67,119,56),C(91,143,67),C(121,159,76)}, wood=C(101,72,46), metal=C(44,49,43)
}
local scroll=Instance.new("ScrollingFrame")
scroll.Size=UDim2.fromScale(1,1); scroll.BackgroundColor3=palette.bg; scroll.BorderSizePixel=0
scroll.ScrollBarThickness=5; scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y; scroll.CanvasSize=UDim2.new()
scroll.Parent=widget
local pad=Instance.new("UIPadding"); pad.PaddingLeft=UDim.new(0,12); pad.PaddingRight=UDim.new(0,12); pad.PaddingTop=UDim.new(0,12); pad.PaddingBottom=UDim.new(0,15); pad.Parent=scroll
local list=Instance.new("UIListLayout"); list.Padding=UDim.new(0,7); list.SortOrder=Enum.SortOrder.LayoutOrder; list.Parent=scroll
local order=0
local function item(class,height,color)
  order=order+1
  local x=Instance.new(class); x.Size=UDim2.new(1,0,0,height); x.LayoutOrder=order; x.BackgroundColor3=color or palette.card; x.BorderSizePixel=0; x.Parent=scroll
  if class~="TextLabel" then local corner=Instance.new("UICorner"); corner.CornerRadius=UDim.new(0,6); corner.Parent=x end
  return x
end
local function label(s,h,large)
  local x=item("TextLabel",h or 24,palette.bg); x.Text=s; x.Font=large and Enum.Font.GothamBold or Enum.Font.Gotham; x.TextSize=large and 21 or 13
  x.TextColor3=large and palette.accent or palette.muted; x.TextWrapped=true; x.TextXAlignment=Enum.TextXAlignment.Left; return x
end
local function btn(s,action,primary)
  local x=item("TextButton",32,primary and palette.accent or palette.card); x.Text=s; x.TextColor3=primary and palette.dark or palette.white; x.Font=Enum.Font.GothamBold; x.TextSize=13
  x.Activated:Connect(action); return x
end
local fields={}
local function field(key,title,value)
  local row=item("Frame",32)
  local l=Instance.new("TextLabel"); l.BackgroundTransparency=1; l.Size=UDim2.new(.65,-10,1,0); l.Position=UDim2.fromOffset(9,0); l.Text=title; l.TextSize=13; l.TextColor3=palette.white; l.Font=Enum.Font.Gotham; l.TextXAlignment=Enum.TextXAlignment.Left; l.Parent=row
  local box=Instance.new("TextBox"); box.Size=UDim2.new(.35,-8,1,-6); box.Position=UDim2.new(.65,0,0,3); box.BackgroundColor3=palette.input; box.BorderSizePixel=0; box.TextColor3=palette.white; box.TextSize=13; box.Font=Enum.Font.Gotham; box.ClearTextOnFocus=false; box.Text=tostring(value); box.Parent=row
  fields[key]=box
end
local opts={path=true,fence=true,lantern=true,grass=true,snap=true,smooth=true}
local function toggle(key,title)
  local x
  local function refresh() x.Text=(opts[key] and "ON  |  " or "OFF |  ")..title; x.TextColor3=opts[key] and palette.accent or palette.muted end
  x=btn("",function() opts[key]=not opts[key]; refresh() end); refresh()
end
label("NOVA / NATURE STUDIO",30,true)
label("v0.2  •  Woodland trails",22)
label("DRAW A TRAIL",24,true)
local status
local drawButton,backButton,clearButton
local startDrawing,undoPoint,clearDrawing
local drawn={}
local drawing=false
local drawTarget
local preview
drawButton=btn("Draw path in viewport",function() startDrawing() end,true)
backButton=btn("Undo last point",function() undoPoint() end)
clearButton=btn("Clear drawn route",function() clearDrawing() end)
status=label("Click Draw, then click ground to add points. Or select numbered markers.",62)
field("width","Path width (studs)",8)
field("spacing","Tile size (studs)",2.5)
field("seed","Variation seed",1842)
field("density","Plant coverage (%)",90)
field("border","Garden border (studs)",4)
toggle("smooth","Smooth curves")
toggle("path","Mixed woodland paving")
toggle("fence","Broken timber fences")
toggle("lantern","Warm lanterns")
toggle("grass","Lush garden borders")
toggle("snap","Snap path decorations to ground")

local busy=false
local function report(s,err)
  status.Text=s; status.TextColor3=err and C(255,168,140) or palette.accent
end
local function number(key,lo,hi,integer)
  local n=tonumber(fields[key].Text)
  if not n or n~=n or n==math.huge or n==-math.huge then error("Invalid number: "..key,0) end
  n=math.clamp(n,lo,hi); if integer then n=math.floor(n) end
  fields[key].Text=tostring(n); return n
end
local function config()
  return {width=number("width",3,30,false),step=number("spacing",1.5,6,false),seed=number("seed",0,2147483646,true),
    density=number("density",0,100,false)/100,border=number("border",2,8,false),smooth=opts.smooth,path=opts.path,fence=opts.fence,lantern=opts.lantern,grass=opts.grass,snap=opts.snap}
end
local function model(name,parent)
  local m=Instance.new("Model"); m.Name=name; m.Parent=parent; return m
end
local count=0
local function part(parent,name,size,cf,color,material,collide,shape)
  count=count+1; if count>LIMIT then error("Part limit reached. Shorten the path or lower grass density.",0) end
  local p=Instance.new("Part"); p.Name=name; p.Size=size; p.CFrame=cf; p.Color=color; p.Material=material or Enum.Material.SmoothPlastic
  p.Anchored=true; p.CanCollide=collide==true; p.CanTouch=false; p.CanQuery=collide==true; p.CastShadow=true
  p.TopSurface=Enum.SurfaceType.Smooth; p.BottomSurface=Enum.SurfaceType.Smooth
  if shape then p.Shape=shape end
  p.Parent=parent; return p
end
local function beam(parent,name,a,b,thickness,color,material,collide)
  local d=(b-a).Magnitude; if d<.02 then return end
  return part(parent,name,V(thickness,thickness,d),CFrame.lookAt((a+b)/2,b),color,material,collide)
end
local function choose(t,rng) return t[rng:NextInteger(1,#t)] end
local function tuft(parent,pos,rng,scale)
  local m=model("Wild grass",parent)
  local color=choose(palette.grass,rng)
  for i=1,4 do
    local yaw=rng:NextNumber(0,2*math.pi)
    local h=rng:NextNumber(.55,1.35)*scale
    local cf=CFrame.new(pos)*CFrame.Angles(0,yaw,0)*CFrame.new(0,h*.43,0)*CFrame.Angles(rng:NextNumber(-.38,.38),0,rng:NextNumber(-.38,.38))
    part(m,"Blade",V(.13*scale,h,.19*scale),cf,color,Enum.Material.Grass,false)
  end
  if rng:NextNumber()<.13 then
    local h=.95*scale
    part(m,"Flower stem",V(.08,h,.08),CFrame.new(pos+UP*h/2),palette.grass[1])
    part(m,"Blossom",V(.32,.19,.32)*scale,CFrame.new(pos+UP*h),C(244,205,111),nil,false,Enum.PartType.Ball)
  end
end
local function lantern(parent,pos,forward,rng)
  local m=model("Trail lantern",parent)
  local cf=CFrame.lookAt(pos,pos+forward)
  part(m,"Foot",V(.72,.22,.72),cf*CFrame.new(0,.11,0),palette.stone[1],Enum.Material.Slate)
  part(m,"Post",V(.22,3.2,.22),cf*CFrame.new(0,1.6,0),palette.wood,Enum.Material.Wood)
  part(m,"Base",V(.76,.12,.76),cf*CFrame.new(0,3.25,0),palette.metal,Enum.Material.Metal)
  local glow=part(m,"Amber glass",V(.55,.69,.55),cf*CFrame.new(0,3.65,0),C(255,190,84),Enum.Material.Neon)
  for _,x in ipairs({-.31,.31}) do for _,z in ipairs({-.31,.31}) do
    part(m,"Frame",V(.08,.8,.08),cf*CFrame.new(x,3.65,z),palette.metal,Enum.Material.Metal)
  end end
  part(m,"Cap",V(.84,.16,.84),cf*CFrame.new(0,4.08,0),palette.metal,Enum.Material.Metal)
  local light=Instance.new("PointLight"); light.Color=C(255,193,113); light.Brightness=1.25; light.Range=14; light.Shadows=false; light.Parent=glow
end

-- PATH_MATH_BEGIN
local function flatten(v) return V(v.X,0,v.Z) end
local function curvePoints(points,smooth)
  if #points<2 then error("Add at least two route points.",0) end
  local dense={points[1]}
  local total=0
  for i=1,#points-1 do
    local a,b=points[i],points[i+1]
    local length=flatten(b-a).Magnitude
    if length<.05 then error("Adjacent waypoints must differ horizontally.",0) end
    total=total+length
    if total>1400 then error("Path exceeds 1400 studs. Split it into sections.",0) end
    if smooth and #points>2 then
      local prev=points[math.max(1,i-1)]
      local nextP=points[math.min(#points,i+2)]
      -- Cubic Hermite; limit tangent lengths to avoid huge overshoot near short segments.
      local t0=(b-prev)*.5
      local t1=(nextP-a)*.5
      if t0.Magnitude>length then t0=t0.Unit*length end
      if t1.Magnitude>length then t1=t1.Unit*length end
      local n=math.max(8,math.ceil(length/.7))
      for j=1,n do
        local t=j/n; local t2=t*t; local t3=t2*t
        dense[#dense+1]=a*(2*t3-3*t2+1)+t0*(t3-2*t2+t)+b*(-2*t3+3*t2)+t1*(t3-t2)
      end
    else dense[#dense+1]=b end
  end
  return dense
end
local function routeSamples(points,step,smooth)
  local dense=curvePoints(points,smooth)
  local distances={0}
  for i=2,#dense do
    distances[i]=distances[i-1]+flatten(dense[i]-dense[i-1]).Magnitude
  end
  local total=distances[#dense]
  if total>1500 then error("Curved path is too long. Split it into sections.",0) end
  local n=math.max(1,math.ceil(total/step))
  local interval=total/n
  local cursor=2
  local samples={}
  local function at(distance)
    while cursor<#dense and distances[cursor]<distance do cursor=cursor+1 end
    local a,b=dense[cursor-1],dense[cursor]
    local span=distances[cursor]-distances[cursor-1]
    local t=span>.00001 and (distance-distances[cursor-1])/span or 0
    return a+(b-a)*t
  end
  local a=dense[1]
  for j=1,n do
    local b=at(j*interval)
    local d=flatten(b-a)
    if d.Magnitude>.0001 then
      samples[#samples+1]={pos=(a+b)*.5,forward=d.Unit,length=d.Magnitude,arcLength=interval}
    end
    a=b
  end
  return samples
end
-- PATH_MATH_END
local function selectedParts()
  local out={}
  for _,obj in ipairs(Selection:Get()) do
    if obj:IsA("BasePart") and obj:IsDescendantOf(workspace) then
      local generated=workspace:FindFirstChild(ROOT)
      if generated and obj:IsDescendantOf(generated) then error("Select original guide or surface parts, not generated geometry.",0) end
      out[#out+1]=obj
    else error("Select only Workspace parts for this action.",0) end
  end
  if #out==0 then error("Select at least one suitable part in Workspace.",0) end
  return out
end
local function route()
  if #drawn>=2 then return drawn,{},true end
  if #drawn==1 then error("Add another point or clear the drawn route.",0) end
  local selected=selectedParts()
  if #selected==1 then
    local p=selected[1]
    local alongX=p.Size.X>=p.Size.Z
    local delta=alongX and V(p.Size.X/2,0,0) or V(0,0,p.Size.Z/2)
    local top=V(0,p.Size.Y/2,0)
    return {p.CFrame:PointToWorldSpace(top-delta),p.CFrame:PointToWorldSpace(top+delta)},selected
  end
  table.sort(selected,function(a,b) return a.Name<b.Name end)
  local points={}
  for i,p in ipairs(selected) do
    if not p.Name:match("^P%d%d%d?$") then error("Name markers P01, P02, P03... (use equal digit counts).",0) end
    if i>1 and (#p.Name~=#selected[1].Name or p.Name==selected[i-1].Name) then error("Waypoint names must be unique and have equal digit counts.",0) end
    points[i]=p.Position
  end
  return points,selected
end
local function projector(exclude,enabled)
  local params=RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances=exclude; params.IgnoreWater=true
  return function(p)
    if not enabled then return p end
    local result=workspace:Raycast(p+UP*20,-UP*65,params)
    return result and result.Position or p
  end
end
-- Natural kit: layered shrubs, taller grass, rocks and small wildflower clusters.
local soil={C(117,91,59),C(131,104,71),C(98,78,53),C(153,122,80)}
local moss={C(88,123,59),C(106,141,68),C(72,107,51)}
local cobble={C(152,153,133),C(129,135,118),C(177,176,150)}
local flowerColors={C(249,238,205),C(243,204,93),C(214,149,180)}
local function rock(parent,pos,rng,scale)
  local cf=CFrame.new(pos+UP*.22*scale)*CFrame.Angles(0,rng:NextNumber(0,6.28),.12)
  part(parent,"Weathered rock",V(.85,.52,.69)*scale,cf,choose(cobble,rng),Enum.Material.Slate,false,Enum.PartType.Ball)
end
local function flowers(parent,pos,rng)
  local color=choose(flowerColors,rng)
  for j=1,3 do
    local angle=j*2.4
    local p=pos+V(math.cos(angle)*.33,0,math.sin(angle)*.33)
    local h=rng:NextNumber(.48,.95)
    part(parent,"Stem",V(.07,h,.07),CFrame.new(p+UP*h*.5),moss[1],Enum.Material.Grass)
    part(parent,"Wildflower",V(.32,.18,.32),CFrame.new(p+UP*h),color,Enum.Material.SmoothPlastic,false,Enum.PartType.Ball)
  end
end
local function shrub(parent,pos,rng,scale)
  local m=model("Leafy shrub",parent)
  for j=1,5 do
    local a=j*2.4; local r=j==1 and 0 or .57
    local p=pos+V(math.cos(a)*r,.45+((j==1) and .4 or 0),math.sin(a)*r)*scale
    local size=V(rng:NextNumber(.75,1.25),rng:NextNumber(.68,1.05),rng:NextNumber(.75,1.25))*scale
    part(m,"Foliage",size,CFrame.new(p)*CFrame.Angles(0,a,0),choose(moss,rng),Enum.Material.Grass,false,Enum.PartType.Ball)
  end
end
local function meadow(parent,pos,rng,scale)
  local m=model("Meadow clump",parent)
  for j=1,5 do
    local a=j*2.4+rng:NextNumber(-.4,.4)
    local h=rng:NextNumber(.6,1.45)*scale
    local cf=CFrame.new(pos)*CFrame.Angles(0,a,0)*CFrame.new(.19*scale,h*.39,0)*CFrame.Angles(0,0,-.2-rng:NextNumber(0,.45))
    part(m,"Grass blade",V(.22*scale,h,.09*scale),cf,choose(palette.grass,rng),Enum.Material.Grass)
  end
end
local function pathBuild(out,cfg)
  local points,selected,fromDrawing=route()
  local existing=workspace:FindFirstChild(ROOT); if existing then selected[#selected+1]=existing end
  local ground=projector(selected,cfg.snap and (fromDrawing or #Selection:Get()>1))
  local rng=Random.new(cfg.seed)
  local samples=routeSamples(points,cfg.step,cfg.smooth)
  local paving=model("Woodland mosaic",out)
  local garden=model("Garden borders",out)
  local furniture=model("Rustic furniture",out)
  local prev={}
  local run=0
  local tiles=math.max(2,math.ceil(cfg.width/cfg.step))
  local w=cfg.width/tiles
  for i,s in ipairs(samples) do
    local p=ground(s.pos)
    local right=s.forward:Cross(UP)
    if cfg.path then
      -- Ground-colored foundation hides cracks at curved tile joints.
      local cf=CFrame.lookAt(p,p+s.forward)
      part(paving,"Trail foundation",V(cfg.width-.15,.17,s.length+.35),cf*CFrame.new(0,.05,0),soil[2],Enum.Material.Ground,true)
      for k=1,tiles do
        local edge=(k==1 or k==tiles)
        local x=(k-.5)*w-cfg.width/2
        local at=ground(s.pos+right*x)
        local roll=rng:NextNumber()
        local tint,material,name
        if roll<.42 then tint=choose(soil,rng); material=Enum.Material.Ground; name="Earth tile"
        elseif roll<.75 then tint=choose(moss,rng); material=Enum.Material.Grass; name="Moss tile"
        else tint=choose(cobble,rng); material=Enum.Material.Cobblestone; name="Cobble tile" end
        local sizeX=w*(edge and rng:NextNumber(.88,1.06) or 1.025)
        local sizeZ=s.length+rng:NextNumber(.04,.21)
        local tileCF=CFrame.lookAt(at,at+s.forward)*CFrame.new(0,.15,0)
        part(paving,name,V(sizeX,.18,sizeZ),tileCF,tint,material,true)
      end
    end
    for _,side in ipairs({-1,1}) do
      local edge=ground(s.pos+right*side*(cfg.width/2+.8))
      local station=math.floor(run/4.5)
      local nextStation=math.floor((run+s.arcLength)/4.5)
      -- Leave regular openings instead of a continuous railing.
      local fenceSegment=math.floor(run/13 + (side==1 and 0 or .5))%3~=1
      if cfg.fence and (i==1 or station~=nextStation) and fenceSegment then
        part(furniture,"Rustic post",V(.42,1.95,.44),CFrame.new(edge+UP*.975),palette.wood,Enum.Material.WoodPlanks,true)
        part(furniture,"Post cap",V(.53,.16,.53),CFrame.new(edge+UP*1.91),palette.wood,Enum.Material.WoodPlanks)
        if prev[side] and (edge-prev[side]).Magnitude<7 then
          for _,h in ipairs({.63,1.35}) do beam(furniture,"Rustic rail",prev[side]+UP*h,edge+UP*h,.23,palette.wood,Enum.Material.WoodPlanks,true) end
        end
        prev[side]=edge
      elseif not fenceSegment then prev[side]=nil end
      local hasLantern=cfg.lantern and (i==1 and side==1 or (math.floor(run/12)~=math.floor((run+s.arcLength)/12) and (math.floor((run+s.arcLength)/12)%2==0)==(side==1)))
      if hasLantern then
        lantern(furniture,ground(s.pos+right*side*(cfg.width/2+1.1)),s.forward,rng)
      end
      if cfg.grass and cfg.density>0 then
        local clusters=math.max(1,math.ceil(s.arcLength/2)*math.ceil(cfg.border/3))
        for j=1,clusters do
          if rng:NextNumber()<cfg.density then
            local offset=cfg.width/2+rng:NextNumber(.3,cfg.border)
            local q=ground(s.pos+right*side*offset+s.forward*rng:NextNumber(-s.length*.48,s.length*.48))
            local r=rng:NextNumber()
            if r<.43 then shrub(garden,q,rng,rng:NextNumber(.75,1.43))
            elseif r<.78 then meadow(garden,q,rng,rng:NextNumber(.85,1.5))
            elseif r<.92 then flowers(garden,q,rng)
            else rock(garden,q,rng,rng:NextNumber(.7,1.25)) end
          end
        end
        if rng:NextNumber()<cfg.density*.65 then
          local q=ground(s.pos+right*side*(cfg.width/2+.12))
          meadow(garden,q,rng,.75)
        end
      end
    end
    run=run+s.arcLength
  end
  local serialized={}
  for i,p in ipairs(points) do serialized[i]={p.X,p.Y,p.Z} end
  out:SetAttribute("RoutePoints",Http:JSONEncode(serialized))
end
local function scatter(out,cfg)
  local rng=Random.new(cfg.seed)
  for _,p in ipairs(selectedParts()) do
    if p:IsA("Part") and p.Shape==Enum.PartType.Block then
      local nx=math.max(1,math.ceil(p.Size.X/3)); local nz=math.max(1,math.ceil(p.Size.Z/3))
      if nx*nz>10000 then error("Surface is too large. Use smaller ground sections.",0) end
      for x=1,nx do for z=1,nz do
        if rng:NextNumber()<cfg.density then
          local px=((x-1+rng:NextNumber(.25,.75))/nx-.5)*p.Size.X
          local pz=((z-1+rng:NextNumber(.25,.75))/nz-.5)*p.Size.Z
          tuft(out,p.CFrame:PointToWorldSpace(V(px,p.Size.Y/2,pz)),rng,rng:NextNumber(.75,1.3))
        end
      end end
    else error("Grass supports rectangular block Parts.",0) end
  end
end
local face="Front"
local function vines(out,cfg)
  local rng=Random.new(cfg.seed)
  for _,p in ipairs(selectedParts()) do
    if not p:IsA("Part") or p.Shape~=Enum.PartType.Block then error("Vines need rectangular block Parts.",0) end
    local width=(face=="Front" or face=="Back") and p.Size.X or p.Size.Z
    local depth=(face=="Front" or face=="Back") and p.Size.Z or p.Size.X
    local yaw=({Front=0,Back=math.pi,Left=math.pi/2,Right=-math.pi/2})[face]
    local cf=p.CFrame*CFrame.Angles(0,yaw,0)*CFrame.new(0,0,-depth/2-.07)
    if width<1 or p.Size.Y<2 then error("Wall face is too small.",0) end
    local strands=math.max(1,math.floor(width/2.8*cfg.density))
    if cfg.density==0 then return end
    if strands>80 or p.Size.Y>150 then error("Wall is too large. Split it into sections.",0) end
    for j=1,strands do
      local x=(j-.5)/strands*width-width/2
      local lo=-p.Size.Y/2+.24
      local hi=math.min(p.Size.Y/2-.24,lo+p.Size.Y*rng:NextNumber(.45,.95))
      local n=math.max(2,math.ceil((hi-lo)/.65))
      local prev
      for k=0,n do
        local y=lo+(hi-lo)*k/n
        local xx=math.clamp(x+math.sin(k*.7+j)*.36,-width/2+.22,width/2-.22)
        local point=cf:PointToWorldSpace(V(xx,y,0))
        if prev then beam(out,"Vine stem",prev,point,.075,palette.grass[1],Enum.Material.Grass) end
        prev=point
        if k%2==0 then
          for _,side in ipairs({-1,1}) do
            local lx=math.clamp(xx+.22*side,-width/2+.18,width/2-.18)
            local leafCF=cf*CFrame.new(lx,y,-.045)*CFrame.Angles(0,0,side*.65)
            part(out,"Leaf",V(.24,.48,.1),leafCF,choose(palette.grass,rng),Enum.Material.Grass,false,Enum.PartType.Ball)
          end
        end
      end
    end
  end
end

local function generationRoot()
  local r=workspace:FindFirstChild(ROOT)
  if r and (not r:IsA("Folder") or r:GetAttribute("NOVAOwner")~=MARK) then error("Workspace already has an unrelated folder named "..ROOT,0) end
  return r
end
local function run(kind,builder)
  if busy then return end
  if RunService:IsRunning() then report("Stop Play/Test mode before generating.",true); return end
  busy=true; count=0
  local out=model("NOVA "..kind,nil)
  local ok,err=pcall(function()
    local cfg=config()
    local root=generationRoot()
    builder(out,cfg)
    if count==0 then error("Nothing generated. Enable decorations or raise density.",0) end
    out:SetAttribute("NOVAOwner",MARK); out:SetAttribute("Kind",kind); out:SetAttribute("Seed",cfg.seed)
    out:SetAttribute("Settings",Http:JSONEncode(cfg))
    out.Name=kind.."_"..Http:GenerateGUID(false):sub(1,8)
    local record=History:TryBeginRecording("NOVA Generate "..kind)
    if not record then error("Studio is recording another edit. Try again.",0) end
    local committed,why=pcall(function()
      if not root then root=Instance.new("Folder"); root.Name=ROOT; root:SetAttribute("NOVAOwner",MARK); root.Parent=workspace end
      out.Parent=root
    end)
    History:FinishRecording(record,committed and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
    if not committed then error(why,0) end
  end)
  if ok then
    if kind=="Path" and #drawn>=2 then table.clear(drawn); drawTarget=nil; if preview then preview:Destroy(); preview=nil end end
    Selection:Set({out}); report("Generated "..count.." parts. Ctrl+Z to undo.",false)
  else
    out:Destroy(); report(tostring(err),true)
  end
  busy=false
end
local mouse=plugin:GetMouse()
local function destroyPreview()
  if preview then preview:Destroy(); preview=nil end
end
local function refreshPreview()
  destroyPreview()
  if #drawn==0 or not drawTarget or not drawTarget:IsDescendantOf(workspace) then return end
  local ok,why=pcall(function()
    preview=Instance.new("Folder"); preview.Name="NOVA_TrailPreview"; preview.Parent=CoreGui
    local function adorn(kind,cf,color)
      local a=Instance.new(kind)
      a.Adornee=drawTarget; a.CFrame=drawTarget.CFrame:ToObjectSpace(cf)
      a.Color3=color; a.AlwaysOnTop=true; a.ZIndex=3; a.Parent=preview
      return a
    end
    for _,p in ipairs(drawn) do
      local a=adorn("SphereHandleAdornment",CFrame.new(p+UP*.22),C(248,249,239))
      a.Radius=.34
    end
    if #drawn>=2 then
      local samples=routeSamples(drawn,1.5,opts.smooth)
      for _,s in ipairs(samples) do
        local p=s.pos+UP*.18
        local a=adorn("BoxHandleAdornment",CFrame.lookAt(p,p+s.forward),C(247,190,83))
        a.Size=V(.12,.12,s.length+.07)
        a.Transparency=.12
      end
    end
  end)
  if not ok then destroyPreview(); report("Route recorded; preview unavailable: "..tostring(why),true) end
end
local function stopDrawing()
  if drawing then drawing=false; plugin:Deactivate() end
  drawButton.Text="Draw / add route points"
end
startDrawing=function()
  if RunService:IsRunning() then report("Stop Play/Test mode first.",true); return end
  if drawing then stopDrawing(); report(#drawn.." points ready. Generate when finished.",false); return end
  plugin:Activate(true); drawing=true; drawButton.Text="Finish drawing"
  report("Click ground in the viewport to add route points.",false)
end
undoPoint=function()
  if #drawn>0 then table.remove(drawn); report(#drawn.." route points.",false); refreshPreview() end
end
clearDrawing=function()
  stopDrawing(); table.clear(drawn); drawTarget=nil; destroyPreview()
  report("Route cleared. Draw a new trail or select markers.",false)
end
mouse.Button1Down:Connect(function()
  if not drawing or not widget.Enabled or RunService:IsRunning() then return end
  if not mouse.Target then report("Click a ground surface first.",true); return end
  if #drawn>=80 then report("80-point limit. Generate this trail first.",true); return end
  local p=mouse.Hit.Position
  if #drawn>0 and flatten(p-drawn[#drawn]).Magnitude<2 then report("Choose a point at least 2 studs away.",true); return end
  if #drawn==0 then drawTarget=mouse.Target end
  drawn[#drawn+1]=p
  report(#drawn.." points. Click more ground or Finish drawing.",false)
  refreshPreview()
end)
plugin.Deactivation:Connect(function()
  drawing=false; drawButton.Text="Draw / add route points"
end)
widget:GetPropertyChangedSignal("Enabled"):Connect(function()
  if not widget.Enabled then stopDrawing(); destroyPreview() else refreshPreview() end
end)
btn("Generate woodland trail",function() stopDrawing(); run("Path",pathBuild) end,true)
label("GRASS  /  select rectangular ground Parts. Adjust coverage and seed above.",44)
btn("Scatter grass on selection",function() run("Grass",scatter) end,true)
label("VINES  /  select rectangular wall Parts. Choose its local face.",42)
local faceButton
local faces={"Front","Right","Back","Left"}
local faceIndex=1
faceButton=btn("Wall face: Front",function() faceIndex=faceIndex%#faces+1; face=faces[faceIndex]; faceButton.Text="Wall face: "..face end)
btn("Grow wall vines",function() run("Vines",vines) end,true)
label("MANAGE  /  only NOVA-generated models",27)
btn("Remove selected generation",function()
  if busy or RunService:IsRunning() then report("Stop Play/Test mode first.",true); return end
  local ok,err=pcall(function()
    local root=generationRoot()
    local chosen=Selection:Get()
    if not root or #chosen~=1 or chosen[1].Parent~=root or chosen[1]:GetAttribute("NOVAOwner")~=MARK then error("Select one complete NOVA generation model.",0) end
    local rec=History:TryBeginRecording("NOVA Remove generation"); if not rec then error("Studio is recording another edit.",0) end
    local removed,why=pcall(function() chosen[1]:Destroy() end)
    History:FinishRecording(rec,removed and Enum.FinishRecordingOperation.Commit or Enum.FinishRecordingOperation.Cancel)
    if not removed then error(why,0) end
  end)
  report(ok and "Removed. Ctrl+Z to undo." or tostring(err),not ok)
end)
plugin.Unloading:Connect(function() destroyPreview(); widget:Destroy() end)
