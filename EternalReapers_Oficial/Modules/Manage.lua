--[[
    Modules/Manage.lua - gestión de oficial dentro de las páginas de los miembros (ER:Extend) y la página de
    Misiones (oficial): convocatorias, reservas, edictos y encuestas, legendarios, banco y misiones.
]]
local ER = EternalReapers
local O = ER.Officer
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

-------------------------------------------------------------------------------
-- Convocatorias
-------------------------------------------------------------------------------
local DIFFS = { { value = "10N", text = "10 normal" }, { value = "25N", text = "25 normal" }, { value = "10H", text = "10 heroico" }, { value = "25H", text = "25 heroico" } }

-- «21:30» y «mañana», «sábado» o «15/12» -> marca de tiempo
local function parseWhen(day, hour)
    local h, m = (hour or ""):match("^(%d%d?)[:%.h]?(%d?%d?)$")
    h, m = tonumber(h), tonumber(m) or 0
    if not h or h > 23 or m > 59 then return nil end
    local now = date("*t")
    local t = { year = now.year, month = now.month, day = now.day, hour = h, min = m, sec = 0 }
    day = U.Fold(U.Trim(day or ""))
    local d, mo = day:match("^(%d%d?)/(%d%d?)$")
    if d then
        t.day, t.month = tonumber(d), tonumber(mo)
        local ts = time(t)
        if ts < time() - 86400 then t.year = t.year + 1 ts = time(t) end
        return ts
    end
    local add = 0
    if day == "manana" then add = 1
    elseif day ~= "" and day ~= "hoy" then
        local found
        for i, name in ipairs(U.DAYS) do
            if U.Fold(name):sub(1, 3) == day:sub(1, 3) then found = i end
        end
        if not found then return nil end
        -- U.DAYS empieza en domingo, como date("*t").wday
        add = (found - now.wday) % 7
    end
    return time(t) + add * 86400
end
O.ParseWhen = parseWhen

function O:EventForm(ev)
    local raids = ER.Events.RaidOptions()
    ER:Form(ev and "Editar convocatoria" or "Nueva convocatoria", {
        { key = "raid", label = "Banda", type = "select", options = raids, default = ev and ev.raid or "ICC" },
        { key = "diff", label = "Dificultad", type = "select", options = DIFFS, default = ev and ev.diff or "25N" },
        { key = "day", label = "Día (hoy, mañana, sábado o 15/12)", default = ev and U.Date(ev.start) or "hoy" },
        { key = "hour", label = "Hora (21:30)", default = ev and date("%H:%M", ev.start) or "21:30" },
        { key = "title", label = "Título (opcional)", default = ev and ev.title },
        { key = "note", label = "Nota para los apuntados", type = "area", default = ev and ev.note, height = 60 },
    }, function(v)
        local start = (ev and v.day == U.Date(ev.start)) and (function()
            local h, m = v.hour:match("^(%d%d?)[:%.h]?(%d?%d?)$")
            if not h then return nil end
            local t = date("*t", ev.start)
            t.hour, t.min = tonumber(h), tonumber(m) or 0
            return time(t)
        end)() or parseWhen(v.day, v.hour)
        if not start then ER:Alert("No entiendo el día o la hora.") return true end
        local size = tonumber(v.diff:match("^(%d+)"))
        local p = { raid = v.raid, diff = v.diff, size = size, start = start, title = v.title ~= "" and v.title or nil, note = v.note ~= "" and v.note or nil }
        if ev then
            p.id = ev.id
            ER:Append("ev.edit", p)
        else
            p.id = O:Id("ev")
            if ER:Append("ev.create", p) then
                O:Announce("Nueva convocatoria: " .. (ER.Events.RaidName(v.raid) or v.raid) .. " " .. v.diff .. ", " .. U.Date(start) .. " a las " .. date("%H:%M", start) .. ". ¡Apuntaos con /er!")
                ER:Open("events", p.id)
            end
        end
    end, ev and "Guardar" or "Convocar")
end

local function inviteAll(ev)
    local n = 0
    for name, s in pairs(ev.signups) do
        if (s.s == "yes" or s.s == "late") and not ev.bench[name] and name ~= U.Me() and ER.Roster:IsOnline(name) then
            InviteUnit(name)
            n = n + 1
        end
    end
    ER:Print("invitaciones enviadas: " .. n .. ". Recuerda pasar el grupo a banda si hace falta.")
end

ER:Extend("events", function(page)
    page:Action("Nueva convocatoria", "primary", function() O:EventForm() end)
    page:Action("Gestionar...", "ghost", function(b)
        local ev = page.sel and ER.Events:Get(page.sel)
        if not ev then ER:Alert("Elige una convocatoria.") return end
        K:Menu(b, {
            { text = ER.Events:Title(ev), title = true },
            { text = "Editar", fn = function() O:EventForm(ev) end },
            { text = "Invitar a los apuntados", fn = function() inviteAll(ev) end },
            { text = "Recordar en hermandad", fn = function()
                local c = ER.Events:Counts(ev)
                O:Announce(ER.Events:Title(ev) .. " " .. U.Until(ev.start) .. ". Van " .. (c.yes + c.late) .. ". ¡Faltáis por contestar!")
            end },
            { text = "Suplentes...", fn = function()
                local cur = {}
                for n in pairs(ev.bench) do cur[#cur + 1] = n end
                ER:Prompt("Suplentes", "Nombres (separados por comas)", table.concat(cur, ", "), function(t)
                    local new = {}
                    for _, n in ipairs(O:Names(t)) do new[n] = true end
                    for n in pairs(ev.bench) do if not new[n] then ER:Append("ev.mark", { id = ev.id, name = n, bench = false }) end end
                    for n in pairs(new) do if not ev.bench[n] then ER:Append("ev.mark", { id = ev.id, name = n, bench = true }) end end
                end)
            end },
            { text = "Cancelar la convocatoria", color = COL.bad, fn = function()
                ER:Prompt("Cancelar", "Motivo (lo verán los apuntados)", "", function(t)
                    ER:Append("ev.cancel", { id = ev.id, reason = t })
                    O:Announce("Se cancela " .. ER.Events:Title(ev) .. (t ~= "" and (": " .. t) or "."))
                end)
            end },
        })
    end)
end)

-------------------------------------------------------------------------------
-- Reservas
-------------------------------------------------------------------------------
function O:SRForm()
    ER:Form("Abrir reservas", {
        { key = "raid", label = "Banda", type = "select", options = ER.Events.RaidOptions(), default = (ER.LootData:CurrentRaid()) or "ICC" },
        { key = "mode", label = "Dificultad", type = "select", options = DIFFS, default = "25N" },
        { key = "max", label = "Reservas por jugador", type = "number", default = ER:Config().sr.perPlayer or 2 },
        { key = "title", label = "Título (opcional)" },
        { key = "note", label = "Nota", type = "area", height = 50 },
    }, function(v)
        local cur = ER.SR:Active()
        local function open()
            local p = { id = O:Id("sr"), raid = v.raid, mode = v.mode, max = math.max(1, math.floor(v.max or 2)),
                title = v.title ~= "" and v.title or nil, note = v.note ~= "" and v.note or nil }
            if ER:Append("sr.open", p) then
                O:Announce("Reservas abiertas para " .. (ER.Events.RaidName(v.raid) or v.raid) .. " " .. v.mode .. " (" .. p.max .. " por jugador). Usa /er reservas.")
            end
        end
        if cur then
            ER:Confirm("Ya hay unas reservas abiertas (" .. ER.SR:Title(cur) .. "). ¿Cerrarlas y abrir otras?", function()
                ER:Append("sr.close", { id = cur.id })
                open()
            end, "Abrir otras")
        else
            open()
        end
    end, "Abrir")
end

ER:Extend("sr", function(page)
    page:Action("Abrir reservas", "primary", function() O:SRForm() end)
    page:Action("Gestionar...", "ghost", function(b)
        local l = ER.SR:Active()
        if not l then ER:Alert("No hay reservas abiertas.") return end
        K:Menu(b, {
            { text = ER.SR:Title(l), title = true },
            { text = l.locked and "Desbloquear (permitir cambios)" or "Bloquear (no más cambios)", fn = function()
                ER:Append("sr.lock", { id = l.id, locked = not l.locked })
                O:Announce(l.locked and "Reservas abiertas otra vez." or "Reservas cerradas: ya no se pueden cambiar.")
            end },
            { text = "Poner reservas a alguien...", fn = function()
                ER:Form("Reservas de un jugador", {
                    { key = "name", label = "Jugador" },
                    { key = "a", label = "Objeto 1", type = "item" },
                    { key = "b", label = "Objeto 2 (opcional)", type = "item" },
                }, function(v)
                    local n = U.Name(v.name)
                    if not n then return true end
                    ER:Append("sr.set", { id = l.id, name = n, items = { v.a, v.b } })
                end, "Guardar")
            end },
            { text = "Anunciar reservas en banda", fn = function()
                local lines = {}
                for name, items in pairs(l.res) do
                    local t = {}
                    for _, id in ipairs(items) do t[#t + 1] = U.ItemText(id) end
                    if #t > 0 then lines[#lines + 1] = name .. ": " .. table.concat(t, " ") end
                end
                table.sort(lines)
                for _, s in ipairs(lines) do U.Chat(s) end
            end },
            { text = "Terminar las reservas", color = COL.bad, fn = function()
                ER:Confirm("¿Terminar estas reservas? Se guardan en el archivo.", function() ER:Append("sr.close", { id = l.id }) end, "Terminar", true)
            end },
        })
    end)
end)

-------------------------------------------------------------------------------
-- Vida de la hermandad: edictos, encuestas y logros
-------------------------------------------------------------------------------
ER:Extend("life", function(page)
    page:Action("Publicar...", "primary", function(b)
        K:Menu(b, {
            { text = "Edicto (aviso fijo)", fn = function()
                ER:Form("Nuevo edicto", {
                    { key = "title", label = "Título" },
                    { key = "text", label = "Texto", type = "area", height = 110 },
                    { key = "pin", label = "Fijarlo arriba", type = "check", default = true },
                }, function(v)
                    if (v.title or "") == "" then return true end
                    ER:Append("lf.decree", { id = O:Id("d"), title = v.title, text = v.text, pin = v.pin })
                end, "Publicar")
            end },
            { text = "Encuesta", fn = function()
                ER:Form("Nueva encuesta", {
                    { key = "q", label = "Pregunta" },
                    { key = "opts", label = "Opciones (una por línea)", type = "area", height = 90 },
                    { key = "days", label = "Días abierta", type = "number", default = 3 },
                    { key = "multi", label = "Se pueden elegir varias", type = "check" },
                }, function(v)
                    local options = {}
                    for line in (v.opts or ""):gmatch("[^\n]+") do
                        line = U.Trim(line)
                        if line ~= "" then options[#options + 1] = line end
                    end
                    if (v.q or "") == "" or #options < 2 then ER:Alert("Pon una pregunta y al menos dos opciones.") return true end
                    ER:Append("lf.poll", { id = O:Id("p"), q = v.q, options = options, multi = v.multi or nil,
                        ends = time() + math.max(1, v.days or 3) * 86400 })
                    O:Announce("Nueva encuesta: " .. v.q .. " (vota con /er)")
                end, "Publicar")
            end },
            { text = "Logro de la hermandad", fn = function()
                ER:Form("Apuntar un logro", {
                    { key = "text", label = "Qué se consiguió" },
                    { key = "names", label = "Quiénes (opcional, separados por comas)" },
                }, function(v)
                    if (v.text or "") == "" then return true end
                    ER:Append("lf.feat", { id = O:Id("f"), text = v.text, names = O:Names(v.names) })
                end, "Apuntar")
            end },
        })
    end)
    page:Action("Retirar...", "ghost", function(b)
        local items = { { text = "Edictos", title = true } }
        for _, d in ipairs(ER.Life:Decrees()) do
            items[#items + 1] = { text = d.title, fn = function() ER:Append("lf.decreedel", { id = d.id }) end }
        end
        items[#items + 1] = { text = "Cerrar encuesta", title = true }
        for _, p in ipairs(ER.Life:Polls()) do
            if not p.closed then items[#items + 1] = { text = p.q, fn = function() ER:Append("lf.pollclose", { id = p.id }) end } end
        end
        K:Menu(b, items)
    end)
end)

-------------------------------------------------------------------------------
-- Legendarios: orden de la cola y entregados
-------------------------------------------------------------------------------
ER:Extend("legends", function(page)
    page:Action("Gestionar cola...", "primary", function(b)
        local items = {}
        for key, lg in pairs(ER.Legends.LIST) do
            items[#items + 1] = { text = lg.name, title = true }
            items[#items + 1] = { text = "Ordenar la cola", fn = function()
                local v = ER:View("lg")
                ER:Prompt("Cola de " .. lg.name, "Nombres en orden (separados por comas)", table.concat(v and v.queue[key] or {}, ", "), function(t)
                    ER:Append("lg.queue", { legend = key, order = O:Names(t) })
                end)
            end }
            items[#items + 1] = { text = "Marcar como conseguido...", fn = function()
                ER:Prompt(lg.name, "¿Quién lo ha conseguido?", "", function(t)
                    local n = U.Name(t)
                    if n and ER:Append("lg.done", { legend = key, name = n }) then O:Announce("¡" .. n .. " consigue " .. lg.name .. "!") end
                end)
            end }
        end
        K:Menu(b, items)
    end)
end)

-------------------------------------------------------------------------------
-- Banco
-------------------------------------------------------------------------------
function O.BankReqMenu(r)
    return {
        { text = "Petición de " .. r.by, title = true },
        { text = "Entregado", fn = function() ER:Append("bk.reqstate", { id = r.id, state = "done" }) end },
        { text = "Rechazar...", fn = function()
            ER:Prompt("Rechazar", "Motivo", "", function(t) ER:Append("bk.reqstate", { id = r.id, state = "no", note = t }) end)
        end },
    }
end

function O.DonationMenu(r)
    return {
        { text = "Donación de " .. r.by, title = true },
        { text = "Confirmar y dar EC...", fn = function()
            ER:Prompt("Gracias", "EC para " .. r.by .. " (0 = solo confirmar)", "0", function(t)
                local ec = math.floor(tonumber(t) or 0)
                ER:Append("bk.thanks", { id = r.id, ec = ec > 0 and ec or nil })
                if ec > 0 then O:Award({ r.by }, ec, "Donación al banco", { ref = "bk:" .. r.id, quiet = true }) end
            end)
        end },
    }
end

-------------------------------------------------------------------------------
-- Misiones (oficial)
-------------------------------------------------------------------------------
local CAT = ER.MissionCatalog

function O:CreateMission(tpl, days)
    local p = { id = O:Id("m"), tpl = tpl.key, title = tpl.title, rarity = tpl.rarity, cat = tpl.cat, ec = tpl.ec,
        steps = U.Copy(tpl.steps), title_reward = tpl.title_reward and U.Copy(tpl.title_reward) or nil }
    if days and days > 0 then p.ends = time() + days * 86400 end
    return ER:Append("ms.create", p)
end

-- Paga una misión reclamada: EC (una sola vez por ref) y, si da título, el título
function O:PayMission(m, name)
    if (m.ec or 0) > 0 then
        O:Award({ name }, m.ec, "Misión: " .. m.title, { ref = "ms:" .. m.id .. ":" .. name, quiet = true })
    end
    if m.title_reward then
        local id = "ms:" .. (m.tpl or m.id)
        local pl = ER:View("pl")
        if pl and not pl.titles[id] then
            ER:Append("pl.title", { id = id, name = m.title_reward.name, fmt = m.title_reward.fmt or ("%s, " .. m.title_reward.name), color = m.title_reward.color,
                desc = "Misión: " .. m.title })
        end
        ER:Append("pl.titlegive", { id = id, name = name })
    end
    ER:Append("ms.paid", { id = m.id, name = name })
end

-- Las reclamaciones de misiones automáticas se pagan solas (lo hace el primer oficial conectado; la ref evita pagar dos veces)
local function autoPay()
    if not O:Can() or not ER.ledger then return end
    local v = ER:View("ms")
    if not v then return end
    for id, claims in pairs(v.claims) do
        local m = ER.Missions:Get(id)
        if m and not m.archived then
            local manual = false
            for _, st in ipairs(m.steps or {}) do if st.t == "MANUAL" then manual = true end end
            for name, c in pairs(claims) do
                if not c.paid and not c.denied and not manual then O:PayMission(m, name) end
            end
        end
    end
end
ER:On("ER_DATA", function(c) if c.ms or c["*"] then ER:Debounce("autopay", 3 + math.random() * 4, autoPay) end end)

local mp = ER:Page({
    key = "msadmin", section = "command", order = 3, title = "Misiones (oficial)", icon = "Interface\\Icons\\INV_Scroll_11",
    subtitle = "Las semanales y las cadenas las pone el addon solo. Aquí confirmas pasos manuales, pagas y añades misiones propias.", officer = true,
})

function mp:build(f)
    self.tab = "active"
    local seg = K:Segments(f, {
        { key = "active", text = "Activas" }, { key = "claims", text = "Por revisar" }, { key = "catalog", text = "Catálogo" },
    }, function() return self.tab end, function(v) self.tab = v ER:RefreshPage() end)
    seg:SetPoint("TOPLEFT")
    self.list = K:Table(f, {
        { key = "title", title = "Misión", weight = 1, text = function(r)
            local rr = CAT.RARITY[r.rarity or "common"]
            return "|cff" .. rr.hex .. (r.title or "") .. "|r" .. (r.title_reward and (" |cff94a0a8(título: " .. r.title_reward.name .. ")|r") or "")
          end },
        { key = "who", title = "Jugador", width = 110, text = function(r) return r.who and U.Colored(r.who) or "" end, hide = function() return self.tab ~= "claims" end },
        { key = "ec", title = "EC", width = 50, align = "RIGHT", text = function(r) return r.ec or 0 end },
        { key = "info", title = "", width = 160, text = function(r) return r.info or "" end },
    }, {
        empty = "Nada por aquí.",
        menu = function(r) return self:Menu(r) end,
        onDouble = function(r) local m = self:Menu(r) if m and m[2] and m[2].fn then m[2].fn() end end,
    })
    self.list:SetPoint("TOPLEFT", 0, -34)
    self.list:SetPoint("BOTTOMRIGHT")
end

function mp:Menu(r)
    if self.tab == "catalog" then
        return { { text = r.title, title = true },
            { text = "Añadir como misión extra (sin fecha)", fn = function() O:CreateMission(r) end },
            { text = "Añadir como misión extra (7 días)", fn = function() O:CreateMission(r, 7) end } }
    elseif self.tab == "claims" then
        local m = r.m
        local items = { { text = r.who .. ": " .. m.title, title = true },
            { text = "Pagar (" .. (m.ec or 0) .. " EC)", fn = function() O:PayMission(m, r.who) end } }
        for i, st in ipairs(m.steps) do
            if st.t == "MANUAL" and not ER.Missions:ManualOk(m.id, r.who, i) then
                items[#items + 1] = { text = "Confirmar paso " .. i .. ": " .. (st.text or ""), fn = function()
                    ER:Append("ms.manual", { id = m.id, name = r.who, step = i })
                end }
            end
        end
        items[#items + 1] = { text = "Denegar...", fn = function()
            ER:Prompt("Denegar", "Motivo", "", function(t) ER:Append("ms.deny", { id = m.id, name = r.who, reason = t }) end)
        end }
        return items
    else
        local m = ER.Missions:Get(r.id)
        if not (m and m.custom) then return { { text = r.title, title = true }, { text = "La pone el addon solo", disabled = true } } end
        return { { text = r.title, title = true },
            { text = "Archivar", fn = function() ER:Append("ms.archive", { id = r.id }) end } }
    end
end

function mp:refresh()
    local rows = {}
    if self.tab == "catalog" then
        for _, t in ipairs(CAT.LIST) do rows[#rows + 1] = t end
    elseif self.tab == "claims" then
        local v = ER:View("ms")
        for id, claims in pairs(v and v.claims or {}) do
            local m = ER.Missions:Get(id)
            for name, c in pairs(claims) do
                if m and not c.paid and not c.denied then
                    rows[#rows + 1] = { m = m, who = name, title = m.title, rarity = m.rarity, ec = m.ec, info = U.Ago(c.t) }
                end
            end
        end
        -- pasos manuales sin reclamación todavía: los que van por ese paso
        for _, m in ipairs(ER.Missions:Active()) do
            for i, st in ipairs(m.steps) do
                if st.t == "MANUAL" then
                    for name, prog in pairs(ER:CachedAll("msprog") or {}) do
                        local s = prog[m.id]
                        if type(s) == "table" and s.step == i and not ER.Missions:ManualOk(m.id, name, i) then
                            rows[#rows + 1] = { m = m, who = name, title = m.title, rarity = m.rarity, ec = m.ec, info = "espera paso " .. i }
                        end
                    end
                end
            end
        end
    else
        for _, m in ipairs(ER.Missions:Active()) do
            local n = 0
            for _, c in pairs(ER.Missions:Claims(m.id)) do if c.paid then n = n + 1 end end
            rows[#rows + 1] = { id = m.id, title = m.title, rarity = m.rarity, ec = m.ec, title_reward = m.title_reward,
                info = U.Plural(n, "completada", "completadas") .. (m.ends and (" · " .. U.Until(m.ends)) or "") }
        end
    end
    self.list:SetRows(rows)
end

-------------------------------------------------------------------------------
-- Títulos
-------------------------------------------------------------------------------
function O:GiveTitleMenu(name)
    local pl = ER:View("pl")
    local items = { { text = "Título para " .. name, title = true } }
    for id, t in pairs(pl and pl.titles or {}) do
        local has = pl.owners[id] and pl.owners[id][name]
        items[#items + 1] = { text = t.name, checked = has, fn = function()
            ER:Append("pl.titlegive", { id = id, name = name, take = has or nil })
        end }
    end
    items[#items + 1] = { text = "Crear título nuevo...", fn = function()
        ER:Form("Nuevo título", {
            { key = "name", label = "Título (ej.: Matadragones)" },
            { key = "pos", label = "Dónde va", type = "select", options = { { value = "after", text = "Nombre, Título" }, { value = "before", text = "Título Nombre" } }, default = "after" },
            { key = "desc", label = "Por qué se da (opcional)" },
        }, function(v)
            if (v.name or "") == "" then return true end
            local id = O:Id("t")
            local fmt = v.pos == "before" and (v.name .. " %s") or ("%s, " .. v.name)
            if ER:Append("pl.title", { id = id, name = v.name, fmt = fmt, desc = v.desc }) then
                ER:Append("pl.titlegive", { id = id, name = name })
            end
        end, "Crear y dar")
    end }
    K:Menu("cursor", items)
end
