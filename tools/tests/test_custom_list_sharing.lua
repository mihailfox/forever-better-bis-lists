-- Lua 5.1 integration test for accepted whisper-based custom-list sharing.
-- Run from the repository root: lua5.1 tools/tests/test_custom_list_sharing.lua

local activePlayer = "Sender"
local clients = {}
local createdFrames = {}
local now = 100
local sentPackets = {}
local chatMessagingLocked = false
local outgoingMessagesRestricted = false
local trialAccount = false
local veteranAccount = false

UnitName = function(unit)
    if unit == "player" then return activePlayer end
end
IsTrialAccount = function() return trialAccount end
IsVeteranTrialAccount = function() return veteranAccount end
UnitFactionGroup = function(unit)
    if unit == "player" then return "Alliance" end
end
GetTime = function() return now end
time = function() return 1700000000 end
GetItemInfo = function() return nil end
C_Item = {
    RequestLoadItemDataByID = function() end,
}
CreateFrame = function()
    local frame = { scripts = {}, events = {} }
    function frame:RegisterEvent(event)
        self.events[event] = true
    end
    function frame:SetScript(script, callback)
        self.scripts[script] = callback
    end
    createdFrames[#createdFrames + 1] = frame
    return frame
end

local function captureAddonMessage(prefix, message, channel, target, logged)
    assert(#message <= 255, "addon message exceeded 255 bytes")
    sentPackets[#sentPackets + 1] = {
        from = activePlayer,
        to = target,
        prefix = prefix,
        message = message,
        channel = channel,
        logged = logged == true,
    }
    local recipient = clients[target]
    if recipient then
        local previous = activePlayer
        activePlayer = target
        recipient.share.OnAddonMessage(prefix, message, channel, previous)
        activePlayer = previous
    end
    return Enum.SendAddonMessageResult.Success
end

Enum = {
    SendAddonMessageResult = {
        Success = 0,
        AddOnMessageLockdown = 11,
        AddonMessageThrottle = 3,
        TargetOffline = 12,
    },
}
C_ChatInfo = {
    RegisterAddonMessagePrefix = function() return true end,
    InChatMessagingLockdown = function() return chatMessagingLocked end,
    AreOutgoingAddonChatMessagesRestricted = function() return outgoingMessagesRestricted end,
    SendAddonMessageLogged = function(prefix, message, channel, target)
        return captureAddonMessage(prefix, message, channel, target, true)
    end,
    SendAddonMessage = function(prefix, message, channel, target)
        return captureAddonMessage(prefix, message, channel, target, false)
    end,
}

local function loadModule(path, ns)
    local chunk, err = loadfile(path)
    assert(chunk, err)
    chunk("ForeverBetterBiSLists", ns)
end

local function check(condition, message)
    assert(condition, message or "assertion failed")
end

local function isValidUTF8(value)
    local index = 1
    while index <= #value do
        local first = value:byte(index)
        local width
        if first < 0x80 then
            width = 1
        elseif first >= 0xC2 and first <= 0xDF then
            width = 2
        elseif first >= 0xE0 and first <= 0xEF then
            width = 3
        elseif first >= 0xF0 and first <= 0xF4 then
            width = 4
        else
            return false
        end

        for offset = 1, width - 1 do
            local continuation = value:byte(index + offset)
            if not continuation or continuation < 0x80 or continuation > 0xBF then
                return false
            end
        end
        index = index + width
    end
    return true
end

local function createClient(name)
    activePlayer = name
    local ns = {}
    loadModule("ForeverBetterBiSLists/ClassProfiles.lua", ns)
    loadModule("ForeverBetterBiSLists/CustomLists.lua", ns)
    local db = { alerts = {} }
    ns.db = db
    check(ns.CustomLists.Initialize(db), "custom list store did not initialize")
    loadModule("ForeverBetterBiSLists/CustomListsShare.lua", ns)
    local client = {
        ns = ns,
        share = ns.CustomListsShare,
        queueFrame = createdFrames[#createdFrames],
        eventFrame = createdFrames[#createdFrames - 1],
    }
    clients[name] = client
    return client
end

local sender = createClient("Sender")
local receiver = createClient("Receiver")
check(sender.eventFrame.events.CHAT_MSG_ADDON_LOGGED == true
    and sender.eventFrame.events.CHAT_MSG_ADDON == true,
    "clients should listen for both logged and legacy addon-message events")

activePlayer = "Sender"
local list = assert(sender.ns.CustomLists.CreateList("Share Test", "WARRIOR", "Alliance"))
local unicodeNote = string.rep("a", 168) .. "ș" .. string.rep("b", 10)
assert(sender.ns.CustomLists.AddItem(list.id, 12345, unicodeNote))
assert(sender.ns.CustomLists.AddItem(list.id, 23456, "another note"))

local promptResponse
local promptOffer
receiver.ns.PromptCustomListShare = function(offer, respond)
    promptOffer = offer
    promptResponse = respond
end

local sent, transferID = sender.share.Send(list.id, "Receiver")
check(sent == true and type(transferID) == "string",
    "sender should be able to issue an in-game share offer")
check(promptOffer and promptOffer.listName == "Share Test" and promptOffer.itemCount == 2,
    "receiver should receive a pending offer with list metadata")
check(promptResponse ~= nil, "receiver should be asked to accept or decline")

activePlayer = "Receiver"
promptResponse(true)
check(receiver.ns.CustomLists.GetAll()[1] == nil,
    "accepting an offer must wait for the transfer payload before importing")

local onUpdate = sender.queueFrame.scripts.OnUpdate
check(type(onUpdate) == "function", "sender should have a throttled transfer queue")
for _ = 1, 8 do
    activePlayer = "Sender"
    onUpdate(sender.queueFrame, 1.1)
end

local importedLists = receiver.ns.CustomLists.GetAll()
check(#importedLists == 1, "receiver should import the shared list after all chunks arrive")
check(importedLists[1].name == "Share Test" and importedLists[1].class == "WARRIOR"
    and importedLists[1].faction == "Alliance",
    "shared list should preserve name, class and faction")
check(#importedLists[1].items == 2
    and importedLists[1].items[1].itemID == 12345
    and importedLists[1].items[1].note == unicodeNote
    and importedLists[1].items[2].itemID == 23456,
    "shared list should preserve item order, IDs and notes")
check(sender.share ~= nil, "sender share module should remain initialized")

-- A second offer can be declined without importing or overwriting anything.
activePlayer = "Sender"
promptResponse = nil
promptOffer = nil
local secondSent = sender.share.Send(list.id, "Receiver")
check(secondSent == true and promptResponse ~= nil,
    "a second share offer should be available after the first transfer completes")
activePlayer = "Receiver"
promptResponse(false)
check(#receiver.ns.CustomLists.GetAll() == 1,
    "declining a share offer must not import a second list")

check(#sentPackets > 0, "sharing should use addon whisper messages")
for _, packet in ipairs(sentPackets) do
    check(packet.prefix == "FBISL" and packet.channel == "WHISPER",
        "all share messages should use the registered private addon prefix over WHISPER")
    check(packet.logged == true,
        "user-generated list data should use the logged addon-message API when available")
    if packet.message:match("^D|") then
        local chunk = packet.message:match("^D|%d+|%d+|(.*)$")
        check(chunk ~= nil and isValidUTF8(chunk),
            "logged transfer chunks must not split UTF-8 characters")
    end
end

-- Older clients without the logged sender should still use the legacy API.
local loggedSender = C_ChatInfo.SendAddonMessageLogged
local beforeLegacyPackets = #sentPackets
C_ChatInfo.SendAddonMessageLogged = nil
promptResponse = nil
promptOffer = nil
activePlayer = "Sender"
local legacySent = sender.share.Send(list.id, "Receiver")
check(legacySent == true and promptResponse ~= nil,
    "legacy addon-message API should remain available as a compatibility fallback")
activePlayer = "Receiver"
promptResponse(false)
check(#sentPackets == beforeLegacyPackets + 2
    and sentPackets[beforeLegacyPackets + 1].logged == false
    and sentPackets[beforeLegacyPackets + 2].logged == false,
    "legacy clients should send and receive through the ordinary addon-message event")
C_ChatInfo.SendAddonMessageLogged = loggedSender

-- Messaging lockdown and realm-level restrictions should fail before sending.
activePlayer = "Sender"
local previousPacketCount = #sentPackets
chatMessagingLocked = true
local lockdownSent, lockdownError = sender.share.Send(list.id, "Receiver")
check(lockdownSent == false and tostring(lockdownError):find("blocked", 1, true) ~= nil,
    "sharing should report the current chat messaging lockdown")
check(#sentPackets == previousPacketCount,
    "chat lockdown should prevent any addon message from being transmitted")
chatMessagingLocked = false

outgoingMessagesRestricted = true
local restrictedSent, restrictedError = sender.share.Send(list.id, "Receiver")
check(restrictedSent == false and tostring(restrictedError):find("restricts", 1, true) ~= nil,
    "sharing should report realm-level outgoing addon-message restrictions")
check(#sentPackets == previousPacketCount,
    "realm-level restrictions should prevent any addon message from being transmitted")
outgoingMessagesRestricted = false

trialAccount = true
local trialSent, trialError = sender.share.Send(list.id, "Receiver")
check(trialSent == false and tostring(trialError):find("Trial accounts", 1, true) ~= nil,
    "trial accounts should receive a clear addon-sharing restriction message")
check(#sentPackets == previousPacketCount,
    "trial account restriction should prevent addon messages from being transmitted")
trialAccount = false

veteranAccount = true
local veteranSent, veteranError = sender.share.Send(list.id, "Receiver")
check(veteranSent == false and tostring(veteranError):find("Veteran accounts", 1, true) ~= nil,
    "veteran accounts should receive a clear addon-sharing restriction message")
check(#sentPackets == previousPacketCount,
    "veteran account restriction should prevent addon messages from being transmitted")
veteranAccount = false

-- Ignore incoming addon-share payloads during chat lockdown.
promptResponse = nil
promptOffer = nil
chatMessagingLocked = true
receiver.eventFrame.scripts.OnEvent(
    receiver.eventFrame, "CHAT_MSG_ADDON_LOGGED", "FBISL",
    "O|998877|1|0|1|0|Blocked", "WHISPER", "Sender"
)
check(promptResponse == nil and promptOffer == nil,
    "incoming addon messages should not be inspected during chat lockdown")
chatMessagingLocked = false

print("Custom list sharing integration tests passed.")
