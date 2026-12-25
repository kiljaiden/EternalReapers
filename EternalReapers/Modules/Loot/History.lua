--[[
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

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "history", section = "loot", order = 3, title = "Historial", icon = "Interface\\Icons\\INV_Misc_Book_09",
    subtitle = "Todo el botín repartido en las bandas de la hermandad: quién, cuándo y cómo.",
    slash = { "historial", "botin" },
})

function page:build(f)
    self.who = self.who or "all"
    self.query = self.query or ""
    local dd = K:Dropdown(f, 170, {
        { value = "all", text = "Toda la hermandad" }, { value = "me", text = "Solo lo mío" }, { value = "week", text = "Esta semana" },
    }, function() return self.who end, function(x) self.who = x ER:RefreshPage() end)
    dd:SetPoint("TOPLEFT", 0, 0)
    local search = K:EditBox(f, 200, 24, "Buscar objeto o jugador...")
    search:SetPoint("LEFT", dd, "RIGHT", 8, 0)
    search.onChange = function(t) self.query = t ER:RefreshPage() end
    self.sum = K:Text(f, 11, COL.muted)
    self.sum:SetPoint("LEFT", search, "RIGHT", 10, 0)
    self.list = K:Table(f, {
        { key = "t", title = "Cuándo", width = 96, text = function(r) return U.Date(r.t, true) end, sort = function(r) return r.t end },
        { key = "item", title = "Objeto", weight = 1.4, icon = function(r) return r.item end, text = function(r) return U.ItemText(r.item) end,
          sort = function(r) return U.Item(r.item).name end },
        { key = "name", title = "Para", width = 110, text = function(r) return U.Colored(r.name) end, sort = function(r) return r.name end },
        { key = "method", title = "Cómo", width = 96, text = function(r) return H.METHOD[r.method] or r.method or "" end },
        { key = "ec", title = "EC", width = 50, align = "RIGHT", text = function(r) return r.ec and U.Num(r.ec) or "" end, sort = function(r) return r.ec or 0 end },
        { key = "boss", title = "Jefe", width = 120, advanced = true, text = function(r)
            local b = r.raid and r.boss and LD:Boss(r.raid, r.boss)
            return b and (b.nameES or b.name) or (r.boss or "")
          end },
        { key = "by", title = "Repartió", width = 90, advanced = true, text = function(r) return U.Colored(r.by) end },
        { key = "del", title = "Entregado", width = 74, advanced = true, text = function(r) return r.delivered and "sí" or "|cfffab340pendiente|r" end },
    }, {
        sortKey = "t", sortDesc = true,
        empty = "Todavía no se ha repartido nada con el addon.",
        tip = function(r)
            local t = { U.Item(r.item).name, "Para " .. r.name .. " · " .. (H.METHOD[r.method] or "") }
            if r.note then t[#t + 1] = r.note end
            t[#t + 1] = "Repartido por " .. r.by .. ", " .. U.Ago(r.t)
            return t
        end,
        menu = function(r) return ER.Officer and ER.Officer.HistoryMenu and ER.Officer.HistoryMenu(r) or nil end,
    })
    self.list:SetPoint("TOPLEFT", 0, -32)
    self.list:SetPoint("BOTTOMRIGHT")
end

function page:refresh()
    local me, w = U.Me(), U.Week()
    local rows, ec = {}, 0
    for _, r in ipairs(H:All()) do
        local ok = (self.who == "all") or (self.who == "me" and ER.Players:Main(r.name) == ER.Players:Main(me))
            or (self.who == "week" and U.Week(r.t) == w)
        if ok and self.query ~= "" then ok = U.Match(r.name, self.query) or U.Match(U.Item(r.item).name, self.query) end
        if ok then rows[#rows + 1] = r ec = ec + (r.ec or 0) end
    end
    self.list:SetRows(rows)
    self.sum:SetText(U.Plural(#rows, "objeto") .. (ec > 0 and (" · " .. U.Num(ec) .. " EC pagados") or ""))
end
