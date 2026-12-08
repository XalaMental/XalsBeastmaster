-- LearnAlert.lua
-- Xal's Beastmaster - a pop-up when your pet or you learn a pet skill, like Bite.
--
-- The game says it in a system message ("...learned...", the text is the client's own
-- ERR_LEARN_ABILITY_S, ERR_LEARN_SPELL_S, ERR_PET_LEARN_ABILITY_S and ERR_PET_LEARN_SPELL_S). Those are turned into
-- patterns so every client language works; only the names of hunter pet skills count, so ordinary spells never
-- pop anything up.

local addonName, addonTable = ...
local LearnAlert = addonTable.LearnAlert
local Art = addonTable.MenuArt
-- the leather look's own colors, whatever skin is picked
local Brand = setmetatable({
    TEXT_COLOR = Art.COLOR.ivory, BODY_COLOR = Art.COLOR.text,
    DESC_COLOR = Art.COLOR.desc, HEADER_COLOR = Art.COLOR.blue, GOLD = Art.COLOR.text,
}, { __index = addonTable.BrandStyle })

local patterns
local function BuildPatterns()
    patterns = {}
    for _, g in ipairs({ "ERR_LEARN_ABILITY_S", "ERR_LEARN_SPELL_S", "ERR_PET_LEARN_ABILITY_S", "ERR_PET_LEARN_SPELL_S" }) do
        local f = _G[g]
        if type(f) == "string" and f:find("%s", 1, true) then
            patterns[#patterns + 1] = "^" .. f:gsub("[%(%)%.%[%]%*%+%-%?%^%$]", "%%%0"):gsub("%%s", "(.+)") .. "$"
        end
    end
end

-- "[Swipe]", "Swipe (Rank 2)" or a spell link, down to the plain name and, when it is there, the rank.
local function Parse(what)
    local spellID = tonumber(what:match("|Hspell:(%d+)"))
    local plain = what:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H[^|]*|h", ""):gsub("|h", "")
    local name, sub = plain:match("^%[?(.-)%]?%s*%((.-)%)%]?$")
    name = name or plain:match("^%[?(.-)%]?$")
    local rank = sub and tonumber(sub:match("%d+")) or nil
    return spellID, name, rank
end

-- ── Dragging (shared by every pop-up) ────────────────────────────
-- Hold the mouse on a pop-up and drag it anywhere; the spot is saved under db[key]. A click that did not move
-- it still closes it.
local DEFAULT_POS = {
    learnAlertPos = { "TOP", 0, -150 },
    nearAlertPos = { "TOP", 0, -240 },
    rareAlertPos = { "TOP", 0, -350 },
}

local function PlaceDefault(f, key)
    local d = DEFAULT_POS[key]
    f:ClearAllPoints()
    f:SetPoint(d[1], UIParent, d[1], d[2], d[3])
end

function LearnAlert.MakeDraggable(f, key)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    local pos = addonTable.Engine.GetDB()[key]
    if pos and pos.point then
        f:ClearAllPoints()
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        PlaceDefault(f, key)
    end
    f.posKey = key
    addonTable.Positions.Add(key, f)
    -- The game's own drag event did not fire on these pop-ups, so the drag is followed by hand: the press is
    -- noted, and DragTick (called from the pop-up's OnUpdate) starts the move once the mouse has gone a few
    -- pixels and finishes it when the button is let go. A release without a move is a click and closes it.
    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then
            self.pressX, self.pressY = GetCursorPosition()
        end
    end)
end

-- Call at the top of a pop-up's OnUpdate. Returns true while it is being dragged.
function LearnAlert.DragTick(self)
    if not self.pressX then return false end
    if not IsMouseButtonDown("LeftButton") then
        local wasDragging = self.dragging
        self.pressX, self.pressY = nil, nil
        if wasDragging then
            self:StopMovingOrSizing()
            self.dragging = false
            local point, _, relPoint, x, y = self:GetPoint()
            addonTable.Engine.GetDB()[self.posKey] = { point = point, relPoint = relPoint, x = x, y = y }
        else
            self:Hide()
        end
        return false
    end
    if not self.dragging then
        local x, y = GetCursorPosition()
        if math.abs(x - self.pressX) + math.abs(y - self.pressY) > 6 then
            self.dragging = true
            self:StartMoving()
        end
    end
    return self.dragging == true
end

local active = {}   -- pop-ups built so far, so a reset can move them at once

function LearnAlert.ResetPositions()
    local db = addonTable.Engine.GetDB()
    db.learnAlertPos, db.nearAlertPos, db.rareAlertPos = nil, nil, nil
    for key, f in pairs(active) do PlaceDefault(f, key) end
end

function LearnAlert.Register(f, key)
    active[key] = f
end

-- ── The pop-up ───────────────────────────────────────────────────
local popup
local hideAt = 0

local function Build()
    local f = CreateFrame("Frame", "XalsBeastmasterLearnAlert", UIParent)
    f:SetSize(320, 86)
    f:SetFrameStrata("DIALOG")
    addonTable.MapLayer.Add(f)
    f:SetToplevel(true)
    f:EnableMouse(true)
    LearnAlert.MakeDraggable(f, "learnAlertPos")
    LearnAlert.Register(f, "learnAlertPos")

    Art.Panel(f, 30)

    f.eyebrow = Brand.FS(f, "PET SKILL LEARNED", Brand.BODY_FONT_PATH_SEMIBOLD, 11, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    f.eyebrow:SetPoint("TOP", f, "TOP", 0, -12)

    f.title = Brand.FS(f, "", Brand.TITLE_FONT_PATH, 20, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    f.title:SetPoint("TOP", f.eyebrow, "BOTTOM", 0, -6)

    f.sub = Brand.FS(f, "", Brand.BODY_FONT_PATH, 12, nil,
        Brand.DESC_COLOR[1], Brand.DESC_COLOR[2], Brand.DESC_COLOR[3])
    f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -4)

    f:SetScript("OnUpdate", function(self)
        if LearnAlert.DragTick(self) then hideAt = GetTime() + 3 self:SetAlpha(1) return end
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

function LearnAlert.Show(name, rank)
    popup = popup or Build()
    popup.title:SetText(name)
    popup.sub:SetText(rank and ("Rank " .. rank) or "")
    popup:SetAlpha(1)
    hideAt = GetTime() + 6
    popup:Show()
end

-- A message can come twice (pet and hunter); one pop-up covers both.
local lastKey, lastAt = nil, 0

function LearnAlert.OnSystemMessage(msg)
    if type(msg) ~= "string" then return end
    if addonTable.Engine.GetDB().learnAlert == false then return end
    if not patterns then BuildPatterns() end
    for _, pat in ipairs(patterns) do
        local what = msg:match(pat)
        if what then
            local spellID, name, rank = Parse(what)
            if spellID then
                local n, r = addonTable.Pet.FromSpell(spellID)
                if n then name, rank = n, r end
            end
            if name and addonTable.Pet.IsSkill(name) then
                if not rank and spellID and C_Spell and C_Spell.GetSpellSubtext then
                    local sub = C_Spell.GetSpellSubtext(spellID)
                    if type(sub) == "string" then rank = tonumber(sub:match("%d+")) end
                end
                local key = name .. ":" .. tostring(rank)
                if key ~= lastKey or GetTime() - lastAt > 3 then
                    lastKey, lastAt = key, GetTime()
                    LearnAlert.Show(name, rank)
                    -- once the game has updated the training book, see whether this pet has anything left
                    C_Timer.After(1.5, function() addonTable.NearAlert.CheckDone() end)
                end
            end
            return
        end
    end
end

-- The settings window's preview button.
function LearnAlert.Test()
    LearnAlert.Show("Bite", 1)
end

function LearnAlert.ResetSkin()
    if popup then popup:Hide() end
    popup = nil
end
