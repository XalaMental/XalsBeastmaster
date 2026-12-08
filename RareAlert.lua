-- RareAlert.lua
-- Xal's Beastmaster - a pop-up when a rare tame is near, with "Not interested" to stop hearing about that one.
--
-- Tooltips.lua calls Seen when a rare shows up on a nameplate, your target or your mouse. Its sound is off until
-- you turn it on.

local addonName, addonTable = ...
local RareAlert = addonTable.RareAlert
local Art = addonTable.MenuArt
-- the leather look's own colors, whatever skin is picked
local Brand = setmetatable({
    TEXT_COLOR = Art.COLOR.ivory, BODY_COLOR = Art.COLOR.text,
    DESC_COLOR = Art.COLOR.desc, HEADER_COLOR = Art.COLOR.blue, GOLD = Art.COLOR.text,
}, { __index = addonTable.BrandStyle })

local SAME_RARE_GAP = 600   -- seconds before the same rare can pop up again
local SHOW_FOR = 15
local WIDTH = 320

local popup
local hideAt = 0
local last = {}

local function DB() return addonTable.Engine.GetDB() end

local function Build()
    local f = CreateFrame("Frame", "XalsBeastmasterRareAlert", UIParent)
    f:SetSize(WIDTH, 120)
    f:SetFrameStrata("DIALOG")
    addonTable.MapLayer.Add(f)
    f:SetToplevel(true)
    f:EnableMouse(true)
    addonTable.LearnAlert.MakeDraggable(f, "rareAlertPos")
    addonTable.LearnAlert.Register(f, "rareAlertPos")
    Art.Panel(f, 32)

    f.eyebrow = Brand.FS(f, "A RARE TAME IS NEARBY", Brand.BODY_FONT_PATH_SEMIBOLD, 11, nil,
        Brand.HEADER_COLOR[1], Brand.HEADER_COLOR[2], Brand.HEADER_COLOR[3])
    f.eyebrow:SetPoint("TOP", f, "TOP", 0, -13)

    f.title = Brand.FS(f, "", Brand.TITLE_FONT_PATH, 19, nil,
        Brand.TEXT_COLOR[1], Brand.TEXT_COLOR[2], Brand.TEXT_COLOR[3])
    f.title:SetPoint("TOP", f.eyebrow, "BOTTOM", 0, -6)
    f.title:SetWidth(WIDTH - 36)
    f.title:SetWordWrap(true)

    f.sub = Brand.FS(f, "", Brand.BODY_FONT_PATH, 12, nil,
        Brand.DESC_COLOR[1], Brand.DESC_COLOR[2], Brand.DESC_COLOR[3])
    f.sub:SetPoint("TOP", f.title, "BOTTOM", 0, -4)
    f.sub:SetWidth(WIDTH - 36)
    f.sub:SetWordWrap(true)

    local skip = Art.Button(f, "Not interested", 130, function()
        DB().rareIgnore = DB().rareIgnore or {}
        DB().rareIgnore[f.rare] = true
        f:Hide()
    end)
    skip:SetPoint("TOP", f.sub, "BOTTOM", 0, -10)

    f:SetScript("OnUpdate", function(self)
        if addonTable.LearnAlert.DragTick(self) then hideAt = GetTime() + 3 self:SetAlpha(1) return end
        local left = hideAt - GetTime()
        if left <= 0 then
            self:Hide()
        else
            self:SetAlpha(left < 1 and left or 1)
        end
    end)
    f:Hide()
    return f
end

local function Show(rare)
    popup = popup or Build()
    popup.rare = rare.name
    popup.title:SetText(rare.name)
    local parts = {}
    for _, s in ipairs(rare.skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    local line = "Level " .. rare.level .. " " .. rare.family
    if #parts > 0 then line = line .. "\nTeaches " .. table.concat(parts, ", ") end
    popup.sub:SetText(line)
    popup:SetHeight(14 + popup.eyebrow:GetStringHeight() + 6 + popup.title:GetStringHeight() + 4
        + popup.sub:GetStringHeight() + 10 + 28 + 16)
    hideAt = GetTime() + SHOW_FOR
    popup:SetAlpha(1)
    popup:Show()
    if DB().soundRare and SOUNDKIT and SOUNDKIT.RAID_WARNING then
        PlaySound(SOUNDKIT.RAID_WARNING, "Master")
    end
end

function RareAlert.Seen(name)
    local db = DB()
    if db.rareAlert == false or (db.rareIgnore and db.rareIgnore[name]) then return end
    local rare = addonTable.Rares.BY_NAME[name]
    local now = GetTime()
    if not rare or (last[name] and now - last[name] < SAME_RARE_GAP) then return end
    last[name] = now
    Show(rare)
end

function RareAlert.ForgetIgnored()
    DB().rareIgnore = nil
end

function RareAlert.Test()
    Show(addonTable.Rares.LIST[1])
end

function RareAlert.ResetSkin()
    if popup then popup:Hide() end
    popup = nil
end
