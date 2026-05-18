--[[
FISH SWIM CONTROLLER - Direct CFrame per Part
    Moves ALL parts every frame using stored offsets.
    No PivotTo, no Welds, no physics = 100% reliable.
    
    MULTIPLAYER-SAFE:
    - Each client runs its own FishSwimController on its LOCAL clones
    - No server-side mutation from this module
    - Safe to run independently on each client without sync issues
]]

local FishSwimController = {}
local AquariumConfig = nil

local DEBUG_ENABLED = false -- Set to true to enable debug output
local __print = print
local __warn = warn

local function gatedPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function gatedWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = gatedPrint
local warn = gatedWarn

function FishSwimController.Init(config)
	AquariumConfig = config
	print("[FISH SWIM CONTROLLER] Initialized (All-Parts Direct CFrame, Multiplayer-Safe)")
end

-- NAME RESOLUTION
function FishSwimController.ResolveFishModelName(fishId)
	return fishId:gsub("_", " ")
end

function FishSwimController.FindFishTemplate(fishModelsFolder, fishId)
	if not fishModelsFolder then return nil end
	local spaceName = FishSwimController.ResolveFishModelName(fishId)
	local template = fishModelsFolder:FindFirstChild(spaceName) or fishModelsFolder:FindFirstChild(fishId)
	if template then return template end
	for _, child in ipairs(fishModelsFolder:GetChildren()) do
		if child.Name:lower() == spaceName:lower() or child.Name:lower() == fishId:lower() then
			return child
		end
	end
	return nil
end

-- HELPERS
local function saveOriginalTransparencies(model)
	local map = {}
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			map[desc] = desc.Transparency
		end
	end
	return map
end

function FishSwimController.GenerateRandomTarget(fishState)
	local cf = fishState.aquariumCF
	local hs = fishState.aquariumHalfSize
	local localOffset = Vector3.new(
		(math.random() * 2 - 1) * (hs.X * 0.85),
		(math.random() * 2 - 1) * (hs.Y * 0.7),
		(math.random() * 2 - 1) * (hs.Z * 0.85)
	)
	return (cf * CFrame.new(localOffset)).Position
end

-- CLAMP TO BOUNDS
-- Prevent fish from swimming outside the aquarium
local function clampPositionToBounds(position, aquariumCF, halfSize)
	-- Convert position to local space
	local localPos = aquariumCF:Inverse() * CFrame.new(position)
	local lp = localPos.Position
	
	-- Clamp to bounds with small margin
	local margin = 0.5
	local clampedLocal = Vector3.new(
		math.clamp(lp.X, -halfSize.X + margin, halfSize.X - margin),
		math.clamp(lp.Y, -halfSize.Y + margin, halfSize.Y - margin),
		math.clamp(lp.Z, -halfSize.Z + margin, halfSize.Z - margin)
	)
	
	return (aquariumCF * CFrame.new(clampedLocal)).Position
end

-- CREATE FISH
function FishSwimController.CreateFish(model, fishId, rarity, aquariumCF, aquariumSize)
	if not AquariumConfig then return nil end

	-- Find anchor point (first BasePart)
	local rootPart = model.PrimaryPart or model:FindFirstChildWhichIsA("BasePart", true)
	if not rootPart then
		warn("[FISH] No BasePart in ".. model.Name)
		return nil
	end
	model.PrimaryPart = rootPart

	-- ANCHOR all parts and collect their offsets relative to rootPart
	local partOffsets = {} -- { [BasePart] = CFrame offset from rootPart }
	local rootCF = rootPart.CFrame
	local partCount = 0

	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Anchored = true
			desc.CanCollide = false
			-- Store offset: how this part sits relative to rootPart
			partOffsets[desc] = rootCF:Inverse() * desc.CFrame
			partCount = partCount + 1
		end
	end

	-- Speed
	local baseSpeed = AquariumConfig.FishSwimSpeed or 6.0
	if AquariumConfig.RaritySwimSpeed and AquariumConfig.RaritySwimSpeed[rarity] then
		baseSpeed = AquariumConfig.RaritySwimSpeed[rarity]
	end
	
	-- Add some random variation to each fish
	local speedVar = AquariumConfig.FishSwimSpeedVariation or 0.2
	baseSpeed = baseSpeed * (1 + (math.random() * 2 - 1) * speedVar)

	-- Bounds
	local padding = AquariumConfig.SwimBoundsPadding or 1.5
	local halfSize = Vector3.new(
		math.max(aquariumSize.X / 2 - padding, 1),
		math.max(aquariumSize.Y / 2 - padding, 1),
		math.max(aquariumSize.Z / 2 - padding, 1)
	)

	local initialPos = rootPart.CFrame.Position
	-- Clamp initial position to bounds (safety check)
	initialPos = clampPositionToBounds(initialPos, aquariumCF, halfSize)
	
	-- Measure fish size for wiggle scaling
	local fishExtents = model:GetExtentsSize()
	local fishLength = math.max(fishExtents.X, fishExtents.Y, fishExtents.Z)
	local wiggleMin = AquariumConfig.WiggleFullSizeThreshold or 3
	local wiggleMax = AquariumConfig.WiggleZeroSizeThreshold or 6
	local wiggleScale = math.clamp(1 - (fishLength - wiggleMin) / (wiggleMax - wiggleMin), 0, 1)

	local initDir = Vector3.new(math.random()*2-1, (math.random()-0.5)*0.3, math.random()*2-1)
	if initDir.Magnitude < 0.01 then initDir = Vector3.new(1, 0, 0) end
	initDir = initDir.Unit

	local fishState = {
		model = model,
		rootPart = rootPart,
		partOffsets = partOffsets,
		fishId = fishId,
		baseSpeed = baseSpeed,
		turnSpeed = AquariumConfig.FishTurnSpeed or 2.5,
		position = initialPos,
		direction = initDir,
		
		-- Size-based wiggle
		fishLength = fishLength,
		wiggleScale = wiggleScale, -- 1.0 = full wiggle, 0.0 = no wiggle
		
		-- Animation States
		currentYaw = 0,
		currentPitch = 0,
		currentRoll = 0,
		lastYaw = nil,
		animTime = math.random() * 10, -- random start phase
		cycleTime = math.random() * 10, -- for burst/glide

		aquariumCF = aquariumCF,
		aquariumHalfSize = halfSize,

		currentTarget = nil,
		visible = true,
		lodLevel = 0,
		origTransparencies = saveOriginalTransparencies(model),
	}

	fishState.currentTarget = FishSwimController.GenerateRandomTarget(fishState)
	
	-- Initial Orientation
	local lookCF = CFrame.lookAt(Vector3.zero, initDir)
	local rx, ry, rz = lookCF:ToOrientation()
	fishState.currentYaw = ry
	fishState.currentPitch = rx

	warn(string.format("[FISH CREATED] %s | parts=%d | speed=%.1f | length=%.1f | wiggle=%.0f%% | pos=%.0f,%.0f,%.0f",
		fishId, partCount, baseSpeed, fishLength, wiggleScale * 100, initialPos.X, initialPos.Y, initialPos.Z))

	return fishState
end

-- FISH
function FishSwimController.UpdateFish(fishState, dt)
	local rootPart = fishState.rootPart
	if not rootPart or not rootPart.Parent then return end

	dt = math.min(dt, 0.1) -- Cap dt for stability
	fishState.animTime = fishState.animTime + dt
	fishState.cycleTime = fishState.cycleTime + dt

	-- 1. Burst & Glide Logic
	local burstDur = AquariumConfig.BurstDuration or 2.0
	local glideDur = AquariumConfig.GlideDuration or 1.5
	local totalCycle = burstDur + glideDur
	local cyclePos = fishState.cycleTime % totalCycle
	
	local speedMult = 1.0
	if cyclePos < burstDur then
		-- Fast phase (Burst)
		local t = cyclePos / burstDur
		local startSpeed = AquariumConfig.BurstSpeedMultiplier or 1.5
		speedMult = startSpeed + (1.0 - startSpeed) * t
	else
		-- Slow phase (Glide)
		local t = (cyclePos - burstDur) / glideDur
		local endSpeed = AquariumConfig.GlideSpeedMultiplier or 0.6
		speedMult = 1.0 + (endSpeed - 1.0) * t
	end
	
	local currentSpeed = fishState.baseSpeed * speedMult

	-- 2. Target Navigation
	local toTarget = fishState.currentTarget - fishState.position
	local dist = toTarget.Magnitude

	if dist < (AquariumConfig.FishArrivalThreshold or 2.0) then
		fishState.currentTarget = FishSwimController.GenerateRandomTarget(fishState)
		toTarget = fishState.currentTarget - fishState.position
		dist = toTarget.Magnitude
	end

	if dist > 0.01 then
		local targetDir = toTarget.Unit

		-- Smooth turn (Lerp direction)
		local alpha = math.clamp(fishState.turnSpeed * dt, 0, 1)
		fishState.direction = fishState.direction:Lerp(targetDir, alpha).Unit

		-- Move position
		fishState.position = fishState.position + fishState.direction * (currentSpeed * dt)
	end
	
	-- 2.5. Clamp position to aquarium bounds (prevents fish from escaping)
	fishState.position = clampPositionToBounds(
		fishState.position, 
		fishState.aquariumCF, 
		fishState.aquariumHalfSize
	)

	-- 3. Calculate Orientation (Yaw, Pitch, Roll)
	local lookCF = CFrame.lookAt(Vector3.zero, fishState.direction)
	local targetPitch, targetYaw, _ = lookCF:ToOrientation()
	
	-- Handle Yaw wrapping and smoothing
	if not fishState.lastYaw then fishState.lastYaw = targetYaw end
	local yawDiff = targetYaw - fishState.lastYaw
	if yawDiff > math.pi then yawDiff = yawDiff - (math.pi * 2)
	elseif yawDiff < -math.pi then yawDiff = yawDiff + (math.pi * 2) end
	
	-- state Yaw/Pitch (Smoothed)
	local rotLerpAlpha = math.clamp(dt * 10, 0, 1)
	fishState.currentYaw = fishState.currentYaw + (targetYaw - fishState.currentYaw) * rotLerpAlpha
	
	-- Stable Pitch with smoothing
	local clampedTargetPitch = math.clamp(targetPitch, math.rad(-45), math.rad(45))
	fishState.currentPitch = fishState.currentPitch + (clampedTargetPitch - fishState.currentPitch) * rotLerpAlpha
	
	-- 4. Stable Banking (Roll)
	-- Use a smoothed angular velocity approach for banking
	local bankingSens = AquariumConfig.BankingSensitivity or 2.0
	local maxBank = math.rad(AquariumConfig.BankingMaxAngle or 20)
	
	-- Use the raw difference divided by dt BUT heavily smoothed to prevent jitter
	local angularVel = yawDiff / math.max(dt, 0.001)
	local desiredRoll = math.clamp(-angularVel * (bankingSens * 0.1), -maxBank, maxBank)
	
	-- Heavy smoothing on Roll to eliminate vibration
	local rollLerpAlpha = math.clamp(dt * 3, 0, 1)
	fishState.currentRoll = fishState.currentRoll + (desiredRoll - fishState.currentRoll) * rollLerpAlpha
	fishState.lastYaw = targetYaw

	-- 5. Apply Procedural Wiggle (Reduced amplitude to prevent 'glitchy' look)
	-- Large fish get less wiggle to avoid unnatural vibrating
	local wagFreq = AquariumConfig.TailWagFrequency or 3.0
	local wagAngle = math.rad((AquariumConfig.TailWagAngle or 10) * 0.6) * fishState.wiggleScale
	local dynamicFreq = wagFreq * (0.6 + speedMult * 0.4)
	local wiggle = math.sin(fishState.animTime * dynamicFreq * math.pi * 2) * wagAngle

	-- 6. Final CFrame Assembly
	if fishState.visible then
		local finalRot = CFrame.fromEulerAnglesYXZ(fishState.currentPitch, fishState.currentYaw, fishState.currentRoll)
		finalRot = finalRot * CFrame.Angles(0, wiggle, 0)
		
		local newRootCF = CFrame.new(fishState.position) * finalRot

		for part, offset in pairs(fishState.partOffsets) do
			if part and part.Parent then
				part.CFrame = newRootCF * offset
			end
		end
	end
end

-- LOD SYSTEM
function FishSwimController.UpdateLOD(fishStates, cameraPosition)
	local invisDist = (AquariumConfig and AquariumConfig.LODInvisibleDistance) or 300

	for _, fishState in ipairs(fishStates) do
		if not fishState.rootPart or not fishState.rootPart.Parent then continue end

		local dist = (fishState.position - cameraPosition).Magnitude
		local shouldBeVisible = dist < invisDist

		if shouldBeVisible ~= fishState.visible then
			fishState.visible = shouldBeVisible
			for part, _ in pairs(fishState.partOffsets) do
				if part and part.Parent then
					part.Transparency = shouldBeVisible and (fishState.origTransparencies[part] or 0) or 1
				end
			end
		end
	end
end

function FishSwimController.DestroyFish(fishState)
	if fishState and fishState.model and fishState.model.Parent then
		fishState.model:Destroy()
	end
end

return FishSwimController
