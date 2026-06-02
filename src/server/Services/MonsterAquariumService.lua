-- MONSTER AQUARIUM SERVICE
-- Knit Service that replaces: MonsterAquariumServer.server.lua
-- Handles:
-- - Server-side 3D model spawning inside AquariumMonsterBoundingBox
-- - Rotating showcase cycle (rotating 1 fish at a time, cycling every 5-10s)
-- - Dynamic data syncing & security checks using Knit endpoint proxies
local Players = game:GetService("Players")
local RS = game:GetService("ReplicatedStorage")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local DEBUG_ENABLED = false -- Debug output disabled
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
local TradeLockService = require(script.Parent.Parent:WaitForChild("TradeLockService"))
local FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
local FishInventorySerializer = require(RS:WaitForChild("Modules"):WaitForChild("FishInventorySerializer"))
local BossFishConfig = require(RS:WaitForChild("Modules"):WaitForChild("BossFishConfig"))

local MonsterAquariumService = Knit.CreateService({ Name = "MonsterAquariumService", Client = { MonsterAquariumUpdated = Knit.CreateSignal() }, _trove = Janitor.new() })

local MONSTER_AQUARIUM_MAX_SLOTS = 5
local RATE_LIMIT_COOLDOWN = 0.5
local SHOWCASE_CYCLE_MIN = 5
local SHOWCASE_CYCLE_MAX = 10

local rateLimitTracker = {}
local showcaseState = {}
local ServerStorage = game:GetService("ServerStorage")
local ServerAssets = ServerStorage:FindFirstChild("ServerAssets")
local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
local fishMonsterFolder = ServerAssets and (ServerAssets:FindFirstChild("Fish_Monster") or ServerAssets:FindFirstChild("FishModels")) or (RS:FindFirstChild("Fish_Monster") or RS:FindFirstChild("FishModels"))

local function checkRateLimit(player, action)
	local userId = player and player.UserId
	if not userId then return false end
	rateLimitTracker[userId] = rateLimitTracker[userId] or {}
	local now = os.clock()
	local last = rateLimitTracker[userId][action] or 0
	if now - last < RATE_LIMIT_COOLDOWN then
		return false
	end
	rateLimitTracker[userId][action] = now
	return true
end

local MONSTER_INTERACT_DISTANCE = 40

local playerPlotMap = {}

local function getPlayerPlotId(player)
	local bf = workspace:FindFirstChild("Base")
	if bf then
		for _, child in ipairs(bf:GetChildren()) do
			if child:IsA("Model") then
				local oid = child:GetAttribute("OwnerUserId")
				if oid and oid == player.UserId then
					local plotId = child:GetAttribute("PlotId") or child.Name
					playerPlotMap[player.UserId] = plotId
					return plotId
				end
			end
		end
	end

	return playerPlotMap[player.UserId]
end

-- Validasi jarak pemain ke plot Monster Showcase mereka
local function isPlayerNearMonsterProximity(player)
	local plotId = getPlayerPlotId(player)
	if not plotId then return true end -- Graceful degradation

	local spawnFolder = baseFishSpawn or workspace:FindFirstChild("BaseFishSpawn")
	local plotFolder = spawnFolder and spawnFolder:FindFirstChild(plotId)
	local monsterBox = plotFolder and plotFolder:FindFirstChild("AquariumMonsterProximity")
	if not monsterBox then return true end -- Graceful degradation

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end

	local dist = (hrp.Position - monsterBox.Position).Magnitude
	return dist <= MONSTER_INTERACT_DISTANCE
end

local function syncFishTools(player)
	if FishToolManager and FishToolManager.SyncFishTools then
		pcall(function()
			FishToolManager.SyncFishTools(player)
		end)
	end
end

local function buildMonsterFishList(inventory, weights, instanceIds, options)
	local serializerOptions = {}
	if type(options) == "table" then
		for key, value in pairs(options) do
			serializerOptions[key] = value
		end
	end
	serializerOptions.IncludeInstances = true
	serializerOptions.InstanceIds = type(instanceIds) == "table" and instanceIds or {}
	return FishInventorySerializer.BuildFishList(inventory, weights, FishConfig, FishWeightConfig, serializerOptions)
end

local function getTotalFish(inventory)
	local total = 0
	for _, count in pairs(inventory or {}) do
		total += math.max(0, math.floor(tonumber(count) or 0))
	end
	return total
end

local function getBossConfigByFishId(fishId)
	if not BossFishConfig or not BossFishConfig.Bosses then return nil end
	for name, config in pairs(BossFishConfig.Bosses) do
		if (config.Rewards and config.Rewards.FishId == fishId) or name == fishId then
			return config
		end
	end
	return nil
end

local function findMonsterTemplate(fishId)
	local bossConfig = getBossConfigByFishId(fishId)
	if bossConfig and bossConfig.ModelFolder then
		fishId = bossConfig.ModelFolder
	end

	if not fishMonsterFolder then return nil end

	-- Direct match
	local template = fishMonsterFolder:FindFirstChild(fishId)
	if template then return template end

	-- Space version
	local spaceName = fishId:gsub("_", " ")
	template = fishMonsterFolder:FindFirstChild(spaceName)
	if template then return template end

	-- Case-insensitive fallback
	local lowerFishId = fishId:lower()
	local lowerSpace = spaceName:lower()
	for _, child in ipairs(fishMonsterFolder:GetChildren()) do
		local low = child.Name:lower()
		if low == lowerFishId or low == lowerSpace then
			return child
		end
	end

	-- Search sub-folders
	for _, sub in ipairs(fishMonsterFolder:GetChildren()) do
		if sub:IsA("Folder") or sub:IsA("Model") then
			for _, child in ipairs(sub:GetChildren()) do
				local low = child.Name:lower()
				if low == lowerFishId or low == lowerSpace then
					return child
				end
			end
		end
	end

	return nil
end

local function clearMonsterModels(plotId)
	local spawnFolder = baseFishSpawn or workspace:FindFirstChild("BaseFishSpawn")
	if not spawnFolder then return end
	local plotFolder = spawnFolder:FindFirstChild(plotId)
	if not plotFolder then return end

	for _, child in ipairs(plotFolder:GetChildren()) do
		if child.Name:sub(1, 16) == "MonsterShowcase_" then
			child:Destroy()
		end
	end
end

local function stopShowcaseCycle(plotId)
	if showcaseState[plotId] and showcaseState[plotId].cycleThread then
		task.cancel(showcaseState[plotId].cycleThread)
		showcaseState[plotId].cycleThread = nil
	end
end

local function spawnShowcaseModel(plotId, fishId)
	local spawnFolder = baseFishSpawn or workspace:FindFirstChild("BaseFishSpawn")
	if not spawnFolder then return end
	local plotFolder = spawnFolder:FindFirstChild(plotId)
	if not plotFolder then return end

	local boundingBox = plotFolder:FindFirstChild("AquariumMonsterBoundingBox")
	if not boundingBox then
		warn("AquariumMonsterBoundingBox not found in " .. plotId)
		return
	end

	clearMonsterModels(plotId)

	local template = findMonsterTemplate(fishId)
	if not template then
		warn("Monster template not found for: " .. fishId)
		return
	end

	local model = template:Clone()
	model.Name = "MonsterShowcase_" .. fishId

	local bossConfig = getBossConfigByFishId(fishId)
	local modelScale = bossConfig and bossConfig.ModelScale or 1.0
	local showcaseScale = modelScale * 0.6

	pcall(function()
		local extents = model:GetExtentsSize()
		local maxDim = math.max(extents.X, extents.Y, extents.Z)
		local maxSize = math.min(boundingBox.Size.X, boundingBox.Size.Y, boundingBox.Size.Z) * 0.7
		if maxDim * showcaseScale > maxSize then
			showcaseScale = maxSize / maxDim
		end
	end)

	pcall(function()
		model:ScaleTo(showcaseScale)
	end)

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
		end
	end

	local targetCF = boundingBox.CFrame
	local aquariumYOffset = bossConfig and bossConfig.AquariumYOffset or 0
	if aquariumYOffset ~= 0 then
		targetCF = targetCF * CFrame.new(0, aquariumYOffset, 0)
	end
	local ok, modelCF, modelSize = pcall(function() return model:GetBoundingBox() end)
	if ok and modelCF then
		model.WorldPivot = modelCF
		model:PivotTo(targetCF)
	else
		if model.PrimaryPart then
			model:PivotTo(targetCF)
		elseif model:FindFirstChildOfClass("BasePart") then
			model:FindFirstChildOfClass("BasePart").CFrame = targetCF
		end
	end

	model:SetAttribute("FishId", fishId)
	model:SetAttribute("IsMonsterShowcase", true)
	if bossConfig and bossConfig.Animations and #bossConfig.Animations > 0 then
		model:SetAttribute("AnimationId", bossConfig.Animations[1].Id)
	end
	model:SetAttribute("BoundingBoxCF", boundingBox.CFrame)
	model:SetAttribute("BoundingBoxSize", boundingBox.Size)

	model.Parent = plotFolder
	debugPrint(string.format("Spawned showcase model: %s in %s", fishId, plotId))
end

local function startShowcaseCycle(self, plotId, monsterAqInv)
	stopShowcaseCycle(plotId)

	local fishList = {}
	for fishId, count in pairs(monsterAqInv) do
		local fishData = FishConfig.Fish[fishId]
		if count > 0 and fishData and fishData.Rarity == "Monster" then
			table.insert(fishList, fishId)
		end
	end

	if #fishList == 0 then
		clearMonsterModels(plotId)
		showcaseState[plotId] = nil
		return
	end

	table.sort(fishList)

	showcaseState[plotId] = {
		fishList = fishList,
		currentIndex = 1,
	}

	spawnShowcaseModel(plotId, fishList[1])

	if #fishList > 1 then
		showcaseState[plotId].cycleThread = task.spawn(function()
			while true do
				local cycleTime = math.random(SHOWCASE_CYCLE_MIN, SHOWCASE_CYCLE_MAX)
				task.wait(cycleTime)

				local state = showcaseState[plotId]
				if not state or not state.fishList or #state.fishList == 0 then
					break
				end

				state.currentIndex = (state.currentIndex % #state.fishList) + 1
				local nextFishId = state.fishList[state.currentIndex]

				self.Client.MonsterAquariumUpdated:FireAll(plotId, {
					Action = "ShowcaseTransition",
					FishId = nextFishId,
				})

				task.wait(0.5)
				spawnShowcaseModel(plotId, nextFishId)
			end
		end)
	end
end

local function updateMonsterShowcase(self, player)
	local plotId = getPlayerPlotId(player)
	if not plotId then return end
	local data = DataHandler:GetData(player)
	if not data then return end
	startShowcaseCycle(self, plotId, data.MonsterAquariumInventory or {})
end

function MonsterAquariumService.Client:GetMonsterAquariumData(player)
	local data = DataHandler:GetData(player); if not data then return {} end
	return {
		MonsterInventory = buildMonsterFishList(data.FishInventory or {}, data.FishWeights or {}, data.FishInstanceIds or {}, { IncludeRarity = "Monster" }),
		MonsterAquariumInventory = buildMonsterFishList(data.MonsterAquariumInventory or {}, data.MonsterAquariumFishWeights or {}, data.MonsterAquariumFishInstanceIds or {}),
		TotalFish = getTotalFish(data.MonsterAquariumInventory),
		MaxSlots = MONSTER_AQUARIUM_MAX_SLOTS,
	}
end

function MonsterAquariumService.Client:AddMonsterFish(player, fishId, instanceId)
	if not checkRateLimit(player, "add") then return end
	if not isPlayerNearMonsterProximity(player) then
		NotificationServer:Send(player, {Message="You are too far from the Monster Showcase!", Type="error", Duration=3})
		return
	end
	if type(fishId) ~= "string" then return end
	local data = DataHandler:GetData(player); if not data then return end
	local fishData = FishConfig.Fish[fishId]
	if not fishData or fishData.Rarity ~= "Monster" then return end
	if getTotalFish(data.MonsterAquariumInventory) >= MONSTER_AQUARIUM_MAX_SLOTS then
		NotificationServer:Send(player, {Message="Monster aquarium is full!", Type="error", Duration=3})
		return
	end
	local removed = {}
	if type(instanceId) == "string" and instanceId ~= "" then
		if TradeLockService:IsFishInstanceLocked(player, fishId, instanceId) then
			NotificationServer:Send(player, {Message="This fish is locked in a trade!", Type="error", Duration=3})
			return
		end
		removed = DataHandler:RemoveFishInstances(player, fishId, { instanceId })
	else
		removed = DataHandler:RemoveFishWeights(player, fishId, 1, "heaviest", TradeLockService:GetLockedInstanceIds(player, fishId))
	end
	if #removed <= 0 then
		NotificationServer:Send(player, {Message="This fish is locked in a trade!", Type="error", Duration=3})
		return
	end
	DataHandler:PushMonsterAquariumFishWeights(player, fishId, removed)
	DataHandler:SavePlayer(player)
	syncFishTools(player)

	local plotId = getPlayerPlotId(player)
	if plotId then
		updateMonsterShowcase(self.Server, player)
		self.Server.Client.MonsterAquariumUpdated:FireAll(plotId, { Action = "FullUpdate" })
	end
end

function MonsterAquariumService.Client:RemoveMonsterFish(player, fishId, instanceId)
	if not checkRateLimit(player, "remove") then return end
	if not isPlayerNearMonsterProximity(player) then
		NotificationServer:Send(player, {Message="You are too far from the Monster Showcase!", Type="error", Duration=3})
		return
	end
	if type(fishId) ~= "string" then return end
	local data = DataHandler:GetData(player); if not data then return end
	local removed = {}
	if type(instanceId) == "string" and instanceId ~= "" then
		removed = DataHandler:RemoveMonsterAquariumFishInstances(player, fishId, { instanceId })
	else
		removed = DataHandler:RemoveMonsterAquariumFishWeights(player, fishId, 1, "heaviest")
	end
	if #removed <= 0 then return end
	DataHandler:PushFishWeights(player, fishId, removed)
	DataHandler:SavePlayer(player)
	syncFishTools(player)

	local plotId = getPlayerPlotId(player)
	if plotId then
		updateMonsterShowcase(self.Server, player)
		self.Server.Client.MonsterAquariumUpdated:FireAll(plotId, { Action = "FullUpdate" })
	end
end

function MonsterAquariumService:KnitInit() end

function MonsterAquariumService:KnitStart()
	-- Dynamic Workspace updates
	baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")

	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		rateLimitTracker[player.UserId] = nil
		local plotId = getPlayerPlotId(player)
		if plotId then
			stopShowcaseCycle(plotId)
			clearMonsterModels(plotId)
			showcaseState[plotId] = nil
			self.Client.MonsterAquariumUpdated:FireAll(plotId, { Action = "ClearAll" })
		end
		playerPlotMap[player.UserId] = nil
	end))

	self._trove:Add(Players.PlayerAdded:Connect(function(player)
		local data
		for _ = 1, 20 do
			data = DataHandler:GetData(player)
			if data then break end
			task.wait(0.5)
		end
		if not data then return end

		-- Wait for plot assignment
		task.wait(3)

		local plotId = getPlayerPlotId(player)
		if plotId then
			startShowcaseCycle(self, plotId, data.MonsterAquariumInventory or {})
		end
	end))

	-- Handle late loaded players or server start
	task.spawn(function()
		task.wait(5)
		for _, player in ipairs(Players:GetPlayers()) do
			local data = DataHandler:GetData(player)
			if data then
				local plotId = getPlayerPlotId(player)
				if plotId then
					startShowcaseCycle(self, plotId, data.MonsterAquariumInventory or {})
				end
			end
		end
	end)

	print("[MONSTER AQUARIUM SERVICE] Started with 3D model spawning pipeline")
end

function MonsterAquariumService:Destroy() self._trove:Destroy() end
return MonsterAquariumService
