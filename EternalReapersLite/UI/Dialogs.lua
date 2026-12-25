if EternalReapersLite.reposo then return end --[[
    UI/Dialogs.lua - ventanas emergentes propias y avisos.
      ER:Confirm(texto, fnSi, textoSi?, peligro?)
      ER:Prompt(titulo, etiqueta, valor, fnOk(texto), multilinea?)
      ER:Form(titulo, campos, fnOk(valores), textoOk?)
         campo = { key, label, type = "text"|"number"|"select"|"check"|"area"|"item", options, default, help, width }
      ER:Toast(titulo, texto, icono?)
      ER.Kit:Window(nombre, ancho, alto, titulo) -> f (f.content)
]]
local ER = EternalReapers
local K = ER.Kit
local U = ER.U
local COL = ER.COLORS

-- Ventana suelta con borde dorado, título, X y arrastre. Guarda su posición en ER.settings.window[nombre].
function K:Window(name, w, h, title, icon)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetWidth(w)
    f:SetHeight(h)
    f:SetPoint("CENTER")
    f:SetFrameStrata("HIGH")
    f:SetToplevel(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:SetMovable(true)
    K:Backdrop(f, COL.bg, COL.gold)
    f.top = f:CreateTexture(nil, "ARTWORK")
    K:Solid(f.top, COL.panel2, 1)
    f.top:SetPoint("TOPLEFT", 1, -1)
    f.top:SetPoint("TOPRIGHT", -1, -1)
    f.top:SetHeight(28)
    local x = 10
    if icon then
        f.icon = f:CreateTexture(nil, "OVERLAY")
        f.icon:SetTexture(icon)
        f.icon:SetWidth(20)
        f.icon:SetHeight(20)
        f.icon:SetPoint("TOPLEFT", 7, -5)
        x = 32
    end
    f.title = K:Text(f, 13, COL.goldL)
    f.title:SetPoint("TOPLEFT", x, -8)
    f.title:SetText(title or "")
    f.close = CreateFrame("Button", nil, f, "UIPanelCloseButton")
    f.close:SetPoint("TOPRIGHT", 3, 3)
    f.close:SetScript("OnClick", function() f:Hide() end)
    local drag = CreateFrame("Frame", nil, f)
    drag:SetPoint("TOPLEFT")
    drag:SetPoint("TOPRIGHT", -26, 0)
    drag:SetHeight(28)
    drag:EnableMouse(true)
    drag:RegisterForDrag("LeftButton")
    drag:SetScript("OnDragStart", function() f:StartMoving() end)
    drag:SetScript("OnDragStop", function()
        f:StopMovingOrSizing()
        if name and ER.settings then
            local p, _, rp, px, py = f:GetPoint()
            ER.settings.window[name] = { p, rp, px, py }
        end
    end)
    f.content = CreateFrame("Frame", nil, f)
    f.content:SetPoint("TOPLEFT", 10, -36)
    f.content:SetPoint("BOTTOMRIGHT", -10, 10)
    f:SetScript("OnShow", function(self)
        local pos = name and ER.settings and ER.settings.window[name]
        if pos and not self.placed then
            self:ClearAllPoints()
            self:SetPoint(pos[1], UIParent, pos[2], pos[3], pos[4])
        end
        self.placed = true
    end)
    if name then tinsert(UISpecialFrames, name) end
    f:Hide()
    return f
end

-------------------------------------------------------------------------------
-- Diálogo genérico (uno a la vez)
-------------------------------------------------------------------------------
local dlg
local function getDialog()
    if dlg then return dlg end
    dlg = K:Window("EternalReapersDialog", 400, 160, "")
    dlg:SetFrameStrata("DIALOG")
    dlg.text = K:Text(dlg.content, 12, nil, nil, "LEFT")
    dlg.text:SetPoint("TOPLEFT", 0, 0)
    dlg.text:SetPoint("TOPRIGHT", 0, 0)
    dlg.text:SetJustifyV("TOP")
    dlg.ok = K:Button(dlg.content, "Aceptar", 120, 26, "primary")
    dlg.ok:SetPoint("BOTTOMRIGHT", 0, 0)
    dlg.cancel = K:Button(dlg.content, "Cancelar", 100, 26, "ghost")
    dlg.cancel:SetPoint("RIGHT", dlg.ok, "LEFT", -8, 0)
    dlg.cancel:OnClick(function() dlg:Hide() end)
    dlg.fields = {}
    dlg.pool = {}
    return dlg
end

local function clearFields(d)
    for _, f in ipairs(d.fields) do f.frame:Hide() if f.label then f.label:Hide() end end
    d.fields = {}
end

function ER:Confirm(text, onYes, yesText, danger)
    local d = getDialog()
    clearFields(d)
    d.title:SetText("Eternal Reapers")
    d:SetWidth(400)
    d.text:SetText(text)
    d.ok:SetText(yesText or "Sí")
    d.ok:SetStyle(danger and "danger" or "primary")
    d.ok:OnClick(function()
        d:Hide()
        if onYes then onYes() end
    end)
    d.cancel:Show()
    d:SetHeight(math.max(130, d.text:GetStringHeight() + 90))
    d:Show()
end

function ER:Alert(text)
    ER:Confirm(text, nil, "Entendido")
    dlg.cancel:Hide()
end

local function buildField(d, def, y)
    local f = { def = def }
    local w = d.formW or 380
    if def.type ~= "check" then
        f.label = K:Text(d.content, 11, COL.muted)
        f.label:SetPoint("TOPLEFT", 0, y)
        f.label:SetText(def.label or "")
        y = y - 16
    end
    if def.type == "select" then
        f.value = def.default
        f.frame = K:Dropdown(d.content, def.width or w, def.options, function() return f.value end,
            function(v) f.value = v end)
        f.get = function() return f.value end
    elseif def.type == "check" then
        f.value = def.default and true or false
        f.frame = K:Check(d.content, def.label, function() return f.value end, function(v) f.value = v end, def.help)
        f.get = function() return f.value end
    elseif def.type == "area" then
        f.frame = K:TextArea(d.content, def.width or w, def.height or 90)
        f.frame:SetText(def.default or "")
        f.get = function() return f.frame:GetText() end
    else
        f.frame = K:EditBox(d.content, def.width or w, 24, def.placeholder)
        f.frame:SetText(def.default ~= nil and tostring(def.default) or "")
        if def.type == "number" then f.frame:SetNumeric(false) end
        f.get = function()
            local v = U.Trim(f.frame:GetText())
            if def.type == "number" then return tonumber(v) end
            if def.type == "item" then return U.ItemId(v), v end
            return v
        end
        if def.type == "item" then
            -- mayúsculas + clic en un objeto lo pega aquí
            f.frame:SetScript("OnEditFocusGained", function(self) d.itemTarget = self end)
        end
    end
    f.frame:ClearAllPoints()
    f.frame:SetPoint("TOPLEFT", 0, y)
    f.frame:Show()
    y = y - (f.frame:GetHeight() + 8)
    if def.help and def.type ~= "check" then
        f.help = K:Text(d.content, 10, COL.muted)
        f.help:SetPoint("TOPLEFT", 0, y + 4)
        f.help:SetWidth(w)
        f.help:SetText(def.help)
        y = y - (f.help:GetStringHeight() + 4)
        f.label2 = f.help
    end
    return f, y
end

function ER:Form(title, fields, onOk, okText, intro)
    local d = getDialog()
    clearFields(d)
    d.title:SetText(title)
    d:SetWidth(440)
    d.formW = 420
    d.text:SetText(intro or "")
    local y = intro and -(d.text:GetStringHeight() + 10) or 0
    for _, def in ipairs(fields) do
        local f
        f, y = buildField(d, def, y)
        d.fields[#d.fields + 1] = f
        if f.help then d.fields[#d.fields + 1] = { frame = f.help } end
    end
    d.ok:SetText(okText or "Guardar")
    d.ok:SetStyle("primary")
    d.cancel:Show()
    d.ok:OnClick(function()
        local values = {}
        for _, f in ipairs(d.fields) do
            if f.def then values[f.def.key] = f.get() end
        end
        local keep = onOk and onOk(values)
        if keep ~= true then d:Hide() end
    end)
    d:SetHeight(-y + 90)
    d:Show()
    local first = d.fields[1]
    if first and first.frame.SetFocus and first.def and (first.def.type == "text" or first.def.type == "number" or first.def.type == "item" or not first.def.type) then
        first.frame:SetFocus()
    end
end

function ER:Prompt(title, label, value, onOk, multiline)
    ER:Form(title, { { key = "v", label = label, default = value, type = multiline and "area" or "text" } },
        function(v) return onOk(v.v) end, "Aceptar")
end

-- Pegar objetos en el campo con mayúsculas + clic
hooksecurefunc("ChatEdit_InsertLink", function(link)
    if dlg and dlg:IsShown() and dlg.itemTarget and dlg.itemTarget:HasFocus() then
        dlg.itemTarget:SetText(link)
    end
end)

-------------------------------------------------------------------------------
-- Avisos («toasts») abajo a la derecha de la pantalla
-------------------------------------------------------------------------------
local toasts = {}
function ER:Toast(title, text, icon)
    if ER.settings and not ER.settings.toasts then return end
    local f
    for _, t in ipairs(toasts) do if not t:IsShown() then f = t break end end
    if not f then
        f = K:Panel(UIParent, COL.bg, COL.gold)
        f:SetWidth(280)
        f:SetHeight(58)
        f:SetFrameStrata("DIALOG")
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetWidth(36)
        f.icon:SetHeight(36)
        f.icon:SetPoint("LEFT", 10, 0)
        f.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        f.title = K:Text(f, 12, COL.goldL)
        f.title:SetPoint("TOPLEFT", 54, -10)
        f.title:SetPoint("RIGHT", -8, 0)
        f.text = K:Text(f, 11, COL.text)
        f.text:SetPoint("TOPLEFT", f.title, "BOTTOMLEFT", 0, -3)
        f.text:SetPoint("RIGHT", -8, 0)
        f.text:SetHeight(26)
        f.text:SetJustifyV("TOP")
        f:EnableMouse(true)
        f:SetScript("OnMouseUp", function(self)
            self:Hide()
            if self.onClick then self.onClick() end
        end)
        toasts[#toasts + 1] = f
    end
    f.icon:SetTexture(icon or ER.LOGO_ICON)
    f.title:SetText(title or "")
    f.text:SetText(text or "")
    f.onClick = nil
    local n = 0
    for _, t in ipairs(toasts) do if t:IsShown() then n = n + 1 end end
    f:ClearAllPoints()
    f:SetPoint("BOTTOMRIGHT", UIParent, "BOTTOMRIGHT", -20, 190 + n * 64)
    f:SetAlpha(1)
    f:Show()
    if ER.settings and ER.settings.sounds then PlaySound("TellMessage") end
    local shown = GetTime()
    f:SetScript("OnUpdate", function(self)
        local e = GetTime() - shown
        if e > 7 then self:Hide() self:SetScript("OnUpdate", nil)
        elseif e > 6 then self:SetAlpha(7 - e) end
    end)
    return f
end
