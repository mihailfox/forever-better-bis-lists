-- Lua 5.1 integration tests for custom-list alert and tooltip matching.
-- Run from the repository root: lua5.1 tools/tests/test_custom_list_alerts.lua

local ns = {}
local itemData = {}
local requestedItemIDs = {}
local now = 100
local visualAlerts = {}
local soundCount = 0

UnitFactionGroup = function() return "Alliance" end
GetTime = function() return now end
GetItemInfo = function(itemID)
    local values = itemData[itemID]
    if not values then return nil end
    return unpack(values)
end
CreateFrame = function()
    return {
        RegisterEvent = function() end,
        SetScript = function() end,
    }
end
C_Item = {
    RequestLoadItemDataByID = function(itemID)
        requestedItemIDs[itemID] = true
    end,
}
SlashCmdList = {}

local function loadModule(path)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk("ForeverBetterBiSLists", ns)
end

local function check(condition, message)
    assert(condition, message or "assertion failed")
end

ns.data = {
    specs = {
        {
            class = "MAGE",
            key = "mage-frost",
            name = "Frost",
            slots = {
                {
                    label = "Head",
                    rows = {
                        {
                            items = { { 20001 } },
                            rank = "BiS",
                            src = { { "Test guide" } },
                            phase = 0,
                        },
                    },
                },
            },
        },
    },
    items = {
        [20001] = { n = "Sought Item", q = 3, i = "INV_Misc_Gem_Amethyst_02" },
    },
    turnins = {
        [9000] = { 20001 },
    },
}

loadModule("ForeverBetterBiSLists/ClassProfiles.lua")
loadModule("ForeverBetterBiSLists/CustomLists.lua")
loadModule("ForeverBetterBiSLists/Core.lua")

ns.playerClass = "MAGE"
local db = {
    phase = 0,
    alerts = {
        enabled = true,
        drops = true,
        questRewards = true,
        visual = true,
        audio = true,
        selectionMode = "custom",
        classes = {},
        specs = { ["mage-frost"] = true },
        customListIDs = {},
    },
}
ns.db = db
check(ns.CustomLists.Initialize(db) == true, "custom list store should initialize")

local druidList = assert(ns.CustomLists.CreateList("Raid Utility", "DRUID", "Alliance"))
assert(ns.CustomLists.AddItem(druidList.id, 20001, "healing set"))
assert(ns.CustomLists.SetNotificationEnabled(druidList.id, true))

local mageList = assert(ns.CustomLists.CreateList("Caster Extras", "MAGE", "Horde"))
assert(ns.CustomLists.AddItem(mageList.id, 20001, "optional alternative"))
assert(ns.CustomLists.SetNotificationEnabled(mageList.id, true))

-- The item has one built-in BiS match and two selected custom-list memberships.
check(ns.customListAlertIndex[20001] ~= nil
    and #ns.customListAlertIndex[20001] == 2,
    "selected custom lists should aggregate duplicate item memberships")
check(ns.customTooltipIndex[20001] ~= nil
    and #ns.customTooltipIndex[20001] == 2,
    "selected custom list memberships should also be in the tooltip index")

local itemName, matches = ns.GetItemAlertMatches(20001)
check(itemName == "Sought Item", "alert matching should use the generated item name")
check(#matches == 3, "BiS and both custom-list matches should form one combined alert")
check(matches[1]:find("Mage Frost - Head", 1, true) ~= nil,
    "built-in BiS target should be represented in the combined alert")
check(matches[2]:find("Raid Utility", 1, true) ~= nil
    and matches[2]:find("Alliance", 1, true) ~= nil
    and matches[2]:find("healing set", 1, true) ~= nil,
    "custom match should preserve list, faction and note context")
check(matches[3]:find("Caster Extras", 1, true) ~= nil,
    "second custom list should also be represented")

-- A token/source item should match the custom list that contains its result item.
check(ns.customListAlertIndex[9000] ~= nil
    and #ns.customListAlertIndex[9000] == 2,
    "selected custom-list results should add every selected list membership to turn-in alerts")
check(ns.customTooltipIndex[9000] ~= nil
    and ns.customTooltipIndex[9000][1].resultName == "Sought Item",
    "turn-in/source tooltips should identify the selected custom-list result")
local _, tokenMatches = ns.GetItemAlertMatches(9000)
local foundTurnInMatch = false
for _, label in ipairs(tokenMatches or {}) do
    if label:find("turn-in for Sought Item", 1, true) then
        foundTurnInMatch = true
        break
    end
end
check(foundTurnInMatch, "turn-in alert should identify the resulting custom-list item")

ns.ShowItemAlert = function(id, name, alertMatches, source, force, metadata)
    visualAlerts[#visualAlerts + 1] = {
        id = id,
        name = name,
        matches = alertMatches,
        source = source,
        metadata = metadata,
    }
end
ns.PlayAlertSound = function()
    soundCount = soundCount + 1
end

-- Different event identifiers for the same item/source are deduplicated.
ns.NotifyItem(20001, "drop", "roll:one")
ns.NotifyItem(20001, "drop", "roll:two")
check(#visualAlerts == 1, "same item/source should produce one alert during the dedup window")
check(soundCount == 1, "deduplicated events should not play duplicate sounds")
check(#visualAlerts[1].matches == 3,
    "the single alert should retain all BiS and custom list memberships")

-- Quest and group-loot sources remain independently configurable.
ns.NotifyItem(20001, "quest", "quest:one")
check(#visualAlerts == 2, "quest reward matching should still use the combined index")
db.alerts.questRewards = false
ns.NotifyItem(20001, "quest", "quest:two")
check(#visualAlerts == 2, "disabled quest rewards should suppress quest alerts")
db.alerts.questRewards = true

-- An unselected list must never participate in the notification index.
local unselected = assert(ns.CustomLists.CreateList("Unselected", "HUNTER", "Horde"))
assert(ns.CustomLists.AddItem(unselected.id, 29998))
ns.BuildAlertIndex()
check(ns.customListAlertIndex[29998] == nil,
    "unselected custom lists must not contribute alert matches")
ns.NotifyItem(29998, "drop", "roll:unselected")
check(#visualAlerts == 2, "unselected list items must not trigger notifications")

-- Pending metadata should update an alert only while a matching target remains selected.
local asyncList = assert(ns.CustomLists.CreateList("Async List", "DRUID"))
assert(ns.CustomLists.AddItem(asyncList.id, 30000))
assert(ns.CustomLists.SetNotificationEnabled(asyncList.id, true))
ns.NotifyItem(30000, "drop", "roll:async-stale")
check(requestedItemIDs[30000] == true, "custom-only item metadata should be requested")
check(#visualAlerts == 3 and visualAlerts[3].name == "Item 30000",
    "an unresolved custom-only item should initially have a placeholder alert")

assert(ns.CustomLists.SetNotificationEnabled(asyncList.id, false))
itemData[30000] = {
    "Resolved But Deselected", "|Hitem:30000|h[Resolved But Deselected]|h", 2, 40, 30,
    "Armor", "Cloth", 1, "INVTYPE_CHEST", 456, 1, 4, 1,
}
ns.CustomLists.OnItemInfoReceived(30000, true)
check(#visualAlerts == 3,
    "late metadata must not update an alert after its only matching list was deselected")

-- When the list remains selected, the pending popup should refresh with the real item data.
local asyncActive = assert(ns.CustomLists.CreateList("Async Active", "HUNTER", "Alliance"))
assert(ns.CustomLists.AddItem(asyncActive.id, 30001))
assert(ns.CustomLists.SetNotificationEnabled(asyncActive.id, true))
ns.NotifyItem(30001, "drop", "roll:async-active")
check(#visualAlerts == 4 and visualAlerts[4].name == "Item 30001",
    "pending item should show an unresolved placeholder before metadata arrives")
itemData[30001] = {
    "Resolved Active Item", "|Hitem:30001|h[Resolved Active Item]|h", 3, 60, 40,
    "Weapon", "Bows", 2, "INVTYPE_RANGED", 123, 1, 2, 2,
}
ns.CustomLists.OnItemInfoReceived(30001, true)
check(#visualAlerts == 5 and visualAlerts[5].name == "Resolved Active Item",
    "metadata callback should refresh the visible alert when the list is still selected")
check(visualAlerts[5].metadata and visualAlerts[5].metadata.name == "Resolved Active Item",
    "resolved item metadata should be passed through to the alert renderer")

print("Custom list alert integration tests passed.")
