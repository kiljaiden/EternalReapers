if EternalReapersLite.reposo then return end --[[
    Core/Cache.lua - fichas que cada jugador publica de sí mismo (equipo, talentos, bloqueos, recetas...).
    No van al registro: gana siempre la más reciente. Se guardan en ER.guild.cache[tipo][nombre] = { t, d }.
      ER:Publish(tipo, datos)            publica la mía (por GUILD, agrupado)
      ER:Cached(tipo, nombre) -> datos, t
      ER:CachedAll(tipo) -> { [nombre] = { t, d } }
    Mensajes: PB (una ficha), PQ (pido todas las fichas), PA (lote de fichas).
]]
local ER = EternalReapers
local U = ER.U

local KINDS = { sheet = true, locks = true, recipes = true, bank = true, legend = true, msprog = true }

local function store(kind)
    if not ER.guild then return nil end
    ER.guild.cache[kind] = ER.guild.cache[kind] or {}
    return ER.guild.cache[kind]
end

local function put(kind, name, t, d)
    local s = store(kind)
    if not s or not KINDS[kind] or type(t) ~= "number" or type(d) ~= "table" then return false end
    name = U.Name(name)
    if not name then return false end
    local cur = s[name]
    if cur and cur.t >= t then return false end
    s[name] = { t = t, d = d }
    ER:Fire("ER_CACHE", kind, name)
    return true
end

function ER:Cached(kind, name)
    local s = store(kind)
    local r = s and s[U.Name(name) or ""]
    if r then return r.d, r.t end
end

function ER:CachedAll(kind) return store(kind) or {} end

function ER:Publish(kind, data, owner)
    owner = owner or U.Me()
    local t = time()
    if not put(kind, owner, t, data) then return end
    ER:Debounce("pub" .. kind, 3, function()
        local s = store(kind)
        local r = s and s[owner]
        if r then ER:Send("PB", { k = kind, n = owner, t = r.t, d = r.d }, "GUILD", nil, "BULK") end
    end)
end

-- El banco lo publica quien lo abre (no es «de sí mismo»): solo se acepta de oficiales o del autor.
ER:OnMessage("PB", function(p, sender)
    if type(p) ~= "table" then return end
    local owner = p.n or sender
    if owner ~= sender and p.k ~= "bank" then return end
    if p.k == "bank" and not ER.Perm:IsOfficer(sender) and not (ER.BankAllowed and ER.BankAllowed(sender)) then return end
    put(p.k, owner, p.t, p.d)
end)

ER:OnMessage("PQ", function(_, sender)
    if not ER.guild then return end
    local batch = {}
    for kind in pairs(KINDS) do
        for name, r in pairs(store(kind) or {}) do
            batch[#batch + 1] = { k = kind, n = name, t = r.t, d = r.d }
            if #batch >= 12 then
                ER:Send("PA", batch, "WHISPER", sender, "BULK")
                batch = {}
            end
        end
    end
    if #batch > 0 then ER:Send("PA", batch, "WHISPER", sender, "BULK") end
end)

ER:OnMessage("PA", function(list, sender)
    if type(list) ~= "table" then return end
    for _, r in ipairs(list) do
        if type(r) == "table" then
            -- se acepta lo reenviado (no da ni quita valor); el banco solo si lo publicó un oficial
            if r.k ~= "bank" or ER.Perm:IsOfficer(sender) then put(r.k, r.n, r.t, r.d) end
        end
    end
end)

-- Una vez por sesión, pedir las fichas a un oficial conectado con el addon (o a cualquiera).
local asked
ER:On("ER_ROSTER_READY", function()
    ER:After(25, function()
        if asked or not ER.guild then return end
        local best
        for name, info in pairs(ER.peers) do
            if time() - info.t < 600 and ER.Roster:IsOnline(name) then
                if not best or ER.Perm:IsOfficer(name) then best = name end
            end
        end
        if best then
            asked = true
            ER:Send("PQ", {}, "WHISPER", best)
        end
    end)
end)
