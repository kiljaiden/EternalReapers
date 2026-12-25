if EternalReapersLite.reposo then return end --[[
    Core/Util.lua - utilidades sin estado (nombres, fechas, colores, objetos, tablas).
    La parte que no toca la API del juego se puede probar con lua tests/run.lua.
]]
local ER = EternalReapers or {}
local U = {}
ER.U = U

-- Nombre normalizado: primera letra en mayúscula, sin reino. Soporta letras con tilde (UTF-8).
function U.Name(name)
    if type(name) ~= "string" or name == "" then return nil end
    name = name:match("^([^%-]+)") or name
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    local first = name:sub(1, 1)
    if first:byte() and first:byte() < 128 then
        return first:upper() .. name:sub(2):lower()
    end
    return name
end

function U.Copy(t, seen)
    if type(t) ~= "table" then return t end
    seen = seen or {}
    if seen[t] then return seen[t] end
    local o = {}
    seen[t] = o
    for k, v in pairs(t) do o[U.Copy(k, seen)] = U.Copy(v, seen) end
    return o
end

-- Rellena lo que falta en t con lo de defaults (recursivo).
function U.Defaults(t, defaults)
    for k, v in pairs(defaults) do
        if type(v) == "table" then
            if type(t[k]) ~= "table" then t[k] = {} end
            U.Defaults(t[k], v)
        elseif t[k] == nil then
            t[k] = v
        end
    end
    return t
end

function U.Keys(t)
    local o = {}
    for k in pairs(t or {}) do o[#o + 1] = k end
    table.sort(o, function(a, b) return tostring(a) < tostring(b) end)
    return o
end

function U.Count(t)
    local n = 0
    for _ in pairs(t or {}) do n = n + 1 end
    return n
end

function U.Find(list, fn)
    for i, v in ipairs(list or {}) do if fn(v, i) then return v, i end end
end

function U.Filter(list, fn)
    local o = {}
    for _, v in ipairs(list or {}) do if fn(v) then o[#o + 1] = v end end
    return o
end

function U.Round(x, step)
    step = step or 1
    return math.floor(x / step + 0.5) * step
end

function U.Clamp(x, a, b)
    if x < a then return a elseif x > b then return b end
    return x
end

-- Semana (lunes 00:00 como inicio, hora local del cliente).
function U.Week(t)
    t = t or time()
    -- 1970-01-01 fue jueves: desplazar 3 días para que la semana empiece en lunes
    return math.floor((t + 3 * 86400) / 604800)
end

function U.WeekStart(w)
    return w * 604800 - 3 * 86400
end

local DAYS = { "domingo", "lunes", "martes", "miércoles", "jueves", "viernes", "sábado" }
local MONTHS = { "ene", "feb", "mar", "abr", "may", "jun", "jul", "ago", "sep", "oct", "nov", "dic" }
U.DAYS, U.MONTHS = DAYS, MONTHS

function U.Date(t, withTime)
    if not t then return "-" end
    local d = date("*t", t)
    local s = d.day .. " " .. MONTHS[d.month]
    if withTime then s = s .. string.format(" %02d:%02d", d.hour, d.min) end
    return s
end

function U.DayName(t) return DAYS[date("*t", t).wday] end

function U.Time(t) return date("%H:%M", t) end

-- «hace 5 min», «hace 3 h», «ayer», «hace 4 días»
function U.Ago(t, now)
    if not t then return "nunca" end
    now = now or time()
    local d = now - t
    if d < 0 then d = 0 end
    if d < 60 then return "ahora mismo" end
    if d < 3600 then return "hace " .. math.floor(d / 60) .. " min" end
    if d < 86400 then return "hace " .. math.floor(d / 3600) .. " h" end
    local days = math.floor(d / 86400)
    if days == 1 then return "ayer" end
    if days < 30 then return "hace " .. days .. " días" end
    return U.Date(t)
end

-- «en 2 h», «mañana 21:00», «el viernes 21:00»
function U.Until(t, now)
    now = now or time()
    local d = t - now
    if d < 0 then return U.Ago(t, now) end
    if d < 3600 then return "en " .. math.max(1, math.floor(d / 60)) .. " min" end
    local today = date("*t", now)
    local then_ = date("*t", t)
    if today.yday == then_.yday and today.year == then_.year then return "hoy " .. U.Time(t) end
    if d < 2 * 86400 and (then_.yday - today.yday == 1 or (then_.yday == 1 and today.month == 12)) then
        return "mañana " .. U.Time(t)
    end
    if d < 7 * 86400 then return "el " .. U.DayName(t) .. " " .. U.Time(t) end
    return U.Date(t, true)
end

function U.Plural(n, one, many) return n .. " " .. (n == 1 and one or (many or one .. "s")) end

function U.Num(n)
    n = math.floor((n or 0) + 0.5)
    local s = tostring(math.abs(n))
    local out = s:reverse():gsub("(%d%d%d)", "%1."):reverse()
    out = out:gsub("^%.", "")
    if n < 0 then out = "-" .. out end
    return out
end

function U.Signed(n)
    if (n or 0) > 0 then return "+" .. U.Num(n) end
    return U.Num(n)
end

function U.Money(copper)
    copper = math.floor(copper or 0)
    local g = math.floor(copper / 10000)
    local s = math.floor((copper % 10000) / 100)
    if g > 0 then return U.Num(g) .. "|cffffd700o|r" .. (s > 0 and (" " .. s .. "|cffc7c7cfp|r") or "") end
    if s > 0 then return s .. "|cffc7c7cfp|r" end
    return (copper % 100) .. "|cffeda55fc|r"
end

function U.Trim(s) return (s or ""):gsub("^%s+", ""):gsub("%s+$", "") end

function U.Split(s, sep)
    local o = {}
    for part in (s or ""):gmatch("[^" .. (sep or ",") .. "]+") do
        part = U.Trim(part)
        if part ~= "" then o[#o + 1] = part end
    end
    return o
end

-- Busca sin distinguir mayúsculas ni tildes simples.
local ACC = { ["á"] = "a", ["é"] = "e", ["í"] = "i", ["ó"] = "o", ["ú"] = "u", ["ñ"] = "n", ["ü"] = "u",
    ["Á"] = "a", ["É"] = "e", ["Í"] = "i", ["Ó"] = "o", ["Ú"] = "u", ["Ñ"] = "n" }
function U.Fold(s)
    s = (s or ""):lower()
    for k, v in pairs(ACC) do s = s:gsub(k, v) end
    return s
end

function U.Match(text, query)
    if not query or query == "" then return true end
    return U.Fold(text):find(U.Fold(query), 1, true) ~= nil
end

-------------------------------------------------------------------------------
-- Partes que usan la API del juego
-------------------------------------------------------------------------------
function U.Me() return U.Name(UnitName and UnitName("player")) end

function U.ClassColor(classFile)
    local c = classFile and RAID_CLASS_COLORS and RAID_CLASS_COLORS[classFile]
    if c then return c.r, c.g, c.b end
    return 0.8, 0.8, 0.8
end

function U.ClassHex(classFile)
    local r, g, b = U.ClassColor(classFile)
    return string.format("|cff%02x%02x%02x", r * 255, g * 255, b * 255)
end

-- Nombre con el color de su clase (busca la clase en el roster si no se da).
function U.Colored(name, classFile)
    if not name then return "?" end
    if not classFile and ER.Roster then
        local m = ER.Roster:Get(name)
        classFile = m and m.classFile
    end
    if not classFile then return name end
    return U.ClassHex(classFile) .. name .. "|r"
end

U.CLASS_ICON = "Interface\\Glues\\CharacterCreate\\UI-CharacterCreate-Classes"
function U.ClassCoords(classFile)
    local c = CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[classFile or ""]
    if c then return c[1], c[2], c[3], c[4] end
    return 0, 1, 0, 1
end

function U.ItemId(link)
    if type(link) == "number" then return link end
    if type(link) ~= "string" then return nil end
    return tonumber(link:match("item:(%d+)")) or tonumber(link)
end

-- Info de un objeto aunque el cliente aún no lo tenga en caché (se pide al servidor y se vuelve a pintar).
-- Consultas al servidor de objetos que el cliente aún no conoce: en cola, de 8 en 8 cada medio segundo.
local queue, queued = {}, {}
local function pump()
    ER.scanTip = ER.scanTip or CreateFrame("GameTooltip", "EternalReapersScanTip", nil, "GameTooltipTemplate")
    for _ = 1, 8 do
        local id = table.remove(queue, 1)
        if not id then break end
        ER.scanTip:SetOwner(UIParent, "ANCHOR_NONE")
        pcall(ER.scanTip.SetHyperlink, ER.scanTip, "item:" .. id)
    end
    if #queue > 0 then ER:After(0.5, pump) else ER:After(1, function() ER:Fire("ER_ITEMS_CACHED") end) end
end

-- Info de un objeto aunque el cliente aún no lo tenga (se pide al servidor y se vuelve a pintar).
function U.Item(idOrLink, noQuery)
    local id = U.ItemId(idOrLink)
    if not id then return nil end
    local name, link, quality, ilvl, _, _, _, _, equipLoc, icon = GetItemInfo(id)
    if not name then
        if ER.Data and ER.Data.ItemNames then name = ER.Data.ItemNames[id] end
        if not noQuery and not queued[id] then
            queued[id] = true
            queue[#queue + 1] = id
            if #queue == 1 then ER:After(0.1, pump) end
        end
    end
    return {
        id = id, name = name or ("Objeto " .. id), link = link, quality = quality or 4, ilvl = ilvl,
        equipLoc = equipLoc, icon = icon or (GetItemIcon and GetItemIcon(id)) or "Interface\\Icons\\INV_Misc_QuestionMark",
    }
end

function U.ItemText(idOrLink)
    local it = U.Item(idOrLink)
    if not it then return "?" end
    if it.link then return it.link end
    local r, g, b = GetItemQualityColor(it.quality or 1)
    return string.format("|cff%02x%02x%02x[%s]|r", r * 255, g * 255, b * 255, it.name)
end

function U.InGroup() return GetNumRaidMembers() > 0 or GetNumPartyMembers() > 0 end
function U.InRaid() return GetNumRaidMembers() > 0 end

-- Lista de nombres del grupo o banda actual (incluido yo).
function U.GroupNames()
    local out = {}
    local n = GetNumRaidMembers()
    if n > 0 then
        for i = 1, n do
            local name = GetRaidRosterInfo(i)
            if name then out[#out + 1] = U.Name(name) end
        end
    else
        out[1] = U.Me()
        for i = 1, GetNumPartyMembers() do
            local name = UnitName("party" .. i)
            if name then out[#out + 1] = U.Name(name) end
        end
    end
    return out
end

function U.Chat(msg, channel)
    if not channel then
        if U.InRaid() then channel = "RAID" elseif U.InGroup() then channel = "PARTY" else return end
    end
    SendChatMessage(msg, channel)
end

return U
