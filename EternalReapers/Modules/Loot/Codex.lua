--[[
    Modules/Loot/Codex.lua - Códice: banda > jefe > objetos, con quién lo reservó y quién lo tiene ya.
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local LD = ER.LootData

local page = ER:Page({
    key = "codex", section = "loot", order = 4, title = "Códice", icon = "Interface\\Icons\\INV_Misc_Book_11",
    subtitle = "El botín de cada jefe de las bandas de WotLK, con quién lo quiere y quién lo tiene ya.",
    slash = { "codice", "codex" },
})

local function owners(itemId)
    local out = {}
    for _, r in ipairs(ER.History:All()) do if r.item == itemId then out[#out + 1] = r.name end end
    return out
end

function page:build(f)
    self.raid = self.raid or "ICC"
    self.mode = self.mode or "25N"
    local raids = {}
    for _, r in ipairs(LD:Raids()) do raids[#raids + 1] = { value = r.key, text = r.nameES or r.name } end
    self.raidDD = K:Dropdown(f, 260, raids, function() return self.raid end, function(v)
        self.raid, self.boss = v, nil
        local modes = LD:Modes(v)
        if not U.Find(modes, function(m) return m == self.mode end) then self.mode = modes[#modes] end
        ER:RefreshPage()
    end)
    self.raidDD:SetPoint("TOPLEFT", 0, 0)
    self.modeDD = K:Dropdown(f, 140, function()
        local out = {}
        for _, m in ipairs(LD:Modes(self.raid)) do out[#out + 1] = { value = m, text = LD.ModeText(m) } end
        return out
    end, function() return self.mode end, function(v) self.mode = v ER:RefreshPage() end)
    self.modeDD:SetPoint("LEFT", self.raidDD, "RIGHT", 8, 0)

    self.bosses = K:Table(f, {
        { key = "name", title = "Jefe", weight = 1, text = function(b) return b.nameES or b.name end },
    }, { header = false, rowH = 26, onClick = function(b) self.boss = b.key ER:RefreshPage() end })
    self.bosses:SetPoint("TOPLEFT", 0, -34)
    self.bosses:SetPoint("BOTTOMLEFT")
    self.bosses:SetWidth(200)

    self.items = K:Table(f, {
        { key = "name", title = "Objeto", weight = 1.4, icon = function(r) return r.id end, text = function(r) return U.ItemText(r.id) end,
          sort = function(r) return r.item.name end },
        { key = "ilvl", title = "Nivel", width = 46, align = "RIGHT", text = function(r) return r.item.ilvl or "" end, sort = function(r) return r.item.ilvl or 0 end },
        { key = "sr", title = "Reservado por", weight = 1, text = function(r) return table.concat(r.sr, ", ") end, sort = function(r) return #r.sr end },
        { key = "has", title = "Ya lo tienen", weight = 0.8, advanced = true, text = function(r) return table.concat(r.has, ", ") end },
        { key = "n", title = "Veces", width = 50, align = "RIGHT", text = function(r) return #r.has > 0 and #r.has or "" end, sort = function(r) return #r.has end },
    }, { rowH = 26, empty = "Elige un jefe." })
    self.items:SetPoint("TOPLEFT", self.bosses, "TOPRIGHT", 10, 0)
    self.items:SetPoint("BOTTOMRIGHT")
end

function page:refresh()
    self.raidDD:Refresh()
    self.modeDD:Refresh()
    local r = LD:Raid(self.raid)
    local list = {}
    for _, b in ipairs(r and r.bosses or {}) do
        if #LD:Items(self.raid, b.key, self.mode) > 0 then list[#list + 1] = b end
    end
    if not self.boss and list[1] then self.boss = list[1].key end
    self.bosses:SetRows(list)
    for _, b in ipairs(list) do if b.key == self.boss then self.bosses.selected = b end end
    self.bosses:Draw()
    local sr = ER.SR:Active()
    local rows = {}
    for _, id in ipairs(self.boss and LD:Items(self.raid, self.boss, self.mode) or {}) do
        rows[#rows + 1] = { id = id, item = U.Item(id), sr = ER.SR:Holders(sr, id), has = owners(id) }
    end
    self.items:SetRows(rows)
end

function page:search(q)
    local out = {}
    for _, r in ipairs(LD:Raids()) do
        for _, id in ipairs(LD:Items(r.key)) do
            local it = U.Item(id, true)
            if U.Match(it.name, q) then
                out[#out + 1] = { text = U.ItemText(id) .. " |cff94a0a8" .. (r.nameES or r.name) .. "|r", icon = it.icon, fn = function()
                    local raid, boss, mode = LD:Where(id)
                    self.raid, self.boss, self.mode = raid, boss, mode
                    ER:Show("codex")
                end }
                if #out >= 4 then return out end
            end
        end
    end
    return out
end
