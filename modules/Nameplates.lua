










ThugUI = ThugUI or {}

local NP = {}
ThugUI.Nameplates = NP


NP.CVARS = {
    friendlyNameOnly = "nameplateShowOnlyNameForFriendlyPlayerUnits",
    friendlyClassNames = "nameplateUseClassColorForFriendlyPlayerUnitNames",
    friendlyClassBars = "nameplateShowFriendlyClassColor",
    friendlyNpcs = "nameplateShowFriendlyNpcs",
    enemyClassBars = "nameplateShowClassColor",
    style = "nameplateStyle",
    size = "nameplateSize",
    globalScale = "nameplateGlobalScale",
    occludedAlpha = "nameplateOccludedAlphaMult",
    minAlpha = "nameplateMinAlpha",
}


NP.inCombat = false


NP.plates = setmetatable({}, { __mode = "k" })     
NP.styled = setmetatable({}, { __mode = "k" })     
NP.targets = setmetatable({}, { __mode = "k" })    
NP.backdrops = setmetatable({}, { __mode = "k" })  
NP.outlines = setmetatable({}, { __mode = "k" })   
NP.levels = setmetatable({}, { __mode = "k" })     
NP.fullTouched = setmetatable({}, { __mode = "k" }) 


NP.borderTouched = setmetatable({}, { __mode = "k" })
NP.selectionTouched = setmetatable({}, { __mode = "k" })


NP.fullCurve = nil


NP.playerLevel = 1


NP.FONTS = {
    { value = "Fonts\\FRIZQT__.TTF", text = "Friz Quadrata" },
    { value = "Fonts\\ARIALN.TTF", text = "Arial Narrow" },
    { value = "Fonts\\MORPHEUS.TTF", text = "Morpheus" },
    { value = "Fonts\\SKURRI.TTF", text = "Skurri" },
}



local function HealthBarOf(uf)
    if type(uf) ~= "table" or type(uf.HealthBarsContainer) ~= "table" then return nil end
    local hb = uf.HealthBarsContainer.healthBar
    if type(hb) ~= "table" then return nil end
    return hb
end





function NP.HasCVar(name)
    local ok, result = pcall(function()
        return C_CVar and C_CVar.GetCVarInfo and C_CVar.GetCVarInfo(name) ~= nil
    end)
    return ok and result or false
end

function NP.GetCVarString(name)
    return GetCVar(name) or ""
end

function NP.GetCVarNumber(name, default)
    local val = GetCVar(name)
    return val and tonumber(val) or default or 0
end

function NP.GetCVarBool(name)
    return GetCVarBool(name) or false
end









NP.THREAT_CVAR = "nameplateThreatDisplay"
NP.THREAT_BITS = {
    { key = "Progressive", index = 1, label = "Threat glow (builds as threat rises)" },
    { key = "Flash", index = 2, label = "Threat flash (when aggro changes)" },
    { key = "HealthBarColor", index = 3, label = "Threat colour on health bars" },
}

local function ThreatIndex(bit)
    local e = _G.Enum and _G.Enum.NamePlateThreatDisplay
    local v = e and e[bit.key]
    return type(v) == "number" and v or bit.index
end
NP.ThreatIndex = ThreatIndex

function NP.GetThreatBit(bit)
    if not (C_CVar and C_CVar.GetCVarBitfield) then return false end
    local ok, on = pcall(C_CVar.GetCVarBitfield, NP.THREAT_CVAR, ThreatIndex(bit))
    return ok and on == true
end

function NP:SetThreatBit(bit, on)
    local ok, err = pcall(C_CVar.SetCVarBitfield, NP.THREAT_CVAR, ThreatIndex(bit), on and true or false)
    if not ok and ThugUI.Diagnostics then
        ThugUI.Diagnostics:Log("NAMEPLATES", "SetCVarBitfield(%q, %s) failed: %s",
            NP.THREAT_CVAR, tostring(ThreatIndex(bit)), tostring(err))
    end
    return ok
end








function NP:ApplyThreatDefaultOnce()
    local cfg = ThugUIDB and ThugUIDB.Nameplates
    if type(cfg) ~= "table" or cfg.threatOnce or cfg.enabled == false then return false end
    if InCombatLockdown() or not NP.HasCVar(NP.THREAT_CVAR) then return false end
    local all = true
    for _, bit in ipairs(NP.THREAT_BITS) do
        if not NP.GetThreatBit(bit) then
            all = self:SetThreatBit(bit, true) and all
        end
    end
    if not all then return false end   
    cfg.threatOnce = true
    if ThugUI.Diagnostics then
        ThugUI.Diagnostics:Log("NAMEPLATES", "threat display: ThugUI default applied (glow, flash, health bar colour on)")
    end
    return true
end

function NP:SetCVarSafe(name, value)
    local ok, err = pcall(SetCVar, name, tostring(value))
    if not ok then
        if ThugUI.Diagnostics then
            ThugUI.Diagnostics:Log("NAMEPLATES", "SetCVar(%q, %q) failed: %s",
                name, tostring(value), tostring(err))
        end
        if self.inCombat then
            
            self._queuedCVarWrites = self._queuedCVarWrites or {}
            table.insert(self._queuedCVarWrites, { name, value })
        end
        return false
    end
    return true
end





function NP.LevelClass(classification)
    
    if classification == "worldboss" then
        return "boss"
    elseif classification == "rare" or classification == "rareelite" then
        return "rare"
    elseif classification == "elite" then
        return "elite"
    else
        return "normal"
    end
end

function NP.LevelText(level, classification)
    
    
    
    if type(level) ~= "number" or level < 1 then
        return "??"
    end
    local text = tostring(level)
    if classification == "elite" or classification == "rareelite" then
        text = text .. "+"
    end
    return text
end

function NP.LevelColor(playerLevel, level, canAttack)
    
    
    
    
    if type(level) ~= "number" or level < 1 then
        return 1, 0.1, 0.1
    end
    if canAttack and GetRelativeDifficultyColor then
        local color = GetRelativeDifficultyColor(playerLevel, level)
        if type(color) == "table" then
            return color.r or 1, color.g or 0, color.b or 0
        end
    end
    if UNIT_LEVEL_NON_ATTACKABLE then
        return UNIT_LEVEL_NON_ATTACKABLE.r or 1, UNIT_LEVEL_NON_ATTACKABLE.g or 0.82, UNIT_LEVEL_NON_ATTACKABLE.b or 0
    end
    return 1, 0.82, 0
end

function NP.ReadLevel(unit)
    
    
    local level, classification, canAttack

    local ok1, lv = pcall(UnitLevel, unit)
    if ok1 and not issecretvalue(lv) then
        level = lv
    end

    local ok2, cls = pcall(UnitClassification, unit)
    if ok2 and not issecretvalue(cls) then
        classification = cls
    end

    local ok3, canAtk = pcall(UnitCanAttack, "player", unit)
    if ok3 and not issecretvalue(canAtk) then
        canAttack = canAtk
    end

    return level, classification, canAttack
end





function NP:SyncFriendlyCVar()
    local cfg = ThugUIDB.Nameplates or {}
    local friendly = cfg.friendly or {}
    if not friendly.nameOnlyOutOfCombat then
        return
    end

    local desired = self.inCombat and "0" or "1"
    self:SetCVarSafe(self.CVARS.friendlyNameOnly, desired)
end

function NP:SetFriendlyNameOnly(enabled)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.friendly then cfg.friendly = {} end

    if enabled then
        
        if cfg.friendly.savedShowOnlyNames == nil then
            cfg.friendly.savedShowOnlyNames = self.GetCVarString(self.CVARS.friendlyNameOnly)
        end
        cfg.friendly.nameOnlyOutOfCombat = true
        self:SyncFriendlyCVar()
    else
        cfg.friendly.nameOnlyOutOfCombat = false
        
        if cfg.friendly.savedShowOnlyNames ~= nil then
            self:SetCVarSafe(self.CVARS.friendlyNameOnly, cfg.friendly.savedShowOnlyNames)
            cfg.friendly.savedShowOnlyNames = nil
        end
    end
end





function NP.ShouldNameOnly(unit)
    local cfg = ThugUIDB.Nameplates or {}
    local enemy = cfg.enemy or {}

    if not enemy.nameOnlyOutOfCombat or NP.inCombat then
        return false
    end

    
    
    
    local ok, isPlayer = pcall(UnitIsUnit, unit, "player")
    if not ok or issecretvalue(isPlayer) or isPlayer then
        return false
    end

    
    
    local ok2, isFriend = pcall(UnitIsFriend, "player", unit)
    if not ok2 or issecretvalue(isFriend) then
        return false
    end

    return not isFriend
end

function NP:ApplyToUnit(unit)
    local base = C_NamePlate.GetNamePlateForUnit(unit)
    if not base or base:IsForbidden() then
        return
    end

    local uf = base.UnitFrame
    if not uf or uf:IsForbidden() then
        return
    end

    local nameOnly = self.ShouldNameOnly(unit)
    local wasNameOnly = self.plates[uf] == true

    
    
    
    
    if not nameOnly and not wasNameOnly then
        
        
        self:StylePlate(uf, unit)
        return
    end

    
    
    if type(uf.HealthBarsContainer) == "table" then
        uf.HealthBarsContainer:SetShown(not nameOnly)
    end
    if type(uf.CastBarsContainer) == "table" then
        uf.CastBarsContainer:SetShown(not nameOnly)
    end

    
    self.plates[uf] = nameOnly or nil

    
    if nameOnly then
        if type(uf.name) == "table" then
            uf.name:Show()
            local color = self.NameColorFor(uf)
            uf.name:SetTextColor(color[1], color[2], color[3])
        end
    else
        
        
        
        
        
        if type(uf.name) == "table" then
            local ok = pcall(CompactUnitFrame_UpdateName, uf)
            if not ok and ThugUI.Diagnostics then
                ThugUI.Diagnostics:Log("NAMEPLATES", "CompactUnitFrame_UpdateName threw for unit %q", unit)
            end
        end
    end

    
    self:StylePlate(uf, unit)
end

function NP:ApplyAll()
    local plates = C_NamePlate.GetNamePlates()
    if not plates then
        return
    end

    for _, base in ipairs(plates) do
        local unit = base.namePlateUnitToken or (base.GetUnit and base:GetUnit())
        if unit then
            self:ApplyToUnit(unit)
        end
        
        
        if type(base.UnitFrame) == "table" then
            self:StylePlate(base.UnitFrame, unit)
        end
    end
end

function NP:SetEnemyNameOnly(enabled)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.enemy then cfg.enemy = {} end
    cfg.enemy.nameOnlyOutOfCombat = enabled
    self:ApplyAll()
end

function NP:SetEnemyNameOnlyColor(r, g, b)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.enemy then cfg.enemy = {} end
    cfg.enemy.nameOnlyColor = {r, g, b}
    self:ApplyAll()
end





function NP.NameColorFor(uf)
    
    
    
    if NP.targets[uf] then
        local cfg = ThugUIDB.Nameplates or {}
        local target = cfg.target or {}
        if target.highlight then
            return target.color
        end
    end
    local cfg = ThugUIDB.Nameplates or {}
    local enemy = cfg.enemy or {}
    return enemy.nameOnlyColor or {1.0, 0.25, 0.25}
end

local function LayoutOutline(hb, thickness)
    
    local outlines = NP.outlines[hb]
    if not outlines then return end

    local top, bottom, left, right = outlines.top, outlines.bottom, outlines.left, outlines.right
    local t = thickness or 2

    
    if top then
        top:ClearAllPoints()
        top:SetPoint("TOPLEFT", hb, "TOPLEFT", -t, t)
        top:SetPoint("TOPRIGHT", hb, "TOPRIGHT", t, t)
        top:SetHeight(t)
    end

    
    if bottom then
        bottom:ClearAllPoints()
        bottom:SetPoint("BOTTOMLEFT", hb, "BOTTOMLEFT", -t, -t)
        bottom:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", t, -t)
        bottom:SetHeight(t)
    end

    
    if left then
        left:ClearAllPoints()
        left:SetPoint("TOPLEFT", hb, "TOPLEFT", -t, t)
        left:SetPoint("BOTTOMLEFT", hb, "BOTTOMLEFT", -t, -t)
        left:SetWidth(t)
    end

    
    if right then
        right:ClearAllPoints()
        right:SetPoint("TOPRIGHT", hb, "TOPRIGHT", t, t)
        right:SetPoint("BOTTOMRIGHT", hb, "BOTTOMRIGHT", t, -t)
        right:SetWidth(t)
    end
end

function NP:StylePlate(uf, unit)
    
    
    
    local hb = HealthBarOf(uf)
    if not hb then return end

    
    if not NP.styled[hb] then
        
        
        
        local backdrop = hb:CreateTexture(nil, "BACKGROUND", nil, -1)
        backdrop:SetAllPoints(hb)
        backdrop:SetColorTexture(0, 0, 0, 0.6)
        backdrop:Hide()
        NP.backdrops[hb] = backdrop

        
        local top = hb:CreateTexture(nil, "OVERLAY", nil, 7)
        local bottom = hb:CreateTexture(nil, "OVERLAY", nil, 7)
        local left = hb:CreateTexture(nil, "OVERLAY", nil, 7)
        local right = hb:CreateTexture(nil, "OVERLAY", nil, 7)
        top:Hide()
        bottom:Hide()
        left:Hide()
        right:Hide()
        NP.outlines[hb] = { top = top, bottom = bottom, left = left, right = right }
        local cfg = ThugUIDB.Nameplates or {}
        LayoutOutline(hb, (cfg.target and cfg.target.thickness) or 2)

        
        
        if type(hb.SetIsTarget) == "function" then
            hooksecurefunc(hb, "SetIsTarget", function(_, isTarget)
                NP:OnTargetChanged(uf, hb, isTarget)
            end)
        elseif ThugUI.Diagnostics then
            ThugUI.Diagnostics:Log("NAMEPLATES", "SetIsTarget method not found on health bar")
        end

        
        NP.targets[uf] = (hb.isTarget == true)

        
        local levelText = hb:CreateFontString(nil, "OVERLAY", "GameFontNormalSmall")
        levelText:SetJustifyH("RIGHT")
        levelText:SetPoint("RIGHT", hb, "RIGHT", -4, 0)
        NP.levels[hb] = levelText

        NP.styled[hb] = true
    end

    
    self:ApplyBorder(hb)
    self:UpdateTargetLook(uf, hb)
    self:UpdateLevel(uf, hb, unit)
    self:UpdateFullHide(uf, unit)
end

function NP:ApplyBorder(hb)
    
    if not hb or type(hb) ~= "table" then
        return
    end

    local cfg = ThugUIDB.Nameplates or {}
    local bars = cfg.bars or {}
    local hideBorder = bars.hideBorder

    
    
    if not hideBorder and not NP.borderTouched[hb] then
        return
    end

    local backdrop = NP.backdrops[hb]
    if hideBorder then
        
        if type(hb.bgTexture) == "table" then
            hb.bgTexture:SetAlpha(0)
            NP.borderTouched[hb] = true
        end
        if backdrop then
            backdrop:Show()
        end
    else
        
        if type(hb.bgTexture) == "table" then
            hb.bgTexture:SetAlpha(1)
        end
        if backdrop then
            backdrop:Hide()
        end
    end
end

function NP:OnTargetChanged(uf, hb, isTarget)
    
    
    if issecretvalue(isTarget) then
        return
    end

    NP.targets[uf] = (isTarget == true)
    self:UpdateTargetLook(uf, hb)
    
    
    
    if type(uf) == "table" and uf.HealthBarsContainer then
        local unit = uf.namePlateUnitToken
        if unit then
            self:UpdateFullHide(uf, unit)
        end
    end
end

function NP:UpdateTargetLook(uf, hb)
    
    
    if not hb or type(hb) ~= "table" then
        return
    end

    local cfg = ThugUIDB.Nameplates or {}
    local target = cfg.target or {}
    local isTarget = NP.targets[uf]
    local isNameOnly = NP.plates[uf]

    
    local outlines = NP.outlines[hb]
    if outlines and not isNameOnly then
        
        local show = target.highlight and isTarget
        local color = target.color or {1.0, 0.82, 0.0}
        for _, texture in pairs(outlines) do
            if show then
                texture:SetColorTexture(color[1], color[2], color[3], 1)
                texture:Show()
            else
                texture:Hide()
            end
        end
    end

    
    
    
    local shouldHideSelectedBorder = target.highlight and isTarget and not isNameOnly
    if type(hb.selectedBorder) == "table" then
        if shouldHideSelectedBorder then
            hb.selectedBorder:SetAlpha(0)
            NP.selectionTouched[hb] = true
        elseif NP.selectionTouched[hb] then
            hb.selectedBorder:SetAlpha(1)
        end
    end

    
    if isNameOnly and type(uf.name) == "table" then
        local color = NP.NameColorFor(uf)
        uf.name:SetTextColor(color[1], color[2], color[3])
    end
end

function NP:UpdateLevel(uf, hb, unit)
    
    
    
    if not hb or type(hb) ~= "table" then
        return
    end

    local cfg = ThugUIDB.Nameplates or {}
    local level = cfg.level or {}

    
    if not level.show then
        local text = NP.levels[hb]
        if text then
            text:Hide()
        end
        if type(uf.LevelFrame) == "table" then
            uf.LevelFrame:SetAlpha(1)
        end
        return
    end

    
    local lvl, classification, canAttack = NP.ReadLevel(unit)

    
    if lvl == nil and classification == nil then
        local text = NP.levels[hb]
        if text then
            text:Hide()
        end
        return
    end

    
    local text = NP.levels[hb]
    if not text then
        return
    end

    local cls = NP.LevelClass(classification)
    local fontPath = level.fonts and level.fonts[cls] or "Fonts\\FRIZQT__.TTF"
    local fontSize = level.size or 10

    text:SetFont(fontPath, fontSize, "OUTLINE")
    text:SetText(NP.LevelText(lvl, classification))
    local r, g, b = NP.LevelColor(NP.playerLevel, lvl, canAttack)
    text:SetTextColor(r, g, b)
    text:Show()

    
    if type(uf.LevelFrame) == "table" then
        uf.LevelFrame:SetAlpha(0)
    end
end

function NP:UpdateFullHide(uf, unit)
    
    
    local container = uf.HealthBarsContainer
    if type(container) ~= "table" then
        return
    end

    local cfg = ThugUIDB.Nameplates or {}
    local bars = cfg.bars or {}

    
    
    if not bars.hideWhenFull or not NP.fullCurve then
        if NP.fullTouched[uf] then
            container:SetAlpha(1)
            NP.fullTouched[uf] = nil
        end
        return
    end

    
    if NP.targets[uf] then
        container:SetAlpha(1)
        NP.fullTouched[uf] = true
        return
    end

    
    
    local ok, alpha = pcall(UnitHealthPercent, unit, true, NP.fullCurve)
    if ok then
        container:SetAlpha(alpha)
        NP.fullTouched[uf] = true
    elseif ThugUI.Diagnostics then
        ThugUI.Diagnostics:Log("NAMEPLATES", "UnitHealthPercent failed for unit %q", unit)
    end
end

function NP:SetHideBorder(v)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.bars then cfg.bars = {} end
    cfg.bars.hideBorder = v
    self:ApplyAll()
end

function NP:SetHideWhenFull(v)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.bars then cfg.bars = {} end
    cfg.bars.hideWhenFull = v
    self:ApplyAll()
end

function NP:SetTargetHighlight(v)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.target then cfg.target = {} end
    cfg.target.highlight = v
    self:ApplyAll()
end

function NP:SetTargetColor(r, g, b)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.target then cfg.target = {} end
    cfg.target.color = {r, g, b}
    self:ApplyAll()
end

function NP:SetTargetThickness(n)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.target then cfg.target = {} end
    cfg.target.thickness = n

    
    local plates = C_NamePlate.GetNamePlates()
    if plates then
        for _, base in ipairs(plates) do
            if type(base.UnitFrame) == "table" then
                local hb = HealthBarOf(base.UnitFrame)
                if hb and NP.styled[hb] then
                    LayoutOutline(hb, n)
                end
            end
        end
    end

    self:ApplyAll()
end

function NP:SetLevelShown(v)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.level then cfg.level = {} end
    cfg.level.show = v
    self:ApplyAll()
end

function NP:SetLevelSize(n)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.level then cfg.level = {} end
    cfg.level.size = n
    self:ApplyAll()
end

function NP:SetLevelFont(cls, path)
    local cfg = ThugUIDB.Nameplates or {}
    if not cfg.level then cfg.level = {} end
    if not cfg.level.fonts then cfg.level.fonts = {} end
    cfg.level.fonts[cls] = path
    self:ApplyAll()
end







NP.trackingHolders = setmetatable({}, { __mode = "k" })
NP.trackingTokens = setmetatable({}, { __mode = "k" })
NP.trackingLogs = {}
NP.trackingLeaderToken = nil
NP.edgeArrowRows = setmetatable({}, { __mode = "k" })
NP.edgeArrowPool = {}
NP.edgeArrowDriver = nil

NP.TRACKING_STRATA = "MEDIUM"
NP.TRACKING_LEVEL = 500

local RAID_SYMBOLS = { "star", "circle", "diamond", "triangle", "moon", "square", "cross", "skull" }
local RAID_SYMBOL_INDEX = {}
for i, symbol in ipairs(RAID_SYMBOLS) do
    RAID_SYMBOL_INDEX[symbol] = i
end

local function TrackingCfg()
    local cfg = ThugUIDB and ThugUIDB.Nameplates or {}
    return cfg.tracking or {}
end

function NP:TrackingLogOnce(reason, detail)
    local key = tostring(reason) .. ":" .. tostring(self.inCombat and "combat" or "rest")
    if self.trackingLogs[key] then
        return
    end
    self.trackingLogs[key] = true
    if ThugUI.Diagnostics then
        ThugUI.Diagnostics:Log("NAMEPLATES", "tracking %s: %s", tostring(reason), tostring(detail or "unknown"))
    end
end

local function PublicTrackingRead(call, reason, ...)
    local ok, a, b, c = pcall(call, ...)
    if not ok then
        NP:TrackingLogOnce(reason, a)
        return nil
    end
    if issecretvalue(a) or issecretvalue(b) or issecretvalue(c) then
        NP:TrackingLogOnce(reason, "secret value")
        return nil
    end
    return a, b, c
end

function NP:NormalizeTrackingName(name, realm)
    if issecretvalue(name) or issecretvalue(realm) then
        return nil
    end
    if name == nil then
        return nil
    end
    if type(name) ~= "string" then
        return nil
    end
    if realm == nil or realm == "" then
        realm = PublicTrackingRead(GetNormalizedRealmName, "realm")
    end
    if realm == nil or realm == "" or type(realm) ~= "string" then
        return nil
    end
    return name .. "-" .. realm
end

function NP:ReadTrackingName(unit)
    local name, realm = PublicTrackingRead(UnitName, "unit name", unit)
    if name == nil then
        return nil
    end
    local folded = self:NormalizeTrackingName(name, realm)
    if not folded then
        self:TrackingLogOnce("unit name", "missing name or realm")
    end
    return folded
end

function NP:FindTrackingGroupToken(name)
    if not name then
        return nil
    end
    local count = PublicTrackingRead(GetNumGroupMembers, "group count") or 0
    local inRaid = PublicTrackingRead(IsInRaid, "raid state")
    local last = inRaid and count or math.max(0, count - 1)
    for i = 1, last do
        local token = (inRaid and "raid" or "party") .. i
        local candidate = self:ReadTrackingName(token)
        if candidate and candidate == name then
            return token
        end
    end
    return nil
end

function NP:UpdateTrackingLeader()
    self.trackingLeaderToken = nil
    local count = PublicTrackingRead(GetNumGroupMembers, "group count") or 0
    local inRaid = PublicTrackingRead(IsInRaid, "raid state")
    local last = inRaid and count or math.max(0, count - 1)
    for i = 1, last do
        local token = (inRaid and "raid" or "party") .. i
        local leader = PublicTrackingRead(UnitIsGroupLeader, "group leader", token)
        if leader == true then
            local player = PublicTrackingRead(UnitIsUnit, "group player", token, "player")
            if player ~= true then
                self.trackingLeaderToken = token
                return
            end
        end
    end
end

local function RemoveRecentPlayer(recent, name)
    for i = #recent, 1, -1 do
        if recent[i].name == name then
            table.remove(recent, i)
        end
    end
end

function NP:UpdateRecentPlayers()
    ThugUI_Character = ThugUI_Character or {}
    local recent = ThugUI_Character.recentPlayers or {}
    ThugUI_Character.recentPlayers = recent
    local count = PublicTrackingRead(GetNumGroupMembers, "recent group count") or 0
    local inRaid = PublicTrackingRead(IsInRaid, "recent raid state")
    local last = inRaid and count or math.max(0, count - 1)
    for i = 1, last do
        local token = (inRaid and "raid" or "party") .. i
        local isPlayer = PublicTrackingRead(UnitIsUnit, "recent player", token, "player")
        if isPlayer ~= true then
            local name = self:ReadTrackingName(token)
            if name then
                local _, class = PublicTrackingRead(UnitClass, "recent class", token)
                RemoveRecentPlayer(recent, name)
                table.insert(recent, 1, {
                    name = name,
                    class = class,
                    seen = time and time() or 0,
                })
            end
        end
    end
    while #recent > 20 do
        table.remove(recent)
    end
end

local function TrackingDisplayName(name)
    if issecretvalue(name) or type(name) ~= "string" then
        return ""
    end
    local shortName, realm = name:match("^(.-)%-(.+)$")
    local playerRealm = PublicTrackingRead(GetNormalizedRealmName, "realm")
    if shortName and realm and playerRealm and realm == playerRealm then
        return shortName
    end
    return name
end

local function RecentAllyField(data, field)
    if issecretvalue(data) then
        NP:TrackingLogOnce("recent allies field", "secret character data")
        return nil
    end
    return PublicTrackingRead(function(value, key)
        return value[key]
    end, "recent allies field", data, field)
end

function NP:BlizzardRecentPlayers()
    local api = C_RecentAllies
    if type(api) ~= "table" or type(api.IsSystemEnabled) ~= "function"
        or type(api.IsRecentAllyDataReady) ~= "function" or type(api.GetRecentAllies) ~= "function" then
        return {}
    end

    local enabled = PublicTrackingRead(api.IsSystemEnabled, "recent allies enabled")
    local ready = PublicTrackingRead(api.IsRecentAllyDataReady, "recent allies ready")
    if enabled ~= true or ready ~= true then
        return {}
    end

    local allies = PublicTrackingRead(api.GetRecentAllies, "recent allies list")
    if type(allies) ~= "table" then
        return {}
    end

    local players = {}
    for _, entry in ipairs(allies) do
        local data
        if issecretvalue(entry) then
            self:TrackingLogOnce("recent allies field", "secret entry")
        else
            data = RecentAllyField(entry, "characterData")
        end
        if type(data) == "table" then
            if not self.trackingRecentFieldsLogged then
                local keys = {}
                local ok = pcall(function()
                    for key in pairs(data) do
                        if type(key) == "string" then
                            table.insert(keys, key)
                        end
                    end
                end)
                if ok then
                    table.sort(keys)
                    self.trackingRecentFieldsLogged = true
                    if ThugUI.Diagnostics then
                        ThugUI.Diagnostics:Log("NAMEPLATES", "recent allies fields: %s", table.concat(keys, ", "))
                    end
                end
            end

            local fullName = RecentAllyField(data, "fullName")
            local name = RecentAllyField(data, "name")
            local realm = RecentAllyField(data, "realmName")
            local classID = RecentAllyField(data, "classID")
            local folded
            if type(fullName) == "string" and fullName:find("%-") then
                folded = fullName
            else
                folded = self:NormalizeTrackingName(name or fullName, realm)
            end
            if folded then
                table.insert(players, { name = folded, class = classID })
            end
        end
    end
    return players
end

function NP:GetTrackingOptions()
    local options, seen = {}, {}
    local function Add(name, class)
        if name and not seen[name] then
            seen[name] = true
            table.insert(options, {
                value = name,
                text = TrackingDisplayName(name),
                class = class,
            })
        end
    end
    local count = PublicTrackingRead(GetNumGroupMembers, "options group count") or 0
    local inRaid = PublicTrackingRead(IsInRaid, "options raid state")
    local last = inRaid and count or math.max(0, count - 1)
    for i = 1, last do
        local token = (inRaid and "raid" or "party") .. i
        local isPlayer = PublicTrackingRead(UnitIsUnit, "options player", token, "player")
        if isPlayer ~= true then
            local name = self:ReadTrackingName(token)
            local _, class = PublicTrackingRead(UnitClass, "options class", token)
            Add(name, class)
        end
    end
    local recent = ThugUI_Character and ThugUI_Character.recentPlayers or {}
    for _, entry in ipairs(recent) do
        Add(entry.name, entry.class)
    end
    for _, entry in ipairs(self:BlizzardRecentPlayers()) do
        Add(entry.name, entry.class)
    end
    return options
end




local function TrackingBadge(parent)
    local badge = CreateFrame("Frame", nil, parent)
    local ring = badge:CreateTexture(nil, "OVERLAY")
    ring:SetAllPoints(badge)
    ring:SetTexture("Interface\\Buttons\\WHITE8X8")
    local mask = badge:CreateMaskTexture()
    mask:SetTexture("Interface\\Masks\\CircleMaskScalable", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(badge)
    ring:AddMaskTexture(mask)
    local symbol = badge:CreateTexture(nil, "OVERLAY", nil, 1)
    local symbolMask = badge:CreateMaskTexture()
    symbolMask:SetTexture("Interface\\Masks\\CircleMaskScalable", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    symbolMask:SetAllPoints(symbol)
    return {
        badge = badge,
        ring = ring,
        symbol = symbol,
        mask = mask,
        symbolMask = symbolMask,
    }
end

local function ApplyTrackingBadge(state, size, row, unit)
    local color = row.color or { 1, 1, 1 }
    state.badge:SetSize(size + 4, size + 4)
    state.symbol:ClearAllPoints()
    state.symbol:SetPoint("CENTER", state.badge, "CENTER")
    state.symbol:SetSize(size, size)
    state.ring:SetVertexColor(color[1] or 1, color[2] or 1, color[3] or 1, 1)
    local symbol = row.symbol or "none"
    if symbol == "class" then
        local _, class = PublicTrackingRead(UnitClass, "badge class", unit)
        local coords = class and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[class]
        if coords then
            state.symbol:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            state.symbol:SetTexCoord(coords[1], coords[2], coords[3], coords[4])
            state.symbol:SetVertexColor(1, 1, 1, 1)
            if not state.symbolMasked then
                state.symbol:AddMaskTexture(state.symbolMask)
                state.symbolMasked = true
            end
            state.symbol:Show()
        else
            state.symbol:Hide()
        end
    elseif RAID_SYMBOL_INDEX[symbol] then
        if state.symbolMasked then
            state.symbol:RemoveMaskTexture(state.symbolMask)
            state.symbolMasked = false
        end
        state.symbol:SetTexture("Interface\\TargetingFrame\\UI-RaidTargetingIcon_" .. RAID_SYMBOL_INDEX[symbol])
        state.symbol:SetTexCoord(0, 1, 0, 1)
        state.symbol:SetVertexColor(1, 1, 1, 1)
        state.symbol:Show()
    else
        state.symbol:Hide()
    end
end

local function TrackingHolder(base)
    local holder = NP.trackingHolders[base]
    if holder then
        return holder
    end
    holder = CreateFrame("Frame", nil, base)
    holder:SetAllPoints(base)
    holder:SetIgnoreParentAlpha(true)
    
    
    
    
    
    
    holder:SetFrameStrata(NP.TRACKING_STRATA)
    holder:SetFrameLevel(NP.TRACKING_LEVEL)
    local state = TrackingBadge(holder)
    state.holder = holder
    NP.trackingHolders[base] = state
    return NP.trackingHolders[base]
end

function NP:TrackingMatch(unit)
    local cfg = TrackingCfg()
    if cfg.enabled == false then
        return nil
    end
    local focus, leader, pet = cfg.focus or {}, cfg.leader or {}, cfg.pet or {}
    if focus.on then
        local match = PublicTrackingRead(UnitIsUnit, "focus", unit, "focus")
        if match == true then
            return focus
        end
    end
    for _, row in ipairs(cfg.chars or {}) do
        if row.on then
            local groupToken = self:FindTrackingGroupToken(row.name)
            local matches = groupToken and PublicTrackingRead(UnitIsUnit, "character token", unit, groupToken)
            if matches == true or (not groupToken and self:ReadTrackingName(unit) == row.name) then
                return row
            end
        end
    end
    if leader.on and self.trackingLeaderToken then
        local match = PublicTrackingRead(UnitIsUnit, "leader", unit, self.trackingLeaderToken)
        if match == true then
            return leader
        end
    end
    if pet.on then
        local match = PublicTrackingRead(UnitIsUnit, "pet", unit, "pet")
        if match == true then
            return pet
        end
    end
    return nil
end

function NP:UpdateTrackingPlate(base, unit)
    if not base or base:IsForbidden() then
        return
    end
    local uf = base.UnitFrame
    if type(uf) ~= "table" or uf:IsForbidden() then
        return
    end
    local state = self.trackingHolders[base]
    local row = self:TrackingMatch(unit)
    if not row then
        if state then
            state.row = nil
            state.holder:Hide()
        end
        return
    end
    state = TrackingHolder(base)
    local cfg = TrackingCfg()
    local size = cfg.size or 18
    state.badge:ClearAllPoints()
    state.badge:SetPoint("BOTTOM", type(uf.name) == "table" and uf.name or uf, "TOP", 0, cfg.offsetY or 4)
    ApplyTrackingBadge(state, size, row, unit)
    state.row = row
    state.holder:Show()
end




function NP.EdgeRelative(pWest, pNorth, uWest, uNorth, facing)
    local dW, dN = uWest - pWest, uNorth - pNorth
    local c, s = math.cos(facing), math.sin(facing)
    return dN * c + dW * s, dW * c - dN * s
end

function NP.EdgePoint(ahead, left, halfW, halfH, margin)
    local screenX, screenY = -left, ahead
    if screenX == 0 and screenY == 0 then
        return nil
    end
    local insetW, insetH = math.max(0, halfW - margin), math.max(0, halfH - margin)
    if insetW == 0 or insetH == 0 then
        return nil
    end
    local scaleX = screenX == 0 and math.huge or insetW / math.abs(screenX)
    local scaleY = screenY == 0 and math.huge or insetH / math.abs(screenY)
    local scale = math.min(scaleX, scaleY)
    local length = math.sqrt(screenX * screenX + screenY * screenY)
    return screenX * scale, screenY * scale, screenX / length, screenY / length
end



function NP.EdgeRotation(dx, dy)
    if type(Vector2D_CalculateAngleBetween) ~= "function" then
        return nil
    end
    local ok, angle = pcall(Vector2D_CalculateAngleBetween, dx, dy, 0, 1)
    if not ok or type(angle) ~= "number" then
        return nil
    end
    return -angle
end

local EDGE_POINTER_ATLAS = "Navigation-Tracked-Arrow"

local function EdgePointer(state)
    if state.pointerChecked then
        return state.pointerAvailable
    end
    state.pointerChecked = true
    local info
    if type(C_Texture) == "table" and type(C_Texture.GetAtlasInfo) == "function" then
        local ok, result = pcall(C_Texture.GetAtlasInfo, EDGE_POINTER_ATLAS)
        if ok then info = result else NP:TrackingLogOnce("edge pointer atlas", result) end
    end
    if info then
        local applied = state.pointer:SetAtlas(EDGE_POINTER_ATLAS, true)
        state.pointerAvailable = applied ~= false
    end
    if not state.pointerAvailable then
        NP:TrackingLogOnce("edge pointer atlas", EDGE_POINTER_ATLAS .. " unavailable")
    end
    return state.pointerAvailable
end

local function NewEdgeArrow()
    local holder = CreateFrame("Frame", nil, UIParent)
    holder:SetFrameStrata(NP.TRACKING_STRATA)
    holder:SetFrameLevel(NP.TRACKING_LEVEL)
    local state = TrackingBadge(holder)
    state.holder = holder
    local pointer = holder:CreateTexture(nil, "OVERLAY", nil, 2)
    pointer:SetSize(12, 12)
    state.pointer = pointer
    local distance = holder:CreateFontString(nil, "OVERLAY")
    distance:SetFont("Fonts\\FRIZQT__.TTF", 10, "OUTLINE")
    distance:SetPoint("TOP", state.badge, "BOTTOM", 0, -2)
    state.distance = distance
    EdgePointer(state)
    holder:Hide()
    return state
end

function NP:ReleaseEdgeArrow(row)
    local state = self.edgeArrowRows[row]
    if not state then return end
    self.edgeArrowRows[row] = nil
    state.row = nil
    state.holder:Hide()
    table.insert(self.edgeArrowPool, state)
end

local function EdgeArrowFor(row)
    local state = NP.edgeArrowRows[row]
    if state then return state end
    state = table.remove(NP.edgeArrowPool) or NewEdgeArrow()
    state.row = row
    NP.edgeArrowRows[row] = state
    return state
end

local function EdgePosition(unit, reason)
    local ok, west, north, height, instance = pcall(UnitPosition, unit)
    if not ok then
        NP:TrackingLogOnce(reason, west)
        return nil
    end
    if (issecretvalue and (issecretvalue(west) or issecretvalue(north) or issecretvalue(height) or issecretvalue(instance))) then
        NP:TrackingLogOnce(reason, "secret value")
        return nil
    end
    if type(west) ~= "number" or type(north) ~= "number" or type(height) ~= "number" or type(instance) ~= "number" then
        NP:TrackingLogOnce(reason, "missing position")
        return nil
    end
    return west, north, height, instance
end

local function EdgeFacing()
    local ok, facing = pcall(GetPlayerFacing)
    if not ok then
        NP:TrackingLogOnce("edge facing", facing)
        return nil
    end
    if issecretvalue and issecretvalue(facing) then
        NP:TrackingLogOnce("edge facing", "secret value")
        return nil
    end
    if type(facing) ~= "number" then
        NP:TrackingLogOnce("edge facing", "missing facing")
        return nil
    end
    return facing
end

function NP:TrackingPlateShowsRow(row)
    for _, state in pairs(self.trackingHolders) do
        if state.row == row and state.holder:IsShown() then
            return true
        end
    end
    return false
end

local function IsEdgeGroup()
    if type(IsInGroup) ~= "function" then return false end
    local inGroup = PublicTrackingRead(IsInGroup, "edge group")
    return inGroup == true
end

function NP:HasTrackingEdges()
    local cfg = TrackingCfg()
    if cfg.enabled == false or not IsEdgeGroup() then return false end
    if cfg.leader and cfg.leader.on and cfg.leader.edge ~= false then return true end
    for _, row in ipairs(cfg.chars or {}) do
        if row.on and row.edge ~= false then return true end
    end
    return false
end

function NP:UpdateTrackingEdges()
    local active = {}
    local cfg = TrackingCfg()
    if cfg.enabled == false or not IsEdgeGroup() then
        for row in pairs(self.edgeArrowRows) do self:ReleaseEdgeArrow(row) end
        return
    end
    local playerWest, playerNorth, _, playerInstance = EdgePosition("player", "edge player position")
    local facing = EdgeFacing()
    local screenW = UIParent and UIParent:GetWidth()
    local screenH = UIParent and UIParent:GetHeight()
    if (issecretvalue and (issecretvalue(screenW) or issecretvalue(screenH)))
        or type(screenW) ~= "number" or type(screenH) ~= "number" then
        self:TrackingLogOnce("edge screen", "missing screen size")
        return
    end
    local function Update(row, unit)
        active[row] = true
        local state = EdgeArrowFor(row)
        if not playerWest or not facing or self:TrackingPlateShowsRow(row) then
            state.holder:Hide()
            return
        end
        local west, north, _, instance = EdgePosition(unit, "edge unit position " .. unit)
        if not west or instance ~= playerInstance then
            if west and instance ~= playerInstance then self:TrackingLogOnce("edge instance " .. unit, "different instance") end
            state.holder:Hide()
            return
        end
        local ahead, left = self.EdgeRelative(playerWest, playerNorth, west, north, facing)
        local x, y, dx, dy = self.EdgePoint(ahead, left, screenW / 2, screenH / 2, (cfg.edgeSize or 24) / 2 + 8)
        if not x then
            state.holder:Hide()
            return
        end
        local size = cfg.edgeSize or 24
        ApplyTrackingBadge(state, size, row, unit)
        state.badge:ClearAllPoints()
        state.badge:SetPoint("CENTER", state.holder, "CENTER")
        state.holder:ClearAllPoints()
        state.holder:SetPoint("CENTER", UIParent, "CENTER", x, y)
        state.holder:SetSize(size + 20, size + 28)
        if EdgePointer(state) then
            state.pointer:ClearAllPoints()
            state.pointer:SetPoint("CENTER", state.badge, "CENTER", dx * (size / 2 + 5), dy * (size / 2 + 5))
            
            
            
            
            
            
            
            
            local rotation = NP.EdgeRotation(dx, dy)
            if rotation then
                state.pointer:SetRotation(rotation)
                state.pointer:Show()
            else
                NP:TrackingLogOnce("edge pointer", "Vector2D_CalculateAngleBetween missing")
                state.pointer:Hide()
            end
        else
            state.pointer:Hide()
        end
        state.distance:SetText(math.floor(math.sqrt((west - playerWest) ^ 2 + (north - playerNorth) ^ 2)))
        state.holder:Show()
    end
    if cfg.leader and cfg.leader.on and cfg.leader.edge ~= false and self.trackingLeaderToken then
        Update(cfg.leader, self.trackingLeaderToken)
    end
    for _, row in ipairs(cfg.chars or {}) do
        if row.on and row.edge ~= false then
            local unit = self:FindTrackingGroupToken(row.name)
            if unit then Update(row, unit) end
        end
    end
    for row in pairs(self.edgeArrowRows) do
        if not active[row] then self:ReleaseEdgeArrow(row) end
    end
end

function NP:RefreshTrackingEdges()
    local enabled = self:HasTrackingEdges()
    local driver = self.edgeArrowDriver
    if driver then
        if enabled then
            if not driver:GetScript("OnUpdate") then
                driver.elapsed = 0
                driver:SetScript("OnUpdate", function(frame, elapsed)
                    frame.elapsed = frame.elapsed + elapsed
                    if frame.elapsed < 0.05 then return end
                    frame.elapsed = 0
                    local ok, err = pcall(NP.UpdateTrackingEdges, NP)
                    if not ok then NP:TrackingLogOnce("edge update", err) end
                end)
            end
        else
            driver:SetScript("OnUpdate", nil)
        end
    end
    local ok, err = pcall(self.UpdateTrackingEdges, self)
    if not ok then self:TrackingLogOnce("edge refresh", err) end
end

function NP:RefreshTracking()
    self:UpdateTrackingLeader()
    local plates = C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}
    for _, base in ipairs(plates or {}) do
        local unit = self.trackingTokens[base] or base.namePlateUnitToken or (base.GetUnit and base:GetUnit())
        if unit then
            local ok, err = pcall(self.UpdateTrackingPlate, self, base, unit)
            if not ok then
                self:TrackingLogOnce("plate refresh", err)
            end
        elseif self.trackingHolders[base] then
            self.trackingHolders[base].row = nil
            self.trackingHolders[base].holder:Hide()
        end
    end
    self:RefreshTrackingEdges()
end

function NP:SetTrackingValue(key, value)
    ThugUIDB.Nameplates = ThugUIDB.Nameplates or {}
    ThugUIDB.Nameplates.tracking = ThugUIDB.Nameplates.tracking or {}
    ThugUIDB.Nameplates.tracking[key] = value
    self:RefreshTracking()
end

function NP:TrackingFocusIsFriendlyNPC()
    if not UnitExists or not UnitCanAttack or not UnitIsPlayer then
        return false
    end
    local exists = PublicTrackingRead(UnitExists, "focus exists", "focus")
    if exists ~= true then
        return false
    end
    local attackable = PublicTrackingRead(UnitCanAttack, "focus attackable", "player", "focus")
    if attackable == true then
        return false
    end
    local player = PublicTrackingRead(UnitIsPlayer, "focus player", "focus")
    return player == false
end





function NP:Initialize()
    
    
    if C_CurveUtil and C_CurveUtil.CreateCurve and Enum and Enum.LuaCurveType then
        local curve = C_CurveUtil.CreateCurve()
        curve:SetType(Enum.LuaCurveType.Step)          
        curve:SetPoints({ { x = 0, y = 1 }, { x = 1, y = 0 } })
        NP.fullCurve = curve
    end

    
    if _G.CompactUnitFrame_UpdateName then
        hooksecurefunc("CompactUnitFrame_UpdateName", function(frame)
            if NP.plates[frame] then
                if type(frame.name) == "table" then
                    frame.name:Show()
                    local color = NP.NameColorFor(frame)
                    frame.name:SetTextColor(color[1], color[2], color[3])
                end
            end
        end)
    end

    
    
    NP.edgeArrowDriver = NP.edgeArrowDriver or CreateFrame("Frame")

    
    local eventFrame = CreateFrame("Frame")

    eventFrame:SetScript("OnEvent", function(self, event, arg1)
        if event == "NAME_PLATE_UNIT_ADDED" then
            NP:ApplyToUnit(arg1)
            local base = C_NamePlate.GetNamePlateForUnit(arg1)
            if base and not base:IsForbidden() then
                NP.trackingTokens[base] = arg1
                local ok, err = pcall(NP.UpdateTrackingPlate, NP, base, arg1)
                if not ok then
                    NP:TrackingLogOnce("plate added", err)
                end
                NP:RefreshTrackingEdges()
            end
        elseif event == "NAME_PLATE_UNIT_REMOVED" then
            local base = C_NamePlate.GetNamePlateForUnit(arg1)
            
            
            if base and type(base.UnitFrame) == "table" then
                local uf = base.UnitFrame
                if NP.plates[uf] then
                    if type(uf.HealthBarsContainer) == "table" then
                        uf.HealthBarsContainer:Show()
                    end
                    if type(uf.CastBarsContainer) == "table" then
                        uf.CastBarsContainer:Show()
                    end
                    NP.plates[uf] = nil
                end
                
                
                if NP.fullTouched[uf] then
                    if type(uf.HealthBarsContainer) == "table" then
                        uf.HealthBarsContainer:SetAlpha(1)
                    end
                    NP.fullTouched[uf] = nil
                end
                
                local hb = HealthBarOf(uf)
                if hb then
                    local outlines = NP.outlines[hb]
                    if outlines then
                        for _, texture in pairs(outlines) do
                            texture:Hide()
                        end
                    end
                end
                NP.targets[uf] = nil
            end
            if base and NP.trackingHolders[base] then
                NP.trackingHolders[base].holder:Hide()
                NP.trackingHolders[base].row = nil
                NP.trackingTokens[base] = nil
            end
            NP:RefreshTrackingEdges()
        elseif event == "PLAYER_REGEN_DISABLED" then
            NP.inCombat = true
            NP:SyncFriendlyCVar()
            NP:ApplyAll()
        elseif event == "PLAYER_REGEN_ENABLED" then
            NP.inCombat = false
            
            if NP._queuedCVarWrites then
                for _, entry in ipairs(NP._queuedCVarWrites) do
                    NP:SetCVarSafe(entry[1], entry[2])
                end
                NP._queuedCVarWrites = {}
            end
            NP:SyncFriendlyCVar()
            NP:ApplyAll()
            NP:UpdateRecentPlayers()
            NP:RefreshTracking()
        elseif event == "PLAYER_ENTERING_WORLD" then
            NP.inCombat = InCombatLockdown()
            
            local ok, lv = pcall(UnitLevel, "player")
            if ok and not issecretvalue(lv) then
                NP.playerLevel = lv
            end
            NP:SyncFriendlyCVar()
            local okThreat, errThreat = pcall(NP.ApplyThreatDefaultOnce, NP)
            if not okThreat and ThugUI.Diagnostics then
                ThugUI.Diagnostics:Log("NAMEPLATES", "threat default failed: %s", tostring(errThreat))
            end
            NP:ApplyAll()
            NP:UpdateRecentPlayers()
            NP:RefreshTracking()
        elseif event == "PLAYER_LEVEL_UP" then
            
            if type(arg1) == "number" then
                NP.playerLevel = arg1
            end
            NP:ApplyAll()
        elseif event == "PLAYER_TARGET_CHANGED" then
            
            NP:ApplyAll()
        elseif event == "PLAYER_FOCUS_CHANGED" then
            NP:RefreshTracking()
        elseif event == "GROUP_ROSTER_UPDATE" then
            NP:UpdateRecentPlayers()
            NP:RefreshTracking()
        elseif event == "PARTY_LEADER_CHANGED" then
            NP:RefreshTracking()
        elseif event == "UNIT_PET" then
            if arg1 == "player" then
                NP:RefreshTracking()
            end
        elseif event == "UNIT_LEVEL" then
            
            if arg1 and arg1:match("^nameplate") then
                local base = C_NamePlate.GetNamePlateForUnit(arg1)
                if base and type(base.UnitFrame) == "table" then
                    local hb = HealthBarOf(base.UnitFrame)
                    if hb then
                        NP:UpdateLevel(base.UnitFrame, hb, arg1)
                    end
                end
            end
        elseif event == "UNIT_CLASSIFICATION_CHANGED" then
            
            if arg1 and arg1:match("^nameplate") then
                local base = C_NamePlate.GetNamePlateForUnit(arg1)
                if base and type(base.UnitFrame) == "table" then
                    local hb = HealthBarOf(base.UnitFrame)
                    if hb then
                        NP:UpdateLevel(base.UnitFrame, hb, arg1)
                    end
                end
            end
        elseif event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
            
            
            if arg1 and arg1:match("^nameplate") then
                local base = C_NamePlate.GetNamePlateForUnit(arg1)
                
                
                if base and not base:IsForbidden() and type(base.UnitFrame) == "table"
                    and not base.UnitFrame:IsForbidden() then
                    NP:UpdateFullHide(base.UnitFrame, arg1)
                end
            end
        end
    end)

    
    ThugUI.SafeRegisterEvent(eventFrame, "NAME_PLATE_UNIT_ADDED")
    ThugUI.SafeRegisterEvent(eventFrame, "NAME_PLATE_UNIT_REMOVED")
    ThugUI.SafeRegisterEvent(eventFrame, "PLAYER_LEVEL_UP")
    ThugUI.SafeRegisterEvent(eventFrame, "UNIT_LEVEL")
    ThugUI.SafeRegisterEvent(eventFrame, "UNIT_CLASSIFICATION_CHANGED")
    ThugUI.SafeRegisterEvent(eventFrame, "UNIT_HEALTH")
    ThugUI.SafeRegisterEvent(eventFrame, "UNIT_MAXHEALTH")
    ThugUI.SafeRegisterEvent(eventFrame, "PLAYER_FOCUS_CHANGED")
    ThugUI.SafeRegisterEvent(eventFrame, "GROUP_ROSTER_UPDATE")
    ThugUI.SafeRegisterEvent(eventFrame, "PARTY_LEADER_CHANGED")
    local unitPetRegistered, unitPetError = pcall(eventFrame.RegisterUnitEvent, eventFrame, "UNIT_PET", "player")
    if not unitPetRegistered then
        
        NP:TrackingLogOnce("UNIT_PET registration", unitPetError)
    end
    eventFrame:RegisterEvent("PLAYER_REGEN_DISABLED")
    eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")
    eventFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
    eventFrame:RegisterEvent("PLAYER_TARGET_CHANGED")
end

ThugUI:RegisterModule("Nameplates", NP)
