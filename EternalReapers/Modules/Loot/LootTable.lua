--[[
    Modules/Loot/LootTable.lua - Mesa de botín, lado del miembro: recibe la mesa de quien reparte y responde.
    Mensajes por el grupo/banda:
      LS { sid, ml, raid, mode, boss, items = { { i, id, m, min, sr = {..}, st, w, ec } } }   la mesa (oficial)
      LU { sid, i, st, w, ec, note }                                                     cambia un objeto
      LR { sid, i, r = bis|up|off|need|pass, b = puja, note }  (susurro a quien reparte)  mi respuesta
    Métodos: sr (tiran quienes reservaron) · roll (tirada libre) · ec (puja ciega de EC) · council (consejo)
    ER.Mesa.session ; ER.Mesa:Respond(i, r, bid, note) ; ER.Mesa:Window()
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

local M = { responses = {} }
ER.Mesa = M

M.METHOD = {
    sr = { text = "Reserva", help = "Tiran los dados solo quienes lo reservaron.", color = COL.cyan },
    roll = { text = "Tirada libre", help = "Quien lo necesite tira los dados; gana el más alto.", color = COL.good },
    ec = { text = "Puja de EC", help = "Puja ciega: gana la puja más alta y paga lo que pujó.", color = COL.goldL },
    council = { text = "Consejo", help = "Di cuánto te sirve; el consejo de botín decide.", color = { 0.75, 0.55, 1 } },
}
M.ANSWER = {
    bis = { text = "BiS", help = "Es mi mejor objeto posible", color = COL.goldL },
    up = { text = "Mejora", help = "Mejora lo que llevo", color = COL.good },
    off = { text = "Secundaria", help = "Para mi otra especialización", color = COL.cyan },
    need = { text = "Lo necesito", color = COL.good },
    pass = { text = "Paso", color = COL.muted },
}

local function validSender(sender)
    if ER.Perm:IsOfficer(sender) then return true end
    local method, pIdx, rIdx = GetLootMethod()
    if method == "master" then
        local ml
        if rIdx then ml = GetRaidRosterInfo(rIdx) elseif pIdx == 0 then ml = UnitName("player") elseif pIdx then ml = UnitName("party" .. pIdx) end
        return U.Name(ml) == sender
    end
    return false
end

ER:OnMessage("LS", function(p, sender)
    if type(p) ~= "table" or type(p.items) ~= "table" or not validSender(sender) then return end
    local fresh = not M.session or M.session.sid ~= p.sid
    p.ml = sender
    M.session = p
    if fresh then M.responses = {} end
    ER:Fire("ER_MESA")
    if fresh and ER.settings.popupLoot then
        local any
        for _, it in ipairs(p.items) do if it.st == "open" then any = true end end
        if any then M:Window():Show() end
    end
end)

ER:OnMessage("LU", function(p, sender)
    local s = M.session
    if not s or type(p) ~= "table" or p.sid ~= s.sid or sender ~= s.ml then return end
    for _, it in ipairs(s.items) do
        if it.i == p.i then
            it.st, it.w, it.ec, it.note = p.st or it.st, p.w, p.ec, p.note
            if p.st == "done" and p.w == U.Me() then
                ER:Toast("¡Has ganado un objeto!", U.ItemText(it.id) .. (p.ec and (" por " .. p.ec .. " EC") or ""), U.Item(it.id).icon)
                PlaySound("LEVELUP")
            end
        end
    end
    ER:Fire("ER_MESA")
end)

function M:Item(i)
    for _, it in ipairs(self.session and self.session.items or {}) do if it.i == i then return it end end
end

function M:Respond(i, r, bid, note)
    local s = self.session
    local it = self:Item(i)
    if not s or not it then return end
    if it.m == "ec" and r ~= "pass" then
        bid = math.floor(tonumber(bid) or 0)
        local have = ER.EC:Balance(U.Me()).net
        if bid < (it.min or 0) then ER:Alert("La puja mínima es " .. (it.min or 0) .. " EC.") return end
        if bid > have then ER:Alert("No tienes tantos EC (tienes " .. U.Num(have) .. ").") return end
    end
    if (it.m == "sr" or it.m == "roll") and r ~= "pass" then RandomRoll(1, 100) end
    self.responses[i] = { r = r, b = bid, note = note }
    ER:Send("LR", { sid = s.sid, i = i, r = r, b = bid, note = note }, "WHISPER", s.ml)
    ER:Fire("ER_MESA")
end

-------------------------------------------------------------------------------
-- Ventana de respuesta
-------------------------------------------------------------------------------
local win
local ROW_H = 64

local function makeRow(parent)
    local r = K:Panel(parent, COL.panel, COL.border)
    r:SetHeight(ROW_H - 4)
    r.icon = K:Icon(r, 40)
    r.icon:SetPoint("LEFT", 8, 0)
    r.name = K:Text(r, 13)
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -1)
    r.name:SetWidth(280)
    r.method = K:Text(r, 11, COL.muted)
    r.method:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 1)
    r.method:SetWidth(300)
    r.btns = {}
    for j, key in ipairs({ "bis", "up", "off", "pass" }) do
        local b = K:Button(r, M.ANSWER[key].text, 78, 24, key == "pass" and "ghost" or "primary")
        b.key = key
        if M.ANSWER[key].help then K:Tooltip(b, M.ANSWER[key].text, M.ANSWER[key].help) end
        r.btns[j] = b
    end
    r.bid = K:EditBox(r, 70, 24, "EC")
    r.bidBtn = K:Button(r, "Pujar", 70, 24, "gold")
    r.need = K:Button(r, "Tirar dados", 100, 24, "primary")
    r.status = K:Text(r, 12, nil, nil, "RIGHT")
    r.status:SetPoint("RIGHT", -12, 0)
    r.status:SetWidth(280)
    return r
end

local function fillRow(r, it)
    r:Show()
    r.icon:SetItem(it.id)
    r.name:SetText(U.ItemText(it.id))
    local m = M.METHOD[it.m] or M.METHOD.roll
    local extra = ""
    if it.m == "sr" and it.sr and #it.sr > 0 then extra = " · reservado por " .. table.concat(it.sr, ", ") end
    if it.m == "ec" then extra = " · mínimo " .. (it.min or 0) .. " EC · tienes " .. U.Num(ER.EC:Balance(U.Me()).net) end
    r.method:SetText(string.format("|cff%02x%02x%02x%s|r%s", m.color[1] * 255, m.color[2] * 255, m.color[3] * 255, m.text, extra))
    for _, b in ipairs(r.btns) do b:Hide() end
    r.bid:Hide() r.bidBtn:Hide() r.need:Hide()
    r.status:SetText("")
    local mine = M.responses[it.i]
    if it.st == "done" then
        r.status:SetText(it.w and ("Para " .. U.Colored(it.w) .. (it.ec and (" · " .. it.ec .. " EC") or "")) or "Repartido")
        return
    elseif it.st == "cancel" then
        r.status:SetText("|cff94a0a8Retirado de la mesa|r")
        return
    end
    if mine then
        local a = M.ANSWER[mine.r]
        r.status:SetText("Tu respuesta: " .. (a and a.text or mine.r) .. (mine.b and (" · " .. mine.b .. " EC") or "") ..
            "\n|cff94a0a8esperando a quien reparte...|r")
        return
    end
    local x = -12
    local function place(b)
        b:ClearAllPoints()
        b:SetPoint("RIGHT", x, 0)
        x = x - b:GetWidth() - 6
        b:Show()
    end
    if it.m == "council" then
        for j = #r.btns, 1, -1 do
            local b = r.btns[j]
            b:OnClick(function() M:Respond(it.i, b.key) end)
            place(b)
        end
    elseif it.m == "ec" then
        local pass = r.btns[4]
        pass:OnClick(function() M:Respond(it.i, "pass") end)
        place(pass)
        r.bidBtn:OnClick(function() M:Respond(it.i, "bid", r.bid:GetText()) end)
        place(r.bidBtn)
        r.bid:SetText(tostring(it.min or ""))
        r.bid.onEnter = function(t) M:Respond(it.i, "bid", t) end
        place(r.bid)
    else
        local can = true
        if it.m == "sr" then
            can = false
            for _, n in ipairs(it.sr or {}) do if ER.Players:Main(n) == ER.Players:Main(U.Me()) or n == U.Me() then can = true end end
        end
        if can then
            local pass = r.btns[4]
            pass:OnClick(function() M:Respond(it.i, "pass") end)
            place(pass)
            r.need:SetText(it.m == "sr" and "Tirar (reserva)" or "Tirar dados")
            r.need:OnClick(function() M:Respond(it.i, "need") end)
            place(r.need)
        else
            r.status:SetText("|cff94a0a8No lo reservaste: solo tiran quienes lo reservaron.|r")
        end
    end
end

function M:Window()
    if win then return win end
    win = K:Window("EternalReapersMesa", 760, 120, "Mesa de botín", "Interface\\Icons\\INV_Misc_Bag_10_Blue")
    win.info = K:Text(win.content, 11, COL.muted)
    win.info:SetPoint("TOPLEFT")
    win.info:SetWidth(720)
    win.rows = {}
    win:SetScript("OnHide", nil)
    function win:Refresh()
        local s = M.session
        if not s then self:Hide() return end
        local boss = s.boss and s.raid and ER.LootData:Boss(s.raid, s.boss)
        self.info:SetText("Reparte " .. U.Colored(s.ml) .. (boss and (" · " .. (boss.nameES or boss.name)) or "") ..
            "   ·   Elige una respuesta por objeto. Puedes cerrar esta ventana y abrirla con /er mesa.")
        local n = 0
        for _, it in ipairs(s.items) do
            n = n + 1
            local r = self.rows[n] or makeRow(self.content, n)
            self.rows[n] = r
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -20 - (n - 1) * ROW_H)
            r:SetPoint("RIGHT", 0, 0)
            fillRow(r, it)
        end
        for i = n + 1, #self.rows do self.rows[i]:Hide() end
        self:SetHeight(60 + 20 + n * ROW_H)
    end
    win:HookScript("OnShow", function(self) self:Refresh() end)
    return win
end

ER:On("ER_MESA", function()
    if win and win:IsShown() then win:Refresh() end
    if ER.pages.mesa and ER.pages.mesa:Visible() then ER:RefreshPage() end
end)
ER:Slash("mesa", function() if M.session then M:Window():Show() else ER:Open("mesa") end end, "abre la Mesa de botín")

-------------------------------------------------------------------------------
-- Página: la mesa en curso y cómo funciona; el complemento de oficiales añade el control
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "mesa", section = "loot", order = 2, title = "Mesa de botín", icon = "Interface\\Icons\\INV_Misc_Bag_10_Blue",
    subtitle = "Lo que cae en la banda se reparte aquí: reserva, tirada, puja de EC o consejo.",
    badge = function()
        local n = 0
        for _, it in ipairs(M.session and M.session.items or {}) do
            if it.st == "open" and not M.responses[it.i] then n = n + 1 end
        end
        return n
    end,
})

function page:build(f)
    self.cur = K:Table(f, {
        { key = "item", title = "Objeto", weight = 1, icon = function(it) return it.id end, text = function(it) return U.ItemText(it.id) end },
        { key = "m", title = "Cómo se reparte", width = 130, text = function(it) return (M.METHOD[it.m] or {}).text or "" end },
        { key = "st", title = "Estado", width = 200, text = function(it)
            if it.st == "done" then return "Para " .. U.Colored(it.w or "?") .. (it.ec and (" · " .. it.ec .. " EC") or "") end
            if it.st == "cancel" then return "|cff94a0a8Retirado|r" end
            local mine = M.responses[it.i]
            return mine and ("Respondido: " .. ((M.ANSWER[mine.r] or {}).text or "puja " .. tostring(mine.b))) or "|cfffab340Esperando tu respuesta|r"
          end },
    }, {
        rowH = 30, empty = "No hay ninguna mesa abierta. Cuando quien reparte abra el botín de un jefe, saldrá aquí y en una ventana.",
        onClick = function() M:Window():Show() end,
    })
    self.cur:SetPoint("TOPLEFT", 0, 0)
    self.cur:SetPoint("RIGHT")
    self.cur:SetHeight(240)

    local help = K:Card(f, "Cómo funciona", "Interface\\Icons\\INV_Misc_Book_08")
    help:SetPoint("TOPLEFT", self.cur, "BOTTOMLEFT", 0, -12)
    help:SetPoint("BOTTOMRIGHT")
    self.help = help
    local t = K:Text(help.body, 12)
    t:SetPoint("TOPLEFT")
    t:SetPoint("RIGHT")
    t:SetJustifyV("TOP")
    t:SetSpacing(4)
    local lines = {}
    for _, key in ipairs({ "sr", "roll", "ec", "council" }) do
        local m = M.METHOD[key]
        lines[#lines + 1] = string.format("|cff%02x%02x%02x%s:|r %s", m.color[1] * 255, m.color[2] * 255, m.color[3] * 255, m.text, m.help)
    end
    lines[#lines + 1] = ""
    lines[#lines + 1] = "Cuando ganas algo te sale un aviso. Abre comercio con quien reparte: con el botón «Poner botín» te lo da al momento (aceptar el comercio lo pulsáis los dos)."
    t:SetText(table.concat(lines, "\n"))
end

function page:refresh()
    self.cur:SetRows(M.session and M.session.items or {})
end
