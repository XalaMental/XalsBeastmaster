-- NamePlates.lua
-- Xal's Beastmaster - a marker on the nameplate of any beast that teaches a pet skill you have not learned.
--
-- It works out, whenever your spells change, which beasts (by name) teach a skill rank you have not learned:
-- the teachers PetData lists plus the rares in Rares.lua. When a nameplate appears for one of those beasts it
-- gets the skill's icon and the skill names. Game calls (confirmed in
-- WoW Forever through an installed add-on): NAME_PLATE_UNIT_ADDED / NAME_PLATE_UNIT_REMOVED and
-- C_NamePlate.GetNamePlateForUnit.

local addonName, addonTable = ...
local NamePlates = addonTable.NamePlates
local Brand = addonTable.BrandStyle
local Pet = addonTable.Pet
local PetData = addonTable.PetData

local wanted = {}      -- beast name -> { { skill, rank }, ... }
local active = {}      -- unit token -> nameplate frame
local frame = CreateFrame("Frame")

local function Enabled()
    return addonTable.Engine.GetDB().nameplates ~= false
end

-- ── What you can learn, by beast ─────────────────────────────────
-- Your training book, not the pet: Pet.Unlearned lists every skill rank above the highest one you know that
-- you have the level to learn, by the beast that teaches it (rares included). It says nothing when the game
-- cannot tell what you know.
local function Rebuild()
    wanted = {}
    for beast, skills in pairs(Pet.Unlearned() or {}) do
        local keep = Pet.Wanted(skills)
        if #keep > 0 then wanted[beast] = keep end
    end
end
-- ── The marker ───────────────────────────────────────────────────
-- One icon per skill (the skill's own spell icon, with its rank in the corner), side by side above the plate.
local MAX_ICONS, SIZE, GAP = 4, 26, 3

local function Marker(plate)
    if plate.xalsBeastmaster then return plate.xalsBeastmaster end
    local m = CreateFrame("Frame", nil, plate)
    m:SetSize(SIZE, SIZE)
    m:SetFrameStrata("LOW")
    m:SetPoint("BOTTOM", plate, "TOP", 0, 14)
    m.icons = {}
    for i = 1, MAX_ICONS do
        local b = CreateFrame("Frame", nil, m)
        b:SetSize(SIZE, SIZE)
        -- an iron edge behind the icon so it stands out from the plate
        addonTable.MenuArt.Edge(b)
        b.tex = b:CreateTexture(nil, "ARTWORK")
        b.tex:SetAllPoints()
        b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.rank = Brand.FS(b, "", Brand.BODY_FONT_PATH_SEMIBOLD, 12, "OUTLINE", 1, 1, 1)
        b.rank:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 1, 1)
        -- a star on a skill your main pet needs
        b.star = b:CreateTexture(nil, "OVERLAY")
        b.star:SetSize(14, 14)
        b.star:SetPoint("CENTER", b, "TOPLEFT", 1, -1)
        b.star:SetTexture(addonTable.MainPet.STAR)
        b.star:Hide()
        b:Hide()
        m.icons[i] = b
    end
    plate.xalsBeastmaster = m
    return m
end

local function Update(unit)
    local plate = active[unit]
    if not plate then return end
    local m = plate.xalsBeastmaster
    local name = UnitName(unit)
    local skills = name and Enabled() and wanted[name]
    if not skills or UnitIsPlayer(unit) then
        if m then m:Hide() end
        return
    end
    m = Marker(plate)
    -- the ones your main pet needs come first, so they are never among those left off
    local ordered, rest = {}, {}
    for _, s in ipairs(skills) do
        local list = addonTable.MainPet.Needs(s[1], s[2]) and ordered or rest
        list[#list + 1] = s
    end
    for _, s in ipairs(rest) do ordered[#ordered + 1] = s end
    skills = ordered
    local shown = math.min(#skills, MAX_ICONS)
    for i = 1, MAX_ICONS do
        local b = m.icons[i]
        local s = skills[i]
        if s and i <= shown then
            local ids = PetData.SPELLS[s[1]] and PetData.SPELLS[s[1]][s[2]]
            local tex = ids and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(ids.pet)
            b.tex:SetTexture(tex or "Interface\\Icons\\Ability_Hunter_BeastCall")
            b.rank:SetText(s[2])
            b.star:SetShown(addonTable.MainPet.Needs(s[1], s[2]))
            b:ClearAllPoints()
            b:SetPoint("LEFT", m, "LEFT", (i - 1) * (SIZE + GAP), 0)
            b:Show()
        else
            b:Hide()
        end
    end
    -- centered over the plate whatever the number of icons
    m:SetWidth(shown * SIZE + (shown - 1) * GAP)

    m:Show()
    -- and say so once with a pop-up (NearAlert keeps it quiet)
    addonTable.NearAlert.Notice(name, skills)
end
local function UpdateAll()
    for unit in pairs(active) do Update(unit) end
end

-- ── Events ───────────────────────────────────────────────────────
local pending = false
local function Refresh()
    if pending then return end
    pending = true
    C_Timer.After(0.5, function()
        pending = false
        Rebuild()
        UpdateAll()
    end)
end

function NamePlates:Init()
    frame:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    frame:RegisterEvent("NAME_PLATE_UNIT_REMOVED")
    frame:RegisterEvent("UNIT_PET")
    frame:RegisterEvent("SPELLS_CHANGED")
    frame:SetScript("OnEvent", function(_, event, unit)
        if event == "NAME_PLATE_UNIT_ADDED" then
            local plate = C_NamePlate.GetNamePlateForUnit(unit)
            if plate then
                active[unit] = plate
                -- the shopping list's own pop-up goes first, so it is the one you see
                addonTable.Shopping.Seen(unit)
                Update(unit)
            end
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            local plate = active[unit]
            if plate and plate.xalsBeastmaster then plate.xalsBeastmaster:Hide() end
            active[unit] = nil
        elseif event == "UNIT_PET" then
            if unit == "player" then Refresh() end
        else
            Refresh()
        end
    end)
    Refresh()
end

-- The settings switch calls this so the marker appears or goes away right away.
function NamePlates:Apply()
    Rebuild()
    UpdateAll()
end
