if EternalReapersLite.reposo then return end --[[
    Eternal Reapers 4 - Core/Init.lua
    Crea el global EternalReapers (ER) y las constantes comunes. Todo lo demás cuelga de aquí.
]]
local ADDON, ns = ...

local ER = {}
EternalReapers = ER
ns.ER = ER
ER.ns = ns
ns.Data = ns.Data or {}
ER.Data = ns.Data

ER.ADDON = ADDON
ER.VERSION = "Lite 1.0.1"
ER.AUTHOR = "Creado por Don Arequipa - Líder de la Comunidad Wargames"
ER.GUILD_NAME = "Eternal Reapers"
ER.PREFIX = "EDR4"
ER.PROTOCOL = 1
ER.MEDIA = "Interface\\AddOns\\EternalReapersLite\\Media\\"
ER.WHITE = "Interface\\Buttons\\WHITE8X8"
ER.LOGO = ER.MEDIA .. "logo_crest"
ER.LOGO_ICON = ER.MEDIA .. "logo_icon"

-- Paleta de la hermandad: pizarra, cian espectral y oro.
ER.COLORS = {
    bg      = { 0.055, 0.078, 0.094, 0.97 },
    panel   = { 0.082, 0.125, 0.153, 0.95 },
    panel2  = { 0.106, 0.157, 0.188, 0.95 },
    row     = { 0.11, 0.16, 0.19, 0.55 },
    hover   = { 0.37, 0.78, 0.85, 0.14 },
    sel     = { 0.37, 0.78, 0.85, 0.24 },
    border  = { 0.20, 0.29, 0.33, 1 },
    cyan    = { 0.37, 0.78, 0.85 },
    gold    = { 0.79, 0.64, 0.15 },
    goldL   = { 0.95, 0.82, 0.42 },
    text    = { 0.91, 0.89, 0.85 },
    muted   = { 0.58, 0.63, 0.66 },
    good    = { 0.36, 0.84, 0.45 },
    bad     = { 0.92, 0.33, 0.30 },
    warn    = { 0.98, 0.70, 0.25 },
}
ER.HEX = {
    cyan = "|cff5ec8d8", gold = "|cffc9a227", goldL = "|cfff2d16b", muted = "|cff94a0a8", good = "|cff5cd673",
    bad = "|cffeb544d", warn = "|cfffab340", text = "|cffe8e4d8",
}

-- Textos: la hermandad juega en español; se escriben directamente. L existe para una traducción futura.
ER.L = setmetatable({}, { __index = function(_, k) return k end })

function ER:Print(...)
    local out = {}
    for i = 1, select("#", ...) do out[#out + 1] = tostring((select(i, ...))) end
    DEFAULT_CHAT_FRAME:AddMessage(ER.HEX.cyan .. "Eternal|r " .. ER.HEX.gold .. "Reapers|r: " .. table.concat(out, " "))
end

function ER:Debug(...)
    if ER.debug then ER:Print("|cff888888[dbg]|r", ...) end
end

-- Protege una llamada: los errores se apuntan sin romper el resto del addon.
ER.errors = {}
function ER:Safe(fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        table.insert(ER.errors, 1, { t = time(), err = tostring(err) })
        if #ER.errors > 30 then table.remove(ER.errors) end
        if ER.debug then ER:Print("|cffff5555error|r", err) end
        geterrorhandler()(err)
    end
    return ok, err
end
