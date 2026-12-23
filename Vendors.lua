-- Vendors.lua
-- Xal's Beastmaster - the nearest pet trainer, food vendor or ammo vendor, as a map pin and a Shortest Path
-- Forever route when that add-on is installed.
--
-- The positions (addonTable.PLACES, in PlacesData.lua) are the family's Places data: the master lives in
-- Dev\Assets\Places. The nearest-spot search works the way Places does it.

local addonName, addonTable = ...
local Vendors = addonTable.Vendors

local TAG = "|cffb88c38Xal's Beastmaster|r: "

Vendors.BUTTONS = {
    { kind = "pet",         label = "Nearest pet trainer" },
    { kind = "vendor_food", label = "Nearest pet food" },
    { kind = "vendor_ammo", label = "Nearest ammo" },
}

-- A point on a zone map (0-1) as continent, x, y in yards, or nil.
local function WorldPoint(mapID, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return nil end
    local ok, continent, pos = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if not ok or not continent or not pos then return nil end
    local wx, wy = pos:GetXY()
    if not wx or not wy then return nil end
    return continent, wx, wy
end

-- { map, x, y, name, yards } of the closest spot of a kind on your continent, or nil and why not.
local function Nearest(kind)
    local mapID = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local position = mapID and C_Map.GetPlayerMapPosition(mapID, "player")
    if not position then return nil, "your position isn't known here" end
    local continent, px, py = WorldPoint(mapID, position:GetXY())
    if not continent then return nil, "your position isn't known here" end

    local faction = UnitFactionGroup("player")
    local side = faction == "Alliance" and "A" or faction == "Horde" and "H" or nil
    local best
    for zoneMap, zone in pairs(addonTable.PLACES or {}) do
        for _, spot in ipairs(zone[kind] or {}) do
            if spot[3] == "N" or not side or spot[3] == side then
                local c, wx, wy = WorldPoint(zoneMap, spot[1] / 100, spot[2] / 100)
                if c == continent then
                    local yards = math.sqrt((wx - px) ^ 2 + (wy - py) ^ 2)
                    if not best or yards < best.yards then
                        best = { map = zoneMap, x = spot[1] / 100, y = spot[2] / 100, name = spot[4], yards = yards }
                    end
                end
            end
        end
    end
    if best then return best end
    return nil, "none known on this continent for your faction"
end

function Vendors.Go(button)
    local spot, why = Nearest(button.kind)
    if not spot then
        print(TAG .. button.label .. ": " .. why .. ".")
        return
    end
    local info = C_Map.GetMapInfo(spot.map)
    print(TAG .. button.label .. ": " .. spot.name .. (info and (" in " .. info.name) or "")
        .. ", about " .. math.floor(spot.yards + 0.5) .. " yards.")

    if C_Map.SetUserWaypoint and UiMapPoint and C_Map.CanSetUserWaypointOnMap
        and C_Map.CanSetUserWaypointOnMap(spot.map) then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(spot.map, spot.x, spot.y))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then
            C_SuperTrack.SetSuperTrackedUserWaypoint(true)
        end
    end
    if addonTable.Rares.CanRoute() then
        addonTable.Rares.Route({ map = spot.map, x = spot.x * 100, y = spot.y * 100, name = spot.name })
    else
        addonTable.Rares.SuggestBearings()
    end
end
