-- RareAlert.lua
-- Xal's Beastmaster - a pop-up when a rare tame is near, with "Not interested" to stop hearing about that one.
--
-- Tooltips.lua calls Seen when a rare shows up on a nameplate, your target or your mouse. Its sound is off until
-- you turn it on.

local addonName, addonTable = ...
local RareAlert = addonTable.RareAlert

local SAME_RARE_GAP = 600   -- seconds before the same rare can pop up again
local SHOW_FOR = 15

local popup
local hideAt = 0
local last = {}

local function DB() return addonTable.Engine.GetDB() end

local function Build()
    local f = addonTable.LearnAlert.BuildCard("XalsBeastmasterRareAlert")
    f.eyebrow:SetText("A RARE TAME IS NEARBY")
    f.icon:SetTexture("Interface\\AddOns\\XalsBeastmaster\\Textures\\ZoneAlerts\\RareAlert.png")

    f:SetScript("OnUpdate", function(self)
        if addonTable.LearnAlert.DragTick(self) then hideAt = GetTime() + 3 self:SetAlpha(1) return end
        -- it waits while your mouse is on it, so its link can be clicked
        if self:IsMouseOver() then hideAt = math.max(hideAt, GetTime() + 2) self:SetAlpha(1) end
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
    local LearnAlert = addonTable.LearnAlert
    LearnAlert.HideLinks(popup)
    LearnAlert.Link(popup, 1, "Not interested in this one", function()
        DB().rareIgnore = DB().rareIgnore or {}
        DB().rareIgnore[popup.rare] = true
        popup:Hide()
    end)
    popup.linkCount = 1
    hideAt = GetTime() + SHOW_FOR
    popup:SetAlpha(1)
    popup:Show()
    LearnAlert.FitCard(popup)
    C_Timer.After(0, function()
        if popup and popup:IsShown() then LearnAlert.FitCard(popup) end
    end)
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
