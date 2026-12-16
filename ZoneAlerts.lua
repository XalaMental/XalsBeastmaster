-- ZoneAlerts.lua
-- Xal's Beastmaster - two icons in one column you can drag anywhere (the pop-ups slide out to its right). Each
-- is always on screen; its number and gold ring show while the zone you are standing in has something for it:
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

local ICON_SIZE = 42
local TEX = "Interface\\AddOns\\XalsBeastmaster\\Textures\\"
local DIR = TEX .. "ZoneAlerts\\"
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
        scale = "skillIconScale", hide = "skillIconHide",
    },
    rare = {
        frameName = "XalsBeastmasterRareIcon", art = DIR .. "RareAlert.png",
        scale = "rareIconScale", hide = "rareIconHide",
    },
}
local ORDER = { "skill", "rare" }
local ICON_GAP = 10
local BAR_PAD = 8          -- leather showing around the icons
local icons = {}

local function DB() return addonTable.Engine.GetDB() end

-- ── The column ───────────────────────────────────────────────────
-- Both icons sit in one column; dragging either moves the column, and every pop-up comes off its right side
-- (see LearnAlert.lua). The column keeps one fixed size so its top never moves when an icon comes or goes.
local column

local function ColumnHeight()
    local h = 0
    for i, key in ipairs(ORDER) do
        h = h + ICON_SIZE * (tonumber(DB()[DEFS[key].scale]) or 1) + (i > 1 and ICON_GAP or 0)
    end
    return h
end

local function PlaceColumn()
    local pos = DB().alertColPos or DB().skillIconPos
    column:ClearAllPoints()
    if pos and pos.point then
        column:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        column:SetPoint("TOPLEFT", UIParent, "TOPLEFT", 60, -280)
    end
end

function ZoneAlerts.Column()
    if column then return column end
    column = CreateFrame("Frame", "XalsBeastmasterAlertColumn", UIParent)
    column:SetSize(ICON_SIZE * 2, ICON_SIZE)
    column:SetMovable(true)
    column:SetClampedToScreen(true)
    PlaceColumn()
    addonTable.Positions.Add("alertColPos", column)
    -- the bar behind the icons: leather with an iron edge, as tall as the icons that are showing
    column.bar = CreateFrame("Frame", nil, column)
    column.bar:SetPoint("TOPLEFT", column, "TOPLEFT", 0, 0)
    column.bar:SetFrameLevel(column:GetFrameLevel())
    addonTable.MenuArt.Rounded(column.bar)
    addonTable.MapLayer.Add(column.bar)
    column.bar:Hide()
    return column
end

-- Sets each shown icon under the one above it, inside the bar.
local function Layout()
    local col = ZoneAlerts.Column()
    local widest, y, any = ICON_SIZE, BAR_PAD, false
    for _, key in ipairs(ORDER) do
        local f = icons[key]
        if f and f:IsShown() then
            local scale = f:GetScale()
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", col, "TOPLEFT", BAR_PAD / scale, -y / scale)
            y = y + ICON_SIZE * scale + ICON_GAP
            widest = math.max(widest, ICON_SIZE * scale)
            any = true
        end
    end
    col.bar:SetSize(widest + BAR_PAD * 2, y - ICON_GAP + BAR_PAD)
    col.bar:SetShown(any)
    col:SetSize(widest + BAR_PAD * 2, ColumnHeight() + BAR_PAD * 2)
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

    local f = CreateFrame("Button", def.frameName, ZoneAlerts.Column())
    f:SetSize(ICON_SIZE, ICON_SIZE)
    f:SetFrameStrata("MEDIUM")
    addonTable.MapLayer.Add(f)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:RegisterForClicks("LeftButtonUp", "RightButtonUp")

    -- scale first, then position (see Layout): offsets are in the frame's own scaled units
    f:SetScale(db[def.scale] or 1.0)

    -- a round dark chip with a ring behind the art; the ring turns gold while the zone has something
    f.chip = f:CreateTexture(nil, "BACKGROUND")
    f.chip:SetAllPoints()
    f.chip:SetTexture(TEX .. "AlertChip")

    local tex = f:CreateTexture(nil, "ARTWORK")
    tex:SetPoint("TOPLEFT", f, "TOPLEFT", 4, -4)
    tex:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -4, 4)
    tex:SetTexture(def.art)

    -- the count: a small dark round badge with a gold ring and gold number, bottom right
    local badge = f:CreateTexture(nil, "OVERLAY", nil, 1)
    badge:SetTexture(TEX .. "AlertBadge")
    badge:SetSize(18, 18)
    badge:SetPoint("CENTER", f, "BOTTOMRIGHT", -3, 3)
    f.badge = badge
    local text = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 11, nil, 0.91, 0.78, 0.47)
    text:SetDrawLayer("OVERLAY", 7)
    text:SetPoint("CENTER", badge, "CENTER", 0, 0)
    f.badgeText = text

    -- dragging an icon moves the whole column
    f:SetScript("OnDragStart", function() ZoneAlerts.Column():StartMoving() end)
    f:SetScript("OnDragStop", function()
        local col = ZoneAlerts.Column()
        col:StopMovingOrSizing()
        local point, _, relPoint, x, y = col:GetPoint()
        DB().alertColPos = { point = point, relPoint = relPoint, x = x, y = y }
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

-- Both icons are always in the column (unless switched off in the settings). The count badge and the glow
-- only show while the zone has something for that icon.
local function UpdateOne(key)
    if not Enabled(key) then
        if icons[key] then icons[key]:Hide() end
        return
    end
    local count
    if key == "skill" then count = SkillCount(ZoneAlerts.AlertEntries())
    else count = #ZoneAlerts.RareEntries() end
    local f = Build(key)
    f:Show()
    local has = count > 0
    f.badgeText:SetText(has and tostring(count) or "")
    f.badge:SetShown(has)
    f.chip:SetTexture(TEX .. (has and "AlertChipGold" or "AlertChip"))
end

function ZoneAlerts:Update()
    UpdateOne("skill")
    UpdateOne("rare")
    Layout()
end

-- ── Settings hooks ───────────────────────────────────────────────
function ZoneAlerts:SetShown(key, shown)
    DB()[DEFS[key].hide] = (not shown) or nil
    UpdateOne(key)
    Layout()
end

function ZoneAlerts:IsShown(key)
    return Enabled(key)
end

function ZoneAlerts:ApplyScale(key)
    if icons[key] then icons[key]:SetScale(DB()[DEFS[key].scale] or 1.0) end
    Layout()
end

-- Puts the whole column back where it starts.
function ZoneAlerts:ResetPosition()
    DB().alertColPos, DB().skillIconPos = nil, nil
    PlaceColumn()
end

-- After a skin change: nothing to do, the bar and chips are the leather look's own fixed colors.
function ZoneAlerts:ApplySkin()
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
