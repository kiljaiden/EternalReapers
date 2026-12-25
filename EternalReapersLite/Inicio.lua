--[[
    Eternal Reapers Lite - Inicio.lua
    Si el addon completo está activado, la Lite se queda en reposo: no abre nada, solo pasa los datos de una a otra
    para que se pueda cambiar de versión sin perder nada ni repetir números en el registro de la hermandad.
    Creado por Don Arequipa - Líder de la Comunidad Wargames.
]]
local ADDON = ...
local nombre, _, _, activado, _, motivo = GetAddOnInfo("EternalReapers")
local instalado = nombre and motivo ~= "MISSING" and true or false
local Lite = { completo = instalado, reposo = instalado and activado and activado ~= 0 and motivo ~= "DISABLED" and true or false }
EternalReapersLite = Lite

local function antes(x, y)
    if x.t ~= y.t then return x.t < y.t end
    if x.a ~= y.a then return x.a < y.a end
    return x.s < y.s
end

-- Junta en «a» el registro «b». Con la misma temporada se suman las entradas; si b va por delante, manda b.
function Lite.Fundir(a, b)
    a = a or {}
    if type(b) ~= "table" or type(b.ledger) ~= "table" then return a, 0 end
    if not a.ledger or (b.epoch or 1) > (a.epoch or 1) then
        a.epoch, a.seq, a.ledger, a.order, a.heads = b.epoch, b.seq, b.ledger, b.order, b.heads
        a.archive = a.archive or b.archive
        return a, #(b.order or {})
    end
    if (b.epoch or 1) < (a.epoch or 1) then return a, 0 end
    local n = 0
    for id, e in pairs(b.ledger) do
        if not a.ledger[id] then
            a.ledger[id] = e
            a.order[#a.order + 1] = id
            n = n + 1
        end
    end
    if n > 0 then table.sort(a.order, function(x, y) return antes(a.ledger[x], a.ledger[y]) end) end
    for autor, s in pairs(b.heads or {}) do if s > (a.heads[autor] or 0) then a.heads[autor] = s end end
    a.seq = math.max(a.seq or 0, b.seq or 0)
    return a, n
end

function Lite.FundirFichas(a, b)
    a = a or {}
    for tipo, fichas in pairs(b or {}) do
        a[tipo] = a[tipo] or {}
        for quien, r in pairs(fichas) do
            if not a[tipo][quien] or (a[tipo][quien].t or 0) < (r.t or 0) then a[tipo][quien] = r end
        end
    end
    return a
end

-- Progreso de las misiones: se queda el que vaya más adelantado
function Lite.FundirMisiones(a, b)
    a = a or {}
    for id, s in pairs(b or {}) do
        local mio = a[id]
        if not mio or (s.step or 1) > (mio.step or 1) or (s.step == mio.step and (s.n or 0) > (mio.n or 0)) then a[id] = s end
    end
    return a
end

-- De la Lite al completo, antes de que el completo abra su registro
function Lite.Pasar(completo, lite)
    if type(completo) ~= "table" or type(lite) ~= "table" then return end
    completo.guilds, completo.chars = completo.guilds or {}, completo.chars or {}
    for clave, g in pairs(lite.guilds or {}) do
        local c = completo.guilds[clave] or {}
        completo.guilds[clave] = c
        c.store = Lite.Fundir(c.store, g.store)
        c.cache = Lite.FundirFichas(c.cache, g.cache)
    end
    for clave, pj in pairs(lite.chars or {}) do
        completo.chars[clave] = completo.chars[clave] or {}
        completo.chars[clave].ms = Lite.FundirMisiones(completo.chars[clave].ms, pj.ms)
    end
end

if not Lite.reposo then return end

local f = CreateFrame("Frame")
f:RegisterEvent("ADDON_LOADED")
f:RegisterEvent("PLAYER_LOGOUT")
f:SetScript("OnEvent", function(_, evento, quien)
    if evento == "ADDON_LOADED" then
        if quien == ADDON then Lite.Pasar(EternalReapersData, EternalReapersLiteData) end
    elseif type(EternalReapersData) == "table" and EternalReapersData.guilds then
        -- al salir, la Lite se queda con una copia al día
        EternalReapersLiteData = EternalReapersLiteData or {}
        EternalReapersLiteData.guilds = EternalReapersData.guilds
        EternalReapersLiteData.chars = EternalReapersData.chars
    end
end)
