if EternalReapersLite.reposo then return end --[[
    Eternal Reapers Lite - Puesta.lua: ponerse al día antes de escribir.
    Cada entrada del registro lleva el número de su autor. Si este personaje usó antes el addon completo u otro
    ordenador, la Lite no sabe por qué número iba; escribir a ciegas repetiría números y cada miembro vería una cosa
    distinta. Por eso no se escribe nada hasta oír a un compañero. ER.listo = ya se puede.
]]
local ER = EternalReapers
local U = ER.U
local S = ER.Sync

ER.listo, ER.fichas = false, false
local ESPERA = "todavía te estás poniendo al día con la hermandad. Hace falta que haya algún compañero con el addon conectado; prueba en un momento."

local function estricto() return EternalReapersLite.completo or not ER.guild.puesto end

local function Listo()
    if ER.listo or not ER.ledger then return end
    ER.listo = true
    ER.guild.puesto = true
    ER:Fire("ER_DATA", { ms = true })
end

-- Hasta estar listo, el saludo dice saber una entrada menos de las que sabe: quien la tenga contesta con ella (y con
-- todo lo que falte). Así se distingue «voy al día» de «no hay nadie».
local saludo = S.Hello
function S:Hello()
    if ER.listo or not ER.ledger or not ER.Roster.ready then return saludo(self) end
    local st = ER.ledger.store
    local h = {}
    for autor, n in pairs(st.heads) do h[autor] = n end
    local ultima = st.ledger[st.order[#st.order] or ""]
    local autor = h[U.Me()] and U.Me() or (ultima and ultima.a)
    if autor then h[autor] = h[autor] - 1 end
    ER:Send("HI", { ep = st.epoch, h = h, n = #st.order }, "GUILD", nil, "BULK")
    S.last = time()
end

-- Tras la última respuesta se espera un poco: lo que falta llega en varios trozos
local function oido() if not ER.listo then ER:Debounce("puesta", 15, Listo) end end

local oyentes = ER.oyentes
local LE, SE, HI, PA = oyentes.LE, oyentes.SE, oyentes.HI, oyentes.PA
-- por susurro es una respuesta al saludo; por la hermandad es solo una novedad y no dice si me falta algo
ER:OnMessage("LE", function(p, quien, canal) LE(p, quien, canal) if canal == "WHISPER" then oido() end end)
ER:OnMessage("SE", function(p, quien, canal) SE(p, quien, canal) oido() end)
ER:OnMessage("HI", function(p, quien, canal)
    HI(p, quien, canal)
    if ER.listo or not ER.ledger or type(p) ~= "table" or type(p.h) ~= "table" or p.ep ~= ER.ledger.store.epoch then return end
    local _, falta = ER.ledger:Diff(p.h)
    if not next(falta) then oido() end
end)

ER:On("ER_ROSTER_READY", function()
    ER:After(60, function() if ER.ledger and not estricto() then Listo() end end)
    ER:Every(60, function(h) if ER.listo then h:Cancel() else S:Hello() end end)
end)

local escribir = ER.Append
function ER:Append(tipo, datos, revierte)
    if ER.ledger and not ER.listo then
        if tipo ~= "ms.claim" and tipo ~= "lt.delivered" then ER:Alert("Un momento: " .. ESPERA) end
        return nil, ESPERA
    end
    return escribir(self, tipo, datos, revierte)
end

-------------------------------------------------------------------------------
-- Misiones: recuperar por dónde iba si venía del completo (cada uno publica su progreso y los demás lo guardan).
-- Nunca se da por terminado un paso con datos de otro: como mucho se vuelve al último paso empezado.
-------------------------------------------------------------------------------
function ER.Recuperar(prog)
    if type(prog) ~= "table" or not ER.char or not ER.ledger then return end
    for id, x in pairs(prog) do
        local m = ER.Missions:Get(id)
        if m and type(x) == "table" and type(x[1]) == "number" then
            local s = ER.Missions.State(m)
            local paso = math.min(x[1], #m.steps)
            if paso > s.step then
                s.step = paso
                ER.Missions:StartStep(m, s)
                s.n = math.max(0, math.min(tonumber(x[2]) or 0, (m.steps[paso].goal or 1) - 1))
            end
        end
    end
end
-- Las que el registro ya da por reclamadas están hechas
local function cobradas()
    if not ER.char or not ER.ledger then return end
    for _, m in ipairs(ER.Missions:All()) do
        if ER.Missions:Claim(m.id) then
            local s = ER.Missions.State(m)
            s.step, s.claimed = #m.steps + 1, true
        end
    end
end

ER:OnMessage("PA", function(lista, quien, canal)
    for _, r in ipairs(type(lista) == "table" and lista or {}) do
        if type(r) == "table" and r.k == "msprog" and r.n == U.Me() then ER.Recuperar(r.d) end
    end
    PA(lista, quien, canal)
end)
ER:On("ER_GUILD_READY", function()
    ER.Recuperar((ER:Cached("msprog", U.Me())))
    ER:After(100, function() cobradas() ER.fichas = true ER:Fire("ER_DATA", { ms = true }) end)
end)
