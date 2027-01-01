-- Lua 5.1 regression test for vendor item tooltip integration.
-- Run from the repository root: lua5.1 tools/tests/test_tooltip_vendor.lua

local function noop() end

local function newRegion()
    local region = {}
    return setmetatable(region, {
        __index = function(_, key)
            if key == "GetStringHeight" then return function() return 14 end end
            return noop
        end,
    })
end

local function newFrame(name, parent)
    local frame = {
        name = name,
        parent = parent,
        scripts = {},
        hooks = {},
        events = {},
        shown = true,
        width = 0,
        height = 0,
    }

    function frame:RegisterEvent(event)
        self.events[event] = true
    end
    function frame:SetScript(script, callback)
        self.scripts[script] = callback
    end
    function frame:HookScript(script, callback)
        self.hooks[script] = callback
    end
    function frame:CreateTexture()
        return newRegion()
    end
    function frame:CreateFontString()
        return newRegion()
    end
    function frame:GetName()
        return self.name
    end
    function frame:GetLeft()
        return self.name == "GameTooltip" and 500 or 0
    end
    function frame:GetRight()
        return self.name == "GameTooltip" and 700 or 0
    end
    function frame:GetWidth()
        return self.width > 0 and self.width or 200
    end
    function frame:GetHeight()
        return self.height > 0 and self.height or 100
    end
    function frame:SetSize(width, height)
        self.width, self.height = width, height
    end
    function frame:SetWidth(width)
        self.width = width
    end
    function frame:SetHeight(height)
        self.height = height
    end
    function frame:SetPoint(...)
        self.point = { ... }
    end
    function frame:ClearAllPoints()
        self.point = nil
    end
    function frame:GetTop()
        return 900
    end
    function frame:GetBottom()
        return 600
    end
    function frame:GetFrameLevel()
        return 1
    end
    function frame:IsShown()
        return self.shown
    end
    function frame:Show()
        self.shown = true
        if self.hooks.OnShow then self.hooks.OnShow(self) end
    end
    function frame:Hide()
        self.shown = false
        if self.hooks.OnHide then self.hooks.OnHide(self) end
    end
    function frame:SetOwner(owner)
        self.owner = owner
    end
    function frame:GetOwner()
        return self.owner
    end
    function frame:GetItem()
        return "Vendor BiS Item", "|Hitem:12345::::::::60:::::|h[Vendor BiS Item]|h"
    end

    return setmetatable(frame, {
        __index = function(_, key)
            if key == "GetStringHeight" then return function() return 14 end end
            return noop
        end,
    })
end

local createdFrames = {}
local function createFrame(_, name, parent)
    local frame = newFrame(name, parent)
    createdFrames[#createdFrames + 1] = frame
    return frame
end

CreateFrame = createFrame
UIParent = newFrame("UIParent")
function UIParent:GetWidth() return 1920 end
function UIParent:GetHeight() return 1080 end

GameTooltip = newFrame("GameTooltip")
GameTooltip:SetSize(420, 160)
ItemRefTooltip = newFrame("ItemRefTooltip")
ItemRefTooltip:SetSize(360, 140)
function ItemRefTooltip:SetHyperlink(link)
    self.lastHyperlink = link
    self:Show()
end
MerchantFrame = { selectedTab = 1 }

local comparisonLeft = newFrame("ShoppingTooltip1")
comparisonLeft.shown = false
function comparisonLeft:GetLeft() return 160 end
function comparisonLeft:GetRight() return 500 end
local comparisonRight = newFrame("ShoppingTooltip2")
comparisonRight.shown = false
function comparisonRight:GetLeft() return 700 end
function comparisonRight:GetRight() return 1040 end
GameTooltip.shoppingTooltips = { comparisonLeft, comparisonRight }
_G.ShoppingTooltip1 = comparisonLeft
_G.ShoppingTooltip2 = comparisonRight

GameTooltip_ShowCompareItem = function(tooltip)
    if tooltip == GameTooltip then
        comparisonLeft:Show()
        comparisonRight:Show()
    end
end

function GameTooltip:SetMerchantItem(slot)
    self.lastMerchantSlot = slot
    self:Show()
end

function GameTooltip:SetBuybackItem(slot)
    self.lastBuybackSlot = slot
    self:Show()
end

local merchantTooltipDataRequested = false
C_TooltipInfo = {
    GetMerchantItem = function(slot)
        assert(slot == 1, "merchant tooltip data should use the hovered merchant slot")
        merchantTooltipDataRequested = true
        return {
            hyperlink = "|Hitem:12345::::::::60:::::|h[Vendor BiS Item]|h",
        }
    end,
}

local postCall
local merchantPostHook
TooltipDataProcessor = {
    AllTypes = "ALL",
    AddTooltipPreCall = function() end,
    AddTooltipPostCall = function(_, callback)
        postCall = callback
    end,
}
Enum = { TooltipDataType = { Item = 0 } }

hooksecurefunc = function(target, methodName, callback)
    if type(target) == "string" then
        assert(target == "MerchantItemButton_OnEnter",
            "unexpected global hook " .. tostring(target))
        merchantPostHook = methodName
        return
    end

    assert(target == GameTooltip or target == ItemRefTooltip,
        "tooltip method hooks should target supported item tooltip frames")
    local original = target[methodName]
    assert(type(original) == "function", "missing tooltip method " .. tostring(methodName))
    target[methodName] = function(self, ...)
        local results = { original(self, ...) }
        callback(self, ...)
        return unpack(results)
    end
end

UnitFactionGroup = function() return "Alliance" end
UnitClass = function() return "Warrior", "WARRIOR" end
UnitGUID = function() return "Player-Test" end
UnitName = function() return "Tester" end
GetRealmName = function() return "Test Realm" end
GetMerchantItemLink = function(slot)
    assert(slot == 1, "merchant hook should resolve the hovered row ID")
    return "|Hitem:12345::::::::60:::::|h[Vendor BiS Item]|h"
end
GetBuybackItemLink = function()
    return "|Hitem:99999::::::::60:::::|h[Buyback Item]|h"
end

-- Simulate the merchant UI loading after PLAYER_LOGIN.
MerchantItemButton_OnEnter = nil

SlashCmdList = {}
ForeverBetterBiSListsDB = {}

local ns = {
    data = {
        specs = {
            {
                class = "WARRIOR",
                key = "warrior-arms",
                name = "Arms",
                slots = {
                    {
                        label = "Head",
                        rows = {
                            {
                                items = { { 12345 } },
                                rank = "BiS",
                                src = { { "Vendor regression test" } },
                                phase = 0,
                            },
                        },
                    },
                },
            },
        },
        items = {
            [12345] = { n = "Vendor BiS Item" },
        },
        turnins = {},
    },
}

local chunk, err = loadfile("ForeverBetterBiSLists/Core.lua")
assert(chunk, err)
chunk("ForeverBetterBiSLists", ns)

-- Initialize the addon as PLAYER_LOGIN would, registering both tooltip paths.
for _, frame in ipairs(createdFrames) do
    if frame.events.PLAYER_LOGIN then
        assert(type(frame.scripts.OnEvent) == "function")
        frame.scripts.OnEvent(frame, "PLAYER_LOGIN")
        break
    end
end

assert(type(merchantPostHook) ~= "function",
    "merchant hook should wait when the vendor UI is not loaded yet")

MerchantItemButton_OnEnter = function(button)
    GameTooltip:SetOwner(button, "ANCHOR_RIGHT")
    GameTooltip:SetMerchantItem(button:GetID())
    GameTooltip_ShowCompareItem(GameTooltip)
end

local merchantEventFrame
for _, frame in ipairs(createdFrames) do
    if frame.events.MERCHANT_SHOW then
        merchantEventFrame = frame
        break
    end
end
assert(merchantEventFrame and type(merchantEventFrame.scripts.OnEvent) == "function",
    "merchant show event should be registered to handle lazy-loaded vendor UI")
merchantEventFrame.scripts.OnEvent(merchantEventFrame, "MERCHANT_SHOW")
assert(type(merchantPostHook) == "function",
    "vendor item OnEnter should be hooked when the merchant opens")

local vendorButton = {
    GetID = function() return 1 end,
}
MerchantItemButton_OnEnter(vendorButton)
merchantPostHook(vendorButton)

local panel = createdFrames[#createdFrames]
assert(panel and panel.parent == UIParent, "BiS side panel should be created")
assert(panel:IsShown(),
    "hovering a matching merchant item should display the BiS tooltip panel")
assert(merchantTooltipDataRequested,
    "vendor tooltip hook should request C_TooltipInfo.GetMerchantItem data")
assert(GameTooltip.lastMerchantSlot == 1,
    "merchant tooltip setter should receive the selected vendor slot")
assert(panel:GetWidth() == GameTooltip:GetWidth(),
    "BiS panel width should match the main tooltip width")

-- Vendor hover automatically opens equipped-item comparison tooltips.
-- The BiS panel must remain anchored below the main tooltip regardless of
-- whether those comparison windows are opened.
assert(panel:IsShown(),
    "BiS panel must remain visible when equipped-item comparisons block both sides")
local currentPoint = panel.point
assert(currentPoint and currentPoint[1] == "TOPLEFT"
    and currentPoint[2] == GameTooltip and currentPoint[3] == "BOTTOMLEFT"
    and currentPoint[4] == 0 and currentPoint[5] == -8,
    ("BiS panel should move below source tooltip; point=%s relative=%s relativePoint=%s")
        :format(tostring(currentPoint and currentPoint[1]),
            tostring(currentPoint and currentPoint[2] == GameTooltip),
            tostring(currentPoint and currentPoint[3])))

-- Some tooltip data sources provide only a hyperlink, not data.id.
-- Reuse the panel with a different source width to ensure it is resized.
GameTooltip:SetSize(340, 160)
GameTooltip:Hide()
GameTooltip:Show()
assert(type(postCall) == "function", "generic item post-call should be registered")
postCall(GameTooltip, {
    hyperlink = "|Hitem:12345::::::::60:::::|h[Vendor BiS Item]|h",
})
assert(panel:IsShown(),
    "item tooltip hyperlink should resolve the item when data.id is absent")
assert(panel:GetWidth() == GameTooltip:GetWidth(),
    "reused BiS panel should match the width of the next source tooltip")

-- Clicking an item hyperlink in chat must display the BiS panel on that first
-- SetHyperlink call, without requiring the TooltipDataProcessor callback or a
-- second click after item information has been cached.
GameTooltip:Hide()
local link = "|Hitem:12345::::::::60:::::|h[Vendor BiS Item]|h"
ItemRefTooltip:SetHyperlink(link)
assert(ItemRefTooltip.lastHyperlink == link,
    "item reference tooltip should receive the clicked chat hyperlink")
assert(panel:IsShown(),
    "the first item-link click should display the matching BiS panel")
assert(panel:GetWidth() == ItemRefTooltip:GetWidth(),
    "item-link BiS panel should match the ItemRefTooltip width")
local itemRefPoint = panel.point
assert(itemRefPoint and itemRefPoint[2] == ItemRefTooltip,
    "item-link BiS panel should be anchored beneath ItemRefTooltip")

-- The later item post-call may still run; it must not clear a correct panel.
postCall(ItemRefTooltip, { hyperlink = link })
assert(panel:IsShown(),
    "the data-processor callback should not hide the panel after the direct hyperlink hook")

print("Vendor and item-reference tooltip integration tests passed.")
