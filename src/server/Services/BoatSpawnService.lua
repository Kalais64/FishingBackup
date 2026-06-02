-- BOAT SPAWN SERVICE
-- Replaces: BoatSpawnServer.server.lua (333 lines)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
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
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local BoatConfig = require(RS:WaitForChild("Modules"):WaitForChild("BoatConfig"))
local SpatialRules = require(RS:WaitForChild("Modules"):WaitForChild("SpatialRules"))

local BoatSpawnService = Knit.CreateService({
	Name = "BoatSpawnService",
	Client = { BoatDataUpdated = Knit.CreateSignal(), OpenBoatSpawnUI = Knit.CreateSignal() },
	_trove = Janitor.new(),
})

local BASE_FISH_SPAWN_NAME = "BaseFishSpawn"
local BOATS_FOLDER_NAME = "Boats"
local BOAT_PROMPT_NAME = "BoatSpawnPrompt"
local PROMPT_POINT_NAME = "ProximitySpawnPointBoat"
local SPAWN_POINT_NAMES = { "SpawnPointBoat", "DockTp", PROMPT_POINT_NAME }

local BOAT_PHYSICS = {
	Boat_Basic = { speed = 70, torque = 160, turnSpeed = 1.2, friction = 1.8 },
	Boat_Dragon = { speed = 100, torque = 190, turnSpeed = 1.1, friction = 1.6 },
	Boat_Pirates = { speed = 100, torque = 200, turnSpeed = 1.0, friction = 1.5 },
	Boat_Space = { speed = 100, torque = 210, turnSpeed = 1.0, friction = 1.5 },
	Boat_Tent = { speed = 100, torque = 210, turnSpeed = 1.0, friction = 1.5 },
	Boat_Tires = { speed = 120, torque = 220, turnSpeed = 0.9, friction = 1.4 },
	Boat_Tribes = { speed = 125, torque = 230, turnSpeed = 0.9, friction = 1.4 },
}
local DEFAULT_PHYSICS = { speed = 100, torque = 160, turnSpeed = 1.0, friction = 1.5 }

local activeBoats = {}
local configuredPrompts = setmetatable({}, { __mode = "k" })
local watchedPlots = setmetatable({}, { __mode = "k" })
local boatCooldowns = {} -- { [userId] = { timestamp1, timestamp2, ... } }
local MAX_DOCK_SPAWN_DISTANCE = 60 -- studs max distance to dock spawn point

local function checkBoatCooldown(player)
	local userId = player and player.UserId
	if not userId then return false end
	
	boatCooldowns[userId] = boatCooldowns[userId] or {}
	local history = boatCooldowns[userId]
	local now = os.clock()
	
	-- Clean up timestamps older than 5 seconds
	for i = #history, 1, -1 do
		if now - history[i] >= 5 then
			table.remove(history, i)
		end
	end
	
	-- If player performed 5 or more actions in the last 5 seconds, block further actions
	if #history >= 5 then
		return false
	end
	
	table.insert(history, now)
	return true
end

local function findBoatConfig(boatId)
	if type(BoatConfig.Boats) ~= "table" then return nil end
	for _, boatData in ipairs(BoatConfig.Boats) do
		if boatData.Id == boatId then
			return boatData
		end
	end
	return nil
end

local function getOwnedBoats(data)
	if type(data) == "table" and type(data.OwnedBoats) == "table" then
		return data.OwnedBoats
	end
	return { "Boat_Basic" }
end

local function sendNotification(player, message, notificationType)
	NotificationServer:Send(player, { Message = message, Type = notificationType or "info", Duration = 3 })
end

local function getCFrameFromInstance(instance)
	if not instance then return nil end
	if instance:IsA("BasePart") then return instance.CFrame end
	if instance:IsA("Attachment") then return instance.WorldCFrame end
	if instance:IsA("CFrameValue") then return instance.Value end
	return nil
end

local function getActiveBoat(player)
	local boat = activeBoats[player]
	if boat and not boat.Parent then
		activeBoats[player] = nil
		boat = nil
	end
	return boat
end

local function getBoatDataPayload(player)
	local data = DataHandler:GetData(player)
	if not data then return {} end

	local activeBoat = getActiveBoat(player)
	return {
		OwnedBoats = getOwnedBoats(data),
		EquippedBoat = data.EquippedBoat or "Boat_Basic",
		Money = data.Money or 0,
		ActiveBoatId = activeBoat and activeBoat:GetAttribute("BoatId") or nil,
	}
end

local function applyBoatPhysics(boatModel, boatId)
	local boatData = findBoatConfig(boatId)
	local configuredPhysics = BOAT_PHYSICS[boatId] or DEFAULT_PHYSICS
	local physics = {
		speed = boatData and boatData.Speed or configuredPhysics.speed,
		torque = configuredPhysics.torque,
		turnSpeed = configuredPhysics.turnSpeed, -- seat.TurnSpeed for built-in physics
		friction = configuredPhysics.friction,
		
		-- Custom physics properties
		acceleration = (boatData and boatData.Acceleration) and (boatData.Acceleration / 1000) or 2.0,
		customTurnSpeed = boatData and boatData.TurnSpeed or 0.05,
	}

	warn(string.format("[BOAT SPAWN] Spawning boat: %s | Speed: %s | Accel: %s | Turn: %s", tostring(boatId), tostring(physics.speed), tostring(physics.acceleration), tostring(physics.customTurnSpeed)))

	local seat = boatModel:FindFirstChildWhichIsA("VehicleSeat", true)
	if seat then
		seat.MaxSpeed = physics.speed
		seat.Torque = 0
		seat.TurnSpeed = 0
		
		-- Set Attributes for the custom physics loop
		seat:SetAttribute("Acceleration", physics.acceleration)
		seat:SetAttribute("TurnSpeed", physics.customTurnSpeed)
		
		local sf = seat:FindFirstChild("Settings")
		if sf then
			local ms = sf:FindFirstChild("MaxSpeed")
			if ms and ms:IsA("ValueBase") then
				ms.Value = physics.speed
				warn("[BOAT SPAWN] Updated Settings.MaxSpeed Value to:", physics.speed)
			end
			local ac = sf:FindFirstChild("Acceleration")
			if ac and ac:IsA("ValueBase") then
				ac.Value = physics.acceleration
				warn("[BOAT SPAWN] Updated Settings.Acceleration Value to:", physics.acceleration)
			end
			local ts = sf:FindFirstChild("TurnSpeed")
			if ts and ts:IsA("ValueBase") then
				ts.Value = physics.customTurnSpeed
				warn("[BOAT SPAWN] Updated Settings.TurnSpeed Value to:", physics.customTurnSpeed)
			end
		end
		warn("[BOAT SPAWN] Applied seat properties and attributes successfully.")
	else
		warn("[BOAT SPAWN] WARNING: No VehicleSeat found in spawned boat model!")
	end

	for _, part in ipairs(boatModel:GetDescendants()) do
		if part:IsA("BasePart") then
			local density = 0.7
			if part.CustomPhysicalProperties then
				density = part.CustomPhysicalProperties.Density
			end
			part.CustomPhysicalProperties = PhysicalProperties.new(density, physics.friction, physics.friction * 0.5, 0.3, 0.3)
		end
	end
end

local function addTemplateCandidate(candidates, seen, value)
	if type(value) == "table" then
		for _, item in ipairs(value) do
			addTemplateCandidate(candidates, seen, item)
		end
		return
	end

	if type(value) ~= "string" or value == "" or seen[value] then return end
	seen[value] = true
	table.insert(candidates, value)
end

local function getBoatTemplateCandidates(boatId)
	local boatData = findBoatConfig(boatId)
	local candidates = {}
	local seen = {}

	if boatData then
		addTemplateCandidate(candidates, seen, boatData.ModelName)
		addTemplateCandidate(candidates, seen, boatData.TemplateName)
		addTemplateCandidate(candidates, seen, boatData.ModelNames)
		addTemplateCandidate(candidates, seen, boatData.TemplateNames)
		addTemplateCandidate(candidates, seen, boatData.AssetName)
		addTemplateCandidate(candidates, seen, boatData.Name)
	end
	addTemplateCandidate(candidates, seen, boatId)

	return candidates
end

local function findBoatTemplate(boatId)
	local ServerStorage = game:GetService("ServerStorage")
	local ServerAssets = ServerStorage:FindFirstChild("ServerAssets")
	local boatsFolder = (ServerAssets and ServerAssets:FindFirstChild("Boats"))
		or RS:FindFirstChild("Boats")
		or (RS:FindFirstChild("Assets") and RS.Assets:FindFirstChild("Boats"))
		or (RS:FindFirstChild("Modules") and RS.Modules:FindFirstChild("Boats"))
		or Workspace:FindFirstChild(BOATS_FOLDER_NAME)

	if not boatsFolder then
		__warn("[BOAT SPAWN SERVICE] Boats template folder not found in ReplicatedStorage or Workspace!")
		return nil
	end

	local candidates = getBoatTemplateCandidates(boatId)
	for _, templateName in ipairs(candidates) do
		local direct = boatsFolder:FindFirstChild(templateName)
		if direct and direct:IsA("Model") and (not direct:IsDescendantOf(workspace) or not direct:GetAttribute("Owner")) then
			return direct
		end
	end

	for _, child in ipairs(boatsFolder:GetChildren()) do
		if child:IsA("Model") and (not child:IsDescendantOf(workspace) or not child:GetAttribute("Owner")) then
			local templateId = child:GetAttribute("BoatId") or child:GetAttribute("BoatConfigId") or child:GetAttribute("TemplateId")
			if templateId == boatId then
				return child
			end

			local childName = child.Name:lower()
			for _, templateName in ipairs(candidates) do
				if childName == templateName:lower() then
					return child
				end
			end
		end
	end

	-- Log available models to help diagnose name mismatches
	local available = {}
	for _, child in ipairs(boatsFolder:GetChildren()) do
		if child:IsA("Model") and (not child:IsDescendantOf(workspace) or not child:GetAttribute("Owner")) then
			table.insert(available, child.Name)
		end
	end
	__warn(string.format("[BOAT SPAWN SERVICE] Template for boat id '%s' not found in ReplicatedStorage.Boats. Tried: [%s]. Available templates: [%s]",
		boatId, table.concat(candidates, ", "), table.concat(available, ", ")))
	return nil
end

local function findSpawnCFrameNearPlayer(player)
	local character = player.Character
	local humanoidRootPart = character and character:FindFirstChild("HumanoidRootPart")
	local baseFolder = Workspace:FindFirstChild(BASE_FISH_SPAWN_NAME)
	local closestCFrame = nil
	local closestDistance = math.huge

	if humanoidRootPart and baseFolder then
		for _, plot in ipairs(baseFolder:GetChildren()) do
			for _, pointName in ipairs(SPAWN_POINT_NAMES) do
				local point = plot:FindFirstChild(pointName)
				local pointCFrame = getCFrameFromInstance(point)
				if pointCFrame then
					local distance = SpatialRules.GetDistance(pointCFrame.Position, humanoidRootPart.Position)
					if distance < closestDistance then
						closestDistance = distance
						closestCFrame = pointCFrame
					end
					break
				end
			end
		end
	end

	-- SECURITY: hanya izinkan spawning jika dekat dengan dock spawn point
	if closestCFrame and closestDistance <= MAX_DOCK_SPAWN_DISTANCE then
		-- Spawn 1.0 studs above spawn point, and 12 studs forward (safely in the water, avoiding high vertical drop)
		return closestCFrame * CFrame.new(0, 1.0, 12)
	end

	-- Tidak ada dock terdekat — tolak spawning
	return nil
end

-- SECURITY: Pemberlakuan kepemilikan kursi kendaraan
-- Eject pemain yang bukan pemilik boat dari VehicleSeat
local function enforceSeatOwnership(boatModel, ownerPlayer)
	local seat = boatModel:FindFirstChildWhichIsA("VehicleSeat", true)
	if not seat then return end

	seat:GetPropertyChangedSignal("Occupant"):Connect(function()
		local occupant = seat.Occupant
		if not occupant then return end
		-- Cari player dari Humanoid occupant
		local character = occupant.Parent
		if not character then return end
		local sittingPlayer = Players:GetPlayerFromCharacter(character)
		if not sittingPlayer then return end

		-- Jika bukan pemilik, keluarkan secara paksa
		if sittingPlayer ~= ownerPlayer then
			task.defer(function()
				if occupant and occupant.Parent then
					occupant.Sit = false
				end
			end)
			sendNotification(sittingPlayer, "This boat belongs to " .. ownerPlayer.Name .. "!", "error")
		end
	end)
end

local function despawnPlayerBoat(player)
	local boat = activeBoats[player]
	local hadBoat = boat ~= nil
	if boat and boat.Parent then
		boat:Destroy()
	end
	activeBoats[player] = nil
	return hadBoat
end

local function isPromptHost(instance)
	return instance and (instance:IsA("BasePart") or instance:IsA("Attachment"))
end

local function ensureBoatPrompt(service, promptHost)
	if not isPromptHost(promptHost) then return false end

	local prompt = promptHost:FindFirstChild(BOAT_PROMPT_NAME)
	if prompt and not prompt:IsA("ProximityPrompt") then
		prompt:Destroy()
		prompt = nil
	end
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.Name = BOAT_PROMPT_NAME
		prompt.Parent = promptHost
	end

	prompt.ActionText = "Spawn Boat"
	prompt.ObjectText = "Boat Station"
	prompt.KeyboardKeyCode = Enum.KeyCode.E
	prompt.RequiresLineOfSight = false
	prompt.MaxActivationDistance = 8
	prompt.HoldDuration = 0.2
	prompt.Enabled = true

	if not configuredPrompts[prompt] then
		configuredPrompts[prompt] = true
		prompt.Triggered:Connect(function(player)
			if player and player:IsA("Player") then
				service.Client.OpenBoatSpawnUI:Fire(player)
			end
		end)
	end

	return true
end

local function setupBoatPromptForPlot(service, plot)
	if not (plot:IsA("Folder") or plot:IsA("Model")) then return false end
	local promptHost = plot:FindFirstChild(PROMPT_POINT_NAME)
	return ensureBoatPrompt(service, promptHost)
end

local function watchPlot(service, plot)
	local configured = setupBoatPromptForPlot(service, plot)
	if watchedPlots[plot] then return configured end

	watchedPlots[plot] = true
	service._trove:Add(plot.ChildAdded:Connect(function(child)
		if child.Name == PROMPT_POINT_NAME then
			task.defer(setupBoatPromptForPlot, service, plot)
		end
	end))

	return configured
end

local function initializeSpawnPoints(service)
	local baseFolder = Workspace:FindFirstChild(BASE_FISH_SPAWN_NAME)
		or Workspace:WaitForChild(BASE_FISH_SPAWN_NAME, 30)
	if not baseFolder then
		warn("[BOAT SPAWN SERVICE] BaseFishSpawn folder not found; dock boat prompts disabled.")
		return
	end

	local count = 0
	for _, plot in ipairs(baseFolder:GetChildren()) do
		if watchPlot(service, plot) then
			count += 1
		end
	end

	service._trove:Add(baseFolder.ChildAdded:Connect(function(plot)
		task.wait(0.25)
		watchPlot(service, plot)
	end))

	print(string.format("[BOAT SPAWN SERVICE] Initialized %d boat spawn station(s)", count))
end

function BoatSpawnService.Client:GetBoatData(player)
	return getBoatDataPayload(player)
end

function BoatSpawnService.Client:PurchaseBoat(player, boatId)
	if type(boatId) ~= "string" then return end
	local bc = findBoatConfig(boatId); if not bc then return end
	if bc.IsAvailable == false then sendNotification(player, "Boat is not available yet!", "error"); return end
	if bc.AcquireMethod and string.find(bc.AcquireMethod:lower(), "gamepass") then
		sendNotification(player, "This boat must be purchased via Robux/Gamepass!", "error")
		return
	end

	local price = bc.Price or 0
	local money = DataHandler:Get(player, "Money") or 0
	if money < price then sendNotification(player, "Not enough money!", "error"); return end
	if DataHandler:ArrayContains(player, "OwnedBoats", boatId) then sendNotification(player, "Already owned!", "error"); return end

	DataHandler:Increment(player, "Money", -price); DataHandler:AddToArray(player, "OwnedBoats", boatId); DataHandler:SavePlayer(player)
	sendNotification(player, "Boat purchased!", "success")
	self.Server.Client.BoatDataUpdated:Fire(player, getBoatDataPayload(player))
end

function BoatSpawnService:SpawnBoatForPlayer(player, boatId, spawnCFrame)
	local boatTemplate = findBoatTemplate(boatId)
	if not boatTemplate then
		sendNotification(player, "Boat model not found: " .. boatId, "error")
		return nil
	end

	if not spawnCFrame then
		sendNotification(player, "Invalid spawn location for boat!", "error")
		return nil
	end

	despawnPlayerBoat(player)

	local spawnedBoat
	local spawnOk, spawnErr = pcall(function()
		spawnedBoat = boatTemplate:Clone()
		spawnedBoat.Name = player.Name .. "_Boat"
		spawnedBoat:SetAttribute("Owner", player.Name)
		spawnedBoat:SetAttribute("OwnerUserId", player.UserId)
		spawnedBoat:SetAttribute("BoatId", boatId)

		-- Tag the boat so BoatManagerService detects it via CollectionService
		local CollectionService = game:GetService("CollectionService")
		CollectionService:AddTag(spawnedBoat, "Boat")

		-- Ensure PrimaryPart is set to keep pivot stable and avoid offset spawning
		if not spawnedBoat.PrimaryPart then
			local seat = spawnedBoat:FindFirstChildWhichIsA("VehicleSeat", true)
				or spawnedBoat:FindFirstChild("Drive")
				or spawnedBoat:FindFirstChild("Body")
				or spawnedBoat:FindFirstChildWhichIsA("BasePart", true)
			if seat then
				spawnedBoat.PrimaryPart = seat
			end
		end

		-- Force all parts to be anchored temporarily to prevent physics falling during spawn delay
		for _, part in ipairs(spawnedBoat:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = true
			end
		end

		spawnedBoat:PivotTo(spawnCFrame)
		
		-- Parent spawned boat to Workspace.Boats so it physically simulates
		local activeBoatsFolder = Workspace:FindFirstChild(BOATS_FOLDER_NAME)
		if not activeBoatsFolder then
			activeBoatsFolder = Instance.new("Folder")
			activeBoatsFolder.Name = BOATS_FOLDER_NAME
			activeBoatsFolder.Parent = Workspace
		end
		spawnedBoat.Parent = activeBoatsFolder
	end)

	if not spawnOk then
		__warn("[BOAT SPAWN SERVICE] Failed to spawn boat for", player.Name, "-", spawnErr)
		sendNotification(player, "Failed to spawn boat. Check output for details.", "error")
		if spawnedBoat then spawnedBoat:Destroy() end
		return nil
	end

	applyBoatPhysics(spawnedBoat, boatId)

	-- SECURITY: Pemberlakuan kepemilikan kursi — eject pemain lain
	enforceSeatOwnership(spawnedBoat, player)

	activeBoats[player] = spawnedBoat
	spawnedBoat.Destroying:Connect(function()
		if activeBoats[player] == spawnedBoat then
			activeBoats[player] = nil
		end
	end)

	DataHandler:Set(player, "EquippedBoat", boatId)
	DataHandler:SavePlayer(player)
	sendNotification(player, "Boat spawned!", "success")
	self.Client.BoatDataUpdated:Fire(player, getBoatDataPayload(player))
	return spawnedBoat
end

local function autoSpawnBoatForPlayer(self, player)
	-- Ensure base folder exists
	local baseFolder = Workspace:FindFirstChild(BASE_FISH_SPAWN_NAME)
	if not baseFolder then
		return
	end

	-- Wait for plot ownership to load
	local plotId = nil
	local bf = Workspace:FindFirstChild("Base")
	if bf then
		local start = tick()
		while (tick() - start) < 15 do
			if not player.Parent then return end
			for _, child in ipairs(bf:GetChildren()) do
				if child:IsA("Model") then
					local oid = child:GetAttribute("OwnerUserId")
					if oid and oid == player.UserId then
						plotId = child:GetAttribute("PlotId") or child.Name
						break
					end
				end
			end
			if plotId then break end
			task.wait(0.5)
		end
	end

	if not plotId then
		__warn("[BOAT SPAWN SERVICE] Auto-spawn: Plot not found/loaded for player", player.Name)
		return
	end

	-- Wait for character
	local character = player.Character or player.CharacterAdded:Wait()
	if not character or not player.Parent then return end
	local hrp = character:WaitForChild("HumanoidRootPart", 10)
	if not hrp then return end

	-- Wait for data to load
	local data = nil
	for _ = 1, 20 do
		if not player.Parent then return end
		data = DataHandler:GetData(player)
		if data then break end
		task.wait(0.25)
	end

	if not data then
		__warn("[BOAT SPAWN SERVICE] Auto-spawn: Data not loaded for player", player.Name)
		return
	end

	-- Find fastest owned boat
	local fastestBoatId = nil
	local maxSpeed = -1
	local ownedBoats = getOwnedBoats(data)

	for _, boatId in ipairs(ownedBoats) do
		local config = findBoatConfig(boatId)
		if config then
			local speed = config.Speed or 0
			if speed > maxSpeed then
				maxSpeed = speed
				fastestBoatId = boatId
			end
		end
	end

	if not fastestBoatId then
		fastestBoatId = "Boat_Basic"
	end

	-- Find dock CFrame
	local dockCFrame = nil
	local pf = baseFolder:FindFirstChild(plotId) or baseFolder:WaitForChild(plotId, 5)
	if pf then
		for _, pointName in ipairs(SPAWN_POINT_NAMES) do
			local point = pf:FindFirstChild(pointName)
			local pointCFrame = getCFrameFromInstance(point)
			if pointCFrame then
				dockCFrame = pointCFrame * CFrame.new(0, 1.0, 12)
				break
			end
		end
	end

	if not dockCFrame then
		__warn("[BOAT SPAWN SERVICE] Auto-spawn: Dock CFrame not found for plot", plotId)
		return
	end

	__print("[BOAT SPAWN SERVICE] Auto-spawning boat", fastestBoatId, "for", player.Name, "at dock")
	self:SpawnBoatForPlayer(player, fastestBoatId, dockCFrame)
end

function BoatSpawnService.Client:SpawnBoat(player, boatId)
	if not checkBoatCooldown(player) then
		sendNotification(player, "Too many actions! Please wait before spawning again.", "warning")
		return
	end
	if type(boatId) ~= "string" then return end
	local data = DataHandler:GetData(player)
	if not data then
		sendNotification(player, "Player data not loaded yet. Try again.", "warning")
		__warn("[BOAT SPAWN SERVICE] DataHandler:GetData returned nil for", player.Name)
		return
	end
	if not table.find(getOwnedBoats(data), boatId) then
		sendNotification(player, "You do not own this boat!", "error")
		return
	end

	local spawnCFrame = findSpawnCFrameNearPlayer(player)
	if not spawnCFrame then
		sendNotification(player, "You must be near a dock to spawn a boat!", "error")
		return
	end

	self.Server:SpawnBoatForPlayer(player, boatId, spawnCFrame)
end

function BoatSpawnService.Client:DespawnBoat(player)
	if not checkBoatCooldown(player) then
		sendNotification(player, "Too many actions! Please wait before despawning again.", "warning")
		return
	end
	if despawnPlayerBoat(player) then
		sendNotification(player, "Boat despawned.", "info")
	else
		sendNotification(player, "You do not have an active boat.", "warning")
	end
	self.Server.Client.BoatDataUpdated:Fire(player, getBoatDataPayload(player))
end

function BoatSpawnService:KnitInit() end
function BoatSpawnService:KnitStart()
	task.spawn(initializeSpawnPoints, self)
	
	local function onPlayerAdded(player)
		local function onCharacterAdded(character)
			task.spawn(autoSpawnBoatForPlayer, self, player)
		end
		player.CharacterAdded:Connect(onCharacterAdded)
		if player.Character then
			task.spawn(autoSpawnBoatForPlayer, self, player)
		end
	end

	self._trove:Add(Players.PlayerAdded:Connect(onPlayerAdded))
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end

	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		despawnPlayerBoat(player)
		boatCooldowns[player.UserId] = nil
	end))
	__print("[BOAT SPAWN SERVICE] Started")
end
function BoatSpawnService:Destroy() self._trove:Destroy() end
return BoatSpawnService

