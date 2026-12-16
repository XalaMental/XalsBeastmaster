-- PetBook.lua
-- Xal's Beastmaster - a small book beside the pet's unit frame while the pet has a skill rank you have not
-- learned yet, so you can see "still learning" without hovering the pet. Gone once you have learned it.
--
-- Which frame: EllesmereUI's pet frame (a global named EllesmereUIUnitFrames_Pet, read from
-- EllesmereUIUnitFrames' source) when it is there, otherwise the stock PetFrame. EllesmereUI can also put its
-- happiness (feed) face beside that frame (frame._petHappy); the book sits straight above the face. With no face
-- (the stock frame) it sits to the left of the pet's name.
-- Only reads and changes things out of a fight (the game hides some values in a fight).

local addonName, addonTable = ...
local PetBook = addonTable.PetBook
local PetData = addonTable.PetData

local SIZE = 18
local ART = "Interface\\Icons\\INV_Misc_Book_09"

local book
local need = {}

local function DB() return addonTable.Engine.GetDB() end

local function HostFrame()
    return _G["EllesmereUIUnitFrames_Pet"] or _G["PetFrame"]
end

-- Skills the active pet has at a rank you have not learned: { "Savage Rend 2", ... }, or nil when the game
-- cannot say what you know.
local function Compute()
    if not UnitExists("pet") then return nil end
    local snap = addonTable.Pet.Read()
    if not snap or not snap.abilities then return nil end
    local _, known = addonTable.Pet.Unlearned()
    if not known then return nil end
    local out = {}
    for skill, rank in pairs(snap.abilities) do
        if PetData.SPELLS[skill] then
            local highest = 0
            for r, k in pairs(known[skill] or {}) do
                if k and r > highest then highest = r end
            end
            if rank > highest then out[#out + 1] = skill .. " " .. rank end
        end
    end
    table.sort(out)
    return out
end

local function Build(host)
    local f = CreateFrame("Frame", "XalsBeastmasterPetBook", host)
    f:SetSize(SIZE, SIZE)
    f:SetFrameStrata(host:GetFrameStrata())
    f:SetFrameLevel(host:GetFrameLevel() + 30)
    f:EnableMouse(true)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.tex:SetTexture(ART)
    addonTable.MenuArt.Edge(f)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Still to learn from your pet", 1, 0.82, 0.3)
        for _, text in ipairs(need) do
            GameTooltip:AddLine(text, 1, 1, 1)
        end
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:Hide()
    return f
end

-- Straight above EllesmereUI's happiness (feed) face when it is showing. Otherwise (the stock frame, or no feed
-- face) to the left of the pet's name, which is where it was asked to sit.
local function Place(host)
    local face = host._petHappy
    book:ClearAllPoints()
    if face and face:IsShown() then
        book:SetPoint("BOTTOM", face, "TOP", 0, 3)
        return
    end
    local name = host.NameText or _G["PetName"] or (host.GetName and host:GetName() and _G[host:GetName() .. "Name"])
    if name then
        book:SetPoint("RIGHT", name, "LEFT", -3, 0)
    else
        book:SetPoint("RIGHT", host, "LEFT", -3, 0)
    end
end

function PetBook.Update()
    if InCombatLockdown() then return end
    local host = HostFrame()
    local list = DB().petBook ~= false and host and Compute()
    if not list or #list == 0 then
        if book then book:Hide() end
        return
    end
    need = list
    if not book then
        book = Build(host)
    elseif book:GetParent() ~= host then
        book:SetParent(host)
    end
    Place(host)
    book:Show()
end

local events = CreateFrame("Frame")
function PetBook:Init()
    events:RegisterEvent("UNIT_PET")
    events:RegisterEvent("SPELLS_CHANGED")
    events:RegisterEvent("PLAYER_ENTERING_WORLD")
    events:RegisterEvent("PLAYER_REGEN_ENABLED")
    local queued = false
    events:SetScript("OnEvent", function(_, event, unit)
        if event == "UNIT_PET" and unit ~= "player" then return end
        if queued then return end
        queued = true
        -- the pet and the spellbook take a moment to be readable after a summon or a login
        C_Timer.After(0.5, function()
            queued = false
            PetBook.Update()
        end)
    end)
    -- a quick catch-all, for the frame appearing late and for skills learned while the pet stays out
    C_Timer.After(6, function()
        PetBook.Update()
        C_Timer.NewTicker(1.5, PetBook.Update)
    end)
end

-- Called the moment a pet skill is learned (the "you have learned" message). The game updates its training
-- book a little later than the message, so it looks again a few times.
function PetBook.Learned()
    for _, delay in ipairs({ 0.3, 1, 2, 4 }) do
        C_Timer.After(delay, PetBook.Update)
    end
end
