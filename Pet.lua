-- Pet.lua
-- Xal's Beastmaster - reads the active pet, works out which skills it is missing, and which of those you
-- already know or have to learn from a beast.
--
-- Game calls used (all confirmed in WoW Forever): the pet's own spellbook through C_SpellBook (a pet's
-- spells are a separate "bank"), and IsPlayerSpell on the spell a hunter learns from a beast. Those IDs
-- come from PetSpells.lua. The Beast Training window and the pet spellbook are not used to decide what
-- you know: a new pet lists skills in its book before the hunter has learned them.

local addonName, addonTable = ...
local Pet = addonTable.Pet
local PetData = addonTable.PetData

-- ── Families ─────────────────────────────────────────────────────
-- The skill list says "Bears"; the game says "Bear".
local IRREGULAR = {
    ["Wolves"] = "Wolf", ["Foxes"] = "Fox", ["Birds of Prey"] = "Bird of Prey",
    ["Carrion Birds"] = "Carrion Bird", ["Core Hounds"] = "Core Hound", ["Wind Serpents"] = "Wind Serpent",
}
local function Singular(plural)
    return IRREGULAR[plural] or (plural:gsub("s$", ""))
end

-- ── Food ─────────────────────────────────────────────────────────
-- What each family eats, from the WoW Forever client tables (build 1.60.1.71139): CreatureFamily's
-- PetFoodMask, with the food names from ItemPetFood.
local FOOD = {
    ["Bat"] = "Fungus, Fruit",
    ["Bear"] = "Meat, Fish, Cheese, Bread, Fungus, Fruit",
    ["Bird of Prey"] = "Meat",
    ["Boar"] = "Meat, Fish, Cheese, Bread, Fungus, Fruit",
    ["Carrion Bird"] = "Meat, Fish",
    ["Cat"] = "Meat, Fish",
    ["Core Hound"] = "Meat",
    ["Crab"] = "Fish, Bread, Fungus, Fruit",
    ["Crocolisk"] = "Meat, Fish",
    ["Fox"] = "Meat",
    ["Gorilla"] = "Fungus, Fruit",
    ["Hyena"] = "Meat, Fruit",
    ["Raptor"] = "Meat",
    ["Scorpid"] = "Meat",
    ["Spider"] = "Meat",
    ["Tallstrider"] = "Cheese, Fungus, Fruit",
    ["Turtle"] = "Fish, Fungus, Fruit, Raw Fish",
    ["Wind Serpent"] = "Fish, Cheese, Bread",
    ["Wolf"] = "Meat",
}

-- "Eats Meat, Fish" for a family, or nil for one that is not in the list.
function Pet.Food(family)
    local food = FOOD[family]
    return food and ("Eats " .. food) or nil
end

-- The food types you are carrying, { Meat = true, ... }. Read from your bags (not the bank) when first asked,
-- and again after Pet.BagsChanged.
local typeOfItem, carried

local function Carried()
    if carried then return carried end
    if not typeOfItem then
        typeOfItem = {}
        for kind, ids in pairs(addonTable.FoodItems) do
            for id in ids:gmatch("%d+") do typeOfItem[tonumber(id)] = kind end
        end
    end
    carried = {}
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local kind = info and typeOfItem[info.itemID]
            if kind then carried[kind] = true end
        end
    end
    return carried
end

-- True when your bags hold nothing this family eats.
function Pet.NoFood(family)
    local food = FOOD[family]
    if not food or not (C_Container and C_Container.GetContainerNumSlots) then return false end
    local have = Carried()
    for kind in food:gmatch("[^,]+") do
        if have[kind:match("^%s*(.-)%s*$")] then return false end
    end
    return true
end

-- Your bags changed. Returns true when that changed which food types you carry.
function Pet.BagsChanged()
    if not carried then return false end
    local before = carried
    carried = nil
    local after = Carried()
    for kind in pairs(before) do
        if not after[kind] then return true end
    end
    for kind in pairs(after) do
        if not before[kind] then return true end
    end
    return false
end

local function FitsFamily(ability, family)
    for _, f in ipairs(ability.families) do
        if f == "All Families" or Singular(f) == family then return true end
    end
    return false
end

Pet.Fits = FitsFamily

-- "Raptors" when only that family's pets can use the skill, or nil for a skill every pet can use.
function Pet.OnlyFor(skill)
    for _, ability in ipairs(PetData.ABILITIES) do
        if ability.name == skill then
            for _, f in ipairs(ability.families) do
                if f == "All Families" then return nil end
            end
            return table.concat(ability.families, " and ")
        end
    end
end

-- ── What the hunter knows ────────────────────────────────────────
local function SpellKnown(id)
    local ok, known = pcall(IsPlayerSpell, id)
    return ok and known and true or false
end

-- The spell that stands for "the hunter has learned this rank".
local function LearnedSpell(name, rank)
    local s = PetData.SPELLS[name] and PetData.SPELLS[name][rank]
    return s and (s.teach or s.pet)
end

-- Asks about every rank once. If the game answers yes to nearly all of them it does not really know these
-- spells, so the answers are thrown away (nil = cannot tell).
local function ScanKnown()
    local known, total, yes = {}, 0, 0
    for name, ranks in pairs(PetData.SPELLS) do
        known[name] = {}
        for rank in pairs(ranks) do
            total = total + 1
            local k = SpellKnown(LearnedSpell(name, rank))
            known[name][rank] = k
            if k then yes = yes + 1 end
        end
    end
    if total == 0 or yes > total * 0.9 then return nil end
    return known
end

-- The highest rank of a skill you have learned, 0 for none (or when the game cannot tell). A page of beasts asks
-- many times at once, so one reading is kept for a second.
local recent, recentAt
function Pet.Highest(skill)
    local now = GetTime()
    if not recentAt or now - recentAt > 1 then
        recent, recentAt = ScanKnown() or {}, now
    end
    local highest = 0
    for rank, k in pairs(recent[skill] or {}) do
        if k and rank > highest then highest = rank end
    end
    return highest
end

-- ── Skills you do not want to hear about ─────────────────────────
-- Kept per character. Only the alerts leave them out; the lists still show everything.
local function IgnoreList()
    local db = addonTable.Engine.GetDB()
    local player = UnitName("player") or "?"
    db.ignoredSkills = db.ignoredSkills or {}
    db.ignoredSkills[player] = db.ignoredSkills[player] or {}
    return db.ignoredSkills[player]
end

function Pet.SetIgnored(skill, on)
    IgnoreList()[skill] = on or nil
    addonTable.NamePlates:Apply()
end

-- The ignored skills' names, in order.
function Pet.IgnoredList()
    local out = {}
    for skill in pairs(IgnoreList()) do out[#out + 1] = skill end
    table.sort(out)
    return out
end

-- { { skill, rank }, ... } without the ignored ones.
function Pet.Wanted(skills)
    local ignored, out = IgnoreList(), {}
    for _, s in ipairs(skills) do
        if not ignored[s[1]] then out[#out + 1] = s end
    end
    return out
end

-- ── The pet ──────────────────────────────────────────────────────
-- name, family, level and the highest rank of every trainable skill in the pet's own spellbook.
-- nil when there is no pet.
function Pet.Read()
    if not UnitExists("pet") then return nil end
    local snap = {
        name = UnitName("pet"), family = UnitCreatureFamily("pet"), level = UnitLevel("pet"),
        abilities = {}, time = time(),
    }
    local count = C_SpellBook and C_SpellBook.HasPetSpells and C_SpellBook.HasPetSpells()
    if count and count > 0 then
        local bank = Enum.SpellBookSpellBank.Pet
        for slot = 1, count do
            local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            -- stances and commands carry no spell ID
            -- by the spell's ID first (the IDs in PetSpells.lua), then by its name
            local idName, idRank
            if info and info.spellID then idName, idRank = Pet.FromSpell(info.spellID) end
            local skill = idName or (info and info.name and PetData.SPELLS[info.name] and info.name)
            if skill then
                local rank = idRank or 1
                if not idRank then
                    local sub = C_Spell.GetSpellSubtext and C_Spell.GetSpellSubtext(info.spellID)
                    if type(sub) == "string" and sub:match("%d+") then rank = tonumber(sub:match("%d+")) end
                end
                if not snap.abilities[skill] or rank > snap.abilities[skill] then
                    snap.abilities[skill] = rank
                end
            end
        end
    end
    return snap
end

-- Orders the beasts that teach a rank: the ones you can already tame (their level is at or below yours)
-- and closest to your level first.
local function TeacherOrder(playerLevel)
    return function(a, b)
        local function key(t)
            local low = tonumber((t[3]:match("^(%d+)"))) or 0
            if low > playerLevel then return 1000 + low end
            return playerLevel - low
        end
        return key(a) < key(b)
    end
end

-- The skills this pet could have at its level but does not. For each skill only the best rank its level
-- allows counts. Each result: { name, rank, level, tp, known (true / false / nil), trainer, teachers }.
function Pet.Missing(snap)
    local out = {}
    if not snap or not snap.family or not snap.level then return out end
    local known = ScanKnown()
    local playerLevel = UnitLevel("player") or 1
    for _, ability in ipairs(PetData.ABILITIES) do
        if FitsFamily(ability, snap.family) then
            local best
            for _, r in ipairs(ability.ranks) do
                if r.level <= snap.level then best = r end
            end
            local has = snap.abilities[ability.name] or 0
            if best and has < best.rank then
                local teachers = {}
                for _, t in ipairs(best.teachers) do teachers[#teachers + 1] = t end
                table.sort(teachers, TeacherOrder(playerLevel))
                out[#out + 1] = {
                    name = ability.name, rank = best.rank, level = best.level, tp = best.tp,
                    known = known and known[ability.name] and known[ability.name][best.rank],
                    trainer = best.trainer, teachers = teachers,
                }
            end
        end
    end
    table.sort(out, function(a, b) return a.name < b.name end)
    return out
end

-- What the HUNTER can learn now, whatever pet is out: for every skill, each rank above the highest one the
-- hunter knows, whose level the hunter has reached, listed by the beast that teaches it (only beasts the
-- hunter's level can tame). The rares in Rares.lua are included. Returns
--   list  { [beast name] = { { skill, rank }, ... } }
--   known what the hunter knows (skill -> rank -> true/false)
--   info  { [beast name] = { family, level, zone } }
-- or nil when the game cannot say what the hunter knows.
-- With showAll, beasts above the hunter's level are listed too (the caller shows their level).
function Pet.Unlearned(showAll)
    local known = ScanKnown()
    if not known then return nil end
    local playerLevel = UnitLevel("player") or 1
    local out, info = {}, {}
    local function Highest(name)
        local highest = 0
        for rank, k in pairs(known[name] or {}) do
            if k and rank > highest then highest = rank end
        end
        return highest
    end
    for _, ability in ipairs(PetData.ABILITIES) do
        local highest = Highest(ability.name)
        for _, r in ipairs(ability.ranks) do
            if r.rank > highest and r.level <= playerLevel then
                for _, t in ipairs(r.teachers) do
                    local low = tonumber((t[3]:match("^(%d+)"))) or 0
                    if showAll or low <= playerLevel then
                        out[t[1]] = out[t[1]] or {}
                        table.insert(out[t[1]], { ability.name, r.rank })
                        info[t[1]] = info[t[1]] or { family = t[2], level = t[3], zone = t[4] }
                    end
                end
            end
        end
    end
    -- rares carry their own skill lists
    for _, rare in ipairs(addonTable.Rares.LIST) do
        local low = tonumber((rare.level:match("^(%d+)"))) or 0
        if showAll or low <= playerLevel then
            for _, s in ipairs(rare.skills) do
                if PetData.SPELLS[s[1]] and s[2] > Highest(s[1]) then
                    local entries = out[rare.name] or {}
                    local dup = false
                    for _, e in ipairs(entries) do if e[1] == s[1] and e[2] == s[2] then dup = true end end
                    if not dup then
                        table.insert(entries, { s[1], s[2] })
                        out[rare.name] = entries
                        info[rare.name] = { family = rare.family, level = rare.level, zone = rare.zone }
                    end
                end
            end
        end
    end
    return out, known, info
end
-- Finds a skill rank from either of its spell IDs (for the learned-skill pop-up).
local bySpell
function Pet.FromSpell(spellID)
    if not bySpell then
        bySpell = {}
        for name, ranks in pairs(PetData.SPELLS) do
            for rank, s in pairs(ranks) do
                bySpell[s.pet] = { name, rank }
                if s.teach then bySpell[s.teach] = { name, rank } end
            end
        end
    end
    local e = bySpell[spellID]
    if e then return e[1], e[2] end
end

function Pet.IsSkill(name)
    return PetData.SPELLS[name] ~= nil
end

-- Writes the reading into the saved snapshots (one per pet, kept per character) and returns it.
function Pet.Snapshot()
    local snap = Pet.Read()
    if not snap or not snap.name or snap.name == UNKNOWNOBJECT then return snap end
    local db = addonTable.Engine.GetDB()
    db.snapshots = db.snapshots or {}
    local key = (UnitName("player") or "?") .. ": " .. snap.name
    db.snapshots[key] = snap
    return snap
end
