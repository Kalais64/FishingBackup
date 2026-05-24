--[[
    PROXY: DataStoreConfig - Blocks Client Access
    Ensures that only the server can load and inspect database names.
]]
local RunService = game:GetService("RunService")

if not RunService:IsServer() then
    error("[SECURITY ALERT] Client is not authorized to access DataStoreConfig!")
end

-- Forward to the server-only config
return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("DataStoreConfig"))
