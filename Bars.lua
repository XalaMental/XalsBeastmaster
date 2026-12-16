-- Bars.lua
-- Xal's Beastmaster - the aspect, trap, buff and tracking bars (buttons you can drag), the pop-up that appears when a
-- buff is missing, which aspect you are in, and the timers for your summoned hawks.
--
-- Every bar fills itself: one button for each spell you have learned, and a new button appears when you learn more.
-- Every bar has its own on/off, button size, spacing, row or column, mouse-over and position settings.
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

local HAWK_IDS = { [1293241] = true, [1293527] = true }
local HAWK_LIFE, MAX_HAWKS = 18, 2

-- first-rank spell IDs; they only give the spells' names in your language
local ASPECT_IDS = { 13165, 13163, 5118, 13159, 13161, 20043 }
local TRAP_IDS = { 13795, 1499, 13809, 13813 }
local TRACK_IDS = { 1494, 19878, 19879, 19880, 19882, 19883, 19884, 19885 }
local RUNNING = { [5118] = true, [13159] = true }      -- Cheetah and the Pack: you are dazed if hit

-- spells found by name when the spellbook list does not show them; keep = the pop-up asks for it when it is off
local ASPECT_FALLBACK = { "Aspect of the Hawk", "Aspect of the Monkey", "Aspect of the Cheetah", "Aspect of the Pack",
    "Aspect of the Wild", "Aspect of the Beast" }
local TRAP_FALLBACK = { "Immolation Trap", "Freezing Trap", "Frost Trap", "Explosive Trap" }
local BUFF_SPELLS = {
    { name = "Trueshot Aura", keep = true },
    { name = "Rapid Fire" },
    { name = "Bestial Wrath" },
}

local bars = {}                         -- "aspect" / "trap" / "buff" / "track" / "missing" -> frame
local aspects, traps, buffs, tracks = {}, {}, {}, {}   -- { { name, icon }, ... } that you know
local aspect                            -- the name of the aspect you are in, or nil
local activeAuras                       -- set of your buff names, or nil when the game will not tell us
local activeTrack = {}                  -- set of the tracking you have on
local hawks = {}                        -- times your hawks leave
local hawkFrame
local dirty = true
local dismissed = false                 -- the missing-buff pop-up was right-clicked away until the next fight
local lastSignature, lastPopup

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
-- A spell by name: its name, icon and ID when you know it.
local function KnownSpell(name)
    local info = C_Spell.GetSpellInfo and C_Spell.GetSpellInfo(name)
    local id = info and info.spellID
    if id and ((IsPlayerSpell and IsPlayerSpell(id)) or (IsSpellKnown and IsSpellKnown(id))) then
        return info.name or name, info.iconID, id
    end
end

local function Add(list, done, name, icon)
    if not name or done[name] then return end
    done[name] = true
    list[#list + 1] = { name = name, icon = icon or C_Spell.GetSpellTexture(name) }
end

local function ScanSpellbook(aspectDone, trapDone, trackDone)
    if not (C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines and Enum and Enum.SpellBookSpellBank) then return end
    local bank = Enum.SpellBookSpellBank.Player
    local future = Enum.SpellBookItemType and Enum.SpellBookItemType.FutureSpell
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if info then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local item = C_SpellBook.GetSpellBookItemInfo(slot, bank)
                local name = item and item.name
                if name and not item.isPassive and not (future and item.itemType == future)
                    and (not item.spellID or IsPlayerSpell(item.spellID)) then
                    if name:find("^Aspect of ") then
                        Add(aspects, aspectDone, name, item.iconID)
                    elseif name:find(" Trap$") then
                        Add(traps, trapDone, name, item.iconID)
                    elseif name:find("^Track ") then
                        Add(tracks, trackDone, name, item.iconID)
                    end
                end
            end
        end
    end
end

local function Scan()
    aspects, traps, buffs, tracks = {}, {}, {}, {}
    local aspectDone, trapDone, trackDone, buffDone = {}, {}, {}, {}
    pcall(ScanSpellbook, aspectDone, trapDone, trackDone)

    -- by name, for anything the spellbook list did not give
    for name in pairs(Names(ASPECT_IDS)) do
        local known, icon = KnownSpell(name)
        if known then Add(aspects, aspectDone, known, icon) end
    end
    for _, name in ipairs(ASPECT_FALLBACK) do
        local known, icon = KnownSpell(name)
        if known then Add(aspects, aspectDone, known, icon) end
    end
    for name in pairs(Names(TRAP_IDS)) do
        local known, icon = KnownSpell(name)
        if known then Add(traps, trapDone, known, icon) end
    end
    for _, name in ipairs(TRAP_FALLBACK) do
        local known, icon = KnownSpell(name)
        if known then Add(traps, trapDone, known, icon) end
    end

    -- tracking: the game's own list, so it matches the minimap
    if C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo then
        local ids = {}
        for _, id in ipairs(TRACK_IDS) do ids[id] = true end
        for i = 1, C_Minimap.GetNumTrackingTypes() do
            local info = C_Minimap.GetTrackingInfo(i)
            if type(info) == "table" then
                local id = not Secret(info.spellID) and info.spellID
                local name = not Secret(info.name) and info.name or (id and C_Spell.GetSpellName(id))
                if name and ((id and ids[id]) or name:find("^Track ")) and (not id or IsPlayerSpell(id)) then
                    Add(tracks, trackDone, name, info.texture)
                end
            end
        end
    end

    for _, b in ipairs(BUFF_SPELLS) do
        local name, icon = KnownSpell(b.name)
        if name and not buffDone[name] then
            buffDone[name] = true
            buffs[#buffs + 1] = { name = name, icon = icon, keep = b.keep }
        end
    end
end

-- ── Your buffs and tracking ──────────────────────────────────────
-- Fills the set of your buff names, and the aspect you are in. Leaves them as they were when the game will not say.
local function ReadAuras()
    if InCombatLockdown() or not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return end
    local mine = {}
    for _, a in ipairs(aspects) do mine[a.name] = true end
    local set, found = {}, nil
    for i = 1, 40 do
        local aura = C_UnitAuras.GetAuraDataByIndex("player", i, "HELPFUL")
        if not aura then break end
        if Secret(aura.name) then
            activeAuras = nil
            return                              -- cannot tell: keep the aspect we had
        end
        set[aura.name] = true
        if not found and mine[aura.name] then found = aura.name end
    end
    activeAuras = set
    aspect = found
end

local function ReadTracking()
    activeTrack = {}
    if not (C_Minimap and C_Minimap.GetNumTrackingTypes and C_Minimap.GetTrackingInfo) then return end
    for i = 1, C_Minimap.GetNumTrackingTypes() do
        local info = C_Minimap.GetTrackingInfo(i)
        if type(info) == "table" and not Secret(info.active) and info.active then
            local name = not Secret(info.name) and info.name
            if name then activeTrack[name] = true end
        end
    end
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
-- setting is the on/off key; the others are setting .. "Size", "Gap", "Vertical" and "Hover", and setting .. "Pos".
-- off = the bar is off until you turn it on.
local BARS = {
    aspect = { setting = "aspectBar", y = -170, list = function() return aspects end,
        lit = function(b) return b.spell == aspect end },
    trap = { setting = "trapBar", y = -215, list = function() return traps end },
    buff = { setting = "buffBar", y = -305, off = true, list = function() return buffs end,
        lit = function(b) return activeAuras and activeAuras[b.spell] end },
    track = { setting = "trackBar", y = -350, off = true, list = function() return tracks end,
        lit = function(b) return activeTrack[b.spell] end },
    missing = { setting = "missingBuffs", y = 70, popup = true },
}
local ORDER = { "aspect", "trap", "buff", "track", "missing" }

local function Enabled(def)
    local v = DB()[def.setting]
    if def.off then return v == true end
    return v ~= false
end

local function Num(key, default, lo, hi)
    local v = tonumber(DB()[key])
    if not v then return default end
    return math.max(lo, math.min(hi, v))
end

local function Place(f, def)
    local pos = DB()[def.setting .. "Pos"]
    f:ClearAllPoints()
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 0, def.y)
    end
end

local function Button(f, def, i)
    local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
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
        DB()[def.setting .. "Pos"] = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(self.spell or "", 1, 1, 1)
        if def.popup then
            GameTooltip:AddLine("|cff999999Right-click to hide this until your next fight|r")
        else
            GameTooltip:AddLine("|cff999999Drag to move the bar|r")
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    if def.popup then
        b:SetScript("OnMouseUp", function(_, button)
            if button == "RightButton" then
                dismissed = true
                f:SetAlpha(0)
                lastPopup = nil
            end
        end)
    end
    f.buttons[i] = b
    return b
end

local function Build(key, def)
    local f = CreateFrame("Frame", nil, UIParent)
    -- the aspect bar sits a layer up, so another add-on's frames cannot cover it
    f:SetFrameStrata(key == "aspect" and "MEDIUM" or "LOW")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f.buttons = {}
    bars[key] = f
    addonTable.Positions.Add(def.setting .. "Pos", f)
    Place(f, def)
    if def.popup then
        local back = f:CreateTexture(nil, "BACKGROUND")
        back:SetAllPoints()
        back:SetColorTexture(0.06, 0.06, 0.08, 0.92)
        Art.Edge(f)
        f.head = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 12, "OUTLINE", 1, 0.82, 0.4)
        f.head:SetPoint("TOPLEFT", f, "TOPLEFT", 8, -7)
    end
    -- bars set to show only under the mouse fade out until it comes over them
    f:SetScript("OnUpdate", function(self)
        if not self.hover then return end
        local want = self:IsMouseOver() and 1 or 0
        if self:GetAlpha() ~= want then self:SetAlpha(want) end
    end)
    return f
end

local function Layout(key, list, heading)
    local def = BARS[key]
    list = list or def.list()
    local f = bars[key]
    if not Enabled(def) or #list == 0 then
        if f then f:Hide() end
        return
    end
    f = f or Build(key, def)

    local size = Num(def.setting .. "Size", 34, 20, 64)
    local gap = Num(def.setting .. "Gap", 4, 0, 20)
    local vertical = DB()[def.setting .. "Vertical"] == true
    local pad = def.popup and 8 or 0
    local head = def.popup and 20 or 0
    local run = #list * (size + gap) - gap
    local w = (vertical and size or run) + pad * 2
    local h = (vertical and run or size) + pad * 2 + head
    if def.popup then w = math.max(w, 130) end
    f:SetSize(w, h)
    if f.head then f.head:SetText(heading or "") end

    f.hover = not def.popup and DB()[def.setting .. "Hover"] == true
    if not f.hover then f:SetAlpha(1) end

    for i, spell in ipairs(list) do
        local b = f.buttons[i] or Button(f, def, i)
        b:SetSize(size, size)
        b.spell = spell.name
        b.tex:SetTexture(spell.icon)
        b:SetAttribute("spell", spell.name)
        -- an aspect is cast with "!", so pressing the one you are in does not switch it off
        local isAspect = spell.name:find("^Aspect of ") ~= nil
        b:SetAttribute("type1", isAspect and "macro" or "spell")
        b:SetAttribute("macrotext1", isAspect and ("/cast !" .. spell.name) or nil)
        b:ClearAllPoints()
        local step = (i - 1) * (size + gap)
        if vertical then
            b:SetPoint("TOPLEFT", f, "TOPLEFT", pad, -(pad + head + step))
        else
            b:SetPoint("TOPLEFT", f, "TOPLEFT", pad + step, -(pad + head))
        end
        b:Show()
    end
    for i = #list + 1, #f.buttons do f.buttons[i]:Hide() end
    f:Show()
end

-- ── The missing-buff pop-up ──────────────────────────────────────
-- What you could use right now: your aspects when you are in none, and any buff you keep up that is off.
local function Missing()
    local list, heading = {}, nil
    if not activeAuras then return list end
    if #aspects > 0 and not aspect then
        for _, a in ipairs(aspects) do list[#list + 1] = a end
        heading = "Pick an aspect"
    end
    local lacking = 0
    for _, b in ipairs(buffs) do
        if b.keep and not activeAuras[b.name] then
            list[#list + 1] = b
            lacking = lacking + 1
        end
    end
    if lacking > 0 then
        heading = heading and "Missing buffs" or ("Missing: " .. (list[#list].name))
        if heading ~= "Missing buffs" and lacking > 1 then heading = "Missing buffs" end
    end
    return list, heading
end

local function PopupAllowed()
    return not dismissed and not IsResting() and not IsMounted() and not UnitOnTaxi("player")
        and not UnitIsDeadOrGhost("player")
end

local function UpdatePopup()
    local def = BARS.missing
    local list, heading = {}, nil
    if Enabled(def) and PopupAllowed() then list, heading = Missing() end
    local names = {}
    for _, e in ipairs(list) do names[#names + 1] = e.name end
    local sig = table.concat(names, "|")
    if sig == lastPopup then return end
    lastPopup = sig
    Layout("missing", list, heading)
end

-- ── Keeping them up to date ──────────────────────────────────────
-- The settings that change how a bar looks, as one line, so a change is noticed.
local function Signature()
    local out = {}
    for _, key in ipairs(ORDER) do
        local s = BARS[key].setting
        local db = DB()
        out[#out + 1] = table.concat({ tostring(db[s]), tostring(db[s .. "Size"]), tostring(db[s .. "Gap"]),
            tostring(db[s .. "Vertical"]), tostring(db[s .. "Hover"]) }, ",")
    end
    return table.concat(out, ";")
end

-- Rebuilds the bars; waits for the end of a fight.
function Bars.Update()
    dirty = true
end

function Bars.ResetPositions()
    local db = DB()
    for _, key in ipairs(ORDER) do db[BARS[key].setting .. "Pos"] = nil end
    db.hawkPos = nil
    if InCombatLockdown() then return end
    for key, f in pairs(bars) do Place(f, BARS[key]) end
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
    -- once: put the aspect bar back on, always visible, in its usual spot
    local db = DB()
    if not db.aspectBarBack then
        db.aspectBarBack = true
        db.aspectBar, db.aspectBarHover, db.aspectBarPos = nil, nil, nil
    end
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
    events:SetScript("OnEvent", function(_, event, _, _, spellID)
        if event == "PLAYER_REGEN_DISABLED" then
            -- a secure frame cannot be hidden in a fight, but it can be made invisible
            dismissed = false
            if bars.missing then bars.missing:SetAlpha(0) end
            return
        elseif event == "PLAYER_REGEN_ENABLED" then
            if bars.missing then bars.missing:SetAlpha(1) end
            lastPopup = nil
            dirty = true
            return
        elseif event ~= "UNIT_SPELLCAST_SUCCEEDED" then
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
        local sig = Signature()
        if sig ~= lastSignature then
            lastSignature = sig
            dirty = true
        end
        if dirty then
            dirty = false
            lastPopup = nil
            Scan()
            for _, key in ipairs(ORDER) do
                if not BARS[key].popup then Layout(key) end
            end
        end
        ReadAuras()
        ReadTracking()
        for _, key in ipairs(ORDER) do
            local def, f = BARS[key], bars[key]
            if f and def.lit then
                for _, b in ipairs(f.buttons) do b.on:SetShown(def.lit(b) and true or false) end
            end
        end
        UpdatePopup()
    end)
end
