-- Ammo.lua
-- Xal's Beastmaster - a draggable ammo counter: a quiver with a bow or crossbow equipped, an ammo pouch with a
-- gun, and how much of the equipped ammo you have left. Nothing shows without one of those weapons.

local addonName, addonTable = ...
local Ammo = addonTable.Ammo
local Brand = addonTable.BrandStyle

local SIZE = 42
local DIR = "Interface\\AddOns\\XalsBeastmaster\\Textures\\Ammo\\"
local AMMO_SLOT, RANGED_SLOT = 0, 18
local WEAPON = 2                                          -- item class
local ART = { [2] = "Quiver", [3] = "Pouch", [18] = "Quiver" } -- bows, guns, crossbows

local button

local function DB() return addonTable.Engine.GetDB() end

local function Build()
    if button then return button end
    local f = CreateFrame("Frame", "XalsBeastmasterAmmo", UIParent)
    f:SetSize(SIZE, SIZE)
    f:SetFrameStrata("MEDIUM")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")

    local pos = DB().ammoPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", -250, -60)
    end

    f.art = f:CreateTexture(nil, "ARTWORK")
    f.art:SetAllPoints()

    f.count = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 13, "OUTLINE", 0.91, 0.78, 0.47)
    f.count:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 8, -4)

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        DB().ammoPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)

    addonTable.Positions.Add("ammoPos", f)
    addonTable.MapLayer.Add(f)
    f:Hide()
    button = f
    return f
end

-- "Quiver", "Pouch" or nil, from the weapon in the ranged slot.
local function Kind()
    local weapon = GetInventoryItemID("player", RANGED_SLOT)
    if not weapon then return nil end
    local _, _, _, _, _, class, subclass = C_Item.GetItemInfoInstant(weapon)
    return class == WEAPON and ART[subclass] or nil
end

function Ammo.Update()
    local kind = Kind()
    if not kind then
        if button then button:Hide() end
        return
    end
    local f = Build()
    local ammo = GetInventoryItemID("player", AMMO_SLOT)
    f.art:SetTexture(DIR .. kind .. ".png")
    f.count:SetText(tostring(ammo and C_Item.GetItemCount(ammo) or 0))
    f:Show()
end

local events = CreateFrame("Frame")
function Ammo:Init()
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_EQUIPMENT_CHANGED")
    events:RegisterEvent("BAG_UPDATE_DELAYED")
    events:RegisterEvent("UNIT_INVENTORY_CHANGED")
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_INVENTORY_CHANGED" and unit ~= "player" then return end
        Ammo.Update()
    end)
    Ammo.Update()
end
