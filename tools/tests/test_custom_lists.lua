-- Lua 5.1 tests for the Custom Item Lists data foundation.
-- Run from the repository root: lua5.1 tools/tests/test_custom_lists.lua

local ns = {}
local itemData = {}
local requestedItemID

GetItemInfo = function(itemID)
    local values = itemData[itemID]
    if not values then return nil end
    return unpack(values)
end

C_Item = {
    RequestLoadItemDataByID = function(itemID)
        requestedItemID = itemID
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

-- Race-specific starting skills and race-sensitive summaries.
check(profiles.GetWeaponStatus("WARRIOR", "Night Elf", "daggers") == "available",
    "Night Elf Warriors start with Daggers")
check(profiles.GetWeaponStatus("HUNTER", "Tauren", "guns") == "available",
    "Tauren Hunters start with Guns")
check(profiles.NormalizeRace("HUNTER", "Human") == "Human",
    "Human should be a selectable Hunter race profile")
check(profiles.GetWeaponStatus("HUNTER", "Human", "bows") == "unsupported",
    "Human Hunters cannot use Bows in the published race matrix")
check(profiles.GetWeaponStatus("HUNTER", "Human", "crossbows") == "trainable",
    "Human Hunters can train Crossbows")
check(profiles.GetWeaponStatus("WARRIOR", "Troll", "one_hand_swords") == "trainable",
    "Troll Warriors train rather than start with One-Handed Swords")
check(profiles.GetWeaponStatus("WARRIOR", "Troll", "daggers") == "available",
    "Troll Warriors start with Daggers")
check(profiles.GetWeaponStatus("WARRIOR", "Troll", "thrown") == "available",
    "Troll Warriors start with Thrown weapons")
check(profiles.GetWeaponStatus("HUNTER", "Orc", "bows") == "available",
    "Orc Hunters start with Bows")
check(profiles.GetWeaponStatus("DRUID", "Tauren", "one_hand_maces") == "available",
    "Tauren Druids start with one-handed Maces")
check(profiles.GetWeaponStatus("DRUID", "Night Elf", "one_hand_maces") == "trainable",
    "Night Elf Druids train one-handed Maces")
check(profiles.GetWeaponStatus("WARRIOR", nil, "daggers") == "race_dependent",
    "Warrior Dagger status should indicate racial variation")

check(profiles.HasRaceOptions("WARRIOR") and profiles.HasRaceOptions("HUNTER")
    and profiles.HasRaceOptions("DRUID"),
    "race refinements should be available for classes with documented weapon differences")
check(not profiles.HasRaceOptions("MAGE") and not profiles.HasRaceOptions("PALADIN")
    and not profiles.HasRaceOptions("PRIEST") and not profiles.HasRaceOptions("ROGUE")
    and not profiles.HasRaceOptions("SHAMAN") and not profiles.HasRaceOptions("WARLOCK"),
    "classes without documented race-specific weapon differences should not expose race refinement")
check(profiles.NormalizeRace("WARRIOR", " night elf ") == "Night Elf",
    "race normalization should trim whitespace and ignore casing")
check(profiles.NormalizeRace("MAGE", "Human") == nil,
    "race normalization should reject refinement for a class without race options")

-- Class-specific relics are not ordinary ranged weapons.
check(druid.relic and druid.relic.key == "idol" and druid.relic.label == "Idol",
    "Druid profile must expose Idols")
check(paladin.relic and paladin.relic.key == "libram" and paladin.relic.label == "Libram",
    "Paladin profile must expose Librams")
check(shaman.relic and shaman.relic.key == "totem" and shaman.relic.label == "Totem",
    "Shaman profile must expose Totems")

local status, _, classified = profiles.EvaluateItem("DRUID", "Night Elf", {
    classID = 4, subClassID = 8, equipLoc = "INVTYPE_RELIC",
})
check(status == "available" and classified.category == "relic" and classified.relicKey == "idol",
    "Druid Idol should evaluate as a supported relic")
status = profiles.EvaluateItem("PALADIN", "Human", {
    classID = 4, subClassID = 8, equipLoc = "INVTYPE_RELIC",
})
check(status == "unsupported", "Paladins should not accept Druid Idols as Librams")

status = profiles.EvaluateItem("SHAMAN", "Orc", {
    classID = 4, subClassID = 6, equipLoc = "INVTYPE_SHIELD",
})
check(status == "available", "Shamans can use shields")
status = profiles.EvaluateItem("HUNTER", "Tauren", {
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
status = profiles.EvaluateItem("HUNTER", "Orc", item)
check(status == "available", "Orc Hunter should have the default Bow skill")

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

db.customLists.byID["legacy-mage"] = {
    name = "Legacy Mage",
    class = "MAGE",
    race = "Human",
    items = {},
}
db.customLists.order[#db.customLists.order + 1] = "legacy-mage"
check(lists.Initialize(db) == true, "legacy race refinement cleanup should initialize")
check(lists.GetList("legacy-mage").race == nil,
    "legacy race values should be removed from classes without race-dependent weapon profiles")

local created, err = lists.CreateList("Raid Utility", "DRUID", "Night Elf")
check(created ~= nil, "list creation failed: " .. tostring(err))

local invalidRaceList, invalidRaceError = lists.CreateList("Mage Utility", "MAGE", "Human")
check(invalidRaceList == nil and invalidRaceError ~= nil,
    "classes without race-dependent weapon profiles must reject race selection")
check(created.id == "custom-000002", "new list should get the next stable ID")
local duplicateName, duplicateError = lists.CreateList("raid utility", "DRUID")
check(duplicateName == nil and duplicateError ~= nil, "duplicate names within a class must be rejected")

local raceFreeMage = lists.CreateList("Mage List", "MAGE")
check(raceFreeMage ~= nil, "class lists without race refinement should still be creatable")
local rejectedRace, rejectedRaceError = lists.SetListProfile(raceFreeMage.id, "MAGE", "Human")
check(rejectedRace == false and rejectedRaceError ~= nil,
    "profile edits must reject irrelevant race refinements")
check(lists.GetList(raceFreeMage.id).race == nil,
    "rejected race refinements must not be stored")
local sameNameOtherClass = lists.CreateList("Raid Utility", "MAGE")
check(sameNameOtherClass ~= nil, "the same name may be reused for another class")

local added = lists.AddItem(created.id,
    "|cffa335ee|Hitem:22397::::::::60:::::|h[Idol of Rejuvenation]|h|r",
    "  healing set  ")
check(added and added.itemID == 22397 and added.note == "healing set",
    "hyperlink item parsing or note normalization failed")
check(lists.AddItem(created.id, 22397) == nil, "duplicate items in one list must be rejected")
check(lists.AddItem(created.id, "not an item") == nil, "invalid item input must be rejected")
check(lists.AddItem(created.id, "22400") ~= nil, "numeric item ID strings should be accepted")
check(lists.MoveItem(created.id, 22397, 2) == true, "item reorder failed")
local reordered = lists.GetList(created.id)
check(reordered.items[2].itemID == 22397, "reorder did not preserve the requested order")
check(lists.SetItemNote(created.id, 22397, "Updated note") == true, "note update failed")
check(lists.GetList(created.id).items[2].note == "Updated note", "note update was not persisted")
check(lists.RemoveItem(created.id, "item:22400") == true, "item removal failed")

local copied = lists.DuplicateList(created.id, "Raid Utility Copy")
check(copied and #copied.items == 1 and copied.class == "DRUID", "list duplication failed")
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
check(selectedIndex[22397][1].race == "Night Elf"
    and selectedIndex[22397][1].note == "Updated note",
    "selected index should retain race and note context")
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
lists.OnItemInfoReceived(5678, true)
check(callbackMetadata and callbackMetadata.name == "Pending Item",
    "item load callback did not receive resolved metadata")
check(callbackError == nil, "successful metadata resolution should not return an error")

-- Re-initializing from the same SavedVariables table preserves the user data.
check(lists.Initialize(db) == true, "reinitialization failed")
check(lists.GetList("custom-000001") ~= nil, "existing list did not survive reinitialization")
check(lists.GetList(copied.id) ~= nil, "duplicated list did not survive reinitialization")

print("Custom list data foundation tests passed.")
