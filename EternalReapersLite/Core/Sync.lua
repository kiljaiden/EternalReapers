if EternalReapersLite.reposo then return end --[[
    Core/Sync.lua - sincronía del registro por la hermandad.
      HI (GUILD)    hola: temporada y cabezas {autor = seq}
      CV (GUILD)    «yo me encargo de ponerle al día a X» (los demás se callan)
      RQ (WHISPER)  pido entradas { [autor] = desde }
      LE (GUILD/WHISPER) entradas
      SE (WHISPER)  temporada nueva completa (cuando el otro va por una temporada anterior)
    Las entradas nuevas salen al momento por GUILD. Al llegar a un HI, quien tiene más espera un poco al azar
    (oficiales antes) y, si nadie se le adelantó, manda lo que falta por susurro.
]]
local ER = EternalReapers

local S = { last = 0, status = "esperando", covering = {} }
ER.Sync = S

local BATCH = 25

local function sendEntries(list, channel, target)
    for i = 1, #list, BATCH do
        local chunk = {}
        for j = i, math.min(i + BATCH - 1, #list) do chunk[#chunk + 1] = list[j] end
        ER:Send("LE", chunk, channel, target, "BULK")
    end
end

function S:Broadcast(e)
    ER:Send("LE", { e }, "GUILD", nil, "NORMAL")
end

function S:Hello()
    if not ER.ledger or not ER.Roster.ready then return end
    local st = ER.ledger.store
    ER:Send("HI", { ep = st.epoch, h = st.heads, n = #st.order }, "GUILD", nil, "BULK")
    S.last = time()
end

local function ingest(entries, sender)
    if not ER.ledger or type(entries) ~= "table" then return end
    local acc, rej = ER.ledger:IngestBatch(entries, sender)
    if acc > 0 then
        S.status = "al día"
        S.lastIn = time()
    end
    if #rej > 0 then ER:Debug(sender, "rechazadas", #rej, rej[1].err) end
end

ER:OnMessage("LE", function(p, sender) ingest(p, sender) end)

ER:OnMessage("CV", function(p)
    if type(p) == "table" and p.to then
        local h = S.covering[p.to]
        if h then h:Cancel(); S.covering[p.to] = nil end
    end
end)

ER:OnMessage("HI", function(p, sender)
    if not ER.ledger or type(p) ~= "table" or type(p.h) ~= "table" then return end
    local st = ER.ledger.store
    if (p.ep or 0) > st.epoch then
        -- va por delante: pedir la temporada nueva entera
        ER:Send("RQ", { all = true }, "WHISPER", sender)
        return
    end
    if (p.ep or 0) < st.epoch then
        -- va por detrás: si soy oficial, le mando la temporada actual
        if ER.Perm:IsOfficer() then
            local list = ER.ledger:Recent(nil)
            local asc = {}
            for i = #list, 1, -1 do asc[#asc + 1] = list[i] end
            ER:Send("SE", { ep = st.epoch, e = asc }, "WHISPER", sender, "BULK")
        end
        return
    end
    local send, request = ER.ledger:Diff(p.h)
    if next(request) then ER:Send("RQ", { from = request }, "WHISPER", sender) end
    if next(send) then
        if S.covering[sender] then return end
        local delay = ER.Perm:IsOfficer() and (0.5 + math.random() * 2) or (3 + math.random() * 6)
        S.covering[sender] = ER:After(delay, function()
            S.covering[sender] = nil
            ER:Send("CV", { to = sender }, "GUILD")
            local list = {}
            for author, from in pairs(send) do
                for _, e in ipairs(ER.ledger:EntriesFrom(author, from)) do list[#list + 1] = e end
            end
            table.sort(list, ER.Ledger.Before)
            sendEntries(list, "WHISPER", sender)
        end)
    end
end)

ER:OnMessage("RQ", function(p, sender)
    if not ER.ledger or type(p) ~= "table" then return end
    local list = {}
    if p.all then
        local r = ER.ledger:Recent(nil)
        for i = #r, 1, -1 do list[#list + 1] = r[i] end
        ER:Send("SE", { ep = ER.ledger.store.epoch, e = list }, "WHISPER", sender, "BULK")
        return
    end
    for author, from in pairs(p.from or {}) do
        if type(from) == "number" then
            for _, e in ipairs(ER.ledger:EntriesFrom(author, from)) do list[#list + 1] = e end
        end
    end
    table.sort(list, ER.Ledger.Before)
    sendEntries(list, "WHISPER", sender)
end)

-- Temporada nueva: solo se acepta si trae el inicio de temporada firmado por el líder.
ER:OnMessage("SE", function(p, sender)
    if not ER.ledger or type(p) ~= "table" or type(p.e) ~= "table" then return end
    local st = ER.ledger.store
    if (p.ep or 0) <= st.epoch then
        if p.ep == st.epoch then ingest(p.e, sender) end
        return
    end
    local signed
    for _, e in ipairs(p.e) do
        if type(e) == "table" and e.k == "gd.season" and e.ep == p.ep and ER.Perm:Level(e.a) >= ER.Perm.LEVEL.LEADER then
            signed = true
        end
    end
    if not signed then return end
    local ok, backup = ER.ledger:StartEpoch(p.ep)
    if not ok then return end
    local acc = ER.ledger:IngestBatch(p.e, sender)
    if acc == 0 then ER.ledger:RestoreEpoch(backup) return end
    ER:Print("empieza una temporada nueva de la hermandad.")
end)

ER:On("ER_ROSTER_READY", function()
    ER:After(6 + math.random() * 6, function() S:Hello() end)
    ER:Every(600, function() S:Hello() end)
end)

function S:Peers()
    local n, now = 0, time()
    for _, info in pairs(ER.peers) do if now - info.t < 1800 then n = n + 1 end end
    return n
end
