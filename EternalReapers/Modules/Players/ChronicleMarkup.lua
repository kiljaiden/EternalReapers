--[[
    Modules/Players/ChronicleMarkup.lua - formato de la «Crónica del Segador» (lógica pura, de la 3.x).
      Bloques (al principio de la línea): "# " título · "## " subtítulo · "> " cita · "^ " centrado · "---" separador
      En línea: **texto** dorado · {color}texto{/} · :icono: · enlaces de objetos/hechizos/logros tal cual.
      Cualquier otro "|" se neutraliza para que una crónica no pueda romper la ventana.
]]
local Bio = {}


Bio.MAX_LEN = 2000

local RAID = "Interface\\TargetingFrame\\UI-RaidTargetingIcon_"
local ICON = "Interface\\Icons\\"

--- Icons available as :name:. order = display order in the editor menu.
Bio.ICONS = {
  estrella = RAID .. "1", circulo = RAID .. "2", diamante = RAID .. "3", triangulo = RAID .. "4",
  luna = RAID .. "5", cuadrado = RAID .. "6", cruz = RAID .. "7", calavera = RAID .. "8",
  guerrero = ICON .. "INV_Sword_27", paladin = ICON .. "INV_Hammer_01", cazador = ICON .. "INV_Weapon_Bow_07",
  picaro = ICON .. "INV_ThrowingKnife_04", sacerdote = ICON .. "INV_Staff_30", dk = ICON .. "Spell_Deathknight_ClassIcon",
  chaman = ICON .. "Spell_Nature_BloodLust", mago = ICON .. "INV_Staff_13", brujo = ICON .. "Spell_Nature_FaerieFire",
  druida = ICON .. "Ability_Druid_Maul",
  espada = ICON .. "INV_Sword_04", escudo = ICON .. "INV_Shield_06", cura = ICON .. "Spell_Holy_FlashHeal",
  craneo = ICON .. "INV_Misc_Bone_HumanSkull_01", corona = ICON .. "INV_Crown_01", oro = ICON .. "INV_Misc_Coin_01",
  trofeo = ICON .. "Achievement_Dungeon_Icecrown_Frostmourne", fuego = ICON .. "Spell_Fire_Fire",
  hielo = ICON .. "Spell_Frost_FrostBolt02", sombra = ICON .. "Spell_Shadow_ShadowBolt", lichking = ICON .. "Achievement_Boss_LichKing",
}
Bio.ICON_ORDER = { "estrella", "circulo", "diamante", "triangulo", "luna", "cuadrado", "cruz", "calavera",
  "guerrero", "paladin", "cazador", "picaro", "sacerdote", "dk", "chaman", "mago", "brujo", "druida",
  "espada", "escudo", "cura", "craneo", "corona", "oro", "trofeo", "fuego", "hielo", "sombra", "lichking" }

--- Color names usable as {name}. Values are theme keys or class files; the caller resolves them to hex.
Bio.COLORS = {
  oro = "gold", rojo = "blood", verde = "harvest", celeste = "soul", azul = "sky", morado = "violet", naranja = "warn",
  gris = "textDim",
  guerrero = "WARRIOR", paladin = "PALADIN", cazador = "HUNTER", picaro = "ROGUE", sacerdote = "PRIEST",
  dk = "DEATHKNIGHT", chaman = "SHAMAN", mago = "MAGE", brujo = "WARLOCK", druida = "DRUID",
}
Bio.COLOR_ORDER = { "oro", "rojo", "verde", "celeste", "azul", "morado", "naranja", "gris",
  "guerrero", "paladin", "cazador", "picaro", "sacerdote", "dk", "chaman", "mago", "brujo", "druida" }

--- Neutralizes every "|" escape except colors, links and their resets.
function Bio.Sanitize(s)
  s = tostring(s or "")
  local out, i, n = {}, 1, #s
  while i <= n do
    local c = s:sub(i, i)
    if c ~= "|" then
      out[#out + 1] = c; i = i + 1
    else
      local nx = s:sub(i + 1, i + 1)
      if nx == "|" then out[#out + 1] = "||"; i = i + 2
      elseif nx == "c" and s:sub(i + 2, i + 9):match("^%x%x%x%x%x%x%x%x$") then out[#out + 1] = s:sub(i, i + 9); i = i + 10
      elseif nx == "r" or nx == "h" then out[#out + 1] = "|" .. nx; i = i + 2
      elseif nx == "H" then
        local stop = s:find("|h", i + 2, true)
        local link = stop and s:sub(i + 2, stop - 1)
        if link and link:match("^%a+:[%w:%-]*$") then out[#out + 1] = "|H" .. link .. "|h"; i = stop + 2
        else out[#out + 1] = "||"; i = i + 1 end
      else
        out[#out + 1] = "||"; i = i + 1
      end
    end
  end
  return table.concat(out)
end

--- Inline markup -> WoW escapes. ctx.hex(colorName) returns "rrggbb" or nil; ctx.iconSize (default 0 = line height).
function Bio.Inline(s, ctx)
  ctx = ctx or {}
  s = Bio.Sanitize(s)
  local gold = (ctx.hex and ctx.hex("oro")) or "e3b341"
  s = s:gsub("%*%*(.-)%*%*", function(t) return "|cff" .. gold .. t .. "|r" end)
  s = s:gsub("{/}", "|r")
  s = s:gsub("{(%a+)}", function(name)
    local h = ctx.hex and ctx.hex(name:lower())
    if h then return "|cff" .. h end
  end)
  local size = ctx.iconSize or 0
  s = s:gsub(":(%a+):", function(name)
    local tex = Bio.ICONS[name:lower()]
    if tex then return "|T" .. tex .. ":" .. size .. "|t" end
  end)
  return s
end

--- Splits a bio into blocks: { kind = "h1"|"h2"|"p"|"quote"|"sep"|"space", text = escaped string, center = bool }.
function Bio.Parse(text, ctx)
  text = tostring(text or ""):gsub("\r\n?", "\n")
  if #text > Bio.MAX_BYTES then text = text:sub(1, Bio.MAX_BYTES) end
  local blocks = {}
  local para
  local function flush() para = nil end
  for line in (text .. "\n"):gmatch("(.-)\n") do
    local trimmed = line:match("^%s*(.-)%s*$")
    if trimmed == "" then
      flush()
      if #blocks > 0 and blocks[#blocks].kind ~= "space" then blocks[#blocks + 1] = { kind = "space" } end
    elseif trimmed:match("^%-%-%-+$") then
      flush(); blocks[#blocks + 1] = { kind = "sep" }
    elseif trimmed:match("^##%s") then
      flush(); blocks[#blocks + 1] = { kind = "h2", text = Bio.Inline(trimmed:sub(4), ctx) }
    elseif trimmed:match("^#%s") then
      flush(); blocks[#blocks + 1] = { kind = "h1", text = Bio.Inline(trimmed:sub(3), ctx), center = true }
    elseif trimmed:match("^>%s?") then
      local body = Bio.Inline(trimmed:gsub("^>%s?", ""), ctx)
      local last = blocks[#blocks]
      if last and last.kind == "quote" then last.text = last.text .. "\n" .. body
      else flush(); blocks[#blocks + 1] = { kind = "quote", text = body } end
    elseif trimmed:match("^%^%s?") then
      flush(); blocks[#blocks + 1] = { kind = "p", text = Bio.Inline(trimmed:gsub("^%^%s?", ""), ctx), center = true }
    else
      local body = Bio.Inline(trimmed, ctx)
      if para then para.text = para.text .. "\n" .. body
      else para = { kind = "p", text = body }; blocks[#blocks + 1] = para end
    end
  end
  while #blocks > 0 and blocks[#blocks].kind == "space" do blocks[#blocks] = nil end
  for _, b in ipairs(blocks) do if b.text then b.text = b.text .. "|r" end end
  return blocks
end

--- Plain one-line excerpt (markup and escapes removed) for cards and tooltips.
function Bio.Excerpt(text, maxLen)
  maxLen = maxLen or 120
  local first
  for line in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
    local t = line:match("^%s*(.-)%s*$")
    if t ~= "" and not t:match("^%-%-%-+$") then first = t; break end
  end
  if not first then return "" end
  first = first:gsub("^#+%s", ""):gsub("^>%s?", ""):gsub("^%^%s?", "")
  first = first:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
  first = first:gsub("%*%*", ""):gsub("{/?%a*}", ""):gsub(":(%a+):", function(n) if Bio.ICONS[n:lower()] then return "" end end)
  first = first:gsub("|", "||"):match("^%s*(.-)%s*$")
  if #first > maxLen then first = first:sub(1, maxLen - 3):gsub("[\128-\191]*$", ""):gsub("[\192-\255]$", "") .. "..." end
  return first
end

--- Visible length (what the counter shows): links count as their [name], icons as 1.
function Bio.Length(text)
  local s = tostring(text or "")
  s = s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|H.-|h(.-)|h", "%1")
  local _, cont = s:gsub("[\128-\191]", "")
  return #s - cont
end

--- Raw size cap (links are long): what travels through the guild channel.
Bio.MAX_BYTES = 5000

if EternalReapers then EternalReapers.ChronicleMarkup = Bio end
return Bio
