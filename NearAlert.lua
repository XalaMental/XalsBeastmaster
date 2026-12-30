-- NearAlert.lua
-- Xal's Beastmaster - a pop-up when a beast that teaches a skill you can learn comes into range.
--
-- NamePlates.lua calls Notice when a nameplate appears for such a beast. The game gives a nameplate to any enemy
-- inside its nameplate distance, line of sight or not, so this can fire for a beast on the far side of a hill.
-- Quiet by design: never in a fight, one pop-up per beast every few minutes, and not more than one every
-- few seconds.

local addonName, addonTable = ...
local NearAlert = addonTable.NearAlert
local Art = addonTable.MenuArt
-- the leather look's own colors, whatever skin is picked
local Brand = setmetatable({
    TEXT_COLOR = Art.COLOR.ivory, BODY_COLOR = Art.COLOR.text,
    DESC_COLOR = Art.COLOR.desc, HEADER_COLOR = Art.COLOR.blue, GOLD = Art.COLOR.text,
}, { __index = addonTable.BrandStyle })
local PetData = addonTable.PetData

local SAME_BEAST_GAP = 300   -- seconds before the same beast can pop up again
local ANY_GAP = 8            -- seconds between two pop-ups
local SHOW_FOR = 7

local popup
local hideAt = 0
local seen = {}
local lastAt = 0

local function Build()
    local f = addonTable.LearnAlert.BuildCard("XalsBeastmasterNearAlert")
    f.eyebrow:SetText("A SKILL YOU NEED IS NEARBY")

    f:SetScript("OnUpdate", function(self)
        if addonTable.LearnAlert.DragTick(self) then hideAt = GetTime() + 3 self:SetAlpha(1) return end
        -- it waits while your mouse is on it, so its links can be clicked
        if self:IsMouseOver() then hideAt = math.max(hideAt, GetTime() + 2) self:SetAlpha(1) end
        local left = hideAt - GetTime()
        if left <= 0 then
            self:Hide()
        elseif left < 1 then
            self:SetAlpha(left)
        end
    end)
    f:Hide()
    return f
end

-- art / green are for the "learned everything" pop-up: a given texture and green trim in place of a skill icon
local function Show(name, skills, eyebrow, subText, art, green, ignorable)
    popup = popup or Build()
    local LearnAlert = addonTable.LearnAlert
    popup.eyebrow:SetText(eyebrow or "A SKILL YOU NEED IS NEARBY")
    LearnAlert.SetTrim(popup, green)
    local parts = {}
    for _, s in ipairs(skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    local first = skills[1]
    local ids = first and PetData.SPELLS[first[1]] and PetData.SPELLS[first[1]][first[2]]
    local tex = art or (ids and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(ids.pet))
    popup.icon:SetTexture(tex or "Interface\\Icons\\Ability_Hunter_BeastCall")
    if art then popup.icon:SetTexCoord(0, 1, 0, 1) else popup.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
    popup.title:SetText(name)
    popup.sub:SetText(subText or ("Teaches " .. table.concat(parts, ", ")))
    -- one "stop telling me" line for each skill it names
    local names, listed = {}, {}
    for _, s in ipairs(ignorable and skills or {}) do
        if not listed[s[1]] then
            listed[s[1]] = true
            names[#names + 1] = s[1]
        end
    end
    LearnAlert.HideLinks(popup)
    for i, skill in ipairs(names) do
        LearnAlert.Link(popup, i, "Stop telling me about " .. skill, function()
            if ignorable ~= "sample" then addonTable.Pet.SetIgnored(skill, true) end
            popup:Hide()
        end)
    end
    popup.linkCount = #names
    popup:SetAlpha(1)
    hideAt = GetTime() + SHOW_FOR
    popup:Show()
    LearnAlert.FitCard(popup)
    -- once more after the game has drawn it: wrapped text is not always measured right before that
    C_Timer.After(0, function()
        if popup and popup:IsShown() then LearnAlert.FitCard(popup) end
    end)
end

-- The same pop-up with its own heading and words (the shopping list uses it).
function NearAlert.Say(title, skills, eyebrow, sub, art)
    Show(title, skills or {}, eyebrow, sub, art)
end

-- Called by NamePlates.lua for a beast on a nameplate that teaches these skills.
function NearAlert.Notice(name, skills)
    if addonTable.Engine.GetDB().nearAlert == false then return end
    if InCombatLockdown() or not name or not skills or #skills == 0 then return end
    -- A beast you already have out as your pet needs no pop-up, and neither does a skill your active pet
    -- already has at that rank.
    if UnitExists("pet") and UnitName("pet") == name then return end
    local snap = addonTable.Pet.Read()
    if snap and snap.abilities then
        local need = {}
        for _, s in ipairs(skills) do
            if (snap.abilities[s[1]] or 0) < s[2] then need[#need + 1] = s end
        end
        if #need == 0 then return end
        skills = need
    end
    local now = GetTime()
    if now - lastAt < ANY_GAP then return end
    if seen[name] and now - seen[name] < SAME_BEAST_GAP then return end
    -- the shopping list has just spoken about this beast: do not replace its words
    if popup and popup:IsShown() and popup.title:GetText() == name then return end
    seen[name], lastAt = now, now
    -- a rank below the one in your plan is still worth having: say it is a step on the way
    local main = addonTable.MainPet.Get()
    local petName = (main and main.name) or (UnitExists("pet") and UnitName("pet"))
    local parts, steps = {}, {}
    for _, s in ipairs(skills) do
        parts[#parts + 1] = addonTable.MainPet.Label(s[1], s[2])
        local planned = addonTable.Planner.Rank(petName, s[1])
        if planned and s[2] < planned then
            steps[#steps + 1] = s[1] .. " " .. s[2] .. ": an upgrade on the way to your " .. s[1] .. " " .. planned
        end
    end
    local sub = "Teaches " .. table.concat(parts, ", ")
    local said = {}
    for _, s in ipairs(skills) do
        local who = addonTable.Pet.OnlyFor(s[1])
        if who and not said[s[1]] then
            said[s[1]] = true
            sub = sub .. "\n" .. s[1] .. " can only be used by " .. who
        end
    end
    if #steps > 0 then
        sub = sub .. "\n" .. table.concat(steps, "\n")
    end
    Show(name, skills, nil, sub, nil, nil, true)
end

-- ── Your active pet has a skill you have not learned ─────────────
-- Skills the active pet has that your training book does not: it is still to be learned from this pet.
-- Says nothing when the game cannot tell what you know.
local petSeen = {}
local petPending = false

local function CheckPet()
    petPending = false
    if addonTable.Engine.GetDB().nearAlert == false or InCombatLockdown() then return end
    if not UnitExists("pet") then return end
    local snap = addonTable.Pet.Read()
    if not snap or not snap.abilities then return end
    local _, known = addonTable.Pet.Unlearned()
    if not known then return end
    local need = {}
    for skill, rank in pairs(snap.abilities) do
        if PetData.SPELLS[skill] then
            local highest = 0
            for r, k in pairs(known[skill] or {}) do
                if k and r > highest then highest = r end
            end
            if rank > highest then need[#need + 1] = { skill, rank } end
        end
    end
    need = addonTable.Pet.Wanted(need)
    if #need == 0 then return end
    table.sort(need, function(a, b) return a[1] < b[1] end)
    local parts = {}
    for _, s in ipairs(need) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    local pet = snap.name or UnitName("pet") or "your pet"
    local key = pet .. ":" .. table.concat(parts, ",")
    local now = GetTime()
    if petSeen[key] and now - petSeen[key] < 600 then return end
    petSeen[key] = now
    Show(pet, need, "STILL TO LEARN FROM YOUR PET",
        "You still need to learn " .. table.concat(parts, ", ") .. " - keep it out and fight with it", nil, nil, true)
end

-- ── Nothing left to learn from the active pet ────────────────────
-- Called a moment after a pet skill is learned. Says it only when the pet has teachable skills and none of them is
-- above what your training book already holds. Says nothing when the game cannot tell what you know.
function NearAlert.CheckDone()
    if addonTable.Engine.GetDB().learnAlert == false or InCombatLockdown() then return end
    if not UnitExists("pet") then return end
    local snap = addonTable.Pet.Read()
    if not snap or not snap.abilities then return end
    local _, known = addonTable.Pet.Unlearned()
    if not known then return end
    local count = 0
    for skill, rank in pairs(snap.abilities) do
        if PetData.SPELLS[skill] then
            count = count + 1
            local highest = 0
            for r, k in pairs(known[skill] or {}) do
                if k and r > highest then highest = r end
            end
            if rank > highest then return end
        end
    end
    if count == 0 then return end
    Show(snap.name or UnitName("pet") or "Your pet", {}, "NOTHING LEFT TO LEARN",
        "You have learned everything from this pet.", "Interface\\RaidFrame\\ReadyCheck-Ready", true)
end

local function QueuePetCheck(delay)
    if petPending then return end
    petPending = true
    C_Timer.After(delay, CheckPet)
end

-- ── A level up opens new skill ranks ─────────────────────────────
-- A rank opens at the higher of the level it needs and the level of the lowest beast that teaches it.
local levelFrom, levelTo   -- levels gained and not yet announced (a fight holds the pop-up back)

local function Opened(from, to)
    local out = {}
    for _, ability in ipairs(PetData.ABILITIES) do
        for _, r in ipairs(ability.ranks) do
            local lowest
            for _, t in ipairs(r.teachers or {}) do
                local low = tonumber(tostring(t[3]):match("^(%d+)"))
                if low and (not lowest or low < lowest) then lowest = low end
            end
            local opens = lowest and math.max(lowest, r.level or 0)
            if opens and opens > from and opens <= to and addonTable.Pet.Highest(ability.name) < r.rank then
                out[#out + 1] = { ability.name, r.rank }
            end
        end
    end
    return addonTable.Pet.Wanted(out)
end

local function LevelNews()
    if not levelTo or InCombatLockdown() then return end
    local from, to = levelFrom, levelTo
    levelFrom, levelTo = nil, nil
    if addonTable.Engine.GetDB().levelAlert == false then return end
    local _, class = UnitClass("player")
    if class ~= "HUNTER" then return end
    local skills = Opened(from, to)
    if #skills == 0 then return end
    local parts = {}
    for _, s in ipairs(skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    Show("Level " .. to, skills, "NEW SKILLS TO TAME",
        "You can now go and get " .. table.concat(parts, ", "))
end

local levels = CreateFrame("Frame")
levels:RegisterEvent("PLAYER_LEVEL_UP")
levels:RegisterEvent("PLAYER_REGEN_ENABLED")
levels:SetScript("OnEvent", function(_, event, newLevel)
    if event == "PLAYER_LEVEL_UP" then
        levelFrom, levelTo = levelFrom or (newLevel - 1), newLevel
    end
    -- a moment later, so the level-up fanfare has passed
    if levelTo then C_Timer.After(3, LevelNews) end
end)

-- ── Pet unit-frame tooltip ───────────────────────────────────────
-- Hovering your pet adds a line for each skill it has that you have not learned yet, or one line saying you have
-- learned them all. Says nothing when the game cannot tell what you know.
local function PetTooltip(tt)
    if tt ~= GameTooltip or not UnitExists("pet") then return end
    local _, unit = tt:GetUnit()
    if not unit or not UnitIsUnit(unit, "pet") then return end
    local snap = addonTable.Pet.Read()
    if not snap or not snap.abilities then return end
    local _, known = addonTable.Pet.Unlearned()
    if not known then return end
    local need = {}
    for skill, rank in pairs(snap.abilities) do
        if PetData.SPELLS[skill] then
            local highest = 0
            for r, k in pairs(known[skill] or {}) do
                if k and r > highest then highest = r end
            end
            if rank > highest then need[#need + 1] = skill .. " " .. rank end
        end
    end
    table.sort(need)
    for _, text in ipairs(need) do
        tt:AddLine(text .. ": still to learn", 1, 0.55, 0.35)
    end
    if #need == 0 then
        tt:AddLine("All skills learned", 0.35, 0.9, 0.4)
    end
end

local events = CreateFrame("Frame")
function NearAlert:Init()
    if TooltipDataProcessor and TooltipDataProcessor.AddTooltipPostCall and Enum and Enum.TooltipDataType then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Unit, PetTooltip)
    end
    events:RegisterEvent("UNIT_PET")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_PET" and unit ~= "player" then return end
        -- the pet and the spellbook take a moment to be readable after a summon or a login
        QueuePetCheck(event == "PLAYER_ENTERING_WORLD" and 5 or 2)
    end)
end

-- The settings window's preview button.
function NearAlert.Test()
    Show("Moonstalker Runt", { { "Cower", 1 } }, nil, nil, nil, nil, "sample")
end

function NearAlert.ResetSkin()
    if popup then popup:Hide() end
    popup = nil
end
