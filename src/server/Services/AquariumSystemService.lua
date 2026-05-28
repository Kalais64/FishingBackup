-- AQUARIUM SYSTEM SERVICE
-- Replaces: AquariumSystemServer.server.lua (1448 lines)
-- Note: Housing plot assignment + Aquarium CRUD + server-side fish spawning
-- Place-guarded: Only runs on Fishing Village (workspace.Base exists)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MemoryStoreService = game:GetService("MemoryStoreService")
local HttpService = game:GetService("HttpService")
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

-- Place guard
local _baseFolder = workspace:FindFirstChild("Base")
if not _baseFolder then
	local stub = Knit.CreateService({ Name = "AquariumSystemService", Client = {} })
	function stub:KnitInit() end; function stub:KnitStart() end
	return stub
end

local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))
local TradeLockService = require(script.Parent.Parent:WaitForChild("TradeLockService"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))
local FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager"))
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
local FishInventorySerializer = require(RS:WaitForChild("Modules"):WaitForChild("FishInventorySerializer"))
local AquariumConfig = require(RS:WaitForChild("Modules"):WaitForChild("AquariumConfig"))
local SeaLobbyConfig = require(RS:WaitForChild("Modules"):WaitForChild("SeaLobbyConfig"))
local SpatialRules = require(RS:WaitForChild("Modules"):WaitForChild("SpatialRules"))

local AquariumSystemService = Knit.CreateService({
	Name = "AquariumSystemService",
	Client = {
		AquariumUpdated = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local activePlots = {}; local plotsList = {}; local playerPlotMap = {}; local userIdPlotMap = {}
local rateLimitTracker = {}; local RATE_LIMIT_COOLDOWN = 0.5
local placeholderCache = {}

local function checkRateLimit(player, action, customInterval)
	if not rateLimitTracker[player] then rateLimitTracker[player] = {} end
	local interval = customInterval or RATE_LIMIT_COOLDOWN
	local now = tick(); local last = rateLimitTracker[player][action] or 0
	if now-last < interval then return false end
	rateLimitTracker[player][action] = now; return true
end

local function findAquariumPart(baseModel)
	for _, name in ipairs(AquariumConfig.AquariumSearchNames) do local f = baseModel:FindFirstChild(name, true); if f then return f end end
	for _, d in ipairs(baseModel:GetDescendants()) do if d.Name:lower():find("aquarium") then return d end end
	return baseModel
end

local function initializePlots()
	local bf = workspace:FindFirstChild(AquariumConfig.BaseFolderName); if not bf then 
		__warn("[AQUARIUM] initializePlots: Base folder '" .. tostring(AquariumConfig.BaseFolderName) .. "' not found in workspace!")
		return 
	end
	local bases = {}; for _, c in ipairs(bf:GetChildren()) do if c:IsA("Model") then table.insert(bases, c) end end
	table.sort(bases, function(a,b) local pa,pb = a:GetPivot().Position, b:GetPivot().Position; if math.abs(pa.X-pb.X)>1 then return pa.X<pb.X end; return pa.Z<pb.Z end)
	for i, m in ipairs(bases) do
		local pid = "Plot_"..i; m:SetAttribute("PlotId", pid); m:SetAttribute("PlotIndex", i); m:SetAttribute("OwnerUserId", 0); m:SetAttribute("OwnerName", "")
		table.insert(plotsList, {Model=m, PlotId=pid, Index=i, AquariumPart=findAquariumPart(m)})
	end
	__warn("[AQUARIUM] Loaded " .. tostring(#plotsList) .. " plots into plotsList.")
end

local function assignPlot(player)
	if playerPlotMap[player] then return playerPlotMap[player] end

	-- Wait for player data to load first, otherwise we can't save the PlotId in their profile!
	local data
	for _ = 1, 30 do
		if not player.Parent then return nil end
		data = DataHandler:GetData(player)
		if data then break end
		task.wait(0.2)
	end
	if not data then
		__warn("[AQUARIUM] Gagal memuat data untuk " .. player.Name .. " sebelum alokasi plot.")
		return nil
	end

	for _, pd in ipairs(plotsList) do
		if not activePlots[pd.Model] then
			activePlots[pd.Model]=player.UserId; playerPlotMap[player]=pd; userIdPlotMap[player.UserId]=pd
			pd.Model:SetAttribute("OwnerUserId", player.UserId); pd.Model:SetAttribute("OwnerName", player.Name)
			DataHandler:Set(player, "HousingPlotId", pd.PlotId); DataHandler:SavePlayer(player)
			return pd
		end
	end
	return nil
end

local function releasePlot(player)
	local pd = playerPlotMap[player]; if not pd then return end
	activePlots[pd.Model]=nil; playerPlotMap[player]=nil; userIdPlotMap[player.UserId]=nil
	pd.Model:SetAttribute("OwnerUserId", 0); pd.Model:SetAttribute("OwnerName", "")
	rateLimitTracker[player] = nil
end

local function sendNotification(player, message, notificationType)
	NotificationServer:Send(player, { Message = message, Type = notificationType or "info", Duration = 3 })
end

local AQUARIUM_INTERACT_DISTANCE = 130

-- Mendapatkan seluruh posisi Proximity Prompt untuk plot tertentu
local function getProximityPromptPositions(pd)
	local positions = {}
	
	-- 1. Cari di dalam plotFolder di BaseFishSpawn (Tempat Proximity Prompt utama disetting)
	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
	local plotFolder = baseFishSpawn and baseFishSpawn:FindFirstChild(pd.PlotId)
	if plotFolder then
		for _, child in ipairs(plotFolder:GetDescendants()) do
			if child:IsA("BasePart") then
				local hasPrompt = child:FindFirstChildOfClass("ProximityPrompt") ~= nil
				local isPromptName = child.Name:lower():find("proximity") or child.Name:lower():find("prompt")
				if hasPrompt or isPromptName then
					table.insert(positions, child.Position)
				end
			end
		end
	end
	
	-- 2. Cari di dalam model Base di workspace (Jika diletakkan di sana)
	if pd.Model then
		for _, child in ipairs(pd.Model:GetDescendants()) do
			if child:IsA("BasePart") then
				local hasPrompt = child:FindFirstChildOfClass("ProximityPrompt") ~= nil
				local isPromptName = child.Name:lower():find("proximity") or child.Name:lower():find("prompt")
				if hasPrompt or isPromptName then
					table.insert(positions, child.Position)
				end
			end
		end
	end
	
	-- 3. Masukkan AquariumPart sebagai opsi tambahan
	if pd.AquariumPart then
		if pd.AquariumPart:IsA("BasePart") then
			table.insert(positions, pd.AquariumPart.Position)
		elseif pd.AquariumPart:IsA("Model") then
			table.insert(positions, pd.AquariumPart:GetPivot().Position)
		end
	end
	
	return positions
end

-- Validasi jarak pemain ke plot aquarium mereka (berdasarkan Proximity Prompt terdekat)
local function isPlayerNearPlot(player, pd)
	if not pd then 
		__warn("[AQUARIUM] isPlayerNearPlot: pd is nil for player " .. tostring(player.Name))
		return false 
	end
	
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then 
		__warn("[AQUARIUM] isPlayerNearPlot: HumanoidRootPart not found for player " .. tostring(player.Name))
		return false 
	end
	
	local candidates = getProximityPromptPositions(pd)
	
	if #candidates > 0 then
		local minDistance = math.huge
		local nearestPos = nil
		
		for _, pos in ipairs(candidates) do
			local dist = SpatialRules.GetDistance(hrp.Position, pos)
			if dist < minDistance then
				minDistance = dist
				nearestPos = pos
			end
		end
		
		local isNear = minDistance <= AQUARIUM_INTERACT_DISTANCE
		if not isNear then
			__warn(string.format("[AQUARIUM] Pemain %s terlalu jauh dari Proximity Prompt terdekat (Jarak: %.1f studs, Batas: %d)", player.Name, minDistance, AQUARIUM_INTERACT_DISTANCE))
		end
		return isNear
	end
	
	-- Fallback jika tidak menemukan part proximity sama sekali di workspace
	if pd.Model then
		local plotPos = pd.Model:GetPivot().Position
		local distance = SpatialRules.GetDistance(hrp.Position, plotPos)
		local isNear = distance <= AQUARIUM_INTERACT_DISTANCE
		if not isNear then
			__warn(string.format("[AQUARIUM] Pemain %s terlalu jauh dari fallback Model Pivot (Jarak: %.1f studs, Batas: %d)", player.Name, distance, AQUARIUM_INTERACT_DISTANCE))
		end
		return isNear
	end
	
	__warn("[AQUARIUM] isPlayerNearPlot: Tidak dapat menemukan posisi valid untuk plot " .. tostring(pd.PlotId) .. ", mengizinkan akses.")
	return true
end

local function getTotalFishInAquarium(aquariumInventory)
	local total = 0
	for _, count in pairs(aquariumInventory or {}) do
		total += math.max(0, math.floor(tonumber(count) or 0))
	end
	return total
end

local function getAquariumMaxSlots(data)
	local maxSlots = tonumber(data.AquariumMaxSlots)
	if maxSlots and maxSlots > 0 then return maxSlots end
	return AquariumConfig.GetMaxSlots(data.AquariumUpgradeLevel or 0)
end

local function buildSerializedFishList(inventory, weights, instanceIds, options)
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

local function getFishModelsFolder()
	local ServerStorage = game:GetService("ServerStorage")
	local ServerAssets = ServerStorage:FindFirstChild("ServerAssets")
	return ServerAssets and ServerAssets:FindFirstChild("FishModels")
		or RS:FindFirstChild("FishModels")
		or (RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("FishModels"))
		or (RS:FindFirstChild("Assets") and RS.Assets:FindFirstChild("FishModels"))
		or workspace:FindFirstChild("FishModels")
end

local function findFishTemplate(fishId)
	local folder = getFishModelsFolder()
	if not folder then return nil end
	local fishData = FishConfig.Fish[fishId]
	local names = {}
	local seenNames = {}
	local function addName(value)
		if value == nil then return end
		local name = tostring(value)
		if name == "" or seenNames[name] then return end
		seenNames[name] = true
		table.insert(names, name)
	end

	addName(fishId)
	if type(fishId) == "string" then
		addName(fishId:gsub("_", " "))
	end
	if fishData and fishData.Name then addName(fishData.Name) end
	if #names == 0 then return nil end

	local function search(container)
		for _, name in ipairs(names) do
			local found = container:FindFirstChild(name)
			if found then return found end
		end
		local lowerIds = {}
		for _, name in ipairs(names) do lowerIds[name:lower()] = true end
		for _, child in ipairs(container:GetChildren()) do
			if lowerIds[child.Name:lower()] then return child end
		end
		return nil
	end

	local direct = search(folder)
	if direct then return direct end
	for _, child in ipairs(folder:GetChildren()) do
		if child:IsA("Folder") or child:IsA("Model") then
			local found = search(child)
			if found then return found end
		end
	end
	return nil
end

local function getPlaceholderTemplate(rarity)
	rarity = rarity or "Common"
	if placeholderCache[rarity] then return placeholderCache[rarity] end
	local colors = AquariumConfig.Colors or {}
	local model = Instance.new("Model")
	model.Name = "Placeholder_" .. rarity
	local body = Instance.new("Part")
	body.Name = "Body"
	body.Shape = Enum.PartType.Ball
	body.Size = Vector3.new(2, 1.2, 1.2)
	body.Color = colors[rarity] or colors.Common or Color3.fromRGB(180, 200, 210)
	body.Material = Enum.Material.SmoothPlastic
	body.Anchored = true
	body.CanCollide = false
	body.Parent = model
	model.PrimaryPart = body
	placeholderCache[rarity] = model
	return model
end

local function getPlotFishFolder(plotId)
	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
	return baseFishSpawn and baseFishSpawn:FindFirstChild(plotId) or nil
end

local function clearPlotFishModels(plotId)
	local plotFolder = getPlotFishFolder(plotId)
	if not plotFolder then return end
	for _, child in ipairs(plotFolder:GetChildren()) do
		if child:IsA("Model") and child.Name:sub(1, 13) == "AquariumFish_" then
			child:Destroy()
		end
	end
end

local function wrapAsModel(template, name)
	local clone = template:Clone()
	if clone:IsA("Model") then
		clone.Name = name
		return clone
	end
	if clone:IsA("BasePart") then
		local model = Instance.new("Model")
		model.Name = name
		clone.Anchored = true
		clone.CanCollide = false
		clone.Parent = model
		model.PrimaryPart = clone
		return model
	end
	clone:Destroy()
	return nil
end

local function spawnPlotFishModels(player, plotData)
	if not plotData then return end
	local plotFolder = getPlotFishFolder(plotData.PlotId)
	if not plotFolder then return end
	clearPlotFishModels(plotData.PlotId)

	local boundingBox = plotFolder:FindFirstChild("AquariumBoundingBox")
	local aquariumCF = boundingBox and boundingBox.CFrame or CFrame.new(plotData.Model:GetPivot().Position)
	local aquariumSize = boundingBox and boundingBox.Size or Vector3.new(80, 30, 80)
	plotFolder:SetAttribute("AquariumCF", aquariumCF)
	plotFolder:SetAttribute("AquariumSize", aquariumSize)

	local data = DataHandler:GetData(player)
	if not data then return end
	local aquariumInventory = data.AquariumInventory or {}
	local aquariumWeights = data.AquariumFishWeights or {}
	local maxVisible = AquariumConfig.MaxVisibleFish or 20
	local padding = AquariumConfig.SwimBoundsPadding or 1.5
	local halfSize = Vector3.new(
		math.max((aquariumSize.X / 2) - padding, 0.5),
		math.max((aquariumSize.Y / 2) - padding, 0.5),
		math.max((aquariumSize.Z / 2) - padding, 0.5)
	)

	local spawned = 0
	for fishId, count in pairs(aquariumInventory) do
		if spawned >= maxVisible then break end
		local fishData = FishConfig.Fish[fishId]
		if fishData then
			local rarity = fishData.Rarity or "Common"
			local template = findFishTemplate(fishId) or getPlaceholderTemplate(rarity)
			local spawnCount = math.min(math.max(0, math.floor(tonumber(count) or 0)), maxVisible - spawned)
			for index = 1, spawnCount do
				local model = wrapAsModel(template, "AquariumFish_" .. fishId .. "_" .. tostring(index))
				if model then
					for _, descendant in ipairs(model:GetDescendants()) do
						if descendant:IsA("BasePart") then
							descendant.Anchored = true
							descendant.CanCollide = false
						end
					end

					local ok, extents = pcall(function() return model:GetExtentsSize() end)
					local maxSize = AquariumConfig.FishMaxSize or 4
					if ok and extents then
						local maxDim = math.max(extents.X, extents.Y, extents.Z)
						if maxDim > maxSize then
							pcall(function() model:ScaleTo(maxSize / maxDim) end)
						end
					end

					local randomOffset = Vector3.new(
						(math.random() * 2 - 1) * halfSize.X,
						(math.random() * 2 - 1) * halfSize.Y * 0.6,
						(math.random() * 2 - 1) * halfSize.Z
					)
					model:PivotTo(aquariumCF * CFrame.new(randomOffset))
					model:SetAttribute("FishId", fishId)
					model:SetAttribute("Rarity", rarity)
					model:SetAttribute("FishWeight", aquariumWeights[fishId] and aquariumWeights[fishId][index] or FishWeightConfig.GetStandardWeight(fishId, fishData))
					model.Parent = plotFolder
					spawned += 1
				end
			end
		end
	end
end

local function getAquariumBroadcastData(player, plotData)
	local data = DataHandler:GetData(player)
	if not data then return nil end
	local aquariumInventory = data.AquariumInventory or {}
	local aquariumWeights = data.AquariumFishWeights or {}
	local aquariumList = buildSerializedFishList(aquariumInventory, aquariumWeights, data.AquariumFishInstanceIds or {})
	return {
		PlotId = plotData.PlotId,
		OwnerUserId = player.UserId,
		OwnerName = player.Name,
		AquariumInventory = aquariumList,
		AquariumMaxSlots = getAquariumMaxSlots(data),
		AquariumUpgradeLevel = data.AquariumUpgradeLevel or 0,
		TotalFish = getTotalFishInAquarium(aquariumInventory),
	}
end

local function broadcastAquariumUpdate(player, plotData)
	if not plotData then return end
	spawnPlotFishModels(player, plotData)
	local payload = getAquariumBroadcastData(player, plotData)
	if payload then
		AquariumSystemService.Client.AquariumUpdated:FireAll(plotData.PlotId, payload)
	end
end

function AquariumSystemService.Client:GetAquariumData(player)
	local pd = playerPlotMap[player]; if not pd then pd = assignPlot(player) end; if not pd then return nil end
	local data = DataHandler:GetData(player); if not data then return nil end

	local fishInventory = data.FishInventory or {}
	local aquariumInventory = data.AquariumInventory or {}
	local fishWeights = data.FishWeights or {}
	local aquariumWeights = data.AquariumFishWeights or {}
	local inventoryList = buildSerializedFishList(fishInventory, fishWeights, data.FishInstanceIds or {}, { ExcludeRarity = "Monster" })
	local aquariumList = buildSerializedFishList(aquariumInventory, aquariumWeights, data.AquariumFishInstanceIds or {})

	return {
		FishInventory = inventoryList,
		AquariumInventory = aquariumList,
		AquariumMaxSlots = getAquariumMaxSlots(data),
		AquariumUpgradeLevel = data.AquariumUpgradeLevel or 0,
		TotalFishInAquarium = getTotalFishInAquarium(aquariumInventory),
		PlotId = pd.PlotId,
		Money = data.Money or 0,
	}
end

function AquariumSystemService.Client:IsAdminCheck(player) return ServerAdminConfig:IsAdmin(player) end

function AquariumSystemService.Client:AddFishToAquarium(player, fishId, quantity, instanceId)
	if not checkRateLimit(player, "add") then return end
	if type(fishId) ~= "string" then return end
	if type(instanceId) ~= "string" or instanceId == "" then instanceId = nil end
	local pd = playerPlotMap[player]
	if not pd then 
		pd = assignPlot(player) 
	end
	if not pd then 
		__warn("[AQUARIUM] AddFishToAquarium gagal: Gagal menetapkan plot untuk pemain " .. tostring(player.Name))
		sendNotification(player, "Failed to load plot data. Please rejoin or try again!", "error")
		return 
	end
	if not isPlayerNearPlot(player, pd) then
		sendNotification(player, "You must be near your plot to edit your aquarium!", "error")
		return
	end
	local data = DataHandler:GetData(player); if not data then return end
	local fishData = FishConfig.Fish[fishId]
	if not fishData then return end
	if fishData.Rarity == "Monster" then sendNotification(player, "Monster fish must be placed in the Monster Showcase!", "warning"); return end

	local availableSlots = getAquariumMaxSlots(data) - getTotalFishInAquarium(data.AquariumInventory)
	if availableSlots <= 0 then sendNotification(player, "Aquarium is full! Upgrade for more slots.", "warning"); return end

	local removed = {}
	if instanceId then
		if not DataHandler:GetFishInstance(player, fishId, instanceId) then
			sendNotification(player, "You don't have this fish!", "error")
			return
		end
		if TradeLockService:IsFishInstanceLocked(player, fishId, instanceId) then
			sendNotification(player, "This fish is locked in a trade!", "error")
			return
		end
		removed = DataHandler:RemoveFishInstances(player, fishId, { instanceId })
	else
		quantity = math.max(1, math.floor(tonumber(quantity) or 1))
		local currentCount = (data.FishInventory or {})[fishId] or 0
		local lockedCount = TradeLockService:GetLockedCount(player, fishId)
		local availableCount = math.max(0, currentCount - lockedCount)
		quantity = math.min(quantity, availableCount, availableSlots)
		if quantity <= 0 then
			sendNotification(player, currentCount > 0 and "This fish is locked in a trade!" or "You don't have this fish!", "error")
			return
		end
		removed = DataHandler:RemoveFishWeights(player, fishId, quantity, "heaviest", TradeLockService:GetLockedInstanceIds(player, fishId))
	end
	if #removed <= 0 then sendNotification(player, "This fish is locked in a trade!", "error"); return end
	DataHandler:PushAquariumFishWeights(player, fishId, removed)
	DataHandler:SavePlayer(player)
	if FishToolManager and FishToolManager.SyncFishTools then pcall(function() FishToolManager.SyncFishTools(player) end) end

	sendNotification(player, string.format("Added %dx %s to Aquarium!", #removed, fishData.Name or fishId), "success")
	broadcastAquariumUpdate(player, pd)
end

function AquariumSystemService.Client:RemoveFishFromAquarium(player, fishId, quantity, instanceId)
	if not checkRateLimit(player, "remove") then return end
	if type(fishId) ~= "string" then return end
	if type(instanceId) ~= "string" or instanceId == "" then instanceId = nil end
	local pd = playerPlotMap[player]
	if not pd then 
		__warn("[AQUARIUM] RemoveFishFromAquarium gagal: Tidak ada plot yang terdaftar untuk pemain " .. tostring(player.Name))
		sendNotification(player, "Failed to load plot data. Please rejoin or try again!", "error")
		return 
	end
	if not isPlayerNearPlot(player, pd) then
		sendNotification(player, "You must be near your plot to edit your aquarium!", "error")
		return
	end
	local data = DataHandler:GetData(player); if not data then return end
	local fishData = FishConfig.Fish[fishId]
	if not fishData then return end

	local removed = {}
	if instanceId then
		removed = DataHandler:RemoveAquariumFishInstances(player, fishId, { instanceId })
	else
		quantity = math.max(1, math.floor(tonumber(quantity) or 1))
		local currentCount = (data.AquariumInventory or {})[fishId] or 0
		quantity = math.min(quantity, currentCount)
		if quantity <= 0 then sendNotification(player, "This fish is not in the aquarium!", "error"); return end
		removed = DataHandler:RemoveAquariumFishWeights(player, fishId, quantity, "heaviest")
	end
	if #removed <= 0 then sendNotification(player, "This fish is not in the aquarium!", "error"); return end
	DataHandler:PushFishWeights(player, fishId, removed)
	DataHandler:SavePlayer(player)
	if FishToolManager and FishToolManager.SyncFishTools then pcall(function() FishToolManager.SyncFishTools(player) end) end

	sendNotification(player, string.format("Removed %dx %s from Aquarium", #removed, fishData.Name or fishId), "info")
	broadcastAquariumUpdate(player, pd)
end

function AquariumSystemService.Client:UpgradeAquarium(player)
	if not checkRateLimit(player, "upgrade") then return end
	local pd = playerPlotMap[player]; if not pd then pd = assignPlot(player) end
	if pd and not isPlayerNearPlot(player, pd) then
		sendNotification(player, "You must be near your plot to upgrade your aquarium!", "error")
		return
	end
	local data = DataHandler:GetData(player); if not data then return end
	local currentLevel = data.AquariumUpgradeLevel or 0
	local nextTier = AquariumConfig.GetNextUpgradeTier(currentLevel); if not nextTier then sendNotification(player, "Aquarium is already at max level!", "info"); return end
	local cost = nextTier.Cost or 0
	local money = data.Money or 0; if money < cost then NotificationServer:Send(player, {Message="Not enough money!", Type="error", Duration=3}); return end
	DataHandler:Increment(player, "Money", -cost); DataHandler:Set(player, "AquariumUpgradeLevel", nextTier.Level); DataHandler:Set(player, "AquariumMaxSlots", nextTier.MaxSlots); DataHandler:SavePlayer(player)
	NotificationServer:Send(player, {Message=string.format("Aquarium upgraded to Level %d!", nextTier.Level), Type="success", Duration=5})
	local pd = playerPlotMap[player]
	if pd then broadcastAquariumUpdate(player, pd) end
end

function AquariumSystemService.Client:GetPlotAquariumData(player, plotId)
	for _, pd in ipairs(plotsList) do
		if pd.PlotId == plotId then
			local uid = activePlots[pd.Model]; if not uid then return nil end
			local p = Players:GetPlayerByUserId(uid); if not p then return nil end
			local data = DataHandler:GetData(p); if not data then return nil end
			return getAquariumBroadcastData(p, pd)
		end
	end
	return nil
end

function AquariumSystemService.Client:GetAllPlotsData(player)
	if not checkRateLimit(player, "getAllPlots", 5) then return {} end
	local result = {}
	for _, pd in ipairs(plotsList) do
		local uid = activePlots[pd.Model]
		if uid then
			local owner = Players:GetPlayerByUserId(uid)
			if owner then
				spawnPlotFishModels(owner, pd)
				table.insert(result, getAquariumBroadcastData(owner, pd))
			end
		end
	end
	return result
end

function AquariumSystemService.Client:AdminTransferPlot(player, plotId)
	if not ServerAdminConfig:IsAdmin(player) then return { Success = false, Message = "Access denied" } end
	if type(plotId) ~= "string" then return { Success = false, Message = "Invalid plot" } end
	return { Success = true, PlotId = plotId }
end

function AquariumSystemService:KnitInit() initializePlots() end

function AquariumSystemService:KnitStart()
	self._trove:Add(Players.PlayerAdded:Connect(function(p) task.spawn(assignPlot, p) end))
	self._trove:Add(Players.PlayerRemoving:Connect(function(p)
		local pd = playerPlotMap[p]
		if pd then
			clearPlotFishModels(pd.PlotId)
			self.Client.AquariumUpdated:FireAll(pd.PlotId, nil)
		end
		releasePlot(p)
	end))
	for _, p in ipairs(Players:GetPlayers()) do task.defer(function() assignPlot(p) end) end
	print("[AQUARIUM SYSTEM SERVICE] Started")
end

function AquariumSystemService:Destroy() self._trove:Destroy() end
return AquariumSystemService
