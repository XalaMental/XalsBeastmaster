-- ZoneAlerts.lua
-- Xal's Beastmaster - two floating icons you can drag anywhere. Each is only on screen while the zone you are
-- standing in has something for it:
--   Skill alert  a beast that teaches a pet skill rank you can learn now (a number shows how many skills)
--   Rare alert   a rare tame (a number shows how many)
-- Hovering lists what is here. Right-click opens the main window on the matching page; so does any click on
-- the rare icon.
--
-- The zone is matched by name: the places in PetData and Rares are written like "Shadowgale Forest, Zephras Isle",
-- and any one of those names equal to the zone, real zone or sub-zone you are in counts.

local addonName, addonTable = ...
local ZoneAlerts = addonTable.ZoneAlerts
local Brand = addonTable.BrandStyle
local Pet = addonTable.Pet
local Rares = addonTable.Rares

local ICON_SIZE = 40
local BADGE_RATIO = 22 / 64
local DIR = "Interface\\AddOns\\XalsBeastmaster\\Textures\\ZoneAlerts\\"
local GOLD = { 0.91, 0.78, 0.47 }

-- ── What is in this zone ─────────────────────────────────────────
local function ZoneNames()
    local names = {}
    for _, fn in ipairs({ GetZoneText, GetRealZoneText, GetSubZoneText }) do
        local n = fn()
        if n and n ~= "" then names[n] = true end
    end
    return names
end

local function InZone(place, names)
    for part in tostring(place):gmatch("[^,]+") do
        if names[part:match("^%s*(.-)%s*$")] then return true end
    end
    return false
end

local function Low(level)
    return tonumber((tostring(level):match("^(%d+)"))) or 0
end

-- Beasts here that teach a skill rank you can learn now: { { beast, family, level, zone, skills }, ... }.
function ZoneAlerts.SkillEntries()
    local out = {}
    local list, _, info = Pet.Unlearned(true)
    if not list then return out end
    local names = ZoneNames()
    for beast, skills in pairs(list) do
        local i = info[beast]
        if i and InZone(i.zone, names) then
            out[#out + 1] = { beast = beast, family = i.family, level = i.level, zone = i.zone, skills = skills,
                tooHigh = Low(i.level) > (UnitLevel("player") or 1) }
        end
    end
    table.sort(out, function(a, b)
        if Low(a.level) ~= Low(b.level) then return Low(a.level) < Low(b.level) end
        return a.beast < b.beast
    end)
    return out
end

-- The same without the skills you ignore, for the floating icon; the This Zone page shows everything.
function ZoneAlerts.AlertEntries()
    local out = {}
    for _, e in ipairs(ZoneAlerts.SkillEntries()) do
        e.skills = Pet.Wanted(e.skills)
        if #e.skills > 0 then out[#out + 1] = e end
    end
    return out
end

-- The rare tames in this zone (entries of Rares.LIST).
function ZoneAlerts.RareEntries()
    local out = {}
    local names = ZoneNames()
    for _, r in ipairs(Rares.LIST) do
        if InZone(r.zone, names) then out[#out + 1] = r end
    end
    table.sort(out, function(a, b)
        if Low(a.level) ~= Low(b.level) then return Low(a.level) < Low(b.level) end
        return a.name < b.name
    end)
    return out
end

local function SkillCount(entries)
    local n = 0
    for _, e in ipairs(entries) do n = n + #e.skills end
    return n
end

local function SkillText(skills)
    local parts = {}
    for _, s in ipairs(skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    return table.concat(parts, ", ")
end

-- ── The two icons ────────────────────────────────────────────────
local DEFS = {
    skill = {
        frameName = "XalsBeastmasterSkillAlert", art = DIR .. "SkillAlert.png",
        pos = "skillIconPos", scale = "skillIconScale", hide = "skillIconHide",
        default = { x = 250, y = 260 },
    },
    rare = {
        frameName = "XalsBeastmasterRareAlert", art = DIR .. "RareAlert.png",
        pos = "rareIconPos", scale = "rareIconScale", hide = "rareIconHide",
        default = { x = 250, y = 200 }, glow = GOLD,
    },
}
local icons = {}

local function DB() return addonTable.Engine.GetDB() end

local function GlowColor(def)
    return def.glow or addonTable.MenuArt.COLOR.blue
end

local function Tooltip(key, owner)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    local zone = GetZoneText()
    if key == "skill" then
        GameTooltip:SetText("Xal's Beastmaster", Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
        local entries = ZoneAlerts.AlertEntries()
        GameTooltip:AddLine(SkillCount(entries) .. " skills you can learn in " .. zone, 1, 1, 1)
        for _, e in ipairs(entries) do
            local line = e.beast .. " (level " .. e.level .. "): " .. SkillText(e.skills)
            if e.tooHigh then
                GameTooltip:AddLine(line .. " - can't tame yet", 0.9, 0.45, 0.4)
            else
                GameTooltip:AddLine(line, 1, 1, 1)
            end
            local food = addonTable.Pet.Food(e.family)
            if food then GameTooltip:AddLine("   " .. food, 0.8, 0.8, 0.8) end
            if addonTable.Pet.NoFood(e.family) then GameTooltip:AddLine("   No food for it in your bags", 0.9, 0.45, 0.4) end
        end
        GameTooltip:AddLine("|cff999999Right-click:|r open this zone's list")
    else
        GameTooltip:SetText("Rare tame here", GOLD[1], GOLD[2], GOLD[3])
        for _, r in ipairs(ZoneAlerts.RareEntries()) do
            GameTooltip:AddLine(r.name .. ", level " .. r.level .. " " .. r.family, 1, 1, 1)
            local skills = {}
            for _, s in ipairs(r.skills) do skills[#skills + 1] = s[1] .. " " .. s[2] end
            GameTooltip:AddLine("Teaches " .. (#skills > 0 and table.concat(skills, ", ") or "no special skill"), 0.8, 0.8, 0.8)
            local food = addonTable.Pet.Food(r.family)
            if food then GameTooltip:AddLine(food, 0.8, 0.8, 0.8) end
            if addonTable.Pet.NoFood(r.family) then GameTooltip:AddLine("No food for it in your bags", 0.9, 0.45, 0.4) end
        end
        GameTooltip:AddLine("|cff999999Click:|r open Rare Tames")
    end
    GameTooltip:Show()
end

local function Build(key)
    if icons[key] then return icons[key] end
    local def = DEFS[key]
    local db = DB()

    local f = CreateFrame("Button", def.frameName, UIParent)
    f:SetSize(ICON_SIZE, ICON_SIZE)
    f:SetFrameStrata("MEDIUM")
    addonTable.MapLayer.Add(f)
    addonTable.Positions.Add(def.pos, f)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- scale first, then position: offsets are in the frame's own scaled units
    f:SetScale(db[def.scale] or 1.0)
    local pos = db[def.pos]
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", def.default.x, def.default.y)
    end

    -- a soft pulsing glow behind the art, additive so it reads as light
    local gc = GlowColor(def)
    local glow = f:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture("Interface\\Cooldown\\star4")
    glow:SetBlendMode("ADD")
    glow:SetSize(ICON_SIZE * 2.4, ICON_SIZE * 2.4)
    glow:SetPoint("CENTER")
    glow:SetVertexColor(gc[1], gc[2], gc[3])
    f.glow = glow
    local anim = glow:CreateAnimationGroup()
    anim:SetLooping("BOUNCE")
    local alpha = anim:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0.35)
    alpha:SetToAlpha(0.85)
    alpha:SetDuration(1.1)
    alpha:SetSmoothing("IN_OUT")
    f.glowAnim = anim

    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(def.art)

    -- the count badge: a round indicator with a thin dark ring behind it
    local size = math.floor(ICON_SIZE * BADGE_RATIO + 0.5)
    local ring = f:CreateTexture(nil, "OVERLAY", nil, 1)
    ring:SetTexture("Interface\\COMMON\\Indicator-Gray")
    ring:SetSize(size + 4, size + 4)
    ring:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 4, -4)
    ring:SetVertexColor(Brand.BG[1], Brand.BG[2], Brand.BG[3])
    f.badgeRing = ring
    local badge = f:CreateTexture(nil, "OVERLAY", nil, 2)
    badge:SetTexture("Interface\\COMMON\\Indicator-Gray")
    badge:SetSize(size, size)
    badge:SetPoint("CENTER", ring, "CENTER", 0, 0)
    badge:SetVertexColor(gc[1], gc[2], gc[3])
    f.badge = badge
    -- white, outlined, bold: readable on any badge color
    local text = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 14, "OUTLINE", 1, 1, 1)
    text:SetDrawLayer("OVERLAY", 7)
    text:SetPoint("CENTER", badge, "CENTER", 0, 0)
    f.badgeText = text

    f:SetScript("OnDragStart", function(self) self:StartMoving() end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        DB()[def.pos] = { point = point, relPoint = relPoint, x = x, y = y }
    end)

    f:SetScript("OnClick", function(_, button)
        -- the rare icon opens its page with either button; the skill icon with the right one
        if button == "RightButton" or key == "rare" then
            addonTable.MainWindow:ShowTab(key == "skill" and "This Zone" or "Rare Tames")
        end
    end)
    f:SetScript("OnEnter", function(self) Tooltip(key, self) end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)

    icons[key] = f
    return f
end

local function Enabled(key)
    return not DB()[DEFS[key].hide]
end

local function UpdateOne(key)
    local count
    if Enabled(key) then
        if key == "skill" then count = SkillCount(ZoneAlerts.AlertEntries())
        else count = #ZoneAlerts.RareEntries() end
    end
    if not count or count == 0 then
        if icons[key] then icons[key]:Hide() end
        return
    end
    local f = Build(key)
    f.badgeText:SetText(tostring(count))
    f:Show()
    if not f.glowAnim:IsPlaying() then f.glowAnim:Play() end
end

function ZoneAlerts:Update()
    UpdateOne("skill")
    UpdateOne("rare")
end

-- ── Settings hooks ───────────────────────────────────────────────
function ZoneAlerts:SetShown(key, shown)
    DB()[DEFS[key].hide] = (not shown) or nil
    UpdateOne(key)
end

function ZoneAlerts:IsShown(key)
    return Enabled(key)
end

function ZoneAlerts:ApplyScale(key)
    if icons[key] then icons[key]:SetScale(DB()[DEFS[key].scale] or 1.0) end
end

function ZoneAlerts:ResetPosition(key)
    local def = DEFS[key]
    DB()[def.pos] = nil
    if icons[key] then
        icons[key]:ClearAllPoints()
        icons[key]:SetPoint("CENTER", UIParent, "CENTER", def.default.x, def.default.y)
    end
end

-- After a skin change: the skill icon's glow and badge take the skin's accent (the rare icon stays gold).
function ZoneAlerts:ApplySkin()
    for key, f in pairs(icons) do
        local gc = GlowColor(DEFS[key])
        f.glow:SetVertexColor(gc[1], gc[2], gc[3])
        f.badge:SetVertexColor(gc[1], gc[2], gc[3])
        f.badgeRing:SetVertexColor(Brand.BG[1], Brand.BG[2], Brand.BG[3])
    end
end

-- ── Events ───────────────────────────────────────────────────────
local frame = CreateFrame("Frame")
local initialized, pending = false, false

local function Soon()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        ZoneAlerts:Update()
    end)
end

function ZoneAlerts:Init()
    initialized = true
    frame:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    frame:RegisterEvent("ZONE_CHANGED")
    frame:RegisterEvent("ZONE_CHANGED_INDOORS")
    frame:RegisterEvent("PLAYER_ENTERING_WORLD")
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:RegisterEvent("PLAYER_LEVEL_UP")
    frame:SetScript("OnEvent", function()
        if initialized then Soon() end
    end)
    -- logging in fires no zone event, and the zone text can still be empty on the first look
    C_Timer.After(2, function() ZoneAlerts:Update() end)
end
