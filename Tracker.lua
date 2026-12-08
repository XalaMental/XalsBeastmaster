-- Tracker.lua
-- Xal's Beastmaster - the small on-screen tracker (loyalty, free training points, ammo) and the experience
-- bar under the pet's unit frame.
--
-- Game calls (each used by add-ons installed for WoW Forever): C_PetInfo.GetPetLoyalty and
-- GetPetTrainingPoints, GetPetExperience, and the ammo slot (0) through GetInventoryItemID / ItemCount.

local addonName, addonTable = ...
local Tracker = addonTable.Tracker
local Art = addonTable.MenuArt
-- the leather look's own colors, whatever skin is picked
local Brand = setmetatable({
    TEXT_COLOR = Art.COLOR.ivory, BODY_COLOR = Art.COLOR.text,
    DESC_COLOR = Art.COLOR.desc, HEADER_COLOR = Art.COLOR.blue, GOLD = Art.COLOR.text,
}, { __index = addonTable.BrandStyle })

local AMMO_SLOT = 0
local W, LINE_H = 210, 18
local GOLD = Art.COLOR.group

local box, bar

local function DB() return addonTable.Engine.GetDB() end

-- ammo count, or nil when you have no ranged weapon at all. 0 when you have a weapon and no ammo.
function Tracker.Ammo()
    if GetInventoryItemID("player", AMMO_SLOT) then
        return GetInventoryItemCount("player", AMMO_SLOT) or 0
    end
    -- an empty ammo slot only matters with a bow (2), gun (3) or crossbow (18); thrown weapons use none
    local weapon = GetInventoryItemID("player", 18)
    if weapon and C_Item and C_Item.GetItemInfoInstant then
        local subClass = select(7, C_Item.GetItemInfoInstant(weapon))
        if subClass == 2 or subClass == 3 or subClass == 18 then return 0 end
    end
    return nil
end

local function PlaceBox()
    local pos = DB().trackerPos
    box:ClearAllPoints()
    if pos and pos.point then
        box:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        box:SetPoint("LEFT", UIParent, "LEFT", 40, 40)
    end
end

local function BuildBox()
    local f = CreateFrame("Frame", "XalsBeastmasterTracker", UIParent)
    f:SetSize(W, 80)
    f:SetFrameStrata("MEDIUM")
    addonTable.MapLayer.Add(f)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetScript("OnMouseDown", function(self, button)
        if button == "LeftButton" then self:StartMoving() end
    end)
    f:SetScript("OnMouseUp", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        DB().trackerPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    Art.Panel(f, 26)
    addonTable.Positions.Add("trackerPos", f)

    f.title = Art.Words(f, "Beastmaster", 14, "ivory", Brand.TITLE_FONT_PATH)
    f.title:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -7)

    f.lines = {}
    for i = 1, 3 do
        local left = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 12, nil, GOLD[1], GOLD[2], GOLD[3])
        left:SetPoint("TOPLEFT", f, "TOPLEFT", 14, -14 - i * LINE_H)
        local right = Brand.FS(f, "", Brand.BODY_FONT_PATH_SEMIBOLD, 12, nil, 1, 1, 1)
        right:SetPoint("TOPRIGHT", f, "TOPRIGHT", -14, -14 - i * LINE_H)
        f.lines[i] = { left, right }
    end
    return f
end

-- Something worth popping up for: low ammo, or a pet that is not content.
local function NeedsAttention()
    local ammo = Tracker.Ammo()
    if ammo and ammo < (tonumber(DB().ammoLow) or 200) then return true end
    if UnitExists("pet") and C_PetInfo and C_PetInfo.GetPetHappiness then
        local happiness = C_PetInfo.GetPetHappiness()
        if happiness and not (issecretvalue and issecretvalue(happiness)) and happiness < 3 then return true end
    end
    return false
end

local function UpdateBox()
    -- hidden until something needs you, unless you asked to keep it on screen
    if DB().tracker == false or not (DB().trackerAlways or NeedsAttention()) then
        if box then box:Hide() end
        return
    end
    if not box then
        box = BuildBox()
        PlaceBox()
    end

    local rows = {}
    if UnitExists("pet") then
        local loyalty = C_PetInfo and C_PetInfo.GetPetLoyalty and C_PetInfo.GetPetLoyalty()
        if loyalty and loyalty ~= "" then rows[#rows + 1] = { "Loyalty", loyalty } end
        local _, free = addonTable.Planner.Points()
        if free then rows[#rows + 1] = { "Training points", free .. " free" } end
    end
    local ammo = Tracker.Ammo()
    if ammo then rows[#rows + 1] = { "Ammo", tostring(ammo), ammo < (tonumber(DB().ammoLow) or 200) } end
    if #rows == 0 then box:Hide() return end

    local width = W
    for i, line in ipairs(box.lines) do
        local r = rows[i]
        line[1]:SetText(r and r[1] or "")
        line[2]:SetText(r and r[2] or "")
        if r and r[3] then line[2]:SetTextColor(1, 0.42, 0.32) else line[2]:SetTextColor(1, 1, 1) end
        if r then width = math.max(width, line[1]:GetStringWidth() + line[2]:GetStringWidth() + 44) end
    end
    box:SetSize(width, 32 + #rows * LINE_H + 10)
    box:Show()
end

-- ── Pet experience bar ───────────────────────────────────────────
-- Sits under whichever pet frame is on screen (EllesmereUI's, else the game's own).
local function PetUnitFrame()
    local other = _G["EllesmereUIUnitFrames_Pet"]
    if other and other:IsVisible() then return other end
    local own = _G["PetFrame"]
    if own and own:IsVisible() then return own end
end

local BAR_COLOR = { 0.55, 0.35, 0.85 }

local function Num(key, fallback) return tonumber(DB()[key]) or fallback end

function Tracker.BarColor()
    local c = DB().petXPColor
    if c then return c[1], c[2], c[3] end
    return BAR_COLOR[1], BAR_COLOR[2], BAR_COLOR[3]
end

-- The bar's width when you have not chosen one: the pet frame's.
function Tracker.BarWidth()
    if DB().petXPWidth then return Num("petXPWidth", 120) end
    local host = PetUnitFrame()
    if not host then return 120 end
    return math.floor(math.max(90, host:GetWidth() * host:GetEffectiveScale() / UIParent:GetEffectiveScale() - 4) + 0.5)
end

local function BuildBar()
    local b = CreateFrame("StatusBar", "XalsBeastmasterPetXP", UIParent)
    b:SetStatusBarTexture("Interface\\TargetingFrame\\UI-StatusBar")
    b:SetFrameStrata("MEDIUM")
    addonTable.MapLayer.Add(b)
    Art.Edge(b)
    addonTable.Positions.Add("petXPPos", b)
    b.text = Brand.FS(b, "", Brand.BODY_FONT_PATH_SEMIBOLD, 9, "OUTLINE", 1, 1, 1)
    b.text:SetPoint("CENTER", b, "CENTER", 0, 0)
    b:SetMovable(true)
    b:SetClampedToScreen(true)
    b:EnableMouse(true)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self)
        self.moving = true
        self:StartMoving()
    end)
    b:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        self.moving = nil
        -- kept in screen units, so changing the size does not throw it somewhere else
        local point, _, relPoint, x, y = self:GetPoint()
        local s = self:GetScale()
        DB().petXPPos = { point = point, relPoint = relPoint, x = x * s, y = y * s }
    end)
    b:Hide()
    return b
end

local function UpdateBar()
    local db = DB()
    local host = PetUnitFrame()
    local cur, max
    if db.petXP ~= false and UnitExists("pet") and (host or db.petXPPos) and GetPetExperience then
        cur, max = GetPetExperience()
    end
    if not cur or not max or max <= 0 then
        if bar then bar:Hide() end
        return
    end
    bar = bar or BuildBar()
    local scale = Num("petXPScale", 1)
    bar:SetScale(scale)
    if not bar.moving then
        local pos = db.petXPPos
        bar:ClearAllPoints()
        if pos then
            bar:SetPoint(pos.point, UIParent, pos.relPoint, pos.x / scale, pos.y / scale)
        else
            bar:SetPoint("TOPLEFT", host, "BOTTOMLEFT", 2, -2)
        end
    end
    bar:SetStatusBarColor(Tracker.BarColor())
    bar:SetMinMaxValues(0, max)
    bar:SetValue(cur)

    bar.text:SetFont(Brand.BODY_FONT_PATH_SEMIBOLD, Num("petXPText", 9), "OUTLINE")
    local parts = {}
    if db.petXPLabel ~= false then parts[#parts + 1] = "XP" end
    if db.petXPNumbers ~= false then parts[#parts + 1] = ("%d / %d"):format(cur, max) end
    if db.petXPPercent ~= false then
        local percent = ("%d%%"):format(math.floor(cur / max * 100))
        parts[#parts + 1] = db.petXPNumbers ~= false and ("(" .. percent .. ")") or percent
    end
    bar.text:SetText(table.concat(parts, " "))

    -- never narrower than its own words
    local width = math.max(Tracker.BarWidth(), bar.text:GetStringWidth() + 8)
    bar:SetSize(width, Num("petXPHeight", 11))
    bar:Show()
end

function Tracker.ResetBar()
    local db = DB()
    for _, key in ipairs({ "petXPPos", "petXPWidth", "petXPHeight", "petXPScale", "petXPText", "petXPLabel",
        "petXPNumbers", "petXPPercent", "petXPColor" }) do
        db[key] = nil
    end
    UpdateBar()
end

-- The game's own color picker; the bar changes as you choose.
function Tracker.PickBarColor()
    local r, g, b = Tracker.BarColor()
    local before = DB().petXPColor
    ColorPickerFrame:SetupColorPickerAndShow({
        r = r, g = g, b = b, hasOpacity = false,
        swatchFunc = function()
            DB().petXPColor = { ColorPickerFrame:GetColorRGB() }
            UpdateBar()
        end,
        cancelFunc = function()
            DB().petXPColor = before
            UpdateBar()
        end,
    })
end

function Tracker.Update()
    UpdateBox()
    UpdateBar()
end

function Tracker.ResetPosition()
    DB().trackerPos = nil
    if box then PlaceBox() end
end

function Tracker.ResetSkin()
    -- no box yet (not a hunter, or switched off): nothing to rebuild
    if not box then return end
    box:Hide()
    box = nil
    Tracker.Update()
end

function Tracker:Init()
    C_Timer.NewTicker(0.5, Tracker.Update)
end
