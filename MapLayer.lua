-- MapLayer.lua
-- Xal's Beastmaster - while the world map is open, our windows, pop-ups and bars sit behind it. The threat flash is
-- the one thing that comes over it, so a fight is not missed while you read the map.
--
-- Secure buttons (aspect and trap bars, Feed, Hunt) cannot be moved between layers in a fight, so those are simply
-- made low where they are built and do not come through here.

local addonName, addonTable = ...
local MapLayer = addonTable.MapLayer

local kept = setmetatable({}, { __mode = "k" })    -- frame -> { usual layer, layer while the map is open }
local hooked

local function Apply()
    local open = WorldMapFrame and WorldMapFrame:IsShown()
    for frame, layer in pairs(kept) do
        frame:SetFrameStrata(open and layer[2] or layer[1])
    end
end

-- Call once, after the frame's own layer has been set.
function MapLayer.Add(frame, whenOpen)
    kept[frame] = { frame:GetFrameStrata(), whenOpen or "LOW" }
    if WorldMapFrame and not hooked then
        hooked = true
        WorldMapFrame:HookScript("OnShow", Apply)
        WorldMapFrame:HookScript("OnHide", Apply)
    end
    Apply()
end
