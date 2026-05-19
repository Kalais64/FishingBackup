--[[ PROXY: TradeConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("TradeConfig"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("TradeConfig")
local TradeConfig = {}
for k, v in pairs(data) do TradeConfig[k] = v end
return TradeConfig
