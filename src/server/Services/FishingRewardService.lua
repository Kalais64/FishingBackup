-- FISHING REWARD SERVICE
-- Replaces: FishingRewardServer.server.lua (595 lines)
-- Note: This controls the core fishing mechanic (fish bite, pull, rewards)
-- Client communication is exposed through Knit methods/signals.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local Promise = require(RS:WaitForChild("Packages"):WaitForChild("Promise"))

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
local FishingRodConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishingRod.config"))
local SpatialRules = require(RS:WaitForChild("Modules"):WaitForChild("SpatialRules"))

-- Safely require optional modules
local FishAreaSystem, PowerSystem, WaterDetection, FishToolManager
pcall(function() FishAreaSystem = require(RS:WaitForChild("Modules"):WaitForChild("FishAreaSystem", 5)) end)
pcall(function() PowerSystem = require(RS:WaitForChild("Modules"):WaitForChild("PowerSystem", 5)) end)
pcall(function() WaterDetection = require(RS:WaitForChild("Modules"):WaitForChild("WaterDetection", 5)) end)
pcall(function() FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager", 5)) end)

-- Lazy-load AntiCheatService (dimuat setelah Knit.Start)
local _antiCheat = nil
local function getAntiCheat()
	if _antiCheat then return _antiCheat end
	local ok, svc = pcall(function() return Knit.GetService("AntiCheatService") end)
	if ok and svc then _antiCheat = svc end
	return _antiCheat
end

local serverCastMarkers = ServerStorage:FindFirstChild("FishingCastMarkers")
if not serverCastMarkers then
	serverCastMarkers = Instance.new("Folder")
	serverCastMarkers.Name = "FishingCastMarkers"
	serverCastMarkers.Parent = ServerStorage
end

local FishingRewardService = Knit.CreateService({
	Name = "FishingRewardService",
	Client = {
		FishCaught = Knit.CreateSignal(),
		FishingSuccess = Knit.CreateSignal(),
		FishingPullState = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local playerFishingState = {}
local playerAfkState = {}
local playerAfkPositions = {}  -- { [userId] = Vector3 } position when AFK was activated
local afkToggleCooldown = {}
local remoteRateLimits = {}    -- { [userId] = { [action] = lastTime } }

local AFK_MOVE_TOLERANCE = 6   -- studs; if player moves more than this, AFK bonus is cancelled

local INITIAL_PROGRESS = 0.4
local PENDING_SESSION_TIMEOUT = 20
local MAX_FLOATER_DISTANCE = 150
local MAX_BOBBER_DRIFT = 12
local MAX_CAST_AGE = 30
local MIN_TAP_INTERVAL = 0.035
local AUTO_CATCH_RESOLVE_DELAY = 0.8

-- Remote rate limiter: returns true if the call is allowed
local function checkRemoteRate(player, action, interval)
	local uid = player.UserId
	if not remoteRateLimits[uid] then remoteRateLimits[uid] = {} end
	local now = os.clock()
	local last = remoteRateLimits[uid][action] or 0
	if now - last < interval then return false end
	remoteRateLimits[uid][action] = now
	return true
end

local function clearFishingState(player, expectedSessionId)
	local session = playerFishingState[player.UserId]
	if not session then return end
	if expectedSessionId and session.SessionId ~= expectedSessionId then return end
	if session.TimeoutPromise then session.TimeoutPromise:cancel(); session.TimeoutPromise = nil end
	if session.AutoCatchPromise then session.AutoCatchPromise:cancel(); session.AutoCatchPromise = nil end
	playerFishingState[player.UserId] = nil
end

local function clearAfkState(player)
	playerAfkState[player.UserId] = nil
	playerAfkPositions[player.UserId] = nil
	afkToggleCooldown[player.UserId] = nil
end

local function clearRemoteRateState(player)
	remoteRateLimits[player.UserId] = nil
end

local function getCastMarker(player)
	local marker = serverCastMarkers:FindFirstChild("CastMarker_" .. tostring(player.UserId))
	if marker and marker:IsA("BasePart") then
		return marker
	end
	return nil
end

local function getCastState(player)
	local targetPos = player:GetAttribute("FishingCastTargetPos")
	return {
		Active = player:GetAttribute("FishingCastActive") == true,
		CastId = player:GetAttribute("FishingCastId"),
		State = player:GetAttribute("FishingCastState"),
		TargetPos = typeof(targetPos) == "Vector3" and targetPos or nil,
		StartedAt = tonumber(player:GetAttribute("FishingCastStartedAt")) or 0,
	}
end

local function sendPullState(player, payload)
	if player and player.Parent then
		FishingRewardService.Client.FishingPullState:Fire(player, payload)
	end
end

local function decaySessionProgress(session, now)
	if session.Status ~= "active" then
		return session.Progress or INITIAL_PROGRESS
	end

	if not session.FirstTapReceived then
		return session.Progress or INITIAL_PROGRESS
	end

	local lastUpdate = session.LastProgressUpdate or session.StartTime or now
	local elapsed = math.max(0, now - lastUpdate)
	if elapsed > 0 then
		session.Progress = math.max(0, (session.Progress or INITIAL_PROGRESS) - ((session.DifficultySettings.decayRate or 0) * elapsed))
		session.LastProgressUpdate = now
	end

	return session.Progress or INITIAL_PROGRESS
end

local function validateServerBobber(player, floaterPosition)
	local castState = getCastState(player)
	if not castState.Active then
		return nil, nil, "no_active_cast"
	end
	if castState.State ~= "floating" then
		return nil, nil, "cast_not_ready"
	end
	if type(castState.CastId) ~= "string" or castState.CastId == "" then
		return nil, nil, "invalid_cast_id"
	end
	if not castState.TargetPos then
		return nil, nil, "missing_target_pos"
	end
	if SpatialRules.ExceedsRange(castState.TargetPos, floaterPosition, MAX_BOBBER_DRIFT) then
		return nil, nil, "cast_target_mismatch"
	end
	if castState.StartedAt > 0 and (os.clock() - castState.StartedAt) > MAX_CAST_AGE then
		return nil, nil, "cast_expired"
	end

	local castMarker = getCastMarker(player)
	if not castMarker then
		return nil, nil, "missing_bobber_marker"
	end
	if castMarker:GetAttribute("CastId") ~= castState.CastId then
		return nil, nil, "marker_cast_mismatch"
	end
	if SpatialRules.ExceedsRange(castMarker.Position, floaterPosition, MAX_BOBBER_DRIFT) then
		return nil, nil, "marker_position_mismatch"
	end

	if WaterDetection and WaterDetection.IsPositionInWater then
		local ok, inWater = pcall(function()
			return WaterDetection.IsPositionInWater(castMarker.Position)
		end)
		if ok and not inWater then
			return nil, nil, "not_in_water"
		end
	end

	return castMarker, castState, nil
end

local function getRodPowerForPlayer(player)
	local data = DataHandler:GetData(player)
	if not data then return 5 end

	local equippedRod = data.EquippedRod or FishingRodConfig.DefaultRod or "WoodRod"
	local rodConfig = FishingRodConfig.Rods and FishingRodConfig.Rods[equippedRod]
	if PowerSystem and PowerSystem.GetRodPower then
		return PowerSystem.GetRodPower(rodConfig)
	end
	return (rodConfig and rodConfig.Power) or 5
end

local function getLuckForPlayer(player)
	local data = DataHandler:GetData(player)
	if not data then return 0 end

	-- 1. Rod Luck
	local equippedRod = data.EquippedRod or FishingRodConfig.DefaultRod or "WoodRod"
	local rodData = FishingRodConfig.Rods and FishingRodConfig.Rods[equippedRod]
	local rodLuck = 0
	if rodData then
		rodLuck = rodData.Luck or rodData.LuckBonus or (rodData.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[rodData.Rarity]) or 0
	end

	-- 2. Floater Luck
	local equippedFloater = data.EquippedFloater or "Floater_Doll"
	local RodShopConfig = require(RS:WaitForChild("Modules"):WaitForChild("RodShopConfig"))
	local floaterConfig = RodShopConfig.GetFloaterById(equippedFloater)
	local floaterLuck = floaterConfig and (floaterConfig.Luck or floaterConfig.LuckBonus) or 0

	-- 3. Total Luck (Rod + Floater)
	return rodLuck + floaterLuck
end

local function pickFishAtPosition(position, isAfk, playerLuck)
	if FishAreaSystem and FishAreaSystem.GetRandomFishInArea then
		local fishId, fishData, areaName = FishAreaSystem.GetRandomFishInArea(position, isAfk, playerLuck)
		if fishId and fishData then
			return fishId, fishData, areaName
		end
	end

	local pool = FishConfig.Fish or {}
	local totalWeight = 0
	local candidates = {}
	for fishId, fishData in pairs(pool) do
		local weight = tonumber(fishData.Weight or fishData.SpawnWeight) or 1
		totalWeight += weight
		table.insert(candidates, { FishId = fishId, FishData = fishData, CumulativeWeight = totalWeight })
	end

	if totalWeight <= 0 or #candidates == 0 then
		return nil, nil, nil
	end

	local roll = math.random() * totalWeight
	for _, candidate in ipairs(candidates) do
		if roll <= candidate.CumulativeWeight then
			return candidate.FishId, candidate.FishData, nil
		end
	end

	local fallback = candidates[#candidates]
	return fallback.FishId, fallback.FishData, nil
end

local function resolveFishingSession(player, session, wasSuccessful, reason)
	local currentSession = playerFishingState[player.UserId]
	if not session or currentSession ~= session or session.Resolved then
		return
	end

	if not wasSuccessful then
		warn(string.format("[FISHING] Server resolved session for %s as FAILED. Reason: %s, SessionId: %s", player.Name, tostring(reason), tostring(session.SessionId)))
	else
		print(string.format("[FISHING] Server resolved session for %s as SUCCESS. SessionId: %s", player.Name, tostring(session.SessionId)))
	end

	if session.Status == "active" and not wasSuccessful then
		decaySessionProgress(session, os.clock())
	end

	session.Resolved = true
	if wasSuccessful and player.Parent then
		session.Progress = 1
		FishingRewardService:AwardFish(player, session.FishId, 1, session.FishData)
	end

	sendPullState(player, {
		type = "resolved",
		sessionId = session.SessionId,
		success = wasSuccessful,
		reason = reason,
		progress = session.Progress or 0,
	})

	clearFishingState(player, session.SessionId)
end

local function beginFishingSession(player, session)
	local currentSession = playerFishingState[player.UserId]
	if not session or currentSession ~= session or session.Resolved or session.Status ~= "pending" then
		return false
	end

	local castState = getCastState(player)
	if not castState.Active or castState.CastId ~= session.CastId then
		resolveFishingSession(player, session, false, "cast_invalidated")
		return false
	end

	session.Status = "active"
	session.StartTime = os.clock()
	session.LastProgressUpdate = session.StartTime
	session.Progress = session.Progress or INITIAL_PROGRESS
	if session.TimeoutPromise then session.TimeoutPromise:cancel(); session.TimeoutPromise = nil end

	if session.DifficultySettings.isAutoCatch then
		session.AutoCatchPromise = Promise.delay(AUTO_CATCH_RESOLVE_DELAY):andThen(function()
			local activeSession = playerFishingState[player.UserId]
			if activeSession ~= session or session.Resolved then return end
			session.Progress = 1
			resolveFishingSession(player, session, true, "auto_catch")
		end)
	else
		local timeLimit = math.max(session.DifficultySettings.timeLimit or 0, 1)
		session.Deadline = session.StartTime + timeLimit
		session.TimeoutPromise = Promise.delay(timeLimit + 0.25):andThen(function()
			local activeSession = playerFishingState[player.UserId]
			if activeSession ~= session or session.Resolved then return end
			resolveFishingSession(player, session, false, "timeout")
		end)
	end

	sendPullState(player, {
		type = "progress",
		sessionId = session.SessionId,
		progress = session.Progress,
		timeRemaining = session.Deadline and math.max(0, session.Deadline - session.StartTime) or 0,
	})

	return true
end

local function requestFishBite(player, floaterPosition)
	if typeof(floaterPosition) ~= "Vector3" then
		return { isImpossible = true, reason = "invalid_position" }
	end

	local character = player.Character
	local hum = character and character:FindFirstChildOfClass("Humanoid")
	if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then
		return { isImpossible = true, reason = "swimming" }
	end

	local existingSession = playerFishingState[player.UserId]
	if existingSession then
		local latestCastId = player:GetAttribute("FishingCastId")
		if latestCastId ~= existingSession.CastId or player:GetAttribute("FishingCastActive") ~= true then
			clearFishingState(player)
		else
			return { isImpossible = true, reason = "session_active" }
		end
	end

	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp and SpatialRules.ExceedsRange(floaterPosition, hrp.Position, MAX_FLOATER_DISTANCE) then
		return { isImpossible = true, reason = "position_too_far" }
	end

	local castMarker, castState, castValidationError = validateServerBobber(player, floaterPosition)
	if not castMarker or not castState then
		return { isImpossible = true, reason = castValidationError or "invalid_cast" }
	end

	-- AFK bonus: validate player hasn't moved since AFK was activated
	local isAfkValid = false
	if playerAfkState[player.UserId] == true then
		local afkPos = playerAfkPositions[player.UserId]
		local hrpForAfk = character and character:FindFirstChild("HumanoidRootPart")
		if afkPos and hrpForAfk then
			if SpatialRules.IsWithinHorizontalRange(hrpForAfk.Position, afkPos, AFK_MOVE_TOLERANCE) then
				isAfkValid = true
			else
				-- Player moved - strip AFK status silently
				playerAfkState[player.UserId] = false
				playerAfkPositions[player.UserId] = nil
				player:SetAttribute("AfkMode", false)
			end
		end
	end

	local playerLuck = getLuckForPlayer(player)
	local fishId, fishData, areaName = pickFishAtPosition(castMarker.Position, isAfkValid, playerLuck)
	if not fishId or not fishData then
		return { isImpossible = true, reason = "no_fish_available" }
	end

	local data = DataHandler:GetData(player)
	local equippedRod = data and (data.EquippedRod or FishingRodConfig.DefaultRod or "WoodRod") or "WoodRod"
	local rodConfig = FishingRodConfig.Rods and FishingRodConfig.Rods[equippedRod]
	local rodPower = getRodPowerForPlayer(player)
	local fishPower = PowerSystem and PowerSystem.GetFishPower and PowerSystem.GetFishPower(fishData, fishId) or (fishData.FishPower or 1)
	local settings = PowerSystem and PowerSystem.GetDifficultySettings and PowerSystem.GetDifficultySettings(rodPower, fishPower, rodConfig) or {
		isImpossible = false,
		isAutoCatch = false,
		tier = "NORMAL",
		progressPerTap = 0.25,
		decayRate = 0.1,
		timeLimit = 8,
	}

	local sessionId = HttpService:GenerateGUID(false)
	local session = {
		SessionId = sessionId,
		Status = "pending",
		Resolved = false,
		FishId = fishId,
		FishData = fishData,
		FishPower = fishPower,
		RodPower = rodPower,
		DifficultySettings = settings,
		FloaterPosition = castMarker.Position,
		CastId = castState.CastId,
		Progress = INITIAL_PROGRESS,
	}
	playerFishingState[player.UserId] = session
	session.TimeoutPromise = Promise.delay(PENDING_SESSION_TIMEOUT):andThen(function()
		local activeSession = playerFishingState[player.UserId]
		if activeSession ~= session or session.Resolved or session.Status ~= "pending" then return end
		resolveFishingSession(player, session, false, "pending_timeout")
	end)

	return {
		SessionId = sessionId,
		InitialProgress = INITIAL_PROGRESS,
		FishPower = fishPower,
		RodPower = rodPower,
		isImpossible = settings.isImpossible,
		isAutoCatch = settings.isAutoCatch,
		tier = settings.tier,
		progressPerTap = settings.progressPerTap,
		decayRate = settings.decayRate,
		timeLimit = settings.timeLimit,
		minPowerNeeded = PowerSystem and PowerSystem.GetMinRodPower and PowerSystem.GetMinRodPower(fishPower) or 1,
	}
end

function FishingRewardService.Client:RequestFishBite(player, floaterPosition)
	-- Rate limit: at most once per second (legitimate cast->bite takes longer)
	if not checkRemoteRate(player, "RequestFishBite", 1.0) then
		return { isImpossible = true, reason = "rate_limited" }
	end
	-- Anti-cheat: blokir player yang sedang di-flag
	local ac = getAntiCheat()
	if ac and ac:IsPlayerFlagged(player) then
		return { isImpossible = true, reason = "anti_cheat" }
	end
	return requestFishBite(player, floaterPosition)
end

function FishingRewardService.Client:GetFishInventory(player)
	local data = DataHandler:GetData(player); if not data then return {} end
	return data.FishInventory or {}
end

function FishingRewardService.Client:SetAfkMode(player, isAfk)
	if typeof(isAfk) ~= "boolean" then return end
	local now = os.clock()
	local lastToggle = afkToggleCooldown[player.UserId] or 0
	if now - lastToggle < 5 then return end
	afkToggleCooldown[player.UserId] = now
	if isAfk then
		-- Record current flat position as AFK anchor
		local hrp = player.Character and player.Character:FindFirstChild("HumanoidRootPart")
		playerAfkPositions[player.UserId] = hrp and hrp.Position or nil
	else
		playerAfkPositions[player.UserId] = nil
	end
	playerAfkState[player.UserId] = isAfk
	player:SetAttribute("AfkMode", isAfk == true)
end

function FishingRewardService.Client:FishingPullInput(player, sessionId, action)
	if type(sessionId) ~= "string" or type(action) ~= "string" then return end
	-- General flood guard: entire remote capped at 40 calls/s
	if not checkRemoteRate(player, "PullInput", 0.025) then return end

	local session = playerFishingState[player.UserId]
	if not session or session.SessionId ~= sessionId or session.Resolved then
		return
	end

	if action == "cancel" then
		if not checkRemoteRate(player, "PullCancel", 0.5) then return end
		resolveFishingSession(player, session, false, "cancelled")
		return
	end

	if action == "begin" then
		if not checkRemoteRate(player, "PullBegin", 0.5) then return end
		beginFishingSession(player, session)
		return
	end

	if action ~= "tap" or session.Status ~= "active" then
		return
	end

	local castState = getCastState(player)
	if not castState.Active or castState.CastId ~= session.CastId then
		resolveFishingSession(player, session, false, "cast_invalidated")
		return
	end

	if session.DifficultySettings.isAutoCatch then
		return
	end

	local now = os.clock()
	if session.Deadline and now > session.Deadline then
		resolveFishingSession(player, session, false, "timeout")
		return
	end

	if now - (session.LastTapTime or 0) < MIN_TAP_INTERVAL then
		session.RejectedTapCount = (session.RejectedTapCount or 0) + 1
		return
	end

	session.LastTapTime = now
	local progress = decaySessionProgress(session, now)
	session.FirstTapReceived = true
	progress = math.min(progress + (session.DifficultySettings.progressPerTap or 0), 1)
	session.Progress = progress
	session.LastProgressUpdate = now

	if progress >= 1 then
		resolveFishingSession(player, session, true, "caught")
		return
	end

	sendPullState(player, {
		type = "progress",
		sessionId = session.SessionId,
		progress = session.Progress,
		timeRemaining = session.Deadline and math.max(0, session.Deadline - now) or 0,
	})
end

function FishingRewardService:KnitInit()
	if WaterDetection and WaterDetection.Initialize and (not WaterDetection.IsActive or not WaterDetection.IsActive()) then
		pcall(function()
			WaterDetection.Initialize(1)
		end)
	end
end

function FishingRewardService:KnitStart()
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		clearFishingState(player)
		clearAfkState(player)
		clearRemoteRateState(player)
	end))
	print("[FISHING REWARD SERVICE] Started")
end

-- Server-side method for awarding fish (called after successful pull)
function FishingRewardService:AwardFish(player, fishId, quantity, fishData)
	fishData = fishData or FishConfig.Fish[fishId]; if not fishData then return end
	local data = DataHandler:GetData(player); if not data then return end
	quantity = quantity or 1

	local weight = FishWeightConfig.RollRandomWeight(fishId, fishData)
	local addedFish = DataHandler:AddFishWeight(player, fishId, weight)
	if not addedFish then return end

	-- Track discovery
	if not data.DiscoveredFish then data.DiscoveredFish = {} end
	local isNew = not data.DiscoveredFish[fishId]
	if isNew then
		data.DiscoveredFish[fishId] = true
		DataHandler:Set(player, "DiscoveredFish", data.DiscoveredFish)
	end

	-- total fish caught
	DataHandler:Increment(player, "TotalFishCaught", quantity)

	-- leaderstats
	local statsEvent = RS:FindFirstChild("UpdatePlayerStats")
	if statsEvent then statsEvent:Fire(player) end
	pcall(function()
		local playerStatsService = Knit.GetService("PlayerStatsService")
		if playerStatsService and playerStatsService.UpdateFishCaught then
			playerStatsService:UpdateFishCaught(player)
		end
	end)

	if FishToolManager and FishToolManager.SyncFishTools then
		pcall(function()
			FishToolManager.SyncFishTools(player)
		end)
	end

	local weightFormatted = FishWeightConfig.FormatWeight and FishWeightConfig.FormatWeight(weight) or string.format("%.2f kg", weight)
	self.Client.FishCaught:Fire(player, {
		FishID = fishId, FishData = fishData, Quantity = quantity,
		FishCount = (DataHandler:Get(player, "FishInventory") or {})[fishId] or quantity,
		Price = fishData.Price or 0,
		IsNewDiscovery = isNew, Weight = weight, WeightFormatted = weightFormatted,
		WeightTier = FishWeightConfig.GetWeightTier and FishWeightConfig.GetWeightTier(fishId, weight, fishData) or "normal",
		StandardWeight = FishWeightConfig.GetStandardWeight and FishWeightConfig.GetStandardWeight(fishId, fishData) or weight,
	})

	DataHandler:SavePlayer(player)
end

function FishingRewardService:Destroy() self._trove:Destroy() end
return FishingRewardService
