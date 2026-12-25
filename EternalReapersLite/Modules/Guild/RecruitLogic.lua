if EternalReapersLite.reposo then return end --[[
    Modules/Guild/RecruitLogic.lua - lógica pura del reclutamiento (sin API de WoW, probada en tests/run.lua).
      RL.Parse(texto)              -> { role, gs, spec, cls, wantsInv, interested }   lo que se adivina de un susurro
      RL.Ad(cfg)                   -> anuncio de la hermandad (máximo 255 caracteres)
      RL.New()                     -> reductor "rc"
      RL.QUESTIONS                 -> preguntas de la entrevista por defecto
      RL.Judge(respuestas, req)    -> ok, motivos, info     ¿cumple los requisitos? (GS mínimo, rol que falta, palabras)
      RL.RAIDS / RL.Missing(size, have, plan) / RL.LFM(cfg) / RL.LFMCheck(info, missing, minGS)   anuncio LFM de banda
    Registro "rc":
      rc.needs  { roles = {TANK,HEAL,DPS = n}, classes = "texto", note, open }   oficial: qué buscamos
      rc.cand   { name, role?, cls?, gs?, note?, state?, qa? }                      oficial (o miembro: solo recomendar)
      rc.state  { name, state, note? }                                           oficial
      rc.del    { name }                                                         oficial
    Estados: nuevo, recomendado, hablado, invitado, dentro, descartado
]]
local RL = {}

local MAX_LEN = 255
RL.STATES = {
    nuevo = { text = "Nuevo", hex = "5ec8d8" },
    recomendado = { text = "Recomendado", hex = "f2d16b" },
    hablado = { text = "Hablado", hex = "c0c8cc" },
    invitado = { text = "Invitado", hex = "fab340" },
    dentro = { text = "Ya es miembro", hex = "5cd673" },
    descartado = { text = "Descartado", hex = "94a0a8" },
}
RL.STATE_ORDER = { "nuevo", "recomendado", "hablado", "invitado", "dentro", "descartado" }

local function plain(s)
    s = tostring(s or ""):lower()
    for from, to in pairs({ ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ñ"] = "n", ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u" }) do
        s = s:gsub(from, to)
    end
    return s
end
RL.Plain = plain

local ROLE_WORDS = {
    TANK = { "tank", "tanque", "tankeo", "prot", "proteccion", "oso", "blood tank" },
    HEAL = { "heal", "healer", "sanador", "sana", "curador", "cura", "holy", "sagrado", "disci", "disciplina", "resto", "restauracion" },
    DPS = { "dps", "dd", "damage", "dano", "retri", "fury", "furia", "armas", "arms", "sombras", "shadow", "elemental", "mejora",
            "enhance", "equilibrio", "balance", "moonkin", "feral", "escarcha", "frost", "profano", "unholy", "fuego", "fire",
            "arcano", "arcane", "asesinato", "combate", "sutileza", "punteria", "supervivencia", "bestias", "afliccion", "destruccion", "demonologia" },
}
local CLASS_WORDS = {
    WARRIOR = { "guerrero", "warrior", "warr" }, PALADIN = { "paladin", "pala", "pally" }, HUNTER = { "cazador", "hunter", "hunt", "cazadora" },
    ROGUE = { "picaro", "rogue", "pica" }, PRIEST = { "sacerdote", "priest", "sacer", "sacerdotisa" },
    DEATHKNIGHT = { "dk", "caballero de la muerte", "death knight" }, SHAMAN = { "chaman", "shaman", "chamana" },
    MAGE = { "mago", "maga", "mage" }, WARLOCK = { "brujo", "bruja", "warlock", "lock" }, DRUID = { "druida", "druid", "dudu" },
}
-- Palabras que dicen «me interesa la hermandad»
local INTEREST = { "hermandad", "guild", "hdd", "reclut", "unirme", "unir", "entrar", "info", "informacion", "plaza", "cupo", "requisitos", "recluta" }
local INVITE = { "inv", "invita", "invitame", "invite", "inviteme", "inv pls", "inv plz", "+1" }

local function find(t, w)
    return (" " .. t .. " "):find("[^%w]" .. w:gsub("([%+%-%.])", "%%%1"):gsub("%s", "%%s") .. "[^%w]")
end

function RL.Parse(text)
    local t = plain(text)
    local out = {}
    for num in t:gmatch("(%d%d%d%d)") do
        local n = tonumber(num)
        if n >= 2000 and n <= 7500 then out.gs = n break end
    end
    if not out.gs then
        local k = t:match("(%d[%.,]%d)%s*k")
        if k then out.gs = math.floor(tonumber((k:gsub(",", "."))) * 1000 + 0.5) end
    end
    local best
    for role, words in pairs(ROLE_WORDS) do
        for _, w in ipairs(words) do
            local pos = find(t, w)
            if pos and (not best or pos < best.pos) then best = { role = role, pos = pos, word = w } end
        end
    end
    if best then out.role, out.spec = best.role, best.word end
    for cls, words in pairs(CLASS_WORDS) do
        for _, w in ipairs(words) do if find(t, w) then out.cls = cls end end
    end
    for _, w in ipairs(INTEREST) do if t:find(w, 1, true) then out.interested = true end end
    for _, w in ipairs(INVITE) do if find(t, w) then out.wantsInv = true end end
    if out.wantsInv then out.interested = true end
    return out
end

local ROLE_TEXT = { TANK = "tanque", HEAL = "sanador", DPS = "DPS" }
local ROLE_PLURAL = { TANK = "tanques", HEAL = "sanadores", DPS = "DPS" }

-- cfg = { guild, roles = {TANK,HEAL,DPS}, classes, schedule, extra, keyword }
function RL.Ad(cfg)
    cfg = cfg or {}
    local parts = { "<" .. (cfg.guild or "Eternal Reapers") .. "> recluta" }
    local need = {}
    for _, r in ipairs({ "TANK", "HEAL", "DPS" }) do
        local n = (cfg.roles or {})[r] or 0
        if n > 0 then need[#need + 1] = n .. " " .. (n == 1 and ROLE_TEXT[r] or ROLE_PLURAL[r]) end
    end
    if #need > 0 then parts[#parts + 1] = table.concat(need, ", ") end
    if cfg.classes and cfg.classes ~= "" then parts[#parts + 1] = cfg.classes end
    if cfg.schedule and cfg.schedule ~= "" then parts[#parts + 1] = cfg.schedule end
    if cfg.extra and cfg.extra ~= "" then parts[#parts + 1] = cfg.extra end
    parts[#parts + 1] = "Susurra «" .. (cfg.keyword or "info") .. "» para más información"
    local msg = table.concat(parts, " · ")
    while #msg > MAX_LEN and #parts > 2 do
        table.remove(parts, #parts - 1)
        msg = table.concat(parts, " · ")
    end
    if #msg > MAX_LEN then msg = msg:sub(1, MAX_LEN) end
    return msg
end

-------------------------------------------------------------------------------
-- Entrevista automática
-------------------------------------------------------------------------------
RL.QUESTIONS = {
    "¿Qué clase y especialización juegas (y tu rol: tanque, sanador o DPS)?",
    "¿Qué GearScore tienes?",
    "¿Qué días y a qué hora sueles poder jugar?",
    "¿De dónde eres y cuántos años tienes?",
    "¿Has estado antes en alguna hermandad? ¿Por qué quieres entrar en esta?",
}

-- respuestas = { "texto", ... } ; req = { minGS = n, needs = {TANK,HEAL,DPS} (solo si onlyNeeded), onlyNeeded, banned = "palabra, palabra" }
function RL.Judge(answers, req)
    req = req or {}
    local all = table.concat(answers or {}, " ")
    local info = RL.Parse(all)
    local why = {}
    if (req.minGS or 0) > 0 then
        if not info.gs then why[#why + 1] = "no dijo su GearScore"
        elseif info.gs < req.minGS then why[#why + 1] = "GS " .. info.gs .. " (mínimo " .. req.minGS .. ")" end
    end
    if req.onlyNeeded then
        if not info.role then why[#why + 1] = "no dijo su rol"
        elseif ((req.needs or {})[info.role] or 0) <= 0 then why[#why + 1] = "no buscamos " .. (ROLE_PLURAL[info.role] or info.role) end
    end
    if req.banned and req.banned ~= "" then
        local t = plain(all)
        for w in plain(req.banned):gmatch("[^,]+") do
            w = w:gsub("^%s+", ""):gsub("%s+$", "")
            if w ~= "" and t:find(w, 1, true) then why[#why + 1] = "dijo «" .. w .. "»" end
        end
    end
    return #why == 0, why, info
end

-------------------------------------------------------------------------------
-- LFM de banda
-------------------------------------------------------------------------------
RL.RAIDS = {
    { key = "icc25h", text = "ICC 25 heroico", size = 25 }, { key = "icc25", text = "ICC 25", size = 25 },
    { key = "icc10h", text = "ICC 10 heroico", size = 10 }, { key = "icc10", text = "ICC 10", size = 10 },
    { key = "rs25", text = "SR 25", size = 25 }, { key = "rs10", text = "SR 10", size = 10 },
    { key = "toc25", text = "PdC 25", size = 25 }, { key = "toc10", text = "PdC 10", size = 10 },
    { key = "voa25", text = "Archavon 25", size = 25 }, { key = "voa10", text = "Archavon 10", size = 10 },
    { key = "uld25", text = "Ulduar 25", size = 25 }, { key = "uld10", text = "Ulduar 10", size = 10 },
    { key = "naxx25", text = "Naxx 25", size = 25 }, { key = "naxx10", text = "Naxx 10", size = 10 },
    { key = "ony25", text = "Onyxia 25", size = 25 }, { key = "ony10", text = "Onyxia 10", size = 10 },
}
RL.RAID_BY_KEY = {}
for _, r in ipairs(RL.RAIDS) do RL.RAID_BY_KEY[r.key] = r end
-- reparto habitual por tamaño
RL.PLAN = { [10] = { TANK = 2, HEAL = 3, DPS = 5 }, [25] = { TANK = 2, HEAL = 6, DPS = 17 } }

-- lo que falta: plan (o el habitual) menos lo que hay; have = { TANK = n, HEAL = n, DPS = n }
function RL.Missing(size, have, plan)
    plan = plan or RL.PLAN[size] or RL.PLAN[25]
    have = have or {}
    local out, total = {}, 0
    for _, r in ipairs({ "TANK", "HEAL", "DPS" }) do
        out[r] = math.max(0, (plan[r] or 0) - (have[r] or 0))
        total = total + out[r]
    end
    out.total = total
    return out
end

-- cfg = { raid = key, missing = {TANK,HEAL,DPS}, minGS, note, keyword }
function RL.LFM(cfg)
    local r = RL.RAID_BY_KEY[cfg.raid or ""] or RL.RAIDS[1]
    local parts = { "LFM " .. r.text }
    local need = {}
    for _, k in ipairs({ "TANK", "HEAL", "DPS" }) do
        local n = (cfg.missing or {})[k] or 0
        if n > 0 then need[#need + 1] = n .. " " .. (n == 1 and ROLE_TEXT[k] or ROLE_PLURAL[k]) end
    end
    parts[#parts + 1] = #need > 0 and ("faltan " .. table.concat(need, ", ")) or "últimas plazas"
    if (cfg.minGS or 0) > 0 then parts[#parts + 1] = "GS " .. cfg.minGS .. "+" end
    if cfg.note and cfg.note ~= "" then parts[#parts + 1] = cfg.note end
    parts[#parts + 1] = "susurra «" .. (cfg.keyword or "inv") .. "» con clase, rol y GS"
    local msg = table.concat(parts, " · ")
    while #msg > MAX_LEN and #parts > 3 do
        table.remove(parts, #parts - 1)
        msg = table.concat(parts, " · ")
    end
    if #msg > MAX_LEN then msg = msg:sub(1, MAX_LEN) end
    return msg
end

-- ¿entra en la banda? -> ok, motivo
function RL.LFMCheck(info, missing, minGS)
    if (minGS or 0) > 0 then
        if not info.gs then return false, "gs" end
        if info.gs < minGS then return false, "lowgs" end
    end
    if not info.role then return false, "role" end
    if ((missing or {})[info.role] or 0) <= 0 then return false, "full" end
    return true
end

function RL.New()
    local R = {}
    function R.reset(v) v.needs = { roles = { TANK = 0, HEAL = 0, DPS = 0 }, open = false }; v.cands = {} end
    function R.apply(v, e, isOfficer)
        local p, k = e.p or {}, e.k
        if k == "rc.needs" then
            local roles = {}
            for _, r in ipairs({ "TANK", "HEAL", "DPS" }) do roles[r] = math.max(0, math.floor(tonumber((p.roles or {})[r]) or 0)) end
            v.needs = { roles = roles, classes = p.classes, note = p.note, open = p.open and true or false, by = e.a, t = e.t }
        elseif k == "rc.cand" then
            if type(p.name) ~= "string" or p.name == "" then return end
            local c = v.cands[p.name]
            local officer = isOfficer and isOfficer(e.a)
            if not c then
                c = { name = p.name, t = e.t, by = e.a, state = officer and RL.STATES[p.state or ""] and p.state or (officer and "nuevo" or "recomendado") }
                v.cands[p.name] = c
            elseif not officer then
                return -- un miembro solo recomienda a alguien nuevo
            end
            for _, f in ipairs({ "role", "cls", "gs", "note" }) do if p[f] ~= nil then c[f] = p[f] end end
            if type(p.qa) == "table" then c.qa = p.qa end
            c.last = e.t
        elseif k == "rc.state" then
            local c = v.cands[p.name or ""]
            if c and RL.STATES[p.state or ""] then
                c.state, c.last = p.state, e.t
                if p.note then c.note = p.note end
            end
        elseif k == "rc.del" then
            v.cands[p.name or ""] = nil
        end
    end
    return R
end

if EternalReapers then EternalReapers.RecruitLogic = RL end
return RL
