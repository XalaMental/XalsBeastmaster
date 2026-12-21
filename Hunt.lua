-- Hunt.lua
-- Xal's Beastmaster - the Hunt icon. Pressing Hunt on a beast in the This Zone list puts up ONE floating icon for
-- that beast. Clicking the icon targets the beast, puts a raid marker on it and plays a ping.
--
-- Targeting is protected, so the icon is a secure button that runs a macro ("/cleartarget", "/targetexact <name>",
-- "/tm 8"), the same way other installed Forever add-ons do it (ForeverDungeonJournal, OneForAll). A secure button
-- cannot be set up, shown or hidden in a fight, so it simply stays up through a fight (it works in combat); if the
-- hunt ends mid-fight it is made invisible and really hidden after.
-- The ping is SOUNDKIT.MAP_PING, also used by installed add-ons.
--
-- The hunt ends by itself when you learn the skill, when your pet already has it, or when you change zone.

local addonName, addonTable = ...
local Hunt = addonTable.Hunt
local Brand = addonTable.BrandStyle
local Pet = addonTable.Pet

local MARK = 8                           -- skull
local ICON = 44
local ART = "Interface\\Icons\\ability_hunter_beasttaming"
local ORANGE = { 0.9, 0.45, 0.4 }

local current                            -- { name, skills = { { skill, rank }, ... } }
local btn
local pendingApply = false

local function DB() return addonTable.Engine.GetDB() end

local function SkillText(skills)
    local parts = {}
    for _, s in ipairs(skills) do parts[#parts + 1] = s[1] .. " " .. s[2] end
    return table.concat(parts, ", ")
end

local function Build()
    if btn then return btn end
    local f = CreateFrame("Button", "XalsBeastmasterHuntIcon", UIParent, "SecureActionButtonTemplate")
    f:SetSize(ICON, ICON)
    f:SetFrameStrata("LOW")
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    -- the game runs a secure button on key-down or key-up depending on the player's "ActionButtonUseKeyDown"
    -- setting, so it must listen for both (listening for the release only did nothing for players on key-down)
    f:RegisterForClicks("LeftButtonDown", "LeftButtonUp", "RightButtonDown", "RightButtonUp")
    f:SetAttribute("type1", "macro")
    -- right click runs nothing in the game; PostClick ends the hunt
    f:SetAttribute("type2", "macro")
    f:SetAttribute("macrotext2", "")

    local pos = DB().huntIconPos
    if pos and pos.point then
        f:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        f:SetPoint("CENTER", UIParent, "CENTER", 250, 140)
    end

    local glow = f:CreateTexture(nil, "BACKGROUND")
    glow:SetTexture("Interface\\Cooldown\\star4")
    glow:SetBlendMode("ADD")
    glow:SetSize(ICON * 2.4, ICON * 2.4)
    glow:SetPoint("CENTER")
    glow:SetVertexColor(ORANGE[1], ORANGE[2], ORANGE[3])
    local anim = glow:CreateAnimationGroup()
    anim:SetLooping("BOUNCE")
    local alpha = anim:CreateAnimation("Alpha")
    alpha:SetFromAlpha(0.35)
    alpha:SetToAlpha(0.85)
    alpha:SetDuration(1.1)
    alpha:SetSmoothing("IN_OUT")
    f:HookScript("OnShow", function() anim:Play() end)

    addonTable.MenuArt.Edge(f)
    addonTable.Positions.Add("huntIconPos", f)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.tex:SetTexture(ART)

    f:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        DB().huntIconPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)

    -- the secure macro runs first; then, once the target has changed, the ping
    f:SetScript("PostClick", function(_, button, down)
        -- one click arrives twice (press and release); only the one the game acts on counts
        if (down and true or false) ~= (GetCVar("ActionButtonUseKeyDown") == "1") then return end
        if button == "RightButton" then
            Hunt.Stop()
            return
        end
        local hunting = current
        C_Timer.After(0.15, function()
            if hunting and UnitExists("target") and UnitName("target") == hunting.name then
                PlaySound(SOUNDKIT.MAP_PING)
            end
        end)
    end)

    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Hunt", ORANGE[1], ORANGE[2], ORANGE[3])
        if current then
            GameTooltip:AddLine(current.name .. ": " .. SkillText(current.skills), 1, 1, 1)
        end
        local spot = current and current.spot
        if spot then
            GameTooltip:AddLine(("Closest area: %s %.0f, %.0f"):format(spot.zone or "?", spot.x, spot.y), 0.91, 0.78, 0.47)
        elseif current then
            GameTooltip:AddLine("No known place on the map, so no route.", 0.91, 0.78, 0.47)
        end
        GameTooltip:AddLine("|cff999999Left click:|r target it, mark it, ping")
        GameTooltip:AddLine("|cff999999Right click:|r end the hunt")
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:Hide()
    btn = f
    return f
end

-- Puts the icon on screen (or takes it away) to match the hunt. Not possible in a fight: it waits.
local function Apply()
    if InCombatLockdown() then
        -- the icon stays up in a fight so you can still target the beast; if the hunt ends now, it is only
        -- made invisible and is really taken away once the fight is over
        pendingApply = true
        if btn and not current then btn:SetAlpha(0) end
        return
    end
    pendingApply = false
    if current then
        local f = Build()
        f:SetAttribute("macrotext1", "/cleartarget\n/targetexact " .. current.name .. "\n/tm " .. MARK)
        f:SetAlpha(1)
        f:Show()
    elseif btn then
        btn:Hide()
    end
end

-- The beast being hunted, or nil.
function Hunt.Name()
    return current and current.name
end

function Hunt.Is(name)
    return current ~= nil and current.name == name
end

-- The closest area to you, as a map pin and a Shortest Path route.
local pinned, routed = false, false
local routedBy

local function Clear()
    routedBy = nil
    addonTable.Rares.CancelRetry()
    if pinned and C_Map and C_Map.ClearUserWaypoint then C_Map.ClearUserWaypoint() end
    if routed then addonTable.Rares.StopRoute() end
    pinned, routed = false, false
end

-- Pins the spot and starts the route; done() runs once the route add-on has given its final answer.
local function Point(spot, done)
    if C_Map and C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap
        and C_Map.CanSetUserWaypointOnMap(spot.map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.map, spot.x / 100, spot.y / 100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
        pinned = true
    end
    addonTable.Rares.Start(spot.map, spot.x, spot.y, current.name, function(started, who)
        routed, routedBy = started, who
        done()
    end)
end

local function Say(text)
    print("|cffb88c38Xal's Beastmaster|r: " .. text)
end

-- Tells you, in chat, where the hunt is sending you, or why it cannot.
local function Report(name, spot)
    if not spot then
        Say(name .. " has no known place on the map (it lives in a dungeon, or we have no spots for it yet), so there is no route to give you. The Hunt icon still targets it when it is near.")
        return
    end
    local where = ("%s %.0f, %.0f"):format(spot.zone or "the map", spot.x, spot.y)
    if routed then
        Say("Hunting " .. name .. ": route started to " .. where .. " (" .. tostring(routedBy) .. ").")
    elseif addonTable.Rares.CanRoute() then
        Say("Hunting " .. name .. ": it lives around " .. where .. ", but the route add-on would not start the route."
            .. (pinned and " Your map pin is set." or ""))
    else
        Say("Hunting " .. name .. ": it lives around " .. where .. ". No route add-on was found, so "
            .. (pinned and "there is only a pin on your map." or "there is no route."))
    end
end

function Hunt.Start(name, skills)
    if InCombatLockdown() then
        Say("You are in combat, so the hunt cannot start yet. Try again when the fight is over.")
        return false
    end
    Clear()
    current = { name = name, skills = skills }
    current.spot = addonTable.Spawns.Closest(name)
    local spot = current.spot
    if spot then
        Point(spot, function() Report(name, spot) end)
    else
        Report(name, nil)
    end
    Apply()
    return true
end

function Hunt.Stop()
    Clear()
    current = nil
    Apply()
end

function Hunt.ResetPosition()
    DB().huntIconPos = nil
    if btn then
        btn:ClearAllPoints()
        btn:SetPoint("CENTER", UIParent, "CENTER", 250, 140)
    end
end

-- ── When the hunt is over ────────────────────────────────────────
local function Check()
    if not current then return end
    -- you learned it, or you no longer need it: nothing here teaches it to you any more
    local list = Pet.Unlearned(true)
    if list and not list[current.name] then Hunt.Stop() return end
    -- your active pet already has the skills
    local snap = Pet.Read()
    if snap and snap.abilities then
        for _, s in ipairs(current.skills) do
            if (snap.abilities[s[1]] or 0) < s[2] then return end
        end
        Hunt.Stop()
    end
end

local events = CreateFrame("Frame")
function Hunt:Init()
    events:RegisterEvent("ZONE_CHANGED_NEW_AREA")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("UNIT_PET")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "ZONE_CHANGED_NEW_AREA" then
            Hunt.Stop()
        elseif event == "PLAYER_REGEN_ENABLED" then
            if pendingApply then Apply() end
        elseif event == "UNIT_PET" then
            if unit == "player" then C_Timer.After(2, Check) end
        else
            C_Timer.After(0.5, Check)
        end
    end)
end
