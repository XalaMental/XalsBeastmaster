-- Shopping.lua
-- Xal's Beastmaster - the shopping list: skill ranks you are after, and beasts you want. It speaks up when a
-- beast on the list is seen, says on entering a zone what on the list can be found there, and can route you from
-- one to the next. A skill comes off the list when you learn it, a beast when you have it as your pet.

local addonName, addonTable = ...
local Shopping = addonTable.Shopping
local PetData = addonTable.PetData

local TAG = "|cffb88c38Xal's Beastmaster|r: "
local SAME_GAP = 300

local routing = false
local target            -- the beast the route is going to
local seenAt = {}

local function DB() return addonTable.Engine.GetDB() end

-- { skills = { [skill] = { [rank] = true } }, beasts = { [name] = true } } for this character
local function List()
    local db = DB()
    db.shopping = db.shopping or {}
    local who = UnitName("player") or "?"
    db.shopping[who] = db.shopping[who] or { skills = {}, beasts = {} }
    return db.shopping[who]
end

local function Low(level)
    return tonumber((tostring(level):match("^(%d+)"))) or 0
end

-- ── What is on the list ──────────────────────────────────────────
function Shopping.Has(skill, rank)
    local s = List().skills[skill]
    return s and s[rank] or false
end

function Shopping.HasBeast(name)
    return List().beasts[name] or false
end

local function Changed()
    if routing then Shopping.Next(true) end
    addonTable.MainWindow:RefreshTab("Shopping")
end

function Shopping.Toggle(skill, rank)
    local skills = List().skills
    skills[skill] = skills[skill] or {}
    skills[skill][rank] = (not skills[skill][rank]) or nil
    if not next(skills[skill]) then skills[skill] = nil end
    Changed()
end

function Shopping.ToggleBeast(name)
    local beasts = List().beasts
    beasts[name] = (not beasts[name]) or nil
    Changed()
end

-- { { skill, rank }, ... } in order, and { beast name, ... }
function Shopping.Entries()
    local skills, beasts = {}, {}
    for skill, ranks in pairs(List().skills) do
        for rank in pairs(ranks) do skills[#skills + 1] = { skill, rank } end
    end
    table.sort(skills, function(a, b)
        if a[1] ~= b[1] then return a[1] < b[1] end
        return a[2] < b[2]
    end)
    for name in pairs(List().beasts) do beasts[#beasts + 1] = name end
    table.sort(beasts)
    return skills, beasts
end

-- Every beast that teaches a rank: { { beast, family, level, zone }, ... }, rares included.
function Shopping.Teachers(skill, rank)
    local out, have = {}, {}
    for _, ability in ipairs(PetData.ABILITIES) do
        if ability.name == skill then
            for _, r in ipairs(ability.ranks) do
                if r.rank == rank then
                    for _, t in ipairs(r.teachers) do
                        out[#out + 1] = t
                        have[t[1]] = true
                    end
                end
            end
        end
    end
    for _, rare in ipairs(addonTable.Rares.LIST) do
        for _, s in ipairs(rare.skills) do
            if s[1] == skill and s[2] == rank and not have[rare.name] then
                out[#out + 1] = { rare.name, rare.family, rare.level, rare.zone }
                have[rare.name] = true
            end
        end
    end
    return out
end

-- The listed skills a beast teaches.
local function WantedFrom(name)
    local out = {}
    for _, e in ipairs((Shopping.Entries())) do
        for _, t in ipairs(Shopping.Teachers(e[1], e[2])) do
            if t[1] == name then
                out[#out + 1] = e
                break
            end
        end
    end
    return out
end

local function Text(skills)
    local parts = {}
    for _, s in ipairs(skills) do parts[#parts + 1] = addonTable.MainPet.Label(s[1], s[2]) end
    return table.concat(parts, ", ")
end

-- ── A listed beast is seen ───────────────────────────────────────
function Shopping.Seen(unit)
    if DB().shopAlert == false or InCombatLockdown() then return end
    if not unit or not UnitExists(unit) or UnitIsPlayer(unit) or UnitIsUnit(unit, "pet") or UnitIsDead(unit) then
        return
    end
    local name = UnitName(unit)
    if not name or (issecretvalue and issecretvalue(name)) then return end
    local now = GetTime()
    if seenAt[name] and now - seenAt[name] < SAME_GAP then return end
    local listed = Shopping.HasBeast(name)
    local skills = WantedFrom(name)
    -- a rank you are too low for cannot be learned yet: no alert
    if not listed and (#skills == 0 or (UnitLevel(unit) or 0) > (UnitLevel("player") or 1)) then return end
    seenAt[name] = now
    addonTable.NearAlert.Say(name, skills, "ON YOUR SHOPPING LIST",
        #skills > 0 and ("Teaches " .. Text(skills)) or "A beast you are looking for")
end

-- ── Entering a zone ──────────────────────────────────────────────
local function ZoneNotice()
    if DB().shopZone == false or InCombatLockdown() then return end
    local zone = GetZoneText()
    if not zone or zone == "" then return end
    local player = UnitLevel("player") or 1
    local function Here(place)
        for part in tostring(place):gmatch("[^,]+") do
            if part:match("^%s*(.-)%s*$") == zone then return true end
        end
        return false
    end
    local found = {}
    local skills, beasts = Shopping.Entries()
    for _, e in ipairs(skills) do
        for _, t in ipairs(Shopping.Teachers(e[1], e[2])) do
            if Here(t[4]) and Low(t[3]) <= player then
                found[#found + 1] = e
                break
            end
        end
    end
    local names = {}
    for _, name in ipairs(beasts) do
        for _, r in ipairs(addonTable.Rares.LIST) do
            if r.name == name and Here(r.zone) then names[#names + 1] = name end
        end
    end
    if #found == 0 and #names == 0 then return end
    local lines = {}
    if #found > 0 then lines[#lines + 1] = Text(found) end
    if #names > 0 then lines[#lines + 1] = table.concat(names, ", ") end
    addonTable.NearAlert.Say(zone, found, "FROM YOUR SHOPPING LIST, IN THIS ZONE", table.concat(lines, "\n"))
end

-- ── The route ────────────────────────────────────────────────────
function Shopping.Routing()
    return routing, target
end

local function ClearPin()
    if C_Map and C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
    addonTable.Rares.StopRoute()
end

function Shopping.Stop()
    if routing then ClearPin() end
    routing, target = false, nil
end

-- The nearest beast that gets you something on the list.
local function Nearest()
    local player = UnitLevel("player") or 1
    local best, done = nil, {}
    local function Try(name)
        if done[name] then return end
        done[name] = true
        local spot = addonTable.Spawns.Closest(name)
        if spot and spot.sameContinent and (not best or spot.yards < best.spot.yards) then
            best = { name = name, spot = spot }
        end
    end
    local skills, beasts = Shopping.Entries()
    for _, e in ipairs(skills) do
        for _, t in ipairs(Shopping.Teachers(e[1], e[2])) do
            if Low(t[3]) <= player then Try(t[1]) end
        end
    end
    for _, name in ipairs(beasts) do Try(name) end
    return best
end

-- Points at the next stop. With quiet, says nothing unless the stop changes.
function Shopping.Next(quiet)
    local best = Nearest()
    if not best then
        Shopping.Stop()
        print(TAG .. "nothing left on the shopping list that you can get on this continent.")
        return
    end
    if quiet and target == best.name then return end
    routing, target = true, best.name
    local spot = best.spot
    print(TAG .. "next on your list: " .. best.name .. (spot.zone and (" in " .. spot.zone) or "") .. ".")
    if C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap
        and C_Map.CanSetUserWaypointOnMap(spot.map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.map, spot.x / 100, spot.y / 100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    end
    if addonTable.Rares.CanRoute() then
        addonTable.Rares.Route({ map = spot.map, x = spot.x, y = spot.y, name = best.name })
    else
        addonTable.Rares.SuggestBearings()
    end
end

-- ── Crossing things off ──────────────────────────────────────────
local function CrossOff()
    local changed = false
    local _, known = addonTable.Pet.Unlearned()
    if known then
        for _, e in ipairs((Shopping.Entries())) do
            if known[e[1]] and known[e[1]][e[2]] then
                local s = List().skills[e[1]]
                s[e[2]] = nil
                if not next(s) then List().skills[e[1]] = nil end
                changed = true
            end
        end
    end
    if UnitExists("pet") then
        local name = UnitName("pet")
        if name and List().beasts[name] then
            List().beasts[name] = nil
            changed = true
        end
    end
    if changed then Changed() end
end

local events = CreateFrame("Frame")
function Shopping:Init()
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("UNIT_PET")
    events:RegisterEvent("PLAYER_TARGET_CHANGED")
    events:RegisterEvent("UPDATE_MOUSEOVER_UNIT")
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "PLAYER_TARGET_CHANGED" then
            Shopping.Seen("target")
        elseif event == "UPDATE_MOUSEOVER_UNIT" then
            Shopping.Seen("mouseover")
        elseif event == "ZONE_CHANGED_NEW_AREA" then
            C_Timer.After(3, ZoneNotice)
        elseif event == "SPELLS_CHANGED" or unit == "player" then
            C_Timer.After(2, CrossOff)
        end
    end)
end
