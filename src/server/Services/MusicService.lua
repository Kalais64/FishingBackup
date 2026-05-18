-- MUSIC SERVICE
-- Layer 2 (Application) - Orchestrates music favorites
-- Replaces: MusicServer.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")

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

local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))

local MusicService = Knit.CreateService({
	Name = "MusicService",
	Client = {
		FavoriteToggled = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

-- CLIENT-FACING METHODS

-- Replaces the legacy favorite toggle endpoint
function MusicService.Client:ToggleFavorite(player, songId)
	if not player or not songId then return end

	local isFavorite = DataHandler:ArrayContains(player, "FavoriteMusic", songId)

	if isFavorite then
		DataHandler:RemoveFromArray(player, "FavoriteMusic", songId)
	else
		DataHandler:AddToArray(player, "FavoriteMusic", songId)
	end

	DataHandler:SavePlayer(player)
end

-- Replaces the legacy favorites request endpoint
function MusicService.Client:GetFavorites(player)
	local data = DataHandler:GetData(player)

	if data then
		return data.FavoriteMusic or {}
	end

	return {}
end

-- LIFECYCLE

function MusicService:KnitInit()
	print("[MUSIC SERVICE] Initialized")
end

function MusicService:KnitStart()
	print("[MUSIC SERVICE] Started")
end

function MusicService:Destroy()
	self._trove:Destroy()
end

return MusicService
