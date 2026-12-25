--[[
    Modules/Guild/Recruit.lua - Reclutar.
      Todos ven qué busca la hermandad y pueden recomendar a alguien.
      LFM banda (todos): anuncia lo que le falta a tu banda y mete a quien cabe (Modules/Guild/LFM.lua).
      Los oficiales tienen dos modos:
        Manual      tú decides: escribes el anuncio, eliges canal y lo mandas; invitas y contestas con un clic.
        Automático  el addon anuncia cada X minutos en los canales elegidos (fuera de mazmorras y combate), contesta
                    solo a los susurros de interesados, los apunta como candidatos, les hace la entrevista por
                    susurro (preguntas y requisitos editables) y, según el resultado, les invita o te los deja.
      Los candidatos se comparten entre los oficiales por el registro (rc.*). Los ajustes del modo automático son de
      cada personaje (ER.char.recruit): solo anuncia quien lo enciende.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL
local RL = ER.RecruitLogic

local RC = {}
ER.Recruit = RC

local logic = RL.New()
ER:Reducer("rc", {
    reset = logic.reset,
    apply = function(v, e) logic.apply(v, e, function(n) return ER.Perm:IsOfficer(n) end) end,
})
ER:Rule("rc.needs", LV.OFFICER)
ER:Rule("rc.cand", LV.MEMBER)
ER:Rule("rc.state", LV.OFFICER)
ER:Rule("rc.del", LV.OFFICER)

local function view() return ER:View("rc") or { needs = { roles = { TANK = 0, HEAL = 0, DPS = 0 } }, cands = {} } end
function RC:Needs() return view().needs end
function RC:Cands() return view().cands end

local ROLE_TEXT = { TANK = "Tanque", HEAL = "Sanador", DPS = "DPS" }
RC.ROLE_TEXT = ROLE_TEXT

-- Ajustes del modo automático (de este personaje)
local DEFAULTS = {
    on = false, every = 15, channels = {}, reply = true, keyword = "info", autoInvite = false, welcome = true,
    schedule = "Bandas de lunes a jueves, 21:30", extra = "Ambiente sano, EC y sorteos",
    replyText = "¡Hola! Somos Eternal Reapers. Bandas de ICC/RS, ambiente sano y nuestro propio sistema de EC. ¿Qué clase y rol juegas? Si te interesa, escribe «inv».",
    welcomeText = "¡Bienvenido/a a Eternal Reapers, %s! Instálate el addon de la hermandad y escribe /er para empezar.",
    maxHours = 3, sent = 0,
    -- entrevista
    interview = true, afterInterview = "review", minGS = 0, onlyNeeded = false, banned = "",
}
function RC:Cfg()
    ER.char.recruit = U.Defaults(ER.char.recruit or {}, DEFAULTS)
    return ER.char.recruit
end

function RC:Ad()
    local n, c = self:Needs(), self:Cfg()
    return RL.Ad({ guild = GetGuildInfo("player") or ER.GUILD_NAME, roles = n.roles, classes = n.classes, schedule = c.schedule,
        extra = c.extra, keyword = c.keyword })
end

-- Canales públicos en los que estás: { {value = id, text = nombre} }
function RC.Channels()
    local out = {}
    local list = { GetChannelList() }
    for i = 1, #list, 2 do
        if list[i] and list[i + 1] then out[#out + 1] = { value = list[i], text = list[i] .. ". " .. list[i + 1], name = list[i + 1] } end
    end
    return out
end

local function channelId(name)
    for _, c in ipairs(RC.Channels()) do if c.name == name then return c.value end end
end

function RC:Announce(channelName, text)
    local id = channelId(channelName)
    if not id then ER:Print("no estás en el canal «" .. tostring(channelName) .. "».") return false end
    SendChatMessage(text or self:Ad(), "CHANNEL", nil, id)
    return true
end

function RC:CanInvite() return CanGuildInvite and CanGuildInvite() end

function RC:Invite(name)
    if not self:CanInvite() then ER:Alert("Tu rango no puede invitar a la hermandad.") return end
    GuildInvite(name)
    if ER.Perm:IsOfficer() then ER:Append("rc.state", { name = name, state = "invitado" }) end
    ER:Print("invitación a la hermandad enviada a " .. name .. ".")
end

function RC:Add(name, info, note)
    name = U.Name(name)
    if not name then return end
    info = info or {}
    ER:Append("rc.cand", { name = name, role = info.role, cls = info.cls, gs = info.gs, note = note })
end

-------------------------------------------------------------------------------
-- Modo automático
-------------------------------------------------------------------------------
RC.log = {}   -- lo que ha hecho el automático en esta sesión
local function logLine(t)
    table.insert(RC.log, 1, date("%H:%M") .. "  " .. t)
    while #RC.log > 40 do table.remove(RC.log) end
    ER:Fire("ER_DATA", { rc = true })
end
RC.Log = logLine

local function canPost()
    local inInst = IsInInstance()
    return not inInst and not UnitAffectingCombat("player")
end

function RC:Start()
    local c = self:Cfg()
    if not ER.Perm:IsOfficer() then ER:Alert("El reclutamiento automático es para oficiales.") return end
    local any
    for _, on in pairs(c.channels) do if on then any = true end end
    if not any then ER:Alert("Elige al menos un canal donde anunciar.") return end
    c.on, c.started, c.next = true, time(), time() + 5
    logLine("Automático encendido (cada " .. c.every .. " min).")
end

function RC:Stop(why)
    local c = self:Cfg()
    if not c.on then return end
    c.on = false
    logLine("Automático apagado" .. (why and (": " .. why) or "") .. ".")
end

local function tick()
    if not ER.char then return end
    local c = RC:Cfg()
    if not c.on then return end
    if c.started and time() - c.started > (c.maxHours or 3) * 3600 then RC:Stop("pasaron " .. c.maxHours .. " h") return end
    if time() < (c.next or 0) then return end
    if not canPost() then c.next = time() + 60 return end
    local ad = RC:Ad()
    local n = 0
    for name, on in pairs(c.channels) do
        if on and channelId(name) then
            SendChatMessage(ad, "CHANNEL", nil, channelId(name))
            n = n + 1
        end
    end
    c.next = time() + math.max(5, c.every) * 60
    c.sent = (c.sent or 0) + n
    if n > 0 then logLine("Anuncio enviado a " .. U.Plural(n, "canal", "canales") .. ".") end
end
ER:Every(20, tick)

-------------------------------------------------------------------------------
-- Entrevista por susurro: el addon hace las preguntas una a una, guarda las respuestas en el candidato y,
-- según los requisitos, invita solo o lo deja para que lo revise un oficial.
-------------------------------------------------------------------------------
RC.talks = {}            -- [nombre] = { i = pregunta actual, answers = {}, t = último mensaje, first = primer susurro }
local TALK_TIMEOUT = 15 * 60

function RC:Questions()
    local c = self:Cfg()
    if type(c.questions) ~= "table" or #c.questions == 0 then
        c.questions = {}
        for i, q in ipairs(RL.QUESTIONS) do c.questions[i] = q end
    end
    return c.questions
end

local function tell(name, text, delay)
    ER:After(delay or 1.2, function() SendChatMessage(text, "WHISPER", nil, name) end)
end

function RC:Interviewing(name)
    local t = self.talks[name]
    if t and time() - t.t > TALK_TIMEOUT then
        self.talks[name] = nil
        logLine("La entrevista con " .. name .. " caducó sin respuesta.")
        return nil
    end
    return t
end

function RC:StartInterview(name, firstMsg)
    local qs = self:Questions()
    self.talks[name] = { i = 1, answers = {}, t = time(), first = firstMsg }
    local c = self:Cfg()
    tell(name, c.interviewIntro or ("¡Hola! Antes de invitarte te hago " .. #qs .. " preguntas rápidas (contesta por aquí)."), 1)
    tell(name, "1/" .. #qs .. ": " .. qs[1], 2.5)
    logLine("Entrevistando a " .. name .. ".")
end

local function finishInterview(name, t)
    local c = RC:Cfg()
    local qs = RC:Questions()
    RC.talks[name] = nil
    local answers = {}
    if t.first then answers[#answers + 1] = t.first end
    for _, a in ipairs(t.answers) do answers[#answers + 1] = a end
    local ok, why, info = RL.Judge(answers, { minGS = c.minGS, onlyNeeded = c.onlyNeeded, needs = RC:Needs().roles, banned = c.banned })
    local qa = {}
    for i, q in ipairs(qs) do qa[i] = { q = q, a = t.answers[i] or "" } end
    local note = ok and "Entrevista completa: cumple los requisitos" or ("Entrevista: no cumple (" .. table.concat(why, ", ") .. ")")
    ER:Append("rc.cand", { name = name, role = info.role, cls = info.cls, gs = info.gs, note = note, qa = qa })
    if ok and c.afterInterview == "invite" and RC:CanInvite() then
        GuildInvite(name)
        ER:Append("rc.state", { name = name, state = "invitado" })
        tell(name, c.passText or "¡Gracias! Cumples lo que buscamos: te acabo de mandar la invitación a la hermandad.")
        logLine(name .. " cumple los requisitos: invitado.")
    elseif ok then
        ER:Append("rc.state", { name = name, state = "hablado" })
        tell(name, c.reviewText or "¡Gracias por contestar! Un oficial revisa tus respuestas y te escribe en breve.")
        logLine(name .. " cumple los requisitos: queda para revisar.")
        ER:Toast("Reclutar", name .. " terminó la entrevista y cumple los requisitos.", "Interface\\Icons\\INV_Misc_GroupNeedMore")
    else
        ER:Append("rc.state", { name = name, state = "hablado" })
        tell(name, c.failText or "¡Gracias por contestar! Lo revisamos entre los oficiales y te decimos algo.")
        logLine(name .. " no cumple: " .. table.concat(why, ", ") .. ".")
    end
end

-- respuesta a la pregunta en curso; true si el susurro era parte de una entrevista
function RC:Answer(name, msg)
    local t = self:Interviewing(name)
    if not t then return false end
    local qs = self:Questions()
    t.answers[t.i] = msg:sub(1, 200)
    t.t = time()
    t.i = t.i + 1
    if t.i > #qs then finishInterview(name, t)
    else tell(name, t.i .. "/" .. #qs .. ": " .. qs[t.i]) end
    return true
end

-- Susurros: quien muestra interés se apunta y recibe la respuesta o la entrevista; si se puede, la invitación
local replied = {}
ER:On("CHAT_MSG_WHISPER", function(msg, author)
    if not ER.char then return end
    local name = U.Name(author)
    if not name then return end
    if RC.LFM and RC.LFM:Whisper(msg, name) then return end
    if not ER.Perm:IsOfficer() then return end
    if RC:Answer(name, msg) then return end
    local c = RC:Cfg()
    if not c.on or ER.Roster:Get(name) then return end
    local info = RL.Parse(msg)
    local kw = RL.Plain(c.keyword or "info")
    if not info.interested and not RL.Plain(msg):find(kw, 1, true) then return end
    local cand = view().cands[name]
    if not cand then
        RC:Add(name, info, "Susurró: " .. msg:sub(1, 120))
        logLine(name .. " se interesa" .. (info.role and (" (" .. ROLE_TEXT[info.role] .. ")") or "") .. ".")
    end
    if c.interview then
        if not cand or (cand.state ~= "invitado" and cand.state ~= "dentro" and cand.state ~= "descartado" and not cand.qa) then
            RC:StartInterview(name, msg)
        end
        return
    end
    if c.reply and not replied[name] then
        replied[name] = true
        SendChatMessage(c.replyText, "WHISPER", nil, name)
    end
    if info.wantsInv and c.autoInvite and RC:CanInvite() then
        GuildInvite(name)
        ER:Append("rc.state", { name = name, state = "invitado" })
        logLine("Invitado " .. name .. " (lo pidió).")
    end
end)

-- Respuestas de la entrevista de un candidato, como texto
function RC.QAText(c)
    if not c or not c.qa then return nil end
    local out = {}
    for i, x in ipairs(c.qa) do
        out[#out + 1] = ER.HEX.goldL .. i .. ". " .. (x.q or "") .. "|r\n" .. ((x.a or "") ~= "" and x.a or "|cff94a0a8(sin respuesta)|r")
    end
    return table.concat(out, "\n\n")
end

-- Alguien entra en la hermandad: se marca y, si está activado, se le da la bienvenida
local joinPattern
ER:On("CHAT_MSG_SYSTEM", function(msg)
    if not ER.char then return end
    if not joinPattern then
        joinPattern = "^" .. (ERR_GUILD_JOIN_S or "%s has joined the guild."):gsub("([%(%)%.%-%+%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)") .. "$"
    end
    local who = U.Name((msg or ""):match(joinPattern))
    if not who then return end
    local cand = view().cands[who]
    if cand and ER.Perm:IsOfficer() and cand.state ~= "dentro" then ER:Append("rc.state", { name = who, state = "dentro" }) end
    local c = RC:Cfg()
    if c.on and c.welcome and ER.Perm:IsOfficer() then
        ER:After(3 + math.random() * 3, function() SendChatMessage(c.welcomeText:format(who), "GUILD") end)
        logLine(who .. " entra en la hermandad.")
    end
end)

ER:On("PLAYER_ENTERING_WORLD", function()
    if ER.char and ER.char.recruit and ER.char.recruit.on then
        local inInst = IsInInstance()
        if inInst then logLine("En mazmorra o banda: el automático espera a que salgas.") end
    end
end)

function RC:EditQuestions()
    ER:Form("Preguntas de la entrevista", {
        { key = "q", label = "Una pregunta por línea (en este orden; máximo 10)", type = "area", height = 170, default = table.concat(self:Questions(), "\n") },
    }, function(v)
        local out = {}
        for line in (v.q or ""):gmatch("[^\n]+") do
            line = U.Trim(line)
            if line ~= "" and #out < 10 then out[#out + 1] = line:sub(1, 240) end
        end
        if #out == 0 then ER:Alert("Pon al menos una pregunta.") return true end
        self:Cfg().questions = out
        ER:RefreshPage()
    end, "Guardar", "Consejo: pregunta clase, rol y GearScore para que el addon los lea solo y los apunte en Candidatos.")
end

function RC:EditRequirements()
    local c = self:Cfg()
    ER:Form("Requisitos de la entrevista", {
        { key = "minGS", label = "GearScore mínimo (0 = sin mínimo)", type = "number", default = c.minGS or 0 },
        { key = "onlyNeeded", label = "Solo roles que estamos buscando (pestaña Manual)", type = "check", default = c.onlyNeeded },
        { key = "banned", label = "Palabras que descartan (separadas por comas)", default = c.banned or "" },
        { key = "after", label = "Si cumple los requisitos", type = "select", default = c.afterInterview or "review", options = {
            { value = "review", text = "Avisarme y dejarlo para revisar" }, { value = "invite", text = "Invitarle a la hermandad solo" } } },
    }, function(v)
        c.minGS = math.max(0, math.floor(tonumber(v.minGS) or 0))
        c.onlyNeeded = v.onlyNeeded and true or false
        c.banned = U.Trim(v.banned or "")
        c.afterInterview = v.after
        ER:RefreshPage()
    end, "Guardar", "El addon lee las respuestas: entiende el rol (tanque, healer, dps...), la clase y el GS (5800 o 5.8k).")
end

function RC:EditInterviewTexts()
    local c = self:Cfg()
    ER:Form("Textos de la entrevista", {
        { key = "intro", label = "Saludo antes de la primera pregunta", type = "area", height = 50,
          default = c.interviewIntro or "¡Hola! Antes de invitarte te hago unas preguntas rápidas (contesta por aquí)." },
        { key = "pass", label = "Si cumple y se le invita", type = "area", height = 50,
          default = c.passText or "¡Gracias! Cumples lo que buscamos: te acabo de mandar la invitación a la hermandad." },
        { key = "review", label = "Si cumple y lo revisa un oficial", type = "area", height = 50,
          default = c.reviewText or "¡Gracias por contestar! Un oficial revisa tus respuestas y te escribe en breve." },
        { key = "fail", label = "Si no cumple", type = "area", height = 50,
          default = c.failText or "¡Gracias por contestar! Lo revisamos entre los oficiales y te decimos algo." },
    }, function(v)
        c.interviewIntro = U.Trim(v.intro):sub(1, 255)
        c.passText = U.Trim(v.pass):sub(1, 255)
        c.reviewText = U.Trim(v.review):sub(1, 255)
        c.failText = U.Trim(v.fail):sub(1, 255)
    end, "Guardar")
end

function RC:ShowAnswers(name)
    local cand = view().cands[name]
    local text = RC.QAText(cand)
    if not text then ER:Alert(name .. " no ha contestado la entrevista.") return end
    ER:Alert(U.Colored(name, cand.cls) .. (cand.gs and ("  ·  GS " .. cand.gs) or "") ..
        (cand.role and ("  ·  " .. ROLE_TEXT[cand.role]) or "") .. "\n\n" .. text)
end

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page
page = ER:Page({
    key = "recruit", section = "guild", order = 7, title = "Reclutar", icon = "Interface\\Icons\\INV_Misc_GroupNeedMore",
    subtitle = "Qué busca la hermandad, candidatos y anuncios (a mano o automáticos).",
    slash = { "reclutar", "reclutamiento" },
})
RC.page = page

local function roleLine(n)
    local t = {}
    for _, r in ipairs({ "TANK", "HEAL", "DPS" }) do
        local x = n.roles and n.roles[r] or 0
        if x > 0 then t[#t + 1] = x .. " " .. ROLE_TEXT[r] end
    end
    return #t > 0 and table.concat(t, " · ") or "Nada concreto"
end

function page:build(f)
    local officer = ER.Perm:IsOfficer()
    self.tab = self.tab or (officer and "cands" or "info")
    local tabs = { { key = "info", text = "Buscamos" }, { key = "cands", text = "Candidatos" } }
    if officer then
        tabs[#tabs + 1] = { key = "manual", text = "Manual" }
        tabs[#tabs + 1] = { key = "auto", text = "Automático" }
    end
    tabs[#tabs + 1] = { key = "lfm", text = "LFM banda" }
    self.seg = K:Segments(f, tabs, function() return self.tab end, function(v) self.tab = v ER:Rebuild() end)
    self.seg:SetPoint("TOPLEFT")
    self.status = K:Text(f, 11, COL.muted, nil, "RIGHT")
    self.status:SetPoint("TOPRIGHT", 0, -6)
    local body = CreateFrame("Frame", nil, f)
    body:SetPoint("TOPLEFT", 0, -34)
    body:SetPoint("BOTTOMRIGHT")
    self.body = body
    if self.tab == "info" then self:BuildInfo(body)
    elseif self.tab == "cands" then self:BuildCands(body)
    elseif self.tab == "manual" then self:BuildManual(body)
    elseif self.tab == "lfm" then self:BuildLFM(body)
    else self:BuildAuto(body) end
    self:Action("Recomendar a alguien", "primary", function()
        ER:Form("Recomendar a alguien", {
            { key = "name", label = "Nombre del personaje" },
            { key = "role", label = "Rol", type = "select", default = "DPS", options = {
                { value = "TANK", text = "Tanque" }, { value = "HEAL", text = "Sanador" }, { value = "DPS", text = "DPS" } } },
            { key = "note", label = "¿Por qué? (lo leen los oficiales)", type = "area", height = 60 },
        }, function(v)
            if not U.Name(v.name) then return true end
            RC:Add(v.name, { role = v.role }, v.note)
            ER:Print("gracias: los oficiales verán tu recomendación.")
        end, "Recomendar")
    end)
end

-- Buscamos ---------------------------------------------------------------------
function page:BuildInfo(f)
    local c = K:Card(f, "La hermandad busca", "Interface\\Icons\\INV_Misc_GroupNeedMore")
    c:SetPoint("TOPLEFT")
    c:SetPoint("RIGHT")
    c:SetHeight(180)
    self.infoText = K:Text(c.body, 14)
    self.infoText:SetPoint("TOPLEFT")
    self.infoText:SetPoint("RIGHT")
    self.infoText:SetJustifyV("TOP")
    self.infoText:SetSpacing(5)
    local h = K:Card(f, "¿Conoces a alguien?", "Interface\\Icons\\INV_Letter_15")
    h:SetPoint("TOPLEFT", c, "BOTTOMLEFT", 0, -10)
    h:SetPoint("RIGHT")
    h:SetHeight(120)
    local t = K:Text(h.body, 13)
    t:SetPoint("TOPLEFT")
    t:SetPoint("RIGHT")
    t:SetJustifyV("TOP")
    t:SetSpacing(4)
    t:SetText("Pulsa «Recomendar a alguien» arriba a la derecha y los oficiales lo verán en su lista de candidatos.\n" ..
        "Traer a alguien que se queda cuenta para la misión rara «Trae un nuevo miembro a la hermandad».")
end

-- Candidatos --------------------------------------------------------------------
function page:BuildCands(f)
    local officer = ER.Perm:IsOfficer()
    self.filter = self.filter or "open"
    local dd = K:Dropdown(f, 190, {
        { value = "open", text = "Pendientes" }, { value = "all", text = "Todos" },
        { value = "dentro", text = "Ya son miembros" }, { value = "descartado", text = "Descartados" },
    }, function() return self.filter end, function(v) self.filter = v ER:RefreshPage() end)
    dd:SetPoint("TOPLEFT")
    self.candTable = K:Table(f, {
        { key = "name", title = "Jugador", width = 130, text = function(r) return r.cls and U.Colored(r.name, r.cls) or r.name end },
        { key = "role", title = "Rol", width = 74, text = function(r) return r.role and ROLE_TEXT[r.role] or "" end },
        { key = "gs", title = "GS", width = 50, align = "RIGHT", text = function(r) return r.gs or "" end, sort = function(r) return r.gs or 0 end },
        { key = "qa", title = "Entr.", width = 46, align = "CENTER", text = function(r)
            if RC.talks[r.name] then return "|cfffab340...|r" end
            return r.qa and "|cff5cd673sí|r" or "" end },
        { key = "state", title = "Estado", width = 110, text = function(r)
            local s = RL.STATES[r.state] or RL.STATES.nuevo
            return "|cff" .. s.hex .. s.text .. "|r" end },
        { key = "note", title = "Nota", weight = 1, text = function(r) return r.note or "" end },
        { key = "t", title = "Desde", width = 80, text = function(r) return U.Ago(r.t) end, sort = function(r) return r.t end },
    }, {
        sortKey = "t", sortDesc = true,
        empty = officer and "No hay candidatos. Usa el modo Manual o el Automático, o espera recomendaciones." or "No hay candidatos.",
        tip = function(r)
            local t = { r.name, (r.by and ("Lo apuntó " .. r.by) or ""), r.note or "" }
            if r.qa then t[#t + 1] = "|cff5ec8d8Contestó la entrevista: clic para leer las respuestas|r" end
            return t
        end,
        onClick = function(r) if officer and r.qa then RC:ShowAnswers(r.name) end end,
        menu = function(r) return officer and self:CandMenu(r) or nil end,
        onDouble = function(r) if officer then ChatFrame_SendTell(r.name) end end,
    })
    self.candTable:SetPoint("TOPLEFT", 0, -32)
    self.candTable:SetPoint("BOTTOMRIGHT")
    if officer then
        local add = K:Button(f, "Apuntar candidato", nil, 24, "ghost")
        add:FitText(24)
        add:SetPoint("LEFT", dd, "RIGHT", 8, 0)
        add:OnClick(function()
            ER:Form("Apuntar candidato", {
                { key = "name", label = "Nombre" },
                { key = "role", label = "Rol", type = "select", default = "DPS", options = {
                    { value = "TANK", text = "Tanque" }, { value = "HEAL", text = "Sanador" }, { value = "DPS", text = "DPS" } } },
                { key = "gs", label = "GearScore (opcional)", type = "number" },
                { key = "note", label = "Nota" },
            }, function(v)
                if not U.Name(v.name) then return true end
                RC:Add(v.name, { role = v.role, gs = v.gs }, v.note)
            end, "Apuntar")
        end)
    end
end

function page:CandMenu(r)
    local items = { { text = r.name, title = true },
        { text = "Invitar a la hermandad", fn = function() RC:Invite(r.name) end, disabled = not RC:CanInvite() },
        { text = "Ver respuestas de la entrevista", fn = function() RC:ShowAnswers(r.name) end, disabled = not r.qa },
        { text = RC.talks[r.name] and "Entrevistando..." or "Entrevistar por susurro", disabled = RC.talks[r.name] and true or false,
          fn = function() RC:StartInterview(r.name) end },
        { text = "Susurrar", fn = function() ChatFrame_SendTell(r.name) end },
        { text = "Mandar la respuesta preparada", fn = function()
            SendChatMessage(RC:Cfg().replyText, "WHISPER", nil, r.name)
            ER:Append("rc.state", { name = r.name, state = "hablado" })
        end },
        { text = "Nota...", fn = function()
            ER:Prompt("Nota", "Nota sobre " .. r.name, r.note or "", function(t) ER:Append("rc.state", { name = r.name, state = r.state, note = t }) end)
        end },
        { text = "Estado", title = true } }
    for _, key in ipairs(RL.STATE_ORDER) do
        items[#items + 1] = { text = RL.STATES[key].text, checked = r.state == key, fn = function() ER:Append("rc.state", { name = r.name, state = key }) end }
    end
    items[#items + 1] = { text = "Borrar de la lista", color = COL.bad, fn = function() ER:Append("rc.del", { name = r.name }) end }
    return items
end

-- Manual ------------------------------------------------------------------------
function page:BuildManual(f)
    local needs = K:Card(f, "Qué buscamos (lo ve toda la hermandad)", "Interface\\Icons\\INV_Misc_GroupNeedMore")
    needs:SetPoint("TOPLEFT")
    needs:SetPoint("RIGHT")
    needs:SetHeight(96)
    self.needsText = K:Text(needs.body, 13)
    self.needsText:SetPoint("TOPLEFT")
    self.needsText:SetPoint("RIGHT", -150, 0)
    self.needsText:SetJustifyV("TOP")
    self.needsText:SetSpacing(3)
    local edit = K:Button(needs.body, "Cambiar", 130, 26, "ghost")
    edit:SetPoint("TOPRIGHT")
    edit:OnClick(function()
        local n = RC:Needs()
        ER:Form("Qué buscamos", {
            { key = "TANK", label = "Tanques", type = "number", default = n.roles.TANK or 0 },
            { key = "HEAL", label = "Sanadores", type = "number", default = n.roles.HEAL or 0 },
            { key = "DPS", label = "DPS", type = "number", default = n.roles.DPS or 0 },
            { key = "classes", label = "Clases o especializaciones (opcional)", default = n.classes or "" },
            { key = "open", label = "Reclutamiento abierto", type = "check", default = n.open },
        }, function(v)
            ER:Append("rc.needs", { roles = { TANK = v.TANK, HEAL = v.HEAL, DPS = v.DPS }, classes = v.classes ~= "" and v.classes or nil, open = v.open })
        end)
    end)

    local ad = K:Card(f, "Anuncio", "Interface\\Icons\\INV_Misc_Horn_01")
    ad:SetPoint("TOPLEFT", needs, "BOTTOMLEFT", 0, -10)
    ad:SetPoint("RIGHT")
    ad:SetHeight(176)
    self.adBox = K:TextArea(ad.body, 400, 70)
    self.adBox:SetPoint("TOPLEFT")
    self.adBox:SetPoint("RIGHT")
    self.adBox.onChange = function(t) self.adCount:SetText(#t .. "/255") end
    self.adCount = K:Text(ad.body, 11, COL.muted, nil, "RIGHT")
    self.adCount:SetPoint("TOPRIGHT", self.adBox, "BOTTOMRIGHT", 0, -4)
    local regen = K:Button(ad.body, "Generar desde «Qué buscamos»", nil, 24, "ghost")
    regen:FitText(24)
    regen:SetPoint("TOPLEFT", self.adBox, "BOTTOMLEFT", 0, -6)
    regen:OnClick(function() self.adBox:SetText(RC:Ad()) self.adCount:SetText(#RC:Ad() .. "/255") end)
    self.manualChan = self.manualChan or "Comercio"
    local chans = function()
        local out = {}
        for _, c in ipairs(RC.Channels()) do out[#out + 1] = { value = c.name, text = c.text } end
        out[#out + 1] = { value = "GUILD", text = "Hermandad" }
        return out
    end
    local dd = K:Dropdown(ad.body, 200, chans, function() return self.manualChan end, function(v) self.manualChan = v end, "Canal")
    dd:SetPoint("BOTTOMLEFT")
    local send = K:Button(ad.body, "Anunciar ahora", 150, 26, "primary")
    send:SetPoint("LEFT", dd, "RIGHT", 8, 0)
    send:OnClick(function()
        local text = U.Trim(self.adBox:GetText())
        if text == "" then text = RC:Ad() end
        if #text > 255 then ER:Alert("El anuncio pasa de 255 letras.") return end
        if self.manualChan == "GUILD" then SendChatMessage(text, "GUILD") else RC:Announce(self.manualChan, text) end
    end)

    local q = K:Card(f, "Acciones rápidas", "Interface\\Icons\\INV_Letter_15")
    q:SetPoint("TOPLEFT", ad, "BOTTOMLEFT", 0, -10)
    q:SetPoint("BOTTOMRIGHT")
    local x = 0
    local function btn(text, fn)
        local b = K:Button(q.body, text, nil, 28, "ghost")
        b:FitText(30)
        b:SetPoint("TOPLEFT", x, 0)
        x = x + b:GetWidth() + 8
        b:OnClick(fn)
    end
    btn("Invitar a la hermandad...", function()
        ER:Prompt("Invitar", "Nombre del personaje", UnitIsPlayer("target") and UnitName("target") or "", function(t)
            local n = U.Name(t)
            if n then
                if not view().cands[n] then RC:Add(n, {}, "Invitado a mano") end
                RC:Invite(n)
            end
        end)
    end)
    btn("Mandar respuesta a...", function()
        ER:Prompt("Respuesta preparada", "A quién", "", function(t)
            local n = U.Name(t)
            if n then SendChatMessage(RC:Cfg().replyText, "WHISPER", nil, n) end
        end)
    end)
    btn("Editar la respuesta", function()
        ER:Form("Respuesta a los interesados", { { key = "t", label = "Texto (máximo 255)", type = "area", default = RC:Cfg().replyText, height = 80 } },
            function(v) RC:Cfg().replyText = U.Trim(v.t):sub(1, 255) end)
    end)
    local tip = K:Text(q.body, 11, COL.muted)
    tip:SetPoint("TOPLEFT", 0, -38)
    tip:SetPoint("RIGHT")
    tip:SetJustifyV("TOP")
    tip:SetText("En Manual nada se envía solo: cada anuncio, invitación o respuesta sale cuando pulsas.")
end

-- Automático ----------------------------------------------------------------------
function page:BuildAuto(f)
    local c = RC:Cfg()
    local left = K:Card(f, "Reclutamiento automático", "Interface\\Icons\\INV_Gizmo_02")
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", -6, 0)
    local y = 0
    local function check(text, key, tip)
        local ch = K:Check(left.body, text, function() return c[key] end, function(v) c[key] = v end, tip)
        ch:SetPoint("TOPLEFT", 0, y)
        y = y - 26
    end
    self.onBtn = K:Button(left.body, "", 200, 30, "primary")
    self.onBtn:SetPoint("TOPLEFT", 0, y)
    self.onBtn:OnClick(function()
        if c.on then RC:Stop("lo apagaste") else RC:Start() end
        ER:RefreshPage()
    end)
    y = y - 40
    local sl = K:Slider(left.body, "Anunciar cada (minutos)", 5, 60, 5, function() return c.every end, function(v) c.every = v end, 300)
    sl:SetPoint("TOPLEFT", 0, y)
    y = y - 48
    local sl2 = K:Slider(left.body, "Apagarse solo tras (horas)", 1, 8, 1, function() return c.maxHours end, function(v) c.maxHours = v end, 300)
    sl2:SetPoint("TOPLEFT", 0, y)
    y = y - 50
    local h = K:Text(left.body, 12, COL.goldL)
    h:SetPoint("TOPLEFT", 0, y)
    h:SetText("Canales donde anunciar")
    y = y - 22
    local chans = RC.Channels()
    if #chans == 0 then
        local t = K:Text(left.body, 11, COL.muted)
        t:SetPoint("TOPLEFT", 0, y)
        t:SetText("No estás en ningún canal (entra en Comercio o BuscarGrupo).")
        y = y - 22
    end
    for _, ch in ipairs(chans) do
        local box = K:Check(left.body, ch.text, function() return c.channels[ch.name] end, function(v) c.channels[ch.name] = v or nil end)
        box:SetPoint("TOPLEFT", 0, y)
        y = y - 24
    end
    y = y - 8
    check("Contestar a los susurros de interesados", "reply", "Manda tu respuesta preparada una vez a cada uno (si la entrevista está apagada).")
    check("Invitar si piden «inv»", "autoInvite", "Sin entrevista: invita a quien lo pide. Con entrevista manda lo que elijas en ella. Solo si tu rango puede invitar.")
    check("Dar la bienvenida en la hermandad", "welcome")
    local kw = K:EditBox(left.body, 120, 24, "info")
    kw:SetPoint("TOPLEFT", 0, y - 4)
    kw:SetText(c.keyword or "info")
    kw.onChange = function(t) c.keyword = U.Trim(t) ~= "" and U.Trim(t) or "info" end
    local kwl = K:Text(left.body, 11, COL.muted)
    kwl:SetPoint("LEFT", kw, "RIGHT", 8, 0)
    kwl:SetText("palabra que deben susurrar")

    local iv = K:Card(f, "Entrevista antes de invitar", "Interface\\Icons\\INV_Letter_15")
    iv:SetPoint("TOPLEFT", f, "TOP", 6, 0)
    iv:SetPoint("RIGHT")
    iv:SetHeight(196)
    local ivOn = K:Check(iv.body, "Entrevistar por susurro a los interesados", function() return c.interview end,
        function(v) c.interview = v ER:RefreshPage() end,
        "Cuando alguien susurra la palabra clave, el addon le hace tus preguntas una a una, guarda las respuestas en Candidatos y decide según los requisitos.")
    ivOn:SetPoint("TOPLEFT")
    self.ivText = K:Text(iv.body, 12)
    self.ivText:SetPoint("TOPLEFT", 0, -30)
    self.ivText:SetPoint("RIGHT")
    self.ivText:SetJustifyV("TOP")
    self.ivText:SetSpacing(3)
    local qb = K:Button(iv.body, "Preguntas...", 120, 26, "ghost")
    qb:SetPoint("BOTTOMLEFT")
    qb:OnClick(function() RC:EditQuestions() end)
    local rb = K:Button(iv.body, "Requisitos...", 120, 26, "ghost")
    rb:SetPoint("LEFT", qb, "RIGHT", 6, 0)
    rb:OnClick(function() RC:EditRequirements() end)
    local tb = K:Button(iv.body, "Textos...", 100, 26, "ghost")
    tb:SetPoint("LEFT", rb, "RIGHT", 6, 0)
    tb:OnClick(function() RC:EditInterviewTexts() end)

    local right = K:Card(f, "Qué está haciendo", "Interface\\Icons\\INV_Misc_PocketWatch_01")
    right:SetPoint("TOPLEFT", iv, "BOTTOMLEFT", 0, -10)
    right:SetPoint("BOTTOMRIGHT")
    self.autoState = K:Text(right.body, 13)
    self.autoState:SetPoint("TOPLEFT")
    self.autoState:SetPoint("RIGHT")
    self.autoState:SetJustifyV("TOP")
    self.autoState:SetSpacing(3)
    self.autoLog = K:Text(right.body, 11)
    self.autoLog:SetPoint("TOPLEFT", 0, -96)
    self.autoLog:SetPoint("BOTTOMRIGHT")
    self.autoLog:SetJustifyV("TOP")
    self.autoLog:SetSpacing(2)
end

function page:refresh()
    self.seg:Refresh()
    local n = RC:Needs()
    local open = n.open
    self.status:SetText(open and "|cff5cd673Reclutamiento abierto|r" or "|cff94a0a8Reclutamiento cerrado|r")
    if self.tab == "info" then
        local g = ER.HEX.goldL
        self.infoText:SetText(open and (g .. roleLine(n) .. "|r" .. (n.classes and ("\n" .. n.classes) or "") ..
            "\n\n|cff94a0a8Anuncio actual:|r\n" .. RC:Ad()) or "Ahora mismo no estamos reclutando. Aun así, puedes recomendar a alguien.")
    elseif self.tab == "cands" then
        local rows = {}
        for _, c in pairs(RC:Cands()) do
            local f = self.filter
            if f == "all" or (f == "open" and c.state ~= "dentro" and c.state ~= "descartado") or c.state == f then rows[#rows + 1] = c end
        end
        self.candTable:SetRows(rows)
    elseif self.tab == "manual" then
        self.needsText:SetText(ER.HEX.goldL .. roleLine(n) .. "|r" .. (n.classes and ("  ·  " .. n.classes) or "") ..
            "\n" .. (open and "|cff5cd673Abierto|r" or "|cffeb544dCerrado|r: márcalo como abierto para que se vea en la hermandad."))
        if U.Trim(self.adBox:GetText()) == "" then self.adBox:SetText(RC:Ad()) end
        self.adCount:SetText(#self.adBox:GetText() .. "/255")
    elseif self.tab == "lfm" then
        self:RefreshLFM()
    elseif self.tab == "auto" then
        local c = RC:Cfg()
        self.onBtn:SetText(c.on and "Apagar el automático" or "Encender el automático")
        self.onBtn:SetStyle(c.on and "danger" or "primary")
        local st
        if c.on then
            local inInst = IsInInstance()
            st = "|cff5cd673Encendido|r" .. (inInst and " (esperando a que salgas de la mazmorra)" or "") ..
                "\nPróximo anuncio " .. U.Until(c.next or time()) ..
                "\nSe apaga solo " .. U.Until((c.started or time()) + c.maxHours * 3600) ..
                "\nAnuncios enviados: " .. (c.sent or 0)
        else
            st = "|cff94a0a8Apagado|r\nAl encenderlo anuncia en los canales marcados, fuera de mazmorras y de combate."
        end
        self.autoState:SetText(st .. "\n|cff94a0a8Anuncio:|r " .. RC:Ad())
        local talking = 0
        for name in pairs(RC.talks) do if RC:Interviewing(name) then talking = talking + 1 end end
        local req = {}
        if (c.minGS or 0) > 0 then req[#req + 1] = "GS " .. c.minGS .. "+" end
        if c.onlyNeeded then req[#req + 1] = "solo roles que buscamos" end
        if (c.banned or "") ~= "" then req[#req + 1] = "palabras vetadas" end
        self.ivText:SetText(c.interview and (
            #RC:Questions() .. " preguntas · requisitos: " .. (#req > 0 and table.concat(req, ", ") or "ninguno") ..
            "\nSi cumple: " .. (c.afterInterview == "invite" and "|cff5cd673se le invita solo|r" or ER.HEX.goldL .. "queda para que lo revises|r") ..
            "\nSi no cumple: queda como «Hablado» con el motivo en la nota." ..
            (talking > 0 and ("\n|cfffab340Entrevistas en curso: " .. talking .. "|r") or ""))
            or "|cff94a0a8Apagada: se contesta con la respuesta preparada y se invita si piden «inv» (si lo marcaste).|r")
        self.autoLog:SetText(#RC.log > 0 and table.concat(RC.log, "\n") or "|cff94a0a8Aquí verás lo que vaya haciendo.|r")
    end
end
ER:On("ER_DATA", function(c) if c.rc and ER.current and ER.current.key == "recruit" then ER:RefreshPage() end end)
