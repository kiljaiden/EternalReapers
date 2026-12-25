if EternalReapersLite.reposo then return end --[[
    Modules/Loot/LootData.lua - consultas sobre la base de objetos de las bandas (Data/Raids.lua, Data/Items.lua).
      ER.LootData:Raids() ; :Raid(key) ; :Boss(raidKey, bossKey) ; :Items(raidKey, bossKey?, modo?) -> { id... }
      :Modes(raidKey) -> { "10N", "25N", "10H", "25H" } ; :Where(itemId) -> raidKey, bossKey, modo
      :BossByNpc(npcId) -> raid, boss ; :CurrentRaid() -> raid según la zona
]]
local ER = EternalReapers

local LD = {}
ER.LootData = LD

local where, byNpc

local function index()
    if where then return end
    where, byNpc = {}, {}
    for _, r in ipairs(ER.Data.Raids or {}) do
        for _, b in ipairs(r.bosses) do
            for _, npc in ipairs(b.npcIds or {}) do byNpc[npc] = { r, b } end
            local modes = ER.Data.Loot and ER.Data.Loot[r.key] and ER.Data.Loot[r.key][b.key]
            for mode, ids in pairs(modes or {}) do
                for _, id in ipairs(ids) do
                    if not where[id] then where[id] = { r.key, b.key, mode } end
                end
            end
        end
    end
end

function LD:Raids() return ER.Data.Raids or {} end

function LD:Raid(key)
    for _, r in ipairs(ER.Data.Raids or {}) do if r.key == key then return r end end
end

function LD:Boss(raidKey, bossKey)
    local r = self:Raid(raidKey)
    if not r then return end
    for _, b in ipairs(r.bosses) do if b.key == bossKey then return b end end
end

function LD:Modes(raidKey)
    local r = self:Raid(raidKey)
    local out = {}
    if not r then return out end
    for _, s in ipairs(r.sizes or { 10, 25 }) do
        out[#out + 1] = s .. "N"
        if r.heroic then out[#out + 1] = s .. "H" end
    end
    return out
end

function LD.ModeText(mode)
    if not mode then return "" end
    local size, d = mode:match("^(%d+)(%a)$")
    return (size or "") .. (d == "H" and " heroico" or "")
end

-- Objetos de una banda (y jefe) en un modo; sin modo: todos los modos sin repetir.
function LD:Items(raidKey, bossKey, mode)
    local loot = ER.Data.Loot and ER.Data.Loot[raidKey]
    local out, seen = {}, {}
    if not loot then return out end
    local r = self:Raid(raidKey)
    for _, b in ipairs(r and r.bosses or {}) do
        if not bossKey or b.key == bossKey then
            local modes = loot[b.key] or {}
            local list = mode and { modes[mode] } or { modes["10N"], modes["25N"], modes["10H"], modes["25H"] }
            for _, ids in pairs(list) do
                for _, id in ipairs(ids or {}) do
                    if not seen[id] then seen[id] = true out[#out + 1] = id end
                end
            end
        end
    end
    return out
end

function LD:Where(itemId)
    index()
    local w = where[itemId]
    if w then return w[1], w[2], w[3] end
end

function LD:BossByNpc(npcId)
    index()
    local x = byNpc[npcId]
    if x then return x[1], x[2] end
end

local ZONES = {
    ["Naxxramas"] = "NAXX", ["El Sagrario Obsidiana"] = "OS", ["The Obsidian Sanctum"] = "OS",
    ["El Ojo de la Eternidad"] = "EOE", ["The Eye of Eternity"] = "EOE", ["La Cámara de Archavon"] = "VOA",
    ["Vault of Archavon"] = "VOA", ["Ulduar"] = "ULD", ["Prueba del Cruzado"] = "TOC", ["Trial of the Crusader"] = "TOC",
    ["Guarida de Onyxia"] = "ONY", ["Onyxia's Lair"] = "ONY", ["Ciudadela de la Corona de Hielo"] = "ICC",
    ["Icecrown Citadel"] = "ICC", ["El Sagrario Rubí"] = "RS", ["The Ruby Sanctum"] = "RS",
}
LD.ZONES = ZONES

function LD:CurrentRaid()
    local zone = GetRealZoneText and GetRealZoneText() or ""
    local key = ZONES[zone]
    if not key then return nil end
    local _, _, diff, _, maxPlayers = GetInstanceInfo()
    -- 3.3.5: dificultad 1 = 10N, 2 = 25N, 3 = 10H, 4 = 25H
    local mode = ({ "10N", "25N", "10H", "25H" })[diff or 0]
    if not mode and maxPlayers then mode = maxPlayers .. "N" end
    return key, mode
end

-- npcId desde el GUID de 3.3.5: 0xF130 + 6 dígitos hex del id
function LD.NpcId(guid)
    if not guid then return nil end
    return tonumber(guid:sub(9, 12), 16)
end
