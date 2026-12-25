if EternalReapersLite.reposo then return end --[[
    Modules/Settings.lua - Ajustes personales y Ayuda.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

local page = ER:Page({
    key = "settings", section = "hermandad", order = 8, title = "Ajustes", icon = "Interface\\Icons\\INV_Misc_Gear_01",
    subtitle = "Tus preferencias (solo en tu ordenador).", noNav = true, slash = { "ajustes", "opciones" },
})

function page:build(f)
    local s = ER.settings
    s.minimapShow = s.minimap.show
    local y = 0
    local function check(text, key, tip, after)
        local c = K:Check(f, text, function() return s[key] end, function(v) s[key] = v if after then after(v) end end, tip)
        c:SetPoint("TOPLEFT", 0, y)
        y = y - 28
        return c
    end
    local h = K:Text(f, 14, COL.goldL)
    h:SetPoint("TOPLEFT", 0, y)
    h:SetText("Avisos")
    y = y - 24
    check("Avisos en pantalla (abajo a la derecha)", "toasts", "Bandas que empiezan, botín ganado, misiones completadas...")
    check("Sonidos de aviso", "sounds")
    check("Abrir la Mesa de botín sola cuando caiga algo", "popupLoot")
    check("Botón «Poner botín» al comerciar", "tradeHelper", "Al abrir comercio con quien ganó algo que tienes tú, sale un botón para ponerlo.")
    check("Botón en el minimapa", "minimapShow", nil, function(v) s.minimap.show = v ER:UpdateMinimap() end):Refresh()
    y = y - 10
    local h2 = K:Text(f, 14, COL.goldL)
    h2:SetPoint("TOPLEFT", 0, y)
    h2:SetText("Ventana")
    y = y - 28
    local sl = K:Slider(f, "Tamaño de la ventana (se aplica al soltar)", 0.85, 1.4, 0.05, function() return s.scale end, function(v)
        s.scale = v
        if ER.main then ER.main:SetScale(v) end
    end, 300, true)
    sl:SetPoint("TOPLEFT", 0, y)
    y = y - 54
    local fs = K:Slider(f, "Tamaño de la letra (se aplica al soltar)", 0.95, 1.3, 0.05, function() return s.fontScale or 1.08 end, function(v)
        s.fontScale = v
        K.FONT_SCALE = v
        ER:Rebuild()
        ER:Show("settings")
    end, 300, true)
    fs:SetPoint("TOPLEFT", 0, y)
    y = y - 54
    -- (4.3.0) fuente de toda la ventana (también la de las páginas de oficial)
    local fl = K:Text(f, 11, COL.dim or COL.text)
    fl:SetPoint("TOPLEFT", 0, y)
    fl:SetText("Fuente")
    local fd = K:Dropdown(f, 300, function() return K:FontList() end, function() return s.font or "" end, function(v)
        s.font = v
        K.FONT = (v ~= "") and v or K.FONT_BASE
        ER:Rebuild()
        ER:Show("settings")
    end)
    fd:SetPoint("TOPLEFT", 0, y - 16)
    y = y - 56
    local bl = K:Text(f, 11, COL.dim or COL.text)
    bl:SetPoint("TOPLEFT", 0, y)
    bl:SetText("Barras")
    local bd = K:Dropdown(f, 300, function() return K:BarList() end, function() return s.bar or "" end, function(v)
        s.bar = v
        K.BAR = (v ~= "") and v or K.BAR_BASE
        ER:Rebuild()
        ER:Show("settings")
    end)
    bd:SetPoint("TOPLEFT", 0, y - 16)
    y = y - 56
    local reset = K:Button(f, "Centrar la ventana", 160, 24, "ghost")
    reset:SetPoint("TOPLEFT", 0, y)
    reset:OnClick(function()
        s.window.main = nil
        ER.main:ClearAllPoints()
        ER.main:SetPoint("CENTER")
    end)
    local again = K:Button(f, "Ver la bienvenida otra vez", 200, 24, "ghost")
    again:SetPoint("LEFT", reset, "RIGHT", 8, 0)
    again:OnClick(function() s.welcomed = false ER:Rebuild() ER:Show("home") end)
end

-------------------------------------------------------------------------------
-- Botón del minimapa (propio, sin librerías)
-------------------------------------------------------------------------------
local btn
function ER:UpdateMinimap()
    local s = ER.settings.minimap
    if not s.show then if btn then btn:Hide() end return end
    if not btn then
        btn = CreateFrame("Button", "EternalReapersMinimap", Minimap)
        btn:SetWidth(31)
        btn:SetHeight(31)
        btn:SetFrameStrata("MEDIUM")
        btn:SetFrameLevel(8)
        btn:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
        local icon = btn:CreateTexture(nil, "BACKGROUND")
        icon:SetTexture(ER.LOGO_ICON)
        icon:SetWidth(20)
        icon:SetHeight(20)
        icon:SetPoint("CENTER", 0, 1)
        local border = btn:CreateTexture(nil, "OVERLAY")
        border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")
        border:SetWidth(53)
        border:SetHeight(53)
        border:SetPoint("TOPLEFT")
        btn:RegisterForClicks("LeftButtonUp", "RightButtonUp")
        btn:RegisterForDrag("LeftButton")
        btn:SetScript("OnClick", function(_, b)
            if b == "RightButton" then ER:Open("mesa") else ER:Toggle() end
        end)
        btn:SetScript("OnDragStart", function(self)
            self:SetScript("OnUpdate", function()
                local mx, my = Minimap:GetCenter()
                local x, y = GetCursorPosition()
                local sc = Minimap:GetEffectiveScale()
                s.angle = math.deg(math.atan2(y / sc - my, x / sc - mx))
                ER:UpdateMinimap()
            end)
        end)
        btn:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
        btn:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:AddLine("Eternal Reapers Lite")
            GameTooltip:AddLine("Tus EC: " .. U.Num(ER.EC:Balance(U.Me()).net), 1, 0.82, 0.3)
            local ev = ER.Events:Next()
            if ev then GameTooltip:AddLine("Próxima banda: " .. ER.Events:Title(ev) .. ", " .. U.Until(ev.start), 1, 1, 1) end
            GameTooltip:AddLine("Clic: abrir · Clic derecho: Mesa de botín", 0.6, 0.6, 0.6)
            GameTooltip:Show()
        end)
        btn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    end
    local a = math.rad(s.angle or 200)
    btn:ClearAllPoints()
    btn:SetPoint("CENTER", Minimap, "CENTER", math.cos(a) * 80, math.sin(a) * 80)
    btn:Show()
end

ER:On("ER_LOGIN", function() ER:UpdateMinimap() end)
