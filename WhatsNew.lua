-- WhatsNew.lua
-- Xal's Beastmaster
--
-- Shows a "what's new" splash automatically the FIRST time a player logs in
-- after the addon has been updated to a new version - never during normal,
-- unchanged play. Compares the addon's real installed version (read from the
-- .toc at runtime) against the last version this player actually saw.
--
-- CHANGELOG.md gets written by hand before every release, in Dev; at that
-- same moment update WHATS_NEW below (the "date" field and the intro/sections
-- content) to match. The version NUMBER shown on the splash does NOT need
-- updating here - it's read live from the installed .toc version.
local addonName, addonTable = ...
addonTable.WhatsNew = {}
local W = addonTable.WhatsNew
local Art = addonTable.MenuArt
-- the leather look's own colors, whatever skin is picked
local Brand = setmetatable({
    TEXT_COLOR = Art.COLOR.ivory, BODY_COLOR = Art.COLOR.text,
    DESC_COLOR = Art.COLOR.desc, HEADER_COLOR = Art.COLOR.blue, GOLD = Art.COLOR.text,
}, { __index = addonTable.BrandStyle })

-- ── Update this block every release to match CHANGELOG.md ──────
-- (no "version" field here on purpose - see note above)
W.WHATS_NEW = {
    date = "December 7, 2026",
    intro = "A hunter's companion for your pet: what it has learned, what it is missing, who teaches it, and where to find the rare tames.",
    sections = {
        { heading = "New", items = {
            "My Pet and Stable: your pets' skills, what they are missing, and a training point planner.",
            "This Zone, Everywhere, Rare Tames and Special: which beasts teach what, including our own list of 74 rare tames.",
            "Shopping list and Bestiary: the skills and beasts you are after, and every beast we know with its model.",
            "Hunt button, nameplate marker, zone icons and pop-ups, with routes through Shortest Path Forever.",
            "A tracker, pet experience bar, Feed button, ammo restocking and pet warnings.",
            "Aspect and trap bars, hawk and swing timers, a range marker and tracking that follows your target.",
            "Drag things anywhere or type exact X and Y positions in the settings. Click the collar on your minimap to start.",
        } },
    },
}

-- ── Version check ────────────────────────────────────────────
local function GetInstalledVersion()
    local v
    if C_AddOns and C_AddOns.GetAddOnMetadata then
        v = C_AddOns.GetAddOnMetadata(addonName, "Version")
    elseif _G.GetAddOnMetadata then
        v = _G.GetAddOnMetadata(addonName, "Version")
    end
    -- The .toc's "@project-version@" token only gets replaced by the packager
    -- on a real tagged release. Testing from local files leaves it literal.
    if v == "@project-version@" then
        return "dev"
    end
    return v
end

local function BuildFrame(installedVersion)
    local f = CreateFrame("Frame", "XalsBeastmasterWhatsNewFrame", UIParent)
    -- As wide as the text needs (never less than 520, never more than 70% of the
    -- screen), and never taller than most of the screen (a longer list scrolls).
    local scratch = f:CreateFontString(nil, "OVERLAY")
    scratch:SetFont(Brand.BODY_FONT_PATH, 12, "")
    local function TextWidth(text)
        scratch:SetText(text)
        return scratch:GetStringWidth() or 0
    end
    local wanted = 520
    local wd = W.WHATS_NEW or {}
    wanted = math.max(wanted, 60 + TextWidth(wd.intro or ""))
    for _, section in ipairs(wd.sections or {}) do
        for _, item in ipairs(section.items or {}) do
            wanted = math.max(wanted, 76 + TextWidth("-  " .. item))
        end
    end
    scratch:SetText("")
    local FW = math.ceil(math.min(wanted, math.floor((UIParent:GetWidth() or 1920) * 0.7)))
    local MAX_FH = math.floor((UIParent:GetHeight() or 1080) * 0.85)
    f:SetSize(FW, 360) -- placeholder height; set for real below once content is laid out
    f:SetFrameStrata("DIALOG")
    addonTable.MapLayer.Add(f)
    f:SetToplevel(true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        if type(XalsBeastmasterDB) == "table" then
            local point, _, relPoint, x, y = self:GetPoint()
            XalsBeastmasterDB.whatsNewPos = { point = point, relPoint = relPoint, x = x, y = y }
        end
    end)
    f:SetClampedToScreen(true)

    local pos = type(XalsBeastmasterDB) == "table" and XalsBeastmasterDB.whatsNewPos or nil
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 140, 140)
    end

    local data = W.WHATS_NEW
    local E = Art.EDGE
    local over = Art.Panel(f, 84)
    local collar = Art.Picture(over, "Collar", 94, 94, "ARTWORK", 1)
    collar:SetPoint("TOPLEFT", over, "TOPLEFT", 8, -3)
    local cord = Art.Picture(over, "Divider", FW - E * 2, (FW - E * 2) / 8.246, "ARTWORK", 0)
    cord:SetPoint("TOPLEFT", over, "TOPLEFT", E, -(E + 84 - 22))
    -- the cord is taller the wider the window is, so the words start under its lowest feather
    local bodyTop = math.ceil(E + 84 - 22 + (FW - E * 2) / 8.246) + 8

    local title = Art.Words(f, "What's New", 28, "ivory", Brand.TITLE_FONT_PATH)
    title:SetPoint("TOP", f, "TOP", 0, -18)

    local discord = Brand.MakeDiscordLogoLink(f, 84)
    discord:SetPoint("TOPRIGHT", f, "TOPRIGHT", -18, -18)

    local verLine = Art.Words(f, "Version " .. installedVersion .. (data.date and ("  ·  " .. data.date) or ""), 12, "group")
    verLine:SetPoint("TOP", f, "TOP", 0, -56)
    verLine:SetJustifyH("CENTER")

    -- Each element anchors to the PREVIOUS element's real BOTTOMLEFT, so the
    -- game's own layout places every line under the true wrapped height.
    local scroll = CreateFrame("ScrollFrame", nil, f)
    scroll:SetPoint("TOPLEFT", f, "TOPLEFT", 30, -bodyTop)
    scroll:SetSize(FW - 60, 200)
    local content = CreateFrame("Frame", nil, scroll)
    content:SetSize(FW - 60, 1)
    scroll:SetScrollChild(content)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, delta)
        local max = self:GetVerticalScrollRange()
        self:SetVerticalScroll(math.min(max, math.max(0, self:GetVerticalScroll() - delta * 30)))
    end)

    local function WrappedFS(text, width, size, r, g, b)
        local fs = Brand.FS(content, "", Brand.BODY_FONT_PATH, size, "", r, g, b)
        fs:SetWidth(width)
        fs:SetJustifyH("LEFT")
        fs:SetWordWrap(true)
        fs:SetText(text)
        return fs
    end

    local prev, prevIndent = nil, 30
    local function place(elem, indent, gap)
        if prev then
            elem:SetPoint("TOPLEFT", prev, "BOTTOMLEFT", indent - prevIndent, -gap)
        else
            elem:SetPoint("TOPLEFT", content, "TOPLEFT", indent - 30, 0)
        end
        prev, prevIndent = elem, indent
    end

    if data.intro and data.intro ~= "" then
        place(WrappedFS(data.intro, FW - 60, 12, Brand.BODY_COLOR[1], Brand.BODY_COLOR[2], Brand.BODY_COLOR[3]), 30, 0)
    end

    for _, section in ipairs(data.sections or {}) do
        local head = Art.Words(content, section.heading, 15, "ivory", Brand.TITLE_FONT_PATH)
        place(head, 30, 16)

        for _, item in ipairs(section.items or {}) do
            place(WrappedFS("-  " .. item, FW - 76, 12, Brand.GOLD[1], Brand.GOLD[2], Brand.GOLD[3]), 36, 8)
        end
    end

    local closeBtn = Art.Button(f, "Close", 110, function() f:Hide() end)
    closeBtn:SetPoint("BOTTOM", f, "BOTTOM", 0, 18)

    -- Relative anchors only resolve after the first draw - measure one frame
    -- after Show() and size the frame from the last element's TRUE bottom.
    local function FitHeight()
        local top = content:GetTop()
        local lastBottom = prev and prev:GetBottom()
        if top and lastBottom then
            local contentH = math.ceil(top - lastBottom) + 4
            content:SetHeight(contentH)
            local viewH = math.min(contentH, math.max(MAX_FH - bodyTop - 64, 100))
            scroll:SetHeight(viewH)
            f:SetHeight(math.max(bodyTop + viewH + 64, 180))
            f:SetScale(Brand.ScaleToFit(f, 1))
        end
    end
    f:SetScript("OnShow", function()
        C_Timer.After(0, FitHeight)
    end)

    return f
end

-- Called from Engine's Init - shows the splash only when the version has
-- genuinely changed since this player last saw it.
function W:CheckAndShow()
    local installed = GetInstalledVersion()
    if not installed then return end

    local db = _G["XalsBeastmasterDB"]
    if not db then return end

    if db.lastSeenVersion ~= installed then
        db.lastSeenVersion = installed
        -- pcall so a bad edit to WHATS_NEW can never break the rest of login.
        local ok, frame = pcall(BuildFrame, installed)
        if ok and frame then frame:Show() end
    end
end
