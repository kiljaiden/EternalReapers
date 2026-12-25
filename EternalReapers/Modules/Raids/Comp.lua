--[[
    Modules/Raids/Comp.lua - Composición: 5 grupos de 5, desde los apuntados, la banda actual o los conectados,
    con la comprobación de bufos de WotLK. Los jugadores se arrastran con el ratón (también vale un clic). El plan se guarda en tu cuenta (ER.sv.comp).
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

-- Bufos importantes: quién los da (clase y, si hace falta, rama de talentos 1-3)
local BUFFS = {
    { name = "Ansia de sangre / Heroísmo", icon = "Interface\\Icons\\Spell_Nature_BloodLust", by = { SHAMAN = true } },
    { name = "Bendición de reyes", icon = "Interface\\Icons\\Spell_Magic_GreaterBlessingofKings", by = { PALADIN = true } },
    { name = "Marca de lo salvaje", icon = "Interface\\Icons\\Spell_Nature_Regeneration", by = { DRUID = true } },
    { name = "Entereza", icon = "Interface\\Icons\\Spell_Holy_WordFortitude", by = { PRIEST = true } },
    { name = "Intelecto Arcano", icon = "Interface\\Icons\\Spell_Holy_MagicalSentry", by = { MAGE = true } },
    { name = "Grito de batalla / Cuerno de invierno", icon = "Interface\\Icons\\Ability_Warrior_BattleShout", by = { WARRIOR = true, DEATHKNIGHT = true } },
    { name = "Celeridad cuerpo a cuerpo 20%", icon = "Interface\\Icons\\Spell_Nature_Windfury", by = { SHAMAN = true, DRUID = 2, DEATHKNIGHT = 2 } },
    { name = "Celeridad de hechizos 5%", icon = "Interface\\Icons\\Spell_Nature_SlowingTotem", by = { SHAMAN = true } },
    { name = "Crítico físico 5%", icon = "Interface\\Icons\\Spell_Nature_UnyeildingStamina", by = { DRUID = 2, WARRIOR = 2 } },
    { name = "Crítico de hechizos 5%", icon = "Interface\\Icons\\Spell_Nature_ForceOfNature", by = { DRUID = 1, SHAMAN = 1 } },
    { name = "Daño +3%", icon = "Interface\\Icons\\Spell_Holy_DivinePurpose", by = { PALADIN = 3, HUNTER = 1, MAGE = 1 } },
    { name = "Reabastecimiento (maná)", icon = "Interface\\Icons\\Spell_Magic_ManaGain", by = { PALADIN = 3, PRIEST = 3, HUNTER = 3, MAGE = 3, WARLOCK = 3 } },
    { name = "Poder con hechizos (tótem o pacto)", icon = "Interface\\Icons\\Spell_Fire_TotemOfWrath", by = { SHAMAN = 1, WARLOCK = 2 } },
    { name = "Daño de hechizos recibido +13%", icon = "Interface\\Icons\\Spell_Shadow_ChillTouch", by = { WARLOCK = true, DEATHKNIGHT = 3, DRUID = 1 } },
    { name = "Resurrección en combate", icon = "Interface\\Icons\\Spell_Nature_Reincarnation", by = { DRUID = true } },
}

local function plan()
    ER.sv.comp = ER.sv.comp or { groups = { {}, {}, {}, {}, {} } }
    return ER.sv.comp
end

local function info(name)
    local m = ER.Roster:Get(name)
    local sheet = ER:Cached("sheet", name)
    local cls = m and m.classFile
    if not cls and U.InRaid() then
        for i = 1, GetNumRaidMembers() do
            local n, _, _, _, _, file = GetRaidRosterInfo(i)
            if U.Name(n) == name then cls = file end
        end
    end
    return { name = name, classFile = cls, role = sheet and sheet.role, spec = sheet and sheet.spec }
end

local function placed()
    local out = {}
    for g, list in ipairs(plan().groups) do for _, n in ipairs(list) do out[n] = g end end
    return out
end

local function coverage()
    local present = {}
    for _, list in ipairs(plan().groups) do for _, n in ipairs(list) do present[#present + 1] = info(n) end end
    local out = {}
    for _, b in ipairs(BUFFS) do
        local who
        for _, p in ipairs(present) do
            local need = b.by[p.classFile or ""]
            if need == true or (type(need) == "number" and p.spec == need) then who = p.name break end
        end
        out[#out + 1] = { buff = b, who = who }
    end
    return out, #present
end

local page = ER:Page({
    key = "comp", section = "raids", order = 2, title = "Composición", icon = "Interface\\Icons\\Ability_Warrior_RallyingCry",
    subtitle = "Monta los grupos de la banda y mira qué bufos faltan.",
    slash = { "composicion", "comp" },
})

-------------------------------------------------------------------------------
-- Arrastrar y soltar
-------------------------------------------------------------------------------
local ghost
local function getGhost()
    if ghost then return ghost end
    ghost = K:Panel(UIParent, { 0.05, 0.08, 0.1, 0.95 }, COL.cyan)
    ghost:SetFrameStrata("TOOLTIP")
    ghost:SetWidth(150)
    ghost:SetHeight(22)
    ghost.text = K:Text(ghost, 12)
    ghost.text:SetPoint("LEFT", 6, 0)
    ghost:SetScript("OnUpdate", function(self)
        local x, y = GetCursorPosition()
        local sc = UIParent:GetEffectiveScale()
        self:ClearAllPoints()
        self:SetPoint("LEFT", UIParent, "BOTTOMLEFT", x / sc + 12, y / sc)
    end)
    ghost:Hide()
    return ghost
end

local POOL_ROW = 24

function page:build(f)
    self.source = self.source or "event"
    local src = K:Segments(f, {
        { key = "event", text = "Apuntados" }, { key = "raid", text = "Banda actual" }, { key = "online", text = "Conectados" },
    }, function() return self.source end, function(v) self.source = v ER:RefreshPage() end)
    src:SetPoint("TOPLEFT", 0, 0)
    self.srcSeg = src

    -- lista de disponibles (se arrastran)
    local pool = K:Panel(f, COL.bg, COL.border)
    pool:SetPoint("TOPLEFT", 0, -32)
    pool:SetPoint("BOTTOMLEFT")
    pool:SetWidth(210)
    self.poolFrame = pool
    self.poolScroll = K:Scroll(pool)
    self.poolScroll:SetPoint("TOPLEFT", 4, -4)
    self.poolScroll:SetPoint("BOTTOMRIGHT", -4, 4)
    self.poolRows = {}
    self.poolEmpty = K:Text(pool, 11, COL.muted, nil, "CENTER")
    self.poolEmpty:SetPoint("TOP", 0, -30)
    self.poolEmpty:SetWidth(190)

    self.groups = {}
    for g = 1, 5 do
        local c = K:Card(f, "Grupo " .. g)
        c.g = g
        c:SetWidth(172)
        c:SetHeight(166)
        if g <= 3 then c:SetPoint("TOPLEFT", 220 + (g - 1) * 180, -32) else c:SetPoint("TOPLEFT", 220 + (g - 4) * 180, -206) end
        c.slots = {}
        for s = 1, 5 do
            local b = CreateFrame("Button", nil, c.body)
            b:SetHeight(22)
            b:SetPoint("TOPLEFT", 0, -(s - 1) * 24)
            b:SetPoint("RIGHT")
            b.bg = b:CreateTexture(nil, "BACKGROUND")
            b.bg:SetAllPoints()
            K:Solid(b.bg, COL.row, 0.6)
            b.icon = b:CreateTexture(nil, "ARTWORK")
            b.icon:SetWidth(16)
            b.icon:SetHeight(16)
            b.icon:SetPoint("LEFT", 4, 0)
            b.text = K:Text(b, 12)
            b.text:SetPoint("LEFT", 24, 0)
            b.text:SetPoint("RIGHT", -4, 0)
            b:SetHighlightTexture(ER.WHITE)
            b:GetHighlightTexture():SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 0.15)
            b:RegisterForDrag("LeftButton")
            b:SetScript("OnDragStart", function(self2) if self2.name then self:StartDrag(self2.name) end end)
            b:SetScript("OnDragStop", function() self:StopDrag() end)
            b:SetScript("OnClick", function(self2, btn) if self2.name and btn == "LeftButton" and IsShiftKeyDown() then self:Remove(self2.name) end end)
            b:SetScript("OnEnter", function(self2)
                if not self2.name then return end
                GameTooltip:SetOwner(self2, "ANCHOR_RIGHT")
                GameTooltip:AddLine(self2.name)
                GameTooltip:AddLine("Arrástralo a otro grupo o fuera para quitarlo.", 0.6, 0.63, 0.66)
                GameTooltip:AddLine("Mayúsculas + clic: quitar.", 0.6, 0.63, 0.66)
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            c.slots[s] = b
        end
        self.groups[g] = c
    end

    -- bufos: rejilla de iconos (verde = cubierto, rojo = falta)
    self.buffs = K:Card(f, "Bufos", "Interface\\Icons\\Spell_Holy_WordFortitude")
    self.buffs:SetPoint("TOPLEFT", 220 + 2 * 180, -206)
    self.buffs:SetWidth(172)
    self.buffs:SetHeight(166)
    self.buffIcons = {}
    for i, b in ipairs(BUFFS) do
        local ic = K:Icon(self.buffs.body, 28)
        ic:SetPoint("TOPLEFT", ((i - 1) % 5) * 31, -math.floor((i - 1) / 5) * 31)
        ic:SetIcon(b.icon)
        ic.buff = b
        ic:SetScript("OnEnter", function(self2)
            GameTooltip:SetOwner(self2, "ANCHOR_RIGHT")
            GameTooltip:AddLine(b.name)
            if self2.who then GameTooltip:AddLine("Lo da " .. self2.who, 0.36, 0.84, 0.45)
            else GameTooltip:AddLine("Nadie de los grupos lo da", 0.92, 0.33, 0.3) end
            GameTooltip:Show()
        end)
        ic:SetScript("OnLeave", function() GameTooltip:Hide() end)
        self.buffIcons[i] = ic
    end
    self.buffSum = K:Text(self.buffs.body, 11, COL.muted)
    self.buffSum:SetPoint("BOTTOMLEFT", 0, 0)

    self.summary = K:Text(f, 12)
    self.summary:SetPoint("TOPLEFT", 220, -380)
    self.summary:SetPoint("RIGHT")
    self.summary:SetJustifyV("TOP")
    self.summary:SetSpacing(3)

    self:Action("Vaciar", "ghost", function() plan().groups = { {}, {}, {}, {}, {} } ER:RefreshPage() end)
    self:Action("Anunciar grupos", "ghost", function() self:Announce() end)
    self:Action("Colocar en la banda", "primary", function() self:Apply() end)
end

function page:StartDrag(name)
    self.dragging = name
    local g = getGhost()
    local i = info(name)
    g.text:SetText(U.Colored(name, i.classFile))
    g:Show()
end

-- Al soltar: sobre un grupo se coloca (o se cambia con quien esté en esa casilla); fuera de los grupos se quita
function page:StopDrag()
    local name = self.dragging
    self.dragging = nil
    if ghost then ghost:Hide() end
    if not name then return end
    local groups = plan().groups
    local from, fromIdx = placed()[name], nil
    if from then for i, n in ipairs(groups[from]) do if n == name then fromIdx = i end end end
    for g, c in ipairs(self.groups) do
        if MouseIsOver(c) then
            if from == g then
                -- mover dentro del mismo grupo: cambiar de casilla
                for s, b in ipairs(c.slots) do
                    if MouseIsOver(b) and b.name and b.name ~= name then
                        groups[g][fromIdx], groups[g][s] = groups[g][s], groups[g][fromIdx]
                    end
                end
                ER:RefreshPage()
                return
            end
            local other
            for _, b in ipairs(c.slots) do if MouseIsOver(b) and b.name then other = b.name end end
            if other then
                -- intercambio con quien estaba en esa casilla
                for i, n in ipairs(groups[g]) do if n == other then groups[g][i] = name end end
                if from then groups[from][fromIdx] = other end
            elseif #groups[g] < 5 then
                if from then table.remove(groups[from], fromIdx) end
                table.insert(groups[g], name)
            else
                ER:Print("el grupo " .. g .. " está lleno: suéltalo encima de alguien para cambiarlos.")
            end
            ER:RefreshPage()
            return
        end
    end
    -- fuera de los grupos: si venía de un grupo, se quita
    if from then self:Remove(name) end
end

function page:Place(name)
    local groups = plan().groups
    if placed()[name] then return end
    for i = 1, 5 do
        if #groups[i] < 5 then
            table.insert(groups[i], name)
            ER:RefreshPage()
            return
        end
    end
    ER:Alert("Los 5 grupos están llenos.")
end

function page:Remove(name)
    for _, list in ipairs(plan().groups) do
        for i = #list, 1, -1 do if list[i] == name then table.remove(list, i) end end
    end
    ER:RefreshPage()
end

function page:Announce()
    for g, list in ipairs(plan().groups) do
        if #list > 0 then U.Chat("Grupo " .. g .. ": " .. table.concat(list, ", ")) end
    end
end

-- Mueve a cada uno a su grupo (necesitas ser líder o ayudante; no en combate)
function page:Apply()
    if not U.InRaid() then ER:Alert("Tienes que estar en una banda.") return end
    if not (IsRaidLeader() or IsRaidOfficer()) then ER:Alert("Necesitas ser líder o ayudante de la banda.") return end
    if InCombatLockdown() then ER:Alert("No se puede en combate.") return end
    local want = placed()
    local count = { 0, 0, 0, 0, 0, 0, 0, 0 }
    local idx = {}
    for i = 1, GetNumRaidMembers() do
        local n, _, sub = GetRaidRosterInfo(i)
        n = U.Name(n)
        idx[n] = i
        count[sub] = count[sub] + 1
    end
    local moves = 0
    for name, g in pairs(want) do
        local i = idx[name]
        if i then
            local _, _, sub = GetRaidRosterInfo(i)
            if sub ~= g and count[g] < 5 then
                SetRaidSubgroup(i, g)
                count[sub], count[g] = count[sub] - 1, count[g] + 1
                moves = moves + 1
            end
        end
    end
    ER:Print("movidos " .. moves .. " jugadores. Si algún grupo estaba lleno, pulsa otra vez.")
end

local function poolRow(self, parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(POOL_ROW - 2)
    b.bg = b:CreateTexture(nil, "BACKGROUND")
    b.bg:SetAllPoints()
    K:Solid(b.bg, COL.row, 0.6)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetWidth(16)
    b.icon:SetHeight(16)
    b.icon:SetPoint("LEFT", 4, 0)
    b.text = K:Text(b, 12)
    b.text:SetPoint("LEFT", 24, 0)
    b.role = K:Text(b, 11, COL.muted, nil, "RIGHT")
    b.role:SetPoint("RIGHT", -6, 0)
    b:SetHighlightTexture(ER.WHITE)
    b:GetHighlightTexture():SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 0.15)
    b:RegisterForDrag("LeftButton")
    b:SetScript("OnDragStart", function(self2) self:StartDrag(self2.name) end)
    b:SetScript("OnDragStop", function() self:StopDrag() end)
    b:SetScript("OnClick", function(self2) self:Place(self2.name) end)
    K:Tooltip(b, "Arrástralo a un grupo", "O haz clic para ponerlo en el primer hueco libre.")
    return b
end

local function setClass(tex, cls)
    if cls then
        tex:SetTexture(U.CLASS_ICON)
        tex:SetTexCoord(U.ClassCoords(cls))
        tex:Show()
    else
        tex:Hide()
    end
end

function page:refresh()
    self.srcSeg:Refresh()
    local where = placed()
    local pool = {}
    local function add(name)
        name = U.Name(name)
        if name and not where[name] then pool[#pool + 1] = info(name) end
    end
    local empty
    if self.source == "event" then
        local ev = ER.Events:Next()
        if ev then
            for name, su in pairs(ev.signups) do if su.s == "yes" or su.s == "late" then add(name) end end
        end
        empty = ev and "Ya están todos colocados." or "No hay ninguna convocatoria próxima. Prueba con «Banda actual» o «Conectados»."
    elseif self.source == "raid" then
        if U.InRaid() then for i = 1, GetNumRaidMembers() do add((GetRaidRosterInfo(i))) end end
        empty = U.InRaid() and "Ya están todos colocados." or "No estás en una banda."
    else
        for _, m in ipairs(ER.Roster:List()) do if m.online and m.level == 80 then add(m.name) end end
        empty = "No hay nadie más de nivel 80 conectado."
    end
    table.sort(pool, function(a, b)
        local ra, rb = a.role or "Z", b.role or "Z"
        if ra ~= rb then return ra > rb end
        return a.name < b.name
    end)
    for i, p in ipairs(pool) do
        local r = self.poolRows[i] or poolRow(self, self.poolScroll.child)
        self.poolRows[i] = r
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(i - 1) * POOL_ROW)
        r:SetPoint("RIGHT", self.poolScroll.child, "RIGHT")
        r.name = p.name
        setClass(r.icon, p.classFile)
        r.text:SetText(U.Colored(p.name, p.classFile))
        r.role:SetText(p.role and ER.Players.ROLE_TEXT[p.role] or "")
        r:Show()
    end
    for i = #pool + 1, #self.poolRows do self.poolRows[i]:Hide() end
    self.poolScroll:SetChildHeight(#pool * POOL_ROW)
    self.poolEmpty:SetText(#pool == 0 and empty or "")

    local roles = { TANK = 0, HEAL = 0, DPS = 0 }
    for g, c in ipairs(self.groups) do
        local list = plan().groups[g]
        c.title:SetText("Grupo " .. g .. "  |cff94a0a8" .. #list .. "/5|r")
        for s, b in ipairs(c.slots) do
            local n = list[s]
            b.name = n
            if n then
                local i = info(n)
                if i.role then roles[i.role] = roles[i.role] + 1 end
                setClass(b.icon, i.classFile)
                b.text:SetText(U.Colored(n, i.classFile) .. (i.role and (" |cff94a0a8" .. ER.Players.ROLE_TEXT[i.role] .. "|r") or ""))
            else
                b.icon:Hide()
                b.text:SetText("|cff55606asuelta aquí|r")
            end
        end
    end
    local cov, n = coverage()
    local have = 0
    for i, c in ipairs(cov) do
        local ic = self.buffIcons[i]
        ic.who = c.who
        if c.who then
            have = have + 1
            ic:SetBackdropBorderColor(COL.good[1], COL.good[2], COL.good[3], 1)
            ic.tex:SetDesaturated(false)
            ic.tex:SetAlpha(1)
        else
            ic:SetBackdropBorderColor(COL.bad[1], COL.bad[2], COL.bad[3], 1)
            ic.tex:SetDesaturated(true)
            ic.tex:SetAlpha(0.5)
        end
    end
    self.buffSum:SetText(have .. " de " .. #cov .. " bufos cubiertos")
    self.summary:SetText(string.format("%d en los grupos  ·  %d tanques  ·  %d sanadores  ·  %d daño\n|cff94a0a8Arrastra a los jugadores de la lista a un grupo, o de un grupo a otro (encima de alguien para cambiarlos). Suéltalo fuera de los grupos para quitarlo.|r",
        n, roles.TANK, roles.HEAL, roles.DPS))
end
