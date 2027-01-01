-- TrainingMarks.lua
-- Xal's Beastmaster - a yellow "!" in the Beast Training window beside each skill your pet still needs: the best
-- rank its level allows that it does not have yet.
--
-- The window is Blizzard's CraftFrame (loaded on demand, and shared with Enchanting): rows Craft1, Craft2, ...,
-- each row's GetID() being the entry GetCraftInfo reads. Rows are only marked when the entry's name is a pet
-- skill, so other crafts are left alone.

local addonName, addonTable = ...
local PetData = addonTable.PetData

local ART = "Interface\\GossipFrame\\AvailableQuestIcon"
local marks, hooked = {}, false

local function Update()
    local frame, info = _G["CraftFrame"], _G["GetCraftInfo"]
    if not frame or not info then return end
    for _, mark in pairs(marks) do mark:Hide() end
    if addonTable.Engine.GetDB().trainMarks == false or not frame:IsShown() then return end
    local snap = UnitExists("pet") and addonTable.Pet.Read()
    if not snap or not snap.level then return end

    local rows, best = {}, {}
    for i = 1, (_G["CRAFTS_DISPLAYED"] or 8) do
        local row = _G["Craft" .. i]
        if row and row:IsShown() then
            local name, sub, kind, _, _, _, level = info(row:GetID())
            if name and PetData.SPELLS[name] and kind ~= "header" and kind ~= "used" then
                local rank = tonumber(sub and sub:match("%d+")) or 1
                if rank > (snap.abilities[name] or 0) and (level or 0) <= snap.level then
                    rows[#rows + 1] = { row = row, i = i, name = name, rank = rank }
                    if rank > (best[name] or 0) then best[name] = rank end
                end
            end
        end
    end

    for _, r in ipairs(rows) do
        if r.rank == best[r.name] then
            local mark = marks[r.i]
            if not mark then
                mark = r.row:CreateTexture(nil, "OVERLAY")
                mark:SetSize(14, 14)
                mark:SetTexture(ART)
                marks[r.i] = mark
            end
            local after = _G["Craft" .. r.i .. "SubText"]
            if not after or not after:IsShown() or (after:GetText() or "") == "" then
                after = _G["Craft" .. r.i .. "Text"]
            end
            mark:ClearAllPoints()
            if after then
                mark:SetPoint("LEFT", after, "RIGHT", 4, 0)
            else
                mark:SetPoint("RIGHT", r.row, "RIGHT", -40, 0)
            end
            mark:Show()
        end
    end
end

-- Called by the settings switch.
addonTable.TrainingMarks = { Update = Update }

local events = CreateFrame("Frame")
events:RegisterEvent("CRAFT_SHOW")
events:RegisterEvent("CRAFT_UPDATE")
events:SetScript("OnEvent", function()
    if not hooked and _G["CraftFrame_Update"] then
        hooked = true
        hooksecurefunc("CraftFrame_Update", Update)   -- scrolling and folding redraw the rows
    end
    -- the window fills its rows after the event, and the pet's spellbook lags a little after training
    C_Timer.After(0.1, Update)
    C_Timer.After(1, Update)
end)
