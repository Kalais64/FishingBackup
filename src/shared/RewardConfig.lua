--[[ PROXY: RewardConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("RewardConfig"))
end

-- CLIENT PATH
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("RewardConfig")

local RewardConfig = {}
for k, v in pairs(data) do RewardConfig[k] = v end

-- Rebuild utility functions
function RewardConfig.GetRewardDisplayName(rewardData)
    if rewardData.Type == "Fish" then
        return rewardData.FishId:gsub("_", " ")
    elseif rewardData.Type == "Rod" then
        return rewardData.RodId:gsub("_", " ")
    elseif rewardData.Type == "Money" then
        return "$" .. tostring(rewardData.Amount)
    end
    return "Unknown"
end

function RewardConfig.GetRewardDescription(rewardData)
    if rewardData.Type == "Fish" then
        return string.format("%dx %s", rewardData.Amount, rewardData.FishId:gsub("_", " "))
    elseif rewardData.Type == "Rod" then
        return rewardData.RodId:gsub("_", " ")
    elseif rewardData.Type == "Money" then
        return string.format("$%s", tostring(rewardData.Amount))
    end
    return "Unknown Reward"
end

return RewardConfig
