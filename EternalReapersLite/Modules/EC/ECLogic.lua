if EternalReapersLite.reposo then return end --[[
    Modules/EC/ECLogic.lua - reductor puro de Eternal Coins (sin API del juego; se prueba en tests/).

    Tipos:
      ec.award   { names, amount, reason, raid?, boss?, ref?, cap? }  dar EC a varios (ref = una sola vez por jugador)
      ec.charge  { name, amount, reason, item?, raid? }               cobro (botín, mercado)
      ec.penalty { name, amount, reason }                             penalización
      ec.adjust  { name, amount, reason }                             ajuste a mano (+/-)
      ec.transfer{ from, to, amount, reason }                         pago entre miembros (si hay saldo)
      ec.decay   { pct, week }                                        decaimiento (uno por semana)
      ec.set     { balances = { [nombre] = neto }, reason }           saldos iniciales (importación, temporada)
      ec.lock    { name, locked }                                     perfil congelado: ni gana ni gasta
      ec.raid    { id, action = "start"|"stop", zone, size, diff }    sesión de banda

    vista:
      bal[nombre]   = { net, tot, spent, last, weeks = { [semana] = delta } }
      trail[nombre] = { { id, t, k, a, d, bal, reason } ... }
      raids[id]     = { id, by, start, stop, zone, size, attendees = {}, bosses = {}, ec }
      refs, decay, locked
]]
local ECLogic = {}

local function num(x) return type(x) == "number" and x or 0 end

function ECLogic.New(opts)
    opts = opts or {}
    local resolve = opts.resolve or function(n) return n end
    local week = opts.week or function(t) return math.floor(t / 604800) end
    local R = {}

    function R.reset(v)
        v.bal, v.trail, v.raids, v.refs, v.decay, v.locked = {}, {}, {}, {}, {}, {}
    end

    local function bal(v, name)
        name = resolve(name)
        local b = v.bal[name]
        if not b then
            b = { net = 0, tot = 0, spent = 0, weeks = {} }
            v.bal[name] = b
        end
        return b, name
    end

    local function move(v, name, e, d, reason)
        local b
        b, name = bal(v, name)
        b.net = b.net + d
        if d > 0 and e.k ~= "ec.set" and e.k ~= "ec.transfer" then b.tot = b.tot + d end
        if d < 0 and (e.k == "ec.charge" or e.k == "ec.transfer") then b.spent = b.spent - d end
        local w = week(e.t)
        b.weeks[w] = (b.weeks[w] or 0) + d
        b.last = e.t
        local tr = v.trail[name]
        if not tr then tr = {}; v.trail[name] = tr end
        tr[#tr + 1] = { id = e.id, t = e.t, k = e.k, a = e.a, d = d, bal = b.net, reason = reason }
        return b, name
    end

    local function raid(v, id, e)
        if not id then return nil end
        local r = v.raids[id]
        if not r then
            r = { id = id, by = e.a, start = e.t, attendees = {}, bosses = {}, ec = 0 }
            v.raids[id] = r
        end
        return r
    end

    -- Une el saldo de un alter al de su principal (lo llama el reductor de jugadores al confirmar el enlace).
    function R.mergeAlt(v, alt, main)
        local from = v.bal[alt]
        if not from or alt == main then return end
        local to = v.bal[main]
        if not to then to = { net = 0, tot = 0, spent = 0, weeks = {} }; v.bal[main] = to end
        to.net, to.tot, to.spent = to.net + from.net, to.tot + from.tot, to.spent + from.spent
        for w, d in pairs(from.weeks) do to.weeks[w] = (to.weeks[w] or 0) + d end
        to.last = math.max(to.last or 0, from.last or 0)
        v.bal[alt] = nil
        local tr = v.trail[alt]
        if tr then
            local dst = v.trail[main] or {}
            for _, row in ipairs(tr) do dst[#dst + 1] = row end
            table.sort(dst, function(x, y) return x.t < y.t end)
            v.trail[main], v.trail[alt] = dst, nil
        end
        if v.locked[alt] then v.locked[main], v.locked[alt] = true, nil end
    end

    function R.apply(v, e)
        local p, k = e.p or {}, e.k
        if k == "ec.award" then
            local amount = num(p.amount)
            if amount <= 0 then return end
            local refs
            if p.ref then refs = v.refs[p.ref] or {}; v.refs[p.ref] = refs end
            local r = raid(v, p.raid, e)
            for _, n in ipairs(p.names or {}) do
                local _, name = bal(v, n)
                if not (refs and refs[name]) and not v.locked[name] then
                    if refs then refs[name] = true end
                    local got = amount
                    local cap = num(p.cap)
                    if cap > 0 then
                        local already = v.bal[name].weeks[week(e.t)] or 0
                        got = math.max(0, math.min(got, cap - math.max(0, already)))
                    end
                    if got > 0 then
                        move(v, name, e, got, p.reason)
                        if r then r.ec = r.ec + got end
                    end
                end
                if r then r.attendees[name] = true end
            end
            if r and p.boss then r.bosses[#r.bosses + 1] = { name = p.boss, t = e.t, amount = amount } end
        elseif k == "ec.charge" or k == "ec.penalty" then
            local _, name = bal(v, p.name)
            if v.locked[name] and k == "ec.charge" then return end
            local amount = num(p.amount)
            if amount <= 0 then return end
            move(v, name, e, -amount, p.reason or (p.item and ("objeto " .. tostring(p.item))))
        elseif k == "ec.adjust" then
            local amount = num(p.amount)
            if amount == 0 then return end
            move(v, p.name, e, amount, p.reason)
        elseif k == "ec.transfer" then
            local amount = num(p.amount)
            local fb, from = bal(v, p.from)
            local _, to = bal(v, p.to)
            if amount <= 0 or from == to or fb.net < amount or v.locked[from] or v.locked[to] then return end
            move(v, from, e, -amount, p.reason or ("pago a " .. to))
            move(v, to, e, amount, p.reason or ("pago de " .. from))
        elseif k == "ec.decay" then
            local w = p.week or week(e.t)
            if v.decay[w] then return end
            v.decay[w] = e.id
            local pct = num(p.pct)
            if pct <= 0 or pct > 90 then return end
            local names = {}
            for name, b in pairs(v.bal) do if b.net > 0 and not v.locked[name] then names[#names + 1] = name end end
            table.sort(names)
            for _, name in ipairs(names) do
                local d = -math.floor(v.bal[name].net * pct / 100 + 0.5)
                if d < 0 then move(v, name, e, d, "decaimiento " .. pct .. "%") end
            end
        elseif k == "ec.set" then
            local names = {}
            for name in pairs(p.balances or {}) do names[#names + 1] = name end
            table.sort(names)
            for _, name in ipairs(names) do
                local b = bal(v, name)
                local d = num(p.balances[name]) - b.net
                if d ~= 0 then move(v, name, e, d, p.reason or "saldo inicial") end
            end
        elseif k == "ec.lock" then
            local _, name = bal(v, p.name)
            v.locked[name] = p.locked and true or nil
        elseif k == "ec.raid" then
            local r = raid(v, p.id, e)
            if not r then return end
            if p.action == "start" then
                r.start, r.zone, r.size, r.diff, r.by = e.t, p.zone, p.size, p.diff, e.a
            elseif p.action == "stop" then
                r.stop = e.t
            end
        end
    end

    return R
end

-- Comprobaciones de los datos (las usa Perm en quien recibe). nivel = nivel del autor.
function ECLogic.Check(e, lvl, cfg)
    local p, k = e.p or {}, e.k
    local max = (cfg and cfg.maxAward) or 500
    if k == "ec.award" then
        if type(p.names) ~= "table" or #p.names == 0 or #p.names > 60 then return false, "nombres" end
        if num(p.amount) <= 0 or num(p.amount) > max then return false, "cantidad" end
    elseif k == "ec.charge" or k == "ec.penalty" then
        if type(p.name) ~= "string" or num(p.amount) <= 0 then return false, "cantidad" end
    elseif k == "ec.adjust" then
        if type(p.name) ~= "string" or num(p.amount) == 0 or math.abs(num(p.amount)) > max * 4 then return false, "cantidad" end
    elseif k == "ec.transfer" then
        if type(p.from) ~= "string" or type(p.to) ~= "string" or num(p.amount) <= 0 then return false, "datos" end
        if p.from ~= e.a and lvl < 3 then return false, "solo puedes pagar con tus EC" end
    elseif k == "ec.decay" then
        if num(p.pct) <= 0 or num(p.pct) > 50 then return false, "porcentaje" end
    end
    return true
end

if EternalReapers then EternalReapers.ECLogic = ECLogic end
return ECLogic
