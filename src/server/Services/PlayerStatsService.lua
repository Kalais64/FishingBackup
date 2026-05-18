-- PLAYER STATS SERVICE
-- Layer 2 (Application) - Orchestrates leaderstats and title upgrades
-- Replaces: PlayerStatsServer.lua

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

local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))
local NotificationService = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))

local PlayerStatsService = Knit.CreateService({
	Name = "PlayerStatsService",
	Client = {},
	_trove = Janitor.new(),
})

local function createLeaderstats(player)
	task.wait(2)
	local data = DataHandler:GetData(player)
	if not data then return end

	local existing = player:FindFirstChild("leaderstats")
	if existing then
		local fc = existing:FindFirstChild("Fish")
		if fc then fc.Value = data.TotalFishCaught or 0 end
		local mv = existing:FindFirstChild("Money")
		if mv then mv.Value = data.Money or 0 end
		return
	end

	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local moneyStat = Instance.new("IntValue")
	moneyStat.Name = "Money"
	moneyStat.Value = data.Money or 0
	moneyStat.Parent = leaderstats

	local fishStat = Instance.new("IntValue")
	fishStat.Name = "Fish"
	fishStat.Value = data.TotalFishCaught or 0
	fishStat.Parent = leaderstats
end

local function updatePlayerStats(player)
	if not player or not player.Parent then return end
	local data = DataHandler:GetData(player)
	if not data then return end
	local ls = player:FindFirstChild("leaderstats")
	if not ls then return end
	local fc = ls:FindFirstChild("Fish")
	if fc then fc.Value = data.TotalFishCaught or 0 end
	local mv = ls:FindFirstChild("Money")
	if mv then mv.Value = data.Money or 0 end
end

local function checkFishermanTitleUpgrade(player)
	if not player or not player.Parent then return end
	local data = DataHandler:GetData(player)
	if not data then return end

	local totalFishCaught = data.TotalFishCaught or 0
	local newTitle = TitleConfig.GetFishermanTitle(totalFishCaught)
	if not newTitle then return end

	local currentTitle = data.EquippedTitle
	local isSpecialTitle = currentTitle and TitleConfig.SpecialTitles[currentTitle]

	if not isSpecialTitle then
		local currentTitleData = nil
		for _, title in ipairs(TitleConfig.FishermanTitles) do
			if title.Name == currentTitle then
				currentTitleData = title
				break
			end
		end

		local shouldUpgrade = not currentTitleData or newTitle.MinFishCaught > currentTitleData.MinFishCaught

		if shouldUpgrade and newTitle.Name ~= currentTitle then
			DataHandler:Set(player, "EquippedTitle", newTitle.Name)
			DataHandler:SavePlayer(player)

			pcall(function()
				local titleService = Knit.GetService("TitleService")
				titleService:BroadcastTitle(player, newTitle.Name)
			end)

			NotificationService:Send(player, {
				Title = "🎣 New Title!",
				Message = string.format("You earned the title: %s", newTitle.DisplayName),
				Type = "success",
				Duration = 5,
				Icon = newTitle.Icon,
			})
		end
	end
end

-- PUBLIC SERVER API

function PlayerStatsService:UpdateFishCaught(player)
	updatePlayerStats(player)
	checkFishermanTitleUpgrade(player)
end

function PlayerStatsService:GetStats(player)
	local data = DataHandler:GetData(player)
	if not data then return nil end
	return {
		TotalFishCaught = data.TotalFishCaught or 0,
		DiscoveredFish = data.DiscoveredFish or {},
		FishInventory = data.FishInventory or {},
	}
end

-- LIFECYCLE

function PlayerStatsService:KnitInit() end

function PlayerStatsService:KnitStart()
	self._trove:Add(Players.PlayerAdded:Connect(function(player)
		task.spawn(createLeaderstats, player)
	end))

	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(createLeaderstats, player)
	end

	-- BindableEvent bridge for legacy scripts
	local UpdateStatsEvent = ReplicatedStorage:FindFirstChild("UpdatePlayerStats")
	if not UpdateStatsEvent then
		UpdateStatsEvent = Instance.new("BindableEvent")
		UpdateStatsEvent.Name = "UpdatePlayerStats"
		UpdateStatsEvent.Parent = ReplicatedStorage
	end
	self._trove:Add(UpdateStatsEvent.Event:Connect(function(player)
		if player and player.Parent then
			self:UpdateFishCaught(player)
		end
	end))

	print("[PLAYER STATS SERVICE] Started")
end

function PlayerStatsService:Destroy() self._trove:Destroy() end

return PlayerStatsService
