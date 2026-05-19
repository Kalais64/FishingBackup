--[[
    CONFIG REPLICATOR SERVICE
    Knit Service yang membaca semua config dari ServerScriptService/Configs
    dan menyediakannya ke client via RemoteFunction.

    Client proxy modules di ReplicatedStorage/Modules memanggil RemoteFunction ini
    untuk mendapatkan data config saat player join game.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))

local ConfigReplicatorService = Knit.CreateService({
    Name = "ConfigReplicatorService",
    Client = {},
})

local configCache = {} -- Serialized config data (no functions)

-- List of all config modules to replicate
local CONFIG_NAMES = {
    "FishConfig",
    "FishWeightConfig",
    "FishAreaConfig",
    "AfkFishingConfig",
    "FishingRod.config",
    "RodShopConfig",
    "BoatConfig",
    "ShopConfig",
    "BossFishConfig",
    "FishAreaSystem",
    "AquariumConfig",
    "RewardConfig",
    "TitleConfig",
    "TradeConfig",
    "DonateConfig",
    "RedeemConfig",
}

-- Deep clone a table, stripping functions and preserving Roblox types (Color3, Vector3, etc.)
local function deepSerialize(value)
    local t = typeof(value)

    -- Roblox types passthrough (serializable via RemoteFunction)
    if t == "Color3" or t == "Vector3" or t == "CFrame" or t == "UDim" or t == "UDim2"
        or t == "BrickColor" or t == "EnumItem" or t == "NumberRange" then
        return value
    end

    if t == "table" then
        local clone = {}
        for k, v in pairs(value) do
            if typeof(v) ~= "function" then
                clone[k] = deepSerialize(v)
            end
        end
        return clone
    end

    -- Primitives (number, string, boolean, nil)
    if t == "number" or t == "string" or t == "boolean" or t == "nil" then
        return value
    end

    -- Skip unsupported types (Instance, function, thread, etc.)
    return nil
end

function ConfigReplicatorService:KnitInit()
    -- Load and serialize all configs
    local configsFolder = ServerScriptService:WaitForChild("Configs", 30)
    if not configsFolder then
        warn("[CONFIG REPLICATOR] ServerScriptService.Configs folder not found!")
        return
    end

    for _, configName in ipairs(CONFIG_NAMES) do
        local moduleInstance = configsFolder:FindFirstChild(configName)
        if moduleInstance and moduleInstance:IsA("ModuleScript") then
            local ok, configModule = pcall(require, moduleInstance)
            if ok and type(configModule) == "table" then
                configCache[configName] = deepSerialize(configModule)
            else
                warn("[CONFIG REPLICATOR] Failed to load config: " .. configName .. " - " .. tostring(configModule))
            end
        else
            warn("[CONFIG REPLICATOR] Config module not found: " .. configName)
        end
    end

    -- Create a raw RemoteFunction (available immediately, no Knit dependency on client)
    local rf = Instance.new("RemoteFunction")
    rf.Name = "GetGameConfigs"
    rf.OnServerInvoke = function(_player)
        return configCache
    end
    rf.Parent = ReplicatedStorage
end

function ConfigReplicatorService:KnitStart()
    -- Nothing needed on start
end

-- Server-side helper: get a specific config's serialized data
function ConfigReplicatorService:GetConfigData(configName)
    return configCache[configName]
end

return ConfigReplicatorService
