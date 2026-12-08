-- MinimapButton.lua
-- Xal's Beastmaster
--
-- The minimap launcher icon, via LibDataBroker + LibDBIcon (bundled in libs\).
-- Left-click opens the main window (your pet and the rare tames), right-click the settings.
--
-- The icon is the fantasy beast collar (Textures\MinimapIcon_v1.png, 64x64,
-- source in ArtSource\CollarIcon_source.png): a full custom shape, so
-- LibDBIcon's round border and background are stripped. Explicit .png extension.
local addonName, addonTable = ...
local MinimapButton = addonTable.MinimapButton

local NAME = "XalsBeastmaster"
local MINIMAP_ICON = "Interface\\AddOns\\XalsBeastmaster\\Textures\\MinimapIcon_v1.png"
local MINIMAP_ICON_SIZE = 34

local function GetDB()
    local db = addonTable.Engine.GetDB()
    db.minimap = db.minimap or { hide = false }
    return db
end

function MinimapButton:Register()
    local ldb = LibStub("LibDataBroker-1.1"):NewDataObject(NAME, {
        type = "launcher",
        text = "Xal's Beastmaster",
        icon = MINIMAP_ICON,
        OnClick = function(_, button)
            if button == "RightButton" then
                addonTable.SettingsPanel:Open()
            else
                addonTable.MainWindow:Toggle()
            end
        end,
        OnTooltipShow = function(tooltip)
            tooltip:AddLine("Xal's Beastmaster")
            tooltip:AddLine("|cff999999Left-click|r to open your pet's skills")
            tooltip:AddLine("|cff999999Right-click|r for settings")
        end,
    })

    local icon = LibStub("LibDBIcon-1.0")
    icon:Register(NAME, ldb, GetDB().minimap)

    if icon.SetButtonSize then
        icon:SetButtonSize(NAME, MINIMAP_ICON_SIZE)
        icon:RemoveButtonBorder(NAME)
        icon:RemoveButtonBackground(NAME)
        icon:SetButtonIcon(NAME, MINIMAP_ICON, MINIMAP_ICON_SIZE, "CENTER", 0, 0)
    end
end

-- Backing the settings checkbox - LibDBIcon's own Show/Hide API.
function MinimapButton:SetShown(shown)
    GetDB().minimap.hide = not shown

    local icon = LibStub("LibDBIcon-1.0", true)
    if not icon then return end

    if shown then
        icon:Show(NAME)
    else
        icon:Hide(NAME)
    end
end

function MinimapButton:IsShown()
    return not GetDB().minimap.hide
end
