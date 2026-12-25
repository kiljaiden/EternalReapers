if EternalReapersLite.reposo then return end --[[
    Core/Roster.lua - copia del listado de la hermandad (se refresca agrupado cada 2 s como mucho).
      ER.Roster:Get(nombre) -> { name, rank, rankIndex, level, class, classFile, zone, note, officerNote, online, lastSeen }
      ER.Roster:List() ; ER.Roster.online ; ER.Roster.count ; ER.Roster.ready
    Eventos: ER_ROSTER (cada refresco), ER_ROSTER_READY (la primera vez con datos).
]]
local ER = EternalReapers
local U = ER.U

local R = { members = {}, count = 0, online = 0, ranks = {} }
ER.Roster = R

function R:Get(name)
    name = U.Name(name)
    return name and self.members[name]
end

function R:List()
    local out = {}
    for _, m in pairs(self.members) do out[#out + 1] = m end
    return out
end

function R:IsOnline(name)
    local m = self:Get(name)
    return m and m.online or false
end

function R:Index(name)
    name = U.Name(name)
    for i = 1, GetNumGuildMembers(true) do
        if U.Name((GetGuildRosterInfo(i))) == name then return i end
    end
end

-- Días desde la última conexión (0 si está conectado; nil si no se sabe).
function R:DaysAway(name)
    local m = self:Get(name)
    if not m then return nil end
    if m.online then return 0 end
    return m.away
end

function R:Scan()
    if not IsInGuild() then return end
    local members, online = {}, 0
    local n = GetNumGuildMembers(true)
    for i = 1, n do
        local name, rank, rankIndex, level, class, zone, note, officerNote, isOnline, status, classFile = GetGuildRosterInfo(i)
        name = U.Name(name)
        if name then
            local away
            if not isOnline and GetGuildRosterLastOnline then
                local y, mo, d = GetGuildRosterLastOnline(i)
                if y then away = (y or 0) * 365 + (mo or 0) * 30 + (d or 0) end
            end
            members[name] = {
                name = name, rank = rank, rankIndex = rankIndex, level = level, class = class, classFile = classFile,
                zone = zone, note = note, officerNote = officerNote, online = isOnline and true or false,
                status = status, away = away, index = i,
            }
            if isOnline then online = online + 1 end
        end
    end
    local ranks = {}
    for i = 1, GuildControlGetNumRanks() do ranks[i - 1] = GuildControlGetRankName(i) end
    self.members, self.count, self.online, self.ranks = members, n, online, ranks
    ER:Fire("ER_ROSTER")
    if not self.ready and n > 0 then
        self.ready = true
        ER:Fire("ER_ROSTER_READY")
    end
end

ER:On("ER_GUILD_READY", function()
    if not GetGuildRosterShowOffline() then SetGuildRosterShowOffline(true) end
    GuildRoster()
    ER:Every(60, function() if IsInGuild() then GuildRoster() end end)
end)

ER:On("GUILD_ROSTER_UPDATE", function()
    ER:Debounce("roster", 2, function() R:Scan() end)
end)
