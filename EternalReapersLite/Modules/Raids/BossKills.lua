if EternalReapersLite.reposo then return end --[[
    Modules/Raids/BossKills.lua - detecta la muerte de los jefes de banda (registro de combate) y avisa:
      ER_BOSS_KILL(raidKey, bossKey, mode)
    Los jefes de varios bichos (Jinetes, Asamblea, Príncipes, Gemelas...) cuentan cuando caen todos en 10 minutos.
    Batalla aérea y Valithria no mueren: se detectan por el texto del jefe al terminar.
]]
local ER = EternalReapers
local LD = ER.LootData

local dead = {}       -- [npcId] = GetTime()
local recent = {}     -- [raid:boss] = GetTime() (evita avisar dos veces)

local function fire(raid, boss)
    local key = raid.key .. ":" .. boss.key
    if recent[key] and GetTime() - recent[key] < 300 then return end
    recent[key] = GetTime()
    local _, mode = LD:CurrentRaid()
    ER:Fire("ER_BOSS_KILL", raid.key, boss.key, mode)
end

ER:On("COMBAT_LOG_EVENT_UNFILTERED", function(_, sub, _, _, _, dstGUID)
    if sub ~= "UNIT_DIED" then return end
    local npc = LD.NpcId(dstGUID)
    if not npc then return end
    local raid, boss = LD:BossByNpc(npc)
    if not raid then return end
    if boss.requireAll and #boss.npcIds > 1 then
        dead[npc] = GetTime()
        for _, id in ipairs(boss.npcIds) do
            if not dead[id] or GetTime() - dead[id] > 600 then return end
        end
    end
    fire(raid, boss)
end)

-- Encuentros sin muerte: se reconocen por lo que gritan al acabar (en español y en inglés).
local YELLS = {
    { raid = "ICC", boss = "gunship", text = { "No digáis que no os lo advertí", "Don't say I didn't warn ya" } },
    { raid = "ICC", boss = "valithria", text = { "Estoy renovada", "I am renewed" } },
}
ER:On("CHAT_MSG_MONSTER_YELL", function(msg)
    for _, y in ipairs(YELLS) do
        for _, t in ipairs(y.text) do
            if msg and msg:find(t, 1, true) then
                local raid = LD:Raid(y.raid)
                local boss = LD:Boss(y.raid, y.boss)
                if raid and boss then fire(raid, boss) end
            end
        end
    end
end)
