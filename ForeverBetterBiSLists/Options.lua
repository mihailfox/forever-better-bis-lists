local ADDON, ns = ...
local COLORS = {
    { key = "ff3333", label = "Red", r = 1, g = 0.20, b = 0.20 },
    { key = "ff7f50", label = "Coral", r = 1, g = 0.50, b = 0.31 },
    { key = "ffcc33", label = "Gold", r = 1, g = 0.80, b = 0.20 },
    { key = "55dd88", label = "Green", r = 0.33, g = 0.87, b = 0.53 },
    { key = "66bbff", label = "Blue", r = 0.40, g = 0.73, b = 1 },
    { key = "ffffff", label = "White", r = 1, g = 1, b = 1 },
}

local SOUNDS = {
    { key = "RAID_WARNING", label = "Raid Warning" },
    { key = "READY_CHECK", label = "Ready Check" },
    { key = "ALARM_CLOCK_WARNING_3", label = "Alarm Clock" },
    { key = "AUCTION_WINDOW_OPEN", label = "Auction Window" },
    { key = "LOOT_WINDOW_OPEN", label = "Loot Window" },
    { key = "IG_MAINMENU_OPEN", label = "Menu Open" },
    { key = "IG_MAINMENU_CLOSE", label = "Menu Close" },
    { key = "PVP_FLAG_CAPTURED_HORDE", label = "Flag Captured" },
}

local BLUE = { 0.78, 0.58, 0.24 } -- warm Blizzard-style gold accent
local PANEL_BG = { 0.035, 0.024, 0.014, 0.96 }
local PANEL_BORDER = { 0.42, 0.30, 0.14, 0.90 }
local MUTED_BORDER = { 0.34, 0.24, 0.12, 0.70 }

local function Label(parent, text, template)
    local fontString = parent:CreateFontString(nil, "ARTWORK", template or "GameFontHighlight")
    fontString:SetText(text)
    return fontString
end

local function Button(parent, text, width, onClick)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width or 110, 26)
    button:SetText(text)
    button:SetScript("OnClick", onClick)
    return button
end

local function Check(parent, text, value, onChanged)
    local checkbox = CreateFrame("CheckButton", nil, parent, "InterfaceOptionsCheckButtonTemplate")
    checkbox:SetSize(26, 26)
    checkbox.Text:SetFontObject("GameFontHighlight")
    checkbox.Text:SetText(text)
    checkbox:SetChecked(value and true or false)
    checkbox:SetScript("OnClick", function(self)
        onChanged(self:GetChecked() == true)
    end)
    return checkbox
end

local function ValueSlider(parent, labelText, minimum, maximum, step, currentValue, suffix, onChanged, x, top, width)
    local label = Label(parent, labelText, "GameFontNormal")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, -top)
    label:SetTextColor(0.82, 0.86, 0.92)

    local valueText = Label(parent, "", "GameFontHighlight")
    valueText:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -18, -top)
    valueText:SetJustifyH("RIGHT")
    valueText:SetTextColor(1, 0.82, 0.42)

    local slider = CreateFrame("Slider", nil, parent, "OptionsSliderTemplate")
    slider:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, -top - 25)
    slider:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -18, -top - 25)
    slider:SetHeight(16)
    slider:SetMinMaxValues(minimum, maximum)
    slider:SetValueStep(step)
    if slider.SetObeyStepOnDrag then
        slider:SetObeyStepOnDrag(true)
    end

    local function SnapValue(value)
        local snapped = minimum + math.floor(((value - minimum) / step) + 0.5) * step
        return math.max(minimum, math.min(maximum, snapped))
    end

    local function FormatValue(value)
        local formatted = string.format("%.0f", value)
        if suffix and suffix ~= "" then
            formatted = formatted .. " " .. suffix
        end
        return formatted
    end

    local initialValue = SnapValue(tonumber(currentValue) or minimum)
    slider:SetValue(initialValue)
    valueText:SetText(FormatValue(initialValue))
    if slider.Low then
        slider.Low:SetText(FormatValue(minimum))
    end
    if slider.High then
        slider.High:SetText(FormatValue(maximum))
    end

    slider:SetScript("OnValueChanged", function(_, value)
        local snapped = SnapValue(value)
        valueText:SetText(FormatValue(snapped))
        onChanged(snapped)
    end)

    return slider
end

local function CreateHeader(parent, titleText, subtitleText)
    local accent = parent:CreateTexture(nil, "ARTWORK")
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    accent:SetVertexColor(BLUE[1], BLUE[2], BLUE[3], 1)
    accent:SetSize(3, 38)
    accent:SetPoint("TOPLEFT", parent, "TOPLEFT", 17, -17)

    local icon = parent:CreateTexture(nil, "ARTWORK")
    icon:SetSize(30, 30)
    icon:SetTexture("Interface\\Icons\\INV_Sword_04")
    icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    icon:SetPoint("LEFT", accent, "RIGHT", 10, 0)

    local title = Label(parent, titleText, "GameFontNormalLarge")
    title:SetPoint("LEFT", icon, "RIGHT", 10, 0)
    title:SetTextColor(1, 0.82, 0.35)

    local subtitle = Label(parent, subtitleText or "", "GameFontHighlightSmall")
    subtitle:SetPoint("TOPLEFT", icon, "BOTTOMLEFT", 0, -6)
    subtitle:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -12, -36)
    subtitle:SetJustifyH("LEFT")
    subtitle:SetWordWrap(true)

    return 72
end

local function CreateCard(parent, titleText, descriptionText, topOffset, height)
    local card = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    card:SetPoint("TOPLEFT", parent, "TOPLEFT", 18, -topOffset)
    card:SetPoint("TOPRIGHT", parent, "TOPRIGHT", -18, -topOffset)
    card:SetHeight(height)
    card:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false,
        edgeSize = 12,
        insets = { left = 4, right = 4, top = 4, bottom = 4 },
    })
    card:SetBackdropColor(PANEL_BG[1], PANEL_BG[2], PANEL_BG[3], PANEL_BG[4])
    card:SetBackdropBorderColor(PANEL_BORDER[1], PANEL_BORDER[2], PANEL_BORDER[3], PANEL_BORDER[4])

    local accent = card:CreateTexture(nil, "ARTWORK")
    accent:SetTexture("Interface\\Buttons\\WHITE8X8")
    accent:SetVertexColor(BLUE[1], BLUE[2], BLUE[3], 0.9)
    accent:SetSize(2, 22)
    accent:SetPoint("TOPLEFT", card, "TOPLEFT", 13, -11)

    local heading = Label(card, titleText, "GameFontNormal")
    heading:SetPoint("LEFT", accent, "RIGHT", 8, 0)
    heading:SetTextColor(1, 0.82, 0.42)

    if descriptionText and descriptionText ~= "" then
        local description = Label(card, descriptionText, "GameFontHighlightSmall")
        description:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -36)
        description:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -36)
        description:SetJustifyH("LEFT")
        description:SetWordWrap(true)
    end

    local divider = card:CreateTexture(nil, "ARTWORK")
    divider:SetTexture("Interface\\Buttons\\WHITE8X8")
    divider:SetVertexColor(MUTED_BORDER[1], MUTED_BORDER[2], MUTED_BORDER[3], MUTED_BORDER[4])
    divider:SetHeight(1)
    divider:SetPoint("TOPLEFT", card, "TOPLEFT", 16, -51)
    divider:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -51)

    return card
end

local function SetCardHeight(card, height)
    card:SetHeight(height)
end

local function SetColorButtonState(button, selected)
    if not button.selectionEdges then
        local edges = {}
        for index = 1, 4 do
            local edge = button:CreateTexture(nil, "OVERLAY")
            edge:SetTexture("Interface\\Buttons\\WHITE8X8")
            edge:SetVertexColor(BLUE[1], BLUE[2], BLUE[3], 1)
            edges[index] = edge
        end

        edges[1]:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
        edges[1]:SetPoint("TOPRIGHT", button, "TOPRIGHT", 2, 2)
        edges[1]:SetHeight(2)

        edges[2]:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", -2, -2)
        edges[2]:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
        edges[2]:SetHeight(2)

        edges[3]:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 2)
        edges[3]:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT", -2, -2)
        edges[3]:SetWidth(2)

        edges[4]:SetPoint("TOPRIGHT", button, "TOPRIGHT", 2, 2)
        edges[4]:SetPoint("BOTTOMRIGHT", button, "BOTTOMRIGHT", 2, -2)
        edges[4]:SetWidth(2)

        button.selectionEdges = edges
    end

    for _, edge in ipairs(button.selectionEdges) do
        if selected then
            edge:Show()
        else
            edge:Hide()
        end
    end
end

local function CreateScrollPanel(panel)
    local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", panel, "TOPLEFT", 4, -6)
    scroll:SetPoint("BOTTOMRIGHT", panel, "BOTTOMRIGHT", -30, 6)
    scroll:EnableMouseWheel(true)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(640, 900)
    scroll:SetScrollChild(content)

    local function UpdateWidth(self, width)
        local available = width or self:GetWidth()
        if available and available > 200 then
            content:SetWidth(available - 8)
        end
    end

    scroll:HookScript("OnSizeChanged", UpdateWidth)
    UpdateWidth(scroll, scroll:GetWidth())

    scroll:SetScript("OnMouseWheel", function(self, delta)
        local current = self:GetVerticalScroll() or 0
        local maximum = self:GetVerticalScrollRange() or math.max(0, content:GetHeight() - self:GetHeight())
        local step = math.max(60, self:GetHeight() * 0.25)
        self:SetVerticalScroll(math.max(0, math.min(maximum, current - (delta * step))))
    end)

    panel.optionsScrollFrame = scroll
    panel.optionsContent = content
    return content
end

local function RefreshColorButtons(buttons)
    local selected = ns.db.tooltipColor or "ff3333"
    for _, entry in ipairs(buttons) do
        SetColorButtonState(entry.button, entry.key == selected)
    end
end

local function BuildColorCard(parent, top)
    local card = CreateCard(
        parent,
        "TOOLTIP APPEARANCE",
        "Choose the color used for BiS highlights in item tooltips. Red is the default.",
        top,
        148
    )

    local buttons = {}
    local x = 20
    for _, color in ipairs(COLORS) do
        local button = Button(card, color.label, 78, function()
            ns.db.tooltipColor = color.key
            RefreshColorButtons(buttons)
        end)
        button:SetPoint("TOPLEFT", card, "TOPLEFT", x, -67)
        button.Text:SetTextColor(color.r, color.g, color.b)
        buttons[#buttons + 1] = { key = color.key, button = button }
        x = x + 84
    end
    RefreshColorButtons(buttons)

    local tooltipAll = Check(
        card,
        "Show every listed item in tooltips",
        ns.db.tooltipAll,
        function(value)
            ns.db.tooltipAll = value
        end
    )
    tooltipAll:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -111)

    return card
end

local function BuildMinimapCard(parent, top)
    local card = CreateCard(
        parent,
        "MINIMAP",
        "Keep the shortcut visible for quick access to the BiS list and settings.",
        top,
        105
    )

    local checkbox = Check(card, "Show Minimap Button", not ns.db.minimap.hide, function(value)
        ns.db.minimap.hide = not value
        if ns.minimapButton then
            ns.minimapButton:SetShown(value)
        end
    end)
    checkbox:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -61)
    return card
end

local function BuildNotificationCard(parent, top)
    local a = ns.db.alerts
    local card = CreateCard(
        parent,
        "ITEM NOTIFICATIONS",
        "Choose when BiS and custom-list alerts are triggered and how they are presented.",
        top,
        282
    )

    local enabled = Check(card, "Enable Notifications", a.enabled, function(value)
        a.enabled = value
        ns.BuildAlertIndex()
    end)
    enabled:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -62)

    local drops = Check(card, "Group Loot Drops", a.drops, function(value)
        a.drops = value
    end)
    drops:SetPoint("TOPLEFT", card, "TOPLEFT", 278, -62)

    local quests = Check(card, "Quest Rewards", a.questRewards, function(value)
        a.questRewards = value
    end)
    quests:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -92)

    local visual = Check(card, "Visual Alert", a.visual, function(value)
        a.visual = value
    end)
    visual:SetPoint("TOPLEFT", card, "TOPLEFT", 278, -92)

    local audio = Check(card, "Audio Alert", a.audio, function(value)
        a.audio = value
    end)
    audio:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -122)

    local testVisual = Button(card, "Test Visual Alert", 145, function()
        -- A settings preview should work even when real visual notifications are disabled.
        ns.ShowItemAlert(0, "Example BiS Item", {
            "Warrior Arms - Head",
            "Mage Frost - Trinket",
        }, "drop", true)
    end)
    testVisual:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -159)

    local soundPanel = CreateFrame("Frame", nil, card, "BackdropTemplate")
    soundPanel:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -188)
    soundPanel:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -14, 8)
    soundPanel:SetBackdrop({
        bgFile = "Interface\\Buttons\\WHITE8X8",
        edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
        tile = false,
        edgeSize = 10,
        insets = { left = 3, right = 3, top = 3, bottom = 3 },
    })
    soundPanel:SetBackdropColor(0.012, 0.020, 0.032, 0.96)
    soundPanel:SetBackdropBorderColor(0.18, 0.29, 0.40, 0.80)

    local soundAccent = soundPanel:CreateTexture(nil, "ARTWORK")
    soundAccent:SetTexture("Interface\\Buttons\\WHITE8X8")
    soundAccent:SetVertexColor(BLUE[1], BLUE[2], BLUE[3], 0.9)
    soundAccent:SetSize(2, 18)
    soundAccent:SetPoint("TOPLEFT", soundPanel, "TOPLEFT", 10, -8)

    local soundLabel = Label(soundPanel, "ALERT SOUND", "GameFontNormalSmall")
    soundLabel:SetPoint("LEFT", soundAccent, "RIGHT", 7, 0)
    soundLabel:SetTextColor(1, 0.82, 0.42)

    local sound
    local function RefreshSound()
        for _, entry in ipairs(SOUNDS) do
            if entry.key == a.sound then
                sound:SetText(entry.label)
                return
            end
        end
        sound:SetText(SOUNDS[1].label)
    end

    sound = Button(soundPanel, "", 190, function()
        local index = 1
        for i, entry in ipairs(SOUNDS) do
            if entry.key == a.sound then
                index = i
                break
            end
        end
        index = index % #SOUNDS + 1
        a.sound = SOUNDS[index].key
        RefreshSound()
    end)
    sound:SetPoint("TOPLEFT", soundPanel, "TOPLEFT", 14, -30)
    RefreshSound()

    local testSound = Button(soundPanel, "Test Sound", 112, function()
        ns.PlayAlertSound(true)
    end)
    testSound:SetPoint("TOPLEFT", soundPanel, "TOPLEFT", 218, -30)

    return card
end

local function BuildAlertBehaviorCard(parent, top)
    local a = ns.db.alerts
    local card = CreateCard(
        parent,
        "ALERT WINDOW BEHAVIOR",
        "Set an auto-close delay and top offset. Combat opacity is the percentage of the alert that remains visible (35% means 65% transparent).",
        top,
        320
    )

    local autoClose = Check(card, "Automatically close alerts", a.autoClose, function(value)
        a.autoClose = value
        if ns.UpdateAlertFrameTimer then
            ns.UpdateAlertFrameTimer()
        end
    end)
    autoClose:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -62)

    ValueSlider(
        card, "Time before closing", 5, 30, 1,
        a.autoCloseSeconds or 15, " sec",
        function(value)
            a.autoCloseSeconds = value
            if ns.UpdateAlertFrameTimer then
                ns.UpdateAlertFrameTimer()
            end
        end,
        18, 102, 450
    )

    ValueSlider(
        card, "Combat opacity", 20, 80, 5,
        a.combatOpacity or 35, "%",
        function(value)
            a.combatOpacity = value
            if ns.UpdateAlertFrameAlpha then
                ns.UpdateAlertFrameAlpha()
            end
        end,
        18, 174, 450
    )

    ValueSlider(
        card, "Distance from top", 0, 200, 5,
        a.topOffset or 50, " px",
        function(value)
            a.topOffset = value
            if ns.UpdateAlertFramePosition then
                ns.UpdateAlertFramePosition()
            end
        end,
        18, 246, 450
    )

    return card
end

local function BuildTargetCard(parent, top)
    local a = ns.db.alerts
    local card = CreateCard(
        parent,
        "NOTIFICATION TARGETS",
        "Choose BiS class/spec targets. Custom list targets are configured independently below.",
        top,
        148
    )

    local tiles = {}
    local UpdateTargetLayout
    local modeOwn = Button(card, "My Class", 150, function()
        a.selectionMode = "own"
        UpdateTargetLayout()
        ns.BuildAlertIndex()
    end)
    modeOwn:SetPoint("TOPLEFT", card, "TOPLEFT", 18, -63)

    local modeCustom = Button(card, "Custom Targets", 150, function()
        a.selectionMode = "custom"
        UpdateTargetLayout()
        ns.BuildAlertIndex()
    end)
    modeCustom:SetPoint("LEFT", modeOwn, "RIGHT", 10, 0)

    local modeSummary = Label(card, "", "GameFontHighlightSmall")
    modeSummary:SetPoint("TOPLEFT", card, "TOPLEFT", 350, -66)
    modeSummary:SetPoint("TOPRIGHT", card, "TOPRIGHT", -16, -66)
    modeSummary:SetJustifyH("LEFT")
    modeSummary:SetWordWrap(true)

    local classSpecs = {}
    for _, class in ipairs(ns.CLASS_ORDER) do
        local specs = {}
        for _, spec in ipairs(ns.data.specs) do
            if spec.class == class then
                specs[#specs + 1] = spec
            end
        end
        classSpecs[#classSpecs + 1] = { class = class, specs = specs }
    end

    local function RefreshTargetChecks()
        for _, tile in ipairs(tiles) do
            local classSelected = a.classes[tile.class] == true
            tile.classCheckbox:SetChecked(classSelected)
            for _, specControl in ipairs(tile.specControls) do
                specControl.checkbox:SetChecked(classSelected or a.specs[specControl.key] == true)
            end
        end
    end

    local function CreateClassTile(classInfo, column, yOffset)
        local class = classInfo.class
        local specs = classInfo.specs
        local tileWidth = 180
        local tileHeight = 37 + (#specs * 22)
        local tile = CreateFrame("Frame", nil, card, "BackdropTemplate")
        tile:SetSize(tileWidth, tileHeight)
        tile:SetPoint(
            "TOPLEFT",
            card,
            "TOPLEFT",
            18 + column * 190,
            -(112 + yOffset)
        )
        tile:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false,
            edgeSize = 10,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        tile:SetBackdropColor(0.028, 0.019, 0.010, 0.98)
        tile:SetBackdropBorderColor(0.38, 0.27, 0.12, 0.88)

        local accent = tile:CreateTexture(nil, "ARTWORK")
        accent:SetTexture("Interface\\Buttons\\WHITE8X8")
        accent:SetVertexColor(BLUE[1], BLUE[2], BLUE[3], 0.9)
        accent:SetSize(2, 20)
        accent:SetPoint("TOPLEFT", tile, "TOPLEFT", 9, -7)

        local tileData = {
            class = class,
            frame = tile,
            specControls = {},
        }

        local classCheckbox = Check(tile, ns.CLASS_NAMES[class], a.classes[class], function(value)
            if value then
                a.classes[class] = true
                for _, spec in ipairs(specs) do
                    a.specs[spec.key] = nil
                end
            else
                a.classes[class] = nil
                for _, spec in ipairs(specs) do
                    a.specs[spec.key] = nil
                end
            end
            RefreshTargetChecks()
            ns.BuildAlertIndex()
        end)
        classCheckbox:SetPoint("TOPLEFT", tile, "TOPLEFT", 7, -4)
        classCheckbox.Text:SetFontObject("GameFontNormal")
        tileData.classCheckbox = classCheckbox

        for index, spec in ipairs(specs) do
            local specKey = spec.key
            local specName = spec.name
            local specCheckbox = Check(tile, specName, a.specs[specKey], function(value)
                if a.classes[class] then
                    a.classes[class] = nil
                    for _, sibling in ipairs(specs) do
                        a.specs[sibling.key] = true
                    end
                end
                a.specs[specKey] = value and true or nil
                RefreshTargetChecks()
                ns.BuildAlertIndex()
            end)
            specCheckbox:SetSize(22, 22)
            specCheckbox:SetPoint("TOPLEFT", tile, "TOPLEFT", 12, -30 - ((index - 1) * 22))
            specCheckbox.Text:SetFontObject("GameFontHighlightSmall")
            tileData.specControls[#tileData.specControls + 1] = {
                key = specKey,
                checkbox = specCheckbox,
            }
        end

        tiles[#tiles + 1] = tileData
        return tileHeight
    end

    local gridHeight = 0
    for row = 0, math.ceil(#classSpecs / 3) - 1 do
        local rowMaxHeight = 0
        local rowTiles = {}
        for column = 0, 2 do
            local classInfo = classSpecs[row * 3 + column + 1]
            if classInfo then
                local tileHeight = 37 + (#classInfo.specs * 22)
                rowMaxHeight = math.max(rowMaxHeight, tileHeight)
                rowTiles[#rowTiles + 1] = { info = classInfo, column = column }
            end
        end

        for _, entry in ipairs(rowTiles) do
            CreateClassTile(entry.info, entry.column, gridHeight)
        end
        gridHeight = gridHeight + rowMaxHeight + 10
    end
    gridHeight = math.max(0, gridHeight - 10)

    UpdateTargetLayout = function()
        local custom = a.selectionMode == "custom"
        for _, tile in ipairs(tiles) do
            tile.frame:SetShown(custom)
        end

        SetColorButtonState(modeOwn, not custom)
        SetColorButtonState(modeCustom, custom)
        modeSummary:SetText(
            custom
                and "Select full classes or individual specs below."
                or "All specs for your current class are monitored."
        )

        local height = custom and (112 + gridHeight + 18) or 148
        SetCardHeight(card, height)
        parent:SetHeight(top + height + 22)
        RefreshTargetChecks()
    end

    UpdateTargetLayout()
    return card
end

local function BuildCustomListTargetCard(parent, top)
    local card = CreateCard(
        parent,
        "CUSTOM LIST TARGETS",
        "When Notifications are enabled, selected lists trigger loot/reward alerts. Selected lists also add membership lines to item tooltips. BiS class/spec filters remain independent.",
        top,
        258
    )

    local scroll = CreateFrame("ScrollFrame", nil, card, "UIPanelScrollFrameTemplate")
    scroll:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -62)
    scroll:SetPoint("BOTTOMRIGHT", card, "BOTTOMRIGHT", -30, 40)
    scroll:EnableMouseWheel(true)

    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(540, 1)
    scroll:SetScrollChild(content)
    scroll:SetScript("OnSizeChanged", function(self)
        content:SetWidth(math.max(200, self:GetWidth() - 8))
    end)

    local empty = Label(
        content,
        "No custom lists exist yet. Create a list in the Custom List Manager to configure notification targets.",
        "GameFontHighlightSmall"
    )
    empty:SetPoint("TOPLEFT", content, "TOPLEFT", 8, -8)
    empty:SetPoint("TOPRIGHT", content, "TOPRIGHT", -8, -8)
    empty:SetJustifyH("LEFT")
    empty:SetWordWrap(true)

    local checkboxes = {}
    local function RefreshTargets()
        local lists = ns.CustomLists and ns.CustomLists.GetAll() or {}
        local rowCount = math.ceil(#lists / 2)
        content:SetHeight(#lists == 0 and 58 or math.max(30, rowCount * 30 + 4))
        empty:SetShown(#lists == 0)

        for index, list in ipairs(lists) do
            local checkbox = checkboxes[index]
            if not checkbox then
                checkbox = Check(content, "", false, function() end)
                checkbox.Text:SetFontObject("GameFontHighlightSmall")
                checkboxes[index] = checkbox
            end

            local listID = list.id
            local className = ns.CLASS_NAMES[list.class] or list.class
            if list.faction and list.faction ~= "" then
                className = className .. " / " .. list.faction
            end
            local label = ("%s  |cff85858d%s · %d items|r"):format(
                list.name, className, #list.items
            )
            checkbox.Text:SetText(label)
            checkbox.Text:SetWidth(245)
            checkbox:ClearAllPoints()
            checkbox:SetPoint(
                "TOPLEFT",
                content,
                "TOPLEFT",
                4 + ((index - 1) % 2) * 270,
                -2 - math.floor((index - 1) / 2) * 30
            )
            checkbox:SetChecked(ns.CustomLists.IsNotificationEnabled(listID))
            checkbox:SetScript("OnClick", function(self)
                local ok, err = ns.CustomLists.SetNotificationEnabled(listID, self:GetChecked() == true)
                if not ok then
                    print("|cffffd100BiS Lists|r custom-list target:", err or "update failed")
                    self:SetChecked(not self:GetChecked())
                end
            end)
            checkbox:Show()
        end

        for index = #lists + 1, #checkboxes do
            checkboxes[index]:Hide()
        end
    end

    ns.RefreshCustomListTargetOptions = RefreshTargets

    local open = Button(card, "Open Custom List Manager", 180, function()
        if ns.ToggleCustomLists then
            ns.ToggleCustomLists(true)
        end
    end)
    open:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 18, 8)

    RefreshTargets()
    return card
end

function ns.PlayAlertSound(force)
    local alerts = ns.db and ns.db.alerts
    if not alerts or (not alerts.audio and not force) then
        return
    end

    local soundKit = SOUNDKIT and SOUNDKIT[alerts.sound]
    if soundKit and PlaySound then
        PlaySound(soundKit, "Master")
    elseif PlaySound then
        PlaySound(8959, "Master")
    end
end

function ns.UpdateAlertFrameAlpha()
    local frame = ns.alertFrame
    if not frame then
        return
    end

    local alerts = ns.db and ns.db.alerts or {}
    local inCombat = UnitAffectingCombat and UnitAffectingCombat("player")
    local alpha = inCombat and ((alerts.combatOpacity or 35) / 100) or 1
    frame:SetAlpha(alpha)
end

function ns.UpdateAlertFramePosition()
    local frame = ns.alertFrame
    if not frame then
        return
    end

    local alerts = ns.db and ns.db.alerts or {}
    frame:ClearAllPoints()
    frame:SetPoint("TOP", UIParent, "TOP", 0, -(alerts.topOffset or 50))
end

function ns.UpdateAlertFrameTimer()
    local frame = ns.alertFrame
    if not frame then
        return
    end

    local alerts = ns.db and ns.db.alerts or {}
    if not alerts.autoClose then
        frame.autoCloseAt = nil
        frame.timerBar:Hide()
        return
    end

    if frame:IsShown() then
        local duration = alerts.autoCloseSeconds or 15
        frame.autoCloseAt = GetTime() + duration
        frame.timerBar:SetMinMaxValues(0, duration)
        frame.timerBar:SetValue(duration)
        frame.timerBar:Show()
        frame.countdownUpdate = 0
    end
end

function ns.ShowItemAlert(id, name, matches, sourceType, force, itemMetadata)
    local alerts = ns.db and ns.db.alerts
    if not alerts or (not alerts.visual and not force) then
        return
    end

    local item = ns.data and ns.data.items and ns.data.items[id]
    local itemQuality = (item and item.q) or (itemMetadata and itemMetadata.quality) or 1
    local qualityHex = ns.QUALITY and ns.QUALITY[itemQuality] or "ffffff"
    local qualityR = tonumber(qualityHex:sub(1, 2), 16) / 255
    local qualityG = tonumber(qualityHex:sub(3, 4), 16) / 255
    local qualityB = tonumber(qualityHex:sub(5, 6), 16) / 255
    local visibleMatches = {}
    matches = matches or {}

    for index = 1, math.min(#matches, 4) do
        visibleMatches[#visibleMatches + 1] = "|cffd9e2f2" .. matches[index] .. "|r"
    end
    if #matches > 4 then
        visibleMatches[#visibleMatches + 1] = "|cff8d9aadand " .. (#matches - 4) .. " more|r"
    end

    if not ns.alertFrame then
        local frame = CreateFrame("Frame", "ForeverBetterBiSListsAlertFrame", UIParent, "BackdropTemplate")
        frame:SetSize(520, 170)
        frame:SetFrameStrata("HIGH")
        frame:SetFrameLevel(100)
        frame:SetClampedToScreen(true)
        frame:SetPoint("TOP", UIParent, "TOP", 0, -(alerts.topOffset or 50))
        frame:SetBackdrop({
            bgFile = "Interface\\Buttons\\WHITE8X8",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = false,
            edgeSize = 14,
            insets = { left = 3, right = 3, top = 3, bottom = 3 },
        })
        frame:SetBackdropColor(0.028, 0.019, 0.010, 0.98)
        frame:SetBackdropBorderColor(0.48, 0.35, 0.16, 0.95)

        local topAccent = frame:CreateTexture(nil, "ARTWORK")
        topAccent:SetTexture("Interface\\Buttons\\WHITE8X8")
        topAccent:SetVertexColor(1, 0.78, 0.22, 1)
        topAccent:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, -3)
        topAccent:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -3, -3)
        topAccent:SetHeight(3)

        local header = frame:CreateTexture(nil, "BACKGROUND")
        header:SetTexture("Interface\\Buttons\\WHITE8X8")
        header:SetVertexColor(0.13, 0.085, 0.035, 0.95)
        header:SetPoint("TOPLEFT", frame, "TOPLEFT", 4, -4)
        header:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -4, -4)
        header:SetHeight(34)

        frame.title = Label(frame, "ITEM MATCH ALERT", "GameFontNormal")
        frame.title:SetPoint("LEFT", header, "LEFT", 16, 0)
        frame.title:SetTextColor(1, 0.82, 0.35)

        frame.source = Label(frame, "", "GameFontHighlightSmall")
        frame.source:SetPoint("RIGHT", frame, "RIGHT", -42, -20)

        local close = CreateFrame("Button", nil, frame)
        close:SetSize(24, 24)
        close:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -8, -8)
        close.text = Label(close, "x", "GameFontNormalLarge")
        close.text:SetPoint("CENTER", close, "CENTER", 0, 1)
        close.text:SetTextColor(0.72, 0.76, 0.82)
        local closeHighlight = close:CreateTexture(nil, "HIGHLIGHT")
        closeHighlight:SetTexture("Interface\\Buttons\\WHITE8X8")
        closeHighlight:SetVertexColor(0.75, 0.18, 0.18, 0.25)
        closeHighlight:SetAllPoints(close)
        close:SetScript("OnClick", function()
            frame:Hide()
        end)
        frame.close = close

        -- The countdown bar drains from full to empty as the alert approaches auto-close.
        frame.timerBar = CreateFrame("StatusBar", nil, frame)
        frame.timerBar:SetPoint("BOTTOMLEFT", frame, "BOTTOMLEFT", 4, 4)
        frame.timerBar:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -4, 4)
        frame.timerBar:SetHeight(3)
        frame.timerBar:SetStatusBarTexture("Interface\\Buttons\\WHITE8X8")
        frame.timerBar:SetStatusBarColor(1, 0.78, 0.22, 1)
        frame.timerBar:SetMinMaxValues(0, 15)
        frame.timerBar:SetValue(15)
        frame.timerBar.background = frame.timerBar:CreateTexture(nil, "BACKGROUND")
        frame.timerBar.background:SetAllPoints()
        frame.timerBar.background:SetColorTexture(0.12, 0.085, 0.035, 0.95)
        frame.timerBar:Hide()

        frame:RegisterEvent("PLAYER_REGEN_DISABLED")
        frame:RegisterEvent("PLAYER_REGEN_ENABLED")
        frame:SetScript("OnEvent", function()
            ns.UpdateAlertFrameAlpha()
        end)
        frame:SetScript("OnShow", function()
            ns.UpdateAlertFrameAlpha()
        end)
        frame:SetScript("OnHide", function(self)
            self.autoCloseAt = nil
            self.countdownUpdate = 0
        end)
        frame:SetScript("OnUpdate", function(self, elapsed)
            if not self.autoCloseAt then
                return
            end

            self.countdownUpdate = (self.countdownUpdate or 0) + elapsed
            if self.countdownUpdate < 0.03 then
                return
            end
            self.countdownUpdate = 0

            local remaining = self.autoCloseAt - GetTime()
            if remaining <= 0 then
                self.autoCloseAt = nil
                self:Hide()
                return
            end
            self.timerBar:SetValue(remaining)
        end)

        frame.iconBack = frame:CreateTexture(nil, "ARTWORK")
        frame.iconBack:SetTexture("Interface\\Buttons\\WHITE8X8")
        frame.iconBack:SetVertexColor(0.08, 0.055, 0.025, 1)
        frame.iconBack:SetSize(54, 54)
        frame.iconBack:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -47)

        frame.iconBorder = frame:CreateTexture(nil, "OVERLAY")
        frame.iconBorder:SetTexture("Interface\\Buttons\\WHITE8X8")
        frame.iconBorder:SetSize(50, 50)
        frame.iconBorder:SetPoint("CENTER", frame.iconBack, "CENTER")
        frame.iconBorder:SetColorTexture(0.42, 0.31, 0.16, 1)

        frame.icon = frame:CreateTexture(nil, "OVERLAY")
        frame.icon:SetSize(44, 44)
        frame.icon:SetPoint("CENTER", frame.iconBack, "CENTER")
        frame.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)

        frame.item = Label(frame, "", "GameFontNormalLarge")
        frame.item:SetPoint("TOPLEFT", frame.iconBack, "TOPRIGHT", 13, -2)
        frame.item:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -20, -50)
        frame.item:SetJustifyH("LEFT")

        frame.itemHint = Label(frame, "This item matches one or more selected BiS targets or custom lists.", "GameFontHighlightSmall")
        frame.itemHint:SetPoint("TOPLEFT", frame.item, "BOTTOMLEFT", 0, -5)
        frame.itemHint:SetPoint("TOPRIGHT", frame.item, "BOTTOMRIGHT", 0, -5)
        frame.itemHint:SetTextColor(0.62, 0.68, 0.76)

        local divider = frame:CreateTexture(nil, "ARTWORK")
        divider:SetTexture("Interface\\Buttons\\WHITE8X8")
        divider:SetVertexColor(0.30, 0.37, 0.46, 0.65)
        divider:SetHeight(1)
        divider:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -109)
        divider:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -109)

        frame.matchesTitle = Label(frame, "MATCHED TARGETS & CUSTOM LISTS", "GameFontNormalSmall")
        frame.matchesTitle:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -120)
        frame.matchesTitle:SetTextColor(0.88, 0.68, 0.32)

        frame.matches = Label(frame, "", "GameFontHighlightSmall")
        frame.matches:SetPoint("TOPLEFT", frame.matchesTitle, "BOTTOMLEFT", 0, -7)
        frame.matches:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -18, -136)
        frame.matches:SetJustifyH("LEFT")
        frame.matches:SetJustifyV("TOP")
        frame.matches:SetWordWrap(true)

        ns.alertFrame = frame
    end

    local frame = ns.alertFrame
    local sourceIsQuest = sourceType == "quest"
    local sourceText = sourceIsQuest and "QUEST REWARD" or "GROUP LOOT"
    local itemTexture = item and item.i and ("Interface\\Icons\\" .. item.i)
        or (itemMetadata and itemMetadata.icon)
        or "Interface\\Icons\\INV_Misc_QuestionMark"

    frame.source:SetText(sourceText)
    if sourceIsQuest then
        frame.source:SetTextColor(0.84, 0.72, 0.48)
    else
        frame.source:SetTextColor(1, 0.72, 0.24)
    end

    frame.icon:SetTexture(itemTexture)
    frame.iconBorder:SetColorTexture(qualityR, qualityG, qualityB, 1)
    frame.item:SetText(name or (item and item.n) or (itemMetadata and itemMetadata.name) or ("Item " .. tostring(id)))
    frame.item:SetTextColor(qualityR, qualityG, qualityB)
    frame.matches:SetText(table.concat(visibleMatches, "\n"))

    local matchCount = math.max(1, #visibleMatches)
    local height = 148 + matchCount * 17
    frame:SetHeight(height)
    frame.matches:SetHeight(matchCount * 17 + 4)

    ns.UpdateAlertFramePosition()
    frame:Show()
    ns.UpdateAlertFrameAlpha()
    ns.UpdateAlertFrameTimer()
end

local function Register(panel)
    local category = Settings.RegisterCanvasLayoutCategory(panel, panel.name)
    Settings.RegisterAddOnCategory(category)
    return category:GetID()
end

local function CreatePanel()
    local panel = CreateFrame("Frame")
    panel.name = "Forever Better BiS Lists"
    panel:SetHeight(1600)

    local content = CreateScrollPanel(panel)
    local y = 0

    y = y + CreateHeader(
        content,
        "Forever Better BiS Lists",
        "Configure BiS and custom-list tooltip highlights, item notifications and independent alert targets."
    )

    local card = BuildColorCard(content, y)
    y = y + card:GetHeight() + 14

    card = BuildMinimapCard(content, y)
    y = y + card:GetHeight() + 14

    card = BuildNotificationCard(content, y)
    y = y + card:GetHeight() + 14

    card = BuildAlertBehaviorCard(content, y)
    y = y + card:GetHeight() + 14

    card = BuildTargetCard(content, y)
    y = y + card:GetHeight() + 14

    card = BuildCustomListTargetCard(content, y)
    y = y + card:GetHeight() + 22

    content:SetHeight(y)
    return panel
end

function ns.InitOptions()
    local panel = CreatePanel()
    ns.optionsCategoryID = Register(panel)
end
