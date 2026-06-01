-- BOAT MANAGER SERVICE
-- Replaces: BoatManager.server.lua (277 lines)
-- Handles boat welding, physics movement, and legacy script cleanup
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local CollectionService = game:GetService("CollectionService")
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

local BOAT_TAG = "Boat"
local DEFAULT_SETTINGS = { MaxSpeed=200, Acceleration=2, TurnSpeed=0.05, ProximityRadius=130, EmptyYOffset=-2.3, OccupiedYOffset=-2.3 }
local activeBoats = {}

local BoatManagerService = Knit.CreateService({ Name = "BoatManagerService", Client = {}, _trove = Janitor.new() })

local function weldModel(model)
	local parts = {}
	for _, p in ipairs(model:GetDescendants()) do if p:IsA("BasePart") then table.insert(parts, p) end end
	local pp = model.PrimaryPart or model:FindFirstChild("Drive") or model:FindFirstChild("Body") or parts[1]
	if not pp then return end
	for _, p in ipairs(parts) do
		if p ~= pp then
			local w = p:FindFirstChild("BoatWeld") or Instance.new("WeldConstraint")
			w.Name="BoatWeld"; w.Part0=pp; w.Part1=p; w.Parent=p; p.Anchored=false
		end
	end
	pp.Anchored = false
end

local function handleBoatMovement(boat)
	local ds = boat:FindFirstChild("Drive") or boat:FindFirstChildWhichIsA("VehicleSeat", true)
	if not ds or not ds:IsA("VehicleSeat") then return end
	local bv = ds:FindFirstChildOfClass("BodyVelocity") or Instance.new("BodyVelocity"); bv.MaxForce=Vector3.new(math.huge,0,math.huge); bv.Velocity=Vector3.zero; bv.Parent=ds
	local bg = ds:FindFirstChildOfClass("BodyGyro") or Instance.new("BodyGyro"); bg.MaxTorque=Vector3.new(math.huge,math.huge,math.huge); bg.CFrame=CFrame.new(ds.Position)*CFrame.Angles(0,math.rad(ds.Orientation.Y),0); bg.D=1500; bg.P=25000; bg.Parent=ds
	local bp = ds:FindFirstChildOfClass("BodyPosition") or Instance.new("BodyPosition"); bp.MaxForce=Vector3.new(0,math.huge,0); bp.Position=ds.Position; bp.D=1200; bp.P=20000; bp.Parent=ds
	local sf = ds:FindFirstChild("Settings")
	local function gs(n)
		if n == "MaxSpeed" then return ds.MaxSpeed end
		local attr = ds:GetAttribute(n)
		if attr then return attr end
		if sf then local v = sf:FindFirstChild(n); if v then return v.Value end end
		return DEFAULT_SETTINGS[n]
	end
	local cs = 0; local wly = ds.Position.Y
	local printDebounce = false
	local conn = RunService.Heartbeat:Connect(function()
		if not boat.Parent then return end
		local occ = ds.Occupant
		if occ then
			bg.MaxTorque=Vector3.new(math.huge,math.huge,math.huge); bp.MaxForce=Vector3.new(0,math.huge,0)
			local ms,ac,ts = gs("MaxSpeed"), gs("Acceleration"), gs("TurnSpeed")
			
			if not printDebounce then
				printDebounce = true
				warn(string.format("[BOAT MANAGER] Player entered seat of: %s", tostring(boat.Name)))
				warn(string.format("[BOAT MANAGER] ds.MaxSpeed: %s | gs('MaxSpeed'): %s | sf folder exists: %s", tostring(ds.MaxSpeed), tostring(ms), tostring(sf ~= nil)))
				warn(string.format("[BOAT MANAGER] Acceleration: %s | TurnSpeed: %s", tostring(ac), tostring(ts)))
			end
			
			local cappedMs = ms
			local t = ds.Throttle
			if t==1 then cs=math.min(cs+ac,cappedMs) elseif t==-1 then cs=math.max(cs-ac,-cappedMs/2) else cs=cs*0.95; if math.abs(cs)<0.1 then cs=0 end end
			local look = ds.CFrame.LookVector
			local direction = Vector3.new(look.X, 0, look.Z)
			if direction.Magnitude > 0 then
				direction = direction.Unit
			end
			local currentVy = ds.AssemblyLinearVelocity.Y
			local maxHorizontalSpeed = math.sqrt(math.max(0, cappedMs^2 - currentVy^2))
			local targetSpeed = math.clamp(cs, -maxHorizontalSpeed, maxHorizontalSpeed)
			bv.MaxForce=Vector3.new(math.huge,0,math.huge); bv.Velocity=direction*targetSpeed
			local st=ds.Steer; if st~=0 then bg.CFrame=bg.CFrame*CFrame.Angles(0,-st*ts,0) end
			bp.Position=Vector3.new(ds.Position.X,wly+gs("OccupiedYOffset"),ds.Position.Z)
		else
			if printDebounce then
				printDebounce = false
				warn(string.format("[BOAT MANAGER] Player exited seat of: %s", tostring(boat.Name)))
			end
			cs=0; bv.Velocity=Vector3.zero; bv.MaxForce=Vector3.zero
			bg.MaxTorque=Vector3.new(math.huge,0,math.huge); bp.MaxForce=Vector3.new(0,math.huge,0)
			bp.Position=Vector3.new(ds.Position.X,wly+gs("EmptyYOffset"),ds.Position.Z)
		end
	end)
	activeBoats[boat] = conn
end

local function setupBoat(boat)
	if activeBoats[boat] then return end
	activeBoats[boat] = "initializing"

	-- Calculate depth of the boat hull below the seat center to set dynamic Y offsets
	local maxDepthBelowSeat = 0
	local ds = boat:FindFirstChild("Drive") or boat:FindFirstChildWhichIsA("VehicleSeat", true)
	if ds then
		for _, part in ipairs(boat:GetDescendants()) do
			if part:IsA("BasePart") and part ~= ds and not part:IsDescendantOf(ds) then
				local partBottom = part.Position.Y - (part.Size.Y / 2)
				local depth = ds.Position.Y - partBottom
				if depth > maxDepthBelowSeat then
					maxDepthBelowSeat = depth
				end
			end
		end

		if maxDepthBelowSeat > 0 then
			local depthDifference = maxDepthBelowSeat - 1.2
			local baseOffset = -2.3
			local calculatedOffset = math.clamp(baseOffset + depthDifference, -6.0, 0.5)

			ds:SetAttribute("EmptyYOffset", calculatedOffset)
			ds:SetAttribute("OccupiedYOffset", calculatedOffset)

			warn(string.format("[BOAT MANAGER SERVICE] Calculated hull depth below seat for %s: %.2f studs. Dynamic YOffset: %.2f", boat.Name, maxDepthBelowSeat, calculatedOffset))
		end
	end
	
	for _, c in ipairs(boat:GetDescendants()) do
		if c:IsA("LuaSourceContainer") then 
			warn("[BOAT MANAGER SERVICE] Destroying legacy script: " .. c:GetFullName())
			c.Enabled=false
			task.defer(function() if c.Parent then c:Destroy() end end) 
		elseif c:IsA("BodyVelocity") or c:IsA("BodyGyro") or c:IsA("BodyPosition") or c:IsA("RocketPropulsion") or c:IsA("BodyThrust") or c:IsA("BodyForce") then
			c:Destroy()
		end
	end
	-- Clean up any joints that connect to parts outside the boat (prevents external weld teleportation)
	for _, joint in ipairs(boat:GetDescendants()) do
		if joint:IsA("JointInstance") or joint:IsA("WeldConstraint") then
			local p0 = joint.Part0
			local p1 = joint.Part1
			if p0 and not p0:IsDescendantOf(boat) then
				warn("[BOAT MANAGER SERVICE] Destroying external weld Part0: " .. joint:GetFullName() .. " connected to " .. p0:GetFullName())
				joint:Destroy()
			elseif p1 and not p1:IsDescendantOf(boat) then
				warn("[BOAT MANAGER SERVICE] Destroying external weld Part1: " .. joint:GetFullName() .. " connected to " .. p1:GetFullName())
				joint:Destroy()
			end
		end
	end

	-- Temporarily disable collision to prevent initial flinging/bouncing due to overlap with character/dock
	local originalCanCollide = {}
	for _, part in ipairs(boat:GetDescendants()) do
		if part:IsA("BasePart") then
			originalCanCollide[part] = part.CanCollide
			part.CanCollide = false
		end
	end

	task.wait(0.1); weldModel(boat)
	-- If no VehicleSeat found, anchor the primary part so the boat doesn't fall through the world
	local hasSeat = boat:FindFirstChild("Drive") or boat:FindFirstChildWhichIsA("VehicleSeat", true)
	if not hasSeat then
		local pp = boat.PrimaryPart or boat:FindFirstChildWhichIsA("BasePart")
		if pp then
			pp.Anchored = true
			warn("[BOAT MANAGER SERVICE] No VehicleSeat found in boat '" .. boat.Name .. "' — primary part anchored to prevent sinking. Add a VehicleSeat named 'Drive' to the boat model.")
		end
	else
		handleBoatMovement(boat)
	end

	-- Restore collision states after a brief delay so the boat has settled in the water
	task.delay(0.5, function()
		if boat.Parent then
			for part, wasCollidable in pairs(originalCanCollide) do
				if part.Parent then
					part.CanCollide = wasCollidable
				end
			end
		end
	end)
	for _, d in ipairs(boat:GetDescendants()) do if d:IsA("ProximityPrompt") then d.Enabled=false end end
	boat.AncestryChanged:Connect(function(_, p) if not p and activeBoats[boat] then if typeof(activeBoats[boat])=="RBXScriptConnection" then activeBoats[boat]:Disconnect() end; activeBoats[boat]=nil end end)
end

function BoatManagerService:KnitInit() end

function BoatManagerService:KnitStart()
	task.delay(1, function()
		local bf = workspace:FindFirstChild("Boats")
		if bf then
			for _, b in ipairs(bf:GetChildren()) do if b:IsA("Model") then setupBoat(b) end end
			self._trove:Add(bf.ChildAdded:Connect(function(b) if b:IsA("Model") then task.wait(0.2); setupBoat(b) end end))
		end
		self._trove:Add(CollectionService:GetInstanceAddedSignal(BOAT_TAG):Connect(setupBoat))
		for _, b in ipairs(CollectionService:GetTagged(BOAT_TAG)) do setupBoat(b) end
	end)
	print("[BOAT MANAGER SERVICE] Started")
end

function BoatManagerService:Destroy()
	for b, c in pairs(activeBoats) do if typeof(c)=="RBXScriptConnection" then c:Disconnect() end end
	self._trove:Destroy()
end
return BoatManagerService
