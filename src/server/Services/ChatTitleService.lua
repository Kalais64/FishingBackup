-- CHAT TITLE SERVICE
-- Layer 2 (Application) - Orchestrates chat title broadcasting
-- Replaces: ChatTitleHandler.server.lua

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

local TitleServer = require(script.Parent.Parent:WaitForChild("TitleServer"))

local ChatTitleService = Knit.CreateService({
	Name = "ChatTitleService",
	Client = {
		-- Signal replaces ChatTitleUpdate RemoteEvent
		ChatTitleUpdated = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

-- PRIVATE METHODS

local function broadcastAllTitlesToClient(self, client)
	for _, player in ipairs(Players:GetPlayers()) do
		local titleName = TitleServer:GetPlayerTitle(player)
		self.Client.ChatTitleUpdated:Fire(client, player.UserId, titleName)
	end
end

-- LIFECYCLE

function ChatTitleService:KnitInit()
	print("[CHAT TITLE SERVICE] Initialized")
end

function ChatTitleService:KnitStart()
	local function onPlayerAdded(player)
		task.wait(3)

		-- Send this player's title to all clients
		local titleName = TitleServer:GetPlayerTitle(player)
		self.Client.ChatTitleUpdated:FireAll(player.UserId, titleName)

		-- Send all other players' titles to this player
		broadcastAllTitlesToClient(self, player)
	end

	-- Handle players already in game (e.g. first player in studio)
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	-- When player joins, broadcast their title to all and send all titles to them
	self._trove:Add(Players.PlayerAdded:Connect(onPlayerAdded))

	print("[CHAT TITLE SERVICE] Started")
end

-- Public method for other services to trigger title updates
function ChatTitleService:BroadcastTitleUpdate(userId, titleName)
	self.Client.ChatTitleUpdated:FireAll(userId, titleName)
end

function ChatTitleService:Destroy()
	self._trove:Destroy()
end

return ChatTitleService
