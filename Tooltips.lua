-- Tooltips.lua
-- Xal's Beastmaster - lines on a beast's tooltip (what it teaches, attack speed, diet), what another hunter's pet
-- used to be, and when a rare was last seen.
--
-- The attack speed is read from the beast itself when the game allows it, and kept, so the lists fill in as you
-- play. Values the game keeps secret are left alone.

local addonName, addonTable = ...
local Tooltips = addonTable.Tooltips
local PetData = addonTable.PetData

local HEAD = { 0.91, 0.78, 0.47 }

local teaches       -- beast name -> { { skill, rank }, ... }
local byId          -- creature ID -> beast name

local function DB() return addonTable.Engine.GetDB() end

local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

local function Teaches(name)
    if not teaches then
        teaches = {}
        local function Add(beast, skill, rank)
            teaches[beast] = teaches[beast] or {}
            for _, s in ipairs(teaches[beast]) do
                if s[1] == skill and s[2] == rank then return end
            end
            table.insert(teaches[beast], { skill, rank })
        end
        for _, ability in ipairs(PetData.ABILITIES) do
            for _, r in ipairs(ability.ranks) do
                for _, t in ipairs(r.teachers) do Add(t[1], ability.name, r.rank) end
            end
        end
        for _, rare in ipairs(addonTable.Rares.LIST) do
            for _, s in ipairs(rare.skills) do Add(rare.name, s[1], s[2]) end
        end
    end
    return teaches[name]
end

local function CreatureID(unit, kind)
    local guid = UnitGUID(unit)
    if type(guid) ~= "string" or Secret(guid) then return nil end
    return tonumber(guid:match("^" .. kind .. "%-[^%-]+%-[^%-]+%-[^%-]+%-[^%-]+%-(%d+)%-"))
end

local function Speed(unit)
    if not UnitAttackSpeed then return nil end
    local ok, speed = pcall(UnitAttackSpeed, unit)
    if ok and speed and not Secret(speed) and speed > 0 then
        return math.floor(speed * 10 + 0.5) / 10
    end
end

-- ── Sightings ────────────────────────────────────────────────────
local function Saw(unit)
    if not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsDead(unit) then return end
    local name = UnitName(unit)
    if not name or Secret(name) then return end
    if addonTable.Rares.BY_NAME[name] and not UnitPlayerControlled(unit) then
        local db = DB()
        db.lastSeen = db.lastSeen or {}
        db.lastSeen[name] = time()
        -- only a hunter gets here: Tooltips is started after the hunter check
        addonTable.RareAlert.Seen(name)
    end
end

-- The line for a rare in our lists, or nil for a beast that is not a rare.
function Tooltips.LastSeen(name)
    if not addonTable.Rares.BY_NAME[name] then return nil end
    local at = DB().lastSeen and DB().lastSeen[name]
    return at and ("Last seen " .. date("%b %d, %H:%M", at)) or "You have not seen it yet"
end

-- Hovering a rare's card in our lists says when you last saw it.
function Tooltips.Hover(frame, name)
    local line = Tooltips.LastSeen(name)
    if not line then return end
    frame:EnableMouse(true)
    frame:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(name, HEAD[1], HEAD[2], HEAD[3])
        GameTooltip:AddLine(Tooltips.LastSeen(name), 1, 1, 1)
        GameTooltip:Show()
    end)
    frame:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

-- ── The unit tooltip ─────────────────────────────────────────────
local function OnUnit(tt)
    if tt ~= GameTooltip then return end
    local _, unit = tt:GetUnit()
    if not unit or Secret(unit) or not UnitExists(unit) or UnitIsPlayer(unit) then return end
    if UnitIsUnit(unit, "pet") then return end     -- your own pet has its own lines
    local family = UnitCreatureFamily(unit)
    if not family or Secret(family) then return end

    if UnitPlayerControlled(unit) then
        -- another hunter's pet: what it was before it was tamed
        if DB().petTip == false then return end
        local id = CreatureID(unit, "Pet")
        if not id then return end
        if not byId then
            byId = {}
            for name, npc in pairs(addonTable.NpcData) do byId[npc] = name end
        end
        if byId[id] then
            tt:AddLine("Tamed from: " .. byId[id], HEAD[1], HEAD[2], HEAD[3])
            local rare = addonTable.Rares.BY_NAME[byId[id]]
            if rare then tt:AddLine("A rare tame, from " .. rare.zone, 1, 1, 1) end
        end
        return
    end

    local name = UnitName(unit)
    if not name or Secret(name) then return end
    local skills = Teaches(name)
    local food = addonTable.Pet.Food(family)
    if not skills and not food then return end     -- not a beast you can tame

    local speed = Speed(unit)
    if speed then
        DB().speeds = DB().speeds or {}
        DB().speeds[name] = speed
    else
        speed = addonTable.Journal.Speed(name)
    end
    if DB().beastTip == false then return end

    if skills then
        local _, known = addonTable.Pet.Unlearned()
        for _, s in ipairs(skills) do
            local has = known and known[s[1]] and known[s[1]][s[2]]
            if has then
                tt:AddLine("Teaches " .. s[1] .. " " .. s[2] .. " (learned)", 0.35, 0.9, 0.4)
            else
                tt:AddLine("Teaches " .. s[1] .. " " .. s[2], 1, 0.55, 0.35)
            end
        end
    end
    if speed then tt:AddLine("Attack speed " .. speed, 1, 1, 1) end
    if food then tt:AddLine(food, 0.8, 0.8, 0.8) end
end

local events = CreateFrame("Frame")
function Tooltips:Init()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, OnUnit)
    end
    events:RegisterEvent("NAME_PLATE_UNIT_ADDED")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_TARGET_CHANGED" then
            Saw("target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            Saw("mouseover")
        else
            Saw(unit)
        end
    end)
end
