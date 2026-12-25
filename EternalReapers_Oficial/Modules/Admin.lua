--[[
    Modules/Admin.lua - páginas de oficial: Eternal Coins (oficial), Registro y Hermandad (ajustes, importación de
    la 3.x y temporadas).
]]
local ER = EternalReapers
local O = ER.Officer
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

-------------------------------------------------------------------------------
-- Eternal Coins (oficial)
-------------------------------------------------------------------------------
function O.PlayerMenu(items, name)
    if not O:Can() then return end
    items[#items + 1] = { text = "Oficial", title = true }
    items[#items + 1] = { text = "Dar EC", fn = function() O:GiveForm(name) end }
    items[#items + 1] = { text = "Penalizar", fn = function() O:PenaltyForm(name) end }
    items[#items + 1] = { text = "Ajustar saldo", fn = function() O:AdjustForm(name) end }
    local locked = ER.EC:IsLocked(name)
    items[#items + 1] = { text = locked and "Descongelar EC" or "Congelar EC", fn = function()
        ER:Append("ec.lock", { name = ER.Players:Main(name), locked = not locked })
    end }
    items[#items + 1] = { text = "Enlazar como alter de...", fn = function()
        ER:Prompt("Enlazar alter", "Principal de " .. name .. " (vacío = desenlazar)", "", function(t)
            ER:Append("pl.altset", { alt = name, main = U.Name(t) })
        end)
    end }
    items[#items + 1] = { text = "Dar un título...", fn = function() O:GiveTitleMenu(name) end }
end

local ecp = ER:Page({
    key = "ecadmin", section = "command", order = 2, title = "Eternal Coins (oficial)", icon = "Interface\\Icons\\INV_Misc_Coin_18",
    subtitle = "Saldos de todos, ajustes, decaimiento semanal. Clic derecho en un jugador para sus opciones.", officer = true,
})

function ecp:build(f)
    self.query = ""
    local s = K:EditBox(f, 200, 24, "Buscar jugador...")
    s:SetPoint("TOPLEFT")
    s.onChange = function(t) self.query = t ER:RefreshPage() end
    self.sum = K:Text(f, 11, COL.muted)
    self.sum:SetPoint("LEFT", s, "RIGHT", 10, 0)
    self.list = K:Table(f, {
        { key = "pos", title = "#", width = 34, align = "RIGHT", text = function(r) return r.pos end, sort = function(r) return r.pos end },
        { key = "name", title = "Jugador", weight = 1, text = function(r) return U.Colored(r.name) .. (r.locked and " |cff94a0a8(congelado)|r" or "") ..
            (r.member and "" or " |cffeb544d(fuera)|r") end },
        { key = "net", title = "Saldo", width = 70, align = "RIGHT", text = function(r) return U.Num(r.net) end, sortDesc = true },
        { key = "week", title = "Semana", width = 70, align = "RIGHT", text = function(r) return U.Signed(r.week) end },
        { key = "tot", title = "Ganado", width = 70, align = "RIGHT", text = function(r) return U.Num(r.tot) end },
        { key = "spent", title = "Gastado", width = 70, align = "RIGHT", text = function(r) return U.Num(r.spent) end },
        { key = "last", title = "Último", width = 90, text = function(r) return U.Ago(r.last) end, sort = function(r) return r.last or 0 end },
    }, {
        sortKey = "net", sortDesc = true,
        menu = function(r) local items = { { text = r.name, title = true } } O.PlayerMenu(items, r.name) return items end,
        onDouble = function(r) O:GiveForm(r.name) end,
    })
    self.list:SetPoint("TOPLEFT", 0, -32)
    self.list:SetPoint("BOTTOMRIGHT")
    self:Action("Decaimiento semanal", "ghost", function()
        local pct = ER:Config().ec.decay or 0
        if pct <= 0 then ER:Alert("El decaimiento está a 0%. Cámbialo en Mando > Hermandad.") return end
        ER:Confirm("¿Aplicar el decaimiento de esta semana (" .. pct .. "%) a todos los saldos positivos? Solo se aplica una vez por semana.",
            function() ER:Append("ec.decay", { pct = pct, week = U.Week() }) end, "Aplicar")
    end)
    self:Action("Dar EC...", "primary", function() O:GiveForm() end)
end

function ecp:refresh()
    local rows, total = {}, 0
    for _, r in ipairs(ER.EC:Ranking()) do
        if U.Match(r.name, self.query) then rows[#rows + 1] = r end
        total = total + r.net
    end
    self.list:SetRows(rows)
    self.sum:SetText(U.Plural(#rows, "jugador", "jugadores") .. " · " .. U.Num(total) .. " EC en circulación")
end

-------------------------------------------------------------------------------
-- Registro
-------------------------------------------------------------------------------
local KIND_TEXT = {
    ec = "EC", pl = "Jugadores", ev = "Convocatorias", sr = "Reservas", lt = "Botín", lf = "Vida", lg = "Legendarios",
    ms = "Misiones", mk = "Mercado", bk = "Banco", gd = "Hermandad", rc = "Reclutar",
}

local function describe(e)
    local p = e.p or {}
    local parts = {}
    for k, v in pairs(p) do
        if type(v) == "table" then
            local n = 0
            for _ in pairs(v) do n = n + 1 end
            parts[#parts + 1] = k .. "=[" .. n .. "]"
        else
            parts[#parts + 1] = k .. "=" .. tostring(v)
        end
    end
    table.sort(parts)
    return table.concat(parts, " ")
end

local audit = ER:Page({
    key = "audit", section = "command", order = 5, title = "Registro", icon = "Interface\\Icons\\INV_Misc_Book_06",
    subtitle = "Todo lo que se ha apuntado en la hermandad, con su autor. Clic derecho para deshacer.", officer = true,
    slash = { "registro" },
})

function audit:build(f)
    self.prefix = "all"
    self.query = ""
    local opts = { { value = "all", text = "Todo" } }
    for k, v in pairs(KIND_TEXT) do opts[#opts + 1] = { value = k, text = v } end
    table.sort(opts, function(a, b) return a.value == "all" or (b.value ~= "all" and a.text < b.text) end)
    local dd = K:Dropdown(f, 160, opts, function() return self.prefix end, function(v) self.prefix = v ER:RefreshPage() end)
    dd:SetPoint("TOPLEFT")
    local s = K:EditBox(f, 200, 24, "Buscar autor o dato...")
    s:SetPoint("LEFT", dd, "RIGHT", 8, 0)
    s.onChange = function(t) self.query = t ER:RefreshPage() end
    self.sum = K:Text(f, 11, COL.muted)
    self.sum:SetPoint("LEFT", s, "RIGHT", 10, 0)
    self.list = K:Table(f, {
        { key = "t", title = "Cuándo", width = 110, text = function(e) return U.Date(e.t, true) end, sort = function(e) return e.t end },
        { key = "a", title = "Autor", width = 100, text = function(e) return U.Colored(e.a) end },
        { key = "k", title = "Tipo", width = 110, text = function(e) return e.k end },
        { key = "p", title = "Datos", weight = 1, text = function(e)
            local d = describe(e)
            if ER.ledger:IsReverted(e.id) then d = "|cff94a0a8(deshecha) " .. d .. "|r" end
            if e.via then d = d .. " |cfffab340vía " .. e.via .. "|r" end
            return d
          end },
    }, {
        sortKey = "t", sortDesc = true, rowH = 20,
        tip = function(e) return { e.id, e.k, describe(e) } end,
        menu = function(e)
            if e.k:match("%.undo$") or ER.ledger:IsReverted(e.id) then return nil end
            return { { text = e.k, title = true }, { text = "Deshacer", fn = function()
                ER:Prompt("Deshacer", "Motivo", "", function(t) ER:Undo(e.id, t) end)
            end } }
        end,
    })
    self.list:SetPoint("TOPLEFT", 0, -32)
    self.list:SetPoint("BOTTOMRIGHT")
end

function audit:refresh()
    if not ER.ledger then return end
    local rows = ER.ledger:Recent(2000, function(e)
        if self.prefix ~= "all" and ER.Ledger.PrefixOf(e.k) ~= self.prefix then return false end
        if self.query ~= "" and not (U.Match(e.a, self.query) or U.Match(describe(e), self.query)) then return false end
        return true
    end)
    self.list:SetRows(rows)
    self.sum:SetText(ER.ledger:Count() .. " entradas · temporada " .. ER.ledger.store.epoch)
end

-------------------------------------------------------------------------------
-- Hermandad (ajustes, solo el líder guarda)
-------------------------------------------------------------------------------
local gs = ER:Page({
    key = "gsettings", section = "command", order = 6, title = "Hermandad", icon = "Interface\\Icons\\INV_Misc_Gear_02",
    subtitle = "Rangos, valores de EC, botín y temporadas. Solo el líder puede cambiarlos.", officer = true,
})

local FIELDS = {
    { "officerRank", "Rangos que son oficiales (índice máximo: 0 = líder, 1 = el siguiente...)", "number" },
    { "councilRank", "Rangos del consejo de botín (índice máximo)", "number" },
    { "ec.boss", "EC por jefe", "number" },
    { "ec.hour", "EC por hora de banda", "number" },
    { "ec.onTime", "EC por puntualidad", "number" },
    { "ec.bench", "% que cobran los suplentes", "number" },
    { "ec.weeklyCap", "Tope semanal de EC (0 = sin tope)", "number" },
    { "ec.decay", "Decaimiento semanal en % (0 = no)", "number" },
    { "ec.minBid", "Puja mínima en la mesa", "number" },
    { "ec.maxAward", "Máximo que se puede dar de una vez", "number" },
    { "ec.announce", "Anunciar los EC en el canal de hermandad", "check" },
    { "sr.perPlayer", "Reservas por jugador (por defecto)", "number" },
    { "loot.method", "Método si nadie lo reservó", "select", { { value = "roll", text = "Tirada libre" }, { value = "ec", text = "Puja de EC" }, { value = "council", text = "Consejo" } } },
    { "loot.minQuality", "Calidad mínima para la mesa (3 azul, 4 épica)", "number" },
    { "loot.useOwn", "Abrir la mesa de ER aunque Raid Roll Remix esté encendido", "check" },
}

local function getPath(t, path)
    for part in path:gmatch("[^%.]+") do
        if type(t) ~= "table" then return nil end
        t = t[part]
    end
    return t
end

function gs:build(f)
    self.text = K:Text(f, 12)
    self.text:SetPoint("TOPLEFT")
    self.text:SetPoint("RIGHT")
    self.text:SetJustifyV("TOP")
    self.text:SetSpacing(3)
    self:Action("Cambiar ajustes...", "primary", function()
        if not O:IsLeader() then ER:Alert("Solo el líder de la hermandad puede cambiar los ajustes.") return end
        local cfg = ER:Config()
        local fields = {}
        for _, fd in ipairs(FIELDS) do
            fields[#fields + 1] = { key = fd[1], label = fd[2], type = fd[3], options = fd[4], default = getPath(cfg, fd[1]) }
        end
        ER:Form("Ajustes de la hermandad", fields, function(v)
            local set = {}
            for _, fd in ipairs(FIELDS) do
                local val = v[fd[1]]
                if val ~= nil and val ~= getPath(cfg, fd[1]) then set[fd[1]] = val end
            end
            if next(set) then ER:Append("gd.config", { set = set }) end
        end)
    end)
    self:Action("Importar EC de la 3.x", "ghost", function() O:ImportV3() end)
    self:Action("Cerrar temporada", "danger", function() O:CloseSeason() end)
end

function gs:refresh()
    local cfg = ER:Config()
    local g = ER.HEX.goldL
    local lines = { g .. "Ajustes actuales|r", "" }
    for _, fd in ipairs(FIELDS) do
        local v = getPath(cfg, fd[1])
        if fd[3] == "check" then v = v and "sí" or "no" end
        if fd[3] == "select" then for _, o in ipairs(fd[4]) do if o.value == v then v = o.text end end end
        lines[#lines + 1] = fd[2] .. ": " .. g .. tostring(v) .. "|r"
    end
    lines[#lines + 1] = ""
    local ranks = {}
    for i = 0, 9 do if ER.Roster.ranks[i] then ranks[#ranks + 1] = i .. " = " .. ER.Roster.ranks[i] end end
    lines[#lines + 1] = "Rangos de la hermandad: " .. table.concat(ranks, ", ")
    local gd = ER:View("gd")
    lines[#lines + 1] = "Temporada: " .. g .. (gd and gd.season.n or 1) .. "|r" .. (gd and gd.season.name and (" (" .. gd.season.name .. ")") or "")
    lines[#lines + 1] = ""
    lines[#lines + 1] = ER.HEX.muted .. "Cerrar la temporada empieza el registro de cero con los saldos actuales de EC (o a 0 si lo eliges). " ..
        "Jugadores, alters, títulos, legendarios, misiones activas, edictos y el historial de botín pasan a la temporada nueva.|r"
    self.text:SetText(table.concat(lines, "\n"))
end

-------------------------------------------------------------------------------
-- Importar saldos de la 3.x (EternalReapersDB) y cerrar temporada
-------------------------------------------------------------------------------
function O:ImportV3()
    if not O:IsLeader() then ER:Alert("Solo el líder puede importar.") return end
    local db = EternalReapersDB
    local gname = GetGuildInfo("player") or ""
    local found
    for key, g in pairs(db and db.global and db.global.guilds or {}) do
        if type(g) == "table" and key:find(gname, 1, true) and g.views and g.views.ec and g.views.ec.balances then found = g.views.ec.balances end
    end
    if not found then ER:Alert("No encuentro datos de la versión 3 en este personaje (EternalReapersDB).") return end
    local bal, n, total = {}, 0, 0
    for name, b in pairs(found) do
        if type(b) == "table" and type(b.net) == "number" and b.net ~= 0 then bal[name] = b.net n = n + 1 total = total + b.net end
    end
    ER:Confirm(string.format("Se fijarán los saldos de %d jugadores (%s EC en total) tal como estaban en la versión 3. ¿Seguir?", n, U.Num(total)), function()
        ER:Append("ec.set", { balances = bal, reason = "Saldo importado de la versión 3" })
        O:Announce("Saldos de EC importados de la versión anterior (" .. n .. " jugadores).")
    end, "Importar")
end

-- Lo que pasa a la temporada nueva: se vuelve a escribir como entradas nuevas firmadas por el líder.
local function carry()
    local out = {}
    local pl = ER:View("pl")
    if pl then
        for alt, main in pairs(pl.mainOf) do out[#out + 1] = { "pl.altset", { alt = alt, main = main } } end
        for id, t in pairs(pl.titles) do
            out[#out + 1] = { "pl.title", { id = id, name = t.name, fmt = t.fmt, color = t.color, desc = t.desc } }
            for name in pairs(pl.owners[id] or {}) do out[#out + 1] = { "pl.titlegive", { id = id, name = name } } end
        end
    end
    local lg = ER:View("lg")
    if lg then
        for key, order in pairs(lg.queue) do if #order > 0 then out[#out + 1] = { "lg.queue", { legend = key, order = order } } end end
        for key, done in pairs(lg.done) do for name in pairs(done) do out[#out + 1] = { "lg.done", { legend = key, name = name } } end end
    end
    local lf = ER:View("lf")
    if lf then
        for _, d in pairs(lf.decrees) do out[#out + 1] = { "lf.decree", { id = d.id, title = d.title, text = d.text, pin = d.pin } } end
        for _, ft in pairs(lf.feats) do out[#out + 1] = { "lf.feat", { id = ft.id, text = ft.text, icon = ft.icon } } end
    end
    local ms = ER:View("ms")
    if ms then
        for _, m in pairs(ms.list) do
            if not m.archived and (not m.ends or m.ends > time()) then
                out[#out + 1] = { "ms.create", { id = m.id, tpl = m.tpl, title = m.title, rarity = m.rarity, cat = m.cat, ec = m.ec,
                    steps = m.steps, title_reward = m.title_reward, ends = m.ends } }
                for name, c in pairs(ms.claims[m.id] or {}) do
                    if c.paid then out[#out + 1] = { "ms.paid", { id = m.id, name = name } } end
                end
            end
        end
        -- las cadenas ya cobradas siguen cobradas
        for id, cl in pairs(ms.claims) do
            if id:match("^c:") then
                for name, c in pairs(cl) do if c.paid then out[#out + 1] = { "ms.paid", { id = id, name = name } } end end
            end
        end
    end
    local lt = ER:View("lt")
    if lt then
        for _, r in ipairs(lt.list) do
            out[#out + 1] = { "lt.award", { item = r.item, name = r.name, method = r.method, ec = r.ec, raid = r.raid, mode = r.mode, boss = r.boss, note = r.note } }
        end
    end
    return out
end

function O:CloseSeason()
    if not O:IsLeader() then ER:Alert("Solo el líder puede cerrar la temporada.") return end
    ER:Form("Cerrar temporada", {
        { key = "name", label = "Nombre de la temporada nueva (opcional)" },
        { key = "keep", label = "Conservar los saldos de EC actuales", type = "check", default = true },
    }, function(v)
        local ec = ER:View("ec")
        local balances = {}
        if v.keep then for name, b in pairs(ec and ec.bal or {}) do if b.net ~= 0 then balances[name] = b.net end end end
        local items = carry()
        local gd = ER:View("gd")
        local cfg = U.Copy(ER:Config())
        local n = (gd and gd.season.n or 1) + 1
        local L = ER.ledger
        local ok, backup = L:StartEpoch(L.store.epoch + 1)
        if not ok then ER:Alert("No se pudo empezar la temporada.") return end
        local first = ER:Append("gd.season", { n = n, name = v.name ~= "" and v.name or nil })
        if not first then L:RestoreEpoch(backup) ER:Alert("No se pudo firmar la temporada nueva; se deja como estaba.") return end
        -- ajustes de la hermandad
        local set = {}
        local function flat(t, prefix)
            for k, val in pairs(t) do
                if type(val) == "table" and k ~= "council" then flat(val, prefix .. k .. ".") else set[prefix .. k] = val end
            end
        end
        flat(cfg, "")
        ER:Append("gd.config", { set = set })
        for _, it in ipairs(items) do ER:Append(it[1], it[2]) end
        if next(balances) then ER:Append("ec.set", { balances = balances, reason = "Saldo de la temporada anterior" }) end
        O:Announce("Empieza la temporada " .. n .. (v.name ~= "" and (": " .. v.name) or "") .. ". ¡Suerte, Segadores!")
        ER.Sync:Hello()
    end, "Cerrar temporada", ER.HEX.warn .. "Esto empieza el registro de cero. Los miembros recibirán la temporada nueva al conectarse.|r")
end

-- Certificado de antiguos oficiales: el líder firma solo quién deja de ser oficial, para que sus entradas sigan valiendo.
local known = {}
ER:On("ER_ROSTER", function()
    if not O:IsLeader() or not ER.ledger then return end
    local lost = {}
    for name, lvl in pairs(known) do
        local now = ER.Perm:Level(name)
        if now < lvl and lvl >= ER.Perm.LEVEL.OFFICER then lost[name] = lvl end
    end
    known = {}
    for _, m in ipairs(ER.Roster:List()) do
        local lvl = ER.Perm:Level(m.name)
        if lvl >= ER.Perm.LEVEL.OFFICER then known[m.name] = lvl end
    end
    if next(lost) then ER:Append("gd.trust", { list = lost }) end
end)
