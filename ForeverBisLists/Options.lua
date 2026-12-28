local ADDON, ns = ...
local COLORS = {
 {key="ff3333", label="Red"}, {key="ff7f50", label="Coral"}, {key="ffcc33", label="Gold"},
 {key="55dd88", label="Green"}, {key="66bbff", label="Blue"}, {key="ffffff", label="White"},
}
local SOUNDS = {
 {key="RAID_WARNING",label="Raid Warning"},{key="READY_CHECK",label="Ready Check"},
 {key="ALARM_CLOCK_WARNING_3",label="Alarm Clock"},{key="AUCTION_WINDOW_OPEN",label="Auction Window"},
 {key="LOOT_WINDOW_OPEN",label="Loot Window"},{key="IG_MAINMENU_OPEN",label="Menu Open"},
 {key="IG_MAINMENU_CLOSE",label="Menu Close"},{key="PVP_FLAG_CAPTURED_HORDE",label="Flag Captured"},
}
local function Label(p,t,template)
 local f=p:CreateFontString(nil,"ARTWORK",template or "GameFontHighlight"); f:SetText(t); return f
end
local function Button(p,t,w,fn)
 local b=CreateFrame("Button",nil,p,"UIPanelButtonTemplate"); b:SetSize(w or 110,24); b:SetText(t); b:SetScript("OnClick",fn); return b
end
local function Check(p,t,v,fn)
 local c=CreateFrame("CheckButton",nil,p,"InterfaceOptionsCheckButtonTemplate")
 c:SetSize(26,26); c.Text:SetFontObject("GameFontHighlightSmall"); c.Text:SetText(t)
 c:SetChecked(v and true or false); c:SetScript("OnClick",function(self) fn(self:GetChecked()==true) end); return c
end
function ns.PlayAlertSound(force)
 local a=ns.db and ns.db.alerts
 if not a or (not a.audio and not force) then return end
 local kit=SOUNDKIT and SOUNDKIT[a.sound]
 if kit and PlaySound then PlaySound(kit,"Master") elseif PlaySound then PlaySound(8959,"Master") end
end
function ns.ShowItemAlert(id,name,matches,sourceType)
 local a=ns.db and ns.db.alerts
 if not a or not a.visual then return end
 if not ns.alertFrame then
  local f=CreateFrame("Frame","ForeverBisListsAlertFrame",UIParent,"BackdropTemplate")
  f:SetSize(400,130); f:SetFrameStrata("HIGH"); f:SetClampedToScreen(true); f:SetPoint("TOP",UIParent,"TOP",0,-115)
  f:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background-Dark",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=14,insets={left=3,right=3,top=3,bottom=3}})
  f.title=Label(f,"BIS ITEM AVAILABLE","GameFontNormalLarge"); f.title:SetPoint("TOPLEFT",14,-12); f.title:SetTextColor(1,0.82,0.25)
  f.item=Label(f,"","GameFontHighlightLarge"); f.item:SetPoint("TOPLEFT",14,-38); f.item:SetWidth(365)
  f.kind=Label(f,"","GameFontHighlight"); f.kind:SetPoint("TOPLEFT",f.item,"BOTTOMLEFT",0,-5)
  f.matches=Label(f,"","GameFontHighlightSmall"); f.matches:SetPoint("TOPLEFT",f.kind,"BOTTOMLEFT",0,-5); f.matches:SetWidth(365); f.matches:SetJustifyH("LEFT")
  local close=Button(f,"x",22,function() f:Hide() end); close:SetPoint("TOPRIGHT",-8,-8)
  ns.alertFrame=f
 end
 local f=ns.alertFrame
 local shown={}; for i=1,math.min(#matches,4) do shown[#shown+1]=matches[i] end
 if #matches>4 then shown[#shown+1]="and "..(#matches-4).." more" end
 f.item:SetText(name)
 f.kind:SetText(sourceType=="quest" and "Quest reward" or "Group loot roll")
 f.matches:SetText(table.concat(shown,"\\n"))
 f:SetHeight(108+math.min(#shown,4)*15); f:Show()
end
local function Register(panel)
 local c=Settings.RegisterCanvasLayoutCategory(panel,panel.name); Settings.RegisterAddOnCategory(c); return c:GetID()
end
local function CreatePanel()
 local panel=CreateFrame("Frame"); panel.name="Alerts & Appearance"; panel:SetHeight(900)
 local scroll=CreateFrame("ScrollFrame",nil,panel,"UIPanelScrollFrameTemplate")
 scroll:SetPoint("TOPLEFT",4,-6); scroll:SetPoint("BOTTOMRIGHT",-30,6)
 local content=CreateFrame("Frame",nil,scroll); content:SetSize(700,880); scroll:SetScrollChild(content)
 local y=-18
 Label(content,"Forever BiS Lists","GameFontNormalLarge"):SetPoint("TOPLEFT",18,y); y=y-28
 Label(content,"Tooltip emphasis and item notifications. Settings are saved per character account.","GameFontHighlightSmall"):SetPoint("TOPLEFT",18,y); y=y-45
 Label(content,"TOOLTIP APPEARANCE","GameFontNormal"):SetPoint("TOPLEFT",18,y); y=y-30
 Label(content,"Highlight color (red by default):","GameFontHighlight"):SetPoint("TOPLEFT",22,y)
 local x=22
 for _,c in ipairs(COLORS) do
  local b=Button(content,c.label,76,function() ns.db.tooltipColor=c.key end)
  b:SetPoint("TOPLEFT",x,y-26); x=x+81
 end
 y=y-68
 Label(content,"MINIMAP","GameFontNormal"):SetPoint("TOPLEFT",18,y)
 local minimap=Check(content,"Show minimap button",not ns.db.minimap.hide,function(v)
  ns.db.minimap.hide=not v
  if ns.minimapButton then ns.minimapButton:SetShown(v) end
 end)
 minimap:SetPoint("TOPLEFT",20,y-25)
 y=y-68
 local a=ns.db.alerts
 Label(content,"ITEM NOTIFICATIONS","GameFontNormal"):SetPoint("TOPLEFT",18,y); y=y-28
 local enabled=Check(content,"Enable notifications",a.enabled,function(v) a.enabled=v; ns.BuildAlertIndex() end); enabled:SetPoint("TOPLEFT",20,y)
 local drops=Check(content,"Group loot drops",a.drops,function(v) a.drops=v end); drops:SetPoint("TOPLEFT",255,y)
 y=y-30
 local quests=Check(content,"Quest rewards",a.questRewards,function(v) a.questRewards=v end); quests:SetPoint("TOPLEFT",20,y)
 local visual=Check(content,"Visual alert",a.visual,function(v) a.visual=v end); visual:SetPoint("TOPLEFT",255,y)
 y=y-30
 local audio=Check(content,"Audio alert",a.audio,function(v) a.audio=v end); audio:SetPoint("TOPLEFT",20,y)
 local test=Button(content,"Test sound",100,function() ns.PlayAlertSound(true) end); test:SetPoint("LEFT",audio,"RIGHT",125,0)
 local testVisual=Button(content,"Test alert",100,function()
  ns.ShowItemAlert(0,"Example BiS item",{"Warrior Arms - Head","Mage Frost - Trinket"},"drop")
 end)
 testVisual:SetPoint("LEFT",test,"RIGHT",8,0)
 y=y-40
 Label(content,"Alert sound:","GameFontHighlight"):SetPoint("TOPLEFT",22,y)
 local sound
 local function RefreshSound()
  for i,s in ipairs(SOUNDS) do if s.key==a.sound then sound:SetText(s.label); return end end
  sound:SetText(SOUNDS[1].label)
 end
 sound=Button(content,"",165,function()
  local n=1; for i,s in ipairs(SOUNDS) do if s.key==a.sound then n=i end end
  n=n%#SOUNDS+1; a.sound=SOUNDS[n].key; RefreshSound()
 end); sound:SetPoint("LEFT",content,"TOPLEFT",135,y-4); RefreshSound()
 y=y-50
 Label(content,"NOTIFICATION TARGETS","GameFontNormal"):SetPoint("TOPLEFT",18,y); y=y-27
 local mode
 mode=Button(content,"",230,function()
  a.selectionMode=a.selectionMode=="own" and "custom" or "own"
  mode:SetText(a.selectionMode=="own" and "All specs for my class (default)" or "Custom classes and specs")
  ns.BuildAlertIndex()
 end)
 mode:SetPoint("TOPLEFT",22,y)
 mode:SetText(a.selectionMode=="own" and "All specs for my class (default)" or "Custom classes and specs")
 y=y-32
 Label(content,"Custom mode: selecting a class includes all its specs. You may also select individual specs from any class.","GameFontHighlightSmall"):SetPoint("TOPLEFT",22,y); y=y-30
 for _,class in ipairs(ns.CLASS_ORDER) do
  local classCB=Check(content,ns.CLASS_NAMES[class],a.classes[class],function(v)
   a.classes[class]=v
   if v then for _,s in ipairs(ns.data.specs) do if s.class==class then a.specs[s.key]=nil end end end
   ns.BuildAlertIndex()
  end)
  classCB:SetPoint("TOPLEFT",24,y)
  local specs={}
  for _,s in ipairs(ns.data.specs) do if s.class==class then specs[#specs+1]=s end end
  y=y-26
  for i,spec in ipairs(specs) do
   local specCB=Check(content,spec.name,a.specs[spec.key],function(v)
    a.specs[spec.key]=v; ns.BuildAlertIndex()
   end)
   local col=(i-1)%3; local row=math.floor((i-1)/3)
   specCB:SetPoint("TOPLEFT",48+col*175,y-row*25)
  end
  y=y-math.max(1,math.ceil(#specs/3))*25-8
 end
 content:SetHeight(math.abs(y)+25)
 return panel
end
function ns.InitOptions()
 local panel=CreatePanel(); ns.optionsCategoryID=Register(panel)
end
