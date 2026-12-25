if EternalReapersLite.reposo then return end --[[
    Modules/Loot/History.lua - historial de botín.
      lt.award     { item, name, method, ec?, raid?, mode?, boss?, note?, sid? }   oficial
      lt.delivered { id }                                                       oficial o quien lo recibe
    ER.History:All() ; :Of(nombre) ; :Count(itemId) ; :Pending() (sin entregar)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local LD = ER.LootData

local H = {}
ER.History = H

H.METHOD = {
    sr = "Reserva", roll = "Tirada libre", ec = "Puja de EC", council = "Consejo", free = "Asignado", dis = "Desencantar",
    bank = "Al banco",
}

ER:Reducer("lt", {
    reset = function(v) v.list, v.byId, v.byItem = {}, {}, {} end,
    apply = function(v, e)
        local p = e.p
        if e.k == "lt.award" then
            local item = tonumber(p.item)
            if not item or type(p.name) ~= "string" then return end
            local r = { id = e.id, t = tonumber(p.at) or e.t, by = e.a, item = item, name = p.name, method = p.method, ec = p.ec,
                raid = p.raid, mode = p.mode, boss = p.boss, note = p.note }
            v.list[#v.list + 1] = r
            v.byId[e.id] = r
            v.byItem[item] = (v.byItem[item] or 0) + 1
        elseif e.k == "lt.delivered" then
            local r = v.byId[p.id or ""]
            if r and (ER.Perm:IsOfficer(e.a) or e.a == r.name) then r.delivered = e.t end
        end
    end,
})
ER:Rule("lt.award", LV.OFFICER)
ER:Rule("lt.delivered", LV.MEMBER)

local function v() return ER:View("lt") or { list = {}, byId = {}, byItem = {} } end

function H:All() return v().list end
function H:Count(itemId) return v().byItem[itemId] or 0 end
function H:Of(name)
    local out = {}
    for _, r in ipairs(v().list) do if r.name == name then out[#out + 1] = r end end
    return out
end
function H:Pending(by)
    local out, now = {}, time()
    for _, r in ipairs(v().list) do
        if not r.delivered and now - r.t < 2 * 3600 and (not by or r.by == by) then out[#out + 1] = r end
    end
    return out
end
