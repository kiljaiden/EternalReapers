if EternalReapersLite.reposo then return end --[[
    Modules/Raids/Events.lua - Convocatorias: el oficial crea la banda y cada uno se apunta.
      ev.create { id, title, raid, size, diff, start, note }   oficial
      ev.edit   { id, ...campos }                              oficial
      ev.cancel { id, reason }                                 oficial
      ev.signup { id, s = yes|late|maybe|no, role, note }      cada uno (autor = quien se apunta)
      ev.mark   { id, name, bench = true|nil }                 oficial: suplente o titular
    ER.Events:Upcoming() ; :Next() ; :Get(id) ; :MySignup(id) ; :Signup(id, s, role, note)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local EV = {}
ER.Events = EV

EV.STATUS = {
    yes = { text = "Voy", color = COL.good, order = 1 },
    late = { text = "Llego tarde", color = COL.warn, order = 2 },
    maybe = { text = "Quizá", color = { 0.7, 0.7, 0.7 }, order = 3 },
    no = { text = "No puedo", color = COL.bad, order = 4 },
}

function EV.RaidName(key)
    for _, r in ipairs(ER.Data.Raids or {}) do if r.key == key then return r.nameES or r.name end end
    return key or "Banda"
end

function EV.RaidOptions()
    local out = {}
    for _, r in ipairs(ER.Data.Raids or {}) do out[#out + 1] = { value = r.key, text = r.nameES or r.name } end
    out[#out + 1] = { value = "OTHER", text = "Otra / actividad de hermandad" }
    return out
end

ER:Reducer("ev", {
    reset = function(v) v.events = {} end,
    apply = function(v, e)
        local p = e.p
        if e.k == "ev.create" then
            if type(p.id) ~= "string" or type(p.start) ~= "number" then return end
            v.events[p.id] = { id = p.id, title = p.title, raid = p.raid, size = p.size, diff = p.diff, start = p.start,
                note = p.note, by = e.a, created = e.t, signups = {}, bench = {} }
        elseif e.k == "ev.edit" then
            local ev = v.events[p.id or ""]
            if not ev then return end
            for _, f in ipairs({ "title", "raid", "size", "diff", "start", "note" }) do
                if p[f] ~= nil then ev[f] = p[f] end
            end
        elseif e.k == "ev.cancel" then
            local ev = v.events[p.id or ""]
            if ev then ev.cancelled, ev.cancelReason = true, p.reason end
        elseif e.k == "ev.signup" then
            local ev = v.events[p.id or ""]
            if not ev or not EV.STATUS[p.s] then return end
            ev.signups[e.a] = { s = p.s, role = p.role, note = p.note, t = e.t }
        elseif e.k == "ev.mark" then
            local ev = v.events[p.id or ""]
            if ev and type(p.name) == "string" then ev.bench[p.name] = p.bench and true or nil end
        end
    end,
})
ER:Rule("ev.create", LV.OFFICER)
ER:Rule("ev.edit", LV.OFFICER)
ER:Rule("ev.cancel", LV.OFFICER)
ER:Rule("ev.mark", LV.OFFICER)
ER:Rule("ev.signup", LV.MEMBER, function(e)
    if e.p.note and #tostring(e.p.note) > 120 then return false, "nota larga" end
    return true
end)

function EV:Get(id) local v = ER:View("ev") return v and v.events[id] end

function EV:Upcoming(includePast)
    local v = ER:View("ev")
    local out, now = {}, time()
    if not v then return out end
    for _, ev in pairs(v.events) do
        if includePast or (ev.start + 4 * 3600 > now and not ev.cancelled) then out[#out + 1] = ev end
    end
    table.sort(out, function(a, b) return a.start < b.start end)
    return out
end

function EV:Next() return self:Upcoming()[1] end

function EV:MySignup(ev) return ev and ev.signups[U.Me()] end

function EV:Signup(id, s, role, note)
    return ER:Append("ev.signup", { id = id, s = s, role = role, note = note })
end

-- Recuento por estado y rol
function EV:Counts(ev)
    local c = { yes = 0, late = 0, maybe = 0, no = 0, TANK = 0, HEAL = 0, DPS = 0 }
    for _, su in pairs(ev.signups) do
        c[su.s] = (c[su.s] or 0) + 1
        if (su.s == "yes" or su.s == "late") and su.role then c[su.role] = (c[su.role] or 0) + 1 end
    end
    return c
end

function EV:Title(ev)
    if ev.title and ev.title ~= "" then return ev.title end
    local t = EV.RaidName(ev.raid)
    if ev.size then t = t .. " " .. ev.size end
    if ev.diff == "H" then t = t .. " heroico" end
    return t
end

local function myRole()
    local sheet = ER:Cached("sheet", U.Me())
    return sheet and sheet.role or "DPS"
end

-- Aviso 30 minutos antes a quien se apuntó
ER:On("ER_GUILD_READY", function()
    ER:Every(60, function()
        local now = time()
        for _, ev in ipairs(EV:Upcoming()) do
            local su = ev.signups[U.Me()]
            local left = ev.start - now
            ER.char.evWarned = ER.char.evWarned or {}
            if su and (su.s == "yes" or su.s == "late") and left > 0 and left <= 1800 and not ER.char.evWarned[ev.id] then
                ER.char.evWarned[ev.id] = true
                ER:Toast("Banda en " .. math.ceil(left / 60) .. " min", EV:Title(ev), "Interface\\Icons\\INV_Misc_Bell_01")
            end
        end
    end)
end)
