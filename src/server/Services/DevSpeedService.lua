-- DEV SPEED SERVICE
-- Layer 2 (Application) - Admin speed boost for testing
-- Replaces: DevSpeedBoost.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

local DEBUG_ENABLED = false -- Set to true to enable debug output
local __print = print
local __warn = warn

local function debugPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function debugWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = debugPrint
local warn = debugWarn

local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))

local DEV_SPEED_MULTIPLIER = 3
local BASE_WALKSPEED = 16

local DevSpeedService = Knit.CreateService({
	Name = "DevSpeedService",
	Client = {},
	_trove = Janitor.new(),
})

-- PRIVATE METHODS

local function isAdmin(player)
	return ServerAdminConfig:IsAdmin(player)
end

local function applySpeed(character)
	local player = Players:GetPlayerFromCharacter(character)
	if not player or not isAdmin(player) then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
		or character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.WalkSpeed = BASE_WALKSPEED * DEV_SPEED_MULTIPLIER
	end
end

-- LIFECYCLE

function DevSpeedService:KnitInit()
	print("[DEV SPEED SERVICE] Initialized")
end

local playerJanitors = {}

function DevSpeedService:KnitStart()
	local function setupPlayer(player)
		local pJanitor = Janitor.new()
		playerJanitors[player] = pJanitor

		pJanitor:Add(player.CharacterAdded:Connect(applySpeed))

		if player.Character then
			applySpeed(player.Character)
		end
	end

	self._trove:Add(Players.PlayerAdded:Connect(setupPlayer))
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		local pJanitor = playerJanitors[player]
		if pJanitor then
			pJanitor:Destroy()
			playerJanitors[player] = nil
		end
	end))

	for _, player in Players:GetPlayers() do
		setupPlayer(player)
	end

	print("[DEV SPEED SERVICE] Started")
end

function DevSpeedService:Destroy()
	for player, pJanitor in pairs(playerJanitors) do
		pJanitor:Destroy()
	end
	playerJanitors = nil
	self._trove:Destroy()
end

return DevSpeedService
