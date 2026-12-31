-- Class equipment profiles for WoW: Forever.
-- Statuses: available, trainable, level_gated, talent_gated, race_dependent,
-- unsupported, unknown.
--
-- Reference data checked against Wowhead's Forever Weapon Trainer & Skill Guide
-- (updated 2026-11-19), class pages, and the Forever armor proficiency spell pages.
-- Rogue one-handed axes are explicitly included: Forever's Rogue changes added axes,
-- although the older weapon-skill table still lists them as unsupported.

local ADDON, ns = ...

local WEAPON_KEYS = {
    "bows", "crossbows", "daggers", "fist_weapons", "guns",
    "one_hand_axes", "one_hand_maces", "one_hand_swords",
    "polearms", "staves", "thrown",
    "two_hand_axes", "two_hand_maces", "two_hand_swords", "wands",
}

local function weaponSet(available, trainable, talentGated)
    local result = {}
    for _, key in ipairs(WEAPON_KEYS) do
        result[key] = "unsupported"
    end
    for _, key in ipairs(available or {}) do
        result[key] = "available"
    end
    for _, key in ipairs(trainable or {}) do
        result[key] = "trainable"
    end
    for _, key in ipairs(talentGated or {}) do
        result[key] = "talent_gated"
    end
    return result
end

local function setOf(source)
    local result = {}
    for key, value in pairs(source or {}) do
        result[key] = value
    end
    return result
end

local function applyWeaponOverrides(base, overrides)
    local result = setOf(base)
    for key, status in pairs(overrides or {}) do
        result[key] = status
    end
    return result
end

local function raceOverride(available, trainable, unsupported)
    local result = {}
    for _, key in ipairs(available or {}) do result[key] = "available" end
    for _, key in ipairs(trainable or {}) do result[key] = "trainable" end
    for _, key in ipairs(unsupported or {}) do result[key] = "unsupported" end
    return result
end

local ARMOR_ALL = { head = "available", neck = "available", shoulders = "available",
    back = "available", chest = "available", wrist = "available", hands = "available",
    waist = "available", legs = "available", feet = "available", rings = "available",
    trinkets = "available" }

local PROFILES = {
    WARRIOR = {
        label = "Warrior",
        armor = {
            cloth = { status = "available" },
            leather = { status = "available" },
            mail = { status = "available" },
            plate = { status = "level_gated", minLevel = 40, trainer = "Warrior Trainer" },
        },
        weapons = weaponSet({}, {
            "bows", "crossbows", "daggers", "fist_weapons", "guns",
            "one_hand_axes", "one_hand_maces", "one_hand_swords",
            "polearms", "staves", "thrown",
            "two_hand_axes", "two_hand_maces", "two_hand_swords",
        }),
        raceOverrides = {
            Human = raceOverride({ "one_hand_axes", "one_hand_maces", "one_hand_swords" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "guns", "polearms",
                "staves", "thrown", "two_hand_axes", "two_hand_maces", "two_hand_swords",
            }),
            Dwarf = raceOverride({ "one_hand_axes", "one_hand_maces", "two_hand_axes" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "guns", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_maces", "two_hand_swords",
            }),
            ["Night Elf"] = raceOverride({ "daggers", "one_hand_maces", "one_hand_swords" }, {
                "bows", "crossbows", "fist_weapons", "guns", "one_hand_axes", "polearms",
                "staves", "thrown", "two_hand_axes", "two_hand_maces", "two_hand_swords",
            }),
            Gnome = raceOverride({ "daggers", "one_hand_maces", "one_hand_swords" }, {
                "bows", "crossbows", "fist_weapons", "guns", "one_hand_axes", "polearms",
                "staves", "thrown", "two_hand_axes", "two_hand_maces", "two_hand_swords",
            }),
            Orc = raceOverride({ "one_hand_axes", "one_hand_swords", "two_hand_axes" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "guns", "one_hand_maces",
                "polearms", "staves", "thrown", "two_hand_maces", "two_hand_swords",
            }),
            Undead = raceOverride({ "one_hand_axes", "one_hand_swords", "two_hand_swords" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "guns", "one_hand_maces",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_maces",
            }),
            Tauren = raceOverride({ "one_hand_axes", "one_hand_maces", "two_hand_maces" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "guns", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }),
            Troll = raceOverride({ "daggers", "one_hand_axes", "thrown" }, {
                "bows", "crossbows", "fist_weapons", "guns", "one_hand_maces",
                "one_hand_swords", "polearms", "staves", "two_hand_axes",
                "two_hand_maces", "two_hand_swords",
            }),
            Skyborne = raceOverride({}, {
                "bows", "crossbows", "fist_weapons", "guns", "polearms", "staves",
                "two_hand_maces", "two_hand_swords",
            }, { "daggers", "one_hand_axes", "one_hand_maces", "one_hand_swords",
                "thrown", "two_hand_axes" }),
        },
        offhand = {
            shield = { status = "available" },
            holdable = { status = "unknown", note = "Verify individual item restrictions." },
        },
        relic = nil,
    },
    PALADIN = {
        label = "Paladin",
        armor = {
            cloth = { status = "available" }, leather = { status = "available" },
            mail = { status = "available" },
            plate = { status = "level_gated", minLevel = 40, trainer = "Paladin Trainer" },
        },
        weapons = weaponSet({ "one_hand_maces", "two_hand_maces" }, {
            "one_hand_axes", "one_hand_swords", "polearms",
            "two_hand_axes", "two_hand_swords",
        }),
        offhand = {
            shield = { status = "available" },
            holdable = { status = "available" },
        },
        relic = { key = "libram", label = "Libram", equipLoc = "INVTYPE_RELIC", status = "available" },
    },
    HUNTER = {
        label = "Hunter",
        armor = {
            cloth = { status = "available" }, leather = { status = "available" },
            mail = { status = "level_gated", minLevel = 40, trainer = "Hunter Trainer" },
            plate = { status = "unsupported" },
        },
        weapons = weaponSet({}, {
            "bows", "crossbows", "daggers", "fist_weapons", "guns",
            "one_hand_axes", "one_hand_swords", "polearms", "staves", "thrown",
            "two_hand_axes", "two_hand_swords",
        }),
        raceOverrides = {
            Human = raceOverride({}, {
                "crossbows", "fist_weapons", "one_hand_swords", "polearms", "staves",
                "thrown", "two_hand_axes", "two_hand_swords",
            }, { "bows", "daggers", "guns", "one_hand_axes" }),
            Dwarf = raceOverride({ "guns", "one_hand_axes" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }),
            ["Night Elf"] = raceOverride({ "bows", "daggers" }, {
                "crossbows", "fist_weapons", "guns", "one_hand_axes", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }),
            Orc = raceOverride({ "bows", "one_hand_axes" }, {
                "crossbows", "daggers", "fist_weapons", "guns", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }),
            Tauren = raceOverride({ "guns", "one_hand_axes" }, {
                "bows", "crossbows", "daggers", "fist_weapons", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }),
            Troll = raceOverride({ "bows", "one_hand_axes" }, {
                "crossbows", "daggers", "fist_weapons", "guns", "one_hand_swords",
                "polearms", "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }),
            Skyborne = raceOverride({}, {
                "crossbows", "fist_weapons", "one_hand_swords", "polearms",
                "staves", "thrown", "two_hand_axes", "two_hand_swords",
            }, { "bows", "daggers", "guns", "one_hand_axes" }),
        },
        offhand = {
            shield = { status = "unsupported" },
            holdable = { status = "unknown", note = "Verify individual item restrictions." },
        },
        relic = nil,
    },
    ROGUE = {
        label = "Rogue",
        armor = {
            cloth = { status = "available" }, leather = { status = "available" },
            mail = { status = "unsupported" }, plate = { status = "unsupported" },
        },
        weapons = weaponSet({ "daggers", "thrown" }, {
            "bows", "crossbows", "fist_weapons", "guns", "one_hand_axes",
            "one_hand_maces", "one_hand_swords",
        }),
        offhand = {
            shield = { status = "unsupported" },
            holdable = { status = "unknown", note = "Verify individual item restrictions." },
        },
        relic = nil,
    },
    PRIEST = {
        label = "Priest",
        armor = {
            cloth = { status = "available" }, leather = { status = "unsupported" },
            mail = { status = "unsupported" }, plate = { status = "unsupported" },
        },
        weapons = weaponSet({ "one_hand_maces", "wands" }, { "daggers", "staves" }),
        offhand = {
            shield = { status = "unsupported" },
            holdable = { status = "unknown", note = "Verify individual item restrictions." },
        },
        relic = nil,
    },
    SHAMAN = {
        label = "Shaman",
        armor = {
            cloth = { status = "available" }, leather = { status = "available" },
            mail = { status = "level_gated", minLevel = 40, trainer = "Shaman Trainer" },
            plate = { status = "unsupported" },
        },
        weapons = weaponSet({ "one_hand_maces", "staves" }, {
            "daggers", "fist_weapons", "one_hand_axes", "two_hand_axes", "two_hand_maces",
        }),
        offhand = {
            shield = { status = "available" },
            holdable = { status = "available" },
        },
        relic = { key = "totem", label = "Totem", equipLoc = "INVTYPE_RELIC", status = "available" },
    },
    MAGE = {
        label = "Mage",
        armor = {
            cloth = { status = "available" }, leather = { status = "unsupported" },
            mail = { status = "unsupported" }, plate = { status = "unsupported" },
        },
        weapons = weaponSet({ "staves", "wands" }, { "daggers", "one_hand_swords" }),
        offhand = {
            shield = { status = "unsupported" },
            holdable = { status = "unknown", note = "Verify individual item restrictions." },
        },
        relic = nil,
    },
    WARLOCK = {
        label = "Warlock",
        armor = {
            cloth = { status = "available" }, leather = { status = "unsupported" },
            mail = { status = "unsupported" }, plate = { status = "unsupported" },
        },
        weapons = weaponSet({ "daggers", "wands" }, { "one_hand_swords", "staves" }),
        offhand = {
            shield = { status = "unsupported" },
            holdable = { status = "unknown", note = "Verify individual item restrictions." },
        },
        relic = nil,
    },
    DRUID = {
        label = "Druid",
        armor = {
            cloth = { status = "available" }, leather = { status = "available" },
            mail = { status = "unsupported" }, plate = { status = "unsupported" },
        },
        weapons = weaponSet({ "staves" }, {
            "daggers", "fist_weapons", "one_hand_maces", "two_hand_maces", "polearms",
        }),
        raceOverrides = {
            ["Night Elf"] = raceOverride({ "daggers", "staves" }, {
                "fist_weapons", "one_hand_maces", "two_hand_maces", "polearms",
            }),
            Tauren = raceOverride({ "one_hand_maces", "staves" }, {
                "daggers", "fist_weapons", "two_hand_maces", "polearms",
            }),
            Skyborne = raceOverride({ "staves" }, {
                "fist_weapons", "two_hand_maces", "polearms",
            }, { "daggers", "one_hand_maces" }),
        },
        offhand = {
            shield = { status = "unsupported" },
            holdable = { status = "available" },
        },
        relic = { key = "idol", label = "Idol", equipLoc = "INVTYPE_RELIC", status = "available" },
    },
}

local CLASS_ORDER = {
    "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST",
    "SHAMAN", "MAGE", "WARLOCK", "DRUID",
}

local ARMOR_KEYS = { "cloth", "leather", "mail", "plate" }

local function clone(value)
    if type(value) ~= "table" then return value end
    local result = {}
    for key, child in pairs(value) do result[key] = clone(child) end
    return result
end

local function statusForAllRaces(profile, weaponKey)
    local first
    for _, statuses in pairs(profile.raceOverrides or {}) do
        local resolved = applyWeaponOverrides(profile.weapons, statuses)[weaponKey] or "unknown"
        if first == nil then first = resolved
        elseif first ~= resolved then return "race_dependent" end
    end
    return first or profile.weapons[weaponKey] or "unknown"
end

local function normalizedRace(profile, race)
    if type(race) ~= "string" then return nil end
    local requested = race:lower()
    for name in pairs(profile.raceOverrides or {}) do
        if name:lower() == requested then return name end
    end
    return nil
end

local M = {}
M.STATUS = {
    AVAILABLE = "available",
    TRAINABLE = "trainable",
    LEVEL_GATED = "level_gated",
    TALENT_GATED = "talent_gated",
    RACE_DEPENDENT = "race_dependent",
    UNSUPPORTED = "unsupported",
    UNKNOWN = "unknown",
}
M.WEAPON_KEYS = clone(WEAPON_KEYS)
M.ARMOR_KEYS = clone(ARMOR_KEYS)

function M.IsSupportedClass(class)
    return PROFILES[class] ~= nil
end

function M.GetClassOrder()
    return clone(CLASS_ORDER)
end

function M.GetRaceOptions(class)
    local profile = PROFILES[class]
    local result = {}
    if not profile then return result end
    for race in pairs(profile.raceOverrides or {}) do result[#result + 1] = race end
    table.sort(result)
    return result
end

function M.HasRaceOptions(class)
    local profile = PROFILES[class]
    return profile ~= nil and next(profile.raceOverrides or {}) ~= nil
end

function M.NormalizeRace(class, race)
    local profile = PROFILES[class]
    if not profile then return nil end
    if type(race) ~= "string" then return nil end
    local cleaned = race:gsub("^%s+", ""):gsub("%s+$", "")
    if cleaned == "" then return nil end
    return normalizedRace(profile, cleaned)
end

function M.Get(class, race)
    local source = PROFILES[class]
    if not source then return nil, "unsupported class" end

    local result = {
        class = class,
        label = source.label,
        armor = clone(source.armor),
        weapons = {},
        offhand = clone(source.offhand),
        relic = clone(source.relic),
        equipmentSlots = clone(ARMOR_ALL),
        race = nil,
        raceOptions = M.GetRaceOptions(class),
        warnings = {},
    }

    local selectedRace = normalizedRace(source, race)
    if race and not selectedRace and next(source.raceOverrides or {}) then
        result.warnings[#result.warnings + 1] =
            "No published race-specific weapon matrix is available for " .. tostring(race) .. "."
    end
    result.race = selectedRace

    for _, key in ipairs(WEAPON_KEYS) do
        local status
        if selectedRace then
            local overrides = source.raceOverrides and source.raceOverrides[selectedRace]
            status = applyWeaponOverrides(source.weapons, overrides)[key]
        elseif race and next(source.raceOverrides or {}) then
            -- Do not silently use the class-wide union when an explicit but unknown
            -- race was supplied. Mark only weapon categories with known race variation.
            status = statusForAllRaces(source, key)
            if status == "race_dependent" then status = "unknown" end
            if status == "unknown" then
                -- Retain unknown only for keys that actually vary by race.
                local varies = statusForAllRaces(source, key) == "race_dependent"
                if not varies then status = source.weapons[key] or "unknown" end
            end
        else
            status = statusForAllRaces(source, key)
        end
        result.weapons[key] = { status = status }
    end

    if not race and next(source.raceOverrides or {}) then
        result.summary = "Race-specific weapon training varies. Choose a race for a precise profile."
    elseif result.race then
        result.summary = "Weapon status reflects the selected race's published trainer profile."
    else
        result.summary = "Weapon status is class-wide; individual item restrictions may still apply."
    end

    return result
end

function M.GetWeaponStatus(class, race, weaponKey)
    local profile, err = M.Get(class, race)
    if not profile then return "unknown", err end
    local entry = profile.weapons[weaponKey]
    return entry and entry.status or "unknown"
end

-- Returns a category key and stable internal subtype key using item class/subclass
-- IDs where available. Localized display names are used only as a fallback.
local WEAPON_SUBCLASS = {
    [0] = "one_hand_axes", [1] = "two_hand_axes", [2] = "bows", [3] = "guns",
    [4] = "one_hand_maces", [5] = "two_hand_maces", [6] = "polearms",
    [7] = "one_hand_swords", [8] = "two_hand_swords", [10] = "staves",
    [13] = "fist_weapons", [15] = "daggers", [16] = "thrown",
    [18] = "crossbows", [19] = "wands",
}
local ARMOR_SUBCLASS = {
    [1] = "cloth", [2] = "leather", [3] = "mail", [4] = "plate",
    [6] = "shield", [7] = "libram", [8] = "idol", [9] = "totem",
}
local WEAPON_NAME_MAP = {
    ["one-handed axes"] = "one_hand_axes", ["two-handed axes"] = "two_hand_axes",
    ["one-handed maces"] = "one_hand_maces", ["two-handed maces"] = "two_hand_maces",
    ["one-handed swords"] = "one_hand_swords", ["two-handed swords"] = "two_hand_swords",
    ["bows"] = "bows", ["crossbows"] = "crossbows", ["daggers"] = "daggers",
    ["fist weapons"] = "fist_weapons", ["guns"] = "guns", ["polearms"] = "polearms",
    ["staves"] = "staves", ["thrown"] = "thrown", ["wands"] = "wands",
}
local ARMOR_NAME_MAP = {
    ["cloth"] = "cloth", ["leather"] = "leather", ["mail"] = "mail",
    ["plate"] = "plate", ["shields"] = "shield", ["shield"] = "shield",
    ["librams"] = "libram", ["libram"] = "libram", ["idols"] = "idol",
    ["idol"] = "idol", ["totems"] = "totem", ["totem"] = "totem",
}
local function normalize(value)
    return type(value) == "string" and value:lower():gsub("^%s+", ""):gsub("%s+$", "") or ""
end

function M.ClassifyItem(itemInfo)
    if type(itemInfo) ~= "table" then
        return { category = "unknown", status = "unknown" }
    end

    local classID = tonumber(itemInfo.classID or itemInfo.itemClassID)
    local subclassID = tonumber(itemInfo.subClassID or itemInfo.subclassID or itemInfo.itemSubClassID)
    local itemType = normalize(itemInfo.itemType or itemInfo.type)
    local subType = normalize(itemInfo.itemSubType or itemInfo.subType or itemInfo.subclass)
    local equipLoc = itemInfo.equipLoc or itemInfo.equipLocation

    if classID == 2 or itemType == "weapon" then
        local weaponKey = WEAPON_SUBCLASS[subclassID] or WEAPON_NAME_MAP[subType]
        if weaponKey then
            return { category = "weapon", weaponKey = weaponKey, equipLoc = equipLoc }
        end
    elseif classID == 4 or itemType == "armor" then
        local armorKey = ARMOR_SUBCLASS[subclassID] or ARMOR_NAME_MAP[subType]
        if armorKey == "libram" or armorKey == "idol" or armorKey == "totem" then
            return { category = "relic", relicKey = armorKey, equipLoc = equipLoc }
        elseif armorKey == "shield" then
            return { category = "shield", equipLoc = equipLoc }
        elseif armorKey then
            return { category = "armor", armorKey = armorKey, equipLoc = equipLoc }
        end
    end

    if equipLoc == "INVTYPE_HOLDABLE" then
        return { category = "holdable", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_SHIELD" then
        return { category = "shield", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_RELIC" then
        return { category = "relic", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_HEAD" then
        return { category = "slot", slot = "head", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_NECK" then
        return { category = "slot", slot = "neck", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_SHOULDER" then
        return { category = "slot", slot = "shoulders", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_CLOAK" then
        return { category = "slot", slot = "back", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_CHEST" or equipLoc == "INVTYPE_ROBE" then
        return { category = "slot", slot = "chest", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_WRIST" then
        return { category = "slot", slot = "wrist", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_HAND" then
        return { category = "slot", slot = "hands", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_WAIST" then
        return { category = "slot", slot = "waist", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_LEGS" then
        return { category = "slot", slot = "legs", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_FEET" then
        return { category = "slot", slot = "feet", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_FINGER" then
        return { category = "slot", slot = "rings", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_TRINKET" then
        return { category = "slot", slot = "trinkets", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_RANGED" or equipLoc == "INVTYPE_RANGEDRIGHT" then
        return { category = "slot", slot = "ranged", equipLoc = equipLoc }
    elseif equipLoc == "INVTYPE_WEAPON" or equipLoc == "INVTYPE_WEAPONMAINHAND"
        or equipLoc == "INVTYPE_WEAPONOFFHAND" or equipLoc == "INVTYPE_2HWEAPON" then
        return { category = "weapon", weaponKey = nil, equipLoc = equipLoc, status = "unknown" }
    end

    return { category = "unknown", status = "unknown", equipLoc = equipLoc }
end

function M.EvaluateItem(class, race, itemInfo)
    local classified = M.ClassifyItem(itemInfo)
    local profile, err = M.Get(class, race)
    if not profile then return "unknown", err, classified end

    if classified.category == "weapon" then
        local weapon = classified.weaponKey and profile.weapons[classified.weaponKey]
        return weapon and weapon.status or "unknown", nil, classified
    elseif classified.category == "armor" then
        local armor = profile.armor[classified.armorKey]
        return armor and armor.status or "unknown", nil, classified
    elseif classified.category == "shield" then
        return profile.offhand.shield.status, nil, classified
    elseif classified.category == "holdable" then
        return profile.offhand.holdable.status, nil, classified
    elseif classified.category == "relic" then
        if profile.relic and profile.relic.key == classified.relicKey then
            return "available", nil, classified
        end
        return "unsupported", nil, classified
    elseif classified.category == "slot" then
        return profile.equipmentSlots[classified.slot] or "unknown", nil, classified
    end
    return "unknown", nil, classified
end

ns.ClassProfiles = M
