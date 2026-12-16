-- Warnings.lua
-- Xal's Beastmaster - the warnings: steady red raised letters over a soft red glow (no box, no flashing) that you
-- can drag, for pet and ammo trouble, and a quick double
-- flash of the screen edges when you are about to pull your target off your pet. Sounds are off unless turned
-- on in the settings.
--
-- Game calls (each used by add-ons installed for WoW Forever): C_PetInfo.GetPetHappiness, GetPetActionInfo
-- (PET_MODE_PASSIVE and Growl's auto cast), UnitDetailedThreatSituation. Values the game keeps secret in a
-- fight are left alone.

local addonName, addonTable = ...
local Warnings = addonTable.Warnings
local Brand = addonTable.BrandStyle

local TITLE_SIZE = 30
local DEPTH = 4                 -- how many dark copies sit under the letters to make them look raised
local CALL_PET = 883        -- the hunter's Call Pet spell
local LOW_HEALTH = 0.35
local THREAT_AT = 90        -- percent of the way to pulling

local box, edge
local current               -- the warning on screen
local dismissed = {}        -- warnings clicked away, until what caused them is over
local threatHigh = false

local function DB() return addonTable.Engine.GetDB() end

local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

local function Sound(key)
    if DB()[key] and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    end
end

-- ── The flashing box ─────────────────────────────────────────────
local function PlaceBox()
    local pos = DB().warnPos
    box:ClearAllPoints()
    if pos and pos.point then
        box:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        box:SetPoint("CENTER", UIParent, "CENTER", 0, 180)
    end
end

local function BuildBox()
    local f = CreateFrame("Frame", "XalsBeastmasterWarning", UIParent)
    f:SetSize(340, 72)
    f:SetFrameStrata("HIGH")
    addonTable.MapLayer.Add(f)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    -- no box: a soft red glow behind big red letters that look raised (dark red copies stacked under them)
    f.glow = f:CreateTexture(nil, "BACKGROUND")
    f.glow:SetTexture("Interface\\AddOns\\XalsBeastmaster\\Textures\\RedGlow")
    f.glow:SetPoint("CENTER", f, "CENTER", 0, 6)
    f.glow:SetAlpha(0.85)
    f.depth = {}
    for i = DEPTH, 1, -1 do
        local back = Brand.FS(f, "", Brand.TITLE_FONT_PATH, TITLE_SIZE, nil, 0.30 + 0.04 * (DEPTH - i), 0.02, 0.02)
        back:SetPoint("TOP", f, "TOP", i * 0.8, -6 - i * 0.8)
        f.depth[#f.depth + 1] = back
    end
    addonTable.Positions.Add("warnPos", f)
    f.title = Brand.FS(f, "", Brand.TITLE_FONT_PATH, TITLE_SIZE, "OUTLINE", 1, 0.22, 0.16)
    f.title:SetPoint("TOP", f, "TOP", 0, -6)
    f.sub = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD or Brand.BODY_FONT_PATH, 13, "OUTLINE", 1, 0.88, 0.82)
    f.sub:SetPoint("TOP", f, "TOP", 0, -(TITLE_SIZE + 12))
    -- drag to move; a click that does not move it puts this warning away until it is over
    f:SetScript("OnMouseDown", function(self, button)
        if button ~= "LeftButton" then return end
        self.downX, self.downY = GetCursorPosition()
        self:StartMoving()
    end)
    f:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local x, y = GetCursorPosition()
        if self.downX and math.abs(x - self.downX) + math.abs(y - self.downY) < 6 then
            if current then dismissed[current] = true end
            self:Hide()
            return
        end
        local point, _, relPoint, px, py = self:GetPoint()
        DB().warnPos = { point = point, relPoint = relPoint, x = px, y = py }
    end)
    f:Hide()
    return f
end

local function Show(key, title, sub)
    if not box then
        box = BuildBox()
        PlaceBox()
    end
    box.title:SetText(title)
    for _, back in ipairs(box.depth) do back:SetText(title) end
    box.sub:SetText(sub)
    local width = math.max(300, box.title:GetStringWidth() + 40, box.sub:GetStringWidth() + 40)
    box:SetWidth(width)
    box.glow:SetSize(width * 1.5, 150)
    if current ~= key then Sound("soundWarn") end
    current = key
    box:Show()
end

-- ── What is wrong ────────────────────────────────────────────────
local function GrowlAutoCast()
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local _, _, _, _, _, auto, spellID = GetPetActionInfo(i)
        if spellID and addonTable.Pet.FromSpell(spellID) == "Growl" then
            if Secret(auto) then return nil end
            return auto and true or false
        end
    end
end

local function Passive()
    for i = 1, (NUM_PET_ACTION_SLOTS or 10) do
        local name, _, _, active = GetPetActionInfo(i)
        if name == "PET_MODE_PASSIVE" then
            if Secret(active) then return false end
            return active == true
        end
    end
    return false
end

-- Every warning that applies now, most urgent first: { key, setting, title, sub }.
local function Trouble()
    local out = {}
    local function Add(key, setting, title, sub)
        out[#out + 1] = { key, setting, title, sub }
    end
    if UnitIsDeadOrGhost("player") or UnitOnTaxi("player") or IsMounted() then return out end
    local resting = IsResting()

    if UnitExists("pet") then
        if UnitIsDead("pet") then
            Add("dead", "warnDead", "YOUR PET IS DEAD", "Revive it")
        else
            local health, max = UnitHealth("pet"), UnitHealthMax("pet")
            if not Secret(health) and not Secret(max) and max > 0 and health / max < LOW_HEALTH then
                Add("health", "warnHealth", "PET LOW ON HEALTH", "Mend Pet")
            end
            if not resting and Passive() then
                Add("passive", "warnPassive", "PET IS PASSIVE", "It will not defend you")
            end
            local growl = GrowlAutoCast()
            local inInstance, kind = IsInInstance()
            if growl and inInstance and (kind == "party" or kind == "raid") then
                Add("growlOn", "warnGrowl", "GROWL IS ON", "Turn it off so the tank keeps the enemy")
            elseif growl == false and not IsInGroup() and not resting then
                Add("growlOff", "warnGrowl", "GROWL IS OFF", "Your pet will not hold the enemy")
            end
            local happiness = C_PetInfo and C_PetInfo.GetPetHappiness and C_PetInfo.GetPetHappiness()
            if happiness and not Secret(happiness) and happiness < 3 then
                Add("hungry", "warnHungry", happiness == 1 and "YOUR PET IS UNHAPPY" or "YOUR PET IS HUNGRY", "Feed it")
            end
        end
    elseif not resting and IsPlayerSpell(CALL_PET) then
        Add("nopet", "warnNoPet", "NO PET OUT", "Call your pet")
    end

    local aspect, knows = addonTable.Bars.Aspect()
    if UnitAffectingCombat("player") then
        if addonTable.Bars.RunningAspect() then
            Add("cheetah", "warnCheetah", "CHEETAH IN A FIGHT", "Change aspect")
        elseif knows and not aspect then
            Add("aspect", "warnAspect", "NO ASPECT", "Pick one")
        end
    elseif knows and not aspect and not resting then
        Add("aspect", "warnAspect", "NO ASPECT", "Pick one")
    end

    local ammo = addonTable.Tracker.Ammo()
    if ammo and ammo <(tonumber(DB().ammoLow) or 200) then
        Add("ammo", "warnAmmo", ammo == 0 and "OUT OF AMMO" or "LOW ON AMMO", ammo == 0 and "Buy more" or ("Only " .. ammo .. " left"))
    end
    return out
end

local function CheckBox()
    local list = Trouble()
    local still = {}
    for _, w in ipairs(list) do still[w[1]] = true end
    for key in pairs(dismissed) do
        if not still[key] then dismissed[key] = nil end
    end
    for _, w in ipairs(list) do
        if DB()[w[2]] ~= false and not dismissed[w[1]] then
            Show(w[1], w[3], w[4])
            return
        end
    end
    current = nil
    if box then box:Hide() end
end

-- ── Threat ───────────────────────────────────────────────────────
local function BuildEdge()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetAllPoints(UIParent)
    f:SetFrameStrata("BACKGROUND")
    addonTable.MapLayer.Add(f, "FULLSCREEN_DIALOG")
    local tex = f:CreateTexture(nil, "BACKGROUND")
    tex:SetAllPoints()
    tex:SetTexture("Interface\\FullScreenTextures\\LowHealth")
    tex:SetBlendMode("ADD")
    -- two quick flashes, then gone
    f:SetScript("OnUpdate", function(self)
        local t = GetTime() - self.start
        if t > 0.7 then self:Hide() return end
        local a
        if t < 0.1 then a = t / 0.1
        elseif t < 0.25 then a = 1 - (t - 0.1) / 0.15
        elseif t < 0.38 then a = (t - 0.25) / 0.13
        else a = 1 - (t - 0.38) / 0.32 end
        self:SetAlpha(math.max(0, math.min(1, a)))
    end)
    f:Hide()
    return f
end

function Warnings.Flash()
    edge = edge or BuildEdge()
    edge.start = GetTime()
    edge:SetAlpha(0)
    edge:Show()
    Sound("soundThreat")
end

local function CheckThreat()
    local high = false
    if DB().warnThreat == true and UnitExists("target") and UnitAffectingCombat("player")
        and (UnitExists("pet") or IsInGroup()) then
        local tanking, _, scaled = UnitDetailedThreatSituation("player", "target")
        if not Secret(tanking) and not Secret(scaled) and not tanking and scaled and scaled >= THREAT_AT then
            high = true
        end
    end
    if high and not threatHigh then Warnings.Flash() end
    threatHigh = high
end

function Warnings.ResetPosition()
    DB().warnPos = nil
    if box then PlaceBox() end
end

-- The settings page's preview button.
function Warnings.Test()
    Show("test", "LOW ON AMMO", "Only 120 left")
end

function Warnings:Init()
    -- the first look waits for the pet and spellbook to be readable after a login
    C_Timer.After(5, function()
        C_Timer.NewTicker(0.5, function()
            CheckBox()
            CheckThreat()
        end)
    end)
end
