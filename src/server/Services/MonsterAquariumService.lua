-- MONSTER AQUARIUM SERVICE
-- Replaces: MonsterAquariumServer.server.lua (661 lines)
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

local MonsterAquariumService = Knit.CreateService({ Name = "MonsterAquariumService", Client = { MonsterAquariumUpdated = Knit.CreateSignal() }, _trove = Janitor.new() })

local MONSTER_AQUARIUM_MAX_SLOTS = 5
local RATE_LIMIT_COOLDOWN = 0.5
local rateLimitTracker = {}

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

-- Validasi jarak pemain ke plot Monster Showcase mereka
local function isPlayerNearMonsterProximity(player)
	local data = DataHandler:GetData(player)
	local plotId = data and data.HousingPlotId
	if not plotId then return true end -- Graceful degradation

	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
	local plotFolder = baseFishSpawn and baseFishSpawn:FindFirstChild(plotId)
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
	self.Server.Client.MonsterAquariumUpdated:Fire(player, nil, { Action = "FullUpdate" })
end

function MonsterAquariumService.Client:RemoveMonsterFish(player, fishId, instanceId)
	if not checkRateLimit(player, "remove") then return end
	if not isPlayerNearMonsterProximity(player) then
		NotificationServer:Send(player, {Message="You are too far from the Monster Showcase!", Type="error", Duration=3})
		return
	end
	if type(fishId) ~= "string" then return end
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
	self.Server.Client.MonsterAquariumUpdated:Fire(player, nil, { Action = "FullUpdate" })
end

function MonsterAquariumService:KnitInit() end
function MonsterAquariumService:KnitStart()
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		rateLimitTracker[player.UserId] = nil
	end))
	print("[MONSTER AQUARIUM SERVICE] Started")
end
function MonsterAquariumService:Destroy() self._trove:Destroy() end
return MonsterAquariumService
