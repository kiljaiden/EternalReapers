--[[
    Modules/Raids/Locks.lua - Bloqueos: quién está bloqueado en cada banda esta semana (cada uno publica los suyos).
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS

local page = ER:Page({
    key = "locks", section = "raids", order = 3, title = "Bloqueos", icon = "Interface\\Icons\\INV_Misc_Key_14",
    subtitle = "Quién tiene ya el ID de cada banda esta semana. Útil para montar grupos de alters.",
    slash = { "bloqueos", "ids" },
})

-- Nombre local de la banda -> clave de los datos
local function raidKey(name)
    return ER.LootData.ZONES[name] or name
end

function page:build(f)
    self.raid = self.raid or "ICC"
    local opts = {}
    for _, r in ipairs(ER.LootData:Raids()) do opts[#opts + 1] = { value = r.key, text = r.nameES or r.name } end
    self.dd = K:Dropdown(f, 260, opts, function() return self.raid end, function(v) self.raid = v ER:RefreshPage() end)
    self.dd:SetPoint("TOPLEFT")
    self.onlyFree = self.onlyFree or false
    local chk = K:Check(f, "Solo quien está libre", function() return self.onlyFree end, function(v) self.onlyFree = v ER:RefreshPage() end)
    chk:SetPoint("LEFT", self.dd, "RIGHT", 14, 0)
    self.info = K:Text(f, 11, COL.muted)
    self.info:SetPoint("LEFT", chk, "RIGHT", 14, 0)
    local function cell(size, diff)
        return function(r)
            local l = r.locks[size .. diff]
            if l then return "|cffeb544dBloqueado|r" end
            return r.known and "|cff5cd673Libre|r" or "|cff94a0a8?|r"
        end
    end
    self.list = K:Table(f, {
        { key = "name", title = "Jugador", weight = 1, icon = function() return U.CLASS_ICON end,
          coords = function(r) return U.ClassCoords(r.m and r.m.classFile) end, text = function(r) return U.Colored(r.name) end },
        { key = "main", title = "Principal", width = 110, text = function(r) return r.main ~= r.name and U.Colored(r.main) or "" end },
        { key = "10N", title = "10", width = 84, text = cell(10, "N") },
        { key = "25N", title = "25", width = 84, text = cell(25, "N") },
        { key = "10H", title = "10 heroico", width = 84, text = cell(10, "H") },
        { key = "25H", title = "25 heroico", width = 84, text = cell(25, "H") },
    }, { empty = "Nadie ha publicado sus bloqueos todavía (se publican solos al entrar al juego con el addon)." })
    self.list:SetPoint("TOPLEFT", 0, -32)
    self.list:SetPoint("BOTTOMRIGHT")
end

function page:refresh()
    local rows, now, known = {}, time(), 0
    for name, r in pairs(ER:CachedAll("locks")) do
        local m = ER.Roster:Get(name)
        if m and m.level == 80 then
            local locks = {}
            for _, l in ipairs(r.d and r.d.list or {}) do
                if (l.until_ or 0) > now and raidKey(l.name) == self.raid then
                    -- 3.3.5: dificultad 1/2 = normal 10/25; 3/4 = heroico 10/25
                    local diff = (l.diff == 3 or l.diff == 4) and "H" or "N"
                    locks[(l.size or 10) .. diff] = l
                end
            end
            known = known + 1
            local any = next(locks) ~= nil
            if not (self.onlyFree and any) then
                rows[#rows + 1] = { id = name, name = name, m = m, main = ER.Players:Main(name), locks = locks, known = true }
            end
        end
    end
    self.list:SetRows(rows)
    self.info:SetText(known .. " jugadores con datos")
end
