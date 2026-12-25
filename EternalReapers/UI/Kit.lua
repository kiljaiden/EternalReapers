--[[
    UI/Kit.lua - piezas de interfaz con la identidad de Eternal Reapers (pizarra, cian y oro).
      Text, Backdrop, Panel, Button, IconButton, Check, Slider, Dropdown, EditBox, TextArea, Segments,
      Card, Scroll, Table, Icon, Bar, Badge, Divider, Tooltip, Menu, Empty
    Todo con API de 3.3.5 (sin SetShown, SetColorTexture, C_Timer...).
]]
local ER = EternalReapers
local U = ER.U
local COL = ER.COLORS
local WHITE = ER.WHITE

local K = {}
ER.Kit = K
K.FONT = "Fonts\\FRIZQT__.TTF"
K.FONT_BASE = K.FONT
-- (4.3.0) fuentes que se pueden elegir en Ajustes: las del juego y las de SharedMedia
function K:FontList()
    local list = { { value = "", text = "Friz Quadrata (la de serie)" }, { value = "Fonts\\ARIALN.TTF", text = "Arial Narrow" },
                   { value = "Fonts\\skurri.ttf", text = "Skurri" }, { value = "Fonts\\MORPHEUS.ttf", text = "Morpheus" } }
    local seen = { [""] = true, ["fonts\\frizqt__.ttf"] = true }
    for _, o in ipairs(list) do seen[o.value:lower()] = true end
    local LSM = LibStub and LibStub("LibSharedMedia-3.0", true)
    if LSM then
        for _, n in ipairs(LSM:List("font") or {}) do
            local p = LSM:Fetch("font", n)
            if p and not seen[p:lower()] then seen[p:lower()] = true; list[#list + 1] = { value = p, text = n } end
        end
    end
    return list
end
K.BAR = ER.MEDIA .. "bar"
K.BAR_BASE = K.BAR
function K:BarList()
    local list, LSM = { { value = "", text = "La de serie" } }, LibStub and LibStub("LibSharedMedia-3.0", true)
    for _, n in ipairs(LSM and LSM:List("statusbar") or {}) do local p = LSM:Fetch("statusbar", n); if p then list[#list + 1] = { value = p, text = n } end end
    return list
end

local function Show(f, on) if on then f:Show() else f:Hide() end end
K.Show = Show

function K:Solid(tex, c, a)
    tex:SetTexture(WHITE)
    tex:SetVertexColor(c[1], c[2], c[3], a or c[4] or 1)
    return tex
end

function K:Text(parent, size, color, flags, justify)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    local scale = K.FONT_SCALE or 1.08
    fs:SetFont(K.FONT, math.floor((size or 12) * scale + 0.5), flags or "")
    fs:SetShadowColor(0, 0, 0, 0.9)
    fs:SetShadowOffset(1, -1)
    local c = color or COL.text
    fs:SetTextColor(c[1], c[2], c[3], c[4] or 1)
    fs:SetJustifyH(justify or "LEFT")
    fs:SetJustifyV("MIDDLE")
    return fs
end

local BD = { bgFile = WHITE, edgeFile = WHITE, edgeSize = 1, insets = { left = 1, right = 1, top = 1, bottom = 1 } }
function K:Backdrop(f, bg, border)
    f:SetBackdrop(BD)
    bg = bg or COL.panel
    border = border or COL.border
    f:SetBackdropColor(bg[1], bg[2], bg[3], bg[4] or 1)
    f:SetBackdropBorderColor(border[1], border[2], border[3], border[4] or 1)
    return f
end

function K:Panel(parent, bg, border)
    local f = CreateFrame("Frame", nil, parent)
    K:Backdrop(f, bg, border)
    return f
end

function K:Divider(parent, color)
    local t = parent:CreateTexture(nil, "ARTWORK")
    K:Solid(t, color or COL.border, 0.9)
    t:SetHeight(1)
    return t
end

-- Tooltip simple. lines puede ser texto, lista o función que devuelve lista.
function K:Tooltip(frame, title, lines)
    frame:HookScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(type(title) == "function" and title() or title, COL.goldL[1], COL.goldL[2], COL.goldL[3])
        local l = type(lines) == "function" and lines() or lines
        if type(l) == "string" then l = { l } end
        for _, line in ipairs(l or {}) do GameTooltip:AddLine(line, 1, 1, 1, true) end
        GameTooltip:Show()
    end)
    frame:HookScript("OnLeave", function() GameTooltip:Hide() end)
end

-------------------------------------------------------------------------------
-- Botones
-------------------------------------------------------------------------------
local STYLES = {
    primary = { bg = { 0.13, 0.38, 0.44, 1 }, hover = { 0.18, 0.50, 0.57, 1 }, border = COL.cyan, text = { 1, 1, 1 } },
    gold    = { bg = { 0.36, 0.28, 0.06, 1 }, hover = { 0.48, 0.38, 0.09, 1 }, border = COL.gold, text = COL.goldL },
    ghost   = { bg = { 0.10, 0.15, 0.18, 1 }, hover = { 0.15, 0.22, 0.26, 1 }, border = COL.border, text = COL.text },
    danger  = { bg = { 0.38, 0.10, 0.09, 1 }, hover = { 0.52, 0.14, 0.12, 1 }, border = COL.bad, text = { 1, 0.9, 0.88 } },
}

local function paint(b)
    local s = STYLES[b.style] or STYLES.ghost
    local c = (b.over and b.enabled) and s.hover or s.bg
    if b.active then c = s.hover end
    b:SetBackdropColor(c[1], c[2], c[3], b.enabled and 1 or 0.45)
    local bc = b.active and COL.goldL or s.border
    b:SetBackdropBorderColor(bc[1], bc[2], bc[3], b.enabled and 0.9 or 0.35)
    local tc = s.text
    if b.enabled then b.label:SetTextColor(tc[1], tc[2], tc[3]) else b.label:SetTextColor(0.5, 0.5, 0.5) end
end

function K:Button(parent, text, w, h, style)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(w or 110)
    b:SetHeight(h or 24)
    K:Backdrop(b)
    b.style = style or "ghost"
    b.enabled = true
    b.label = K:Text(b, 12, nil, nil, "CENTER")
    b.label:SetPoint("LEFT", 6, 0)
    b.label:SetPoint("RIGHT", -6, 0)
    b.label:SetText(text or "")
    b:SetScript("OnEnter", function(self) self.over = true paint(self) end)
    b:SetScript("OnLeave", function(self) self.over = false paint(self) end)
    b:SetScript("OnMouseDown", function(self) if self.enabled then self.label:SetPoint("LEFT", 7, -1) end end)
    b:SetScript("OnMouseUp", function(self) self.label:SetPoint("LEFT", 6, 0) end)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    function b:SetText(t) self.label:SetText(t) end
    function b:GetText() return self.label:GetText() end
    function b:SetStyle(st) self.style = st paint(self) end
    function b:SetActive(on) self.active = on and true or false paint(self) end
    function b:SetEnabled(on)
        self.enabled = on and true or false
        if on then self:Enable() else self:Disable() end
        paint(self)
    end
    function b:OnClick(fn) self:SetScript("OnClick", function(s, btn) if s.enabled then fn(s, btn) end end) end
    function b:FitText(pad)
        self:SetWidth(math.max(50, self.label:GetStringWidth() + (pad or 24)))
        return self
    end
    paint(b)
    return b
end

function K:IconButton(parent, icon, size, tip, tipText)
    local b = CreateFrame("Button", nil, parent)
    b:SetWidth(size or 22)
    b:SetHeight(size or 22)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexture(icon)
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local hl = b:CreateTexture(nil, "HIGHLIGHT")
    hl:SetAllPoints()
    K:Solid(hl, COL.cyan, 0.25)
    if tip then K:Tooltip(b, tip, tipText) end
    return b
end

-------------------------------------------------------------------------------
-- Casilla, deslizador, texto
-------------------------------------------------------------------------------
function K:Check(parent, text, get, set, tip)
    local c = CreateFrame("Button", nil, parent)
    c:SetHeight(22)
    c.box = K:Panel(c, COL.bg, COL.border)
    c.box:SetWidth(16)
    c.box:SetHeight(16)
    c.box:SetPoint("LEFT", 0, 0)
    c.mark = c.box:CreateTexture(nil, "OVERLAY")
    c.mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    c.mark:SetPoint("CENTER", 1, 0)
    c.mark:SetWidth(20)
    c.mark:SetHeight(20)
    c.label = K:Text(c, 12)
    c.label:SetPoint("LEFT", c.box, "RIGHT", 7, 0)
    c.label:SetText(text or "")
    c:SetWidth(math.max(60, c.label:GetStringWidth() + 26))
    function c:Refresh() Show(self.mark, get and get()) end
    function c:SetEnabled(on)
        self.enabled = on
        if on then self:Enable() self.label:SetAlpha(1) else self:Disable() self.label:SetAlpha(0.5) end
    end
    c:SetScript("OnClick", function(self)
        if set then set(not (get and get())) end
        self:Refresh()
        PlaySound("igMainMenuOptionCheckBoxOn")
    end)
    c:SetScript("OnEnter", function(self) self.box:SetBackdropBorderColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 1) end)
    c:SetScript("OnLeave", function(self) self.box:SetBackdropBorderColor(COL.border[1], COL.border[2], COL.border[3], 1) end)
    if tip then K:Tooltip(c, text, tip) end
    c:Refresh()
    return c
end

-- onRelease = true: «set» solo se llama al soltar (para cosas que mueven el propio deslizador, como la escala)
function K:Slider(parent, text, min, max, step, get, set, w, onRelease)
    local f = CreateFrame("Frame", nil, parent)
    f:SetWidth(w or 220)
    f:SetHeight(40)
    f.label = K:Text(f, 12)
    f.label:SetPoint("TOPLEFT", 0, 0)
    f.label:SetText(text)
    f.value = K:Text(f, 12, COL.goldL, nil, "RIGHT")
    f.value:SetPoint("TOPRIGHT", 0, 0)
    local s = CreateFrame("Slider", nil, f)
    s:SetOrientation("HORIZONTAL")
    s:SetHeight(14)
    s:SetPoint("BOTTOMLEFT", 0, 4)
    s:SetPoint("BOTTOMRIGHT", 0, 4)
    K:Backdrop(s, COL.bg, COL.border)
    s:SetThumbTexture(WHITE)
    local th = s:GetThumbTexture()
    th:SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 1)
    th:SetWidth(10)
    th:SetHeight(14)
    s:SetMinMaxValues(min, max)
    s:SetValueStep(step or 1)
    f.slider = s
    local function fmt(v)
        if (step or 1) < 1 then return string.format("%.2f", v) end
        return tostring(math.floor(v + 0.5))
    end
    function f:Refresh()
        self.busy = true
        local v = get and get() or min
        s:SetValue(v)
        self.value:SetText(fmt(v))
        self.busy = false
    end
    s:SetScript("OnValueChanged", function(_, v)
        v = U.Round(v, step or 1)
        f.value:SetText(fmt(v))
        f.pending = v
        if f.busy or not set then return end
        if onRelease then
            if not f.down then ER:Debounce(f, 0.5, function() if f.pending then set(f.pending) end end) end
        else
            set(v)
        end
    end)
    s:SetScript("OnMouseDown", function() f.down = true end)
    s:SetScript("OnMouseUp", function()
        f.down = nil
        if onRelease and set and f.pending then set(f.pending) end
    end)
    s:EnableMouseWheel(true)
    s:SetScript("OnMouseWheel", function(self, d) self:SetValue(self:GetValue() + d * (step or 1)) end)
    f:Refresh()
    return f
end

-------------------------------------------------------------------------------
-- Campos de texto
-------------------------------------------------------------------------------
function K:EditBox(parent, w, h, placeholder)
    local e = CreateFrame("EditBox", nil, parent)
    e:SetWidth(w or 160)
    e:SetHeight(h or 24)
    K:Backdrop(e, COL.bg, COL.border)
    e:SetFont(K.FONT, 12, "")
    e:SetTextColor(COL.text[1], COL.text[2], COL.text[3])
    e:SetTextInsets(7, 7, 0, 0)
    e:SetAutoFocus(false)
    e:SetMaxLetters(255)
    e.ph = K:Text(e, 12, COL.muted)
    e.ph:SetPoint("LEFT", 8, 0)
    e.ph:SetText(placeholder or "")
    local function ph() Show(e.ph, e:GetText() == "" and not e.focus) end
    e:SetScript("OnEditFocusGained", function(self)
        self.focus = true
        self:SetBackdropBorderColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 1)
        ph()
    end)
    e:SetScript("OnEditFocusLost", function(self)
        self.focus = false
        self:SetBackdropBorderColor(COL.border[1], COL.border[2], COL.border[3], 1)
        ph()
    end)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnEnterPressed", function(self)
        if self.onEnter then self.onEnter(self:GetText()) end
        self:ClearFocus()
    end)
    e:SetScript("OnTextChanged", function(self, user)
        ph()
        if user and self.onChange then self.onChange(self:GetText()) end
    end)
    function e:SetPlaceholder(t) self.ph:SetText(t) end
    ph()
    return e
end

function K:TextArea(parent, w, h)
    local f = K:Panel(parent, COL.bg, COL.border)
    f:SetWidth(w or 300)
    f:SetHeight(h or 120)
    local sf = CreateFrame("ScrollFrame", nil, f)
    sf:SetPoint("TOPLEFT", 6, -6)
    sf:SetPoint("BOTTOMRIGHT", -6, 6)
    local e = CreateFrame("EditBox", nil, sf)
    e:SetMultiLine(true)
    e:SetAutoFocus(false)
    e:SetFont(K.FONT, 12, "")
    e:SetTextColor(COL.text[1], COL.text[2], COL.text[3])
    e:SetWidth((w or 300) - 14)
    e:SetMaxLetters(4000)
    sf:SetScrollChild(e)
    e:SetScript("OnEscapePressed", function(self) self:ClearFocus() end)
    e:SetScript("OnCursorChanged", function(_, _, y, _, ch)
        local top = sf:GetVerticalScroll()
        local hh = sf:GetHeight()
        y = -y
        if y < top then sf:SetVerticalScroll(y) elseif y + ch > top + hh then sf:SetVerticalScroll(y + ch - hh) end
    end)
    e:SetScript("OnTextChanged", function(self, user) if user and f.onChange then f.onChange(self:GetText()) end end)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, d)
        local max = math.max(0, e:GetHeight() - self:GetHeight())
        self:SetVerticalScroll(U.Clamp(self:GetVerticalScroll() - d * 30, 0, max))
    end)
    f:EnableMouse(true)
    f:SetScript("OnMouseDown", function() e:SetFocus() end)
    f:SetScript("OnSizeChanged", function(self, ww) e:SetWidth(ww - 14) end)
    f.edit = e
    function f:SetText(t) e:SetText(t or "") end
    function f:GetText() return e:GetText() end
    return f
end

-------------------------------------------------------------------------------
-- Menú desplegable y menú contextual (una sola lista flotante)
-------------------------------------------------------------------------------
local menu
local function buildMenu()
    menu = K:Panel(UIParent, { 0.05, 0.07, 0.085, 0.98 }, COL.gold)
    menu:SetFrameStrata("FULLSCREEN_DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu.rows = {}
    menu:Hide()
    menu.catcher = CreateFrame("Button", nil, UIParent)
    menu.catcher:SetAllPoints(UIParent)
    menu.catcher:SetFrameStrata("FULLSCREEN")
    menu.catcher:RegisterForClicks("AnyUp")
    menu.catcher:SetScript("OnClick", function() K:CloseMenu() end)
    menu.catcher:Hide()
    menu:SetScript("OnHide", function() menu.catcher:Hide() end)
end

function K:CloseMenu() if menu then menu:Hide() end end

-- items = { { text, fn, disabled, checked, title, color, tip } }
function K:Menu(anchor, items, width)
    if not menu then buildMenu() end
    local rowH = 20
    local w = width or 160
    for i, it in ipairs(items) do
        local r = menu.rows[i]
        if not r then
            r = CreateFrame("Button", nil, menu)
            r:SetHeight(rowH)
            r.hl = r:CreateTexture(nil, "HIGHLIGHT")
            r.hl:SetAllPoints()
            K:Solid(r.hl, COL.cyan, 0.18)
            r.check = r:CreateTexture(nil, "OVERLAY")
            r.check:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
            r.check:SetWidth(14)
            r.check:SetHeight(14)
            r.check:SetPoint("LEFT", 4, 0)
            r.text = K:Text(r, 12)
            r.text:SetPoint("LEFT", 20, 0)
            r.text:SetPoint("RIGHT", -6, 0)
            menu.rows[i] = r
        end
        r:SetPoint("TOPLEFT", 4, -4 - (i - 1) * rowH)
        r:SetPoint("RIGHT", -4, 0)
        r.text:SetText(it.text or "")
        local c = it.title and COL.goldL or (it.disabled and COL.muted) or it.color or COL.text
        r.text:SetTextColor(c[1], c[2], c[3])
        Show(r.check, it.checked)
        if it.title or it.disabled then r:Disable() else r:Enable() end
        r:SetScript("OnClick", function()
            K:CloseMenu()
            if it.fn then it.fn() end
        end)
        w = math.max(w, r.text:GetStringWidth() + 34)
        r:Show()
    end
    for i = #items + 1, #menu.rows do menu.rows[i]:Hide() end
    menu:SetWidth(w)
    menu:SetHeight(#items * rowH + 8)
    menu:ClearAllPoints()
    if anchor == "cursor" then
        local x, y = GetCursorPosition()
        local s = UIParent:GetEffectiveScale()
        menu:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x / s, y / s)
    else
        menu:SetPoint("TOPLEFT", anchor, "BOTTOMLEFT", 0, -2)
    end
    menu.catcher:Show()
    menu:Show()
end

-- options = lista { {value, text} } o función que la devuelve
function K:Dropdown(parent, w, options, get, set, label)
    local d = K:Button(parent, "", w or 160, 24, "ghost")
    d.label:ClearAllPoints()
    d.label:SetPoint("LEFT", 8, 0)
    d.label:SetPoint("RIGHT", -20, 0)
    d.label:SetJustifyH("LEFT")
    d.arrow = d:CreateTexture(nil, "OVERLAY")
    d.arrow:SetTexture("Interface\\ChatFrame\\ChatFrameExpandArrow")
    d.arrow:SetTexCoord(0, 1, 1, 0)
    d.arrow:SetWidth(12)
    d.arrow:SetHeight(12)
    d.arrow:SetPoint("RIGHT", -6, 0)
    d.arrow:SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3])
    local function opts() return type(options) == "function" and options() or options end
    function d:Refresh()
        local v = get and get()
        local txt = label and (label .. ": ") or ""
        for _, o in ipairs(opts()) do
            if o.value == v then self:SetText(txt .. (o.text or tostring(o.value))) return end
        end
        self:SetText(txt .. (v ~= nil and tostring(v) or "-"))
    end
    d:OnClick(function(self)
        local items = {}
        local cur = get and get()
        for _, o in ipairs(opts()) do
            items[#items + 1] = { text = o.text or tostring(o.value), checked = o.value == cur, fn = function()
                if set then set(o.value) end
                self:Refresh()
            end }
        end
        K:Menu(self, items, self:GetWidth())
    end)
    d:Refresh()
    return d
end

-- Control segmentado: list = { {key, text} }
function K:Segments(parent, list, get, set, w)
    local f = CreateFrame("Frame", nil, parent)
    f:SetHeight(24)
    f.buttons = {}
    local x = 0
    for _, it in ipairs(list) do
        local b = K:Button(f, it.text, it.width or w, 24, "ghost")
        if not it.width and not w then b:FitText(22) end
        b:SetPoint("LEFT", x, 0)
        x = x + b:GetWidth() - 1
        b.key = it.key
        b:OnClick(function() set(it.key) f:Refresh() end)
        if it.tip then K:Tooltip(b, it.text, it.tip) end
        f.buttons[#f.buttons + 1] = b
    end
    f:SetWidth(x + 1)
    function f:Refresh()
        local cur = get()
        for _, b in ipairs(self.buttons) do
            b:SetActive(b.key == cur)
            b:SetStyle(b.key == cur and "primary" or "ghost")
        end
    end
    f:Refresh()
    return f
end

-------------------------------------------------------------------------------
-- Tarjeta, insignia, barra, icono
-------------------------------------------------------------------------------
function K:Card(parent, title, icon)
    local c = K:Panel(parent, COL.panel, COL.border)
    c.accent = c:CreateTexture(nil, "ARTWORK")
    K:Solid(c.accent, COL.gold, 0.85)
    c.accent:SetPoint("TOPLEFT", 1, -1)
    c.accent:SetPoint("TOPRIGHT", -1, -1)
    c.accent:SetHeight(2)
    local x = 10
    if icon then
        c.icon = c:CreateTexture(nil, "ARTWORK")
        c.icon:SetTexture(icon)
        c.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.icon:SetWidth(18)
        c.icon:SetHeight(18)
        c.icon:SetPoint("TOPLEFT", 9, -9)
        x = 33
    end
    c.title = K:Text(c, 13, COL.goldL)
    c.title:SetPoint("TOPLEFT", x, -10)
    c.title:SetPoint("RIGHT", -10, 0)
    c.title:SetHeight(16)
    c.title:SetText(title or "")
    c.body = CreateFrame("Frame", nil, c)
    c.body:SetPoint("TOPLEFT", 10, title and -32 or -10)
    c.body:SetPoint("BOTTOMRIGHT", -10, 10)
    return c
end

function K:Badge(parent, color)
    local b = CreateFrame("Frame", nil, parent)
    b:SetHeight(16)
    b:SetWidth(16)
    b.bg = b:CreateTexture(nil, "ARTWORK")
    b.bg:SetAllPoints()
    K:Solid(b.bg, color or COL.bad, 1)
    b.text = K:Text(b, 10, { 1, 1, 1 }, nil, "CENTER")
    b.text:SetPoint("CENTER", 0, 0)
    function b:Set(n)
        if not n or n == 0 then self:Hide() return end
        self.text:SetText(n > 99 and "99+" or tostring(n))
        self:SetWidth(math.max(16, self.text:GetStringWidth() + 8))
        self:Show()
    end
    b:Hide()
    return b
end

-- Etiqueta de color (p. ej. «Épica», «Abierta»)
function K:Tag(parent, text, color)
    local t = K:Panel(parent, { color[1] * 0.25, color[2] * 0.25, color[3] * 0.25, 0.9 }, color)
    t:SetHeight(16)
    t.text = K:Text(t, 10, color, nil, "CENTER")
    t.text:SetPoint("CENTER")
    function t:Set(txt, c)
        if c then
            self:SetBackdropColor(c[1] * 0.25, c[2] * 0.25, c[3] * 0.25, 0.9)
            self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
            self.text:SetTextColor(c[1], c[2], c[3])
        end
        self.text:SetText(txt)
        self:SetWidth(self.text:GetStringWidth() + 12)
    end
    t:Set(text, color)
    return t
end

function K:Bar(parent, color)
    local b = CreateFrame("StatusBar", nil, parent)
    b:SetStatusBarTexture(K.BAR)
    local c = color or COL.cyan
    b:SetStatusBarColor(c[1], c[2], c[3], 1)
    b:SetMinMaxValues(0, 1)
    b:SetValue(0)
    b:SetHeight(14)
    K:Backdrop(b, COL.bg, COL.border)
    b.text = K:Text(b, 10, nil, nil, "CENTER")
    b.text:SetPoint("CENTER")
    function b:Set(v, max, txt)
        self:SetMinMaxValues(0, math.max(max or 1, 0.0001))
        self:SetValue(math.min(v or 0, max or 1))
        self.text:SetText(txt or "")
    end
    return b
end

-- Icono con borde; :SetItem(id|link) pone el objeto y su tooltip; :SetIcon(ruta) uno cualquiera.
function K:Icon(parent, size)
    local f = CreateFrame("Button", nil, parent)
    f:SetWidth(size or 30)
    f:SetHeight(size or 30)
    K:Backdrop(f, COL.bg, COL.border)
    f.tex = f:CreateTexture(nil, "ARTWORK")
    f.tex:SetPoint("TOPLEFT", 1, -1)
    f.tex:SetPoint("BOTTOMRIGHT", -1, 1)
    f.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.count = K:Text(f, 10, nil, "OUTLINE", "RIGHT")
    f.count:SetPoint("BOTTOMRIGHT", -2, 2)
    function f:SetIcon(path, border)
        self.item = nil
        self.tex:SetTexture(path)
        local c = border or COL.border
        self:SetBackdropBorderColor(c[1], c[2], c[3], 1)
    end
    function f:SetItem(id)
        local it = U.Item(id)
        self.item = it
        if not it then self.tex:SetTexture(nil) return end
        self.tex:SetTexture(it.icon)
        local r, g, b = GetItemQualityColor(it.quality or 1)
        self:SetBackdropBorderColor(r, g, b, 1)
    end
    f:SetScript("OnEnter", function(self)
        if self.item then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:SetHyperlink("item:" .. self.item.id)
            GameTooltip:Show()
        elseif self.tip then
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.tip, 1, 1, 1, true)
            GameTooltip:Show()
        end
    end)
    f:SetScript("OnLeave", function() GameTooltip:Hide() end)
    f:SetScript("OnClick", function(self)
        if self.item and IsModifiedClick("CHATLINK") then
            local _, link = GetItemInfo(self.item.id)
            if link then ChatEdit_InsertLink(link) end
        elseif self.item and IsModifiedClick("DRESSUP") then
            DressUpItemLink("item:" .. self.item.id)
        end
    end)
    return f
end

-------------------------------------------------------------------------------
-- Desplazamiento
-------------------------------------------------------------------------------
local function scrollBar(parent, onChange)
    local s = CreateFrame("Slider", nil, parent)
    s:SetWidth(6)
    s:SetOrientation("VERTICAL")
    K:Backdrop(s, { 0, 0, 0, 0.3 }, { 0, 0, 0, 0 })
    s:SetThumbTexture(WHITE)
    local th = s:GetThumbTexture()
    th:SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 0.7)
    th:SetWidth(6)
    th:SetHeight(30)
    s:SetMinMaxValues(0, 0)
    s:SetValueStep(1)
    s:SetScript("OnValueChanged", function(_, v) onChange(v) end)
    return s
end

-- Contenedor con desplazamiento: sf.child; sf:SetChildHeight(h)
function K:Scroll(parent)
    local sf = CreateFrame("ScrollFrame", nil, parent)
    local child = CreateFrame("Frame", nil, sf)
    child:SetWidth(10)
    child:SetHeight(10)
    sf:SetScrollChild(child)
    sf.child = child
    sf.bar = scrollBar(sf, function(v) sf:SetVerticalScroll(v) end)
    sf.bar:SetPoint("TOPRIGHT", sf, "TOPRIGHT", 0, 0)
    sf.bar:SetPoint("BOTTOMRIGHT", sf, "BOTTOMRIGHT", 0, 0)
    local function update()
        local max = math.max(0, child:GetHeight() - sf:GetHeight())
        sf.bar:SetMinMaxValues(0, max)
        Show(sf.bar, max > 0)
        if sf:GetVerticalScroll() > max then sf:SetVerticalScroll(max) end
    end
    function sf:SetChildHeight(h) child:SetHeight(math.max(1, h)) update() end
    sf:SetScript("OnSizeChanged", function(self, w)
        child:SetWidth(math.max(1, w - 10))
        update()
    end)
    sf:EnableMouseWheel(true)
    sf:SetScript("OnMouseWheel", function(self, d)
        local _, max = self.bar:GetMinMaxValues()
        self.bar:SetValue(U.Clamp(self:GetVerticalScroll() - d * 40, 0, max))
    end)
    function sf:ToTop() self.bar:SetValue(0) self:SetVerticalScroll(0) end
    return sf
end

-------------------------------------------------------------------------------
-- Tabla virtual
--   cols = { { key, title, width (px) o weight, align, sort = fn(row) -> valor, text = fn(row) -> texto,
--             color = fn(row) -> {r,g,b}, icon = fn(row) -> ruta|itemId, tip = fn(row) -> lineas, simple = true } }
--   opts = { rowH, onClick(row, boton), onDouble(row), menu = fn(row) -> items, empty = "texto", header = true,
--            selectable = true, sortKey, sortDesc }
-------------------------------------------------------------------------------
function K:Table(parent, cols, opts)
    opts = opts or {}
    local t = CreateFrame("Frame", nil, parent)
    t.cols, t.opts, t.rows, t.lines, t.offset = cols, opts, {}, {}, 0
    t.rowH = opts.rowH or ((ER:IsCompact()) and 20 or 26)
    t.sortKey, t.sortDesc = opts.sortKey, opts.sortDesc
    local headH = opts.header == false and 0 or 22

    t.head = CreateFrame("Frame", nil, t)
    t.head:SetPoint("TOPLEFT")
    t.head:SetPoint("TOPRIGHT")
    t.head:SetHeight(math.max(1, headH))
    if headH > 0 then
        local hb = t.head:CreateTexture(nil, "BACKGROUND")
        hb:SetAllPoints()
        K:Solid(hb, COL.panel2, 1)
        local hl = t.head:CreateTexture(nil, "ARTWORK")
        hl:SetPoint("BOTTOMLEFT")
        hl:SetPoint("BOTTOMRIGHT")
        hl:SetHeight(1)
        K:Solid(hl, COL.gold, 0.5)
    else
        t.head:Hide()
    end
    t.body = CreateFrame("Frame", nil, t)
    t.body:SetPoint("TOPLEFT", 0, -headH)
    t.body:SetPoint("BOTTOMRIGHT", -8, 0)
    t.body:EnableMouseWheel(true)
    t.bar = scrollBar(t, function(v)
        t.offset = math.floor(v + 0.5)
        t:Draw()
    end)
    t.bar:SetPoint("TOPRIGHT", 0, -headH)
    t.bar:SetPoint("BOTTOMRIGHT", 0, 0)
    t.body:SetScript("OnMouseWheel", function(_, d)
        local _, max = t.bar:GetMinMaxValues()
        t.bar:SetValue(U.Clamp(t.offset - d * 3, 0, max))
    end)
    t.empty = K:Text(t.body, 12, COL.muted, nil, "CENTER")
    t.empty:SetPoint("TOP", 0, -30)
    t.empty:SetWidth(380)
    t.empty:SetText(opts.empty or "No hay nada que mostrar.")

    local function visibleCols()
        local out = {}
        for _, c in ipairs(t.cols) do
            if not (c.hide and c.hide()) then out[#out + 1] = c end
        end
        return out
    end

    -- Calcula x y ancho de cada columna visible.
    local function layout()
        local vc = visibleCols()
        local total = t.body:GetWidth()
        if total < 10 then total = (t:GetWidth() or 400) - 8 end
        local fixed, weights = 0, 0
        for _, c in ipairs(vc) do
            if c.width then fixed = fixed + c.width else weights = weights + (c.weight or 1) end
        end
        -- las columnas con peso (el nombre) nunca bajan de su mínimo: si no cabe todo, se encogen las fijas
        local minW = 0
        for _, c in ipairs(vc) do if not c.width then minW = minW + (c.minWidth or 120) * (c.weight or 1) end end
        local k = 1
        if fixed > 0 and fixed + minW > total then k = math.max(0.45, (total - minW) / fixed) end
        local rest = math.max(0, total - fixed * k)
        local x = 0
        for _, c in ipairs(vc) do
            c._x = x
            c._w = c.width and math.floor(c.width * k) or (rest * (c.weight or 1) / math.max(weights, 1))
            x = x + c._w
        end
        return vc
    end

    local function makeHead(vc)
        t.headCells = t.headCells or {}
        for i, c in ipairs(vc) do
            local h = t.headCells[i]
            if not h then
                h = CreateFrame("Button", nil, t.head)
                h.text = K:Text(h, 11, COL.muted)
                h.text:SetPoint("LEFT", 6, 0)
                h.text:SetPoint("RIGHT", -6, 0)
                h.arrow = K:Text(h, 10, COL.cyan)
                h:SetHighlightTexture(WHITE)
                h:GetHighlightTexture():SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 0.08)
                t.headCells[i] = h
            end
            h:ClearAllPoints()
            h:SetPoint("TOPLEFT", c._x, 0)
            h:SetWidth(math.max(1, c._w))
            h:SetHeight(headH)
            h.text:SetJustifyH(c.align or "LEFT")
            local arrow = ""
            if t.sortKey == c.key then arrow = t.sortDesc and " v" or " ^" end
            h.text:SetText((c.title or "") .. arrow)
            h:SetScript("OnClick", function()
                if not (c.sort or c.text) then return end
                if t.sortKey == c.key then t.sortDesc = not t.sortDesc else t.sortKey, t.sortDesc = c.key, c.sortDesc or false end
                t:Sort()
                t:Draw()
            end)
            h:Show()
        end
        for i = #vc + 1, #(t.headCells or {}) do t.headCells[i]:Hide() end
    end

    local function makeLine(i)
        local l = CreateFrame("Button", nil, t.body)
        l:SetHeight(t.rowH)
        l:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        l.bg = l:CreateTexture(nil, "BACKGROUND")
        l.bg:SetAllPoints()
        l.hl = l:CreateTexture(nil, "HIGHLIGHT")
        l.hl:SetAllPoints()
        K:Solid(l.hl, COL.hover, COL.hover[4])
        l.cells = {}
        l:SetScript("OnClick", function(self, btn)
            local row = self.row
            if not row then return end
            if btn == "RightButton" and t.opts.menu then
                local items = t.opts.menu(row)
                if items and #items > 0 then K:Menu("cursor", items) end
                return
            end
            if t.opts.selectable ~= false then t.selected = row end
            if t.opts.onClick then t.opts.onClick(row, btn) end
            t:Draw()
        end)
        l:SetScript("OnDoubleClick", function(self) if self.row and t.opts.onDouble then t.opts.onDouble(self.row) end end)
        l:SetScript("OnEnter", function(self)
            if not self.row then return end
            local lines
            if t.opts.tip then lines = t.opts.tip(self.row) end
            if lines and #lines > 0 then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                for j, line in ipairs(lines) do
                    if j == 1 then GameTooltip:AddLine(line, COL.goldL[1], COL.goldL[2], COL.goldL[3])
                    else GameTooltip:AddLine(line, 1, 1, 1, true) end
                end
                GameTooltip:Show()
            end
        end)
        l:SetScript("OnLeave", function() GameTooltip:Hide() end)
        t.lines[i] = l
        return l
    end

    local function cell(l, j)
        local c = l.cells[j]
        if c then return c end
        c = {}
        c.icon = CreateFrame("Button", nil, l)
        c.icon:SetWidth(t.rowH - 6)
        c.icon:SetHeight(t.rowH - 6)
        c.icon.tex = c.icon:CreateTexture(nil, "ARTWORK")
        c.icon.tex:SetAllPoints()
        c.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        c.icon:SetScript("OnEnter", function(self)
            if self.itemId then
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                GameTooltip:SetHyperlink("item:" .. self.itemId)
                GameTooltip:Show()
            end
        end)
        c.icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
        c.icon:SetScript("OnClick", function(self, btn)
            if self.itemId and IsModifiedClick("CHATLINK") then
                local _, link = GetItemInfo(self.itemId)
                if link then ChatEdit_InsertLink(link) end
            else
                l:Click(btn)
            end
        end)
        c.text = K:Text(l, 12)
        c.text:SetHeight(t.rowH)
        l.cells[j] = c
        return c
    end

    function t:SetRows(rows)
        self.rows = rows or {}
        if self.selected then
            local still
            for _, r in ipairs(self.rows) do if r == self.selected or (r.id and r.id == self.selected.id) then still = r end end
            self.selected = still
        end
        self:Sort()
        self:Draw()
    end

    function t:Sort()
        if not self.sortKey then return end
        local col
        for _, c in ipairs(self.cols) do if c.key == self.sortKey then col = c end end
        if not col then return end
        local get = col.sort or col.text
        local desc = self.sortDesc
        table.sort(self.rows, function(a, b)
            local va, vb = get(a), get(b)
            if type(va) ~= type(vb) then va, vb = tostring(va), tostring(vb) end
            if type(va) == "string" then va, vb = U.Fold(va), U.Fold(vb) end
            if va == vb then return tostring(a.id or a.name or "") < tostring(b.id or b.name or "") end
            if desc then return va > vb end
            return va < vb
        end)
    end

    function t:Draw()
        local vc = layout()
        if headH > 0 then makeHead(vc) end
        local h = self.body:GetHeight()
        local visible = math.max(1, math.floor(h / self.rowH))
        local max = math.max(0, #self.rows - visible)
        self.bar:SetMinMaxValues(0, max)
        Show(self.bar, max > 0)
        if self.offset > max then self.offset = max end
        Show(self.empty, #self.rows == 0)
        for i = 1, visible + 1 do
            local l = self.lines[i] or makeLine(i)
            local row = self.rows[i + self.offset]
            if row and i <= visible then
                l.row = row
                l:ClearAllPoints()
                l:SetPoint("TOPLEFT", 0, -(i - 1) * self.rowH)
                l:SetPoint("RIGHT", self.body, "RIGHT", 0, 0)
                local sel = self.selected == row
                if sel then K:Solid(l.bg, COL.sel, COL.sel[4])
                elseif (i + self.offset) % 2 == 0 then K:Solid(l.bg, COL.row, COL.row[4])
                else l.bg:SetTexture(nil) end
                for j, c in ipairs(vc) do
                    local ce = cell(l, j)
                    local x, w = c._x, c._w
                    local ic = c.icon and c.icon(row)
                    if ic then
                        ce.icon:ClearAllPoints()
                        ce.icon:SetPoint("LEFT", l, "LEFT", x + 4, 0)
                        if type(ic) == "number" then
                            local it = U.Item(ic)
                            ce.icon.tex:SetTexture(it and it.icon)
                            ce.icon.itemId = ic
                        else
                            ce.icon.tex:SetTexture(ic)
                            ce.icon.itemId = nil
                        end
                        if c.coords then ce.icon.tex:SetTexCoord(c.coords(row)) else ce.icon.tex:SetTexCoord(0.08, 0.92, 0.08, 0.92) end
                        ce.icon:Show()
                        x = x + self.rowH - 2
                        w = w - (self.rowH - 2)
                    else
                        ce.icon:Hide()
                    end
                    ce.text:ClearAllPoints()
                    ce.text:SetPoint("LEFT", l, "LEFT", x + 6, 0)
                    ce.text:SetWidth(math.max(1, w - 10))
                    ce.text:SetJustifyH(c.align or "LEFT")
                    ce.text:SetText(c.text and c.text(row) or "")
                    local col = c.color and c.color(row) or COL.text
                    ce.text:SetTextColor(col[1], col[2], col[3])
                    ce.text:Show()
                end
                for j = #vc + 1, #l.cells do l.cells[j].text:Hide() l.cells[j].icon:Hide() end
                l:Show()
            else
                l.row = nil
                l:Hide()
            end
        end
    end

    t:SetScript("OnSizeChanged", function(self) self:Draw() end)
    t:SetScript("OnShow", function(self) self:Draw() end)
    return t
end

-------------------------------------------------------------------------------
-- Texto de «vacío» con icono, para páginas sin datos
-------------------------------------------------------------------------------
function K:Empty(parent, icon, title, text)
    local f = CreateFrame("Frame", nil, parent)
    f:SetWidth(380)
    f:SetHeight(120)
    f.icon = f:CreateTexture(nil, "ARTWORK")
    f.icon:SetWidth(40)
    f.icon:SetHeight(40)
    f.icon:SetPoint("TOP", 0, 0)
    f.icon:SetTexture(icon or "Interface\\Icons\\INV_Misc_QuestionMark")
    f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    f.icon:SetAlpha(0.7)
    f.title = K:Text(f, 14, COL.goldL, nil, "CENTER")
    f.title:SetPoint("TOP", f.icon, "BOTTOM", 0, -8)
    f.title:SetText(title or "")
    f.text = K:Text(f, 12, COL.muted, nil, "CENTER")
    f.text:SetPoint("TOP", f.title, "BOTTOM", 0, -6)
    f.text:SetWidth(380)
    f.text:SetText(text or "")
    return f
end
