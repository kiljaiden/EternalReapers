--[[
    UI/Shell.lua - ventana principal: barra lateral (escudo, buscador, secciones y páginas), cabecera de la página
    con sus acciones, contenido y barra de estado (sincronía).

      ER:Section{ key, title, order }
      ER:Page{ key, section, title, subtitle, icon, order, officer, slash = {..},
               build(page, f), refresh(page, f), badge() -> n, search(query) -> { {text, icon, fn} } }
      page:Action(texto, estilo, fn, ancho?) -> botón en la cabecera (de derecha a izquierda)
      ER:Open(clave|alias, ...) ; ER:Toggle() ; ER:Refresh()
]]
local ER = EternalReapers
local K = ER.Kit
local U = ER.U
local COL = ER.COLORS

local SIDEBAR_W = 206
local sections, pages, pageList = {}, {}, {}
ER.pages = pages
local extensions = {}

-- El complemento de oficiales añade botones y paneles a las páginas: fn(page, frame) tras construirla.
function ER:Extend(key, fn)
    extensions[key] = extensions[key] or {}
    table.insert(extensions[key], fn)
    local p = pages[key]
    if p and p.frame then ER:Safe(fn, p, p.frame) end
end

function ER:Section(def)
    sections[def.key] = def
end

local Page = {}
Page.__index = Page

function ER:Page(def)
    setmetatable(def, Page)
    def.order = def.order or 50
    pages[def.key] = def
    pageList[#pageList + 1] = def
    table.sort(pageList, function(a, b)
        local sa, sb = sections[a.section] or { order = 99 }, sections[b.section] or { order = 99 }
        if sa.order ~= sb.order then return (sa.order or 99) < (sb.order or 99) end
        return a.order < b.order
    end)
    if ER.main then ER:BuildNav() end
    return def
end

function Page:Action(text, style, fn, w)
    self.actions = self.actions or {}
    local b = K:Button(self.bar, text, w, 24, style or "ghost")
    if not w then b:FitText(26) end
    local last = self.actions[#self.actions]
    if last then b:SetPoint("RIGHT", last, "LEFT", -6, 0) else b:SetPoint("RIGHT", 0, 0) end
    b:OnClick(fn)
    self.actions[#self.actions + 1] = b
    return b
end

function Page:Visible() return ER.main and ER.main:IsShown() and ER.current == self end

local function visiblePage(p)
    if p.officer and not ER.Perm:IsOfficer() then return false end
    if p.hidden and p.hidden() then return false end
    return true
end

-------------------------------------------------------------------------------
-- Construcción
-------------------------------------------------------------------------------
local main

local function buildSidebar()
    local sb = CreateFrame("Frame", nil, main)
    sb:SetPoint("TOPLEFT", 1, -1)
    sb:SetPoint("BOTTOMLEFT", 1, 1)
    sb:SetWidth(SIDEBAR_W)
    local bg = sb:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    K:Solid(bg, { 0.04, 0.06, 0.072 }, 1)
    local edge = sb:CreateTexture(nil, "ARTWORK")
    edge:SetPoint("TOPRIGHT")
    edge:SetPoint("BOTTOMRIGHT")
    edge:SetWidth(1)
    K:Solid(edge, COL.gold, 0.45)
    main.sidebar = sb

    local logo = sb:CreateTexture(nil, "ARTWORK")
    logo:SetTexture(ER.LOGO)
    logo:SetWidth(58)
    logo:SetHeight(58)
    logo:SetPoint("TOPLEFT", 10, -8)
    local t1 = K:Text(sb, 16, COL.cyan)
    t1:SetPoint("TOPLEFT", logo, "TOPRIGHT", 6, -12)
    t1:SetText("Eternal")
    local t2 = K:Text(sb, 16, COL.gold)
    t2:SetPoint("TOPLEFT", t1, "BOTTOMLEFT", 0, -1)
    t2:SetText("Reapers")
    local v = K:Text(sb, 9, COL.muted)
    v:SetPoint("TOPLEFT", t2, "BOTTOMLEFT", 0, -2)
    v:SetText("v" .. ER.VERSION)
    -- arrastrar desde el escudo
    local drag = CreateFrame("Frame", nil, sb)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT")
    drag:SetHeight(74)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() main:StartMoving() end)
    drag:SetScript("OnDragStop", function()
        main:StopMovingOrSizing()
        local p, _, rp, x, y = main:GetPoint()
        ER.settings.window.main = { p, rp, x, y }
    end)

    local search = K:EditBox(sb, SIDEBAR_W - 20, 24, "Buscar jugador, objeto...")
    search:SetPoint("TOPLEFT", 10, -78)
    search.onChange = function(text) ER:ShowSearch(text) end
    search.onEnter = function()
        local r = main.results and main.results.first
        if r then r() end
    end
    search:HookScript("OnEditFocusLost", function()
        ER:After(0.2, function() if main.results then main.results:Hide() end end)
    end)
    main.search = search

    local nav = K:Scroll(sb)
    nav:SetPoint("TOPLEFT", 0, -110)
    nav:SetPoint("BOTTOMRIGHT", -2, 74)
    main.nav = nav
    main.navItems = {}

    -- pie: mis EC
    local foot = CreateFrame("Button", nil, sb)
    foot:SetPoint("BOTTOMLEFT", 8, 30)
    foot:SetPoint("BOTTOMRIGHT", -8, 30)
    foot:SetHeight(40)
    K:Backdrop(foot, COL.panel, COL.border)
    foot.icon = foot:CreateTexture(nil, "ARTWORK")
    foot.icon:SetTexture("Interface\\Icons\\INV_Misc_Coin_17")
    foot.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    foot.icon:SetWidth(26)
    foot.icon:SetHeight(26)
    foot.icon:SetPoint("LEFT", 7, 0)
    foot.label = K:Text(foot, 10, COL.muted)
    foot.label:SetPoint("TOPLEFT", 40, -6)
    foot.label:SetText("Mis Eternal Coins")
    foot.value = K:Text(foot, 14, COL.goldL)
    foot.value:SetPoint("BOTTOMLEFT", 40, 6)
    foot:SetScript("OnClick", function() ER:Open("ec") end)
    main.ecFoot = foot

    local help = K:Button(sb, "Ajustes", 92, 22, "ghost")
    help:SetPoint("BOTTOMLEFT", 8, 6)
    help:OnClick(function() ER:Open("settings") end)
    local about = K:Button(sb, "Ayuda", 92, 22, "ghost")
    about:SetPoint("BOTTOMRIGHT", -8, 6)
    about:OnClick(function() ER:Open("help") end)
end

local function buildHeader()
    local h = CreateFrame("Frame", nil, main)
    h:SetPoint("TOPLEFT", SIDEBAR_W + 1, -1)
    h:SetPoint("TOPRIGHT", -1, -1)
    h:SetHeight(58)
    local bg = h:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    K:Solid(bg, COL.panel2, 1)
    local line = h:CreateTexture(nil, "ARTWORK")
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetHeight(1)
    K:Solid(line, COL.gold, 0.5)
    h.icon = K:Icon(h, 38)
    h.icon:SetPoint("LEFT", 12, 0)
    h.title = K:Text(h, 17, COL.goldL)
    h.title:SetPoint("TOPLEFT", h.icon, "TOPRIGHT", 10, -2)
    h.sub = K:Text(h, 11, COL.muted)
    h.sub:SetPoint("BOTTOMLEFT", h.icon, "BOTTOMRIGHT", 10, 2)
    h.sub:SetWidth(380)
    h.sub:SetHeight(14)
    local close = CreateFrame("Button", nil, h, "UIPanelCloseButton")
    close:SetPoint("TOPRIGHT", 2, 2)
    close:SetScript("OnClick", function() main:Hide() end)
    h.bars = CreateFrame("Frame", nil, h)
    h.bars:SetPoint("RIGHT", -34, 0)
    h.bars:SetHeight(26)
    h.bars:SetWidth(460)
    h:EnableMouse(true)
    h:RegisterForDrag("LeftButton")
    h:SetScript("OnDragStart", function() main:StartMoving() end)
    h:SetScript("OnDragStop", function()
        main:StopMovingOrSizing()
        local p, _, rp, x, y = main:GetPoint()
        ER.settings.window.main = { p, rp, x, y }
    end)
    main.header = h
end

local function buildStatus()
    local s = CreateFrame("Frame", nil, main)
    s:SetPoint("BOTTOMLEFT", SIDEBAR_W + 1, 1)
    s:SetPoint("BOTTOMRIGHT", -1, 1)
    s:SetHeight(28)
    local bg = s:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    K:Solid(bg, { 0.04, 0.06, 0.072 }, 1)
    s.dot = s:CreateTexture(nil, "ARTWORK")
    s.dot:SetWidth(8)
    s.dot:SetHeight(8)
    s.dot:SetPoint("LEFT", 12, 0)
    s.text = K:Text(s, 11, COL.muted)
    s.text:SetPoint("LEFT", s.dot, "RIGHT", 6, 0)
    s.credit = K:Text(s, 10, COL.muted, nil, "RIGHT")
    s.credit:SetPoint("RIGHT", -10, 0)
    s.credit:SetText("v" .. ER.VERSION .. " · " .. ER.AUTHOR)
    main.status = s
end

function ER:BuildNav()
    if not main then return end
    for _, it in ipairs(main.navItems) do it:Hide() end
    local y, i = -4, 0
    local child = main.nav.child
    local lastSection
    local function item()
        i = i + 1
        local it = main.navItems[i]
        if not it then
            it = CreateFrame("Button", nil, child)
            it:SetHeight(26)
            it.bg = it:CreateTexture(nil, "BACKGROUND")
            it.bg:SetAllPoints()
            it.hl = it:CreateTexture(nil, "HIGHLIGHT")
            it.hl:SetAllPoints()
            K:Solid(it.hl, COL.hover, COL.hover[4])
            it.mark = it:CreateTexture(nil, "ARTWORK")
            it.mark:SetPoint("TOPLEFT")
            it.mark:SetPoint("BOTTOMLEFT")
            it.mark:SetWidth(3)
            K:Solid(it.mark, COL.cyan, 1)
            it.icon = it:CreateTexture(nil, "ARTWORK")
            it.icon:SetWidth(18)
            it.icon:SetHeight(18)
            it.icon:SetPoint("LEFT", 14, 0)
            it.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            it.text = K:Text(it, 12)
            it.text:SetPoint("LEFT", it.icon, "RIGHT", 8, 0)
            it.badge = K:Badge(it)
            it.badge:SetPoint("RIGHT", -8, 0)
            main.navItems[i] = it
        end
        it:ClearAllPoints()
        it:SetPoint("TOPLEFT", 4, y)
        it:SetPoint("RIGHT", child, "RIGHT", -4, 0)
        it:Show()
        return it
    end
    for _, p in ipairs(pageList) do
        if visiblePage(p) and not p.noNav then
            if p.section ~= lastSection then
                lastSection = p.section
                local sec = sections[p.section]
                local it = item()
                it:SetHeight(22)
                it.page = nil
                it:Disable()
                it.icon:Hide()
                it.mark:Hide()
                it.badge:Hide()
                it.bg:SetTexture(nil)
                it.text:ClearAllPoints()
                it.text:SetPoint("BOTTOMLEFT", 8, 3)
                it.text:SetFont(K.FONT, 10, "")
                it.text:SetTextColor(COL.gold[1], COL.gold[2], COL.gold[3])
                it.text:SetText(string.upper(sec and sec.title or p.section or ""))
                y = y - 24
            end
            local it = item()
            it:SetHeight(26)
            it.page = p
            it:Enable()
            it.icon:Show()
            it.icon:SetTexture(p.icon)
            it.text:ClearAllPoints()
            it.text:SetPoint("LEFT", it.icon, "RIGHT", 8, 0)
            it.text:SetFont(K.FONT, 12, "")
            it.text:SetText(p.title)
            it:SetScript("OnClick", function() ER:Show(p.key) end)
            y = y - 27
        end
    end
    main.nav:SetChildHeight(-y + 6)
    ER:PaintNav()
end

function ER:PaintNav()
    if not main then return end
    for _, it in ipairs(main.navItems) do
        local p = it.page
        if p and it:IsShown() then
            local sel = ER.current == p
            if sel then K:Solid(it.bg, COL.sel, COL.sel[4]) else it.bg:SetTexture(nil) end
            K.Show(it.mark, sel)
            local c = sel and COL.goldL or COL.text
            it.text:SetTextColor(c[1], c[2], c[3])
            local n = 0
            if p.badge then
                local ok, v = pcall(p.badge, p)
                n = ok and v or 0
            end
            it.badge:Set(n)
        end
    end
end

local function build()
    main = CreateFrame("Frame", "EternalReapersMain", UIParent)
    ER.main = main
    main:SetWidth(990)
    main:SetHeight(650)
    main:SetPoint("CENTER")
    main:SetFrameStrata("HIGH")
    main:SetToplevel(true)
    main:SetClampedToScreen(true)
    main:SetMovable(true)
    main:EnableMouse(true)
    K:Backdrop(main, COL.bg, COL.gold)
    tinsert(UISpecialFrames, "EternalReapersMain")
    buildSidebar()
    buildHeader()
    buildStatus()
    main.content = CreateFrame("Frame", nil, main)
    main.content:SetPoint("TOPLEFT", SIDEBAR_W + 15, -72)
    main.content:SetPoint("BOTTOMRIGHT", -14, 40)
    local pos = ER.settings.window.main
    if pos then
        main:ClearAllPoints()
        main:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
    end
    if (ER.settings.scale or 1) < 0.85 then ER.settings.scale = 1 end
    K.FONT_SCALE = ER.settings.fontScale or 1.08
    K.FONT = (ER.settings.font and ER.settings.font ~= "") and ER.settings.font or K.FONT_BASE
    main:SetScale(ER.settings.scale or 1)
    main:SetScript("OnShow", function()
        ER:BuildNav()
        ER:RefreshChrome()
        if ER.current then ER:RefreshPage() end
    end)
    main:Hide()
    ER:BuildNav()
end

-------------------------------------------------------------------------------
-- Navegación
-------------------------------------------------------------------------------
function ER:RefreshChrome()
    if not main then return end
    -- mis EC
    local ec = ER.EC and ER.EC:Balance(U.Me())
    main.ecFoot.value:SetText(ec and U.Num(ec.net) or "-")
    -- sincronía
    local s = main.status
    local peers = ER.Sync:Peers()
    if not IsInGuild() then
        K:Solid(s.dot, COL.bad, 1)
        s.text:SetText("No estás en una hermandad: casi todo necesita estar en Eternal Reapers.")
    elseif not ER.ledger then
        K:Solid(s.dot, COL.warn, 1)
        s.text:SetText("Cargando la hermandad...")
    else
        K:Solid(s.dot, peers > 0 and COL.good or COL.warn, 1)
        s.text:SetText(string.format("%s · %s con el addon · registro: %d entradas",
            peers > 0 and "Sincronizado" or "Esperando a otros miembros", U.Plural(peers, "miembro"), ER.ledger:Count()))
    end
    ER:PaintNav()
end

function ER:Show(key, ...)
    if not main then build() end
    local p = pages[key]
    if not p or not visiblePage(p) then return false end
    if ER.current and ER.current ~= p then
        if ER.current.frame then ER.current.frame:Hide() end
        if ER.current.bar then ER.current.bar:Hide() end
        if ER.current.onHide then ER:Safe(ER.current.onHide, ER.current) end
    end
    ER.current = p
    local h = main.header
    h.icon:SetIcon(p.icon, COL.gold)
    h.title:SetText(p.title)
    h.sub:SetText(p.subtitle or "")
    if not p.frame then
        p.frame = CreateFrame("Frame", nil, main.content)
        p.frame:SetAllPoints()
        p.bar = CreateFrame("Frame", nil, h.bars)
        p.bar:SetAllPoints()
        if p.build then ER:Safe(p.build, p, p.frame) end
        for _, fn in ipairs(extensions[p.key] or {}) do ER:Safe(fn, p, p.frame) end
    end
    p.frame:Show()
    p.bar:Show()
    if not main:IsShown() then main:Show() end
    if p.open then ER:Safe(p.open, p, ...) end
    ER:RefreshPage()
    ER:PaintNav()
    return true
end

function ER:RefreshPage()
    local p = ER.current
    if p and p.refresh and main and main:IsShown() then ER:Safe(p.refresh, p, p.frame) end
end

-- Vuelve a crear todas las páginas (cambio de vista o de escala).
function ER:Rebuild()
    if not main then return end
    local key = ER.current and ER.current.key
    for _, p in pairs(pages) do
        if p.frame then p.frame:Hide() p.frame:SetParent(nil) p.frame = nil end
        if p.bar then p.bar:Hide() p.bar:SetParent(nil) p.bar = nil end
        p.actions = nil
        if p.reset then p:reset() end
    end
    ER.current = nil
    if key then ER:Show(key) end
    ER:RefreshChrome()
end

function ER:Open(key, ...)
    key = (key or ""):lower()
    if pages[key] then return ER:Show(key, ...) end
    for _, p in pairs(pages) do
        for _, s in ipairs(p.slash or {}) do
            if s == key then return ER:Show(p.key, ...) end
        end
    end
    return false
end

function ER:Toggle()
    if not ER.sv then return end
    if main and main:IsShown() then main:Hide() return end
    if not main then build() end
    ER:Show(ER.current and ER.current.key or "home")
end

ER:On("ER_DATA", function()
    if main and main:IsShown() then
        ER:Debounce("page", 0.3, function()
            ER:RefreshPage()
            ER:RefreshChrome()
        end)
    end
end)
ER:On("ER_ROSTER", function()
    if main and main:IsShown() then
        ER:Debounce("page", 0.5, function()
            ER:BuildNav()
            ER:RefreshPage()
            ER:RefreshChrome()
        end)
    end
end)
ER:On("ER_ITEMS_CACHED", function()
    if main and main:IsShown() then ER:RefreshPage() end
end)

-------------------------------------------------------------------------------
-- Buscador global
-------------------------------------------------------------------------------
function ER:ShowSearch(query)
    query = U.Trim(query)
    local box = main.results
    if not box then
        box = K:Panel(main, { 0.05, 0.07, 0.085, 0.98 }, COL.gold)
        box:SetFrameStrata("FULLSCREEN_DIALOG")
        box:SetPoint("TOPLEFT", main.search, "BOTTOMLEFT", 0, -2)
        box:SetWidth(320)
        box.rows = {}
        main.results = box
    end
    if #query < 2 then box:Hide() return end
    local results = {}
    for _, p in ipairs(pageList) do
        if visiblePage(p) then
            if U.Match(p.title, query) then
                results[#results + 1] = { text = "Ir a: " .. p.title, icon = p.icon, fn = function() ER:Show(p.key) end }
            end
            if p.search then
                local ok, list = pcall(p.search, p, query)
                if ok and list then for _, r in ipairs(list) do results[#results + 1] = r end end
            end
        end
        if #results >= 12 then break end
    end
    box.first = nil
    for i = 1, math.max(#results, #box.rows) do
        local r = box.rows[i]
        local res = results[i]
        if res and i <= 12 then
            if not r then
                r = CreateFrame("Button", nil, box)
                r:SetHeight(22)
                r.hl = r:CreateTexture(nil, "HIGHLIGHT")
                r.hl:SetAllPoints()
                K:Solid(r.hl, COL.hover, 0.3)
                r.icon = r:CreateTexture(nil, "ARTWORK")
                r.icon:SetWidth(16)
                r.icon:SetHeight(16)
                r.icon:SetPoint("LEFT", 6, 0)
                r.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                r.text = K:Text(r, 12)
                r.text:SetPoint("LEFT", 28, 0)
                r.text:SetPoint("RIGHT", -6, 0)
                box.rows[i] = r
            end
            r:SetPoint("TOPLEFT", 3, -3 - (i - 1) * 22)
            r:SetPoint("RIGHT", -3, 0)
            r.icon:SetTexture(res.icon)
            r.text:SetText(res.text)
            local fn = function()
                box:Hide()
                main.search:SetText("")
                main.search:ClearFocus()
                res.fn()
            end
            r:SetScript("OnClick", fn)
            if i == 1 then box.first = fn end
            r:Show()
        elseif r then
            r:Hide()
        end
    end
    if #results == 0 then box:Hide() return end
    box:SetHeight(math.min(#results, 12) * 22 + 6)
    box:Show()
end

ER:Section({ key = "home", title = "Inicio", order = 1 })
ER:Section({ key = "guild", title = "Hermandad", order = 2 })
ER:Section({ key = "raids", title = "Bandas", order = 3 })
ER:Section({ key = "loot", title = "Botín", order = 4 })
ER:Section({ key = "economy", title = "Economía", order = 5 })
ER:Section({ key = "command", title = "Mando (oficiales)", order = 6 })
ER:Section({ key = "you", title = "Ayuda", order = 9 })

-- Registro común de estilo (lo administra JaidenUI+). "" y 1 son los valores de serie.
do
    local E = _G.WargamesEstilo or {}; _G.WargamesEstilo = E; E.addons = E.addons or {}
    E.addons["EternalReapers"] = {
        claves = function() return { font = true, letra = true, barra = true, escala = true } end,
        leer = function()
            local s = ER.settings; if not s then return end
            return { font = s.font or "", letra = (s.fontScale or 1.08) / 1.08, barra = s.bar or "", escala = s.scale or 1 }
        end,
        poner = function(t)
            local s = ER.settings; if not s then return end
            if t.font then s.font = t.font; K.FONT = t.font ~= "" and t.font or K.FONT_BASE end
            if t.letra then s.fontScale = math.max(0.95, math.min(1.3, 1.08 * t.letra)); K.FONT_SCALE = s.fontScale end
            if t.barra then s.bar = t.barra; K.BAR = t.barra ~= "" and t.barra or K.BAR_BASE end
            if t.escala then s.scale = math.max(0.85, t.escala); if main then main:SetScale(s.scale) end end
            if main and (t.font or t.letra or t.barra) then ER:Rebuild() end
        end,
    }
end
