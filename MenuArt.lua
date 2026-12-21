-- MenuArt.lua
-- Xal's Beastmaster - the pieces of the leather-and-iron look, shared by the windows: the art in
-- Textures\Menu, its fixed colors, and the card, button, crystal and frame made from them.

local addonName, addonTable = ...
local Brand = addonTable.BrandStyle

local Art = {}
addonTable.MenuArt = Art

Art.PATH = "Interface\\AddOns\\" .. addonName .. "\\Textures\\Menu\\"
Art.EDGE = 4                        -- the iron frame

Art.COLOR = {
    text = { 0.914, 0.886, 0.831 }, desc = { 0.659, 0.604, 0.533 }, ivory = { 0.925, 0.875, 0.761 },
    blue = { 0.298, 0.761, 1.000 }, off = { 0.467, 0.420, 0.376 }, tab = { 0.804, 0.741, 0.651 },
    group = { 0.839, 0.698, 0.478 }, card = { 0.125, 0.090, 0.074 }, iron = { 0.490, 0.463, 0.537 },
    field = { 0.071, 0.047, 0.035 }, black = { 0, 0, 0 }, white = { 1, 1, 1 },
    gold = { 0.910, 0.780, 0.470 }, hide = { 0.290, 0.160, 0.100 },
}
local COLOR = Art.COLOR

function Art.Fill(parent, color, layer, alpha, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    local c = COLOR[color]
    t:SetColorTexture(c[1], c[2], c[3], alpha or 1)
    return t
end

function Art.Picture(parent, file, w, h, layer, sub)
    local t = parent:CreateTexture(nil, layer or "ARTWORK", nil, sub or 0)
    t:SetTexture(Art.PATH .. file)
    t:SetSize(w, h)
    return t
end

function Art.Words(parent, text, size, color, font)
    local c = COLOR[color]
    local fs = Brand.FS(parent, text, font or Brand.BODY_FONT_PATH, size, "", c[1], c[2], c[3])
    fs:SetShadowColor(0, 0, 0, 0.85)
    fs:SetShadowOffset(1, -1)
    return fs
end

function Art.SetColor(fs, color)
    local c = COLOR[color]
    fs:SetTextColor(c[1], c[2], c[3], 1)
end

-- a line round a frame, `size` thick
function Art.Border(frame, color, size, layer)
    for _, spec in ipairs({
        { "TOPLEFT", "TOPRIGHT", false }, { "BOTTOMLEFT", "BOTTOMRIGHT", false },
        { "TOPLEFT", "BOTTOMLEFT", true }, { "TOPRIGHT", "BOTTOMRIGHT", true },
    }) do
        local t = Art.Fill(frame, color, layer or "BORDER")
        t:SetPoint(spec[1])
        t:SetPoint(spec[2])
        if spec[3] then t:SetWidth(size) else t:SetHeight(size) end
    end
end

-- an iron-edged card
function Art.CardBack(frame)
    local back = Art.Fill(frame, "card", "BACKGROUND", 0.97)
    back:SetAllPoints()
    Art.Border(frame, "iron", 2)
end

-- a picture whose two ends keep their shape while the middle stretches (each end is an eighth of it)
function Art.Sliced(parent, file, height, endW, layer)
    local pieces = {}
    for i, coords in ipairs({ { 0, 0.125 }, { 0.125, 0.875 }, { 0.875, 1 } }) do
        local t = parent:CreateTexture(nil, layer or "BACKGROUND")
        t:SetTexture(Art.PATH .. file)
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
end

-- a leather button, at least `width` wide and never narrower than its words; blue when `on`
function Art.Button(parent, label, width, onClick, on)
    local b = CreateFrame("Button", nil, parent)
    local fs = Art.Words(b, label, 12, "ivory", Brand.BODY_FONT_PATH_SEMIBOLD)
    fs:SetPoint("CENTER", 0, 1)
    b:SetSize(math.max(width or 0, math.ceil(fs:GetStringWidth()) + 30), 28)
    Art.Sliced(b, on and "ButtonOn" or "Button", 28, 14)
    local shine = Art.Fill(b, "white", "ARTWORK", 0.07)
    shine:SetPoint("TOPLEFT", 6, -4)
    shine:SetPoint("BOTTOMRIGHT", -6, 5)
    shine:Hide()
    b:SetScript("OnEnter", function() shine:Show() end)
    b:SetScript("OnLeave", function() shine:Hide() end)
    b:SetScript("OnClick", onClick)
    b.label = fs
    return b
end

-- the plain x that closes a window
function Art.CloseButton(parent, onClick, size)
    local close = CreateFrame("Button", nil, parent)
    close:SetSize(size, size)
    local x = Art.Words(close, "\195\151", size - 2, "ivory")
    x:SetPoint("CENTER", 0, 0)
    close:SetScript("OnEnter", function() Art.SetColor(x, "blue") end)
    close:SetScript("OnLeave", function() Art.SetColor(x, "ivory") end)
    close:SetScript("OnClick", onClick)
    return close
end

-- an iron edge outside a bar or an icon, with a dark gap inside it
function Art.Edge(frame)
    local iron = Art.Fill(frame, "iron", "BACKGROUND", 1, -6)
    iron:SetPoint("TOPLEFT", -2, 2)
    iron:SetPoint("BOTTOMRIGHT", 2, -2)
    local gap = Art.Fill(frame, "field", "BACKGROUND", 1, -5)
    gap:SetPoint("TOPLEFT", -1, 1)
    gap:SetPoint("BOTTOMRIGHT", 1, -1)
end

-- words that click, blue under the mouse; set the words with link.label:SetText and size the link to them
function Art.TextLink(parent, label, onClick, size)
    local link = CreateFrame("Button", nil, parent)
    link:SetSize(10, (size or 12) + 8)
    link.label = Art.Words(link, label, size or 12, "group", Brand.BODY_FONT_PATH_SEMIBOLD)
    link.label:SetPoint("LEFT", link, "LEFT", 4, 0)
    link:SetScript("OnEnter", function() Art.SetColor(link.label, "blue") end)
    link:SetScript("OnLeave", function() Art.SetColor(link.label, "group") end)
    link:SetScript("OnClick", onClick)
    return link
end

-- a whole small window: leather inside the iron frame, a darker strip of it along the top
function Art.Panel(f, stripHeight)
    local page = f:CreateTexture(nil, "BACKGROUND", nil, -4)
    page:SetTexture(Art.PATH .. "Page")
    page:SetAllPoints()
    if stripHeight then
        local strip = f:CreateTexture(nil, "BACKGROUND", nil, -3)
        strip:SetTexture(Art.PATH .. "Header")
        strip:SetPoint("TOPLEFT")
        strip:SetPoint("TOPRIGHT")
        strip:SetHeight(stripHeight)
    end
    return Art.Frame(f)
end

-- a rounded leather back with a thin iron edge: one picture cut into nine pieces, the four corners kept as they
-- are and the rest stretched, so the corners stay round at any size (the frame must be at least 32 px each way)
function Art.Rounded(frame)
    local CORNER = 16
    local cuts = { { 0, 0.25 }, { 0.25, 0.75 }, { 0.75, 1 } }
    local p = {}
    for row = 1, 3 do
        for col = 1, 3 do
            local t = frame:CreateTexture(nil, "BACKGROUND", nil, -4)
            t:SetTexture("Interface\\AddOns\\XalsBeastmaster\\Textures\\AlertBar")
            t:SetTexCoord(cuts[col][1], cuts[col][2], cuts[row][1], cuts[row][2])
            p[row * 3 + col - 3] = t
        end
    end
    p[1]:SetSize(CORNER, CORNER); p[1]:SetPoint("TOPLEFT")
    p[3]:SetSize(CORNER, CORNER); p[3]:SetPoint("TOPRIGHT")
    p[7]:SetSize(CORNER, CORNER); p[7]:SetPoint("BOTTOMLEFT")
    p[9]:SetSize(CORNER, CORNER); p[9]:SetPoint("BOTTOMRIGHT")
    p[2]:SetPoint("TOPLEFT", p[1], "TOPRIGHT"); p[2]:SetPoint("BOTTOMRIGHT", p[3], "BOTTOMLEFT")
    p[4]:SetPoint("TOPLEFT", p[1], "BOTTOMLEFT"); p[4]:SetPoint("BOTTOMRIGHT", p[7], "TOPRIGHT")
    p[6]:SetPoint("TOPLEFT", p[3], "BOTTOMLEFT"); p[6]:SetPoint("BOTTOMRIGHT", p[9], "TOPRIGHT")
    p[8]:SetPoint("TOPLEFT", p[7], "TOPRIGHT"); p[8]:SetPoint("BOTTOMRIGHT", p[9], "BOTTOMLEFT")
    p[5]:SetPoint("TOPLEFT", p[1], "BOTTOMRIGHT"); p[5]:SetPoint("BOTTOMRIGHT", p[9], "TOPLEFT")
end

-- the iron frame with a rivet on each corner; returns the layer that sits over everything else
function Art.Frame(f)
    Art.Border(f, "iron", Art.EDGE)
    local over = CreateFrame("Frame", nil, f)
    over:SetAllPoints()
    over:SetFrameLevel(f:GetFrameLevel() + 40)
    for _, spec in ipairs({ { "TOPLEFT", 2, -2 }, { "TOPRIGHT", -2, -2 }, { "BOTTOMLEFT", 2, 2 }, { "BOTTOMRIGHT", -2, 2 } }) do
        local rivet = Art.Picture(over, "Rivet", 15, 15, "OVERLAY")
        rivet:SetPoint("CENTER", over, spec[1], spec[2], spec[3])
    end
    return over
end

-- ── The Discord link box ─────────────────────────────────────────
-- Takes the place of the shared copy box, in the leather look.
local copyFrame

local function BuildCopyBox()
    local f = CreateFrame("Frame", "XalsBeastmasterCopyBox", UIParent)
    f:SetSize(360, 138)
    f:SetPoint("CENTER", UIParent, "CENTER", 0, 220)
    f:SetFrameStrata("FULLSCREEN_DIALOG")
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    tinsert(UISpecialFrames, "XalsBeastmasterCopyBox")
    Art.Panel(f, 32)

    f.caption = Art.Words(f, "", 15, "ivory", Brand.TITLE_FONT_PATH)
    f.caption:SetPoint("TOP", f, "TOP", 0, -11)

    local box = CreateFrame("EditBox", nil, f)
    box:SetPoint("TOPLEFT", f, "TOPLEFT", 22, -42)
    box:SetPoint("TOPRIGHT", f, "TOPRIGHT", -22, -42)
    box:SetHeight(24)
    box:SetFont(Brand.BODY_FONT_PATH, 12, "")
    box:SetTextInsets(8, 8, 0, 0)
    box:SetAutoFocus(true)
    Art.Edge(box)
    Art.Fill(box, "field"):SetAllPoints()
    -- Reselect rather than allow edits: this is for copying, not typing.
    box:SetScript("OnTextChanged", function(self)
        if self.locked then return end
        self.locked = true
        self:SetText(f.url or "")
        self:HighlightText()
        self.locked = false
    end)
    box:SetScript("OnEscapePressed", function() f:Hide() end)
    -- Ctrl+C is seen on the way up, after the copy has happened.
    box:SetScript("OnKeyUp", function(_, key)
        if key == "C" and IsControlKeyDown() then f:Hide() end
    end)
    f.box = box

    local hint = Art.Words(f, "Ctrl+C to copy - this closes when you do", 11, "desc")
    hint:SetPoint("TOP", box, "BOTTOM", 0, -8)

    local close = Art.Button(f, "Close", 110, function() f:Hide() end)
    close:SetPoint("BOTTOM", f, "BOTTOM", 0, 12)
    return f
end

function Brand.ShowCopyBox(caption, url)
    if not url or url == "" then return end
    copyFrame = copyFrame or BuildCopyBox()
    copyFrame.url = url
    copyFrame.caption:SetText(caption or "Copy this link")
    copyFrame.box.locked = true
    copyFrame.box:SetText(url)
    copyFrame.box.locked = false
    copyFrame:Show()
    copyFrame.box:SetFocus()
    copyFrame.box:HighlightText()
end

-- ── Positions ────────────────────────────────────────────────────
-- where each movable thing sits, as X and Y from the middle of the screen, so the settings
-- window can place them exactly. 0 and 0 is dead center; X goes right, Y goes up.
--
-- Each thing registers its frame when it builds it. Before that, its place is worked out from the saved spot (or
-- the one it starts at) and its usual size.
local Positions = {}
addonTable.Positions = Positions

local frames = {}

-- start = where it sits before you move it; w, h = its usual size; secure = cannot be moved in a fight
local ITEMS = {
    aspectBarPos = { start = { "CENTER", 0, -170 }, w = 110, h = 34, secure = true },
    trapBarPos = { start = { "CENTER", 0, -215 }, w = 72, h = 34, secure = true },
    buffBarPos = { start = { "CENTER", 0, -305 }, w = 110, h = 34, secure = true },
    trackBarPos = { start = { "CENTER", 0, -350 }, w = 110, h = 34, secure = true },
    missingBuffsPos = { start = { "CENTER", 0, 70 }, w = 130, h = 62, secure = true },
    hawkPos = { start = { "CENTER", 0, -125 }, w = 150, h = 40 },
    swingPos = { start = { "CENTER", 0, -260 }, w = 190, h = 30 },
    rangePos = { start = { "CENTER", 0, -232 }, w = 110, h = 22 },
    feedPos = { start = { "CENTER", -250, 0 }, w = 100, h = 30, secure = true },
    ammoPos = { start = { "CENTER", -250, -60 }, w = 42, h = 42 },
    huntIconPos = { start = { "CENTER", 250, 140 }, w = 44, h = 44, secure = true },
    alertColPos = { start = { "TOPLEFT", 60, -280 }, w = 40, h = 90 },
    trackerPos = { start = { "LEFT", 40, 40 }, w = 210, h = 96 },
    petXPPos = { start = { "CENTER", 0, 0 }, w = 120, h = 11, screenUnits = true },
    warnPos = { start = { "CENTER", 0, 180 }, w = 340, h = 62 },
}

local function DB() return addonTable.Engine.GetDB() end

function Positions.Add(key, frame)
    frames[key] = frame
end

-- which way an anchor name points from the middle: -1, 0 or 1 each way
local function Side(point)
    local x = point:find("LEFT") and -1 or point:find("RIGHT") and 1 or 0
    local y = point:find("BOTTOM") and -1 or point:find("TOP") and 1 or 0
    return x, y
end

local function Scale(item)
    return item.scale and tonumber(DB()[item.scale]) or 1
end

-- X and Y of the middle of the thing, from the middle of the screen.
function Positions.Get(key)
    local item, frame = ITEMS[key], frames[key]
    local ux, uy = UIParent:GetCenter()
    if frame then
        local x, y = frame:GetCenter()
        if x then
            local k = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
            return x * k - ux, y * k - uy
        end
    end
    local pos = DB()[key]
    local point, relPoint, x, y = item.start[1], item.start[1], item.start[2], item.start[3]
    local s = Scale(item)
    if pos and pos.point then
        point, relPoint, x, y = pos.point, pos.relPoint, pos.x, pos.y
        -- the pet experience bar is saved in screen units
        if item.screenUnits then x, y = x / s, y / s end
    end
    local rx, ry = Side(relPoint)
    local px, py = Side(point)
    return rx * ux + (x - px * item.w / 2) * s, ry * uy + (y - py * item.h / 2) * s
end

-- Puts it there. Returns false when the game will not let it move right now.
function Positions.Set(key, x, y)
    local item, frame = ITEMS[key], frames[key]
    if item.secure and InCombatLockdown() then return false end
    local s = frame and frame:GetScale() or Scale(item)
    local saved = item.screenUnits and 1 or s
    DB()[key] = { point = "CENTER", relPoint = "CENTER", x = x / saved, y = y / saved }
    if frame then
        frame:ClearAllPoints()
        frame:SetPoint("CENTER", UIParent, "CENTER", x / s, y / s)
    end
    return true
end
