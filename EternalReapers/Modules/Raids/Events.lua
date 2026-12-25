--[[
    Modules/Raids/Events.lua - Convocatorias: el oficial crea la banda y cada uno se apunta.
      ev.create { id, title, raid, size, diff, start, note }   oficial
      ev.edit   { id, ...campos }                              oficial
      ev.cancel { id, reason }                                 oficial
      ev.signup { id, s = yes|late|maybe|no, role, note }      cada uno (autor = quien se apunta)
      ev.mark   { id, name, bench = true|nil }                 oficial: suplente o titular
    ER.Events:Upcoming() ; :Next() ; :Get(id) ; :MySignup(id) ; :Signup(id, s, role, note)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local EV = {}
ER.Events = EV

EV.STATUS = {
    yes = { text = "Voy", color = COL.good, order = 1 },
    late = { text = "Llego tarde", color = COL.warn, order = 2 },
    maybe = { text = "Quizá", color = { 0.7, 0.7, 0.7 }, order = 3 },
    no = { text = "No puedo", color = COL.bad, order = 4 },
}

function EV.RaidName(key)
    for _, r in ipairs(ER.Data.Raids or {}) do if r.key == key then return r.nameES or r.name end end
    return key or "Banda"
end

function EV.RaidOptions()
    local out = {}
    for _, r in ipairs(ER.Data.Raids or {}) do out[#out + 1] = { value = r.key, text = r.nameES or r.name } end
    out[#out + 1] = { value = "OTHER", text = "Otra / actividad de hermandad" }
    return out
end

ER:Reducer("ev", {
    reset = function(v) v.events = {} end,
    apply = function(v, e)
        local p = e.p
        if e.k == "ev.create" then
            if type(p.id) ~= "string" or type(p.start) ~= "number" then return end
            v.events[p.id] = { id = p.id, title = p.title, raid = p.raid, size = p.size, diff = p.diff, start = p.start,
                note = p.note, by = e.a, created = e.t, signups = {}, bench = {} }
        elseif e.k == "ev.edit" then
            local ev = v.events[p.id or ""]
            if not ev then return end
            for _, f in ipairs({ "title", "raid", "size", "diff", "start", "note" }) do
                if p[f] ~= nil then ev[f] = p[f] end
            end
        elseif e.k == "ev.cancel" then
            local ev = v.events[p.id or ""]
            if ev then ev.cancelled, ev.cancelReason = true, p.reason end
        elseif e.k == "ev.signup" then
            local ev = v.events[p.id or ""]
            if not ev or not EV.STATUS[p.s] then return end
            ev.signups[e.a] = { s = p.s, role = p.role, note = p.note, t = e.t }
        elseif e.k == "ev.mark" then
            local ev = v.events[p.id or ""]
            if ev and type(p.name) == "string" then ev.bench[p.name] = p.bench and true or nil end
        end
    end,
})
ER:Rule("ev.create", LV.OFFICER)
ER:Rule("ev.edit", LV.OFFICER)
ER:Rule("ev.cancel", LV.OFFICER)
ER:Rule("ev.mark", LV.OFFICER)
ER:Rule("ev.signup", LV.MEMBER, function(e)
    if e.p.note and #tostring(e.p.note) > 120 then return false, "nota larga" end
    return true
end)

function EV:Get(id) local v = ER:View("ev") return v and v.events[id] end

function EV:Upcoming(includePast)
    local v = ER:View("ev")
    local out, now = {}, time()
    if not v then return out end
    for _, ev in pairs(v.events) do
        if includePast or (ev.start + 4 * 3600 > now and not ev.cancelled) then out[#out + 1] = ev end
    end
    table.sort(out, function(a, b) return a.start < b.start end)
    return out
end

function EV:Next() return self:Upcoming()[1] end

function EV:MySignup(ev) return ev and ev.signups[U.Me()] end

function EV:Signup(id, s, role, note)
    return ER:Append("ev.signup", { id = id, s = s, role = role, note = note })
end

-- Recuento por estado y rol
function EV:Counts(ev)
    local c = { yes = 0, late = 0, maybe = 0, no = 0, TANK = 0, HEAL = 0, DPS = 0 }
    for _, su in pairs(ev.signups) do
        c[su.s] = (c[su.s] or 0) + 1
        if (su.s == "yes" or su.s == "late") and su.role then c[su.role] = (c[su.role] or 0) + 1 end
    end
    return c
end

function EV:Title(ev)
    if ev.title and ev.title ~= "" then return ev.title end
    local t = EV.RaidName(ev.raid)
    if ev.size then t = t .. " " .. ev.size end
    if ev.diff == "H" then t = t .. " heroico" end
    return t
end

local function myRole()
    local sheet = ER:Cached("sheet", U.Me())
    return sheet and sheet.role or "DPS"
end

-- Aviso 30 minutos antes a quien se apuntó
ER:On("ER_GUILD_READY", function()
    ER:Every(60, function()
        local now = time()
        for _, ev in ipairs(EV:Upcoming()) do
            local su = ev.signups[U.Me()]
            local left = ev.start - now
            ER.char.evWarned = ER.char.evWarned or {}
            if su and (su.s == "yes" or su.s == "late") and left > 0 and left <= 1800 and not ER.char.evWarned[ev.id] then
                ER.char.evWarned[ev.id] = true
                ER:Toast("Banda en " .. math.ceil(left / 60) .. " min", EV:Title(ev), "Interface\\Icons\\INV_Misc_Bell_01")
            end
        end
    end)
end)

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "events", section = "raids", order = 1, title = "Convocatorias", icon = "Interface\\Icons\\INV_Misc_Bell_01",
    subtitle = "Las próximas bandas de la hermandad. Apúntate para que los oficiales cuenten contigo.",
    slash = { "convocatorias", "eventos", "calendario" },
    badge = function()
        local n = 0
        for _, ev in ipairs(EV:Upcoming()) do if not ev.signups[U.Me()] then n = n + 1 end end
        return n
    end,
})

function page:build(f)
    self.list = K:Table(f, {
        { key = "when", title = "Cuándo", width = 130, text = function(ev) return U.Until(ev.start) end, sort = function(ev) return ev.start end },
        { key = "title", title = "Banda", weight = 1, text = function(ev) return EV:Title(ev) end },
        { key = "me", title = "Tú", width = 84, text = function(ev)
            local su = ev.signups[U.Me()]
            return su and EV.STATUS[su.s].text or "|cffeb544dSin respuesta|r"
          end, color = function(ev) local su = ev.signups[U.Me()] return su and EV.STATUS[su.s].color or COL.bad end },
        { key = "n", title = "Van", width = 40, align = "RIGHT", text = function(ev) local c = EV:Counts(ev) return c.yes + c.late end },
    }, {
        sortKey = "when", rowH = ER:IsCompact() and 22 or 30,
        empty = "No hay bandas convocadas. Cuando un oficial cree una, aparecerá aquí.",
        onClick = function(ev) self.sel = ev.id ER:RefreshPage() end,
    })
    self.list:SetPoint("TOPLEFT", 0, 0)
    self.list:SetPoint("BOTTOMLEFT", 0, 0)
    self.list:SetWidth(340)

    local d = K:Panel(f, COL.panel, COL.border)
    d:SetPoint("TOPLEFT", self.list, "TOPRIGHT", 12, 0)
    d:SetPoint("BOTTOMRIGHT")
    self.detail = d
    d.empty = K:Empty(d, "Interface\\Icons\\INV_Misc_Bell_01", "Elige una banda", "Pulsa una convocatoria de la lista para apuntarte y ver quién va.")
    d.empty:SetPoint("CENTER", 0, 30)
    d.title = K:Text(d, 18, COL.goldL)
    d.title:SetPoint("TOPLEFT", 14, -12)
    d.when = K:Text(d, 12, COL.cyan)
    d.when:SetPoint("TOPLEFT", d.title, "BOTTOMLEFT", 0, -4)
    d.note = K:Text(d, 12)
    d.note:SetPoint("TOPLEFT", d.when, "BOTTOMLEFT", 0, -8)
    d.note:SetPoint("RIGHT", -14, 0)
    d.note:SetJustifyV("TOP")
    d.ask = K:Text(d, 12, COL.muted)
    d.ask:SetText("¿Vienes?")
    d.buttons = {}
    local x = 0
    for _, key in ipairs({ "yes", "late", "maybe", "no" }) do
        local b = K:Button(d, EV.STATUS[key].text, 100, 28, "ghost")
        b.key = key
        b:OnClick(function() self:Answer(key) end)
        d.buttons[#d.buttons + 1] = b
        b.x = x
        x = x + 106
    end
    d.role = K:Dropdown(d, 150, {
        { value = "TANK", text = "Rol: Tanque" }, { value = "HEAL", text = "Rol: Sanador" }, { value = "DPS", text = "Rol: Daño" },
    }, function() return self.role or myRole() end, function(v)
        self.role = v
        local ev = EV:Get(self.sel)
        local su = ev and ev.signups[U.Me()]
        if su then EV:Signup(ev.id, su.s, v, su.note) end
    end)
    d.counts = K:Text(d, 12)
    d.roster = K:Text(d, 12)
    d.roster:SetPoint("RIGHT", -14, 0)
    d.roster:SetJustifyV("TOP")
    d.roster:SetSpacing(3)
end

function page:Answer(key)
    local ev = EV:Get(self.sel)
    if not ev then return end
    local role = self.role or myRole()
    if key == "late" then
        ER:Prompt("Llego tarde", "¿Cuánto tarde? (opcional)", "", function(note)
            EV:Signup(ev.id, key, role, U.Trim(note) ~= "" and U.Trim(note) or nil)
        end)
        return
    end
    EV:Signup(ev.id, key, role)
end

function page:open(id) if type(id) == "string" then self.sel = id end end

function page:refresh()
    local list = EV:Upcoming()
    self.list:SetRows(list)
    if not self.sel and list[1] then self.sel = list[1].id end
    local ev = self.sel and EV:Get(self.sel)
    for _, r in ipairs(list) do if ev and r.id == ev.id then self.list.selected = r end end
    self.list:Draw()
    local d = self.detail
    local show = ev ~= nil
    K.Show(d.empty, not show)
    for _, w in ipairs({ d.title, d.when, d.note, d.ask, d.role, d.counts, d.roster }) do K.Show(w, show) end
    for _, b in ipairs(d.buttons) do K.Show(b, show and not ev.cancelled) end
    if not show then return end
    d.title:SetText(EV:Title(ev) .. (ev.cancelled and " |cffeb544d(cancelada)|r" or ""))
    d.when:SetText(U.DayName(ev.start):gsub("^%l", string.upper) .. " " .. U.Date(ev.start, true) .. "  ·  " .. U.Until(ev.start) ..
        "  ·  convoca " .. U.Colored(ev.by))
    d.note:SetText(ev.note or "")
    local y = -(d.note:GetStringHeight() + 72)
    d.ask:ClearAllPoints()
    d.ask:SetPoint("TOPLEFT", 14, y)
    local su = ev.signups[U.Me()]
    for _, b in ipairs(d.buttons) do
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", 14 + b.x, y - 18)
        local on = su and su.s == b.key
        b:SetStyle(on and (b.key == "no" and "danger" or "primary") or "ghost")
    end
    d.role:ClearAllPoints()
    d.role:SetPoint("TOPLEFT", 14 + 4 * 106, y - 20)
    d.role:Refresh()
    y = y - 60
    local c = EV:Counts(ev)
    d.counts:ClearAllPoints()
    d.counts:SetPoint("TOPLEFT", 14, y)
    d.counts:SetText(string.format("%sVan %d|r (%d tarde) · quizá %d · no %d      Tanques %d · Sanadores %d · Daño %d",
        ER.HEX.good, c.yes + c.late, c.late, c.maybe, c.no, c.TANK, c.HEAL, c.DPS))
    -- lista por estado
    local groups = { yes = {}, late = {}, maybe = {}, no = {} }
    for name, s in pairs(ev.signups) do
        local roleTxt = s.role and ER.Players.ROLE_TEXT[s.role] or ""
        local t = U.Colored(name) .. " |cff94a0a8" .. roleTxt .. (ev.bench[name] and ", suplente" or "") ..
            (s.note and (", " .. s.note) or "") .. "|r"
        table.insert(groups[s.s], t)
    end
    local lines = {}
    for _, key in ipairs({ "yes", "late", "maybe", "no" }) do
        local g = groups[key]
        table.sort(g)
        if #g > 0 then
            local col = EV.STATUS[key].color
            lines[#lines + 1] = string.format("|cff%02x%02x%02x%s (%d)|r", col[1] * 255, col[2] * 255, col[3] * 255, EV.STATUS[key].text, #g)
            lines[#lines + 1] = table.concat(g, "   ")
            lines[#lines + 1] = ""
        end
    end
    -- quién no ha contestado (miembros de nivel 80 conectados en los últimos 14 días)
    if ER:IsAdvanced() then
        local missing = {}
        for _, m in ipairs(ER.Roster:List()) do
            if m.level == 80 and not ev.signups[m.name] and ER.Players:Main(m.name) == m.name and (m.online or (m.away or 99) < 14) then
                missing[#missing + 1] = U.Colored(m.name)
            end
        end
        table.sort(missing)
        if #missing > 0 then lines[#lines + 1] = "|cff94a0a8Sin responder (" .. #missing .. "):|r " .. table.concat(missing, ", ") end
    end
    d.roster:ClearAllPoints()
    d.roster:SetPoint("TOPLEFT", 14, y - 24)
    d.roster:SetText(#lines > 0 and table.concat(lines, "\n") or "|cff94a0a8Nadie se ha apuntado todavía. ¡Sé el primero!|r")
end
