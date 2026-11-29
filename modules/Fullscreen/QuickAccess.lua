local ThugUI = _G.ThugUI
local FS = ThugUI.Fullscreen

local Q = {}
FS.QuickAccess = Q

local MAX_GUIDS = 500
local FALLBACK_ICON = "Interface\\COMMON\\FavoritesIcon"

local function Readable(value)
    return not issecretvalue or not issecretvalue(value)
end

local function Log(message, ...)
    if ThugUI.Diagnostics then ThugUI.Diagnostics:Log("QUICK", message, ...) end
end

local function ItemID(value)
    if not Readable(value) then return nil end
    value = tonumber(value)
    if not value or value < 1 or value ~= math.floor(value) then return nil end
    return value
end

local function CleanDB(source)
    if not Readable(source) or type(source) ~= "table" then source = {} end

    local ordered = {}
    local oldGuids = source.guids
    if Readable(oldGuids) and type(oldGuids) == "table" then
        for key, row in pairs(oldGuids) do
            if Readable(key) and type(key) == "number" and key >= 1 and key == math.floor(key)
                    and Readable(row) and type(row) == "table" then
                local guid, itemID = row[1], ItemID(row[2])
                if Readable(guid) and type(guid) == "string" and guid ~= "" and itemID then
                    ordered[#ordered + 1] = { key, guid, itemID }
                end
            end
        end
        table.sort(ordered, function(a, b) return a[1] < b[1] end)
    end

    local guids = {}
    local first = math.max(1, #ordered - MAX_GUIDS + 1)
    for i = first, #ordered do
        guids[#guids + 1] = { ordered[i][2], ordered[i][3] }
    end

    local kept = {}
    local oldKept = source.kept
    if Readable(oldKept) and type(oldKept) == "table" then
        for key, value in pairs(oldKept) do
            local itemID = ItemID(key)
            if itemID and Readable(value) and value == true then kept[itemID] = true end
        end
    end

    source.v = 1
    source.guids = guids
    source.kept = kept
    return source
end

function Q:DB()
    local character = _G.ThugUI_Character
    if not Readable(character) or type(character) ~= "table" then
        character = {}
        _G.ThugUI_Character = character
    end
    local source = character.quickAccess
    if self.character ~= character or self.db ~= source or not Readable(source) or type(source) ~= "table" then
        source = CleanDB(source)
        character.quickAccess = source
        self.character = character
        self.db = source
    end
    return source
end

function Q:ResetDBCache()
    self.character, self.db = nil, nil
end

function Q:GUID(item)
    if not item or not Readable(item.bag) or not Readable(item.slot) then return nil end
    local api, locationAPI = C_Item, ItemLocation
    if type(api) ~= "table" or type(api.GetItemGUID) ~= "function"
            or type(locationAPI) ~= "table" or type(locationAPI.CreateFromBagAndSlot) ~= "function" then
        return nil
    end
    local okLocation, location = pcall(locationAPI.CreateFromBagAndSlot, locationAPI, item.bag, item.slot)
    if not okLocation or not Readable(location) or location == nil then return nil end
    local okGUID, guid = pcall(api.GetItemGUID, location)
    if not okGUID or not Readable(guid) or type(guid) ~= "string" or guid == "" then return nil end
    return guid
end

local function RemoveGUID(db, guid)
    if not guid then return false end
    local removed = false
    for i = #db.guids, 1, -1 do
        if db.guids[i][1] == guid then
            table.remove(db.guids, i)
            removed = true
        end
    end
    return removed
end

function Q:IsMarked(item, knownGUID)
    local itemID = item and ItemID(item.itemID)
    if not itemID then return false end
    local db = self:DB()
    local kept = db.kept[itemID] == true
    local guid = knownGUID
    if guid == nil then guid = self:GUID(item) end
    if not guid then return kept end
    local exact = false
    for i = #db.guids, 1, -1 do
        local row = db.guids[i]
        if row[1] == guid then
            if row[2] == itemID then exact = true else table.remove(db.guids, i) end
        end
    end
    return kept or exact
end

function Q.Place(info, knownGUID)
    if Q:IsMarked(info, knownGUID) then return "quick" end
    return FS.Classify.Place(info)
end

function Q:Eligible(item)
    return item and item.kind ~= "equip" and item.kind ~= "bagslot" and item.kind ~= "keyring"
        and item.bag ~= nil and item.slot ~= nil and ItemID(item.itemID) ~= nil
end

function Q:Mark(item)
    local itemID = ItemID(item and item.itemID)
    if not itemID then return false end
    local guid = self:GUID(item)
    if not guid then
        FS:Message("The game did not identify this stack")
        return false
    end
    local db = self:DB()
    RemoveGUID(db, guid)
    db.guids[#db.guids + 1] = { guid, itemID }
    while #db.guids > MAX_GUIDS do table.remove(db.guids, 1) end
    return true
end

function Q:Remove(item)
    local db = self:DB()
    local itemID = ItemID(item and item.itemID)
    if itemID then db.kept[itemID] = nil end
    RemoveGUID(db, self:GUID(item))
    return true
end

function Q:Keep(item)
    local itemID = ItemID(item and item.itemID)
    if itemID then self:DB().kept[itemID] = true end
end

function Q:StopKeeping(item)
    local itemID = ItemID(item and item.itemID)
    if itemID then self:DB().kept[itemID] = nil end
end

function Q:Name(item)
    local name = item and item.name
    if Readable(name) and type(name) == "string" and name ~= "" then return name end
    return "item " .. tostring(item and item.itemID or "")
end

function Q:Changed(message)
    if message then FS:Message(message) end
    if FS.Actions then FS.Actions:ClosePanel() end
    FS:Refresh()
end

function Q:Act(action, item)
    local name = self:Name(item)
    if action == "move" then
        
        local moved = false
        for _, stack in ipairs(item.stacks or { item }) do
            if self:Mark(stack) then moved = true end
        end
        if not moved then return end
        self:Changed("Moved " .. name .. " to Quick Access")
    elseif action == "remove" then
        self:Remove(item)
        self:Changed("Removed " .. name .. " from Quick Access")
    elseif action == "keep" then
        self:Keep(item)
        self:Changed("Keeping all " .. name .. " in Quick Access")
    elseif action == "stop" then
        self:StopKeeping(item)
        self:Changed("Stopped keeping all " .. name .. " in Quick Access")
    end
end

function Q:Rows(item)
    if not self:Eligible(item) then return {} end
    local name = self:Name(item)
    if self:IsMarked(item) then
        local kept = self:DB().kept[ItemID(item.itemID)]
        return {
            { key = "quickRemove", text = "Remove from Quick Access", action = "remove" },
            { key = kept and "quickStop" or "quickKeep",
              text = (kept and "Stop keeping all " or "Keep all ") .. name .. (kept and "" or " here"),
              action = kept and "stop" or "keep" },
        }
    end
    return { { key = "quickMove", text = "Move to Quick Access", action = "move" } }
end

function Q:CountMarks()
    local db = self:DB()
    local kept = 0
    for _ in pairs(db.kept) do kept = kept + 1 end
    return #db.guids, kept
end

function Q:OnLogin()
    local guids, kept = self:CountMarks()
    Log("login marks=%d kept=%d", guids, kept)
end

function Q:NoteBagsAnswered(answered)
    if self.bagsAnsweredLogged then return end
    self.bagsAnsweredLogged = true
    Log("first bags open answered=%d", answered or 0)
end

function Q:IsKept(itemID)
    return self:DB().kept[ItemID(itemID)] == true
end

function Q:Snapshot(containers, itemID)
    local seen = {}
    for _, bag in ipairs(containers or {}) do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        count = ok and tonumber(count) or 0
        for slot = 1, count do
            local okInfo, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if okInfo and info and info.itemID == itemID then
                local guid = self:GUID({ bag = bag, slot = slot })
                if guid then seen[guid] = true end
            end
        end
    end
    return seen
end

function Q:BeforeMove(kind, item, containers)
    if not self:IsMarked(item) then return nil end
    return { kind = kind, itemID = item.itemID, before = self:GUID(item), source = item,
        containers = containers, seen = self:Snapshot(containers, item.itemID) }
end

function Q:FindDestination(move)
    local fallback
    for _, bag in ipairs(move.containers or {}) do
        local ok, count = pcall(C_Container.GetContainerNumSlots, bag)
        count = ok and tonumber(count) or 0
        for slot = 1, count do
            local okInfo, info = pcall(C_Container.GetContainerItemInfo, bag, slot)
            if okInfo and info and info.itemID == move.itemID then
                local item = { bag = bag, slot = slot, itemID = move.itemID }
                local guid = self:GUID(item)
                fallback = fallback or item
                if guid == move.before or (guid and not move.seen[guid]) then return item end
            end
        end
    end
    return fallback
end

function Q:AfterMoveSoon(move)
    if not move then return end
    local function finish() Q:AfterMove(move, Q:FindDestination(move)) end
    
    
    if C_Timer and C_Timer.After then C_Timer.After(1, finish) else finish() end
end


function Q:AfterSplitSoon(move, destination)
    if not move then return end
    local function report()
        Q:AfterMove(move, destination)
    end
    if C_Timer and C_Timer.After then C_Timer.After(1, report) else report() end
end

function Q:AfterMove(move, destination)
    if not move or self.moveLogged and self.moveLogged[move.kind] then return end
    self.moveLogged = self.moveLogged or {}
    self.moveLogged[move.kind] = true
    local after = destination and self:GUID(destination) or nil
    local marked = destination and self:IsMarked(destination, after) or false
    Log("%s before=%s after=%s destinationMarked=%s",
        move.kind, tostring(move.before), tostring(after), tostring(marked))
end

Q.icon = { atlas = "auctionhouse-icon-favorite", fallback = FALLBACK_ICON, text = "*" }
