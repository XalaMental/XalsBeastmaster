-- Journal.lua
-- Xal's Beastmaster - which beasts you have tamed, and what each one knew when you tamed it.
--
-- A pet's own ID carries the ID of the creature it was, so a renamed pet still counts. What a beast knew is only
-- recorded when we saw the tame happen (Tame Beast on it, then it is your pet), so skills you trained later are
-- never mistaken for its own. A recorded skill our lists did not have is added to them.

local addonName, addonTable = ...
local Journal = addonTable.Journal
local PetData = addonTable.PetData

local TAME_BEAST = 1515

local byId          -- creature ID -> beast name
local taming        -- { name, time, zone } while a tame is going

local function DB() return addonTable.Engine.GetDB() end

function Journal.Tamed(name)
    local t = DB().tamed
    return t and t[name] or false
end

local function Mark(name)
    if not name then return end
    local db = DB()
    db.tamed = db.tamed or {}
    if not db.tamed[name] then
        db.tamed[name] = true
        addonTable.MainWindow:RefreshTab("Bestiary")
    end
end

-- The attack speed we have for a beast, or nil.
local speeds
function Journal.Speed(name)
    if not speeds then
        speeds = {}
        for _, r in ipairs(addonTable.Rares.LIST) do speeds[r.name] = r.speed end
    end
    -- one read off the beast itself wins over our list
    local seen = DB().speeds
    return seen and seen[name] or speeds[name]
end

local function PetBeast()
    local guid = UnitExists("pet") and UnitGUID("pet")
    if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then return nil end
    local id = tonumber(guid:match("^Pet%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-"))
    if not id then return nil end
    if not byId then
        byId = {}
        for name, npc in pairs(addonTable.NpcData) do byId[npc] = name end
    end
    return byId[id]
end

-- Adds one recorded beast to the teacher lists, where it is not there already.
local function Merge(name, record)
    for _, ability in ipairs(PetData.ABILITIES) do
        local rank = record.skills[ability.name]
        if rank then
            for _, r in ipairs(ability.ranks) do
                if r.rank == rank then
                    local have = false
                    for _, t in ipairs(r.teachers) do
                        if t[1] == name then have = true end
                    end
                    if not have then
                        r.teachers[#r.teachers + 1] = { name, record.family, tostring(record.level), record.zone }
                    end
                end
            end
        end
    end
end

local function Record(tame)
    if not UnitExists("pet") or UnitName("pet") ~= tame.name then return end
    local snap = addonTable.Pet.Read()
    if not snap or not snap.family then return end
    local db = DB()
    db.recorded = db.recorded or {}
    db.recorded[tame.name] = { family = snap.family, level = snap.level, zone = tame.zone, skills = snap.abilities }
    Merge(tame.name, db.recorded[tame.name])
    Mark(tame.name)
end

local function Check()
    Mark(PetBeast())
    local tame = taming
    if tame and GetTime() - tame.time < 60 and UnitExists("pet") and UnitName("pet") == tame.name then
        taming = nil
        Record(tame)
    end
end

local events = CreateFrame("Frame")
function Journal:Init()
    for name, record in pairs(DB().recorded or {}) do Merge(name, record) end
    events:RegisterEvent("UNIT_PET")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
    events:SetScript("OnEvent", function(_, event, unit, _, spellID)
        if event == "UNIT_SPELLCAST_CHANNEL_START" then
            if spellID == TAME_BEAST and UnitExists("target") then
                taming = { name = UnitName("target"), time = GetTime(), zone = GetZoneText() }
            end
        elseif event == "PLAYER_ENTERING_WORLD" or unit == "player" then
            C_Timer.After(2, Check)
        end
    end)
end
