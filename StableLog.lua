-- StableLog.lua
-- Xal's Beastmaster - a log of your pets. A stabled pet cannot be read, and it does not change while it is stabled,
-- so every pet's skills are saved while it is out and shown from the log once it is stabled.
--
-- Each pet is saved under its name: { name, family, level, abilities = { skill = rank }, time }. Opening the stable
-- master's window reads the stable (name, level and family of every slot, the same way OneForAll and Oracle of
-- Azeroth read it): pets in it that were never out since this log began are listed without skills, and a pet that
-- is no longer in the stable or out (released) is dropped from the log.

local addonName, addonTable = ...
local StableLog = addonTable.StableLog
local Pet = addonTable.Pet

local function DB() return addonTable.Engine.GetDB() end

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Log()
    local db = DB()
    db.petLog = db.petLog or {}
    return db.petLog
end

-- Saves the pet that is out now. A pet whose spellbook cannot be read yet keeps the skills saved before.
function StableLog.Save()
    if not UnitExists("pet") then return end
    local snap = Pet.Read()
    if not snap then return end
    local name, family = Plain(snap.name), Plain(snap.family)
    if type(name) ~= "string" or type(family) ~= "string" then return end
    addonTable.MainPet.Update(snap)
    local log = Log()
    local entry = log[name]
    local hasSkills = next(snap.abilities) ~= nil
    if entry and entry.abilities and not hasSkills then
        entry.family, entry.level = family, snap.level
        return
    end
    log[name] = { name = name, family = family, level = snap.level, abilities = snap.abilities, time = snap.time }
end

-- Every logged pet that My Pet is not already showing, by name: with a main pet picked that is every other pet,
-- including one that is out; without one, every pet that is not out.
function StableLog.List()
    local out = {}
    local active = UnitExists("pet") and UnitName("pet") or nil
    local main = addonTable.MainPet.Get()
    for name, entry in pairs(Log()) do
        local skip
        if main then
            skip = addonTable.MainPet.Is(name, entry.family)
        else
            skip = name == active
        end
        if not skip then out[#out + 1] = entry end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- Read while the stable master's window is open.
function StableLog.ReadStable()
    if not (C_StableInfo and C_StableInfo.GetStablePetInfo) then return end
    local seen, count = {}, 0
    for slot = 1, 10 do
        local ok, info = pcall(C_StableInfo.GetStablePetInfo, slot)
        if ok and type(info) == "table" then
            local name = Plain(info.name)
            local family = Plain(info.familyName or info.family)
            if type(name) == "string" and name ~= "" then
                seen[name] = { family = type(family) == "string" and family or nil, level = Plain(info.level) }
                count = count + 1
            end
        end
    end
    if count == 0 then return end
    local log = Log()
    local active = UnitExists("pet") and UnitName("pet") or nil
    for name in pairs(log) do
        if not seen[name] and name ~= active then log[name] = nil end
    end
    for name, info in pairs(seen) do
        if not log[name] then
            log[name] = { name = name, family = info.family, level = info.level, time = time() }
        end
    end
    if addonTable.MainWindow and addonTable.MainWindow.Refresh then addonTable.MainWindow:Refresh() end
end

local pending = false
local function QueueSave(delay)
    if pending then return end
    pending = true
    C_Timer.After(delay, function()
        pending = false
        StableLog.Save()
    end)
end

local events = CreateFrame("Frame")
function StableLog:Init()
    events:RegisterEvent("UNIT_PET")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PET_STABLE_SHOW")
    events:RegisterEvent("PET_STABLE_UPDATE")
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_PET" then
            if unit == "player" then QueueSave(2) end
        elseif event == "PLAYER_ENTERING_WORLD" then
            QueueSave(5)
        elseif event == "SPELLS_CHANGED" then
            QueueSave(1)
        else
            C_Timer.After(0.5, StableLog.ReadStable)
        end
    end)
end
