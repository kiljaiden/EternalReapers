--[[
    Modules/Loot/SoftRes.lua - Reservas (estilo softres.it).
      sr.open    { id, raid, mode, max, title, note }   oficial: abre una lista
      sr.lock    { id, locked }                         oficial: cierra o reabre las reservas
      sr.close   { id }                                 oficial: la archiva (ya no es la activa)
      sr.delete  { id }                                 oficial
      sr.reserve { id, item }   sr.unreserve { id, item }   cada uno (autor = quien reserva)
      sr.set     { id, name, items }                    oficial: fija las reservas de alguien (importación)
    ER.SR:Active() ; :Lists() ; :Mine(list) ; :Holders(list, itemId) ; :Reserve(...) ; :Unreserve(...)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local LD = ER.LootData

local SR = {}
ER.SR = SR

local function list(v, id) return v.lists[id or ""] end

local function index(l)
    l.byItem = {}
    for name, items in pairs(l.res) do
        for _, id in ipairs(items) do
            l.byItem[id] = l.byItem[id] or {}
            table.insert(l.byItem[id], name)
        end
    end
    for _, names in pairs(l.byItem) do table.sort(names) end
end

ER:Reducer("sr", {
    reset = function(v) v.lists = {} end,
    apply = function(v, e)
        local p, k = e.p, e.k
        if k == "sr.open" then
            if type(p.id) ~= "string" then return end
            v.lists[p.id] = { id = p.id, raid = p.raid, mode = p.mode, max = p.max or 2, title = p.title, note = p.note,
                by = e.a, t = e.t, res = {}, byItem = {} }
            v.active = p.id
        elseif k == "sr.lock" then
            local l = list(v, p.id)
            if l then l.locked = p.locked and true or nil end
        elseif k == "sr.close" then
            local l = list(v, p.id)
            if l then l.closed = true end
            if v.active == p.id then v.active = nil end
        elseif k == "sr.delete" then
            v.lists[p.id or ""] = nil
            if v.active == p.id then v.active = nil end
        elseif k == "sr.reserve" or k == "sr.unreserve" then
            local l = list(v, p.id)
            local item = tonumber(p.item)
            if not l or not item or l.closed then return end
            if l.locked and not ER.Perm:IsOfficer(e.a) then return end
            local mine = l.res[e.a] or {}
            if k == "sr.reserve" then
                if #mine >= (l.max or 2) then return end
                for _, id in ipairs(mine) do if id == item and not l.dupes then return end end
                mine[#mine + 1] = item
            else
                for i = #mine, 1, -1 do if mine[i] == item then table.remove(mine, i) break end end
            end
            l.res[e.a] = #mine > 0 and mine or nil
            index(l)
        elseif k == "sr.set" then
            local l = list(v, p.id)
            if not l or type(p.name) ~= "string" then return end
            local items = {}
            for _, id in ipairs(p.items or {}) do if tonumber(id) then items[#items + 1] = tonumber(id) end end
            l.res[p.name] = #items > 0 and items or nil
            index(l)
        end
    end,
})
for _, k in ipairs({ "sr.open", "sr.lock", "sr.close", "sr.delete", "sr.set" }) do ER:Rule(k, LV.OFFICER) end
ER:Rule("sr.reserve", LV.MEMBER)
ER:Rule("sr.unreserve", LV.MEMBER)

function SR:Lists()
    local v = ER:View("sr")
    local out = {}
    if not v then return out end
    for _, l in pairs(v.lists) do out[#out + 1] = l end
    table.sort(out, function(a, b) return a.t > b.t end)
    return out
end

function SR:Active()
    local v = ER:View("sr")
    return v and v.active and v.lists[v.active]
end

function SR:Get(id) local v = ER:View("sr") return v and v.lists[id] end
function SR:Mine(l, name) return l and l.res[name or U.Me()] or {} end
function SR:Holders(l, itemId) return l and l.byItem[itemId] or {} end

function SR:Title(l)
    if not l then return "-" end
    if l.title and l.title ~= "" then return l.title end
    return (ER.Events.RaidName(l.raid)) .. " " .. LD.ModeText(l.mode)
end

function SR:Reserve(l, itemId)
    if not l then return nil, "no hay lista" end
    if l.locked then return nil, "las reservas están cerradas" end
    if #SR:Mine(l) >= (l.max or 2) then return nil, "ya tienes " .. (l.max or 2) .. " reservas: quita una antes" end
    return ER:Append("sr.reserve", { id = l.id, item = itemId })
end

function SR:Unreserve(l, itemId)
    if not l then return end
    if l.locked then return nil, "las reservas están cerradas" end
    return ER:Append("sr.unreserve", { id = l.id, item = itemId })
end

-------------------------------------------------------------------------------
-- Página: a la izquierda los objetos de la banda (con buscador y jefe), a la derecha mis reservas y quién reservó
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "sr", section = "loot", order = 1, title = "Reservas", icon = "Interface\\Icons\\INV_Misc_Note_02",
    subtitle = "Reserva los objetos que quieres de la próxima banda. Si cae, tiran solo quienes lo reservaron.",
    slash = { "softres", "reservas", "reserva" },
    badge = function()
        local l = SR:Active()
        if l and not l.locked and #SR:Mine(l) < (l.max or 2) then return (l.max or 2) - #SR:Mine(l) end
        return 0
    end,
})

function page:build(f)
    self.boss = self.boss or "all"
    self.query = self.query or ""
    self.listDD = K:Dropdown(f, 260, function()
        local out = {}
        for _, l in ipairs(SR:Lists()) do
            out[#out + 1] = { value = l.id, text = SR:Title(l) .. (l.closed and " (archivada)" or (l.locked and " (cerrada)" or "")) }
        end
        if #out == 0 then out[1] = { value = nil, text = "No hay listas" } end
        return out
    end, function() return self.listId end, function(v) self.listId = v self.boss = "all" ER:RefreshPage() end)
    self.listDD:SetPoint("TOPLEFT", 0, 0)
    self.bossDD = K:Dropdown(f, 200, function()
        local out = { { value = "all", text = "Todos los jefes" } }
        local l = SR:Get(self.listId)
        local r = l and LD:Raid(l.raid)
        for _, b in ipairs(r and r.bosses or {}) do out[#out + 1] = { value = b.key, text = b.nameES or b.name } end
        return out
    end, function() return self.boss end, function(v) self.boss = v ER:RefreshPage() end)
    self.bossDD:SetPoint("LEFT", self.listDD, "RIGHT", 8, 0)
    local search = K:EditBox(f, 160, 24, "Buscar objeto...")
    search:SetPoint("LEFT", self.bossDD, "RIGHT", 8, 0)
    search.onChange = function(t) self.query = t ER:RefreshPage() end

    self.items = K:Table(f, {
        { key = "name", title = "Objeto", weight = 1, icon = function(r) return r.id end,
          text = function(r) return U.ItemText(r.id) end, sort = function(r) return r.item.name end },
        { key = "boss", title = "Jefe", width = 130, text = function(r) return r.bossName or "" end },
        { key = "ilvl", title = "Nivel", width = 46, align = "RIGHT", advanced = true, text = function(r) return r.item.ilvl or "" end,
          sort = function(r) return r.item.ilvl or 0 end },
        { key = "n", title = "Reservas", width = 70, align = "RIGHT", text = function(r)
            return #r.holders > 0 and tostring(#r.holders) or "" end, sort = function(r) return #r.holders end },
        { key = "mine", title = "", width = 90, text = function(r) return r.mine and "|cff5cd673Reservado|r" or "|cff94a0a8Reservar|r" end },
    }, {
        empty = "Elige una lista de reservas. Si no hay ninguna, los oficiales todavía no la han abierto.",
        rowH = ER:IsCompact() and 22 or 28,
        onClick = function(r) self:Toggle(r) end,
        tip = function(r)
            local t = { r.item.name }
            if #r.holders > 0 then t[#t + 1] = "Reservado por: " .. table.concat(r.holders, ", ") else t[#t + 1] = "Nadie lo ha reservado." end
            t[#t + 1] = "|cff94a0a8Clic: reservar o quitar la reserva.|r"
            return t
        end,
    })
    self.items:SetPoint("TOPLEFT", 0, -32)
    self.items:SetPoint("BOTTOMRIGHT", -300, 0)

    local side = K:Card(f, "Mis reservas", "Interface\\Icons\\INV_Misc_Note_02")
    side:SetPoint("TOPLEFT", self.items, "TOPRIGHT", 10, 0)     -- debajo de la fila del buscador
    side:SetPoint("BOTTOMRIGHT")
    self.side = side
    side.info = K:Text(side.body, 11, COL.muted)
    side.info:SetPoint("TOPLEFT")
    side.info:SetWidth(270)
    side.info:SetJustifyV("TOP")
    side.mine = {}
    for i = 1, 4 do
        local ic = K:Icon(side.body, 30)
        ic.label = K:Text(side.body, 12)
        ic.label:SetPoint("LEFT", ic, "RIGHT", 8, 0)
        ic.label:SetWidth(220)
        side.mine[i] = ic
    end
    side.others = K:Text(side.body, 11)
    side.others:SetWidth(270)
    side.others:SetJustifyV("TOP")
    side.others:SetSpacing(2)
end

function page:Toggle(r)
    local l = SR:Get(self.listId)
    if not l then return end
    local ok, err
    if r.mine then ok, err = SR:Unreserve(l, r.id) else ok, err = SR:Reserve(l, r.id) end
    if not ok and err then ER:Alert(tostring(err)) end
end

function page:refresh()
    local active = SR:Active()
    if not self.listId or not SR:Get(self.listId) then self.listId = active and active.id or (SR:Lists()[1] or {}).id end
    self.listDD:Refresh()
    self.bossDD:Refresh()
    local l = SR:Get(self.listId)
    local rows = {}
    if l then
        local r = LD:Raid(l.raid)
        local mine = {}
        for _, id in ipairs(SR:Mine(l)) do mine[id] = true end
        for _, b in ipairs(r and r.bosses or {}) do
            if self.boss == "all" or self.boss == b.key then
                for _, id in ipairs(LD:Items(l.raid, b.key, l.mode)) do
                    local it = U.Item(id)
                    if U.Match(it.name, self.query) then
                        rows[#rows + 1] = { id = id, item = it, bossName = b.nameES or b.name, holders = SR:Holders(l, id), mine = mine[id] }
                    end
                end
            end
        end
    end
    self.items:SetRows(rows)

    local side = self.side
    if not l then
        side.info:SetText("No hay ninguna lista abierta.")
        for _, ic in ipairs(side.mine) do ic:Hide() ic.label:Hide() end
        side.others:SetText("")
        return
    end
    local mine = SR:Mine(l)
    local status = l.closed and "Archivada" or (l.locked and "|cffeb544dCerrada: ya no se puede cambiar|r" or "|cff5cd673Abierta|r")
    side.info:SetText(SR:Title(l) .. "\n" .. status .. " · " .. #mine .. " de " .. (l.max or 2) .. " reservas" ..
        (l.note and l.note ~= "" and ("\n" .. l.note) or ""))
    local y = -(side.info:GetStringHeight() + 10)
    for i, ic in ipairs(side.mine) do
        if i <= (l.max or 2) then
            ic:ClearAllPoints()
            ic:SetPoint("TOPLEFT", 0, y)
            if mine[i] then
                ic:SetItem(mine[i])
                local others = #SR:Holders(l, mine[i]) - 1
                ic.label:SetText(U.ItemText(mine[i]) .. (others > 0 and ("\n|cff94a0a8y " .. U.Plural(others, "persona") .. " más|r") or ""))
            else
                ic:SetIcon("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
                ic.label:SetText("|cff94a0a8Hueco libre: pulsa un objeto de la lista|r")
            end
            ic:Show()
            ic.label:Show()
            y = y - 36
        else
            ic:Hide()
            ic.label:Hide()
        end
    end
    -- quién ha reservado (en Simple, solo cuántos)
    local names = U.Keys(l.res)
    local txt = ER.HEX.goldL .. "Han reservado: " .. #names .. "|r"
    if #names > 0 then
        local parts = {}
        for _, n in ipairs(names) do parts[#parts + 1] = U.Colored(n) end
        txt = txt .. "\n" .. table.concat(parts, ", ")
    end
    side.others:ClearAllPoints()
    side.others:SetPoint("TOPLEFT", 0, y - 8)
    side.others:SetText(txt)
end

function page:search(q)
    local out = {}
    local l = SR:Active()
    if not l then return out end
    for _, id in ipairs(LD:Items(l.raid, nil, l.mode)) do
        local it = U.Item(id)
        if U.Match(it.name, q) then
            out[#out + 1] = { text = "Reservar: " .. U.ItemText(id), icon = it.icon, fn = function()
                ER:Show("sr")
                self.query = it.name
            end }
            if #out >= 4 then break end
        end
    end
    return out
end
