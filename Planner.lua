-- Planner.lua
-- Xal's Beastmaster - the training point plan. For each pet (kept per character) it remembers which rank of
-- which skill you want in the end. The pet's level never limits the plan.
--
-- Game call: C_PetInfo.GetPetTrainingPoints() returns the active pet's total and spent training points.

local addonName, addonTable = ...
local Planner = addonTable.Planner
local Pet = addonTable.Pet
local PetData = addonTable.PetData

Planner.GOALS = { "Solo", "Dungeons", "PvP" }

-- The skills that are a family's own attacks and tricks; every goal takes the top rank of those the pet can have.
local ATTACKS = {
    "Bite", "Charge", "Claw", "Demoralizing Screech", "Dismember", "Dust Cloud", "Furious Howl", "Lava Breath",
    "Lightning Breath", "Mine!", "Pinch", "Savage Rend", "Scorpid Poison", "Shell Shield", "Sonic Blast", "Swipe",
    "Tendon Rip", "Thunderstomp", "Trickster's Dance", "Web",
}
-- What each goal adds to those, with the highest rank it asks for.
local EXTRA = {
    Solo     = { ["Great Stamina"] = 8, ["Natural Armor"] = 7, ["Growl"] = 99 },
    Dungeons = { ["Great Stamina"] = 8, ["Natural Armor"] = 7, ["Cower"] = 99 },
    PvP      = { ["Great Stamina"] = 7, ["Dash"] = 99, ["Dive"] = 99, ["Prowl"] = 99 },
}

local function Key(petName)
    return (UnitName("player") or "?") .. ": " .. petName
end

local function Saved(petName, create)
    local db = addonTable.Engine.GetDB()
    if not create then return db.plans and db.plans[Key(petName)] end
    db.plans = db.plans or {}
    local key = Key(petName)
    db.plans[key] = db.plans[key] or { ranks = {} }
    return db.plans[key]
end

-- The skills a family can have, in PetData's order.
function Planner.Skills(family)
    local out = {}
    for _, ability in ipairs(PetData.ABILITIES) do
        if Pet.Fits(ability, family) then out[#out + 1] = ability end
    end
    return out
end

-- The rank you planned for a skill, or nil.
function Planner.Rank(petName, skill)
    local plan = petName and Saved(petName)
    return plan and plan.ranks[skill]
end

function Planner.Goal(petName)
    local plan = Saved(petName)
    return plan and plan.goal
end

-- Picking the rank already planned takes the skill out of the plan.
function Planner.SetRank(petName, skill, rank)
    local plan = Saved(petName, true)
    if plan.ranks[skill] == rank then
        plan.ranks[skill] = nil
    else
        plan.ranks[skill] = rank
    end
    plan.goal = nil
end

-- Fills the plan from Solo, Dungeons or PvP, replacing what was there.
function Planner.UseGoal(petName, family, goal)
    local want = {}
    for _, skill in ipairs(ATTACKS) do want[skill] = 99 end
    for skill, rank in pairs(EXTRA[goal]) do want[skill] = rank end
    local plan = Saved(petName, true)
    plan.goal = goal
    plan.ranks = {}
    for _, ability in ipairs(Planner.Skills(family)) do
        local rank = want[ability.name]
        if rank then plan.ranks[ability.name] = math.min(rank, #ability.ranks) end
    end
end

-- The training points the planned ranks cost.
function Planner.Cost(petName, family)
    local total = 0
    for _, ability in ipairs(Planner.Skills(family)) do
        local rank = Planner.Rank(petName, ability.name)
        for _, r in ipairs(ability.ranks) do
            if r.rank == rank then total = total + r.tp end
        end
    end
    return total
end

-- total, free training points of the pet that is out; nil when the game does not say.
function Planner.Points()
    if not (C_PetInfo and C_PetInfo.GetPetTrainingPoints) then return nil end
    local ok, total, spent = pcall(C_PetInfo.GetPetTrainingPoints)
    if not ok or type(total) ~= "number" or type(spent) ~= "number" then return nil end
    return total, total - spent
end
