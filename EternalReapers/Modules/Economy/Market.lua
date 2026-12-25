--[[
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

function MK:Publish(kind)
    ER:Form(MK.KIND[kind] .. "...", {
        { key = "item", label = "Objeto (mayúsculas + clic en un objeto) o déjalo vacío", type = "item" },
        { key = "text", label = kind == "craft" and "¿Qué necesitas que te fabriquen?" or "Descripción (si no es un objeto)" },
        { key = "qty", label = "Cantidad", type = "number", default = 1 },
        { key = "price", label = kind == "buy" and "Pago (oro o EC)" or "Precio por todo (oro o EC; 0 = a convenir)", type = "number", default = 0 },
        { key = "cur", label = "Moneda", type = "select", default = "gold", options = { { value = "gold", text = "Oro" }, { value = "ec", text = "Eternal Coins" } } },
        { key = "note", label = "Nota (opcional)" },
    }, function(v)
        local id = U.Me() .. "-" .. time()
        if not v.item and (v.text or "") == "" then ER:Alert("Pon un objeto o una descripción.") return true end
        ER:Append("mk.list", { id = id, kind = kind, item = v.item, text = v.text ~= "" and v.text or nil, qty = v.qty or 1,
            price = v.price or 0, cur = v.cur, note = v.note ~= "" and v.note or nil })
    end, "Publicar")
end

function MK:Want(it)
    if it.cur == "ec" and it.price > 0 and it.kind == "sell" then
        ER:Confirm("Comprar " .. MK:Label(it) .. " por " .. U.Num(it.price) .. " EC a " .. it.by ..
            ".\nLos EC se le pagan ahora y te lo entrega en el juego. Si no te lo da, avisa a un oficial.", function()
            local ok, err = ER.EC:Pay(it.by, it.price, "Mercado: " .. (it.item and U.Item(it.item).name or it.text or ""))
            if not ok then ER:Alert("No se pudo pagar: " .. tostring(err)) return end
            ER:Append("mk.want", { id = it.id, qty = it.qty, paid = true })
            ChatFrame_SendTell(it.by)
        end, "Comprar")
        return
    end
    ER:Append("mk.want", { id = it.id, qty = it.qty })
    ChatFrame_SendTell(it.by)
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

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "market", section = "economy", order = 3, title = "Mercado", icon = "Interface\\Icons\\INV_Misc_Coin_02",
    subtitle = "Compra, vende y encarga entre miembros, en oro o en EC. Y encuentra quién te fabrica cada cosa.",
    slash = { "mercado", "taller" },
})

function page:build(f)
    self.mode = self.mode or "sell"
    self.query = self.query or ""
    self.seg = K:Segments(f, {
        { key = "sell", text = "A la venta" }, { key = "buy", text = "Se busca" }, { key = "craft", text = "Encargos" },
        { key = "artisans", text = "Artesanos" }, { key = "mine", text = "Lo mío" },
    }, function() return self.mode end, function(v) self.mode = v ER:RefreshPage() end)
    self.seg:SetPoint("TOPLEFT")
    local search = K:EditBox(f, 200, 24, "Buscar...")
    search:SetPoint("LEFT", self.seg, "RIGHT", 10, 0)
    search.onChange = function(t) self.query = t ER:RefreshPage() end

    self.list = K:Table(f, {
        { key = "what", title = "Qué", weight = 1.4, icon = function(it) return it.item end, text = function(it) return MK:Label(it) end },
        { key = "kind", title = "Tipo", width = 74, text = function(it) return MK.KIND[it.kind] end, hide = function() return self.mode ~= "mine" end },
        { key = "price", title = "Precio", width = 100, align = "RIGHT", text = function(it) return MK:Price(it) end,
          sort = function(it) return it.price end, color = function(it) return it.cur == "ec" and COL.goldL or COL.text end },
        { key = "by", title = "Quién", width = 110, text = function(it) return U.Colored(it.by) end },
        { key = "t", title = "Cuándo", width = 90, text = function(it) return U.Ago(it.t) end, sort = function(it) return it.t end },
        { key = "st", title = "Estado", width = 110, text = function(it)
            if it.closed then return it.reason == "done" and "|cff5cd673Cerrado|r" or "|cff94a0a8Retirado|r" end
            local n = U.Count(it.wants)
            if it.by == U.Me() then return n > 0 and ("|cfffab340" .. U.Plural(n, "interesado") .. "|r") or "Publicado" end
            local w = it.wants[U.Me()]
            return w and (w.paid and "|cff5cd673Pagado|r" or "Pedido") or ""
          end },
    }, {
        sortKey = "t", sortDesc = true,
        empty = "No hay nada publicado aquí. Pulsa «Publicar» para empezar.",
        tip = function(it)
            local t = { MK:Label(it), MK.KIND[it.kind] .. " · " .. MK:Price(it) .. " · " .. it.by }
            if it.note then t[#t + 1] = it.note end
            if it.by == U.Me() and next(it.wants) then t[#t + 1] = "Interesados: " .. table.concat(U.Keys(it.wants), ", ") end
            t[#t + 1] = "|cff94a0a8Clic derecho: opciones|r"
            return t
        end,
        onDouble = function(it) if it.by ~= U.Me() and not it.closed then MK:Want(it) end end,
        menu = function(it)
            local items = { { text = MK:Label(it), title = true } }
            if it.by ~= U.Me() and not it.closed then
                items[#items + 1] = { text = it.kind == "sell" and "Lo quiero" or "Puedo ayudar", fn = function() MK:Want(it) end }
                items[#items + 1] = { text = "Susurrar a " .. it.by, fn = function() ChatFrame_SendTell(it.by) end }
            end
            if (it.by == U.Me() or ER.Perm:IsOfficer()) and not it.closed then
                for name in pairs(it.wants) do
                    items[#items + 1] = { text = "Hecho con " .. name, fn = function() ER:Append("mk.close", { id = it.id, reason = "done", buyer = name }) end }
                end
                items[#items + 1] = { text = "Cerrar (hecho)", fn = function() ER:Append("mk.close", { id = it.id, reason = "done" }) end }
                items[#items + 1] = { text = "Retirar", fn = function() ER:Append("mk.close", { id = it.id, reason = "cancel" }) end }
            end
            return items
        end,
    })
    self.list:SetPoint("TOPLEFT", 0, -32)
    self.list:SetPoint("BOTTOMRIGHT")

    self.artisans = K:Table(f, {
        { key = "name", title = "Artesano", width = 140, text = function(r) return U.Colored(r.name) end },
        { key = "prof", title = "Profesión", weight = 1, text = function(r) return r.prof end },
        { key = "rank", title = "Nivel", width = 60, align = "RIGHT", text = function(r) return r.rank end, sort = function(r) return r.rank end },
        { key = "n", title = "Recetas", width = 70, align = "RIGHT", text = function(r) return r.n > 0 and r.n or "|cff94a0a8-|r" end, sort = function(r) return r.n end },
        { key = "on", title = "", width = 90, text = function(r) return ER.Roster:IsOnline(r.name) and "|cff5cd673conectado|r" or "" end },
    }, {
        sortKey = "rank", sortDesc = true,
        empty = "Todavía no hay artesanos. Las profesiones salen solas de la ficha de cada uno; las recetas, al abrir la ventana de la profesión.",
        onDouble = function(r) ChatFrame_SendTell(r.name) end,
        menu = function(r) return {
            { text = r.name, title = true },
            { text = "Susurrar", fn = function() ChatFrame_SendTell(r.name) end },
            { text = "Hacerle un encargo", fn = function() MK:Publish("craft") end },
        } end,
    })
    self.artisans:SetPoint("TOPLEFT", 0, -32)
    self.artisans:SetPoint("BOTTOMRIGHT")

    self:Action("Publicar...", "primary", function()
        K:Menu(self.pubBtn, {
            { text = "Vendo algo", fn = function() MK:Publish("sell") end },
            { text = "Busco algo", fn = function() MK:Publish("buy") end },
            { text = "Encargar una fabricación", fn = function() MK:Publish("craft") end },
        })
    end)
    self.pubBtn = self.actions[#self.actions]
end

function page:refresh()
    self.seg:Refresh()
    local art = self.mode == "artisans"
    K.Show(self.list, not art)
    K.Show(self.artisans, art)
    if art then
        self.artisans:SetRows(MK:Crafters(nil, self.query))
        return
    end
    local src = self.mode == "mine" and MK:Mine() or MK:Open(self.mode)
    local rows = {}
    for _, it in ipairs(src) do
        if self.query == "" or U.Match(it.item and U.Item(it.item).name or it.text or "", self.query) or U.Match(it.by, self.query) then
            rows[#rows + 1] = it
        end
    end
    self.list:SetRows(rows)
end
