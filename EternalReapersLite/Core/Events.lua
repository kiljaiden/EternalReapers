if EternalReapersLite.reposo then return end --[[
    Core/Events.lua - eventos del juego y propios (ER_*), temporizadores y comandos /er.
      ER:On(evento, fn, dueño?)    fn(...) recibe los argumentos del evento (sin el nombre)
      ER:Off(evento, dueñoOfn)
      ER:Fire(evento, ...)         eventos propios "ER_*"
      ER:After(seg, fn, ...) -> h  h:Cancel()
      ER:Every(seg, fn) -> h       fn(h) cada seg
      ER:Debounce(clave, seg, fn)  agrupa llamadas seguidas en una sola
      ER:Slash(palabra, fn(resto), ayuda)
]]
local ER = EternalReapers

local frame = CreateFrame("Frame")
ER.eventFrame = frame
local listeners = {}

local function dispatch(event, ...)
    local list = listeners[event]
    if not list then return end
    -- copia: un oyente puede quitarse a sí mismo
    local copy = {}
    for i = 1, #list do copy[i] = list[i] end
    for i = 1, #copy do
        local l = copy[i]
        if not l.dead then ER:Safe(l.fn, ...) end
    end
end

frame:SetScript("OnEvent", function(_, event, ...) dispatch(event, ...) end)

function ER:On(event, fn, owner)
    local list = listeners[event]
    if not list then
        list = {}
        listeners[event] = list
        if not event:match("^ER_") then frame:RegisterEvent(event) end
    end
    list[#list + 1] = { fn = fn, owner = owner }
end

function ER:Off(event, key)
    local list = listeners[event]
    if not list then return end
    for i = #list, 1, -1 do
        if list[i].owner == key or list[i].fn == key then
            list[i].dead = true
            table.remove(list, i)
        end
    end
end

function ER:Fire(event, ...) dispatch(event, ...) end

-------------------------------------------------------------------------------
-- Temporizadores: un solo OnUpdate que solo corre si hay algo pendiente.
-------------------------------------------------------------------------------
local timers = {}
local clock = CreateFrame("Frame")
clock:Hide()

local Handle = {}
Handle.__index = Handle
function Handle:Cancel() self.dead = true end

clock:SetScript("OnUpdate", function()
    local now = GetTime()
    local i = 1
    while i <= #timers do
        local t = timers[i]
        if t.dead then
            table.remove(timers, i)
        elseif now >= t.at then
            if t.every then
                t.at = now + t.every
                ER:Safe(t.fn, t)
                i = i + 1
            else
                table.remove(timers, i)
                t.dead = true
                ER:Safe(t.fn, unpack(t.args, 1, t.n))
            end
        else
            i = i + 1
        end
    end
    if #timers == 0 then clock:Hide() end
end)

function ER:After(sec, fn, ...)
    local h = setmetatable({ at = GetTime() + (sec or 0), fn = fn, args = { ... }, n = select("#", ...) }, Handle)
    timers[#timers + 1] = h
    clock:Show()
    return h
end

function ER:Every(sec, fn)
    local h = setmetatable({ at = GetTime() + sec, every = sec, fn = fn }, Handle)
    timers[#timers + 1] = h
    clock:Show()
    return h
end

local debounced = {}
function ER:Debounce(key, sec, fn)
    if debounced[key] then debounced[key]:Cancel() end
    debounced[key] = ER:After(sec, function()
        debounced[key] = nil
        fn()
    end)
end

-------------------------------------------------------------------------------
-- Comandos: /er y /reapers
-------------------------------------------------------------------------------
local commands, order = {}, {}
function ER:Slash(word, fn, help)
    if not commands[word] then order[#order + 1] = word end
    commands[word] = { fn = fn, help = help }
end

local function slash(msg)
    msg = msg or ""
    local word, rest = msg:match("^%s*(%S*)%s*(.-)%s*$")
    word = (word or ""):lower()
    if word == "" then
        ER:Toggle()
        return
    end
    local c = commands[word]
    if c then
        ER:Safe(c.fn, rest or "")
        return
    end
    if ER.Open and ER:Open(word) then return end
    ER:Print("comandos:")
    for _, w in ipairs(order) do
        local h = commands[w].help
        if h then DEFAULT_CHAT_FRAME:AddMessage("  /er " .. w .. " - " .. h) end
    end
end

SLASH_ETERNALREAPERS1 = "/er"
SLASH_ETERNALREAPERS2 = "/reapers"
SLASH_ETERNALREAPERS3 = "/erlite"
SlashCmdList["ETERNALREAPERS"] = slash
