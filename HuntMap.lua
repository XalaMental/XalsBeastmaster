-- HuntMap.lua
-- Xal's Beastmaster - while a hunt is on, a dot for each place the hunted beast spawns, on the world map and on
-- the minimap. Nothing is drawn when there is no hunt.

local addonName, addonTable = ...
local HuntMap = addonTable.HuntMap

local DOT = addonTable.MenuArt.PATH .. "GemOn"    -- the blue crystal

local mapLayer
local mapDots, miniDots = {}, {}
local drawnFor, drawnMap
local points            -- the hunted beast's spawns in world yards: { { cont, x, y }, ... }
local pointsFor

local function DB() return addonTable.Engine.GetDB() end

local function Dot(pool, i, parent, size)
    local d = pool[i]
    if not d then
        d = parent:CreateTexture(nil, "OVERLAY", nil, 7)
        d:SetTexture(DOT)
        pool[i] = d
    end
    -- the crystal sits inside its glow, so the picture is drawn a little bigger than the spot
    d:SetSize(size * 1.4, size * 1.4)
    return d
end

local function Hide(pool, from)
    for i = from or 1, #pool do pool[i]:Hide() end
end

local function World(map, x, y)
    local cont, v = C_Map.GetWorldPosFromMapPos(map, CreateVector2D(x, y))
    if cont and v then return cont, v.x, v.y end
end

local function WorldMapDots(name)
    local canvas = WorldMapFrame and WorldMapFrame.ScrollContainer and WorldMapFrame.ScrollContainer.Child
    if not canvas then return end
    local map = name and WorldMapFrame:IsShown() and WorldMapFrame:GetMapID()
    if not map then
        if drawnFor then Hide(mapDots) end
        drawnFor, drawnMap = nil, nil
        return
    end
    if drawnFor == name and drawnMap == map then return end
    drawnFor, drawnMap = name, map
    if not mapLayer then
        mapLayer = CreateFrame("Frame", nil, canvas)
        mapLayer:SetAllPoints(canvas)
        mapLayer:SetFrameStrata("HIGH")
    end
    Hide(mapDots)
    local list = (addonTable.Spawns.For(name) or {})[map]
    if not list then return end
    local w, h = canvas:GetWidth(), canvas:GetHeight()
    local size = math.max(8, w / 110)
    local n = 0
    for i = 1, #list - 1, 2 do
        n = n + 1
        local d = Dot(mapDots, n, mapLayer, size)
        d:ClearAllPoints()
        d:SetPoint("CENTER", mapLayer, "TOPLEFT", list[i] / 1000 * w, -list[i + 1] / 1000 * h)
        d:Show()
    end
end

local function MinimapDots(name)
    if not name or not (C_Minimap and C_Minimap.GetViewRadius) then
        Hide(miniDots)
        return
    end
    if pointsFor ~= name then
        pointsFor, points = name, {}
        for map, list in pairs(addonTable.Spawns.For(name) or {}) do
            for i = 1, #list - 1, 2 do
                local cont, x, y = World(map, list[i] / 1000, list[i + 1] / 1000)
                if cont then points[#points + 1] = { cont, x, y } end
            end
        end
    end
    local playerMap = C_Map.GetBestMapForUnit("player")
    local pos = playerMap and C_Map.GetPlayerMapPosition(playerMap, "player")
    local cont, px, py
    if pos then cont, px, py = World(playerMap, pos:GetXY()) end
    local radius = C_Minimap.GetViewRadius()
    if not cont or not radius or radius <= 0 then
        Hide(miniDots)
        return
    end
    local facing = GetCVar and GetCVar("rotateMinimap") == "1" and GetPlayerFacing and GetPlayerFacing()
    local half = Minimap:GetWidth() / 2
    local n = 0
    for _, p in ipairs(points) do
        if p[1] == cont then
            -- world x runs north, world y runs west
            local east, north = py - p[3], p[2] - px
            if facing then
                east, north = east * math.cos(facing) + north * math.sin(facing),
                    -east * math.sin(facing) + north * math.cos(facing)
            end
            if east * east + north * north < (radius * 0.92) ^ 2 then
                n = n + 1
                local d = Dot(miniDots, n, Minimap, 10)
                d:ClearAllPoints()
                d:SetPoint("CENTER", Minimap, "CENTER", east / radius * half, north / radius * half)
                d:Show()
            end
        end
    end
    Hide(miniDots, n + 1)
end

function HuntMap:Init()
    C_Timer.NewTicker(0.1, function()
        local name = DB().huntDots ~= false and addonTable.Hunt.Name() or nil
        WorldMapDots(name)
        MinimapDots(name)
    end)
end
