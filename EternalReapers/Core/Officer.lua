--[[
    Core/Officer.lua - carga el complemento «Eternal Reapers Oficial» (LoadOnDemand) si eres oficial o del consejo.
    ER.Officer lo rellena el complemento (PlayerMenu, HistoryMenu, BankReqMenu, DonationMenu...).
]]
local ER = EternalReapers

local function tryLoad()
    if ER.Officer or not ER.Perm:IsCouncil() then return end
    local name, _, _, enabled, loadable = GetAddOnInfo("EternalReapers_Oficial")
    if not name or not loadable and not enabled then return end
    local ok = LoadAddOn("EternalReapers_Oficial")
    if ok then
        ER:BuildNav()
        if ER.main and ER.main:IsShown() then ER:RefreshPage() end
    end
end

ER:On("ER_ROSTER_READY", function() ER:After(1, tryLoad) end)
ER:On("ER_DATA", function(c) if c.gd or c["*"] then ER:After(1, tryLoad) end end)
