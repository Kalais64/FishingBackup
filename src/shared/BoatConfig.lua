--[[ PROXY: BoatConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("BoatConfig"))
end
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("BoatConfig")
local BoatConfig = {}
for k, v in pairs(data) do BoatConfig[k] = v end
return BoatConfig
