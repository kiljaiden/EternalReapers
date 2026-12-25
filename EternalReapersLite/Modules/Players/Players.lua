if EternalReapersLite.reposo then return end --[[
    Modules/Players/Players.lua - página «Jugadores» con la ficha a la derecha, y la ficha propia que cada uno
    publica (equipo, talentos, nivel de objeto, bloqueos de banda).
      ER.Players:Main(nombre) ; :Alts(nombre) ; :Title(nombre) -> título que lleva ; :Display(nombre) -> con título
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local PL = ER.PlayersLogic

local P = {}
ER.Players = P

ER:Reducer("pl", PL.New({
    onLink = function(alt, main)
        local ec = ER:View("ec")
        if ec then ER.EC.reducer.mergeAlt(ec, alt, main) end
    end,
}))
ER:Rule("pl.profile", LV.MEMBER, function(e)
    local p = e.p
    if p.bio and (type(p.bio) ~= "string" or #p.bio > 5000) then return false, "crónica demasiado larga" end
    return true
end)
ER:Rule("pl.alt", LV.MEMBER)
ER:Rule("pl.altok", LV.MEMBER)
ER:Rule("pl.altset", LV.OFFICER)
ER:Rule("pl.title", LV.OFFICER)
ER:Rule("pl.titledel", LV.OFFICER)
ER:Rule("pl.titlegive", LV.OFFICER)
ER:Rule("pl.titleuse", LV.MEMBER)

local function view() return ER:View("pl") or { profiles = {}, mainOf = {}, altsOf = {}, titles = {}, owners = {}, wearing = {}, claims = {}, oks = {} } end

function P:Main(name) return view().mainOf[name] or name end
function P:Alts(name) return view().altsOf[self:Main(name)] or {} end
function P:Profile(name) return view().profiles[name] or {} end
function P:Title(name)
    local v = view()
    local id = v.wearing[name]
    return id and v.titles[id]
end
function P:Display(name, colored)
    local n = colored and U.Colored(name) or name
    local t = self:Title(name)
    if not t then return n end
    local c = t.color or "f2d16b"
    return (PL.Titled(t, "|r" .. n .. "|cff" .. c)):gsub("^", "|cff" .. c) .. "|r"
end
function P:TitlesOf(name)
    local v, out = view(), {}
    for id, owners in pairs(v.owners) do
        if owners[name] and v.titles[id] then out[#out + 1] = v.titles[id] end
    end
    table.sort(out, function(a, b) return (a.name or "") < (b.name or "") end)
    return out
end

-------------------------------------------------------------------------------
-- Mi ficha: equipo, talentos y bloqueos (se publica sola)
-------------------------------------------------------------------------------
local SLOTS = { 1, 2, 3, 15, 5, 9, 10, 6, 7, 8, 11, 12, 13, 14, 16, 17, 18 }
P.SLOTS = SLOTS
local SLOT_NAME = { [1] = "Cabeza", [2] = "Cuello", [3] = "Hombros", [15] = "Espalda", [5] = "Pecho", [9] = "Muñecas",
    [10] = "Manos", [6] = "Cintura", [7] = "Piernas", [8] = "Pies", [11] = "Dedo", [12] = "Dedo", [13] = "Abalorio",
    [14] = "Abalorio", [16] = "Mano derecha", [17] = "Mano izquierda", [18] = "A distancia" }
P.SLOT_NAME = SLOT_NAME

local ROLE_BY_TREE = {
    WARRIOR = { "DPS", "DPS", "TANK" }, PALADIN = { "HEAL", "TANK", "DPS" }, HUNTER = { "DPS", "DPS", "DPS" },
    ROGUE = { "DPS", "DPS", "DPS" }, PRIEST = { "HEAL", "HEAL", "DPS" }, DEATHKNIGHT = { "TANK", "DPS", "DPS" },
    SHAMAN = { "DPS", "DPS", "HEAL" }, MAGE = { "DPS", "DPS", "DPS" }, WARLOCK = { "DPS", "DPS", "DPS" },
    DRUID = { "DPS", "DPS", "HEAL" },
}
P.ROLE_TEXT = { TANK = "Tanque", HEAL = "Sanador", DPS = "Daño" }
P.ROLE_ICON = { TANK = "Interface\\Icons\\Ability_Defend", HEAL = "Interface\\Icons\\Spell_Holy_FlashHeal",
    DPS = "Interface\\Icons\\Ability_DualWield" }

function P:MySheet()
    local gear, sum, n = {}, 0, 0
    for _, s in ipairs(SLOTS) do
        local link = GetInventoryItemLink("player", s)
        if link then
            gear[s] = link:match("item:([%-%d:]+)")
            local _, _, _, ilvl = GetItemInfo(link)
            if ilvl and s ~= 4 then sum, n = sum + ilvl, n + 1 end
        end
    end
    local trees, best, bestPts = {}, 1, -1
    for i = 1, 3 do
        local name, icon, pts = GetTalentTabInfo(i)
        trees[i] = { name = name, icon = icon, pts = pts or 0 }
        if (pts or 0) > bestPts then best, bestPts = i, pts or 0 end
    end
    local _, classFile = UnitClass("player")
    local role = ROLE_BY_TREE[classFile] and ROLE_BY_TREE[classFile][best] or "DPS"
    -- druida feral con talentos de oso: lo decide el jugador en su perfil; aquí daño por defecto
    local prof = {}
    -- abrir las cabeceras plegadas de la ventana de habilidades (si no, las profesiones no salen)
    for i = GetNumSkillLines(), 1, -1 do
        local _, header, expanded = GetSkillLineInfo(i)
        if header and not expanded then ExpandSkillHeader(i) end
    end
    for i = 1, GetNumSkillLines() do
        local name, header, _, rank, _, _, max, abandonable = GetSkillLineInfo(i)
        -- las profesiones principales se pueden abandonar; las secundarias se reconocen por el nombre
        if name and not header and max and max >= 75 and (abandonable or (ER.Market and ER.Market.IsProfession(name))) then
            prof[#prof + 1] = { name = name, rank = rank, max = max }
        end
    end
    return { gear = gear, ilvl = n > 0 and math.floor(sum / n + 0.5) or 0, trees = trees, spec = best,
             role = role, level = UnitLevel("player"), prof = prof }
end

function P:MyLocks()
    local out = {}
    for i = 1, GetNumSavedInstances() do
        local name, id, reset, diff, locked, _, _, isRaid, maxPlayers = GetSavedInstanceInfo(i)
        if locked and isRaid then
            out[#out + 1] = { name = name, id = id, until_ = time() + (reset or 0), diff = diff, size = maxPlayers }
        end
    end
    return out
end

local function publishSheet()
    if not ER.guild then return end
    ER:Publish("sheet", P:MySheet())
end
local function publishLocks()
    if not ER.guild then return end
    ER:Publish("locks", { list = P:MyLocks() })
end
ER:On("ER_GUILD_READY", function()
    ER:After(15, function() publishSheet() RequestRaidInfo() end)
end)
ER:On("PLAYER_EQUIPMENT_CHANGED", function() ER:Debounce("sheet", 20, publishSheet) end)
ER:On("CHARACTER_POINTS_CHANGED", function() ER:Debounce("sheet", 20, publishSheet) end)
ER:On("SKILL_LINES_CHANGED", function() ER:Debounce("sheet", 20, publishSheet) end)
ER:On("UPDATE_INSTANCE_INFO", function() ER:Debounce("locks", 3, publishLocks) end)

-------------------------------------------------------------------------------
-- Tooltip: EC y título de los miembros al pasar el ratón
GameTooltip:HookScript("OnTooltipSetUnit", function(tt)
    if not ER.ledger then return end
    local _, unit = tt:GetUnit()
    if not unit or not UnitIsPlayer(unit) then return end
    local name = U.Name(UnitName(unit))
    if not ER.Roster:Get(name) then return end
    local t = P:Title(name)
    local b = ER.EC:Balance(name)
    tt:AddLine(ER.HEX.cyan .. "Eternal Reapers:|r " .. ER.HEX.goldL .. U.Num(b.net) .. " EC|r" ..
        (t and ("  |cff" .. (t.color or "f2d16b") .. (t.name or "") .. "|r") or ""))
end)
