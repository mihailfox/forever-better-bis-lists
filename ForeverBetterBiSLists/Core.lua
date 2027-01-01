-- Forever Better BiS Lists: ranked gear lists, item tooltips and configurable item alerts.
local ADDON, ns = ...
ns.ADDON = ADDON
ns.QUALITY = { [0]="9d9d9d","ffffff","1eff00","0070dd","a335ee","ff8000" }
ns.PHASES = { {id=0,name="Pre-raid"},{id=1,name="Phase 1"} }
ns.CLASS_ORDER = {"WARRIOR","PALADIN","HUNTER","ROGUE","PRIEST","SHAMAN","MAGE","WARLOCK","DRUID"}
ns.CLASS_NAMES = {WARRIOR="Warrior",PALADIN="Paladin",HUNTER="Hunter",ROGUE="Rogue",PRIEST="Priest",SHAMAN="Shaman",MAGE="Mage",WARLOCK="Warlock",DRUID="Druid"}
-- WoW Forever exposes the current retail-style specialization IDs through
-- C_SpecializationInfo. Some guide entries are build variants of one game spec:
-- Survival defaults to Weaving; Feral defaults to DPS. Both variants remain selectable.
local DEFAULT_SPEC_KEYS = {
 [71]="warrior-arms",[72]="warrior-fury",[73]="warrior-protection",
 [65]="paladin-holy",[66]="paladin-protection",[70]="paladin-retribution",
 [253]="hunter-beast-mastery",[254]="hunter-marksmanship",[255]="hunter-survival-weaving",
 [259]="rogue-assassination",[260]="rogue-combat",[261]="rogue-subtlety",
 [256]="priest-discipline",[257]="priest-holy",[258]="priest-shadow",
 [262]="shaman-elemental",[263]="shaman-enhancement",[264]="shaman-restoration",
 [62]="mage-arcane",[63]="mage-fire",[64]="mage-frost",
 [265]="warlock-affliction",[266]="warlock-demonology",[267]="warlock-destruction",
 [102]="druid-balance",[103]="druid-feral-dps",[104]="druid-feral-tank",[105]="druid-restoration",
}
local POS={"ffd100","c8ccd6","d28b4c"}
local function Plain(v) return not (issecretvalue and issecretvalue(v)) end
function ns.PosColor(pos) return POS[pos] or "7f7f86" end
local function SourceFor(row,i,side)
 if #row.src==#row.items and #row.items>1 then return row.src[i][1] end
 local parts={}
 for _,line in ipairs(row.src) do if not line[2] or line[2]==side then parts[#parts+1]=line[1] end end
 if #parts==0 then for _,line in ipairs(row.src) do parts[#parts+1]=line[1] end end
 return table.concat(parts," / ")
end

-- Detect the player's active specialization and map it to the guide's build key.
-- English-name matching is a fallback for any future specialization IDs not listed above.
function ns.DefaultPlayerSpecKey(class)
 local specID, specName
 local api=C_SpecializationInfo
 if api and api.GetSpecialization and api.GetSpecializationInfo then
  local ok,index=pcall(api.GetSpecialization)
  if ok and index then
   local infoOK,id,name=pcall(api.GetSpecializationInfo,index)
   if infoOK then specID,specName=id,name end
  end
 end
 local preferred=DEFAULT_SPEC_KEYS[specID]
 for _,spec in ipairs(ns.data.specs) do
  if spec.class==class and (spec.key==preferred or spec.name==specName) then
   return spec.key
  end
 end
 for _,spec in ipairs(ns.data.specs) do
  if spec.class==class then return spec.key end
 end
end

-- Build the visible guide index for the selected class. The alert index remains
-- scoped to the player's own class by default, regardless of the viewed class.
function ns.Build(viewClass)
 local side=UnitFactionGroup("player")=="Alliance" and "A" or "H"
 local _,playerClass=UnitClass("player")
 ns.playerClass=playerClass
 local class=viewClass or (ns.db and ns.db.viewClass) or playerClass
 local valid=false
 for _,classKey in ipairs(ns.CLASS_ORDER) do
  if classKey==class then valid=true; break end
 end
 if not valid then class=playerClass end
 if ns.db then ns.db.viewClass=class end
 local phase=ns.db.phase or 0
 local specs,index={},{}
 for _,spec in ipairs(ns.data.specs) do
  if spec.class==class then
   specs[#specs+1]=spec; spec.raidRows=0
   for _,slot in ipairs(spec.slots) do
    local list,pos,raided={},0,{}
    for _,row in ipairs(slot.rows) do
     if row.phase then spec.raidRows=spec.raidRows+1 end
     if (row.phase or 0)<=phase and phase<=(row.upto or phase) then
      local placed=false
      for i,item in ipairs(row.items) do
       if (not item[2] or item[2]==side) and not (raided[item[1]] and not row.phase) then
        if row.phase then raided[item[1]]=true end
        if not placed then pos=pos+1; placed=true end
        local entry={id=item[1],pos=pos,rank=row.rank,note=item[3],src=SourceFor(row,i,side),spec=spec,slot=slot}
        list[#list+1]=entry
        local known=index[item[1]] or {}; index[item[1]]=known; known[#known+1]=entry
       end
      end
     end
    end
    slot.list=list
   end
  end
 end
 ns.class,ns.specs,ns.index=class,specs,index
end
function ns.SpecByKey(key)
 for _,spec in ipairs(ns.specs or {}) do if spec.key==key then return spec end end
 return ns.specs and ns.specs[1]
end
function ns.PhaseName()
 for _,p in ipairs(ns.PHASES) do if p.id==(ns.db.phase or 0) then return p.name end end
 return ns.PHASES[1].name
end
function ns.SetPhase(id)
 ns.db.phase=id; ns.Build()
 if ns.BuildTooltipIndex then ns.BuildTooltipIndex() end
 if ns.Refresh then ns.Refresh() end
end

-- Keep tooltip targets independent from the class currently shown in the main window.
-- "My Class" follows the player's class; "Custom Targets" follows the selected
-- classes and individual specs in the notification options.
local function IsNotificationTarget(spec,filter)
 local selectedClasses,selectedSpecs=filter.classes or {},filter.specs or {}
 if filter.selectionMode=="custom" then
  return selectedClasses[spec.class]==true or selectedSpecs[spec.key]==true
 end
 return spec.class==(ns.playerClass or ns.class)
end

local function BuildCustomListMatchIndex()
 local direct=ns.CustomLists and ns.CustomLists.BuildSelectedItemIndex() or {}
 local index,seenTurnins={},{}
 for itemID,memberships in pairs(direct) do
  local entries={}
  for _,membership in ipairs(memberships) do
   local copy={}
   for key,value in pairs(membership) do copy[key]=value end
   entries[#entries+1]=copy
  end
  index[itemID]=entries
 end

 -- Selected custom-list results also match their known token/source items.
 -- Use the direct membership index as the source so token chains cannot recurse.
 for tokenID,gives in pairs(ns.data.turnins or {}) do
  for _,resultID in ipairs(gives) do
   for _,membership in ipairs(direct[resultID] or {}) do
    local dedupKey=tostring(membership.id)..":"..tostring(resultID)
    seenTurnins[tokenID]=seenTurnins[tokenID] or {}
    if not seenTurnins[tokenID][dedupKey] then
     seenTurnins[tokenID][dedupKey]=true
     local copy={}
     for key,value in pairs(membership) do copy[key]=value end
     copy.resultID=resultID
     copy.resultName=ns.data.items[resultID] and ns.data.items[resultID].n
     local entries=index[tokenID] or {}
     index[tokenID]=entries
     entries[#entries+1]=copy
    end
   end
  end
 end
 return index
end

-- Build a tooltip-specific index using notification targets while retaining the
-- active phase, faction filtering, per-slot ranking and turn-in tooltip behavior.
function ns.BuildTooltipIndex()
 local index={}
 local filter=ns.db and ns.db.alerts or {}
 local phase=ns.db and ns.db.phase or 0
 local side=UnitFactionGroup("player")=="Alliance" and "A" or "H"
 for _,spec in ipairs(ns.data.specs) do
  if IsNotificationTarget(spec,filter) then
   for _,slot in ipairs(spec.slots) do
    local pos,raided=0,{}
    for _,row in ipairs(slot.rows) do
     if (row.phase or 0)<=phase and phase<=(row.upto or phase) then
      local placed=false
      for i,item in ipairs(row.items) do
       if (not item[2] or item[2]==side) and not (raided[item[1]] and not row.phase) then
        if row.phase then raided[item[1]]=true end
        if not placed then pos=pos+1; placed=true end
        local entry={id=item[1],pos=pos,rank=row.rank,note=item[3],src=SourceFor(row,i,side),spec=spec,slot=slot}
        local known=index[item[1]] or {}; index[item[1]]=known; known[#known+1]=entry
       end
      end
     end
    end
   end
  end
 end
 ns.tooltipIndex=index
 ns.customTooltipIndex=BuildCustomListMatchIndex()
end

function ns.BuildAlertIndex()
 local index,filter={},ns.db.alerts or {}
 local side=UnitFactionGroup("player")=="Alliance" and "A" or "H"
 for _,spec in ipairs(ns.data.specs) do
  if IsNotificationTarget(spec,filter) then
   for _,slot in ipairs(spec.slots) do
    for _,row in ipairs(slot.rows) do
     for _,item in ipairs(row.items) do
      if not item[2] or item[2]==side then
       local list=index[item[1]] or {}; index[item[1]]=list
       list[#list+1]={spec=spec,slot=slot,rank=row.rank,class=spec.class}
      end
     end
    end
   end
  end
 end
 -- Add turn-in/source items that convert into a selected BiS item.
 for tokenID,gives in pairs(ns.data.turnins or {}) do
  for _,resultID in ipairs(gives) do
   for _,entry in ipairs(index[resultID] or {}) do
    local list=index[tokenID] or {}; index[tokenID]=list
    list[#list+1]={spec=entry.spec,slot=entry.slot,rank=entry.rank,class=entry.class,
     resultID=resultID,resultName=ns.data.items[resultID] and ns.data.items[resultID].n}
   end
  end
 end
 ns.alertIndex=index
 ns.customListAlertIndex=BuildCustomListMatchIndex()
 ns.BuildTooltipIndex()
end

local function TooltipColor()
 local hex=ns.db and ns.db.tooltipColor or "ff3333"
 if not hex:match("^%x%x%x%x%x%x$") then hex="ff3333" end
 return hex
end

local function HexColor(hex)
 return tonumber(hex:sub(1,2),16)/255,
  tonumber(hex:sub(3,4),16)/255,
  tonumber(hex:sub(5,6),16)/255
end

local function TooltipText(value)
 return tostring(value or ""):gsub("|","||"):gsub("[\r\n]"," ")
end

-- Keep the source tooltip untouched. Only the two primary item tooltip frames
-- are supported; comparison tooltips and addon-created tooltip frames are ignored.
local SUPPORTED_ITEM_TOOLTIPS = {
 GameTooltip=true,
 ItemRefTooltip=true,
}

local function IsSupportedItemTooltip(tooltip)
 if not tooltip or not tooltip.GetName then return false end
 local name=tooltip:GetName()
 return name and SUPPORTED_ITEM_TOOLTIPS[name] == true
end

local bisTooltip
local activeSourceTooltip
local activeItemID
local PANEL_WIDTH=310
local PANEL_PADDING=12
local PANEL_INNER_WIDTH=PANEL_WIDTH-(PANEL_PADDING*2)

local function CreatePanelTexture(panel,layer,point1,relative,point2,x,y,width,height,r,g,b,a)
 local texture=panel:CreateTexture(nil,layer)
 texture:SetPoint(point1,relative,point2,x,y)
 texture:SetSize(width,height)
 texture:SetColorTexture(r,g,b,a)
 return texture
end

local function CreateBiSTooltip()
 if bisTooltip then return bisTooltip end

 -- Use a plain frame rather than another GameTooltip. This panel has no tooltip
 -- owner, tooltip data handler or interaction with other tooltip addons.
 -- The panel is anonymous to avoid global frame-name collisions with earlier builds.
 local panel=CreateFrame("Frame",nil,UIParent)
 panel:SetFrameStrata("TOOLTIP")
 panel:SetClampedToScreen(true)
 panel:EnableMouse(false)
 panel:SetSize(PANEL_WIDTH,80)

 local background=panel:CreateTexture(nil,"BACKGROUND")
 background:SetAllPoints(panel)
 background:SetColorTexture(0.035,0.027,0.016,0.98)

 local borderColor={0.48,0.36,0.19,0.95}
 local top=panel:CreateTexture(nil,"BORDER")
 top:SetPoint("TOPLEFT",panel,"TOPLEFT",0,0)
 top:SetPoint("TOPRIGHT",panel,"TOPRIGHT",0,0)
 top:SetHeight(1)
 top:SetColorTexture(borderColor[1],borderColor[2],borderColor[3],borderColor[4])

 local bottom=panel:CreateTexture(nil,"BORDER")
 bottom:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",0,0)
 bottom:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",0,0)
 bottom:SetHeight(1)
 bottom:SetColorTexture(borderColor[1],borderColor[2],borderColor[3],borderColor[4])

 local left=panel:CreateTexture(nil,"BORDER")
 left:SetPoint("TOPLEFT",panel,"TOPLEFT",0,0)
 left:SetPoint("BOTTOMLEFT",panel,"BOTTOMLEFT",0,0)
 left:SetWidth(1)
 left:SetColorTexture(borderColor[1],borderColor[2],borderColor[3],borderColor[4])

 local right=panel:CreateTexture(nil,"BORDER")
 right:SetPoint("TOPRIGHT",panel,"TOPRIGHT",0,0)
 right:SetPoint("BOTTOMRIGHT",panel,"BOTTOMRIGHT",0,0)
 right:SetWidth(1)
 right:SetColorTexture(borderColor[1],borderColor[2],borderColor[3],borderColor[4])

 panel.__fbisContent={}
 panel.__fbisDynamicTextures={}
 panel:Hide()
 bisTooltip=panel
 return panel
end

local function HideBiSTooltip()
 activeSourceTooltip=nil
 activeItemID=nil
 if bisTooltip then bisTooltip:Hide() end
end

local function ComparisonTooltipFrames(sourceTooltip)
 local frames,seen={},{}
 local function add(frame)
  if frame and not seen[frame] then
   seen[frame]=true
   frames[#frames+1]=frame
  end
 end

 -- The primary tooltip exposes its comparison frames on clients that use the
 -- legacy shopping-tooltip layout.
 if type(sourceTooltip.shoppingTooltips)=="table" then
  for _,frame in pairs(sourceTooltip.shoppingTooltips) do add(frame) end
 end

 -- Keep explicit fallbacks for the main item tooltip and item-reference tooltip.
 for index=1,3 do
  if sourceTooltip==GameTooltip then
   add(_G["ShoppingTooltip"..index])
  elseif sourceTooltip==ItemRefTooltip then
   add(_G["ItemRefShoppingTooltip"..index])
  end
 end
 return frames
end

local function VisibleComparisonTooltips(sourceTooltip)
 local visible={}
 for _,frame in ipairs(ComparisonTooltipFrames(sourceTooltip)) do
  if frame.IsShown and frame:IsShown() then
   visible[#visible+1]=frame
  end
 end
 return visible
end

local function SideOverlapsComparison(left,right,comparisonFrames)
 for _,frame in ipairs(comparisonFrames) do
  if not frame.GetLeft or not frame.GetRight then return true end
  local frameLeft,frameRight=frame:GetLeft(),frame:GetRight()
  -- A shown comparison frame without usable bounds is treated as occupying
  -- both sides. Hiding our panel is safer than guessing and covering it.
  if not frameLeft or not frameRight then return true end
  if left<frameRight and right>frameLeft then return true end
 end
 return false
end

local function PositionBiSTooltip(sourceTooltip,tooltip)
 local screenWidth=UIParent:GetWidth()
 local screenHeight=UIParent:GetHeight()
 local sourceLeft=sourceTooltip:GetLeft()
 local sourceRight=sourceTooltip:GetRight()
 local panelWidth=tooltip:GetWidth() or PANEL_WIDTH
 local panelHeight=tooltip:GetHeight() or 80
 local gap=8
 local rightSpace=sourceRight and (screenWidth-sourceRight) or 0
 local leftSpace=sourceLeft or 0
 local comparisonFrames=VisibleComparisonTooltips(sourceTooltip)
 local side

 if #comparisonFrames>0 then
  -- Comparison tooltips occupy one side of the main tooltip. Prefer the
  -- opposite side, but only when the full panel fits without intersecting
  -- any visible comparison frame.
  if sourceLeft and sourceRight then
   local rightLeft=sourceRight+gap
   local rightEdge=rightLeft+panelWidth
   local leftRight=sourceLeft-gap
   local leftEdge=leftRight-panelWidth
   local rightFits=rightEdge<=screenWidth
      and not SideOverlapsComparison(rightLeft,rightEdge,comparisonFrames)
   local leftFits=leftEdge>=0
      and not SideOverlapsComparison(leftEdge,leftRight,comparisonFrames)

   if rightFits and leftFits then
    side=rightSpace>=leftSpace and "right" or "left"
   elseif rightFits then
    side="right"
   elseif leftFits then
    side="left"
   end
  end

  -- Vendor hovers automatically open equipped-item comparisons. If those
  -- panels consume both horizontal sides (or bounds are unavailable), place
  -- the BiS panel vertically rather than hiding it.
  if not side then
   local sourceTop=sourceTooltip:GetTop()
   local sourceBottom=sourceTooltip:GetBottom()
   local belowSpace=sourceBottom or 0
   local aboveSpace=sourceTop and (screenHeight-sourceTop) or 0
   tooltip:ClearAllPoints()
   if belowSpace>=panelHeight+gap or belowSpace>=aboveSpace then
    tooltip:SetPoint("TOPLEFT",sourceTooltip,"BOTTOMLEFT",0,-gap)
   else
    tooltip:SetPoint("BOTTOMLEFT",sourceTooltip,"TOPLEFT",0,gap)
   end
   tooltip:SetFrameLevel(sourceTooltip:GetFrameLevel()+5)
   tooltip:SetClampedToScreen(true)
   return true
  end
 else
  -- Preserve the normal side-selection behavior when no item comparison
  -- tooltips are visible.
  side=(rightSpace>=panelWidth+gap or rightSpace>=leftSpace) and "right" or "left"
 end

 tooltip:ClearAllPoints()
 if side=="right" then
  tooltip:SetPoint("TOPLEFT",sourceTooltip,"TOPRIGHT",gap,0)
 else
  tooltip:SetPoint("TOPRIGHT",sourceTooltip,"TOPLEFT",-gap,0)
 end
 tooltip:SetFrameLevel(sourceTooltip:GetFrameLevel()+5)
 tooltip:SetClampedToScreen(true)
 return true
end

local function RefreshBiSTooltipPosition()
 if not activeSourceTooltip or not bisTooltip then return end
 if activeSourceTooltip.IsShown and not activeSourceTooltip:IsShown() then return end

 if PositionBiSTooltip(activeSourceTooltip,bisTooltip) then
  bisTooltip:Show()
 else
  -- Keep the source active so the panel can return as soon as the comparison
  -- frames close or move away.
  bisTooltip:Hide()
 end
end

local function HookComparisonTooltip(frame)
 if not frame or not frame.HookScript or frame.__fbisComparisonTooltipHooked then return end
 frame.__fbisComparisonTooltipHooked=true
 frame:HookScript("OnShow",function()
  RefreshBiSTooltipPosition()
 end)
 frame:HookScript("OnHide",function()
  RefreshBiSTooltipPosition()
 end)
end

local function HookComparisonTooltips(sourceTooltip)
 for _,frame in ipairs(ComparisonTooltipFrames(sourceTooltip)) do
  HookComparisonTooltip(frame)
 end
end

local function ResetPanelContent(panel)
 for _,region in ipairs(panel.__fbisContent) do
  region:Hide()
 end
 for _,texture in ipairs(panel.__fbisDynamicTextures) do
  texture:Hide()
 end
 panel.__fbisContent={}
 panel.__fbisDynamicTextures={}
end

local function AddPanelText(panel,text,fontObject,color,x,y,width,align,minHeight)
 local fontString=panel:CreateFontString(nil,"ARTWORK",fontObject)
 fontString:SetPoint("TOPLEFT",panel,"TOPLEFT",x,-y)
 fontString:SetWidth(width)
 fontString:SetJustifyH(align or "LEFT")
 fontString:SetJustifyV("TOP")
 fontString:SetWordWrap(true)
 fontString:SetText(text)
 if color then fontString:SetTextColor(color[1],color[2],color[3]) end

 local height=fontString:GetStringHeight()
 if not height or height<1 then height=minHeight or 14 end
 panel.__fbisContent[#panel.__fbisContent+1]=fontString
 return math.max(height,minHeight or 14)+4
end

local function AddPanelDivider(panel,y,color)
 local divider=panel:CreateTexture(nil,"ARTWORK")
 divider:SetPoint("TOPLEFT",panel,"TOPLEFT",PANEL_PADDING,-y)
 divider:SetSize(PANEL_INNER_WIDTH,1)
 divider:SetColorTexture(color[1],color[2],color[3],color[4] or 0.75)
 panel.__fbisDynamicTextures[#panel.__fbisDynamicTextures+1]=divider
 return y+9
end

local function AddPanelDoubleLine(panel,left,right,leftColor,rightColor,y)
 local leftWidth=190
 local rightWidth=PANEL_INNER_WIDTH-leftWidth-6
 local leftHeight=AddPanelText(
  panel,left,"GameFontHighlightSmall",leftColor,
  PANEL_PADDING,y,leftWidth,"LEFT",14
 )
 local rightHeight=AddPanelText(
  panel,right,"GameFontHighlightSmall",rightColor,
  PANEL_PADDING+leftWidth+6,y,rightWidth,"RIGHT",14
 )
 return y+math.max(leftHeight,rightHeight)
end

local function AddPanelDetail(panel,label,value,y)
 if value==nil or value=="" then return y end
 return y+AddPanelText(
  panel,"  "..label..": "..TooltipText(value),
  "GameFontHighlightSmall",{0.66,0.70,0.76},
  PANEL_PADDING+4,y,PANEL_INNER_WIDTH-8,"LEFT",14
 )
end

local function ShouldShowBiSEntry(entry)
 local rank=type(entry.rank)=="string" and entry.rank:lower() or ""
 if type(entry.pos)=="number" and
    (entry.pos<=3 or rank:find("bis",1,true)) then
  return true
 end
 return ns.db and ns.db.tooltipAll == true
end

local function AddBiSEntry(panel,entry,rewardName,y)
 local classKey=entry.spec and entry.spec.class
 local className=ns.CLASS_NAMES[classKey] or classKey or "Unknown class"
 local specName=entry.spec and entry.spec.name or "Unknown specialization"
 local slotName=entry.slot and entry.slot.label or "Unassigned slot"
 local rank=TooltipText(entry.rank or "Recommended")
 local position=type(entry.pos)=="number" and ("#"..entry.pos.."  ") or ""
 -- Include the class on every row so items shared by selected classes/specs
 -- remain attributable when several notification targets are enabled.
 local left=TooltipText(className).."  ·  "..TooltipText(specName).."  ·  "..TooltipText(slotName)
 local red,green,blue=HexColor(TooltipColor())

 y=AddPanelDoubleLine(
  panel,left,position..rank,
  {0.84,0.87,0.92},{red,green,blue},y
 )
 y=AddPanelDetail(panel,"Turn-in reward",rewardName,y)
 y=AddPanelDetail(panel,"Note",entry.note,y)
 return y
end

local function AddCustomListEntry(panel,membership,y)
 local listName=TooltipText(membership.name or "Custom list")
 local className=ns.CLASS_NAMES[membership.class] or membership.class or "Unknown"
 if membership.faction and membership.faction~="" then
  className=className.." / "..membership.faction
 end
 local slotLabel=ns.CustomLists and ns.CustomLists.GetSlotLabel(membership.slot) or "Unassigned"

 y=AddPanelDoubleLine(
  panel,listName,TooltipText(slotLabel),
  {0.40,0.73,1},{0.84,0.87,0.92},y
 )
 y=AddPanelDetail(panel,"Target",className,y)
 y=AddPanelDetail(panel,"Turn-in reward",membership.resultName,y)
 y=AddPanelDetail(panel,"Note",membership.note,y)
 return y
end

local function CollectTooltipMatches(itemID)
 local builtInEntries={}
 for _,entry in ipairs(ns.tooltipIndex[itemID] or {}) do
  if ShouldShowBiSEntry(entry) then
   builtInEntries[#builtInEntries+1]={entry=entry}
  end
 end

 -- Show the recommended reward when hovering a token or other turn-in item.
 for _,give in ipairs((ns.data.turnins and ns.data.turnins[itemID]) or {}) do
  for _,entry in ipairs(ns.tooltipIndex[give] or {}) do
   if ShouldShowBiSEntry(entry) then
    builtInEntries[#builtInEntries+1]={
     entry=entry,
     rewardName=ns.data.items[give] and ns.data.items[give].n,
    }
   end
  end
 end

 local customEntries=(ns.customTooltipIndex and ns.customTooltipIndex[itemID]) or {}
 return builtInEntries,customEntries
end

local function RenderBiSTooltip(sourceTooltip,itemID,builtInEntries,customEntries)
 local panel=CreateBiSTooltip()
 panel:Hide()
 ResetPanelContent(panel)

 local y=PANEL_PADDING

 if #builtInEntries>0 then
  y=y+AddPanelText(panel,"BEST IN SLOT","GameFontNormal",{1,0.82,0.42},PANEL_PADDING,y,PANEL_INNER_WIDTH,"LEFT",18)
  y=AddPanelDivider(panel,y,{0.78,0.58,0.24,0.82})
  for _,match in ipairs(builtInEntries) do
   y=AddBiSEntry(panel,match.entry,match.rewardName,y)
  end
 end

 if #customEntries>0 then
  if #builtInEntries>0 then y=AddPanelDivider(panel,y,{0.32,0.57,0.78,0.78}) end
  y=y+AddPanelText(panel,"CUSTOM LISTS","GameFontNormal",{0.40,0.73,1},PANEL_PADDING,y,PANEL_INNER_WIDTH,"LEFT",18)
  y=AddPanelDivider(panel,y,{0.32,0.57,0.78,0.78})
  for _,membership in ipairs(customEntries) do
   y=AddCustomListEntry(panel,membership,y)
  end
 end

 panel:SetHeight(y+PANEL_PADDING)
 activeSourceTooltip=sourceTooltip
 activeItemID=itemID
 HookComparisonTooltips(sourceTooltip)
 RefreshBiSTooltipPosition()
end

local function HookSourceTooltip(tooltip)
 if tooltip.__fbisSideTooltipHooked then return end
 tooltip.__fbisSideTooltipHooked=true

 -- Post-calls run before the source tooltip's final Show(). Reposition again
 -- from OnShow so the anchor calculation uses its final dimensions.
 HookComparisonTooltips(tooltip)
 tooltip:HookScript("OnShow",function(self)
  if activeSourceTooltip==self and bisTooltip then
   RefreshBiSTooltipPosition()
  end
 end)

 tooltip:HookScript("OnHide",function(self)
  if activeSourceTooltip==self then
   HideBiSTooltip()
  end
 end)
end

local function ItemIDFromLink(link)
 if not Plain(link) or type(link)~="string" then return nil end
 return tonumber(link:match("item:(%d+)"))
end

local function ResolveTooltipItemID(tooltip,data)
 local itemID=data and data.id
 if itemID~=nil and Plain(itemID) then
  itemID=tonumber(itemID)
  if itemID and itemID>0 then return itemID end
 end

 itemID=ItemIDFromLink(data and data.hyperlink)
 if itemID then return itemID end

 -- Some item tooltip sources expose their hyperlink but omit the numeric ID.
 -- Check structured line links before falling back to the tooltip's item link.
 if data and type(data.lines)=="table" then
  for _,line in ipairs(data.lines) do
   if type(line)=="table" then
    itemID=ItemIDFromLink(line.hyperlink)
    if itemID then return itemID end
   end
  end
 end

 if tooltip and type(tooltip.GetItem)=="function" then
  local ok,_,link=pcall(tooltip.GetItem,tooltip)
  if ok then return ItemIDFromLink(link) end
 end
end

local function HandleItemTooltip(tooltip,data)
 if not IsSupportedItemTooltip(tooltip) then return end

 -- A tooltip can be rebuilt for another item without an OnHide transition.
 -- Clear the previous panel before evaluating the new item, including non-matches.
 if activeSourceTooltip==tooltip then
  HideBiSTooltip()
 end

 local itemID=ResolveTooltipItemID(tooltip,data)
 if not Plain(itemID) or type(itemID)~="number" or not ns.tooltipIndex then
  return
 end

 local builtInEntries,customEntries=CollectTooltipMatches(itemID)
 if #builtInEntries==0 and #customEntries==0 then return end

 HookSourceTooltip(tooltip)
 local ok,err=pcall(RenderBiSTooltip,tooltip,itemID,builtInEntries,customEntries)
 if not ok then
  HideBiSTooltip()
  if ns.db and ns.db.debug then print("|cffffd100BiS Lists|r side tooltip:",err) end
 end
end

local merchantTooltipSettersHooked={}
local compareItemFunctionHooked=false

local function HookGameTooltipComparison()
 if compareItemFunctionHooked or type(hooksecurefunc)~="function"
    or type(GameTooltip_ShowCompareItem)~="function" then
  return
 end

 -- MerchantItemButton_OnEnter calls this immediately after SetMerchantItem.
 -- Reposition after Blizzard has created and anchored the equipped-item
 -- comparison frames, rather than relying solely on their OnShow timing.
 local ok=pcall(hooksecurefunc,"GameTooltip_ShowCompareItem",function(tooltip)
  if not tooltip or tooltip==GameTooltip then
   RefreshBiSTooltipPosition()
  end
 end)
 if ok then compareItemFunctionHooked=true end
end

local function MerchantTooltipData(slot,isBuyback)
 local data
 local tooltipInfo=C_TooltipInfo
 if tooltipInfo then
  local getter=isBuyback and tooltipInfo.GetBuybackItem or tooltipInfo.GetMerchantItem
  if type(getter)=="function" then
   local ok,result=pcall(getter,slot)
   if ok and type(result)=="table" then data=result end
  end
 end

 data=type(data)=="table" and data or {}
 if not ResolveTooltipItemID(GameTooltip,data) then
  local getLink=isBuyback and GetBuybackItemLink or GetMerchantItemLink
  if type(getLink)=="function" then
   local ok,link=pcall(getLink,slot)
   if ok and type(link)=="string" then data.hyperlink=link end
  end
 end
 return data
end

local function HookMerchantTooltipSetter(methodName,isBuyback)
 if merchantTooltipSettersHooked[methodName] or not GameTooltip
    or type(GameTooltip[methodName])~="function"
    or type(hooksecurefunc)~="function" then
  return
 end

 local ok=pcall(hooksecurefunc,GameTooltip,methodName,function(tooltip,slot)
  if not IsSupportedItemTooltip(tooltip) or not Plain(slot)
     or type(slot)~="number" then return end
  local data=MerchantTooltipData(slot,isBuyback)
  local handled,err=pcall(HandleItemTooltip,tooltip,data)
  if not handled and ns.db and ns.db.debug then
   print("|cffffd100BiS Lists|r merchant tooltip:",err)
  end
 end)
 if ok then merchantTooltipSettersHooked[methodName]=true end
end

local function HookMerchantTooltipSetters()
 -- The tooltip setter is the reliable integration point: vendor rows call
 -- SetMerchantItem/SetBuybackItem directly, regardless of which row script
 -- or merchant-frame template invokes it.
 HookMerchantTooltipSetter("SetMerchantItem",false)
 HookMerchantTooltipSetter("SetBuybackItem",true)
end

local function MerchantItemID(button)
 if not button or type(button.GetID)~="function" then return nil end
 local ok,index=pcall(button.GetID,button)
 if not ok or not Plain(index) or type(index)~="number" then return nil end

 local isBuyback=MerchantFrame and MerchantFrame.selectedTab
     and MerchantFrame.selectedTab~=1
 local getLink=isBuyback and GetBuybackItemLink or GetMerchantItemLink
 if type(getLink)~="function" then return nil end

 local linkOK,link=pcall(getLink,index)
 if not linkOK then return nil end
 return ItemIDFromLink(link)
end

local merchantTooltipHooked=false
local function HookMerchantItemTooltip()
 if merchantTooltipHooked or type(hooksecurefunc)~="function"
    or type(MerchantItemButton_OnEnter)~="function" then
  return
 end

 local ok=pcall(hooksecurefunc,"MerchantItemButton_OnEnter",function(button)
  local itemID=MerchantItemID(button)
  if not itemID or not ns.tooltipIndex then return end

  -- The normal item post-call handles most merchant hovers. This direct
  -- fallback covers vendor tooltips whose legacy SetMerchantItem path does
  -- not dispatch an Item post-call (or provides incomplete tooltip data).
  if activeSourceTooltip==GameTooltip and activeItemID==itemID then return end
  local handled,err=pcall(HandleItemTooltip,GameTooltip,{id=itemID})
  if not handled and ns.db and ns.db.debug then
   print("|cffffd100BiS Lists|r merchant tooltip:",err)
  end
 end)
 if ok then merchantTooltipHooked=true end
end

local merchantTooltipEventsHooked=false
local function RegisterMerchantTooltipEvents()
 if merchantTooltipEventsHooked then return end
 merchantTooltipEventsHooked=true

 -- Blizzard can load the merchant UI after PLAYER_LOGIN. Retry the secure
 -- function hook when the merchant frame is actually opened.
 local frame=CreateFrame("Frame")
 frame:RegisterEvent("MERCHANT_SHOW")
 frame:SetScript("OnEvent",function()
  HookMerchantTooltipSetters()
  HookMerchantItemTooltip()
  HookGameTooltipComparison()
 end)
end

local function HookTooltips()
 -- Hook the tooltip setters directly. The merchant frame calls these methods
 -- for vendor and buyback rows, even when no Item post-call is dispatched.
 HookMerchantTooltipSetters()
 HookMerchantItemTooltip()
 HookGameTooltipComparison()
 RegisterMerchantTooltipEvents()

 if not TooltipDataProcessor or not TooltipDataProcessor.AddTooltipPostCall or
    not Enum or not Enum.TooltipDataType or not Enum.TooltipDataType.Item then
  print("|cffffd100BiS Lists|r: item tooltip API unavailable; BiS side panel not registered.")
  return
 end

 -- Pre-calls are optional. The item post-call is sufficient to display the panel;
 -- source-tooltip OnHide handles cleanup on clients without pre-call support.
 if TooltipDataProcessor.AddTooltipPreCall and TooltipDataProcessor.AllTypes then
  TooltipDataProcessor.AddTooltipPreCall(TooltipDataProcessor.AllTypes,function(tooltip)
   if IsSupportedItemTooltip(tooltip) then HideBiSTooltip() end
  end)
 end

 -- TooltipDataProcessor consumes tooltipType for callback dispatch;
 -- registered addon callbacks receive (tooltipFrame, tooltipData).
 TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item,function(tooltip,data)
  local ok,err=pcall(HandleItemTooltip,tooltip,data)
  if not ok then
   HideBiSTooltip()
   print("|cffffd100BiS Lists|r tooltip render error:",err)
  end
 end)
end

-- Notification engine: observe Blizzard roll/quest APIs only. No native loot frame is
-- moved, replaced, or hooked, so layout addons such as ForeverLootRollMover remain in control.
local function AlertMatches(id)
 local rows=ns.alertIndex and ns.alertIndex[id] or {}
 local customRows=ns.customListAlertIndex and ns.customListAlertIndex[id] or {}
 if #rows==0 and #customRows==0 then return end

 local item=ns.data.items[id]
 local name=(item and item.n) or ("Item "..id)
 local matches,seen={},{}
 for _,e in ipairs(rows) do
  local label=(ns.CLASS_NAMES[e.class] or e.class).." "..e.spec.name.." - "..e.slot.label
  if e.resultName then label=label.." (upgrades to "..e.resultName..")" end
  if not seen[label] then seen[label]=true; matches[#matches+1]=label end
 end
 for _,membership in ipairs(customRows) do
  local listName=tostring(membership.name or "Custom list"):gsub("|","||")
  local className=ns.CLASS_NAMES[membership.class] or membership.class or "Unknown"
  if membership.faction and membership.faction~="" then className=className.." / "..membership.faction end
  local slotLabel=ns.CustomLists and ns.CustomLists.GetSlotLabel(membership.slot) or "Unassigned"
  local label=("|cff66bbffCustom List|r: %s (%s) - %s"):format(listName,className,slotLabel)
  if membership.resultName then
   label=label.." (turn-in for "..tostring(membership.resultName):gsub("|","||")..")"
  end
  if membership.note and membership.note~="" then
   label=label.." - "..tostring(membership.note):gsub("|","||")
  end
  if not seen[label] then seen[label]=true; matches[#matches+1]=label end
 end
 return name,matches
end
local recent={}
local function Notify(id,source,eventKey)
 local a=ns.db and ns.db.alerts
 if not a or not a.enabled or type(id)~="number" or not Plain(id) then return end
 if source=="drop" and not a.drops then return end
 if source=="quest" and not a.questRewards then return end
 local name,matches=AlertMatches(id)
 if not name then return end

 local now=GetTime and GetTime() or 0
 -- Different event IDs can describe the same item from the same source
 -- (for example quest choice and quest-loot events). Deduplicate by item/source.
 local dedupKey=tostring(source)..":"..tostring(id)
 if recent[dedupKey] and now-recent[dedupKey]<8 then return end
 recent[dedupKey]=now
 for k,t in pairs(recent) do if now-t>60 then recent[k]=nil end end

 local metadata
 local customRows=ns.customListAlertIndex and ns.customListAlertIndex[id]
 if a.visual and not ns.data.items[id] and customRows and #customRows>0 and ns.CustomLists then
  local resolving=true
  metadata=ns.CustomLists.ResolveItem(id,function(resolved)
   if resolving then return end
   local current=ns.db and ns.db.alerts
   if not resolved or not current or not current.enabled or not current.visual
      or (source=="drop" and not current.drops)
      or (source=="quest" and not current.questRewards)
      or not ns.ShowItemAlert then
    return
   end
   -- Recheck current targets: the user may have deselected/deleted the list
   -- while item metadata was loading.
   local currentName,currentMatches=AlertMatches(id)
   if currentName then
    ns.ShowItemAlert(id,resolved.name or currentName,currentMatches,source,nil,resolved)
   end
  end)
  resolving=false
  if metadata and metadata.name then name=metadata.name end
 end

 if a.visual and ns.ShowItemAlert then ns.ShowItemAlert(id,name,matches,source,nil,metadata) end
 if a.audio and ns.PlayAlertSound then ns.PlayAlertSound() end
end

ns.GetItemAlertMatches=AlertMatches
ns.NotifyItem=Notify
local function GetRollItemID(rollID)
 if type(GetLootRollItemLink)=="function" then
  local ok,link=pcall(GetLootRollItemLink,rollID)
  if ok and type(link)=="string" then return tonumber(link:match("item:(%d+)")) end
 end
 if type(GetLootRollItemInfo)=="function" then
  local values={GetLootRollItemInfo(rollID)}
  for _,v in ipairs(values) do
   if type(v)=="string" then
    local id=tonumber(v:match("item:(%d+)"))
    if id then return id end
   end
  end
 end
end
local function IDFromQuestInfo(info)
 if type(info)~="table" then return end
 if type(info.itemID)=="number" then return info.itemID end
 if type(info.hyperlink)=="string" then return tonumber(info.hyperlink:match("item:(%d+)")) end
 if type(info.link)=="string" then return tonumber(info.link:match("item:(%d+)")) end
 if C_Item and C_Item.GetItemInfo then
  local itemID=info.itemID
  if type(itemID)=="number" then return itemID end
 end
end
local function CheckQuestRewards()
 local a=ns.db and ns.db.alerts
 if not a or not a.questRewards then return end
 local questID=type(GetQuestID)=="function" and GetQuestID() or 0
 local choices=type(GetNumQuestChoices)=="function" and GetNumQuestChoices() or 0
 for i=1,choices do
  local id
  if C_QuestInfo and C_QuestInfo.GetQuestChoiceInfo then
   local ok,info=pcall(C_QuestInfo.GetQuestChoiceInfo,i); if ok then id=IDFromQuestInfo(info) end
  end
  if not id and type(GetQuestItemLink)=="function" then
   local link=GetQuestItemLink("choice",i); if type(link)=="string" then id=tonumber(link:match("item:(%d+)")) end
  end
  if id then Notify(id,"quest","quest:"..questID..":choice:"..i) end
 end
 local rewards=type(GetNumQuestRewards)=="function" and GetNumQuestRewards() or 0
 for i=1,rewards do
  local id
  if type(GetQuestItemLink)=="function" then
   local link=GetQuestItemLink("reward",i); if type(link)=="string" then id=tonumber(link:match("item:(%d+)")) end
  end
  if not id and C_QuestInfo and C_QuestInfo.GetQuestRewardInfo then
   local ok,info=pcall(C_QuestInfo.GetQuestRewardInfo,i); if ok then id=IDFromQuestInfo(info) end
  end
  if id then Notify(id,"quest","quest:"..questID..":reward:"..i) end
 end
end
local function RegisterAlertEvents()
 local f=CreateFrame("Frame")
 for _,event in ipairs({"START_LOOT_ROLL","QUEST_COMPLETE","QUEST_LOOT_RECEIVED"}) do f:RegisterEvent(event) end
 f:SetScript("OnEvent",function(_,event,...)
  local arg1,arg2,arg3=...
  if event=="START_LOOT_ROLL" then
   local id=GetRollItemID(arg1); if id then Notify(id,"drop","roll:"..tostring(arg1)) end
  elseif event=="QUEST_COMPLETE" then
   CheckQuestRewards()
  elseif event=="QUEST_LOOT_RECEIVED" then
   local id=type(arg1)=="number" and arg1 or nil
   for _,value in ipairs({arg1,arg2,arg3}) do
    if not id and type(value)=="string" then id=tonumber(value:match("item:(%d+)")) end
   end
   if id then Notify(id,"quest","quest-loot:"..id) end
  end
 end)
end

local function InitDB(db)
 db.alerts=type(db.alerts)=="table" and db.alerts or {}
 local a=db.alerts
 if a.enabled==nil then a.enabled=false end
 if a.drops==nil then a.drops=true end
 if a.questRewards==nil then a.questRewards=true end
 if a.visual==nil then a.visual=true end
 if a.audio==nil then a.audio=true end
 if a.sound==nil then a.sound="RAID_WARNING" end
 if a.selectionMode==nil then a.selectionMode="own" end
 if type(a.autoClose)~="boolean" then a.autoClose=true end
 if type(a.autoCloseSeconds)~="number" then a.autoCloseSeconds=15 end
 a.autoCloseSeconds=math.max(5,math.min(30,math.floor(a.autoCloseSeconds+0.5)))
 if type(a.combatOpacity)~="number" then a.combatOpacity=35 end
 a.combatOpacity=math.max(20,math.min(80,math.floor((a.combatOpacity/5)+0.5)*5))
 if type(a.topOffset)~="number" then a.topOffset=50 end
 a.topOffset=math.max(0,math.min(200,math.floor((a.topOffset/5)+0.5)*5))
 if type(a.classes)~="table" then a.classes={} end
 if type(a.specs)~="table" then a.specs={} end
 if db.tooltipColor==nil then db.tooltipColor="ff3333" end
 if type(db.spec)~="table" then db.spec={} end
 local _,playerClass=UnitClass("player")
 ns.playerClass=playerClass

 -- SavedVariables are account-wide, so keep the selected guide class/spec per character.
 local characterKey=UnitGUID and UnitGUID("player")
 if not characterKey then
  local name=UnitName("player") or "Player"
  local realm=GetRealmName and GetRealmName() or ""
  characterKey=name.."@"..realm
 end
 ns.characterKey=characterKey

 db.characters=type(db.characters)=="table" and db.characters or {}
 local characterState=db.characters[characterKey]
 if type(characterState)~="table" then
  characterState={viewClass=playerClass,specs={}}
  -- One-time migration: preserve prior saved spec choices for this first character,
  -- then replace its current class choice with the active in-game specialization.
  if not db.characterStateMigrationDone then
   for classKey,specKey in pairs(db.spec) do characterState.specs[classKey]=specKey end
   characterState.specs[playerClass]=ns.DefaultPlayerSpecKey(playerClass) or characterState.specs[playerClass]
   db.characterStateMigrationDone=true
  end
  db.characters[characterKey]=characterState
 end
 if type(characterState.specs)~="table" then characterState.specs={} end
 local validViewClass=false
 for _,classKey in ipairs(ns.CLASS_ORDER) do
  if characterState.viewClass==classKey then validViewClass=true; break end
 end
 if not validViewClass then characterState.viewClass=playerClass end
 if not characterState.specs[playerClass] then
  characterState.specs[playerClass]=ns.DefaultPlayerSpecKey(playerClass)
 end

 ns.characterSettings=characterState
 db.viewClass=characterState.viewClass
 db.spec=characterState.specs
 if type(db.slot)~="table" then db.slot={} end
 db.minimap=type(db.minimap)=="table" and db.minimap or {}
 if db.minimap.hide==nil then db.minimap.hide=false end
 if db.minimap.angle==nil then db.minimap.angle=220 end
end
local init=CreateFrame("Frame")
init:RegisterEvent("PLAYER_LOGIN")
init:SetScript("OnEvent",function()
 -- Preserve existing account settings when upgrading from the previous addon name.
 if type(ForeverBetterBiSListsDB) ~= "table" then
  local legacyDB = _G["Forever" .. "BisListsDB"]
  ForeverBetterBiSListsDB = type(legacyDB) == "table" and legacyDB or {}
 end
 local db=ForeverBetterBiSListsDB; ns.db=db; InitDB(db)
 if ns.CustomLists and ns.CustomLists.Initialize then
  local ok,err=ns.CustomLists.Initialize(db)
  if not ok and db.debug then print("|cffffd100BiS Lists|r custom lists:",err) end
 end
 if type(db.spec)~="table" then db.spec={} end
 if type(db.slot)~="table" then db.slot={} end
 local phaseKnown=false; for _,p in ipairs(ns.PHASES) do if p.id==db.phase then phaseKnown=true end end
 if not phaseKnown then db.phase=0 end
 ns.Build(); ns.BuildAlertIndex(); HookTooltips(); RegisterAlertEvents()
 if ns.InitOptions then ns.InitOptions() end
 if ns.InitMinimap then ns.InitMinimap() end
end)
SLASH_FOREVERBETTERBISLISTS1="/fbis"
SLASH_FOREVERBETTERBISLISTS2="/bis"
SLASH_FOREVERBETTERBISLISTS3="/bislists"
SlashCmdList["FOREVERBETTERBISLISTS"]=function(msg)
 if not ns.db then return end
 msg=(msg or ""):lower():match("^%s*(.-)%s*$")
 if msg=="custom" then
  if ns.ToggleCustomLists then ns.ToggleCustomLists(true) end
  return
 end
 if msg=="all" or msg=="top" then
  ns.db.tooltipAll=(msg=="all")
  print("|cffffd100BiS Lists|r: tooltips show "..(ns.db.tooltipAll and "every listed item." or "the first three places and BiS items."))
  return
 end
 if msg=="options" or msg=="config" then
  if ns.optionsCategoryID then Settings.OpenToCategory(ns.optionsCategoryID) end
  return
 end
 local show=false
 if msg~="" then
  for _,spec in ipairs(ns.specs or {}) do
   if spec.name:lower():find(msg,1,true)==1 then ns.db.spec[ns.class]=spec.key; show=true; break end
  end
 end
 if ns.Toggle then ns.Toggle(show) end
end
