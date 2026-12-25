--[[
    Eternal Reapers Oficial - Init.lua
    Herramientas de oficial. Se carga sola desde el addon principal si eres oficial o del consejo.
    Todo lo que escribe pasa por el registro y se comprueba en cada miembro: si no tienes rango, no vale.
]]
local _, ns = ...
local ER = EternalReapers
local U = ER.U

local O = { ns = ns }
ER.Officer = O
ns.O = O

function O:Can() return ER.Perm:IsOfficer() end
function O:IsLeader() return ER.Perm:IsLeader() end

-- Nuevo identificador corto y único
function O:Id(prefix) return (prefix or "x") .. "-" .. U.Me() .. "-" .. time() .. "-" .. math.random(100, 999) end

-- Anuncia en el canal de hermandad si la hermandad lo quiere
function O:Announce(msg)
    if ER:Config().ec.announce and IsInGuild() then SendChatMessage("[ER] " .. msg, "GUILD") end
end

-- Lista de nombres de un texto («Ana, Beto Carlos»)
function O:Names(text)
    local out = {}
    for w in (text or ""):gmatch("[^,%s;]+") do
        local n = U.Name(w)
        if n then out[#out + 1] = n end
    end
    return out
end

function O:Award(names, amount, reason, extra)
    if #names == 0 then return nil, "sin nombres" end
    local p = { names = names, amount = math.floor(amount), reason = reason }
    for k, v in pairs(extra or {}) do p[k] = v end
    local cap = ER:Config().ec.weeklyCap
    if cap and cap > 0 then p.cap = cap end
    local e, err = ER:Append("ec.award", p)
    if e and not (extra and extra.quiet) then
        O:Announce(string.format("%s EC para %s: %s", amount, #names <= 5 and table.concat(names, ", ") or (#names .. " jugadores"), reason or ""))
    end
    return e, err
end

ER:Slash("oficial", function() ER:Open("command") end, "abre el Mando de los oficiales")
