--[[ PROXY: RedeemConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("RedeemConfig"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("RedeemConfig")
local RedeemConfig = {}
for k, v in pairs(data) do RedeemConfig[k] = v end
return RedeemConfig
