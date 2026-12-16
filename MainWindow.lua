-- MainWindow.lua
-- Xal's Beastmaster - the main window, opened by the minimap button.
--   My Pet     - your pet and its free training points, then two views. Skills: what it has, and what it could
--                have but doesn't: whether you already know them (train them) or which beasts teach them, with a
--                route button where the place is known. Planner: the rank of each skill you want in the end.
--   Everywhere - every beast anywhere that teaches a skill you still need, grouped by place (plus/minus headings).
--   Special    - the special tames and what makes each one different; they carry a star wherever listed.
--   Rare Tames - our own list of rare and unique tames, each with its skills and a route.

local addonName, addonTable = ...
local MainWindow = addonTable.MainWindow
local Art = addonTable.MenuArt
-- the window has the leather look's own colors, whatever skin the other windows wear
local Brand = setmetatable({
    TEXT_COLOR = Art.COLOR.ivory, BODY_COLOR = Art.COLOR.text,
    DESC_COLOR = Art.COLOR.desc, HEADER_COLOR = Art.COLOR.iron,
}, { __index = addonTable.BrandStyle })
local Pet = addonTable.Pet
local Rares = addonTable.Rares
local PetData = addonTable.PetData
local ZoneAlerts = addonTable.ZoneAlerts

local TOP_H, TABS_H, FIND_H, PAGE_H = 84, 90, 46, 380
local PAGE_W = 620
local WIN_W = Art.EDGE * 2 + PAGE_W
local WIN_H = Art.EDGE * 2 + TOP_H + TABS_H + FIND_H + PAGE_H
local CONTENT_W = PAGE_W - 20
local MAX_TEACHERS = 5

local window, scroll, content
local tabButtons = {}
local activeTab = "My Pet"
local Show                   -- draws a page; defined with the window below
local folded = {}            -- heading key -> true when you opened it (false when you closed it), for this session
local prev, totalHeight
local INSET = 14             -- room at the left of words that sit on the page, outside a card
local afterHeading = false   -- the row right under a heading gets extra room below its divider

-- ── Rows ─────────────────────────────────────────────────────────
-- Every row is a frame of known height chained under the one above, so the page height is exact.
local function Clear()
    for _, child in ipairs({ content:GetChildren() }) do
        child:Hide()
        child:SetParent(nil)
    end
    prev, totalHeight = nil, 0
    afterHeading = false
end

local function Row(height, gap)
    if afterHeading then
        gap = (gap or 0) + 10
        afterHeading = false
    end
    local row = CreateFrame("Frame", nil, content)
    row:SetHeight(height)
    row:SetPoint("RIGHT", content, "RIGHT", 0, 0)
    if prev then
        row:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", 0, -gap)
        totalHeight = totalHeight + gap
    else
        -- room above the first row, so the shadow behind its words is not cut off by the top of the list
        row:SetPoint("TOPLEFT", content, "TOPLEFT", 0, -INSET)
        totalHeight = totalHeight + INSET
    end
    totalHeight = totalHeight + height
    prev = row
    return row
end

-- ── The leather look ────────────────────────────────────────────
-- Headings are bone lettering with a cord running to the edge, actions are leather buttons and each thing sits in
-- an iron-edged card. The pieces themselves are in MenuArt.lua.
local HEAD_GOLD = Art.COLOR.gold
local BLUE = Art.COLOR.blue
local WHITE = { 1, 1, 1 }
local DIM = { 0.66, 0.60, 0.53 }

local function LetterShadow(fs)
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
end

-- A leather button; pass BLUE as the color for the main one.
local function LinkButton(parent, label, width, onClick, color)
    return Art.Button(parent, label, width, onClick, color == BLUE)
end

-- Plain words that click, sized to themselves, for the small switches inside a card.
local function WordLink(parent, label, onClick, color)
    local c = color or HEAD_GOLD
    local b = CreateFrame("Button", nil, parent)
    b.label = Brand.FS(b, label, Brand.BODY_FONT_PATH_SEMIBOLD, 13, nil, c[1], c[2], c[3])
    b.label:SetPoint("LEFT", b, "LEFT", 0, 0)
    LetterShadow(b.label)
    b:SetSize(b.label:GetStringWidth() + 4, 16)
    b:SetScript("OnEnter", function() b.label:SetTextColor(BLUE[1], BLUE[2], BLUE[3]) end)
    b:SetScript("OnLeave", function() b.label:SetTextColor(c[1], c[2], c[3]) end)
    b:SetScript("OnClick", onClick)
    return b
end

local function Text(row, text, size, color, font, x)
    local fs = Brand.FS(row, text, font or Brand.BODY_FONT_PATH, size, nil, color[1], color[2], color[3])
    fs:SetPoint("LEFT", row, "LEFT", (x or 0) + INSET, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    LetterShadow(fs)
    return fs
end

-- the cord that runs from a heading to the edge of the page
local function Cord(row, after)
    local line = Art.Fill(row, "group", "ARTWORK", 0.55)
    line:SetHeight(2)
    line:SetPoint("LEFT", after, "RIGHT", 10, 0)
    line:SetPoint("RIGHT", row, "RIGHT", -10, 0)
end

local function Heading(text, gap)
    local row = Row(24, gap or 18)
    Cord(row, Text(row, text, 16, Brand.TEXT_COLOR, Brand.TITLE_FONT_PATH))
    return row
end

local function Line(text, indent, color, gap)
    local row = Row(20, gap or 4)
    Text(row, text, 13, color or Brand.BODY_COLOR, nil, indent or 0)
    return row
end

-- Words that wrap onto as many lines as they need; the row is as tall as the words.
local function Paragraph(text, color, gap)
    local c = color or Brand.BODY_COLOR
    local row = Row(20, gap or 2)
    local fs = Brand.FS(row, text, Brand.BODY_FONT_PATH, 13, nil, c[1], c[2], c[3])
    fs:SetPoint("TOPLEFT", row, "TOPLEFT", INSET, 0)
    fs:SetWidth(CONTENT_W - INSET * 2)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    LetterShadow(fs)
    local h = math.ceil(fs:GetStringHeight()) + 2
    row:SetHeight(h)
    totalHeight = totalHeight + (h - 20)
    return row
end

-- A heading that opens and closes the group under it, with a plus or minus on a leather square in front.
-- Returns true when the group is open (draw it) or false.
local function Fold(key, text, gap, openByDefault)
    local isOpen = folded[key]
    if isOpen == nil then isOpen = openByDefault ~= false end
    local row = Row(24, gap or 18)
    local sign = CreateFrame("Frame", nil, row)
    sign:SetSize(18, 18)
    sign:SetPoint("LEFT", row, "LEFT", INSET, 0)
    Art.Fill(sign, "hide"):SetAllPoints()
    Art.Border(sign, "iron", 2)
    local mark = Brand.FS(sign, isOpen and "-" or "+", Brand.BODY_FONT_PATH_SEMIBOLD, 15, nil, 0.93, 0.87, 0.76)
    mark:SetPoint("CENTER", sign, "CENTER", 0, 0)
    local fs = Brand.FS(row, text, Brand.TITLE_FONT_PATH, 16, nil, Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    fs:SetPoint("LEFT", sign, "RIGHT", 10, 0)
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    LetterShadow(fs)
    Cord(row, fs)
    local hit = CreateFrame("Button", nil, row)
    hit:SetAllPoints()
    hit:SetScript("OnEnter", function() fs:SetTextColor(BLUE[1], BLUE[2], BLUE[3]) end)
    hit:SetScript("OnLeave", function()
        fs:SetTextColor(Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    end)
    hit:SetScript("OnClick", function()
        folded[key] = not isOpen
        local keep = scroll:GetVerticalScroll()
        Show(activeTab)
        C_Timer.After(0, function()
            scroll:SetVerticalScroll(math.min(keep, scroll:GetVerticalScrollRange()))
        end)
    end)
    return isOpen
end

-- The star that marks a special tame, with a tooltip saying what is special about it.
local STAR_ICON = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_1"
local function Star(host, name, x, y)
    local special = addonTable.Rares.IS_SPECIAL[name]
    if not special then return end
    local star = CreateFrame("Frame", nil, host)
    star:SetSize(16, 16)
    star:SetPoint("LEFT", host, "TOPLEFT", x, y)
    star:EnableMouse(true)
    local tex = star:CreateTexture(nil, "ARTWORK")
    tex:SetAllPoints()
    tex:SetTexture(STAR_ICON)
    star:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Special tame", 1, 0.82, 0)
        GameTooltip:AddLine(special.note, 1, 1, 1, true)
        GameTooltip:Show()
    end)
    star:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return star
end

-- Red: a beast above your level, or one you carry no food for.
local TOO_HIGH = { 0.9, 0.45, 0.4 }
local NO_FOOD = "No food for it in your bags"

-- ── My Pet ───────────────────────────────────────────────────────
local PetBody
local petView = "Skills"     -- or "Planner", for this session

-- Draws the open page again without losing your place in it.
local function Redraw()
    local keep = scroll:GetVerticalScroll()
    Show(activeTab)
    C_Timer.After(0, function()
        scroll:SetVerticalScroll(math.min(keep, scroll:GetVerticalScrollRange()))
    end)
end

local function Card(height, gap)
    local row = Row(height, gap)
    local card = CreateFrame("Frame", nil, row)
    card:SetPoint("TOPLEFT", row, "TOPLEFT", 10, 0)
    card:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 0)
    Art.CardBack(card)
    return card, row
end

-- A line of leather buttons that switch between things; the chosen one is blue.
local function Words(labels, chosen, onPick)
    local row = Row(30, 14)
    local x = INSET
    for _, label in ipairs(labels) do
        local b = Art.Button(row, label, 96, function() onPick(label) end, label == chosen)
        b:SetPoint("LEFT", row, "LEFT", x, 0)
        x = x + b:GetWidth() + 10
    end
end

-- A numbered crystal for one rank; lit when it is picked.
local function Chip(card, rank, picked, onClick)
    local b = CreateFrame("Button", nil, card)
    b:SetSize(30, 30)
    local gem = Art.Picture(b, picked and "GemOn" or "GemOff", 38, 38)
    gem:SetPoint("CENTER", b, "CENTER", 0, 0)
    local c = picked and WHITE or DIM
    local fs = Brand.FS(b, tostring(rank), Brand.BODY_FONT_PATH_SEMIBOLD, 11, nil, c[1], c[2], c[3])
    fs:SetPoint("CENTER", b, "CENTER", 0, 0)
    LetterShadow(fs)
    b:SetScript("OnEnter", function() fs:SetTextColor(1, 1, 1) end)
    b:SetScript("OnLeave", function() fs:SetTextColor(c[1], c[2], c[3]) end)
    b:SetScript("OnClick", onClick)
    return b
end

local function PlannerBody(snap, total)
    local Planner = addonTable.Planner
    local name = snap.name
    Words(Planner.GOALS, Planner.Goal(name), function(goal)
        Planner.UseGoal(name, snap.family, goal)
        Redraw()
    end)

    local sum = "This plan costs " .. Planner.Cost(name, snap.family) .. " points."
    if total then sum = sum .. " Your pet has " .. total .. " in total." end
    Paragraph(sum, Brand.TEXT_COLOR, 14)
    Paragraph("Click a rank to plan it, and click it again to take it out. Solo, Dungeons and PvP fill the plan for you.",
        Brand.DESC_COLOR, 6)

    for _, ability in ipairs(Planner.Skills(snap.family)) do
        local picked = Planner.Rank(name, ability.name)
        local info
        for _, r in ipairs(ability.ranks) do
            if r.rank == picked then
                info = "Rank " .. r.rank .. "  -  " .. r.tp .. " points  -  pet level " .. r.level
            end
        end
        local card = Card(info and 82 or 66, 14)
        local title = Brand.FS(card, ability.name, Brand.TITLE_FONT_PATH, 15, nil,
            Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
        title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -8)
        if info then
            local fs = Brand.FS(card, info, Brand.BODY_FONT_PATH, 12, nil,
                Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
            fs:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -27)
        end
        for i, r in ipairs(ability.ranks) do
            local chip = Chip(card, r.rank, r.rank == picked, function()
                Planner.SetRank(name, ability.name, r.rank)
                Redraw()
            end)
            chip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14 + (i - 1) * 34, 5)
        end
    end
end

-- Nearest pet trainer, pet food and ammo: three buttons side by side.
local function NearestButtons()
    local row = Row(30, 14)
    local buttons = addonTable.Vendors.BUTTONS
    local width = (CONTENT_W - 20 - (#buttons - 1) * 10) / #buttons
    for i, info in ipairs(buttons) do
        local b = Art.Button(row, info.label, width, function() addonTable.Vendors.Go(info) end)
        b:SetPoint("LEFT", row, "LEFT", 10 + (i - 1) * (width + 10), 0)
    end
end

local function BuildPet()
    local MainPet = addonTable.MainPet
    local out = Pet.Snapshot()
    MainPet.Update(out)
    -- your main pet when you have picked one, whatever is out
    local main = MainPet.Get()
    local snap = main or out
    local isOut = out ~= nil and main ~= nil and MainPet.Is(out.name, out.family)
    if not snap or not snap.name or not snap.family then
        Line("No pet out. Call your pet and this page shows what it knows and what it is missing.", 0, Brand.DESC_COLOR, 0)
        NearestButtons()
        return
    end

    local card, row = Card(56, 0)
    local title = Brand.FS(card, snap.name .. "  -  " .. snap.family, Brand.TITLE_FONT_PATH, 18, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -9)
    local food = Pet.Food(snap.family)
    local away = (main and not isOut) and "  -  not out right now" or ""
    local meta = Brand.FS(card, "Level " .. (snap.level or "?") .. (food and ("  -  " .. food) or "") .. away,
        Brand.BODY_FONT_PATH, 13, nil, Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
    meta:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -32)
    meta:SetWidth(CONTENT_W - 20 - 14 - 160)
    meta:SetJustifyH("LEFT")
    meta:SetWordWrap(true)
    local mark = WordLink(card, main and "Your main pet - remove" or "Make this my main pet", function()
        if main then MainPet.Clear() else MainPet.Set(snap) end
        Redraw()
    end, main and HEAD_GOLD or DIM)
    local linkY = 32 + math.ceil(meta:GetStringHeight()) + 4
    mark:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -linkY)
    local h = linkY + 16 + 9
    row:SetHeight(h)
    totalHeight = totalHeight + (h - 56)

    local total, free
    if main then
        total, free = main.total, main.free
    else
        total, free = addonTable.Planner.Points()
    end
    if free then
        local number = Brand.FS(card, tostring(free), Brand.TITLE_FONT_PATH, 20, nil, HEAD_GOLD[1], HEAD_GOLD[2], HEAD_GOLD[3])
        number:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -8)
        local label = Brand.FS(card, "training points free", Brand.BODY_FONT_PATH, 12, nil,
            Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
        label:SetPoint("TOPRIGHT", card, "TOPRIGHT", -14, -33)
    end

    NearestButtons()

    Words({ "Skills", "Planner" }, petView, function(view)
        petView = view
        Show(activeTab)
    end)

    if petView == "Planner" then
        PlannerBody(snap, total)
    elseif snap.unread then
        Line("Call it out once and its skills are saved.", 0, Brand.DESC_COLOR, 12)
    else
        Line("Snapshot saved " .. date("%b %d, %H:%M", snap.time), 0, Brand.DESC_COLOR, 12)
        PetBody(snap)
    end
end

-- ── This Zone ────────────────────────────────────────────────────
-- Beasts in the zone you are standing in that teach a pet skill rank you can learn now.
local GOLD = { 0.91, 0.78, 0.47 }
local ICON, CARD_H = 36, 66

-- A skill as its real icon with the rank in the corner. Hovering shows the game's own tooltip for it.
local function SkillIcon(card, skill, rank)
    local ids = PetData.SPELLS[skill] and PetData.SPELLS[skill][rank]
    local b = CreateFrame("Frame", nil, card)
    b:SetSize(ICON, ICON)
    b:EnableMouse(true)
    b.rim = b:CreateTexture(nil, "BACKGROUND")
    b.rim:SetPoint("TOPLEFT", -2, 2)
    b.rim:SetPoint("BOTTOMRIGHT", 2, -2)
    b.rim:SetColorTexture(Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3], 1)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local tex = ids and C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(ids.pet)
    b.tex:SetTexture(tex or "Interface\\Icons\\Ability_Hunter_BeastCall")
    -- the rank sits to the left of the icon, not on it
    b.rank = Brand.FS(card, "Rank " .. rank, Brand.BODY_FONT_PATH, 12, nil,
        Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
    b.rank:SetPoint("RIGHT", b, "LEFT", -6, 0)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        if ids and GameTooltip.SetSpellByID then
            GameTooltip:SetSpellByID(ids.pet)
        else
            GameTooltip:SetText(skill .. " (rank " .. rank .. ")")
        end
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

-- ── Skill cards (My Pet) and pet cards (Stable) ──────────────────
-- Words inside a card, under what is already there; returns the font string and where the next line starts.
local function CardWords(card, text, y, color, size, right)
    local fs = Brand.FS(card, text, Brand.BODY_FONT_PATH, size or 12, nil, color[1], color[2], color[3])
    fs:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y)
    fs:SetWidth(CONTENT_W - 20 - 14 - (right or 14))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs, y - math.ceil(fs:GetStringHeight()) - 4
end

local function SizeCard(row, startHeight, height)
    row:SetHeight(height)
    totalHeight = totalHeight + (height - startHeight)
end

-- A card with a skill's name, a line about it and its icon on the right. Returns the card, its row and where the
-- next line starts (below the icon).
local function SkillCard(title, status, statusColor, skill, rank)
    local card, row = Card(56, 12)
    local head = Brand.FS(card, title, Brand.TITLE_FONT_PATH, 15, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    head:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -9)
    local _, y = CardWords(card, status, -29, statusColor, 12, 110)
    local icon = SkillIcon(card, skill, rank)
    icon:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
    return card, row, y
end

-- The trained and missing skills of your pet, a card each.
PetBody = function(snap)
    Heading("Trained skills")
    local names = {}
    for name in pairs(snap.abilities) do names[#names + 1] = name end
    table.sort(names)
    if #names == 0 then
        Line("None yet.", 0, Brand.DESC_COLOR, 6)
    end
    for _, name in ipairs(names) do
        SkillCard(name, "Rank " .. snap.abilities[name], Brand.BODY_COLOR, name, snap.abilities[name])
    end

    local missing = Pet.Missing(snap)
    Heading("Missing skills (" .. #missing .. ")")
    if #missing == 0 then
        Line("Nothing missing for its level.", 0, Brand.DESC_COLOR, 6)
        return
    end
    local playerLevel = UnitLevel("player") or 1
    for _, m in ipairs(missing) do
        local status, color
        if m.known then
            status, color = "You know it. Train it at a Beast Training window.", Brand.BODY_COLOR
        elseif m.trainer then
            status, color = "Learned from a pet trainer.", Brand.BODY_COLOR
        else
            status, color = "Learn it from a beast:", TOO_HIGH
        end
        local card, row, y = SkillCard(m.name .. "  Rank " .. m.rank, status, color, m.name, m.rank)

        if not m.known and not m.trainer then
            y = math.min(y, -52)    -- the beasts start under the icon, so they get the card's full width
            local shown = math.min(#m.teachers, MAX_TEACHERS)
            for i = 1, shown do
                local t = m.teachers[i]
                local low = tonumber((t[3]:match("^(%d+)"))) or 0
                local canTame = low <= playerLevel
                if canTame then
                    local hunting = addonTable.Hunt.Is(t[1])
                    local hunt = LinkButton(card, hunting and "Stop hunt" or "Hunt", 70, function()
                        if hunting then
                            addonTable.Hunt.Stop()
                        elseif not addonTable.Hunt.Start(t[1], { { m.name, m.rank } }) then
                            return
                        end
                        Redraw()
                    end, hunting and DIM or nil)
                    hunt:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, y)
                end
                local _
                _, y = CardWords(card, t[1] .. "  -  " .. t[2] .. " " .. t[3] .. ", " .. t[4], y,
                    canTame and Brand.BODY_COLOR or TOO_HIGH, 12, 90)
                local food = Pet.Food(t[2])
                if food then _, y = CardWords(card, food, y, Brand.DESC_COLOR, 11) end
                if Pet.NoFood(t[2]) then _, y = CardWords(card, NO_FOOD, y, TOO_HIGH, 11) end
                y = y - 4
            end
            if #m.teachers > shown then
                local _
                _, y = CardWords(card, "+" .. (#m.teachers - shown) .. " more beasts", y, Brand.DESC_COLOR)
            end
        end
        SizeCard(row, 56, math.max(56, 6 - y))
    end
end

-- Every other pet in the log, a card each: how it was when it was last out.
local function BuildStable()
    local pets = addonTable.StableLog.List()
    if #pets == 0 then
        Paragraph("No other pets logged yet. Every pet's skills are saved while it is out; a pet that is stabled shows here. Open the stable master's window to list the pets already in your stable.", Brand.DESC_COLOR, 0)
        return
    end
    local PER_ROW, STEP = 5, 108
    for _, entry in ipairs(pets) do
        local card, row = Card(66, 12)
        local head = Brand.FS(card, entry.name .. "  -  " .. (entry.family or "?"), Brand.TITLE_FONT_PATH, 16, nil,
            Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
        head:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -9)
        Star(card, entry.name, 14 + head:GetStringWidth() + 8, -17)

        local meta = "Level " .. (entry.level or "?")
        if entry.abilities then
            meta = meta .. "  -  skills saved " .. date("%b %d, %H:%M", entry.time)
        else
            meta = meta .. "  -  not logged yet"
        end
        if UnitExists("pet") and UnitName("pet") == entry.name then meta = meta .. "  -  out with you now" end
        local _, y = CardWords(card, meta, -31, Brand.BODY_COLOR, 12, 130)

        local names = {}
        if entry.abilities then
            local count = #Pet.Missing(entry)
            local text = count == 0 and "Nothing missing for its level"
                or ("Missing " .. count .. (count == 1 and " skill" or " skills"))
            _, y = CardWords(card, text, y, Brand.DESC_COLOR)
            for name in pairs(entry.abilities) do names[#names + 1] = name end
            table.sort(names)
        else
            _, y = CardWords(card, "Call it out once and its skills are saved.", y, Brand.DESC_COLOR)
        end

        if entry.family then
            local pick = LinkButton(card, "Make main pet", 110, function()
                addonTable.MainPet.Set(entry)
                Redraw()
            end)
            pick:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
        end

        y = y - 4
        for i, name in ipairs(names) do
            local col, line = (i - 1) % PER_ROW, math.floor((i - 1) / PER_ROW)
            local icon = SkillIcon(card, name, entry.abilities[name])
            icon:SetPoint("TOPLEFT", card, "TOPLEFT", 62 + col * STEP, y - line * (ICON + 10))
        end
        if #names > 0 then y = y - math.ceil(#names / PER_ROW) * (ICON + 10) end
        SizeCard(row, 66, math.max(66, 6 - y))
    end
end

-- One beast as a bordered card: name, level line, a note, the skills it teaches as icons on the right and,
-- for a beast you can tame now that has a spot, Route / Stop route.
local function BeastCard(opts)
    local row = Row(CARD_H, 14)
    local card = CreateFrame("Frame", nil, row)
    card:SetPoint("TOPLEFT", row, "TOPLEFT", 10, 0)
    card:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", -10, 0)
    Art.CardBack(card)
    addonTable.Tooltips.Hover(card, opts.name)

    local nameColor = opts.tooHigh and TOO_HIGH or ((opts.rare or opts.gold) and GOLD or Brand.TEXT_COLOR)
    local metaColor = opts.tooHigh and TOO_HIGH or Brand.BODY_COLOR
    local name = Brand.FS(card, opts.name, Brand.TITLE_FONT_PATH, 16, nil, nameColor[1], nameColor[2], nameColor[3])
    name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -9)
    local meta = Brand.FS(card, opts.meta, Brand.BODY_FONT_PATH, 13, nil, metaColor[1], metaColor[2], metaColor[3])
    meta:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -29)
    local texts = { { name, -9 }, { meta, -29 } }

    -- `edge` is how far from the card's right side the leftmost button or icon reaches. The words stop
    -- GAP short of it, so nothing runs into a button or an icon.
    local GAP = 16
    local edge = -12
    local right = -12
    if opts.rare and opts.rare.map and not opts.tooHigh and Rares.CanRoute() then
        local go = LinkButton(card, "Route", 84, function() Rares.Route(opts.rare) end, BLUE)
        go:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -10)
        local stop = LinkButton(card, "Stop route", 84, function() Rares.StopRoute() end)
        stop:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -44)
        right = -108
        edge = -96
    end
    -- Hunt: one floating icon for this beast (targets it, marks it, pings). Only for a beast you can tame
    -- that teaches something you need.
    if not opts.tooHigh and not opts.noHunt and #opts.skills > 0 then
        local hunting = addonTable.Hunt.Is(opts.name)
        local hunt = LinkButton(card, hunting and "Stop hunt" or "Hunt", 84, function()
            if hunting then
                addonTable.Hunt.Stop()
            elseif not addonTable.Hunt.Start(opts.name, opts.huntSkills or opts.skills) then
                return
            end
            Redraw()
        end, hunting and DIM or nil)
        hunt:SetPoint("RIGHT", card, "RIGHT", right + 0, 0)
        edge = right - 84
        right = right - 84 - 12
    end
    for i = #opts.skills, 1, -1 do
        local s = opts.skills[i]
        local icon = SkillIcon(card, s[1], s[2])
        icon:SetPoint("RIGHT", card, "RIGHT", right, 0)
        edge = right - ICON - 6 - 42
        right = right - (ICON + 6 + 42 + 10)   -- icon, gap, the "Rank N" text, gap to the next skill
    end
    -- a special tame gets a star after its name, kept clear of the buttons and icons on the right
    local isSpecial = addonTable.Rares.IS_SPECIAL[opts.name] ~= nil
    local nameRight = edge - GAP - (isSpecial and 24 or 0)     -- the star needs 24 px after the name
    local cardWidth = CONTENT_W - 20
    local starX = math.min(14 + name:GetStringWidth() + 8, cardWidth + nameRight + 8)
    Star(card, opts.name, starX, -17)
    for i, t in ipairs(texts) do
        t[1]:SetPoint("TOPRIGHT", card, "TOPRIGHT", i == 1 and nameRight or (edge - GAP), t[2])
        t[1]:SetWordWrap(false)
        t[1]:SetMaxLines(1)
    end

    -- Under the level line: what it eats, then the note. The food list (and a long note) wraps rather than
    -- being cut off, and the card grows to hold it.
    local y = -46
    local function Under(text, color, wrap)
        local fs = Brand.FS(card, text, Brand.BODY_FONT_PATH, 12, nil, color[1], color[2], color[3])
        fs:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y)
        fs:SetJustifyH("LEFT")
        if wrap then
            fs:SetWidth(cardWidth - 14 - (GAP - edge))
            fs:SetWordWrap(true)
        else
            fs:SetPoint("TOPRIGHT", card, "TOPRIGHT", edge - GAP, y)
            fs:SetWordWrap(false)
            fs:SetMaxLines(1)
        end
        y = y - math.ceil(fs:GetStringHeight()) - 4
    end
    local food = Pet.Food(opts.family)
    if food then Under(food, Brand.BODY_COLOR, true) end
    local speed = addonTable.Journal.Speed(opts.name)
    if speed then Under("Attack speed " .. speed, Brand.BODY_COLOR) end
    if Pet.NoFood(opts.family) then Under(NO_FOOD, TOO_HIGH, true) end
    if opts.note then Under(opts.note, Brand.DESC_COLOR, opts.wrapNote) end
    -- a skill only one kind of pet can use says so, so nobody hunts it for a pet that cannot have it
    local only, saidOnly = {}, {}
    for _, s in ipairs(opts.skills) do
        local who = Pet.OnlyFor(s[1])
        if who and not saidOnly[s[1]] then
            saidOnly[s[1]] = true
            only[#only + 1] = s[1] .. " can only be used by " .. who
        end
    end
    if #only > 0 then Under(table.concat(only, ". ") .. ".", Brand.DESC_COLOR, true) end
    -- ranks not worth a trip: you have that one, or a higher one
    local had = {}
    for _, s in ipairs(opts.skills) do
        local highest = Pet.Highest(s[1])
        if highest > s[2] then
            had[#had + 1] = s[1] .. " " .. s[2] .. " (you know rank " .. highest .. ")"
        elseif highest == s[2] then
            had[#had + 1] = s[1] .. " " .. s[2]
        end
    end
    if #had > 0 then Under("Already learned: " .. table.concat(had, ", "), HEAD_GOLD, true) end
    do
        local listed = addonTable.Shopping.HasBeast(opts.name)
        local add = WordLink(card, listed and "On your shopping list - remove" or "Add to shopping list",
            function()
                addonTable.Shopping.ToggleBeast(opts.name)
                Redraw()
            end, listed and HEAD_GOLD or DIM)
        add:SetPoint("TOPLEFT", card, "TOPLEFT", 14, y)
        y = y - 20
    end
    local h = 8 - y
    if h > CARD_H then
        row:SetHeight(h)
        totalHeight = totalHeight + (h - CARD_H)
    end
end

-- Every skill a rare teaches, learned or not.
local function RareSkills(r)
    local skills = {}
    for _, s in ipairs(r.skills) do
        if PetData.SPELLS[s[1]] then skills[#skills + 1] = s end
    end
    return skills
end

-- The zone you are standing in: its rare tames first (gold), then every beast that teaches a skill rank
-- you can learn (a rare that teaches one is listed in both places). A beast above your level is listed in red-orange with no route.
local function BuildZone()
    if not Fold("zone:" .. GetZoneText(), GetZoneText(), 0) then return end
    local skillBy = {}
    local beasts = {}
    for _, e in ipairs(ZoneAlerts.SkillEntries()) do
        skillBy[e.beast] = e
        beasts[#beasts + 1] = e
    end
    local rares = ZoneAlerts.RareEntries()
    if #rares == 0 and #beasts == 0 then
        Line("Nothing here teaches a skill you can learn right now, and no rare tames live here.", 0, Brand.DESC_COLOR, 8)
        return
    end
    local player = UnitLevel("player") or 1

    if #rares > 0 and Fold("zone-rare", "Rare tames", 14, false) then
        for _, r in ipairs(rares) do
            local e = skillBy[r.name]
            local tooHigh = (tonumber(tostring(r.level):match("^(%d+)")) or 0) > player
            local note
            if tooHigh then note = "Above your level, can't tame yet."
            elseif #r.skills == 0 then note = "Teaches no special skill." end
            if r.spots and r.spots >= 8 and not tooHigh then
                note = (note and (note .. " ") or "") .. "It wanders; the route goes to the middle of its range."
            end
            BeastCard({
                name = r.name, family = r.family, rare = r, tooHigh = tooHigh, note = note,
                meta = "Level " .. r.level .. " " .. r.family .. (r.spots and r.spots >= 8 and "  -  wanders" or ""),
                -- every skill is shown (the card says which are already learned); Hunt only for a new one
                skills = RareSkills(r), noHunt = not e, huntSkills = e and e.skills,
            })
        end
    end

    if #beasts > 0 and Fold("zone-skills", "Beasts that teach skills", 14) then
        for _, e in ipairs(beasts) do
            BeastCard({
                name = e.beast, family = e.family, tooHigh = e.tooHigh,
                meta = "Level " .. e.level .. " " .. e.family,
                note = e.tooHigh and "Above your level, can't tame yet." or "No spot saved for this one yet.",
                skills = e.skills,
            })
        end
    end
end

-- ── Rare Tames ───────────────────────────────────────────────────
-- A rare as a card: name, level and place, a note, the skills it teaches as icons and Route / Stop route.
local function RareCard(r)
    local note
    if #r.skills == 0 then note = "Teaches no special skill." end
    if r.spots and r.spots >= 8 then
        note = (note and (note .. " ") or "") .. "It wanders; the route goes to the middle of its range."
    end
    BeastCard({
        name = r.name, family = r.family, rare = r, noHunt = true, note = note, skills = RareSkills(r),
        meta = "Level " .. r.level .. " " .. r.family .. "  -  " .. r.zone,
    })
end

local function BuildRares()
    Paragraph("Rare and unique tames, each with where it is and the skills it teaches. A star marks a special tame.", Brand.DESC_COLOR, 0)
    if not Rares.CanRoute() then
        Paragraph("Travel routes need the Shortest Path Forever add-on.", Brand.DESC_COLOR, 2)
    end
    -- the ones in the zone you are standing in come first
    local here = ZoneAlerts.RareEntries()
    if #here > 0 and Fold("rare-here", "In " .. GetZoneText(), 18) then
        for _, r in ipairs(here) do RareCard(r) end
    end
    -- then everything, grouped by family, lowest level first
    local sorted = {}
    for _, r in ipairs(Rares.LIST) do sorted[#sorted + 1] = r end
    table.sort(sorted, function(a, b)
        if a.family ~= b.family then return a.family < b.family end
        local la, lb = tonumber(a.level:match("%d+")) or 0, tonumber(b.level:match("%d+")) or 0
        if la ~= lb then return la < lb end
        return a.name < b.name
    end)
    local family, familyOpen
    for _, r in ipairs(sorted) do
        if r.family ~= family then
            family = r.family
            familyOpen = Fold("family:" .. family, family, 22)
        end
        if familyOpen then RareCard(r) end
    end
end

-- ── Everywhere ───────────────────────────────────────────────────
-- Every beast in the world that teaches a skill rank you can learn, grouped by where it lives, each place a
-- heading you open with its plus sign.
local function LowLevel(level)
    return tonumber((tostring(level):match("^(%d+)"))) or 0
end

local function BuildEverywhere()
    local list, _, info = Pet.Unlearned(true)
    if not list then
        Line("No pet out. Call your pet and this page lists every beast anywhere that teaches it something new.", 0, Brand.DESC_COLOR, 0)
        return
    end
    local player = UnitLevel("player") or 1
    local groups, zones = {}, {}
    for beast, skills in pairs(list) do
        local i = info[beast]
        if i then
            local zone = i.zone or "Unknown"
            if not groups[zone] then
                groups[zone] = {}
                zones[#zones + 1] = zone
            end
            table.insert(groups[zone], { beast = beast, family = i.family, level = i.level, skills = skills,
                tooHigh = LowLevel(i.level) > player })
        end
    end
    if #zones == 0 then
        Line("Nothing left to learn: this pet knows every skill rank it can have right now.", 0, Brand.DESC_COLOR, 0)
        return
    end
    Line("Every beast that teaches a skill you still need, wherever it is. Click a place to open it.", 0, Brand.DESC_COLOR, 0)
    table.sort(zones)
    for _, zone in ipairs(zones) do
        local beasts = groups[zone]
        table.sort(beasts, function(a, b)
            if LowLevel(a.level) ~= LowLevel(b.level) then return LowLevel(a.level) < LowLevel(b.level) end
            return a.beast < b.beast
        end)
        if Fold("all:" .. zone, zone .. "  (" .. #beasts .. ")", 16, false) then
            for _, e in ipairs(beasts) do
                local rare = Rares.BY_NAME[e.beast]
                BeastCard({
                    name = e.beast, family = e.family, rare = rare, tooHigh = e.tooHigh,
                    meta = "Level " .. e.level .. " " .. e.family,
                    note = e.tooHigh and "Above your level, can't tame yet." or (not rare and "No spot saved for this one yet." or nil),
                    skills = e.skills,
                })
            end
        end
    end
end

-- ── Special ──────────────────────────────────────────────────────
-- The special tames: what makes each one different from an ordinary tame.
local function BuildSpecial()
    Paragraph("Tames with something no ordinary tame has. Each one has a star wherever it is listed.", Brand.DESC_COLOR, 0)
    if not Rares.CanRoute() then
        Paragraph("Travel routes need the Shortest Path Forever add-on.", Brand.DESC_COLOR, 2)
    end
    local sorted = {}
    for _, s in ipairs(Rares.SPECIAL) do sorted[#sorted + 1] = s end
    table.sort(sorted, function(a, b)
        if LowLevel(a.level) ~= LowLevel(b.level) then return LowLevel(a.level) < LowLevel(b.level) end
        return a.name < b.name
    end)
    for _, s in ipairs(sorted) do
        BeastCard({
            name = s.name, family = s.family, gold = true, rare = s.rare, noHunt = true, wrapNote = true, note = s.note,
            skills = s.rare and RareSkills(s.rare) or {},
            meta = "Level " .. s.level .. " " .. s.family .. "  -  " .. s.zone,
        })
    end
end

-- ── Shopping ─────────────────────────────────────────────────────
-- What is on your list, the route through it, and every skill rank a beast teaches, to put on the list.
local function BuildShopping()
    local Shopping = addonTable.Shopping
    local skills, beasts = Shopping.Entries()
    Heading("Your list", 0)
    if #skills == 0 and #beasts == 0 then
        Paragraph("Nothing on it yet. Click a rank below, or use Add to shopping list on any beast.", Brand.DESC_COLOR, 6)
    else
        local routing, target = Shopping.Routing()
        local words = Row(30, 8)
        local go = LinkButton(words, routing and "Stop route" or "Route the list", 120, function()
            if routing then Shopping.Stop() else Shopping.Next() end
            Redraw()
        end, BLUE)
        go:SetPoint("LEFT", words, "LEFT", INSET, 0)
        if routing and target then Line("Now going to " .. target, 0, Brand.BODY_COLOR, 6) end
    end

    local function Entry(title, detail, remove)
        local card, row = Card(48, 12)
        local head = Brand.FS(card, title, Brand.TITLE_FONT_PATH, 15, nil,
            Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
        head:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -8)
        local words = Brand.FS(card, detail, Brand.BODY_FONT_PATH, 12, nil,
            Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
        words:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -28)
        words:SetWidth(CONTENT_W - 20 - 14 - 100)
        words:SetJustifyH("LEFT")
        words:SetWordWrap(true)
        local out = LinkButton(card, "Remove", 70, function()
            remove()
            Redraw()
        end)
        out:SetPoint("RIGHT", card, "RIGHT", -12, 0)
        local h = math.max(48, 28 + math.ceil(words:GetStringHeight()) + 9)
        row:SetHeight(h)
        totalHeight = totalHeight + (h - 48)
    end

    local player = UnitLevel("player") or 1
    for _, e in ipairs(skills) do
        local teachers = Shopping.Teachers(e[1], e[2])
        local parts, lowest = {}, nil
        for _, t in ipairs(teachers) do
            local low = LowLevel(t[3])
            if low <= player and #parts < 4 then parts[#parts + 1] = t[1] .. " (" .. t[4] .. ")" end
            lowest = math.min(lowest or low, low)
        end
        local detail = #parts > 0 and table.concat(parts, ", ")
            or ("Needs level " .. (lowest or "?") .. " before you can tame a beast that teaches it.")
        Entry(e[1] .. " " .. e[2], detail, function() Shopping.Toggle(e[1], e[2]) end)
    end
    for _, name in ipairs(beasts) do
        Entry(name, "A beast you are looking for", function() Shopping.ToggleBeast(name) end)
    end

    Heading("Add a skill", 24)
    for _, ability in ipairs(PetData.ABILITIES) do
        local taught = {}
        for _, r in ipairs(ability.ranks) do
            if #r.teachers > 0 then taught[#taught + 1] = r.rank end
        end
        if #taught > 0 then
            local card = Card(66, 12)
            local title = Brand.FS(card, ability.name, Brand.TITLE_FONT_PATH, 15, nil,
                Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
            title:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -8)
            for i, rank in ipairs(taught) do
                local chip = Chip(card, rank, Shopping.Has(ability.name, rank), function()
                    Shopping.Toggle(ability.name, rank)
                    Redraw()
                end)
                chip:SetPoint("BOTTOMLEFT", card, "BOTTOMLEFT", 14 + (i - 1) * 34, 5)
            end
        end
    end
end

-- ── Search ───────────────────────────────────────────────────────
-- The box under the tabs looks through every beast we know: its name, family, place and the skills it
-- teaches ("bite 6"). Rare only and My level narrow it down, with or without words typed.
local MAX_RESULTS = 30
local query, rareOnly, myLevel = "", false, false
local beastIndex

local function BeastIndex()
    if beastIndex then return beastIndex end
    local byName = {}
    beastIndex = {}
    local function Beast(name, family, level, zone)
        local b = byName[name]
        if not b then
            b = { name = name, family = family, level = level, zone = zone or "Unknown", skills = {}, has = {} }
            byName[name] = b
            beastIndex[#beastIndex + 1] = b
        end
        return b
    end
    local function Teaches(b, skill, rank)
        if not b.has[skill .. rank] and PetData.SPELLS[skill] then
            b.has[skill .. rank] = true
            b.skills[#b.skills + 1] = { skill, rank }
        end
    end
    for _, ability in ipairs(PetData.ABILITIES) do
        for _, r in ipairs(ability.ranks) do
            for _, t in ipairs(r.teachers) do
                Teaches(Beast(t[1], t[2], t[3], t[4]), ability.name, r.rank)
            end
        end
    end
    for _, r in ipairs(Rares.LIST) do
        local b = Beast(r.name, r.family, r.level, r.zone)
        for _, s in ipairs(r.skills) do Teaches(b, s[1], s[2]) end
    end
    -- everything a word can match, one thing per line, so "bite 1" does not also match "bite 10"
    for _, b in ipairs(beastIndex) do
        local parts = { b.name, b.family, b.zone }
        for _, s in ipairs(b.skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
        b.text = strlower(table.concat(parts, "\n")) .. "\n"
    end
    table.sort(beastIndex, function(a, b)
        if LowLevel(a.level) ~= LowLevel(b.level) then return LowLevel(a.level) < LowLevel(b.level) end
        return a.name < b.name
    end)
    return beastIndex
end

-- The typed words; a number stays with the word before it and has to end there.
local function Terms(text)
    local terms = {}
    for word in strlower(text):gmatch("%S+") do
        if word:match("^%d+$") and terms[#terms] and not terms[#terms]:match("\n$") then
            terms[#terms] = terms[#terms] .. " " .. word .. "\n"
        else
            terms[#terms + 1] = word
        end
    end
    return terms
end

local function Searching()
    return query ~= "" or rareOnly or myLevel
end

local function BuildSearch()
    local terms = Terms(query)
    local player = UnitLevel("player") or 1
    local needed = Pet.Unlearned(true) or {}
    local found = {}
    for _, b in ipairs(BeastIndex()) do
        local ok = (not rareOnly or Rares.BY_NAME[b.name] ~= nil) and (not myLevel or LowLevel(b.level) <= player)
        for _, term in ipairs(terms) do
            if not ok then break end
            ok = b.text:find(term, 1, true) ~= nil
        end
        if ok then found[#found + 1] = b end
    end
    if #found == 0 then
        Line("No beast matches that.", 0, Brand.DESC_COLOR, 0)
        return
    end
    local count = #found == 1 and "1 beast" or (#found .. " beasts")
    if #found > MAX_RESULTS then count = count .. ", showing the first " .. MAX_RESULTS .. ". Type more to narrow it." end
    Line(count, 0, Brand.DESC_COLOR, 0)
    for i = 1, math.min(#found, MAX_RESULTS) do
        local b = found[i]
        local rare = Rares.BY_NAME[b.name]
        local tooHigh = LowLevel(b.level) > player
        BeastCard({
            name = b.name, family = b.family, rare = rare, tooHigh = tooHigh, skills = b.skills,
            huntSkills = needed[b.name], noHunt = not needed[b.name],
            meta = "Level " .. b.level .. " " .. b.family .. "  -  " .. b.zone,
            note = tooHigh and "Above your level, can't tame yet." or nil,
        })
    end
end

-- ── Bestiary ─────────────────────────────────────────────────────
-- Every beast we know, by family, with its model; what each family eats and can learn; and how far you are
-- with taming in each zone.
local bestiaryView, bestiarySort = "Beasts", "By level"
local viewer                -- the 3D model beside the window

local function ShowModel(b)
    if not viewer then
        viewer = CreateFrame("Frame", nil, window)
        viewer:SetSize(260, 320)
        viewer:SetPoint("TOPLEFT", window, "TOPRIGHT", 14, -50)
        viewer:SetClampedToScreen(true)
        viewer:EnableMouse(true)
        Art.CardBack(viewer)
        viewer.name = Brand.FS(viewer, "", Brand.TITLE_FONT_PATH, 15, nil,
            Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
        viewer.name:SetPoint("TOP", viewer, "TOP", 0, -10)
        viewer.name:SetWidth(200)
        viewer.name:SetWordWrap(true)
        local close = Art.CloseButton(viewer, function() viewer:Hide() end, 22)
        close:SetPoint("TOPRIGHT", viewer, "TOPRIGHT", -6, -5)
        viewer.model = CreateFrame("PlayerModel", nil, viewer)
        viewer.model:SetPoint("TOPLEFT", viewer, "TOPLEFT", 8, -44)
        viewer.model:SetPoint("BOTTOMRIGHT", viewer, "BOTTOMRIGHT", -8, 22)
        local hint = Brand.FS(viewer, "Drag to turn it", Brand.BODY_FONT_PATH, 11, nil,
            Brand.DESC_COLOR[1], Brand.DESC_COLOR[2], Brand.DESC_COLOR[3])
        hint:SetPoint("BOTTOM", viewer, "BOTTOM", 0, 7)
        viewer:SetScript("OnMouseDown", function(self)
            self.turnFrom = GetCursorPosition()
        end)
        viewer:SetScript("OnMouseUp", function(self) self.turnFrom = nil end)
        viewer:SetScript("OnUpdate", function(self)
            if not self.turnFrom then return end
            local x = GetCursorPosition()
            self.facing = (self.facing or 0) + (x - self.turnFrom) * 0.01
            self.turnFrom = x
            self.model:SetFacing(self.facing)
        end)
    end
    viewer.name:SetText(b.name)
    viewer.facing = 0
    viewer.model:ClearModel()
    viewer.model:SetFacing(0)
    viewer.model:SetCreature(addonTable.NpcData[b.name])
    viewer:Show()
end

local function BestiaryCard(b)
    local Shopping, Journal = addonTable.Shopping, addonTable.Journal
    local card, row = Card(52, 10)
    addonTable.Tooltips.Hover(card, b.name)
    local name = Brand.FS(card, b.name .. (Journal.Tamed(b.name) and "  (tamed)" or ""), Brand.TITLE_FONT_PATH, 14, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    name:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -8)
    local parts = {}
    for _, s in ipairs(b.skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    local speed = Journal.Speed(b.name)
    local text = "Level " .. b.level .. "  -  " .. b.zone .. (speed and ("  -  attack speed " .. speed) or "")
        .. (#parts > 0 and ("\nTeaches " .. table.concat(parts, ", ")) or "")
    local meta = Brand.FS(card, text, Brand.BODY_FONT_PATH, 12, nil,
        Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3])
    meta:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -27)
    meta:SetWidth(CONTENT_W - 20 - 14 - 120)
    meta:SetJustifyH("LEFT")
    meta:SetWordWrap(true)

    if addonTable.NpcData[b.name] then
        local look = LinkButton(card, "Show model", 100, function() ShowModel(b) end)
        look:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -8)
    end
    local listed = Shopping.HasBeast(b.name)
    local add = LinkButton(card, listed and "On your list" or "Add to list", 100, function()
        Shopping.ToggleBeast(b.name)
        Redraw()
    end, listed and BLUE or nil)
    add:SetPoint("TOPRIGHT", card, "TOPRIGHT", -12, -40)

    local h = math.max(76, 27 + math.ceil(meta:GetStringHeight()) + 9)
    row:SetHeight(h)
    totalHeight = totalHeight + (h - 52)
end

local function BestiaryBeasts()
    local families, order = {}, {}
    for _, b in ipairs(BeastIndex()) do
        if not families[b.family] then
            families[b.family] = {}
            order[#order + 1] = b.family
        end
        table.insert(families[b.family], b)
    end
    table.sort(order)
    Words({ "By level", "By name", "By attack speed" }, bestiarySort, function(sort)
        bestiarySort = sort
        Redraw()
    end)
    for _, family in ipairs(order) do
        local list = families[family]
        if Fold("best:" .. family, family .. "  (" .. #list .. ")", 14, false) then
            local sorted = {}
            for i, b in ipairs(list) do sorted[i] = b end    -- already by level
            if bestiarySort == "By name" then
                table.sort(sorted, function(a, b) return a.name < b.name end)
            elseif bestiarySort == "By attack speed" then
                -- fastest first; beasts we have no speed for go last
                table.sort(sorted, function(a, b)
                    local sa, sb = addonTable.Journal.Speed(a.name) or 99, addonTable.Journal.Speed(b.name) or 99
                    if sa ~= sb then return sa < sb end
                    return a.name < b.name
                end)
            end
            for _, b in ipairs(sorted) do BestiaryCard(b) end
        end
    end
end

local function BestiaryFamilies()
    local count, order = {}, {}
    for _, b in ipairs(BeastIndex()) do
        if not count[b.family] then order[#order + 1] = b.family end
        count[b.family] = (count[b.family] or 0) + 1
    end
    table.sort(order)
    for _, family in ipairs(order) do
        local learns = {}
        for _, ability in ipairs(PetData.ABILITIES) do
            if Pet.Fits(ability, family) then learns[#learns + 1] = ability.name end
        end
        local card, row = Card(60, 12)
        local head = Brand.FS(card, family, Brand.TITLE_FONT_PATH, 15, nil,
            Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
        head:SetPoint("TOPLEFT", card, "TOPLEFT", 14, -9)
        local y, _ = -29
        local food = Pet.Food(family)
        if food then _, y = CardWords(card, food, y, Brand.TEXT_COLOR) end
        _, y = CardWords(card, "Can learn: " .. table.concat(learns, ", "), y, Brand.BODY_COLOR)
        _, y = CardWords(card, count[family] .. " beasts listed", y, Brand.DESC_COLOR)
        SizeCard(row, 60, 6 - y)
    end
end

local function BestiaryProgress()
    local zones, order = {}, {}
    local all, mine = 0, 0
    for _, b in ipairs(BeastIndex()) do
        local z = zones[b.zone]
        if not z then
            z = { total = 0, tamed = 0 }
            zones[b.zone] = z
            order[#order + 1] = b.zone
        end
        z.total, all = z.total + 1, all + 1
        if addonTable.Journal.Tamed(b.name) then z.tamed, mine = z.tamed + 1, mine + 1 end
    end
    table.sort(order)
    Heading("Tamed " .. mine .. " of " .. all, 4)
    for _, zone in ipairs(order) do
        local z = zones[zone]
        local card = Card(30, 10)
        local color = z.tamed > 0 and Brand.TEXT_COLOR or Brand.DESC_COLOR
        local head = Brand.FS(card, zone, Brand.BODY_FONT_PATH_SEMIBOLD, 13, nil, color[1], color[2], color[3])
        head:SetPoint("LEFT", card, "LEFT", 14, 0)
        local tally = Brand.FS(card, z.tamed .. " of " .. z.total, Brand.BODY_FONT_PATH, 13, nil, color[1], color[2], color[3])
        tally:SetPoint("RIGHT", card, "RIGHT", -14, 0)
    end
end

local function BuildBestiary()
    Words({ "Beasts", "Families", "Progress" }, bestiaryView, function(view)
        bestiaryView = view
        Show(activeTab)
    end)
    if bestiaryView == "Families" then
        BestiaryFamilies()
    elseif bestiaryView == "Progress" then
        BestiaryProgress()
    else
        BestiaryBeasts()
    end
end

-- ── Window ───────────────────────────────────────────────────────
local TABS = {
    { name = "Stable", build = BuildStable },
    { name = "My Pet", build = BuildPet },
    { name = "This Zone", build = BuildZone },
    { name = "Everywhere", build = BuildEverywhere },
    { name = "Special", build = BuildSpecial },
    { name = "Rare Tames", build = BuildRares },
    { name = "Shopping", build = BuildShopping },
    { name = "Bestiary", build = BuildBestiary },
}

-- A tab on the leather strap; the open one is pressed in, with a lit crystal under it.
local function TabButton(parent, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    b.label = Brand.FS(b, label, Brand.BODY_FONT_PATH_SEMIBOLD, 13, nil, 1, 1, 1)
    b.label:SetPoint("CENTER", b, "CENTER", 0, 0)
    LetterShadow(b.label)
    b:SetSize(math.ceil(b.label:GetStringWidth()) + 12, 28)
    local back = Art.Fill(b, "black", "BACKGROUND", 0.5)
    back:SetAllPoints()
    local gem = Art.Picture(b, "GemOn", 18, 18, "OVERLAY")
    gem:SetPoint("CENTER", b, "BOTTOM", 0, 0)
    b:SetScript("OnClick", onClick)
    b:SetScript("OnEnter", function() if not b.selected then b.label:SetTextColor(1, 1, 1) end end)
    b:SetScript("OnLeave", function() b:SetSelected(b.selected) end)
    function b:SetSelected(selected)
        self.selected = selected
        back:SetShown(selected)
        gem:SetShown(selected)
        local c = selected and WHITE or Art.COLOR.tab
        self.label:SetTextColor(c[1], c[2], c[3])
    end
    b:SetSelected(false)
    return b
end

-- A crystal and a word: one of the two filters beside the search box.
local function FilterButton(parent, label, onClick)
    local b = CreateFrame("Button", nil, parent)
    local gem = Art.Picture(b, "GemOff", 24, 24)
    gem:SetPoint("LEFT", b, "LEFT", 0, 0)
    local fs = Art.Words(b, label, 13, "text")
    fs:SetPoint("LEFT", gem, "RIGHT", 4, 0)
    b:SetSize(math.ceil(fs:GetStringWidth()) + 28, 24)
    b:SetScript("OnClick", onClick)
    function b:SetSelected(selected)
        gem:SetTexture(Art.PATH .. (selected and "GemOn" or "GemOff"))
    end
    return b
end

function Show(name)
    activeTab = name
    local searching = Searching()
    for key, btn in pairs(tabButtons) do
        btn:SetSelected(not searching and key == name)
    end
    Clear()
    scroll:SetVerticalScroll(0)
    if viewer and (searching or name ~= "Bestiary") then viewer:Hide() end
    if searching then
        BuildSearch()
    else
        for _, tab in ipairs(TABS) do
            if tab.name == name then tab.build() end
        end
    end
    content:SetHeight(math.max(1, totalHeight + 8))
end

local function BuildWindow()
    if window then return window end

    local f = CreateFrame("Frame", "XalsBeastmasterWindow", UIParent)
    tinsert(UISpecialFrames, "XalsBeastmasterWindow")
    f:SetSize(WIN_W, WIN_H)
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        addonTable.Engine.GetDB().windowPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetClampedToScreen(true)

    local pos = addonTable.Engine.GetDB().windowPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 60, 90)
    end

    local over = Art.Frame(f)
    local E = Art.EDGE
    local function Strip(file, y, height)
        local t = Art.Picture(f, file, PAGE_W, height, "BORDER")
        t:SetPoint("TOPLEFT", f, "TOPLEFT", E, y)
        return t
    end
    Strip("Header", -E, TOP_H)
    Strip("Header", -(E + TOP_H), TABS_H)
    Strip("Page", -(E + TOP_H + TABS_H), FIND_H + PAGE_H)
    local findShade = Art.Fill(f, "black", "ARTWORK", 0.25)
    findShade:SetPoint("TOPLEFT", f, "TOPLEFT", E, -(E + TOP_H + TABS_H))
    findShade:SetSize(PAGE_W, FIND_H)

    local title = Art.Picture(f, "Title", 420, 420 / 7.152)
    title:SetPoint("TOPLEFT", f, "TOPLEFT", 108, -18)
    local collar = Art.Picture(over, "Collar", 94, 94, "ARTWORK", 1)
    collar:SetPoint("TOPLEFT", over, "TOPLEFT", 8, -3)
    local cord = Art.Picture(over, "Divider", PAGE_W, PAGE_W / 8.246, "ARTWORK", 0)
    cord:SetPoint("TOPLEFT", over, "TOPLEFT", E, -(E + TOP_H - 22))

    local close = Art.CloseButton(f, function() f:Hide() end, 30)
    close:SetPoint("TOPRIGHT", f, "TOPRIGHT", -12, -30)

    -- the search box, with its two filters beside it
    local search = CreateFrame("EditBox", nil, f)
    search:SetSize(300, 26)
    search:SetPoint("TOPLEFT", f, "TOPLEFT", Art.EDGE + 14, -(Art.EDGE + TOP_H + TABS_H + 10))
    search:SetFont(Brand.BODY_FONT_PATH, 12, "")
    search:SetTextColor(Art.COLOR.text[1], Art.COLOR.text[2], Art.COLOR.text[3], 1)
    search:SetTextInsets(10, 10, 0, 0)
    local field = Art.Fill(search, "field")
    field:SetAllPoints()
    Art.Border(search, "iron", 1)
    search:SetAutoFocus(false)
    search:SetMaxLetters(60)
    search:SetText(query)
    local hint = search:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    hint:SetPoint("LEFT", search, "LEFT", 10, 0)
    hint:SetText("Search: beast, family, zone or skill (bite 6)")
    hint:SetTextColor(0.6, 0.6, 0.6)
    hint:SetShown(query == "")
    local waiting = 0
    search:SetScript("OnTextChanged", function(self, userInput)
        local text = strtrim(self:GetText())
        hint:SetShown(self:GetText() == "")
        if not userInput then return end
        query = text
        -- draw once the typing pauses
        waiting = waiting + 1
        local mine = waiting
        C_Timer.After(0.3, function()
            if mine == waiting and f:IsShown() then Show(activeTab) end
        end)
    end)
    search:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    search:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)

    local filters = {}
    local function Filter(label, after, isOn, flip)
        local b = FilterButton(f, label, function()
            flip()
            Show(activeTab)
        end)
        b:SetPoint("LEFT", after, "RIGHT", after == search and 18 or 16, 0)
        filters[#filters + 1] = { b, isOn }
        b:SetSelected(isOn())
        b:HookScript("OnClick", function()
            for _, one in ipairs(filters) do one[1]:SetSelected(one[2]()) end
        end)
        return b
    end
    local rareButton = Filter("Rare only", search, function() return rareOnly end,
        function() rareOnly = not rareOnly end)
    Filter("My level or lower", rareButton, function() return myLevel end,
        function() myLevel = not myLevel end)

    f.ClearSearch = function()
        query, rareOnly, myLevel = "", false, false
        waiting = waiting + 1
        search:SetText("")
        search:ClearFocus()
        for _, one in ipairs(filters) do one[1]:SetSelected(false) end
    end

    local made, words = {}, 0
    for _, tab in ipairs(TABS) do
        local btn = TabButton(f, tab.name, function()
            f.ClearSearch()
            Show(tab.name)
        end)
        tabButtons[tab.name] = btn
        made[#made + 1] = btn
        words = words + btn:GetWidth()
    end
    -- spread across the strap, under the lowest feather of the cord
    local gap = math.floor((PAGE_W - 16 - words) / (#made - 1))
    local x = Art.EDGE + 8
    for _, btn in ipairs(made) do
        btn:SetPoint("TOPLEFT", f, "TOPLEFT", x, -(Art.EDGE + TOP_H + 54))
        x = x + btn:GetWidth() + gap
    end

    scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", Art.EDGE + 10, -(Art.EDGE + TOP_H + TABS_H + FIND_H))
    scroll:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -(Art.EDGE + 10), Art.EDGE + 2)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = self:GetVerticalScrollRange()
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * 48)))
    end)
    content = CreateFrame("Frame", nil, scroll)
    content:SetWidth(CONTENT_W)
    content:SetHeight(1)
    scroll:SetScrollChild(content)

    -- The pet page follows the pet: its spellbook and what you know change as you play.
    local pending = false
    f:RegisterEvent("UNIT_PET")
    f:RegisterEvent("SPELLS_CHANGED")
    f:RegisterEvent("BAG_UPDATE_DELAYED")
    f:SetScript("OnEvent", function(_, event)
        if event == "BAG_UPDATE_DELAYED" then
            -- redraw only when which food you carry changed, keeping your place in the list
            if Pet.BagsChanged() and f:IsShown() then
                local keep = scroll:GetVerticalScroll()
                Show(activeTab)
                C_Timer.After(0, function()
                    scroll:SetVerticalScroll(math.min(keep, scroll:GetVerticalScrollRange()))
                end)
            end
            return
        end
        if pending or not f:IsShown() or activeTab ~= "My Pet" then return end
        pending = true
        C_Timer.After(0.5, function()
            pending = false
            if f:IsShown() and activeTab == "My Pet" then Redraw() end
        end)
    end)

    f:SetScript("OnShow", function() Show(activeTab) end)
    f:Hide()
    window = f
    -- the map always goes over this window, never under it
    addonTable.MapLayer.Add(f)
    f:SetScale(Brand.ScaleToFit(f, tonumber(addonTable.Engine.GetDB().windowScale) or 1))
    return f
end

-- The Window size slider in the settings.
function MainWindow:ApplyScale()
    if window then
        window:SetScale(Brand.ScaleToFit(window, tonumber(addonTable.Engine.GetDB().windowScale) or 1))
    end
end

function MainWindow:Toggle()
    local f = BuildWindow()
    if f:IsShown() then f:Hide() else f:Show() end
end

function MainWindow:Show()
    BuildWindow():Show()
end

-- Redraws the open page (the stable list changed).
function MainWindow:Refresh()
    if window and window:IsShown() and activeTab == "Stable" then Show("Stable") end
end

-- Draws the open page again when it is the one named (a list changed on its own).
function MainWindow:RefreshTab(name)
    if window and window:IsShown() and activeTab == name and not Searching() then Redraw() end
end

-- Opens the window on one page (the zone alert icons use this).
function MainWindow:ShowTab(name)
    local f = BuildWindow()
    f.ClearSearch()
    activeTab = name
    if f:IsShown() then Show(name) else f:Show() end
end

-- A skin change drops the window so it is rebuilt in the new colors; returns whether it was open.
function MainWindow:ResetSkin()
    local wasOpen = window and window:IsShown()
    if window then window:Hide() end
    window = nil
    viewer = nil
    wipe(tabButtons)
    return wasOpen
end
