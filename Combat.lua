-- Combat.lua
-- Xal's Beastmaster - Auto Shot and melee swing timers, and a marker saying whether your target is where you can
-- shoot it, hit it, or in the dead zone between the two.
--
-- Forever gives these to add-ons itself (used by an installed add-on): the PLAYER_SWING event with the swing's
-- length, and C_SwingTimer.IsTargetWithinSwingRange. The dead zone is told apart from too far with a ten yard
-- item range check.

local addonName, addonTable = ...
local Combat = addonTable.Combat
local Brand = addonTable.BrandStyle
local Art = addonTable.MenuArt

local WIDTH = 190
local TEN_YARD_ITEMS = { 17626, 17689 }

local swing, marker

local function DB() return addonTable.Engine.GetDB() end

local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

local function Draggable(f, key, y)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, py = self:GetPoint()
        DB()[key] = { point = point, relPoint = relPoint, x = x, y = py }
    end)
    f.home = y
    addonTable.Positions.Add(key, f)
    local pos = DB()[key]
    f:ClearAllPoints()
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, y)
    end
end

-- ── Swing timers ─────────────────────────────────────────────────
local function BuildSwing()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(WIDTH, 30)
    addonTable.MapLayer.Add(f)
    Draggable(f, "swingPos", -260)
    f.rows = {}
    local kinds = {
        { type = Enum.PlayerSwingType.Ranged, label = "Auto Shot", color = { 0.35, 0.75, 0.3 }, y = 0 },
        { type = Enum.PlayerSwingType.MainHand, label = "Melee", color = { 0.8, 0.65, 0.2 }, y = -17 },
    }
    for _, kind in ipairs(kinds) do
        local bar = CreateFrame("StatusBar", nil, f)
        bar:SetSize(WIDTH, 12)
        bar:SetPoint("TOP", f, "TOP", 0, kind.y)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(kind.color[1], kind.color[2], kind.color[3])
        Art.Edge(bar)
        bar.text = Brand.FS(bar, kind.label, Brand.BODY_FONT_PATH_SEMIBOLD, 9, "OUTLINE", 1, 1, 1)
        bar.text:SetPoint("CENTER")
        bar:Hide()
        f.rows[kind.type] = bar
    end
    f:SetScript("OnUpdate", function(self)
        local now, any = GetTime(), false
        for _, bar in pairs(self.rows) do
            if bar.ends and now < bar.ends then
                bar:SetValue(now - bar.starts)
                any = true
            else
                bar:Hide()
            end
        end
        if not any then self:Hide() end
    end)
    f:Hide()
    return f
end

local function Swung(duration, kind)
    if DB().swingTimers == false or not duration or Secret(duration) or Secret(kind) then return end
    swing = swing or BuildSwing()
    local bar = swing.rows[kind]
    if not bar then return end
    bar.starts, bar.ends = GetTime(), GetTime() + duration
    bar:SetMinMaxValues(0, duration)
    bar:SetValue(0)
    bar:Show()
    swing:Show()
end

-- ── Range and dead zone ──────────────────────────────────────────
local function Within(kind)
    local v = C_SwingTimer.IsTargetWithinSwingRange(kind)
    if Secret(v) then return nil end
    return v
end

local function Close()
    if not (C_Item and C_Item.IsItemInRange) then return nil end
    for _, item in ipairs(TEN_YARD_ITEMS) do
        local ok, v = pcall(C_Item.IsItemInRange, item, "target")
        if ok and v ~= nil and not Secret(v) then return v end
    end
end

local function UpdateRange()
    if DB().rangeMarker == false or not UnitExists("target") or UnitIsDead("target")
        or not UnitCanAttack("player", "target") then
        if marker then marker:Hide() end
        return
    end
    local ranged, melee = Within(Enum.PlayerSwingType.Ranged), Within(Enum.PlayerSwingType.MainHand)
    local text, r, g, b
    if melee then
        text, r, g, b = "MELEE", 1, 0.82, 0.2
    elseif ranged then
        text, r, g, b = "SHOOT", 0.35, 0.9, 0.35
    elseif ranged == false then
        if Close() then
            text, r, g, b = "DEAD ZONE", 1, 0.35, 0.25
        else
            text, r, g, b = "TOO FAR", 0.7, 0.7, 0.7
        end
    end
    if not text then
        if marker then marker:Hide() end
        return
    end
    if not marker then
        marker = CreateFrame("Frame", nil, UIParent)
        marker:SetSize(110, 22)
        addonTable.MapLayer.Add(marker)
        Draggable(marker, "rangePos", -232)
        local back = marker:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0, 0, 0, 0.7)
        marker.text = Brand.FS(marker, "", Brand.BODY_FONT_PATH_SEMIBOLD, 13, "OUTLINE", 1, 1, 1)
        marker.text:SetPoint("CENTER")
    end
    marker.text:SetText(text)
    marker.text:SetTextColor(r, g, b)
    marker:Show()
end

function Combat.ResetPositions()
    DB().swingPos, DB().rangePos = nil, nil
    for _, f in ipairs({ swing or false, marker or false }) do
        if f then
            f:ClearAllPoints()
            f:SetPoint("CENTER", UIParent, "CENTER", 0, f.home)
        end
    end
end

local events = CreateFrame("Frame")
function Combat:Init()
    if not (C_SwingTimer and Enum.PlayerSwingType) then return end
    events:RegisterEvent("PLAYER_SWING")
    events:SetScript("OnEvent", function(_, _, duration, kind) Swung(duration, kind) end)
    C_Timer.NewTicker(0.15, UpdateRange)
end
