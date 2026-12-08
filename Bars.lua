-- Bars.lua
-- Xal's Beastmaster - the aspect bar and trap bar (buttons you can drag), which aspect you are in, and the
-- timers for your summoned hawks.
--
-- Casting is protected, so each button is a secure button; the bars cannot be built, shown, hidden or moved in a
-- fight. The game hides buffs from add-ons in combat on Forever, so the aspect and the hawks are followed from
-- your own casts, and the aspect is checked against your buffs when the game allows it.
-- Summon Hawk's spell IDs (1293241, 1293527) and its 18 seconds, two at a time, are as an installed Forever
-- add-on uses them.

local addonName, addonTable = ...
local Bars = addonTable.Bars
local Brand = addonTable.BrandStyle
local Art = addonTable.MenuArt

local SIZE, GAP = 34, 4
local HAWK_IDS = { [1293241] = true, [1293527] = true }
local HAWK_LIFE, MAX_HAWKS = 18, 2

-- first-rank spell IDs, only used to get the spells' names in your language
local ASPECT_IDS = { 13165, 13163, 5118, 13159, 13161, 20043 }
local TRAP_IDS = { 13795, 1499, 13809, 13813 }
local RUNNING = { [5118] = true, [13159] = true }      -- Cheetah and the Pack: you are dazed if hit

local bars = {}                 -- "aspect" / "trap" -> frame
local aspects, traps = {}, {}   -- { { name, icon }, ... } that you know
local aspect                    -- the name of the aspect you are in, or nil
local hawks = {}                -- times your hawks leave
local hawkFrame
local dirty = true

local function DB() return addonTable.Engine.GetDB() end

local function Secret(v)
    return issecretvalue and issecretvalue(v)
end

local function Names(ids)
    local out = {}
    for _, id in ipairs(ids) do
        local name = C_Spell.GetSpellName(id)
        if name then out[name] = id end
    end
    return out
end

-- ── What you know ────────────────────────────────────────────────
local function Scan()
    aspects, traps = {}, {}
    if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines) then return end
    local aspectNames, trapNames = Names(ASPECT_IDS), Names(TRAP_IDS)
    local bank = Enum.SpellBookSpellBank.Player
    local done = {}
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
            local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            local name = item and item.name
            if name and not item.isPassive and not done[name] and item.spellID and IsPlayerSpell(item.spellID) then
                local entry = { name = name, icon = item.iconID }
                if aspectNames[name] or name:find("^Aspect of ") then
                    done[name] = true
                    aspects[#aspects + 1] = entry
                elseif trapNames[name] or name:find(" Trap$") then
                    done[name] = true
                    traps[#traps + 1] = entry
                end
            end
        end
    end
end

-- ── The aspect you are in ────────────────────────────────────────
local function ReadAspect()
    if InCombatLockdown() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    local mine = {}
    for _, a in ipairs(aspects) do mine[a.name] = true end
    for i = 1, 40 do
        local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
        if not aura then break end
        if Secret(aura.name) then return end     -- cannot tell: keep what we had
        if mine[aura.name] then
            aspect = aura.name
            return
        end
    end
    aspect = nil
end

-- The aspect you are in (or nil), and whether you know any.
function Bars.Aspect()
    return aspect, #aspects > 0
end

-- True when you are in Cheetah or the Pack.
function Bars.RunningAspect()
    if not aspect then return false end
    for id in pairs(RUNNING) do
        if C_Spell.GetSpellName(id) == aspect then return true end
    end
    return false
end

-- ── The bars ─────────────────────────────────────────────────────
local DEFS = {
    aspect = { setting = "aspectBar", pos = "aspectBarPos", y = -170, list = function() return aspects end },
    trap = { setting = "trapBar", pos = "trapBarPos", y = -215, list = function() return traps end },
}

local function Place(f, def)
    local pos = DB()[def.pos]
    f:ClearAllPoints()
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, def.y)
    end
end

local function Button(f, def, i)
    local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("LeftButtonUp", "LeftButtonDown")
    b:RegisterForDrag("LeftButton")
    b:SetAttribute("type1", "spell")
    Art.Edge(b)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.on = b:CreateTexture(nil, "OVERLAY")
    b.on:SetPoint("TOPLEFT", -6, 6)
    b.on:SetPoint("BOTTOMRIGHT", 6, -6)
    b.on:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    b.on:SetTexCoord(0.2, 0.8, 0.2, 0.8)
    b.on:SetBlendMode("ADD")
    b.on:Hide()
    b:SetScript("OnDragStart", function()
        if not InCombatLockdown() then f:StartMoving() end
    end)
    b:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        local point, _, relPoint, x, y = f:GetPoint()
        DB()[def.pos] = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.spell or "", 1, 1, 1)
        GameTooltip:AddLine("|cff999999Drag to move the bar|r")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f.buttons[i] = b
    return b
end

local function Layout(key)
    local def = DEFS[key]
    local list = def.list()
    local f = bars[key]
    if DB()[def.setting] == false or #list == 0 then
        if f then f:Hide() end
        return
    end
    if not f then
        f = CreateFrame("Frame", nil, UIParent)
        f:SetFrameStrata("LOW")
        f:SetMovable(true)
        f:SetClampedToScreen(true)
        f.buttons = {}
        bars[key] = f
        addonTable.Positions.Add(def.pos, f)
        Place(f, def)
    end
    f:SetSize(#list * (SIZE + GAP) - GAP, SIZE)
    for i, spell in ipairs(list) do
        local b = f.buttons[i] or Button(f, def, i)
        b.spell = spell.name
        b.tex:SetTexture(spell.icon)
        b:SetAttribute("spell", spell.name)
        b:ClearAllPoints()
        b:SetPoint("LEFT", f, "LEFT", (i - 1) * (SIZE + GAP), 0)
        b:Show()
    end
    for i = #list + 1, #f.buttons do f.buttons[i]:Hide() end
    f:Show()
end

-- Rebuilds both bars; waits for the end of a fight.
function Bars.Update()
    dirty = true
end

function Bars.ResetPositions()
    local db = DB()
    db.aspectBarPos, db.trapBarPos, db.hawkPos = nil, nil, nil
    if InCombatLockdown() then return end
    for key, f in pairs(bars) do Place(f, DEFS[key]) end
    if hawkFrame then
        hawkFrame:ClearAllPoints()
        hawkFrame:SetPoint("CENTER", UIParent, "CENTER", 0, -125)
    end
end

-- ── Hawk timers ──────────────────────────────────────────────────
local function BuildHawks()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(150, MAX_HAWKS * 20)
    addonTable.MapLayer.Add(f)
    addonTable.Positions.Add("hawkPos", f)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        DB().hawkPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    local pos = DB().hawkPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, -125)
    end
    f.rows = {}
    for i = 1, MAX_HAWKS do
        local bar = CreateFrame("StatusBar", nil, f)
        bar:SetSize(150, 15)
        bar:SetPoint("TOP", f, "TOP", 0, -(i - 1) * 20)
        bar:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
        bar:SetStatusBarColor(0.85, 0.6, 0.2)
        bar:SetMinMaxValues(0, HAWK_LIFE)
        Art.Edge(bar)
        bar.text = Brand.FS(bar, "", Brand.BODY_FONT_PATH_SEMIBOLD, 11, "OUTLINE", 1, 1, 1)
        bar.text:SetPoint("CENTER")
        bar:Hide()
        f.rows[i] = bar
    end
    f:SetScript("OnUpdate", function(self)
        local now = GetTime()
        for i = #hawks, 1, -1 do
            if hawks[i] <= now then table.remove(hawks, i) end
        end
        for i, bar in ipairs(self.rows) do
            local left = hawks[i] and (hawks[i] - now)
            bar:SetShown(left ~= nil)
            if left then
                bar:SetValue(left)
                bar.text:SetText(("Hawk  %.0f"):format(math.ceil(left)))
            end
        end
        if #hawks == 0 then self:Hide() end
    end)
    return f
end

local function HawkOut()
    if DB().hawkTimers == false then return end
    hawks[#hawks + 1] = GetTime() + HAWK_LIFE
    if #hawks > MAX_HAWKS then table.remove(hawks, 1) end
    hawkFrame = hawkFrame or BuildHawks()
    hawkFrame:Show()
end

-- ── Events ───────────────────────────────────────────────────────
local events = CreateFrame("Frame")
function Bars:Init()
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:SetScript("OnEvent", function(_, event, _, _, spellID)
        if event ~= "UNIT_SPELLCAST_SUCCEEDED" then
            dirty = true
            return
        end
        if not spellID or Secret(spellID) then return end
        if HAWK_IDS[spellID] then HawkOut() end
        local name = C_Spell.GetSpellName(spellID)
        for _, a in ipairs(aspects) do
            if a.name == name then aspect = name end
        end
    end)
    C_Timer.NewTicker(0.5, function()
        if InCombatLockdown() then return end
        if dirty then
            dirty = false
            Scan()
            Layout("aspect")
            Layout("trap")
        end
        ReadAspect()
        local f = bars.aspect
        if f then
            for _, b in ipairs(f.buttons) do b.on:SetShown(b.spell == aspect) end
        end
    end)
end
