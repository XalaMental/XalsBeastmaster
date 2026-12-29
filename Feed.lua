-- Feed.lua
-- Xal's Beastmaster - the Feed buttons, on screen only when your pet needs food: one small icon for every food in
-- your bags that your pet eats (best first). Also buying ammo back up to the amount you set when you open a vendor
-- that sells it.
--
-- Feeding is protected, so each icon is a secure button running a macro (Feed Pet, then the food). They cannot be
-- set up, shown or hidden in a fight. Feed Pet is spell 6991 (the ID an installed Forever add-on uses).

local addonName, addonTable = ...
local Feed = addonTable.Feed

local FEED_PET = 6991
local STACK = 200
local SIZE = 30
local GAP = 4
local MAX_FOODS = 12

local bar
local foodType
local shownKey = ""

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

-- Every food in your bags that your pet eats, best first (highest item level), never one on the never-feed list.
-- { { id = itemID, level = itemLevel, count = how many you carry }, ... }
local function FoodList()
    local family = UnitCreatureFamily("pet")
    local eats = family and addonTable.Pet.Food(family)
    if not eats then return {} end
    local never = Feed.Never()
    local found, list = {}, {}
    for bag = 0, 4 do
        for slot = 1, C_Container.GetContainerNumSlots(bag) or 0 do
            local info = C_Container.GetContainerItemInfo(bag, slot)
            local id = info and info.itemID
            local kind = id and not found[id] and not never[id] and TypeOf(id)
            if kind and eats:find(kind, 1, true) then
                local level = select(4, C_Item.GetItemInfo(id)) or 0
                -- food far under the pet's level does nothing for it
                if (UnitLevel("pet") or 0) - level <= 30 then
                    found[id] = true
                    list[#list + 1] = { id = id, level = level, count = C_Item.GetItemCount(id) or 0 }
                end
            end
        end
    end
    table.sort(list, function(a, b)
        if a.level ~= b.level then return a.level > b.level end
        return a.id < b.id
    end)
    while #list > MAX_FOODS do list[#list] = nil end
    return list
end

-- ── The buttons ──────────────────────────────────────────────────
local function Place()
    local pos = DB().feedPos
    bar:ClearAllPoints()
    if pos and pos.point then
        bar:SetPoint(pos.point, UIParent, pos.relPoint, pos.x, pos.y)
    else
        bar:SetPoint("CENTER", UIParent, "CENTER", -250, 0)
    end
end

local function Button(i)
    local b = CreateFrame("Button", nil, bar, "SecureActionButtonTemplate")
    b:SetSize(SIZE, SIZE)
    b:RegisterForClicks("LeftButtonUp", "LeftButtonDown", "RightButtonUp")
    b:RegisterForDrag("LeftButton")
    b:SetAttribute("type1", "macro")
    addonTable.MenuArt.Edge(b)
    b.tex = b:CreateTexture(nil, "ARTWORK")
    b.tex:SetAllPoints()
    b.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.count = b:CreateFontString(nil, "OVERLAY", "NumberFontNormalSmall")
    b.count:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", -1, 2)
    b:SetScript("OnDragStart", function()
        if not InCombatLockdown() then bar:StartMoving() end
    end)
    b:SetScript("OnDragStop", function()
        bar:StopMovingOrSizing()
        local point, _, relPoint, x, y = bar:GetPoint()
        DB().feedPos = { point = point, relPoint = relPoint, x = x, y = y }
    end)
    b:SetScript("PostClick", function(self, button, down)
        if button == "RightButton" and not down and self.food then
            Feed.Never()[self.food] = true
        end
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        if self.food then GameTooltip:SetItemByID(self.food) end
        GameTooltip:AddLine("|cff999999Left click:|r feed it")
        GameTooltip:AddLine("|cff999999Right click:|r never feed this food")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    bar.buttons[i] = b
    return b
end

local function Build()
    local f = CreateFrame("Frame", "XalsBeastmasterFeed", UIParent)
    f:SetSize(SIZE, SIZE)
    f:SetFrameStrata("LOW")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f.buttons = {}
    bar = f
    addonTable.Positions.Add("feedPos", f)
    Place()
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
    local foods = Hungry() and IsPlayerSpell(FEED_PET) and FoodList()
    if not foods or #foods == 0 then
        if bar then bar:Hide() end
        shownKey = ""
        return
    end
    bar = bar or Build()

    local ids = {}
    for i, food in ipairs(foods) do ids[i] = food.id end
    local key = table.concat(ids, ",")
    if key ~= shownKey or not bar:IsShown() then
        shownKey = key
        local spell = C_Spell.GetSpellName and C_Spell.GetSpellName(FEED_PET) or "Feed Pet"
        bar:SetSize(#foods * SIZE + (#foods - 1) * GAP, SIZE)
        for i, food in ipairs(foods) do
            local b = bar.buttons[i] or Button(i)
            b.food = food.id
            b:SetAttribute("macrotext1", "/cast " .. spell .. "\n/use item:" .. food.id)
            b.tex:SetTexture(C_Item.GetItemIconByID(food.id))
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", bar, "TOPLEFT", (i - 1) * (SIZE + GAP), 0)
            b:Show()
        end
        for i = #foods + 1, #bar.buttons do bar.buttons[i]:Hide() end
        bar:Show()
    end
    for i, food in ipairs(foods) do
        bar.buttons[i].count:SetText(food.count > 1 and food.count or "")
    end
end

function Feed.ResetPosition()
    DB().feedPos = nil
    if bar and not InCombatLockdown() then Place() end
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

-- ── Better ammo at this vendor ───────────────────────────────────
local PROJECTILE = 6                                      -- item class: arrows and bullets

-- item level, the level needed to use it, class, subclass and icon; nil while the game is still loading the item
local function AmmoInfo(id)
    local name, _, _, power, needs, _, _, _, _, icon, _, class, subclass = C_Item.GetItemInfo(id)
    if not name then return nil end
    return { name = name, power = power or 0, needs = needs or 0, class = class, subclass = subclass, icon = icon }
end

local function BetterAmmo(secondTry)
    if DB().betterAmmo == false or InCombatLockdown() then return end
    local ammo = GetInventoryItemID("player", 0)
    if not ammo or not (GetMerchantNumItems and GetMerchantItemID and C_Item.GetItemInfo) then return end
    local mine = AmmoInfo(ammo)
    local loading = not mine
    local level = UnitLevel("player") or 1
    local best, bestID
    for i = 1, GetMerchantNumItems() do
        local id = GetMerchantItemID(i)
        local info = id and AmmoInfo(id)
        if id and not info then
            loading = true
        elseif info and mine and info.class == PROJECTILE and info.subclass == mine.subclass
            and info.needs <= level and info.power > mine.power
            and (not best or info.power > best.power) then
            best, bestID = info, id
        end
    end
    -- the first look at a vendor can come before the game knows the items: look once more
    if loading and not secondTry then
        C_Timer.After(1, function()
            local shop = _G["MerchantFrame"]
            if shop and shop:IsShown() then BetterAmmo(true) end
        end)
        return
    end
    -- nothing to say if you are already carrying it
    if not best or (C_Item.GetItemCount(bestID) or 0) > 0 then return end
    addonTable.NearAlert.Say(best.name, {}, "BETTER AMMO HERE",
        "Stronger than what you have equipped, and you can use it now.", best.icon)
end

local events = CreateFrame("Frame")
function Feed:Init()
    events:RegisterEvent("MERCHANT_SHOW")
    events:RegisterEvent("PLAYER_REGEN_DISABLED")
    events:SetScript("OnEvent", function(_, event)
        if event == "MERCHANT_SHOW" then
            Restock()
            BetterAmmo()
        elseif bar and bar:IsShown() then
            -- a secure button can still be hidden just as the fight starts
            bar:Hide()
        end
    end)
    C_Timer.NewTicker(1, Update)
end
