--[[
    CONFIG CACHE (ANTI-CHEAT & LAZY-LOAD)
    Place in ReplicatedStorage/Modules/ConfigCache
    
    Client-side lazy cache untuk config data.
    Hanya mengambil config individu ketika pertama kali di-require/dibutuhkan.
]]

local RunService = game:GetService("RunService")

-- Server tidak memerlukan cache ini - selalu langsung require dari ServerScriptService
if RunService:IsServer() then
    return {
        Get = function(configName)
            warn("[CONFIG CACHE] Server should not use ConfigCache! Use direct require for: " .. tostring(configName))
            return nil
        end,
        _isServer = true,
    }
end

-- CLIENT PATH
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ConfigCache = {}
local _caches = {}

-- Get config data by name (On-Demand lazy loading)
-- Returns the raw data table (no functions, just data)
function ConfigCache.Get(configName)
    if type(configName) ~= "string" then
        return {}
    end

    -- Return cached version if already fetched
    if _caches[configName] then
        return _caches[configName]
    end

    -- Find the RemoteFunction
    local rf = ReplicatedStorage:WaitForChild("GetConfigOnDemand", 30)
    if not rf then
        warn("[CONFIG CACHE] GetConfigOnDemand RemoteFunction not found after 30 seconds!")
        _caches[configName] = {}
        return {}
    end

    -- Fetch granular data from server
    local ok, result = pcall(function()
        return rf:InvokeServer(configName)
    end)

    if ok and type(result) == "table" then
        _caches[configName] = result
    else
        warn(string.format("[CONFIG CACHE] Failed to fetch on-demand config '%s' from server: %s", configName, tostring(result)))
        _caches[configName] = {}
    end

    return _caches[configName]
end

-- Compatibility wrapper: returns true if at least one config has been loaded
function ConfigCache.IsLoaded()
    return next(_caches) ~= nil
end

return ConfigCache
