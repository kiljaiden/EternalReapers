if EternalReapersLite.reposo then return end -- Novedades de la hermandad en frases (sacado de Modules/Home.lua del completo)
local ER = EternalReapers
local U = ER.U
local page = {}
ER.Novedades = page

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

