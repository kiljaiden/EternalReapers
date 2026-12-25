--[[
    Modules/Economy/Bank.lua - Banco de hermandad: foto del banco (la sube un oficial al abrirlo), peticiones y
    donaciones.
      bk.req      { id, item?, text?, qty, note }        cada uno pide algo
      bk.reqstate { id, state = done|no, note }          oficial
      bk.donate   { id, gold?, item?, qty?, note }       cada uno avisa de lo que dona
      bk.thanks   { id, ec? }                            oficial: lo confirma (los EC se dan con ec.award)
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local LV = ER.Perm.LEVEL

local BK = {}
ER.Bank = BK

ER:Reducer("bk", {
    reset = function(v) v.reqs, v.donations = {}, {} end,
    apply = function(v, e)
        local p, k = e.p, e.k
        if k == "bk.req" and type(p.id) == "string" then
            v.reqs[p.id] = { id = p.id, item = tonumber(p.item), text = p.text, qty = tonumber(p.qty) or 1, note = p.note, by = e.a, t = e.t }
        elseif k == "bk.reqstate" then
            local r = v.reqs[p.id or ""]
            if r then r.state, r.stateNote, r.stateBy = p.state, p.note, e.a end
        elseif k == "bk.donate" and type(p.id) == "string" then
            v.donations[p.id] = { id = p.id, gold = tonumber(p.gold), item = tonumber(p.item), qty = tonumber(p.qty) or 1, note = p.note, by = e.a, t = e.t }
        elseif k == "bk.thanks" then
            local d = v.donations[p.id or ""]
            if d then d.ok, d.ec = e.t, p.ec end
        end
    end,
})
ER:Rule("bk.req", LV.MEMBER)
ER:Rule("bk.donate", LV.MEMBER)
ER:Rule("bk.reqstate", LV.OFFICER)
ER:Rule("bk.thanks", LV.OFFICER)

-- Foto del banco: la toma quien lo abre (solo se comparte si es oficial)
local scanning
local function scanBank()
    if scanning then return end
    scanning = true
    local tabs = GetNumGuildBankTabs() or 0
    local items = {}
    local tab = 0
    local function nextTab()
        tab = tab + 1
        if tab > tabs or not (GuildBankFrame and GuildBankFrame:IsShown()) then
            scanning = false
            if tab > tabs then
                local data = { money = GetGuildBankMoney(), items = items, by = U.Me(), tabs = tabs }
                if ER.Perm:IsOfficer() then ER:Publish("bank", data, "Banco") else
                    ER.guild.cache.bank = ER.guild.cache.bank or {}
                    ER.guild.cache.bank.Banco = { t = time(), d = data }
                end
                ER:Fire("ER_DATA", { bk = true })
            end
            return
        end
        local name, _, viewable = GetGuildBankTabInfo(tab)
        if not viewable then nextTab() return end
        QueryGuildBankTab(tab)
        ER:After(1.2, function()
            for slot = 1, 98 do
                local link = GetGuildBankItemLink(tab, slot)
                if link then
                    local _, count = GetGuildBankItemInfo(tab, slot)
                    local id = U.ItemId(link)
                    local key = id
                    items[key] = items[key] or { id = id, n = 0, tabs = {} }
                    items[key].n = items[key].n + (count or 1)
                    items[key].tabs[name or tab] = true
                end
            end
            nextTab()
        end)
    end
    nextTab()
end
ER:On("GUILDBANKFRAME_OPENED", function() ER:After(1, function() ER:Safe(scanBank) end) end)

function BK:Snapshot()
    local d, t = ER:Cached("bank", "Banco")
    return d, t
end

local page = ER:Page({
    key = "bank", section = "economy", order = 4, title = "Banco", icon = "Interface\\Icons\\INV_Misc_Bag_15",
    subtitle = "Lo que hay en el banco de la hermandad. Pide lo que necesites o avisa de tus donaciones.",
    slash = { "banco" },
})

function page:build(f)
    self.mode = self.mode or "items"
    self.query = self.query or ""
    self.seg = K:Segments(f, { { key = "items", text = "Contenido" }, { key = "reqs", text = "Peticiones" }, { key = "don", text = "Donaciones" } },
        function() return self.mode end, function(v) self.mode = v ER:RefreshPage() end)
    self.seg:SetPoint("TOPLEFT")
    local search = K:EditBox(f, 180, 24, "Buscar objeto...")
    search:SetPoint("LEFT", self.seg, "RIGHT", 10, 0)
    search.onChange = function(t) self.query = t ER:RefreshPage() end
    self.info = K:Text(f, 11, COL.muted)
    self.info:SetPoint("LEFT", search, "RIGHT", 10, 0)

    self.items = K:Table(f, {
        { key = "name", title = "Objeto", weight = 1, icon = function(r) return r.id end, text = function(r) return U.ItemText(r.id) end,
          sort = function(r) return U.Item(r.id).name end },
        { key = "n", title = "Cantidad", width = 70, align = "RIGHT", text = function(r) return r.n end, sort = function(r) return r.n end },
        { key = "tabs", title = "Pestaña", width = 140, text = function(r) return table.concat(U.Keys(r.tabs), ", ") end },
    }, {
        sortKey = "name",
        empty = "Aún no hay foto del banco. Se hace sola cuando un oficial abre el banco de hermandad con el addon.",
        menu = function(r) return { { text = U.Item(r.id).name, title = true }, { text = "Pedir este objeto", fn = function() BK:Ask(r.id) end } } end,
        onDouble = function(r) BK:Ask(r.id) end,
    })
    self.items:SetPoint("TOPLEFT", 0, -32)
    self.items:SetPoint("BOTTOMRIGHT")

    self.reqs = K:Table(f, {
        { key = "what", title = "Petición", weight = 1, icon = function(r) return r.item end,
          text = function(r) return (r.item and U.ItemText(r.item) or r.text or "?") .. (r.qty > 1 and (" x" .. r.qty) or "") end },
        { key = "by", title = "Quién", width = 110, text = function(r) return U.Colored(r.by) end },
        { key = "t", title = "Cuándo", width = 90, text = function(r) return U.Ago(r.t) end, sort = function(r) return r.t end },
        { key = "state", title = "Estado", width = 120, text = function(r)
            if r.state == "done" then return "|cff5cd673Entregado|r" elseif r.state == "no" then return "|cffeb544dDenegado|r" end
            return "|cfffab340Pendiente|r" end },
    }, {
        sortKey = "t", sortDesc = true, empty = "No hay peticiones.",
        tip = function(r) return { r.item and U.Item(r.item).name or r.text or "", r.note or "", r.stateNote or "" } end,
        menu = function(r) return ER.Officer and ER.Officer.BankReqMenu and ER.Officer.BankReqMenu(r) or nil end,
    })
    self.reqs:SetPoint("TOPLEFT", 0, -32)
    self.reqs:SetPoint("BOTTOMRIGHT")

    self.don = K:Table(f, {
        { key = "what", title = "Donación", weight = 1, icon = function(r) return r.item end, text = function(r)
            if r.gold then return U.Money(r.gold * 10000) end
            return (r.item and U.ItemText(r.item) or "?") .. (r.qty > 1 and (" x" .. r.qty) or "") end },
        { key = "by", title = "Quién", width = 110, text = function(r) return U.Colored(r.by) end },
        { key = "t", title = "Cuándo", width = 90, text = function(r) return U.Ago(r.t) end, sort = function(r) return r.t end },
        { key = "ok", title = "Estado", width = 140, text = function(r)
            if r.ok then return "|cff5cd673Gracias" .. (r.ec and (" (+" .. r.ec .. " EC)") or "") .. "|r" end
            return "|cfffab340Sin confirmar|r" end },
    }, {
        sortKey = "t", sortDesc = true, empty = "Nadie ha avisado de donaciones todavía. ¡Gracias por ayudar!",
        menu = function(r) return ER.Officer and ER.Officer.DonationMenu and ER.Officer.DonationMenu(r) or nil end,
    })
    self.don:SetPoint("TOPLEFT", 0, -32)
    self.don:SetPoint("BOTTOMRIGHT")

    self:Action("He donado...", "ghost", function() BK:Donate() end)
    self:Action("Pedir algo", "primary", function() BK:Ask() end)
end

function BK:Ask(itemId)
    ER:Form("Pedir al banco", {
        { key = "item", label = "Objeto (mayúsculas + clic) o vacío", type = "item", default = itemId and U.ItemText(itemId) or nil },
        { key = "text", label = "O descríbelo" },
        { key = "qty", label = "Cantidad", type = "number", default = 1 },
        { key = "note", label = "¿Para qué? (ayuda a los oficiales a decidir)" },
    }, function(v)
        local item = v.item or itemId
        if not item and (v.text or "") == "" then ER:Alert("Pon un objeto o una descripción.") return true end
        ER:Append("bk.req", { id = U.Me() .. "-" .. time(), item = item, text = v.text ~= "" and v.text or nil, qty = v.qty or 1,
            note = v.note ~= "" and v.note or nil })
    end, "Pedir")
end

function BK:Donate()
    ER:Form("He donado al banco", {
        { key = "gold", label = "Oro donado (si fue oro)", type = "number" },
        { key = "item", label = "u objeto (mayúsculas + clic)", type = "item" },
        { key = "qty", label = "Cantidad", type = "number", default = 1 },
        { key = "note", label = "Nota (opcional)" },
    }, function(v)
        if not v.gold and not v.item then ER:Alert("Indica el oro o el objeto.") return true end
        ER:Append("bk.donate", { id = U.Me() .. "-" .. time(), gold = v.gold, item = v.item, qty = v.qty or 1, note = v.note ~= "" and v.note or nil })
    end, "Avisar", "Avisa a los oficiales de lo que has donado; lo confirmarán (y quizá te den EC de agradecimiento).")
end

function page:refresh()
    self.seg:Refresh()
    K.Show(self.items, self.mode == "items")
    K.Show(self.reqs, self.mode == "reqs")
    K.Show(self.don, self.mode == "don")
    local v = ER:View("bk") or { reqs = {}, donations = {} }
    if self.mode == "items" then
        local d, t = BK:Snapshot()
        local rows = {}
        for _, it in pairs(d and d.items or {}) do
            if self.query == "" or U.Match(U.Item(it.id).name, self.query) then rows[#rows + 1] = it end
        end
        self.items:SetRows(rows)
        self.info:SetText(d and (U.Money(d.money or 0) .. " · foto de " .. U.Colored(d.by) .. " " .. U.Ago(t)) or "")
    elseif self.mode == "reqs" then
        local rows = {}
        for _, r in pairs(v.reqs) do rows[#rows + 1] = r end
        self.reqs:SetRows(rows)
        self.info:SetText("")
    else
        local rows = {}
        for _, r in pairs(v.donations) do rows[#rows + 1] = r end
        self.don:SetRows(rows)
        self.info:SetText("")
    end
end
