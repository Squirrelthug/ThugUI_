






ThugUI = ThugUI or {}

local function FS()
    return ThugUI.Fullscreen
end

local function Cfg()
    return FS() and FS():Cfg() or (ThugUIDB.Fullscreen or {})
end

local function Get(key, fallback)
    return function()
        local value = Cfg()[key]
        if value == nil then
            return fallback
        end
        return value
    end
end



local function Range(name, fallback)
    return FS() and FS()[name] or fallback
end


local function Apply()
    if FS() and FS().Layout then
        
        FS():Layout()
        FS():Describe()
    end
end

local function Set(key)
    return function(value)
        Cfg()[key] = value
        if key == "bank" and not value and FS() and FS().Bank and FS().bankOpen then
            FS().Bank:Close()
        end
        if key == "vendor" and not value and FS() and FS().Vendor and FS().vendorOpen then
            FS().Vendor:Close()
        end
        Apply()
    end
end



local function MasterGet(key, what)
    return function()
        local value = Cfg()[key]
        if value == nil and FS() and FS().Size then
            return FS():Size("info", what)
        end
        return value or (what == "head" and 24 or 18)
    end
end



local function PartGet(part, what, fallback)
    return function()
        return FS() and FS().Size and FS():Size(part, what) or fallback
    end
end

local function PartSet(part, what)
    return function(value)
        local cfg = Cfg()
        cfg.parts = type(cfg.parts) == "table" and cfg.parts or {}
        cfg.parts[part] = type(cfg.parts[part]) == "table" and cfg.parts[part] or {}
        cfg.parts[part][what] = value
        Apply()
    end
end




local function ResetPart(part)
    local cfg = Cfg()
    if type(cfg.parts) == "table" then
        cfg.parts[part] = nil
    end
    if part == "bank" then
        cfg.bankGrid, cfg.bankSlots = nil, nil
    end
    
    
    
    local sections = { character = { "iconsDoll", "iconsChest" }, bags = { "iconsGrid", "iconsStrip", "iconsSlots" } }
    for _, key in ipairs(sections[part] or {}) do
        cfg[key] = 100
    end
    Apply()
end
if ThugUI.Fullscreen then
    ThugUI.Fullscreen.ResetPart = ResetPart
end

ThugUI.Window:RegisterPage{
    
    
    id = "fullscreen", category = "controller", order = 55.5,
    scopeKeys = { "Fullscreen" }, title = "Full-screen inventory",
    summary = "Controller inventory window: character, bags and readable item information.",
    build = function(_, panel)
        
        
        local function SetOn(value)
            Cfg().character = value and true or false
            local fs = FS()
            if not value and fs and fs.frame and fs.frame:IsShown() and fs.Close then
                fs:Close(false)
            end
            panel:Refresh()
        end
        panel:FrameSection{ title = "Full-screen inventory", enabled = { get = Get("character", false), set = SetOn } }
        
        
        
        panel:SubSection("General")
        panel:Note("In controller mode, opening Character or your bags shows ThugUI's inventory window instead of Blizzard's panels. "
            .. "It shows your character and bags with large readable item text. It is off until you turn it on.")
        local toggle
        local function ToggleLabel()
            return Cfg().character and "Turn off the inventory window" or "Turn on the inventory window"
        end
        toggle = panel:Button{ label = ToggleLabel(), width = 280, height = 32,
            tooltip = "Off: Character and your bags open Blizzard's own frames.",
            onClick = function()
                SetOn(not Cfg().character)
                toggle:SetText(ToggleLabel())
            end }
        
        local refresh = toggle.Refresh
        function toggle:Refresh()
            if refresh then refresh(self) end
            self:SetText(ToggleLabel())
        end
        panel:Register(toggle)
        panel:Part("Size & position")
        
        
        panel:Checkbox{ label = "Window mode", tooltip = "Off: the window fills the screen. On: drag it by any empty part to move it, "
            .. "and drag its bottom-right corner to resize it.", get = Get("windowed", false), set = Set("windowed") }
        panel:Slider{ label = "Window scale", tooltip = "Scales the whole window, in both modes. Lower it to fit more on a small screen.",
            min = Range("SCALE_MIN", 30), max = Range("SCALE_MAX", 200), step = 5, format = "%d%%",
            get = Get("winScale", 100), set = Set("winScale") }
        panel:Slider{ label = "Cover the rest of the screen", tooltip = "Window mode only. How dark the screen around the window is. "
            .. "Blizzard's bag frames stay open behind the window, so at 0% you see them.",
            min = 0, max = 100, step = 5, format = "%d%%", get = Get("cover", 100), set = Set("cover") }
        panel:Button{ label = "Reset window position", width = 200, tooltip = "Centres the window and sets it back to 1280 by 800.",
            onClick = function()
                local c = Cfg()
                c.winLeft, c.winTop, c.winW, c.winH = -1, -1, 1280, 800
                if FS() and FS().Layout then FS():Layout() end
            end }
        
        
        panel:Part("Appearance")
        panel:Checkbox{ label = "Framed look", tooltip = "Off: the plain panels, for comparison or if a texture misbehaves.", get = Get("skin", true), set = Set("skin") }
        panel:Part("Content")
        panel:Checkbox{ label = "Bank side", tooltip = "At a banker, show the bank on the left and transfer items with Square.",
            get = Get("bank", true), set = Set("bank") }
        panel:Checkbox{ label = "Vendor side", tooltip = "At a vendor, show goods and buyback on the left; Square sells bag items.",
            get = Get("vendor", true), set = Set("vendor") }
        panel:Checkbox{ label = "Close when combat starts", get = Get("combatClose", true), set = Set("combatClose") }
        panel:Group("Sizes for the whole window")
        panel:Note("Each part's tab follows these until you move one of its own sliders. Big is fine: lists and grids scroll.")
        local function Master(label, key, what, kind, tooltip)
            panel:Slider{ label = label, tooltip = tooltip, min = Range(kind .. "_MIN", 8), max = Range(kind .. "_MAX", 96),
                step = 1, format = "%d", get = MasterGet(key, what), set = Set(key) }
        end
        panel:Slider{ label = "Text size", tooltip = "Item names, stats, prices, counts and the info text.",
            min = Range("TEXT_MIN", 8), max = Range("TEXT_MAX", 96), step = 1, format = "%d",
            get = Get("textSize", 18), set = Set("textSize") }
        Master("Heading size", "headSize", "head", "HEAD", "Titles, section headers and the info halves' titles. Follows the text size plus 6 until you move it.")
        Master("Tab size", "tabSize", "tab", "TAB", "The icon tabs: label, count and icon. Follows the text size until you move it.")
        Master("Button hints size", "hintSize", "hint", "HINT", "The button hints at the foot of the info column. Follows the text size until you move it.")
        panel:Slider{ label = "All icons", tooltip = "Multiplies every section's icon size. 100% is the standard size.",
            min = Range("ICON_MIN", 25), max = Range("ICON_MAX", 600), step = 5, format = "%d%%",
            get = Get("iconsAll", 100), set = Set("iconsAll") }
        panel:Slider{ label = "Row height", tooltip = "List rows: Stats, Upkeep, vendor goods, menus and the info text's line spacing. 100% is the standard height; a row is never shorter than its text.",
            min = Range("ROW_MIN", 50), max = Range("ROW_MAX", 300), step = 5, format = "%d%%",
            get = Get("rowSize", 100), set = Set("rowSize") }

        
        local NOTE = "These follow General until you move one. Reset puts them back."
        local function Sizes(part, opts)
            panel:Note(NOTE)
            panel:Part("Appearance")
            panel:Slider{ label = "Text", tooltip = opts.text, min = Range("TEXT_MIN", 8), max = Range("TEXT_MAX", 96), step = 1,
                format = "%d", get = PartGet(part, "text", 18), set = PartSet(part, "text") }
            panel:Slider{ label = "Headings", tooltip = opts.head, min = Range("HEAD_MIN", 8), max = Range("HEAD_MAX", 96), step = 1,
                format = "%d", get = PartGet(part, "head", 24), set = PartSet(part, "head") }
            if opts.tabs then
                panel:Slider{ label = "Tabs", tooltip = opts.tabs, min = Range("TAB_MIN", 8), max = Range("TAB_MAX", 96), step = 1,
                    format = "%d", get = PartGet(part, "tab", 18), set = PartSet(part, "tab") }
            end
            if opts.rows then
                panel:Slider{ label = "Row height", tooltip = opts.rows, min = Range("ROW_MIN", 50), max = Range("ROW_MAX", 300), step = 5,
                    format = "%d%%", get = PartGet(part, "row", 100), set = PartSet(part, "row") }
            end
        end
        local function Icons(label, key, tooltip, follow)
            panel:Slider{ label = label, tooltip = tooltip, min = Range("ICON_MIN", 25), max = Range("ICON_MAX", 600), step = 5,
                format = "%d%%", get = function() return Cfg()[key] or (follow and Cfg()[follow]) or 100 end, set = Set(key) }
        end
        local function ResetButton(part)
            panel:Button{ label = "Reset to General", width = 160, tooltip = "Puts this tab's sizes back to following General.",
                onClick = function() ResetPart(part); panel:Refresh() end }
        end

        panel:SubSection("Character")
        Sizes("character", { text = "The stats and upkeep lines, the name, level and item level, and messages.",
            head = "The Character title, and the character's name.",
            tabs = "The Gear, Stats and Upkeep tabs.", rows = "The Stats and Upkeep rows. Never shorter than their text." })
        Icons("Equipped items", "iconsDoll", "The paper doll's slots. Stops growing where the doll would leave the column.")
        Icons("Armor chest", "iconsChest", "The armor chest under the doll.")
        ResetButton("character")

        panel:SubSection("Info")
        panel:Note(NOTE)
        panel:Part("Appearance")
        panel:Slider{ label = "Text", tooltip = "The item information, messages, and the menus and prompts that open in the info column.",
            min = Range("TEXT_MIN", 8), max = Range("TEXT_MAX", 96), step = 1, format = "%d",
            get = PartGet("info", "text", 18), set = PartSet("info", "text") }
        panel:Slider{ label = "Headings", tooltip = "The Info title and the titles of its two halves.",
            min = Range("HEAD_MIN", 8), max = Range("HEAD_MAX", 96), step = 1, format = "%d",
            get = PartGet("info", "head", 24), set = PartSet("info", "head") }
        panel:Slider{ label = "Row height", tooltip = "Menu and prompt rows, and the space between info lines. Never shorter than their text.",
            min = Range("ROW_MIN", 50), max = Range("ROW_MAX", 300), step = 5, format = "%d%%",
            get = PartGet("info", "row", 100), set = PartSet("info", "row") }
        panel:Slider{ label = "Button hints", tooltip = "The button hints at the foot of the info column.",
            min = Range("HINT_MIN", 8), max = Range("HINT_MAX", 96), step = 1, format = "%d",
            get = PartGet("info", "hint", 18), set = PartSet("info", "hint") }
        ResetButton("info")

        panel:SubSection("Bags")
        Sizes("bags", { text = "The money line, the space gauges and the counts under the bag slots.",
            head = "The Bags title.", tabs = "The Inventory, Quest, Usable, Junk and Armor tabs." })
        Icons("Inventory tabs", "iconsGrid", "The bag grid: Inventory, Quest, Usable and Armor.")
        Icons("Reagents & ammo", "iconsStrip", "The strip under the grid.")
        Icons("Bag slots", "iconsSlots", "The backpack and bag slots bar.")
        ResetButton("bags")

        panel:SubSection("Bank")
        Sizes("bank", { text = "The counts under the bank bag slots.", head = "The Bank title.",
            tabs = "The bank's tabs." })
        panel:Note("Until you move them, the bank's icons are the same size as the Bags tab's.")
        Icons("Bank grid", "bankGrid", "The bank's grid. Follows Inventory tabs on the Bags tab until you move it.", "iconsGrid")
        Icons("Bank bag slots", "bankSlots", "The bank's bag slots bar. Follows Bag slots on the Bags tab until you move it.", "iconsSlots")
        ResetButton("bank")

        panel:SubSection("Vendor")
        Sizes("vendor", { text = "Item names, prices and stock.", head = "The Vendor title.",
            tabs = "The Goods and Buyback tabs.", rows = "The goods rows, and their icons with them. Never shorter than two lines of text." })
        ResetButton("vendor")
    end,
}
