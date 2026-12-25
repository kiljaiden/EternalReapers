--[[
    Modules/Players/Titles.lua - Títulos de la hermandad (solo se ven dentro de la hermandad).
      Todos: ver los títulos, quién los tiene y elegir cuál llevas.
      Oficiales: crear, editar, borrar, dar y quitar. Los de las misiones se crean solos al pagarlas.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local PL = ER.PlayersLogic

local function view() return ER:View("pl") or { titles = {}, owners = {}, wearing = {} } end

local COLORS = {
    { value = "f2d16b", text = "|cfff2d16bDorado|r" }, { value = "ff8000", text = "|cffff8000Legendario|r" },
    { value = "a335ee", text = "|cffa335eeÉpico|r" }, { value = "0070dd", text = "|cff0070ddRaro|r" },
    { value = "1eff00", text = "|cff1eff00Verde|r" }, { value = "5ec8d8", text = "|cff5ec8d8Celeste|r" },
    { value = "eb544d", text = "|cffeb544dRojo|r" }, { value = "ffffff", text = "Blanco" },
}

local function titleForm(t)
    local pos = "after"
    if t and t.fmt and t.fmt:match("^[^%%]") then pos = "before" end
    ER:Form(t and "Editar título" or "Nuevo título", {
        { key = "name", label = "Título (ej.: Matadragones)", default = t and t.name },
        { key = "pos", label = "Cómo se ve", type = "select", default = pos, options = {
            { value = "after", text = "Nombre, Título" }, { value = "afterel", text = "Nombre el Título" }, { value = "before", text = "Título Nombre" } } },
        { key = "color", label = "Color", type = "select", default = t and t.color or "f2d16b", options = COLORS },
        { key = "desc", label = "Cómo se consigue (lo ven todos)", default = t and t.desc },
    }, function(v)
        local name = U.Trim(v.name or "")
        if name == "" then return true end
        local fmt = (v.pos == "before" and (name .. " %s")) or (v.pos == "afterel" and ("%s " .. name)) or ("%s, " .. name)
        ER:Append("pl.title", { id = t and t.id or ("t-" .. U.Me() .. "-" .. time()), name = name, fmt = fmt, color = v.color, desc = v.desc ~= "" and v.desc or nil })
    end, t and "Guardar" or "Crear")
end

local page = ER:Page({
    key = "titles", section = "guild", order = 4, title = "Títulos", icon = "Interface\\Icons\\INV_Scroll_11",
    subtitle = "Títulos de la hermandad: solo se ven aquí dentro. Elige cuál llevas.",
    slash = { "titulos" },
})

function page:build(f)
    local mine = K:Card(f, "Mi título", "Interface\\Icons\\INV_Scroll_11")
    mine:SetPoint("TOPLEFT")
    mine:SetPoint("RIGHT")
    mine:SetHeight(92)
    self.preview = K:Text(mine.body, 18)
    self.preview:SetPoint("TOPLEFT")
    self.wear = K:Dropdown(mine.body, 260, function()
        local out = { { value = "none", text = "Ninguno" } }
        for _, t in ipairs(ER.Players:TitlesOf(U.Me())) do out[#out + 1] = { value = t.id, text = "|cff" .. (t.color or "f2d16b") .. t.name .. "|r" } end
        return out
    end, function() return view().wearing[U.Me()] or "none" end, function(v)
        ER:Append("pl.titleuse", { id = v ~= "none" and v or nil })
    end, "Llevo")
    self.wear:SetPoint("TOPLEFT", 0, -32)
    self.hint = K:Text(mine.body, 11, COL.muted)
    self.hint:SetPoint("LEFT", self.wear, "RIGHT", 10, 0)
    self.hint:SetPoint("RIGHT")

    local officer = ER.Perm:IsOfficer()
    self.list = K:Table(f, {
        { key = "name", title = "Título", width = 190, text = function(r) return "|cff" .. (r.color or "f2d16b") .. r.name .. "|r" end },
        { key = "desc", title = "Cómo se consigue", weight = 1, text = function(r)
            return r.desc or (r.id:match("^ms:") and "Misión de la hermandad" or "Lo dan los oficiales") end },
        { key = "n", title = "Lo tienen", width = 70, align = "RIGHT", text = function(r) return r.n end, sort = function(r) return r.n end },
        { key = "have", title = "", width = 90, text = function(r) return r.have and "|cff5cd673Lo tienes|r" or "" end },
    }, {
        sortKey = "n", sortDesc = true, rowH = 28,
        empty = officer and "No hay títulos todavía. Crea el primero con «Nuevo título»." or "No hay títulos todavía.",
        tip = function(r)
            local names = {}
            for n in pairs(view().owners[r.id] or {}) do names[#names + 1] = n end
            table.sort(names)
            return { r.name, "Ejemplo: " .. PL.Titled(r, U.Me()), #names > 0 and ("Lo tienen: " .. table.concat(names, ", ")) or "Nadie lo tiene aún" }
        end,
        onDouble = function(r) if r.have then ER:Append("pl.titleuse", { id = r.id }) end end,
        menu = function(r) return self:Menu(r) end,
    })
    self.list:SetPoint("TOPLEFT", mine, "BOTTOMLEFT", 0, -10)
    self.list:SetPoint("BOTTOMRIGHT")
    if officer then self:Action("Nuevo título", "primary", function() titleForm() end) end
end

function page:Menu(r)
    local items = { { text = r.name, title = true } }
    if r.have then items[#items + 1] = { text = "Llevarlo", fn = function() ER:Append("pl.titleuse", { id = r.id }) end } end
    if not ER.Perm:IsOfficer() then return items end
    items[#items + 1] = { text = "Oficial", title = true }
    items[#items + 1] = { text = "Dar a...", fn = function()
        ER:Prompt("Dar «" .. r.name .. "»", "Nombres (separados por comas)", "", function(t)
            for w in (t or ""):gmatch("[^,%s;]+") do
                local n = U.Name(w)
                if n then ER:Append("pl.titlegive", { id = r.id, name = n }) end
            end
        end)
    end }
    local owners = {}
    for n in pairs(view().owners[r.id] or {}) do owners[#owners + 1] = n end
    table.sort(owners)
    if #owners > 0 then
        items[#items + 1] = { text = "Quitar a...", title = true }
        for i, n in ipairs(owners) do
            if i > 15 then break end
            items[#items + 1] = { text = U.Colored(n), fn = function()
                ER:Confirm("¿Quitar «" .. r.name .. "» a " .. n .. "?", function() ER:Append("pl.titlegive", { id = r.id, name = n, take = true }) end, "Quitar", true)
            end }
        end
    end
    items[#items + 1] = { text = "Editar", fn = function() titleForm(view().titles[r.id]) end }
    items[#items + 1] = { text = "Borrar el título", color = COL.bad, fn = function()
        ER:Confirm("¿Borrar «" .. r.name .. "»? Se le quita a todos los que lo tienen.", function() ER:Append("pl.titledel", { id = r.id }) end, "Borrar", true)
    end }
    return items
end

function page:refresh()
    local me = U.Me()
    local v = view()
    self.preview:SetText(ER.Players:Display(me, true))
    self.wear:Refresh()
    local count = #ER.Players:TitlesOf(me)
    self.hint:SetText(count == 0 and "Aún no tienes títulos: se consiguen con las misiones épicas y legendarias o los dan los oficiales." or
        ("Tienes " .. U.Plural(count, "título", "títulos") .. ". Se ve en tu ficha, en el chat del addon y al pasar el ratón por encima de ti."))
    local rows = {}
    for id, t in pairs(v.titles) do
        local n = 0
        for _ in pairs(v.owners[id] or {}) do n = n + 1 end
        rows[#rows + 1] = { id = id, name = t.name or "?", fmt = t.fmt, color = t.color, desc = t.desc, n = n, have = v.owners[id] and v.owners[id][me] }
    end
    self.list:SetRows(rows)
end
