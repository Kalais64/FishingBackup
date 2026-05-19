--[[ PROXY: ShopConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("ShopConfig"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("ShopConfig")
local ShopConfig = {}
for k, v in pairs(data) do ShopConfig[k] = v end
return ShopConfig
