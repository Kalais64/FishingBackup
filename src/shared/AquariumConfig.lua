--[[ PROXY: AquariumConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("AquariumConfig"))
end

-- CLIENT PATH
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("AquariumConfig")

local AquariumConfig = {}
for k, v in pairs(data) do AquariumConfig[k] = v end

-- Rebuild utility functions
function AquariumConfig.GetUpgradeTier(level)
    for _, tier in ipairs(AquariumConfig.UpgradeTiers) do
        if tier.Level == level then return tier end
    end
    return AquariumConfig.UpgradeTiers[1]
end

function AquariumConfig.GetNextUpgradeTier(currentLevel)
    for _, tier in ipairs(AquariumConfig.UpgradeTiers) do
        if tier.Level == currentLevel + 1 then return tier end
    end
    return nil
end

function AquariumConfig.GetMaxSlots(level)
    local tier = AquariumConfig.GetUpgradeTier(level)
    return tier and tier.MaxSlots or 20
end

return AquariumConfig
