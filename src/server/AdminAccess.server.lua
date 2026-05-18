local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ServerAdminConfig = require(script.Parent:WaitForChild("ServerAdminConfig"))

local accessCheck = ReplicatedStorage:FindFirstChild("AdminAccessCheck")
if not accessCheck then
	accessCheck = Instance.new("RemoteFunction")
	accessCheck.Name = "AdminAccessCheck"
	accessCheck.Parent = ReplicatedStorage
end

local function applyAdminAttributes(player)
	local isPrimary = ServerAdminConfig:IsPrimaryAdmin(player)
	local isSecondary = ServerAdminConfig:IsSecondaryAdmin(player)
	local isAdmin = isPrimary or isSecondary or ServerAdminConfig:IsAdmin(player)

	player:SetAttribute("IsAdmin", isAdmin)
	player:SetAttribute("IsPrimaryAdmin", isPrimary)
	player:SetAttribute("AdminAccess", isPrimary and "Primary" or (isSecondary and "Secondary" or ""))

	return {
		IsAdmin = isAdmin,
		IsPrimaryAdmin = isPrimary,
	}
end

accessCheck.OnServerInvoke = function(player)
	return applyAdminAttributes(player)
end

for _, player in ipairs(Players:GetPlayers()) do
	applyAdminAttributes(player)
end

Players.PlayerAdded:Connect(applyAdminAttributes)