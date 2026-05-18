-- DATASTORE DEBUG SERVICE
-- Layer 2 (Application) - Debug utility for checking player data
-- Replaces: DatastoreDebug.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))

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

local DatastoreDebugService = Knit.CreateService({
	Name = "DatastoreDebugService",
	Client = {},
})

local function getPlayerProfileData(player)
	local cachedData = DataHandler:GetData(player)
	if cachedData then
		return true, cachedData
	end

	local ok, profile = pcall(function()
		return DataHandler:GetProfileStore():GetAsync(DataHandler:GetProfileKey(player.UserId))
	end)

	if not ok then
		return false, profile
	end

	return profile ~= nil, profile and profile.Data or nil
end

function DatastoreDebugService:KnitInit() end

function DatastoreDebugService:KnitStart()
	Players.PlayerAdded:Connect(function(player)
		if player.Name == "YourUsername" then
			task.wait(2)
			print("========================================")
			print("DEBUG DATA FOR:", player.Name)
			print("========================================")


			local success, data = getPlayerProfileData(player)

			if success and data then
				print("DataStore Contents:")
				print("   Money:", data.Money)
				print("   Owned Rods:")
				for rodName, owned in pairs(data.OwnedRods or {}) do
					print("      -", rodName, ":", owned)
				end
				local invCount = 0
				if data.Inventory then
					for _ in pairs(data.Inventory) do invCount += 1 end
				end
				local discCount = 0
				if data.DiscoveredFish then
					for _ in pairs(data.DiscoveredFish) do discCount += 1 end
				end
				print("   Inventory Items:", invCount)
				print("   Discovered Fish:", discCount)
			else
				warn("Failed to load data:", data)
			end
			print("========================================")
		end
	end)
	print("[DATASTORE DEBUG SERVICE] Started")
end

return DatastoreDebugService
