-- SPAWN SERVICE
-- Layer 2 (Application) - Orchestrates player base spawn on first join
-- Replaces: SpawnAtDock.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))
local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))
local SpatialRules = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SpatialRules"))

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

local _baseCheck = workspace:FindFirstChild("Base")
if not _baseCheck then
	local SpawnService = Knit.CreateService({ Name = "SpawnService", Client = {} })
	function SpawnService:KnitInit() end
	function SpawnService:KnitStart() end
	return SpawnService
end

local MAX_WAIT_PLOT = 15
local CHAR_SETTLE_WAIT = 0.8
local SPAWN_Y_OFFSET = 3.5

-- Anti-cheat: speed & teleport enforcement
local NORMAL_WALKSPEED = 22
local MAX_STUDS_PER_SECOND = 80  -- max legit horizontal speed (16 ws + boat buffer)
local SPEED_CHECK_INTERVAL = 2   -- seconds between position samples
local playerPositions = {}        -- { [userId] = Vector3 }
local serverTeleporting = {}      -- { [userId] = true } while server is doing legit teleport

-- Lazy-load AntiCheatService
local _antiCheat = nil
local function getAntiCheat()
	if _antiCheat then return _antiCheat end
	local ok, svc = pcall(function() return Knit.GetService("AntiCheatService") end)
	if ok and svc then _antiCheat = svc end
	return _antiCheat
end

local hudTeleportCooldowns = {} -- { [userId] = lastTime } rate-limit for HUD teleport
local HUD_TELEPORT_COOLDOWN = 2 -- seconds between allowed HUD teleports
local HUD_PLOT_WAIT = 2 -- short grace period so first HUD click can wait for plot ownership

local SpawnService = Knit.CreateService({
	Name = "SpawnService",
	Client = {},
	_trove = Janitor.new(),
})

-- Enforce normal WalkSpeed on spawn (blocks speed hack)
local function enforceWalkSpeed(character, player)
	if ServerAdminConfig:IsAdmin(player) then return end
	local humanoid = character:FindFirstChildOfClass("Humanoid")
		or character:WaitForChild("Humanoid", 5)
	if humanoid then
		humanoid.WalkSpeed = NORMAL_WALKSPEED
	end
end

-- Monitor horizontal movement to detect teleport cheats
local function monitorCharacterMovement(player, character)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	if not hrp then return end

	playerPositions[player.UserId] = SpatialRules.Flatten(hrp.Position)

	while player.Parent and player.Character == character do
		task.wait(SPEED_CHECK_INTERVAL)
		if not player.Parent or player.Character ~= character then break end
		if serverTeleporting[player.UserId] then
			playerPositions[player.UserId] = SpatialRules.Flatten(hrp.Position)
			serverTeleporting[player.UserId] = nil -- Consume the flag safely
			continue
		end
		local newFlat = SpatialRules.Flatten(hrp.Position)
		local oldFlat = playerPositions[player.UserId]
		if oldFlat then
			local speed = SpatialRules.CalculateSpeed(newFlat, oldFlat, SPEED_CHECK_INTERVAL)
			if speed > MAX_STUDS_PER_SECOND then
				-- Teleport detected: reset character to last known safe position
				hrp.CFrame = CFrame.new(Vector3.new(oldFlat.X, hrp.Position.Y, oldFlat.Z))
				warn(string.format("[SECURITY] Teleport detected for %s (%.0f studs/s) - position reset.", player.Name, speed))
			else
				playerPositions[player.UserId] = newFlat
			end
		else
			playerPositions[player.UserId] = newFlat
		end
	end

	playerPositions[player.UserId] = nil
end

-- Find the plot model owned by a player
local function findPlotForPlayer(player)
	local bf = workspace:FindFirstChild("Base")
	if not bf then return nil, nil end
	for _, child in ipairs(bf:GetChildren()) do
		if child:IsA("Model") then
			local oid = child:GetAttribute("OwnerUserId")
			if oid and oid == player.UserId then
				return child:GetAttribute("PlotId") or child.Name, child
			end
		end
	end
	return nil, nil
end

-- Base: "Proximity Prompt Position Base" inside the spawn folder
local function getBaseCFrame(plotId, plotModel)
	local sf = workspace:FindFirstChild("BaseFishSpawn")
	if sf then
		local pf = sf:FindFirstChild(plotId)
		if pf then
			local bp = pf:FindFirstChild("Proximity Prompt Position Base")
			if bp then
				if bp:IsA("BasePart") then return bp.CFrame end
				if bp:IsA("CFrameValue") then return bp.Value end
			end
		end
	end
	-- Fallback: pivot of the plot model
	return plotModel and plotModel:GetPivot() or nil
end

-- Shop: GameSystemObject.ShopTeleportPosition
local SHOP_FALLBACK_CF = CFrame.new(264.108, 201.258, 1489.079)
local function getShopCFrame()
	local gso = workspace:FindFirstChild("GameSystemObject")
	if gso then
		local sp = gso:FindFirstChild("ShopTeleportPosition")
		if sp then
			if sp:IsA("BasePart") then return sp.CFrame end
			if sp:IsA("CFrameValue") then return sp.Value end
		end
	end
	return SHOP_FALLBACK_CF
end

local function getDockCFrame(plotId)
	local sf = workspace:FindFirstChild("BaseFishSpawn")
	if not sf then return nil end
	local pf = sf:FindFirstChild(plotId)
	if not pf then return nil end
	local dock = pf:FindFirstChild("DockTp") or pf:FindFirstChild("SpawnPointBoat")
	if not dock then return nil end
	if dock:IsA("BasePart") then return dock.CFrame end
	if dock:IsA("CFrameValue") then return dock.Value end
	return nil
end

local function clearSeatWelds(character)
	for _, obj in ipairs(character:GetDescendants()) do
		if (obj:IsA("Weld") or obj:IsA("WeldConstraint")) and obj.Name == "SeatWeld" then
			obj:Destroy()
		end
	end
end

local function detachFromSeat(character, humanoid)
	if not humanoid or not humanoid.SeatPart then return end

	humanoid.Sit = false
	humanoid.Jump = true
	humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
	clearSeatWelds(character)
	task.wait()

	if humanoid.SeatPart then
		humanoid.Sit = false
		humanoid:ChangeState(Enum.HumanoidStateType.GettingUp)
		clearSeatWelds(character)
		task.wait(0.1)
	end
end

local function waitForPlot(player, timeout)
	local bf = workspace:FindFirstChild("Base")
	if not bf then return nil end
	local deadline = tick() + (timeout or MAX_WAIT_PLOT)
	while tick() < deadline do
		for _, child in ipairs(bf:GetChildren()) do
			if child:IsA("Model") then
				local oid = child:GetAttribute("OwnerUserId")
				if oid and oid == player.UserId then
					return child:GetAttribute("PlotId") or child.Name, child
				end
			end
		end
		task.wait(0.25)
	end
	return nil
end

local function waitForCharacterReady(player, character)
	local hrp = character:WaitForChild("HumanoidRootPart", 5)
	local hum = character:WaitForChild("Humanoid", 5)
	if not hrp or not hum then return false end

	if not player:HasAppearanceLoaded() then
		local loaded = false
		local conn
		conn = player.CharacterAppearanceLoaded:Connect(function()
			loaded = true
			if conn then conn:Disconnect() end
		end)
		local start = tick()
		while not loaded and (tick() - start) < 1.5 do
			task.wait(0.1)
		end
		if conn then conn:Disconnect() end
	end

	task.wait(0.2) -- Extra buffer to ensure engine positioning finishes
	return true
end

local function teleportToBase(player)
	local plotId, plotModel = waitForPlot(player)
	if not plotId then return end
	
	local char = player.Character
	if not char then return end
	
	if not waitForCharacterReady(player, char) then return end
	
	local hrp = char:FindFirstChild("HumanoidRootPart")
	if not hrp then return end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return end
	local cf = getBaseCFrame(plotId, plotModel)
	if not cf then return end
	
	-- Reset main anti-cheat position tracking
	local ac = getAntiCheat()
	if ac then
		ac:ResetPositionTrack(player)
	end

	-- Anti-rubberband: Anchor character briefly during teleportation
	serverTeleporting[player.UserId] = true
	hrp.Anchored = true
	hrp.CFrame = cf + Vector3.new(0, SPAWN_Y_OFFSET, 0)
	
	task.wait(0.5) -- Allow time for CFrame and Anchored state to replicate to client
	
	if char.Parent and hrp.Parent then
		hrp.Anchored = false
	end
	
	task.delay(5.0, function()
		if serverTeleporting[player.UserId] then
			serverTeleporting[player.UserId] = nil
		end
	end)
end

-- HUD teleport: called by TeleportController client buttons (Base / Dock / Shop)
function SpawnService.Client:RequestHudTeleport(player, destination)
	if type(destination) ~= "string" then return false end
	destination = destination:lower()
	if destination ~= "base" and destination ~= "dock" and destination ~= "shop" then return false end

	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	local hum = char:FindFirstChildOfClass("Humanoid")
	if not hum or hum.Health <= 0 then return false end
	detachFromSeat(char, hum)

	local plotId, plotModel = findPlotForPlayer(player)
	if destination ~= "shop" and not plotId then
		local waitedPlotId = waitForPlot(player, HUD_PLOT_WAIT)
		if waitedPlotId then
			local refreshedPlotId, refreshedPlotModel = findPlotForPlayer(player)
			plotId = refreshedPlotId or waitedPlotId
			plotModel = refreshedPlotModel
		end
	end

	local cf = nil
	if destination == "base" then
		if not plotId then return false end
		cf = getBaseCFrame(plotId, plotModel)
	elseif destination == "dock" then
		if not plotId then return false end
		cf = getDockCFrame(plotId)
	elseif destination == "shop" then
		cf = getShopCFrame()
	end

	if not cf then return false end

	-- Rate limit after readiness checks so a transient first click does not burn the request.
	local now = os.clock()
	if hudTeleportCooldowns[player.UserId] and (now - hudTeleportCooldowns[player.UserId]) < HUD_TELEPORT_COOLDOWN then
		return false
	end
	hudTeleportCooldowns[player.UserId] = now

	-- Reset main anti-cheat position tracking
	local ac = getAntiCheat()
	if ac then
		ac:ResetPositionTrack(player)
	end

	-- Perform server-side teleport with anti-cheat flag set
	serverTeleporting[player.UserId] = true
	hrp.CFrame = cf + Vector3.new(0, SPAWN_Y_OFFSET, 0)
	task.delay(5.0, function()
		if serverTeleporting[player.UserId] then
			serverTeleporting[player.UserId] = nil
		end
	end)
	return true
end

local playerJanitors = {}

function SpawnService:KnitStart()
	local function setupPlayer(player)
		local pJanitor = Janitor.new()
		playerJanitors[player] = pJanitor

		pJanitor:Add(player.CharacterAdded:Connect(function(character)
			enforceWalkSpeed(character, player)
			task.spawn(monitorCharacterMovement, player, character)
			task.spawn(teleportToBase, player)
		end))
	end

	self._trove:Add(Players.PlayerAdded:Connect(setupPlayer))
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		playerPositions[player.UserId] = nil
		serverTeleporting[player.UserId] = nil
		hudTeleportCooldowns[player.UserId] = nil

		local pJanitor = playerJanitors[player]
		if pJanitor then
			pJanitor:Destroy()
			playerJanitors[player] = nil
		end
	end))

	for _, p in ipairs(Players:GetPlayers()) do
		setupPlayer(p)
		if p.Character then
			task.spawn(teleportToBase, p)
		end
	end
	print("[SPAWN SERVICE] Started")
end

function SpawnService:Destroy()
	for player, pJanitor in pairs(playerJanitors) do
		pJanitor:Destroy()
	end
	playerJanitors = nil
	self._trove:Destroy()
end

return SpawnService
