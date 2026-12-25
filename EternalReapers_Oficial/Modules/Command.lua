--[[
    Modules/Command.lua - Mando de banda: empezar y terminar la banda de la hermandad, EC automáticos
    (puntualidad, por jefe, por hora, suplentes) y acciones rápidas de EC.
    Solo el cliente del oficial que empezó la banda reparte los EC automáticos (ER.char.cmd).
]]
local ER = EternalReapers
local O = ER.Officer
local U = ER.U
local K = ER.Kit

local CMD = {}
O.Command = CMD

local function session() return ER.char.cmd end

function CMD:Active() local s = session() return s and not s.stopped and time() - s.start < 10 * 3600 and s or nil end

function CMD:Start(bench)
    if self:Active() then return end
    local raidKey, mode = ER.LootData:CurrentRaid()
    local id = O:Id("r")
    local size = mode and tonumber(mode:match("^(%d+)")) or GetNumRaidMembers()
    local e = ER:Append("ec.raid", { id = id, action = "start", zone = raidKey or GetRealZoneText(), size = size, diff = mode })
    if not e then ER:Alert("No se pudo empezar la banda (¿tienes rango de oficial?).") return end
    ER.char.cmd = { id = id, start = time(), hours = 0, bench = bench or {}, raid = raidKey, mode = mode }
    local c = ER:Config().ec
    local names = U.GroupNames()
    if (c.onTime or 0) > 0 and #names > 0 then
        O:Award(names, c.onTime, "Puntualidad", { raid = id, quiet = true })
    end
    U.Chat("[ER] Empieza la banda de la hermandad. ¡Suerte, Segadores!")
    ER:Fire("ER_DATA", { cmd = true })
end

function CMD:Stop()
    local s = self:Active()
    if not s then return end
    ER:Append("ec.raid", { id = s.id, action = "stop" })
    s.stopped = time()
    local ec = ER:View("ec")
    local r = ec and ec.raids[s.id]
    U.Chat(string.format("[ER] Fin de la banda: %d EC repartidos, %d jefes. ¡Gracias a todos!", r and r.ec or 0, r and #r.bosses or 0))
    ER:Fire("ER_DATA", { cmd = true })
end

-- Reparte a la banda (y a los suplentes con su porcentaje)
function CMD:Pay(amount, reason, extra)
    local s = self:Active()
    if not s then return end
    local names = U.GroupNames()
    extra = extra or {}
    extra.raid = s.id
    O:Award(names, amount, reason, extra)
    local pct = ER:Config().ec.bench or 0
    local bench = {}
    local inRaid = {}
    for _, n in ipairs(names) do inRaid[n] = true end
    for _, n in ipairs(s.bench or {}) do if not inRaid[n] then bench[#bench + 1] = n end end
    if #bench > 0 and pct > 0 then
        local amt = math.floor(amount * pct / 100 + 0.5)
        local ex = { raid = s.id, quiet = true }
        if extra.ref then ex.ref = extra.ref .. ":b" end
        if amt > 0 then O:Award(bench, amt, reason .. " (suplente)", ex) end
    end
end

ER:On("ER_BOSS_KILL", function(raidKey, bossKey, mode)
    local boss = ER.LootData:Boss(raidKey, bossKey)
    local name = boss and (boss.nameES or boss.name) or bossKey
    local s = CMD:Active()
    if s then
        local amt = ER:Config().ec.boss or 0
        if amt > 0 then CMD:Pay(amt, name, { boss = name, ref = s.id .. ":" .. raidKey .. ":" .. bossKey }) end
    end
    -- primera muerte de la hermandad (en banda con mayoría de miembros)
    if not O:Can() or not U.InRaid() then return end
    local inGuild = 0
    local names = U.GroupNames()
    for _, n in ipairs(names) do if ER.Roster:Get(n) then inGuild = inGuild + 1 end end
    if inGuild < #names * 0.6 then return end
    local id = "first:" .. raidKey .. ":" .. bossKey .. ":" .. (mode or "?")
    local lf = ER:View("lf")
    if lf and not lf.feats[id] then
        ER:Append("lf.feat", { id = id, text = "Primera muerte: " .. name .. " " .. ER.LootData.ModeText(mode),
            icon = "Interface\\Icons\\Achievement_Boss_LichKing", names = names })
    end
end)

-- EC por hora
do
    ER:Every(60, function()
        local s = CMD:Active()
        if not s or not O:Can() then return end
        local h = math.floor((time() - s.start) / 3600)
        if h > (s.hours or 0) then
            s.hours = h
            local amt = ER:Config().ec.hour or 0
            if amt > 0 then CMD:Pay(amt, "Hora de banda " .. h, { ref = s.id .. ":h" .. h, quiet = true }) end
        end
    end)
end

-------------------------------------------------------------------------------
-- Página Mando de banda
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "command", section = "command", order = 1, title = "Mando de banda", icon = "Interface\\Icons\\INV_Misc_Horn_03",
    subtitle = "Empieza la banda y el addon reparte solo los EC: puntualidad, jefes y horas.",
    officer = true, slash = { "mando" },
})

function page:build(f)
    local card = K:Card(f, "Banda de la hermandad", "Interface\\Icons\\INV_Misc_Horn_03")
    card:SetPoint("TOPLEFT")
    card:SetPoint("RIGHT")
    card:SetHeight(170)
    self.card = card
    card.text = K:Text(card.body, 13)
    card.text:SetPoint("TOPLEFT")
    card.text:SetWidth(500)
    card.text:SetJustifyV("TOP")
    card.text:SetSpacing(3)
    self.startBtn = K:Button(card.body, "Empezar banda", 160, 30, "primary")
    self.startBtn:SetPoint("TOPRIGHT")
    self.startBtn:OnClick(function()
        if CMD:Active() then
            ER:Confirm("¿Terminar la banda? Se dejan de dar EC por hora.", function() CMD:Stop() end, "Terminar", true)
        else
            if not U.InRaid() then ER:Alert("Tienes que estar en una banda.") return end
            CMD:Start()
        end
    end)
    self.benchBtn = K:Button(card.body, "Suplentes...", 160, 26, "ghost")
    self.benchBtn:SetPoint("TOPRIGHT", 0, -38)
    self.benchBtn:OnClick(function()
        local s = CMD:Active()
        if not s then ER:Alert("Empieza la banda primero.") return end
        ER:Prompt("Suplentes", "Nombres de los suplentes (separados por comas). Cobran el " .. (ER:Config().ec.bench or 0) .. "%.",
            table.concat(s.bench or {}, ", "), function(t) s.bench = O:Names(t) ER:RefreshPage() end)
    end)

    local q = K:Card(f, "Acciones rápidas de EC", "Interface\\Icons\\INV_Misc_Coin_17")
    q:SetPoint("TOPLEFT", card, "BOTTOMLEFT", 0, -10)
    q:SetPoint("RIGHT")
    q:SetHeight(90)
    local x = 0
    local function btn(text, style, fn)
        local b = K:Button(q.body, text, nil, 28, style)
        b:FitText(30)
        b:SetPoint("TOPLEFT", x, 0)
        x = x + b:GetWidth() + 8
        b:OnClick(fn)
    end
    btn("Dar EC a la banda", "primary", function()
        ER:Form("Dar EC a toda la banda", {
            { key = "amount", label = "Cantidad", type = "number", default = 10 },
            { key = "reason", label = "Motivo", default = "Bonificación" },
        }, function(v)
            if not v.amount or v.amount <= 0 then return true end
            if CMD:Active() then CMD:Pay(v.amount, v.reason) else O:Award(U.GroupNames(), v.amount, v.reason) end
        end, "Dar")
    end)
    btn("Dar EC a alguien", "ghost", function() O:GiveForm() end)
    btn("Penalizar", "danger", function() O:PenaltyForm() end)
    btn("Ajustar saldo", "ghost", function() O:AdjustForm() end)

    self.log = K:Table(f, {
        { key = "t", title = "Cuándo", width = 90, text = function(e) return U.Time(e.t) end, sort = function(e) return e.t end },
        { key = "what", title = "Movimiento", weight = 1, text = function(e)
            local p = e.p
            if e.k == "ec.award" then return "+" .. p.amount .. " EC a " .. #p.names .. " · " .. (p.reason or "") end
            if e.k == "ec.charge" or e.k == "ec.penalty" then return "-" .. p.amount .. " EC a " .. p.name .. " · " .. (p.reason or "") end
            if e.k == "lt.award" then return U.ItemText(p.item) .. " para " .. p.name end
            return e.k
          end },
        { key = "a", title = "Por", width = 100, text = function(e) return U.Colored(e.a) end },
    }, { sortKey = "t", sortDesc = true, empty = "Aquí verás lo que se reparte en esta banda.",
         menu = function(e) return { { text = "Deshacer", fn = function() ER:Confirm("¿Deshacer este movimiento?", function() ER:Undo(e.id, "deshecho desde el Mando") end, "Deshacer", true) end } } end })
    self.log:SetPoint("TOPLEFT", q, "BOTTOMLEFT", 0, -10)
    self.log:SetPoint("BOTTOMRIGHT")

    self:Action("Mesa de botín", "gold", function() O.Loot:Window():Show() end)
end

function page:refresh()
    local s = CMD:Active()
    local c = ER:Config().ec
    local g = ER.HEX.goldL
    if s then
        local ec = ER:View("ec")
        local r = ec and ec.raids[s.id]
        local mins = math.floor((time() - s.start) / 60)
        self.card.text:SetText(ER.HEX.good .. "Banda en curso|r  ·  " .. (ER.Events.RaidName(s.raid) or "") .. " " .. ER.LootData.ModeText(s.mode) ..
            "\nEmpezó hace " .. math.floor(mins / 60) .. " h " .. (mins % 60) .. " min" ..
            "\nEC repartidos: " .. g .. (r and r.ec or 0) .. "|r  ·  jefes: " .. g .. (r and #r.bosses or 0) .. "|r  ·  asistentes: " .. g .. (r and U.Count(r.attendees) or 0) .. "|r" ..
            "\nSuplentes: " .. (#(s.bench or {}) > 0 and table.concat(s.bench, ", ") or "ninguno"))
        self.startBtn:SetText("Terminar banda")
        self.startBtn:SetStyle("danger")
    else
        self.card.text:SetText("No hay banda en curso.\n\nAl empezarla: " .. g .. c.onTime .. " EC|r de puntualidad a los presentes, " ..
            g .. c.boss .. " EC|r por cada jefe y " .. g .. c.hour .. " EC|r por hora. Los suplentes cobran el " .. c.bench .. "%." ..
            "\n" .. ER.HEX.muted .. "Los valores se cambian en Mando > Hermandad.|r")
        self.startBtn:SetText("Empezar banda")
        self.startBtn:SetStyle("primary")
    end
    local rows = {}
    if ER.ledger then
        local since = s and s.start or (time() - 6 * 3600)
        for _, e in ipairs(ER.ledger:Recent(200, function(e) return e.t >= since and (e.k:match("^ec%.") or e.k == "lt.award") and e.k ~= "ec.raid" end)) do
            if not ER.ledger:IsReverted(e.id) then rows[#rows + 1] = e end
        end
    end
    self.log:SetRows(rows)
end

-------------------------------------------------------------------------------
-- Formularios de EC (también desde el menú de un jugador)
-------------------------------------------------------------------------------
function O:GiveForm(name)
    ER:Form("Dar EC", {
        { key = "names", label = "A quién (uno o varios, separados por comas)", default = name },
        { key = "amount", label = "Cantidad", type = "number", default = 10 },
        { key = "reason", label = "Motivo" },
    }, function(v)
        local names = O:Names(v.names)
        if #names == 0 or not v.amount or v.amount <= 0 then ER:Alert("Faltan nombres o cantidad.") return true end
        local ok, err = O:Award(names, v.amount, v.reason ~= "" and v.reason or "Premio")
        if not ok then ER:Alert("No se pudo: " .. tostring(err)) end
    end, "Dar")
end

function O:PenaltyForm(name)
    ER:Form("Penalizar", {
        { key = "name", label = "A quién", default = name },
        { key = "amount", label = "EC que se le quitan", type = "number", default = 10 },
        { key = "reason", label = "Motivo (se verá en su cartera)" },
    }, function(v)
        local n = U.Name(v.name)
        if not n or not v.amount or v.amount <= 0 or (v.reason or "") == "" then ER:Alert("Pon nombre, cantidad y motivo.") return true end
        if ER:Append("ec.penalty", { name = n, amount = math.floor(v.amount), reason = v.reason }) then
            O:Announce(n .. " pierde " .. v.amount .. " EC: " .. v.reason)
        end
    end, "Penalizar")
end

function O:AdjustForm(name)
    ER:Form("Ajustar saldo", {
        { key = "name", label = "A quién", default = name },
        { key = "amount", label = "Cantidad (+ suma, - resta)", type = "number" },
        { key = "reason", label = "Motivo" },
    }, function(v)
        local n = U.Name(v.name)
        if not n or not v.amount or v.amount == 0 then return true end
        ER:Append("ec.adjust", { name = n, amount = math.floor(v.amount), reason = v.reason ~= "" and v.reason or "Ajuste" })
    end, "Ajustar")
end
