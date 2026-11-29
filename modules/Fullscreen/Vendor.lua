







local ThugUI = _G.ThugUI
local FS = ThugUI.Fullscreen
local V = { id = "vendor", title = "Vendor", regions = { "vendor" } }
FS.Vendor = V

local HIGH_PRICE = 1500000
local ROW_GAP = 4
local TAB_SPECS = {
    goods = { key = "goods", name = "Goods", file = "Interface\\GossipFrame\\VendorGossipIcon" },
    buyback = { key = "buyback", name = "Buyback", file = "Interface\\MerchantFrame\\UI-BuyBack-Icon" },
}

local function Log(message, ...)
    if ThugUI.Diagnostics then ThugUI.Diagnostics:Log("VENDOR", message, ...) end
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return false, "absent" end
    return pcall(fn, ...)
end

local function Combat()
    return InCombatLockdown() or (FS.Actions and FS.Actions.combatSoon) or false
end

local function Money(value)
    local fn = _G.GetMoneyString or _G.GetCoinTextureString
    local ok, text = Call(fn, value or 0)
    return ok and text or tostring(value or 0)
end

local function MaxBag()
    return _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
end

local function ItemData(query)
    local ok, name, link, quality, _, _, _, _, maxStack, equipLoc, texture, sellPrice =
        Call(C_Item and C_Item.GetItemInfo, query)
    if not ok then return nil end
    return {
        name = name, link = link, quality = quality, maxStack = tonumber(maxStack) or 1,
        equipLoc = equipLoc, texture = texture, sellPrice = tonumber(sellPrice) or 0,
    }
end

local function CostText(item, quantity, iconSize)
    
    
    iconSize = math.floor(iconSize or 16)
    local stack = math.max(1, tonumber(item.stackCount) or 1)
    local factor = (tonumber(quantity) or stack) / stack
    local out = {}
    if (item.price or 0) > 0 then out[#out + 1] = Money(math.floor(item.price * factor + 0.5)) end
    for _, cost in ipairs(item.costs or {}) do
        local amount = cost.amount * factor
        if amount == math.floor(amount) then amount = math.floor(amount) end
        out[#out + 1] = "|T" .. tostring(cost.texture or 0) .. ":" .. iconSize .. ":" .. iconSize .. ":0:0|t " .. tostring(amount)
            .. (cost.currencyName and (" " .. cost.currencyName) or "")
    end
    return #out > 0 and table.concat(out, "  ") or "Free"
end

function V:Available()
    local available = type(_G.C_MerchantFrame) == "table"
        and type(_G.C_MerchantFrame.GetItemInfo) == "function"
        and type(_G.GetMerchantNumItems) == "function"
    if not available and not self.missingLogged then
        self.missingLogged = true
        Log("C_MerchantFrame is unavailable; Blizzard vendor left alone")
    end
    return available
end

local function NewRow(parent)
    local row = CreateFrame("Frame", nil, parent, "BackdropTemplate")
    row:SetBackdrop({ bgFile = "Interface\\Buttons\\WHITE8X8", edgeFile = "Interface\\Buttons\\WHITE8X8", edgeSize = 2 })
    row:SetBackdropColor(0, 0, 0, 0.6)
    row:SetBackdropBorderColor(0.3, 0.3, 0.3, 1)
    
    row.isListRow = true
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    row.count = row:CreateFontString(nil, "OVERLAY", "NumberFontNormal")
    row.count:SetJustifyH("RIGHT")
    row.name = row:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    row.name:SetJustifyH("LEFT"); row.name:SetWordWrap(false)
    row.price = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.price:SetJustifyH("RIGHT"); row.price:SetWordWrap(false)
    row.stock = row:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
    row.stock:SetJustifyH("RIGHT"); row.stock:SetWordWrap(false)
    row:Hide()
    return row
end

function V:Build(column)
    if self.frame then return end
    self.frame = CreateFrame("Frame", nil, column)
    self.frame:SetAllPoints(column)
    self.title = self.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self.glyphs = FS.TabGlyphs(self.frame)
    self.tabs = {
        goods = FS.NewIconTab(self.frame, TAB_SPECS.goods),
        buyback = FS.NewIconTab(self.frame, TAB_SPECS.buyback),
    }
    self.rows, self.entries = {}, {}
    self.scroll = { offset = 0, rows = 1, cols = 1 }
    self.activeTab = "goods"
    self.frame:Hide()
end

function V:Layout(width, height, size)
    if not self.frame then return end
    self.width, self.height, self.size = width, height, size
    local head, tabFont = FS:HeadFont("vendor"), FS:TabFont("vendor")
    self.title:SetFont(STANDARD_TEXT_FONT, head)
    self.title:ClearAllPoints()
    if not (FS.Framed() and FS:TitleOnPlate(self.title, "left", head)) then
        self.title:SetPoint("TOPLEFT", self.frame, "TOPLEFT")
        FS.FitWidth(self.title, width)
    end
    local titleH = FS.HeaderHeight(size, FS.Framed() and FS:PanelHead("left") or head)
    local tabH = FS.TabHeight(size, tabFont)
    self.tabFont = tabFont
    self.tabFirst, self.tabLast = FS.PlaceTabGlyphs(self.glyphs, self.frame, width, titleH, tabH, tabFont)
    for _, tab in pairs(self.tabs) do tab.y, tab.h = titleH, tabH end
    self.top = titleH + tabH + 6
    local innerH = math.max(1, height - self.top)
    
    
    self.rowH = FS:RowHeight("vendor", math.min(58, math.floor(innerH / 7)), 2 * size + 14)
    self.scroll.rows = math.max(1, math.floor((innerH + ROW_GAP) / (self.rowH + ROW_GAP)))
end

function V:Costs(index)
    local out = {}
    local ok, n = Call(_G.GetMerchantItemCostInfo, index)
    for i = 1, ok and (tonumber(n) or 0) or 0 do
        local got, texture, amount, link, currencyName = Call(_G.GetMerchantItemCostItem, index, i)
        if got and texture and amount then
            local data = link and ItemData(link)
            out[#out + 1] = {
                texture = texture, amount = tonumber(amount) or 0, link = link,
                currencyName = currencyName, quality = data and data.quality,
            }
        end
    end
    return out
end

function V:CollectGoods()
    local out = {}
    local ok, count = Call(_G.GetMerchantNumItems)
    for index = 1, ok and (tonumber(count) or 0) or 0 do
        local got, info = Call(C_MerchantFrame.GetItemInfo, index)
        if got and type(info) == "table" then
            if info.currencyID and _G.CurrencyContainerUtil and _G.CurrencyContainerUtil.GetCurrencyContainerInfo then
                local okCurrency, name, texture, available = Call(_G.CurrencyContainerUtil.GetCurrencyContainerInfo,
                    info.currencyID, info.numAvailable, info.name, info.texture, nil)
                if okCurrency then info.name, info.texture, info.numAvailable = name, texture, available end
            end
            local _, link = Call(_G.GetMerchantItemLink, index)
            local _, itemID = Call(_G.GetMerchantItemID, index)
            local _, max = Call(_G.GetMerchantItemMaxStack, index)
            local _, affordable = Call(_G.CanAffordMerchantItem, index)
            local itemData = ItemData(link or itemID)
            out[#out + 1] = {
                kind = "vendor", merchantIndex = index, itemID = itemID, link = link,
                name = info.name, iconFileID = info.texture, price = tonumber(info.price) or 0,
                stackCount = tonumber(info.stackCount) or 1, numAvailable = tonumber(info.numAvailable) or -1,
                isPurchasable = info.isPurchasable ~= false, isUsable = info.isUsable ~= false,
                hasExtendedCost = info.hasExtendedCost and true or false, currencyID = info.currencyID,
                spellID = info.spellID,
                maxPurchase = tonumber(max) or 1, costs = self:Costs(index), canAfford = affordable ~= false,
                quality = itemData and itemData.quality, equipLoc = itemData and itemData.equipLoc,
                itemMax = itemData and itemData.maxStack or 1,
            }
        end
    end
    return out
end

function V:CollectBuyback()
    local out = {}
    local ok, count = Call(_G.GetNumBuybackItems)
    for index = 1, ok and (tonumber(count) or 0) or 0 do
        local got, name, texture, price, quantity, available, usable, bound = Call(_G.GetBuybackItemInfo, index)
        if got and name then
            local _, link = Call(_G.GetBuybackItemLink, index)
            local data = ItemData(link)
            out[#out + 1] = {
                kind = "buyback", buybackIndex = index, link = link, name = name,
                iconFileID = texture, price = tonumber(price) or 0, stackCount = tonumber(quantity) or 1,
                numAvailable = tonumber(available) or -1, isUsable = usable ~= false, isBound = bound and true or false,
                quality = data and data.quality, itemID = link and tonumber(link:match("item:(%d+)")) or nil,
                itemMax = data and data.maxStack or 1, equipLoc = data and data.equipLoc,
            }
        end
    end
    return out
end

function V:JunkList()
    local list, value = {}, 0
    local poor = Enum and Enum.ItemQuality and Enum.ItemQuality.Poor or 0
    for _, item in ipairs(FS.Bags and FS.Bags.items and FS.Bags.items.junk or {}) do
        local got, info = Call(C_Container and C_Container.GetContainerItemInfo, item.bag, item.slot)
        if got and info and info.itemID == item.itemID and info.quality == poor and not info.hasNoValue
            and not info.isLocked and not (ThugUI.Automation and ThugUI.Automation:IsBlacklisted(info.itemName or item.name)) then
            list[#list + 1] = { bag = item.bag, slot = item.slot, name = info.itemName or item.name }
            local data = ItemData(info.hyperlink or info.itemID)
            value = value + (data and data.sellPrice or 0) * (tonumber(info.stackCount) or 1)
        end
    end
    return list, value
end

function V:RepairItem()
    local okCan, can = Call(_G.CanMerchantRepair)
    if not okCan or not can then return nil end
    local ok, cost, canRepair = Call(_G.GetRepairAllCost)
    if not ok or not canRepair or not cost or cost <= 0 then return nil end
    return { kind = "vendorrepair", name = "Repair all", cost = cost, iconFileID = "Interface\\Icons\\Trade_BlackSmithing" }
end

function V:Collect()
    self.goods, self.buyback = self:CollectGoods(), self:CollectBuyback()
    self.junk, self.junkValue = self:JunkList()
    self.repair = self:RepairItem()
end

function V:List()
    if self.activeTab == "buyback" then return self.buyback or {} end
    local out = {}
    if self.repair then out[#out + 1] = self.repair end
    if #(self.junk or {}) > 0 then
        out[#out + 1] = { kind = "vendorjunk", name = "Sell all junk", count = #self.junk,
            value = self.junkValue, iconFileID = "Interface\\Icons\\INV_Misc_Coin_01" }
    end
    for _, item in ipairs(self.goods or {}) do out[#out + 1] = item end
    return out
end

function V:PaintRow(row, item, index)
    local h, icon = self.rowH, self.rowH - 8
    row:ClearAllPoints(); row:SetPoint("TOPLEFT", self.frame, "TOPLEFT", 0, -(self.top + (index - 1) * (h + ROW_GAP)))
    row:SetSize(self.width, h)
    row.icon:ClearAllPoints(); row.icon:SetPoint("LEFT", row, "LEFT", 4, 0); row.icon:SetSize(icon, icon)
    row.icon:SetTexture(item.iconFileID)
    row.count:SetFont(STANDARD_TEXT_FONT, math.max(12, (self.size or 12) - 2), "OUTLINE")
    row.count:ClearAllPoints(); row.count:SetPoint("BOTTOMRIGHT", row.icon, "BOTTOMRIGHT", -2, 2)
    row.count:SetText((item.stackCount or item.count or 0) > 1 and tostring(item.stackCount or item.count) or "")
    local size = self.size or 12
    local lift = math.floor(size / 2 + 2)
    local price = ""
    if item.kind == "vendor" then price = CostText(item, item.stackCount, size)
    elseif item.kind == "buyback" then price = Money(item.price)
    elseif item.kind == "vendorrepair" then price = Money(item.cost)
    elseif item.kind == "vendorjunk" then price = Money(item.value) end
    
    
    
    row.price:SetFont(STANDARD_TEXT_FONT, size)
    row.price:SetWidth(0)
    row.price:SetText(price)
    local priceW = math.min(math.floor(self.width / 2), math.ceil(row.price:GetStringWidth() or 0))
    row.price:ClearAllPoints(); row.price:SetPoint("RIGHT", row, "RIGHT", -6, lift); row.price:SetWidth(priceW)
    row.name:ClearAllPoints(); row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, lift)
    row.name:SetPoint("RIGHT", row, "RIGHT", -(priceW + 16), lift)
    row.name:SetFont(STANDARD_TEXT_FONT, size)
    row.name:SetText(item.name or "Loading...")
    row.name:SetTextColor((item.isUsable == false) and 1 or 1, (item.isUsable == false) and 0 or 1,
        (item.isUsable == false) and 0 or 1)
    local money = type(_G.GetMoney) == "function" and GetMoney() or 0
    local affordable = (item.kind == "vendor" and item.canAfford)
        or (item.kind == "buyback" and money >= (item.price or 0))
        or (item.kind == "vendorrepair" and money >= (item.cost or 0))
        or item.kind == "vendorjunk"
    row.price:SetTextColor(affordable and 1 or .5, affordable and 1 or .5, affordable and 1 or .5)
    row.stock:SetFont(STANDARD_TEXT_FONT, math.max(10, size - 2))
    row.stock:ClearAllPoints(); row.stock:SetPoint("LEFT", row.icon, "RIGHT", 8, -lift); row.stock:SetPoint("RIGHT", row, "RIGHT", -6, -lift)
    row.stock:SetJustifyH("LEFT")
    row.stock:SetText(item.numAvailable and item.numAvailable >= 0 and (tostring(item.numAvailable) .. " available") or "")
    row.item = item; row:Show()
end

function V:Render()
    local first = self.scroll.offset + 1
    local last = math.min(#self.entries, first + self.scroll.rows - 1)
    for i = #self.rows + 1, math.max(0, last - first + 1) do self.rows[i] = NewRow(self.frame) end
    for _, entry in ipairs(self.entries) do entry.cell = nil end
    local shown = 0
    for i = first, last do
        shown = shown + 1
        local row = self.rows[shown]
        self:PaintRow(row, self.entries[i].item, shown)
        self.entries[i].cell = row
    end
    for i = shown + 1, #self.rows do self.rows[i]:Hide(); self.rows[i].item = nil end
end

function V:Refresh()
    if not self.frame or not FS:VendorActive() then return end
    self.frame:Show(); self:Collect()
    local order = { "goods", "buyback" }
    local counts = { goods = #self.goods, buyback = #self.buyback }
    for _, key in ipairs(order) do
        local tab = self.tabs[key]; tab.active = key == self.activeTab
        FS.PaintIconTab(tab, tab.active, counts[key], self.tabFont or 8)
        tab:SetAlpha(tab.active and 1 or (counts[key] == 0 and .35 or .65)); tab:Show()
    end
    FS.LayoutIconTabs(order, self.tabs, self.tabFirst or 0, self.tabLast or self.width, FS.GAP, self.tabFont or 8)
    local _, npc = Call(_G.UnitName, "npc")
    local _, gold = Call(_G.GetMoney)
    self.title:SetText((npc or "Vendor") .. "  " .. Money(gold or 0))
    self.entries = {}
    for i, item in ipairs(self:List()) do self.entries[i] = { item = item } end
    FS.Scroll.Clamp(self.scroll, #self.entries)
    self:Render()
end

function V:Focusables()
    return self.entries or {}
end

function V:NextTab(delta)
    self.activeTab = self.activeTab == "goods" and "buyback" or "goods"
    self.scroll.offset = 0
    if FS:CurrentRegion() == "vendor" then FS.focusIndex = 1 end
    self:Refresh(); FS:RestoreFocus("vendor"); FS:Refocus()
end

function V:Describe(item)
    local fn, index
    if item.kind == "vendor" then fn, index = C_TooltipInfo and C_TooltipInfo.GetMerchantItem, item.merchantIndex
    elseif item.kind == "buyback" then fn, index = C_TooltipInfo and C_TooltipInfo.GetBuybackItem, item.buybackIndex end
    if fn then
        local ok, data = Call(fn, index)
        if ok and data and data.lines then return item.name, data.lines end
    end
    if item.kind == "vendorrepair" then return item.name, { { leftText = item.name }, { leftText = Money(item.cost) } } end
    if item.kind == "vendorjunk" then return item.name, { { leftText = item.name },
        { leftText = tostring(item.count) .. " items, " .. Money(item.value) } } end
    return item.name or "Vendor", { { leftText = item.name or "Loading..." } }
end

function V:BagCapacity(item)
    
    if not item.itemID then return (item.currencyID or item.spellID) and math.huge or 0 end
    local maxStack = math.max(1, tonumber(item.itemMax) or 1)
    local room = 0
    for bag = 0, MaxBag() do
        local okSlots, slots = Call(C_Container and C_Container.GetContainerNumSlots, bag)
        local okFamily, _, family = Call(C_Container and C_Container.GetContainerNumFreeSlots, bag)
        if okSlots and FS.Actions.FamilyFits(item, okFamily and family or nil) then
            for slot = 1, tonumber(slots) or 0 do
                local ok, info = Call(C_Container.GetContainerItemInfo, bag, slot)
                if ok and not info then room = room + maxStack
                elseif ok and info.itemID == item.itemID then room = room + math.max(0, maxStack - (tonumber(info.stackCount) or 1)) end
            end
        end
    end
    return room
end

function V:MaxBuy(item)
    if not item or item.kind ~= "vendor" then return 0 end
    local max = math.max(1, tonumber(item.maxPurchase) or 1)
    local stack = math.max(1, tonumber(item.stackCount) or 1)
    if item.price > 0 then max = math.min(max, math.floor((GetMoney() or 0) / (item.price / stack))) end
    for _, cost in ipairs(item.costs or {}) do
        if cost.link and not cost.currencyName and cost.amount > 0 and C_Item and C_Item.GetItemCount then
            local ok, count = Call(C_Item.GetItemCount, cost.link, false, false, true)
            if ok then max = math.min(max, math.floor((tonumber(count) or 0) / (cost.amount / stack))) end
        end
    end
    if item.numAvailable and item.numAvailable >= 0 then max = math.min(max, item.numAvailable) end
    max = math.min(max, self:BagCapacity(item))
    return math.max(0, math.floor(max))
end

function V:BuyRefusal(item, quantity)
    if Combat() then return "You can't buy in combat" end
    local busy = FS.Actions.Busy(); if busy then return busy end
    
    
    self.goods = self:CollectGoods()
    local current = self.goods[item.merchantIndex]
    if not current or current.itemID ~= item.itemID or current.currencyID ~= item.currencyID
        or current.spellID ~= item.spellID then return "That item changed" end
    if not current.isPurchasable then return "That item can't be purchased" end
    if current.numAvailable == 0 then return "That item is sold out" end
    if not current.canAfford then return "You can't afford that" end
    local withoutRoom = self:MaxBuy(current)
    if withoutRoom < quantity then
        if self:BagCapacity(current) < quantity then return "No room in your bags" end
        return "You can't afford that"
    end
    return nil, current
end

function V:NeedsBuyConfirm(item, quantity)
    local stack = math.max(1, item.stackCount or 1)
    if item.price * (quantity / stack) >= HIGH_PRICE then return true end
    local maxQuality, currency = 0, false
    for _, cost in ipairs(item.costs or {}) do
        if cost.currencyName then currency = true
        elseif type(cost.quality) == "number" then maxQuality = math.max(maxQuality, cost.quality) end
    end
    local uncommon = Enum and Enum.ItemQuality and Enum.ItemQuality.Uncommon or 2
    return currency or maxQuality > uncommon
end

function V:DoBuy(item, quantity)
    local why = self:BuyRefusal(item, quantity)
    if why then FS:Message(why); return false end
    self:WatchAction()
    local ok, err = Call(_G.BuyMerchantItem, item.merchantIndex, quantity)
    if not self.loggedBuy then self.loggedBuy = true; Log("first buy result=%s index=%s amount=%s", tostring(ok), tostring(item.merchantIndex), tostring(quantity)) end
    if not ok then Log("buy refused: %s", tostring(err)); FS:Message("The game refused that purchase") end
    return ok
end

function V:ConfirmBuy(item, quantity)
    FS.Actions:ShowPanel({ id = "vendorconfirm", title = item.name or "Buy", text = "Buy " .. tostring(quantity)
        .. " x " .. tostring(item.name or "item") .. " for " .. CostText(item, quantity) .. "?", rows = {
        { id = "buy", label = "Buy", run = function() FS.Actions:ClosePanel(); V:DoBuy(item, quantity) end },
        { id = "cancel", label = _G.CANCEL or "Cancel", run = function() FS.Actions:ClosePanel() end },
    }, row = 2, onBack = function() FS.Actions:ClosePanel() end })
end

function V:Buy(item, quantity)
    quantity = quantity or item.stackCount or 1
    local why, live = self:BuyRefusal(item, quantity)
    if why then FS:Message(why); return false end
    
    if self:NeedsBuyConfirm(live, quantity) then self:ConfirmBuy(live, quantity); return true end
    return self:DoBuy(live, quantity)
end

function V:AdjustAmount(delta)
    local p = FS.Actions.panel
    if not (p and p.id == "vendoramount" and p.vendorItem) then return end
    
    
    if p.step > 1 and (delta == 1 or delta == -1) then delta = delta * p.step end
    p.amount = math.max(p.step, math.min(p.maximum, p.amount + delta))
    p.rows[1].label = "<  " .. p.amount .. " / " .. p.maximum .. "  >"
    FS:Refocus()
end

function V:PromptAmount(item)
    local step = math.max(1, item.stackCount or 1)
    local max = self:MaxBuy(item)
    max = math.floor(max / step) * step
    if max <= step then return self:Buy(item, step) end
    local row = { id = "amount", label = "<  " .. step .. " / " .. max .. "  >", legend = "Buy" }
    FS.Actions:ShowPanel({ id = "vendoramount", title = item.name or "Buy amount",
        text = "Choose how many to buy", rows = { row }, row = 1,
        onBack = function() FS.Actions:ClosePanel() end })
    local p = FS.Actions.panel
    p.vendorItem, p.amount, p.maximum, p.step = item, step, max, step
    row.run = function() local amount = p.amount; FS.Actions:ClosePanel(); V:Buy(item, amount) end
end

function V:Buyback(item)
    if Combat() then FS:Message("You can't buy back in combat"); return false end
    local busy = FS.Actions.Busy(); if busy then FS:Message(busy); return false end
    if (GetMoney() or 0) < item.price then FS:Message("You can't afford that"); return false end
    if self:BagCapacity(item) < (item.stackCount or 1) then FS:Message("No room in your bags"); return false end
    self:WatchAction()
    local ok, err = Call(_G.BuybackItem, item.buybackIndex)
    if not self.loggedBuyback then self.loggedBuyback = true; Log("first buyback result=%s index=%s", tostring(ok), tostring(item.buybackIndex)) end
    if not ok then Log("buyback refused: %s", tostring(err)); FS:Message("The game refused that buyback") end
    return ok
end

function V:Repair(item)
    if Combat() then FS:Message("You can't repair in combat"); return false end
    local busy = FS.Actions.Busy(); if busy then FS:Message(busy); return false end
    local live = self:RepairItem()
    if not live then FS:Message("Nothing needs repair"); return false end
    if (GetMoney() or 0) < live.cost then FS:Message("You can't afford that repair"); return false end
    self:WatchAction()
    local ok, err = Call(_G.RepairAllItems)
    if not ok then Log("repair refused: %s", tostring(err)); FS:Message("The game refused that repair") end
    self:Refresh(); return ok
end

function V:PromptJunk()
    local list, value = self:JunkList()
    if #list == 0 then FS:Message("There is no junk to sell"); return false end
    FS.Actions:ShowPanel({ id = "vendorjunk", title = "Sell all junk",
        text = "Sell " .. #list .. " junk items for " .. Money(value) .. "?", rows = {
        { id = "sell", label = "Sell", run = function() V:SellJunk() end },
        { id = "cancel", label = _G.CANCEL or "Cancel", run = function() FS.Actions:ClosePanel() end },
    }, row = 2, onBack = function() FS.Actions:ClosePanel() end })
    return true
end

function V:SellJunk()
    FS.Actions:ClosePanel()
    if Combat() then FS:Message("You can't sell in combat"); return false end
    
    
    local list = self:JunkList()
    if #list == 0 then FS:Message("There is no junk to sell"); return false end
    if not (ThugUI.Automation and ThugUI.Automation.StartSellList) then FS:Message("Junk selling is unavailable"); return false end
    self:WatchAction()
    local started = ThugUI.Automation:StartSellList(list, function(count)
        if not V.loggedSell then V.loggedSell = true; Log("first sell result=true batch=%s", tostring(count)) end
        Log("sell all junk result=%s", tostring(count)); FS:Message("Sold " .. tostring(count) .. " junk items")
        if FS:VendorActive() then FS:ScheduleRefresh() end
    end)
    if not started then FS:Message("A junk sale is already in progress") end
    return started
end

function V:SellState(item)
    if Combat() then return nil, "You can't sell in combat" end
    local busy = FS.Actions.Busy(); if busy then return nil, busy end
    local ok, info = Call(C_Container and C_Container.GetContainerItemInfo, item.bag, item.slot)
    if not ok or not info or info.itemID ~= item.itemID then return nil, "That item moved" end
    if info.isLocked then return nil, "This item is busy" end
    if info.hasNoValue then return nil, "This item can't be sold" end
    local bound = info.isBound and true or false
    if not bound and ItemLocation and ItemLocation.CreateFromBagAndSlot and C_Item and C_Item.IsBound then
        local okLoc, loc = Call(ItemLocation.CreateFromBagAndSlot, ItemLocation, item.bag, item.slot)
        if okLoc then
            local okBound, value = Call(C_Item.IsBound, loc)
            if okBound then bound = value and true or false end
        end
    end
    local refundable = false
    local got, purchase = Call(C_Container and C_Container.GetContainerItemPurchaseInfo, item.bag, item.slot, false)
    if got then
        if type(purchase) == "table" then refundable = (tonumber(purchase.refundSeconds) or 0) > 0
        elseif type(purchase) == "number" then refundable = purchase > 0 end
    end
    return info, nil, { bound = bound, refundable = refundable, quality = info.quality }
end

function V:DoSell(item)
    local info, why = self:SellState(item)
    if not info then FS:Message(why); return false end
    self:WatchAction()
    local ok, err = Call(C_Container.UseContainerItem, item.bag, item.slot)
    if not self.loggedSell then self.loggedSell = true; Log("first sell result=%s bag=%s slot=%s", tostring(ok), tostring(item.bag), tostring(item.slot)) end
    if not ok then Log("sell refused: %s", tostring(err)); FS:Message("The game refused that sale") end
    return ok
end

function V:Sell(item, backToMenu)
    local info, why, flags = self:SellState(item)
    if not info then FS:Message(why); return false end
    local rare = Enum and Enum.ItemQuality and Enum.ItemQuality.Rare or 3
    local reasons = {}
    if type(flags.quality) == "number" and flags.quality >= rare then reasons[#reasons + 1] = "It is Rare or better." end
    if flags.bound then reasons[#reasons + 1] = "It is bound to you." end
    if flags.refundable then reasons[#reasons + 1] = "Its refund will be lost." end
    if #reasons == 0 then return self:DoSell(item) end
    local cancel = backToMenu and function() FS.Actions:BackToMenu() end or function() FS.Actions:ClosePanel() end
    FS.Actions:ShowPanel({ id = "vendorsell", title = item.name or info.itemName or "Sell item",
        text = table.concat(reasons, " ") .. " Sell it?", rows = {
        { id = "sell", label = "Sell", color = "red", run = function() FS.Actions:ClosePanel(); V:DoSell(item) end },
        { id = "cancel", label = _G.CANCEL or "Cancel", run = cancel },
    }, row = 2, onBack = cancel })
    return true
end

function V:WatchAction()
    FS.WatchAddonAction(self, "actionWatch", "actionWatching", "actionToken", function(event, func)
        Log("action TAINT %s %s", tostring(event), tostring(func))
    end)
end

function V:Open()
    if not self:Available() or not FS:Active() or not FS:Cfg().vendor or Combat() then return end
    self.wasOpen = FS.UI and FS.UI.frame and FS.UI.frame:IsShown() or false
    if FS.bankOpen and FS.Bank then FS.Bank:Leave("vendor opened") end
    FS.vendorOpen, FS.leftPluginClosed = true, nil
    FS.Actions:Disarm(true); FS.Actions:DisarmTarget(); FS.Actions:DisarmStop()
    if self.frame then self.frame:Show() end
    self:Collect()
    local repair = self.repair and self.repair.cost or 0
    Log("opened goods=%s buyback=%s repair=%s", tostring(#self.goods), tostring(#self.buyback), tostring(repair))
    if self.wasOpen then
        FS.Character.frame:Hide(); if FS.Bank and FS.Bank.frame then FS.Bank.frame:Hide() end
        FS:Refresh()
        local region, focus = FS:ColumnLanding("right")
        if region then FS.regionIndex, FS.focusIndex = region, focus; FS:FocusChanged() end
    else
        FS:Evaluate()
    end
end

function V:Leave(reason)
    if not FS.vendorOpen then return end
    FS.vendorOpen = nil
    if self.frame then self.frame:Hide() end
    if FS.Bags and FS.Bags.activeTab == "armor" then FS.Bags.activeTab = "inventory" end
    Log("closed: %s", tostring(reason or "interaction ended"))
end

function V:Close()
    local returnToCharacter = self.wasOpen and FS.frame and FS.frame:IsShown()
    if FS.Actions and FS.Actions.panel then FS.Actions:ClosePanel() end
    self:Leave("interaction ended"); self.wasOpen = nil
    if returnToCharacter then
        FS.Character.frame:Show(); FS:Refresh()
        local region, focus = FS:ColumnLanding("left")
        if region then FS.regionIndex, FS.focusIndex = region, focus; FS:FocusChanged() end
    else FS:Close(false) end
    if FS.Layout then FS:Layout() end
end
