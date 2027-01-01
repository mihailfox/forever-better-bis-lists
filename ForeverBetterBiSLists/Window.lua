-- The window: spec tabs and the phase on top, the slots with what you wear on the left, the ranked
-- list of the chosen slot on the right.
local ADDON, ns = ...

local W, LEFT_W, PAD = 820, 196, 12
local HEAD_H, SUB_H, FOOT_H = 76, 30, 28
local ROW_H, SLOT_H, MAX_ROWS = 34, 30, 14
local LIST_W = W - LEFT_W - PAD * 3
local H = HEAD_H + SUB_H + ROW_H * MAX_ROWS + FOOT_H + PAD

local GOLD = { 1, 0.82, 0 }
local frame
local slotButtons, rows, tabs = {}, {}, {}
local offset, slotOffset = 0, 0
local activeCustomListID
local resolvedItemMetadata, pendingItemMetadata = {}, {}

-- Small builders ------------------------------------------------------------

local function Fill(parent, layer, r, g, b, a)
	local t = parent:CreateTexture(nil, layer or "BACKGROUND")
	t:SetColorTexture(r, g, b, a or 1)
	return t
end

-- a line that stays one screen pixel thick at any UI scale
local function Thin(t, vertical)
	if PixelUtil and PixelUtil.SetHeight then
		if vertical then
			PixelUtil.SetWidth(t, 1, 1)
		else
			PixelUtil.SetHeight(t, 1, 1)
		end
	elseif vertical then
		t:SetWidth(1)
	else
		t:SetHeight(1)
	end
end

local function Outline(f, r, g, b, a)
	local top = Fill(f, "BORDER", r, g, b, a)
	top:SetPoint("TOPLEFT")
	top:SetPoint("TOPRIGHT")
	Thin(top)
	local bottom = Fill(f, "BORDER", r, g, b, a)
	bottom:SetPoint("BOTTOMLEFT")
	bottom:SetPoint("BOTTOMRIGHT")
	Thin(bottom)
	local left = Fill(f, "BORDER", r, g, b, a)
	left:SetPoint("TOPLEFT")
	left:SetPoint("BOTTOMLEFT")
	Thin(left, true)
	local right = Fill(f, "BORDER", r, g, b, a)
	right:SetPoint("TOPRIGHT")
	right:SetPoint("BOTTOMRIGHT")
	Thin(right, true)
end

local function Text(parent, font, justify)
	local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
	fs:SetJustifyH(justify or "LEFT")
	fs:SetWordWrap(false)
	return fs
end

local function Hex(hex)
	return tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255
end

-- the guide's own label, coloured the way the guides colour it
local function RankColor(rank)
	local low = rank:lower()
	if low:find("bis", 1, true) then
		return "ff8000"
	elseif low:find("great", 1, true) then
		return "a335ee"
	elseif low:find("good", 1, true) then
		return "3d8eea"
	end
	return "8a8a92"
end

-- Player state --------------------------------------------------------------

local function PlaceIn(slot, id)
	for _, e in ipairs(slot.list) do
		if e.id == id then
			return e.pos
		end
	end
end

-- "BiS 2" for one slot, "BiS 1 / -" for the two ring or trinket slots
local function IsPlayerSlot(slot)
	local class = slot.class or ns.class
	if class ~= ns.playerClass then return false end
	local faction = slot.faction
	if faction and ns.ClassProfiles and ns.ClassProfiles.GetCurrentFaction
		and faction ~= ns.ClassProfiles.GetCurrentFaction() then return false end
	return true
end

local function SlotStatus(slot)
	if not IsPlayerSlot(slot) then
		return ""
	end
	local parts, any = {}, false
	for _, inv in ipairs(slot.inv) do
		local id = GetInventoryItemID("player", inv)
		local pos = id and PlaceIn(slot, id)
		if pos then
			any = true
			parts[#parts + 1] = ("|cff%s%d|r"):format(ns.PosColor(pos), pos)
		else
			parts[#parts + 1] = "|cff5a5a62-|r"
		end
	end
	if not any then
		return "|cff5a5a62-|r"
	end
	return "|cff9a9aa2BiS|r " .. table.concat(parts, " |cff5a5a62/|r ")
end

local function IsWorn(slot, id)
	if not IsPlayerSlot(slot) then
		return false
	end
	for _, inv in ipairs(slot.inv) do
		if GetInventoryItemID("player", inv) == id then
			return true
		end
	end
	return false
end

local function IsOwned(id)
	if not (C_Item and C_Item.GetItemCount) then
		return false
	end
	local ok, n = pcall(C_Item.GetItemCount, id, true)
	return ok and type(n) == "number" and n > 0
end

-- Rows ----------------------------------------------------------------------

local function RowEnter(self)
	if not self.id then
		return
	end
	GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
	if GameTooltip.SetItemByID then
		GameTooltip:SetItemByID(self.id)
	else
		GameTooltip:SetHyperlink("item:" .. self.id)
	end
	GameTooltip:Show()
end

local function TipLeave()
	GameTooltip:Hide()
end

local function RowClick(self)
	if not self.id or not (IsShiftKeyDown() or IsControlKeyDown()) then
		return
	end
	local link
	if C_Item and C_Item.GetItemInfo then
		local ok, _, l = pcall(C_Item.GetItemInfo, self.id)
		link = ok and l or nil
	end
	if link and HandleModifiedItemClick then
		HandleModifiedItemClick(link)
	end
end

local function CreateRow(parent, i)
	local row = CreateFrame("Button", nil, parent)
	row:SetSize(LIST_W - 8, ROW_H)
	row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)

	row.bg = Fill(row, "BACKGROUND", 1, 1, 1, 0.025)
	row.bg:SetPoint("TOPLEFT", 0, -1)
	row.bg:SetPoint("BOTTOMRIGHT", 0, 1)
	local hl = row:CreateTexture(nil, "HIGHLIGHT")
	hl:SetColorTexture(1, 0.78, 0.22, 0.08)
	hl:SetAllPoints(row.bg)

	row.mark = Fill(row, "ARTWORK", 0.33, 0.82, 0.42, 1) -- worn: a green bar on the left edge
	row.mark:SetPoint("TOPLEFT", 0, -1)
	row.mark:SetPoint("BOTTOMLEFT", 0, 1)
	row.mark:SetWidth(2)

	row.badge = Fill(row, "ARTWORK", 0, 0, 0, 0.45)
	row.badge:SetSize(26, 26)
	row.badge:SetPoint("LEFT", 8, 0)
	row.num = Text(row, "GameFontNormalLarge", "CENTER")
	row.num:SetPoint("CENTER", row.badge, "CENTER", 0, 0)

	row.iconEdge = Fill(row, "ARTWORK", 0, 0, 0, 1)
	row.iconEdge:SetSize(28, 28)
	row.iconEdge:SetPoint("LEFT", row.badge, "RIGHT", 8, 0)
	row.icon = row:CreateTexture(nil, "OVERLAY")
	row.icon:SetSize(26, 26)
	row.icon:SetPoint("CENTER", row.iconEdge, "CENTER", 0, 0)
	row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	local textX = 8 + 26 + 8 + 28 + 8
	local rightW = 160
	local width = LIST_W - 8
	row.name = Text(row, "GameFontNormal")
	row.name:SetPoint("TOPLEFT", textX, -5)
	row.name:SetWidth(width - textX - rightW - 16)
	row.src = Text(row, "GameFontHighlightSmall")
	row.src:SetPoint("BOTTOMLEFT", textX, 5)
	row.src:SetWidth(width - textX - 76)
	row.src:SetTextColor(0.6, 0.6, 0.64)

	row.rank = Text(row, "GameFontHighlightSmall", "RIGHT")
	row.rank:SetPoint("TOPRIGHT", -8, -6)
	row.rank:SetWidth(rightW)
	row.state = Text(row, "GameFontHighlightSmall", "RIGHT")
	row.state:SetPoint("BOTTOMRIGHT", -8, 5)
	row.state:SetWidth(64)

	row:SetScript("OnEnter", RowEnter)
	row:SetScript("OnLeave", TipLeave)
	row:SetScript("OnClick", RowClick)
	return row
end

local function GetDisplayItem(itemID)
	local item = ns.data.items[itemID]
	if item then return item end
	if resolvedItemMetadata[itemID] then return resolvedItemMetadata[itemID] end
	if not pendingItemMetadata[itemID] and ns.CustomLists and ns.CustomLists.ResolveItem then
		pendingItemMetadata[itemID] = true
		local synchronous = true
		local metadata = ns.CustomLists.ResolveItem(itemID, function(resolved)
			pendingItemMetadata[itemID] = nil
			if resolved then resolvedItemMetadata[itemID] = resolved end
			if not synchronous and frame and frame:IsShown() then ns.Refresh() end
		end)
		synchronous = false
		if metadata then resolvedItemMetadata[itemID] = metadata; pendingItemMetadata[itemID] = nil end
	end
	return resolvedItemMetadata[itemID]
end

local function ItemIconTexture(item)
	local icon = item and (item.icon or item.i)
	if type(icon) == "string" and not icon:find("\\", 1, true) and not icon:find("/", 1, true) then
		icon = "Interface\\Icons\\" .. icon
	end
	return icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function FillRow(row, e, slot)
	local item = GetDisplayItem(e.id)
	local qualityValue = item and (item.quality or item.q) or 1
	local quality = ns.QUALITY[qualityValue] or "ffffff"
	local itemName = item and (item.name or item.n) or ("Item " .. e.id)
	row.id = e.id
	row.num:SetText(e.pos)
	row.num:SetTextColor(Hex(ns.PosColor(e.pos)))
	if e.pos <= 3 then
		local r, g, b = Hex(ns.PosColor(e.pos))
		row.badge:SetColorTexture(r, g, b, 0.16)
	else
		row.badge:SetColorTexture(0, 0, 0, 0.35)
	end
	row.icon:SetTexture(ItemIconTexture(item))
	row.iconEdge:SetColorTexture(Hex(quality))
	local name = ("|cff%s%s|r"):format(quality, itemName)
	if e.note and e.note ~= "" then name = name .. "  |cff8a8a92" .. e.note .. "|r" end
	row.name:SetText(name)
	row.src:SetText(e.src or (slot.custom and "Custom list" or ""))
	local rank = e.rank or "Custom"
	row.rank:SetText(("|cff%s%s|r"):format(RankColor(rank), rank))
	if IsWorn(slot, e.id) then
		row.state:SetText("|cff55d16aequipped|r")
		row.mark:Show()
		row.bg:SetColorTexture(0.33, 0.82, 0.42, 0.07)
	else
		row.mark:Hide()
		row.bg:SetColorTexture(1, 1, 1, 0.025)
		row.state:SetText(IsOwned(e.id) and "|cff6fb3ffin bags|r" or "")
	end
	row:Show()
end

-- Slot buttons --------------------------------------------------------------

local function CurrentSpec()
	if activeCustomListID and ns.CustomLists then
		local spec = ns.CustomLists.GetBrowseSpec(activeCustomListID)
		if spec then return spec end
		activeCustomListID = nil
	end
	local spec = ns.SpecByKey(ns.db.spec[ns.class])
	if spec then ns.db.spec[ns.class] = spec.key end
	return spec
end

local function CreateSlotButton(parent, i)
	local b = CreateFrame("Button", nil, parent)
	b:SetSize(LEFT_W, SLOT_H)
	b:SetPoint("TOPLEFT", 0, -(i - 1) * SLOT_H)

	b.sel = Fill(b, "BACKGROUND", 1, 0.82, 0, 0.1)
	b.sel:SetPoint("TOPLEFT", 0, -1)
	b.sel:SetPoint("BOTTOMRIGHT", 0, 1)
	b.bar = Fill(b, "ARTWORK", 1, 0.82, 0, 1)
	b.bar:SetPoint("TOPLEFT", 0, -1)
	b.bar:SetPoint("BOTTOMLEFT", 0, 1)
	b.bar:SetWidth(2)
	local hl = b:CreateTexture(nil, "HIGHLIGHT")
	hl:SetColorTexture(1, 1, 1, 0.05)
	hl:SetAllPoints(b.sel)

	b.iconEdge = Fill(b, "ARTWORK", 0, 0, 0, 1)
	b.iconEdge:SetSize(22, 22)
	b.iconEdge:SetPoint("LEFT", 8, 0)
	b.icon = b:CreateTexture(nil, "OVERLAY")
	b.icon:SetSize(20, 20)
	b.icon:SetPoint("CENTER", b.iconEdge, "CENTER", 0, 0)
	b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

	b.label = Text(b, "GameFontHighlight")
	b.label:SetPoint("LEFT", b.iconEdge, "RIGHT", 8, 0)
	b.status = Text(b, "GameFontHighlightSmall", "RIGHT")
	b.status:SetPoint("RIGHT", -8, 0)

	b:SetScript("OnClick", function(self)
		ns.db.slot[CurrentSpec().key] = self.index
		offset = 0
		ns.Refresh()
	end)
	b.index = i
	return b
end

local SLOT_INFO_NAMES = {
	[1] = "HeadSlot",
	[2] = "NeckSlot",
	[3] = "ShoulderSlot",
	[5] = "ChestSlot",
	[6] = "WaistSlot",
	[7] = "LegsSlot",
	[8] = "FeetSlot",
	[9] = "WristSlot",
	[10] = "HandsSlot",
	[11] = "Finger0Slot",
	[12] = "Finger1Slot",
	[13] = "Trinket0Slot",
	[14] = "Trinket1Slot",
	[15] = "BackSlot",
	[16] = "MainHandSlot",
	[17] = "SecondaryHandSlot",
	[18] = "RangedSlot",
}

local function SlotPlaceholderTexture(slot)
	local inventorySlot = slot.inv and slot.inv[1]
	local paperDollInfo = C_PaperDollInfo

	-- Forever provides the native empty-slot texture directly from the inventory slot ID.
	if paperDollInfo and type(paperDollInfo.GetInventorySlotInfoForInvSlot) == "function" then
		local ok, _, texture = pcall(paperDollInfo.GetInventorySlotInfoForInvSlot, inventorySlot)
		if ok and texture then
			return texture
		end
	end

	-- Compatibility fallback for clients that expose only the slot-name lookup.
	local slotName = SLOT_INFO_NAMES[inventorySlot]
	if slotName then
		if paperDollInfo and type(paperDollInfo.GetInventorySlotInfo) == "function" then
			local ok, _, texture = pcall(paperDollInfo.GetInventorySlotInfo, slotName)
			if ok and texture then
				return texture
			end
		elseif type(GetInventorySlotInfo) == "function" then
			local ok, _, texture = pcall(GetInventorySlotInfo, slotName)
			if ok and texture then
				return texture
			end
		end
	end

	return "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function FillSlotButton(b, slot, selected)
	local texture
	if IsPlayerSlot(slot) and slot.inv and slot.inv[1] then
		texture = GetInventoryItemTexture("player", slot.inv[1])
	end
	if texture then
		b.icon:SetTexture(texture)
		b.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
		b.icon:SetVertexColor(1, 1, 1, 1)
	else
		b.icon:SetTexture(SlotPlaceholderTexture(slot))
		b.icon:SetTexCoord(0, 1, 0, 1)
		b.icon:SetVertexColor(0.82, 0.76, 0.65, 1)
	end
	b.label:SetText(slot.label)
	if selected then
		b.label:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
	else
		b.label:SetTextColor(0.86, 0.86, 0.9)
	end
	if IsPlayerSlot(slot) then
		b.status:SetText(SlotStatus(slot))
	else
		b.status:SetText("")
	end
	b.sel:SetShown(selected)
	b.bar:SetShown(selected)
	b:Show()
end

-- Header controls -----------------------------------------------------------

local function CreateTab(parent, spec)
	local tab = CreateFrame("Button", nil, parent)
	tab.spec = spec
	tab.key = spec.key
	tab.text = Text(tab, "GameFontNormal", "CENTER")
	tab.text:SetPoint("CENTER", 0, 0)
	tab.text:SetText(spec.name)
	tab:SetSize(tab.text:GetStringWidth() + 24, 26)
	tab.line = Fill(tab, "ARTWORK", 1, 0.82, 0, 1)
	tab.line:SetPoint("BOTTOMLEFT", 6, 0)
	tab.line:SetPoint("BOTTOMRIGHT", -6, 0)
	tab.line:SetHeight(2)
	local hl = tab:CreateTexture(nil, "HIGHLIGHT")
	hl:SetColorTexture(1, 0.82, 0.25, 0.08)
	hl:SetAllPoints()
	tab:SetScript("OnClick", function(self)
		ns.db.spec[ns.class] = self.key
		offset = 0
		ns.Refresh()
	end)
	return tab
end

-- the phase picker: a boxed button that opens a short menu under itself
local function CreatePhasePicker(parent)
	local pick = CreateFrame("Button", nil, parent)
	pick:SetSize(118, 24)
	Fill(pick, "BACKGROUND", 0.045, 0.032, 0.018, 0.96):SetAllPoints()
	Outline(pick, 0.58, 0.43, 0.20, 0.85)
	local hl = pick:CreateTexture(nil, "HIGHLIGHT")
	hl:SetColorTexture(1, 1, 1, 0.06)
	hl:SetAllPoints()
	pick.text = Text(pick, "GameFontHighlightSmall")
	pick.text:SetPoint("LEFT", 9, 0)
	pick.caret = Text(pick, "GameFontHighlightSmall", "RIGHT")
	pick.caret:SetPoint("RIGHT", -8, 1)
	pick.caret:SetText("v")
	pick.caret:SetTextColor(0.55, 0.55, 0.6)

	local menu = CreateFrame("Frame", nil, pick)
	menu:SetFrameStrata("DIALOG")
	menu:SetSize(118, #ns.PHASES * 24 + 2)
	menu:SetPoint("TOPRIGHT", pick, "BOTTOMRIGHT", 0, -2)
	menu:EnableMouse(true)
	Fill(menu, "BACKGROUND", 0.035, 0.025, 0.015, 0.99):SetAllPoints()
	Outline(menu, 0.50, 0.36, 0.16, 0.95)
	menu.items = {}
	for i, phase in ipairs(ns.PHASES) do
		local item = CreateFrame("Button", nil, menu)
		item:SetSize(116, 24)
		item:SetPoint("TOPLEFT", 1, -1 - (i - 1) * 24)
		local ihl = item:CreateTexture(nil, "HIGHLIGHT")
		ihl:SetColorTexture(1, 0.78, 0.22, 0.10)
		ihl:SetAllPoints()
		item.text = Text(item, "GameFontHighlightSmall")
		item.text:SetPoint("LEFT", 9, 0)
		item.text:SetText(phase.name)
		item.id = phase.id
		item:SetScript("OnClick", function(self)
			menu:Hide()
			offset = 0
			ns.SetPhase(self.id)
		end)
		menu.items[i] = item
	end
	menu:Hide()
	pick.menu = menu
	pick:SetScript("OnClick", function()
		menu:SetShown(not menu:IsShown())
	end)
	return pick
end

local function ClassColor(class)
	local color = RAID_CLASS_COLORS and RAID_CLASS_COLORS[class]
	if color then
		return color.r, color.g, color.b
	end
	return GOLD[1], GOLD[2], GOLD[3]
end

local UpdateSpecTabs

local function SelectClass(class)
	if not activeCustomListID and class == ns.class then return end
	activeCustomListID = nil
	slotOffset = 0
	ns.db.viewClass = class
	if ns.characterSettings then ns.characterSettings.viewClass = class end
	ns.Build(class)
	offset = 0
	if frame and frame.phase then frame.phase:Show() end
	UpdateSpecTabs(ns.specs)
	ns.Refresh()
end

local function SelectCustomList(id)
	if not (ns.CustomLists and ns.CustomLists.GetList(id)) then return end
	activeCustomListID = id
	offset, slotOffset = 0, 0
	if frame and frame.phase then frame.phase.menu:Hide(); frame.phase:Hide() end
	UpdateSpecTabs({})
	if ns.Toggle then ns.Toggle(true) end
	ns.Refresh()
end

local function CreateClassPicker(parent)
	local pick = CreateFrame("Button", nil, parent)
	pick:SetSize(154, 25)
	Fill(pick, "BACKGROUND", 0.045, 0.032, 0.018, 0.96):SetAllPoints()
	Outline(pick, 0.58, 0.43, 0.20, 0.85)
	local highlight = pick:CreateTexture(nil, "HIGHLIGHT")
	highlight:SetColorTexture(1, 0.78, 0.22, 0.08)
	highlight:SetAllPoints()
	pick.text = Text(pick, "GameFontHighlight")
	pick.text:SetPoint("LEFT", 9, 0)
	pick.caret = Text(pick, "GameFontHighlightSmall", "RIGHT")
	pick.caret:SetPoint("RIGHT", -8, 0)
	pick.caret:SetText("v")
	pick.caret:SetTextColor(0.78, 0.62, 0.34)

	local menu = CreateFrame("Frame", nil, pick, "BackdropTemplate")
	menu:SetFrameStrata("DIALOG")
	menu:SetSize(220, 300)
	menu:SetPoint("TOPLEFT", pick, "BOTTOMLEFT", 0, -2)
	menu:SetClampedToScreen(true)
	menu:SetBackdrop({
		bgFile = "Interface\\Buttons\\WHITE8X8",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = false, edgeSize = 10,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	menu:SetBackdropColor(0.035, 0.025, 0.015, 0.99)
	menu:SetBackdropBorderColor(0.50, 0.36, 0.16, 0.95)
	local scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
	scroll:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4)
	scroll:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -24, 4)
	local content = CreateFrame("Frame", nil, scroll)
	content:SetSize(190, 1)
	scroll:SetScrollChild(content)
	menu.items = {}

	local function RefreshMenu()
		local entries = {}
		for _, class in ipairs(ns.CLASS_ORDER) do
			entries[#entries + 1] = { class = class, label = ns.CLASS_NAMES[class] or class }
		end
		local lists = ns.CustomLists and ns.CustomLists.GetAll() or {}
		if #lists > 0 then
			entries[#entries + 1] = { header = true, label = "CUSTOM LISTS" }
			for _, list in ipairs(lists) do
				entries[#entries + 1] = {
					customListID = list.id,
					label = list.name .. "  ·  " .. (ns.CLASS_NAMES[list.class] or list.class),
				}
			end
		end
		local h = 25
		menu:SetHeight(math.max(52, math.min(460, #entries * h + 8)))
		content:SetWidth(190)
		content:SetHeight(#entries * h)
		scroll:SetVerticalScroll(0)
		for index, entry in ipairs(entries) do
			local button = menu.items[index]
			if not button then
				button = CreateFrame("Button", nil, content)
				button:SetSize(190, h)
				button.highlight = button:CreateTexture(nil, "HIGHLIGHT")
				button.highlight:SetColorTexture(1, 0.78, 0.22, 0.10)
				button.highlight:SetAllPoints()
				button.text = Text(button, "GameFontHighlight")
				button.text:SetPoint("LEFT", 9, 0)
				button.text:SetPoint("RIGHT", -5, 0)
				menu.items[index] = button
			end
			button:ClearAllPoints()
			button:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((index - 1) * h))
			button.text:SetText(entry.label)
			button.class, button.customListID = entry.class, entry.customListID
			button:SetEnabled(not entry.header)
			if entry.header then button.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
			elseif entry.class then
				local r, g, b = ClassColor(entry.class)
				button.text:SetTextColor(r, g, b)
			else button.text:SetTextColor(0.86, 0.86, 0.90) end
			button:SetScript("OnClick", function(self)
				menu:Hide()
				if self.class then SelectClass(self.class)
				elseif self.customListID then SelectCustomList(self.customListID) end
			end)
			button:Show()
		end
		for i = #entries + 1, #menu.items do menu.items[i]:Hide() end
	end
	function pick:RefreshOptions() RefreshMenu() end
	menu:Hide()
	pick.menu = menu
	pick:SetScript("OnClick", function()
		RefreshMenu()
		menu:SetShown(not menu:IsShown())
	end)
	return pick
end
UpdateSpecTabs = function(active)
	if not frame or not frame.header then return end
	active = active or ns.specs or {}
	local widths, totalWidth = {}, 0
	for index, spec in ipairs(active) do
		local tab = tabs[spec.key]
		if not tab then
			tab = CreateTab(frame.header, spec)
			tabs[spec.key] = tab
		end
		local width = tab.text:GetStringWidth() + 24
		widths[index] = width
		totalWidth = totalWidth + width + 2
	end

	local availableWidth = W - (PAD * 2)
	local scale = totalWidth > availableWidth and availableWidth / totalWidth or 1
	local x = PAD
	for index, spec in ipairs(active) do
		local tab = tabs[spec.key]
		tab:ClearAllPoints()
		tab:SetWidth(math.max(56, widths[index] * scale - 2))
		tab:SetPoint("TOPLEFT", frame.header, "TOPLEFT", x, -43)
		tab:Show()
		x = x + tab:GetWidth() + 2
	end

	for key, tab in pairs(tabs) do
		local activeForClass = false
		for _, spec in ipairs(active) do
			if spec.key == key then
				activeForClass = true
				break
			end
		end
		if not activeForClass then
			tab:Hide()
		end
	end
end

-- Window --------------------------------------------------------------------

local function SavePosition(self)
	self:StopMovingOrSizing()
	local point, _, relative, x, y = self:GetPoint(1)
	ns.db.pos = { point, relative, x, y }
end

local function Create()
	frame = CreateFrame("Frame", "ForeverBetterBiSListsFrame", UIParent, "BackdropTemplate")
	frame:SetSize(W, H)
	frame:SetBackdrop({
		bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
		edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
		tile = true,
		tileSize = 16,
		edgeSize = 14,
		insets = { left = 3, right = 3, top = 3, bottom = 3 },
	})
	frame:SetBackdropColor(1, 1, 1, 0.98)
	frame:SetBackdropBorderColor(0.58, 0.43, 0.20, 0.95)
	frame:SetFrameStrata("HIGH")
	frame:SetToplevel(true)
	frame:SetClampedToScreen(true)
	frame:EnableMouse(true)
	frame:SetMovable(true)
	local pos = ns.db.pos
	if type(pos) == "table" and pos[1] then
		frame:SetPoint(pos[1], UIParent, pos[2] or pos[1], pos[3] or 0, pos[4] or 0)
	else
		frame:SetPoint("CENTER")
	end
	local frameShade = Fill(frame, "BACKGROUND", 0.025, 0.018, 0.010, 0.38)
	frameShade:SetAllPoints()
	if UISpecialFrames then
		table.insert(UISpecialFrames, "ForeverBetterBiSListsFrame") -- Escape closes it
	end

	-- Blizzard-style title row, class picker, phase picker and specialization tabs.
	local head = CreateFrame("Frame", nil, frame)
	head:SetPoint("TOPLEFT", 4, -4)
	head:SetPoint("TOPRIGHT", -4, -4)
	head:SetHeight(HEAD_H - 4)
	head:EnableMouse(true)
	head:RegisterForDrag("LeftButton")
	head:SetScript("OnDragStart", function() frame:StartMoving() end)
	head:SetScript("OnDragStop", function() SavePosition(frame) end)

	local headerShade = Fill(head, "BACKGROUND", 0.08, 0.055, 0.028, 0.75)
	headerShade:SetPoint("TOPLEFT")
	headerShade:SetPoint("TOPRIGHT")
	headerShade:SetHeight(36)

	local title = Text(head, "GameFontNormalLarge")
	title:SetPoint("TOPLEFT", PAD + 2, -10)
	title:SetText("BiS Lists")
	title:SetTextColor(1, 0.82, 0.42)

	local close = CreateFrame("Button", nil, head)
	close:SetSize(26, 26)
	close:SetPoint("TOPRIGHT", -8, -5)
	close.text = Text(close, "GameFontNormalLarge", "CENTER")
	close.text:SetPoint("CENTER", 0, 1)
	close.text:SetText("x")
	close.text:SetTextColor(0.78, 0.68, 0.50)
	local closeHl = close:CreateTexture(nil, "HIGHLIGHT")
	closeHl:SetColorTexture(0.70, 0.12, 0.08, 0.22)
	closeHl:SetAllPoints()
	close:SetScript("OnClick", function() frame:Hide() end)

	frame.phase = CreatePhasePicker(head)
	frame.phase:SetPoint("RIGHT", close, "LEFT", -8, -1)

	frame.classPicker = CreateClassPicker(head)
	frame.classPicker:SetPoint("TOPLEFT", head, "TOPLEFT", 116, -6)
 
	frame.customListsButton = CreateFrame("Button", nil, head, "UIPanelButtonTemplate")
	frame.customListsButton:SetSize(108, 24)
	frame.customListsButton:SetText("Custom Lists")
	frame.customListsButton:SetPoint("RIGHT", frame.phase, "LEFT", -8, 0)
	frame.customListsButton:SetScript("OnClick", function()
		if ns.ToggleCustomLists then
			ns.ToggleCustomLists(true)
		end
	end)

	local tabRule = Fill(head, "BORDER", 0.50, 0.36, 0.16, 0.75)
	tabRule:SetPoint("BOTTOMLEFT", 8, 0)
	tabRule:SetPoint("BOTTOMRIGHT", -8, 0)
	Thin(tabRule)

	frame.header = head
	for _, spec in ipairs(ns.data.specs) do
		tabs[spec.key] = CreateTab(head, spec)
	end
	UpdateSpecTabs()

	-- left: the slots
	local left = CreateFrame("Frame", nil, frame)
	left:SetPoint("TOPLEFT", PAD, -(HEAD_H + PAD))
	left:SetSize(LEFT_W, H - HEAD_H - FOOT_H - PAD)
	local most = 0
	for _, spec in ipairs(ns.data.specs) do most = math.max(most, #spec.slots) end
	most = math.max(most, #(ns.data.slotDefinitions or {}))
	for i = 1, math.min(most, 16) do slotButtons[i] = CreateSlotButton(left, i) end
	left:EnableMouseWheel(true)
	left:SetScript("OnMouseWheel", function(_, delta)
		local current = CurrentSpec()
		local maxOffset = math.max(0, #((current and current.slots) or {}) - #slotButtons)
		slotOffset = math.max(0, math.min(maxOffset, slotOffset - delta * 2))
		ns.Refresh()
	end)
	local divider = Fill(frame, "BORDER", 0, 0, 0, 1)
	divider:SetPoint("TOPLEFT", PAD + LEFT_W + PAD / 2, -HEAD_H)
	divider:SetPoint("BOTTOMLEFT", PAD + LEFT_W + PAD / 2, FOOT_H)
	Thin(divider, true)

	-- right: the list of the chosen slot
	local sub = CreateFrame("Frame", nil, frame)
	sub:SetPoint("TOPLEFT", PAD * 2 + LEFT_W, -(HEAD_H + 4))
	sub:SetSize(LIST_W, SUB_H)
	frame.slotTitle = Text(sub, "GameFontNormalLarge")
	frame.slotTitle:SetPoint("LEFT", 8, 0)
	frame.slotHint = Text(sub, "GameFontHighlightSmall", "RIGHT")
	frame.slotHint:SetPoint("RIGHT", -8, 0)
	frame.slotHint:SetTextColor(0.5, 0.5, 0.54)

	local list = CreateFrame("Frame", nil, frame)
	list:SetPoint("TOPLEFT", sub, "BOTTOMLEFT", 0, 0)
	list:SetSize(LIST_W, ROW_H * MAX_ROWS)
	list:EnableMouseWheel(true)
	list:SetScript("OnMouseWheel", function(_, delta)
		offset = offset - delta * 2
		ns.Refresh()
	end)
	for i = 1, MAX_ROWS do
		rows[i] = CreateRow(list, i)
	end
	-- a thin bar on the right edge shows where you are in a long list
	frame.track = Fill(list, "ARTWORK", 1, 1, 1, 0.04)
	frame.track:SetPoint("TOPRIGHT", 0, -1)
	frame.track:SetPoint("BOTTOMRIGHT", 0, 1)
	frame.track:SetWidth(3)
	frame.thumb = Fill(list, "OVERLAY", 1, 0.82, 0, 0.55)
	frame.thumb:SetWidth(3)
	frame.list = list

	-- footer: source attribution
	local foot = CreateFrame("Frame", nil, frame)
	foot:SetPoint("BOTTOMLEFT")
	foot:SetPoint("BOTTOMRIGHT")
	foot:SetHeight(FOOT_H)
	Fill(foot, "BACKGROUND", 1, 1, 1, 0.03):SetAllPoints()
	local footRule = Fill(foot, "BORDER", 0.40, 0.29, 0.14, 0.75)
	footRule:SetPoint("TOPLEFT")
	footRule:SetPoint("TOPRIGHT")
	Thin(footRule)
	frame.source = Text(foot, "GameFontHighlightSmall")
	frame.source:SetPoint("LEFT", PAD + 2, 0)
	frame.source:SetTextColor(0.5, 0.5, 0.54)



	frame:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
	frame:RegisterEvent("BAG_UPDATE_DELAYED")
	frame:SetScript("OnEvent", function() ns.Refresh() end)
	frame:SetScript("OnShow", function() ns.Refresh() end)
	frame:SetScript("OnHide", function()
		frame.phase.menu:Hide()
		if frame.classPicker and frame.classPicker.menu then
			frame.classPicker.menu:Hide()
		end
	end)
	frame:Hide()
end

function ns.Refresh()
	if not frame or not frame:IsShown() then return end
	local db, spec = ns.db, CurrentSpec()
	if not spec then return end
	local customMode = spec.custom == true

	if customMode then
		frame.classPicker.text:SetText(spec.name)
		frame.classPicker.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
		frame.phase.menu:Hide()
		frame.phase:Hide()
		UpdateSpecTabs({})
	else
		local r, g, b = ClassColor(ns.class)
		frame.classPicker.text:SetText(ns.CLASS_NAMES[ns.class] or ns.class)
		frame.classPicker.text:SetTextColor(r, g, b)
		frame.phase:Show()
		UpdateSpecTabs(ns.specs)
		for _, tab in pairs(tabs) do
			if tab.spec and tab.spec.class == ns.class then
				local selected = tab.key == spec.key
				tab.line:SetShown(selected)
				if selected then tab.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
				else tab.text:SetTextColor(0.78, 0.72, 0.62) end
			end
		end
		frame.phase.text:SetText(ns.PhaseName())
		for _, item in ipairs(frame.phase.menu.items) do
			if item.id == (db.phase or 0) then item.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
			else item.text:SetTextColor(0.86, 0.86, 0.9) end
		end
	end
	if frame.classPicker and frame.classPicker.RefreshOptions then frame.classPicker:RefreshOptions() end

	local count = #spec.slots
	local chosen = db.slot[spec.key] or 1
	if type(chosen) ~= "number" or chosen < 1 or chosen > count then chosen = 1 end
	db.slot[spec.key] = chosen
	local maxOffset = math.max(0, count - #slotButtons)
	if chosen <= slotOffset then slotOffset = chosen - 1
	elseif chosen > slotOffset + #slotButtons then slotOffset = chosen - #slotButtons end
	slotOffset = math.max(0, math.min(maxOffset, slotOffset))
	for i, button in ipairs(slotButtons) do
		local slotIndex = i + slotOffset
		local slot = spec.slots[slotIndex]
		if slot then button.index = slotIndex; FillSlotButton(button, slot, slotIndex == chosen)
		else button:Hide() end
	end

	local slot = spec.slots[chosen]
	if not slot then return end
	local list = slot.list or {}
	offset = math.max(0, math.min(offset, math.max(0, #list - MAX_ROWS)))
	for i = 1, MAX_ROWS do
		local entry = list[i + offset]
		if entry then FillRow(rows[i], entry, slot)
		else rows[i].id = nil; rows[i]:Hide() end
	end

	local scrolls = #list > MAX_ROWS
	frame.track:SetShown(scrolls)
	frame.thumb:SetShown(scrolls)
	if scrolls then
		local full = ROW_H * MAX_ROWS - 2
		frame.thumb:ClearAllPoints()
		frame.thumb:SetHeight(full * MAX_ROWS / #list)
		frame.thumb:SetPoint("TOPRIGHT", frame.list, "TOPRIGHT", 0, -1 - full * offset / #list)
	end
	frame.slotTitle:SetText(("%s |cff7f7f86%s|r"):format(slot.label, spec.name))
	if scrolls then
		frame.slotHint:SetText(("%d-%d of %d, scroll for more"):format(offset + 1, math.min(#list, offset + MAX_ROWS), #list))
	elseif #list == 0 then frame.slotHint:SetText("No items assigned to this slot")
	elseif customMode then frame.slotHint:SetText(("%d item%s in this slot"):format(#list, #list == 1 and "" or "s"))
	else frame.slotHint:SetText("Shift-click links an item") end
	if customMode then
		frame.source:SetText(("Custom item list • %s / %s"):format(ns.CLASS_NAMES[spec.class] or spec.class, spec.faction or "Unknown faction"))
	else
		frame.source:SetText(("Wowhead %s guide, updated %s"):format(spec.name, spec.modified or "?"))
	end
end

function ns.RefreshCustomListBrowser()
	if not frame then return end
	if activeCustomListID and not (ns.CustomLists and ns.CustomLists.GetList(activeCustomListID)) then
		activeCustomListID = nil
		slotOffset, offset = 0, 0
	end
	if frame.classPicker and frame.classPicker.RefreshOptions then frame.classPicker:RefreshOptions() end
	if frame:IsShown() then ns.Refresh() end
end

function ns.OpenCustomListInBrowser(listID)
	if not (ns.CustomLists and ns.CustomLists.GetList(listID)) then return false, "custom list not found" end
	activeCustomListID = listID
	slotOffset, offset = 0, 0
	if not frame then Create() end
	frame:Show()
	ns.Refresh()
	return true
end

-- Opens or closes the window; with show = true it only opens.
function ns.Toggle(show)
	if not ns.db or not ns.specs then return end
	if #ns.specs == 0 and not activeCustomListID then
		print("|cffffd100BiS Lists|r: no list for your class yet.")
		return
	end
	if not frame then
		Create()
	end
	if frame:IsShown() and not show then
		frame:Hide()
	else
		frame:Show()
		ns.Refresh()
	end
end
