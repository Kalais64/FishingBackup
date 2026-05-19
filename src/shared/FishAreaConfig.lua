--[[ PROXY: FishAreaConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("FishAreaConfig"))
end

-- CLIENT PATH
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("FishAreaConfig")

local FishAreaConfig = {}
for k, v in pairs(data) do FishAreaConfig[k] = v end

-- Rebuild utility functions
function FishAreaConfig.GetAreaConfig(areaName)
    return FishAreaConfig.Areas[areaName]
end

function FishAreaConfig.GetAllAreaNames()
    local names = {}
    for name, _ in pairs(FishAreaConfig.Areas) do
        table.insert(names, name)
    end
    return names
end

function FishAreaConfig.GetLocationsInArea(areaName)
    local areaConfig = FishAreaConfig.Areas[areaName]
    if areaConfig and areaConfig.Locations then
        return areaConfig.Locations
    end
    return {}
end

function FishAreaConfig.IsLocationInArea(location, areaName)
    local locations = FishAreaConfig.GetLocationsInArea(areaName)
    for _, loc in ipairs(locations) do
        if loc == location then return true end
    end
    return false
end

function FishAreaConfig.IsFishExclusive(fishId)
    for areaName, areaConfig in pairs(FishAreaConfig.Areas) do
        if areaConfig.ExclusiveFish then
            for _, exclusiveFishId in ipairs(areaConfig.ExclusiveFish) do
                if exclusiveFishId == fishId then
                    return true, areaName
                end
            end
        end
    end
    return false, nil
end

function FishAreaConfig.GetRarityMultiplier(areaName, rarity)
    local areaConfig = FishAreaConfig.Areas[areaName]
    if areaConfig and areaConfig.RarityMultipliers then
        return areaConfig.RarityMultipliers[rarity] or 1
    end
    return 1
end

function FishAreaConfig.GetFishChanceBonus(areaName, fishId)
    local areaConfig = FishAreaConfig.Areas[areaName]
    if areaConfig and areaConfig.FishChanceBonus then
        return areaConfig.FishChanceBonus[fishId] or 0
    end
    return 0
end

return FishAreaConfig
