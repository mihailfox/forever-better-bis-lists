-- Lua 5.1 regression test for first-use notification defaults.
-- Run from the repository root: lua5.1 tools/tests/test_alert_defaults.lua

local function initializeAddon(savedVariables)
    local createdFrames = {}

    CreateFrame = function(_, name, parent)
        local frame = {
            name = name,
            parent = parent,
            events = {},
            scripts = {},
        }

        function frame:RegisterEvent(event)
            self.events[event] = true
        end

        function frame:SetScript(script, callback)
            self.scripts[script] = callback
        end

        createdFrames[#createdFrames + 1] = frame
        return frame
    end

    UnitFactionGroup = function() return "Alliance" end
    UnitClass = function() return "Mage", "MAGE" end
    UnitGUID = function() return "Player-Notification-Defaults-Test" end
    UnitName = function() return "NotificationTester" end
    GetRealmName = function() return "Test Realm" end

    SlashCmdList = {}
    ForeverBetterBiSListsDB = savedVariables

    local ns = {
        data = {
            specs = {},
            items = {},
            turnins = {},
        },
    }

    local chunk, err = loadfile("ForeverBetterBiSLists/Core.lua")
    assert(chunk, err)
    chunk("ForeverBetterBiSLists", ns)

    local initialized = false
    for _, frame in ipairs(createdFrames) do
        if frame.events.PLAYER_LOGIN then
            assert(type(frame.scripts.OnEvent) == "function",
                "PLAYER_LOGIN handler should be registered")
            frame.scripts.OnEvent(frame, "PLAYER_LOGIN")
            initialized = true
            break
        end
    end

    assert(initialized, "addon should register its PLAYER_LOGIN initialization")
    return savedVariables, ns
end

-- A brand-new SavedVariables table has no notification preference yet.
local freshDB = initializeAddon({})
assert(freshDB.alerts.enabled == true,
    "notifications should be enabled by default on first addon use")
assert(freshDB.alerts.drops == true,
    "loot-drop notifications should remain enabled by default")
assert(freshDB.alerts.questRewards == true,
    "quest-reward notifications should remain enabled by default")

-- An existing user's explicit opt-out must not be overwritten by the new default.
local optedOutDB = initializeAddon({
    alerts = {
        enabled = false,
    },
})
assert(optedOutDB.alerts.enabled == false,
    "an existing explicit notification opt-out must be preserved")

-- Existing enabled preferences must also remain unchanged.
local optedInDB = initializeAddon({
    alerts = {
        enabled = true,
    },
})
assert(optedInDB.alerts.enabled == true,
    "an existing enabled notification preference must be preserved")

print("Notification default integration tests passed.")
