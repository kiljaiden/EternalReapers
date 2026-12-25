if EternalReapersLite.reposo then return end --[[
    Modules/Loot/SoftRes.lua - Reservas (estilo softres.it).
      sr.open    { id, raid, mode, max, title, note }   oficial: abre una lista
      sr.lock    { id, locked }                         oficial: cierra o reabre las reservas
      sr.close   { id }                                 oficial: la archiva (ya no es la activa)
      sr.delete  { id }                                 oficial
      sr.reserve { id, item }   sr.unreserve { id, item }   cada uno (autor = quien reserva)
      sr.set     { id, name, items }                    oficial: fija las reservas de alguien (importación)
    ER.SR:Active() ; :Lists() ; :Mine(list) ; :Holders(list, itemId) ; :Reserve(...) ; :Unreserve(...)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local LD = ER.LootData

local SR = {}
ER.SR = SR

local function list(v, id) return v.lists[id or ""] end

local function index(l)
    l.byItem = {}
    for name, items in pairs(l.res) do
        for _, id in ipairs(items) do
            l.byItem[id] = l.byItem[id] or {}
            table.insert(l.byItem[id], name)
        end
    end
    for _, names in pairs(l.byItem) do table.sort(names) end
end

ER:Reducer("sr", {
    reset = function(v) v.lists = {} end,
    apply = function(v, e)
        local p, k = e.p, e.k
        if k == "sr.open" then
            if type(p.id) ~= "string" then return end
            v.lists[p.id] = { id = p.id, raid = p.raid, mode = p.mode, max = p.max or 2, title = p.title, note = p.note,
                by = e.a, t = e.t, res = {}, byItem = {} }
            v.active = p.id
        elseif k == "sr.lock" then
            local l = list(v, p.id)
            if l then l.locked = p.locked and true or nil end
        elseif k == "sr.close" then
            local l = list(v, p.id)
            if l then l.closed = true end
            if v.active == p.id then v.active = nil end
        elseif k == "sr.delete" then
            v.lists[p.id or ""] = nil
            if v.active == p.id then v.active = nil end
        elseif k == "sr.reserve" or k == "sr.unreserve" then
            local l = list(v, p.id)
            local item = tonumber(p.item)
            if not l or not item or l.closed then return end
            if l.locked and not ER.Perm:IsOfficer(e.a) then return end
            local mine = l.res[e.a] or {}
            if k == "sr.reserve" then
                if #mine >= (l.max or 2) then return end
                for _, id in ipairs(mine) do if id == item and not l.dupes then return end end
                mine[#mine + 1] = item
            else
                for i = #mine, 1, -1 do if mine[i] == item then table.remove(mine, i) break end end
            end
            l.res[e.a] = #mine > 0 and mine or nil
            index(l)
        elseif k == "sr.set" then
            local l = list(v, p.id)
            if not l or type(p.name) ~= "string" then return end
            local items = {}
            for _, id in ipairs(p.items or {}) do if tonumber(id) then items[#items + 1] = tonumber(id) end end
            l.res[p.name] = #items > 0 and items or nil
            index(l)
        end
    end,
})
for _, k in ipairs({ "sr.open", "sr.lock", "sr.close", "sr.delete", "sr.set" }) do ER:Rule(k, LV.OFFICER) end
ER:Rule("sr.reserve", LV.MEMBER)
ER:Rule("sr.unreserve", LV.MEMBER)

function SR:Lists()
    local v = ER:View("sr")
    local out = {}
    if not v then return out end
    for _, l in pairs(v.lists) do out[#out + 1] = l end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

function SR:Active()
    local v = ER:View("sr")
    return v and v.active and v.lists[v.active]
end

function SR:Get(id) local v = ER:View("sr") return v and v.lists[id] end
function SR:Mine(l, name) return l and l.res[name or U.Me()] or {} end
function SR:Holders(l, itemId) return l and l.byItem[itemId] or {} end

function SR:Title(l)
    if not l then return "-" end
    if l.title and l.title ~= "" then return l.title end
    return (ER.Events.RaidName(l.raid)) .. " " .. LD.ModeText(l.mode)
end

function SR:Reserve(l, itemId)
    if not l then return nil, "no hay lista" end
    if l.locked then return nil, "las reservas están cerradas" end
    if #SR:Mine(l) >= (l.max or 2) then return nil, "ya tienes " .. (l.max or 2) .. " reservas: quita una antes" end
    return ER:Append("sr.reserve", { id = l.id, item = itemId })
end

function SR:Unreserve(l, itemId)
    if not l then return end
    if l.locked then return nil, "las reservas están cerradas" end
    return ER:Append("sr.unreserve", { id = l.id, item = itemId })
end
