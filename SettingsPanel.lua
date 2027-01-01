-- SettingsPanel.lua
-- Xal's Beastmaster - settings.
--
-- A standalone window painted to match the collar: a leather header with the title and a
-- search box, a braided cord under it, a strap of pages down the left grouped by what they
-- are for, and each setting in an iron-edged card with a leather name tag. Home is the
-- forest banner. A page taller than the window scrolls. The game's own AddOns list has a
-- small entry that opens the window.

local addonName, addonTable = ...
local SettingsPanel = addonTable.SettingsPanel
local Brand         = addonTable.BrandStyle

local function GetDB()
    return addonTable.Engine.GetDB()
end

local PANEL_NAME = "Xal's Beastmaster"
local WINDOW_NAME = "XalsBeastmasterOptionsWindow"
local ART = "Interface\\AddOns\\" .. addonName .. "\\Textures\\Menu\\"

local EDGE = 4                      -- the iron frame
local TOP_H, SIDE_W = 92, 180
local PAGE_W, BODY_H = 552, 646
local WIN_W = EDGE * 2 + SIDE_W + PAGE_W
local WIN_H = EDGE * 2 + TOP_H + BODY_H

local CARD_X = 14
local CARD_W = PAGE_W - CARD_X * 2
local CARD_PAD = 12
local CARD_GAP = 26                 -- room for the next card's name tag
local ROW_W = CARD_W - CARD_PAD * 2 + 8

local STRIP_H, BANNER_H = 86, 330
local RIGHT_MARGIN = 16

-- The window has its own fixed colors; the art is painted to sit on them.
local COLOR = {
    text = { 0.914, 0.886, 0.831 }, desc = { 0.659, 0.604, 0.533 }, ivory = { 0.925, 0.875, 0.761 },
    blue = { 0.298, 0.761, 1.000 }, off = { 0.467, 0.420, 0.376 }, tab = { 0.804, 0.741, 0.651 },
    group = { 0.839, 0.698, 0.478 }, card = { 0.125, 0.090, 0.074 }, iron = { 0.490, 0.463, 0.537 },
    field = { 0.071, 0.047, 0.035 }, black = { 0, 0, 0 }, white = { 1, 1, 1 },
}

local window, rootPanel, scrollFrame, content
local FitWindow
local sectionButtons = {}
local activeSection = "Home"
local found = ""          -- the searched word, to mark where it is
local firstFound          -- the first thing on the page that matched it
local pageCards = {}
local sizers = {}         -- rows sized from where their last line really ends

-- ── Small pieces ─────────────────────────────────────────────────
local function Fill(parent, color, layer, alpha, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    local c = COLOR[color]
    t:SetColorTexture(c[1], c[2], c[3], alpha or 1)
    return t
end

local function Picture(parent, file, w, h, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(ART .. file)
    t:SetSize(w, h)
    return t
end

local function Words(parent, text, size, color, font)
    local c = COLOR[color]
    local fs = Brand.FS(parent, text, font or Brand.BODY_FONT_PATH, size, "", c[1], c[2], c[3])
    fs:SetShadowColor(0, 0, 0, 0.85)
    fs:SetShadowOffset(1, -1)
    return fs
end

local function SetColor(fs, color)
    local c = COLOR[color]
    fs:SetTextColor(c[1], c[2], c[3], 1)
end

-- a line round a frame, `size` thick
local function Border(frame, color, size, layer)
    for _, spec in ipairs({
        { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
        { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true },
    }) do
        local t = Fill(frame, color, layer or "BORDER")
        t:SetPoint(spec[1])
        t:SetPoint(spec[2])
        if spec[3] then t:SetWidth(size) else t:SetHeight(size) end
    end
end

-- a picture whose two ends keep their shape while the middle stretches (the name tag and
-- the leather buttons: each end is an eighth of the picture)
local function Sliced(parent, file, height, endW, layer)
    local pieces = {}
    for i, coords in ipairs({ { 0, 0.125 }, { 0.125, 0.875 }, { 0.875, 1 } }) do
        local t = parent:CreateTexture(nil, layer or "BACKGROUND")
        t:SetTexture(ART .. file)
        t:SetTexCoord(coords[1], coords[2], 0, 1)
        t:SetHeight(height)
        pieces[i] = t
    end
    local left, middle, right = pieces[1], pieces[2], pieces[3]
    left:SetWidth(endW)
    right:SetWidth(endW)
    left:SetPoint("LEFT", parent, "LEFT", 0, 0)
    right:SetPoint("RIGHT", parent, "RIGHT", 0, 0)
    middle:SetPoint("LEFT", left, "RIGHT", 0, 0)
    middle:SetPoint("RIGHT", right, "LEFT", 0, 0)
    return function(newFile)
        for _, t in ipairs(pieces) do t:SetTexture(ART .. newFile) end
    end
end

-- a leather button as wide as its words
local function LeatherButton(parent, label, onClick, width, face)
    local b = CreateFrame("Button", nil, parent)
    local fs = Words(b, label, 12, "ivory", Brand.BODY_FONT_PATH_SEMIBOLD)
    fs:SetPoint("CENTER", 0, 1)
    b:SetSize(width or math.min(ROW_W, math.ceil(fs:GetStringWidth()) + 36), 32)
    Sliced(b, face or "Button", 32, 16)
    local shine = Fill(b, "white", "ARTWORK", 0.07)
    shine:SetPoint("TOPLEFT", 6, -4)
    shine:SetPoint("BOTTOMRIGHT", -6, 5)
    shine:Hide()
    b:SetScript("OnEnter", function() shine:Show() end)
    b:SetScript("OnLeave", function() shine:Hide() end)
    b:SetScript("OnClick", onClick)
    b.label = fs
    return b
end

local function Matches(...)
    if found == "" then return false end
    for i = 1, select("#", ...) do
        local text = select(i, ...)
        if text and text:lower():find(found, 1, true) then return true end
    end
    return false
end

-- ── Cards ────────────────────────────────────────────────────────
-- Everything inside a card chains off `card.anchor` (the last element added),
-- so FitCard can size the card from that element's real bottom once the page
-- has drawn - no GetStringHeight guessing.
local function NewCard(parent, title)
    local card = CreateFrame("Frame", nil, parent)
    local prev = pageCards[#pageCards]
    if prev then
        card:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -CARD_GAP)
    else
        card:SetPoint("TOPLEFT", parent, "TOPLEFT", CARD_X, -(STRIP_H + CARD_GAP))
    end
    card:SetWidth(CARD_W)
    card:SetHeight(60) -- placeholder; FitCard sets the real height

    local back = Fill(card, "card", "BACKGROUND", 0.95)
    back:SetAllPoints()
    Border(card, "iron", 2)

    local tag = CreateFrame("Frame", nil, card)
    tag:SetPoint("TOPLEFT", card, "TOPLEFT", 12, 16)
    local name = Words(tag, title, 15, "ivory", Brand.TITLE_FONT_PATH)
    name:SetPoint("CENTER", 0, 1)
    tag:SetSize(math.ceil(name:GetStringWidth()) + 52, 32)
    Sliced(tag, "Tag", 32, 16)
    if Matches(title) then firstFound = firstFound or card end

    local top = card:CreateTexture(nil, "ARTWORK")
    top:SetColorTexture(0, 0, 0, 0)
    top:SetHeight(1)
    top:SetPoint("TOPLEFT", card, "TOPLEFT", CARD_PAD, -18)
    top:SetPoint("TOPRIGHT", card, "TOPRIGHT", -CARD_PAD, -18)
    card.anchor = top

    pageCards[#pageCards + 1] = card
    return card
end

local function Place(card, elem, gap, xNudge)
    elem:SetPoint("TOPLEFT", card.anchor, "BOTTOMLEFT", xNudge or 0, -gap)
    card.anchor = elem
end

-- after something nudged sideways, the next element lines back up with the card padding
local function LineUp(card, elem, nudge)
    local spacer = card:CreateTexture(nil, "ARTWORK")
    spacer:SetSize(1, 1)
    spacer:SetColorTexture(0, 0, 0, 0)
    spacer:SetPoint("TOPLEFT", elem, "BOTTOMLEFT", -nudge, 0)
    card.anchor = spacer
end

local function FitCard(card)
    local top, bottom = card:GetTop(), card.anchor and card.anchor:GetBottom()
    if top and bottom then
        card:SetHeight(math.max(40, (top - bottom) + CARD_PAD))
    end
end

local function CardDesc(card, text, gap)
    local desc = Words(card, "", 13, "desc")
    desc:SetWidth(CARD_W - CARD_PAD * 2)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetSpacing(2)
    desc:SetText(text)
    Place(card, desc, gap)
    if Matches(text) then firstFound = firstFound or desc end
    return desc
end

-- A crystal, a label and a description; the whole row is the switch. getFn/setFn are
-- optional: pass them when the setting isn't a plain true/false stored under settingKey.
local function CardToggle(card, label, description, settingKey, getFn, setFn)
    local db = GetDB()
    local checked
    if getFn then
        checked = getFn() and true or false
    else
        checked = db[settingKey] and true or false
    end

    local row = CreateFrame("Button", nil, card)
    row:SetSize(ROW_W, 40)

    local shade = Fill(row, "white", "BACKGROUND", 0.05)
    shade:SetAllPoints()
    shade:Hide()

    local gem = Picture(row, "GemOff", 28, 28)
    gem:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -2)

    local text = Words(row, "", 14, "text")
    text:SetPoint("TOPLEFT", row, "TOPLEFT", 36, -8)
    text:SetWidth(ROW_W - 36 - 40)
    text:SetJustifyH("LEFT")
    text:SetWordWrap(true)
    text:SetText(label)

    local state = Words(row, "", 11, "off", Brand.BODY_FONT_PATH_SEMIBOLD)
    state:SetPoint("TOPRIGHT", row, "TOPRIGHT", -6, -9)

    local desc = Words(row, "", 13, "desc")
    desc:SetPoint("TOPLEFT", text, "BOTTOMLEFT", 0, -4)
    desc:SetWidth(ROW_W - 36 - 40)
    desc:SetJustifyH("LEFT")
    desc:SetWordWrap(true)
    desc:SetSpacing(2)
    desc:SetText(description)
    sizers[#sizers + 1] = { row, desc, 8 }

    local marked = Matches(label, description)
    if marked then
        local mark = CreateFrame("Frame", nil, row)
        mark:SetAllPoints()
        Border(mark, "blue", 1)
        shade:Show()
        firstFound = firstFound or row
    end

    local function Draw()
        gem:SetTexture(ART .. (checked and "GemOn" or "GemOff"))
        state:SetText(checked and "ON" or "OFF")
        SetColor(state, checked and "blue" or "off")
    end
    row:SetScript("OnEnter", function() shade:Show() end)
    row:SetScript("OnLeave", function() if not marked then shade:Hide() end end)
    row:SetScript("OnClick", function()
        checked = not checked
        if setFn then
            setFn(checked)
        else
            db[settingKey] = checked
        end
        Draw()
    end)
    Draw()

    Place(card, row, 6, -4)
    LineUp(card, row, -4)
end

-- A leather button under the last element.
local function CardLink(card, label, onClick)
    local b = LeatherButton(card, label, onClick)
    Place(card, b, 6, -2)
    LineUp(card, b, -2)
    if Matches(label) then firstFound = firstFound or b end
end

-- A labelled slider with a crystal for its handle.
local function CardSlider(card, label, min, max, step, value, formatFn, onChange)
    local lbl = Words(card, label .. ": " .. formatFn(value), 14, "text")
    Place(card, lbl, 12)

    local slider = CreateFrame("Slider", nil, card)
    slider:SetOrientation("HORIZONTAL")
    slider:SetSize(CARD_W - CARD_PAD * 2 - 8, 20)
    slider:EnableMouse(true)
    local rim = Fill(slider, "iron", "BACKGROUND")
    rim:SetPoint("LEFT")
    rim:SetPoint("RIGHT")
    rim:SetHeight(9)
    local groove = Fill(slider, "field", "BORDER")
    groove:SetPoint("LEFT", 1, 0)
    groove:SetPoint("RIGHT", -1, 0)
    groove:SetHeight(7)
    slider:SetThumbTexture(ART .. "GemOn")
    slider:GetThumbTexture():SetSize(28, 28)
    slider:SetMinMaxValues(min, max)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    slider:SetValue(value)
    Place(card, slider, 6, 4)
    LineUp(card, slider, 4)
    slider:SetScript("OnValueChanged", function(_, val)
        val = math.floor(val / step + 0.5) * step
        lbl:SetText(label .. ": " .. formatFn(val))
        onChange(val)
    end)
end

-- A button that needs a second click within three seconds, for things that can't be undone.
local function CardConfirmButton(card, label, confirmLabel, onConfirm)
    local armed = false
    local btn = LeatherButton(card, label, function() end, 220, "ButtonOn")
    btn:SetScript("OnClick", function(self)
        if not armed then
            armed = true
            self.label:SetText(confirmLabel)
            C_Timer.After(3, function()
                armed = false
                self.label:SetText(label)
            end)
            return
        end
        armed = false
        self.label:SetText(label)
        onConfirm()
    end)
    Place(card, btn, 10, -2)
    LineUp(card, btn, -2)
end

-- X and Y for something on screen. The boxes follow it when it is dragged or reset.
local function CardPosition(card, label, key)
    local Positions = addonTable.Positions
    local row = CreateFrame("Frame", nil, card)
    row:SetSize(ROW_W, 20)

    local name = Words(row, label, 13, "text")
    name:SetPoint("LEFT", row, "LEFT", 0, 0)

    -- plain words that click, blue under the mouse
    local function Small(text, width, at, onClick)
        local b = CreateFrame("Button", nil, row)
        b:SetSize(width, 20)
        b:SetPoint("LEFT", row, "LEFT", at, 0)
        local fs = Words(b, text, 13, "group", Brand.BODY_FONT_PATH_SEMIBOLD)
        fs:SetPoint("CENTER", 0, 0)
        b:SetScript("OnEnter", function() SetColor(fs, "blue") end)
        b:SetScript("OnLeave", function() SetColor(fs, "group") end)
        b:SetScript("OnClick", onClick)
    end

    local boxes = {}
    local function Show()
        local x, y = Positions.Get(key)
        local values = { x, y }
        for i, box in ipairs(boxes) do
            if not box:HasFocus() then box:SetText(tostring(math.floor(values[i] + 0.5))) end
        end
    end
    -- axis 1 is X, 2 is Y
    local function Move(axis, value)
        local at = { Positions.Get(key) }
        at[axis] = value
        Positions.Set(key, at[1], at[2])
        Show()
    end

    for axis, letter in ipairs({ "X", "Y" }) do
        local left = axis == 1 and 220 or 324
        local tag = Words(row, letter, 12, "desc")
        tag:SetPoint("LEFT", row, "LEFT", left, 0)

        local box = CreateFrame("EditBox", nil, row)
        box:SetSize(42, 18)
        box:SetPoint("LEFT", row, "LEFT", left + 30, 0)
        box:SetAutoFocus(false)
        box:SetFont(Brand.BODY_FONT_PATH, 12, "")
        box:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3], 1)
        box:SetJustifyH("CENTER")
        box:SetMaxLetters(6)
        Fill(box, "field"):SetAllPoints()
        Border(box, "iron", 1)
        local function Take(self)
            local typed = tonumber(self:GetText())
            self:ClearFocus()
            if typed then Move(axis, typed) end
        end
        box:SetScript("OnEnterPressed", Take)
        box:SetScript("OnEscapePressed", function(self) self:ClearFocus() Show() end)
        boxes[axis] = box

        -- one step at a time, ten with Shift held
        local function Step(by)
            return function()
                local at = { Positions.Get(key) }
                Move(axis, math.floor(at[axis] + 0.5) + by * (IsShiftKeyDown() and 10 or 1))
            end
        end
        Small("-", 14, left + 14, Step(-1))
        Small("+", 14, left + 74, Step(1))
    end

    -- left and right only; the height stays where it is
    Small("Center L/R", 76, 428, function() Move(1, 0) end)

    local waited = 0
    row:SetScript("OnShow", Show)
    row:SetScript("OnUpdate", function(_, elapsed)
        waited = waited + elapsed
        if waited < 0.2 then return end
        waited = 0
        Show()
    end)
    Show()

    Place(card, row, 8)
    if Matches(label, "position x y center") then firstFound = firstFound or row end
end

-- ── Home ─────────────────────────────────────────────────────────
-- The forest with the collar and the tagline, and the words under it (no card).
local function BuildHome(parent)
    local banner = Picture(parent, "Banner", PAGE_W, BANNER_H, "BACKGROUND")
    banner:SetPoint("TOPLEFT", parent, "TOPLEFT", 0, 0)

    local glow = Picture(parent, "TabGlow", 320, 320, "BORDER")
    glow:SetPoint("CENTER", banner, "TOP", 0, -138)
    glow:SetAlpha(0.45)
    local collar = Picture(parent, "Collar", 236, 236)
    collar:SetPoint("TOP", banner, "TOP", 0, -20)

    local tagline = Picture(parent, "Tagline", 490, 490 / 15.057, "OVERLAY")
    tagline:SetPoint("BOTTOM", banner, "BOTTOM", 0, 20)

    local body = Words(parent, "", 16, "text")
    body:SetPoint("TOPLEFT", parent, "TOPLEFT", 50, -(BANNER_H + 20))
    body:SetWidth(PAGE_W - 100)
    body:SetJustifyH("LEFT")
    body:SetWordWrap(true)
    body:SetSpacing(7)
    body:SetText("Xal's Beastmaster is a hunter's companion. It shows what your pet has learned and what it is still missing, and tells you who teaches each skill and where to find them.")
end

-- ── General ──────────────────────────────────────────────────────
local function BuildGeneral(parent)
    local db = GetDB()
    local card = NewCard(parent, "What's New")
    CardToggle(card, "Show What's New after an update",
        "The window that lists what changed appears once, the first time you log in after the addon updates.",
        nil,
        function() return db.whatsNew ~= false end,
        function(on) db.whatsNew = on and true or false end)
end

-- ── Window ───────────────────────────────────────────────────────
local function BuildWindowPage(parent)
    local db = GetDB()
    local box = NewCard(parent, "Window size")
    CardDesc(box, "How big the Beastmaster window is. It is never made bigger than your screen.", 10)
    CardSlider(box, "Size", 0.7, 1.5, 0.05, tonumber(db.windowScale) or 1.0,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end,
        function(v)
            db.windowScale = v
            addonTable.MainWindow:ApplyScale()
        end)
end

-- ── Pop-ups ──────────────────────────────────────────────────────
local function BuildPopups(parent)
    local db = GetDB()
    local alert = NewCard(parent, "Pet skill pop-up")
    CardToggle(alert, "Pop up when a pet skill is learned",
        "A small window appears when you or your pet learn a hunter pet skill, such as Bite, with the rank it learned. Click it to close it.",
        nil,
        function() return db.learnAlert ~= false end,
        function(on) db.learnAlert = on and true or false end)
    CardLink(alert, "Show a sample pop-up", function() addonTable.LearnAlert.Test() end)
    CardDesc(alert, "Every pop-up slides out to the right of the skill and rare icons and stacks downward. Drag the icons to move them all together; the position is on the Zone alerts page.", 10)

    local near = NewCard(parent, "Nearby skill pop-up")
    CardToggle(near, "Pop up when a beast with a skill I need is nearby",
        "A small window with the skill's icon appears when a beast that teaches a skill you can learn comes into range, even behind a hill. Once per beast every few minutes, and never in a fight. Needs enemy nameplates turned on in the game's options. It also tells you when your active pet has a skill you still need to learn. Click it to close it.",
        nil,
        function() return db.nearAlert ~= false end,
        function(on) db.nearAlert = on and true or false end)
    CardLink(near, "Show a sample pop-up", function() addonTable.NearAlert.Test() end)

    local levelup = NewCard(parent, "Level up pop-up")
    CardToggle(levelup, "Pop up when a new level lets me tame a new skill",
        "After you level up, a small window names the skill ranks you can now go and tame.",
        nil,
        function() return db.levelAlert ~= false end,
        function(on) db.levelAlert = on and true or false end)

    local train = NewCard(parent, "Beast Training marks")
    CardToggle(train, "Mark the skills my pet still needs in Beast Training",
        "A yellow ! sits beside each skill your pet can take and does not have yet.",
        nil,
        function() return db.trainMarks ~= false end,
        function(on) db.trainMarks = on and true or false; addonTable.TrainingMarks.Update() end)

    local book = NewCard(parent, "Book on the pet frame")
    CardToggle(book, "Show a small book on my pet's frame while it has a skill I have not learned",
        "A little book sits beside your pet's unit frame (EllesmereUI's, or the stock one) as long as your pet has a skill rank you still need to learn. It goes away once you learn it. Hover it to see which skills.",
        nil,
        function() return db.petBook ~= false end,
        function(on) db.petBook = on and true or false; addonTable.PetBook.Update() end)

    local skip = NewCard(parent, "Ignored skills")
    local ignored = addonTable.Pet.IgnoredList()
    CardDesc(skip, #ignored == 0
        and "None. Press \"Stop telling me about\" on a skill pop-up and that skill is left out of pop-ups, nameplate icons and the zone icon."
        or "Left out of pop-ups, nameplate icons and the zone icon. Click one to hear about it again.", 10)
    for _, skill in ipairs(ignored) do
        CardLink(skip, skill .. " - tell me again", function()
            addonTable.Pet.SetIgnored(skill, false)
            SettingsPanel:Reshow()
        end)
    end

    local rare = NewCard(parent, "Rare tame pop-up")
    CardToggle(rare, "Pop up when a rare tame is nearby",
        "Names the rare, its level and what it teaches. Press Not interested to stop hearing about that one.",
        nil,
        function() return db.rareAlert ~= false end,
        function(on) db.rareAlert = on and true or false end)
    CardLink(rare, "Show a sample pop-up", function() addonTable.RareAlert.Test() end)
    CardLink(rare, "Show every rare again", function() addonTable.RareAlert.ForgetIgnored() end)
end

-- ── Hunt ─────────────────────────────────────────────────────────
local function BuildHunt(parent)
    local hunt = NewCard(parent, "Hunt icon")
    CardDesc(hunt, "Press Hunt on a beast in the This Zone list and one icon appears for it, with a pin and a route to the closest area it lives in. Left click the icon to target the beast, put a raid marker on it and hear a ping. Right click it to end the hunt. Drag the icon anywhere.", 10)
    CardPosition(hunt, "Hunt icon position", "huntIconPos")
    CardLink(hunt, "Reset the icon's position", function() addonTable.Hunt.ResetPosition() end)
end

-- ── Zone alerts ──────────────────────────────────────────────────
local function BuildZoneAlerts(parent)
    local db = GetDB()
    local plates = NewCard(parent, "Nameplate marker")
    CardToggle(plates, "Mark beasts that teach a skill you have not learned",
        "The skill icons, with their ranks, appear above the nameplate of any beast that teaches a pet skill rank you have not learned in your training book, whatever pet you have out. Only skills you have the level to learn, on beasts you can tame, are marked. Turn on enemy nameplates in the game's options to see it.",
        nil,
        function() return db.nameplates ~= false end,
        function(on) db.nameplates = on and true or false; addonTable.NamePlates:Apply() end)

    local function IconCards(key, title, what)
        local box = NewCard(parent, title)
        CardToggle(box, "Show the " .. what .. " icon",
            "A round icon in the alert column. Its number and glow show while the zone you are in has something for it. Hover it to see what, right-click it to open the list.",
            nil,
            function() return addonTable.ZoneAlerts:IsShown(key) end,
            function(on) addonTable.ZoneAlerts:SetShown(key, on) end)
        CardSlider(box, "Size", 0.5, 2.0, 0.1, tonumber(db[key .. "IconScale"]) or 1.0,
            function(v) return math.floor(v * 100 + 0.5) .. "%" end,
            function(v)
                db[key .. "IconScale"] = v
                addonTable.ZoneAlerts:ApplyScale(key)
            end)
    end
    IconCards("skill", "Skill alert icon", "skill alert")
    IconCards("rare", "Rare tame alert icon", "rare tame alert")

    local column = NewCard(parent, "Alert column")
    CardDesc(column, "The skill and rare icons sit in one column, and every pop-up slides out to its right. Drag either icon to move the whole column and the pop-ups follow.", 10)
    CardPosition(column, "Position", "alertColPos")
    CardLink(column, "Reset the column's position", function() addonTable.ZoneAlerts:ResetPosition() end)
end

-- A switch for a setting that is on unless turned off (or, with off = true, off unless turned on).
local function Switch(card, label, description, key, off)
    local db = GetDB()
    CardToggle(card, label, description, nil,
        function()
            if off then return db[key] == true end
            return db[key] ~= false
        end,
        function(on) db[key] = on and true or false end)
end

-- ── Tracker ──────────────────────────────────────────────────────
local function BuildTracker(parent)
    local box = NewCard(parent, "On-screen tracker")
    Switch(box, "Pop up when something needs you",
        "A small box with your pet's loyalty, training points and your ammo. It appears when ammo is low or your pet is unhappy. Drag it anywhere.", "tracker")
    Switch(box, "Keep it on screen all the time", "Shows the box even when nothing is wrong.", "trackerAlways", true)
    CardPosition(box, "Tracker position", "trackerPos")
    CardLink(box, "Reset the tracker's position", function() addonTable.Tracker.ResetPosition() end)

    local xp = NewCard(parent, "Pet experience bar")
    Switch(xp, "Show your pet's experience",
        "A bar showing how far your pet is to its next level. It starts under your pet's unit frame; drag it anywhere. Your pet needs to be out to see your changes.", "petXP")
    local db = GetDB()
    local function Slider(label, key, min, max, step, value, format)
        CardSlider(xp, label, min, max, step, value, format, function(v)
            db[key] = v
            addonTable.Tracker.Update()
        end)
    end
    local function Plain(v) return tostring(math.floor(v + 0.5)) end
    Slider("Size", "petXPScale", 0.5, 2.0, 0.05, tonumber(db.petXPScale) or 1,
        function(v) return math.floor(v * 100 + 0.5) .. "%" end)
    Slider("Width", "petXPWidth", 60, 500, 2, addonTable.Tracker.BarWidth(), Plain)
    Slider("Height", "petXPHeight", 4, 40, 1, tonumber(db.petXPHeight) or 11, Plain)
    Slider("Text size", "petXPText", 6, 24, 1, tonumber(db.petXPText) or 9, Plain)
    Switch(xp, "The word XP", "Shows \"XP\" on the bar.", "petXPLabel")
    Switch(xp, "The numbers", "Experience so far and what the level needs.", "petXPNumbers")
    Switch(xp, "The percent", "How much of the level is done.", "petXPPercent")
    CardPosition(xp, "Experience bar position", "petXPPos")
    CardLink(xp, "Change the bar's color", function() addonTable.Tracker.PickBarColor() end)
    CardLink(xp, "Reset the bar: back under the pet frame, as it started", function()
        addonTable.Tracker.ResetBar()
        SettingsPanel:Reshow()
    end)
end

-- ── Warnings ─────────────────────────────────────────────────────
local function BuildWarnings(parent)
    local pet = NewCard(parent, "Pet warnings")
    CardDesc(pet, "Big red letters you can drag. Click them to put them away until the trouble is over.", 10)
    Switch(pet, "No pet out", "Not while you are mounted or resting.", "warnNoPet")
    Switch(pet, "Pet dead", "Your pet needs reviving.", "warnDead")
    Switch(pet, "Pet low on health", "Below about a third.", "warnHealth")
    Switch(pet, "Pet set to passive", "It will not defend you.", "warnPassive")
    Switch(pet, "Set Growl correctly", "Growl should be off in a dungeon or raid and on when you are by yourself. Warns you if it is not.", "warnGrowl")
    Switch(pet, "Pet hungry or unhappy", "Before it starts losing loyalty.", "warnHungry")
    CardLink(pet, "Show a sample warning", function() addonTable.Warnings.Test() end)
    CardPosition(pet, "Warning position", "warnPos")
    CardLink(pet, "Reset the warning's position", function() addonTable.Warnings.ResetPosition() end)

    local db = GetDB()
    local ammo = NewCard(parent, "Ammo warning")
    Switch(ammo, "Low on ammo", "Warns when you have fewer than the number below.", "warnAmmo")
    CardSlider(ammo, "Warn below", 50, 1000, 50, tonumber(db.ammoLow) or 200,
        function(v) return tostring(math.floor(v + 0.5)) end,
        function(v) db.ammoLow = v end)

    local threat = NewCard(parent, "Threat warning")
    Switch(threat, "Flash the screen edges",
        "A quick double flash when you are about to pull your target off your pet or tank.", "warnThreat", true)
    CardLink(threat, "Show the flash", function() addonTable.Warnings.Flash() end)
end

-- ── Shopping ─────────────────────────────────────────────────────
local function BuildShoppingSettings(parent)
    local card = NewCard(parent, "Shopping list alerts")
    CardDesc(card, "The list itself is on the Shopping tab of the main window.", 10)
    Switch(card, "A listed beast is seen",
        "A pop-up when a beast on your list, or one that teaches a listed skill, is near you.", "shopAlert")
    Switch(card, "Entering a zone",
        "A pop-up saying which of your listed skills can be found in the zone you just entered.", "shopZone")
end

-- ── Tooltips and map ─────────────────────────────────────────────
local function BuildTooltipSettings(parent)
    local tips = NewCard(parent, "Tooltips")
    Switch(tips, "Beast details", "Hovering a beast shows what it teaches, its attack speed and what it eats.", "beastTip")
    Switch(tips, "What was that pet?", "Hovering another hunter's pet says which beast it was.", "petTip")
    local map = NewCard(parent, "Hunt map")
    Switch(map, "Spawn spots while hunting",
        "While you are on a hunt, dots on the world map and minimap show where that beast spawns.", "huntDots")
end

-- ── Feeding and ammo ─────────────────────────────────────────────
local function BuildFeedSettings(parent)
    local db = GetDB()
    local Feed = addonTable.Feed

    local feed = NewCard(parent, "Feed button")
    Switch(feed, "Show it when your pet needs food",
        "A small icon for every food in your bags that your pet eats, best first. Click one to feed it. Right click one to never feed that food. Drag them anywhere.",
        "feedButton")
    CardPosition(feed, "Feed button position", "feedPos")
    CardLink(feed, "Reset the button's position", function() Feed.ResetPosition() end)

    local never = NewCard(parent, "Never feed these")
    CardDesc(never, "Drop a food from your bags onto this card to add it. Click a name to take it off.", 10)
    local rows = {}
    local function Refresh()
        local ids = {}
        for id in pairs(Feed.Never()) do ids[#ids + 1] = id end
        table.sort(ids)
        for i, row in ipairs(rows) do
            row.id = ids[i]
            row.text:SetText(ids[i] and Feed.ItemName(ids[i]) or (i == 1 and "Nothing on the list" or ""))
        end
    end
    local function Take()
        local kind, id = GetCursorInfo()
        if kind == "item" and id then
            Feed.Never()[id] = true
            ClearCursor()
            Refresh()
            return true
        end
    end
    for i = 1, 6 do
        local row = CreateFrame("Button", nil, never)
        row:SetSize(300, 18)
        row.text = Brand.FS(row, "", Brand.BODY_FONT_PATH, 13, nil,
            Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
        row.text:SetPoint("LEFT", row, "LEFT", 0, 0)
        row:SetScript("OnClick", function(self)
            if not Take() and self.id then
                Feed.Never()[self.id] = nil
                Refresh()
            end
        end)
        row:SetScript("OnReceiveDrag", Take)
        Place(never, row, 4)
        rows[i] = row
    end
    never:EnableMouse(true)
    never:SetScript("OnReceiveDrag", Take)
    never:SetScript("OnMouseUp", Take)
    never:SetScript("OnShow", Refresh)
    Refresh()

    local ammo = NewCard(parent, "Buy ammo")
    CardDesc(ammo, "At a vendor that sells the ammo you have equipped, buys it in stacks of 200 up to this amount. This spends your money. 0 is off.", 10)
    Switch(ammo, "Better ammo heads-up", "Tells you when a vendor sells stronger ammo you can use.", "betterAmmo")
    CardSlider(ammo, "Keep this much", 0, 3000, 200, tonumber(db.ammoRestock) or 0,
        function(v) v = math.floor(v + 0.5) return v == 0 and "Off" or tostring(v) end,
        function(v) db.ammoRestock = math.floor(v + 0.5) end)
end

-- ── Bars ─────────────────────────────────────────────────────────
local function BuildBarSettings(parent)
    local db = GetDB()
    local function Whole(v) return tostring(math.floor(v + 0.5)) end
    -- One card per bar, each with its own settings. A bar with off = true stays off until you turn it on.
    local function BarCard(title, key, label, description, off, hover)
        local card = NewCard(parent, title)
        Switch(card, label, description, key, off)
        CardSlider(card, "Button size", 20, 64, 2, tonumber(db[key .. "Size"]) or 34, Whole,
            function(v) db[key .. "Size"] = math.floor(v + 0.5) end)
        CardSlider(card, "Space between buttons", 0, 20, 1, tonumber(db[key .. "Gap"]) or 4, Whole,
            function(v) db[key .. "Gap"] = math.floor(v + 0.5) end)
        Switch(card, "Stack the buttons up and down", "Lines the buttons up in a column instead of a row.", key .. "Vertical", true)
        if hover then
            Switch(card, "Only show when the mouse is over it", "The bar is invisible until you move the mouse where it sits. Its X and Y are below.", key .. "Hover", true)
        end
        CardPosition(card, title .. " position", key .. "Pos")
    end
    BarCard("Missing buff pop-up", "missingBuffs", "Show the missing buff pop-up",
        "Appears out of a fight when you have no aspect on (your aspects to pick from) or Trueshot Aura is off. Click one to cast it. Right-click to hide it until your next fight.", false, false)
    BarCard("Aspect bar", "aspectBar", "Show the aspect bar",
        "A button for each aspect you know; the one you are in is lit. Drag a button to move the bar.", false, true)
    BarCard("Trap bar", "trapBar", "Show the trap bar", "A button for each trap you know. Drag a button to move the bar.", false, true)
    BarCard("Buff bar", "buffBar", "Show the buff bar",
        "A button for each of Trueshot Aura, Rapid Fire and Bestial Wrath that you know; the ones that are on are lit.", true, true)
    BarCard("Tracking bar", "trackBar", "Show the tracking bar",
        "A button for each kind of tracking you know, like Track Beasts and Track Humanoids; the one that is on is lit.", true, true)
    local reset = NewCard(parent, "Bar positions")
    CardLink(reset, "Reset the bars' positions", function() addonTable.Bars.ResetPositions() end)

    local warn = NewCard(parent, "Aspect warnings")
    Switch(warn, "No aspect", "A warning when you have no aspect on.", "warnAspect")
    Switch(warn, "Cheetah in a fight", "A warning if you are fighting in Cheetah or the Pack.", "warnCheetah")

    local hawk = NewCard(parent, "Summon Hawk")
    Switch(hawk, "Hawk timers", "A small timer for each of your summoned hawks.", "hawkTimers")
    CardPosition(hawk, "Hawk timers position", "hawkPos")
end

-- ── Combat ───────────────────────────────────────────────────────
local function BuildCombatSettings(parent)
    local card = NewCard(parent, "Swing timers and range")
    Switch(card, "Swing timers", "Bars for your Auto Shot and melee swings, on screen only while one is running. Drag to move.", "swingTimers")
    Switch(card, "Range marker", "With an enemy targeted: shoot, melee, dead zone or too far. Drag to move.", "rangeMarker")
    CardPosition(card, "Swing timers position", "swingPos")
    CardPosition(card, "Range marker position", "rangePos")
    CardLink(card, "Reset their positions", function() addonTable.Combat.ResetPositions() end)
    local tracking = NewCard(parent, "Tracking")
    Switch(tracking, "Match my target", "Target an enemy and your tracking switches to its type. Each switch uses a global cooldown.", "autoTrack")
    Switch(tracking, "Keep it after death", "Dying turns tracking off. This switches back on what you had.", "keepTrack")
end

-- ── Sounds ───────────────────────────────────────────────────────
local function BuildSounds(parent)
    local card = NewCard(parent, "Sounds")
    CardDesc(card, "Every alert is silent unless you turn its sound on here.", 10)
    Switch(card, "Pet and ammo warnings", "A sound when a new warning appears.", "soundWarn", true)
    Switch(card, "Threat warning", "A sound with the double flash.", "soundThreat", true)
    Switch(card, "Rare tame pop-up", "A sound when a rare tame is nearby.", "soundRare", true)
end

-- ── Minimap ──────────────────────────────────────────────────────
local function BuildMinimap(parent)
    local card = NewCard(parent, "Minimap button")
    CardToggle(card, "Show the minimap button",
        "Adds a button to the minimap that opens Xal's Beastmaster.",
        nil,
        function() return addonTable.MinimapButton:IsShown() end,
        function(shown) addonTable.MinimapButton:SetShown(shown) end)
end

-- ── Data ─────────────────────────────────────────────────────────
local SETTING_KEYS = { "whatsNew", "learnAlert", "nearAlert", "levelAlert", "petBook", "trainMarks", "huntIconPos", "alertColPos", "windowScale", "nameplates", "skillIconHide", "skillIconScale", "rareIconHide", "rareIconScale", "tracker", "trackerPos", "petXP", "warnNoPet", "warnDead", "warnHealth", "warnPassive", "warnGrowl", "warnHungry", "warnAmmo", "ammoLow", "warnThreat", "warnPos", "soundWarn", "soundThreat", "shopAlert", "shopZone", "trackerAlways", "beastTip", "petTip", "huntDots", "feedButton", "feedPos", "neverFeed", "ammoRestock", "betterAmmo", "aspectBar", "trapBar", "aspectBarPos", "trapBarPos", "warnAspect", "warnCheetah", "hawkTimers", "hawkPos", "swingTimers", "swingPos", "rangeMarker", "rangePos", "autoTrack", "keepTrack", "rareAlert", "rareIgnore", "soundRare", "petXPPos", "petXPWidth", "petXPHeight", "petXPScale", "petXPText", "petXPLabel", "petXPNumbers", "petXPPercent", "petXPColor", "ignoredSkills" }

for _, bar in ipairs({ "aspectBar", "trapBar", "buffBar", "trackBar", "missingBuffs" }) do
    for _, suffix in ipairs({ "", "Size", "Gap", "Vertical", "Hover", "Pos" }) do
        SETTING_KEYS[#SETTING_KEYS + 1] = bar .. suffix
    end
end

local function BuildData(parent)
    local db = GetDB()
    local reset = NewCard(parent, "Settings")
    CardDesc(reset, "Puts every setting on these pages back to how it came.", 10)
    CardConfirmButton(reset, "Reset settings", "Click again to reset", function()
        for _, key in ipairs(SETTING_KEYS) do db[key] = nil end
        SettingsPanel:Reshow()
    end)
end


-- One page per settings area, one card per setting. `words` is what the search box can find.
local SECTIONS = {
    ["Home"]           = { build = BuildHome, icon = "Icon_Home", words = "" },
    ["Tracker"]        = { build = BuildTracker, icon = "Icon_Tracker", words = "position x y center on-screen tracker loyalty training points ammo pet experience bar xp size width height text numbers percent color" },
    ["Food & ammo"]    = { build = BuildFeedSettings, icon = "Icon_Food_ammo", words = "position x y center feed button food never feed buy ammo vendor restock" },
    ["Bars"]           = { build = BuildBarSettings, icon = "Icon_Bars", words = "position x y center aspect bar trap bar buff bar tracking bar missing buff pop-up trueshot aura rapid fire bestial wrath track beasts humanoids size spacing vertical horizontal column row mouse over hide aspect warnings cheetah summon hawk timers" },
    ["Combat"]         = { build = BuildCombatSettings, icon = "Icon_Combat", words = "position x y center swing timers range marker tracking match my target" },
    ["Pop-ups"]        = { build = BuildPopups, icon = "Icon_Popups", words = "position x y center pet skill pop-up nearby skill ignored skills rare tame sample positions" },
    ["Warnings"]       = { build = BuildWarnings, icon = "Icon_Warnings", words = "position x y center pet warnings no pet dead health passive growl hungry unhappy ammo threat flash" },
    ["Zone alerts"]    = { build = BuildZoneAlerts, icon = "Icon_Zone_alerts", words = "position x y center nameplate marker skill alert icon rare tame alert icon size" },
    ["Sounds"]         = { build = BuildSounds, icon = "Icon_Sounds", words = "sounds silent warnings threat rare" },
    ["Shopping"]       = { build = BuildShoppingSettings, icon = "Icon_Shopping", words = "shopping list alerts listed beast seen entering a zone" },
    ["Hunt"]           = { build = BuildHunt, icon = "Icon_Hunt", words = "position x y center hunt icon pin route target raid marker ping" },
    ["Tooltips & map"] = { build = BuildTooltipSettings, icon = "Icon_Tooltips_map", words = "tooltips beast details what was that pet hunt map spawn spots dots" },
    ["General"]        = { build = BuildGeneral, icon = "Icon_General", words = "what's new after an update" },
    ["Window"]         = { build = BuildWindowPage, icon = "Icon_Window", words = "window size scale" },
    ["Minimap"]        = { build = BuildMinimap, icon = "Icon_Minimap", words = "minimap button" },
    ["Data"]           = { build = BuildData, icon = "Icon_Data", words = "reset settings" },
}

-- the strap down the left, in order
local GROUPS = {
    { nil, { "Home" } },
    { "PET", { "Tracker", "Food & ammo", "Bars", "Combat" } },
    { "ALERTS", { "Pop-ups", "Warnings", "Zone alerts", "Sounds", "Shopping" } },
    { "HUNTING", { "Hunt", "Tooltips & map" } },
    { "ADDON", { "General", "Window", "Minimap", "Data" } },
}

-- A page taller than the window scrolls. This finds the lowest element of the page and
-- gives the scrolling area that height, then goes to a searched-for line if there is one.
local function MeasureWindow()
    if not window or not content then return end
    local top = content:GetTop()
    if not top then return end
    local lowest
    for _, child in ipairs({ content:GetChildren() }) do
        if child:IsShown() and child:GetBottom() then
            lowest = math.min(lowest or child:GetBottom(), child:GetBottom())
        end
    end
    for _, region in ipairs({ content:GetRegions() }) do
        if region:IsShown() and region:GetAlpha() > 0 and region:GetBottom() then
            lowest = math.min(lowest or region:GetBottom(), region:GetBottom())
        end
    end
    if not lowest then return end
    local total = top - lowest + 20
    content:SetHeight(math.max(1, total))
    scrollFrame.range = math.max(0, total - BODY_H)

    local goTo = scrollFrame:GetVerticalScroll()
    if firstFound and firstFound:GetTop() then
        goTo = top - firstFound:GetTop() - 120
    end
    scrollFrame:SetVerticalScroll(math.max(0, math.min(scrollFrame.range, goTo)))
end

FitWindow = function()
    if not window or not content then return end
    for _, sizer in ipairs(sizers) do
        local top, bottom = sizer[1]:GetTop(), sizer[2]:GetBottom()
        if top and bottom then sizer[1]:SetHeight(top - bottom + sizer[3]) end
    end
    C_Timer.After(0, function()
        for _, card in ipairs(pageCards) do FitCard(card) end
        C_Timer.After(0, MeasureWindow)
    end)
end

local function ShowSection(name)
    local section = SECTIONS[name]
    if not section then return end
    activeSection = name
    for key, btn in pairs(sectionButtons) do btn:SetSelected(key == name) end

    -- a fresh page each time
    if content then content:Hide() end
    content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(PAGE_W, BODY_H)
    scrollFrame:SetScrollChild(content)
    scrollFrame:SetVerticalScroll(0)
    scrollFrame.range = 0
    wipe(pageCards)
    wipe(sizers)
    firstFound = nil

    if name ~= "Home" then
        local strip = Picture(content, "Strip", PAGE_W, STRIP_H, "BACKGROUND")
        strip:SetPoint("TOPLEFT", content, "TOPLEFT", 0, 0)
        local glow = Picture(content, "TabGlow", 96, 96, "BORDER")
        glow:SetPoint("CENTER", strip, "LEFT", 51, 0)
        local icon = Picture(content, section.icon, 66, 66)
        icon:SetPoint("CENTER", strip, "LEFT", 51, 0)
        local heading = Words(content, name, 27, "ivory", Brand.TITLE_FONT_PATH)
        heading:SetPoint("LEFT", strip, "LEFT", 94, 0)
        heading:SetShadowOffset(2, -2)
    end
    section.build(content)
    C_Timer.After(0, FitWindow)
end

-- Goes to the page that has the typed word: the open one if it does, else the first.
local function Search(text)
    found = (text or ""):lower():gsub("^%s+", ""):gsub("%s+$", "")
    if found == "" then
        ShowSection(activeSection)
        return
    end
    local function Has(name)
        return SECTIONS[name].words:find(found, 1, true) or name:lower():find(found, 1, true)
    end
    if Has(activeSection) then
        ShowSection(activeSection)
        return
    end
    for _, group in ipairs(GROUPS) do
        for _, name in ipairs(group[2]) do
            if Has(name) then
                ShowSection(name)
                return
            end
        end
    end
end

-- ── The window ───────────────────────────────────────────────────
local function BuildTopBar(f, over)
    local header = Picture(f, "Header", WIN_W - EDGE * 2, TOP_H, "BORDER")
    header:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -EDGE)

    local title = Picture(f, "Title", 376, 376 / 7.152)
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 116, -24)

    local collar = Picture(over, "Collar", 106, 106, "ARTWORK", 1)
    collar:SetPoint("TOPLEFT", over, "TOPLEFT", 8, -3)
    local cord = Picture(over, "Divider", WIN_W - EDGE * 2, (WIN_W - EDGE * 2) / 8.246, "ARTWORK", 0)
    cord:SetPoint("TOPLEFT", over, "TOPLEFT", EDGE, -(EDGE + TOP_H - 26))

    local box = CreateFrame("EditBox", nil, f)
    box:SetSize(192, 26)
    box:SetPoint("TOPRIGHT", f, "TOPRIGHT", -52, -36)
    box:SetAutoFocus(false)
    box:SetFont(Brand.BODY_FONT_PATH, 12, "")
    box:SetTextColor(COLOR.text[1], COLOR.text[2], COLOR.text[3], 1)
    box:SetTextInsets(10, 10, 0, 0)
    local field = Fill(box, "field")
    field:SetAllPoints()
    Border(box, "iron", 1)
    local hint = Words(box, "Search settings", 12, "off")
    hint:SetPoint("LEFT", box, "LEFT", 10, 0)
    box:SetScript("OnTextChanged", function(self, byUser)
        hint:SetShown(self:GetText() == "")
        if byUser then Search(self:GetText()) end
    end)
    box:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    f.search = box

    local close = CreateFrame("Button", nil, f)
    close:SetSize(30, 30)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -34)
    local x = Words(close, "\195\151", 28, "ivory")
    x:SetPoint("CENTER", 0, 0)
    close:SetScript("OnEnter", function() SetColor(x, "blue") end)
    close:SetScript("OnLeave", function() SetColor(x, "ivory") end)
    close:SetScript("OnClick", function() f:Hide() end)
end

local function BuildTab(f, name, y)
    local tab = CreateFrame("Button", nil, f)
    tab:SetSize(SIDE_W - 20, 30)
    tab:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE + 10, y)
    tab:SetFrameLevel(f:GetFrameLevel() + 20) -- the fang reaches over the page

    local back = Fill(tab, "black", "BACKGROUND", 0.45)
    back:SetAllPoints()

    local glow = Picture(tab, "TabGlow", 48, 48, "BORDER")
    glow:SetPoint("CENTER", tab, "LEFT", 19, 0)
    local icon = Picture(tab, SECTIONS[name].icon, 30, 30)
    icon:SetPoint("CENTER", tab, "LEFT", 19, 0)

    local label = Words(tab, name, 13, "tab")
    label:SetPoint("LEFT", tab, "LEFT", 41, 0)

    local fang = Picture(tab, "Fang", 32, 16, "OVERLAY")
    fang:SetPoint("LEFT", tab, "RIGHT", -11, 0)

    function tab:SetSelected(selected)
        self.selected = selected
        back:SetShown(selected)
        glow:SetShown(selected)
        fang:SetShown(selected)
        label:SetFont(selected and Brand.BODY_FONT_PATH_SEMIBOLD or Brand.BODY_FONT_PATH, 13, "")
        SetColor(label, selected and "white" or "tab")
    end
    tab:SetScript("OnEnter", function(self)
        if not self.selected then SetColor(label, "white") end
    end)
    tab:SetScript("OnLeave", function(self)
        if not self.selected then SetColor(label, "tab") end
    end)
    tab:SetScript("OnClick", function()
        found = ""
        window.search:SetText("")
        window.search:ClearFocus()
        ShowSection(name)
    end)
    tab:SetSelected(false)
    return tab
end

local function BuildWindow()
    if window then return window end

    local f = CreateFrame("Frame", WINDOW_NAME, UIParent)
    tinsert(UISpecialFrames, WINDOW_NAME)
    f:SetSize(WIN_W, WIN_H)
    f:SetFrameStrata("HIGH")
    addonTable.MapLayer.Add(f)
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        GetDB().optionsPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetClampedToScreen(true)

    local pos = GetDB().optionsPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", -140, 0)
    end

    -- the iron frame, with a rivet on each corner
    Border(f, "iron", EDGE)

    -- what sits on top of everything: the collar, the cord and the rivets
    local over = CreateFrame("Frame", nil, f)
    over:SetAllPoints()
    over:SetFrameLevel(f:GetFrameLevel() + 40)
    for _, spec in ipairs({ { "TOPLEFT", 2, -2 }, { "TOPRIGHT", -2, -2 }, { "BOTTOMLEFT", 2, 2 }, { "BOTTOMRIGHT", -2, 2 } }) do
        local rivet = Picture(over, "Rivet", 15, 15, "OVERLAY")
        rivet:SetPoint("CENTER", over, spec[1], spec[2], spec[3])
    end

    local side = Picture(f, "Side", SIDE_W, BODY_H, "BORDER")
    side:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE, -(EDGE + TOP_H))
    local page = Picture(f, "Page", PAGE_W, BODY_H, "BORDER")
    page:SetPoint("TOPLEFT", side, "TOPRIGHT", 0, 0)

    BuildTopBar(f, over)

    sectionButtons = {}
    local y = -(EDGE + TOP_H + 14)
    for _, group in ipairs(GROUPS) do
        if group[1] then
            local heading = Words(f, group[1], 11, "group", Brand.TITLE_FONT_PATH)
            heading:SetPoint("TOPLEFT", f, "TOPLEFT", EDGE + 20, y - 8)
            y = y - 23
        end
        for _, name in ipairs(group[2]) do
            sectionButtons[name] = BuildTab(f, name, y)
            y = y - 30
        end
    end

    local discord = Brand.MakeDiscordLogoLink(f, 86)
    discord:SetPoint("BOTTOM", f, "BOTTOMLEFT", EDGE + SIDE_W / 2, EDGE + 10)

    scrollFrame = CreateFrame("ScrollFrame", nil, f)
    scrollFrame:SetPoint("TOPLEFT", page, "TOPLEFT", 0, 0)
    scrollFrame:SetPoint("BOTTOMRIGHT", page, "BOTTOMRIGHT", 0, 0)
    scrollFrame.range = 0
    scrollFrame:EnableMouseWheel(true)
    scrollFrame:SetScript("OnMouseWheel", function(self, delta)
        self:SetVerticalScroll(math.max(0, math.min(self.range, self:GetVerticalScroll() - delta * 48)))
    end)

    f:SetScript("OnHide", function() found = "" end)
    f:Hide()
    window = f
    content = nil
    ShowSection(activeSection)
    f:SetScale(Brand.ScaleToFit(f, 1)) -- smaller only if this screen is too small for it
    return f
end

-- The AddOns-list entry. Points people at the standalone window rather than
-- duplicating controls in two places.
local function BuildCanvasPanel()
    if rootPanel then return rootPanel end

    local panel = CreateFrame("Frame")
    panel.name = PANEL_NAME

    local title = Brand.FS(panel, PANEL_NAME, Brand.TITLE_FONT_PATH, 22, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    title:SetPoint("TOPLEFT", panel, "TOPLEFT", 16, -16)

    local blurb = Brand.FS(panel, "A hunter's companion: what your pet has learned, what it is missing, and who teaches it.", Brand.BODY_FONT_PATH, 13, nil, Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
    blurb:SetPoint("TOPLEFT", title, "BOTTOMLEFT", 0, -10)
    blurb:SetPoint("RIGHT", panel, "RIGHT", -RIGHT_MARGIN, 0)
    blurb:SetJustifyH("LEFT")
    blurb:SetWordWrap(true)

    local open = addonTable.MenuArt.Button(panel, "Open Xal's Beastmaster options", 260, function()
        SettingsPanel:Open()
    end, true)
    open:SetPoint("TOPLEFT", blurb, "BOTTOMLEFT", 0, -20)

    -- Kept so a live skin change can re-color this page too.
    panel.title, panel.blurb, panel.open = title, blurb, open

    rootPanel = panel
    return panel
end

function SettingsPanel:Init()
    BuildCanvasPanel()

    if Settings and Settings.RegisterCanvasLayoutCategory then
        local category = Settings.RegisterCanvasLayoutCategory(rootPanel, rootPanel.name)
        category.ID = rootPanel.name
        Settings.RegisterAddOnCategory(category)
        SettingsPanel.category = category
    end
end

-- Redraws the open settings page (after a choice was picked).
function SettingsPanel:Reshow()
    if window and window:IsShown() then ShowSection(activeSection) end
end

-- The primary entry point: the standalone window.
function SettingsPanel:Open()
    local f = BuildWindow()
    if f:IsShown() then f:Hide() else f:Show() end
end
