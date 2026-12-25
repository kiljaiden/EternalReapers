if EternalReapersLite.reposo then return end --[[
    Modules/Players/PlayersLogic.lua - reductor puro de jugadores (perfiles, alters, títulos).

      pl.profile  { bio?, bday? = {d, m}, note? }        lo escribe cada uno de sí mismo (autor = el personaje)
      pl.alt      { main }                                «soy alter de main» (autor = el alter)
      pl.altok    { alt, ok = true|false }                el principal confirma o rechaza
      pl.altset   { alt, main? }                          oficial: enlaza (o desenlaza si no hay main)
      pl.title    { id, name, fmt, color, desc }          oficial: crea o edita un título
      pl.titledel { id }                                  oficial: borra un título
      pl.titlegive{ id, name, take? }                     oficial: da (o quita) un título
      pl.titleuse { id? }                                 cada uno elige cuál lleva (nil = ninguno)
    vista: profiles, claims[alt] = main, oks[main][alt], mainOf[alt] = main, altsOf[main] = {..},
           titles[id], owners[id][nombre], wearing[nombre] = id
    onLink(alt, main) se llama al quedar enlazado (EC une los saldos).
]]
local PL = {}

function PL.New(opts)
    opts = opts or {}
    local R = {}

    function R.reset(v)
        v.profiles, v.claims, v.oks, v.mainOf, v.altsOf = {}, {}, {}, {}, {}
        v.titles, v.owners, v.wearing = {}, {}, {}
    end

    local function unlink(v, alt)
        local main = v.mainOf[alt]
        if not main then return end
        v.mainOf[alt] = nil
        local list = v.altsOf[main] or {}
        for i = #list, 1, -1 do if list[i] == alt then table.remove(list, i) end end
    end

    local function link(v, alt, main)
        if alt == main or v.mainOf[main] or v.altsOf[alt] and #v.altsOf[alt] > 0 then return end
        unlink(v, alt)
        v.mainOf[alt] = main
        v.altsOf[main] = v.altsOf[main] or {}
        table.insert(v.altsOf[main], alt)
        table.sort(v.altsOf[main])
        if opts.onLink then opts.onLink(alt, main) end
    end

    function R.apply(v, e)
        local p, k = e.p or {}, e.k
        if k == "pl.profile" then
            local cur = v.profiles[e.a] or {}
            for key, val in pairs(p) do cur[key] = val end
            if p.clear then for key in pairs(p.clear) do cur[key] = nil end; cur.clear = nil end
            cur.t = e.t
            v.profiles[e.a] = cur
        elseif k == "pl.alt" then
            if type(p.main) ~= "string" then unlink(v, e.a) v.claims[e.a] = nil return end
            v.claims[e.a] = p.main
            if v.oks[p.main] and v.oks[p.main][e.a] then link(v, e.a, p.main) end
        elseif k == "pl.altok" then
            if type(p.alt) ~= "string" then return end
            v.oks[e.a] = v.oks[e.a] or {}
            v.oks[e.a][p.alt] = p.ok and true or nil
            if p.ok and v.claims[p.alt] == e.a then link(v, p.alt, e.a)
            elseif not p.ok and v.mainOf[p.alt] == e.a then unlink(v, p.alt) end
        elseif k == "pl.altset" then
            if type(p.alt) ~= "string" then return end
            if type(p.main) == "string" then
                v.claims[p.alt] = p.main
                v.oks[p.main] = v.oks[p.main] or {}
                v.oks[p.main][p.alt] = true
                link(v, p.alt, p.main)
            else
                v.claims[p.alt] = nil
                unlink(v, p.alt)
            end
        elseif k == "pl.title" then
            if type(p.id) ~= "string" then return end
            v.titles[p.id] = { id = p.id, name = p.name, fmt = p.fmt, color = p.color, desc = p.desc, by = e.a, t = e.t }
            v.owners[p.id] = v.owners[p.id] or {}
        elseif k == "pl.titledel" then
            v.titles[p.id or ""] = nil
            v.owners[p.id or ""] = nil
            for name, id in pairs(v.wearing) do if id == p.id then v.wearing[name] = nil end end
        elseif k == "pl.titlegive" then
            if not v.titles[p.id or ""] or type(p.name) ~= "string" then return end
            v.owners[p.id][p.name] = (not p.take) and e.t or nil
            if p.take and v.wearing[p.name] == p.id then v.wearing[p.name] = nil end
        elseif k == "pl.titleuse" then
            if p.id == nil then v.wearing[e.a] = nil return end
            if v.owners[p.id] and v.owners[p.id][e.a] then v.wearing[e.a] = p.id end
        end
    end

    return R
end

-- Pone el título alrededor del nombre: fmt con %s, o delante/detrás.
function PL.Titled(title, name)
    if not title then return name end
    local fmt = title.fmt or ("%s, " .. (title.name or ""))
    if not fmt:find("%%s") then fmt = fmt .. " %s" end
    return (fmt:gsub("%%s", name))
end

if EternalReapers then EternalReapers.PlayersLogic = PL end
return PL
