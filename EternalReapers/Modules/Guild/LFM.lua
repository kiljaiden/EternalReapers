--[[
    Modules/Guild/LFM.lua - LFM de banda (pestaña «LFM banda» de Reclutar).
      Para cuando montas una banda y te falta gente: eliges la banda y el reparto (tanques, sanadores, DPS),
      el addon cuenta quién hay ya en el grupo, anuncia lo que falta en los canales elegidos (a mano o cada X minutos)
      y contesta los susurros: si dicen rol y GS y hay hueco, les invita al grupo; si no, les dice qué falta.
      Ajustes de cada personaje en ER.char.lfm. Lo que hace se apunta en RC.LFM.log (solo esta sesión).
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local RL = ER.RecruitLogic
local RC = ER.Recruit

local LFM = {}
RC.LFM = LFM

local ROLE_TEXT = { TANK = "Tanque", HEAL = "Sanador", DPS = "DPS" }
local ROLE_PL = { TANK = "tanques", HEAL = "sanadores", DPS = "DPS" }

local DEFAULTS = {
    on = false, raid = "icc25", minGS = 0, note = "", keyword = "inv", every = 2, maxMinutes = 60,
    channels = {}, autoInvite = true, tanks = 2, heals = 6, sent = 0,
}
function LFM:Cfg()
    ER.char.lfm = U.Defaults(ER.char.lfm or {}, DEFAULTS)
    return ER.char.lfm
end

LFM.log = {}
local function logLine(t)
    table.insert(LFM.log, 1, date("%H:%M") .. "  " .. t)
    while #LFM.log > 40 do table.remove(LFM.log) end
    ER:Fire("ER_DATA", { rc = true })
end

LFM.roleOf = {}    -- rol que dijo cada uno al pedir sitio (para contarle aunque no lleve el addon)
LFM.pending = {}   -- [nombre] = { role, t } invitados que aún no han entrado

function LFM:Raid() return RL.RAID_BY_KEY[self:Cfg().raid] or RL.RAIDS[1] end

-- reparto deseado: tanques y sanadores elegidos; el resto, DPS
function LFM:Plan()
    local c, size = self:Cfg(), self:Raid().size
    local tanks = math.max(0, math.min(size, c.tanks or 2))
    local heals = math.max(0, math.min(size - tanks, c.heals or (size == 10 and 3 or 6)))
    return { TANK = tanks, HEAL = heals, DPS = size - tanks - heals }
end

local function members()
    local out = {}
    local n = GetNumRaidMembers()
    if n > 0 then
        for i = 1, n do
            local name = GetRaidRosterInfo(i)
            if name then out[#out + 1] = name end
        end
    else
        out[1] = UnitName("player")
        for i = 1, GetNumPartyMembers() do
            local name = UnitName("party" .. i)
            if name then out[#out + 1] = name end
        end
    end
    return out
end

local function roleOf(name)
    if LFM.roleOf[name] then return LFM.roleOf[name] end
    local sheet = ER:Cached("sheet", name)
    if sheet and sheet.role then return sheet.role end
end

-- { TANK, HEAL, DPS, unknown, total } de quien hay en el grupo + invitados pendientes
function LFM:Have()
    local have = { TANK = 0, HEAL = 0, DPS = 0, unknown = 0, total = 0, pending = 0 }
    local inGroup = {}
    for _, name in ipairs(members()) do
        inGroup[name] = true
        LFM.pending[name] = nil
        local r = roleOf(name)
        if r then have[r] = have[r] + 1 else have.DPS = have.DPS + 1 have.unknown = have.unknown + 1 end
        have.total = have.total + 1
    end
    for name, p in pairs(LFM.pending) do
        if time() - p.t > 120 or inGroup[name] then LFM.pending[name] = nil
        else have[p.role] = have[p.role] + 1 have.pending = have.pending + 1 end
    end
    return have
end

function LFM:Missing() return RL.Missing(self:Raid().size, self:Have(), self:Plan()) end

function LFM:Ad()
    local c = self:Cfg()
    return RL.LFM({ raid = c.raid, missing = self:Missing(), minGS = c.minGS, note = c.note, keyword = c.keyword })
end

local function canInvite()
    if GetNumRaidMembers() > 0 then return IsRaidLeader() or IsRaidOfficer() end
    if GetNumPartyMembers() > 0 then return IsPartyLeader() end
    return true
end

function LFM:Post()
    local c = self:Cfg()
    if self:Missing().total == 0 then logLine("La banda está completa: no se anuncia.") return 0 end
    local ad, n = self:Ad(), 0
    for name, on in pairs(c.channels) do
        if on then
            if name == "GUILD" then SendChatMessage(ad, "GUILD") n = n + 1
            else
                for _, ch in ipairs(RC.Channels()) do
                    if ch.name == name then SendChatMessage(ad, "CHANNEL", nil, ch.value) n = n + 1 end
                end
            end
        end
    end
    c.sent = (c.sent or 0) + n
    if n > 0 then logLine("LFM enviado a " .. U.Plural(n, "canal", "canales") .. ".")
    else logLine("No estás en ninguno de los canales elegidos.") end
    return n
end

function LFM:Start()
    local c = self:Cfg()
    local any
    for _, on in pairs(c.channels) do if on then any = true end end
    if not any then ER:Alert("Elige al menos un canal donde anunciar el LFM.") return end
    c.on, c.started, c.next = true, time(), time() + 2
    logLine("LFM encendido: " .. self:Raid().text .. ", cada " .. c.every .. " min.")
end

function LFM:Stop(why)
    local c = self:Cfg()
    if not c.on then return end
    c.on = false
    logLine("LFM apagado" .. (why and (": " .. why) or "") .. ".")
end

ER:Every(10, function()
    if not ER.char then return end
    local c = LFM:Cfg()
    if not c.on then return end
    if c.started and time() - c.started > (c.maxMinutes or 60) * 60 then LFM:Stop("pasó " .. c.maxMinutes .. " min") return end
    if LFM:Missing().total == 0 then LFM:Stop("la banda está completa") ER:Toast("LFM", "¡Banda completa!") return end
    if time() < (c.next or 0) or UnitAffectingCombat("player") then return end
    LFM:Post()
    c.next = time() + math.max(1, c.every) * 60
end)

-- Susurro de alguien que quiere entrar. Devuelve true si era para el LFM.
local lastReply = {}
local function reply(name, text)
    if lastReply[name] and time() - lastReply[name] < 20 then return end
    lastReply[name] = time()
    ER:After(1, function() SendChatMessage(text, "WHISPER", nil, name) end)
end

function LFM:Whisper(msg, name)
    local c = self:Cfg()
    if not c.on then return false end
    local t = RL.Plain(msg)
    local info = RL.Parse(msg)
    local kw = RL.Plain(c.keyword or "inv")
    if not (info.wantsInv or t:find(kw, 1, true) or (info.role and info.gs)) then return false end
    for _, m in ipairs(members()) do if m == name then return true end end
    local missing = self:Missing()
    local ok, why = RL.LFMCheck(info, missing, c.minGS)
    local raid = self:Raid().text
    if not ok then
        if why == "role" and (c.minGS or 0) > 0 and not info.gs then
            reply(name, "¡Hola! Para " .. raid .. " dime tu rol y GS, por ejemplo: «inv healer 5800».")
        elseif why == "role" then
            reply(name, "¡Hola! ¿Qué rol haces para " .. raid .. "? (tanque, sanador o DPS)")
        elseif why == "gs" then
            reply(name, "¡Hola! Dime también tu GearScore, por ejemplo: «inv " .. ({ TANK = "tanque", HEAL = "healer", DPS = "dps" })[info.role] .. " 5800».")
        elseif why == "lowgs" then
            reply(name, "Lo siento, para " .. raid .. " pedimos GS " .. c.minGS .. "+. ¡Gracias!")
            logLine(name .. " (GS " .. info.gs .. ") no llega al mínimo.")
        else
            reply(name, "Lo siento, ya tenemos todos los " .. ROLE_PL[info.role] .. ". ¡Gracias!")
            logLine(name .. " (" .. ROLE_TEXT[info.role] .. ") no cabe: ese rol está completo.")
        end
        return true
    end
    LFM.roleOf[name] = info.role
    if c.autoInvite and canInvite() then
        if GetNumRaidMembers() == 0 and GetNumPartyMembers() >= 4 and IsPartyLeader() then ConvertToRaid() end
        InviteUnit(name)
        LFM.pending[name] = { role = info.role, t = time() }
        reply(name, "¡Dentro! Te invito a " .. raid .. " como " .. RL.Plain(ROLE_TEXT[info.role]) .. ".")
        logLine("Invitado " .. name .. " (" .. ROLE_TEXT[info.role] .. (info.gs and (", GS " .. info.gs) or "") .. ").")
    else
        logLine(name .. " quiere entrar como " .. ROLE_TEXT[info.role] .. (info.gs and (", GS " .. info.gs) or "") .. ": invítale tú.")
        ER:Toast("LFM", name .. ": " .. ROLE_TEXT[info.role] .. (info.gs and (" · GS " .. info.gs) or ""))
    end
    ER:Fire("ER_DATA", { rc = true })
    return true
end

-- En cuanto cambia el grupo se recalcula lo que falta
ER:On("RAID_ROSTER_UPDATE", function() if ER.char and LFM:Cfg().on then ER:Fire("ER_DATA", { rc = true }) end end)
ER:On("PARTY_MEMBERS_CHANGED", function() if ER.char and LFM:Cfg().on then ER:Fire("ER_DATA", { rc = true }) end end)

-------------------------------------------------------------------------------
-- Pestaña
-------------------------------------------------------------------------------
local page = RC.page

function page:BuildLFM(f)
    local c = LFM:Cfg()
    local left = K:Card(f, "Montar la banda", "Interface\\Icons\\INV_Misc_GroupNeedMore")
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 0)
    local b = left.body
    local y = 0
    local raids = {}
    for _, r in ipairs(RL.RAIDS) do raids[#raids + 1] = { value = r.key, text = r.text } end
    local dd = K:Dropdown(b, 200, raids, function() return c.raid end, function(v)
        c.raid = v
        local size = RL.RAID_BY_KEY[v].size
        c.tanks, c.heals = 2, size == 10 and 3 or 6
        ER:RefreshPage()
    end, "Banda")
    dd:SetPoint("TOPLEFT", 0, y)
    self.lfmOn = K:Button(b, "", 170, 28, "primary")
    self.lfmOn:SetPoint("TOPRIGHT", 0, y)
    self.lfmOn:OnClick(function()
        if c.on then LFM:Stop("lo apagaste") else LFM:Start() end
        ER:RefreshPage()
    end)
    y = y - 40
    local st = K:Slider(b, "Tanques", 0, 5, 1, function() return c.tanks end, function(v) c.tanks = v ER:RefreshPage() end, 140)
    st:SetPoint("TOPLEFT", 0, y)
    local sh = K:Slider(b, "Sanadores", 0, 10, 1, function() return c.heals end, function(v) c.heals = v ER:RefreshPage() end, 140)
    sh:SetPoint("TOPLEFT", 160, y)
    y = y - 50
    local sg = K:Slider(b, "GS mínimo (0 = sin mínimo)", 0, 6500, 100, function() return c.minGS end, function(v) c.minGS = v ER:RefreshPage() end, 300)
    sg:SetPoint("TOPLEFT", 0, y)
    y = y - 50
    local se = K:Slider(b, "Anunciar cada (minutos)", 1, 10, 1, function() return c.every end, function(v) c.every = v end, 140)
    se:SetPoint("TOPLEFT", 0, y)
    local sm = K:Slider(b, "Apagarse tras (min)", 15, 120, 15, function() return c.maxMinutes end, function(v) c.maxMinutes = v end, 140)
    sm:SetPoint("TOPLEFT", 160, y)
    y = y - 52
    local note = K:EditBox(b, 300, 24, "Nota (ej: «sale ya», «reservado Agonía»)")
    note:SetPoint("TOPLEFT", 0, y)
    note:SetText(c.note or "")
    note.onChange = function(t) c.note = U.Trim(t):sub(1, 80) ER:Debounce("lfmnote", 0.5, function() ER:RefreshPage() end) end
    y = y - 30
    local kw = K:EditBox(b, 90, 24, "inv")
    kw:SetPoint("TOPLEFT", 0, y)
    kw:SetText(c.keyword or "inv")
    kw.onChange = function(t) c.keyword = U.Trim(t) ~= "" and U.Trim(t) or "inv" end
    local kwl = K:Text(b, 11, COL.muted)
    kwl:SetPoint("LEFT", kw, "RIGHT", 8, 0)
    kwl:SetText("palabra que deben susurrar")
    y = y - 32
    local ai = K:Check(b, "Invitar solo a quien cabe (rol libre y GS)", function() return c.autoInvite end, function(v) c.autoInvite = v end,
        "Si no lo marcas, te avisa y les invitas tú. Hace falta ser líder o ayudante de la banda.")
    ai:SetPoint("TOPLEFT", 0, y)
    y = y - 30
    local h = K:Text(b, 12, COL.goldL)
    h:SetPoint("TOPLEFT", 0, y)
    h:SetText("Canales")
    y = y - 22
    local chans = RC.Channels()
    chans[#chans + 1] = { name = "GUILD", text = "Hermandad" }
    for _, ch in ipairs(chans) do
        local box = K:Check(b, ch.text, function() return c.channels[ch.name] end, function(v) c.channels[ch.name] = v or nil end)
        box:SetPoint("TOPLEFT", 0, y)
        y = y - 24
    end

    local right = K:Card(f, "Lo que falta", "Interface\\Icons\\INV_Misc_PocketWatch_01")
    right:SetPoint("TOPLEFT", f, "TOP", 6, 0)
    right:SetPoint("BOTTOMRIGHT")
    self.lfmState = K:Text(right.body, 13)
    self.lfmState:SetPoint("TOPLEFT")
    self.lfmState:SetPoint("RIGHT")
    self.lfmState:SetJustifyV("TOP")
    self.lfmState:SetSpacing(4)
    local post = K:Button(right.body, "Anunciar ahora", 140, 26, "primary")
    post:SetPoint("TOPLEFT", 0, -150)
    post:OnClick(function() LFM:Post() end)
    local copy = K:Button(right.body, "Editar y anunciar...", 150, 26, "ghost")
    copy:SetPoint("LEFT", post, "RIGHT", 6, 0)
    copy:OnClick(function()
        ER:Prompt("Anuncio LFM", "Texto (máximo 255)", LFM:Ad(), function(t)
            t = U.Trim(t or "")
            if t == "" then return end
            if #t > 255 then ER:Alert("El anuncio pasa de 255 letras.") return true end
            for name, on in pairs(c.channels) do
                if on then
                    if name == "GUILD" then SendChatMessage(t, "GUILD")
                    else for _, ch in ipairs(RC.Channels()) do if ch.name == name then SendChatMessage(t, "CHANNEL", nil, ch.value) end end end
                end
            end
        end, true)
    end)
    self.lfmLog = K:Text(right.body, 11)
    self.lfmLog:SetPoint("TOPLEFT", 0, -186)
    self.lfmLog:SetPoint("BOTTOMRIGHT")
    self.lfmLog:SetJustifyV("TOP")
    self.lfmLog:SetSpacing(2)
end

function page:RefreshLFM()
    local c = LFM:Cfg()
    self.lfmOn:SetText(c.on and "Apagar el LFM" or "Encender el LFM")
    self.lfmOn:SetStyle(c.on and "danger" or "primary")
    local plan, have, miss = LFM:Plan(), LFM:Have(), LFM:Missing()
    local size = LFM:Raid().size
    local lines = { ER.HEX.goldL .. LFM:Raid().text .. "|r  ·  en el grupo " .. (have.total) .. "/" .. size ..
        (have.pending > 0 and ("  ·  |cfffab340" .. have.pending .. " invitados en camino|r") or "") }
    for _, r in ipairs({ "TANK", "HEAL", "DPS" }) do
        local m = miss[r]
        lines[#lines + 1] = ROLE_TEXT[r] .. ": " .. have[r] .. "/" .. plan[r] ..
            (m > 0 and ("  |cffeb544dfaltan " .. m .. "|r") or "  |cff5cd673completo|r")
    end
    if have.unknown > 0 then
        lines[#lines + 1] = "|cff94a0a8" .. U.Plural(have.unknown, "persona", "personas") ..
            " sin el addon cuentan como DPS.|r"
    end
    lines[#lines + 1] = c.on and ("|cff5cd673Encendido|r · próximo anuncio " .. U.Until(c.next or time()) .. " · enviados " .. (c.sent or 0))
        or "|cff94a0a8Apagado|r"
    lines[#lines + 1] = "|cff94a0a8Anuncio:|r " .. LFM:Ad()
    self.lfmState:SetText(table.concat(lines, "\n"))
    self.lfmLog:SetText(#LFM.log > 0 and table.concat(LFM.log, "\n") or
        "|cff94a0a8Aquí verás a quién invita y por qué. Quien susurre «" .. (c.keyword or "inv") .. " healer 5800» entra solo si cabe.|r")
end
