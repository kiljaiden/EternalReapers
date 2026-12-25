--[[
    Modules/Home.lua - Inicio: «Tu semana» de un vistazo y las novedades de la hermandad contadas en frases.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

local page = ER:Page({
    key = "home", section = "home", order = 1, title = "Inicio", icon = "Interface\\Icons\\Achievement_Boss_LichKing",
    subtitle = "Tu semana en Eternal Reapers, de un vistazo.",
    slash = { "inicio" },
})

-- Una frase por cada cosa importante que pasa en el registro
local function sentence(e)
    local p, k = e.p or {}, e.k
    local a = U.Colored(e.a)
    if k == "lt.award" then
        return "|T" .. U.Item(p.item).icon .. ":16|t " .. U.Colored(p.name) .. " ganó " .. U.ItemText(p.item) ..
            (p.ec and (" por " .. p.ec .. " EC") or "")
    elseif k == "ev.create" then
        return "|TInterface\\Icons\\INV_Misc_Bell_01:16|t Nueva convocatoria: " .. (ER.Events.RaidName(p.raid) or "") .. " " .. U.Until(p.start)
    elseif k == "lf.poll" then
        return "|TInterface\\Icons\\INV_Misc_Note_05:16|t Nueva encuesta: " .. (p.q or "")
    elseif k == "lf.decree" then
        return "|TInterface\\Icons\\INV_Scroll_03:16|t Edicto de " .. a .. ": " .. (p.title or "")
    elseif k == "lf.feat" then
        return "|T" .. (p.icon or "Interface\\Icons\\Achievement_Boss_LichKing") .. ":16|t " .. (p.text or "")
    elseif k == "ms.paid" then
        local m = ER.Missions:Get(p.id)
        return "|TInterface\\Icons\\Achievement_Quests_Completed_08:16|t " .. U.Colored(p.name) .. " completó la misión " .. (m and m.title or "")
    elseif k == "pl.titlegive" and not p.take then
        local v = ER:View("pl")
        local t = v and v.titles[p.id or ""]
        return "|TInterface\\Icons\\INV_Scroll_11:16|t " .. U.Colored(p.name) .. " recibe el título " .. (t and t.name or "")
    elseif k == "lg.done" then
        return "|TInterface\\Icons\\INV_Axe_113:16|t ¡" .. U.Colored(p.name) .. " consigue un legendario!"
    elseif k == "ec.award" and p.boss then
        return "|TInterface\\Icons\\INV_Misc_Coin_17:16|t La banda gana " .. (p.amount or 0) .. " EC por " .. p.boss
    end
end

function page:Feed(limit)
    if not ER.ledger then return {} end
    local out = {}
    for _, e in ipairs(ER.ledger:Recent(300)) do
        if not ER.ledger:IsReverted(e.id) then
            local s = sentence(e)
            if s then
                out[#out + 1] = s .. "  |cff94a0a8" .. U.Ago(e.t) .. "|r"
                if #out >= (limit or 12) then break end
            end
        end
    end
    return out
end

local function card(f, title, icon)
    local c = K:Card(f, title, icon)
    c.text = K:Text(c.body, 12)
    c.text:SetPoint("TOPLEFT")
    c.text:SetPoint("RIGHT")
    c.text:SetJustifyV("TOP")
    c.text:SetSpacing(3)
    return c
end

function page:build(f)
    -- fila de arriba: EC, convocatoria, reservas
    self.ec = card(f, "Mis Eternal Coins", "Interface\\Icons\\INV_Misc_Coin_17")
    self.ec:SetPoint("TOPLEFT")
    self.ec:SetWidth(240)
    self.ec:SetHeight(150)
    self.ec.big = K:Text(self.ec.body, 30, COL.goldL)
    self.ec.big:SetPoint("TOPLEFT")
    self.ec.text:ClearAllPoints()
    self.ec.text:SetPoint("TOPLEFT", 0, -38)
    self.ec.text:SetPoint("RIGHT")
    self.ec:EnableMouse(true)
    self.ec:SetScript("OnMouseUp", function() ER:Show("ec") end)

    self.ev = card(f, "Próxima banda", "Interface\\Icons\\INV_Misc_Bell_01")
    self.ev:SetPoint("TOPLEFT", self.ec, "TOPRIGHT", 10, 0)
    self.ev:SetWidth(260)
    self.ev:SetHeight(150)
    self.ev.yes = K:Button(self.ev.body, "Voy", 70, 24, "primary")
    self.ev.yes:SetPoint("BOTTOMLEFT")
    self.ev.no = K:Button(self.ev.body, "No puedo", 80, 24, "ghost")
    self.ev.no:SetPoint("LEFT", self.ev.yes, "RIGHT", 6, 0)
    self.ev.more = K:Button(self.ev.body, "Ver", 60, 24, "ghost")
    self.ev.more:SetPoint("LEFT", self.ev.no, "RIGHT", 6, 0)
    self.ev.more:OnClick(function() ER:Show("events") end)

    self.sr = card(f, "Mis reservas", "Interface\\Icons\\INV_Misc_Note_02")
    self.sr:SetPoint("TOPLEFT", self.ev, "TOPRIGHT", 10, 0)
    self.sr:SetPoint("RIGHT")
    self.sr:SetHeight(150)
    self.sr:EnableMouse(true)
    self.sr:SetScript("OnMouseUp", function() ER:Show("sr") end)

    -- abajo: misiones y novedades
    self.ms = card(f, "Misiones en curso", "Interface\\Icons\\Achievement_Quests_Completed_08")
    self.ms:SetPoint("TOPLEFT", self.ec, "BOTTOMLEFT", 0, -10)
    self.ms:SetPoint("BOTTOMLEFT")
    self.ms:SetWidth(320)
    self.ms:EnableMouse(true)
    self.ms:SetScript("OnMouseUp", function() ER:Show("missions") end)

    self.news = card(f, "Novedades de la hermandad", "Interface\\Icons\\INV_Misc_Book_09")
    self.news:SetPoint("TOPLEFT", self.ms, "TOPRIGHT", 10, 0)
    self.news:SetPoint("BOTTOMRIGHT")

    -- bienvenida la primera vez
    if not ER.settings.welcomed then
        local w = K:Panel(f, { 0.04, 0.06, 0.07, 0.97 }, COL.gold)
        w:SetAllPoints()
        w:SetFrameLevel(f:GetFrameLevel() + 20)
        w:EnableMouse(true)
        local logo = w:CreateTexture(nil, "ARTWORK")
        logo:SetTexture(ER.LOGO)
        logo:SetWidth(128)
        logo:SetHeight(128)
        logo:SetPoint("TOP", 0, -30)
        local t = K:Text(w, 20, COL.goldL, nil, "CENTER")
        t:SetPoint("TOP", logo, "BOTTOM", 0, -10)
        t:SetText("Bienvenido a Eternal Reapers 4")
        local b = K:Text(w, 13, nil, nil, "CENTER")
        b:SetPoint("TOP", t, "BOTTOM", 0, -14)
        b:SetWidth(560)
        b:SetSpacing(5)
        b:SetText("Este es el addon de la hermandad. En la barra de la izquierda tienes todo:\n\n" ..
            ER.HEX.cyan .. "Inicio|r tu semana de un vistazo   ·   " .. ER.HEX.cyan .. "Hermandad|r jugadores, legendarios, encuestas\n" ..
            ER.HEX.cyan .. "Bandas|r apúntate a las convocatorias   ·   " .. ER.HEX.cyan .. "Botín|r reserva objetos y responde en la mesa\n" ..
            ER.HEX.cyan .. "Economía|r tus Eternal Coins, misiones, mercado y banco\n\n" ..
            ER.HEX.cyan .. "Chat|r la hermandad, sus logros y quién se conecta\n\n" ..
            "Ábrelo cuando quieras con /er o con el botón del minimapa.")
        local ok = K:Button(w, "¡Vamos!", 140, 30, "primary")
        ok:SetPoint("TOP", b, "BOTTOM", 0, -24)
        ok:OnClick(function()
            ER.settings.welcomed = true
            w:Hide()
        end)
    end
end

function page:refresh()
    local me = U.Me()
    local g, m = ER.HEX.goldL, ER.HEX.muted
    -- EC
    local b = ER.EC:Balance(me)
    local pos = ER.EC:Position(me)
    local wk = b.weeks[U.Week()] or 0
    self.ec.big:SetText(U.Num(b.net))
    self.ec.text:SetText("Esta semana " .. (wk >= 0 and ER.HEX.good or ER.HEX.bad) .. U.Signed(wk) .. "|r\n" ..
        "Puesto " .. g .. (pos and ("#" .. pos) or "-") .. "|r en la hermandad\n" .. m .. "Pulsa para ver tu cartera|r")
    -- convocatoria
    local ev = ER.Events:Next()
    if ev then
        local su = ev.signups[me]
        local c = ER.Events:Counts(ev)
        self.ev.text:SetText(g .. ER.Events:Title(ev) .. "|r\n" .. U.Until(ev.start) .. "\n" ..
            "Van " .. (c.yes + c.late) .. " · " .. (su and ("Tú: " .. ER.Events.STATUS[su.s].text) or (ER.HEX.bad .. "No has contestado|r")))
        self.ev.yes:Show() self.ev.no:Show() self.ev.more:Show()
        self.ev.yes:OnClick(function()
            local sheet = ER:Cached("sheet", me)
            ER.Events:Signup(ev.id, "yes", sheet and sheet.role or "DPS")
        end)
        self.ev.no:OnClick(function() ER.Events:Signup(ev.id, "no") end)
        self.ev.yes:SetStyle(su and su.s == "yes" and "primary" or "ghost")
    else
        self.ev.text:SetText(m .. "No hay bandas convocadas.|r")
        self.ev.yes:Hide() self.ev.no:Hide() self.ev.more:Hide()
    end
    -- reservas
    local l = ER.SR:Active()
    if l then
        local mine = ER.SR:Mine(l)
        local t = { g .. ER.SR:Title(l) .. "|r" .. (l.locked and " |cffeb544d(cerrada)|r" or "") }
        for _, id in ipairs(mine) do t[#t + 1] = U.ItemText(id) end
        if #mine < (l.max or 2) and not l.locked then t[#t + 1] = ER.HEX.warn .. "Te quedan " .. ((l.max or 2) - #mine) .. " reservas|r" end
        self.sr.text:SetText(table.concat(t, "\n"))
    else
        self.sr.text:SetText(m .. "No hay reservas abiertas.|r")
    end
    -- misiones
    local t = {}
    for _, ms in ipairs(ER.Missions:Active()) do
        local s = ER.Missions.State(ms)
        -- semanales y cadenas ya empezadas
        if s.step <= #ms.steps and (not ms.chain or s.step > 1 or (s.n or 0) > 0) then
            local st = ms.steps[s.step]
            local val = math.min(ER.Missions:Value(ms, s), st.goal)
            local r = ER.MissionCatalog.RARITY[ms.rarity]
            t[#t + 1] = "|cff" .. r.hex .. ms.title .. "|r  " .. m .. val .. "/" .. st.goal .. (#ms.steps > 1 and (" · paso " .. s.step .. "/" .. #ms.steps) or "") .. "|r"
            if #t >= 9 then break end
        end
    end
    self.ms.text:SetText(#t > 0 and table.concat(t, "\n") or (m .. "No hay misiones en curso.|r"))
    -- novedades
    local feed = self:Feed(ER:IsSimple() and 10 or 16)
    self.news.text:SetText(#feed > 0 and table.concat(feed, "\n") or (m .. "Aquí verás lo que pasa en la hermandad: botín, convocatorias, encuestas, misiones...|r"))
end
