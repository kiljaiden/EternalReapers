if EternalReapersLite.reposo then return end --[[
    Modules/Loot/Trade.lua - Ayuda al comerciar el botín: si abres comercio con alguien que ganó un objeto que
    tienes en las bolsas, sale el botón «Poner botín» encima de la ventana de comercio. Al pulsarlo se colocan los
    objetos; aceptar el comercio lo pulsáis los dos (el addon nunca acepta solo).
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit

local T = {}
ER.Trade = T

local function partner() return U.Name(UnitName("NPC")) end

-- Objetos que le debo: los repartidos en las últimas 2 h a esa persona que yo tengo en las bolsas
local function owed(name)
    local out = {}
    for _, r in ipairs(ER.History:Pending()) do
        if r.name == name then out[#out + 1] = r end
    end
    return out
end

local function findInBags(itemId)
    for bag = 0, 4 do
        for slot = 1, GetContainerNumSlots(bag) do
            local link = GetContainerItemLink(bag, slot)
            if link and U.ItemId(link) == itemId then
                local _, _, locked = GetContainerItemInfo(bag, slot)
                if not locked then return bag, slot end
            end
        end
    end
end

local button
local function getButton()
    if button then return button end
    button = K:Button(TradeFrame, "Poner botín", 140, 26, "gold")
    button:SetPoint("BOTTOM", TradeFrame, "TOP", 0, -12)
    button:SetFrameStrata("DIALOG")
    button:OnClick(function()
        local name = partner()
        local list = owed(name)
        local placed = 0
        for _, r in ipairs(list) do
            local bag, slot = findInBags(r.item)
            if bag then
                local free
                for i = 1, 6 do if not GetTradePlayerItemLink(i) then free = i break end end
                if not free then break end
                ClearCursor()
                PickupContainerItem(bag, slot)
                ClickTradeButton(free)
                placed = placed + 1
                T.placed = T.placed or {}
                T.placed[#T.placed + 1] = r
            end
        end
        if placed == 0 then ER:Print("no encuentro en tus bolsas lo que le debes a " .. tostring(name) .. ".") end
    end)
    return button
end

ER:On("TRADE_SHOW", function()
    T.placed = nil
    if not ER.settings.tradeHelper or not ER.ledger then return end
    local name = partner()
    local list = name and owed(name) or {}
    local have = 0
    for _, r in ipairs(list) do if findInBags(r.item) then have = have + 1 end end
    if have > 0 then
        local b = getButton()
        b:SetText("Poner botín (" .. have .. ")")
        b:Show()
    elseif button then
        button:Hide()
    end
end)
ER:On("TRADE_CLOSED", function() if button then button:Hide() end end)

-- Cuando el comercio se completa, se marcan como entregados
ER:On("UI_INFO_MESSAGE", function(msg)
    if msg == ERR_TRADE_COMPLETE and T.placed then
        for _, r in ipairs(T.placed) do ER:Append("lt.delivered", { id = r.id }) end
        T.placed = nil
    end
end)
