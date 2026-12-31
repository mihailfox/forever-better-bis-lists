-- In-game custom-list transfer over the addon WHISPER channel.
-- Both players must have this addon installed and enabled. Transfers are explicit:
-- sender offers a list, receiver accepts, then the payload is sent in throttled chunks.

local ADDON, ns = ...
local M = {}

local PREFIX = "FBISL"
local CHUNK_SIZE = 220
local SEND_INTERVAL = 1.10
local MAX_TRANSFER_BYTES = 32768
local MAX_CHUNKS = math.ceil(MAX_TRANSFER_BYTES / (CHUNK_SIZE - 4))
local TIMEOUT_SECONDS = 180

local pendingIncoming = {}
local outgoing
local queue = {}
local queueElapsed = 0
local transferCounter = 0
local eventFrame
local queueFrame

local function now()
    return type(GetTime) == "function" and GetTime() or 0
end

local function trim(value)
    if type(value) ~= "string" then return "" end
    return (value:gsub("^%s+", ""):gsub("%s+$", ""))
end

local function encode(value)
    -- Keep normal text readable in logged addon messages. Escape only the format
    -- delimiters, percent signs and control characters that could corrupt the record.
    local text = tostring(value or "")
    text = text:gsub("([%%|:])", function(character)
        return string.format("%%%02X", string.byte(character))
    end)
    return (text:gsub("(%c)", function(character)
        return string.format("%%%02X", string.byte(character))
    end))
end

local function decode(value)
    if type(value) ~= "string" then return nil end
    local invalid = value:gsub("%%[%x][%x]", "")
    if invalid:find("%", 1, true) then return nil end
    return (value:gsub("%%(%x%x)", function(hex)
        return string.char(tonumber(hex, 16))
    end))
end

local function checksum(value)
    local result = 0
    for index = 1, #value do
        result = (result * 31 + string.byte(value, index)) % 2147483647
    end
    return result
end

local function playerName()
    if type(UnitName) == "function" then
        local name = UnitName("player")
        if type(name) == "string" then return name end
    end
    return nil
end

local function notify(message, isError)
    if type(ns.OnCustomListShareStatus) == "function" then
        ns.OnCustomListShareStatus(message, isError == true)
    elseif type(print) == "function" then
        print("|cffffd100BiS Lists|r " .. tostring(message))
    end
end

local function sendPacket(target, message)
    if type(IsTrialAccount) == "function" then
        local ok, restricted = pcall(IsTrialAccount)
        if ok and restricted == true then
            return false, "Trial accounts cannot send addon messages in WoW: Forever; use Export/Import instead"
        end
    end
    if type(IsVeteranTrialAccount) == "function" then
        local ok, restricted = pcall(IsVeteranTrialAccount)
        if ok and restricted == true then
            return false, "Veteran accounts cannot send addon messages in WoW: Forever; use Export/Import instead"
        end
    end

    if type(message) ~= "string" or #message > 255 then
        return false, "share packet exceeds the 255-byte addon-message limit"
    end

    if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
        local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
        if ok and locked == true then
            return false, "addon messaging is blocked in this instance or encounter; use Export/Import instead"
        end
    end

    if C_ChatInfo and type(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted) == "function" then
        local ok, restricted = pcall(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
        if ok and restricted == true then
            return false, "this realm currently restricts outgoing addon messages; use Export/Import instead"
        end
    end

    local sender
    if C_ChatInfo and type(C_ChatInfo.SendAddonMessageLogged) == "function" then
        -- Custom list names and notes are user-generated text. Forever exposes this
        -- logged transport so recipients can report abusive addon messages.
        sender = C_ChatInfo.SendAddonMessageLogged
    elseif C_ChatInfo and type(C_ChatInfo.SendAddonMessage) == "function" then
        -- Compatibility fallback for clients predating the logged API.
        sender = C_ChatInfo.SendAddonMessage
    elseif type(SendAddonMessage) == "function" then
        sender = SendAddonMessage
    else
        return false, "this game client does not expose the addon-message API"
    end

    local ok, result = pcall(sender, PREFIX, message, "WHISPER", target)
    if not ok then
        return false, tostring(result)
    end

    local sendResults = Enum and Enum.SendAddonMessageResult
    local successValue = sendResults and sendResults.Success
    if successValue ~= nil and result ~= successValue then
        if sendResults.AddOnMessageLockdown ~= nil and result == sendResults.AddOnMessageLockdown then
            return false, "addon messaging is blocked here; use Export/Import instead"
        elseif sendResults.AddonMessageThrottle ~= nil and result == sendResults.AddonMessageThrottle then
            return false, "addon messages are being throttled; wait before trying again"
        elseif sendResults.TargetOffline ~= nil and result == sendResults.TargetOffline then
            return false, "the recipient is offline or unavailable for whispers"
        elseif sendResults.InvalidPrefix ~= nil and result == sendResults.InvalidPrefix then
            return false, "the addon message prefix was rejected by the client"
        elseif sendResults.InvalidMessage ~= nil and result == sendResults.InvalidMessage then
            return false, "the addon message contains unsupported text"
        end
        return false, "the game client rejected the addon message (account restrictions or throttling may apply)"
    end
    if result == false then
        return false, "the game client rejected the addon message"
    end
    return true
end

local function newTransferID()
    transferCounter = (transferCounter + 1) % 100
    local stamp = type(time) == "function" and time() or math.floor(now() * 1000)
    return tostring(stamp) .. string.format("%02d", transferCounter)
end

local function normalizeTarget(target)
    target = trim(target)
    if target == "" then return nil, "enter the recipient's character name" end
    if #target > 64 or target:find("[|%c]") then
        return nil, "recipient name contains invalid characters"
    end
    local ownName = playerName()
    if ownName and target:lower() == ownName:lower() then
        return nil, "select another player, not your own character"
    end
    return target
end

local function chunkEnd(data, first)
    local last = math.min(first + CHUNK_SIZE - 1, #data)
    if last >= #data then return last end

    local byte = data:byte(last)
    if byte and byte >= 0x80 and byte <= 0xBF then
        -- Back up over UTF-8 continuation bytes, then exclude the leading byte.
        while last >= first do
            byte = data:byte(last)
            if not byte or byte < 0x80 or byte > 0xBF then break end
            last = last - 1
        end
        byte = last >= first and data:byte(last) or nil
        if byte and byte >= 0xC2 and byte <= 0xF4 then
            last = last - 1
        end
    elseif byte and byte >= 0xC2 and byte <= 0xF4 then
        -- The chunk would otherwise end directly after a UTF-8 leading byte.
        last = last - 1
    end
    return last
end

local function countChunks(data)
    local count, first = 0, 1
    while first <= #data do
        local last = chunkEnd(data, first)
        if last < first then return nil end
        count = count + 1
        first = last + 1
    end
    return count
end

local function startChunkQueue(target, transferID, data)
    local total = countChunks(data)
    if not total or total < 1 or total > MAX_CHUNKS then
        return false, "list requires too many message chunks"
    end

    queue = {}
    local first = 1
    local sequence = 0
    while first <= #data do
        local last = chunkEnd(data, first)
        if last < first then
            return false, "could not split list data at a UTF-8 character boundary"
        end
        sequence = sequence + 1
        local chunk = data:sub(first, last)
        local packet = ("D|%s|%d|%s"):format(transferID, sequence, chunk)
        if #packet > 255 then
            return false, "share packet exceeds the game client's message limit"
        end
        queue[#queue + 1] = packet
        first = last + 1
    end

    queue[#queue + 1] = "E|" .. transferID
    outgoing.status = "sending"
    outgoing.created = now()
    outgoing.totalChunks = total
    outgoing.nextTarget = target
    queueElapsed = 0
    return true
end

local function sendReply(target, packet)
    local ok, err = sendPacket(target, packet)
    if not ok then notify("Could not reply to list share: " .. tostring(err), true) end
    return ok
end

local function finishIncoming(transferID, transfer)
    local pieces = {}
    for sequence = 1, transfer.totalChunks do
        if not transfer.chunks[sequence] then return end
        pieces[#pieces + 1] = transfer.chunks[sequence]
    end
    local data = table.concat(pieces)
    if #data ~= transfer.bytes or checksum(data) ~= transfer.checksum then
        sendReply(transfer.sender, "K|" .. transferID .. "|ERR|" .. encode("transfer integrity check failed"))
        pendingIncoming[transferID] = nil
        notify("Received list data failed its integrity check.", true)
        return
    end

    local parsed, parseError = ns.CustomLists.ParseExport(data)
    if not parsed then
        sendReply(transfer.sender, "K|" .. transferID .. "|ERR|" .. encode(parseError or "invalid list"))
        pendingIncoming[transferID] = nil
        notify("Received list could not be imported: " .. tostring(parseError), true)
        return
    end
    if parsed.name ~= transfer.listName or #parsed.items ~= transfer.itemCount then
        sendReply(transfer.sender, "K|" .. transferID .. "|ERR|" .. encode("list metadata did not match the offer"))
        pendingIncoming[transferID] = nil
        notify("Received list did not match its share offer.", true)
        return
    end

    local imported, importError = ns.CustomLists.ImportList(data)
    pendingIncoming[transferID] = nil
    if not imported then
        sendReply(transfer.sender, "K|" .. transferID .. "|ERR|" .. encode(importError or "import failed"))
        notify("Could not import shared list: " .. tostring(importError), true)
        return
    end

    sendReply(transfer.sender, "K|" .. transferID .. "|OK|" .. encode(imported.name))
    notify(("Imported \"%s\" from %s."):format(imported.name, transfer.sender))
end

function M.Respond(transferID, accepted)
    local offer = pendingIncoming[transferID]
    if not offer then return false, "share offer expired" end

    if not accepted then
        sendReply(offer.sender, "R|" .. transferID)
        pendingIncoming[transferID] = nil
        notify("Share offer declined.")
        return true
    end

    offer.accepted = true
    offer.chunks = {}
    offer.received = 0
    offer.created = now()
    local ok, err = sendReply(offer.sender, "A|" .. transferID)
    if not ok then
        pendingIncoming[transferID] = nil
        return false, err
    end
    notify("Accepted share offer. Receiving list data.")
    return true
end

function M.Send(listID, target)
    if outgoing then return false, "another list transfer is already in progress" end
    if not ns.CustomLists then return false, "custom lists are unavailable" end

    local recipient, targetError = normalizeTarget(target)
    if not recipient then return false, targetError end

    local list = ns.CustomLists.GetList(listID)
    if not list then return false, "select a list before sharing" end

    local data, exportError = ns.CustomLists.ExportList(listID)
    if not data then return false, exportError end
    if #data > MAX_TRANSFER_BYTES then
        return false, "list is too large for in-game sharing; use Export/Import instead"
    end

    local total = countChunks(data)
    if not total or total < 1 or total > MAX_CHUNKS then
        return false, "list exceeds the in-game transfer limit"
    end

    local transferID = newTransferID()
    local offer = ("O|%s|%d|%d|%d|%d|%s"):format(
        transferID, #data, checksum(data), total, #list.items, encode(list.name)
    )
    local sent, sendError = sendPacket(recipient, offer)
    if not sent then
        return false, tostring(sendError) ..
            ". Both players need the addon; trial/veteran accounts may be blocked from sending addon messages."
    end

    outgoing = {
        id = transferID,
        target = recipient,
        listName = list.name,
        data = data,
        checksum = checksum(data),
        bytes = #data,
        status = "offered",
        created = now(),
    }
    notify(("Share offer sent to %s."):format(recipient))
    return true, transferID
end

function M.OnAddonMessage(prefix, message, channel, sender)
    if prefix ~= PREFIX or channel ~= "WHISPER" or type(message) ~= "string"
        or type(sender) ~= "string" then
        return
    end
    if #message > 255 then return end

    local command = message:match("^([A-Z])|")
    local transferID = message:match("^[A-Z]|(%d+)")
    if not command or not transferID then return end

    if command == "O" then
        local bytes, expectedChecksum, total, itemCount, encodedName =
            message:match("^O|%d+|(%d+)|(%d+)|(%d+)|(%d+)|(.*)$")
        bytes, expectedChecksum, total, itemCount =
            tonumber(bytes), tonumber(expectedChecksum), tonumber(total), tonumber(itemCount)
        local listName = decode(encodedName)
        if not bytes or bytes < 1 or bytes > MAX_TRANSFER_BYTES
            or not expectedChecksum or expectedChecksum < 0
            or not total or total < 1 or total > MAX_CHUNKS
            or not itemCount or itemCount < 0 or itemCount > 500
            or total < math.ceil(bytes / CHUNK_SIZE)
            or total > math.ceil(bytes / (CHUNK_SIZE - 4))
            or not listName or listName == "" or #listName > 48 then
            return
        end
        if pendingIncoming[transferID] then return end

        local pendingCount = 0
        for _ in pairs(pendingIncoming) do pendingCount = pendingCount + 1 end
        if pendingCount >= 3 then return end

        local offer = {
            id = transferID,
            sender = sender,
            bytes = bytes,
            checksum = expectedChecksum,
            totalChunks = total,
            listName = listName,
            itemCount = itemCount,
            created = now(),
        }
        pendingIncoming[transferID] = offer
        if type(ns.PromptCustomListShare) == "function" then
            ns.PromptCustomListShare(offer, function(accepted)
                M.Respond(transferID, accepted == true)
            end)
        else
            notify(("Share offer from %s for \"%s\" is waiting for a decision."):format(sender, listName))
        end
        return
    end

    if command == "A" then
        if not outgoing or outgoing.id ~= transferID
            or outgoing.target:lower() ~= sender:lower()
            or outgoing.status ~= "offered" then
            return
        end
        local ok, err = startChunkQueue(outgoing.target, transferID, outgoing.data)
        if not ok then
            outgoing = nil
            notify("Could not start list transfer: " .. tostring(err), true)
        else
            notify("Recipient accepted. Sending list data in throttled chunks.")
        end
        return
    end

    if command == "R" then
        if outgoing and outgoing.id == transferID
            and outgoing.target:lower() == sender:lower() then
            outgoing = nil
            queue = {}
            notify(sender .. " declined the list share.")
        end
        return
    end

    if command == "D" then
        local sequence, chunk = message:match("^D|%d+|(%d+)|(.*)$")
        sequence = tonumber(sequence)
        local transfer = pendingIncoming[transferID]
        if not transfer or not transfer.accepted or transfer.sender:lower() ~= sender:lower()
            or not sequence or sequence < 1 or sequence > transfer.totalChunks
            or type(chunk) ~= "string" or #chunk > CHUNK_SIZE then
            return
        end
        if not transfer.chunks[sequence] then
            transfer.chunks[sequence] = chunk
            transfer.received = transfer.received + 1
        end
        transfer.created = now()
        if transfer.ended and transfer.received == transfer.totalChunks then
            finishIncoming(transferID, transfer)
        end
        return
    end

    if command == "E" then
        local transfer = pendingIncoming[transferID]
        if not transfer or transfer.sender:lower() ~= sender:lower() then return end
        transfer.ended = true
        transfer.created = now()
        if transfer.received == transfer.totalChunks then
            finishIncoming(transferID, transfer)
        end
        return
    end

    if command == "K" then
        if not outgoing or outgoing.id ~= transferID
            or outgoing.target:lower() ~= sender:lower() then
            return
        end
        local status, detail = message:match("^K|%d+|([A-Z]+)|(.*)$")
        if status == "OK" then
            notify(("Shared \"%s\" successfully with %s."):format(outgoing.listName, sender))
        else
            notify(("Share with %s failed: %s"):format(sender, decode(detail) or "unknown error"), true)
        end
        outgoing = nil
        queue = {}
        return
    end
end

local function registerPrefix()
    local register
    if C_ChatInfo and type(C_ChatInfo.RegisterAddonMessagePrefix) == "function" then
        register = C_ChatInfo.RegisterAddonMessagePrefix
    elseif type(RegisterAddonMessagePrefix) == "function" then
        register = RegisterAddonMessagePrefix
    end
    if register then pcall(register, PREFIX) end
end

if type(CreateFrame) == "function" then
    eventFrame = CreateFrame("Frame")
    eventFrame:RegisterEvent("CHAT_MSG_ADDON")
    -- Logged addon messages were added in Forever 1.60.1. Keep registration
    -- protected so older clients can still use the legacy fallback.
    pcall(eventFrame.RegisterEvent, eventFrame, "CHAT_MSG_ADDON_LOGGED")
    eventFrame:SetScript("OnEvent", function(_, _, prefix, message, channel, sender)
        -- Chat payload fields can be restricted/secret during chat lockdown. Ignore
        -- addon-share traffic until the client allows chat messaging again.
        if C_ChatInfo and type(C_ChatInfo.InChatMessagingLockdown) == "function" then
            local ok, locked = pcall(C_ChatInfo.InChatMessagingLockdown)
            if ok and locked == true then return end
        end
        M.OnAddonMessage(prefix, message, channel, sender)
    end)

    queueFrame = CreateFrame("Frame")
    queueFrame:SetScript("OnUpdate", function(self, elapsed)
        local timestamp = now()
        for id, offer in pairs(pendingIncoming) do
            if timestamp - offer.created > TIMEOUT_SECONDS then
                pendingIncoming[id] = nil
                notify("A custom-list share offer expired.")
            end
        end
        if outgoing and timestamp - outgoing.created > TIMEOUT_SECONDS then
            outgoing = nil
            queue = {}
            queueElapsed = 0
            notify("Custom-list sharing timed out.", true)
        end

        if #queue == 0 then return end
        queueElapsed = queueElapsed + elapsed
        if queueElapsed < SEND_INTERVAL then return end
        queueElapsed = 0

        local packet = table.remove(queue, 1)
        if not packet then
            if outgoing then
                outgoing.status = "awaiting-confirmation"
                outgoing.created = now()
                notify("List data sent. Waiting for the recipient's confirmation.")
            end
            return
        end

        if not outgoing then
            queue = {}
            return
        end
        local target = outgoing.target
        local sent, sendError = sendPacket(target, packet)
        if not sent then
            queue = {}
            outgoing = nil
            notify("List transfer stopped: " .. tostring(sendError), true)
        elseif outgoing then
            outgoing.created = now()
            if #queue == 0 then
                outgoing.status = "awaiting-confirmation"
                notify("List data sent. Waiting for the recipient's confirmation.")
            end
        end
    end)
end

registerPrefix()

M.PREFIX = PREFIX
M.MAX_TRANSFER_BYTES = MAX_TRANSFER_BYTES
M.OnAddonMessage = M.OnAddonMessage
ns.CustomListsShare = M
