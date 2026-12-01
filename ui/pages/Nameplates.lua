



ThugUI = ThugUI or {}

local Page = {}

local function Cfg()
    ThugUIDB = ThugUIDB or {}
    ThugUIDB.Nameplates = ThugUIDB.Nameplates or {}
    return ThugUIDB.Nameplates
end






function Page.EnumOptions(enumTable)
    local options = {}
    if type(enumTable) ~= "table" then return options end
    for name, value in pairs(enumTable) do
        if type(value) == "number" then
            table.insert(options, { value = value, text = name })
        end
    end
    table.sort(options, function(a, b) return a.value < b.value end)
    return options
end



function Page.MissingCVars()
    local NP = ThugUI.Nameplates
    local missing = {}
    for _, cvarName in pairs(NP.CVARS) do
        if not NP.HasCVar(cvarName) then
            table.insert(missing, cvarName)
        end
    end
    table.sort(missing)
    return missing
end

function Page:Build(host, panel)
    local NP = ThugUI.Nameplates
    if not NP then return end

    panel:Header("Nameplates")
    panel:Note("Blizzard's own Options → Nameplates still applies; this page is "
        .. "the handful of things it does not offer plus the knobs behind them. "
        .. "Controls marked (CVar) write Blizzard's setting directly and survive "
        .. "a reset of this addon's saved variables.")

    
    
    
    panel:Section("Allies")

    panel:Checkbox{
        label = "Show names only while out of combat",
        tooltip = "Applies to friendly players — it drives Blizzard's own "
            .. "name-only mode, which is player-only. Health bars return the "
            .. "moment you enter combat.",
        get = function()
            return Cfg().friendly and Cfg().friendly.nameOnlyOutOfCombat or false
        end,
        set = function(v)
            NP:SetFriendlyNameOnly(v)
        end,
    }

    if NP.HasCVar(NP.CVARS.friendlyClassNames) then
        panel:Checkbox{
            label = "Class-colour ally names (CVar)",
            get = function() return NP.GetCVarBool(NP.CVARS.friendlyClassNames) end,
            set = function(v) NP:SetCVarSafe(NP.CVARS.friendlyClassNames, v and "1" or "0") end,
        }
    end

    if NP.HasCVar(NP.CVARS.friendlyClassBars) then
        panel:Checkbox{
            label = "Class-colour ally health bars (CVar)",
            get = function() return NP.GetCVarBool(NP.CVARS.friendlyClassBars) end,
            set = function(v) NP:SetCVarSafe(NP.CVARS.friendlyClassBars, v and "1" or "0") end,
        }
    end

    if NP.HasCVar(NP.CVARS.friendlyNpcs) then
        panel:Checkbox{
            label = "Show friendly NPC nameplates (CVar)",
            get = function() return NP.GetCVarBool(NP.CVARS.friendlyNpcs) end,
            set = function(v) NP:SetCVarSafe(NP.CVARS.friendlyNpcs, v and "1" or "0") end,
        }
    end

    
    
    
    panel:Section("Enemies")

    panel:Checkbox{
        label = "Show names only while out of combat",
        tooltip = "Hides the health and cast bars on hostile plates until combat "
            .. "starts; the name stays clickable.",
        get = function()
            return Cfg().enemy and Cfg().enemy.nameOnlyOutOfCombat or false
        end,
        set = function(v)
            NP:SetEnemyNameOnly(v)
        end,
    }

    panel:Color{
        label = "Name colour in name-only mode",
        get = function()
            local color = Cfg().enemy and Cfg().enemy.nameOnlyColor or {1.0, 0.25, 0.25}
            return color[1], color[2], color[3]
        end,
        set = function(r, g, b)
            NP:SetEnemyNameOnlyColor(r, g, b)
        end,
    }

    if NP.HasCVar(NP.CVARS.enemyClassBars) then
        panel:Checkbox{
            label = "Class-colour enemy player health bars (CVar)",
            get = function() return NP.GetCVarBool(NP.CVARS.enemyClassBars) end,
            set = function(v) NP:SetCVarSafe(NP.CVARS.enemyClassBars, v and "1" or "0") end,
        }
    end

    
    
    if NP.HasCVar(NP.THREAT_CVAR) then
        panel:Note("Threat (Blizzard's): shown on enemy plates while you are in a group; "
            .. "nothing is shown solo. Damage and healers see how close they are to pulling, tanks how "
            .. "close they are to losing it.")
        for _, bit in ipairs(NP.THREAT_BITS) do
            panel:Checkbox{
                label = bit.label .. " (CVar)",
                get = function() return NP.GetThreatBit(bit) end,
                set = function(v) NP:SetThreatBit(bit, v) end,
            }
        end
    end

    
    
    
    panel:Section("Target")

    panel:Checkbox{
        label = "Outline my current target",
        tooltip = "Draws a coloured outline around the target's health bar and "
            .. "hides Blizzard's white one; on a name-only plate the name takes "
            .. "the colour instead.",
        get = function()
            
            
            local t = Cfg().target
            if t and t.highlight ~= nil then return t.highlight end
            return true
        end,
        set = function(v)
            NP:SetTargetHighlight(v)
        end,
    }

    panel:Color{
        label = "Outline colour",
        get = function()
            local color = Cfg().target and Cfg().target.color or {1.0, 0.82, 0.0}
            return color[1], color[2], color[3]
        end,
        set = function(r, g, b)
            NP:SetTargetColor(r, g, b)
        end,
    }

    panel:Slider{
        label = "Outline thickness",
        min = 1, max = 4, step = 1,
        format = "%d",
        get = function()
            return Cfg().target and Cfg().target.thickness or 2
        end,
        set = function(v)
            NP:SetTargetThickness(v)
        end,
    }

    
    
    
    panel:Section("Custom tracking")
    panel:Note("Markers only you can see. ThugUI never turns nameplates on for you; if a marker cannot show, the reason is in red below.")

    local function Tracking()
        Cfg().tracking = Cfg().tracking or {}
        return Cfg().tracking
    end

    local symbols = {
        { value = "class", text = "Class icon" },
        { value = "none", text = "Circle only" },
        { value = "star", text = "Star" },
        { value = "circle", text = "Circle" },
        { value = "diamond", text = "Diamond" },
        { value = "triangle", text = "Triangle" },
        { value = "moon", text = "Moon" },
        { value = "square", text = "Square" },
        { value = "cross", text = "Cross" },
        { value = "skull", text = "Skull" },
    }

    local function RefreshTracking()
        NP:RefreshTracking()
        Page:RefreshTracking()
    end

    
    Page.trackingSetters = {}
    Page.trackingEdgeSetters = {}
    local function Setter(values, fn)
        table.insert(Page.trackingSetters, { values = values, set = fn })
        return fn
    end

    panel:Checkbox{
        label = "Show tracking markers",
        get = function()
            return Tracking().enabled ~= false
        end,
        set = Setter({ true }, function(value)
            Tracking().enabled = value
            RefreshTracking()
        end),
    }

    panel:Slider{
        label = "Size",
        min = 10,
        max = 32,
        step = 1,
        format = "%d",
        get = function()
            return Tracking().size or 18
        end,
        set = Setter({ 20 }, function(value)
            Tracking().size = value
            RefreshTracking()
        end),
    }

    panel:Slider{
        label = "Height above name",
        min = -10,
        max = 30,
        step = 1,
        format = "%d",
        get = function()
            return Tracking().offsetY or 4
        end,
        set = Setter({ 6 }, function(value)
            Tracking().offsetY = value
            RefreshTracking()
        end),
    }

    panel:Slider{
        label = "Edge arrow size",
        min = 16,
        max = 40,
        step = 1,
        format = "%d",
        get = function()
            return Tracking().edgeSize or 24
        end,
        set = Setter({ 28 }, function(value)
            Tracking().edgeSize = value
            RefreshTracking()
        end),
    }

    local function Row(label, key, default)
        panel:Label(label)
        panel:Checkbox{
            label = "Show " .. label:lower(),
            get = function()
                local row = Tracking()[key] or default
                return row.on == true
            end,
            set = Setter({ true }, function(value)
                local row = Tracking()[key] or default
                Tracking()[key] = row
                row.on = value
                RefreshTracking()
            end),
        }
        panel:Dropdown{
            label = label .. " symbol",
            options = symbols,
            get = function()
                local row = Tracking()[key] or default
                return row.symbol or default.symbol
            end,
            set = Setter({ "skull" }, function(value)
                local row = Tracking()[key] or default
                Tracking()[key] = row
                row.symbol = value
                RefreshTracking()
            end),
        }
        panel:Color{
            label = label .. " colour",
            get = function()
                local row = Tracking()[key] or default
                local color = row.color or default.color
                return color[1], color[2], color[3]
            end,
            set = Setter({ .2, .4, .6 }, function(r, g, b)
                local row = Tracking()[key] or default
                Tracking()[key] = row
                row.color = { r, g, b }
                RefreshTracking()
            end),
        }
        if key == "leader" then
            local function SetLeaderEdge(value)
                local row = Tracking()[key] or default
                Tracking()[key] = row
                row.edge = value
                RefreshTracking()
            end
            panel:Checkbox{
                label = "Arrow at the screen edge when off screen",
                get = function()
                    local row = Tracking()[key] or default
                    return row.edge ~= false
                end,
                set = Setter({ false }, SetLeaderEdge),
            }
            table.insert(Page.trackingEdgeSetters, SetLeaderEdge)
        end
    end

    Row("Focus", "focus", { on = false, symbol = "class", color = { 1, .82, 0 } })
    Row("Party leader", "leader", { on = false, symbol = "star", color = { .3, .8, 1 } })
    Row("Pet", "pet", { on = false, symbol = "none", color = { .4, 1, .4 } })

    panel:Label("Characters")
    Page.trackingAddName = nil
    panel:Dropdown{
        label = "Party or recent player",
        options = function()
            return NP:GetTrackingOptions()
        end,
        get = function()
            return Page.trackingAddName
        end,
        set = Setter({ "Picker-Home" }, function(value)
            Page.trackingAddName = value
        end),
    }
    Page.trackingAddButton = panel:Button{
        label = "Add",
        onClick = function()
            local tracking = Tracking()
            local name = Page.trackingAddName
            tracking.chars = tracking.chars or {}
            if not name then
                return
            end
            for _, row in ipairs(tracking.chars) do
                if row.name == name then
                    Page.trackingAddName = nil
                    Page:RefreshTracking()
                    return
                end
            end
            table.insert(tracking.chars, {
                name = name,
                on = true,
                edge = true,
                symbol = "class",
                color = { 1, 1, 1 },
            })
            
            Page.trackingAddName = nil
            RefreshTracking()
        end,
    }

    
    
    
    Page.trackingRows = {}
    for index = 1, 10 do
        local row = {}
        row.name = panel:Label("")
        row.enabled = panel:Checkbox{
            label = "Show",
            get = function()
                local entry = Tracking().chars and Tracking().chars[index]
                return entry and entry.on or false
            end,
            set = Setter({ true }, function(value)
                local entry = Tracking().chars and Tracking().chars[index]
                if entry then
                    entry.on = value
                    RefreshTracking()
                end
            end),
        }
        row.symbolLabel = panel:Label("Symbol")
        row.symbol = panel:Dropdown{
            options = symbols,
            get = function()
                local entry = Tracking().chars and Tracking().chars[index]
                return entry and entry.symbol or "class"
            end,
            set = Setter({ "moon" }, function(value)
                local entry = Tracking().chars and Tracking().chars[index]
                if entry then
                    entry.symbol = value
                    RefreshTracking()
                end
            end),
        }
        row.colorLabel = panel:Label("Colour")
        row.color = panel:Color{
            get = function()
                local entry = Tracking().chars and Tracking().chars[index]
                local color = entry and entry.color or { 1, 1, 1 }
                return color[1], color[2], color[3]
            end,
            set = Setter({ .3, .5, .7 }, function(r, g, b)
                local entry = Tracking().chars and Tracking().chars[index]
                if entry then
                    entry.color = { r, g, b }
                    RefreshTracking()
                end
            end),
        }
        local function SetCharEdge(value)
            local entry = Tracking().chars and Tracking().chars[index]
            if entry then
                entry.edge = value
                RefreshTracking()
            end
        end
        row.edge = panel:Checkbox{
            label = "Arrow at the screen edge when off screen",
            get = function()
                local entry = Tracking().chars and Tracking().chars[index]
                return entry and entry.edge ~= false or false
            end,
            set = Setter({ false }, SetCharEdge),
        }
        table.insert(Page.trackingEdgeSetters, SetCharEdge)
        row.remove = panel:Button{
            label = "Remove",
            onClick = function()
                local chars = Tracking().chars
                if chars and chars[index] then
                    table.remove(chars, index)
                    RefreshTracking()
                end
            end,
        }
        Page.trackingRows[index] = row

        panel:Register({
            Refresh = function()
                local entry = Tracking().chars and Tracking().chars[index]
                local shown = entry ~= nil
                row.name:SetText(shown and entry.name or "")
                row.name:SetShown(shown)
                row.enabled:SetShown(shown)
                row.symbolLabel:SetShown(shown)
                row.symbol:SetShown(shown)
                row.colorLabel:SetShown(shown)
                row.color:SetShown(shown)
                row.edge:SetShown(shown)
                row.remove:SetShown(shown)
            end,
        })
    end

    local function Warning(text, active)
        local note = panel:Note(text)
        
        
        ThugUI.Theme:Paint(note, "warning")
        Page.trackingWarnings = Page.trackingWarnings or {}
        Page.trackingWarnings[text] = note
        panel:Register({
            Refresh = function()
                note:SetShown(active())
            end,
        })
    end

    local function FriendlyCVar()
        if NP.HasCVar("nameplateShowFriendlyPlayers") then
            return "nameplateShowFriendlyPlayers"
        end
        if NP.HasCVar("nameplateShowFriends") then
            return "nameplateShowFriends"
        end
    end

    local function AnyCharacterEnabled()
        for _, row in ipairs(Tracking().chars or {}) do
            if row.on then
                return true
            end
        end
        return false
    end

    Warning("Enemy nameplates are off (Options > Nameplates > Enemy Units, or V): an enemy focus will not get a marker.", function()
        return Tracking().focus and Tracking().focus.on
            and NP.HasCVar("nameplateShowEnemies")
            and not NP.GetCVarBool("nameplateShowEnemies")
    end)
    Warning("Friendly player nameplates are off (Options > Nameplates > Friendly Player Units, or Shift-V): party leader and character markers will not show.", function()
        local cvar = FriendlyCVar()
        return cvar and ((Tracking().focus and Tracking().focus.on)
            or (Tracking().leader and Tracking().leader.on)
            or AnyCharacterEnabled()) and not NP.GetCVarBool(cvar)
    end)
    Warning("Friendly minion nameplates are off (Options > Nameplates > Minions, under Friendly Player Units): your pet will not get a marker.", function()
        return Tracking().pet and Tracking().pet.on
            and NP.HasCVar("nameplateShowFriendlyPlayerMinions")
            and not NP.GetCVarBool("nameplateShowFriendlyPlayerMinions")
    end)
    Warning("Friendly NPC nameplates are off: your focus will not get a marker.", function()
        return Tracking().focus and Tracking().focus.on
            and NP:TrackingFocusIsFriendlyNPC()
            and NP.HasCVar("nameplateShowFriendlyNpcs")
            and not NP.GetCVarBool("nameplateShowFriendlyNpcs")
    end)

    local instanceNote = panel:Note("In dungeons and raids Blizzard hides friendly nameplates from addons: friendly markers cannot show here.")
    ThugUI.Theme:Paint(instanceNote, "warning")
    panel:Register({
        Refresh = function()
            local inInstance, instanceType = IsInInstance()
            instanceNote:SetShown(inInstance and (instanceType == "party" or instanceType == "raid"))
        end,
    })

    local edgeNote = panel:Note("Edge arrows: the party leader and characters in your group, when the game gives their position (open world). Focus, pet and characters not in your group cannot have one: the game gives no position for them, and nameplates vanish off screen.")
    ThugUI.Theme:Paint(edgeNote, "note")

    Page.trackingPanel = panel
    Page:RefreshTracking()

    
    
    
    panel:Section("Level")

    panel:Checkbox{
        label = "Show the unit's level inside the bar",
        tooltip = "Displays the unit's level as text at the right end of the health bar. "
            .. "Coloured like the default UI's target frame: grey for higher level, "
            .. "green for lower level, yellow for equal, orange to red for harder, "
            .. "and gold for non-attackable. Shows ?? when the level is unknown.",
        get = function()
            return Cfg().level and Cfg().level.show or false
        end,
        set = function(v)
            NP:SetLevelShown(v)
        end,
    }

    panel:Slider{
        label = "Size",
        min = 8, max = 16, step = 1,
        format = "%d",
        get = function()
            return Cfg().level and Cfg().level.size or 10
        end,
        set = function(v)
            NP:SetLevelSize(v)
        end,
    }

    
    panel:Dropdown{
        label = "Normal font",
        options = NP.FONTS,
        get = function()
            return Cfg().level and Cfg().level.fonts and Cfg().level.fonts.normal or "Fonts\\FRIZQT__.TTF"
        end,
        set = function(v)
            NP:SetLevelFont("normal", v)
        end,
    }

    panel:Dropdown{
        label = "Elite font",
        options = NP.FONTS,
        get = function()
            return Cfg().level and Cfg().level.fonts and Cfg().level.fonts.elite or "Fonts\\FRIZQT__.TTF"
        end,
        set = function(v)
            NP:SetLevelFont("elite", v)
        end,
    }

    panel:Dropdown{
        label = "Rare font",
        options = NP.FONTS,
        get = function()
            return Cfg().level and Cfg().level.fonts and Cfg().level.fonts.rare or "Fonts\\MORPHEUS.TTF"
        end,
        set = function(v)
            NP:SetLevelFont("rare", v)
        end,
    }

    panel:Dropdown{
        label = "Boss font",
        options = NP.FONTS,
        get = function()
            return Cfg().level and Cfg().level.fonts and Cfg().level.fonts.boss or "Fonts\\SKURRI.TTF"
        end,
        set = function(v)
            NP:SetLevelFont("boss", v)
        end,
    }

    
    
    
    panel:Section("Bars")

    panel:Checkbox{
        label = "Hide the border frame around health bars",
        tooltip = "Replaces Blizzard's bar frame with a flat dark backdrop the "
            .. "size of the bar.",
        get = function()
            return Cfg().bars and Cfg().bars.hideBorder or false
        end,
        set = function(v)
            NP:SetHideBorder(v)
        end,
    }

    
    if NP.fullCurve then
        panel:Checkbox{
            label = "Hide the health bar while the unit is at full health",
            tooltip = "The bar fades in the moment health changes and out again at full; "
                .. "your current target's bar always shows.",
            get = function()
                return Cfg().bars and Cfg().bars.hideWhenFull or false
            end,
            set = function(v)
                NP:SetHideWhenFull(v)
            end,
        }
    else
        panel:Checkbox{
            label = "Hide the health bar while the unit is at full health (unavailable on this client)",
            tooltip = "",
            get = function()
                return false
            end,
            set = function(v)
                if ThugUI.Diagnostics then
                    ThugUI.Diagnostics:Log("NAMEPLATES", "hideWhenFull is unavailable: C_CurveUtil or Enum.LuaCurveType missing")
                end
            end,
        }
    end

    
    if NP.HasCVar(NP.CVARS.style) then
        local styleOptions = Page.EnumOptions(Enum and Enum.NamePlateStyle)
        if #styleOptions > 0 then
            panel:Dropdown{
                label = "Style (CVar)",
                options = styleOptions,
                get = function()
                    return NP.GetCVarNumber(NP.CVARS.style, 0)
                end,
                set = function(v)
                    NP:SetCVarSafe(NP.CVARS.style, v)
                end,
            }
        end
    end

    
    if NP.HasCVar(NP.CVARS.size) then
        local sizeOptions = Page.EnumOptions(Enum and Enum.NamePlateSize)
        if #sizeOptions > 0 then
            panel:Dropdown{
                label = "Size (CVar)",
                options = sizeOptions,
                get = function()
                    return NP.GetCVarNumber(NP.CVARS.size, 0)
                end,
                set = function(v)
                    NP:SetCVarSafe(NP.CVARS.size, v)
                end,
            }
        end
    end

    if NP.HasCVar(NP.CVARS.globalScale) then
        panel:Slider{
            label = "Global scale (CVar)",
            min = 0.5, max = 2.0, step = 0.05,
            format = "%.2f",
            get = function()
                return NP.GetCVarNumber(NP.CVARS.globalScale, 1.0)
            end,
            set = function(v)
                NP:SetCVarSafe(NP.CVARS.globalScale, v)
            end,
        }
    end

    if NP.HasCVar(NP.CVARS.occludedAlpha) then
        panel:Slider{
            label = "Faded (occluded) alpha (CVar)",
            min = 0, max = 1, step = 0.05,
            format = "%.2f",
            get = function()
                return NP.GetCVarNumber(NP.CVARS.occludedAlpha, 0.5)
            end,
            set = function(v)
                NP:SetCVarSafe(NP.CVARS.occludedAlpha, v)
            end,
        }
    end

    if NP.HasCVar(NP.CVARS.minAlpha) then
        panel:Slider{
            label = "Minimum alpha (CVar)",
            min = 0, max = 1, step = 0.05,
            format = "%.2f",
            get = function()
                return NP.GetCVarNumber(NP.CVARS.minAlpha, 0.1)
            end,
            set = function(v)
                NP:SetCVarSafe(NP.CVARS.minAlpha, v)
            end,
        }
    end

    
    local missingCVars = Page.MissingCVars()
    if #missingCVars > 0 then
        panel:Note("CVars not found on this client: " .. table.concat(missingCVars, ", "))
    end
end

function Page:RefreshTracking()
    if self.trackingPanel then
        self.trackingPanel:Refresh()
    end
end

ThugUI.Nameplates.Page = Page

ThugUI.Window:RegisterPage{
    id = "nameplates",
    
    scopeKeys = { "Nameplates" },
    category = "combat",
    order = 40,
    summary = "Name-only plates out of combat, class colours, level text.",
    title = "Nameplates",
    build = function(host, panel) Page:Build(host, panel) end,
    refresh = function()
        Page:RefreshTracking()
    end,
}
