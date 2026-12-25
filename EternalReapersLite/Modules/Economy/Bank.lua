if EternalReapersLite.reposo then return end --[[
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
