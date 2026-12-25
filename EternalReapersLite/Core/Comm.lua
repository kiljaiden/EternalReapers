if EternalReapersLite.reposo then return end --[[
    Core/Comm.lua - mensajes entre addons con prefijo EDR4 (AceComm + AceSerializer + LibDeflate).
      ER:Send(tipo, datos, canal, destino?, prioridad?)   canal: GUILD / RAID / PARTY / WHISPER / "GROUP"
      ER:OnMessage(tipo, fn(datos, remitente, canal))
    Cada mensaje lleva la versión del protocolo; si alguien tiene una más nueva se avisa una vez.
]]
local ER = EternalReapers
local U = ER.U

local AceComm = LibStub("AceComm-3.0")
local AS = LibStub("AceSerializer-3.0")
local LD = LibStub("LibDeflate")

local Comm = {}
AceComm:Embed(Comm)
ER.Comm = Comm

local handlers = {}
ER.oyentes = handlers
ER.peers = {}       -- [nombre] = { v = versión, t = visto }

function ER:OnMessage(kind, fn) handlers[kind] = fn end
local LOOPBACK = { LS = true, LU = true, LR = true, LV = true }

local function encode(tbl)
    local s = AS:Serialize(tbl)
    return LD:EncodeForWoWAddonChannel(LD:CompressDeflate(s))
end

local function decode(msg)
    local raw = LD:DecodeForWoWAddonChannel(msg)
    if not raw then return nil end
    local s = LD:DecompressDeflate(raw)
    if not s then return nil end
    local ok, tbl = AS:Deserialize(s)
    if ok and type(tbl) == "table" then return tbl end
end

function ER:Send(kind, payload, channel, target, prio)
    if channel == "GROUP" then
        if U.InRaid() then channel = "RAID" elseif U.InGroup() then channel = "PARTY" else return end
    end
    if channel == "GUILD" and not IsInGuild() then return end
    if channel == "WHISPER" and not target then return end
    -- La mesa de botín también se entrega a uno mismo (quien reparte puede pujar y votar)
    if LOOPBACK[kind] and (channel ~= "WHISPER" or U.Name(target) == U.Me()) and handlers[kind] then
        local fn = handlers[kind]
        ER:After(0, function() fn(payload, U.Me(), "LOCAL") end)
        if channel == "WHISPER" then return end
    end
    local ok, msg = pcall(encode, { k = kind, v = ER.PROTOCOL, ver = ER.VERSION, p = payload })
    if not ok then return end
    Comm:SendCommMessage(ER.PREFIX, msg, channel, target, prio or "NORMAL")
end

local warned
Comm:RegisterComm(ER.PREFIX, function(_, msg, channel, sender)
    sender = U.Name(sender)
    if not sender then return end
    local t = decode(msg)
    if not t or type(t.k) ~= "string" then return end
    ER.peers[sender] = { v = t.ver, t = time() }
    if (t.v or 0) > ER.PROTOCOL and not warned then
        warned = true
        ER:Print("hay una versión más nueva del addon (" .. tostring(t.ver) .. "). Actualízalo cuando puedas.")
    end
    if sender == U.Me() then return end
    local fn = handlers[t.k]
    if fn then ER:Safe(fn, t.p, sender, channel) end
end)
