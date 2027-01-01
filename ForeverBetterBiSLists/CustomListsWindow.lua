-- In-game manager for user-created item lists.
-- Notification targets are configured independently in Options.lua.

local ADDON, ns = ...
local FRAME_NAME = "ForeverBetterBiSListsCustomWindow"
local WIDTH, HEIGHT = 960, 710
local LIST_ROWS, ITEM_ROWS = 13, 13
local LIST_ROW_H, ITEM_ROW_H = 28, 30
local GOLD = { 1, 0.82, 0.42 }

local frame
local selectedID
local listOffset, itemOffset = 0, 0
local listRows, itemRows = {}, {}
local requestedItems = {}
local failedItems = {}
local itemMetadata = {}
local currentClass, currentFaction
local deleteConfirm = false
local transferFrame
local searchFrame, searchRows = nil, {}
local searchResults, searchOffset, searchQuery = {}, 0, ""
local searchSlotKey
local pendingAdds = {}

local function Fill(parent, layer, r, g, b, a)
    local texture = parent:CreateTexture(nil, layer or "BACKGROUND")
    texture:SetColorTexture(r, g, b, a or 1)
    return texture
end

local function Text(parent, value, template, justify)
    local font = parent:CreateFontString(nil, "OVERLAY", template or "GameFontHighlight")
    font:SetText(value or "")
    font:SetJustifyH(justify or "LEFT")
    font:SetWordWrap(false)
    return font
end

local function Button(parent, label, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 80, 24)
    button:SetText(label)
    button:SetScript("OnClick", onClick)
    return button
end

local function EditBox(parent, width, height, placeholder)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetAutoFocus(false)
    edit:SetSize(width, height or 24)
    edit:SetTextInsets(6, 6, 2, 2)
    if placeholder and edit.SetText then
        edit:SetText("")
        edit.placeholderText = placeholder
    end
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    edit:SetScript("OnEditFocusGained", function(self)
        if self.placeholderText and self:GetText() == self.placeholderText then
            self:SetText("")
        end
    end)
    return edit
end

local function ClassLabel(class)
    return ns.CLASS_NAMES and ns.CLASS_NAMES[class] or class or "Unknown"
end

local function ClassOptions()
    local result = {}
    local order = ns.ClassProfiles.GetClassOrder()
    for _, class in ipairs(order) do
        result[#result + 1] = { value = class, label = ClassLabel(class) }
    end
    return result
end

local function FactionOptions()
    return {
        { value = "Alliance", label = "Alliance" },
        { value = "Horde", label = "Horde" },
    }
end

local function SlotOptions()
    local list = selectedID and ns.CustomLists.GetList(selectedID)
    local class = list and list.class or currentClass
        or ns.playerClass or select(2, UnitClass("player")) or "WARRIOR"
    local faction = list and list.faction or currentFaction
        or ns.ClassProfiles.GetCurrentFaction()
    return ns.CustomLists.GetSlotOptions(class, faction)
end

local function SlotLabel(key)
    return ns.CustomLists.GetSlotLabel(key)
end

local function CreatePicker(parent, width, optionsProvider, onSelect)
    local picker = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    picker:SetSize(width, 25)
    picker.value = nil
    picker.label = ""

    local menu = CreateFrame("Frame", nil, picker, "BackdropTemplate")
    menu:SetFrameStrata("DIALOG")
    menu:SetFrameLevel(picker:GetFrameLevel() + 20)
    menu:SetClampedToScreen(true)
    menu:SetPoint("TOPLEFT", picker, "BOTTOMLEFT", 0, -2)
    menu:EnableMouse(true)
    menu:Hide()
    menu:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    menu:SetBackdropColor(0.025, 0.018, 0.010, 0.99)
    menu:SetBackdropBorderColor(0.50, 0.36, 0.16, 0.95)
    menu.items = {}

    -- Keep option menus compact. Long slot lists scroll instead of covering
    -- the item editor and the item list below.
    local optionHeight = 22
    local maxVisibleOptions = 7
    local menuWidth = width
    local scroll = CreateFrame("ScrollFrame", nil, menu, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", menu, "TOPLEFT", 4, -4)
    scroll:SetPoint("BOTTOMRIGHT", menu, "BOTTOMRIGHT", -24, 4)
    scroll:EnableMouseWheel(true)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(menuWidth - 32, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local maximum = self:GetVerticalScrollRange() or 0
        self:SetVerticalScroll(math.max(0, math.min(maximum, current - (delta * optionHeight * 3))))
    end)
    menu.scroll = scroll
    menu.content = content

    local function RefreshMenu()
        local options = optionsProvider() or {}
        local visibleOptions = math.min(#options, maxVisibleOptions)
        menu:SetSize(menuWidth, math.max(34, visibleOptions * optionHeight + 8))
        content:SetWidth(menuWidth - 32)
        content:SetHeight(math.max(1, #options * optionHeight))
        scroll:SetVerticalScroll(0)

        for index, option in ipairs(options) do
            local item = menu.items[index]
            if not item then
                item = CreateFrame("Button", nil, content)
                item:SetHeight(optionHeight)
                item.highlight = Fill(item, "HIGHLIGHT", 1, 0.78, 0.22, 0.12)
                item.highlight:SetAllPoints()
                item.text = Text(item, "", "GameFontHighlightSmall")
                item.text:SetPoint("LEFT", 8, 0)
                item.text:SetPoint("RIGHT", -5, 0)
                menu.items[index] = item
            end
            item:ClearAllPoints()
            item:SetWidth(menuWidth - 32)
            item:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -((index - 1) * optionHeight))
            item.text:SetText(option.label)
            item.optionValue = option.value
            item.optionLabel = option.label
            item:SetScript("OnClick", function(self)
                menu:Hide()
                picker:SetValue(self.optionValue, self.optionLabel)
                onSelect(self.optionValue)
            end)
            item:Show()
        end
        for index = #options + 1, #menu.items do
            menu.items[index]:Hide()
        end
    end

    function picker:SetValue(value, label)
        self.value = value
        self.label = label or tostring(value or "")
        self:SetText(self.label)
    end

    function picker:RefreshOptions()
        RefreshMenu()
    end

    picker:SetScript("OnClick", function()
        RefreshMenu()
        menu:SetShown(not menu:IsShown())
    end)
    picker.menu = menu
    return picker
end
local function SelectList(id)
    selectedID = id
    itemOffset = 0
    deleteConfirm = false
    if frame and frame.nameEdit then
        local list = id and ns.CustomLists.GetList(id)
        frame.nameEdit:SetText(list and list.name or "")
    end
    if frame then
        frame.deleteButton:SetText("Delete")
        if frame.addSlotPicker then
            frame.addSlotPicker:SetValue(nil, "Choose slot")
            frame.itemEdit:SetText("")
            frame.noteEdit:SetText("")
        end
        if searchFrame then searchFrame:Hide() end
    end
    if ns.RefreshCustomLists then
        ns.RefreshCustomLists()
    end
end

local function SetStatus(message, isError)
    if not frame or not frame.status then return end
    frame.status:SetText(message or "")
    if isError then
        frame.status:SetTextColor(1, 0.40, 0.32)
    else
        frame.status:SetTextColor(0.60, 0.82, 0.60)
    end
end

local function RefreshAddControls()
    if not frame or not frame.addSlotPicker then return end
    local enabled = selectedID ~= nil and frame.addSlotPicker.value ~= nil
    local controls = { frame.itemEdit, frame.noteEdit, frame.addButton, frame.findButton }
    for _, control in ipairs(controls) do
        if control then
            if enabled then control:Enable() else control:Disable() end
        end
    end
end

local function SaveNote(itemID, editBox)
    if not selectedID then return end
    local ok, err = ns.CustomLists.SetItemNote(selectedID, itemID, editBox:GetText())
    if not ok then
        SetStatus(err or "Could not save note.", true)
        return
    end
    editBox:ClearFocus()
    SetStatus("Item note saved.")
    ns.RefreshCustomLists()
end

local function ItemDisplay(itemID, list)
    local metadata = itemMetadata[itemID]
    if not metadata and not requestedItems[itemID] and not failedItems[itemID] then
        requestedItems[itemID] = true
        local synchronous = true
        local info = ns.CustomLists.ResolveItem(itemID, function(resolved)
            requestedItems[itemID] = nil
            if resolved then
                itemMetadata[itemID] = resolved
            else
                failedItems[itemID] = true
            end
            if not synchronous and selectedID == list.id then
                ns.RefreshCustomLists()
            end
        end)
        synchronous = false
        if info then
            itemMetadata[itemID] = info
            requestedItems[itemID] = nil
        end
        metadata = itemMetadata[itemID]
    end

    if not metadata then
        return "Item " .. tostring(itemID), "Interface\\Icons\\INV_Misc_QuestionMark"
    end

    return metadata.name or ("Item " .. tostring(itemID)),
        metadata.icon or "Interface\\Icons\\INV_Misc_QuestionMark"
end

local function ShowItemTooltip(button)
    if not button.itemID then return end
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    if GameTooltip.SetItemByID then
        GameTooltip:SetItemByID(button.itemID)
    else
        GameTooltip:SetHyperlink("item:" .. button.itemID)
    end
    GameTooltip:Show()
end

local function HideItemTooltip()
    GameTooltip:Hide()
end

local function RefreshListRows()
    local lists = ns.CustomLists.GetAll()
    if selectedID and not ns.CustomLists.GetList(selectedID) then
        selectedID = nil
    end
    if not selectedID and #lists > 0 then
        selectedID = lists[1].id
        if frame.nameEdit then
            frame.nameEdit:SetText(lists[1].name)
        end
    end

    local maximumOffset = math.max(0, #lists - LIST_ROWS)
    listOffset = math.max(0, math.min(listOffset, maximumOffset))

    for rowIndex = 1, LIST_ROWS do
        local row = listRows[rowIndex]
        local list = lists[rowIndex + listOffset]
        if list then
            row.id = list.id
            local selected = list.id == selectedID
            row.text:SetText(("%s  |cff85858d(%d)|r"):format(list.name, #list.items))
            if selected then
                row.text:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
                row.bg:SetColorTexture(0.48, 0.34, 0.12, 0.28)
            else
                row.text:SetTextColor(0.88, 0.87, 0.84)
                row.bg:SetColorTexture(1, 1, 1, 0.025)
            end
            row:Show()
        else
            row.id = nil
            row:Hide()
        end
    end

    frame.listCount:SetText(("%d list%s"):format(#lists, #lists == 1 and "" or "s"))
    frame.listScrollHint:SetText(#lists > LIST_ROWS and "Scroll to browse" or "")
    frame.renameButton:SetEnabled(selectedID ~= nil)
    frame.duplicateButton:SetEnabled(selectedID ~= nil)
    frame.deleteButton:SetEnabled(selectedID ~= nil)
    if ns.RefreshCustomListTargetOptions then
        ns.RefreshCustomListTargetOptions()
    end
end

local function RefreshItemRows()
    local list = selectedID and ns.CustomLists.GetList(selectedID)
    if not list then
        local class = currentClass or (ns.playerClass or select(2, UnitClass("player")) or "WARRIOR")
        local profile = ns.ClassProfiles.Get(class, currentFaction)
        frame.detailTitle:SetText("Create a custom list")
        frame.detailSub:SetText(("New list  •  %s  •  %s"):format(
            ClassLabel(class), currentFaction or "Faction unavailable"
        ))
        frame.profileSummary:SetText(profile and profile.summary or
            "No equipment compatibility profile is available.")
        frame.classPicker:Show()
        frame.factionLabel:Show()
        frame.factionPicker:Show()
        frame.itemEdit:Disable()
        frame.noteEdit:Disable()
        frame.addButton:Disable()
        frame.findButton:Disable()
        frame.addSlotPicker:Disable()
        for index = 1, ITEM_ROWS do
            itemRows[index]:Hide()
        end
        frame.itemCount:SetText("")
        return
    end

    frame.detailTitle:SetText(list.name)
    frame.detailSub:SetText(("%s  •  %s  •  %d item%s"):format(
        ClassLabel(list.class), list.faction or "Unknown faction", #list.items,
        #list.items == 1 and "" or "s"
    ))
    frame.addSlotPicker:Enable()
    RefreshAddControls()

    currentClass = list.class
    currentFaction = list.faction or currentFaction
    frame.classPicker:SetValue(currentClass, ClassLabel(currentClass))
    frame.classPicker:RefreshOptions()
    frame.factionPicker:SetValue(currentFaction, currentFaction or "Select faction")
    frame.factionPicker:RefreshOptions()

    local profile = ns.ClassProfiles.Get(list.class, list.faction)
    local profileText = profile and profile.summary or "Equipment compatibility is unknown."
    frame.profileSummary:SetText(profileText)

    local maxOffset = math.max(0, #list.items - ITEM_ROWS)
    itemOffset = math.max(0, math.min(itemOffset, maxOffset))
    for rowIndex = 1, ITEM_ROWS do
        local row = itemRows[rowIndex]
        local entryIndex = rowIndex + itemOffset
        local entry = list.items[entryIndex]
        if entry then
            local name, icon = ItemDisplay(entry.itemID, list)
            row.itemID = entry.itemID
            row.entryIndex = entryIndex
            row.nameButton.itemID = entry.itemID
            row.icon:SetTexture(icon)
            row.name:SetText(name)
            row.name:SetTextColor(0.90, 0.89, 0.86)
            row.slotLabel:SetText(SlotLabel(entry.slot or "unassigned"))
            row.noteEdit:SetText(entry.note or "")
            row.up:SetEnabled(entryIndex > 1)
            row.down:SetEnabled(entryIndex < #list.items)
            row:Show()

        else
            row.itemID = nil
            row:Hide()
        end
    end

    frame.itemCount:SetText(#list.items > ITEM_ROWS
        and (("%d-%d of %d  •  Scroll for more"):format(
            itemOffset + 1, math.min(#list.items, itemOffset + ITEM_ROWS), #list.items
        ))
        or ("%d item%s"):format(#list.items, #list.items == 1 and "" or "s"))
    frame.removeHint:SetText("ITEM")
end

local function RefreshPickers()
    local list = selectedID and ns.CustomLists.GetList(selectedID)
    local class = list and list.class or currentClass
    local faction = list and list.faction or currentFaction
    class = class or (ns.playerClass or select(2, UnitClass("player")) or "WARRIOR")
    faction = ns.ClassProfiles.NormalizeFaction(faction)
        or ns.ClassProfiles.GetCurrentFaction() or "Alliance"

    currentClass = class
    currentFaction = faction
    frame.classPicker:SetValue(class, ClassLabel(class))
    frame.classPicker:RefreshOptions()
    frame.factionLabel:Show()
    frame.factionPicker:Show()
    frame.factionPicker:SetValue(faction, faction)
    frame.factionPicker:RefreshOptions()

    if frame.addSlotPicker then
        frame.addSlotPicker:RefreshOptions()
        local selectedSlot = frame.addSlotPicker.value
        if selectedSlot and not ns.CustomLists.IsSlotAvailableForClass(selectedSlot, class, faction) then
            frame.addSlotPicker:SetValue(nil, "Choose slot")
            if searchFrame then searchFrame:Hide() end
        end
        RefreshAddControls()
    end
end

local function Refresh()
    if not frame or not frame:IsShown() then return end
    RefreshListRows()
    RefreshPickers()
    RefreshItemRows()
end

local function CreateListRow(parent, index)
    local row = CreateFrame("Button", nil, parent)
    row:SetSize(208, LIST_ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 7, -48 - ((index - 1) * LIST_ROW_H))
    row.bg = Fill(row, "BACKGROUND", 1, 1, 1, 0.025)
    row.bg:SetAllPoints()
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetColorTexture(1, 0.78, 0.22, 0.08)
    highlight:SetAllPoints(row.bg)
    row.text = Text(row, "", "GameFontHighlightSmall")
    row.text:SetPoint("LEFT", 8, 0)
    row.text:SetPoint("RIGHT", -5, 0)
    row:SetScript("OnClick", function(self)
        SelectList(self.id)
        SetStatus("")
    end)
    return row
end

local function CreateMoveButton(parent, direction, onClick)
    local template = direction == "up"
        and "UIPanelScrollUpButtonTemplate"
        or "UIPanelScrollDownButtonTemplate"
    local button = CreateFrame("Button", nil, parent, template)
    button:SetSize(24, 24)
    button:SetScript("OnClick", onClick)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(direction == "up" and "Move item up" or "Move item down")
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)
    return button
end

local function CreateItemRow(parent, index)
    local row = CreateFrame("Frame", nil, parent)
    row:SetSize(660, ITEM_ROW_H)
    row:SetPoint("TOPLEFT", parent, "TOPLEFT", 8, -222 - ((index - 1) * ITEM_ROW_H))
    row.bg = Fill(row, "BACKGROUND", 1, 1, 1, 0.025)
    row.bg:SetAllPoints()

    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(24, 24)
    row.icon:SetPoint("LEFT", 3, 0)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

    row.nameButton = CreateFrame("Button", nil, row)
    row.nameButton:SetPoint("LEFT", row.icon, "RIGHT", 7, 0)
    row.nameButton:SetSize(132, 24)
    row.name = Text(row.nameButton, "", "GameFontHighlightSmall")
    row.name:SetPoint("LEFT")
    row.name:SetPoint("RIGHT")
    row.nameButton:SetScript("OnEnter", function(self) ShowItemTooltip(self) end)
    row.nameButton:SetScript("OnLeave", HideItemTooltip)

    -- Slot is selected before adding. Existing rows show the saved assignment
    -- as text, not another dropdown that competes with the add-slot selector.
    row.slotLabel = Text(row, "", "GameFontHighlightSmall")
    row.slotLabel:SetPoint("LEFT", row.nameButton, "RIGHT", 5, 0)
    row.slotLabel:SetWidth(135)
    row.slotLabel:SetJustifyH("LEFT")
    row.slotLabel:SetTextColor(0.82, 0.68, 0.42)

    row.noteEdit = EditBox(row, 132, 22)
    row.noteEdit:SetPoint("LEFT", row.slotLabel, "RIGHT", 5, 0)
    row.noteEdit:SetScript("OnEnterPressed", function(self) SaveNote(row.itemID, self) end)

    row.save = Button(row, "Save", 54, function()
        if row.itemID then SaveNote(row.itemID, row.noteEdit) end
    end)
    row.save:SetPoint("LEFT", row.noteEdit, "RIGHT", 3, 0)

    row.up = CreateMoveButton(row, "up", function()
        if row.itemID then
            ns.CustomLists.MoveItem(selectedID, row.itemID, row.entryIndex - 1)
            itemOffset = math.max(0, row.entryIndex - 2)
            ns.RefreshCustomLists()
        end
    end)
    row.up:SetPoint("LEFT", row.save, "RIGHT", 3, 0)

    row.down = CreateMoveButton(row, "down", function()
        if row.itemID then
            ns.CustomLists.MoveItem(selectedID, row.itemID, row.entryIndex + 1)
            itemOffset = math.max(0, row.entryIndex - ITEM_ROWS + 1)
            ns.RefreshCustomLists()
        end
    end)
    row.down:SetPoint("LEFT", row.up, "RIGHT", 2, 0)

    row.remove = Button(row, "Remove", 68, function()
        if row.itemID then
            local ok, err = ns.CustomLists.RemoveItem(selectedID, row.itemID)
            if ok then
                SetStatus("Item removed.")
                ns.RefreshCustomLists()
            else
                SetStatus(err or "Could not remove item.", true)
            end
        end
    end)
    row.remove:SetPoint("LEFT", row.down, "RIGHT", 2, 0)

    row:EnableMouseWheel(true)
    row:SetScript("OnMouseWheel", function(_, delta)
        local list = selectedID and ns.CustomLists.GetList(selectedID)
        local count = list and #list.items or 0
        itemOffset = math.max(0, math.min(math.max(0, count - ITEM_ROWS), itemOffset - delta * 2))
        Refresh()
    end)
    return row
end

local function AddResolvedItem(itemID)
    if not selectedID then
        SetStatus("Create or select a list before adding items.", true)
        return
    end

    local slotKey = frame.addSlotPicker.value
    if not slotKey then
        SetStatus("Choose an equipment slot before searching for or adding an item.", true)
        return
    end
    if pendingAdds[itemID] then
        SetStatus("Item details are already loading for compatibility verification.")
        return
    end

    local listID = selectedID
    local note = frame.noteEdit:GetText()
    local function finishAdd(metadata, resolveError)
        pendingAdds[itemID] = nil
        if not metadata then
            SetStatus(("Could not verify item %d: %s. Try again when item data is available."):format(
                itemID, tostring(resolveError or "item details unavailable")
            ), true)
            return
        end
        if not frame or not frame:IsShown() or selectedID ~= listID
            or frame.addSlotPicker.value ~= slotKey then
            return
        end

        local targetList = ns.CustomLists.GetList(listID)
        if not targetList then
            SetStatus("The selected custom list no longer exists.", true)
            return
        end
        local compatible, compatibilityError = ns.CustomLists.ItemMatchesSlot(
            itemID, slotKey, targetList.class, targetList.faction
        )
        if compatible ~= true then
            if compatible == false then
                SetStatus(("%s is not compatible with %s. Choose a matching slot."):format(
                    metadata.name or ("Item " .. tostring(itemID)), SlotLabel(slotKey)
                ), true)
            else
                SetStatus(("Cannot verify %s for %s: %s."):format(
                    metadata.name or ("Item " .. tostring(itemID)), SlotLabel(slotKey),
                    tostring(compatibilityError or "item type is unavailable")
                ), true)
            end
            return
        end

        local entry, err = ns.CustomLists.AddItem(listID, itemID, note, slotKey)
        if not entry then
            SetStatus(err or "Could not add item.", true)
            return
        end
        frame.itemEdit:SetText("")
        frame.noteEdit:SetText("")
        itemOffset = math.max(0, #ns.CustomLists.GetList(listID).items - ITEM_ROWS)
        SetStatus("Added " .. (metadata.name or tostring(itemID)) .. " to " .. SlotLabel(slotKey) .. ".")
        if searchFrame then searchFrame:Hide() end
        Refresh()
    end

    local metadata = ns.CustomLists.ResolveItem(itemID, finishAdd)
    if not metadata then
        pendingAdds[itemID] = true
        SetStatus(("Loading item details to verify compatibility with %s..."):format(
            SlotLabel(slotKey)
        ))
    end
end

local function RefreshSearchPage()
    if not searchFrame then return end
    local pages = math.max(1, math.ceil(#searchResults / 8))
    local page = math.floor(searchOffset / 8) + 1
    local checking = 0
    for _, entry in ipairs(searchResults) do
        if entry.slotMatch == nil and not entry.slotError then checking = checking + 1 end
    end
    searchFrame.summary:SetText(("%d possible matches for \"%s\" in %s%s"):format(
        #searchResults, searchQuery, SlotLabel(searchSlotKey),
        checking > 0 and (" • checking " .. checking) or ""
    ))
    searchFrame.pageLabel:SetText(("Page %d of %d"):format(page, pages))
    searchFrame.previousButton:SetEnabled(searchOffset > 0)
    searchFrame.nextButton:SetEnabled(searchOffset + 8 < #searchResults)

    for index = 1, 8 do
        local row = searchRows[index]
        local entry = searchResults[searchOffset + index]
        if entry then
            row.itemID = entry.itemID
            local detail = entry.slotError and " |cffff7777(unverified)|r"
                or (entry.slotMatch == nil and " |cffbbbbbb(checking slot...)|r" or "")
            row.label:SetText(("%s  |cff85858d[%d]|r%s"):format(entry.name, entry.itemID, detail))
            row:SetEnabled(not entry.slotError)
            row:Show()
        else
            row.itemID = nil
            row:Hide()
        end
    end
end

local function ResolveSearchResultSlots(results, slotKey, class, faction)
    for _, entry in ipairs(results) do
        if entry.slotMatch == nil then
            ns.CustomLists.ResolveItem(entry.itemID, function(metadata, resolveError)
                if searchResults ~= results or searchSlotKey ~= slotKey then return end
                if metadata then
                    local compatible, compatibilityError = ns.CustomLists.ItemMatchesSlot(
                        entry.itemID, slotKey, class, faction
                    )
                    entry.slotMatch = compatible
                    if compatible == false then
                        for index, result in ipairs(searchResults) do
                            if result == entry then
                                table.remove(searchResults, index)
                                break
                            end
                        end
                        searchOffset = math.min(searchOffset, math.max(0, #searchResults - 8))
                    elseif compatible == nil then
                        entry.slotError = compatibilityError or "item compatibility unavailable"
                    end
                else
                    entry.slotError = resolveError or "item details unavailable"
                end
                RefreshSearchPage()
            end)
        end
    end
end

local function OpenSearchResults(results, query, slotKey, class, faction)
    if #results == 0 then
        SetStatus(("No items compatible with %s matched \"%s\"."):format(
            SlotLabel(slotKey), query
        ), true)
        return
    end

    if not searchFrame then
        searchFrame = CreateFrame("Frame", nil, frame, "BackdropTemplate")
        searchFrame:SetSize(500, 370)
        searchFrame:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
        searchFrame:SetFrameStrata("DIALOG")
        searchFrame:SetFrameLevel(frame:GetFrameLevel() + 40)
        searchFrame:SetClampedToScreen(true)
        searchFrame:SetBackdrop({
            bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        searchFrame:SetBackdropColor(1, 1, 1, 0.99)
        searchFrame:SetBackdropBorderColor(0.58, 0.43, 0.20, 0.95)

        local title = Text(searchFrame, "ITEM SEARCH RESULTS", "GameFontNormalLarge")
        title:SetPoint("TOPLEFT", 18, -16)
        title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
        searchFrame.summary = Text(searchFrame, "", "GameFontHighlightSmall")
        searchFrame.summary:SetPoint("TOPLEFT", 18, -42)
        searchFrame.summary:SetTextColor(0.70, 0.70, 0.72)

        local close = Button(searchFrame, "Close", 70, function() searchFrame:Hide() end)
        close:SetPoint("TOPRIGHT", -14, -12)

        for index = 1, 8 do
            local row = CreateFrame("Button", nil, searchFrame)
            row:SetSize(462, 29)
            row:SetPoint("TOPLEFT", searchFrame, "TOPLEFT", 18, -72 - ((index - 1) * 31))
            row.bg = Fill(row, "BACKGROUND", 1, 1, 1, 0.025)
            row.bg:SetAllPoints()
            local highlight = row:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetColorTexture(1, 0.78, 0.22, 0.10)
            highlight:SetAllPoints(row.bg)
            row.label = Text(row, "", "GameFontHighlightSmall")
            row.label:SetPoint("LEFT", 8, 0)
            row.label:SetPoint("RIGHT", -8, 0)
            row:SetScript("OnClick", function(self)
                if self.itemID then AddResolvedItem(self.itemID) end
            end)
            searchRows[index] = row
        end

        searchFrame.previousButton = Button(searchFrame, "Previous", 82, function()
            searchOffset = math.max(0, searchOffset - 8)
            RefreshSearchPage()
        end)
        searchFrame.previousButton:SetPoint("BOTTOMLEFT", 18, 12)
        searchFrame.pageLabel = Text(searchFrame, "", "GameFontHighlightSmall", "CENTER")
        searchFrame.pageLabel:SetPoint("BOTTOM", 0, 17)
        searchFrame.pageLabel:SetTextColor(0.70, 0.70, 0.72)
        searchFrame.nextButton = Button(searchFrame, "Next", 82, function()
            searchOffset = math.min(math.max(0, #searchResults - 8), searchOffset + 8)
            RefreshSearchPage()
        end)
        searchFrame.nextButton:SetPoint("BOTTOMRIGHT", -18, 12)
    end

    searchResults = results
    searchOffset = 0
    searchQuery = query
    searchSlotKey = slotKey
    RefreshSearchPage()
    searchFrame:Show()
    ResolveSearchResultSlots(results, slotKey, class, faction)
end

local function FindItems()
    local query = frame.itemEdit:GetText()
    local slotKey = frame.addSlotPicker.value
    if not slotKey then
        SetStatus("Choose an equipment slot before searching for items.", true)
        return
    end
    local list = selectedID and ns.CustomLists.GetList(selectedID)
    if not list then
        SetStatus("Create or select a list before searching for items.", true)
        return
    end
    local results, err = ns.CustomLists.SearchItems(
        query, 50, slotKey, list.class, list.faction
    )
    if err then
        SetStatus(err, true)
        return
    end
    if #results == 1 and results[1].exact and results[1].slotMatch == true then
        AddResolvedItem(results[1].itemID)
        return
    end
    OpenSearchResults(results, query, slotKey, list.class, list.faction)
end

local function AddItemFromInput()
    local slotKey = frame.addSlotPicker.value
    if not slotKey then
        SetStatus("Choose an equipment slot before searching for or adding an item.", true)
        return
    end
    local input = frame.itemEdit:GetText()
    local itemID = ns.CustomLists.ParseItemID(input)
    if itemID then
        AddResolvedItem(itemID)
    else
        FindItems()
    end
end

local function CreateTransferWindow()
    if transferFrame then return end
    transferFrame = CreateFrame("Frame", nil, UIParent, "BackdropTemplate")
    transferFrame:SetSize(720, 470)
    transferFrame:SetPoint("CENTER")
    transferFrame:SetFrameStrata("DIALOG")
    transferFrame:SetFrameLevel(frame:GetFrameLevel() + 50)
    transferFrame:SetClampedToScreen(true)
    transferFrame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    transferFrame:SetBackdropColor(1, 1, 1, 0.99)
    transferFrame:SetBackdropBorderColor(0.58, 0.43, 0.20, 0.95)

    local title = Text(transferFrame, "CUSTOM LIST IMPORT / EXPORT", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 20, -17)
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local instructions = Text(transferFrame,
        "Export creates a checksummed Base64 text block. Copy the complete string to share it outside the game. Import verifies the checksum before creating a new list.",
        "GameFontHighlightSmall")
    instructions:SetPoint("TOPLEFT", 20, -44)
    instructions:SetWidth(675)
    instructions:SetWordWrap(true)

    local scroll = CreateFrame("ScrollFrame", nil, transferFrame, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", transferFrame, "TOPLEFT", 18, -76)
    scroll:SetPoint("BOTTOMRIGHT", transferFrame, "BOTTOMRIGHT", -38, 58)
    local edit = CreateFrame("EditBox", nil, scroll)
    edit:SetMultiLine(true)
    edit:SetAutoFocus(false)
    edit:SetFontObject(ChatFontNormal)
    edit:SetTextInsets(7, 7, 7, 7)
    edit:SetWidth(650)
    edit:SetHeight(330)
    edit:SetMaxLetters(50000)
    edit:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    scroll:SetScrollChild(edit)
    transferFrame.edit = edit

    local importButton = Button(transferFrame, "Import List", 110, function()
        local imported, err = ns.CustomLists.ImportList(edit:GetText())
        if not imported then
            SetStatus(err or "Import failed.", true)
            return
        end
        transferFrame:Hide()
        listOffset = math.max(0, #ns.CustomLists.GetAll() - LIST_ROWS)
        SelectList(imported.id)
        SetStatus(("Imported \"%s\"."):format(imported.name))
    end)
    importButton:SetPoint("BOTTOMLEFT", transferFrame, "BOTTOMLEFT", 18, 17)
    local close = Button(transferFrame, "Close", 78, function() transferFrame:Hide() end)
    close:SetPoint("BOTTOMRIGHT", transferFrame, "BOTTOMRIGHT", -18, 17)
    transferFrame:Hide()
end

local function OpenTransfer(mode)
    if not selectedID and mode == "export" then
        SetStatus("Select a list before exporting.", true)
        return
    end
    CreateTransferWindow()
    if mode == "export" then
        local exported, err = ns.CustomLists.ExportList(selectedID)
        if not exported then
            SetStatus(err or "Could not export list.", true)
            return
        end
        transferFrame.edit:SetText(exported)
    else
        transferFrame.edit:SetText("")
    end
    transferFrame:Show()
    transferFrame.edit:SetFocus()
    if mode == "export" then
        transferFrame.edit:HighlightText()
    else
        transferFrame.edit:SetCursorPosition(0)
    end
end

local function Create()
    frame = CreateFrame("Frame", FRAME_NAME, UIParent, "BackdropTemplate")
    frame:SetSize(WIDTH, HEIGHT)
    frame:SetFrameStrata("HIGH")
    frame:SetToplevel(true)
    frame:SetClampedToScreen(true)
    frame:EnableMouse(true)
    frame:SetMovable(true)
    frame:SetBackdrop({
        bgFile = "Interface\\DialogFrame\\UI-DialogBox-Background-Dark",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = true, tileSize = 16, edgeSize = 14,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    frame:SetBackdropColor(1, 1, 1, 0.98)
    frame:SetBackdropBorderColor(0.58, 0.43, 0.20, 0.95)
    frame:SetPoint("CENTER")
    if UISpecialFrames then
        table.insert(UISpecialFrames, FRAME_NAME)
    end

    local header = CreateFrame("Frame", nil, frame)
    header:SetPoint("TOPLEFT", 4, -4)
    header:SetPoint("TOPRIGHT", -4, -4)
    header:SetHeight(56)
    header:EnableMouse(true)
    header:RegisterForDrag("LeftButton")
    header:SetScript("OnDragStart", function() frame:StartMoving() end)
    header:SetScript("OnDragStop", function() frame:StopMovingOrSizing() end)
    local headerShade = Fill(header, "BACKGROUND", 0.08, 0.055, 0.028, 0.75)
    headerShade:SetAllPoints(header)
    local title = Text(header, "Custom Item Lists", "GameFontNormalLarge")
    title:SetPoint("TOPLEFT", 18, -12)
    title:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local subtitle = Text(header, "User-managed collections with faction-aware equipment profiles.", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", 19, -34)
    subtitle:SetTextColor(0.62, 0.62, 0.64)

    local close = CreateFrame("Button", nil, header)
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -8, -5)
    close.text = Text(close, "x", "GameFontNormalLarge", "CENTER")
    close.text:SetPoint("CENTER", 0, 1)
    close.text:SetTextColor(0.78, 0.68, 0.50)
    local closeHighlight = close:CreateTexture(nil, "HIGHLIGHT")
    closeHighlight:SetColorTexture(0.70, 0.12, 0.08, 0.22)
    closeHighlight:SetAllPoints()
    close:SetScript("OnClick", function() frame:Hide() end)

    local left = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    left:SetPoint("TOPLEFT", frame, "TOPLEFT", 14, -68)
    left:SetSize(228, 622)
    left:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false, edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    left:SetBackdropColor(0.025, 0.018, 0.010, 0.92)
    left:SetBackdropBorderColor(0.38, 0.27, 0.12, 0.85)
    local listHeading = Text(left, "YOUR LISTS", "GameFontNormal")
    listHeading:SetPoint("TOPLEFT", 12, -14)
    listHeading:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    frame.listCount = Text(left, "", "GameFontHighlightSmall", "RIGHT")
    frame.listCount:SetPoint("TOPRIGHT", -12, -15)
    frame.listCount:SetTextColor(0.62, 0.62, 0.64)

    for index = 1, LIST_ROWS do
        listRows[index] = CreateListRow(left, index)
        listRows[index]:EnableMouseWheel(true)
        listRows[index]:SetScript("OnMouseWheel", function(_, delta)
            local count = #ns.CustomLists.GetAll()
            listOffset = math.max(0, math.min(math.max(0, count - LIST_ROWS), listOffset - delta * 2))
            Refresh()
        end)
    end
    left:EnableMouseWheel(true)
    left:SetScript("OnMouseWheel", function(_, delta)
        local count = #ns.CustomLists.GetAll()
        listOffset = math.max(0, math.min(math.max(0, count - LIST_ROWS), listOffset - delta * 2))
        Refresh()
    end)
    frame.listScrollHint = Text(left, "", "GameFontDisableSmall")
    frame.listScrollHint:SetPoint("TOPLEFT", 12, -418)

    local nameLabel = Text(left, "LIST NAME", "GameFontNormalSmall")
    nameLabel:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 14, 153)
    nameLabel:SetTextColor(0.72, 0.72, 0.74)
    frame.nameEdit = EditBox(left, 198, 24)
    frame.nameEdit:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 14, 125)
    frame.nameEdit:SetScript("OnEnterPressed", function(self)
        self:ClearFocus()
        if selectedID then
            local ok, err = ns.CustomLists.RenameList(selectedID, self:GetText())
            if ok then SetStatus("List renamed."); Refresh() else SetStatus(err, true) end
        end
    end)

    frame.createButton = Button(left, "New List", 96, function()
        local name = frame.nameEdit:GetText()
        local list, err = ns.CustomLists.CreateList(name, currentClass, ns.ClassProfiles.GetCurrentFaction() or currentFaction)
        if not list then
            SetStatus(err or "Could not create list.", true)
            return
        end
        SetStatus("List created.")
        listOffset = math.max(0, #ns.CustomLists.GetAll() - LIST_ROWS)
        SelectList(list.id)
    end)
    frame.createButton:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 14, 93)

    frame.renameButton = Button(left, "Rename", 96, function()
        if not selectedID then return end
        local ok, err = ns.CustomLists.RenameList(selectedID, frame.nameEdit:GetText())
        if ok then
            SetStatus("List renamed.")
            Refresh()
        else
            SetStatus(err or "Could not rename list.", true)
        end
    end)
    frame.renameButton:SetPoint("TOPLEFT", frame.createButton, "TOPRIGHT", 8, 0)

    frame.duplicateButton = Button(left, "Duplicate", 96, function()
        if not selectedID then return end
        local current = ns.CustomLists.GetList(selectedID)
        local newName = frame.nameEdit:GetText()
        if current and newName:lower() == current.name:lower() then
            newName = ""
        end
        local list, err = ns.CustomLists.DuplicateList(selectedID, newName)
        if not list then
            SetStatus(err or "Could not duplicate list.", true)
            return
        end
        SetStatus("List duplicated.")
        listOffset = math.max(0, #ns.CustomLists.GetAll() - LIST_ROWS)
        SelectList(list.id)
    end)
    frame.duplicateButton:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 14, 62)

    frame.deleteButton = Button(left, "Delete", 96, function()
        if not selectedID then return end
        if not deleteConfirm then
            deleteConfirm = true
            frame.deleteButton:SetText("Confirm?")
            SetStatus("Click Delete again to permanently remove this list.", true)
            return
        end
        local ok, err = ns.CustomLists.DeleteList(selectedID)
        if ok then
            selectedID = nil
            deleteConfirm = false
            SetStatus("List deleted.")
            SelectList(nil)
        else
            SetStatus(err or "Could not delete list.", true)
        end
    end)
    frame.deleteButton:SetPoint("TOPLEFT", frame.duplicateButton, "TOPRIGHT", 8, 0)

    frame.exportButton = Button(left, "Export", 96, function() OpenTransfer("export") end)
    frame.exportButton:SetPoint("BOTTOMLEFT", left, "BOTTOMLEFT", 14, 31)
    frame.importButton = Button(left, "Import", 96, function() OpenTransfer("import") end)
    frame.importButton:SetPoint("LEFT", frame.exportButton, "RIGHT", 8, 0)

    frame.status = Text(left, "", "GameFontHighlightSmall")
    frame.status:SetPoint("BOTTOMLEFT", 12, 12)
    frame.status:SetPoint("BOTTOMRIGHT", -12, 12)
    frame.status:SetWordWrap(true)

    local right = CreateFrame("Frame", nil, frame, "BackdropTemplate")
    right:SetPoint("TOPLEFT", frame, "TOPLEFT", 252, -68)
    right:SetSize(694, 622)
    right:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false, edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    right:SetBackdropColor(0.025, 0.018, 0.010, 0.92)
    right:SetBackdropBorderColor(0.38, 0.27, 0.12, 0.85)

    frame.detailTitle = Text(right, "Select or create a list", "GameFontNormalLarge")
    frame.detailTitle:SetPoint("TOPLEFT", 16, -14)
    frame.detailTitle:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    frame.detailSub = Text(right, "", "GameFontHighlightSmall")
    frame.detailSub:SetPoint("TOPLEFT", 17, -38)
    frame.detailSub:SetTextColor(0.68, 0.68, 0.70)

    local classLabel = Text(right, "BASE CLASS", "GameFontNormalSmall")
    classLabel:SetPoint("TOPLEFT", 16, -67)
    classLabel:SetTextColor(0.72, 0.72, 0.74)
    frame.classPicker = CreatePicker(right, 158, ClassOptions, function(class)
        currentClass = class
        if selectedID then
            local ok, err = ns.CustomLists.SetListProfile(selectedID, currentClass, currentFaction)
            if not ok then SetStatus(err, true) end
        end
        Refresh()
    end)
    frame.classPicker:SetPoint("TOPLEFT", 15, -86)

    frame.factionLabel = Text(right, "FACTION", "GameFontNormalSmall")
    frame.factionLabel:SetPoint("TOPLEFT", 190, -67)
    frame.factionLabel:SetTextColor(0.72, 0.72, 0.74)
    frame.factionPicker = CreatePicker(right, 158, FactionOptions, function(faction)
        currentFaction = faction
        if selectedID then
            local ok, err = ns.CustomLists.SetListProfile(selectedID, currentClass, currentFaction)
            if not ok then SetStatus(err, true) end
        end
        Refresh()
    end)
    frame.factionPicker:SetPoint("TOPLEFT", 189, -86)
    frame.profileSummary = Text(right, "", "GameFontDisableSmall")
    frame.profileSummary:SetPoint("TOPLEFT", 16, -118)
    frame.profileSummary:SetWidth(650)

    local slotLabel = Text(right, "1. EQUIPMENT SLOT", "GameFontNormalSmall")
    slotLabel:SetPoint("TOPLEFT", 16, -143)
    slotLabel:SetTextColor(GOLD[1], GOLD[2], GOLD[3])
    local itemLabel = Text(right, "2. ITEM ID, LINK OR NAME", "GameFontNormalSmall")
    itemLabel:SetPoint("TOPLEFT", 150, -143)
    itemLabel:SetTextColor(0.72, 0.72, 0.74)
    local noteLabel = Text(right, "NOTE (OPTIONAL)", "GameFontNormalSmall")
    noteLabel:SetPoint("TOPLEFT", 360, -143)
    noteLabel:SetTextColor(0.72, 0.72, 0.74)

    frame.addSlotPicker = CreatePicker(right, 122, SlotOptions, function(slotKey)
        if searchFrame then searchFrame:Hide() end
        RefreshAddControls()
        SetStatus("Item search is now limited to " .. SlotLabel(slotKey) .. " items.")
        frame.itemEdit:SetFocus()
    end)
    frame.addSlotPicker:SetPoint("TOPLEFT", 15, -160)
    frame.addSlotPicker:SetValue(nil, "Choose slot")
    frame.itemEdit = EditBox(right, 205, 24)
    frame.itemEdit:SetPoint("LEFT", frame.addSlotPicker, "RIGHT", 5, 0)
    frame.itemEdit:SetScript("OnEnterPressed", function() AddItemFromInput() end)
    frame.noteEdit = EditBox(right, 120, 24)
    frame.noteEdit:SetPoint("LEFT", frame.itemEdit, "RIGHT", 5, 0)
    frame.noteEdit:SetScript("OnEnterPressed", function()
        local click = frame.addButton and frame.addButton:GetScript("OnClick")
        if click then click(frame.addButton) end
    end)
    frame.addButton = Button(right, "Add", 58, AddItemFromInput)
    frame.addButton:SetPoint("LEFT", frame.noteEdit, "RIGHT", 5, 0)
    frame.findButton = Button(right, "Find", 48, FindItems)
    frame.findButton:SetPoint("LEFT", frame.addButton, "RIGHT", 4, 0)
    RefreshAddControls()

    local rule = Fill(right, "BORDER", 0.45, 0.32, 0.15, 0.8)
    rule:SetPoint("TOPLEFT", right, "TOPLEFT", 14, -190)
    rule:SetPoint("TOPRIGHT", right, "TOPRIGHT", -14, -190)
    rule:SetHeight(1)

    frame.itemCount = Text(right, "", "GameFontHighlightSmall", "RIGHT")
    frame.itemCount:SetPoint("TOPRIGHT", right, "TOPRIGHT", -15, -38)
    frame.itemCount:SetTextColor(0.60, 0.60, 0.63)
    frame.removeHint = Text(right, "ITEM", "GameFontNormalSmall")
    frame.removeHint:SetPoint("TOPLEFT", 16, -198)
    frame.removeHint:SetTextColor(0.72, 0.72, 0.74)
    local slotColumn = Text(right, "SLOT", "GameFontNormalSmall")
    slotColumn:SetPoint("TOPLEFT", 171, -198)
    slotColumn:SetTextColor(0.72, 0.72, 0.74)
    local noteColumn = Text(right, "NOTE", "GameFontNormalSmall")
    noteColumn:SetPoint("TOPLEFT", 311, -198)
    noteColumn:SetTextColor(0.72, 0.72, 0.74)

    for index = 1, ITEM_ROWS do
        itemRows[index] = CreateItemRow(right, index)
        itemRows[index]:ClearAllPoints()
        itemRows[index]:SetPoint("TOPLEFT", right, "TOPLEFT", 8, -222 - ((index - 1) * ITEM_ROW_H))
    end
    right:EnableMouseWheel(true)
    right:SetScript("OnMouseWheel", function(_, delta)
        local list = selectedID and ns.CustomLists.GetList(selectedID)
        local count = list and #list.items or 0
        itemOffset = math.max(0, math.min(math.max(0, count - ITEM_ROWS), itemOffset - delta * 2))
        Refresh()
    end)

    frame:SetScript("OnShow", Refresh)
    frame:SetScript("OnHide", function()
        frame.classPicker.menu:Hide()
        frame.factionPicker.menu:Hide()
        frame.addSlotPicker.menu:Hide()
        if searchFrame then searchFrame:Hide() end
        if transferFrame then transferFrame:Hide() end
        GameTooltip:Hide()
    end)
    frame:Hide()

    local _, playerClass = UnitClass("player")
    currentClass = playerClass or ns.playerClass or "WARRIOR"
    -- Preselect the active character faction; users can override it for alternate characters.
    currentFaction = ns.ClassProfiles.GetCurrentFaction() or "Alliance"
    RefreshListRows()
    RefreshPickers()
end

function ns.RefreshCustomLists()
    if frame and frame:IsShown() then
        Refresh()
    end
end

function ns.ToggleCustomLists(show)
    if not ns.db or not ns.CustomLists or not ns.ClassProfiles then
        return
    end
    if not frame then Create() end
    if frame:IsShown() and not show then
        frame:Hide()
    else
        frame:Show()
        Refresh()
    end
end


SLASH_FOREVERBETTERBISLISTSCUSTOM1 = "/biscustom"
SlashCmdList["FOREVERBETTERBISLISTSCUSTOM"] = function()
    if ns.ToggleCustomLists then
        ns.ToggleCustomLists(true)
    end
end
