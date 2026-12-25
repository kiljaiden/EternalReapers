if EternalReapersLite.reposo then return end --[[
    Core/Ledger.lua - registro de solo-añadir firmado por autor, con reproducción determinista.
    Lua puro (sin API del juego): se prueba con tests/run.lua.

    store (guardado): epoch, seq, ledger = { [id] = e }, order = { id... }, heads = { [autor] = seq }, archive = {}
    e = { id = "Autor:seq", a = "Autor", s = seq, t = tiempo, k = "ec.award", p = {...}, r = idRevertido?, ep = epoch }

    Reductores: L:Reducer("ec", { reset = function(view) end, apply = function(view, e, ledger) end })
    Un tipo que acaba en ".undo" con r = id revierte esa entrada (sirve para todos los prefijos).
]]
local Ledger = {}
Ledger.__index = Ledger

local function before(x, y)
    if x.t ~= y.t then return x.t < y.t end
    if x.a ~= y.a then return x.a < y.a end
    return x.s < y.s
end
Ledger.Before = before

local function prefixOf(kind) return type(kind) == "string" and kind:match("^([^%.]+)%.") end
Ledger.PrefixOf = prefixOf

local function isUndo(kind) return type(kind) == "string" and kind:match("%.undo$") ~= nil end
Ledger.IsUndo = isUndo

function Ledger.New(store, opts)
    opts = opts or {}
    store.epoch = store.epoch or 1
    store.seq = store.seq or 0
    store.ledger = store.ledger or {}
    store.order = store.order or {}
    store.heads = store.heads or {}
    store.archive = store.archive or {}
    return setmetatable({
        store = store, reducers = {}, views = {}, reverted = {},
        validator = opts.validator, first = opts.first, onApplied = opts.onApplied, onRebuilt = opts.onRebuilt,
        now = opts.now or time,
    }, Ledger)
end

function Ledger:Reducer(prefix, reducer, noReplay)
    self.reducers[prefix] = reducer
    local view = {}
    self.views[prefix] = view
    reducer.reset(view)
    if noReplay then return view end
    for _, id in ipairs(self.store.order) do
        local e = self.store.ledger[id]
        if e and not self.reverted[id] and not isUndo(e.k) and prefixOf(e.k) == prefix then
            reducer.apply(view, e, self)
        end
    end
    return view
end

function Ledger:View(prefix) return self.views[prefix] end
function Ledger:Get(id) return self.store.ledger[id] end
function Ledger:IsReverted(id) return self.reverted[id] == true end
function Ledger:Count() return #self.store.order end

local function wellFormed(e, epoch)
    if type(e) ~= "table" then return false, "no es tabla" end
    if type(e.a) ~= "string" or type(e.s) ~= "number" or type(e.t) ~= "number" then return false, "cabecera" end
    if not prefixOf(e.k) then return false, "tipo" end
    if e.id ~= (e.a .. ":" .. e.s) then return false, "id" end
    if e.ep ~= epoch then return false, "temporada" end
    if e.p ~= nil and type(e.p) ~= "table" then return false, "datos" end
    if isUndo(e.k) and type(e.r) ~= "string" then return false, "deshacer sin destino" end
    return true
end
Ledger.WellFormed = wellFormed

-- Crea una entrada local. El tiempo nunca queda por detrás de lo ya visto (estilo Lamport, salto máx. 1 h).
function Ledger:Append(author, kind, payload, revertId)
    local store = self.store
    local seq = math.max(store.seq, store.heads[author] or 0) + 1
    local now = self.now()
    local last = store.order[#store.order]
    local maxT = math.max(last and store.ledger[last].t or 0, self.lastT or 0)
    local t = now
    if maxT >= now and maxT - now < 3600 then t = maxT + 1 end
    local e = { id = author .. ":" .. seq, a = author, s = seq, t = t, k = kind, p = payload or {}, r = revertId,
                ep = store.epoch }
    local ok, err = self:Ingest(e)
    if not ok then return nil, err end
    self.lastT = t
    store.seq = seq
    return e
end

function Ledger:Insert(e, via)
    local store = self.store
    if type(e) ~= "table" then return nil, "no es tabla" end
    if store.ledger[e.id or ""] then return nil, "duplicada" end
    local ok, err = wellFormed(e, store.epoch)
    if not ok then return nil, err end
    if self.validator then
        ok, err = self.validator(e, via)
        if not ok then return nil, err end
    end
    if via and via ~= e.a then e.via = via end
    store.ledger[e.id] = e
    local order = store.order
    local pos = #order + 1
    while pos > 1 and before(e, store.ledger[order[pos - 1]]) do pos = pos - 1 end
    table.insert(order, pos, e.id)
    if (store.heads[e.a] or 0) < e.s then store.heads[e.a] = e.s end
    if pos == #order and not e.r then return "tail" end
    return "replay"
end

function Ledger:Ingest(e, via)
    local mode, err = self:Insert(e, via)
    if not mode then return false, err end
    if mode == "tail" then self:ApplyOne(e) else self:Rebuild() end
    if self.onApplied then self.onApplied(e) end
    return true
end

-- Varias entradas con como mucho una reproducción. Devuelve aceptadas y rechazadas { {e, err} }.
function Ledger:IngestBatch(entries, via)
    if self.first then
        local a, b = {}, {}
        for _, e in ipairs(entries) do
            if type(e) == "table" and self.first(e) then a[#a + 1] = e else b[#b + 1] = e end
        end
        for _, e in ipairs(b) do a[#a + 1] = e end
        entries = a
    end
    local accepted, rejected, replay, added = 0, {}, false, {}
    for _, e in ipairs(entries) do
        local mode, err = self:Insert(e, via)
        if mode then
            accepted = accepted + 1
            if mode == "replay" then replay = true end
            added[#added + 1] = e
        elseif err ~= "duplicada" then
            rejected[#rejected + 1] = { e = e, err = err }
        end
    end
    if replay then self:Rebuild() else for _, e in ipairs(added) do self:ApplyOne(e) end end
    if self.onApplied then for _, e in ipairs(added) do self.onApplied(e) end end
    return accepted, rejected
end

function Ledger:ApplyOne(e)
    if isUndo(e.k) then return end
    if self.reverted[e.id] then return end
    local prefix = prefixOf(e.k)
    local r = self.reducers[prefix]
    if r then r.apply(self.views[prefix], e, self) end
end

function Ledger:Rebuild()
    local store = self.store
    local reverted = {}
    for _, id in ipairs(store.order) do
        local e = store.ledger[id]
        if e and e.r and isUndo(e.k) then reverted[e.r] = true end
    end
    self.reverted = reverted
    for prefix, r in pairs(self.reducers) do
        local view = {}
        self.views[prefix] = view
        r.reset(view)
    end
    for _, id in ipairs(store.order) do
        if not reverted[id] then self:ApplyOne(store.ledger[id]) end
    end
    if self.onRebuilt then self.onRebuilt() end
end

function Ledger:EntriesFrom(author, fromSeq, toSeq)
    local out = {}
    for s = (fromSeq or 0) + 1, toSeq or self.store.heads[author] or 0 do
        local e = self.store.ledger[author .. ":" .. s]
        if e then out[#out + 1] = e end
    end
    return out
end

function Ledger:Diff(peerHeads)
    local send, request = {}, {}
    for author, mine in pairs(self.store.heads) do
        local theirs = peerHeads[author] or 0
        if mine > theirs then send[author] = theirs end
    end
    for author, theirs in pairs(peerHeads) do
        if type(theirs) == "number" and theirs > (self.store.heads[author] or 0) then
            request[author] = self.store.heads[author] or 0
        end
    end
    return send, request
end

function Ledger:Recent(limit, filter)
    local out, order = {}, self.store.order
    for i = #order, 1, -1 do
        local e = self.store.ledger[order[i]]
        if e and (not filter or filter(e)) then
            out[#out + 1] = e
            if limit and #out >= limit then break end
        end
    end
    return out
end

-- Cierra la temporada: archiva el resumen y empieza vacía. Devuelve una copia para deshacer si falla.
function Ledger:StartEpoch(newEpoch, now)
    local store = self.store
    if newEpoch <= store.epoch then return false end
    local backup = { epoch = store.epoch, ledger = store.ledger, order = store.order, heads = store.heads,
                     seq = store.seq }
    store.archive[store.epoch] = { count = #store.order, closedAt = now or self.now() }
    store.epoch = newEpoch
    store.ledger, store.order, store.heads, store.seq = {}, {}, {}, 0
    self:Rebuild()
    return true, backup
end

function Ledger:RestoreEpoch(b)
    local store = self.store
    store.archive[b.epoch] = nil
    store.epoch, store.ledger, store.order, store.heads, store.seq = b.epoch, b.ledger, b.order, b.heads, b.seq
    self:Rebuild()
end

if EternalReapers then EternalReapers.Ledger = Ledger end
return Ledger
