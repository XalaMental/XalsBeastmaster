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

-- ── The stack (shared by every pop-up) ───────────────────────────
-- Pop-ups slide out to the right of the alert icons (ZoneAlerts.Column) and stack downward, the one that
-- appeared first on top. They are not dragged: drag the icons and the pop-ups follow. A click closes one.
local stacked = {}      -- every pop-up built so far
local shownCount = 0

function LearnAlert.MakeStacked(f)
    f:SetClampedToScreen(true)
    stacked[#stacked + 1] = f
    f:HookScript("OnShow", function(self)
        shownCount = shownCount + 1
        self.order = shownCount
    end)
    f:HookScript("OnHide", function(self) self.stackY = nil end)
    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self.pressed = true end
    end)
end

-- Call at the top of a pop-up's OnUpdate. A release after a press on it closes it; it never moves.
function LearnAlert.DragTick(self)
    if self.pressed and not IsMouseButtonDown("LeftButton") then
        self.pressed = nil
        self:Hide()
    end
    return false
end

local stacker = CreateFrame("Frame")
stacker:SetScript("OnUpdate", function()
    local list = {}
    for _, f in ipairs(stacked) do
        if f:IsShown() then list[#list + 1] = f end
    end
    if #list == 0 then return end
    table.sort(list, function(a, b) return (a.order or 0) < (b.order or 0) end)
    local column = addonTable.ZoneAlerts.Column()
    local y = 0
    for _, f in ipairs(list) do
        if f.stackY ~= y or f.stackColumn ~= column then
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", column, "TOPRIGHT", 10, -y)
            f.stackY, f.stackColumn = y, column
        end
        y = y + f:GetHeight() + 8
    end
end)

-- ── The card (shared by every pop-up) ────────────────────────────
-- A low rounded leather card: a round chip with the picture on the left, then a small heading, the name and a line
-- of words, with links under them and a close x (see the alert-strip mockup).
local TEX = "Interface\\AddOns\\XalsBeastmaster\\Textures\\"
local CARD_W = 330
local TEXT_X = 56
local OK = { 0.56, 0.84, 0.58 }      -- green for good news

function LearnAlert.BuildCard(frameName)
    local f = CreateFrame("Frame", frameName, UIParent)
    f:SetSize(CARD_W, 56)
    f:SetFrameStrata("DIALOG")
    addonTable.MapLayer.Add(f)
    f:SetToplevel(true)
    f:EnableMouse(true)
    LearnAlert.MakeStacked(f)
    Art.Rounded(f)

    f.chip = f:CreateTexture(nil, "BACKGROUND", nil, 1)
    f.chip:SetSize(36, 36)
    f.chip:SetPoint("TOPLEFT", f, "TOPLEFT", 10, -10)
    f.chip:SetTexture(TEX .. "AlertChip")
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetPoint("TOPLEFT", f.chip, "TOPLEFT", 6, -6)
    f.icon:SetPoint("BOTTOMRIGHT", f.chip, "BOTTOMRIGHT", -6, 6)

    local width = CARD_W - TEXT_X - 26
    f.eyebrow = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 10, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    f.eyebrow:SetPoint("TOPLEFT", f, "TOPLEFT", TEXT_X, -9)
    f.eyebrow:SetWidth(width)
    f.eyebrow:SetJustifyH("LEFT")

    f.title = Brand.FS(f, "", Brand.TITLE_FONT_PATH, 15, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    f.title:SetPoint("TOPLEFT", f.eyebrow, "BOTTOMLEFT", 0, -3)
    f.title:SetWidth(width)
    f.title:SetJustifyH("LEFT")
    f.title:SetWordWrap(true)

    f.sub = Brand.FS(f, "", Brand.BODY_FONT_PATH, 12, nil,
        Brand.DESC_COLOR[1], Brand.DESC_COLOR[2], Brand.DESC_COLOR[3])
    f.sub:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -2)
    f.sub:SetWidth(width)
    f.sub:SetJustifyH("LEFT")
    f.sub:SetWordWrap(true)

    f.skips, f.linkCount = {}, 0
    local close = Art.CloseButton(f, function() f:Hide() end, 16)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -7, -6)
    return f
end

-- Green heading and chip for good news, blue for the rest.
function LearnAlert.SetTrim(f, green)
    local c = green and OK or Brand.HEADER_COLOR
    f.eyebrow:SetTextColor(c[1], c[2], c[3])
    f.chip:SetTexture(TEX .. (green and "AlertChipGreen" or "AlertChip"))
end

-- Link number i under the words (made the first time it is asked for); the caller sets card.linkCount.
function LearnAlert.Link(f, i, text, onClick)
    local link = f.skips[i]
    if not link then
        link = Art.TextLink(f, " ", function() end, 12)
        f.skips[i] = link
    end
    link.label:SetText(text)
    link.label:SetWordWrap(true)
    link.label:SetJustifyH("LEFT")
    link:SetScript("OnClick", onClick)
    link:Show()
end

function LearnAlert.HideLinks(f)
    for _, link in ipairs(f.skips) do link:Hide() end
    f.linkCount = 0
end

-- Sizes the card to its words and the links under them.
function LearnAlert.FitCard(f)
    local y = 9 + math.ceil(f.eyebrow:GetStringHeight()) + 3 + math.ceil(f.title:GetStringHeight())
    local subH = math.ceil(f.sub:GetStringHeight())
    if subH > 0 then y = y + 2 + subH end
    for i = 1, f.linkCount do
        local link = f.skips[i]
        link.label:SetWidth(CARD_W - TEXT_X - 14)
        local h = math.ceil(link.label:GetStringHeight()) + 6
        link:SetSize(CARD_W - TEXT_X - 10, h)
        link:ClearAllPoints()
        if i == 1 then y = y + 4 end
        link:SetPoint("TOPLEFT", f, "TOPLEFT", TEXT_X - 4, -y)
        y = y + h
    end
    f:SetHeight(math.max(56, y + 11))
end

-- ── The pop-up ───────────────────────────────────────────────────
local popup
local hideAt = 0

local function Build()
    local f = LearnAlert.BuildCard("XalsBeastmasterLearnAlert")
    f.eyebrow:SetText("PET SKILL LEARNED")
    LearnAlert.SetTrim(f, true)
    f.icon:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready")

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
    LearnAlert.FitCard(popup)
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
                    addonTable.PetBook.Learned()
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
