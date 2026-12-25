if EternalReapersLite.reposo then return end --[[
    Core/Store.lua - variables guardadas y registro de la hermandad.

    EternalReapersLiteData = {
      settings = { ... }                      -- ajustes de la cuenta (interfaz)
      chars    = { ["Nombre-Reino"] = {...} } -- datos de cada personaje
      guilds   = { ["Hermandad-Reino"] = { store = <ledger>, cache = {} } }
    }
      ER.settings, ER.char, ER.guild (al tener hermandad), ER.ledger
      ER:Reducer(prefijo, { reset, apply })   (se puede llamar al cargar el archivo)
      ER:View(prefijo) ; ER:Append(tipo, datos, revierteId?) -> entrada | nil, motivo
      ER:Undo(id)
    Eventos: ER_LOADED, ER_GUILD_READY, ER_ENTRY(e), ER_DATA(prefijos{}) (agrupado), ER_REBUILT
]]
local ADDON, ns = ...
local ER = EternalReapers
local U = ER.U
local LV = ER.Perm.LEVEL

ER.Data = ns.Data

local SETTINGS = {
    view = "simple",            -- simple / compact / advanced
    scale = 1,
    minimap = { show = true, angle = 200 },
    window = {},
    toasts = true,
    sounds = true,
    popupLoot = true,           -- ventana de respuesta de botín
    tradeHelper = true,         -- botón «Poner botín» al comerciar
    welcomed = false,
}
local CHAR = {
    sheetSent = 0,
    seen = {},                  -- novedades vistas
}

local pending = {}              -- reductores registrados antes de tener registro

function ER:Reducer(prefix, reducer)
    pending[prefix] = reducer
    if ER.ledger then ER.ledger:Reducer(prefix, reducer) end
end

function ER:View(prefix)
    return ER.ledger and ER.ledger:View(prefix) or nil
end

-------------------------------------------------------------------------------
-- Vista "gd" del núcleo: ajustes de la hermandad, certificados y temporada.
-------------------------------------------------------------------------------
ER.GUILD_DEFAULTS = {
    officerRank = 1, councilRank = 1, council = {},
    ec = {
        boss = 20, hour = 10, onTime = 5, bench = 50, weeklyCap = 0, decay = 0, minBid = 10, bidStep = 5,
        announce = true, maxAward = 500,
    },
    sr = { perPlayer = 2, rollBonus = 0 },
    loot = { method = "sr", councilMin = 3 },
}

ER:Reducer("gd", {
    reset = function(v)
        v.config = U.Copy(ER.GUILD_DEFAULTS)
        v.trust = {}
        v.season = { n = 1 }
    end,
    apply = function(v, e)
        local p = e.p
        if e.k == "gd.config" then
            -- cambios parciales: { ruta = valor } con ruta "ec.boss"
            for path, value in pairs(p.set or {}) do
                local t, last = v.config, nil
                for part in path:gmatch("[^%.]+") do
                    if last then
                        if type(t[last]) ~= "table" then t[last] = {} end
                        t = t[last]
                    end
                    last = part
                end
                if last then t[last] = value end
            end
        elseif e.k == "gd.trust" then
            for name, lvl in pairs(p.list or {}) do v.trust[name] = { lvl = lvl, t = e.t } end
        elseif e.k == "gd.season" then
            v.season = { n = p.n or 1, name = p.name, start = e.t }
        end
    end,
})
ER:Rule("gd.config", LV.LEADER)
ER:Rule("gd.trust", LV.LEADER)
ER:Rule("gd.season", LV.LEADER)

function ER:Config()
    local gd = ER:View("gd")
    return gd and gd.config or ER.GUILD_DEFAULTS
end

-------------------------------------------------------------------------------
-- Crear y usar el registro
-------------------------------------------------------------------------------
local changed = {}
local function onApplied(e)
    changed[ER.Ledger.PrefixOf(e.k) or "?"] = true
    ER:Fire("ER_ENTRY", e)
    ER:Debounce("data", 0.25, function()
        local c = changed
        changed = {}
        ER:Fire("ER_DATA", c)
    end)
end

local function openGuild(key)
    local sv = EternalReapersLiteData
    sv.guilds[key] = sv.guilds[key] or {}
    local g = sv.guilds[key]
    g.store = g.store or {}
    g.cache = g.cache or {}
    ER.guild, ER.guildKey = g, key
    ER.ledger = ER.Ledger.New(g.store, {
        validator = ER.Perm.Validate,
        first = function(e) return e.k == "gd.trust" or e.k == "gd.config" or e.k == "gd.season" end,
        onApplied = onApplied,
        onRebuilt = function()
            changed["*"] = true
            ER:Fire("ER_REBUILT")
        end,
    })
    -- todos los reductores a la vez y una sola reproducción: así se aplican en el orden del registro
    for prefix, r in pairs(pending) do ER.ledger:Reducer(prefix, r, true) end
    ER.ledger:Rebuild()
    ER:Fire("ER_GUILD_READY")
    ER:Fire("ER_DATA", { ["*"] = true })
end

function ER:Append(kind, payload, revertId)
    if not ER.ledger then return nil, "sin hermandad" end
    local e, err = ER.ledger:Append(U.Me(), kind, payload, revertId)
    if not e then
        ER:Debug("rechazada", kind, err)
        return nil, err
    end
    if ER.Sync then ER.Sync:Broadcast(e) end
    return e
end

function ER:Undo(id, reason)
    local e = ER.ledger and ER.ledger:Get(id)
    if not e then return nil, "no existe" end
    local prefix = ER.Ledger.PrefixOf(e.k)
    return ER:Append(prefix .. ".undo", { reason = reason }, id)
end

-------------------------------------------------------------------------------
-- Arranque
-------------------------------------------------------------------------------
ER:On("ADDON_LOADED", function(name)
    if name ~= ADDON then return end
    EternalReapersLiteData = EternalReapersLiteData or {}
    local sv = EternalReapersLiteData
    sv.settings = U.Defaults(sv.settings or {}, SETTINGS)
    sv.chars = sv.chars or {}
    sv.guilds = sv.guilds or {}
    ER.sv = sv
    ER.settings = sv.settings
    -- (4.3.0) fuente y tamaño de letra antes de construir ninguna ventana
    if ER.Kit then
        ER.Kit.FONT_SCALE = sv.settings.fontScale or 1.08
        if sv.settings.font and sv.settings.font ~= "" then ER.Kit.FONT = sv.settings.font end
        if (sv.settings.bar or "") ~= "" then ER.Kit.BAR = sv.settings.bar end
    end
    ER:Fire("ER_LOADED")
end)

local function tryGuild()
    if ER.guild then return end
    if not IsInGuild() then return end
    local gname = GetGuildInfo("player")
    if not gname or gname == "" then return end
    openGuild(gname .. "-" .. (GetRealmName() or "?"))
end

ER:On("PLAYER_LOGIN", function()
    local key = (UnitName("player") or "?") .. "-" .. (GetRealmName() or "?")
    ER.sv.chars[key] = U.Defaults(ER.sv.chars[key] or {}, CHAR)
    ER.char = ER.sv.chars[key]
    ER.charKey = key
    ER:Fire("ER_LOGIN")
    tryGuild()
    if not ER.guild and IsInGuild() then GuildRoster() end
end)

ER:On("GUILD_ROSTER_UPDATE", tryGuild)
ER:On("PLAYER_GUILD_UPDATE", tryGuild)

-- Al llegar el listado se vuelven a validar las entradas que entraron antes (no debería haber, pero por si acaso).
ER:On("ER_ROSTER_READY", function()
    if ER.ledger then ER.ledger:Rebuild() end
end)

-- Vista elegida: simple / compact / advanced
-- Una sola vista (4.0.1): las funciones se mantienen para no romper llamadas. Lo «avanzado» lo ven los oficiales.
function ER:ViewMode() return "simple" end
function ER:IsSimple() return true end
function ER:IsCompact() return false end
function ER:IsAdvanced() return ER.Perm and ER.Perm:IsOfficer() or false end
