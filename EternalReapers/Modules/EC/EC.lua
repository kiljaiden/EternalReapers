--[[
    Modules/EC/EC.lua - Eternal Coins: API y página «Eternal Coins» (mi cartera, clasificación y reglas).
      ER.EC:Balance(nombre) -> { net, tot, spent, weeks, last } (del principal) ; ER.EC:Ranking()
      ER.EC:Trail(nombre) ; ER.EC:Pay(destino, cantidad, motivo)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local EC = {}
ER.EC = EC

local function mainOf(name)
    local pl = ER:View("pl")
    return pl and pl.mainOf[name] or name
end
EC.Main = mainOf

EC.reducer = ER.ECLogic.New({ resolve = mainOf, week = U.Week })
ER:Reducer("ec", EC.reducer)

local check = function(e, lvl) return ER.ECLogic.Check(e, lvl, ER:Config().ec) end
for _, k in ipairs({ "ec.award", "ec.charge", "ec.penalty", "ec.adjust", "ec.decay", "ec.lock", "ec.raid" }) do
    ER:Rule(k, LV.OFFICER, check)
end
ER:Rule("ec.transfer", LV.MEMBER, check)
ER:Rule("ec.set", LV.LEADER)

local EMPTY = { net = 0, tot = 0, spent = 0, weeks = {} }

function EC:Balance(name)
    local v = ER:View("ec")
    if not v or not name then return EMPTY end
    return v.bal[mainOf(U.Name(name))] or EMPTY
end

function EC:IsLocked(name)
    local v = ER:View("ec")
    return v and v.locked[mainOf(U.Name(name))] or false
end

function EC:Trail(name)
    local v = ER:View("ec")
    return v and v.trail[mainOf(U.Name(name))] or {}
end

function EC:Ranking()
    local v = ER:View("ec")
    local out = {}
    if not v then return out end
    for name, b in pairs(v.bal) do
        local m = ER.Roster:Get(name)
        if m or b.net ~= 0 then
            out[#out + 1] = { id = name, name = name, net = b.net, tot = b.tot, spent = b.spent, last = b.last,
                week = b.weeks[U.Week()] or 0, member = m, locked = v.locked[name] }
        end
    end
    table.sort(out, function(a, b) if a.net ~= b.net then return a.net > b.net end return a.name < b.name end)
    for i, r in ipairs(out) do r.pos = i end
    return out
end

function EC:Position(name)
    name = mainOf(U.Name(name))
    for _, r in ipairs(self:Ranking()) do if r.name == name then return r.pos, r end end
end

function EC:Pay(to, amount, reason)
    to = U.Name(to)
    amount = tonumber(amount)
    if not to or not amount or amount <= 0 then return nil, "datos" end
    local me = U.Me()
    if self:Balance(me).net < amount then return nil, "no tienes tantos EC" end
    return ER:Append("ec.transfer", { from = me, to = to, amount = math.floor(amount), reason = reason })
end

local KIND_TEXT = {
    ["ec.award"] = "Ganado", ["ec.charge"] = "Gastado", ["ec.penalty"] = "Penalización", ["ec.adjust"] = "Ajuste",
    ["ec.transfer"] = "Pago", ["ec.decay"] = "Decaimiento", ["ec.set"] = "Saldo inicial",
}
EC.KIND_TEXT = KIND_TEXT

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local function chart(parent)
    local f = CreateFrame("Frame", nil, parent)
    f.bars, f.labels = {}, {}
    for i = 1, 10 do
        local b = f:CreateTexture(nil, "ARTWORK")
        f.bars[i] = b
        local l = K:Text(f, 9, COL.muted, nil, "CENTER")
        f.labels[i] = l
    end
    f.zero = K:Divider(f, COL.border)
    function f:Set(weeks)
        local w0 = U.Week()
        local vals, max = {}, 1
        for i = 1, 10 do
            local w = w0 - (10 - i)
            vals[i] = weeks and weeks[w] or 0
            max = math.max(max, math.abs(vals[i]))
        end
        local W, H = self:GetWidth(), self:GetHeight() - 14
        local bw = W / 10
        local mid = H / 2 + 14
        self.zero:ClearAllPoints()
        self.zero:SetPoint("BOTTOMLEFT", 0, mid)
        self.zero:SetPoint("BOTTOMRIGHT", 0, mid)
        for i = 1, 10 do
            local v = vals[i]
            local h = math.max(1, math.abs(v) / max * (H / 2 - 2))
            local b = self.bars[i]
            b:ClearAllPoints()
            b:SetWidth(bw - 6)
            b:SetHeight(h)
            if v >= 0 then
                b:SetPoint("BOTTOMLEFT", (i - 1) * bw + 3, mid)
                K:Solid(b, i == 10 and COL.goldL or COL.cyan, 0.85)
            else
                b:SetPoint("TOPLEFT", self, "BOTTOMLEFT", (i - 1) * bw + 3, mid)
                K:Solid(b, COL.bad, 0.85)
            end
            local l = self.labels[i]
            l:ClearAllPoints()
            l:SetPoint("BOTTOM", self, "BOTTOMLEFT", (i - 0.5) * bw, 0)
            l:SetText(i == 10 and "esta" or ("-" .. (10 - i)))
        end
    end
    return f
end

local page = ER:Page({
    key = "ec", section = "economy", order = 1, title = "Eternal Coins", icon = "Interface\\Icons\\INV_Misc_Coin_17",
    subtitle = "La moneda de la hermandad: se gana en bandas y misiones y se gasta en botín y en el mercado.",
    slash = { "coins", "puntos", "dkp" },
})

function page:build(f)
    self.mode = self.mode or "mine"
    self.seg = K:Segments(f, {
        { key = "mine", text = "Mi cartera" }, { key = "rank", text = "Clasificación" }, { key = "rules", text = "Cómo funcionan" },
    }, function() return self.mode end, function(v) self.mode = v ER:RefreshPage() end)
    self.seg:SetPoint("TOPLEFT", 0, 0)

    self:Action("Pagar a un miembro", "ghost", function()
        ER:Form("Pagar con Eternal Coins", {
            { key = "to", label = "¿A quién?", placeholder = "Nombre del miembro" },
            { key = "amount", label = "¿Cuántos EC?", type = "number" },
            { key = "reason", label = "Motivo (opcional)", placeholder = "p. ej. encantamiento de arma" },
        }, function(v)
            local ok, err = EC:Pay(v.to, v.amount, v.reason ~= "" and v.reason or nil)
            if not ok then ER:Alert("No se pudo pagar: " .. tostring(err)) end
        end, "Pagar", "El pago se apunta en el registro de la hermandad y no se puede deshacer tú solo.")
    end)

    -- Mi cartera
    local mine = CreateFrame("Frame", nil, f)
    mine:SetPoint("TOPLEFT", 0, -34)
    mine:SetPoint("BOTTOMRIGHT")
    self.mine = mine
    local top = K:Card(mine, nil)
    top:SetPoint("TOPLEFT")
    top:SetPoint("TOPRIGHT")
    top:SetHeight(150)
    top.big = K:Text(top, 34, COL.goldL)
    top.big:SetPoint("TOPLEFT", 16, -18)
    top.lbl = K:Text(top, 11, COL.muted)
    top.lbl:SetPoint("TOPLEFT", top.big, "BOTTOMLEFT", 0, -4)
    top.lbl:SetText("Eternal Coins disponibles")
    top.stats = K:Text(top, 12)
    top.stats:SetPoint("TOPLEFT", top.lbl, "BOTTOMLEFT", 0, -12)
    top.stats:SetWidth(300)
    top.stats:SetJustifyV("TOP")
    top.chart = chart(top)
    top.chart:SetPoint("TOPRIGHT", -16, -16)
    top.chart:SetWidth(330)
    top.chart:SetHeight(116)
    top.ct = K:Text(top, 10, COL.muted)
    top.ct:SetPoint("BOTTOMLEFT", top.chart, "TOPLEFT", 0, 2)
    top.ct:SetText("Últimas 10 semanas")
    self.top = top
    self.trail = K:Table(mine, {
        { key = "t", title = "Cuándo", width = 110, text = function(r) return U.Date(r.t, true) end, sort = function(r) return r.t end },
        { key = "k", title = "Tipo", width = 110, text = function(r) return KIND_TEXT[r.k] or r.k end },
        { key = "reason", title = "Motivo", weight = 1, text = function(r) return r.reason or "" end },
        { key = "a", title = "Por", width = 100, advanced = true, text = function(r) return U.Colored(r.a) end },
        { key = "d", title = "EC", width = 70, align = "RIGHT", text = function(r) return U.Signed(r.d) end,
          color = function(r) return r.d >= 0 and COL.good or COL.bad end, sort = function(r) return r.d end },
        { key = "bal", title = "Saldo", width = 70, align = "RIGHT", text = function(r) return U.Num(r.bal) end },
    }, { sortKey = "t", sortDesc = true, empty = "Todavía no tienes movimientos. Se gana EC en las bandas de la hermandad y con las misiones." })
    self.trail:SetPoint("TOPLEFT", top, "BOTTOMLEFT", 0, -10)
    self.trail:SetPoint("BOTTOMRIGHT")

    -- Clasificación
    local rank = CreateFrame("Frame", nil, f)
    rank:SetPoint("TOPLEFT", 0, -34)
    rank:SetPoint("BOTTOMRIGHT")
    self.rankF = rank
    self.rank = K:Table(rank, {
        { key = "pos", title = "#", width = 36, align = "RIGHT", text = function(r) return r.pos end, sort = function(r) return r.pos end },
        { key = "name", title = "Jugador", weight = 1.4, text = function(r)
            return U.Colored(r.name) .. (r.locked and " |cff94a0a8(congelado)|r" or "") end,
          icon = function(r) return r.member and U.CLASS_ICON end, coords = function(r) return U.ClassCoords(r.member and r.member.classFile) end },
        { key = "net", title = "Saldo", width = 80, align = "RIGHT", text = function(r) return U.Num(r.net) end,
          color = function() return COL.goldL end, sortDesc = true },
        { key = "week", title = "Esta semana", width = 90, align = "RIGHT", text = function(r) return U.Signed(r.week) end },
        { key = "tot", title = "Ganado", width = 80, align = "RIGHT", advanced = true, text = function(r) return U.Num(r.tot) end },
        { key = "spent", title = "Gastado", width = 80, align = "RIGHT", advanced = true, text = function(r) return U.Num(r.spent) end },
        { key = "last", title = "Último", width = 100, advanced = true, text = function(r) return U.Ago(r.last) end, sort = function(r) return r.last or 0 end },
    }, { sortKey = "net", sortDesc = true, onClick = function(r) ER:Open("players", r.name) end })
    self.rank:SetAllPoints()

    -- Reglas
    local rules = K:Scroll(f)
    rules:SetPoint("TOPLEFT", 0, -34)
    rules:SetPoint("BOTTOMRIGHT")
    self.rulesF = rules
    self.rulesText = K:Text(rules.child, 13)
    self.rulesText:SetPoint("TOPLEFT", 4, -4)
    self.rulesText:SetWidth(700)
    self.rulesText:SetJustifyV("TOP")
    self.rulesText:SetSpacing(4)
end

function page:open(mode) if mode == "rank" or mode == "rules" then self.mode = mode end end

function page:refresh()
    self.seg:Refresh()
    K.Show(self.mine, self.mode == "mine")
    K.Show(self.rankF, self.mode == "rank")
    K.Show(self.rulesF, self.mode == "rules")
    local me = U.Me()
    if self.mode == "mine" then
        local b = EC:Balance(me)
        local pos = EC:Position(me)
        local top = self.top
        top.big:SetText(U.Num(b.net))
        local wk = b.weeks[U.Week()] or 0
        local lines = {
            "Esta semana: " .. (wk >= 0 and ER.HEX.good or ER.HEX.bad) .. U.Signed(wk) .. "|r",
            "Puesto en la hermandad: " .. ER.HEX.goldL .. (pos and ("#" .. pos) or "-") .. "|r",
            "Ganado en total: " .. U.Num(b.tot) .. "   ·   Gastado: " .. U.Num(b.spent),
        }
        if EC:IsLocked(me) then lines[#lines + 1] = ER.HEX.warn .. "Tu perfil está congelado por un oficial.|r" end
        top.stats:SetText(table.concat(lines, "\n"))
        top.chart:Set(b.weeks)
        local rows = {}
        for _, r in ipairs(EC:Trail(me)) do rows[#rows + 1] = r end
        self.trail:SetRows(rows)
    elseif self.mode == "rank" then
        self.rank:SetRows(EC:Ranking())
    else
        local c = ER:Config().ec
        local g, m = ER.HEX.goldL, ER.HEX.muted
        local txt = {
            g .. "¿Qué son las Eternal Coins (EC)?|r",
            "Son la moneda de la hermandad. Cada vez que vienes a una banda de Eternal Reapers ganas EC, y con ellas pujas por el botín o compras en el mercado de la hermandad.",
            "",
            g .. "Cómo se ganan|r",
            "· Por cada jefe que muere en una banda de la hermandad: " .. g .. c.boss .. " EC|r",
            "· Por cada hora de banda: " .. g .. c.hour .. " EC|r",
            "· Por llegar puntual al inicio: " .. g .. c.onTime .. " EC|r",
            "· Si estás de suplente (en espera) cobras el " .. g .. c.bench .. "%|r",
            "· Con las misiones de la hermandad (mira Economía > Misiones).",
            (c.weeklyCap or 0) > 0 and ("· Tope semanal: como mucho " .. g .. c.weeklyCap .. " EC|r por semana.") or "· Sin tope semanal.",
            "",
            g .. "Cómo se gastan|r",
            "· Pujando por un objeto en la Mesa de botín (puja mínima " .. c.minBid .. " EC, de " .. c.bidStep .. " en " .. c.bidStep .. ").",
            "· En el Mercado de la hermandad, comprando a otros miembros.",
            "· Pagando a otro miembro (botón «Pagar a un miembro»).",
            "",
            g .. "Otras reglas|r",
            (c.decay or 0) > 0 and ("· Cada semana los saldos bajan un " .. c.decay .. "% (decaimiento), para que nadie acumule sin venir.") or "· No hay decaimiento semanal.",
            "· Tus alters comparten las EC de tu personaje principal (enlázalos en tu ficha).",
            "· Todo queda en el registro de la hermandad: cualquiera puede ver de dónde sale cada moneda.",
            "",
            m .. "Los valores los fija el líder en Mando > Hermandad.|r",
        }
        self.rulesText:SetText(table.concat(txt, "\n"))
        self.rulesF:SetChildHeight(self.rulesText:GetStringHeight() + 20)
    end
end

function page:search(q)
    local out = {}
    if U.Match("eternal coins ec saldo", q) then
        out[1] = { text = "Mis EC: " .. U.Num(EC:Balance(U.Me()).net), icon = self.icon, fn = function() ER:Show("ec") end }
    end
    return out
end
