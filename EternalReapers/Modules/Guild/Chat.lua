--[[
    Modules/Guild/Chat.lua - Chat de hermandad dentro del addon: solo la hermandad.
      Mensajes del canal de hermandad, logros (los del juego y los de la hermandad: legendarios, títulos, cadenas,
      primeras muertes) y quién se conecta, se desconecta, entra o sale. Con filtros, lista de conectados y una
      caja para escribir. Se guardan las últimas 400 líneas por hermandad.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

local CH = {}
ER.Chat = CH
local MAX = 400
CH.unread = 0


local function log()
    if not ER.sv or not ER.guild then return nil end
    ER.sv.chat = ER.sv.chat or {}
    local key = ER.guildKey or "g"
    ER.sv.chat[key] = ER.sv.chat[key] or { lines = {}, seen = {} }
    return ER.sv.chat[key]
end

local function classOf(name)
    local m = ER.Roster:Get(name)
    return m and m.classFile
end

-- Título de hermandad del jugador: el que lleva puesto o, si no eligió ninguno, el que tenga.
local function titleOf(name)
    local P = ER.Players
    if not P or not P.Title then return nil end
    local t = P:Title(name)
    if not t and P.TitlesOf then t = P:TitlesOf(name)[1] end
    return t
end

-- «<Título> [Nombre]»: el título en su color y el nombre en el de su clase (U.ClassHex ya trae el |cff).
local function nameLink(name)
    local c = (U.ClassHex and classOf(name)) and U.ClassHex(classOf(name)) or "|cffffffff"
    local link = "|Hplayer:" .. name .. "|h" .. c .. "[" .. name .. "]|r|h"
    local t = titleOf(name)
    if t and t.name then return "|cff" .. (t.color or "f2d16b") .. "<" .. t.name .. ">|r " .. link end
    return link
end

local function format(l)
    local time = "|cff5a6470" .. date("%H:%M", l.t) .. "|r "
    if l.k == "msg" then
        return time .. nameLink(l.a) .. ": " .. l.m
    elseif l.k == "achv" then
        return time .. "|TInterface\\Icons\\Achievement_Quests_Completed_08:14|t |cfff2d16b" .. l.m .. "|r"
    else
        return time .. "|cff94a0a8" .. l.m .. "|r"
    end
end

function CH:Add(kind, author, msg, id)
    local L = log()
    if not L or not msg or msg == "" then return end
    if id then
        if L.seen[id] then return end
        L.seen[id] = true
    end
    local line = { t = time(), k = kind, a = author, m = msg }
    L.lines[#L.lines + 1] = line
    while #L.lines > MAX do table.remove(L.lines, 1) end
    if not (ER.current and ER.current.key == "chat" and ER.main and ER.main:IsShown()) and kind == "msg" and author ~= U.Me() then
        CH.unread = CH.unread + 1
        if ER.PaintNav then ER:PaintNav() end
    end
    ER:Fire("ER_CHAT", line)
end

-- Mensajes de la hermandad
ER:On("CHAT_MSG_GUILD", function(msg, author)
    CH:Add("msg", U.Name(author), msg)
end)
-- Logros del juego («%s ha conseguido el logro ...»)
ER:On("CHAT_MSG_GUILD_ACHIEVEMENT", function(msg, author)
    local name = U.Name(author)
    CH:Add("achv", name, ((msg or ""):gsub("%%s", name or "?")))
end)

-- Conexiones, entradas y salidas (mensajes del sistema)
local patterns
local function pat(fmt)
    if not fmt then return nil end
    return "^" .. fmt:gsub("([%(%)%.%-%+%[%]%^%$%*%?])", "%%%1"):gsub("%%s", "(.-)") .. "$"
end
ER:On("CHAT_MSG_SYSTEM", function(msg)
    if not patterns then
        patterns = {
            { p = pat(ERR_FRIEND_ONLINE_SS), f = function(a, b) return b or a, "se ha conectado" end, guild = true },
            { p = pat(ERR_FRIEND_OFFLINE_S), f = function(a) return a, "se ha desconectado" end, guild = true },
            { p = pat(ERR_GUILD_JOIN_S), f = function(a) return a, "entra en la hermandad. ¡Bienvenido/a!" end },
            { p = pat(ERR_GUILD_LEAVE_S), f = function(a) return a, "ha dejado la hermandad" end },
        }
    end
    for _, x in ipairs(patterns) do
        if x.p then
            local a, b = (msg or ""):match(x.p)
            if a then
                local name, what = x.f(a, b)
                name = U.Name(name)
                if name and (not x.guild or ER.Roster:Get(name)) then
                    CH:Add("conn", name, name .. " " .. what)
                end
                return
            end
        end
    end
end)

-- Logros de la hermandad desde el registro
ER:On("ER_ENTRY", function(e)
    local p, k = e.p or {}, e.k
    local txt
    if k == "lg.done" then
        local lg = ER.Legends.LIST[p.legend or ""]
        txt = (p.name or "?") .. " consigue " .. (lg and lg.name or "un legendario") .. "!"
    elseif k == "lf.feat" then
        txt = p.text
    elseif k == "pl.titlegive" and not p.take then
        local t = ER:View("pl").titles[p.id or ""]
        txt = (p.name or "?") .. " recibe el título «" .. (t and t.name or "?") .. "»"
    elseif k == "ms.paid" then
        local m = ER.Missions:Get(p.id)
        if m and (m.rarity == "epic" or m.rarity == "legendary") then txt = (p.name or "?") .. " completa la cadena «" .. m.title .. "»" end
    end
    if txt and time() - (e.t or 0) < 86400 then CH:Add("achv", p.name, txt, e.id) end
end)

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "chat", section = "guild", order = 2, title = "Chat de hermandad", icon = "Interface\\Icons\\INV_Letter_15",
    subtitle = "La hermandad, sus logros y quién se conecta.",
    slash = { "chat" },
    badge = function() return CH.unread end,
})

function page:build(f)
    self.filter = self.filter or "all"
    self.seg = K:Segments(f, {
        { key = "all", text = "Todo" }, { key = "msg", text = "Mensajes" }, { key = "achv", text = "Logros" }, { key = "conn", text = "Conexiones" },
    }, function() return self.filter end, function(v) self.filter = v self:Fill() end)
    self.seg:SetPoint("TOPLEFT")
    self.motd = K:Text(f, 11, COL.goldL)
    self.motd:SetPoint("LEFT", self.seg, "RIGHT", 12, 0)
    self.motd:SetPoint("RIGHT", -210, 0)

    local box = K:Panel(f, COL.bg, COL.border)
    box:SetPoint("TOPLEFT", 0, -32)
    box:SetPoint("BOTTOMRIGHT", -210, 34)
    local smf = CreateFrame("ScrollingMessageFrame", nil, box)
    smf:SetPoint("TOPLEFT", 8, -6)
    smf:SetPoint("BOTTOMRIGHT", -8, 6)
    smf:SetFont(K.FONT, math.floor(13 * (K.FONT_SCALE or 1) + 0.5), "")
    smf:SetShadowColor(0, 0, 0, 0.9)
    smf:SetShadowOffset(1, -1)
    smf:SetJustifyH("LEFT")
    smf:SetMaxLines(MAX)
    smf:SetFading(false)
    if smf.SetIndentedWordWrap then smf:SetIndentedWordWrap(true) end
    if smf.SetHyperlinksEnabled then smf:SetHyperlinksEnabled(true) end
    smf:SetScript("OnHyperlinkClick", function(_, link, text, button) SetItemRef(link, text, button) end)
    smf:SetScript("OnHyperlinkEnter", function(self2, link)
        if link:match("^item:") or link:match("^achievement:") or link:match("^spell:") then
            GameTooltip:SetOwner(self2, "ANCHOR_CURSOR")
            GameTooltip:SetHyperlink(link)
            GameTooltip:Show()
        end
    end)
    smf:SetScript("OnHyperlinkLeave", function() GameTooltip:Hide() end)
    smf:EnableMouseWheel(true)
    smf:SetScript("OnMouseWheel", function(self2, d)
        if d > 0 then
            if IsShiftKeyDown() then self2:ScrollToTop() else self2:ScrollUp() self2:ScrollUp() end
        else
            if IsShiftKeyDown() then self2:ScrollToBottom() else self2:ScrollDown() self2:ScrollDown() end
        end
    end)
    self.smf = smf

    local input = K:EditBox(f, 100, 28, "Escribe a la hermandad y pulsa Intro...")
    input:SetPoint("BOTTOMLEFT")
    input:SetPoint("RIGHT", -210, 0)
    input:SetMaxLetters(255)
    input.onEnter = function(t)
        t = U.Trim(t or "")
        if t ~= "" then SendChatMessage(t, "GUILD") end
        input:SetText("")
    end
    self.input = input

    local on = K:Card(f, "Conectados", "Interface\\Icons\\INV_Misc_GroupLooking")
    on:SetPoint("TOPLEFT", box, "TOPRIGHT", 10, 0)
    on:SetPoint("BOTTOMRIGHT")
    self.onCard = on
    self.onScroll = K:Scroll(on.body)
    self.onScroll:SetAllPoints()
    self.onRows = {}
end

function page:Fill()
    local L = log()
    self.smf:Clear()
    if not L then return end
    for _, l in ipairs(L.lines) do
        if self.filter == "all" or self.filter == l.k then self.smf:AddMessage(format(l), 1, 1, 1) end
    end
    self.smf:ScrollToBottom()
end

local function onlineRow(parent)
    local b = CreateFrame("Button", nil, parent)
    b:SetHeight(20)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.text = K:Text(b, 12)
    b.text:SetPoint("LEFT", 2, 0)
    b.text:SetPoint("RIGHT", -2, 0)
    b:SetHighlightTexture(ER.WHITE)
    b:GetHighlightTexture():SetVertexColor(COL.cyan[1], COL.cyan[2], COL.cyan[3], 0.12)
    b:SetScript("OnClick", function(self2, btn)
        if btn == "RightButton" then K:Menu("cursor", ER.Players:Menu(self2.name)) else ChatFrame_SendTell(self2.name) end
    end)
    b:SetScript("OnEnter", function(self2)
        local m = ER.Roster:Get(self2.name)
        GameTooltip:SetOwner(self2, "ANCHOR_LEFT")
        GameTooltip:AddLine(ER.Players:Display(self2.name, true))
        if m then GameTooltip:AddLine((m.level or "") .. " · " .. (m.rank or "") .. (m.zone and (" · " .. m.zone) or ""), 0.8, 0.8, 0.8) end
        GameTooltip:AddLine("Clic: susurrar · Clic derecho: opciones", 0.6, 0.63, 0.66)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return b
end

function page:refresh()
    self.seg:Refresh()
    CH.unread = 0
    ER:PaintNav()
    local motd = GetGuildRosterMOTD and GetGuildRosterMOTD() or ""
    self.motd:SetText(motd ~= "" and ("Mensaje del día: " .. motd) or "")
    self:Fill()
    local list = {}
    for _, m in ipairs(ER.Roster:List()) do if m.online then list[#list + 1] = m end end
    table.sort(list, function(a, b)
        if (a.rankIndex or 9) ~= (b.rankIndex or 9) then return (a.rankIndex or 9) < (b.rankIndex or 9) end
        return a.name < b.name
    end)
    self.onCard.title:SetText("Conectados (" .. #list .. ")")
    for i, m in ipairs(list) do
        local r = self.onRows[i] or onlineRow(self.onScroll.child)
        self.onRows[i] = r
        r:ClearAllPoints()
        r:SetPoint("TOPLEFT", 0, -(i - 1) * 21)
        r:SetPoint("RIGHT", self.onScroll.child, "RIGHT")
        r.name = m.name
        r.text:SetText(U.Colored(m.name, m.classFile) .. ((m.level or 80) < 80 and (" |cff94a0a8" .. m.level .. "|r") or ""))
        r:Show()
    end
    for i = #list + 1, #self.onRows do self.onRows[i]:Hide() end
    self.onScroll:SetChildHeight(#list * 21)
end

ER:On("ER_CHAT", function(line)
    local p = ER.pages and ER.pages.chat
    if p and p.frame and p.frame:IsShown() and p.smf and (p.filter == "all" or p.filter == line.k) then
        p.smf:AddMessage(format(line), 1, 1, 1)
    end
end)
ER:On("ER_ROSTER", function()
    if ER.current and ER.current.key == "chat" then ER:Debounce("chatroster", 2, function() ER:RefreshPage() end) end
end)
