-- SavedVariables storage and item-resolution helpers for user-managed lists.
-- This module deliberately does not touch ns.data (the generated BiS guide data).

local ADDON, ns = ...
local M = {}

local SCHEMA_VERSION = 4
local MAX_NAME_LENGTH = 48
local MAX_NOTE_LENGTH = 180
local store
local pendingItemCallbacks = {}
local itemMetadataCache = {}
local itemEventFrame
local readItemMetadata

local function trim(value)
    if type(value) ~= "string" then return "" end
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function copy(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = copy(child) end
    return result
end

local function validClass(class)
    return ns.ClassProfiles and ns.ClassProfiles.IsSupportedClass(class) == true
end

local function refreshTargetIndexes()
    if type(ns.BuildAlertIndex) == "function" then ns.BuildAlertIndex() end
    if type(ns.RefreshCustomListBrowser) == "function" then ns.RefreshCustomListBrowser() end
end

local function utf8SequenceLength(lead)
    if not lead then return nil end
    if lead >= 0xC2 and lead <= 0xDF then return 2 end
    if lead >= 0xE0 and lead <= 0xEF then return 3 end
    if lead >= 0xF0 and lead <= 0xF4 then return 4 end
    return nil
end

local function truncateUTF8(value, maxBytes)
    if #value <= maxBytes then return value end

    local last = maxBytes
    local byte = value:byte(last)
    if byte and byte >= 0x80 and byte <= 0xBF then
        local cursor = last
        while cursor > 0 do
            byte = value:byte(cursor)
            if not byte or byte < 0x80 or byte > 0xBF then break end
            cursor = cursor - 1
        end
        local lead = cursor > 0 and value:byte(cursor) or nil
        local expectedLength = utf8SequenceLength(lead)
        if expectedLength and cursor + expectedLength - 1 > last then
            last = cursor - 1
        end
    elseif utf8SequenceLength(byte) then
        -- The byte limit ends on a leading byte with continuation bytes beyond it.
        last = last - 1
    end
    return value:sub(1, last)
end

local function normalizedName(name)
    return truncateUTF8(trim(name), MAX_NAME_LENGTH)
end

local function normalizedNote(note)
    return truncateUTF8(trim(note or ""), MAX_NOTE_LENGTH)
end

local function currentFaction()
    return ns.ClassProfiles and ns.ClassProfiles.GetCurrentFaction()
end

local function resolveFaction(faction)
    local value = trim(faction or "")
    if value == "" then value = currentFaction() or "" end

    local normalized = ns.ClassProfiles and ns.ClassProfiles.NormalizeFaction(value)
    if normalized then return normalized end
    return nil, "could not detect faction; select Alliance or Horde"
end

local function uniqueName(name, class, exceptID)
    local wanted = name:lower()
    for id, list in pairs(store.byID) do
        if id ~= exceptID and list.class == class and list.name:lower() == wanted then
            return false
        end
    end
    return true
end

local ACTIVE_SLOT_KEYS = {
    head = true, neck = true, shoulders = true, back = true, chest = true,
    wrists = true, hands = true, waist = true, legs = true, feet = true,
    rings = true, trinkets = true,
    main_hand = true, off_hand = true, two_hand = true,
    ranged = true, wand = true, libram = true, idol = true, totem = true,
}

local FALLBACK_SLOT_DEFINITIONS = {
    { key = "head", label = "Head", inv = { 1 } }, { key = "neck", label = "Neck", inv = { 2 } },
    { key = "shoulders", label = "Shoulders", inv = { 3 } }, { key = "back", label = "Back", inv = { 15 } },
    { key = "chest", label = "Chest", inv = { 5 } }, { key = "wrists", label = "Wrists", inv = { 9 } },
    { key = "hands", label = "Hands", inv = { 10 } }, { key = "waist", label = "Waist", inv = { 6 } },
    { key = "legs", label = "Legs", inv = { 7 } }, { key = "feet", label = "Feet", inv = { 8 } },
    { key = "rings", label = "Rings", inv = { 11, 12 } }, { key = "trinkets", label = "Trinkets", inv = { 13, 14 } },
    { key = "main_hand", label = "Main Hand", inv = { 16 } },
    { key = "two_hand", label = "Two-Hand", inv = { 16 } },
    { key = "off_hand", label = "Off Hand", inv = { 17 } },
    { key = "ranged", label = "Ranged", inv = { 18 } },
    { key = "wand", label = "Wand", inv = { 18 } },
    { key = "libram", label = "Libram", inv = { 18 } },
    { key = "idol", label = "Idol", inv = { 18 } },
    { key = "totem", label = "Totem", inv = { 18 } },
}
local function getSlotDefinitions()
    local definitions = ns.data and ns.data.slotDefinitions
    if type(definitions) ~= "table" or #definitions == 0 then definitions = FALLBACK_SLOT_DEFINITIONS end
    local result = {}
    for _, definition in ipairs(definitions) do
        if type(definition) == "table" and type(definition.key) == "string"
            and type(definition.label) == "string" and ACTIVE_SLOT_KEYS[definition.key] then
            result[#result + 1] = copy(definition)
        end
    end
    result[#result + 1] = { key = "unassigned", label = "Unassigned", inv = {} }
    return result
end

local function getSlotDefinition(key)
    for _, definition in ipairs(getSlotDefinitions()) do
        if definition.key == key then return definition end
    end
end

local function legacySlotAlias(key, class, itemID)
    if key == "main_hand_dagger" or key == "main_hand_no_dagger" then
        return "main_hand"
    elseif key == "shield" then
        return "off_hand"
    elseif key == "one_hand" then
        local metadata = itemID and readItemMetadata and readItemMetadata(itemID)
        if metadata and metadata.equipLoc == "INVTYPE_WEAPONOFFHAND" then
            return "off_hand"
        end
        return "main_hand"
    elseif key == "weapon" then
        -- Old generic Weapon assignments could include one- or two-handed items.
        -- Use cached item metadata when possible; otherwise preserve the item as
        -- Unassigned rather than silently placing it in the wrong equipment slot.
        local metadata = itemID and readItemMetadata and readItemMetadata(itemID)
        local equipLoc = metadata and tostring(metadata.equipLoc or ""):upper()
        if equipLoc == "INVTYPE_2HWEAPON" then return "two_hand" end
        if equipLoc == "INVTYPE_WEAPONOFFHAND" then return "off_hand" end
        if equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND" then
            return "main_hand"
        end
        return "unassigned"
    elseif key == "relic" then
        local profile = class and ns.ClassProfiles and ns.ClassProfiles.Get(class)
        return profile and profile.relic and profile.relic.key or "unassigned"
    end
    return key
end

local function normalizeSlot(slot, class, itemID)
    if type(slot) ~= "string" then return nil end
    local key = trim(slot):lower()
    key = legacySlotAlias(key, class, itemID)
    return getSlotDefinition(key) and key or nil
end

local function cleanItems(items, class)
    local result, seen = {}, {}
    if type(items) ~= "table" then return result end
    for _, entry in ipairs(items) do
        if type(entry) == "table" then
            local itemID = tonumber(entry.itemID or entry.id)
            if itemID and itemID > 0 and itemID == math.floor(itemID) and not seen[itemID] then
                seen[itemID] = true
                local note = normalizedNote(entry.note)
                result[#result + 1] = {
                    itemID = itemID,
                    slot = normalizeSlot(entry.slot, class, itemID) or "unassigned",
                    note = note ~= "" and note or nil,
                }
            end
        end
    end
    return result
end



local LEGACY_RACE_FACTIONS = {
    Human = "Alliance", Dwarf = "Alliance", ["Night Elf"] = "Alliance", Gnome = "Alliance",
    Orc = "Horde", Undead = "Horde", Tauren = "Horde", Troll = "Horde",
}

local function normalizeList(id, raw)
    if type(id) ~= "string" or id == "" or type(raw) ~= "table" then
        return nil
    end

    local class = raw.class
    if not validClass(class) then return nil end

    local name = normalizedName(raw.name)
    if name == "" then name = "Untitled List" end

    -- Schema v1 stored an optional race value. Convert known old values to their
    -- faction to preserve list intent; neutral Skyborne entries inherit the active
    -- character's faction. The old field is never retained.
    local faction = ns.ClassProfiles.NormalizeFaction(raw.faction)
        or LEGACY_RACE_FACTIONS[raw.race]
        or currentFaction() or "Alliance"

    return {
        id = id,
        name = name,
        class = class,
        faction = faction,
        items = cleanItems(raw.items, class),
    }
end

local function sortedKeys(source)
    local result = {}
    for key in pairs(source or {}) do
        if type(key) == "string" then result[#result + 1] = key end
    end
    table.sort(result)
    return result
end

local function makeID()
    while true do
        local id = string.format("custom-%06d", store.nextID)
        store.nextID = store.nextID + 1
        if not store.byID[id] then return id end
    end
end

function M.Initialize(db)
    if type(db) ~= "table" then
        return false, "database is required"
    end

    local raw = type(db.customLists) == "table" and db.customLists or {}
    local rawByID = type(raw.byID) == "table" and raw.byID or {}
    local rawOrder = type(raw.order) == "table" and raw.order or {}
    local cleanByID, cleanOrder, included = {}, {}, {}

    local function addCandidate(id)
        if included[id] then return end
        local normalized = normalizeList(id, rawByID[id])
        if normalized then
            included[id] = true
            cleanByID[id] = normalized
            cleanOrder[#cleanOrder + 1] = id
        end
    end

    for _, id in ipairs(rawOrder) do
        if type(id) == "string" then addCandidate(id) end
    end
    for _, id in ipairs(sortedKeys(rawByID)) do
        addCandidate(id)
    end

    local nextID = tonumber(raw.nextID) or 1
    if nextID < 1 then nextID = 1 end
    store = {
        schemaVersion = SCHEMA_VERSION,
        nextID = math.floor(nextID),
        order = cleanOrder,
        byID = cleanByID,
    }
    while store.byID[string.format("custom-%06d", store.nextID)] do
        store.nextID = store.nextID + 1
    end
    db.customLists = store

    db.alerts = type(db.alerts) == "table" and db.alerts or {}
    local selected = type(db.alerts.customListIDs) == "table"
        and db.alerts.customListIDs or {}
    local cleanSelected = {}
    for id, enabled in pairs(selected) do
        if enabled == true and store.byID[id] then
            cleanSelected[id] = true
        end
    end
    db.alerts.customListIDs = cleanSelected

    M.RegisterItemInfoEvent()
    return true
end

function M.ParseItemID(input)
    if type(input) == "number" then
        if input > 0 and input == math.floor(input) then return input end
        return nil, "item ID must be a positive integer"
    end

    if type(input) ~= "string" then
        return nil, "provide an item ID or item hyperlink"
    end

    local text = trim(input)
    local digits = text:match("^([0-9]+)$") or text:match("item:([0-9]+)")
    local itemID = tonumber(digits)
    if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) then
        return nil, "could not extract a valid item ID"
    end
    return itemID
end

function M.GetAll()
    local result = {}
    if not store then return result end
    for _, id in ipairs(store.order) do
        local list = store.byID[id]
        if list then result[#result + 1] = copy(list) end
    end
    return result
end

function M.GetList(id)
    local list = store and store.byID[id]
    return list and copy(list) or nil
end

function M.GetSlotDefinitions()
    return getSlotDefinitions()
end

local ALWAYS_AVAILABLE_SLOT_KEYS = {
    head = true, neck = true, shoulders = true, back = true, chest = true,
    wrists = true, hands = true, waist = true, legs = true, feet = true,
    rings = true, trinkets = true,
}

local ONE_HAND_WEAPON_KEYS = {
    "one_hand_axes", "one_hand_maces", "one_hand_swords", "daggers", "fist_weapons",
}
local NON_DAGGER_ONE_HAND_WEAPON_KEYS = {
    "one_hand_axes", "one_hand_maces", "one_hand_swords", "fist_weapons",
}
local TWO_HAND_WEAPON_KEYS = {
    "two_hand_axes", "two_hand_maces", "two_hand_swords", "polearms", "staves",
}
local RANGED_WEAPON_KEYS = { "bows", "crossbows", "guns", "thrown" }
local ALL_WEAPON_KEYS = {
    "bows", "crossbows", "daggers", "fist_weapons", "guns",
    "one_hand_axes", "one_hand_maces", "one_hand_swords",
    "polearms", "staves", "thrown",
    "two_hand_axes", "two_hand_maces", "two_hand_swords", "wands",
}

local function weaponGroupSupported(profile, weaponKeys)
    if not profile or type(profile.weapons) ~= "table" then return false end
    for _, weaponKey in ipairs(weaponKeys) do
        local entry = profile.weapons[weaponKey]
        local status = type(entry) == "table" and entry.status or entry
        if status and status ~= "unsupported" and status ~= "unknown" then
            return true
        end
    end
    return false
end

local function slotAvailableForProfile(slotKey, profile)
    if ALWAYS_AVAILABLE_SLOT_KEYS[slotKey] then return true end
    if not profile then return false end

    if slotKey == "weapon" then
        return weaponGroupSupported(profile, ALL_WEAPON_KEYS)
    elseif slotKey == "main_hand" or slotKey == "one_hand" then
        return weaponGroupSupported(profile, ONE_HAND_WEAPON_KEYS)
    elseif slotKey == "main_hand_no_dagger" then
        return weaponGroupSupported(profile, NON_DAGGER_ONE_HAND_WEAPON_KEYS)
    elseif slotKey == "main_hand_dagger" then
        return weaponGroupSupported(profile, { "daggers" })
    elseif slotKey == "two_hand" then
        return weaponGroupSupported(profile, TWO_HAND_WEAPON_KEYS)
    elseif slotKey == "off_hand" then
        local oneHandWeapon = weaponGroupSupported(profile, ONE_HAND_WEAPON_KEYS)
        local shield = profile.offhand and profile.offhand.shield
        local holdable = profile.offhand and profile.offhand.holdable
        local shieldStatus = type(shield) == "table" and shield.status or shield
        local holdableStatus = type(holdable) == "table" and holdable.status or holdable
        return oneHandWeapon
            or (shieldStatus and shieldStatus ~= "unsupported")
            or (holdableStatus and holdableStatus ~= "unsupported")
    elseif slotKey == "shield" then
        local shield = profile.offhand and profile.offhand.shield
        local status = type(shield) == "table" and shield.status or shield
        return status ~= nil and status ~= "unsupported" and status ~= "unknown"
    elseif slotKey == "ranged" then
        return weaponGroupSupported(profile, RANGED_WEAPON_KEYS)
    elseif slotKey == "wand" then
        return weaponGroupSupported(profile, { "wands" })
    elseif slotKey == "libram" or slotKey == "idol" or slotKey == "totem" then
        return profile.relic ~= nil and profile.relic.key == slotKey
            and profile.relic.status ~= "unsupported"
    end

    -- The generic Relic option is intentionally hidden. Classes with relics get
    -- their actual class-specific item type (Libram, Idol or Totem) instead.
    return false
end

function M.GetSlotOptions(class, faction)
    local result = {}
    local profile
    if class and ns.ClassProfiles then
        profile = ns.ClassProfiles.Get(class, faction)
    end

    for _, definition in ipairs(getSlotDefinitions()) do
        if definition.key ~= "unassigned" and slotAvailableForProfile(definition.key, profile) then
            result[#result + 1] = { value = definition.key, label = definition.label }
        end
    end
    return result
end

function M.IsSlotAvailableForClass(slotKey, class, faction)
    local profile = class and ns.ClassProfiles and ns.ClassProfiles.Get(class, faction)
    return slotAvailableForProfile(slotKey, profile)
end

function M.GetSlotLabel(slotKey)
    local definition = getSlotDefinition(slotKey)
    return definition and definition.label or "Unassigned"
end

-- Adapter for the main browser's existing class/spec/slot data contract.
function M.GetBrowseSpec(id)
    local list = store and store.byID[id]
    if not list then return nil end
    local spec = {
        key = "custom-" .. list.id, name = list.name, class = list.class,
        faction = list.faction, custom = true, customListID = list.id, slots = {},
    }
    for _, definition in ipairs(getSlotDefinitions()) do
        local slot = {
            key = definition.key, label = definition.label, inv = copy(definition.inv or {}),
            list = {}, class = list.class, faction = list.faction, custom = true,
        }
        for _, entry in ipairs(list.items) do
            if (entry.slot or "unassigned") == definition.key then
                slot.list[#slot.list + 1] = {
                    id = entry.itemID, pos = #slot.list + 1, rank = "Custom",
                    note = entry.note, src = "Custom list", spec = spec, slot = slot,
                }
            end
        end
        if #slot.list > 0 then spec.slots[#spec.slots + 1] = slot end
    end
    if #spec.slots == 0 then
        local empty = getSlotDefinition("unassigned")
        spec.slots[1] = {
            key = empty.key, label = empty.label, inv = {}, list = {},
            class = list.class, faction = list.faction, custom = true,
        }
    end
    return spec
end

function M.CreateList(name, class, faction)
    if not store then return nil, "custom lists are not initialized" end
    name = normalizedName(name)
    if name == "" then return nil, "list name cannot be empty" end
    if not validClass(class) then return nil, "select a supported class" end
    local normalizedFaction, factionError = resolveFaction(faction)
    if factionError then return nil, factionError end
    if not uniqueName(name, class) then
        return nil, "a list with that name already exists for this class"
    end

    local id = makeID()
    local list = { id = id, name = name, class = class, faction = normalizedFaction, items = {} }
    store.byID[id] = list
    store.order[#store.order + 1] = id
    refreshTargetIndexes()
    return copy(list)
end

function M.RenameList(id, name)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end

    name = normalizedName(name)
    if name == "" then return false, "list name cannot be empty" end
    if not uniqueName(name, list.class, id) then
        return false, "a list with that name already exists for this class"
    end

    list.name = name
    refreshTargetIndexes()
    return true
end

function M.SetListProfile(id, class, faction)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end
    if not validClass(class) then return false, "select a supported class" end
    local normalizedFaction, factionError = resolveFaction(faction or list.faction)
    if factionError then return false, factionError end
    if not uniqueName(list.name, class, id) then
        return false, "a list with that name already exists for this class"
    end

    list.class = class
    list.faction = normalizedFaction
    refreshTargetIndexes()
    return true
end

function M.DuplicateList(id, newName)
    local source = store and store.byID[id]
    if not source then return nil, "list not found" end

    local name = normalizedName(newName)
    if name == "" then name = normalizedName(source.name .. " Copy") end
    local duplicate, err = M.CreateList(name, source.class, source.faction)
    if not duplicate then return nil, err end
    local target = store.byID[duplicate.id]
    target.items = cleanItems(source.items, source.class)
    refreshTargetIndexes()
    return copy(target)
end

function M.DeleteList(id)
    if not store or not store.byID[id] then return false, "list not found" end
    store.byID[id] = nil
    for index = #store.order, 1, -1 do
        if store.order[index] == id then
            table.remove(store.order, index)
            break
        end
    end
    if ns.db and ns.db.alerts and ns.db.alerts.customListIDs then
        ns.db.alerts.customListIDs[id] = nil
    end
    refreshTargetIndexes()
    return true
end

function M.AddItem(id, input, note, slot)
    local list = store and store.byID[id]
    if not list then return nil, "list not found" end
    local itemID, err = M.ParseItemID(input)
    if not itemID then return nil, err end
    for _, entry in ipairs(list.items) do
        if entry.itemID == itemID then return nil, "item is already in this list" end
    end
    local slotKey = normalizeSlot(slot) or "unassigned"
    note = normalizedNote(note)
    local entry = { itemID = itemID, slot = slotKey, note = note ~= "" and note or nil }
    list.items[#list.items + 1] = entry
    refreshTargetIndexes()
    return copy(entry)
end

function M.SetItemSlot(id, input, slot)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end
    local itemID, err = M.ParseItemID(input)
    if not itemID then return false, err end
    local slotKey = normalizeSlot(slot)
    if not slotKey or slotKey == "unassigned" then return false, "select a valid equipment slot" end
    for _, entry in ipairs(list.items) do
        if entry.itemID == itemID then
            if entry.slot ~= slotKey then
                entry.slot = slotKey
                refreshTargetIndexes()
            end
            return true
        end
    end
    return false, "item not found in this list"
end

function M.RemoveItem(id, input)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end
    local itemID, err = M.ParseItemID(input)
    if not itemID then return false, err end

    for index, entry in ipairs(list.items) do
        if entry.itemID == itemID then
            table.remove(list.items, index)
            refreshTargetIndexes()
            return true
        end
    end
    return false, "item not found in this list"
end

function M.MoveItem(id, input, newIndex)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end
    local itemID, err = M.ParseItemID(input)
    if not itemID then return false, err end
    if type(newIndex) ~= "number" or newIndex ~= math.floor(newIndex) then
        return false, "target position must be an integer"
    end

    local oldIndex
    for index, entry in ipairs(list.items) do
        if entry.itemID == itemID then oldIndex = index; break end
    end
    if not oldIndex then return false, "item not found in this list" end

    newIndex = math.max(1, math.min(#list.items, newIndex))
    if oldIndex ~= newIndex then
        local entry = table.remove(list.items, oldIndex)
        table.insert(list.items, newIndex, entry)
        refreshTargetIndexes()
    end
    return true
end

function M.SetItemNote(id, input, note)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end
    local itemID, err = M.ParseItemID(input)
    if not itemID then return false, err end

    note = normalizedNote(note)
    for _, entry in ipairs(list.items) do
        if entry.itemID == itemID then
            entry.note = note ~= "" and note or nil
            refreshTargetIndexes()
            return true
        end
    end
    return false, "item not found in this list"
end

function M.SetNotificationEnabled(id, enabled)
    local list = store and store.byID[id]
    if not list then return false, "list not found" end
    local alerts = ns.db and ns.db.alerts
    if not alerts then return false, "alerts database is not initialized" end

    alerts.customListIDs = type(alerts.customListIDs) == "table"
        and alerts.customListIDs or {}
    alerts.customListIDs[id] = enabled == true and true or nil
    refreshTargetIndexes()
    return true
end

function M.IsNotificationEnabled(id)
    local selected = ns.db and ns.db.alerts and ns.db.alerts.customListIDs
    return selected and selected[id] == true or false
end

function M.GetSelectedIDs()
    local result = {}
    if not store then return result end
    local selected = ns.db and ns.db.alerts and ns.db.alerts.customListIDs or {}
    for _, id in ipairs(store.order) do
        if selected[id] == true and store.byID[id] then
            result[#result + 1] = id
        end
    end
    return result
end

-- Build a stable item-to-list index for the selected notification targets.
-- The returned records are copies, so consumers cannot mutate SavedVariables.
function M.BuildSelectedItemIndex()
    local result = {}
    if not store then return result end

    local selected = ns.db and ns.db.alerts and ns.db.alerts.customListIDs or {}
    for _, id in ipairs(store.order) do
        local list = store.byID[id]
        if list and selected[id] == true then
            for _, entry in ipairs(list.items) do
                local memberships = result[entry.itemID]
                if not memberships then
                    memberships = {}
                    result[entry.itemID] = memberships
                end
                memberships[#memberships + 1] = {
                    id = list.id,
                    name = list.name,
                    class = list.class,
                    faction = list.faction,
                    slot = entry.slot or "unassigned",
                    note = entry.note,
                }
            end
        end
    end
    return result
end

function M.GetListsContainingItem(input, selectedOnly)
    local itemID = M.ParseItemID(input)
    if not itemID or not store then return {} end

    local result = {}
    local selected = ns.db and ns.db.alerts and ns.db.alerts.customListIDs or {}
    for _, id in ipairs(store.order) do
        local list = store.byID[id]
        if list and (not selectedOnly or selected[id] == true) then
            for _, entry in ipairs(list.items) do
                if entry.itemID == itemID then
                    result[#result + 1] = copy(list)
                    break
                end
            end
        end
    end
    return result
end

readItemMetadata = function(itemID)
    if itemMetadataCache[itemID] then return itemMetadataCache[itemID] end

    if C_Item and type(C_Item.GetItemInfo) == "function" then
        -- C_Item.GetItemInfo returns the legacy multi-value tuple on WoW Forever.
        -- Some newer clients expose an ItemInfo table instead, so support both.
        local ok, first, second, third, fourth, fifth, sixth, seventh, eighth,
            ninth, tenth, eleventh, twelfth, thirteenth = pcall(C_Item.GetItemInfo, itemID)
        if ok then
            local metadata
            if type(first) == "table" then
                local info = first
                local name = info.name or info.itemName
                if type(name) == "string" and name ~= "" then
                    metadata = {
                        itemID = itemID,
                        name = name,
                        link = info.hyperlink or info.itemLink or info.link,
                        quality = info.quality or info.itemQuality,
                        itemLevel = info.itemLevel,
                        requiredLevel = info.requiredLevel or info.itemMinLevel,
                        itemType = info.itemType,
                        itemSubType = info.itemSubType,
                        equipLoc = info.itemEquipLoc or info.inventoryType or info.equipLoc,
                        icon = info.iconFileID or info.itemTexture or info.icon,
                        classID = info.classID,
                        subClassID = info.subclassID or info.subClassID,
                    }
                end
            elseif type(first) == "string" and first ~= "" then
                metadata = {
                    itemID = itemID,
                    name = first,
                    link = second,
                    quality = third,
                    itemLevel = fourth,
                    requiredLevel = fifth,
                    itemType = sixth,
                    itemSubType = seventh,
                    equipLoc = ninth,
                    icon = tenth,
                    classID = twelfth,
                    subClassID = thirteenth,
                }
            end
            if metadata then
                itemMetadataCache[itemID] = metadata
                return metadata
            end
        end
    end

    -- Legacy global fallback for clients that do not expose C_Item.GetItemInfo.
    if type(GetItemInfo) == "function" then
        local values = { GetItemInfo(itemID) }
        if type(values[1]) == "string" and values[1] ~= "" then
            local metadata = {
                itemID = itemID,
                name = values[1],
                link = values[2],
                quality = values[3],
                itemLevel = values[4],
                requiredLevel = values[5],
                itemType = values[6],
                itemSubType = values[7],
                equipLoc = values[9],
                icon = values[10],
                classID = values[12],
                subClassID = values[13],
            }
            itemMetadataCache[itemID] = metadata
            return metadata
        end
    end
    return nil
end
local function requestItemLoad(itemID)
    if C_Item and type(C_Item.RequestLoadItemDataByID) == "function" then
        pcall(C_Item.RequestLoadItemDataByID, itemID)
    elseif type(GetItemInfo) == "function" then
        pcall(GetItemInfo, itemID)
    end
end

function M.ResolveItem(input, callback)
    local itemID, err = M.ParseItemID(input)
    if not itemID then return nil, err end

    local metadata = readItemMetadata(itemID)
    if metadata then
        if type(callback) == "function" then pcall(callback, copy(metadata), nil) end
        return copy(metadata), "ready"
    end

    if type(callback) == "function" then
        pendingItemCallbacks[itemID] = pendingItemCallbacks[itemID] or {}
        pendingItemCallbacks[itemID][#pendingItemCallbacks[itemID] + 1] = callback
    end
    requestItemLoad(itemID)
    return nil, "pending"
end

function M.OnItemInfoReceived(itemID, success)
    -- C_Item.RequestLoadItemDataByID completes through ITEM_DATA_LOAD_RESULT.
    -- Keep GET_ITEM_INFO_RECEIVED for callers using the legacy GetItemInfo API.
    itemID = tonumber(itemID)
    if not itemID then return end

    local metadata = readItemMetadata(itemID)
    local callbacks = pendingItemCallbacks[itemID]
    pendingItemCallbacks[itemID] = nil
    if callbacks then
        local callbackError
        if not metadata then
            callbackError = success and "metadata unavailable" or "item not found"
        end
        for _, callback in ipairs(callbacks) do
            pcall(callback, copy(metadata), callbackError)
        end
    end
end

function M.RegisterItemInfoEvent()
    if itemEventFrame or type(CreateFrame) ~= "function" then return end
    local ok, frame = pcall(CreateFrame, "Frame")
    if not ok or not frame then return end

    -- RequestLoadItemDataByID fires ITEM_DATA_LOAD_RESULT, not
    -- GET_ITEM_INFO_RECEIVED. Register both to support both loading paths.
    local events = { "ITEM_DATA_LOAD_RESULT", "GET_ITEM_INFO_RECEIVED" }
    local registeredCount = 0
    for _, eventName in ipairs(events) do
        local registered = pcall(frame.RegisterEvent, frame, eventName)
        if registered then registeredCount = registeredCount + 1 end
    end
    if registeredCount == 0 then return end

    frame:SetScript("OnEvent", function(_, _, itemID, success)
        M.OnItemInfoReceived(itemID, success)
    end)
    itemEventFrame = frame
end

-- Portable, non-executable list format.
-- New exports use Base64 plus an Adler-32 checksum over the decoded UTF-8 payload.
-- FBISL:1 remains importable for backward compatibility, but has no checksum.
local EXPORT_MAGIC = "FBISL:3"
local PREVIOUS_EXPORT_MAGIC = "FBISL:2"
local LEGACY_EXPORT_MAGIC = "FBISL:1"
local MAX_EXPORT_BYTES, MAX_ENCODED_EXPORT_BYTES, MAX_IMPORT_ITEMS = 32768, 50000, 500
local BASE64_ALPHABET = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/"
local BASE64_VALUES = {}
for i = 1, #BASE64_ALPHABET do BASE64_VALUES[BASE64_ALPHABET:sub(i, i)] = i - 1 end

local function isValidUTF8(value)
    if type(value) ~= "string" then return false end
    local i = 1
    while i <= #value do
        local a, b = value:byte(i), value:byte(i + 1)
        local c, d = value:byte(i + 2), value:byte(i + 3)
        if a <= 0x7F then i = i + 1
        elseif a >= 0xC2 and a <= 0xDF then
            if not b or b < 0x80 or b > 0xBF then return false end
            i = i + 2
        elseif a == 0xE0 then
            if not b or b < 0xA0 or b > 0xBF or not c or c < 0x80 or c > 0xBF then return false end
            i = i + 3
        elseif (a >= 0xE1 and a <= 0xEC) or (a >= 0xEE and a <= 0xEF) then
            if not b or b < 0x80 or b > 0xBF or not c or c < 0x80 or c > 0xBF then return false end
            i = i + 3
        elseif a == 0xED then
            if not b or b < 0x80 or b > 0x9F or not c or c < 0x80 or c > 0xBF then return false end
            i = i + 3
        elseif a == 0xF0 then
            if not b or b < 0x90 or b > 0xBF or not c or c < 0x80 or c > 0xBF or not d or d < 0x80 or d > 0xBF then return false end
            i = i + 4
        elseif a >= 0xF1 and a <= 0xF3 then
            if not b or b < 0x80 or b > 0xBF or not c or c < 0x80 or c > 0xBF or not d or d < 0x80 or d > 0xBF then return false end
            i = i + 4
        elseif a == 0xF4 then
            if not b or b < 0x80 or b > 0x8F or not c or c < 0x80 or c > 0xBF or not d or d < 0x80 or d > 0xBF then return false end
            i = i + 4
        else return false end
    end
    return true
end

local function encodeField(value)
    local text = tostring(value or "")
    text = text:gsub("([%%|:])", function(ch) return string.format("%%%02X", string.byte(ch)) end)
    return (text:gsub("(%c)", function(ch) return string.format("%%%02X", string.byte(ch)) end))
end

local function decodeField(value)
    if type(value) ~= "string" then return nil end
    local invalid = value:gsub("%%[%x][%x]", "")
    if invalid:find("%", 1, true) then return nil end
    local decoded = value:gsub("%%(%x%x)", function(hex) return string.char(tonumber(hex, 16)) end)
    return isValidUTF8(decoded) and decoded or nil
end

local function base64Encode(value)
    local out = {}
    for i = 1, #value, 3 do
        local a, b, c = value:byte(i), value:byte(i + 1), value:byte(i + 2)
        local x = math.floor(a / 4)
        local y = (a % 4) * 16 + math.floor((b or 0) / 16)
        local z = b and ((b % 16) * 4 + math.floor((c or 0) / 64)) or nil
        local w = c and (c % 64) or nil
        out[#out + 1] = BASE64_ALPHABET:sub(x + 1, x + 1)
        out[#out + 1] = BASE64_ALPHABET:sub(y + 1, y + 1)
        out[#out + 1] = z and BASE64_ALPHABET:sub(z + 1, z + 1) or "="
        out[#out + 1] = w and BASE64_ALPHABET:sub(w + 1, w + 1) or "="
    end
    return table.concat(out)
end

local function base64Decode(value)
    if type(value) ~= "string" or #value == 0 or #value % 4 ~= 0 then return nil, "invalid Base64 length" end
    local out = {}
    for i = 1, #value, 4 do
        local x, y = value:sub(i, i), value:sub(i + 1, i + 1)
        local z, w = value:sub(i + 2, i + 2), value:sub(i + 3, i + 3)
        local a, b = BASE64_VALUES[x], BASE64_VALUES[y]
        local c = z == "=" and nil or BASE64_VALUES[z]
        local d = w == "=" and nil or BASE64_VALUES[w]
        local last = i + 3 == #value
        if a == nil or b == nil or (z ~= "=" and c == nil) or (w ~= "=" and d == nil) then return nil, "export contains invalid Base64 characters" end
        if z == "=" and w ~= "=" then return nil, "export contains invalid Base64 padding" end
        if (z == "=" or w == "=") and not last then return nil, "Base64 padding is only valid at the end of the export" end
        if z == "=" and b % 16 ~= 0 then return nil, "export contains non-canonical Base64 padding" end
        if w == "=" and z ~= "=" and c % 4 ~= 0 then return nil, "export contains non-canonical Base64 padding" end
        out[#out + 1] = string.char(a * 4 + math.floor(b / 16))
        if z ~= "=" then out[#out + 1] = string.char((b % 16) * 16 + math.floor(c / 4)) end
        if w ~= "=" then out[#out + 1] = string.char((c % 4) * 64 + d) end
    end
    return table.concat(out)
end

local function adler32(value)
    local a, b = 1, 0
    for i = 1, #value do a = (a + value:byte(i)) % 65521; b = (b + a) % 65521 end
    return string.format("%04x%04x", b, a)
end

local function parsePayload(payload, legacyMagic, hasSlot)
    local parts = {}
    for part in payload:gmatch("[^|]+") do parts[#parts + 1] = part end
    local first = 1
    if legacyMagic then
        if parts[1] ~= LEGACY_EXPORT_MAGIC then return nil, "unsupported custom-list format or version" end
        first = 2
    end
    local parsed, seen = { items = {} }, {}
    for i = first, #parts do
        local field = parts[i]
        local key, value = field:match("^([NCF]):(.*)$")
        if key == "N" then
            if parsed.name ~= nil then return nil, "duplicate list name field" end
            parsed.name = decodeField(value)
            if parsed.name == nil then return nil, "invalid encoded list name or UTF-8 text" end
        elseif key == "C" then
            if parsed.class ~= nil then return nil, "duplicate class field" end
            parsed.class = value
        elseif key == "F" then
            if parsed.faction ~= nil then return nil, "duplicate faction field" end
            parsed.faction = value
        else
            local itemID, slotKey, encodedNote
            if hasSlot then
                itemID, slotKey, encodedNote = field:match("^I:(%d+):([a-z0-9_]+):(.*)$")
                if not slotKey or not normalizeSlot(slotKey) then return nil, "invalid equipment slot in export" end
            else
                itemID, encodedNote = field:match("^I:(%d+):(.*)$")
                slotKey = "unassigned"
            end
            itemID = tonumber(itemID)
            if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) then return nil, "invalid item entry in export string" end
            if seen[itemID] then return nil, "export contains duplicate item IDs" end
            if #parsed.items >= MAX_IMPORT_ITEMS then return nil, "export contains more than 500 items" end
            local note = decodeField(encodedNote)
            if note == nil then return nil, "invalid encoded item note or UTF-8 text" end
            if #note > MAX_NOTE_LENGTH then return nil, "an item note exceeds the 180-byte limit" end
            seen[itemID] = true
            parsed.items[#parsed.items + 1] = { itemID = itemID, slot = slotKey, note = note ~= "" and note or nil }
        end
    end
    if parsed.name == nil then return nil, "export has no list name" end
    parsed.name = normalizedName(parsed.name)
    parsed.faction = ns.ClassProfiles.NormalizeFaction(parsed.faction)
    if parsed.name == "" then return nil, "export has no list name" end
    if not validClass(parsed.class) then return nil, "export has an unsupported class" end
    if not parsed.faction then return nil, "export has an invalid faction" end
    return parsed
end

function M.ExportList(id)
    local list = store and store.byID[id]
    if not list then return nil, "list not found" end
    if #list.items > MAX_IMPORT_ITEMS then return nil, "list contains more than 500 items and cannot be exported" end
    local parts = { "N:" .. encodeField(list.name), "C:" .. list.class, "F:" .. list.faction }
    for _, entry in ipairs(list.items) do
        parts[#parts + 1] = ("I:%d:%s:%s"):format(entry.itemID, entry.slot or "unassigned", encodeField(entry.note or ""))
    end
    local payload = table.concat(parts, "|")
    if #payload > MAX_EXPORT_BYTES then return nil, "list is too large to export (maximum 32 KB before encoding)" end
    if not isValidUTF8(payload) then return nil, "list contains invalid UTF-8 text and cannot be exported" end
    local exported = table.concat({ EXPORT_MAGIC, adler32(payload), base64Encode(payload) }, ":")
    if #exported > MAX_ENCODED_EXPORT_BYTES then return nil, "encoded list is too large to export" end
    return exported
end

function M.ParseExport(exported)
    if type(exported) ~= "string" then return nil, "paste a custom-list export string" end
    exported = trim(exported)
    if #exported == 0 then return nil, "export string is empty" end
    if #exported > MAX_ENCODED_EXPORT_BYTES then return nil, "export string exceeds the 50 KB limit" end
    local version = exported:match("^(FBISL:%d):")
    if version == EXPORT_MAGIC or version == PREVIOUS_EXPORT_MAGIC then
        local checksumValue, encoded = exported:match("^FBISL:%d:([%x]+):([%s%S]+)$")
        if not checksumValue or not encoded then return nil, "invalid " .. version .. " export header" end
        if #checksumValue ~= 8 then return nil, "export checksum must contain exactly eight hexadecimal characters" end
        encoded = encoded:gsub("%s", "")
        local payload, decodeError = base64Decode(encoded)
        if not payload then return nil, decodeError end
        if #payload > MAX_EXPORT_BYTES then return nil, "decoded export exceeds the 32 KB payload limit" end
        if not isValidUTF8(payload) then return nil, "decoded export contains invalid UTF-8 text" end
        if adler32(payload) ~= checksumValue:lower() then return nil, "export checksum mismatch; the text may be incomplete or altered" end
        return parsePayload(payload, false, version == EXPORT_MAGIC)
    end
    if exported:sub(1, #LEGACY_EXPORT_MAGIC) == LEGACY_EXPORT_MAGIC then
        if #exported > MAX_EXPORT_BYTES then return nil, "legacy export exceeds the 32 KB limit" end
        return parsePayload(exported, true, false)
    end
    return nil, "unsupported custom-list format or version"
end

function M.ImportList(exported, nameOverride)
    if not store then return nil, "custom lists are not initialized" end
    local parsed, err = M.ParseExport(exported)
    if not parsed then return nil, err end
    local name = normalizedName(nameOverride or parsed.name)
    if name == "" then return nil, "list name cannot be empty" end
    local baseName = truncateUTF8(name, MAX_NAME_LENGTH)
    local suffix = " (Imported)"
    if not uniqueName(name, parsed.class) then
        name = truncateUTF8(baseName, MAX_NAME_LENGTH - #suffix) .. suffix
        local index = 2
        while not uniqueName(name, parsed.class) do
            suffix = " (Imported " .. index .. ")"
            name = truncateUTF8(baseName, MAX_NAME_LENGTH - #suffix) .. suffix
            index = index + 1
        end
    end
    local created, createError = M.CreateList(name, parsed.class, parsed.faction)
    if not created then return nil, createError end
    local target = store.byID[created.id]
    target.items = cleanItems(parsed.items, parsed.class)
    refreshTargetIndexes()
    return copy(target)
end

local function cachedItemIDForName(name)
    if C_Item and type(C_Item.GetItemIDForItemInfo) == "function" then
        local ok, itemID = pcall(C_Item.GetItemIDForItemInfo, name)
        if ok and tonumber(itemID) and tonumber(itemID) > 0 then
            return tonumber(itemID)
        end
    end
    if C_Item and type(C_Item.GetItemInfoInstant) == "function" then
        local ok, itemID = pcall(C_Item.GetItemInfoInstant, name)
        if ok and tonumber(itemID) and tonumber(itemID) > 0 then
            return tonumber(itemID)
        end
    end
    if type(GetItemInfo) == "function" then
        local ok, _, link = pcall(GetItemInfo, name)
        if ok and type(link) == "string" then
            return tonumber(link:match("item:(%d+)"))
        end
    end
    return nil
end


local EQUIP_LOC_INVENTORY = {
    INVTYPE_HEAD = 1, INVTYPE_NECK = 2, INVTYPE_SHOULDER = 3,
    INVTYPE_CLOAK = 15, INVTYPE_CHEST = 5, INVTYPE_ROBE = 5,
    INVTYPE_WRIST = 9, INVTYPE_HAND = 10, INVTYPE_WAIST = 6,
    INVTYPE_LEGS = 7, INVTYPE_FEET = 8, INVTYPE_FINGER = 11,
    INVTYPE_TRINKET = 13, INVTYPE_WEAPON = 16, INVTYPE_2HWEAPON = 16,
    INVTYPE_WEAPONMAINHAND = 16, INVTYPE_WEAPONOFFHAND = 17,
    INVTYPE_SHIELD = 17, INVTYPE_HOLDABLE = 17, INVTYPE_RANGED = 18,
    INVTYPE_RANGEDRIGHT = 18, INVTYPE_THROWN = 18, INVTYPE_RELIC = 18,
}

local function containsValue(values, wanted)
    for _, value in ipairs(values or {}) do
        if value == wanted then return true end
    end
    return false
end

local function hasSubtype(metadata, token)
    local subtype = tostring(metadata.itemSubType or ""):lower()
    return subtype ~= "" and subtype:find(token, 1, true) ~= nil
end

-- Returns true/false when compatibility is known, or nil while item metadata is
-- unavailable/incomplete. The UI must not add an unverified item.
function M.ItemMatchesSlot(input, slot)
    local itemID, parseError = M.ParseItemID(input)
    if not itemID then return false, parseError end

    local slotKey = normalizeSlot(slot)
    if not slotKey or slotKey == "unassigned" then
        return false, "choose a valid equipment slot"
    end

    local metadata = readItemMetadata(itemID)
    if not metadata then
        requestItemLoad(itemID)
        return nil, "item details are still loading"
    end

    local definition = getSlotDefinition(slotKey)
    local equipLoc = tostring(metadata.equipLoc or ""):upper()
    local inventorySlot = EQUIP_LOC_INVENTORY[equipLoc]
    if not definition or not inventorySlot then
        return false, "item has no supported equipment slot"
    end

    local allowedInventory = containsValue(definition.inv, inventorySlot)
    if slotKey == "one_hand" and inventorySlot == 17 then
        allowedInventory = equipLoc == "INVTYPE_WEAPONOFFHAND"
    elseif slotKey == "off_hand" and equipLoc == "INVTYPE_WEAPON" then
        -- INVTYPE_WEAPON is usable in either hand even though the game reports 16.
        allowedInventory = true
    end
    if not allowedInventory then
        return false, "item uses a different equipment slot"
    end

    local itemType = tostring(metadata.itemType or ""):lower()
    if slotKey == "weapon" or slotKey == "main_hand"
        or slotKey == "main_hand_no_dagger" or slotKey == "main_hand_dagger"
        or slotKey == "one_hand" or slotKey == "two_hand" then
        if itemType == "" then return nil, "item type is unavailable" end
        if itemType ~= "weapon" then return false, "item is not a weapon" end
    end

    if slotKey == "main_hand" then
        return equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND"
    elseif slotKey == "main_hand_dagger" then
        if not hasSubtype(metadata, "dagger") then
            if tostring(metadata.itemSubType or "") == "" then
                return nil, "weapon subtype is unavailable"
            end
            return false, "item is not a dagger"
        end
        return equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND"
    elseif slotKey == "main_hand_no_dagger" then
        if tostring(metadata.itemSubType or "") == "" then
            return nil, "weapon subtype is unavailable"
        end
        if hasSubtype(metadata, "dagger") then return false, "daggers are excluded from this slot" end
        return equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND"
    elseif slotKey == "one_hand" then
        return equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND"
            or equipLoc == "INVTYPE_WEAPONOFFHAND"
    elseif slotKey == "two_hand" then
        return equipLoc == "INVTYPE_2HWEAPON"
    elseif slotKey == "off_hand" then
        return equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONOFFHAND"
            or equipLoc == "INVTYPE_HOLDABLE"
    elseif slotKey == "shield" then
        return equipLoc == "INVTYPE_SHIELD"
    elseif slotKey == "wand" then
        if tostring(metadata.itemSubType or "") == "" then
            return nil, "weapon subtype is unavailable"
        end
        return hasSubtype(metadata, "wand")
    elseif slotKey == "libram" or slotKey == "idol" or slotKey == "totem" then
        if tostring(metadata.itemSubType or "") == "" then
            return nil, "relic subtype is unavailable"
        end
        return hasSubtype(metadata, slotKey)
    elseif slotKey == "relic" then
        return equipLoc == "INVTYPE_RELIC"
    elseif slotKey == "ranged" then
        if hasSubtype(metadata, "wand") then return false, "wands use the Wand slot" end
        return equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT"
            or equipLoc == "INVTYPE_THROWN"
    end

    return true
end

function M.SearchItems(query, limit, slot)
    query = trim(query)
    if query == "" then return {}, "enter an item ID or at least two characters of an item name" end

    limit = math.floor(tonumber(limit) or 25)
    limit = math.max(1, math.min(50, limit))

    local slotKey
    if slot ~= nil then
        slotKey = normalizeSlot(slot)
        if not slotKey or slotKey == "unassigned" then
            return {}, "choose a valid equipment slot before searching"
        end
    end

    local directID = M.ParseItemID(query)
    local matches, byID = {}, {}
    local function add(itemID, fallback, exact)
        itemID = tonumber(itemID)
        if not itemID or itemID <= 0 or itemID ~= math.floor(itemID) or byID[itemID] then
            return
        end
        local metadata = itemMetadataCache[itemID]
        local bundled = ns.data and ns.data.items and ns.data.items[itemID]
        local name = (metadata and metadata.name) or (bundled and bundled.n) or fallback
            or ("Item " .. itemID)
        local lowered = name:lower()
        local needle = query:lower()
        local position = lowered:find(needle, 1, true)
        if exact or directID or position then
            local slotMatch
            if slotKey then
                slotMatch = M.ItemMatchesSlot(itemID, slotKey)
                if slotMatch == false then return end
            end
            local result = {
                itemID = itemID,
                name = name,
                quality = (metadata and metadata.quality) or (bundled and bundled.q),
                icon = (metadata and metadata.icon) or (bundled and bundled.i),
                exact = exact == true or lowered == needle,
                prefix = position == 1,
                slotMatch = slotKey and slotMatch or nil,
            }
            byID[itemID] = result
            matches[#matches + 1] = result
        end
    end

    if directID then
        local bundled = ns.data and ns.data.items and ns.data.items[directID]
        add(directID, bundled and bundled.n, true)
    else
        local cachedID = cachedItemIDForName(query)
        if cachedID then add(cachedID, query, true) end

        local needle = query:lower()
        if #needle < 2 and #matches == 0 then
            return {}, "name search requires at least two characters"
        end

        for itemID, item in pairs((ns.data and ns.data.items) or {}) do
            if type(item) == "table" and type(item.n) == "string"
                and item.n:lower():find(needle, 1, true) then
                add(itemID, item.n, item.n:lower() == needle)
            end
        end
        for itemID, metadata in pairs(itemMetadataCache) do
            if type(metadata.name) == "string"
                and metadata.name:lower():find(needle, 1, true) then
                add(itemID, metadata.name, metadata.name:lower() == needle)
            end
        end
    end

    table.sort(matches, function(left, right)
        if left.exact ~= right.exact then return left.exact end
        if left.prefix ~= right.prefix then return left.prefix end
        if left.name:lower() ~= right.name:lower() then
            return left.name:lower() < right.name:lower()
        end
        return left.itemID < right.itemID
    end)

    while #matches > limit do table.remove(matches) end
    return matches
end

ns.CustomLists = M

-- Register the item metadata event immediately so asynchronous ResolveItem callbacks
-- (including slot filtering in the custom-list manager) are always completed.
M.RegisterItemInfoEvent()
