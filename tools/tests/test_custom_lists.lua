-- Lua 5.1 tests for the Custom Item Lists data foundation.
-- Run from the repository root: lua5.1 tools/tests/test_custom_lists.lua

local ns = {}
local itemData = {}
local requestedItemID
local activeFaction = "Alliance"
local itemEventFrame

-- Minimal frame stub to verify the addon's real GET_ITEM_INFO_RECEIVED registration.
CreateFrame = function(frameType)
    local eventFrame = { frameType = frameType }
    function eventFrame:RegisterEvent(event)
        self.registeredEvents = self.registeredEvents or {}
        self.registeredEvents[event] = true
        return true
    end
    function eventFrame:SetScript(script, callback)
        if script == "OnEvent" then self.onEvent = callback end
    end
    itemEventFrame = eventFrame
    return eventFrame
end

UnitFactionGroup = function(unit)
    if unit == "player" then return activeFaction end
end

GetItemInfo = function(itemID)
    local values = itemData[itemID]
    if not values then return nil end
    return unpack(values)
end

C_Item = {
    RequestLoadItemDataByID = function(itemID)
        requestedItemID = itemID
    end,
    GetItemInfo = function(itemID)
        local values = itemData[itemID]
        if not values then return nil end
        return unpack(values)
    end,
    GetItemIDForItemInfo = function(value)
        if value == "Exact Name Lookup Item" then return 9876 end
    end,
}

local function loadModule(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk("ForeverBetterBiSLists", ns)
end

local function check(condition, message)
    assert(condition, message or "assertion failed")
end

loadModule("ForeverBetterBiSLists/ClassProfiles.lua")
loadModule("ForeverBetterBiSLists/CustomLists.lua")

local profiles = ns.ClassProfiles
local lists = ns.CustomLists

check(itemEventFrame ~= nil
    and itemEventFrame.registeredEvents
    and itemEventFrame.registeredEvents["ITEM_DATA_LOAD_RESULT"] == true
    and itemEventFrame.registeredEvents["GET_ITEM_INFO_RECEIVED"] == true
    and type(itemEventFrame.onEvent) == "function",
    "CustomLists must register both item metadata completion events during module initialization")

local targetIndexRefreshes = 0
ns.BuildAlertIndex = function()
    targetIndexRefreshes = targetIndexRefreshes + 1
end

-- All nine supported classes must have a usable baseline profile.
local classOrder = profiles.GetClassOrder()
check(#classOrder == 9, "expected profiles for all nine classes")
for _, class in ipairs(classOrder) do
    local profile, err = profiles.Get(class)
    check(profile ~= nil, "missing profile for " .. class .. ": " .. tostring(err))
    check(type(profile.armor) == "table", "missing armor categories for " .. class)
    check(type(profile.weapons) == "table", "missing weapon categories for " .. class)
    check(type(profile.offhand) == "table", "missing off-hand profile for " .. class)
end

-- Armor milestones and class weapon rules.
local warrior = assert(profiles.Get("WARRIOR"))
local hunter = assert(profiles.Get("HUNTER"))
local shaman = assert(profiles.Get("SHAMAN"))
local paladin = assert(profiles.Get("PALADIN"))
local druid = assert(profiles.Get("DRUID"))

check(warrior.armor.plate.status == "level_gated" and warrior.armor.plate.minLevel == 40,
    "Warrior Plate should be level-gated at 40")
check(hunter.armor.mail.status == "level_gated" and hunter.armor.mail.minLevel == 40,
    "Hunter Mail should be level-gated at 40")
check(shaman.armor.mail.status == "level_gated" and shaman.armor.mail.minLevel == 40,
    "Shaman Mail should be level-gated at 40")
check(paladin.armor.plate.status == "level_gated" and paladin.armor.plate.minLevel == 40,
    "Paladin Plate should be level-gated at 40")
check(druid.armor.mail.status == "unsupported", "Druid must not gain Mail proficiency")

check(profiles.GetWeaponStatus("WARRIOR", nil, "wands") == "unsupported",
    "Warriors cannot use Wands")
check(profiles.GetWeaponStatus("WARLOCK", nil, "wands") == "available",
    "Warlocks start with Wands")
check(profiles.GetWeaponStatus("DRUID", nil, "polearms") == "trainable",
    "Druids can train Polearms in Forever")
check(profiles.GetWeaponStatus("SHAMAN", nil, "two_hand_axes") == "trainable",
    "Shaman two-handed axes are trainable without a talent gate")
check(profiles.GetWeaponStatus("SHAMAN", nil, "two_hand_maces") == "trainable",
    "Shaman two-handed maces are trainable without a talent gate")
check(profiles.GetWeaponStatus("ROGUE", nil, "one_hand_axes") == "trainable",
    "Forever Rogues can train and use one-handed Axes")

-- Faction-aware profiles aggregate character-specific weapon rows without asking
-- the user to select a race. Mixed access is shown as character-dependent.
local allianceHunter = assert(profiles.Get("HUNTER", "Alliance"))
local hordeHunter = assert(profiles.Get("HUNTER", "Horde"))
local allianceDruid = assert(profiles.Get("DRUID", "Alliance"))
local hordeDruid = assert(profiles.Get("DRUID", "Horde"))
local allianceWarrior = assert(profiles.Get("WARRIOR", "Alliance"))

check(allianceHunter.faction == "Alliance" and hordeHunter.faction == "Horde",
    "profiles should retain the selected faction")
check(allianceHunter.weapons.bows.status == "character_dependent",
    "Alliance Hunter Bow access should not be overstated for every character")
check(hordeHunter.weapons.guns.status == "character_dependent",
    "Horde Hunter Gun access should not be overstated for every character")
check(allianceDruid.weapons.one_hand_maces.status == "character_dependent"
    and hordeDruid.weapons.one_hand_maces.status == "character_dependent",
    "Druid faction summaries should preserve mixed character access")
check(allianceWarrior.weapons.daggers.status == "character_dependent",
    "Warrior faction summary should preserve mixed character access")
check(profiles.NormalizeFaction(" hORDE ") == "Horde",
    "faction normalization should trim whitespace and ignore casing")
check(profiles.NormalizeFaction("Neutral") == nil,
    "only Alliance and Horde should be valid factions")
check(profiles.GetCurrentFaction() == "Alliance",
    "current faction should be detected from UnitFactionGroup")
check(profiles.GetWeaponStatus("HUNTER", "not-a-faction", "bows") == "unknown",
    "invalid factions must not silently resolve to a valid profile")
check(profiles.GetRaceOptions == nil and profiles.NormalizeRace == nil,
    "race selection APIs should be removed from the profile interface")

-- Class-specific relics are not ordinary ranged weapons.
check(druid.relic and druid.relic.key == "idol" and druid.relic.label == "Idol",
    "Druid profile must expose Idols")
check(paladin.relic and paladin.relic.key == "libram" and paladin.relic.label == "Libram",
    "Paladin profile must expose Librams")
check(shaman.relic and shaman.relic.key == "totem" and shaman.relic.label == "Totem",
    "Shaman profile must expose Totems")

local status, _, classified = profiles.EvaluateItem("DRUID", "Alliance", {
    classID = 4, subClassID = 8, equipLoc = "INVTYPE_RELIC",
})
check(status == "available" and classified.category == "relic" and classified.relicKey == "idol",
    "Druid Idol should evaluate as a supported relic")
status = profiles.EvaluateItem("PALADIN", "Alliance", {
    classID = 4, subClassID = 8, equipLoc = "INVTYPE_RELIC",
})
check(status == "unsupported", "Paladins should not accept Druid Idols as Librams")

status = profiles.EvaluateItem("SHAMAN", "Horde", {
    classID = 4, subClassID = 6, equipLoc = "INVTYPE_SHIELD",
})
check(status == "available", "Shamans can use shields")
status = profiles.EvaluateItem("HUNTER", "Horde", {
    classID = 4, subClassID = 6, equipLoc = "INVTYPE_SHIELD",
})
check(status == "unsupported", "Hunters cannot use shields")

-- Classify an ordinary item by stable item class/subclass IDs.
itemData[1234] = {
    "Test Bow", "|Hitem:1234::::::::60:::::|h[Test Bow]|h", 3, 60, 40,
    "Weapon", "Bows", 1, "INVTYPE_RANGED", 123, 1, 2, 2,
}
local item, state = lists.ResolveItem(1234)
check(state == "ready" and item.name == "Test Bow", "cached item metadata should resolve")
classified = profiles.ClassifyItem(item)
check(classified.category == "weapon" and classified.weaponKey == "bows",
    "item resolver metadata should classify a Bow")
status = profiles.EvaluateItem("HUNTER", "Alliance", item)
check(status == "character_dependent", "faction-level Hunter Bow status should preserve character differences")

-- Classify armor, relic and equipment-slot categories without using localized names.
classified = profiles.ClassifyItem({ classID = 4, subClassID = 3, equipLoc = "INVTYPE_CHEST" })
check(classified.category == "armor" and classified.armorKey == "mail",
    "Mail armor should be identified from its subclass ID")
classified = profiles.ClassifyItem({ classID = 4, subClassID = 9, equipLoc = "INVTYPE_RELIC" })
check(classified.category == "relic" and classified.relicKey == "totem",
    "Totems should be identified as relics")
classified = profiles.ClassifyItem({ equipLoc = "INVTYPE_FINGER" })
check(classified.category == "slot" and classified.slot == "rings",
    "rings should be categorized by inventory location")
classified = profiles.ClassifyItem({})
check(classified.category == "unknown", "unclassified items must remain unknown")

-- SavedVariables initialization, cleanup and stable ordering.
local db = {
    alerts = { customListIDs = { ["custom-000001"] = true, ghost = true } },
    customLists = {
        schemaVersion = 0,
        nextID = 1,
        order = { "custom-000001", "missing-list" },
        byID = {
            ["custom-000001"] = {
                name = "Existing List",
                class = "WARRIOR",
                items = {
                    { itemID = 100, note = "keep" },
                    { itemID = 100, note = "duplicate should be dropped" },
                    { itemID = -1 },
                    { itemID = 101, note = "   " },
                },
            },
        },
    },
}
ns.db = db
check(lists.Initialize(db) == true, "custom list store should initialize")
check(#lists.GetAll() == 1, "invalid and dangling lists should be removed")
check(#lists.GetList("custom-000001").items == 2, "invalid and duplicate items should be cleaned")
check(db.alerts.customListIDs.ghost == nil, "dangling notification references should be removed")

activeFaction = "Horde"
db.customLists.byID["legacy-mage"] = {
    name = "Legacy Mage",
    class = "MAGE",
    race = "Human", -- legacy field removed during migration
    items = {},
}
db.customLists.order[#db.customLists.order + 1] = "legacy-mage"
check(lists.Initialize(db) == true, "legacy list migration should initialize")
check(lists.GetList("legacy-mage").faction == "Alliance"
    and lists.GetList("legacy-mage").race == nil,
    "legacy character values should be removed while known faction intent is preserved")
db.customLists.byID["legacy-skyborne"] = {
    name = "Legacy Skyborne",
    class = "HUNTER",
    race = "Skyborne",
    items = {},
}
db.customLists.order[#db.customLists.order + 1] = "legacy-skyborne"
check(lists.Initialize(db) == true, "neutral legacy list migration should initialize")
check(lists.GetList("legacy-skyborne").faction == "Horde"
    and lists.GetList("legacy-skyborne").race == nil,
    "legacy Skyborne lists should inherit the active character faction")
check(db.customLists.schemaVersion == 4, "custom list schema should be upgraded to v4")
check(db.customLists.byID["custom-000001"].items[1].slot == "unassigned",
    "legacy items without slot data should migrate to Unassigned")
check(lists.GetSlotLabel("head") == "Head" and lists.GetSlotLabel("rings") == "Rings",
    "slot definitions should match the generated Wowhead labels")
check(lists.GetSlotLabel("totem") == "Totem" and lists.GetSlotLabel("idol") == "Idol"
    and lists.GetSlotLabel("relic") == "Unassigned",
    "only class-specific relic slot names should remain active")

local function hasSlotOption(options, wanted)
    for _, option in ipairs(options) do
        if option.value == wanted then return true end
    end
    return false
end

local warriorSlotOptions = lists.GetSlotOptions("WARRIOR", "Alliance")
check(not hasSlotOption(warriorSlotOptions, "wand")
    and not hasSlotOption(warriorSlotOptions, "libram")
    and not hasSlotOption(warriorSlotOptions, "idol")
    and not hasSlotOption(warriorSlotOptions, "totem")
    and not hasSlotOption(warriorSlotOptions, "relic"),
    "Warrior slot options must not include wands or relics")
check(hasSlotOption(warriorSlotOptions, "main_hand")
    and hasSlotOption(warriorSlotOptions, "off_hand")
    and hasSlotOption(warriorSlotOptions, "two_hand"),
    "Warrior should receive the three canonical weapon position options")
check(not hasSlotOption(warriorSlotOptions, "weapon")
    and not hasSlotOption(warriorSlotOptions, "one_hand")
    and not hasSlotOption(warriorSlotOptions, "shield")
    and not hasSlotOption(warriorSlotOptions, "main_hand_dagger")
    and not hasSlotOption(warriorSlotOptions, "main_hand_no_dagger"),
    "legacy overlapping weapon and shield categories must not be selectable")

local priestSlotOptions = lists.GetSlotOptions("PRIEST", "Alliance")
check(hasSlotOption(priestSlotOptions, "wand")
    and hasSlotOption(priestSlotOptions, "off_hand")
    and not hasSlotOption(priestSlotOptions, "shield")
    and not hasSlotOption(priestSlotOptions, "idol")
    and not hasSlotOption(priestSlotOptions, "relic"),
    "Priest slot options should include Wand and Off Hand but no dedicated Shield or relic option")

local paladinSlotOptions = lists.GetSlotOptions("PALADIN", "Alliance")
check(hasSlotOption(paladinSlotOptions, "libram")
    and not hasSlotOption(paladinSlotOptions, "idol")
    and not hasSlotOption(paladinSlotOptions, "totem")
    and not hasSlotOption(paladinSlotOptions, "wand"),
    "Paladin should only receive its Libram relic option")

local druidSlotOptions = lists.GetSlotOptions("DRUID", "Alliance")
check(hasSlotOption(druidSlotOptions, "idol")
    and hasSlotOption(druidSlotOptions, "off_hand")
    and not hasSlotOption(druidSlotOptions, "libram")
    and not hasSlotOption(druidSlotOptions, "totem")
    and not hasSlotOption(druidSlotOptions, "shield"),
    "Druid should receive Idol and Off Hand but no separate Shield option")

local shamanSlotOptions = lists.GetSlotOptions("SHAMAN", "Horde")
check(hasSlotOption(shamanSlotOptions, "totem")
    and not hasSlotOption(shamanSlotOptions, "idol")
    and not hasSlotOption(shamanSlotOptions, "libram"),
    "Shaman should receive Totem but not other class relic types")

local rogueSlotOptions = lists.GetSlotOptions("ROGUE", "Alliance")
check(hasSlotOption(rogueSlotOptions, "main_hand")
    and hasSlotOption(rogueSlotOptions, "off_hand")
    and not hasSlotOption(rogueSlotOptions, "shield")
    and not hasSlotOption(rogueSlotOptions, "two_hand")
    and not hasSlotOption(rogueSlotOptions, "wand")
    and not hasSlotOption(rogueSlotOptions, "relic"),
    "Rogue slot options should expose canonical hand slots but no unsupported weapon groups")

local created, err = lists.CreateList("Raid Utility", "DRUID")
check(created ~= nil, "list creation failed: " .. tostring(err))
check(created.faction == "Horde", "new lists should default to the active character faction")
check(created.race == nil, "new lists must not store a race field")
check(lists.SetListProfile(created.id, "DRUID", "Alliance") == true,
    "the faction should remain editable for lists targeting another character")
check(lists.GetList(created.id).faction == "Alliance",
    "profile edits should persist the chosen faction")

local invalidFactionList, invalidFactionError = lists.CreateList("Invalid Faction", "MAGE", "Neutral")
check(invalidFactionList == nil and invalidFactionError ~= nil,
    "unsupported faction values must be rejected")
check(created.id == "custom-000002", "new list should get the next stable ID")
local duplicateName, duplicateError = lists.CreateList("raid utility", "DRUID")
check(duplicateName == nil and duplicateError ~= nil, "duplicate names within a class must be rejected")

local raceFreeMage = lists.CreateList("Mage List", "MAGE")
check(raceFreeMage ~= nil, "class lists should be creatable without additional profile refinements")
local rejectedFaction, rejectedFactionError = lists.SetListProfile(raceFreeMage.id, "MAGE", "Neutral")
check(rejectedFaction == false and rejectedFactionError ~= nil,
    "profile edits must reject unsupported factions")
check(lists.GetList(raceFreeMage.id).faction == "Horde",
    "rejected faction values must not overwrite the saved faction")
local sameNameOtherClass = lists.CreateList("Raid Utility", "MAGE")
check(sameNameOtherClass ~= nil, "the same name may be reused for another class")
local completeUTF8Name = string.rep("x", 46) .. "ș" .. "tail"
local utf8NamedList = assert(lists.CreateList(completeUTF8Name, "HUNTER", "Alliance"))
check(utf8NamedList.name == string.rep("x", 46) .. "ș",
    "list-name length limits should preserve a complete UTF-8 character at the boundary")

local added = lists.AddItem(created.id,
    "|cffa335ee|Hitem:22397::::::::60:::::|h[Idol of Rejuvenation]|h|r",
    "  healing set  ", "idol")
check(added and added.itemID == 22397 and added.note == "healing set" and added.slot == "idol",
    "hyperlink parsing, item slot assignment or note normalization failed")
check(lists.SetItemSlot(created.id, 22397, "head") == true,
    "item slot should be editable after insertion")
check(lists.GetList(created.id).items[1].slot == "head",
    "item slot change was not persisted")
check(lists.SetItemSlot(created.id, 22397, "invalid-slot") == false,
    "invalid equipment slot must be rejected")
check(lists.SetItemSlot(created.id, 22397, "idol") == true,
    "item slot should be editable back to the class relic slot")
check(lists.AddItem(created.id, 22397) == nil, "duplicate items in one list must be rejected")
check(lists.AddItem(created.id, "not an item") == nil, "invalid item input must be rejected")
check(lists.AddItem(created.id, "22400") ~= nil, "numeric item ID strings should be accepted")
check(lists.MoveItem(created.id, 22397, 2) == true, "item reorder failed")
local reordered = lists.GetList(created.id)
check(reordered.items[2].itemID == 22397, "reorder did not preserve the requested order")
local oversizedUTF8Note = string.rep("n", 179) .. "ș"
check(lists.SetItemNote(created.id, 22397, oversizedUTF8Note) == true,
    "UTF-8 note update failed")
check(lists.GetList(created.id).items[2].note == string.rep("n", 179),
    "note byte limits should not split a multi-byte UTF-8 character")
check(lists.SetItemNote(created.id, 22397, "Updated note") == true, "note update failed")
check(lists.GetList(created.id).items[2].note == "Updated note", "note update was not persisted")
check(lists.RemoveItem(created.id, "item:22400") == true, "item removal failed")

local copied = lists.DuplicateList(created.id, "Raid Utility Copy")
check(copied and #copied.items == 1 and copied.class == "DRUID"
    and copied.faction == "Alliance", "list duplication should preserve faction and items")
local refreshBeforeSelection = targetIndexRefreshes
check(lists.SetNotificationEnabled(created.id, true) == true, "notification selection failed")
check(targetIndexRefreshes > refreshBeforeSelection,
    "selected notification changes should rebuild alert and tooltip indexes")
check(lists.IsNotificationEnabled(created.id) == true, "notification selection was not saved")
check(#lists.GetSelectedIDs() == 2,
    "legacy and newly selected list IDs should both be returned in list order")
check(lists.SetNotificationEnabled(copied.id, true) == true, "second notification selection failed")
check(#lists.GetSelectedIDs() == 3, "multiple custom lists should be selectable")

local selectedIndex = lists.BuildSelectedItemIndex()
check(selectedIndex[22397] and #selectedIndex[22397] == 2,
    "selected custom item index should include matching memberships from both selected lists")
check(selectedIndex[22397][1].class == "DRUID" and selectedIndex[22397][2].class == "DRUID",
    "custom item index should retain the class profile for each membership")
check(selectedIndex[22397][1].faction == "Alliance"
    and selectedIndex[22397][1].note == "Updated note"
    and selectedIndex[22397][1].slot == "idol",
    "selected index should retain faction, slot and note context")
check(selectedIndex[100] and #selectedIndex[100] == 1,
    "custom item index should include items from legacy selected lists")
check(selectedIndex[22400] == nil,
    "removed items should not remain in the selected custom item index")
check(#lists.GetListsContainingItem(22397, true) == 2,
    "selected duplicate list memberships should both be queryable")
check(lists.RenameList(created.id, "Renamed Utility") == true, "list rename failed")
check(lists.GetList(created.id).name == "Renamed Utility", "rename was not persisted")
check(lists.DeleteList(created.id) == true, "list deletion failed")
check(lists.IsNotificationEnabled(created.id) == false, "deleting a list must clear notification selection")
check(targetIndexRefreshes > refreshBeforeSelection,
    "deleting a selected list should rebuild alert and tooltip indexes")
local indexAfterDelete = lists.BuildSelectedItemIndex()
check(indexAfterDelete[22397] and #indexAfterDelete[22397] == 1
    and indexAfterDelete[22397][1].id == copied.id,
    "remaining selected membership should survive deletion of another list")

-- Metadata that is not cached must return pending, then notify its callback on load.
local callbackMetadata, callbackError
local pending, pendingState = lists.ResolveItem(5678, function(metadata, err)
    callbackMetadata, callbackError = metadata, err
end)
check(pending == nil and pendingState == "pending", "uncached item should be pending")
check(requestedItemID == 5678, "item resolver should request uncached metadata")
itemData[5678] = {
    "Pending Item", "|Hitem:5678::::::::60:::::|h[Pending Item]|h", 2, 40, 30,
    "Armor", "Cloth", 1, "INVTYPE_CHEST", 456, 1, 4, 1,
}
-- Disable the legacy global function for this event so the test proves that
-- C_Item.GetItemInfo's multi-value return is parsed correctly.
local legacyGetItemInfo = GetItemInfo
GetItemInfo = nil
itemEventFrame.onEvent(itemEventFrame, "ITEM_DATA_LOAD_RESULT", 5678, true)
GetItemInfo = legacyGetItemInfo
check(callbackMetadata and callbackMetadata.name == "Pending Item",
    "ITEM_DATA_LOAD_RESULT did not resolve metadata from C_Item.GetItemInfo's tuple")
check(callbackMetadata.itemType == "Armor"
    and callbackMetadata.itemSubType == "Cloth"
    and callbackMetadata.equipLoc == "INVTYPE_CHEST",
    "C_Item.GetItemInfo tuple fields were not mapped to item type, subtype and equipment location")
check(lists.ItemMatchesSlot(5678, "chest") == true,
    "item resolved through C_Item.GetItemInfo must pass its matching equipment-slot check")
check(callbackError == nil, "successful metadata resolution should not return an error")

-- The legacy GetItemInfo request path must continue to resolve callbacks as well.
local legacyCallbackMetadata, legacyCallbackError
local legacyPending, legacyPendingState = lists.ResolveItem(5679, function(metadata, err)
    legacyCallbackMetadata, legacyCallbackError = metadata, err
end)
check(legacyPending == nil and legacyPendingState == "pending",
    "legacy event test item should initially be pending")
itemData[5679] = {
    "Legacy Event Item", "|Hitem:5679::::::::60:::::|h[Legacy Event Item]|h", 2, 40, 30,
    "Armor", "Cloth", 1, "INVTYPE_CHEST", 457, 1, 4, 1,
}
itemEventFrame.onEvent(itemEventFrame, "GET_ITEM_INFO_RECEIVED", 5679, true)
check(legacyCallbackMetadata and legacyCallbackMetadata.name == "Legacy Event Item",
    "GET_ITEM_INFO_RECEIVED should still complete legacy item callbacks")
check(legacyCallbackError == nil, "legacy successful metadata resolution should not return an error")

-- Re-initializing from the same SavedVariables table preserves the user data.
check(lists.Initialize(db) == true, "reinitialization failed")
check(lists.GetList("custom-000001") ~= nil, "existing list did not survive reinitialization")
check(lists.GetList(copied.id) ~= nil, "duplicated list did not survive reinitialization")
check(lists.GetList(copied.id).items[1].slot == "idol",
    "duplicated list should preserve item slot assignments")
local browseSpec = assert(lists.GetBrowseSpec(copied.id))
check(browseSpec.custom == true and browseSpec.name == copied.name
    and browseSpec.class == "DRUID" and browseSpec.faction == "Alliance",
    "custom list browse adapter should preserve the list profile")
check(#browseSpec.slots == 1 and browseSpec.slots[1].label == "Idol"
    and browseSpec.slots[1].list[1].id == 22397,
    "browse adapter should group items into the assigned Wowhead-style slot")

-- Search supports direct IDs and partial item names from the bundled guide index
-- and metadata already cached by the game client.
ns.data = {
    items = {
        [22397] = { n = "Idol of Rejuvenation", q = 3, i = "inv_misc_idol_02" },
        [22398] = { n = "Idol of Night", q = 3, i = "inv_misc_idol_01" },
        [30008] = { n = "Test Unknown Slot Item", q = 3, i = "inv_misc_questionmark" },
    },
}
-- Slot matching uses actual item equipment metadata, not icon names or text guesses.
itemData[30001] = {
    "Test Plate Helm", "|Hitem:30001|h[Test Plate Helm]|h", 3, 60, 40,
    "Armor", "Plate", 1, "INVTYPE_HEAD", 111, 1, 4, 4,
}
itemData[30002] = {
    "Test Ring", "|Hitem:30002|h[Test Ring]|h", 3, 60, 40,
    "Armor", "Miscellaneous", 1, "INVTYPE_FINGER", 112, 1, 4, 0,
}
itemData[30003] = {
    "Test Dagger", "|Hitem:30003|h[Test Dagger]|h", 3, 60, 40,
    "Weapon", "Daggers", 1, "INVTYPE_WEAPON", 113, 1, 2, 15,
}
itemData[30004] = {
    "Test Sword", "|Hitem:30004|h[Test Sword]|h", 3, 60, 40,
    "Weapon", "Swords", 1, "INVTYPE_WEAPON", 114, 1, 2, 7,
}
itemData[30005] = {
    "Test Staff", "|Hitem:30005|h[Test Staff]|h", 3, 60, 40,
    "Weapon", "Staves", 1, "INVTYPE_2HWEAPON", 115, 1, 2, 10,
}
itemData[30006] = {
    "Test Wand", "|Hitem:30006|h[Test Wand]|h", 3, 60, 40,
    "Weapon", "Wands", 1, "INVTYPE_RANGEDRIGHT", 116, 1, 2, 19,
}
itemData[30007] = {
    "Test Class Relic", "|Hitem:30007|h[Test Class Relic]|h", 3, 60, 40,
    "Miscellaneous", "Idols", 1, "INVTYPE_RELIC", 117, 1, 15, 0,
}
itemData[30009] = {
    "Test Shield", "|Hitem:30009|h[Test Shield]|h", 3, 60, 40,
    "Armor", "Shields", 1, "INVTYPE_SHIELD", 118, 1, 4, 6,
}
check(lists.ItemMatchesSlot(30001, "head") == true,
    "head item should match the Head slot")
check(lists.ItemMatchesSlot(30001, "neck") == false,
    "head item must not match the Neck slot")
check(lists.ItemMatchesSlot(30002, "rings") == true,
    "finger equipment should match Rings")
check(lists.ItemMatchesSlot(30004, "off_hand") == true,
    "generic one-hand weapons should also be accepted in the Off Hand slot")
check(lists.ItemMatchesSlot(30003, "main_hand") == true
    and lists.ItemMatchesSlot(30004, "main_hand") == true,
    "Main Hand should accept daggers and other one-hand weapons without separate selector categories")
check(lists.ItemMatchesSlot(30005, "two_hand") == true
    and lists.ItemMatchesSlot(30005, "main_hand") == false
    and lists.ItemMatchesSlot(30005, "off_hand") == false,
    "two-handed weapons must only match the Two-Hand position")
check(lists.ItemMatchesSlot(30006, "wand") == true
    and lists.ItemMatchesSlot(30006, "ranged") == false,
    "wands must be separated from generic ranged weapons")
check(lists.ItemMatchesSlot(30007, "idol") == true,
    "Idols should match the class-specific Idol slot")
check(lists.ItemMatchesSlot(30009, "off_hand") == true,
    "Shields should use the canonical Off Hand position")
check(lists.ItemMatchesSlot(30003, "main_hand", "WARRIOR", "Alliance") == true,
    "Main Hand should validate dagger proficiency through the Warrior class profile")
check(lists.ItemMatchesSlot(30009, "off_hand", "WARRIOR", "Alliance") == true,
    "Warriors should be allowed to add shields in Off Hand")
check(lists.ItemMatchesSlot(30009, "off_hand", "ROGUE", "Alliance") == false,
    "Class compatibility validation should reject shields for Rogues")

local searchByName = lists.SearchItems("idol", 20)
check(#searchByName == 2, "partial name search should return matching bundled items")
check(searchByName[1].name:lower():find("idol", 1, true) ~= nil,
    "name search should return item display names")
local exactName = lists.SearchItems("Idol of Rejuvenation", 20)
check(#exactName == 1 and exactName[1].itemID == 22397 and exactName[1].exact,
    "exact name search should prioritize the exact bundled item")
local byID = lists.SearchItems("22397", 20)
check(#byID == 1 and byID[1].itemID == 22397,
    "numeric search should return the requested item ID")
local cachedName = lists.SearchItems("Test Bow", 20)
check(#cachedName == 1 and cachedName[1].itemID == 1234,
    "name search should also include item metadata already cached by the client")
local tooShort, tooShortError = lists.SearchItems("x", 20)
check(#tooShort == 0 and tooShortError ~= nil,
    "one-character names should not trigger a broad item scan")
itemData[9876] = {
    "Exact Name Lookup Item", "|Hitem:9876|h[Exact Name Lookup Item]|h", 3, 60, 40,
    "Weapon", "Staves", 1, "INVTYPE_2HWEAPON", 789, 1, 2, 10,
}
local apiNameSearch = lists.SearchItems("Exact Name Lookup Item", 20)
check(#apiNameSearch == 1 and apiNameSearch[1].itemID == 9876
    and apiNameSearch[1].exact,
    "exact name lookup should use C_Item.GetItemIDForItemInfo when available")

local headFiltered = lists.SearchItems("Test", 20, "head")
check(#headFiltered == 2 and headFiltered[1].itemID == 30001
    and headFiltered[2].slotMatch == nil,
    "slot search should retain compatible results and visibly pending metadata only")
local daggerFiltered = lists.SearchItems("Test Dagger", 20, "main_hand")
check(#daggerFiltered == 1 and daggerFiltered[1].itemID == 30003,
    "canonical Main Hand search should accept daggers without a dagger-only slot")
local wandFiltered = lists.SearchItems("Test Wand", 20, "ranged")
check(#wandFiltered == 0,
    "slot search must exclude wands from generic ranged results")
local mageWandSearch = lists.SearchItems("Test Wand", 20, "wand", "MAGE", "Alliance")
check(#mageWandSearch == 1 and mageWandSearch[1].itemID == 30006,
    "class-aware wand search should accept wands for Mage")
local warriorWandSearch = lists.SearchItems("Test Wand", 20, "wand", "WARRIOR", "Alliance")
check(#warriorWandSearch == 0,
    "class-aware wand search should reject wands for Warrior")
local invalidSlotSearch, invalidSlotError = lists.SearchItems("Test", 20, "unassigned")
check(#invalidSlotSearch == 0 and invalidSlotError ~= nil,
    "slot search must reject Unassigned as an add target")

-- Portable import/export uses Base64 with checksum verification.
check(lists.SetItemNote(copied.id, 22397, "note | with: delimiters and 100% value – ș") == true,
    "could not set an export test note")
local exported, exportError = lists.ExportList(copied.id)
check(type(exported) == "string" and exportError == nil,
    "custom list should export to a portable text string")
check(exported:match("^FBISL:3:%x%x%x%x%x%x%x%x:[A-Za-z0-9+/=]+$") ~= nil,
    "new exports should use the slot-aware Base64 plus checksum format")

local parsedExport, parseError = lists.ParseExport(exported)
check(parsedExport ~= nil and parseError == nil,
    "valid export text should parse: " .. tostring(parseError))
check(parsedExport.name == "Raid Utility Copy" and parsedExport.class == "DRUID"
    and parsedExport.faction == "Alliance",
    "portable export should preserve list name, class and faction")
check(parsedExport.items[1].note == "note | with: delimiters and 100% value – ș"
    and parsedExport.items[1].slot == "idol",
    "portable export should preserve slot, delimiters, percent signs and UTF-8 text")

-- Wrapped Base64 remains pasteable in clients/editors that insert line breaks.
local header, checksumValue, encodedBody = exported:match("^(FBISL:3:)(%x%x%x%x%x%x%x%x):(.*)$")
local wrappedExport = header .. checksumValue .. ":" .. encodedBody:sub(1, 24)
    .. "\n" .. encodedBody:sub(25)
check(lists.ParseExport(wrappedExport) ~= nil,
    "Base64 line wrapping should not invalidate an otherwise valid export")

-- A syntactically valid but altered checksum must be rejected before importing.
local changedChecksum = (checksumValue:sub(1, 1) == "0" and "1" or "0") .. checksumValue:sub(2)
local corruptedExport = header .. changedChecksum .. ":" .. encodedBody
local checksumResult, checksumError = lists.ParseExport(corruptedExport)
check(checksumResult == nil and tostring(checksumError):find("checksum mismatch", 1, true) ~= nil,
    "tampered payload checksum should be detected")

local invalidBase64 = header .. checksumValue .. ":!" .. encodedBody:sub(2)
check(lists.ParseExport(invalidBase64) == nil,
    "invalid Base64 characters must be rejected")
check(lists.ParseExport("return os.execute('bad')") == nil,
    "import parser must reject executable Lua content")

local imported, importError = lists.ImportList(exported)
check(imported ~= nil, "valid list import failed: " .. tostring(importError))
check(imported.name == "Raid Utility Copy (Imported)" and imported.class == "DRUID"
    and imported.faction == "Alliance" and #imported.items == 1,
    "import should create a non-overwriting copy with the original profile")
check(imported.items[1].itemID == 22397
    and imported.items[1].note == "note | with: delimiters and 100% value – ș"
    and imported.items[1].slot == "idol",
    "import should preserve item IDs, equipment slots and notes")
local importedAgain = assert(lists.ImportList(exported))
check(importedAgain.name == "Raid Utility Copy (Imported 2)",
    "repeated imports should generate unique names instead of overwriting lists")

-- FBISL:2 used checksummed Base64 but did not encode equipment slots.
local legacyV2 = "FBISL:2:f8bd124a:" ..
    "TjpQcmV2aW91cyBGb3JtYXR8QzpEUlVJRHxGOkFsbGlhbmNlfEk6MjIzOTc6b2xkIG5vdGU="
local legacyV2Parsed, legacyV2Error = lists.ParseExport(legacyV2)
check(legacyV2Parsed ~= nil and legacyV2Error == nil
    and legacyV2Parsed.items[1].slot == "unassigned"
    and legacyV2Parsed.items[1].note == "old note",
    "previous FBISL:2 exports should remain importable as Unassigned items")

-- Continue accepting the previous plain-text FBISL:1 format.
local legacyExport = "FBISL:1|N:Legacy List|C:DRUID|F:Alliance|I:22397:legacy note"
local legacyParsed, legacyError = lists.ParseExport(legacyExport)
check(legacyParsed ~= nil and legacyError == nil and legacyParsed.name == "Legacy List"
    and legacyParsed.items[1].note == "legacy note"
    and legacyParsed.items[1].slot == "unassigned",
    "legacy FBISL:1 exports should remain importable as Unassigned items")
check(lists.ParseExport(
    "FBISL:1|N:Duplicate Test|C:DRUID|F:Alliance|I:22397:|I:22397:duplicate"
) == nil, "legacy parser must reject duplicate item IDs")
check(lists.ParseExport(
    "FBISL:1|N:Malformed%|C:DRUID|F:Alliance|I:22397:"
) == nil, "legacy parser must reject malformed percent escapes")
check(lists.ParseExport(
    "FBISL:1|N:Bad UTF-8 %C0%AF|C:DRUID|F:Alliance|I:22397:"
) == nil, "legacy parser must reject invalid UTF-8 sequences")

-- Older saved lists are migrated to canonical positional slots.
local migrationDB = {
    customLists = {
        schemaVersion = 3,
        nextID = 1,
        order = { "legacy-slots" },
        byID = {
            ["legacy-slots"] = {
                name = "Legacy Slots",
                class = "WARRIOR",
                faction = "Alliance",
                items = {
                    { itemID = 30003, slot = "main_hand_dagger" },
                    { itemID = 30004, slot = "one_hand" },
                    { itemID = 30009, slot = "shield" },
                    { itemID = 30005, slot = "weapon" },
                    { itemID = 30007, slot = "relic" },
                },
            },
        },
    },
    alerts = {},
}
check(lists.Initialize(migrationDB) == true, "legacy slot migration should initialize")
local migratedSlots = lists.GetList("legacy-slots").items
check(migratedSlots[1].slot == "main_hand"
    and migratedSlots[2].slot == "main_hand"
    and migratedSlots[3].slot == "off_hand"
    and migratedSlots[4].slot == "two_hand"
    and migratedSlots[5].slot == "unassigned",
    "legacy dagger, one-hand, shield, generic weapon and relic slots must migrate safely")
check(migrationDB.customLists.schemaVersion == 4,
    "canonical equipment slots should upgrade the SavedVariables schema to v4")

print("Custom list data foundation tests passed.")
