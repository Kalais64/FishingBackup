--[[ PROXY: DonateConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("DonateConfig"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("DonateConfig")
local DonateConfig = {}
for k, v in pairs(data) do DonateConfig[k] = v end
return DonateConfig