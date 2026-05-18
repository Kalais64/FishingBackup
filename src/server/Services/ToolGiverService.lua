-- Wave 3 Stub Services - To be fully implemented from legacy scripts
-- Each file follows the same Knit pattern. The full logic from the legacy
-- script must be migrated into the Client methods.

-- ToolGiverService.lua - Replaces ToolGiver.server.lua (416 lines)
-- No remotes - internal server logic only (gives equipped rod/tools on spawn)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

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
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))

local ToolGiverService = Knit.CreateService({ Name = "ToolGiverService", Client = {}, _trove = Janitor.new() })

-- Legacy require bridge: FishToolManager may not be available as Knit service yet
local FishToolManager
local RodShopConfig

function ToolGiverService:KnitInit()
	local ok1, r1 = pcall(function() return require(script.Parent.Parent:WaitForChild("FishToolManager", 5)) end)
	if ok1 then FishToolManager = r1 end
	local ok2, r2 = pcall(function() return require(RS:WaitForChild("Modules"):WaitForChild("RodShopConfig", 5)) end)
	if ok2 then RodShopConfig = r2 end
end

local function isFishTool(tool)
	if not tool:IsA("Tool") then return false end
	if tool:GetAttribute("IsFishTool") then return true end
	for _, fishData in pairs(FishConfig.Fish or {}) do
		if fishData.Name == tool.Name then
			return true
		end
	end
	return false
end

function ToolGiverService:GiveFishTools(player)
	if not FishToolManager or not FishToolManager.SyncFishTools then return end
	local backpack = player:FindFirstChild("Backpack") or player:WaitForChild("Backpack", 5)
	if not backpack then return end

	local data = nil
	for _ = 1, 20 do
		data = DataHandler:GetData(player)
		if data then break end
		task.wait(0.25)
	end
	if not data or type(data.FishInventory) ~= "table" then return end

	pcall(function()
		FishToolManager.SyncFishTools(player)
	end)
end

function ToolGiverService:GiveEquippedRod(player)
	local data = DataHandler:GetData(player)
	if not data then
		self:GiveFishTools(player)
		return
	end
	local rodId = data.EquippedRod
	if rodId and rodId ~= "" and FishToolManager and type(FishToolManager.GiveRod) == "function" then
		FishToolManager:GiveRod(player, rodId)
	end
	self:GiveFishTools(player)
end

local playerJanitors = {}

function ToolGiverService:KnitStart()
	local function setupPlayer(player)
		local pJanitor = Janitor.new()
		playerJanitors[player] = pJanitor

		local function refreshAfterSpawn()
			task.wait(1)
			if player.Parent then
				self:GiveEquippedRod(player)
			end
		end

		pJanitor:Add(player.CharacterAdded:Connect(function()
			task.spawn(refreshAfterSpawn)
		end))

		if player.Character then
			task.spawn(refreshAfterSpawn)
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

	for _, p in ipairs(Players:GetPlayers()) do
		setupPlayer(p)
	end
	print("[TOOL GIVER SERVICE] Started")
end

function ToolGiverService:Destroy()
	for player, pJanitor in pairs(playerJanitors) do
		pJanitor:Destroy()
	end
	playerJanitors = nil
	self._trove:Destroy()
end
return ToolGiverService
