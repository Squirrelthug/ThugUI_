







local ThugUI = _G.ThugUI
local FS = ThugUI.Fullscreen
local B = { id = "bank", title = "Bank", regions = { "bank" } }
FS.Bank = B

local CHARACTER_TABS = { "bank", "armor", "quest" }
local TAB_SPECS = {
    bank = { key = "bank", name = "Bank", file = "Interface\\Minimap\\Tracking\\Banker" },
    armor = { key = "armor", name = "Armor", atlas = "bags-icon-equipment" },
    quest = { key = "quest", name = "Quest", atlas = "QuestNormal", file = _G.TEXTURE_ITEM_QUEST_BANG },
    account = { key = "account", name = "Account", file = "Interface\\Buttons\\Button-Backpack-Up" },
    quick = { key = "quick", name = "Quick Access", atlas = FS.QuickAccess.icon.atlas,
        file = FS.QuickAccess.icon.fallback, text = FS.QuickAccess.icon.text },
}

local function Log(message, ...)
    if ThugUI.Diagnostics then ThugUI.Diagnostics:Log("BANK", message, ...) end
end

local function Combat()
    return InCombatLockdown() or (FS.Actions and FS.Actions.combatSoon) or false
end

local function Enums()
    local e = _G.Enum and _G.Enum.BankType
    return e and e.Character, e and e.Account
end

local function Call(fn, ...)
    if type(fn) ~= "function" then return false, "absent" end
    return pcall(fn, ...)
end

local function BankAPI()
    local c, a = Enums()
    return c ~= nil and _G.C_Bank and type(_G.C_Bank.FetchPurchasedBankTabIDs) == "function"
        and type(_G.C_Bank.CanViewBank) == "function" and type(_G.C_Bank.CanUseBank) == "function"
end

local function CanView(bankType)
    local ok, value = Call(C_Bank and C_Bank.CanViewBank, bankType)
    return ok and value and true or false
end

local function TabIDs(bankType)
    local ok, ids = Call(C_Bank and C_Bank.FetchPurchasedBankTabIDs, bankType)
    return ok and type(ids) == "table" and ids or {}
end

local function ItemInfo(bag, slot)
    local ok, info = Call(C_Container and C_Container.GetContainerItemInfo, bag, slot)
    return ok and info or nil
end

local function ItemMax(item)
    if item and type(item.maxStack) == "number" then return item.maxStack end
    if item and item.itemID and C_Item and C_Item.GetItemInfo then
        local ok, _, _, _, _, _, _, _, max = pcall(C_Item.GetItemInfo, item.itemID)
        if ok and type(max) == "number" then return max end
    end
    return 1
end

local function Money(cost)
    if type(_G.GetMoneyString) == "function" then
        local ok, text = pcall(_G.GetMoneyString, cost or 0)
        if ok and text then return text end
    end
    if type(_G.GetCoinTextureString) == "function" then
        local ok, text = pcall(_G.GetCoinTextureString, cost or 0)
        if ok and text then return text end
    end
    return tostring(cost or 0)
end













local EMPTY_BAG_FILE = "Interface\\Icons\\INV_Misc_Bag_08"
local LOCKED_FILE = "Interface\\Buttons\\LockButton-Locked-Up"
local ATLAS_LOCKED, ATLAS_EMPTY = "bankslot-icon-lock", "bank-frame-bag-slot-bg"

local MSG_COMBAT = "You can't change bank bags in combat"
local MSG_REFUSED = "The game refused that"

local function MaxTabs(bankType)
    local ok, n = Call(C_Bank and C_Bank.FetchMaxNumBankTabs, bankType)
    return ok and tonumber(n) or 0
end

local function PurchasedData(bankType)
    local ok, data = Call(C_Bank and C_Bank.FetchPurchasedBankTabData, bankType)
    return ok and type(data) == "table" and data or {}
end


local function BagContainer(bankType)
    local index = _G.Enum and _G.Enum.BagIndex
    if type(index) ~= "table" then return nil end
    local character, account = Enums()
    if bankType == character then return index.Characterbanktab end
    if bankType == account then return index.Accountbanktab end
    return nil
end

local atlasMissLogged = {}

local function KnownAtlas(name)
    local fn = C_Texture and C_Texture.GetAtlasInfo
    local ok, info = Call(fn, name)
    if ok and info then return name end
    if not atlasMissLogged[name] then
        atlasMissLogged[name] = true
        Log("atlas %s unknown; plain texture used", name)
    end
    return nil
end

local function Cursor()
    return _G.CursorHasItem and _G.CursorHasItem()
end

local function ClearCursorSafe()
    if _G.ClearCursor then pcall(_G.ClearCursor) end
end

function B:Available()
    if BankAPI() then return true end
    if not self.missingLogged then
        self.missingLogged = true
        Log("C_Bank or Enum.BankType.Character is unavailable; Blizzard bank left alone")
    end
    return false
end

function B:TypeForTab(tab)
    local character, account = Enums()
    return tab == "account" and account or character
end

function B:ViewedType()
    return self:TypeForTab(self.activeTab)
end

function B:TabOrder()
    
    
    local out = {}
    local character, account = Enums()
    if character ~= nil and CanView(character) then
        out = { "bank", "armor", "quest" }
    end
    if account ~= nil and CanView(account) then out[#out + 1] = "account" end
    if self.byType and self:CountFor("quick") > 0 then out[#out + 1] = "quick" end
    return out
end

function B:Build(column)
    if self.frame then return end
    self.frame = CreateFrame("Frame", nil, column)
    self.frame:SetAllPoints(column)
    self.cells, self.entries, self.tabs = {}, {}, {}
    
    self.slots, self.barEntries, self.barItems, self.barCount = {}, {}, {}, 0
    self.slotSize, self.barH = 28, 0
    self.slotBar = CreateFrame("Frame", nil, self.frame)
    self.scroll = { offset = 0, rows = 1, cols = 6 }
    self.activeTab = "bank"
    self.title = self.frame:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    self.glyphs = FS.TabGlyphs(self.frame)
    for _, key in ipairs({ "bank", "armor", "quest", "account", "quick" }) do
        self.tabs[key] = FS.NewIconTab(self.frame, TAB_SPECS[key])
    end
    self.frame:Hide()
end

function B:Layout(width, height, size, cell)
    if not self.frame then return end
    self.width, self.height, self.size = width, height, size
    
    
    
    local framed, SK = FS.Framed(), FS.SK
    self.cell = math.min(FS:IconSize("bankGrid", cell, "iconsGrid"),
        FS.CellMost(framed and (width - 2 * SK.WELL_PAD - SK.SCROLL_W - SK.SCROLL_GAP) or width, height, cell))
    local head, tabFont = FS:HeadFont("bank"), FS:TabFont("bank")
    self.tabFont = tabFont
    self.title:SetFont(STANDARD_TEXT_FONT, head)
    self.title:ClearAllPoints()
    if not (framed and FS:TitleOnPlate(self.title, "left", head)) then
        self.title:SetPoint("TOPLEFT", self.frame, "TOPLEFT")
        FS.FitWidth(self.title, width)
    end
    local titleH = FS.HeaderHeight(size, framed and FS:PanelHead("left") or head)
    local tabH = FS.TabHeight(size, tabFont)
    self.tabFirst, self.tabLast = FS.PlaceTabGlyphs(self.glyphs, self.frame, width, titleH, tabH, tabFont)
    for _, tab in pairs(self.tabs) do tab.y, tab.h = titleH, tabH end
    local inner = framed and (width - 2 * SK.WELL_PAD - SK.SCROLL_W - SK.SCROLL_GAP) or width
    self.scroll.cols = FS.FitCount(inner, self.cell)
    self.top, self.baseCell, self.inner = titleH + tabH + 6, cell, inner
    self.gridTop = self.top + (framed and SK.WELL_PAD or 2)
    local rowW = self.scroll.cols * self.cell + (self.scroll.cols - 1) * FS.GAP
    self.cellX0 = (framed and SK.WELL_PAD or 0) + math.max(0, math.floor((inner - rowW) / 2))
    self:Fit()
end





function B:Fit()
    if not (self.frame and self.top) then return end
    local framed, SK, gap = FS.Framed(), FS.SK, FS.GAP
    local count = self:BagSlotCount(self:ViewedType())
    self.barCount = count
    local small = math.max(FS:Size("bank", "text") - 4, 8)
    local barH = 0
    if count > 0 then
        local barW = framed and (self.width - 2 * SK.WELL_PAD - 4) or self.width
        local most = math.floor((barW - 2 * gap * (count - 1)) / count)
        self.slotSize = math.max(8, math.min(math.max(24, math.floor(FS:IconSize("bankSlots", self.baseCell, "iconsSlots") * 0.6)), most))
        barH = self.slotSize + small + 4
        self.slotBar:ClearAllPoints()
        self.slotBar:SetPoint("BOTTOMLEFT", self.frame, "BOTTOMLEFT", framed and (SK.WELL_PAD + 2) or 0, framed and SK.WELL_PAD or 0)
        self.slotBar:SetSize(barW, barH)
        barH = barH + (framed and 2 * SK.WELL_PAD or 0)
    end
    self.barH = barH
    local wellH = self.height - self.top - (barH > 0 and (barH + 6) or 0)
    self.scroll.rows = math.max(1, math.floor(((framed and (wellH - 2 * SK.WELL_PAD) or wellH) + gap) / (self.cell + gap)))
    self.rect = { 0, self.top, self.width, wellH }
end

function B:Skin()
    if not self.frame then return end
    local framed, SK = FS.Framed(), FS.SK
    if framed and not self.well then
        local holder = CreateFrame("Frame", nil, self.frame)
        self.well = { holder = holder, bg = FS.Skin.Piece(self.frame, "bg_well", "BACKGROUND", 1),
            inset = FS.Skin.Piece(self.frame, "frame_inset", "BORDER", 1) }
        if self.well.bg then self.well.bg:Fill(holder) end
        if self.well.inset then self.well.inset:Fill(holder) end
        self.scrollBar = FS.Skin.Scrollbar(self.frame)
    end
    if not self.well then return end
    local r = self.rect
    self.well.holder:ClearAllPoints()
    self.well.holder:SetPoint("TOPLEFT", self.frame, "TOPLEFT", r[1], -r[2])
    self.well.holder:SetSize(r[3], r[4])
    for _, piece in ipairs({ self.well.bg, self.well.inset }) do if piece then piece:SetShown(framed) end end
    if self.well.bg and framed then self.well.bg:Tile(r[3], r[4]) end
    if self.scrollBar and self.scrollBar.holder then
        if framed then
            self.scrollBar:Anchor(self.frame, r[3] - SK.WELL_PAD - SK.SCROLL_W, -(r[2] + SK.WELL_PAD), r[4] - 2 * SK.WELL_PAD)
            self:UpdateBar()
        else
            self.scrollBar.holder:Hide()
        end
    end
end

function B:UpdateBar()
    if self.scrollBar and self.scrollBar.holder and FS.Framed() then
        self.scrollBar:Update(self.scroll.offset, self.scroll.rows, math.ceil(#self.entries / self.scroll.cols))
    end
end

function B:Types()
    local character, account = Enums()
    local out = {}
    if character ~= nil and CanView(character) then out[#out + 1] = character end
    if account ~= nil and CanView(account) then out[#out + 1] = account end
    return out
end

function B:CollectType(bankType)
    local data = { items = {}, free = 0, slots = 0 }
    for _, bag in ipairs(TabIDs(bankType)) do
        local ok, n = Call(C_Container and C_Container.GetContainerNumSlots, bag)
        n = ok and tonumber(n) or 0
        data.slots = data.slots + n
        for slot = 1, n do
            local item = FS.Classify.Read(bag, slot)
            if item then
                item.kind, item.bankType = "bank", bankType
                data.items[#data.items + 1] = item
            else
                data.free = data.free + 1
            end
        end
    end
    return data
end

function B:NextPurchase(bankType)
    local fn = C_Bank and C_Bank.FetchNextPurchasableBankTabData
    if type(fn) ~= "function" then return nil end
    local ok, a = pcall(fn, bankType)
    if not ok or a == nil then return nil end
    if type(a) ~= "table" or type(a.tabCost) ~= "number" then return nil end
    return {
        cost = a.tabCost, canAfford = a.canAfford ~= false, bankType = bankType,
        title = a.purchasePromptTitle, body = a.purchasePromptBody,
        confirmation = a.purchasePromptConfirmation,
    }
end



function B:BagSlotCount(bankType)
    if bankType == nil or not BagContainer(bankType) then return 0 end
    return math.max(0, MaxTabs(bankType) - 1)
end



function B:Containers(bankType)
    return TabIDs(bankType)
end





function B:SlotInfo(bankType, n)
    local container = BagContainer(bankType)
    local purchased = PurchasedData(bankType)
    local item = {
        kind = "bankbag", bankType = bankType, n = n, container = container,
        key = tostring(bankType) .. ":" .. tostring(n), slots = 0, empty = true,
    }
    local data = purchased[n]
    if data then
        item.bought, item.contentID = true, data.ID
        local ok, size = Call(C_Container and C_Container.GetContainerNumSlots, data.ID)
        item.slots = ok and tonumber(size) or 0
        local info = container and ItemInfo(container, n) or nil
        if info and info.itemID then
            item.state, item.empty = "bag", false
            item.itemID, item.quality, item.iconFileID = info.itemID, info.quality, info.iconFileID
            item.link = info.hyperlink
        else
            item.state = "empty"
            if item.slots > 0 then
                
                
                local okInv, inv = Call(C_Bank and C_Bank.BankBagTypeAndIDToInvSlot, bankType, n)
                local texture = okInv and tonumber(inv) and _G.GetInventoryItemTexture
                    and _G.GetInventoryItemTexture("player", inv + 1) or nil
                item.iconFileID = texture
                
                
                item.state, item.empty = "bag", false
                if not B.loggedNoAnswer then
                    B.loggedNoAnswer = true
                    Log("bank bag slot %s answered no item although its container has %s slots; slot icon %s",
                        tostring(n), tostring(item.slots), tostring(texture))
                end
            end
        end
        if not item.iconFileID then
            item.atlas = KnownAtlas(ATLAS_EMPTY)
            item.iconFileID = EMPTY_BAG_FILE
        end
        return item
    end
    item.atlas, item.iconFileID = KnownAtlas(ATLAS_LOCKED), LOCKED_FILE
    if n == #purchased + 1 then
        local purchase = self:NextPurchase(bankType)
        if purchase then
            item.state, item.purchase = "buy", purchase
            return item
        end
    end
    item.state = "locked"
    return item
end

function B:CollectBar(bankType)
    local out = {}
    for n = 2, self:BagSlotCount(bankType) + 1 do
        out[#out + 1] = self:SlotInfo(bankType, n)
    end
    return out
end

function B:Collect()
    self.byType, self.totalSlots = {}, 0
    for _, bankType in ipairs(self:Types()) do
        local data = self:CollectType(bankType)
        self.byType[bankType] = data
        self.totalSlots = self.totalSlots + data.slots
    end
    self.barItems = self:CollectBar(self:ViewedType())
end

function B:ItemsFor(tab)
    if tab == "quick" then
        local out = {}
        for _, bankType in ipairs(self:Types()) do
            local data = self.byType and self.byType[bankType]
            for _, item in ipairs(data and data.items or {}) do
                if FS.QuickAccess.Place(item) == "quick" then out[#out + 1] = item end
            end
        end
        return out
    end
    local data = self.byType and self.byType[self:TypeForTab(tab)]
    local source = data and data.items or {}
    local out = {}
    for _, item in ipairs(source) do
        local place = FS.QuickAccess.Place(item)
        if ((tab == "bank" or tab == "account") and place ~= "quick")
                or (tab == "armor" and place == "armor") or (tab == "quest" and place == "quest") then
            out[#out + 1] = item
        end
    end
    return out
end

function B:CountFor(tab)
    return #self:ItemsFor(tab)
end

function B:Filtered()
    local out = {}
    for _, item in ipairs(self:ItemsFor(self.activeTab)) do out[#out + 1] = item end
    return out
end



function B:BuyItem(purchase)
    return {
        kind = "bankbuy", bankType = purchase.bankType,
        cost = purchase.cost, name = "Buy bank slot (" .. Money(purchase.cost) .. ")",
        canAfford = purchase.canAfford, purchaseTitle = purchase.title,
        purchaseBody = purchase.body, purchaseConfirmation = purchase.confirmation,
        iconFileID = "Interface\\Icons\\INV_Misc_Coin_01",
    }
end

function B:Render()
    local entries, state = self.entries, self.scroll
    local first = state.offset * state.cols + 1
    local last = math.min(#entries, first + state.rows * state.cols - 1)
    local usable = FS.EnsurePool(self.cells, math.max(0, last - first + 1), self.frame)
    for _, e in ipairs(entries) do e.cell = nil end
    local shown = 0
    for i = first, last do
        shown = shown + 1
        if shown > usable then break end
        local cell = self.cells[shown]
        cell:ClearAllPoints(); cell:SetSize(self.cell, self.cell)
        local step = self.cell + FS.GAP
        cell:SetPoint("TOPLEFT", self.frame, "TOPLEFT", (self.cellX0 or 0) + ((shown - 1) % state.cols) * step,
            -(self.gridTop + math.floor((shown - 1) / state.cols) * step))
        FS.PaintCell(cell, entries[i].item); entries[i].cell = cell
    end
    for i = shown + 1, #self.cells do self.cells[i]:Hide(); self.cells[i].item = nil end
    self:UpdateBar()
end

function B:Refresh()
    if not self.frame or not FS:BankActive() then return end
    self.frame:Show()
    self:Collect()
    local order = self:TabOrder()
    local known = false
    for _, key in ipairs(order) do if key == self.activeTab then known = true end end
    if not known then
        self.activeTab = order[1] or "bank"
        for _, key in ipairs(order) do
            if self:CountFor(key) > 0 then self.activeTab = key; break end
        end
        self.scroll.offset = 0
        if FS:CurrentRegion() == "bank" then FS.focusIndex = 1 end
    end
    self.barItems = self:CollectBar(self:ViewedType())
    
    
    self:Fit()
    if FS.Framed() then self:Skin() end
    local data = self.byType[self:ViewedType()] or { free = 0 }
    self.title:SetText("Bank (" .. tostring(data.free) .. " free)")
    for key, tab in pairs(self.tabs) do
        local shown = false
        for _, name in ipairs(order) do if name == key then shown = true end end
        tab:SetShown(shown)
        if shown then
            tab.active = key == self.activeTab
            local count = self:CountFor(key)
            FS.PaintIconTab(tab, tab.active, count, self.tabFont or 8)
            tab:SetAlpha(tab.active and 1 or (count == 0 and .35 or .65))
        end
    end
    FS.LayoutIconTabs(order, self.tabs, self.tabFirst or 0, self.tabLast or (self.width or 1), FS.GAP, self.tabFont or 8)
    self.entries = {}
    for i, item in ipairs(self:Filtered()) do self.entries[i] = { item = item } end
    FS.Scroll.Clamp(self.scroll, #self.entries)
    self:Render()
    self:RenderBar()
end



function B:RenderBar()
    local gap = FS.GAP
    local small = math.max(FS:Size("bank", "text") - 4, 8)
    local items = self.barItems or {}
    self.barEntries = {}
    self.slotBar:SetShown(#items > 0)
    local usable = FS.EnsurePool(self.slots, #items, self.slotBar)
    for i = 1, math.min(#items, usable) do
        local item, cell = items[i], self.slots[i]
        if not cell.under then
            cell.under = cell:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
            cell.under:SetPoint("TOP", cell, "BOTTOM", 0, -2)
        end
        cell.under:SetFont(STANDARD_TEXT_FONT, small)
        cell.under:SetText(item.bought and item.slots or "")
        cell:ClearAllPoints()
        cell:SetSize(self.slotSize, self.slotSize)
        cell:SetPoint("TOPLEFT", self.slotBar, "TOPLEFT", (i - 1) * (self.slotSize + 2 * gap), 0)
        item.countText = ""
        FS.PaintCell(cell, item)
        self.barEntries[i] = { item = item, cell = cell }
    end
    for i = #items + 1, #self.slots do
        self.slots[i]:Hide()
        self.slots[i].item = nil
        if self.slots[i].under then self.slots[i].under:SetText("") end
    end
end

function B:Focusables(region)
    if region == "bankbags" then return self.barEntries or {} end
    return self.entries or {}
end



function B:HasBar()
    return #(self.barEntries or {}) > 0
end

function B:NextTab(delta)
    local order = self:TabOrder()
    local pos = 1
    for i, key in ipairs(order) do if key == self.activeTab then pos = i end end
    self.activeTab = order[((pos - 1 + delta) % #order) + 1]
    self.scroll.offset = 0
    local region = FS:CurrentRegion()
    if region == "bank" then FS.focusIndex = 1 end
    self:Refresh()
    
    
    FS:RestoreFocus(region)
    FS:Refocus()
end

function B:PartialIn(containers, item)
    local max = ItemMax(item)
    if max <= 1 then return false end
    for _, bag in ipairs(containers) do
        local ok, n = Call(C_Container and C_Container.GetContainerNumSlots, bag)
        for slot = 1, ok and (tonumber(n) or 0) or 0 do
            local info = ItemInfo(bag, slot)
            if info and info.itemID == item.itemID and (tonumber(info.stackCount) or 1) < max then return true end
        end
    end
    return false
end





function B:FreeSlot(bankType, item)
    bankType = bankType or self:ViewedType()
    for _, bag in ipairs(TabIDs(bankType)) do
        local okFree, _, family = Call(C_Container and C_Container.GetContainerNumFreeSlots, bag)
        if FS.Actions.FamilyFits(item, okFree and family or nil) then
            local ok, n = Call(C_Container and C_Container.GetContainerNumSlots, bag)
            for slot = 1, ok and (tonumber(n) or 0) or 0 do
                if not ItemInfo(bag, slot) then return bankType, bag, slot end
            end
        end
    end
end

function B:BagContainers()
    local out = {}
    local last = _G.NUM_TOTAL_EQUIPPED_BAG_SLOTS or _G.NUM_BAG_SLOTS or 4
    for bag = 0, last do out[#out + 1] = bag end
    return out
end

function B:HasBagRoom(item)
    return FS.Actions.FreeSlot(nil, item) ~= nil or self:PartialIn(self:BagContainers(), item)
end

function B:HasBankRoom(bankType, item)
    return self:FreeSlot(bankType, item) ~= nil or self:PartialIn(TabIDs(bankType), item)
end

function B:CanTransfer(item)
    local busy = FS.Actions.Busy()
    if busy then return false, busy end
    if Combat() then return false, "You can't move bank items in combat" end
    if not item or type(item.bag) ~= "number" or type(item.slot) ~= "number" then return false, "That item moved" end
    local live = FS.Classify.Read(item.bag, item.slot)
    if not live or live.itemID ~= item.itemID then return false, "That item moved" end
    live.kind, live.bankType = item.kind, item.bankType
    if live.isLocked then return false, "This item is busy" end
    if item.kind == "bank" then
        if not self:HasBagRoom(live) then return false, "No room in your bags" end
        return true, nil, nil, live
    end
    local bankType = self:ViewedType()
    local okUse, canUse = Call(C_Bank and C_Bank.CanUseBank, bankType)
    if not okUse or not canUse then return false, "This bank is not available" end
    if not self:HasBankRoom(bankType, live) then return false, "No room in the bank" end
    local location
    if _G.ItemLocation and _G.ItemLocation.CreateFromBagAndSlot then
        local okLoc, found = pcall(_G.ItemLocation.CreateFromBagAndSlot, _G.ItemLocation, live.bag, live.slot)
        if okLoc then location = found end
    end
    if C_Bank.IsItemAllowedInBankType and location then
        local okAllowed, allowed = pcall(C_Bank.IsItemAllowedInBankType, bankType, location)
        if not okAllowed or not allowed then return false, "This item cannot go in this bank" end
    end
    local _, account = Enums()
    if bankType == account and _G.BankUtil_IsAccountBankDepositRefundable then
        local okRefund, loses = pcall(_G.BankUtil_IsAccountBankDepositRefundable, location)
        if not okRefund or loses then return false, loses and "That would lose this item's refund" or "The account bank check failed" end
    end
    return true, nil, bankType, live
end

function B:WatchTransfer()
    FS.WatchAddonAction(self, "transferWatch", "transferWatching", "transferToken", function(event, func)
        Log("transfer TAINT %s %s", tostring(event), tostring(func))
    end)
end

function B:Transfer(item)
    local ok, why, bankType = self:CanTransfer(item)
    if not ok then FS:Message(why); return false end
    
    
    
    local now = FS.Classify.Read(item.bag, item.slot)
    if not now or now.itemID ~= item.itemID then FS:Message("That item moved"); return false end
    if now.isLocked then FS:Message("This item is busy"); return false end
    FS.Actions.WatchGameError()
    self:WatchTransfer()
    local called, err
    if item.kind == "bank" then
        local quickMove = FS.QuickAccess:BeforeMove("Take", item, self:BagContainers())
        called, err = pcall(C_Container.UseContainerItem, item.bag, item.slot)
        if called then FS.QuickAccess:AfterMoveSoon(quickMove) end
        if not self.loggedWithdraw then Log("first withdraw result=%s", tostring(called)); self.loggedWithdraw = true end
    else
        local quickMove = FS.QuickAccess:BeforeMove("Deposit", item, TabIDs(bankType))
        called, err = pcall(C_Container.UseContainerItem, item.bag, item.slot, nil, bankType, false)
        if called then FS.QuickAccess:AfterMoveSoon(quickMove) end
        if not self.loggedDeposit then Log("first deposit result=%s", tostring(called)); self.loggedDeposit = true end
    end
    if not called then Log("transfer refused: %s", tostring(err)); FS:Message("The game refused that") end
    return called
end

function B:PromptBuy(item)
    if not item or item.kind ~= "bankbuy" then return false end
    FS.Actions:ShowPanel({
        id = "buybank", title = item.purchaseTitle or "Buy bank slot", text = item.purchaseBody or item.name,
        rows = {
            { id = "buy", label = item.purchaseConfirmation or "Buy", enabled = item.canAfford,
                reason = item.canAfford and nil or "You do not have enough money", run = function() B:Purchase(item) end },
            { id = "cancel", label = _G.CANCEL or "Cancel", run = function() FS.Actions:ClosePanel() end },
        },
        row = 2, onBack = function() FS.Actions:ClosePanel() end,
    })
    return true
end

function B:Purchase(item)
    FS.Actions:ClosePanel()
    if not FS:BankActive() or Combat() or item.bankType ~= self:ViewedType() then
        FS:Message("That bank slot is no longer available")
        return false
    end
    local current = self:NextPurchase(item.bankType)
    if not current or current.cost ~= item.cost then
        FS:Message("That bank slot changed")
        return false
    end
    local ok, err = pcall(C_Bank.PurchaseBankTab, item.bankType)
    if not ok then
        Log("purchase refused: %s", tostring(err))
        FS:Message("The game refused that bank slot purchase")
        return false
    end
    if not self.loggedPurchase then
        self.loggedPurchase = true
        Log("first bank slot purchase requested result=%s type=%s cost=%s", tostring(ok), tostring(item.bankType), tostring(item.cost))
    end
    self:Refresh()
    return true
end







function B:ActionLabel(item)
    if item.state == "bag" or item.state == "empty" then return "Choose bag", false end
    if item.state == "buy" then return "Buy slot", false end
    return "Locked", true
end




function B:OpenSlot(cell)
    local item = self:SlotInfo(cell.bankType, cell.n)
    if item.state == "bag" or item.state == "empty" then
        return FS.Actions:OpenBankBagPicker(item)
    end
    if item.state == "buy" then
        if Combat() then FS:Message(MSG_COMBAT); return true end
        return self:PromptBuy(self:BuyItem(item.purchase))
    end
    FS:Message("Buy the earlier bank slot first")
    return true
end



function B:DescribeSlot(item)
    local live = self:SlotInfo(item.bankType, item.n)
    if live.state == "bag" then
        local ok, data = Call(C_TooltipInfo and C_TooltipInfo.GetBagItem, live.container, live.n)
        local lines = ok and type(data) == "table" and data.lines or nil
        if not lines then
            return live.name or "Bank bag", { { leftText = live.link or "Loading..." } }
        end
        return lines[1] and lines[1].leftText or "Bank bag", lines
    elseif live.state == "empty" then
        return "Empty bank bag slot", {
            { leftText = "Empty bank bag slot" },
            { leftText = live.slots > 0 and (live.slots .. " slots") or FS.Actions.PadLabel("PAD1", "Choose a bag") },
        }
    elseif live.state == "buy" then
        local text = "Locked, costs " .. Money(live.purchase.cost)
        return text, { { leftText = text }, { leftText = FS.Actions.PadLabel("PAD1", "Buy this slot") } }
    end
    return "Locked", { { leftText = "Locked" }, { leftText = "Buy the earlier bank slot first" } }
end





function B:CanPlaceBag(bagItem, slot)
    if Combat() then return false, MSG_COMBAT end
    local live = self:SlotInfo(slot.bankType, slot.n)
    if live.state == "buy" then return false, "Buy this bank slot first" end
    if live.state == "locked" then return false, "Buy the earlier bank slot first" end
    if not live.container then return false, "This bank is not available" end
    if not FS.Actions.IsBag(bagItem) then return false, "That is not a bag." end
    local okUse, canUse = Call(C_Bank and C_Bank.CanUseBank, slot.bankType)
    if not okUse or not canUse then return false, "This bank is not available" end
    local location
    if _G.ItemLocation and _G.ItemLocation.CreateFromBagAndSlot then
        local okLoc, found = pcall(_G.ItemLocation.CreateFromBagAndSlot, _G.ItemLocation, bagItem.bag, bagItem.slot)
        if okLoc then location = found end
    end
    if C_Bank.IsItemAllowedInBankType and location then
        local okAllowed, allowed = pcall(C_Bank.IsItemAllowedInBankType, slot.bankType, location)
        if not okAllowed or not allowed then return false, "This item cannot go in this bank" end
    end
    local _, account = Enums()
    if slot.bankType == account and _G.BankUtil_IsAccountBankDepositRefundable then
        local inBank = false
        for _, bag in ipairs(TabIDs(slot.bankType)) do if bag == bagItem.bag then inBank = true end end
        if not inBank then
            local okRefund, loses = pcall(_G.BankUtil_IsAccountBankDepositRefundable, location)
            if not okRefund or loses then return false, loses and "That would lose this item's refund" or "The account bank check failed" end
        end
    end
    return true
end


function B:FreeBagSlot()
    return FS.Actions.FreeSlot(nil, nil)
end





function B:PlaceBag(item, slot)
    local ok, why = self:CanPlaceBag(item, slot)
    if not ok then FS:Message(why); return false end
    local busy = FS.Actions.Busy()
    if busy then FS:Message(busy); return false end
    local live = FS.Classify.Read(item.bag, item.slot)
    if not live or live.itemID ~= item.itemID then FS:Message("That item moved"); return false end
    if live.isLocked then FS:Message("This item is busy"); return false end
    local c = C_Container
    local old = ItemInfo(slot.container, slot.n)
    local oldID = old and old.itemID
    FS.Actions.WatchGameError()
    self:WatchTransfer()
    ClearCursorSafe()
    local okPick, errPick = pcall(c.PickupContainerItem, item.bag, item.slot)
    if not okPick or not Cursor() then
        Log("bank bag pickup refused: %s", tostring(errPick))
        ClearCursorSafe()
        FS:Message(FS.Actions.gameError or MSG_REFUSED)
        return self:LoggedPlace(false)
    end
    local okPut, errPut = pcall(c.PickupContainerItem, slot.container, slot.n)
    local refused = not okPut
    if okPut and Cursor() and _G.GetCursorInfo then
        
        
        local okInfo, kind, id = pcall(_G.GetCursorInfo)
        refused = okInfo and kind == "item" and id == item.itemID and oldID ~= item.itemID
    end
    if refused then Log("bank bag place refused: %s", tostring(errPut)) end
    if Cursor() then
        pcall(c.PickupContainerItem, item.bag, item.slot)
        if Cursor() then
            local bag, free = self:FreeBagSlot()
            if bag then pcall(c.PickupContainerItem, bag, free) end
        end
    end
    if refused or Cursor() then
        ClearCursorSafe()
        FS:Message(FS.Actions.gameError or MSG_REFUSED)
        return self:LoggedPlace(false)
    end
    return self:LoggedPlace(true)
end

function B:LoggedPlace(result)
    if not self.loggedPlace then
        self.loggedPlace = true
        Log("first bank bag place result=%s", tostring(result))
    end
    return result
end


function B:CanRemoveBag(slot)
    if Combat() then return false, MSG_COMBAT end
    local live = self:SlotInfo(slot.bankType, slot.n)
    if live.state ~= "bag" then return false, "That slot is empty." end
    local okFree, free = Call(C_Container and C_Container.GetContainerNumFreeSlots, live.contentID)
    local used = live.slots - (okFree and tonumber(free) or 0)
    if used > 0 then return false, "Empty this bag first: it holds " .. FS.Actions.ItemsText(used) .. "." end
    if not self:FreeBagSlot() then return false, "No free slot to put this bag in." end
    return true
end


function B:RemoveBag(slot)
    local ok, why = self:CanRemoveBag(slot)
    if not ok then FS:Message(why); return false end
    local busy = FS.Actions.Busy()
    if busy then FS:Message(busy); return false end
    local c = C_Container
    FS.Actions.WatchGameError()
    self:WatchTransfer()
    ClearCursorSafe()
    local okPick, errPick = pcall(c.PickupContainerItem, slot.container, slot.n)
    if not okPick or not Cursor() then
        Log("bank bag removal refused: %s", tostring(errPick))
        ClearCursorSafe()
        FS:Message(FS.Actions.gameError or MSG_REFUSED)
        return self:LoggedRemove(false)
    end
    local bag, free = self:FreeBagSlot()
    if bag then pcall(c.PickupContainerItem, bag, free) end
    if Cursor() then
        ClearCursorSafe()
        FS:Message(FS.Actions.gameError or MSG_REFUSED)
        return self:LoggedRemove(false)
    end
    return self:LoggedRemove(true)
end

function B:LoggedRemove(result)
    if not self.loggedRemove then
        self.loggedRemove = true
        Log("first bank bag remove result=%s", tostring(result))
    end
    return result
end



function B:LogBagSlots()
    for _, bankType in ipairs(self:Types()) do
        local container = BagContainer(bankType)
        local purchased = PurchasedData(bankType)
        local bought, lines = 0, {}
        for n = 2, self:BagSlotCount(bankType) + 1 do
            if purchased[n] then
                bought = bought + 1
                lines[#lines + 1] = n
            end
        end
        Log("bank bag slots type=%s bags=%d bought=%d", tostring(bankType), math.max(0, MaxTabs(bankType) - 1), bought)
        for _, n in ipairs(lines) do
            local info = container and ItemInfo(container, n)
            Log("bank bag slot type=%s n=%d item read answered=%s", tostring(bankType), n, tostring(info ~= nil))
        end
    end
end

function B:Open()
    if not self:Available() or not FS:Active() or not FS:Cfg().bank or Combat() then return end
    self.wasOpen = FS.UI and FS.UI.frame and FS.UI.frame:IsShown() or false
    if FS.vendorOpen and FS.Vendor then FS.Vendor:Leave("bank opened") end
    FS.bankOpen, FS.leftPluginClosed = true, nil
    FS.Actions:Disarm(true)
    FS.Actions:DisarmTarget()
    FS.Actions:DisarmStop()
    if self.frame then self.frame:Show() end
    local types, tabs, slots = self:Types(), 0, 0
    for _, bankType in ipairs(types) do for _, bag in ipairs(TabIDs(bankType)) do
        tabs = tabs + 1
        local ok, n = Call(C_Container.GetContainerNumSlots, bag); slots = slots + (ok and tonumber(n) or 0)
    end end
    Log("opened tabs=%s slots=%s", tostring(tabs), tostring(slots))
    self:LogBagSlots()
    if self.wasOpen then
        FS.Character.frame:Hide()
        FS:Refresh()
        local region, focus = FS:ColumnLanding("right")
        if region then FS.regionIndex, FS.focusIndex = region, focus; FS:FocusChanged() end
    else
        FS:Evaluate()
    end
end

function B:Leave(reason)
    if not FS.bankOpen then return end
    FS.bankOpen = nil
    if self.frame then self.frame:Hide() end
    if FS.Bags then
        FS.Bags.tabs.armor = nil
        if FS.Bags.armorTab then FS.Bags.armorTab:Hide() end
        if FS.Bags.activeTab == "armor" then FS.Bags.activeTab = "inventory" end
    end
    Log("closed: %s", tostring(reason or "interaction ended"))
end

function B:Close()
    local returnToCharacter = self.wasOpen and FS.frame and FS.frame:IsShown()
    if FS.Actions and FS.Actions.panel then FS.Actions:ClosePanel() end
    self:Leave("interaction ended")
    self.wasOpen = nil
    if returnToCharacter then
        FS.Character.frame:Show()
        FS:Refresh()
        local region, focus = FS:ColumnLanding("left")
        if region then FS.regionIndex, FS.focusIndex = region, focus; FS:FocusChanged() end
    else
        FS:Close(false)
    end
    if FS.Layout then FS:Layout() end
end
