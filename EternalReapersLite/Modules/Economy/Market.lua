if EternalReapersLite.reposo then return end --[[
    Modules/Economy/Market.lua - Mercado de la hermandad (compraventa, encargos y artesanos).
      mk.list  { id, kind = sell|buy|craft, item?, text, qty, price, cur = gold|ec, crafter?, note }  cada uno
      mk.want  { id, qty, paid? }       me interesa (si es en EC, el pago va aparte con ec.transfer)
      mk.close { id, reason = done|cancel, buyer? }   quien lo publicó (o un oficial)
    Artesanos: cada uno publica sus recetas al abrir la profesión (ficha "recipes").
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local MK = {}
ER.Market = MK

local PROFS = {
    ["Alquimia"] = true, ["Herrería"] = true, ["Encantamiento"] = true, ["Ingeniería"] = true, ["Inscripción"] = true,
    ["Joyería"] = true, ["Peletería"] = true, ["Sastrería"] = true, ["Cocina"] = true, ["Primeros auxilios"] = true,
    ["Minería"] = true, ["Herboristería"] = true, ["Desuello"] = true, ["Desollar"] = true, ["Pesca"] = true,
    ["Mining"] = true, ["Herbalism"] = true, ["Skinning"] = true, ["First Aid"] = true, ["Fishing"] = true,
    ["Alchemy"] = true, ["Blacksmithing"] = true, ["Enchanting"] = true, ["Engineering"] = true, ["Inscription"] = true,
    ["Jewelcrafting"] = true, ["Leatherworking"] = true, ["Tailoring"] = true, ["Cooking"] = true,
}
function MK.IsProfession(name) return PROFS[name or ""] == true end

MK.KIND = { sell = "Vendo", buy = "Busco", craft = "Encargo" }

ER:Reducer("mk", {
    reset = function(v) v.items = {} end,
    apply = function(v, e)
        local p, k = e.p, e.k
        if k == "mk.list" then
            if type(p.id) ~= "string" or not MK.KIND[p.kind] then return end
            v.items[p.id] = { id = p.id, kind = p.kind, item = tonumber(p.item), text = p.text, qty = tonumber(p.qty) or 1,
                price = tonumber(p.price) or 0, cur = p.cur == "ec" and "ec" or "gold", crafter = p.crafter, note = p.note,
                by = e.a, t = e.t, wants = {} }
        elseif k == "mk.want" then
            local it = v.items[p.id or ""]
            if it and not it.closed and e.a ~= it.by then it.wants[e.a] = { qty = tonumber(p.qty) or 1, paid = p.paid, t = e.t } end
        elseif k == "mk.close" then
            local it = v.items[p.id or ""]
            if it and (e.a == it.by or ER.Perm:IsOfficer(e.a)) then it.closed, it.reason, it.buyer = e.t, p.reason, p.buyer end
        end
    end,
})
ER:Rule("mk.list", LV.MEMBER, function(e)
    if e.p.text and #tostring(e.p.text) > 120 then return false, "texto largo" end
    return true
end)
ER:Rule("mk.want", LV.MEMBER)
ER:Rule("mk.close", LV.MEMBER)
ER:Rule("mk.undo", LV.MEMBER)

function MK:Open(kind)
    local v = ER:View("mk")
    local out, now = {}, time()
    for _, it in pairs(v and v.items or {}) do
        if not it.closed and now - it.t < 30 * 86400 and (not kind or it.kind == kind) then out[#out + 1] = it end
    end
    return out
end

function MK:Mine()
    local v = ER:View("mk")
    local out, me = {}, U.Me()
    for _, it in pairs(v and v.items or {}) do
        if it.by == me or it.wants[me] then out[#out + 1] = it end
    end
    return out
end

function MK:Label(it)
    if it.item then return U.ItemText(it.item) .. (it.qty > 1 and (" x" .. it.qty) or "") end
    return it.text or "?"
end

function MK:Price(it)
    if it.price <= 0 then return "a convenir" end
    if it.cur == "ec" then return U.Num(it.price) .. " EC" end
    return U.Money(it.price * 10000)
end

-- Aviso al vendedor
ER:On("ER_ENTRY", function(e)
    if e.k ~= "mk.want" or not ER.Roster.ready or time() - e.t > 600 then return end
    local v = ER:View("mk")
    local it = v and v.items[e.p.id or ""]
    if it and it.by == U.Me() then
        ER:Toast("Mercado", e.a .. " quiere " .. MK:Label(it) .. (e.p.paid and " (ya te ha pagado)" or ""), "Interface\\Icons\\INV_Misc_Coin_02")
    end
end)

-------------------------------------------------------------------------------
-- Recetas de los artesanos
-------------------------------------------------------------------------------
local function scanTrade()
    local prof, rank = GetTradeSkillLine()
    if not prof or prof == "UNKNOWN" or not MK.IsProfession(prof) then return end
    if IsTradeSkillLinked and IsTradeSkillLinked() then return end
    local mine = ER:Cached("recipes", U.Me()) or {}
    local copy = {}
    for k, v in pairs(mine) do copy[k] = v end
    local items = {}
    for i = 1, GetNumTradeSkills() do
        local _, kind = GetTradeSkillInfo(i)
        if kind ~= "header" then
            local link = GetTradeSkillItemLink(i)
            local id = link and U.ItemId(link)
            if not id and link then id = tonumber(link:match("enchant:(%d+)")) and -tonumber(link:match("enchant:(%d+)")) end
            if id then items[#items + 1] = id end
        end
    end
    copy[prof] = { rank = rank, items = items }
    ER:Publish("recipes", copy)
end
ER:On("TRADE_SKILL_SHOW", function() ER:Debounce("trade", 2, function() ER:Safe(scanTrade) end) end)

-- Quién fabrica: { { name, prof, rank } } para un objeto (o todos los artesanos sin objeto)
function MK:Crafters(itemId, query)
    local out = {}
    for name, r in pairs(ER:CachedAll("recipes")) do
        for prof, data in pairs(r.d or {}) do
            local ok = not itemId and not query
            if itemId then for _, id in ipairs(data.items or {}) do if id == itemId then ok = true break end end end
            if query and query ~= "" then
                if U.Match(prof, query) or U.Match(name, query) then ok = true end
                for _, id in ipairs(data.items or {}) do
                    if id > 0 then
                        local it = U.Item(id, true)
                        if U.Match(it.name, query) then ok = true break end
                    end
                end
            end
            if ok then out[#out + 1] = { id = name .. prof, name = name, prof = prof, rank = data.rank or 0, n = #(data.items or {}) } end
        end
    end
    -- sin buscar un objeto: también los que tienen la profesión en su ficha aunque no hayan abierto la ventana
    if not itemId then
        local have = {}
        for _, r in ipairs(out) do have[r.id] = true end
        for name, r in pairs(ER:CachedAll("sheet")) do
            for _, pf in ipairs(r.d and r.d.prof or {}) do
                local id = name .. pf.name
                if not have[id] and (not query or query == "" or U.Match(pf.name, query) or U.Match(name, query)) then
                    out[#out + 1] = { id = id, name = name, prof = pf.name, rank = pf.rank or 0, n = 0 }
                end
            end
        end
    end
    return out
end
