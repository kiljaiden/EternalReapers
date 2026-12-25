if EternalReapersLite.reposo then return end --[[
    Eternal Reapers Lite - Paginas.lua: Inicio, Convocatorias, Botín y Ayuda en tamaño compacto.
    Eternal Coins, Misiones, Vida de hermandad y Ajustes son las páginas del addon completo.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local G, M, BAD, GOOD, WARN = ER.HEX.goldL, ER.HEX.muted, ER.HEX.bad, ER.HEX.good, ER.HEX.warn

local function miRol()
    local ficha = ER:Cached("sheet", U.Me())
    return ER.char.rol or (ficha and ficha.role) or "DPS"
end

local function textCard(f, titulo, icono)
    local c = K:Card(f, titulo, icono)
    c.scroll = K:Scroll(c.body)
    c.scroll:SetAllPoints()
    c.text = K:Text(c.scroll.child, 12)
    c.text:SetPoint("TOPLEFT")
    c.text:SetJustifyV("TOP")
    c.text:SetSpacing(4)
    c.scroll:HookScript("OnSizeChanged", function(_, w) c.text:SetWidth(math.max(50, w - 14)) end)
    function c:Set(t)
        self.text:SetText(t)
        self.scroll:SetChildHeight(self.text:GetStringHeight() + 8)
    end
    return c
end

local function abre(c, clave)
    c:EnableMouse(true)
    c:SetScript("OnMouseUp", function() ER:Show(clave) end)
    c:SetScript("OnEnter", function(self) self:SetBackdropBorderColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 1) end)
    c:SetScript("OnLeave", function(self) self:SetBackdropBorderColor(COL.border[1], COL.border[2], COL.border[3], 1) end)
end

-------------------------------------------------------------------------------
-- Inicio
-------------------------------------------------------------------------------
local home = ER:Page({
    key = "home", section = "semana", order = 1, title = "Inicio", icon = "Interface\\Icons\\Achievement_Boss_LichKing",
    subtitle = "Tu semana en Eternal Reapers, de un vistazo.", slash = { "inicio" },
})

local FILAS_MS = 5

function home:build(f)
    self.ec = K:Card(f, "Mis Eternal Coins", "Interface\\Icons\\INV_Misc_Coin_17")
    self.ec:SetPoint("TOPLEFT")
    self.ec:SetWidth(190)
    self.ec:SetHeight(134)
    abre(self.ec, "ec")
    self.ec.big = K:Text(self.ec.body, 28, COL.goldL)
    self.ec.big:SetPoint("TOPLEFT")
    self.ec.text = K:Text(self.ec.body, 12)
    self.ec.text:SetPoint("TOPLEFT", 0, -38)
    self.ec.text:SetPoint("RIGHT")
    self.ec.text:SetJustifyV("TOP")
    self.ec.text:SetSpacing(3)

    self.ev = K:Card(f, "Próxima banda", "Interface\\Icons\\INV_Misc_Bell_01")
    self.ev:SetPoint("TOPLEFT", self.ec, "TOPRIGHT", 10, 0)
    self.ev:SetPoint("RIGHT")
    self.ev:SetHeight(134)
    abre(self.ev, "events")
    self.ev.text = K:Text(self.ev.body, 12)
    self.ev.text:SetPoint("TOPLEFT")
    self.ev.text:SetPoint("RIGHT")
    self.ev.text:SetJustifyV("TOP")
    self.ev.text:SetSpacing(4)
    self.ev.yes = K:Button(self.ev.body, "Voy", 84, 24, "primary")
    self.ev.yes:SetPoint("BOTTOMLEFT")
    self.ev.no = K:Button(self.ev.body, "No puedo", 84, 24, "ghost")
    self.ev.no:SetPoint("LEFT", self.ev.yes, "RIGHT", 6, 0)
    self.ev.more = K:Button(self.ev.body, "Ver todas", 84, 24, "ghost")
    self.ev.more:SetPoint("LEFT", self.ev.no, "RIGHT", 6, 0)
    self.ev.more:OnClick(function() ER:Show("events") end)

    self.sr = K:Card(f, "Mis reservas", "Interface\\Icons\\INV_Misc_Note_02")
    self.sr:SetPoint("TOPLEFT", self.ec, "BOTTOMLEFT", 0, -10)
    self.sr:SetWidth(252)
    self.sr:SetHeight(104)
    abre(self.sr, "sr")
    self.sr.info = K:Text(self.sr.body, 11, COL.muted)
    self.sr.info:SetPoint("TOPLEFT")
    self.sr.info:SetPoint("RIGHT")
    self.sr.icons = {}
    for i = 1, 4 do
        local ic = K:Icon(self.sr.body, 34)
        ic:SetPoint("BOTTOMLEFT", (i - 1) * 40, 0)
        self.sr.icons[i] = ic
    end

    self.ms = K:Card(f, "Misiones de la semana", "Interface\\Icons\\Achievement_Quests_Completed_08")
    self.ms:SetPoint("TOPLEFT", self.sr, "BOTTOMLEFT", 0, -10)
    self.ms:SetPoint("BOTTOM")
    self.ms:SetWidth(252)
    abre(self.ms, "missions")
    self.ms.rows = {}
    for i = 1, FILAS_MS do
        local r = CreateFrame("Frame", nil, self.ms.body)
        r:SetHeight(21)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * 21)
        r:SetPoint("RIGHT")
        r.n = K:Text(r, 11, COL.muted, nil, "RIGHT")
        r.n:SetPoint("TOPRIGHT")
        r.t = K:Text(r, 11)
        r.t:SetPoint("TOPLEFT")
        r.t:SetPoint("RIGHT", r.n, "LEFT", -6, 0)
        r.t:SetHeight(14)
        r.bar = K:Bar(r)
        r.bar:SetHeight(4)
        r.bar:SetPoint("BOTTOMLEFT", 0, 1)
        r.bar:SetPoint("BOTTOMRIGHT", 0, 1)
        self.ms.rows[i] = r
    end
    self.ms.empty = K:Text(self.ms.body, 12, COL.muted)
    self.ms.empty:SetPoint("TOPLEFT")
    self.ms.empty:SetPoint("RIGHT")
    self.ms.empty:SetText("¡Has completado todas las de esta semana!")

    self.news = textCard(f, "Novedades de la hermandad", "Interface\\Icons\\INV_Misc_Book_09")
    self.news:SetPoint("TOPLEFT", self.sr, "TOPRIGHT", 10, 0)
    self.news:SetPoint("BOTTOMRIGHT")

    if not ER.settings.welcomed then self:Welcome(f) end
end

function home:Welcome(f)
    local w = K:Panel(f, { 0.04, 0.06, 0.07, 0.98 }, COL.gold)
    w:SetAllPoints()
    w:SetFrameLevel(f:GetFrameLevel() + 20)
    w:EnableMouse(true)
    local logo = w:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(ER.LOGO)
    logo:SetWidth(120)
    logo:SetHeight(120)
    logo:SetPoint("TOP", 0, -20)
    local t = K:Text(w, 20, COL.goldL, nil, "CENTER")
    t:SetPoint("TOP", logo, "BOTTOM", 0, -8)
    t:SetText("Bienvenido a Eternal Reapers Lite")
    local b = K:Text(w, 13, nil, nil, "CENTER")
    b:SetPoint("TOP", t, "BOTTOM", 0, -14)
    b:SetWidth(500)
    b:SetSpacing(5)
    local c = ER.HEX.cyan
    b:SetText("Lo imprescindible de la hermandad en una ventana pequeña:\n\n" ..
        c .. "Convocatorias|r  apúntate con un clic\n" ..
        c .. "Botín|r  reserva objetos y mira lo que ha caído\n" ..
        c .. "Misiones|r  se cuentan solas y dan Eternal Coins\n\n" ..
        "Ábrelo cuando quieras con /er o con el botón del minimapa.")
    local ok = K:Button(w, "¡Vamos!", 140, 30, "primary")
    ok:SetPoint("BOTTOM", 0, 22)
    ok:OnClick(function()
        ER.settings.welcomed = true
        w:Hide()
    end)
end

function home:refresh()
    local me = U.Me()
    local b, pos = ER.EC:Balance(me), ER.EC:Position(me)
    local wk = b.weeks[U.Week()] or 0
    self.ec.big:SetText(U.Num(b.net))
    self.ec.text:SetText("Esta semana " .. (wk >= 0 and GOOD or BAD) .. U.Signed(wk) .. "|r\nPuesto " .. G .. (pos and ("#" .. pos) or "-") .. "|r")

    local ev = ER.Events:Next()
    for _, x in ipairs({ self.ev.yes, self.ev.no, self.ev.more }) do K.Show(x, ev) end
    if ev then
        local su, c = ev.signups[me], ER.Events:Counts(ev)
        self.ev.text:SetText(G .. ER.Events:Title(ev) .. "|r\n" .. U.Until(ev.start) .. "  ·  van " .. (c.yes + c.late) .. "  ·  " ..
            (su and ("tú: " .. ER.Events.STATUS[su.s].text) or (BAD .. "no has contestado|r")))
        self.ev.yes:OnClick(function() ER.Events:Signup(ev.id, "yes", miRol()) end)
        self.ev.no:OnClick(function() ER.Events:Signup(ev.id, "no", miRol()) end)
        self.ev.yes:SetStyle((not su or su.s == "yes") and "primary" or "ghost")
        self.ev.no:SetStyle(su and su.s == "no" and "danger" or "ghost")
    else
        self.ev.text:SetText(M .. "No hay bandas convocadas. Cuando un oficial cree una, saldrá aquí.|r")
    end

    local l = ER.SR:Active()
    local mine = l and ER.SR:Mine(l) or {}
    if l then
        self.sr.info:SetText(ER.SR:Title(l) .. "  ·  " .. (l.locked and (BAD .. "cerrada|r") or
            (#mine < (l.max or 2) and (WARN .. "te quedan " .. ((l.max or 2) - #mine) .. "|r") or (GOOD .. "completas|r"))))
    else
        self.sr.info:SetText("No hay reservas abiertas.")
    end
    for i, ic in ipairs(self.sr.icons) do
        if mine[i] then ic:SetItem(mine[i])
        elseif l then ic:SetIcon("Interface\\PaperDoll\\UI-Backpack-EmptySlot") ic.tip = "Hueco libre" end
        K.Show(ic, l and i <= math.max(l.max or 2, #mine))
    end

    -- las más cerca de completarse
    local list = {}
    for _, m in ipairs(ER.Missions:Active()) do
        local s = ER.Missions.State(m)
        if s.step <= #m.steps and (not m.chain or s.step > 1 or (s.n or 0) > 0) then
            local goal = m.steps[s.step].goal or 1
            local val = math.min(ER.Missions:Value(m, s), goal)
            list[#list + 1] = { m = m, val = val, goal = goal, f = val / goal }
        end
    end
    table.sort(list, function(x, y) if x.f ~= y.f then return x.f > y.f end return x.m.title < y.m.title end)
    for i, r in ipairs(self.ms.rows) do
        local x = list[i]
        if x then
            local rar = ER.MissionCatalog.RARITY[x.m.rarity]
            r.t:SetText("|cff" .. rar.hex .. x.m.title .. "|r")
            r.n:SetText(x.val .. "/" .. x.goal)
            r.bar:Set(x.val, x.goal)
            r.bar:SetStatusBarColor(rar.color[1], rar.color[2], rar.color[3], 1)
        end
        K.Show(r, x)
    end
    K.Show(self.ms.empty, #list == 0)

    local feed = ER.Novedades:Feed(20)
    self.news:Set(#feed > 0 and table.concat(feed, "\n") or (M .. "Aquí verás lo que pasa en la hermandad: botín, convocatorias, encuestas, misiones...|r"))
end

-------------------------------------------------------------------------------
-- Convocatorias: una tarjeta por banda con los botones para apuntarse
-------------------------------------------------------------------------------
local EV = ER.Events
local ev = ER:Page({
    key = "events", section = "semana", order = 2, title = "Convocatorias", icon = "Interface\\Icons\\INV_Misc_Bell_01",
    subtitle = "Apúntate con un clic. Pasa el ratón por una banda para ver quién va.",
    slash = { "convocatorias", "eventos", "calendario", "bandas" },
    badge = function()
        local n = 0
        for _, e in ipairs(EV:Upcoming()) do if not e.signups[U.Me()] then n = n + 1 end end
        return n
    end,
})
local ALTO_EV = 118

local function quienVa(c)
    local e = c.ev
    if not e then return end
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:AddLine(EV:Title(e), COL.goldL[1], COL.goldL[2], COL.goldL[3])
    GameTooltip:AddLine("Convoca " .. U.Colored(e.by), 0.6, 0.63, 0.66)
    if e.note and e.note ~= "" then GameTooltip:AddLine(e.note, 1, 1, 1, true) end
    local nadie = true
    for _, key in ipairs({ "yes", "late", "maybe", "no" }) do
        local t = {}
        for nombre, s in pairs(e.signups) do
            if s.s == key then
                t[#t + 1] = U.Colored(nombre) .. " " .. M .. (ER.Players.ROLE_TEXT[s.role or ""] or "") .. (e.bench[nombre] and ", suplente" or "") ..
                    (s.note and (", " .. s.note) or "") .. "|r"
            end
        end
        table.sort(t)
        if #t > 0 then
            nadie = false
            local col = EV.STATUS[key].color
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(EV.STATUS[key].text .. " (" .. #t .. ")", col[1], col[2], col[3])
            for i = 1, math.min(#t, 25) do GameTooltip:AddLine(t[i], 1, 1, 1) end
        end
    end
    if nadie then GameTooltip:AddLine("Nadie se ha apuntado todavía. ¡Sé el primero!", 0.6, 0.63, 0.66) end
    GameTooltip:Show()
end

local function responde(id, key)
    if key ~= "late" then EV:Signup(id, key, miRol()) return end
    ER:Prompt("Llego tarde", "¿Cuánto tarde? (opcional)", "", function(nota)
        nota = U.Trim(nota)
        EV:Signup(id, key, miRol(), nota ~= "" and nota or nil)
    end)
end

local function tarjetaEv(padre)
    local c = K:Panel(padre, COL.panel, COL.border)
    c:SetHeight(ALTO_EV)
    c:EnableMouse(true)
    c:SetScript("OnEnter", quienVa)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.banda = c:CreateTexture(nil, "ARTWORK")
    c.banda:SetPoint("TOPLEFT", 1, -1)
    c.banda:SetPoint("BOTTOMLEFT", 1, 1)
    c.banda:SetWidth(3)
    c.icon = K:Icon(c, 42)
    c.icon:SetPoint("TOPLEFT", 12, -10)
    c.icon:EnableMouse(false)
    c.tag = K:Tag(c, "", COL.bad)
    c.tag:SetPoint("TOPRIGHT", -10, -12)
    c.title = K:Text(c, 15, COL.goldL)
    c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, 0)
    c.title:SetPoint("RIGHT", c.tag, "LEFT", -8, 0)
    c.title:SetHeight(18)
    c.when = K:Text(c, 12, COL.cyan)
    c.when:SetPoint("TOPLEFT", c.title, "BOTTOMLEFT", 0, -3)
    c.counts = K:Text(c, 12)
    c.counts:SetPoint("TOPLEFT", c.icon, "BOTTOMLEFT", 0, -7)
    c.counts:SetPoint("RIGHT", -10, 0)
    c.counts:SetHeight(14)
    c.btns = {}
    for i, key in ipairs({ "yes", "late", "maybe", "no" }) do
        local b = K:Button(c, EV.STATUS[key].text, 94, 24, "ghost")
        b.key = key
        b:SetPoint("BOTTOMLEFT", 12 + (i - 1) * 100, 10)
        b:OnClick(function() responde(c.ev.id, key) end)
        c.btns[i] = b
    end
    return c
end

function ev:build(f)
    local l = K:Text(f, 12, COL.muted)
    l:SetPoint("TOPLEFT", 0, -5)
    l:SetText("Vas como:")
    local roles = { { key = "TANK", text = "Tanque" }, { key = "HEAL", text = "Sanador" }, { key = "DPS", text = "Daño" } }
    self.roles = K:Segments(f, roles, miRol, function(v)
        ER.char.rol = v
        -- cambia también en las bandas a las que ya estás apuntado
        for _, e in ipairs(EV:Upcoming()) do
            local su = e.signups[U.Me()]
            if su and su.s ~= "no" and su.role ~= v then
                if not EV:Signup(e.id, su.s, v, su.note) then break end
            end
        end
    end, 92)
    self.roles:SetPoint("LEFT", l, "RIGHT", 10, 0)
    self.scroll = K:Scroll(f)
    self.scroll:SetPoint("TOPLEFT", 0, -34)
    self.scroll:SetPoint("BOTTOMRIGHT")
    self.cards = {}
    self.empty = K:Empty(f, "Interface\\Icons\\INV_Misc_Bell_01", "No hay bandas convocadas", "Cuando un oficial cree una, aparecerá aquí y podrás apuntarte con un clic.")
    self.empty:SetPoint("CENTER", 0, 10)
end

function ev:refresh()
    self.roles:Refresh()
    local list = EV:Upcoming()
    for i, e in ipairs(list) do
        local c = self.cards[i] or tarjetaEv(self.scroll.child)
        self.cards[i] = c
        c.ev = e
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", 0, -(i - 1) * (ALTO_EV + 10))
        c:SetPoint("RIGHT", self.scroll.child, "RIGHT", -4, 0)
        local su, n = e.signups[U.Me()], EV:Counts(e)
        local st = su and EV.STATUS[su.s]
        c.icon:SetIcon(ER.MissionCatalog.Icon({ raid = e.raid }), COL.gold)
        c.title:SetText(EV:Title(e))
        c.when:SetText((U.DayName(e.start):gsub("^%l", string.upper)) .. " " .. U.Date(e.start, true) .. "  ·  " .. U.Until(e.start))
        c.counts:SetText(GOOD .. "Van " .. (n.yes + n.late) .. "|r" .. (e.size and (" de " .. e.size) or "") .. "   ·   Tanques " .. n.TANK .. "   ·   Sanadores " ..
            n.HEAL .. "   ·   Daño " .. n.DPS .. (n.maybe > 0 and ("   ·   Quizá " .. n.maybe) or ""))
        local banca = su and e.bench[U.Me()]
        c.tag:Set(banca and "Suplente" or (st and st.text or "Sin respuesta"), banca and COL.warn or (st and st.color or COL.bad))
        K:Solid(c.banda, st and st.color or COL.bad, 1)
        for _, b in ipairs(c.btns) do b:SetStyle(su and su.s == b.key and (b.key == "no" and "danger" or "primary") or "ghost") end
        c:Show()
    end
    for i = #list + 1, #self.cards do self.cards[i]:Hide() end
    self.scroll:SetChildHeight(#list * (ALTO_EV + 10))
    K.Show(self.empty, #list == 0)
end

-------------------------------------------------------------------------------
-- Botín: reservas e historial
-------------------------------------------------------------------------------
local SR, LD, H = ER.SR, ER.LootData, ER.History
local bot = ER:Page({
    key = "sr", section = "semana", order = 3, title = "Botín", icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
    subtitle = "Reserva lo que quieres de la próxima banda y mira lo repartido.",
    slash = { "reservas", "reserva", "softres", "botin", "historial", "mesa" },
    badge = function()
        local l = SR:Active()
        local n = l and not l.locked and math.max(0, (l.max or 2) - #SR:Mine(l)) or 0
        for _, it in ipairs(ER.Mesa.session and ER.Mesa.session.items or {}) do
            if it.st == "open" and not ER.Mesa.responses[it.i] then n = n + 1 end
        end
        return n
    end,
})

function bot:build(f)
    self.mode, self.boss, self.query, self.who, self.hquery = self.mode or "res", "all", "", self.who or "all", ""
    self.seg = K:Segments(f, { { key = "res", text = "Reservas" }, { key = "hist", text = "Historial" } },
        function() return self.mode end, function(v) self.mode = v ER:RefreshPage() end, 110)
    self.seg:SetPoint("TOPLEFT")
    self.mesa = K:Button(f, "Mesa de botín", 150, 24, "ghost")
    self.mesa:SetPoint("TOPRIGHT")
    self.mesa:OnClick(function() if ER.Mesa.session then ER.Mesa:Window():Show() end end)
    K:Tooltip(self.mesa, "Mesa de botín", function()
        return ER.Mesa.session and "Abre la ventana para responder a lo que ha caído." or "Cuando quien reparte abra el botín de un jefe, la ventana sale sola."
    end)

    -- Reservas
    local r = CreateFrame("Frame", nil, f)
    r:SetPoint("TOPLEFT", 0, -32)
    r:SetPoint("BOTTOMRIGHT")
    self.res = r
    self.listDD = K:Dropdown(r, 230, function()
        local out = {}
        for _, l in ipairs(SR:Lists()) do
            out[#out + 1] = { value = l.id, text = SR:Title(l) .. (l.closed and " (archivada)" or (l.locked and " (cerrada)" or "")) }
        end
        if #out == 0 then out[1] = { value = nil, text = "No hay listas" } end
        return out
    end, function() return self.listId end, function(v) self.listId = v self.boss = "all" ER:RefreshPage() end)
    self.listDD:SetPoint("TOPLEFT")
    self.bossDD = K:Dropdown(r, 180, function()
        local out = { { value = "all", text = "Todos los jefes" } }
        local l = SR:Get(self.listId)
        local banda = l and LD:Raid(l.raid)
        for _, b in ipairs(banda and banda.bosses or {}) do out[#out + 1] = { value = b.key, text = b.nameES or b.name } end
        return out
    end, function() return self.boss end, function(v) self.boss = v ER:RefreshPage() end)
    self.bossDD:SetPoint("LEFT", self.listDD, "RIGHT", 6, 0)
    local busca = K:EditBox(r, 100, 24, "Buscar objeto...")
    busca:SetPoint("LEFT", self.bossDD, "RIGHT", 6, 0)
    busca:SetPoint("RIGHT")
    busca.onChange = function(t) self.query = t ER:RefreshPage() end

    local mias = K:Panel(r, COL.panel, COL.border)
    mias:SetPoint("TOPLEFT", 0, -30)
    mias:SetPoint("RIGHT")
    mias:SetHeight(62)
    mias.info = K:Text(mias, 11, COL.muted)
    mias.info:SetPoint("TOPLEFT", 8, -6)
    mias.info:SetPoint("RIGHT", -8, 0)
    mias.info:SetHeight(14)
    mias.slots = {}
    for i = 1, 4 do
        local ic = K:Icon(mias, 32)
        ic.label = K:Text(mias, 11)
        ic.label:SetPoint("LEFT", ic, "RIGHT", 6, 0)
        ic.label:SetHeight(28)
        mias.slots[i] = ic
    end
    self.mias = mias

    self.items = K:Table(r, {
        { key = "name", title = "Objeto", weight = 1, minWidth = 200, icon = function(x) return x.id end,
          text = function(x) return U.ItemText(x.id) end, sort = function(x) return x.item.name end },
        { key = "boss", title = "Jefe", width = 130, text = function(x) return x.bossName or "" end },
        { key = "n", title = "Reservas", width = 66, align = "RIGHT", text = function(x) return #x.holders > 0 and tostring(#x.holders) or "" end,
          sort = function(x) return #x.holders end },
        { key = "mine", title = "", width = 82, text = function(x) return x.mine and (GOOD .. "Reservado|r") or (M .. "Reservar|r") end },
    }, {
        rowH = 26, selectable = false,
        empty = "No hay ninguna lista de reservas abierta. La abren los oficiales antes de cada banda.",
        onClick = function(x)
            local l = SR:Get(self.listId)
            if not l then return end
            local ok, err
            if x.mine then ok, err = SR:Unreserve(l, x.id) else ok, err = SR:Reserve(l, x.id) end
            if not ok and err and ER.listo then ER:Alert("No se pudo: " .. tostring(err)) end
        end,
        tip = function(x)
            return { x.item.name, #x.holders > 0 and ("Reservado por: " .. table.concat(x.holders, ", ")) or "Nadie lo ha reservado.",
                M .. "Clic: reservar o quitar la reserva.|r" }
        end,
    })
    self.items:SetPoint("TOPLEFT", 0, -98)
    self.items:SetPoint("BOTTOMRIGHT")

    -- Historial
    local h = CreateFrame("Frame", nil, f)
    h:SetPoint("TOPLEFT", 0, -32)
    h:SetPoint("BOTTOMRIGHT")
    self.hist = h
    local dd = K:Dropdown(h, 160, {
        { value = "all", text = "Toda la hermandad" }, { value = "me", text = "Solo lo mío" }, { value = "week", text = "Esta semana" },
    }, function() return self.who end, function(x) self.who = x ER:RefreshPage() end)
    dd:SetPoint("TOPLEFT")
    local hb = K:EditBox(h, 190, 24, "Buscar objeto o jugador...")
    hb:SetPoint("LEFT", dd, "RIGHT", 6, 0)
    hb.onChange = function(t) self.hquery = t ER:RefreshPage() end
    self.sum = K:Text(h, 11, COL.muted, nil, "RIGHT")
    self.sum:SetPoint("TOPRIGHT", 0, -6)
    self.lista = K:Table(h, {
        { key = "t", title = "Cuándo", width = 92, text = function(x) return U.Date(x.t, true) end, sort = function(x) return x.t end, sortDesc = true },
        { key = "item", title = "Objeto", weight = 1, minWidth = 190, icon = function(x) return x.item end, text = function(x) return U.ItemText(x.item) end,
          sort = function(x) return U.Item(x.item).name end },
        { key = "name", title = "Para", width = 100, text = function(x) return U.Colored(x.name) end, sort = function(x) return x.name end },
        { key = "method", title = "Cómo", width = 90, text = function(x) return H.METHOD[x.method] or x.method or "" end },
        { key = "ec", title = "EC", width = 48, align = "RIGHT", text = function(x) return x.ec and U.Num(x.ec) or "" end, sort = function(x) return x.ec or 0 end },
    }, {
        rowH = 26, sortKey = "t", sortDesc = true, selectable = false, empty = "Todavía no se ha repartido nada con el addon.",
        tip = function(x)
            local b = x.raid and x.boss and LD:Boss(x.raid, x.boss)
            local t = { U.Item(x.item).name, "Para " .. x.name .. (b and (" · " .. (b.nameES or b.name)) or "") }
            if x.note then t[#t + 1] = x.note end
            t[#t + 1] = "Repartido por " .. x.by .. ", " .. U.Ago(x.t)
            return t
        end,
    })
    self.lista:SetPoint("TOPLEFT", 0, -30)
    self.lista:SetPoint("BOTTOMRIGHT")
end

function bot:Reservas()
    if not self.listId or not SR:Get(self.listId) then self.listId = (SR:Active() or SR:Lists()[1] or {}).id end
    self.listDD:Refresh()
    self.bossDD:Refresh()
    local l = SR:Get(self.listId)
    local mine, rows, tengo = SR:Mine(l), {}, {}
    for _, id in ipairs(mine) do tengo[id] = true end
    local banda = l and LD:Raid(l.raid)
    for _, b in ipairs(banda and banda.bosses or {}) do
        if self.boss == "all" or self.boss == b.key then
            for _, id in ipairs(LD:Items(l.raid, b.key, l.mode)) do
                local it = U.Item(id)
                if U.Match(it.name, self.query) then
                    rows[#rows + 1] = { id = id, item = it, bossName = b.nameES or b.name, holders = SR:Holders(l, id), mine = tengo[id] }
                end
            end
        end
    end
    self.items:SetRows(rows)
    local max = l and math.min(4, math.max(l.max or 2, #mine)) or 0
    if l then
        local estado = l.closed and "archivada" or (l.locked and (BAD .. "cerrada: ya no se puede cambiar|r") or (GOOD .. "abierta|r"))
        self.mias.info:SetText(G .. "Mis reservas|r  " .. #mine .. " de " .. (l.max or 2) .. "  ·  " .. estado .. "  ·  han reservado " .. U.Count(l.res) ..
            (l.note and l.note ~= "" and ("  ·  " .. l.note) or ""))
    else
        self.mias.info:SetText("No hay ninguna lista abierta.")
    end
    local ancho = (self.mias:GetWidth() - 16) / math.max(1, max)
    for i, ic in ipairs(self.mias.slots) do
        local on = i <= max
        if on then
            ic:ClearAllPoints()
            ic:SetPoint("BOTTOMLEFT", 8 + (i - 1) * ancho, 5)
            ic.label:SetWidth(math.max(20, ancho - 46))
            if mine[i] then
                ic:SetItem(mine[i])
                local otros = #SR:Holders(l, mine[i]) - 1
                ic.label:SetText(U.ItemText(mine[i]) .. (otros > 0 and (" " .. M .. "+" .. otros .. "|r") or ""))
            else
                ic:SetIcon("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
                ic.tip = "Pulsa un objeto de la lista para reservarlo."
                ic.label:SetText(M .. "Hueco libre|r")
            end
        end
        K.Show(ic, on)
        K.Show(ic.label, on)
    end
end

function bot:Historial()
    local yo, semana, rows, ec = ER.Players:Main(U.Me()), U.Week(), {}, 0
    for _, x in ipairs(H:All()) do
        local ok = self.who == "all" or (self.who == "me" and ER.Players:Main(x.name) == yo) or (self.who == "week" and U.Week(x.t) == semana)
        if ok and self.hquery ~= "" then ok = U.Match(x.name, self.hquery) or U.Match(U.Item(x.item).name, self.hquery) end
        if ok then rows[#rows + 1] = x ec = ec + (x.ec or 0) end
    end
    self.lista:SetRows(rows)
    self.sum:SetText(U.Plural(#rows, "objeto") .. (ec > 0 and ("  ·  " .. U.Num(ec) .. " EC") or ""))
end

function bot:refresh()
    self.seg:Refresh()
    K.Show(self.res, self.mode == "res")
    K.Show(self.hist, self.mode == "hist")
    self.mesa:SetEnabled(ER.Mesa.session ~= nil)
    self.mesa:SetStyle(ER.Mesa.session and "gold" or "ghost")
    if self.mode == "res" then self:Reservas() else self:Historial() end
end
ER:On("ER_MESA", function() if bot:Visible() then ER:RefreshPage() end ER:PaintNav() end)

-------------------------------------------------------------------------------
-- Ayuda
-------------------------------------------------------------------------------
local help = ER:Page({
    key = "help", section = "hermandad", order = 9, title = "Ayuda", icon = "Interface\\Icons\\INV_Misc_QuestionMark",
    subtitle = "Qué hace cada cosa y los comandos.", noNav = true, slash = { "ayuda" },
})
function help:build(f)
    local sc = K:Scroll(f)
    sc:SetAllPoints()
    local t = K:Text(sc.child, 12)
    t:SetPoint("TOPLEFT", 4, -4)
    t:SetWidth(550)
    t:SetJustifyV("TOP")
    t:SetSpacing(4)
    t:SetText(table.concat({
        G .. "Eternal Reapers " .. ER.VERSION .. "|r", ER.AUTHOR, "",
        G .. "Comandos|r",
        "/er  abre o cierra la ventana   ·   /er mesa  la Mesa de botín",
        "/er convocatorias   ·   /er reservas   ·   /er misiones   ·   /er ec", "",
        G .. "¿En qué se diferencia del completo?|r",
        "Comparte los mismos datos: tus Eternal Coins, reservas y misiones son las mismas y todos os veis entre vosotros.",
        "El completo añade fichas de jugadores, composición, bloqueos, legendarios, códice, mercado, banco, chat, títulos, reclutar y las herramientas de los oficiales.",
        "Si activas los dos, se abre el completo y la Lite se queda en reposo. Deja los dos activados una vez para pasar los datos de uno a otro.", "",
        G .. "«Poniéndote al día»|r",
        "Al entrar, la Lite pregunta a los compañeros conectados qué le falta. Hasta oír a alguno no deja apuntarse ni reservar, para que nada se descuadre. Suele tardar menos de un minuto.", "",
        G .. "Seguridad|r",
        "Cada cambio queda firmado por quien lo hizo en el registro de la hermandad, y se comprueba en el ordenador de cada miembro.",
    }, "\n"))
    sc:SetChildHeight(t:GetStringHeight() + 20)
end
