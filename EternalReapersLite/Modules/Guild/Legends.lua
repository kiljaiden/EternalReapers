if EternalReapersLite.reposo then return end --[[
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
