-- Validate the committed/generated Data.lua without making any network requests.
-- Run: lua5.1 tools/validate_data.lua [path/to/Data.lua]

local path = arg[1] or "ForeverBetterBiSLists/Data.lua"
local ns = {}
local chunk, loadError = loadfile(path)
if not chunk then
    io.stderr:write("Unable to load " .. path .. ": " .. tostring(loadError) .. "\n")
    os.exit(1)
end

local loaded, runtimeError = pcall(chunk, "ForeverBetterBiSLists", ns)
if not loaded then
    io.stderr:write("Unable to execute " .. path .. ": " .. tostring(runtimeError) .. "\n")
    os.exit(1)
end

local data = ns.data
if type(data) ~= "table" then
    io.stderr:write("Data.lua did not populate ns.data.\n")
    os.exit(1)
end

local errors = {}
local function check(condition, message)
    if not condition then
        errors[#errors + 1] = message
    end
end

local function is_integer(value)
    return type(value) == "number" and value > 0 and value == math.floor(value)
end

local EXPECTED_SPEC_KEYS = {
    "warrior-arms", "warrior-fury", "warrior-protection",
    "paladin-holy", "paladin-protection", "paladin-retribution",
    "hunter-beast-mastery", "hunter-marksmanship", "hunter-survival-weaving", "hunter-survival-melee",
    "rogue-assassination", "rogue-combat", "rogue-subtlety",
    "priest-discipline", "priest-holy", "priest-shadow",
    "shaman-elemental", "shaman-enhancement", "shaman-restoration",
    "mage-arcane", "mage-fire", "mage-frost",
    "warlock-affliction", "warlock-demonology", "warlock-destruction",
    "druid-balance", "druid-feral-dps", "druid-feral-tank", "druid-restoration",
}

local EXPECTED_CLASSES = {
    WARRIOR = true, PALADIN = true, HUNTER = true, ROGUE = true,
    PRIEST = true, SHAMAN = true, MAGE = true, WARLOCK = true, DRUID = true,
}

-- These deliberately broad floors catch a parser/schema regression that silently
-- drops a substantial portion of the guides. Legitimate major guide changes should
-- be reviewed and these floors adjusted deliberately.
local MIN_ITEMS = 1200
local MIN_SLOTS = 350
local MIN_ROWS = 3500

check(type(data.built) == "string" and data.built:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil,
    "built must be a YYYY-MM-DD date")
check(type(data.items) == "table", "items must be a table")
check(type(data.turnins) == "table", "turnins must be a table")
check(type(data.specs) == "table", "specs must be a table")

if type(data.items) ~= "table" or type(data.turnins) ~= "table" or type(data.specs) ~= "table" then
    io.stderr:write("DATA VALIDATION FAILED: one or more required data tables are missing.\n")
    os.exit(1)
end

-- Validate item metadata.
local itemCount = 0
for itemID, item in pairs(data.items) do
    itemCount = itemCount + 1
    check(is_integer(itemID), "invalid item ID in items table: " .. tostring(itemID))
    if type(item) ~= "table" then
        check(false, "item " .. tostring(itemID) .. " metadata must be a table")
    else
        check(type(item.n) == "string" and item.n ~= "" and
            not item.n:match("^item %d+$"),
            "item " .. tostring(itemID) .. " has a missing/generic name")
        check(type(item.q) == "number" and item.q == math.floor(item.q) and item.q >= 0 and item.q <= 7,
            "item " .. tostring(itemID) .. " has invalid quality")
        check(type(item.i) == "string" and item.i ~= "" and item.i ~= "inv_misc_questionmark",
            "item " .. tostring(itemID) .. " has a missing/fallback icon")
    end
end

-- Validate the guide registry and every slot/ranked row.
local specCount, slotCount, rowCount = 0, 0, 0
local seenSpecs, seenClasses, usedItems = {}, {}, {}
for index, spec in ipairs(data.specs) do
    specCount = specCount + 1
    if type(spec) ~= "table" then
        check(false, "spec entry " .. index .. " must be a table")
    else
        local key = spec.key
        local class = spec.class
        check(type(key) == "string" and key ~= "", "spec entry " .. index .. " has no key")
        check(type(class) == "string" and EXPECTED_CLASSES[class] == true,
            "spec " .. tostring(key) .. " has an unknown class")
        check(type(spec.name) == "string" and spec.name ~= "",
            "spec " .. tostring(key) .. " has no display name")
        check(type(spec.url) == "string" and spec.url:match("^https://www%.wowhead%.com/forever/") ~= nil,
            "spec " .. tostring(key) .. " has an invalid guide URL")
        check(type(spec.modified) == "string" and
            (spec.modified == "?" or spec.modified:match("^%d%d%d%d%-%d%d%-%d%d$") ~= nil),
            "spec " .. tostring(key) .. " has an invalid guide modified date")

        if type(key) == "string" then
            check(not seenSpecs[key], "duplicate specialization key: " .. key)
            seenSpecs[key] = true
            if type(class) == "string" then
                check(key:sub(1, #class:lower() + 1) == class:lower() .. "-",
                    "specialization key/class mismatch: " .. key .. " / " .. class)
            end
        end
        if type(class) == "string" then seenClasses[class] = true end

        if type(spec.slots) ~= "table" then
            check(false, "spec " .. tostring(key) .. " has no slots table")
        else
            check(#spec.slots > 0, "spec " .. tostring(key) .. " has no slots")
            for slotIndex, slot in ipairs(spec.slots) do
                slotCount = slotCount + 1
                local slotLabel = type(slot) == "table" and slot.label or nil
                check(type(slot) == "table", "slot " .. slotIndex .. " in " .. tostring(key) .. " must be a table")
                if type(slot) == "table" then
                    check(type(slotLabel) == "string" and slotLabel ~= "",
                        "slot " .. slotIndex .. " in " .. tostring(key) .. " has no label")
                    check(type(slot.inv) == "table" and #slot.inv > 0,
                        "slot " .. tostring(slotLabel) .. " in " .. tostring(key) .. " has no inventory IDs")
                    if type(slot.inv) == "table" then
                        for _, inventorySlot in ipairs(slot.inv) do
                            check(is_integer(inventorySlot) and inventorySlot <= 19,
                                "invalid inventory slot ID in " .. tostring(key) .. "/" .. tostring(slotLabel))
                        end
                    end

                    check(type(slot.rows) == "table" and #slot.rows > 0,
                        "slot " .. tostring(slotLabel) .. " in " .. tostring(key) .. " has no ranked rows")
                    if type(slot.rows) == "table" then
                        for rowIndex, row in ipairs(slot.rows) do
                            rowCount = rowCount + 1
                            local rowLabel = tostring(key) .. "/" .. tostring(slotLabel) .. "/row " .. rowIndex
                            check(type(row) == "table", rowLabel .. " must be a table")
                            if type(row) == "table" then
                                check(type(row.rank) == "string" and row.rank ~= "", rowLabel .. " has no rank")
                                check(type(row.items) == "table" and #row.items > 0, rowLabel .. " has no items")
                                check(type(row.src) == "table", rowLabel .. " sources must be a table")
                                check(not (row.phase ~= nil and row.upto ~= nil),
                                    rowLabel .. " cannot have both phase and upto")
                                check(row.phase == nil or row.phase == 1, rowLabel .. " has invalid phase")
                                check(row.upto == nil or row.upto == 0, rowLabel .. " has invalid upto")

                                if type(row.items) == "table" then
                                    for _, itemRef in ipairs(row.items) do
                                        local itemID = type(itemRef) == "table" and itemRef[1] or nil
                                        check(is_integer(itemID), rowLabel .. " contains an invalid item reference")
                                        if is_integer(itemID) then
                                            usedItems[itemID] = true
                                            check(data.items[itemID] ~= nil,
                                                rowLabel .. " references item " .. itemID .. " without metadata")
                                        end
                                        if type(itemRef) == "table" then
                                            check(itemRef[2] == nil or itemRef[2] == "A" or itemRef[2] == "H",
                                                rowLabel .. " has an invalid faction marker")
                                            check(itemRef[3] == nil or type(itemRef[3]) == "string",
                                                rowLabel .. " has an invalid item note")
                                        end
                                    end
                                end

                                if type(row.src) == "table" then
                                    for _, source in ipairs(row.src) do
                                        check(type(source) == "table" and
                                            type(source[1]) == "string" and source[1] ~= "",
                                            rowLabel .. " contains an invalid source entry")
                                        if type(source) == "table" then
                                            check(source[2] == nil or source[2] == "A" or source[2] == "H",
                                                rowLabel .. " source has an invalid faction marker")
                                        end
                                    end
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- The generated data should cover every configured build. This prevents a guide
-- parsing failure from silently removing that build while the script exits zero.
local expectedSet = {}
for _, key in ipairs(EXPECTED_SPEC_KEYS) do expectedSet[key] = true end
for _, key in ipairs(EXPECTED_SPEC_KEYS) do
    check(seenSpecs[key] == true, "missing expected specialization: " .. key)
end
for key in pairs(seenSpecs) do
    check(expectedSet[key] == true, "unexpected specialization in generated data: " .. key)
end

local classCount = 0
for class in pairs(seenClasses) do
    classCount = classCount + 1
    check(EXPECTED_CLASSES[class] == true, "unexpected class: " .. tostring(class))
end
check(classCount == 9, "expected 9 classes, found " .. classCount)
check(specCount == #EXPECTED_SPEC_KEYS,
    "expected " .. #EXPECTED_SPEC_KEYS .. " specs, found " .. specCount)

-- All turn-in results must resolve to real listed item metadata.
local turninCount = 0
for inputItem, outputs in pairs(data.turnins) do
    turninCount = turninCount + 1
    check(is_integer(inputItem), "invalid turn-in input item ID: " .. tostring(inputItem))
    check(type(outputs) == "table" and #outputs > 0,
        "turn-in " .. tostring(inputItem) .. " has no output items")
    if type(outputs) == "table" then
        for _, outputItem in ipairs(outputs) do
            check(is_integer(outputItem), "turn-in " .. tostring(inputItem) .. " has an invalid output ID")
            if is_integer(outputItem) then
                check(data.items[outputItem] ~= nil,
                    "turn-in " .. tostring(inputItem) .. " references item " .. outputItem .. " without metadata")
            end
        end
    end
end

local usedItemCount = 0
for itemID in pairs(usedItems) do
    usedItemCount = usedItemCount + 1
    check(data.items[itemID] ~= nil, "referenced item is missing metadata: " .. itemID)
end

check(itemCount >= MIN_ITEMS,
    "suspiciously few item records: " .. itemCount .. " (minimum " .. MIN_ITEMS .. ")")
check(slotCount >= MIN_SLOTS,
    "suspiciously few slot records: " .. slotCount .. " (minimum " .. MIN_SLOTS .. ")")
check(rowCount >= MIN_ROWS,
    "suspiciously few ranked rows: " .. rowCount .. " (minimum " .. MIN_ROWS .. ")")

if #errors > 0 then
    io.stderr:write("DATA VALIDATION FAILED (" .. #errors .. " issue(s)):\n")
    for _, message in ipairs(errors) do
        io.stderr:write(" - " .. message .. "\n")
    end
    os.exit(1)
end

print(string.format(
    "Data validation passed: %d classes, %d builds, %d slots, %d ranked rows, %d item records, %d turn-in mappings.",
    classCount, specCount, slotCount, rowCount, itemCount, turninCount
))
