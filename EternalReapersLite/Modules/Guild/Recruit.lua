if EternalReapersLite.reposo then return end --[[
    Modules/Guild/Recruit.lua - Reclutar.
      Todos ven qué busca la hermandad y pueden recomendar a alguien.
      LFM banda (todos): anuncia lo que le falta a tu banda y mete a quien cabe (Modules/Guild/LFM.lua).
      Los oficiales tienen dos modos:
        Manual      tú decides: escribes el anuncio, eliges canal y lo mandas; invitas y contestas con un clic.
        Automático  el addon anuncia cada X minutos en los canales elegidos (fuera de mazmorras y combate), contesta
                    solo a los susurros de interesados, los apunta como candidatos, les hace la entrevista por
                    susurro (preguntas y requisitos editables) y, según el resultado, les invita o te los deja.
      Los candidatos se comparten entre los oficiales por el registro (rc.*). Los ajustes del modo automático son de
      cada personaje (ER.char.recruit): solo anuncia quien lo enciende.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local RL = ER.RecruitLogic

local RC = {}
ER.Recruit = RC

local logic = RL.New()
ER:Reducer("rc", {
    reset = logic.reset,
    apply = function(v, e) logic.apply(v, e, function(n) return ER.Perm:IsOfficer(n) end) end,
})
ER:Rule("rc.needs", LV.OFFICER)
ER:Rule("rc.cand", LV.MEMBER)
ER:Rule("rc.state", LV.OFFICER)
ER:Rule("rc.del", LV.OFFICER)

local function view() return ER:View("rc") or { needs = { roles = { TANK = 0, HEAL = 0, DPS = 0 } }, cands = {} } end
function RC:Needs() return view().needs end
function RC:Cands() return view().cands end

local ROLE_TEXT = { TANK = "Tanque", HEAL = "Sanador", DPS = "DPS" }
RC.ROLE_TEXT = ROLE_TEXT
