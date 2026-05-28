-- FISHERMAN SHOP SERVICE
-- Knit service used by the converted UI controllers.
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
local TradeLockService = require(script.Parent.Parent:WaitForChild("TradeLockService"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager"))
local modulesFolder = ReplicatedStorage:WaitForChild("Modules")
local FishConfig = require(modulesFolder:WaitForChild("FishConfig"))
local FishWeightConfig = require(modulesFolder:WaitForChild("FishWeightConfig"))
local FishInventorySerializer = require(modulesFolder:WaitForChild("FishInventorySerializer"))

local FishermanShopService = Knit.CreateService({
	Name = "FishermanShopService",
	Client = {
		FishSold = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

-- Sell rate limiter: { [userId] = lastSellTime }
local sellRateLimits = {}
local SELL_RATE_INTERVAL = 1.0  -- seconds between allowed sell calls per player
local FISHERMAN_INTERACT_DISTANCE = 30 -- studs max distance to Fisherman NPC
local fishermanPositionCache = nil -- Vector3 or nil

local function checkSellRate(player)
	local uid = player.UserId
	local now = os.clock()
	if sellRateLimits[uid] and (now - sellRateLimits[uid]) < SELL_RATE_INTERVAL then
		return false
	end
	sellRateLimits[uid] = now
	return true
end

-- Cari posisi Fisherman NPC di workspace (dipanggil saat KnitStart)
local function findFishermanPosition()
	local shopNames = { "FishermanShop", "Fisherman", "FishermanNPC" }
	for _, name in ipairs(shopNames) do
		local found = game:GetService("Workspace"):FindFirstChild(name, true)
		if found then
			if found:IsA("Model") and found.PrimaryPart then
				return found.PrimaryPart.Position
			elseif found:IsA("Model") then
				local part = found:FindFirstChildWhichIsA("BasePart", true)
				if part then return part.Position end
			elseif found:IsA("BasePart") then
				return found.Position
			end
		end
	end
	return nil
end

-- Validasi jarak pemain ke Fisherman NPC
local function isPlayerNearFisherman(player)
	if not fishermanPositionCache then return true end -- graceful degradation
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	return (hrp.Position - fishermanPositionCache).Magnitude <= FISHERMAN_INTERACT_DISTANCE
end

local function sendNotification(player, message, notificationType)
	NotificationServer:Send(player, {
		Message = message,
		Type = notificationType or "info",
		Duration = 3,
	})
end

local function normalizeQuantity(quantity)
	local numberValue = tonumber(quantity)
	if not numberValue then return nil end
	numberValue = math.floor(numberValue)
	if numberValue <= 0 then return nil end
	return math.min(numberValue, 9999)
end

local function fireFishSold(self, player, payload)
	self.Client.FishSold:Fire(player, payload)
end

local function syncFishTools(player)
	if FishToolManager and FishToolManager.SyncFishTools then
		pcall(function()
			FishToolManager.SyncFishTools(player)
		end)
	end
end

local function removeSellableFish(player, fishId, quantity, instanceIds)
	if type(instanceIds) == "table" and #instanceIds > 0 then
		local unlocked = {}
		local lockedIds = TradeLockService:GetLockedInstanceIds(player, fishId)
		local seen = {}
		for _, instanceId in ipairs(instanceIds) do
			if type(instanceId) == "string" and instanceId ~= "" and not seen[instanceId] and not lockedIds[instanceId] then
				seen[instanceId] = true
				table.insert(unlocked, instanceId)
			end
		end
		if #unlocked <= 0 then
			return {}
		end
		local removed = DataHandler:RemoveFishInstances(player, fishId, unlocked)
		return removed
	end

	quantity = normalizeQuantity(quantity or 1)
	if not quantity then
		return {}
	end

	return DataHandler:RemoveFishWeights(player, fishId, quantity, "lightest", TradeLockService:GetLockedInstanceIds(player, fishId))
end

local function appendSoldFishSummary(soldFish, fishId, countOrRemoved)
	local count = 0
	local earned = 0
	local fishData = FishConfig.Fish[fishId]
	if not fishData then
		return 0
	end

	local basePrice = fishData.Price or 0
	local pricePerKg = fishData.PricePerKg
	local standardWeight = FishWeightConfig.GetStandardWeight(fishId, fishData)

	if type(countOrRemoved) == "table" then
		count = #countOrRemoved
		for _, record in ipairs(countOrRemoved) do
			local w = record.Weight or standardWeight
			if pricePerKg then
				earned = earned + math.floor(w * pricePerKg + 0.5)
			else
				local scale = (standardWeight > 0) and (w / standardWeight) or 1
				earned = earned + math.floor(basePrice * scale + 0.5)
			end
		end
	else
		count = countOrRemoved or 0
		earned = basePrice * count
	end

	if count <= 0 then
		return 0
	end

	table.insert(soldFish, {
		FishId = fishId,
		Name = fishData.Name,
		Count = count,
		Value = earned,
	})
	return earned
end

function FishermanShopService:GetFishInventory(player)
	local data = DataHandler:GetData(player)
	if not data then return nil end

	local fishInventory = data.FishInventory or {}
	local fishWeights = data.FishWeights or {}
	local fishList, totalValue = FishInventorySerializer.BuildFishList(
		fishInventory,
		fishWeights,
		FishConfig,
		FishWeightConfig,
		{
			IncludeInstances = true,
			InstanceIds = data.FishInstanceIds or {},
		}
	)

	return {
		FishList = fishList,
		TotalValue = totalValue,
		Money = data.Money or 0,
	}
end

function FishermanShopService:GetDiscoveredFish(player)
	local data = DataHandler:GetData(player)
	if not data then return nil end

	local discoveredFish = data.DiscoveredFish or {}
	local fishInventory = data.FishInventory or {}
	local allFish = {}
	local syncedNewDiscoveries = false

	for fishId, fishData in pairs(FishConfig.Fish or {}) do
		local inInventory = (fishInventory[fishId] or 0) > 0
		local isDiscovered = discoveredFish[fishId] == true or inInventory
		if inInventory and discoveredFish[fishId] ~= true then
			discoveredFish[fishId] = true
			syncedNewDiscoveries = true
		end

		table.insert(allFish, {
			FishId = fishId,
			Name = fishData.Name,
			Rarity = fishData.Rarity,
			Price = isDiscovered and (fishData.Price or 0) or nil,
			ImageID = fishData.ImageID,
			ModelId = fishData.ModelId,
			IsDiscovered = isDiscovered,
			FishPower = fishData.FishPower or 0,
		})
	end

	if syncedNewDiscoveries then
		DataHandler:Set(player, "DiscoveredFish", discoveredFish)
	end

	local rarityOrder = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7, Monster = 8 }
	table.sort(allFish, function(a, b)
		local orderA = rarityOrder[a.Rarity] or 0
		local orderB = rarityOrder[b.Rarity] or 0
		if orderA == orderB then
			return tostring(a.Name) < tostring(b.Name)
		end
		return orderA < orderB
	end)

	local discoveredCount = 0
	for _, discovered in pairs(discoveredFish) do
		if discovered == true then discoveredCount += 1 end
	end

	local totalFishCount = 0
	for _ in pairs(FishConfig.Fish or {}) do
		totalFishCount += 1
	end

	return {
		AllFish = allFish,
		DiscoveredCount = discoveredCount,
		TotalCount = totalFishCount,
	}
end

function FishermanShopService:SellFish(player, fishId, quantity, instanceId)
	if type(fishId) ~= "string" or not FishConfig.Fish[fishId] then return false end
	local requestedInstanceId = type(instanceId) == "string" and instanceId ~= "" and instanceId or nil

	local fishData = FishConfig.Fish[fishId]
	local removed = requestedInstanceId and removeSellableFish(player, fishId, nil, { requestedInstanceId }) or removeSellableFish(player, fishId, quantity)
	local sellCount = #removed
	if sellCount <= 0 then
		sendNotification(player, "You don't have this fish or it is locked in a trade!", "error")
		return false
	end

	local basePrice = fishData.Price or 0
	local pricePerKg = fishData.PricePerKg
	local standardWeight = FishWeightConfig.GetStandardWeight(fishId, fishData)
	local earned = 0
	for _, record in ipairs(removed) do
		local w = record.Weight or standardWeight
		if pricePerKg then
			earned = earned + math.floor(w * pricePerKg + 0.5)
		else
			local scale = (standardWeight > 0) and (w / standardWeight) or 1
			earned = earned + math.floor(basePrice * scale + 0.5)
		end
	end

	DataHandler:Increment(player, "Money", earned)
	DataHandler:SavePlayer(player)
	syncFishTools(player)

	local payload = {
		FishId = fishId,
		Quantity = sellCount,
		Earned = earned,
		NewMoney = DataHandler:Get(player, "Money") or 0,
	}
	fireFishSold(self, player, payload)
	sendNotification(player, string.format("Sold %dx %s for $%d!", sellCount, fishData.Name or fishId, earned), "success")
	return true
end

function FishermanShopService:SellAllFish(player)
	local data = DataHandler:GetData(player)
	if not data then return false end

	local fishInventory = data.FishInventory or {}
	local totalValue = 0
	local totalCount = 0

	for fishId, count in pairs(fishInventory) do
		local removed = removeSellableFish(player, fishId, count)
		local soldCount = #removed
		if soldCount > 0 then
			totalValue += appendSoldFishSummary({}, fishId, removed)
			totalCount += soldCount
		end
	end

	if totalCount <= 0 then
		sendNotification(player, "No fish to sell!", "warning")
		return false
	end

	DataHandler:Increment(player, "Money", totalValue)
	DataHandler:SavePlayer(player)
	syncFishTools(player)

	local payload = {
		FishId = "ALL",
		Quantity = totalCount,
		Earned = totalValue,
		NewMoney = DataHandler:Get(player, "Money") or 0,
	}
	fireFishSold(self, player, payload)
	sendNotification(player, string.format("Sold %d fish for $%d!", totalCount, totalValue), "success")
	return true
end

function FishermanShopService:SellSelectedFish(player, selectedFish)
	if type(selectedFish) ~= "table" then return false end
	local totalValue = 0
	local totalCount = 0
	local soldFish = {}

	if #selectedFish > 0 then
		local grouped = {}
		for _, entry in ipairs(selectedFish) do
			if type(entry) == "table" and type(entry.FishId) == "string" and FishConfig.Fish[entry.FishId] then
				local group = grouped[entry.FishId]
				if not group then
					group = { InstanceIds = {}, Quantity = 0 }
					grouped[entry.FishId] = group
				end
				if type(entry.InstanceId) == "string" and entry.InstanceId ~= "" then
					table.insert(group.InstanceIds, entry.InstanceId)
				else
					group.Quantity += normalizeQuantity(entry.Count or entry.Quantity or 1) or 0
				end
			end
		end

		for fishId, request in pairs(grouped) do
			local removed = {}
			if #request.InstanceIds > 0 then
				for _, record in ipairs(removeSellableFish(player, fishId, nil, request.InstanceIds)) do
					table.insert(removed, record)
				end
			end
			if request.Quantity > 0 then
				for _, record in ipairs(removeSellableFish(player, fishId, request.Quantity)) do
					table.insert(removed, record)
				end
			end
			local soldCount = #removed
			if soldCount > 0 then
				totalValue += appendSoldFishSummary(soldFish, fishId, removed)
				totalCount += soldCount
			end
		end
	else
		for fishId, quantity in pairs(selectedFish) do
			if type(fishId) == "string" and FishConfig.Fish[fishId] then
				local removed = removeSellableFish(player, fishId, quantity)
				local soldCount = #removed
				if soldCount > 0 then
					totalValue += appendSoldFishSummary(soldFish, fishId, removed)
					totalCount += soldCount
				end
			end
		end
	end

	if totalCount <= 0 then
		sendNotification(player, "No valid fish to sell!", "warning")
		return false
	end

	DataHandler:Increment(player, "Money", totalValue)
	DataHandler:SavePlayer(player)
	syncFishTools(player)

	local payload = {
		FishId = "SELECTED",
		Quantity = totalCount,
		Earned = totalValue,
		NewMoney = DataHandler:Get(player, "Money") or 0,
		SoldFish = soldFish,
	}
	fireFishSold(self, player, payload)
	sendNotification(player, string.format("Sold %d fish for $%d!", totalCount, totalValue), "success")
	return true
end

function FishermanShopService.Client:GetFishInventory(player)
	return FishermanShopService:GetFishInventory(player)
end

function FishermanShopService.Client:GetDiscoveredFish(player)
	return FishermanShopService:GetDiscoveredFish(player)
end

function FishermanShopService.Client:SellFish(player, fishId, quantity)
	if not checkSellRate(player) then return false end
	-- SECURITY: Physicality pillar — validasi jarak ke Fisherman NPC
	if not isPlayerNearFisherman(player) then
		sendNotification(player, "You are too far from the Fisherman!", "error")
		return false
	end
	return FishermanShopService:SellFish(player, fishId, quantity)
end

function FishermanShopService.Client:SellAllFish(player)
	if not checkSellRate(player) then return false end
	if not isPlayerNearFisherman(player) then
		sendNotification(player, "You are too far from the Fisherman!", "error")
		return false
	end
	return FishermanShopService:SellAllFish(player)
end

function FishermanShopService.Client:SellSelectedFish(player, selectedFish)
	if not checkSellRate(player) then return false end
	if not isPlayerNearFisherman(player) then
		sendNotification(player, "You are too far from the Fisherman!", "error")
		return false
	end
	return FishermanShopService:SellSelectedFish(player, selectedFish)
end

function FishermanShopService:KnitInit()
	-- Cache posisi Fisherman NPC saat init
	fishermanPositionCache = findFishermanPosition()
	if not fishermanPositionCache then
		__warn("[FISHERMAN SHOP SERVICE] WARNING: FishermanShop NPC not found in workspace. Proximity check disabled (graceful degradation).")
	end
end

function FishermanShopService:KnitStart()
	local Players = game:GetService("Players")
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		sellRateLimits[player.UserId] = nil
	end))
	print("[FISHERMAN SHOP SERVICE] Started")
end

function FishermanShopService:Destroy()
	self._trove:Destroy()
end

return FishermanShopService