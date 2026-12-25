--[[
    Modules/Loot.lua - Mesa de botín del lado de quien reparte (y del consejo).
    Al abrir el cadáver siendo maestro despojador, los objetos épicos (o la calidad elegida) entran en la mesa con
    su método: reserva si alguien lo reservó, si no el método por defecto de la hermandad. Quien reparte abre cada
    objeto (o todos), recibe las respuestas y las tiradas, y entrega con un clic (apunta, cobra EC y, si sigue en
    el cadáver, se lo da).
      Mensajes: LS / LU (a la banda), LR (respuestas, por susurro), LC (respuestas al consejo), LV (votos del consejo)
]]
local ER = EternalReapers
local O = ER.Officer
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local M = ER.Mesa

local L = {}
O.Loot = L
L.session = nil
local lastBoss

ER:On("ER_BOSS_KILL", function(raid, boss, mode) lastBoss = { raid = raid, boss = boss, mode = mode, t = time() } end)

local function isML()
    local method, pIdx, rIdx = GetLootMethod()
    if method ~= "master" then return false end
    if rIdx then return U.Name((GetRaidRosterInfo(rIdx))) == U.Me() end
    return pIdx == 0
end
L.IsML = isML

local function broadcast()
    local s = L.session
    if not s then return end
    local items = {}
    for _, it in ipairs(s.items) do
        items[#items + 1] = { i = it.i, id = it.id, m = it.m, min = it.min, sr = it.sr, st = it.st, w = it.w, ec = it.ec }
    end
    ER:Send("LS", { sid = s.sid, raid = s.raid, mode = s.mode, boss = s.boss, items = items }, "GROUP")
end
L.Broadcast = broadcast

local function update(it)
    ER:Send("LU", { sid = L.session.sid, i = it.i, st = it.st, w = it.w, ec = it.ec }, "GROUP")
    -- la copia local de la mesa del miembro también
    if M.session and M.session.sid == L.session.sid then
        for _, x in ipairs(M.session.items) do if x.i == it.i then x.st, x.w, x.ec = it.st, it.w, it.ec end end
    end
    ER:Fire("ER_MESA")
end

local function defaultMethod(holders)
    if #holders > 0 then return "sr" end
    local m = ER:Config().loot.method or "roll"
    if m == "sr" then m = "roll" end
    return m
end

function L:NewSession(ids, info)
    info = info or {}
    local sr = ER.SR:Active()
    local s = { sid = O:Id("s"), raid = info.raid, mode = info.mode, boss = info.boss, items = {}, t = time() }
    for i, id in ipairs(ids) do
        local holders = ER.SR:Holders(sr, id)
        s.items[i] = { i = i, id = id, m = defaultMethod(holders), min = ER:Config().ec.minBid or 10, sr = holders,
            st = "new", resp = {}, rolls = {}, votes = {} }
    end
    self.session = s
    self:Window():Show()
    return s
end

-- (4.3.1) Raid Roll Remix se dedica solo al botín: si está encendido, reparte él y esta mesa no se abre sola.
-- El líder puede volver a la mesa de ER en Hermandad > Cambiar ajustes. Lo que entregue Raid Roll se apunta aquí igual.
local enganchado
local function engancharRaidRoll()
    local RR = _G.RaidRollRemix
    if enganchado or type(RR) ~= "table" or not RR.Escuchar then return end
    enganchado = true
    RR.Escuchar("ENTREGADO", function(g)
        if not g.id or ER:Config().loot.useOwn or not U.InGroup() or not RR.Mando() or not O:Can() then return end
        local raid, mode = ER.LootData:CurrentRaid()
        local boss = lastBoss and time() - lastBoss.t < 1800 and lastBoss.boss or nil
        ER:Append("lt.award", { item = g.id, name = g.ganador, method = g.reservado and "sr" or "roll", raid = raid, mode = mode,
            boss = boss, sid = O:Id("s") })
    end)
end
engancharRaidRoll()
function L:Cede() return IsAddOnLoaded("RaidRollRemix") and not ER:Config().loot.useOwn end

-- Al abrir el botín
ER:On("LOOT_OPENED", function()
    engancharRaidRoll()
    if L:Cede() then return end
    if not U.InGroup() or not isML() or not O:Can() then return end
    local min = ER:Config().loot.minQuality or 4
    local ids = {}
    for slot = 1, GetNumLootItems() do
        local link = GetLootSlotLink(slot)
        local _, _, _, quality = GetLootSlotInfo(slot)
        if link and (quality or 0) >= min then ids[#ids + 1] = U.ItemId(link) end
    end
    if #ids == 0 then return end
    -- misma mesa si se vuelve a abrir el mismo cadáver
    local s = L.session
    if s and time() - s.t < 1800 then
        local known = 0
        for _, id in ipairs(ids) do for _, it in ipairs(s.items) do if it.id == id then known = known + 1 break end end end
        if known == #ids then L:Window():Show() return end
    end
    local raid, mode = ER.LootData:CurrentRaid()
    local npc = ER.LootData.NpcId(UnitGUID("target"))
    local r, b = ER.LootData:BossByNpc(npc or 0)
    local boss = b and b.key or (lastBoss and time() - lastBoss.t < 600 and lastBoss.boss) or nil
    L:NewSession(ids, { raid = r and r.key or raid, mode = mode, boss = boss })
end)

-------------------------------------------------------------------------------
-- Respuestas, tiradas y votos
-------------------------------------------------------------------------------
local function item(sid, i)
    local s = L.session
    if not s or s.sid ~= sid then return end
    for _, it in ipairs(s.items) do if it.i == i then return it end end
end

local function shareCouncil(it)
    ER:Debounce("lc" .. it.i, 1, function()
        ER:Send("LC", { sid = L.session.sid, i = it.i, resp = it.resp }, "GROUP")
    end)
end

ER:OnMessage("LR", function(p, sender)
    if type(p) ~= "table" then return end
    local it = item(p.sid, p.i)
    if not it or it.st ~= "open" then return end
    it.resp[sender] = { r = p.r, b = tonumber(p.b), note = p.note, t = time() }
    if it.m == "council" then shareCouncil(it) end
    L:Refresh()
end)

-- Copia para el consejo (otros oficiales en la banda)
L.council = {}
ER:OnMessage("LC", function(p, sender)
    if type(p) ~= "table" then return end
    L.council[p.sid .. ":" .. p.i] = { resp = p.resp, ml = sender }
    L:Refresh()
end)
ER:OnMessage("LV", function(p, sender)
    if type(p) ~= "table" or not ER.Perm:IsCouncil(sender) then return end
    local it = item(p.sid, p.i)
    if it then it.votes[sender] = p.cand L:Refresh() end
end)

-- «Fulano tira 57 (1-100)»
local rollPattern
local function parseRoll(msg)
    if not rollPattern then
        local f = RANDOM_ROLL_RESULT or "%s rolls %d (%d-%d)"
        f = f:gsub("([%(%)%.%-%+%[%]%^%$])", "%%%1"):gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
        rollPattern = "^" .. f .. "$"
    end
    local name, roll, lo, hi = msg:match(rollPattern)
    return U.Name(name), tonumber(roll), tonumber(lo), tonumber(hi)
end

ER:On("CHAT_MSG_SYSTEM", function(msg)
    local s = L.session
    if not s then return end
    local name, roll, lo, hi = parseRoll(msg or "")
    if not name or lo ~= 1 or hi ~= 100 then return end
    -- la tirada va al primer objeto abierto (sr/roll) en el que respondió y aún no ha tirado
    for _, it in ipairs(s.items) do
        if it.st == "open" and (it.m == "sr" or it.m == "roll") and not it.rolls[name] then
            local r = it.resp[name]
            local can = r and r.r ~= "pass"
            if it.m == "sr" then
                can = false
                for _, h in ipairs(it.sr or {}) do if ER.Players:Main(h) == ER.Players:Main(name) then can = true end end
            end
            if can then
                it.rolls[name] = roll
                L:Refresh()
                return
            end
        end
    end
end)

-- Ganador propuesto: { name, value, text }
function L:Suggest(it)
    local best, val
    if it.m == "sr" or it.m == "roll" then
        for n, r in pairs(it.rolls) do if not val or r > val or (r == val and n < best) then best, val = n, r end end
        return best, val and ("tirada " .. val)
    elseif it.m == "ec" then
        local bt
        for n, r in pairs(it.resp) do
            if r.r ~= "pass" and r.b and ER.EC:Balance(n).net >= r.b then
                if not val or r.b > val or (r.b == val and r.t < bt) then best, val, bt = n, r.b, r.t end
            end
        end
        return best, val and (val .. " EC"), val
    else
        local count = {}
        for _, cand in pairs(it.votes) do count[cand] = (count[cand] or 0) + 1 end
        for n, c in pairs(count) do if not val or c > val then best, val = n, c end end
        return best, val and U.Plural(val, "voto")
    end
end

function L:Open(it)
    it.st = "open"
    it.resp, it.rolls, it.votes = {}, {}, {}
    local m = M.METHOD[it.m]
    local extra = ""
    if it.m == "sr" then extra = " · reservado por " .. table.concat(it.sr or {}, ", ") end
    if it.m == "ec" then extra = " · puja mínima " .. it.min .. " EC (/er mesa)" end
    U.Chat("[ER] " .. U.ItemText(it.id) .. " · " .. m.text .. extra, U.InRaid() and "RAID_WARNING" or nil)
    broadcast()
    L:Refresh()
end

function L:Cancel(it)
    it.st = "cancel"
    update(it)
    L:Refresh()
end

local function giveFromCorpse(itemId, name)
    if not isML() then return false end
    for slot = 1, GetNumLootItems() do
        if U.ItemId(GetLootSlotLink(slot)) == itemId then
            for ci = 1, 40 do
                local cand = GetMasterLootCandidate(ci)
                if cand and U.Name(cand) == name then
                    GiveMasterLoot(slot, ci)
                    return true
                end
            end
        end
    end
    return false
end

function L:Award(it, name, method, ec)
    method = method or it.m
    local s = self.session
    ec = method == "ec" and ec or nil
    local e = ER:Append("lt.award", { item = it.id, name = name, method = method, ec = ec, raid = s.raid, mode = s.mode,
        boss = s.boss, sid = s.sid })
    if not e then ER:Alert("No se pudo apuntar (¿eres oficial?).") return end
    if ec and ec > 0 then
        ER:Append("ec.charge", { name = name, amount = ec, item = it.id, reason = U.Item(it.id).name })
    end
    it.st, it.w, it.ec = "done", name, ec
    update(it)
    local given = giveFromCorpse(it.id, name)
    U.Chat("[ER] " .. U.ItemText(it.id) .. " para " .. name .. (ec and (" por " .. ec .. " EC") or "") ..
        (given and "" or (" · abre comercio con " .. U.Me())))
    L:Refresh()
end

-------------------------------------------------------------------------------
-- Ventana de reparto
-------------------------------------------------------------------------------
local win
local ROW_H = 58

local function methodMenu(it)
    local items = { { text = "Método", title = true } }
    for _, key in ipairs({ "sr", "roll", "ec", "council" }) do
        items[#items + 1] = { text = M.METHOD[key].text, checked = it.m == key, fn = function()
            it.m = key
            if it.st == "open" then L:Open(it) else L:Refresh() end
        end }
    end
    return items
end

local function candidatesMenu(it)
    local items = { { text = "Entregar a...", title = true } }
    local seen = {}
    local function add(n, extra)
        if seen[n] then return end
        seen[n] = true
        items[#items + 1] = { text = U.Colored(n) .. (extra and (" |cff94a0a8" .. extra .. "|r") or ""), fn = function()
            local bid = it.resp[n] and it.resp[n].b
            ER:Confirm("¿Entregar " .. U.ItemText(it.id) .. " a " .. n .. (it.m == "ec" and bid and (" por " .. bid .. " EC") or "") .. "?",
                function() L:Award(it, n, it.m, bid) end, "Entregar")
        end }
    end
    for n, r in pairs(it.resp) do
        if r.r ~= "pass" then add(n, ((M.ANSWER[r.r] or {}).text or "") .. (r.b and (" " .. r.b .. " EC") or "") .. (it.rolls[n] and (" · " .. it.rolls[n]) or "")) end
    end
    for n, r in pairs(it.rolls) do add(n, "tirada " .. r) end
    items[#items + 1] = { text = "Otro jugador...", fn = function()
        ER:Prompt("Entregar a otro", "Nombre", "", function(t)
            local n = U.Name(t)
            if n then L:Award(it, n, "free") end
        end)
    end }
    items[#items + 1] = { text = "Desencantar / banco", fn = function() L:Award(it, U.Me(), "dis") end }
    return items
end

local function respText(it)
    local parts = {}
    local list = {}
    for n, r in pairs(it.resp) do list[#list + 1] = { n = n, r = r } end
    table.sort(list, function(a, b)
        local ra, rb = it.rolls[a.n] or a.r.b or 0, it.rolls[b.n] or b.r.b or 0
        return ra > rb
    end)
    for _, x in ipairs(list) do
        if x.r.r ~= "pass" then
            local a = M.ANSWER[x.r.r]
            local v = it.rolls[x.n] or x.r.b
            local votes = 0
            for _, c in pairs(it.votes) do if c == x.n then votes = votes + 1 end end
            parts[#parts + 1] = U.Colored(x.n) .. " " .. (a and a.text or "") .. (v and (" " .. v) or "") .. (votes > 0 and (" (" .. votes .. "v)") or "")
        end
    end
    -- tiradas sin respuesta en la ventana (gente sin addon)
    for n, r in pairs(it.rolls) do if not it.resp[n] then parts[#parts + 1] = U.Colored(n) .. " " .. r end end
    local passes = 0
    for _, r in pairs(it.resp) do if r.r == "pass" then passes = passes + 1 end end
    local t = table.concat(parts, ", ")
    if passes > 0 then t = t .. (t ~= "" and "  " or "") .. "|cff94a0a8(" .. passes .. " pasan)|r" end
    return t ~= "" and t or "|cff94a0a8Sin respuestas todavía|r"
end

local function makeRow(parent)
    local r = K:Panel(parent, COL.panel, COL.border)
    r:SetHeight(ROW_H - 4)
    r.icon = K:Icon(r, 38)
    r.icon:SetPoint("LEFT", 8, 0)
    r.name = K:Text(r, 13)
    r.name:SetPoint("TOPLEFT", r.icon, "TOPRIGHT", 10, -1)
    r.name:SetWidth(330)
    r.resp = K:Text(r, 11)
    r.resp:SetPoint("BOTTOMLEFT", r.icon, "BOTTOMRIGHT", 10, 0)
    r.resp:SetWidth(470)
    r.resp:SetHeight(26)
    r.resp:SetJustifyV("BOTTOM")
    r.method = K:Button(r, "", 100, 22, "ghost")
    r.method:SetPoint("TOPRIGHT", -8, -6)
    r.action = K:Button(r, "", 150, 22, "primary")
    r.action:SetPoint("BOTTOMRIGHT", -8, 6)
    r.other = K:Button(r, "...", 30, 22, "ghost")
    r.other:SetPoint("RIGHT", r.action, "LEFT", -4, 0)
    r.cancel = K:Button(r, "x", 22, 22, "danger")
    r.cancel:SetPoint("RIGHT", r.method, "LEFT", -4, 0)
    K:Tooltip(r.cancel, "Retirar de la mesa")
    return r
end

local function fill(r, it)
    r:Show()
    r.icon:SetItem(it.id)
    local mm = M.METHOD[it.m]
    r.name:SetText(U.ItemText(it.id) .. (it.m == "sr" and #it.sr > 0 and (" |cff94a0a8(" .. #it.sr .. " reservas)|r") or ""))
    r.method:SetText(mm.text)
    r.method:OnClick(function(b) if it.st ~= "done" then K:Menu(b, methodMenu(it)) end end)
    r.cancel:OnClick(function() L:Cancel(it) end)
    r.other:OnClick(function(b) K:Menu(b, candidatesMenu(it)) end)
    K.Show(r.cancel, it.st == "new" or it.st == "open")
    K.Show(r.other, it.st == "open")
    if it.st == "new" then
        r.resp:SetText(it.m == "sr" and ("Reservado por " .. table.concat(it.sr, ", ")) or "|cff94a0a8Sin abrir|r")
        r.action:SetText("Abrir")
        r.action:SetStyle("primary")
        r.action:OnClick(function() L:Open(it) end)
        r.action:Show()
    elseif it.st == "open" then
        r.resp:SetText(respText(it))
        local best, txt, val = L:Suggest(it)
        if best then
            r.action:SetText("Para " .. best .. (txt and (" · " .. txt) or ""))
            r.action:SetStyle("gold")
            r.action:OnClick(function() L:Award(it, best, it.m, it.m == "ec" and val or nil) end)
        else
            r.action:SetText("Esperando...")
            r.action:SetStyle("ghost")
            r.action:OnClick(function(b) K:Menu(b, candidatesMenu(it)) end)
        end
        r.action:Show()
    else
        r.resp:SetText(it.st == "done" and ("Entregado a " .. U.Colored(it.w) .. (it.ec and (" por " .. it.ec .. " EC") or "")) or "|cff94a0a8Retirado|r")
        r.action:Hide()
    end
end

-- Vista del consejo (no reparte): vota a un candidato
local function fillCouncil(r, it, data)
    r:Show()
    r.icon:SetItem(it.id)
    r.name:SetText(U.ItemText(it.id) .. " |cff94a0a8(consejo)|r")
    local tmp = { resp = data.resp or {}, rolls = {}, votes = {} }
    r.resp:SetText(respText(tmp))
    r.method:SetText("Consejo")
    r.method:OnClick(function() end)
    r.cancel:Hide()
    r.other:Hide()
    r.action:SetText("Votar...")
    r.action:SetStyle("primary")
    r.action:OnClick(function(b)
        local items = { { text = "Voto para...", title = true } }
        for n, x in pairs(data.resp or {}) do
            if x.r ~= "pass" then
                items[#items + 1] = { text = U.Colored(n) .. " |cff94a0a8" .. ((M.ANSWER[x.r] or {}).text or "") .. "|r", fn = function()
                    ER:Send("LV", { sid = M.session.sid, i = it.i, cand = n }, "WHISPER", data.ml)
                    ER:Print("voto enviado: " .. n)
                end }
            end
        end
        K:Menu(b, items)
    end)
    r.action:Show()
end

function L:Window()
    if win then return win end
    win = K:Window("EternalReapersReparto", 820, 140, "Reparto del botín", "Interface\\Icons\\INV_Misc_Bag_10_Blue")
    win.info = K:Text(win.content, 11, COL.muted)
    win.info:SetPoint("TOPLEFT")
    win.info:SetWidth(560)
    win.openAll = K:Button(win.content, "Abrir todos", 110, 22, "primary")
    win.openAll:SetPoint("TOPRIGHT", 0, 2)
    win.openAll:OnClick(function()
        for _, it in ipairs(L.session and L.session.items or {}) do if it.st == "new" then it.st = "open" it.resp, it.rolls, it.votes = {}, {}, {} end end
        U.Chat("[ER] Mesa abierta: responde en la ventana del addon (/er mesa). Sin addon: tira /roll si lo necesitas.")
        broadcast()
        L:Refresh()
    end)
    win.manual = K:Button(win.content, "Añadir objeto", 110, 22, "ghost")
    win.manual:SetPoint("RIGHT", win.openAll, "LEFT", -6, 0)
    win.manual:OnClick(function()
        ER:Form("Añadir a la mesa", { { key = "item", label = "Objeto (mayúsculas + clic)", type = "item" } }, function(v)
            if not v.item then return true end
            if not L.session then L:NewSession({ v.item }, {}) return end
            local holders = ER.SR:Holders(ER.SR:Active(), v.item)
            table.insert(L.session.items, { i = #L.session.items + 1, id = v.item, m = defaultMethod(holders),
                min = ER:Config().ec.minBid or 10, sr = holders, st = "new", resp = {}, rolls = {}, votes = {} })
            L:Refresh()
        end, "Añadir")
    end)
    win.rows = {}
    win:HookScript("OnShow", function() L:Refresh() end)
    return win
end

function L:Refresh()
    if not win or not win:IsShown() then return end
    local s = self.session
    local n = 0
    if s then
        local boss = s.raid and s.boss and ER.LootData:Boss(s.raid, s.boss)
        win.info:SetText((boss and (boss.nameES or boss.name) or "Botín") .. " · " .. #s.items .. " objetos · " ..
            (isML() and "eres el maestro despojador" or "|cfffab340no eres el maestro despojador: entrega por comercio|r"))
        for _, it in ipairs(s.items) do
            n = n + 1
            local r = win.rows[n] or makeRow(win.content)
            win.rows[n] = r
            r:ClearAllPoints()
            r:SetPoint("TOPLEFT", 0, -26 - (n - 1) * ROW_H)
            r:SetPoint("RIGHT")
            fill(r, it)
        end
    end
    -- consejo: objetos de la mesa de otro con respuestas compartidas
    if M.session and (not s or M.session.sid ~= s.sid) then
        for _, it in ipairs(M.session.items) do
            local data = L.council[M.session.sid .. ":" .. it.i]
            if data and it.st == "open" then
                n = n + 1
                local r = win.rows[n] or makeRow(win.content)
                win.rows[n] = r
                r:ClearAllPoints()
                r:SetPoint("TOPLEFT", 0, -26 - (n - 1) * ROW_H)
                r:SetPoint("RIGHT")
                fillCouncil(r, it, data)
            end
        end
        if not s then win.info:SetText("Consejo de botín: vota a quién debería llevarse cada objeto.") end
    end
    if n == 0 and not s then win.info:SetText("No hay mesa. Se abre sola al despojar un jefe siendo maestro despojador.") end
    for i = n + 1, #win.rows do win.rows[i]:Hide() end
    win:SetHeight(70 + math.max(1, n) * ROW_H)
end

ER:On("ER_MESA", function() L:Refresh() end)
ER:Slash("reparto", function() L:Window():Show() end, "ventana de reparto del botín (oficiales)")

-- En la página Mesa de botín, botón para abrir el reparto
ER:Extend("mesa", function(page)
    page:Action("Reparto (oficial)", "gold", function() L:Window():Show() end)
end)

-- Deshacer un reparto desde el Historial
function O.HistoryMenu(r)
    return {
        { text = U.Item(r.item).name, title = true },
        { text = "Marcar entregado", fn = function() ER:Append("lt.delivered", { id = r.id }) end },
        { text = "Deshacer el reparto", fn = function()
            ER:Confirm("¿Deshacer este reparto? Si se pagó con EC, deshaz también el cobro desde el Registro.", function()
                ER:Undo(r.id, "reparto deshecho")
            end, "Deshacer", true)
        end },
    }
end
