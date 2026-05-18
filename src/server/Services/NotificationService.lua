-- NOTIFICATION SERVICE
-- Layer 2 (Application) - Orchestrates notification dispatch
-- Replaces: NotificationServer.lua
-- NOTE: This module is ALSO accessible via legacy require() for backward compatibility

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

local NotificationService = Knit.CreateService({
	Name = "NotificationService",
	Client = {
		-- Signal replaces ShowNotification RemoteEvent
		ShowNotification = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

-- SERVER-SIDE API (callable by other services)

function NotificationService:Send(player, data)
	if not player or not player:IsA("Player") or not player.Parent then
		return
	end

	if not data or not data.Message then
		return
	end

	data.Type = data.Type or "info"

	local success = pcall(function()
		self.Client.ShowNotification:Fire(player, data)
	end)

	if not success then
		warn(string.format("[NOTIFICATION SERVICE] Failed to send to %s", player.Name))
	end
end

function NotificationService:SendToAll(data)
	if not data or not data.Message then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		self:Send(player, data)
	end
end

function NotificationService:SendToPlayers(players, data)
	if not players or #players == 0 then
		return
	end

	for _, player in ipairs(players) do
		self:Send(player, data)
	end
end

function NotificationService:SendToAdmins(data, adminIds)
	if not adminIds or #adminIds == 0 then
		return
	end

	for _, player in ipairs(Players:GetPlayers()) do
		if table.find(adminIds, player.UserId) then
			self:Send(player, data)
		end
	end
end

-- LIFECYCLE

function NotificationService:KnitInit()
	print("[NOTIFICATION SERVICE] Initialized")
end

function NotificationService:KnitStart()
	print("[NOTIFICATION SERVICE] Started")
end

function NotificationService:Destroy()
	self._trove:Destroy()
end

return NotificationService
