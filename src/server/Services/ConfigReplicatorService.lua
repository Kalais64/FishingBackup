--[[
    CONFIG REPLICATOR SERVICE (ANTI-CHEAT)
    Knit Service yang mengelola distribusi data config secara aman.
    
    Fitur Utama:
    1. On-Demand Fetching: Client hanya mengunduh data saat dibutuhkan.
    2. Dynamic Redaction: Menghapus data ikan secret/monster yang belum tertangkap.
    3. Formula Stripping: Membuang multiplier & weight matematika agar aman dari cheat.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))

local ConfigReplicatorService = Knit.CreateService({
    Name = "ConfigReplicatorService",
    Client = {},
})

-- List of allowed configs to replicate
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

    -- Skip unsupported types
    return nil
end

function ConfigReplicatorService:KnitInit()
    local configsFolder = ServerScriptService:WaitForChild("Configs", 30)
    if not configsFolder then
        warn("[CONFIG REPLICATOR] ServerScriptService.Configs folder not found!")
        return
    end

    -- Create a secure On-Demand RemoteFunction
    local rf = Instance.new("RemoteFunction")
    rf.Name = "GetConfigOnDemand"
    rf.OnServerInvoke = function(player, configName)
        if not player then return nil end
        if type(configName) ~= "string" then return nil end

        -- 1. Security Check: Validate configName is allowed
        local isAllowed = false
        for _, name in ipairs(CONFIG_NAMES) do
            if name == configName then
                isAllowed = true
                break
            end
        end

        if not isAllowed then
            warn(string.format("[CONFIG REPLICATOR] Unauthorized request: Player %s tried to fetch '%s'", player.Name, tostring(configName)))
            return nil
        end

        -- 2. Retrieve config module from ServerScriptService
        local moduleInstance = configsFolder:FindFirstChild(configName)
        if not (moduleInstance and moduleInstance:IsA("ModuleScript")) then
            warn("[CONFIG REPLICATOR] Config module instance not found: " .. configName)
            return nil
        end

        local ok, configModule = pcall(require, moduleInstance)
        if not (ok and type(configModule) == "table") then
            warn("[CONFIG REPLICATOR] Failed to load/require config: " .. configName)
            return nil
        end

        -- 3. Serialize data (stripping functions)
        local serialized = deepSerialize(configModule)

        -- 4. Dynamic Redaction & Obfuscation
        if configName == "FishConfig" then
            local DataHandler = require(ServerScriptService:WaitForChild("DataHandler"))
            
            -- Wait up to 5 seconds for the player's data to finish loading from ProfileStore
            local attempts = 0
            while not DataHandler:GetData(player) and attempts < 50 do
                task.wait(0.1)
                attempts = attempts + 1
            end
            
            local playerData = DataHandler:GetData(player)
            local discovered = playerData and playerData.DiscoveredFish or {}
            local inventory = playerData and playerData.FishInventory or {}
            local aqInventory = playerData and playerData.AquariumInventory or {}
            local monsterAq = playerData and playerData.MonsterAquariumInventory or {}

            if serialized.Fish then
                for fishId, fishData in pairs(serialized.Fish) do
                    local isDiscovered = discovered[fishId] == true
                        or (inventory[fishId] and inventory[fishId] > 0)
                        or (aqInventory[fishId] and aqInventory[fishId] > 0)
                        or (monsterAq[fishId] and monsterAq[fishId] > 0)

                    if not isDiscovered then
                        -- REDACTION: Hide all stats and replace with mystery placeholders
                        fishData.Name = "???"
                        fishData.Price = 0
                        fishData.FishPower = 0
                        fishData.ImageID = serialized.DefaultImageID or "rbxassetid://14978880647"
                        fishData.Location = "???"
                    end
                end
            end
            
        elseif configName == "FishAreaConfig" then
            -- STRIPPING: Remove secret chances and weights so cheat calculators cannot scrape them
            if serialized.Areas then
                for _, areaData in pairs(serialized.Areas) do
                    areaData.RarityMultipliers = nil
                    areaData.FishChanceBonus = nil
                end
            end
        end

        return serialized
    end
    
    rf.Parent = ReplicatedStorage
    print("[CONFIG REPLICATOR] Secure On-Demand Service initialized.")
end

function ConfigReplicatorService:KnitStart()
    -- Nothing needed on start
end

return ConfigReplicatorService
