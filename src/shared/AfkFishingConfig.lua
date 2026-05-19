--[[ PROXY: AfkFishingConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("AfkFishingConfig"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("AfkFishingConfig")
local AfkFishingConfig = {}
for k, v in pairs(data) do AfkFishingConfig[k] = v end
return AfkFishingConfig
