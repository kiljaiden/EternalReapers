--[[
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
-- Lista
-------------------------------------------------------------------------------
local FILTERS = {
    { value = "all", text = "Todos" }, { value = "online", text = "Conectados" },
    { value = "officers", text = "Oficiales" }, { value = "away", text = "Ausentes (14+ días)" },
}

local function rows(filter, query)
    local out = {}
    local v = view()
    local online = {}
    for _, m in ipairs(ER.Roster:List()) do
        if m.online then online[P:Main(m.name)] = online[P:Main(m.name)] or m end
    end
    for _, m in ipairs(ER.Roster:List()) do
        local isAlt = v.mainOf[m.name] ~= nil
        if not isAlt or ER:IsAdvanced() then
            local alts = v.altsOf[m.name] or {}
            local on = m.online or online[m.name] ~= nil
            local ok = true
            if filter == "online" then ok = on
            elseif filter == "officers" then ok = ER.Perm:IsOfficer(m.name)
            elseif filter == "away" then ok = not on and (m.away or 0) >= 14 end
            if ok and query ~= "" then
                ok = U.Match(m.name, query) or U.Match(m.rank or "", query)
                for _, a in ipairs(alts) do if U.Match(a, query) then ok = true end end
            end
            if ok then
                local sheet = ER:Cached("sheet", m.name)
                local playing = (not m.online) and online[m.name]
                out[#out + 1] = {
                    id = m.name, name = m.name, m = m, alts = alts, on = on, playing = playing,
                    ec = ER.EC:Balance(m.name).net, ilvl = sheet and sheet.ilvl or 0, role = sheet and sheet.role,
                }
            end
        end
    end
    return out
end

local page = ER:Page({
    key = "players", section = "guild", order = 1, title = "Jugadores", icon = "Interface\\Icons\\INV_Misc_GroupLooking",
    subtitle = "Los miembros de la hermandad. Pulsa a alguien para ver su ficha.",
    slash = { "jugadores", "roster", "miembros" },
})
-- el icono de arriba no existe en 3.3.5: se usa uno del juego
page.icon = "Interface\\Icons\\INV_Misc_GroupNeedMore"

function page:build(f)
    self.filter = self.filter or "all"
    self.query = self.query or ""
    local search = K:EditBox(f, 200, 24, "Buscar nombre o rango...")
    search:SetPoint("TOPLEFT", 0, 0)
    search.onChange = function(t) self.query = t ER:RefreshPage() end
    local dd = K:Dropdown(f, 170, FILTERS, function() return self.filter end, function(v) self.filter = v ER:RefreshPage() end)
    dd:SetPoint("LEFT", search, "RIGHT", 8, 0)
    self.count = K:Text(f, 11, COL.muted)
    self.count:SetPoint("LEFT", dd, "RIGHT", 10, 0)

    self.list = K:Table(f, {
        { key = "name", title = "Jugador", weight = 1.3, text = function(r)
            local t = P:Display(r.name, true)
            if #r.alts > 0 then t = t .. " |cff94a0a8+" .. #r.alts .. "|r" end
            return t
          end, sort = function(r) return r.name end,
          icon = function() return U.CLASS_ICON end, coords = function(r) return U.ClassCoords(r.m.classFile) end },
        { key = "rank", title = "Rango", width = 100, text = function(r) return r.m.rank or "" end, sort = function(r) return r.m.rankIndex end },
        { key = "role", title = "Rol", width = 70, advanced = true, text = function(r) return r.role and P.ROLE_TEXT[r.role] or "" end },
        { key = "ilvl", title = "Niv. obj.", width = 64, align = "RIGHT", advanced = true, text = function(r) return r.ilvl > 0 and r.ilvl or "" end, sort = function(r) return r.ilvl end },
        { key = "where", title = "Dónde", width = 130, text = function(r)
            if r.m.online then return r.m.zone or "" end
            if r.playing then return "|cff5cd673con " .. r.playing.name .. "|r" end
            if r.m.away then return "|cff94a0a8" .. (r.m.away == 0 and "hoy" or ("hace " .. r.m.away .. " d")) .. "|r" end
            return ""
          end, sort = function(r) return r.on and -1 or (r.m.away or 999) end,
          color = function(r) return r.on and COL.good or COL.muted end },
        { key = "ec", title = "EC", width = 60, align = "RIGHT", text = function(r) return U.Num(r.ec) end, sort = function(r) return r.ec end,
          color = function() return COL.goldL end },
    }, {
        sortKey = "where",
        onClick = function(r) self.sel = r.name self:ShowSheet(r.name) end,
        menu = function(r) return P:Menu(r.name) end,
    })
    self.list:SetPoint("TOPLEFT", 0, -32)
    self.list:SetPoint("BOTTOMRIGHT", -360, 0)

    self.sheet = self:BuildSheet(f)
    self.sheet:SetPoint("TOPLEFT", f, "TOPRIGHT", -350, 0)
    self.sheet:SetPoint("BOTTOMRIGHT")

    self:Action("Mi perfil", "primary", function() P:EditProfile() end)
    self:Action("Enlazar alter", "ghost", function() P:LinkAlt() end)
end

function P:Menu(name)
    local me = U.Me()
    local items = { { text = name, title = true } }
    if name ~= me then
        items[#items + 1] = { text = "Susurrar", fn = function() ChatFrame_SendTell(name) end }
        items[#items + 1] = { text = "Invitar al grupo", fn = function() InviteUnit(name) end }
    end
    items[#items + 1] = { text = "Ver su ficha", fn = function() ER:Show("players") ER.pages.players:ShowSheet(name) end }
    items[#items + 1] = { text = "Ver su historia", fn = function() ER:Show("story", name) end }
    if ER.Officer and ER.Officer.PlayerMenu then ER.Officer.PlayerMenu(items, name) end
    return items
end

function P:EditProfile()
    local me = U.Me()
    local pr = self:Profile(me)
    local bday = pr.bday and (pr.bday.d .. "/" .. pr.bday.m) or ""
    ER:Form("Mi perfil", {
        { key = "bday", label = "Cumpleaños (día/mes, opcional)", default = bday, placeholder = "p. ej. 24/7" },
        { key = "note", label = "Una frase sobre ti (sale en tu ficha)", default = pr.note or "" },
    }, function(v)
        local p = { note = U.Trim(v.note) }
        local d, m = (v.bday or ""):match("^(%d+)%s*/%s*(%d+)$")
        d, m = tonumber(d), tonumber(m)
        if d and m and d >= 1 and d <= 31 and m >= 1 and m <= 12 then p.bday = { d = d, m = m } end
        local ok, err = ER:Append("pl.profile", p)
        if not ok then ER:Alert("No se pudo guardar: " .. tostring(err)) end
    end)
end

function P:LinkAlt()
    local me = U.Me()
    local v = view()
    local claimsToMe = {}
    for alt, main in pairs(v.claims) do
        if main == me and v.mainOf[alt] ~= me then claimsToMe[#claimsToMe + 1] = alt end
    end
    local intro = "Si este personaje es un alter, escribe el nombre de tu principal. Tu principal tendrá que confirmarlo "
        .. "(le saldrá un aviso). Después las EC de los dos se juntan en el principal."
    if #claimsToMe > 0 then
        intro = intro .. "\n\n" .. ER.HEX.goldL .. "Pendientes de que confirmes:|r " .. table.concat(claimsToMe, ", ")
    end
    ER:Form("Enlazar alter", {
        { key = "main", label = "Mi personaje principal", default = v.claims[me] or "" },
        #claimsToMe > 0 and { key = "ok", label = "Confirmar los alters pendientes", type = "check", default = true } or nil,
    }, function(r)
        local main = U.Name(r.main)
        if main and main ~= me then ER:Append("pl.alt", { main = main })
        elseif (r.main or "") == "" and v.claims[me] then ER:Append("pl.alt", {}) end
        if r.ok then for _, alt in ipairs(claimsToMe) do ER:Append("pl.altok", { alt = alt, ok = true }) end end
    end, "Guardar", intro)
end

-- Aviso al principal cuando un alter lo reclama
ER:On("ER_ENTRY", function(e)
    if e.k == "pl.alt" and e.p.main == U.Me() and e.a ~= U.Me() and ER.Roster.ready and time() - e.t < 3600 then
        ER:Toast("Enlace de alter", e.a .. " dice que es tu alter. Pulsa para confirmarlo.", "Interface\\Icons\\INV_Misc_GroupNeedMore").onClick =
            function() ER:Show("players") P:LinkAlt() end
    end
end)

-------------------------------------------------------------------------------
-- Ficha
-------------------------------------------------------------------------------
function page:BuildSheet(f)
    local s = K:Panel(f, COL.panel, COL.border)
    local sc = K:Scroll(s)
    sc:SetPoint("TOPLEFT", 8, -8)
    sc:SetPoint("BOTTOMRIGHT", -4, 8)
    local c = sc.child
    s.scroll = sc
    s.empty = K:Empty(s, "Interface\\Icons\\INV_Misc_GroupNeedMore", "Elige a alguien", "Pulsa un jugador de la lista para ver su ficha: equipo, EC, alters, títulos y su crónica.")
    s.empty:SetPoint("CENTER", 0, 40)
    s.empty:SetWidth(300)
    s.empty.text:SetWidth(300)

    s.name = K:Text(c, 16)
    s.name:SetPoint("TOPLEFT", 4, -4)
    s.name:SetWidth(320)
    s.info = K:Text(c, 11, COL.muted)
    s.info:SetPoint("TOPLEFT", s.name, "BOTTOMLEFT", 0, -4)
    s.info:SetWidth(320)
    s.ec = K:Text(c, 13, COL.goldL)
    s.ec:SetPoint("TOPLEFT", s.info, "BOTTOMLEFT", 0, -6)
    s.note = K:Text(c, 11, COL.text)
    s.note:SetPoint("TOPLEFT", s.ec, "BOTTOMLEFT", 0, -6)
    s.note:SetWidth(320)

    s.slots = {}
    for i, slot in ipairs(SLOTS) do
        local ic = K:Icon(c, 30)
        ic.slot = slot
        s.slots[i] = ic
    end
    s.equipTitle = K:Text(c, 12, COL.goldL)
    s.equipTitle:SetText("Equipo")
    s.talents = K:Text(c, 11)
    s.talents:SetWidth(320)
    s.lower = K:Text(c, 11)
    s.lower:SetWidth(320)
    s.lower:SetJustifyV("TOP")
    s.lower:SetSpacing(3)
    return s
end

function page:ShowSheet(name)
    local s = self.sheet
    self.sel = name
    if not name then
        s.scroll:Hide()
        s.empty:Show()
        return
    end
    s.scroll:Show()
    s.empty:Hide()
    local m = ER.Roster:Get(name) or {}
    local sheet, st = ER:Cached("sheet", name)
    s.name:SetText(P:Display(name, true))
    local info = {}
    if m.rank then info[#info + 1] = m.rank end
    if m.level then info[#info + 1] = "nivel " .. m.level end
    if m.class then info[#info + 1] = m.class end
    if sheet and sheet.role then info[#info + 1] = P.ROLE_TEXT[sheet.role] end
    if sheet and sheet.ilvl and sheet.ilvl > 0 then info[#info + 1] = "objetos " .. sheet.ilvl end
    s.info:SetText(table.concat(info, " · "))
    local b = ER.EC:Balance(name)
    local pos = ER.EC:Position(name)
    s.ec:SetText(U.Num(b.net) .. " EC" .. (pos and ("  |cff94a0a8(#" .. pos .. ")|r") or ""))
    local pr = P:Profile(P:Main(name))
    s.note:SetText(pr.note and pr.note ~= "" and ('"' .. pr.note .. '"') or "")

    -- equipo en dos columnas de 8 + armas abajo
    local y0 = -(s.note:GetStringHeight() + 90)
    s.equipTitle:ClearAllPoints()
    s.equipTitle:SetPoint("TOPLEFT", 4, y0)
    if sheet and st then s.equipTitle:SetText("Equipo |cff94a0a8(" .. U.Ago(st) .. ")|r") else s.equipTitle:SetText("Equipo |cff94a0a8(aún no lo ha publicado)|r") end
    y0 = y0 - 18
    for i, ic in ipairs(s.slots) do
        local col, row
        if i <= 7 then col, row = 0, i - 1
        elseif i <= 14 then col, row = 1, i - 8
        else col, row = (i - 15), 7 end
        ic:ClearAllPoints()
        if i > 14 then
            ic:SetPoint("TOPLEFT", 4 + (i - 15) * 104, y0 - 7 * 34)
        else
            ic:SetPoint("TOPLEFT", 4 + col * 160, y0 - row * 34)
        end
        local code = sheet and sheet.gear and sheet.gear[ic.slot]
        if code then
            ic:SetItem(tonumber(code:match("^(%d+)")))
            ic.item.link = "item:" .. code
        else
            ic:SetIcon("Interface\\PaperDoll\\UI-Backpack-EmptySlot")
            ic.tip = SLOT_NAME[ic.slot] .. ": vacío"
        end
        if not ic.label then
            ic.label = K:Text(ic, 10, COL.muted)
            ic.label:SetPoint("LEFT", ic, "RIGHT", 5, 0)
            ic.label:SetWidth(120)
        end
        if i > 14 then ic.label:SetText("") else
            local it = ic.item
            ic.label:SetText(it and (it.ilvl and (it.ilvl .. " ") or "") .. (it and it.name or SLOT_NAME[ic.slot]) or SLOT_NAME[ic.slot])
        end
        ic:Show()
    end
    local y = y0 - 8 * 34 - 6
    local t = {}
    if sheet and sheet.trees then
        for i, tr in ipairs(sheet.trees) do
            t[#t + 1] = (i == sheet.spec and ER.HEX.goldL or "") .. (tr.name or "?") .. " " .. (tr.pts or 0) .. "|r"
        end
    end
    s.talents:ClearAllPoints()
    s.talents:SetPoint("TOPLEFT", 4, y)
    s.talents:SetText(#t > 0 and ("Talentos: " .. table.concat(t, " / ")) or "")
    y = y - 22

    local lines = {}
    local g = ER.HEX.goldL
    local alts = P:Alts(name)
    local main = P:Main(name)
    if main ~= name then lines[#lines + 1] = g .. "Alter de|r " .. U.Colored(main) end
    if #alts > 0 then
        local a = {}
        for _, n in ipairs(alts) do a[#a + 1] = U.Colored(n) end
        lines[#lines + 1] = g .. "Alters:|r " .. table.concat(a, ", ")
    end
    local titles = P:TitlesOf(name)
    if #titles > 0 then
        local a = {}
        for _, tt in ipairs(titles) do a[#a + 1] = "|cff" .. (tt.color or "f2d16b") .. (tt.name or "?") .. "|r" end
        lines[#lines + 1] = g .. "Títulos:|r " .. table.concat(a, ", ")
    end
    if sheet and sheet.prof and #sheet.prof > 0 then
        local a = {}
        for _, pf in ipairs(sheet.prof) do a[#a + 1] = pf.name .. " " .. pf.rank end
        lines[#lines + 1] = g .. "Profesiones:|r " .. table.concat(a, ", ")
    end
    local locks = ER:Cached("locks", name)
    if locks and locks.list and #locks.list > 0 then
        local a = {}
        for _, l in ipairs(locks.list) do
            if (l.until_ or 0) > time() then a[#a + 1] = l.name .. " " .. (l.size or "") end
        end
        if #a > 0 then lines[#lines + 1] = g .. "Bloqueado en:|r " .. table.concat(a, ", ") end
    end
    if pr.bday then lines[#lines + 1] = g .. "Cumpleaños:|r " .. pr.bday.d .. " de " .. ({ "enero", "febrero", "marzo", "abril", "mayo", "junio", "julio", "agosto", "septiembre", "octubre", "noviembre", "diciembre" })[pr.bday.m] end
    if m.note and m.note ~= "" then lines[#lines + 1] = g .. "Nota:|r " .. m.note end
    if pr.bio and pr.bio ~= "" then
        lines[#lines + 1] = ""
        lines[#lines + 1] = g .. "Crónica|r  |cff94a0a8(Mi historia para leerla entera)|r"
        lines[#lines + 1] = ER.ChronicleMarkup.Excerpt(pr.bio, 200)
    end
    s.lower:ClearAllPoints()
    s.lower:SetPoint("TOPLEFT", 4, y)
    s.lower:SetText(table.concat(lines, "\n"))
    s.scroll:SetChildHeight(-y + s.lower:GetStringHeight() + 20)
end

function page:open(name)
    if type(name) == "string" then
        self.sel = U.Name(name)
        self.query = ""
    end
end

function page:refresh()
    local r = rows(self.filter, self.query or "")
    self.list:SetRows(r)
    local on = 0
    for _, x in ipairs(r) do if x.on then on = on + 1 end end
    self.count:SetText(U.Plural(#r, "jugador", "jugadores") .. " · " .. on .. " conectados")
    if self.sel then
        for _, x in ipairs(r) do if x.name == self.sel then self.list.selected = x end end
        self.list:Draw()
    end
    self:ShowSheet(self.sel)
end

function page:search(q)
    local out = {}
    for _, m in ipairs(ER.Roster:List()) do
        if U.Match(m.name, q) then
            out[#out + 1] = { text = U.Colored(m.name) .. " |cff94a0a8" .. (m.rank or "") .. "|r", icon = "Interface\\Icons\\INV_Misc_GroupNeedMore",
                fn = function() ER:Open("players", m.name) end }
            if #out >= 5 then break end
        end
    end
    return out
end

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
