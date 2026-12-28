local ADDON, ns = ...
local menu
local ICON="Interface\\Icons\\INV_Sword_04"
local function ToggleMenu(owner)
 if not menu then
  menu=CreateFrame("Frame","ForeverBetterBiSListsMinimapMenu",UIParent,"BackdropTemplate")
  menu:SetSize(210,105); menu:SetFrameStrata("DIALOG"); menu:SetClampedToScreen(true)
  menu:SetBackdrop({bgFile="Interface\\DialogFrame\\UI-DialogBox-Background-Dark",edgeFile="Interface\\Tooltips\\UI-Tooltip-Border",tile=true,tileSize=16,edgeSize=14,insets={left=3,right=3,top=3,bottom=3}})
  local title=menu:CreateFontString(nil,"ARTWORK","GameFontNormal"); title:SetPoint("TOPLEFT",12,-10); title:SetText("Forever Better BiS Lists")
  local open=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"); open:SetSize(184,23); open:SetPoint("TOPLEFT",12,-34); open:SetText("Open BiS Lists")
  open:SetScript("OnClick",function() menu:Hide(); ns.Toggle(true) end)
  local cfg=CreateFrame("Button",nil,menu,"UIPanelButtonTemplate"); cfg:SetSize(184,23); cfg:SetPoint("TOPLEFT",12,-62); cfg:SetText("Options")
  cfg:SetScript("OnClick",function() menu:Hide(); if ns.optionsCategoryID then Settings.OpenToCategory(ns.optionsCategoryID) end end)
  menu:Hide()
 end
 if menu:IsShown() then menu:Hide(); return end
 menu:ClearAllPoints(); menu:SetPoint("TOPRIGHT",owner,"BOTTOMLEFT",0,0); menu:Show()
end
local function CreateButton(db)
 if not Minimap then return end
 local b=CreateFrame("Button","ForeverBetterBiSListsMinimapButton",Minimap)
 b:SetSize(31,31); b:SetFrameStrata("MEDIUM"); b:SetFrameLevel(8)
 b:RegisterForClicks("LeftButtonUp","RightButtonUp"); b:RegisterForDrag("LeftButton")
 b:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
 local border=b:CreateTexture(nil,"OVERLAY"); border:SetSize(53,53); border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder"); border:SetPoint("TOPLEFT")
 local bg=b:CreateTexture(nil,"BACKGROUND"); bg:SetSize(20,20); bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background"); bg:SetPoint("CENTER",0,1)
 local icon=b:CreateTexture(nil,"ARTWORK"); icon:SetSize(20,20); icon:SetTexture(ICON); icon:SetTexCoord(.08,.92,.08,.92); icon:SetPoint("CENTER",0,1)
 local mask=b:CreateMaskTexture(); mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask","CLAMPTOBLACKADDITIVE","CLAMPTOBLACKADDITIVE")
 mask:SetSize(20,20); mask:SetPoint("CENTER",0,1); icon:AddMaskTexture(mask); bg:AddMaskTexture(mask)
 local function Place()
  local angle=math.rad(db.angle or 220); local radius=Minimap:GetWidth()/2+5
  b:ClearAllPoints(); b:SetPoint("CENTER",Minimap,"CENTER",math.cos(angle)*radius,math.sin(angle)*radius)
 end
 b:SetScript("OnDragStart",function(self)
  self:SetScript("OnUpdate",function()
   local mx,my=Minimap:GetCenter(); local cx,cy=GetCursorPosition(); local scale=Minimap:GetEffectiveScale()
   cx,cy=cx/scale,cy/scale; db.angle=math.deg(math.atan2(cy-my,cx-mx)); Place()
  end)
 end)
 b:SetScript("OnDragStop",function(self) self:SetScript("OnUpdate",nil) end)
 b:SetScript("OnClick",function(self,button)
  if button=="RightButton" then ToggleMenu(self) else if menu then menu:Hide() end; ns.Toggle() end
 end)
 b:SetScript("OnEnter",function(self)
  GameTooltip:SetOwner(self,"ANCHOR_LEFT"); GameTooltip:AddLine("Forever Better BiS Lists",1,.82,0)
  GameTooltip:AddLine("Left-click: Open lists",1,1,1); GameTooltip:AddLine("Right-click: Quick menu",1,1,1)
  GameTooltip:AddLine("Drag: Move around minimap",.7,.7,.7); GameTooltip:Show()
 end)
 b:SetScript("OnLeave",function() GameTooltip:Hide() end)
 Place(); b:SetShown(not db.hide); ns.minimapButton=b
end
function ns.InitMinimap()
 local db=ns.db.minimap; if db.hide==nil then db.hide=false end; if db.angle==nil then db.angle=220 end
 CreateButton(db)
end
