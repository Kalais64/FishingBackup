--[[ PROXY: FishConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("FishConfig"))
end

-- CLIENT PATH
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("FishConfig")

local FishConfig = {}
for k, v in pairs(data) do FishConfig[k] = v end

-- Rebuild utility functions
function FishConfig.GetRandomFish()
    local totalWeight = 0
    for _, weight in pairs(FishConfig.RarityWeights) do
        totalWeight = totalWeight + weight
    end
    local random = math.random(1, totalWeight)
    local currentWeight = 0
    local selectedRarity = "Common"
    for rarity, weight in pairs(FishConfig.RarityWeights) do
        currentWeight = currentWeight + weight
        if random <= currentWeight then
            selectedRarity = rarity
            break
        end
    end
    local fishPool = {}
    for fishId, fishData in pairs(FishConfig.Fish) do
        if fishData.Rarity == selectedRarity then
            table.insert(fishPool, fishId)
        end
    end
    if #fishPool > 0 then
        local randomFish = fishPool[math.random(1, #fishPool)]
        return randomFish, FishConfig.Fish[randomFish]
    end
    local firstFish = next(FishConfig.Fish)
    return firstFish, FishConfig.Fish[firstFish]
end

function FishConfig.GetFishCount()
    local counts = {}
    for _, fishData in pairs(FishConfig.Fish) do
        counts[fishData.Rarity] = (counts[fishData.Rarity] or 0) + 1
    end
    return counts
end

function FishConfig.GetRandomFishByRarity(targetRarity)
    local pool = {}
    for fishId, fishData in pairs(FishConfig.Fish) do
        if fishData.Rarity == targetRarity then
            table.insert(pool, fishId)
        end
    end
    if #pool == 0 then
        for fishId, fishData in pairs(FishConfig.Fish) do
            if fishData.Rarity == "Common" then
                table.insert(pool, fishId)
            end
        end
    end
    if #pool > 0 then
        return pool[math.random(1, #pool)]
    end
    return next(FishConfig.Fish)
end

function FishConfig.GetFishImage(fishId)
    local fishData = FishConfig.Fish[fishId]
    if fishData and fishData.ImageID and fishData.ImageID ~= "" then
        return fishData.ImageID
    end
    return FishConfig.DefaultImageID
end

return FishConfig
