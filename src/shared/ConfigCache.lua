--[[
    CONFIG CACHE
    Place in ReplicatedStorage/Modules/ConfigCache

    Client-side cache untuk config data yang dikirim dari server.
    Saat pertama kali di-require, module ini invoke RemoteFunction "GetGameConfigs"
    untuk mendapatkan semua config data dari server.

    Digunakan oleh semua proxy config modules di shared/.
]]

local RunService = game:GetService("RunService")

-- Server tidak perlu cache - langsung require dari ServerScriptService
if RunService:IsServer() then
    return {
        Get = function(configName)
            -- Server should never use ConfigCache, use direct require instead
            warn("[CONFIG CACHE] Server should not use ConfigCache! Use direct require for: " .. tostring(configName))
            return nil
        end,
        _isServer = true,
    }
end

-- CLIENT PATH
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigCache = {}
local _allConfigs = nil
local _loaded = false

-- Fetch all configs from server (one-time call)
local function ensureLoaded()
    if _loaded then return end

    local rf = ReplicatedStorage:WaitForChild("GetGameConfigs", 60)
    if not rf then
        warn("[CONFIG CACHE] GetGameConfigs RemoteFunction not found after 60 seconds!")
        _allConfigs = {}
        _loaded = true
        return
    end

    local ok, result = pcall(function()
        return rf:InvokeServer()
    end)

    if ok and type(result) == "table" then
        _allConfigs = result
    else
        warn("[CONFIG CACHE] Failed to fetch configs from server: " .. tostring(result))
        _allConfigs = {}
    end

    _loaded = true
end

-- Get config data by name
-- Returns the raw data table (no functions, just data)
function ConfigCache.Get(configName)
    ensureLoaded()
    local data = _allConfigs[configName]
    if not data then
        warn("[CONFIG CACHE] Config not found: " .. tostring(configName))
        return {}
    end
    return data
end

-- Check if configs are loaded
function ConfigCache.IsLoaded()
    return _loaded
end

-- Get all config names
function ConfigCache.GetConfigNames()
    ensureLoaded()
    local names = {}
    for name, _ in pairs(_allConfigs) do
        table.insert(names, name)
    end
    return names
end

return ConfigCache
