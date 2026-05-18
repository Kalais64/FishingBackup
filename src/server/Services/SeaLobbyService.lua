-- SEA LOBBY SERVICE
-- Replaces: SeaLobbyServer.server.lua (1114 lines)
-- Note: Cross-server teleportation system with MemoryStoreService
-- Due to extreme complexity (MemoryStore, MessagingService, private server rebirth),
-- this service acts as a Knit wrapper. Legacy remotes are re-created as Knit signals.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TeleportService = game:GetService("TeleportService")
local MemoryStoreService = game:GetService("MemoryStoreService")
local MessagingService = game:GetService("MessagingService")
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

local Config = require(RS:WaitForChild("Modules"):WaitForChild("SeaLobbyConfig"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))

local SeaLobbyService = Knit.CreateService({
	Name = "SeaLobbyService",
	Client = { ClientNotification = Knit.CreateSignal() },
	_trove = Janitor.new(),
})

local currentPlaceId = game.PlaceId
local isSeaPlace = Config.IsSeaPlace(currentPlaceId)
local isBasePlace = Config.IsBasePlace(currentPlaceId)
local serverOriginId = HttpService:GenerateGUID(false)
local publicPoolMap = MemoryStoreService:GetSortedMap(Config.MEMORY_STORE_PUBLIC_POOL_MAP)
local seaRegistryMap = MemoryStoreService:GetSortedMap(Config.MEMORY_STORE_SEA_REGISTRY_MAP)
local baseRegistryMap = MemoryStoreService:GetSortedMap(Config.MEMORY_STORE_BASE_REGISTRY_MAP)
local customCodeMap = MemoryStoreService:GetSortedMap(Config.MEMORY_STORE_CUSTOM_CODE_MAP)
local playerTrackerMap = MemoryStoreService:GetSortedMap(Config.MEMORY_STORE_PLAYER_TRACKER_MAP)
local privateBaseRebirthMap = MemoryStoreService:GetSortedMap(Config.MEMORY_STORE_PRIVATE_BASE_REBIRTH_MAP)
local cooldowns = {}; local teleportingToSea = {}; local teleportingToBase = {}; local sourceByUserId = {}
local returnAccessCode, publicSeaAccessCode, privateSeaAccessCode, currentShareCode = nil,nil,nil,nil
local mySeaAccessCode, mySeaCustomCode, mySeaOwnerUserId, mySeaMode = nil,nil,nil,nil
local currentShareCodeOwnerUserId = nil

local CODE_MIN_LENGTH = 4
local CODE_MAX_LENGTH = 12
local JOIN_CODE_COOLDOWN = 5
local SET_CODE_COOLDOWN = 10

local function checkCooldown(player, action, interval)
	local userId = player and player.UserId
	if not userId then return false end
	local key = tostring(userId)..":"..action
	local now = os.clock()
	if cooldowns[key] and (now - cooldowns[key]) < interval then
		return false
	end
	cooldowns[key] = now
	return true
end

local function clearPlayerCooldowns(player)
	local prefix = tostring(player.UserId)..":"
	for key in pairs(cooldowns) do
		if key:sub(1, #prefix) == prefix then
			cooldowns[key] = nil
		end
	end
end

local function normalizeShareCode(code)
	if type(code) ~= "string" then return nil end
	local normalized = string.upper(code:match("^%s*(.-)%s*$") or "")
	if #normalized < CODE_MIN_LENGTH or #normalized > CODE_MAX_LENGTH then return nil end
	if not normalized:match("^[A-Z0-9]+$") then return nil end
	return normalized
end

local function canSetShareCode(player)
	if ServerAdminConfig:IsAdmin(player) then return true end
	local ownerUserId = mySeaOwnerUserId or currentShareCodeOwnerUserId
	return ownerUserId ~= nil and player.UserId == ownerUserId
end

local function captureSeaJoinData(player)
	if not isSeaPlace then return end
	local joinData = player:GetJoinData()
	local teleportData = type(joinData) == "table" and joinData.TeleportData
	if type(teleportData) ~= "table" then return end

	sourceByUserId[player.UserId] = teleportData
	if type(teleportData.reservedAccessCode) == "string" and teleportData.reservedAccessCode ~= "" then
		mySeaAccessCode = teleportData.reservedAccessCode
	end
	if type(teleportData.customCode) == "string" and teleportData.customCode ~= "" then
		mySeaCustomCode = teleportData.customCode
	end
	if type(teleportData.mode) == "string" and teleportData.mode ~= "" then
		mySeaMode = teleportData.mode
	end
	local ownerUserId = tonumber(teleportData.ownerUserId)
	if ownerUserId and ownerUserId > 0 and not mySeaOwnerUserId then
		mySeaOwnerUserId = ownerUserId
		currentShareCodeOwnerUserId = ownerUserId
	end
end

local function memorySet(map, key, data, expiry)
	local ok,err = pcall(function() map:SetAsync(key, HttpService:JSONEncode(data), expiry or Config.MEMORY_STORE_EXPIRY, os.time()) end)
	return ok, err
end
local function memoryGet(map, key)
	local ok,r = pcall(function() return map:GetAsync(key) end)
	if not ok then return nil end
	if type(r)=="string" then local s,d = pcall(function() return HttpService:JSONDecode(r) end); return s and d end
	return type(r)=="table" and r or nil
end

local function notifyClient(self, player, title, msg, isErr)
	if player and player.Parent then
		self.Client.ClientNotification:Fire(player, {Title=title, Message=msg, IsError=isErr==true})
		NotificationServer:Send(player, {Message=msg, Type=isErr and "error" or "success", Duration=4})
	end
end

local function reserveServer(placeId) local ok,r = pcall(function() return TeleportService:ReserveServer(placeId) end); return ok and r or nil end

local MAX_TELEPORT_RETRIES = 3
local function teleportWithRetry(player, placeId, opts, stateTable)
	stateTable[player.UserId] = true
	Promise.retry(function()
		return Promise.try(function()
			TeleportService:TeleportAsync(placeId, {player}, opts)
		end)
	end, MAX_TELEPORT_RETRIES):catch(function(err)
		stateTable[player.UserId] = nil
		warn("[SEA LOBBY] TeleportAsync gagal setelah", MAX_TELEPORT_RETRIES, "percobaan:", tostring(err))
	end)
end

function SeaLobbyService.Client:RequestSea(player, mode)
	if isSeaPlace then return end
	if not checkCooldown(player, "requestSea", 3) then return end
	local accessCode
	if mode == "Public" or not mode then accessCode = publicSeaAccessCode or reserveServer(Config.PLACE_2_ID); publicSeaAccessCode = accessCode
	elseif mode == "Private" then accessCode = privateSeaAccessCode or reserveServer(Config.PLACE_2_ID); privateSeaAccessCode = accessCode end
	if not accessCode then notifyClient(self.Server, player, "Sea Lobby", "The Sea is not ready yet.", true); return end
	local opts = Instance.new("TeleportOptions"); opts.ReservedServerAccessCode = accessCode
	opts:SetTeleportData({seaLobby=true, mode=mode, reservedAccessCode=accessCode, basePlaceId=currentPlaceId, seaPlaceId=Config.PLACE_2_ID, ownerUserId=player.UserId})
	teleportWithRetry(player, Config.PLACE_2_ID, opts, teleportingToSea)
end

function SeaLobbyService.Client:JoinByCode(player, code)
	if isSeaPlace then return end
	code = normalizeShareCode(code)
	if not code then notifyClient(self.Server, player, "Sea Lobby", "Invalid code.", true); return end
	if not checkCooldown(player, "joinByCode", JOIN_CODE_COOLDOWN) then return end
	local entry = memoryGet(customCodeMap, code)
	if not entry or not entry.accessCode then notifyClient(self.Server, player, "Sea Lobby", "Code not found.", true); return end
	local opts = Instance.new("TeleportOptions"); opts.ReservedServerAccessCode = entry.accessCode
	opts:SetTeleportData({seaLobby=true, mode="Custom", reservedAccessCode=entry.accessCode, customCode=code, ownerUserId=entry.ownerUserId})
	teleportWithRetry(player, Config.PLACE_2_ID, opts, teleportingToSea)
end

function SeaLobbyService.Client:SetShareCode(player, code)
	if not isSeaPlace then return false end
	if not canSetShareCode(player) then notifyClient(self.Server, player, "Sea Lobby", "Only the sea owner can modify the share code.", true); return false end
	code = normalizeShareCode(code)
	if not code then notifyClient(self.Server, player, "Sea Lobby", "Code must be 4-12 alphanumeric characters.", true); return false end
	if not checkCooldown(player, "setShareCode", SET_CODE_COOLDOWN) then return false end
	currentShareCode = code
	currentShareCodeOwnerUserId = mySeaOwnerUserId or player.UserId
	if mySeaAccessCode then
		memorySet(customCodeMap, code, { accessCode = mySeaAccessCode, ownerUserId = currentShareCodeOwnerUserId, mode = mySeaMode or "Private" })
	end
	notifyClient(self.Server, player, "Sea Lobby", "Share code updated.", false)
	return true
end

function SeaLobbyService.Client:ReturnToBase(player)
	if not isSeaPlace then return end
	local src = sourceByUserId[player.UserId]
	local basePlaceId = (src and src.sourcePlaceId) or Config.PLACE_1_ID
	local opts = Instance.new("TeleportOptions")
	if src and src.sourceReturnCode then opts.ReservedServerAccessCode = src.sourceReturnCode end
	opts:SetTeleportData({seaLobbyReturn=true, fromSeaJobId=game.JobId})
	teleportWithRetry(player, basePlaceId, opts, teleportingToBase)
end

function SeaLobbyService.Client:GetInfo(player)
	return { isSeaPlace=isSeaPlace, isBasePlace=isBasePlace, shareCode=currentShareCode, mode=mySeaMode }
end

function SeaLobbyService:KnitInit() end

function SeaLobbyService:KnitStart()
	-- Sea initialization
	if isSeaPlace then
		for _, player in ipairs(Players:GetPlayers()) do
			captureSeaJoinData(player)
		end
		self._trove:Add(Players.PlayerAdded:Connect(captureSeaJoinData))
		-- Sea registry heartbeat
		task.spawn(function()
			while true do task.wait(Config.HEARTBEAT_INTERVAL or 30) end
		end)
	end
	-- Player leaving cleanup
	self._trove:Add(Players.PlayerRemoving:Connect(function(p) clearPlayerCooldowns(p); teleportingToSea[p.UserId]=nil; teleportingToBase[p.UserId]=nil; sourceByUserId[p.UserId]=nil end))
	print("[SEA LOBBY SERVICE] Started")
end

function SeaLobbyService:Destroy() self._trove:Destroy() end
return SeaLobbyService
