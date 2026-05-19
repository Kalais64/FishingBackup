local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))

local Bridge = {}

local bossDebugBridgeEnabled = false
do
	local modules = ReplicatedStorage:WaitForChild("Modules", 5)
	local configModule = modules and modules:FindFirstChild("BossFishConfig")
	if configModule then
		local ok, config = pcall(require, configModule)
		bossDebugBridgeEnabled = ok and type(config) == "table" and config.DebugMode == true
	end
end

local folderCache = {}
local remoteCache = {}
local wrappers = setmetatable({}, { __mode = "k" })
local unpackValues = table.unpack or unpack

local function entry(serviceName, memberType, methodName, signalName)
	return {
		Service = serviceName,
		Type = memberType,
		Method = methodName,
		Signal = signalName,
	}
end

local folderEntries = {
	RodShopRemotes = {
		GetShopData = entry("RodShopService", "function", "GetShopData"),
		GetOwnedItems = entry("RodShopService", "function", "GetOwnedItems"),
		BuyRod = entry("RodShopService", "event", "BuyRod"),
		BuyFloater = entry("RodShopService", "event", "BuyFloater"),
		EquipRod = entry("RodShopService", "event", "EquipRod"),
		UnequipRod = entry("RodShopService", "event", "UnequipRod"),
		EquipFloater = entry("RodShopService", "event", "EquipFloater"),
		UnequipFloater = entry("RodShopService", "event", "UnequipFloater"),
		ShopUpdated = entry("RodShopService", "event", nil, "ShopUpdated"),
		EquipmentChanged = entry("RodShopService", "event", nil, "EquipmentChanged"),
	},

	FishermanShopRemotes = {
		GetFishInventory = entry("FishermanShopService", "function", "GetFishInventory"),
		GetDiscoveredFish = entry("FishermanShopService", "function", "GetDiscoveredFish"),
		SellFish = entry("FishermanShopService", "event", "SellFish"),
		SellAllFish = entry("FishermanShopService", "event", "SellAllFish"),
		SellSelectedFish = entry("FishermanShopService", "event", "SellSelectedFish"),
		FishSold = entry("FishermanShopService", "event", nil, "FishSold"),
	},

	InventoryRemotes = {
		GetInventory = entry("InventoryService", "function", "GetInventory"),
		EquipAura = entry("InventoryService", "event", "EquipAura"),
		UnequipAura = entry("InventoryService", "event", "UnequipAura"),
		EquipTool = entry("InventoryService", "event", "EquipTool"),
		UnequipTool = entry("InventoryService", "event", "UnequipTool"),
		InventoryUpdated = entry("InventoryService", "event", nil, "InventoryUpdated"),
	},

	ShopRemotes = {
		GetShopData = entry("ShopService", "function", "GetShopData"),
		GetTargetTitle = entry("TitleService", "function", "GetTitle"),
		PurchaseItem = entry("ShopService", "event", "PurchaseItem"),
		PurchaseGamepass = entry("ShopService", "event", "PurchaseGamepass"),
		PurchaseMoneyPack = entry("ShopService", "event", "PurchaseMoneyPack"),
		UpdatePlayerData = entry("ShopService", "event", nil, "PlayerDataUpdated"),
	},

	RewardRemotes = {
		GetRewardData = entry("RewardService", "function", "GetRewardData"),
		ClaimDaily = entry("RewardService", "function", "ClaimDaily"),
		ClaimTime = entry("RewardService", "function", "ClaimTime"),
	},

	MusicRemotes = {
		GetFavorites = entry("MusicService", "function", "GetFavorites"),
		ToggleFavorite = entry("MusicService", "event", "ToggleFavorite"),
		FavoriteToggled = entry("MusicService", "event", nil, "FavoriteToggled"),
	},

	MonsterAquariumRemotes = {
		GetMonsterAquariumData = entry("MonsterAquariumService", "function", "GetMonsterAquariumData"),
		AddMonsterFish = entry("MonsterAquariumService", "event", "AddMonsterFish"),
		RemoveMonsterFish = entry("MonsterAquariumService", "event", "RemoveMonsterFish"),
		MonsterAquariumUpdated = entry("MonsterAquariumService", "event", nil, "MonsterAquariumUpdated"),
	},

	BoatRemotes = {
		GetBoatData = entry("BoatSpawnService", "function", "GetBoatData"),
		PurchaseBoat = entry("BoatSpawnService", "event", "PurchaseBoat"),
		SpawnBoat = entry("BoatSpawnService", "event", "SpawnBoat"),
		DespawnBoat = entry("BoatSpawnService", "event", "DespawnBoat"),
		OpenBoatSpawnUI = entry("BoatSpawnService", "event", nil, "OpenBoatSpawnUI"),
		BoatDataUpdated = entry("BoatSpawnService", "event", nil, "BoatDataUpdated"),
		DriveBoat = entry("BoatService", "event", "DriveBoat"),
	},

	FishingRemotes = {
		StartFishing = entry("FishingReplicationService", "event", "StartFishing"),
		ThrowFloater = entry("FishingReplicationService", "event", "ThrowFloater"),
		StartPulling = entry("FishingReplicationService", "event", "StartPulling"),
		StopFishing = entry("FishingReplicationService", "event", "StopFishing"),
		PlayerStartedFishing = entry("FishingReplicationService", "event", nil, "PlayerStartedFishing"),
		PlayerThrewFloater = entry("FishingReplicationService", "event", nil, "PlayerThrewFloater"),
		PlayerStartedPulling = entry("FishingReplicationService", "event", nil, "PlayerStartedPulling"),
		PlayerStoppedFishing = entry("FishingReplicationService", "event", nil, "PlayerStoppedFishing"),
	},

	TitleRemotes = {
		GetTitle = entry("TitleService", "function", "GetTitle"),
		GetUnlockedTitles = entry("TitleService", "function", "GetUnlockedTitles"),
		EquipTitle = entry("TitleService", "event", "EquipTitle"),
		UnequipTitle = entry("TitleService", "event", "UnequipTitle"),
		UpdateTitle = entry("TitleService", "event", nil, "UpdateTitle"),
		UpdateOtherPlayerTitle = entry("TitleService", "event", nil, "UpdateOtherPlayerTitle"),
		BroadcastTitle = entry("TitleService", "event", nil, "BroadcastTitle"),
	},

	AdminRemotes = {
		KickPlayer = entry("AdminService", "event", "KickPlayer"),
		BanPlayer = entry("AdminService", "event", "BanPlayer"),
		UnbanPlayer = entry("AdminService", "event", "UnbanPlayer"),
		TeleportHere = entry("AdminService", "event", "TeleportHere"),
		TeleportTo = entry("AdminService", "event", "TeleportTo"),
		FreezePlayer = entry("AdminService", "event", "FreezePlayer"),
		SetSpeed = entry("AdminService", "event", "SetSpeed"),
		SetGravity = entry("AdminService", "event", "SetGravity"),
		KillPlayer = entry("AdminService", "event", "KillPlayer"),
		SendGlobalNotification = entry("AdminService", "event", "SendGlobalNotification"),
		GiveFish = entry("AdminService", "event", "GiveFish"),
		GiveTitle = entry("AdminService", "event", "GiveTitle"),
		GiveItems = entry("AdminService", "event", "GiveItems"),
		DeleteLeaderboard = entry("AdminService", "event", "DeleteLeaderboard"),
		GetLeaderboard = entry("AdminService", "function", "GetLeaderboard"),
		SearchLeaderboard = entry("AdminService", "function", "SearchLeaderboard"),
		GetOwnTutorialState = entry("AdminService", "function", "GetOwnTutorialState"),
		ResetOwnTutorial = entry("AdminService", "function", "ResetOwnTutorial"),
		AdminEventControl = entry("AdminService", "event", "AdminEventControl"),
		GetAdminLogs = entry("AdminService", "function", "GetAdminLogs"),
		GetAdminList = entry("AdminService", "function", "GetAdminList"),
	},

	AquariumRemotes = {
		GetAquariumData = entry("AquariumSystemService", "function", "GetAquariumData"),
		AddFishToAquarium = entry("AquariumSystemService", "event", "AddFishToAquarium"),
		RemoveFishFromAquarium = entry("AquariumSystemService", "event", "RemoveFishFromAquarium"),
		UpgradeAquarium = entry("AquariumSystemService", "event", "UpgradeAquarium"),
		AquariumUpdated = entry("AquariumSystemService", "event", nil, "AquariumUpdated"),
		GetPlotAquariumData = entry("AquariumSystemService", "function", "GetPlotAquariumData"),
		GetAllPlotsData = entry("AquariumSystemService", "function", "GetAllPlotsData"),
		IsAdminCheck = entry("AquariumSystemService", "function", "IsAdminCheck"),
		AdminTransferPlot = entry("AquariumSystemService", "function", "AdminTransferPlot"),
	},

	TradeRemotes = {
		TradeRequest = entry("TradeService", "event", "TradeRequest"),
		TradeRespondRequest = entry("TradeService", "event", "TradeRespondRequest"),
		TradeUpdateOffer = entry("TradeService", "event", "TradeUpdateOffer"),
		TradeSetReady = entry("TradeService", "event", "TradeSetReady"),
		TradeCancelTrade = entry("TradeService", "event", "TradeCancelTrade"),
		TradeGetNearbyPlayers = entry("TradeService", "function", "TradeGetNearbyPlayers"),
		TradeGetMyInventory = entry("TradeService", "function", "TradeGetMyInventory"),
		TradeShowRequest = entry("TradeService", "event", nil, "TradeShowRequest"),
		TradeOpenUI = entry("TradeService", "event", nil, "TradeOpenUI"),
		TradeSyncOffer = entry("TradeService", "event", nil, "TradeSyncOffer"),
		TradeSyncReady = entry("TradeService", "event", nil, "TradeSyncReady"),
		TradeResult = entry("TradeService", "event", nil, "TradeResult"),
		TradeCloseUI = entry("TradeService", "event", nil, "TradeCloseUI"),
		TradeCountdown = entry("TradeService", "event", nil, "TradeCountdown"),
	},

	FishingTutorialRemotes = {
		GetTutorialState = entry("TutorialProgressService", "function", "GetTutorialState"),
		SetTutorialStep = entry("TutorialProgressService", "event", "SetTutorialStep"),
	},

	SeaLobbyRemotes = {
		RequestSeaLobby = entry("SeaLobbyService", "event", "RequestSea"),
		JoinSeaByCode = entry("SeaLobbyService", "event", "JoinByCode"),
		SetSeaShareCode = entry("SeaLobbyService", "event", "SetShareCode"),
		ReturnToBase = entry("SeaLobbyService", "event", "ReturnToBase"),
		GetSeaLobbyInfo = entry("SeaLobbyService", "function", "GetInfo"),
		SeaLobbyNotification = entry("SeaLobbyService", "event", nil, "ClientNotification"),
	},

	BossEventComm = {
		BossEventAnnounce = entry("BossFishEventService", "event", nil, "EventAnnounce"),
		BossEventReadyUpdate = entry("BossFishEventService", "event", nil, "EventReadyUpdate"),
		BossEventCastSync = entry("BossFishEventService", "event", nil, "EventCastSync"),
		BossEventBiteAlert = entry("BossFishEventService", "event", nil, "EventBiteAlert"),
		BossEventStart = entry("BossFishEventService", "event", nil, "EventStart"),
		BossEventProgressUpdate = entry("BossFishEventService", "event", nil, "EventProgressUpdate"),
		BossEventRageMode = entry("BossFishEventService", "event", nil, "EventRageMode"),
		BossEventMonsterAppear = entry("BossFishEventService", "event", nil, "EventMonsterAppear"),
		BossEventEnd = entry("BossFishEventService", "event", nil, "EventEnd"),
		BossEventFishMonsterReady = entry("BossFishEventService", "event", "FishMonsterReady"),
		BossEventQuitParticipate = entry("BossFishEventService", "event", "QuitParticipate"),
		BossEventPlayerTap = entry("BossFishEventService", "event", "PlayerTap"),
	},
}

if bossDebugBridgeEnabled and folderEntries.BossEventComm then
	folderEntries.BossEventComm.BossEventDebugTrigger = entry("BossFishEventService", "event", "DebugTrigger")
end

local globalEntries = {
	FishCaughtEvent = entry("FishingRewardService", "event", nil, "FishCaught"),
	FishingSuccessEvent = entry("FishingRewardService", "event", nil, "FishingSuccess"),
	RequestFishBite = entry("FishingRewardService", "function", "RequestFishBite"),
	GetFishInventory = entry("FishermanShopService", "function", "GetFishInventory"),
	SetAfkMode = entry("FishingRewardService", "event", "SetAfkMode"),
	FishingPullInput = entry("FishingRewardService", "event", "FishingPullInput"),
	FishingPullState = entry("FishingRewardService", "event", nil, "FishingPullState"),
	AdminAccessCheck = entry("AdminService", "function", "CheckAdmin"),
}

local function getService(serviceName)
	local ok, service = pcall(function()
		return Knit.GetService(serviceName)
	end)
	if ok then return service end
	warn("[KnitRemoteBridge] Knit service unavailable:", serviceName, service)
	return nil
end

local function unwrapPromise(...)
	local first = ...
	if type(first) == "table" and type(first.await) == "function" then
		local packed = table.pack(first:await())
		if packed[1] then
			return unpackValues(packed, 2, packed.n)
		end
		error(tostring(packed[2]), 2)
	end
	return ...
end

local function callServiceMethod(config, ...)
	local service = getService(config.Service)
	if not service then return nil end

	local methodName = config.Method
	local method = methodName and service[methodName]
	if type(method) ~= "function" then
		warn("[KnitRemoteBridge] Missing Knit method:", config.Service .. "." .. tostring(methodName))
		return nil
	end

	local packed = table.pack(pcall(function(...)
		return method(service, ...)
	end, ...))

	if not packed[1] then
		warn("[KnitRemoteBridge] Knit method failed:", config.Service .. "." .. tostring(methodName), packed[2])
		return nil
	end

	return unwrapPromise(unpackValues(packed, 2, packed.n))
end

local function connectSignal(config, callback)
	-- Non-blocking: connect in a separate coroutine so callers never yield waiting for server.
	local realConnection = nil
	local disconnected = false
	local proxy = { Disconnect = function()
		disconnected = true
		if realConnection then realConnection:Disconnect() end
	end }
	task.spawn(function()
		local service = getService(config.Service)
		if not service or disconnected then return end
		local signalName = config.Signal or config.Method
		local signal = signalName and service[signalName]
		if not signal or type(signal.Connect) ~= "function" then
			warn("[KnitRemoteBridge] Missing Knit signal:", config.Service .. "." .. tostring(signalName))
			return
		end
		realConnection = signal:Connect(callback)
		if disconnected then realConnection:Disconnect() end
	end)
	return proxy
end

local function makeRemote(name, config)
	local key = config.Service .. ":" .. name .. ":" .. tostring(config.Method) .. ":" .. tostring(config.Signal)
	if remoteCache[key] then return remoteCache[key] end

	local className = config.Type == "function" and "RemoteFunction" or "RemoteEvent"
	local remote = {
		Name = name,
		ClassName = className,
	}

	remote.OnClientEvent = {
		Connect = function(_, callback)
			return connectSignal(config, callback)
		end,
	}

	function remote:IsA(requestedClassName)
		return requestedClassName == className or requestedClassName == "Instance"
	end

	function remote:InvokeServer(...)
		return callServiceMethod(config, ...)
	end

	function remote:FireServer(...)
		if config.Method then
			task.spawn(callServiceMethod, config, ...)
		else
			warn("[KnitRemoteBridge] No server method mapped for:", name)
		end
	end

	remoteCache[key] = remote
	return remote
end

function Bridge.GetFolder(folderName)
	local entries = folderEntries[folderName]
	if not entries then return nil end
	if folderCache[folderName] then return folderCache[folderName] end

	local folder = {
		Name = folderName,
		ClassName = "Folder",
	}

	function folder:IsA(className)
		return className == "Folder" or className == "Instance"
	end

	function folder:FindFirstChild(childName)
		local config = entries[childName]
		return config and makeRemote(childName, config) or nil
	end

	function folder:WaitForChild(childName)
		return self:FindFirstChild(childName)
	end

	function folder:GetChildren()
		local children = {}
		for childName, config in pairs(entries) do
			table.insert(children, makeRemote(childName, config))
		end
		return children
	end

	folderCache[folderName] = folder
	return folder
end

function Bridge.GetGlobal(name)
	local config = globalEntries[name]
	return config and makeRemote(name, config) or nil
end

function Bridge.WrapReplicatedStorage(actualReplicatedStorage)
	if wrappers[actualReplicatedStorage] then
		return wrappers[actualReplicatedStorage]
	end

	local wrapper = {}

	function wrapper:FindFirstChild(name, recursive)
		return Bridge.GetFolder(name) or Bridge.GetGlobal(name) or actualReplicatedStorage:FindFirstChild(name, recursive)
	end

	function wrapper:WaitForChild(name, timeout)
		return Bridge.GetFolder(name) or Bridge.GetGlobal(name) or actualReplicatedStorage:WaitForChild(name, timeout)
	end

	function wrapper:GetChildren()
		return actualReplicatedStorage:GetChildren()
	end

	function wrapper:GetDescendants()
		return actualReplicatedStorage:GetDescendants()
	end

	function wrapper:IsA(className)
		return actualReplicatedStorage:IsA(className)
	end

	setmetatable(wrapper, {
		__index = function(_, key)
			local value = actualReplicatedStorage[key]
			if type(value) == "function" then
				return function(_, ...)
					return value(actualReplicatedStorage, ...)
				end
			end
			return value
		end,
		__newindex = function(_, key, value)
			actualReplicatedStorage[key] = value
		end,
	})

	wrappers[actualReplicatedStorage] = wrapper
	return wrapper
end

return Bridge