-- ChatCommands.lua
-- Xal's Beastmaster - slash command. Power-user fallback only; the real way in
-- is the minimap button and the windows themselves.

local addonName, addonTable = ...

local ACCENT = "|cffb88c38"
local WHITE  = "|cffffffff"
local RESET  = "|r"

local function PrintHelp()
    print(ACCENT .. "Xal's Beastmaster" .. RESET .. " commands:")
    print("  " .. WHITE .. "/xbm" .. RESET .. " - show or hide the main window")
    print("  " .. WHITE .. "/xbm options" .. RESET .. " - open the settings window")
    print("  " .. WHITE .. "/xbm help" .. RESET .. " - show this list")
end

SLASH_XALSBEASTMASTER1 = "/xbm"
SlashCmdList["XALSBEASTMASTER"] = function(msg)
    local arg = strlower(strtrim(msg or ""))
    if arg == "" then
        addonTable.MainWindow:Toggle()
    elseif arg == "options" or arg == "settings" then
        addonTable.SettingsPanel:Open()
    else
        PrintHelp()
    end
end
