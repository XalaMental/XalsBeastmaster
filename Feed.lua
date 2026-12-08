-- Feed.lua
-- Xal's Beastmaster - the Feed button, on screen only when your pet needs food, and buying ammo back up to the
-- amount you set when you open a vendor that sells it.
--
-- Feeding is protected, so the button is a secure button running a macro (Feed Pet, then the food). It cannot be
-- set up, shown or hidden in a fight. Feed Pet is spell 6991 (the ID an installed Forever add-on uses).

local addonName, addonTable = ...
local Feed = addonTable.Feed

local FEED_PET = 6991
local STACK = 200
local SIZE = 44

local btn
local foodType

local function DB() return addonTable.Engine.GetDB() end

local function ItemName(id)
    return C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(id) or ("item " .. id)
end
Feed.ItemName = ItemName

-- ── Which food ───────────────────────────────────────────────────
function Feed.Never()
    DB().neverFeed = DB().neverFeed or {}
    return DB().neverFeed
end

local function TypeOf(id)
    if not foodType then
        foodType = {}
        for kind, ids in pairs(addonTable.FoodItems) do
            for one in ids:gmatch("%d+") do foodType[tonumber(one)] = kind end
        end
    end
    return foodType[id]
end

-- The best food in your bags that your pet eats: the highest item level, never one on the never-feed list.
local function BestFood()
    local family = UnitCreatureFamily("pet")
    local eats = family and addonTable.Pet.Food(family)
    if not eats then return nil end
    local never = Feed.Never()
    local best, bestLevel
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            local kind = id and not never[id] and TypeOf(id)
            if kind and eats:find(kind, 1, true) then
                local level = select(4, C_Item.GetItemInfo(id)) or 0
                -- food far under the pet's level does nothing for it
                if (UnitLevel("pet") or 0) - level <= 30 and (not best or level > bestLevel) then
                    best, bestLevel = id, level
                end
            end
        end
    end
    return best
end

-- ── The button ───────────────────────────────────────────────────
local function Place()
    local pos = DB().feedPos
    btn:ClearAllPoints()
    if pos and pos.point then
        btn:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        btn:SetPoint("CENTER", UIParent, "CENTER", -250, 0)
    end
end

local function Build()
    local f = CreateFrame("Button", "XalsBeastmasterFeed", UIParent, "SecureActionButtonTemplate")
    f:SetSize(SIZE, SIZE)
    f:SetFrameStrata("LOW")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:RegisterForClicks("LeftButtonUp", "LeftButtonDown", "RightButtonUp")
    f:RegisterForDrag("LeftButton")
    f:SetAttribute("type1", "macro")
    addonTable.MenuArt.Edge(f)
    addonTable.Positions.Add("feedPos", f)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetAllPoints()
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f:SetScript("OnDragStart", function(self)
        if not InCombatLockdown() then self:StartMoving() end
    end)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local point, _, relPoint, x, y = self:GetPoint()
        DB().feedPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    f:SetScript("PostClick", function(self, button, down)
        if button == "RightButton" and not down and self.food then
            Feed.Never()[self.food] = true
        end
    end)
    f:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText("Feed your pet", 0.91, 0.78, 0.47)
        if self.food then GameTooltip:AddLine(ItemName(self.food), 1, 1, 1) end
        GameTooltip:AddLine("|cff999999Left click:|r feed it")
        GameTooltip:AddLine("|cff999999Right click:|r never feed this food")
        GameTooltip:Show()
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:Hide()
    return f
end

local function Hungry()
    if DB().feedButton == false or not UnitExists("pet") or UnitIsDead("pet") then return false end
    local happiness = C_PetInfo and C_PetInfo.GetPetHappiness and C_PetInfo.GetPetHappiness()
    return happiness ~= nil and not (issecretvalue and issecretvalue(happiness)) and happiness < 3
end

local function Update()
    if InCombatLockdown() then return end
    local food = Hungry() and IsPlayerSpell(FEED_PET) and BestFood()
    if not food then
        if btn then btn:Hide() end
        return
    end
    if not btn then
        btn = Build()
        Place()
    end
    if btn.food ~= food or not btn:IsShown() then
        local spell = C_Spell.GetSpellName and C_Spell.GetSpellName(FEED_PET) or "Feed Pet"
        btn.food = food
        btn:SetAttribute("macrotext1", "/cast " .. spell .. "\n/use item:" .. food)
        btn.tex:SetTexture(C_Item.GetItemIconByID(food))
        btn:Show()
    end
end

function Feed.ResetPosition()
    DB().feedPos = nil
    if btn and not InCombatLockdown() then Place() end
end

-- ── Buying ammo ──────────────────────────────────────────────────
local function Restock()
    local want = tonumber(DB().ammoRestock) or 0
    local ammo = GetInventoryItemID("player", 0)
    if want <= 0 or not ammo or not (GetMerchantNumItems and BuyMerchantItem and GetMerchantItemID) then return end
    for i = 1, GetMerchantNumItems() do
        if GetMerchantItemID(i) == ammo then
            -- whole stacks only, never past the amount you set
            local stacks = math.floor((want - (C_Item.GetItemCount(ammo) or 0)) / STACK)
            if stacks > 0 then
                for _ = 1, stacks do BuyMerchantItem(i, STACK) end
                print("|cffb88c38Xal's Beastmaster|r: bought " .. stacks * STACK .. " " .. ItemName(ammo) .. ".")
            end
            return
        end
    end
end

local events = CreateFrame("Frame")
function Feed:Init()
    events:RegisterEvent("MERCHANT_SHOW")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent", function(_, event)
        if event == "MERCHANT_SHOW" then
            Restock()
        elseif btn and btn:IsShown() then
            -- a secure button can still be hidden just as the fight starts
            btn:Hide()
        end
    end)
    C_Timer.NewTicker(1, Update)
end
