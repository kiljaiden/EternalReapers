if EternalReapersLite.reposo then return end --[[
    Modules/Missions/Missions.lua - misiones de la hermandad: registro, seguimiento automático y página en tarjetas.
    Las semanales (comunes, inusuales y raras) las elige el addon cada lunes; todos ven las mismas sin que nadie las
    publique (id "w<semana>:<clave>"). Las épicas y legendarias son cadenas siempre activas (id "c:<clave>").
    Los oficiales pueden añadir misiones propias (ms.create).
      ms.create  { id, tpl, title, rarity, cat, ec, steps, title_reward?, ends? }   oficial
      ms.archive { id }                                                           oficial
      ms.claim   { id }                         el jugador: «la he completado» (se envía sola)
      ms.manual  { id, name, step }             oficial: confirma un paso MANUAL
      ms.paid    { id, name }  ms.deny { id, name, reason }                       oficial
    El progreso de cada uno vive en su personaje (ER.char.ms[id] = { step, n, base, since }) y se publica.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local CAT = ER.MissionCatalog

local MS = {}
ER.Missions = MS

-- Misiones que no están en el registro: semanales y cadenas del catálogo
local virtual = {}
local function resolve(id)
    if type(id) ~= "string" then return nil end
    if virtual[id] then return virtual[id] end
    local week, key = id:match("^w(%d+):(.+)$")
    local m
    if week then
        local t = CAT.BY_KEY[key]
        if t and t.rarity ~= "epic" and t.rarity ~= "legendary" then
            week = tonumber(week)
            m = { id = id, tpl = key, title = t.title, rarity = t.rarity, cat = t.cat, ec = t.ec, steps = t.steps, desc = t.desc,
                weekly = true, week = week, start = U.WeekStart(week), ends = U.WeekStart(week + 1) }
        end
    else
        key = id:match("^c:(.+)$")
        local t = key and CAT.BY_KEY[key]
        if t and (t.rarity == "epic" or t.rarity == "legendary") then
            m = { id = id, tpl = key, title = t.title, rarity = t.rarity, cat = t.cat, ec = t.ec, steps = t.steps, desc = t.desc,
                title_reward = t.title_reward, chain = true, start = 0 }
        end
    end
    virtual[id] = m
    return m
end
MS.Resolve = resolve

local function claims(v, id)
    if v.claims[id] then return v.claims[id] end
    if resolve(id) then v.claims[id] = {} return v.claims[id] end
end

ER:Reducer("ms", {
    reset = function(v) v.list, v.claims, v.manual = {}, {}, {} end,
    apply = function(v, e)
        local p, k = e.p, e.k
        if k == "ms.create" then
            if type(p.id) ~= "string" or v.list[p.id] or resolve(p.id) or type(p.steps) ~= "table" or #p.steps == 0 then return end
            v.list[p.id] = { id = p.id, tpl = p.tpl, title = p.title, rarity = p.rarity or "common", cat = p.cat,
                ec = tonumber(p.ec) or 0, steps = p.steps, title_reward = p.title_reward, ends = p.ends, start = e.t, by = e.a, custom = true }
            v.claims[p.id] = {}
        elseif k == "ms.archive" then
            local m = v.list[p.id or ""]
            if m then m.archived = true end
        elseif k == "ms.claim" then
            local m = v.list[p.id or ""] or resolve(p.id)
            -- una semanal solo se puede reclamar en su semana (o el lunes siguiente)
            if not m or (m.weekly and e.t > m.ends + 86400) then return end
            local c = claims(v, p.id)
            if c and not c[e.a] then c[e.a] = { t = e.t } end
        elseif k == "ms.paid" or k == "ms.deny" then
            local c = claims(v, p.id or "")
            if c and type(p.name) == "string" then
                c[p.name] = c[p.name] or { t = e.t }
                if k == "ms.paid" then c[p.name].paid = e.t else c[p.name].denied, c[p.name].reason = e.t, p.reason end
            end
        elseif k == "ms.manual" then
            if type(p.name) ~= "string" then return end
            v.manual[(p.id or "") .. ":" .. p.name .. ":" .. (p.step or 1)] = e.t
        end
    end,
})
for _, k in ipairs({ "ms.create", "ms.archive", "ms.paid", "ms.deny", "ms.manual" }) do ER:Rule(k, LV.OFFICER) end
ER:Rule("ms.claim", LV.MEMBER)

local function view() return ER:View("ms") or { list = {}, claims = {}, manual = {} } end

function MS:Get(id) return view().list[id] or resolve(id) end
function MS:Claim(id, name) local c = view().claims[id] return c and c[name or U.Me()] end
function MS:Claims(id) return view().claims[id] or {} end
function MS:ManualOk(id, name, step) return view().manual[id .. ":" .. name .. ":" .. step] ~= nil end

-- Las de esta semana
function MS:Weekly(week)
    week = week or U.Week()
    local out = {}
    for _, t in ipairs(CAT:Weekly(week)) do out[#out + 1] = resolve("w" .. week .. ":" .. t.key) end
    return out
end

function MS:Chains()
    local out = {}
    for _, t in ipairs(CAT.LIST) do
        if t.rarity == "epic" or t.rarity == "legendary" then out[#out + 1] = resolve("c:" .. t.key) end
    end
    return out
end

local function sortList(out)
    table.sort(out, function(a, b)
        local ra, rb = CAT.RARITY[a.rarity].order, CAT.RARITY[b.rarity].order
        if ra ~= rb then return ra > rb end
        return (a.title or "") < (b.title or "")
    end)
    return out
end

function MS:Active()
    local out, now = {}, time()
    for _, m in pairs(view().list) do
        if not m.archived and (not m.ends or m.ends > now) then out[#out + 1] = m end
    end
    for _, m in ipairs(self:Weekly()) do out[#out + 1] = m end
    for _, m in ipairs(self:Chains()) do out[#out + 1] = m end
    return sortList(out)
end

function MS:All()
    local out = {}
    for _, m in pairs(view().list) do out[#out + 1] = m end
    for _, m in ipairs(self:Weekly()) do out[#out + 1] = m end
    for _, m in ipairs(self:Chains()) do out[#out + 1] = m end
    return sortList(out)
end

-------------------------------------------------------------------------------
-- Progreso personal
-------------------------------------------------------------------------------
local function hk() local n = GetPVPLifetimeStats() return n or 0 end

local function state(m)
    ER.char.ms = ER.char.ms or {}
    local s = ER.char.ms[m.id]
    if not s then
        s = { step = 1, n = 0, since = time() }
        ER.char.ms[m.id] = s
        MS:StartStep(m, s)
    end
    return s
end
MS.State = state

function MS:StartStep(m, s)
    local st = m.steps[s.step]
    s.n, s.since = 0, time()
    if st and st.t == "HK" then s.base = hk() end
end

-- Bandas de la hermandad a las que he ido desde «since» (sale del registro de EC)
local function attended(since)
    local ec = ER:View("ec")
    local me = ER.Players:Main(U.Me())
    local n = 0
    for _, r in pairs(ec and ec.raids or {}) do
        if (r.start or 0) >= since and r.attendees[me] then n = n + 1 end
    end
    return n
end

-- Valor actual del paso (lo que no se cuenta por eventos se mira en el momento)
function MS:Value(m, s)
    local st = m.steps[s.step]
    if not st then return 0 end
    if st.t == "ITEM" then return GetItemCount(st.item or 0, true) or 0 end
    if st.t == "HK" then return math.max(0, hk() - (s.base or hk())) end
    if st.t == "ATTEND" then return attended(s.since or 0) end
    if st.t == "ACHV" then
        local _, _, _, done = GetAchievementInfo(st.achv or 0)
        return done and 1 or 0
    end
    if st.t == "MANUAL" then return self:ManualOk(m.id, U.Me(), s.step) and 1 or 0 end
    if st.t == "DONATE" then
        local bk = ER:View("bk")
        local n = 0
        for _, d in pairs(bk and bk.donations or {}) do
            if d.by == U.Me() and d.ok and d.t >= (s.since or 0) then n = n + 1 end
        end
        return n
    end
    return s.n or 0
end

function MS:Done(m)
    local s = state(m)
    return s.step > #m.steps
end

local function advance()
    if not (ER.listo and ER.fichas) then return end     -- Lite: primero ponerse al día (Puesta.lua)
    local changed
    for _, m in ipairs(MS:Active()) do
        local s = state(m)
        local guard = 0
        while s.step <= #m.steps and guard < 12 do
            guard = guard + 1
            local st = m.steps[s.step]
            if MS:Value(m, s) >= (st.goal or 1) then
                s.step = s.step + 1
                changed = true
                if s.step <= #m.steps then
                    MS:StartStep(m, s)
                    ER:Toast("Paso completado", (m.title or "") .. " (" .. (s.step - 1) .. "/" .. #m.steps .. ")", "Interface\\Icons\\INV_Misc_Note_06")
                end
            else
                break
            end
        end
        if s.step > #m.steps and not MS:Claim(m.id) and not s.claimed then
            if ER:Append("ms.claim", { id = m.id }) then s.claimed = true end
            ER:Toast("¡Misión completada!", (m.title or "") .. (m.ec > 0 and (" · " .. m.ec .. " EC") or ""), "Interface\\Icons\\Achievement_Quests_Completed_08")
            PlaySound("LEVELUP")
        end
    end
    if changed then
        local pub = {}
        for id, s in pairs(ER.char.ms or {}) do pub[id] = { s.step, s.n } end
        ER:Publish("msprog", pub)
        ER:Fire("ER_DATA", { ms = true })
    end
end
MS.Advance = advance

local function bump(match, amount)
    for _, m in ipairs(MS:Active()) do
        local s = state(m)
        local st = m.steps[s.step]
        if st and match(st) then s.n = (s.n or 0) + (amount or 1) end
    end
    advance()
end

ER:On("ER_BOSS_KILL", function(raid, boss, mode)
    bump(function(st)
        if st.t == "KILL" then return st.raid == raid and st.boss == boss and (not st.mode or st.mode == mode) end
        return st.t == "RAID" and st.raid == raid
    end)
end)
ER:On("LFG_COMPLETION_REWARD", function() bump(function(st) return st.t == "LFG" end) end)

local bgCounted
ER:On("UPDATE_BATTLEFIELD_SCORE", function()
    local w = GetBattlefieldWinner()
    if not w or bgCounted then return end
    bgCounted = true
    local mine = UnitFactionGroup("player") == "Horde" and 0 or 1
    if w == mine then bump(function(st) return st.t == "BG" end) end
end)
ER:On("PLAYER_ENTERING_WORLD", function() bgCounted = nil end)

local lastDaily
local function daily()
    local n = GetDailyQuestsCompleted() or 0
    if lastDaily and n > lastDaily then bump(function(st) return st.t == "DAILY" end, n - lastDaily) end
    lastDaily = n
end
ER:On("QUEST_LOG_UPDATE", function() ER:Debounce("daily", 2, daily) end)
ER:On("ER_DATA", function(c) if c.ms or c.ec or c.bk or c["*"] then ER:Debounce("msadv", 2, advance) end end)
ER:On("BAG_UPDATE", function() ER:Debounce("msadv", 5, advance) end)
ER:On("PLAYER_PVP_KILLS_CHANGED", function() ER:Debounce("msadv", 5, advance) end)
ER:On("ACHIEVEMENT_EARNED", function() ER:Debounce("msadv", 2, advance) end)
ER:On("ER_GUILD_READY", function() ER:After(20, function() daily() advance() end) end)


-------------------------------------------------------------------------------
-- Página: tarjetas
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "missions", section = "semana", order = 4, title = "Misiones", icon = "Interface\\Icons\\Achievement_Quests_Completed_08",
    subtitle = "Se cuentan solas; al completarlas ganas EC y algunas dan título.",
    slash = { "misiones" },
})

local CARD_H, GAP = 168, 10
local DONE_HEX = "5cd673"

local function stepLine(m, i, s)
    local st = m.steps[i]
    local mark
    if s.step > i then mark = "|cff" .. DONE_HEX .. "[hecho]|r "
    elseif s.step == i then mark = ER.HEX.goldL .. "[ahora]|r "
    else mark = "|cff5a6470[  ]|r " end
    return mark .. i .. ". " .. (st.text or CAT.TYPE_TEXT[st.t] or "") .. (st.goal > 1 and (" (" .. st.goal .. ")") or "")
end

local function tooltip(c)
    local m = c.m
    if not m then return end
    local r = CAT.RARITY[m.rarity]
    GameTooltip:SetOwner(c, "ANCHOR_RIGHT")
    GameTooltip:AddLine("|cff" .. r.hex .. m.title .. "|r")
    GameTooltip:AddLine(r.text .. (m.chain and (" · cadena de " .. #m.steps .. " pasos") or "") .. (m.weekly and " · semanal" or ""), 0.6, 0.63, 0.66)
    if m.desc then GameTooltip:AddLine(m.desc, 1, 1, 1, true) end
    local s = MS.State(m)
    if #m.steps > 1 then
        GameTooltip:AddLine(" ")
        for i = 1, #m.steps do GameTooltip:AddLine(stepLine(m, i, s), 0.85, 0.87, 0.9) end
    end
    GameTooltip:AddLine(" ")
    GameTooltip:AddLine("Recompensa: " .. (m.ec or 0) .. " EC", 1, 0.82, 0.3)
    if m.title_reward then GameTooltip:AddLine("Título: " .. m.title_reward.name .. " (solo se ve en la hermandad)", 1, 0.82, 0.3) end
    GameTooltip:Show()
end

local function makeCard(parent)
    local c = K:Panel(parent, COL.panel, COL.border)
    c:SetHeight(CARD_H)
    c:EnableMouse(true)
    c:SetScript("OnEnter", tooltip)
    c:SetScript("OnLeave", function() GameTooltip:Hide() end)
    c.glow = c:CreateTexture(nil, "BACKGROUND", nil, 1)
    c.glow:SetPoint("TOPLEFT", 1, -1)
    c.glow:SetPoint("TOPRIGHT", -1, -1)
    c.glow:SetHeight(60)
    c.glow:SetTexture(ER.WHITE)
    c.glow:SetGradientAlpha("VERTICAL", 1, 1, 1, 0, 1, 1, 1, 0.16)
    c.icon = K:Icon(c, 44)
    c.icon:SetPoint("TOPLEFT", 10, -10)
    c.icon:EnableMouse(false)
    c.title = K:Text(c, 14)
    c.title:SetPoint("TOPLEFT", c.icon, "TOPRIGHT", 10, -1)
    c.title:SetPoint("RIGHT", -10, 0)
    c.title:SetHeight(34)
    c.title:SetJustifyV("TOP")
    c.kind = K:Text(c, 11, COL.muted)
    c.kind:SetPoint("BOTTOMLEFT", c.icon, "BOTTOMRIGHT", 10, 0)
    c.kind:SetPoint("RIGHT", -10, 0)
    c.step = K:Text(c, 12)
    c.step:SetPoint("TOPLEFT", c.icon, "BOTTOMLEFT", 0, -10)
    c.step:SetPoint("RIGHT", -10, 0)
    c.step:SetHeight(30)
    c.step:SetJustifyV("TOP")
    c.dots = {}
    for i = 1, 10 do
        local d = c:CreateTexture(nil, "ARTWORK")
        d:SetTexture(ER.WHITE)
        d:SetHeight(5)
        c.dots[i] = d
    end
    c.bar = K:Bar(c)
    c.bar:SetHeight(16)
    c.bar:SetPoint("BOTTOMLEFT", 10, 30)
    c.bar:SetPoint("BOTTOMRIGHT", -10, 30)
    c.reward = K:Text(c, 12, COL.goldL)
    c.reward:SetPoint("BOTTOMLEFT", 10, 9)
    c.status = K:Text(c, 11, nil, nil, "RIGHT")
    c.status:SetPoint("BOTTOMRIGHT", -10, 9)
    c.status:SetPoint("LEFT", c.reward, "RIGHT", 6, 0)
    return c
end

local function fill(c, m, w)
    c.m = m
    c:SetWidth(w)
    local r = CAT.RARITY[m.rarity] or CAT.RARITY.common
    c:SetBackdropBorderColor(r.color[1] * 0.75, r.color[2] * 0.75, r.color[3] * 0.75, 1)
    c.glow:SetVertexColor(r.color[1], r.color[2], r.color[3])
    c.icon:SetBackdropBorderColor(r.color[1], r.color[2], r.color[3], 1)
    local s = MS.State(m)
    local total = #m.steps
    local cur = m.steps[math.min(s.step, total)]
    c.icon:SetIcon(CAT.Icon(cur))
    c.title:SetText("|cff" .. r.hex .. m.title .. "|r")
    local kind = r.text .. " · " .. (CAT.CATS[m.cat] or "")
    if m.weekly then kind = kind .. " · acaba " .. U.Until(m.ends) end
    if m.custom then kind = kind .. " · de los oficiales" end
    c.kind:SetText(kind)
    -- puntos de la cadena
    local dw = total > 1 and math.floor((w - 20 - (total - 1) * 3) / total) or 0
    for i = 1, 10 do
        local d = c.dots[i]
        if i <= total and total > 1 then
            d:ClearAllPoints()
            d:SetWidth(dw)
            d:SetPoint("BOTTOMLEFT", 10 + (i - 1) * (dw + 3), 52)
            if s.step > i then d:SetVertexColor(r.color[1], r.color[2], r.color[3], 1)
            elseif s.step == i then d:SetVertexColor(COL.gold[1], COL.gold[2], COL.gold[3], 1)
            else d:SetVertexColor(0.2, 0.24, 0.27, 1) end
            d:Show()
        else
            d:Hide()
        end
    end
    if s.step > total then
        c.step:SetText("|cff" .. DONE_HEX .. (total > 1 and ("¡Cadena completa! " .. total .. "/" .. total .. " pasos") or "¡Completada!") .. "|r")
        c.bar:Set(1, 1, "Hecha")
    else
        local val = math.min(MS:Value(m, s), cur.goal)
        c.step:SetText((total > 1 and (ER.HEX.goldL .. "Paso " .. s.step .. " de " .. total .. ":|r ") or "") .. (cur.text or CAT.TYPE_TEXT[cur.t] or ""))
        c.bar:Set(val, cur.goal, val .. " / " .. cur.goal)
    end
    c.reward:SetText((m.ec or 0) .. " EC" .. (m.title_reward and ("  |cff" .. m.title_reward.color .. "+ título|r") or ""))
    local claim = MS:Claim(m.id)
    if claim and claim.paid then c.status:SetText("|cff5cd673Pagada|r")
    elseif claim and claim.denied then c.status:SetText("|cffeb544dRechazada|r")
    elseif claim then c.status:SetText("|cfffab340Esperando pago|r")
    else c.status:SetText("") end
    c:Show()
end

function page:build(f)
    self.mode = self.mode or "week"
    self.seg = K:Segments(f, {
        { key = "week", text = "Esta semana" }, { key = "epic", text = "Épicas" }, { key = "legendary", text = "Legendarias" },
        { key = "done", text = "Completadas" }, { key = "help", text = "Cómo funcionan" },
    }, function() return self.mode end, function(v) self.mode = v ER:RefreshPage() end)
    self.seg:SetPoint("TOPLEFT")
    self.info = K:Text(f, 11, COL.muted, nil, "RIGHT")
    self.info:SetPoint("TOPRIGHT", 0, -6)
    self.scroll = K:Scroll(f)
    self.scroll:SetPoint("TOPLEFT", 0, -34)
    self.scroll:SetPoint("BOTTOMRIGHT")
    self.cards = {}
    self.help = K:Text(self.scroll.child, 13)
    self.help:SetPoint("TOPLEFT", 4, -4)
    self.help:SetWidth(550)
    self.help:SetJustifyV("TOP")
    self.help:SetSpacing(4)
    self.empty = K:Empty(f, "Interface\\Icons\\Achievement_Quests_Completed_08", "Nada por aquí", "Cuando completes misiones las verás aquí.")
    self.empty:SetPoint("CENTER", 0, 20)
end

function page:refresh()
    self.seg:Refresh()
    local list = {}
    if self.mode == "week" then
        for _, m in ipairs(MS:Active()) do if not m.chain and not MS:Done(m) then list[#list + 1] = m end end
    elseif self.mode == "epic" or self.mode == "legendary" then
        for _, m in ipairs(MS:Chains()) do if m.rarity == self.mode and not MS:Done(m) then list[#list + 1] = m end end
        -- primero las empezadas
        table.sort(list, function(a, b)
            local sa, sb = MS.State(a).step, MS.State(b).step
            if sa ~= sb then return sa > sb end
            return a.title < b.title
        end)
    elseif self.mode == "done" then
        for _, m in ipairs(MS:All()) do if MS:Done(m) then list[#list + 1] = m end end
    end
    self.info:SetText("")
    K.Show(self.help, self.mode == "help")
    K.Show(self.empty, self.mode ~= "help" and #list == 0)
    if self.mode == "help" then
        for _, c in ipairs(self.cards) do c:Hide() end
        local g = ER.HEX.goldL
        local t = { g .. "¿Cómo funcionan las misiones?|r",
            "No hay que aceptarlas: todas las que ves están activas para ti. El addon cuenta solo lo que haces (jefes, bandas de la hermandad, mazmorras del buscador, campos de batalla, muertes con honor, diarias, objetos, logros y donaciones).",
            "Al completar una se avisa a los oficiales y se te pagan los EC solos. Las pocas que no se pueden comprobar las confirma un oficial.", "",
            g .. "Rarezas|r" }
        for _, key in ipairs({ "common", "uncommon", "rare", "epic", "legendary" }) do
            local r = CAT.RARITY[key]
            local d = ({ common = "retos sencillos de la semana", uncommon = "un poco más difíciles y mejor pagados",
                rare = "metas grandes de la semana", epic = "cadena de 5 pasos, siempre activa, con título al final",
                legendary = "cadena de 10 pasos, siempre activa, con título legendario" })[key]
            t[#t + 1] = "|cff" .. r.hex .. r.text .. "|r: " .. d
        end
        t[#t + 1] = ""
        t[#t + 1] = "Cada lunes el addon elige solo " .. CAT.WEEKLY.common .. " comunes, " .. CAT.WEEKLY.uncommon .. " inusuales y " .. CAT.WEEKLY.rare ..
            " raras nuevas: todos los miembros ven las mismas."
        t[#t + 1] = "Pasa el ratón por una tarjeta para ver todos los pasos de una cadena."
        t[#t + 1] = ""
        t[#t + 1] = "Los títulos solo se ven dentro de la hermandad. Cuál llevas se elige en el addon completo."
        self.help:SetText(table.concat(t, "\n"))
        self.scroll:SetChildHeight(self.help:GetStringHeight() + 20)
        return
    end
    local width = self.scroll:GetWidth() - 14
    if width < 300 then width = 740 end
    local cols = width >= 700 and 3 or 2
    local w = math.floor((width - (cols - 1) * GAP) / cols)
    for i, m in ipairs(list) do
        local c = self.cards[i] or makeCard(self.scroll.child)
        self.cards[i] = c
        local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
        c:ClearAllPoints()
        c:SetPoint("TOPLEFT", col * (w + GAP), -row * (CARD_H + GAP))
        fill(c, m, w)
    end
    for i = #list + 1, #self.cards do self.cards[i]:Hide() end
    self.scroll:SetChildHeight(math.ceil(#list / cols) * (CARD_H + GAP))
end
