--[[
    Modules/Guild/Legends.lua - Legendarios: Agonía de Sombras y Val'anyr.
    El progreso lo calcula cada uno solo (misiones completadas y objetos en las bolsas) y lo publica en su ficha.
      lg.queue { legend = "sm"|"val", order = { nombres } }   oficial: orden de la cola
      lg.done  { legend, name }                              oficial: lo consiguió
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local LG = {}
ER.Legends = LG

LG.LIST = {
    sm = {
        name = "Agonía de Sombras", item = 49623, icon = "Interface\\Icons\\INV_Axe_113",
        -- pasos: misiones de la cadena (id) y fragmentos de Escarcha de las Sombras
        steps = {
            { quest = 24545, text = "Lo sagrado y lo corrupto" },
            { quest = 24743, text = "El filo de las sombras" },
            { quest = 24547, text = "Un festín de almas (1000 almas)" },
            { quest = 24749, text = "Infusión profana" },
            { quest = 24756, text = "Infusión de sangre" },
            { quest = 24757, text = "Infusión de escarcha" },
            { quest = 24548, text = "Esquirlas de escarcha de las Sombras (50)", shards = 50 },
            { quest = 24549, text = "Agonía de Sombras" },
        },
        shard = 50274,
    },
    val = {
        name = "Val'anyr, martillo de los antiguos reyes", item = 46017, icon = "Interface\\Icons\\INV_Mace_99",
        steps = { { frags = 30, text = "Fragmentos de Val'anyr (30)" } },
        frag = 45038,
    },
}

ER:Reducer("lg", {
    reset = function(v) v.queue, v.done = { sm = {}, val = {} }, { sm = {}, val = {} } end,
    apply = function(v, e)
        local p = e.p
        if not LG.LIST[p.legend or ""] then return end
        if e.k == "lg.queue" and type(p.order) == "table" then
            v.queue[p.legend] = p.order
        elseif e.k == "lg.done" and type(p.name) == "string" then
            v.done[p.legend][p.name] = e.t
        end
    end,
})
ER:Rule("lg.queue", LV.OFFICER)
ER:Rule("lg.done", LV.OFFICER)

-- Misiones completadas: en 3.3.5 solo se pueden leer al terminar QueryQuestsCompleted, así que se guardan.
local function questsDone()
    ER.char.lgq = ER.char.lgq or {}
    return ER.char.lgq
end

local function readQuests()
    if not GetQuestsCompleted then return end
    local done = {}
    GetQuestsCompleted(done)
    if not next(done) then return end
    local keep = questsDone()
    for _, st in ipairs(LG.LIST.sm.steps) do if done[st.quest] then keep[st.quest] = true end end
end

-- Mi progreso: { sm = { step, shards, has }, val = { frags, has } }
function LG:MyProgress()
    local done = ER.char and questsDone() or {}
    local out = {}
    local sm = { step = 0, shards = GetItemCount(LG.LIST.sm.shard, true) or 0, has = GetItemCount(LG.LIST.sm.item, true) > 0 }
    for i, st in ipairs(LG.LIST.sm.steps) do if done[st.quest] then sm.step = i end end
    out.sm = sm
    out.val = { frags = GetItemCount(LG.LIST.val.frag, true) or 0, has = GetItemCount(LG.LIST.val.item, true) > 0 }
    return out
end

local function publish()
    if not ER.guild then return end
    local p = LG:MyProgress()
    if p.sm.step == 0 and p.sm.shards == 0 and p.val.frags == 0 and not p.sm.has and not p.val.has then return end
    ER:Publish("legend", p)
end
ER:On("ER_GUILD_READY", function()
    if QueryQuestsCompleted then QueryQuestsCompleted() end
    ER:After(30, publish)
end)
ER:On("QUEST_QUERY_COMPLETE", function()
    readQuests()
    ER:Fire("ER_DATA", { lg = true })
    ER:Debounce("legend", 5, publish)
end)
-- al entregar una misión se vuelve a preguntar
ER:On("QUEST_FINISHED", function() ER:Debounce("lgq", 4, function() if QueryQuestsCompleted then QueryQuestsCompleted() end end) end)
ER:On("BAG_UPDATE", function() ER:Debounce("legend", 30, publish) end)

-- 0..1 de lo hecho
function LG.Fraction(key, p)
    if not p then return 0 end
    if key == "sm" then
        if p.has then return 1 end
        local n = #LG.LIST.sm.steps
        local f = p.step / n
        if p.step == 6 then f = f + math.min(p.shards, 50) / 50 / n end
        return math.min(1, f)
    end
    if p.has then return 1 end
    return math.min(1, (p.frags or 0) / 30)
end

function LG.Text(key, p)
    if not p then return "sin datos" end
    if p.has then return "|cfff2a33bConseguido|r" end
    if key == "sm" then
        local s = LG.LIST.sm.steps[p.step + 1]
        return (s and s.text or "?") .. (p.step == 6 and (" · " .. p.shards .. "/50") or "")
    end
    return (p.frags or 0) .. "/30 fragmentos"
end

-- Candidatos: la cola de los oficiales primero, luego quien tenga progreso publicado.
function LG:Candidates(key)
    local v = ER:View("lg") or { queue = { sm = {}, val = {} }, done = { sm = {}, val = {} } }
    local out, seen = {}, {}
    for i, name in ipairs(v.queue[key] or {}) do
        local p = ER:Cached("legend", name)
        out[#out + 1] = { name = name, pos = i, p = p and p[key], done = v.done[key][name] }
        seen[name] = true
    end
    for name, r in pairs(ER:CachedAll("legend")) do
        local p = r.d and r.d[key]
        if not seen[name] and p and (LG.Fraction(key, p) > 0) then
            out[#out + 1] = { name = name, p = p, done = v.done[key][name] }
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Ficha de progreso de un jugador (oficiales y GM): en qué misión va, qué le falta y gestión de la cola
-------------------------------------------------------------------------------
local info
local function buildInfo()
    info = K:Window("EternalReapersLegendInfo", 440, 470, "Progreso del legendario", "Interface\\Icons\\INV_Axe_113")
    info:SetFrameStrata("DIALOG")
    local b = info.content
    info.icon = K:Icon(b, 44)
    info.icon:SetPoint("TOPLEFT")
    info.name = K:Text(b, 16)
    info.name:SetPoint("TOPLEFT", info.icon, "TOPRIGHT", 10, -2)
    info.name:SetPoint("RIGHT")
    info.sub = K:Text(b, 11, COL.muted)
    info.sub:SetPoint("TOPLEFT", info.name, "BOTTOMLEFT", 0, -4)
    info.sub:SetPoint("RIGHT")
    info.bar = K:Bar(b, COL.goldL)
    info.bar:SetHeight(16)
    info.bar:SetPoint("TOPLEFT", info.icon, "BOTTOMLEFT", 0, -10)
    info.bar:SetPoint("RIGHT")
    info.now = K:Text(b, 13, COL.goldL)
    info.now:SetPoint("TOPLEFT", info.bar, "BOTTOMLEFT", 0, -10)
    info.now:SetPoint("RIGHT")
    info.steps = K:Text(b, 12)
    info.steps:SetPoint("TOPLEFT", info.now, "BOTTOMLEFT", 0, -8)
    info.steps:SetPoint("RIGHT")
    info.steps:SetJustifyV("TOP")
    info.steps:SetSpacing(3)
    info.seen = K:Text(b, 11, COL.muted)
    info.seen:SetPoint("BOTTOMLEFT", 0, 40)
    info.seen:SetPoint("RIGHT")
    info.up = K:Button(b, "Subir en la cola", 128, 26, "ghost")
    info.up:SetPoint("BOTTOMLEFT")
    info.down = K:Button(b, "Bajar", 80, 26, "ghost")
    info.down:SetPoint("LEFT", info.up, "RIGHT", 6, 0)
    info.done = K:Button(b, "Marcar conseguido", 140, 26, "primary")
    info.done:SetPoint("BOTTOMRIGHT")
    info.tell = K:Button(b, "Susurrar", 90, 26, "ghost")
    info.tell:SetPoint("RIGHT", info.done, "LEFT", -6, 0)
    info.up:OnClick(function() LG:Move(info.key, info.who, -1) end)
    info.down:OnClick(function() LG:Move(info.key, info.who, 1) end)
    info.tell:OnClick(function() ChatFrame_SendTell(info.who) end)
    info.done:OnClick(function()
        local L = LG.LIST[info.key]
        ER:Confirm("¿Marcar que " .. info.who .. " ya tiene " .. L.name .. "?", function()
            ER:Append("lg.done", { legend = info.key, name = info.who })
        end, "Sí, lo tiene")
    end)
end

-- mueve a alguien en la cola (si no estaba, entra al final)
function LG:Move(key, name, d)
    local v = ER:View("lg")
    local order = {}
    for _, n in ipairs(v and v.queue[key] or {}) do order[#order + 1] = n end
    local at
    for i, n in ipairs(order) do if n == name then at = i end end
    if not at then order[#order + 1] = name; at = #order end
    local to = math.max(1, math.min(#order, at + d))
    table.remove(order, at)
    table.insert(order, to, name)
    ER:Append("lg.queue", { legend = key, order = order })
end

function LG:FillInfo()
    if not info or not info:IsShown() then return end
    local key, name = info.key, info.who
    local L = LG.LIST[key]
    local v = ER:View("lg") or { queue = { sm = {}, val = {} }, done = { sm = {}, val = {} } }
    local all, t = ER:Cached("legend", name)
    local p = all and all[key]
    local pos
    for i, n in ipairs(v.queue[key] or {}) do if n == name then pos = i end end
    local done = v.done[key][name]
    info.title:SetText(L.name)
    info.icon:SetItem(L.item)
    info.name:SetText(U.Colored(name))
    info.sub:SetText((pos and ("Puesto " .. pos .. " de " .. #v.queue[key] .. " en la cola") or "No está en la cola") ..
        (done and (" · |cfff2a33bconseguido el " .. U.Date(done) .. "|r") or ""))
    local fr = (done or (p and p.has)) and 1 or LG.Fraction(key, p)
    info.bar:Set(fr, 1, math.floor(fr * 100) .. "%")
    local lines = {}
    if not p then
        info.now:SetText(done and "Ya lo tiene." or "Todavía no ha publicado su progreso.")
        lines[1] = "|cff94a0a8El progreso lo envía su propio addon al conectarse y al entregar misiones. Si no lo lleva instalado o no se ha conectado, aquí no sale nada.|r"
    elseif key == "sm" then
        local cur = p.step + 1
        if p.has or done or cur > #L.steps then info.now:SetText("Ya tiene Agonía de Sombras.")
        else
            local st = L.steps[cur]
            info.now:SetText("Misión " .. cur .. " de " .. #L.steps .. ": " .. st.text .. (st.shards and (" · " .. p.shards .. "/" .. st.shards) or ""))
        end
        for i, st in ipairs(L.steps) do
            local mark
            if p.has or i <= p.step then mark = "|cff5cd673[hecho]|r"
            elseif i == cur then mark = ER.HEX.goldL .. "[ahora]|r"
            else mark = "|cff5a6470[  ]|r" end
            lines[#lines + 1] = mark .. "  " .. i .. ". " .. st.text
        end
        lines[#lines + 1] = ""
        lines[#lines + 1] = "Esquirlas de escarcha de las Sombras en sus bolsas: " .. (p.shards or 0)
    else
        info.now:SetText((p.has or done) and "Ya tiene Val'anyr." or ("Fragmentos: " .. (p.frags or 0) .. " de 30"))
        lines[1] = "Los fragmentos caen en Ulduar (25) y se cuentan solos desde sus bolsas."
    end
    info.steps:SetText(table.concat(lines, "\n"))
    info.seen:SetText(t and ("Actualizado " .. U.Ago(t)) or "")
    local isOff = ER.Perm:IsOfficer()
    for _, b in ipairs({ info.up, info.down, info.done }) do if isOff then b:Show() else b:Hide() end end
    info.up:SetEnabled(pos ~= 1)
    info.down:SetEnabled(pos ~= nil and pos < #v.queue[key])
    info.done:SetEnabled(not done)
end

function LG:ShowInfo(key, name)
    if not info then buildInfo() end
    info.key, info.who = key, name
    info:Show()
    info:Raise()
    LG:FillInfo()
end
ER:On("ER_DATA", function() LG:FillInfo() end)

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "legends", section = "guild", order = 5, title = "Legendarios", icon = "Interface\\Icons\\INV_Axe_113",
    subtitle = "Quién va a por Agonía de Sombras y Val'anyr, en qué orden y por dónde va cada uno.",
    slash = { "legendarios", "leyendas" },
})

-- Tarjeta «Mi camino»: en qué paso estás y la lista de todos
local function myCard(parent, key)
    local L = LG.LIST[key]
    local c = K:Card(parent, "Mi camino: " .. L.name, L.icon)
    c.key = key
    c.icon = K:Icon(c.body, 48)
    c.icon:SetPoint("TOPLEFT")
    c.icon:SetItem(L.item)
    c.now = K:Text(c.body, 14, COL.goldL)
    c.now:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, -2)
    c.now:SetPoint("RIGHT")
    c.sub = K:Text(c.body, 12)
    c.sub:SetPoint("TOPLEFT", c.now, "BOTTOMLEFT", 0, -4)
    c.sub:SetPoint("RIGHT")
    c.bar = K:Bar(c.body, COL.goldL)
    c.bar:SetHeight(16)
    c.bar:SetPoint("TOPLEFT", c.icon, "BOTTOMLEFT", 0, -8)
    c.bar:SetPoint("RIGHT")
    c.steps = K:Text(c.body, 12)
    c.steps:SetPoint("TOPLEFT", c.bar, "BOTTOMLEFT", 0, -8)
    c.steps:SetPoint("RIGHT")
    c.steps:SetJustifyV("TOP")
    c.steps:SetSpacing(3)
    return c
end

local function fillMine(c, p)
    local L = LG.LIST[c.key]
    local fr = LG.Fraction(c.key, p)
    c.bar:Set(fr, 1, math.floor(fr * 100) .. "%")
    local lines = {}
    if c.key == "sm" then
        local cur = p.step + 1
        if p.has or cur > #L.steps then
            c.now:SetText("¡Ya tienes Agonía de Sombras!")
            c.sub:SetText("")
        else
            local st = L.steps[cur]
            c.now:SetText("Misión " .. cur .. " de " .. #L.steps .. ": " .. st.text)
            c.sub:SetText(st.shards and ("Llevas " .. p.shards .. " de " .. st.shards .. " esquirlas en las bolsas") or
                (cur == 1 and "Empieza con el Alto Señor Darion Mograine en la Ciudadela." or "Sigue la cadena en la Ciudadela de la Corona de Hielo."))
        end
        for i, st in ipairs(L.steps) do
            local mark
            if p.has or i <= p.step then mark = "|cff5cd673[hecho]|r"
            elseif i == cur then mark = ER.HEX.goldL .. "[ahora]|r"
            else mark = "|cff5a6470[  ]|r" end
            lines[#lines + 1] = mark .. "  " .. i .. ". " .. st.text
        end
    else
        if p.has then
            c.now:SetText("¡Ya tienes Val'anyr!")
            c.sub:SetText("")
        else
            c.now:SetText("Fragmentos de Val'anyr: " .. (p.frags or 0) .. " de 30")
            c.sub:SetText("Caen en Ulduar (25). Con 30 se forja el martillo.")
        end
        lines[1] = "Los fragmentos se cuentan solos desde tus bolsas."
    end
    c.steps:SetText(table.concat(lines, "\n"))
end

local function legendCard(parent, key)
    local L = LG.LIST[key]
    local c = K:Card(parent, L.name, L.icon)
    c.key = key
    c.table = K:Table(c.body, {
        { key = "pos", title = "#", width = 30, align = "RIGHT", text = function(r) return r.pos or "" end, sort = function(r) return r.pos or 99 end },
        { key = "name", title = "Jugador", width = 120, text = function(r) return U.Colored(r.name) end },
        { key = "prog", title = "Progreso", weight = 1, text = function(r)
            if r.done then return "|cfff2a33bConseguido " .. U.Date(r.done) .. "|r" end
            return LG.Text(key, r.p) end },
        { key = "pct", title = "%", width = 44, align = "RIGHT", text = function(r) return math.floor(LG.Fraction(key, r.p) * 100) .. "%" end,
          sort = function(r) return LG.Fraction(key, r.p) end },
    }, { sortKey = "pos", rowH = 24, empty = "Nadie en la cola. Los oficiales eligen el orden en Mando.",
         onClick = function(r) if ER.Perm:IsOfficer() then LG:ShowInfo(key, r.name) end end,
         tip = function(r) if ER.Perm:IsOfficer() then return { r.name, "Clic: ver cómo va con las misiones" } end end })
    c.table:SetPoint("TOPLEFT", 0, 0)
    c.table:SetPoint("BOTTOMRIGHT")
    return c
end

function page:build(f)
    self.mySm = myCard(f, "sm")
    self.mySm:SetPoint("TOPLEFT")
    self.mySm:SetPoint("RIGHT", f, "CENTER", -6, 0)
    self.mySm:SetHeight(282)
    self.myVal = myCard(f, "val")
    self.myVal:SetPoint("TOPLEFT", f, "TOP", 6, 0)
    self.myVal:SetPoint("RIGHT")
    self.myVal:SetHeight(282)
    self.sm = legendCard(f, "sm")
    self.sm:SetPoint("TOPLEFT", self.mySm, "BOTTOMLEFT", 0, -10)
    self.sm:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 0)
    self.val = legendCard(f, "val")
    self.val:SetPoint("TOPLEFT", self.myVal, "BOTTOMLEFT", 0, -10)
    self.val:SetPoint("BOTTOMRIGHT")
    if QueryQuestsCompleted then QueryQuestsCompleted() end
end

function page:refresh()
    local mine = LG:MyProgress()
    fillMine(self.mySm, mine.sm)
    fillMine(self.myVal, mine.val)
    for _, c in ipairs({ self.sm, self.val }) do
        c.title:SetText("Cola: " .. LG.LIST[c.key].name)
        c.table:SetRows(LG:Candidates(c.key))
    end
end
