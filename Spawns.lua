-- Spawns.lua
-- Xal's Beastmaster - where a beast lives. The spawn points are our own SpawnData.lua, so no other add-on is
-- needed. A rare with one set place (no "spots" in Rares.lua) uses that place, and so does a rare that
-- SpawnData does not have.
--
-- Spawns.Closest(name) picks the group of spawn points nearest to you, so a hunt never sends you across the world
-- when the same beast lives somewhere close.

local addonName, addonTable = ...
local Spawns = addonTable.Spawns

local CLUSTER = 600             -- yards: points this close to the nearest one count as the same area

-- { [uiMapID] = { x1, y1, ... } } in thousandths of the map, or nil
local function SpotsFor(name)
    local found = addonTable.SpawnData[name]
    for _, rare in ipairs(addonTable.Rares.LIST) do
        if rare.name == name and rare.map and (not rare.spots or not found) then
            return { [rare.map] = { rare.x * 10, rare.y * 10 } }
        end
    end
    return found
end

Spawns.For = SpotsFor

-- map percent -> continent, world x, world y
local function World(uiMap, px, py)
    local cont, v = C_Map.GetWorldPosFromMapPos(uiMap, CreateVector2D(px / 100, py / 100))
    if cont and v then return cont, v.x, v.y end
end

-- { map = uiMapID, x, y (percent), zone = name, count = spawn points in this area } or nil
function Spawns.Closest(name)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D and name) then return nil end

    local points = {}
    for uiMap, list in pairs(SpotsFor(name) or {}) do
        for i = 1, #list - 1, 2 do
            local px, py = list[i] / 10, list[i + 1] / 10
            local cont, wx, wy = World(uiMap, px, py)
            if cont then
                points[#points + 1] = { map = uiMap, px = px, py = py, cont = cont, wx = wx, wy = wy }
            end
        end
    end
    if #points == 0 then return nil end

    -- where you are, in the same world coordinates
    local here
    local playerMap = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local pos = playerMap and C_Map.GetPlayerMapPosition(playerMap, "player")
    if pos then
        local x, y = pos.x, pos.y
        if pos.GetXY then x, y = pos:GetXY() end
        local cont, wx, wy = World(playerMap, x * 100, y * 100)
        if cont then here = { cont = cont, wx = wx, wy = wy } end
    end

    local best, bestDist
    for _, p in ipairs(points) do
        local d
        if here and p.cont == here.cont then
            d = math.sqrt((p.wx - here.wx) ^ 2 + (p.wy - here.wy) ^ 2)
        else
            d = 1e12   -- another continent: only if nothing is on yours
        end
        if not bestDist or d < bestDist then best, bestDist = p, d end
    end

    -- the area around the nearest point
    local sx, sy, n = 0, 0, 0
    for _, p in ipairs(points) do
        if p.map == best.map and p.cont == best.cont
            and math.sqrt((p.wx - best.wx) ^ 2 + (p.wy - best.wy) ^ 2) <= CLUSTER then
            sx, sy, n = sx + p.px, sy + p.py, n + 1
        end
    end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(best.map)
    return {
        map = best.map, x = sx / n, y = sy / n, count = n,
        zone = info and info.name or nil,
        sameContinent = bestDist < 1e12,
        yards = bestDist,
    }
end
