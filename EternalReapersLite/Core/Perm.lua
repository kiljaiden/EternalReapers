if EternalReapersLite.reposo then return end --[[
    Core/Perm.lua - quién puede escribir cada tipo de entrada del registro.
    Niveles: 0 fuera de la hermandad · 1 miembro · 2 consejo · 3 oficial · 4 líder.
    El nivel sale del rango en el listado y de los ajustes de la hermandad (vista "gd": officerRank, councilRank,
    council). Se valida SIEMPRE en quien recibe la entrada.

      ER:Rule(tipo, nivel, comprobar?)   comprobar(e, nivelAutor) -> ok, motivo
      ER.Perm:Level(nombre) ; :IsOfficer(nombre?) ; :IsCouncil(nombre?) ; :IsLeader(nombre?)
]]
local ER = EternalReapers
local U = ER.U

local P = { LEVEL = { OUT = 0, MEMBER = 1, COUNCIL = 2, OFFICER = 3, LEADER = 4 } }
ER.Perm = P
local LV = P.LEVEL
P.rules = {}

function ER:Rule(kind, level, check)
    P.rules[kind] = { level = level, check = check }
end

local function config()
    local gd = ER.View and ER:View("gd")
    return gd and gd.config or {}
end

function P:Level(name)
    name = U.Name(name or U.Me())
    local m = ER.Roster:Get(name)
    if not m then return LV.OUT end
    local cfg = config()
    local ri = m.rankIndex or 99
    if ri == 0 then return LV.LEADER end
    if ri <= (cfg.officerRank or 1) then return LV.OFFICER end
    if (cfg.council and cfg.council[name]) or ri <= (cfg.councilRank or 1) then return LV.COUNCIL end
    return LV.MEMBER
end

function P:IsOfficer(name) return self:Level(name) >= LV.OFFICER end
function P:IsCouncil(name) return self:Level(name) >= LV.COUNCIL end
function P:IsLeader(name) return self:Level(name) >= LV.LEADER end

-- Nivel que exige un tipo. Los «.undo» sin regla propia piden oficial; lo desconocido pide miembro.
function P:Required(kind)
    local r = self.rules[kind]
    if r then return r.level, r.check end
    if kind:match("%.undo$") then return LV.OFFICER end
    return LV.MEMBER
end

-- ¿Podía escribirlo? Tiene en cuenta el certificado de antiguos oficiales (vista gd.trust).
local function authorLevel(e)
    local lvl = P:Level(e.a)
    local gd = ER:View("gd")
    local tr = gd and gd.trust and gd.trust[e.a]
    if tr and e.t <= tr.t and tr.lvl > lvl then lvl = tr.lvl end
    return lvl
end
P.AuthorLevel = authorLevel

-- Validador del registro: e = entrada, via = quien nos la mandó (si no es el autor).
function P.Validate(e, via)
    if not ER.Roster.ready then return false, "sin listado" end
    local need, check = P:Required(e.k)
    local lvl = authorLevel(e)
    if lvl < LV.MEMBER then return false, "fuera de la hermandad" end
    if lvl < need then return false, "sin permiso" end
    -- lo que da o quita valor solo vale si llega de su autor o de un oficial
    if need >= LV.OFFICER and via and via ~= e.a and P:Level(via) < LV.OFFICER then
        return false, "reenvío no fiable"
    end
    if e.k:match("%.undo$") and e.r then
        local target = ER.ledger and ER.ledger:Get(e.r)
        -- un miembro solo puede deshacer lo suyo
        if lvl < LV.OFFICER and (not target or target.a ~= e.a) then return false, "deshacer ajeno" end
    end
    if check then
        local ok, err = check(e, lvl)
        if not ok then return false, err or "datos" end
    end
    return true
end
