--[[ PROXY: FishingRod.config - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("FishingRod.config"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("FishingRod.config")
local FishingRodConfig = {}
for k, v in pairs(data) do FishingRodConfig[k] = v end
return FishingRodConfig
