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
local POPUP_W = 360
local TEXT_W = POPUP_W - 84 - 18   -- the text starts right of the icon and stops short of the border

local popup
local hideAt = 0
local seen = {}
local lastAt = 0

local function Build()
    local f = CreateFrame("Frame", "XalsBeastmasterNearAlert", UIParent)
    f:SetSize(POPUP_W, 84)
    f:SetFrameStrata("DIALOG")
    addonTable.MapLayer.Add(f)
    f:SetToplevel(true)
    f:EnableMouse(true)
    addonTable.LearnAlert.MakeDraggable(f, "nearAlertPos")
    addonTable.LearnAlert.Register(f, "nearAlertPos")

    Art.Panel(f, 30)

    -- the skill's own icon on the left
    f.rim = f:CreateTexture(nil, "BACKGROUND")
    f.rim:SetSize(48, 48)
    f.rim:SetPoint("LEFT", f, "LEFT", 22, 0)
    f.rim:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", f.rim, "TOPLEFT", 2, -2)
    f.icon:SetPoint("BOTTOMRIGHT", f.rim, "BOTTOMRIGHT", -2, 2)
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    f.eyebrow = Brand.FS(f, "A SKILL YOU NEED IS NEARBY", Brand.BODY_FONT_PATH_SEMIBOLD, 11, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    f.eyebrow:SetPoint("TOPLEFT", f, "TOPLEFT", 84, -12)
    f.eyebrow:SetWidth(TEXT_W)
    f.eyebrow:SetJustifyH("LEFT")

    -- the title and the line under it wrap inside the box; the box grows to fit (see Show)
    f.title = Brand.FS(f, "", Brand.TITLE_FONT_PATH, 20, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    f.title:SetPoint("TOPLEFT", f.eyebrow, "BOTTOMLEFT", 0, -6)
    f.title:SetWidth(TEXT_W)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(true)

    f.sub = Brand.FS(f, "", Brand.BODY_FONT_PATH, 12, nil,
        Brand.DESC_COLOR[1], Brand.DESC_COLOR[2], Brand.DESC_COLOR[3])
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -4)
    f.sub:SetWidth(TEXT_W)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(true)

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

local OK = { 0.56, 0.84, 0.58 }   -- green for "nothing left to learn"

-- art / green are for the "learned everything" pop-up: a given texture and green trim in place of a skill icon
local function Show(name, skills, eyebrow, subText, art, green, ignorable)
    popup = popup or Build()
    local trim = green and OK or Brand.HEADER_COLOR
    popup.eyebrow:SetText(eyebrow or "A SKILL YOU NEED IS NEARBY")
    popup.eyebrow:SetTextColor(trim[1], trim[2], trim[3])
    popup.rim:SetColorTexture(trim[1], trim[2], trim[3], 1)
    local parts = {}
    for _, s in ipairs(skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    local first = skills[1]
    local ids = first and PetData.SPELLS[first[1]] and PetData.SPELLS[first[1]][first[2]]
    local tex = art or (ids and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(ids.pet))
    popup.icon:SetTexture(tex or "Interface\\Icons\\Ability_Hunter_BeastCall")
    popup.title:SetText(name)
    popup.sub:SetText(subText or ("Teaches " .. table.concat(parts, ", ")))
    -- grow the box to hold the wrapped text, with room above and below
    local need = 14 + popup.eyebrow:GetStringHeight() + 6 + popup.title:GetStringHeight()
        + 4 + popup.sub:GetStringHeight() + 18
    -- one "stop telling me" line for each skill it names
    local names, listed = {}, {}
    for _, s in ipairs(ignorable and skills or {}) do
        if not listed[s[1]] then
            listed[s[1]] = true
            names[#names + 1] = s[1]
        end
    end
    popup.skips = popup.skips or {}
    for _, link in ipairs(popup.skips) do link:Hide() end
    local above = popup.sub
    for i, skill in ipairs(names) do
        local link = popup.skips[i]
        if not link then
            link = Art.TextLink(popup, " ", function() end, 12)
            popup.skips[i] = link
        end
        local label = "Stop telling me about " .. skill
        link.label:SetText(label)
        link:SetWidth(link.label:GetStringWidth() + 8)
        link:SetScript("OnClick", function()
            if ignorable ~= "sample" then addonTable.Pet.SetIgnored(skill, true) end
            popup:Hide()
        end)
        link:ClearAllPoints()
        link:SetPoint("TOPLEFT", above, "BOTTOMLEFT", i == 1 and -4 or 0, i == 1 and -8 or -2)
        link:Show()
        above = link
    end
    if #names > 0 then need = need + 8 + #names * 24 end
    popup:SetHeight(math.max(84, need))
    popup:SetAlpha(1)
    hideAt = GetTime() + SHOW_FOR
    popup:Show()
end

-- The same pop-up with its own heading and words (the shopping list uses it).
function NearAlert.Say(title, skills, eyebrow, sub)
    Show(title, skills or {}, eyebrow, sub)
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
