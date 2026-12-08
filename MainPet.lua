-- MainPet.lua
-- Xal's Beastmaster - the pet you are really training, which may be sitting in the stable while another beast is out
-- to teach you a skill. My Pet shows it, and the skills it needs get a star.
--
-- A stabled pet cannot be read, so its own copy is kept per character and brought up to date whenever it is out.
-- The game gives no lasting ID we use here, so the pet is known by its name and family.

local addonName, addonTable = ...
local MainPet = addonTable.MainPet

MainPet.STAR = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local INLINE = "|T" .. MainPet.STAR .. ":0|t "

local function Player() return UnitName("player") or "?" end

local function DB() return addonTable.Engine.GetDB() end

-- The saved copy of your main pet, or nil when you have not picked one.
function MainPet.Get()
    return DB().mainPet and DB().mainPet[Player()]
end

function MainPet.Is(name, family)
    local main = MainPet.Get()
    return main ~= nil and main.name == name and main.family == family
end

-- Brings the copy up to date from a reading of the pet that is out, when that pet is the main one.
function MainPet.Update(snap)
    if not snap or not MainPet.Is(snap.name, snap.family) then return end
    local main = MainPet.Get()
    main.level = snap.level
    -- a spellbook that cannot be read yet keeps what was saved before
    if next(snap.abilities) ~= nil or main.unread then
        main.abilities, main.time = snap.abilities, snap.time
        main.unread = next(snap.abilities) == nil or nil
    end
    local total, free = addonTable.Planner.Points()
    if total then main.total, main.free = total, free end
end

-- entry: a reading of the pet that is out, or one from the stable log.
function MainPet.Set(entry)
    local db = DB()
    db.mainPet = db.mainPet or {}
    db.mainPet[Player()] = {
        name = entry.name, family = entry.family, level = entry.level, time = entry.time,
        abilities = entry.abilities or {}, unread = not entry.abilities or nil,
    }
    if UnitExists("pet") then MainPet.Update(addonTable.Pet.Read()) end
    addonTable.NamePlates:Apply()
end

function MainPet.Clear()
    if DB().mainPet then DB().mainPet[Player()] = nil end
    addonTable.NamePlates:Apply()
end

-- True when your main pet could use this rank at its level and does not have it.
function MainPet.Needs(skill, rank)
    local main = MainPet.Get()
    if not main or main.unread or (main.abilities[skill] or 0) >= rank then return false end
    for _, ability in ipairs(addonTable.PetData.ABILITIES) do
        if ability.name == skill then
            if not addonTable.Pet.Fits(ability, main.family) then return false end
            for _, r in ipairs(ability.ranks) do
                if r.rank == rank then return r.level <= (main.level or 0) end
            end
        end
    end
    return false
end

-- "Bite 3", with the star in front when your main pet needs it.
function MainPet.Label(skill, rank)
    return (MainPet.Needs(skill, rank) and INLINE or "") .. skill .. " " .. rank
end
