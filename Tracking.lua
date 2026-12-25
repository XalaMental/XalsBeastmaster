-- Tracking.lua
-- Xal's Beastmaster - target an enemy and your tracking switches to match its type.
--
-- Uses the game's own minimap tracking list (C_Minimap.SetTracking), which installed add-ons do on Forever; no
-- button or cast is needed. Inside dungeons the game hides a target's type from add-ons, so nothing switches there.

local addonName, addonTable = ...
local Tracking = addonTable.Tracking

-- creature type number -> the hunter's tracking spell for it
local SPELL_BY_TYPE = {
    [1] = 1494,     -- Beast
    [2] = 19879,    -- Dragonkin
    [3] = 19878,    -- Demon
    [4] = 19880,    -- Elemental
    [5] = 19882,    -- Giant
    [6] = 19884,    -- Undead
    [7] = 19883,    -- Humanoid
}

local function DB() return addonTable.Engine.GetDB() end

local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

local function Switch()
    if DB().autoTrack == false then return end
    if not Plain(UnitExists("target")) or Plain(UnitIsDead("target"))
        or not Plain(UnitCanAttack("player", "target")) then
        return
    end
    local _, typeID = UnitCreatureType("target")
    local spell = Plain(typeID) and SPELL_BY_TYPE[typeID]
    if not spell or not IsPlayerSpell(spell) then return end
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local info = C_Minimap.GetTrackingInfo(i)
        if type(info) == "table" and Plain(info.spellID) == spell then
            if not info.active then pcall(C_Minimap.SetTracking, i, true) end
            return
        end
    end
end

-- ── Tracking comes back after a death ────────────────────────────
-- Dying turns tracking off. What was on while you were alive is remembered (by spell) and switched back on.
local kept = {}
local died, savePending = false, false

-- every tracking spell on the minimap list: fn(index, spellID, active)
local function EachSpell(fn)
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local info = C_Minimap.GetTrackingInfo(i)
        if type(info) == "table" and Plain(info.spellID) then fn(i, info.spellID, info.active) end
    end
end

local function Remember()
    savePending = false
    if died or UnitIsDeadOrGhost("player") then return end
    kept = {}
    EachSpell(function(_, spell, active)
        if active then kept[spell] = true end
    end)
end

-- a moment later, so the clearing that comes with a death is never taken for your own choice
local function RememberSoon()
    if savePending then return end
    savePending = true
    C_Timer.After(1, Remember)
end

local function Restore()
    if UnitIsDeadOrGhost("player") then return end
    if DB().keepTrack ~= false then
        EachSpell(function(i, spell, active)
            if kept[spell] and not active then pcall(C_Minimap.SetTracking, i, true) end
        end)
    end
    died = false
    RememberSoon()
end

local events = CreateFrame("Frame")
function Tracking:Init()
    if not (C_Minimap and C_Minimap.SetTracking and C_Minimap.GetTrackingInfo) then return end
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("MINIMAP_UPDATE_TRACKING")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_DEAD")
    events:RegisterEvent("PLAYER_ALIVE")     -- also fires on releasing to a ghost: Restore waits that out
    events:RegisterEvent("PLAYER_UNGHOST")
    events:SetScript("OnEvent", function(_, event)
        if event == "PLAYER_TARGET_CHANGED" then
            Switch()
        elseif event == "PLAYER_DEAD" then
            died = true
        elseif event == "PLAYER_ALIVE" or event == "PLAYER_UNGHOST" then
            if died then C_Timer.After(1, Restore) end
        else
            RememberSoon()
        end
    end)
end
