--[[
    Modules/Players/Story.lua - «Mi historia»: la crónica que escribe cada uno (con formato) y su línea del tiempo en
    la hermandad, que el addon saca sola del registro (bandas, botín, misiones, títulos, legendarios, logros).
    Se puede ver la de cualquiera desde Jugadores (menú «Ver su historia»).
]]
local ER = EternalReapers
local U = ER.U
local K = ER.Kit
local COL = ER.COLORS
local Bio = ER.ChronicleMarkup

local S = {}
ER.Story = S

-- Colores del formato
local HEXES = { oro = "f2d16b", rojo = "eb544d", verde = "5cd673", celeste = "5ec8d8", azul = "4f9de8", morado = "a335ee",
    naranja = "fab340", gris = "94a0a8" }
function S.Hex(name)
    local key = Bio.COLORS[name]
    if not key then return nil end
    if HEXES[name] then return HEXES[name] end
    local c = RAID_CLASS_COLORS and RAID_CLASS_COLORS[key]
    if c then return string.format("%02x%02x%02x", c.r * 255, c.g * 255, c.b * 255) end
end
local CTX = { hex = S.Hex, iconSize = 0 }

-------------------------------------------------------------------------------
-- Dibujar una crónica en un marco (bloques apilados)
-------------------------------------------------------------------------------
local STYLE = {
    h1 = { size = 22, color = COL.goldL, gapTop = 4, gapBottom = 8 },
    h2 = { size = 16, color = COL.cyan, gapTop = 10, gapBottom = 8, line = true },
    p = { size = 13, color = COL.text, gapTop = 2, gapBottom = 4 },
    quote = { size = 13, color = COL.muted, gapTop = 4, gapBottom = 6, indent = 16 },
}

function S.Render(holder, text, width)
    holder.pool = holder.pool or {}
    holder.lines = holder.lines or {}
    for _, fs in ipairs(holder.pool) do fs:Hide() end
    for _, l in ipairs(holder.lines) do l:Hide() end
    local y, nf, nl = 0, 0, 0
    local function fs(st)
        nf = nf + 1
        local f = holder.pool[nf]
        if not f then
            f = holder:CreateFontString(nil, "OVERLAY")
            f:SetShadowColor(0, 0, 0, 0.9)
            f:SetShadowOffset(1, -1)
            f:SetJustifyV("TOP")
            holder.pool[nf] = f
        end
        f:SetFont(K.FONT, math.floor(st.size * (K.FONT_SCALE or 1) + 0.5), "")
        f:SetTextColor(st.color[1], st.color[2], st.color[3])
        f:SetSpacing(3)
        f:Show()
        return f
    end
    local function line(alpha)
        nl = nl + 1
        local l = holder.lines[nl]
        if not l then
            l = holder:CreateTexture(nil, "ARTWORK")
            l:SetTexture(ER.WHITE)
            l:SetHeight(1)
            holder.lines[nl] = l
        end
        l:ClearAllPoints()
        l:SetPoint("TOPLEFT", 0, -y)
        l:SetWidth(width)
        l:SetVertexColor(COL.gold[1], COL.gold[2], COL.gold[3], alpha or 0.5)
        l:Show()
    end
    for _, b in ipairs(Bio.Parse(text or "", CTX)) do
        if b.kind == "space" then
            y = y + 8
        elseif b.kind == "sep" then
            y = y + 6
            line(0.35)
            y = y + 8
        else
            local st = STYLE[b.kind] or STYLE.p
            y = y + st.gapTop
            local f = fs(st)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", st.indent or 0, -y)
            f:SetWidth(width - (st.indent or 0))
            f:SetJustifyH(b.center and "CENTER" or "LEFT")
            f:SetText(b.text)
            y = y + f:GetStringHeight() + st.gapBottom
            if st.line then line(0.6) y = y + 4 end
        end
    end
    return y
end

-------------------------------------------------------------------------------
-- Línea del tiempo
-------------------------------------------------------------------------------
local function involves(e, name, alts)
    local p = e.p or {}
    if p.name and (p.name == name or alts[p.name]) then return true end
    if type(p.names) == "table" then for _, n in ipairs(p.names) do if n == name or alts[n] then return true end end end
    return e.a == name and (e.k == "pl.altok" or e.k == "lg.done")
end

function S:Timeline(name)
    local out = {}
    if not ER.ledger then return out, {} end
    local alts = {}
    for _, a in ipairs(ER.Players:Alts(name)) do alts[a] = true end
    local stats = { loot = 0, missions = 0, titles = 0, feats = 0 }
    local first
    local entries = ER.ledger:Recent(100000)
    for i = #entries, 1, -1 do
        local e = entries[i]
        if not ER.ledger:IsReverted(e.id) then
            local p, k = e.p or {}, e.k
            if (e.a == name or alts[e.a]) and (not first or e.t < first) then first = e.t end
            if involves(e, name, alts) then
                local txt, icon
                if k == "lt.award" then
                    stats.loot = stats.loot + 1
                    txt, icon = "Ganó " .. U.ItemText(p.item) .. (p.ec and (" por " .. p.ec .. " EC") or ""), U.Item(p.item).icon
                elseif k == "ms.paid" then
                    stats.missions = stats.missions + 1
                    local m = ER.Missions:Get(p.id)
                    if m and (m.rarity == "epic" or m.rarity == "legendary" or m.custom) then
                        local r = ER.MissionCatalog.RARITY[m.rarity]
                        txt, icon = "Completó la misión |cff" .. r.hex .. m.title .. "|r", "Interface\\Icons\\Achievement_Quests_Completed_08"
                    end
                elseif k == "pl.titlegive" and not p.take then
                    stats.titles = stats.titles + 1
                    local t = ER:View("pl").titles[p.id or ""]
                    txt, icon = "Recibió el título " .. ER.HEX.goldL .. (t and t.name or "?") .. "|r", "Interface\\Icons\\INV_Scroll_11"
                elseif k == "lg.done" then
                    local lg = ER.Legends.LIST[p.legend or ""]
                    txt, icon = "¡Consiguió " .. (lg and lg.name or "un legendario") .. "!", lg and lg.icon
                elseif k == "lf.feat" then
                    stats.feats = stats.feats + 1
                    txt, icon = p.text, p.icon or "Interface\\Icons\\Achievement_Boss_LichKing"
                elseif k == "pl.altok" and p.ok then
                    txt, icon = "Enlazó a su alter " .. U.Colored(p.alt), "Interface\\Icons\\INV_Misc_GroupNeedMore"
                end
                if txt then out[#out + 1] = { t = e.t, text = txt, icon = icon } end
            end
        end
    end
    -- bandas de la hermandad
    local ec = ER:View("ec")
    local raids, firstRaid = 0, nil
    for _, r in pairs(ec and ec.raids or {}) do
        if r.attendees and (r.attendees[name] or r.attendees[ER.Players:Main(name)]) then
            raids = raids + 1
            if not firstRaid or (r.start or 0) < firstRaid.start then firstRaid = r end
        end
    end
    stats.raids = raids
    if firstRaid then
        out[#out + 1] = { t = firstRaid.start, text = "Su primera banda con la hermandad: " .. (ER.Events.RaidName(firstRaid.zone) or firstRaid.zone or ""),
            icon = "Interface\\Icons\\Ability_Warrior_BattleShout" }
    end
    if first then out[#out + 1] = { t = first, text = "Empieza su historia en el addon de la hermandad", icon = ER.LOGO_ICON } end
    table.sort(out, function(a, b) return a.t > b.t end)
    local bal = ER.EC:Balance(name)
    stats.ec, stats.net = bal.tot or 0, bal.net or 0
    return out, stats
end

-------------------------------------------------------------------------------
-- Editor de la crónica
-------------------------------------------------------------------------------
local TEMPLATE = "# :lichking: Mi historia\n^ {gris}Segador de Eternal Reapers{/}\n\n## Quién soy\nEscribe aquí quién es tu personaje, de dónde viene y por qué está en la hermandad.\n\n## Mis hazañas\n> «Una frase que te represente.»\n\n---\n^ **Eternal Reapers** :calavera:"

local editor
function S:Edit()
    if not editor then
        local w = K:Window("EternalReapersCronica", 900, 560, "Escribir mi crónica", "Interface\\Icons\\INV_Misc_Book_09")
        editor = w
        local bar = CreateFrame("Frame", nil, w.content)
        bar:SetPoint("TOPLEFT")
        bar:SetPoint("RIGHT")
        bar:SetHeight(26)
        w.box = K:TextArea(w.content, 420, 400)
        w.box:SetPoint("TOPLEFT", 0, -34)
        w.box:SetPoint("BOTTOMLEFT", 0, 40)
        w.box:SetWidth(420)
        w.box.edit:SetMaxLetters(Bio.MAX_BYTES)
        local prev = K:Panel(w.content, COL.bg, COL.border)
        prev:SetPoint("TOPLEFT", w.box, "TOPRIGHT", 10, 0)
        prev:SetPoint("BOTTOMRIGHT", 0, 40)
        w.scroll = K:Scroll(prev)
        w.scroll:SetPoint("TOPLEFT", 10, -10)
        w.scroll:SetPoint("BOTTOMRIGHT", -10, 10)
        local function redraw()
            local h = S.Render(w.scroll.child, w.box:GetText(), 400)
            w.scroll:SetChildHeight(h + 10)
            w.count:SetText(Bio.Length(w.box:GetText()) .. " letras")
        end
        w.box.onChange = function() ER:Debounce("bioprev", 0.3, redraw) end
        local x = 0
        local function tool(text, tip, fn)
            local b = K:Button(bar, text, nil, 24, "ghost")
            b:FitText(18)
            b:SetPoint("LEFT", x, 0)
            x = x + b:GetWidth() + 4
            K:Tooltip(b, tip)
            b:OnClick(fn)
            return b
        end
        local function line(prefix) w.box.edit:Insert("\n" .. prefix) w.box.edit:SetFocus() redraw() end
        local function wrap(a, b) w.box.edit:Insert(a .. "texto" .. b) w.box.edit:SetFocus() redraw() end
        tool("Título", "Línea que empieza por «# »", function() line("# ") end)
        tool("Subtítulo", "Línea que empieza por «## »", function() line("## ") end)
        tool("Cita", "Línea que empieza por «> »", function() line("> ") end)
        tool("Centrar", "Línea que empieza por «^ »", function() line("^ ") end)
        tool("Separador", "Una línea con «---»", function() line("---\n") end)
        tool("Dorado", "**texto**", function() wrap("**", "**") end)
        tool("Color", "{color}texto{/}", function(b)
            local items = { { text = "Color", title = true } }
            for _, c in ipairs(Bio.COLOR_ORDER) do
                local h = S.Hex(c)
                items[#items + 1] = { text = (h and ("|cff" .. h) or "") .. c .. "|r", fn = function() wrap("{" .. c .. "}", "{/}") end }
            end
            K:Menu(b, items)
        end)
        tool("Icono", ":nombre:", function(b)
            local items = { { text = "Icono", title = true } }
            for _, ic in ipairs(Bio.ICON_ORDER) do
                items[#items + 1] = { text = "|T" .. Bio.ICONS[ic] .. ":14|t " .. ic, fn = function() w.box.edit:Insert(":" .. ic .. ":") redraw() end }
            end
            K:Menu(b, items)
        end)
        tool("Plantilla", "Empieza con un ejemplo", function()
            ER:Confirm("¿Cambiar lo escrito por la plantilla de ejemplo?", function() w.box:SetText(TEMPLATE) redraw() end, "Usar plantilla")
        end)
        w.count = K:Text(w.content, 11, COL.muted)
        w.count:SetPoint("BOTTOMLEFT", 0, 10)
        local help = K:Text(w.content, 11, COL.muted)
        help:SetPoint("LEFT", w.count, "RIGHT", 16, 0)
        help:SetText("Mayúsculas + clic en un objeto lo enlaza aquí.")
        local save = K:Button(w.content, "Guardar", 140, 28, "primary")
        save:SetPoint("BOTTOMRIGHT")
        save:OnClick(function()
            local text = U.Trim(w.box:GetText())
            if #text > Bio.MAX_BYTES then ER:Alert("La crónica es demasiado larga.") return end
            if text == "" then
                ER:Append("pl.profile", { clear = { bio = true } })
            else
                local ok, err = ER:Append("pl.profile", { bio = text })
                if not ok then ER:Alert("No se pudo guardar: " .. tostring(err)) return end
            end
            w:Hide()
            ER:Show("story")
        end)
        local cancel = K:Button(w.content, "Cancelar", 110, 28, "ghost")
        cancel:SetPoint("RIGHT", save, "LEFT", -8, 0)
        cancel:OnClick(function() w:Hide() end)
        -- enlaces con mayúsculas + clic
        hooksecurefunc("ChatEdit_InsertLink", function(link)
            if editor and editor:IsShown() and editor.box.edit:HasFocus() and link then editor.box.edit:Insert(link) end
        end)
        w.redraw = redraw
    end
    local bio = ER.Players:Profile(U.Me()).bio
    editor.box:SetText(bio and bio ~= "" and bio or TEMPLATE)
    editor:Show()
    editor.redraw()
end

-------------------------------------------------------------------------------
-- Página
-------------------------------------------------------------------------------
local page = ER:Page({
    key = "story", section = "guild", order = 3, title = "Mi historia", icon = "Interface\\Icons\\INV_Misc_Book_09",
    subtitle = "Tu crónica y todo lo que has vivido en la hermandad.",
    slash = { "historia", "cronica" },
})

function page:open(name) if type(name) == "string" then self.who = U.Name(name) end end
function page:onHide() self.who = nil end

function page:build(f)
    local left = K:Card(f, "Crónica", "Interface\\Icons\\INV_Misc_Book_09")
    left:SetPoint("TOPLEFT")
    left:SetPoint("BOTTOMRIGHT", f, "BOTTOM", 60, 0)
    self.left = left
    self.scroll = K:Scroll(left.body)
    self.scroll:SetAllPoints()
    self.empty = K:Text(left.body, 13, COL.muted, nil, "CENTER")
    self.empty:SetPoint("TOP", 0, -60)
    self.empty:SetWidth(360)

    local stats = K:Card(f, "En números", "Interface\\Icons\\INV_Misc_Coin_17")
    stats:SetPoint("TOPLEFT", left, "TOPRIGHT", 10, 0)
    stats:SetPoint("RIGHT")
    stats:SetHeight(150)
    self.stats = K:Text(stats.body, 13)
    self.stats:SetPoint("TOPLEFT")
    self.stats:SetPoint("RIGHT")
    self.stats:SetJustifyV("TOP")
    self.stats:SetSpacing(4)

    local tl = K:Card(f, "Línea del tiempo", "Interface\\Icons\\INV_Misc_PocketWatch_01")
    tl:SetPoint("TOPLEFT", stats, "BOTTOMLEFT", 0, -10)
    tl:SetPoint("BOTTOMRIGHT")
    self.tlScroll = K:Scroll(tl.body)
    self.tlScroll:SetAllPoints()
    self.tl = K:Text(self.tlScroll.child, 12)
    self.tl:SetPoint("TOPLEFT", 2, -2)
    self.tl:SetWidth(280)
    self.tl:SetJustifyV("TOP")
    self.tl:SetSpacing(5)

    self:Action("Ver la de...", "ghost", function()
        ER:Prompt("Historia de...", "Nombre del jugador", "", function(t) if U.Name(t) then self.who = U.Name(t) ER:RefreshPage() end end)
    end)
    self.editBtn = self:Action("Escribir mi crónica", "primary", function() S:Edit() end)
end

function page:refresh()
    local name = self.who or U.Me()
    local mine = name == U.Me()
    self.editBtn:SetText(mine and "Escribir mi crónica" or "Volver a la mía")
    self.editBtn:OnClick(function() if mine then S:Edit() else self.who = nil ER:RefreshPage() end end)
    self.left.title:SetText(mine and "Mi crónica" or ("Crónica de " .. ER.Players:Display(name, true)))
    local bio = ER.Players:Profile(name).bio
    local w = self.scroll:GetWidth() - 16
    if w < 200 then w = 420 end
    if bio and bio ~= "" then
        self.empty:SetText("")
        self.scroll:SetChildHeight(S.Render(self.scroll.child, bio, w) + 10)
    else
        S.Render(self.scroll.child, "", w)
        self.empty:SetText(mine and "Todavía no has escrito tu crónica.\n\nCuenta quién es tu personaje, tu historia en la hermandad o lo que quieras. Pulsa «Escribir mi crónica»." or
            (name .. " todavía no ha escrito su crónica."))
    end
    local list, st = S:Timeline(name)
    local g = ER.HEX.goldL
    self.stats:SetText(("Bandas con la hermandad: %s%d|r\nObjetos ganados: %s%d|r\nMisiones completadas: %s%d|r\nTítulos: %s%d|r\nEC ganados: %s%s|r  (saldo %s)"):format(
        g, st.raids or 0, g, st.loot or 0, g, st.missions or 0, g, st.titles or 0, g, U.Num(st.ec or 0), U.Num(st.net or 0)))
    local lines = {}
    for i, it in ipairs(list) do
        if i > 120 then break end
        lines[#lines + 1] = "|cff94a0a8" .. U.Date(it.t) .. "|r\n" .. (it.icon and ("|T" .. it.icon .. ":16|t ") or "") .. it.text
    end
    self.tl:SetWidth(math.max(200, self.tlScroll:GetWidth() - 16))
    self.tl:SetText(#lines > 0 and table.concat(lines, "\n\n") or "|cff94a0a8Aún no hay nada. Ve a bandas, completa misiones... ¡y aquí quedará!|r")
    self.tlScroll:SetChildHeight(self.tl:GetStringHeight() + 10)
end
