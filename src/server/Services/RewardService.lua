-- REWARD SERVICE
-- Layer 2 (Application) - Orchestrates daily & time rewards
-- Replaces: RewardServer.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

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

local DataHandler = require(ServerScriptService:WaitForChild("DataHandler"))
local RewardConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RewardConfig"))
local FishConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))
local FishToolManager = require(ServerScriptService:WaitForChild("FishToolManager"))

local RewardService = Knit.CreateService({
	Name = "RewardService",
	Client = {},
	_trove = Janitor.new(),
})

-- STATE
local claimCooldowns = {}

local function refreshFishTool(player, fishId)
	if not player or type(fishId) ~= "string" or not FishConfig.Fish[fishId] then return end
	pcall(function()
		FishToolManager.SyncFishTools(player)
	end)
end

-- PRIVATE METHODS

local function getPlayerRewardData(player)
	local data = DataHandler:GetData(player)
	if not data then return nil end

	if not data.RewardData then
		data.RewardData = {
			DailyClaimedDays = {},
			DailyLastClaimTime = 0,
			DailyCycleStart = 0,
			TimeLastClaim = {},
		}
		DataHandler:Set(player, "RewardData", data.RewardData)
	end

	return data.RewardData
end

local function getCurrentDay(rewardData)
	if rewardData.DailyCycleStart == 0 then
		return 1
	end

	local now = os.time()
	local elapsed = now - rewardData.DailyCycleStart
	local dayNumber = math.floor(elapsed / 86400) + 1

	if dayNumber > 30 then
		return -1
	end

	return dayNumber
end

local function canClaimDaily(rewardData)
	local currentDay = getCurrentDay(rewardData)

	if currentDay == -1 then
		return true, 1
	end

	if rewardData.DailyLastClaimTime > 0 then
		local now = os.time()
		local lastClaim = rewardData.DailyLastClaimTime

		local lastClaimDay = math.floor(lastClaim / 86400)
		local nowDay = math.floor(now / 86400)

		if lastClaimDay == nowDay then
			return false, currentDay
		end
	end

	return true, currentDay
end

local function giveReward(player, rewardData)
	local data = DataHandler:GetData(player)
	if not data then return false end

	if rewardData.Type == "Fish" then
		if not data.FishInventory then
			data.FishInventory = {}
		end
		local fishData = FishConfig.Fish[rewardData.FishId]
		for _ = 1, rewardData.Amount do
			local w = FishWeightConfig.RollRandomWeight(rewardData.FishId, fishData)
			DataHandler:AddFishWeight(player, rewardData.FishId, w)
		end
		refreshFishTool(player, rewardData.FishId)

		if not data.DiscoveredFish then
			data.DiscoveredFish = {}
		end
		if not data.DiscoveredFish[rewardData.FishId] then
			data.DiscoveredFish[rewardData.FishId] = true
			DataHandler:Set(player, "DiscoveredFish", data.DiscoveredFish)
		end

		return true

	elseif rewardData.Type == "Rod" then
		if not data.OwnedRods then
			data.OwnedRods = {"WoodRod"}
		end
		if not table.find(data.OwnedRods, rewardData.RodId) then
			table.insert(data.OwnedRods, rewardData.RodId)
			DataHandler:Set(player, "OwnedRods", data.OwnedRods)
		else
			local rodConfig = FishingRodConfig.Rods[rewardData.RodId]
			local refundAmount = rodConfig and math.floor(rodConfig.Price * 0.5) or 5000
			DataHandler:Increment(player, "Money", refundAmount)
		end
		return true

	elseif rewardData.Type == "Money" then
		DataHandler:Increment(player, "Money", rewardData.Amount)
		return true
	end

	return false
end

-- CLIENT-FACING METHODS

function RewardService.Client:GetRewardData(player)
	local rewardData = getPlayerRewardData(player)
	if not rewardData then return nil end

	local canClaim, currentDay = canClaimDaily(rewardData)

	local timeRewardStatus = {}
	local now = os.time()
	for i, timeReward in ipairs(RewardConfig.TimeRewards) do
		local lastClaim = rewardData.TimeLastClaim[tostring(i)] or 0
		local elapsed = now - lastClaim
		local remaining = math.max(0, timeReward.Interval - elapsed)

		table.insert(timeRewardStatus, {
			CanClaim = remaining <= 0,
			RemainingSeconds = remaining,
		})
	end

	return {
		DailyClaimedDays = rewardData.DailyClaimedDays,
		CurrentDay = currentDay,
		CanClaimDaily = canClaim,
		TimeRewardStatus = timeRewardStatus,
	}
end

function RewardService.Client:ClaimDaily(player)
	local now = tick()
	if claimCooldowns[player.UserId] and (now - claimCooldowns[player.UserId]) < 1 then
		return { Success = false, Message = "Too fast!" }
	end
	claimCooldowns[player.UserId] = now

	local rewardData = getPlayerRewardData(player)
	if not rewardData then
		return { Success = false, Message = "Data not loaded" }
	end

	local canClaim, currentDay = canClaimDaily(rewardData)

	if currentDay == -1 or (currentDay == 1 and rewardData.DailyCycleStart == 0) then
		rewardData.DailyClaimedDays = {}
		rewardData.DailyCycleStart = os.time()
		currentDay = 1
		canClaim = true
	end

	if not canClaim then
		return { Success = false, Message = "Already claimed today!" }
	end

	if table.find(rewardData.DailyClaimedDays, currentDay) then
		return { Success = false, Message = "Day already claimed!" }
	end

	local dayReward = RewardConfig.DailyRewards[currentDay]
	if not dayReward then
		return { Success = false, Message = "No reward for this day!" }
	end

	local success = giveReward(player, dayReward)
	if not success then
		return { Success = false, Message = "Failed to give reward" }
	end

	table.insert(rewardData.DailyClaimedDays, currentDay)
	rewardData.DailyLastClaimTime = os.time()

	DataHandler:Set(player, "RewardData", rewardData)

	return {
		Success = true,
		Message = "Reward claimed!",
		Day = currentDay,
		Reward = dayReward,
	}
end

function RewardService.Client:ClaimTime(player, rewardIndex)
	local now = tick()
	if claimCooldowns[player.UserId] and (now - claimCooldowns[player.UserId]) < 1 then
		return { Success = false, Message = "Too fast!" }
	end
	claimCooldowns[player.UserId] = now

	if type(rewardIndex) ~= "number" then
		return { Success = false, Message = "Invalid index" }
	end

	local timeReward = RewardConfig.TimeRewards[rewardIndex]
	if not timeReward then
		return { Success = false, Message = "Invalid reward" }
	end

	local rewardData = getPlayerRewardData(player)
	if not rewardData then
		return { Success = false, Message = "Data not loaded" }
	end

	local osNow = os.time()
	local lastClaim = rewardData.TimeLastClaim[tostring(rewardIndex)] or 0
	local elapsed = osNow - lastClaim

	if elapsed < timeReward.Interval then
		local remaining = timeReward.Interval - elapsed
		return { Success = false, Message = string.format("Wait %d seconds", remaining) }
	end

	local success = giveReward(player, timeReward.Reward)
	if not success then
		return { Success = false, Message = "Failed to give reward" }
	end

	rewardData.TimeLastClaim[tostring(rewardIndex)] = osNow
	DataHandler:Set(player, "RewardData", rewardData)

	return {
		Success = true,
		Message = "Reward claimed!",
		Reward = timeReward.Reward,
	}
end

-- LIFECYCLE

function RewardService:KnitInit()
	print("[REWARD SERVICE] Initialized")
end

function RewardService:KnitStart()
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		claimCooldowns[player.UserId] = nil
	end))

	print("[REWARD SERVICE] Started")
end

function RewardService:Destroy()
	self._trove:Destroy()
end

return RewardService
