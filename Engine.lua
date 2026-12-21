-- Engine.lua
-- Xal's Beastmaster - startup, saved variables, and the game events the add-on listens to.

local addonName, addonTable = ...
local Engine = addonTable.Engine

local frame = CreateFrame("Frame")

-- The addon's account-wide SavedVariables table.
function Engine.GetDB()
    if type(_G["XalsBeastmasterDB"]) ~= "table" then _G["XalsBeastmasterDB"] = {} end
    return _G["XalsBeastmasterDB"]
end

local function EnsureDB()
    local db = Engine.GetDB()

    -- Skin (colors for every window; see XalsSkins.lua). Applied here, before
    -- any window is built, so everything picks it up. Indigo slate is the
    -- default for a new install.
    if db.skin == nil then db.skin = "indigo" end
    db.skin = addonTable.BrandStyle.ApplySkin(db.skin)

    -- Style (the shape of every window; see XalsStyles.lua). Glow is the default.
    db.style = addonTable.BrandStyle.ApplyStyle(db.style)
    return db
end

function Engine:Init()
    local db = EnsureDB()

    -- Registers the entry in Blizzard's AddOns list. The standalone window is
    -- built the first time it's opened.
    addonTable.SettingsPanel:Init()

    -- The minimap launcher button.
    addonTable.MinimapButton:Register()

    -- Shows the "What's New" splash the first login after an update, never
    -- during normal play (and not at all when switched off in the settings).
    if db.whatsNew ~= false then
        addonTable.WhatsNew:CheckAndShow()
    end

    -- Everything below is for hunters only: no pop-ups, icons, markers or logging on any other class.
    local _, classFile = UnitClass("player")
    if classFile ~= "HUNTER" then return end

    -- The marker on nameplates of beasts that teach a pet skill you can learn.
    addonTable.NamePlates:Init()

    -- The pop-ups for nearby beasts and for a skill your pet has that you still need to learn.
    addonTable.NearAlert:Init()

    -- The small book on the pet's unit frame while it has a skill you have not learned.
    addonTable.PetBook:Init()

    -- The Hunt icon (a beast to target, mark and ping), started from the This Zone list.
    addonTable.Hunt:Init()
    addonTable.StableLog:Init()

    -- The two floating zone alert icons (skills you can learn here, rare tames here).
    addonTable.ZoneAlerts:Init()

    -- The on-screen tracker and pet experience bar, and the warnings.
    addonTable.Tracker:Init()
    addonTable.Warnings:Init()

    -- The shopping list's alerts, zone notices and crossing off.
    addonTable.Shopping:Init()

    -- The taming journal.
    addonTable.Journal:Init()

    -- Tooltip lines and sightings, and the hunt's dots on the maps.
    addonTable.Tooltips:Init()
    addonTable.HuntMap:Init()

    -- The Feed button and ammo buying.
    addonTable.Feed:Init()

    -- The ammo counter.
    addonTable.Ammo:Init()

    -- Aspect and trap bars, and hawk timers.
    addonTable.Bars:Init()

    -- Swing timers and the range marker.
    addonTable.Combat:Init()

    -- Tracking that follows your target.
    addonTable.Tracking:Init()

    -- The game announces a learned skill in a system message.
    frame:RegisterEvent("CHAT_MSG_SYSTEM")
end

frame:RegisterEvent("PLAYER_LOGIN")
frame:SetScript("OnEvent", function(_, event, message)
    if event == "PLAYER_LOGIN" then
        Engine:Init()
    elseif event == "CHAT_MSG_SYSTEM" then
        addonTable.LearnAlert.OnSystemMessage(message)
    end
end)
