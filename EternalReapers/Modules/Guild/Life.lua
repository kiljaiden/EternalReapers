--[[
    Modules/Guild/Life.lua - Vida de hermandad: edictos, encuestas, cumpleaños y logros.
      lf.decree    { id, title, text, pin }        oficial      lf.decreedel { id }  oficial
      lf.poll      { id, q, options, ends, multi } oficial      lf.pollclose { id }  oficial
      lf.vote      { id, opts = {índices} }        cada uno (gana el último voto)
      lf.feat      { id, text, icon, names? }      oficial (logros de hermandad: primeras muertes...)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local LF = {}
ER.Life = LF

ER:Reducer("lf", {
    reset = function(v) v.decrees, v.polls, v.feats = {}, {}, {} end,
    apply = function(v, e)
        local p, k = e.p, e.k
        if k == "lf.decree" then
            if type(p.id) ~= "string" then return end
            v.decrees[p.id] = { id = p.id, title = p.title, text = p.text, pin = p.pin, by = e.a, t = e.t }
        elseif k == "lf.decreedel" then
            v.decrees[p.id or ""] = nil
        elseif k == "lf.poll" then
            if type(p.id) ~= "string" or type(p.options) ~= "table" then return end
            v.polls[p.id] = { id = p.id, q = p.q, options = p.options, ends = p.ends, multi = p.multi, by = e.a, t = e.t, votes = {} }
        elseif k == "lf.pollclose" then
            local pl = v.polls[p.id or ""]
            if pl then pl.closed = e.t end
        elseif k == "lf.vote" then
            local pl = v.polls[p.id or ""]
            if not pl or pl.closed or (pl.ends and e.t > pl.ends) or type(p.opts) ~= "table" then return end
            local opts = {}
            for _, i in ipairs(p.opts) do
                if type(i) == "number" and pl.options[i] then opts[#opts + 1] = i end
                if not pl.multi and #opts >= 1 then break end
            end
            pl.votes[e.a] = opts
        elseif k == "lf.feat" then
            if type(p.id) ~= "string" or v.feats[p.id] then return end
            v.feats[p.id] = { id = p.id, text = p.text, icon = p.icon, names = p.names, t = e.t, by = e.a }
        end
    end,
})
for _, k in ipairs({ "lf.decree", "lf.decreedel", "lf.poll", "lf.pollclose", "lf.feat" }) do ER:Rule(k, LV.OFFICER) end
ER:Rule("lf.vote", LV.MEMBER)

local function v() return ER:View("lf") or { decrees = {}, polls = {}, feats = {} } end

function LF:Decrees()
    local out = {}
    for _, d in pairs(v().decrees) do out[#out + 1] = d end
    table.sort(out, function(a, b) if (a.pin and 1 or 0) ~= (b.pin and 1 or 0) then return a.pin end return a.t > b.t end)
    return out
end

function LF:Polls(openOnly)
    local out, now = {}, time()
    for _, pl in pairs(v().polls) do
        local open = not pl.closed and (not pl.ends or pl.ends > now)
        if not openOnly or open then pl.open = open out[#out + 1] = pl end
    end
    table.sort(out, function(a, b) if a.open ~= b.open then return a.open end return a.t > b.t end)
    return out
end

function LF:Results(pl)
    local counts, total = {}, 0
    for i = 1, #pl.options do counts[i] = 0 end
    for _, opts in pairs(pl.votes) do
        total = total + 1
        for _, i in ipairs(opts) do counts[i] = (counts[i] or 0) + 1 end
    end
    return counts, total
end

function LF:Feats()
    local out = {}
    for _, f in pairs(v().feats) do out[#out + 1] = f end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

-- Cumpleaños en los próximos 7 días: { name, d, m, days }
function LF:Birthdays(days)
    local pl = ER:View("pl")
    local out = {}
    if not pl then return out end
    local now = time()
    local today = date("*t", now)
    for name, pr in pairs(pl.profiles) do
        if pr.bday and ER.Roster:Get(name) then
            local t = time({ year = today.year, month = pr.bday.m, day = pr.bday.d, hour = 12 })
            if t < now - 86400 then t = time({ year = today.year + 1, month = pr.bday.m, day = pr.bday.d, hour = 12 }) end
            local d = math.floor((t - now) / 86400 + 0.5)
            if d >= 0 and d <= (days or 7) then out[#out + 1] = { name = name, d = pr.bday.d, m = pr.bday.m, days = d } end
        end
    end
    table.sort(out, function(a, b) return a.days < b.days end)
    return out
end

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "life", section = "guild", order = 6, title = "Vida de hermandad", icon = "Interface\\Icons\\INV_Misc_Toy_10",
    subtitle = "Edictos de los oficiales, encuestas, cumpleaños y los logros de la hermandad.",
    slash = { "encuestas", "edictos", "vida" },
    badge = function()
        local n = 0
        for _, pl in ipairs(LF:Polls(true)) do if not pl.votes[U.Me()] then n = n + 1 end end
        return n
    end,
})

local function textCard(parent, title, icon)
    local c = K:Card(parent, title, icon)
    c.scroll = K:Scroll(c.body)
    c.scroll:SetAllPoints()
    c.text = K:Text(c.scroll.child, 12)
    c.text:SetPoint("TOPLEFT")
    c.text:SetJustifyV("TOP")
    c.text:SetSpacing(3)
    c.scroll:HookScript("OnSizeChanged", function(_, w) c.text:SetWidth(math.max(50, w - 14)) end)
    function c:Set(t)
        self.text:SetText(t)
        self.scroll:SetChildHeight(self.text:GetStringHeight() + 10)
    end
    return c
end

function page:build(f)
    self.decrees = textCard(f, "Edictos", "Interface\\Icons\\INV_Scroll_03")
    self.decrees:SetPoint("TOPLEFT")
    self.decrees:SetPoint("BOTTOMLEFT", f, "LEFT", 0, -8)
    self.decrees:SetPoint("RIGHT", f, "CENTER", -6, 0)

    self.polls = K:Card(f, "Encuestas", "Interface\\Icons\\INV_Misc_Note_05")
    self.polls:SetPoint("TOPLEFT", f, "TOP", 6, 0)
    self.polls:SetPoint("BOTTOMRIGHT")
    self.pollScroll = K:Scroll(self.polls.body)
    self.pollScroll:SetAllPoints()
    self.pollWidgets = {}
    self.noPolls = nil      -- la página se rehace al cambiar la letra

    self.bdays = textCard(f, "Cumpleaños de la semana", "Interface\\Icons\\INV_Misc_Gift_01")
    self.bdays:SetPoint("TOPLEFT", f, "LEFT", 0, -4)
    self.bdays:SetPoint("BOTTOMLEFT", 0, 0)
    self.bdays:SetPoint("RIGHT", f, "CENTER", -6, 0)
    self.bdays:SetHeight(110)
    self.feats = textCard(f, "Logros de la hermandad", "Interface\\Icons\\Achievement_Boss_LichKing")
    self.feats:SetPoint("TOPLEFT", self.bdays, "TOPLEFT", 0, 0)
    -- cumpleaños arriba (pequeño) y logros debajo
    self.bdays:ClearAllPoints()
    self.bdays:SetPoint("TOPLEFT", f, "LEFT", 0, -4)
    self.bdays:SetPoint("RIGHT", f, "CENTER", -6, 0)
    self.bdays:SetHeight(100)
    self.feats:ClearAllPoints()
    self.feats:SetPoint("TOPLEFT", self.bdays, "BOTTOMLEFT", 0, -8)
    self.feats:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 0)
end

local function pollWidget(self, i)
    local w = self.pollWidgets[i]
    if w then return w end
    local c = self.pollScroll.child
    w = CreateFrame("Frame", nil, c)
    w.q = K:Text(w, 13, COL.goldL)
    w.q:SetPoint("TOPLEFT")
    w.q:SetPoint("RIGHT")
    w.meta = K:Text(w, 10, COL.muted)
    w.meta:SetPoint("TOPLEFT", w.q, "BOTTOMLEFT", 0, -2)
    w.rows = {}
    self.pollWidgets[i] = w
    return w
end

function page:refresh()
    local g, m = ER.HEX.goldL, ER.HEX.muted
    -- edictos
    local t = {}
    for _, d in ipairs(LF:Decrees()) do
        t[#t + 1] = (d.pin and (ER.HEX.warn .. "[Fijado]|r ") or "") .. g .. (d.title or "") .. "|r"
        t[#t + 1] = d.text or ""
        t[#t + 1] = m .. U.Colored(d.by) .. m .. ", " .. U.Ago(d.t) .. "|r"
        t[#t + 1] = ""
    end
    self.decrees:Set(#t > 0 and table.concat(t, "\n") or (m .. "No hay edictos. Los oficiales publican aquí las normas y anuncios importantes.|r"))

    -- cumpleaños
    t = {}
    for _, b in ipairs(LF:Birthdays(7)) do
        t[#t + 1] = U.Colored(b.name) .. "  " .. (b.days == 0 and (ER.HEX.good .. "¡hoy!|r") or (m .. "en " .. U.Plural(b.days, "día") .. " (" .. b.d .. "/" .. b.m .. ")|r"))
    end
    self.bdays:Set(#t > 0 and table.concat(t, "\n") or (m .. "Nadie cumple años esta semana. Pon tu cumpleaños en Jugadores > Mi perfil.|r"))

    -- logros
    t = {}
    for i, f in ipairs(LF:Feats()) do
        if i > 30 then break end
        t[#t + 1] = (f.icon and ("|T" .. f.icon .. ":16|t ") or "") .. f.text .. "  " .. m .. U.Date(f.t) .. "|r"
    end
    self.feats:Set(#t > 0 and table.concat(t, "\n") or (m .. "Aquí saldrán las primeras muertes de jefes y otros logros de la hermandad.|r"))

    -- encuestas
    local y = 0
    local polls = LF:Polls(ER:IsSimple())
    for i, pl in ipairs(polls) do
        local w = pollWidget(self, i)
        w:ClearAllPoints()
        w:SetPoint("TOPLEFT", 0, -y)
        w:SetPoint("RIGHT", self.pollScroll.child, "RIGHT", 0, 0)
        w.q:SetText(pl.q or "?")
        local counts, total = LF:Results(pl)
        local mine = {}
        for _, idx in ipairs(pl.votes[U.Me()] or {}) do mine[idx] = true end
        w.meta:SetText((pl.open and (pl.ends and ("Cierra " .. U.Until(pl.ends)) or "Abierta") or "Cerrada") .. " · " ..
            U.Plural(total, "voto") .. (pl.multi and " · varias respuestas" or ""))
        local yy = 32
        for j, opt in ipairs(pl.options) do
            local r = w.rows[j]
            if not r then
                r = CreateFrame("Button", nil, w)
                r:SetHeight(22)
                r.bar = K:Bar(r)
                r.bar:SetAllPoints()
                r.bar.text:ClearAllPoints()
                r.bar.text:SetPoint("LEFT", 8, 0)
                r.bar.text:SetJustifyH("LEFT")
                r.pct = K:Text(r, 11, nil, nil, "RIGHT")
                r.pct:SetPoint("RIGHT", -6, 0)
                w.rows[j] = r
            end
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -yy)
            r:SetPoint("RIGHT")
            r.bar:Set(counts[j] or 0, math.max(total, 1), (mine[j] and "|cfff2d16b> |r" or "") .. opt)
            local c = mine[j] and COL.gold or COL.cyan
            r.bar:SetStatusBarColor(c[1], c[2], c[3], 0.6)
            r.pct:SetText((counts[j] or 0) .. " (" .. (total > 0 and math.floor((counts[j] or 0) / total * 100 + 0.5) or 0) .. "%)")
            r:SetScript("OnClick", function()
                if not pl.open then return end
                local sel = {}
                if pl.multi then
                    for idx in pairs(mine) do if idx ~= j then sel[#sel + 1] = idx end end
                    if not mine[j] then sel[#sel + 1] = j end
                else
                    sel = { j }
                end
                ER:Append("lf.vote", { id = pl.id, opts = sel })
            end)
            r:Show()
            yy = yy + 26
        end
        for j = #pl.options + 1, #w.rows do w.rows[j]:Hide() end
        w:SetHeight(yy + 6)
        w:Show()
        y = y + yy + 16
    end
    for i = #polls + 1, #self.pollWidgets do self.pollWidgets[i]:Hide() end
    if not self.noPolls then
        self.noPolls = K:Text(self.pollScroll.child, 12, COL.muted)
        self.noPolls:SetPoint("TOPLEFT")
        self.noPolls:SetWidth(300)
        self.noPolls:SetText("No hay encuestas abiertas. Pulsa una opción para votar cuando haya alguna.")
    end
    K.Show(self.noPolls, #polls == 0)
    self.pollScroll:SetChildHeight(y + 10)
end
