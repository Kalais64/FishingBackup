--[[
    SERVER ADMIN CONFIG
    Place in ServerScriptService (server-only, never in ReplicatedStorage)

    File ini jangan dipindah ke ReplicatedStorage/Modules.
        Admin UserIDs harus tetap server-side agar tidak bisa discrape oleh client.
]]

local RunService = game:GetService("RunService")

local ServerAdminConfig = {}

-- Primary Admins: Full access to all admin features
ServerAdminConfig.PrimaryAdminIds = {
	8714136305,
	9610508632,
	9738410790,
	326816602,
}

-- Secondary Admins: Limited access (cannot use some sensitive notifications)
ServerAdminConfig.SecondaryAdminIds = {
	4680144719,
	9738410790,
}

-- Combined list (all admins)
ServerAdminConfig.Admins = {}
do
	local seen = {}
	for _, id in ipairs(ServerAdminConfig.PrimaryAdminIds) do
		if not seen[id] then seen[id] = true; table.insert(ServerAdminConfig.Admins, id) end
	end
	for _, id in ipairs(ServerAdminConfig.SecondaryAdminIds) do
		if not seen[id] then seen[id] = true; table.insert(ServerAdminConfig.Admins, id) end
	end
end

function ServerAdminConfig:IsAdmin(player)
	if RunService:IsStudio() then return true end
	local userId = type(player) == "number" and player or (player and player.UserId)
	if not userId then return false end
	for _, adminId in ipairs(self.Admins) do
		if userId == adminId then return true end
	end
	return false
end

function ServerAdminConfig:IsPrimaryAdmin(player)
	if RunService:IsStudio() then return true end
	local userId = type(player) == "number" and player or (player and player.UserId)
	if not userId then return false end
	for _, adminId in ipairs(self.PrimaryAdminIds) do
		if userId == adminId then return true end
	end
	return false
end

function ServerAdminConfig:IsSecondaryAdmin(player)
	if RunService:IsStudio() then return true end
	local userId = type(player) == "number" and player or (player and player.UserId)
	if not userId then return false end
	for _, adminId in ipairs(self.SecondaryAdminIds) do
		if userId == adminId then return true end
	end
	return false
end

return ServerAdminConfig
