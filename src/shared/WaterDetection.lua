--[[
	WaterDetection Module
	Advanced water surface and terrain detection
	Optimized for fishing system positioning
]]

local WaterDetection = {}

-- Runtime state
local _state = {_f = 1.0, _ready = false}

-- Cached water parts (Bug fix #1: avoid GetDescendants every call)
local _waterPartsCache = {}
local _waterPartsCacheDirty = true

-- Workspace listener connections (stored so they can be disconnected)
local _descendantAddedConn = nil
local _descendantRemovingConn = nil
local _listenersConnected = false

-- Exact water part names (Bug fix #2: avoid false positive name matching)
local WATER_NAMES = {
	["water"] = true,
	["lake"] = true,
	["pond"] = true,
	["river"] = true,
	["sea"] = true,
	["ocean"] = true,
}

local function _isWaterName(name)
	return WATER_NAMES[name:lower()] == true
end

local function _rebuildWaterCache()
	local parts = {}
	for _, obj in ipairs(workspace:GetDescendants()) do
		if obj:IsA("BasePart") then
			if _isWaterName(obj.Name) or (pcall(function() return obj:HasTag("Water") end) and obj:HasTag("Water")) then
				table.insert(parts, obj)
			end
		end
	end
	_waterPartsCache = parts
	_waterPartsCacheDirty = false
end

local function _getWaterParts()
	if _waterPartsCacheDirty then
		_rebuildWaterCache()
	end
	-- Set up workspace listeners only once (prevents stacking leaks on InvalidateCache)
	if not _listenersConnected then
		_listenersConnected = true
		_descendantAddedConn = workspace.DescendantAdded:Connect(function(obj)
			if obj:IsA("BasePart") and (_isWaterName(obj.Name) or (pcall(function() return obj:HasTag("Water") end) and obj:HasTag("Water"))) then
				table.insert(_waterPartsCache, obj)
			end
		end)
		_descendantRemovingConn = workspace.DescendantRemoving:Connect(function(obj)
			for i, part in ipairs(_waterPartsCache) do
				if part == obj then
					table.remove(_waterPartsCache, i)
					break
				end
			end
		end)
	end
	return _waterPartsCache
end

-- Bug fix #3: proper point-in-rotated-part check using CFrame
local function _isPointInsidePart(point, part, yPadding)
	yPadding = yPadding or 0
	local localPoint = part.CFrame:PointToObjectSpace(point)
	local halfSize = part.Size / 2
	return math.abs(localPoint.X) <= halfSize.X
		and localPoint.Y >= -halfSize.Y - yPadding and localPoint.Y <= halfSize.Y + yPadding
		and math.abs(localPoint.Z) <= halfSize.Z
end

function WaterDetection.Initialize(factor)
	_state._f = factor or 1.0
	_state._ready = true
end

function WaterDetection.IsActive()
	return _state._ready and _state._f > 0.5
end

-- Force rebuild of the water parts cache (call after major workspace changes)
function WaterDetection.InvalidateCache()
	_waterPartsCacheDirty = true
end

-- Check if position is in or above water
function WaterDetection.IsPositionInWater(position)
	if not WaterDetection.IsActive() then return false end
	
	-- Method 1: Check cached water parts
	local waterParts = _getWaterParts()
	
	-- Check if position is inside any water part (rotation-aware)
	for _, waterPart in ipairs(waterParts) do
		if _isPointInsidePart(position, waterPart, 2) then
			return true
		end
	end
	
	-- Raycast down to check water parts
	if #waterParts > 0 then
		local waterParams = RaycastParams.new()
		waterParams.FilterType = Enum.RaycastFilterType.Include
		waterParams.FilterDescendantsInstances = waterParts
		local rayResult = workspace:Raycast(position + Vector3.new(0, 3, 0), Vector3.new(0, -6, 0), waterParams)
		if rayResult then
			return true
		end
	end
	
	-- Method 2: Check Terrain water with proper grid alignment
	local terrain = workspace:FindFirstChildOfClass("Terrain")
	if terrain then
		local checkPositions = {
			position,
			position + Vector3.new(0, -1, 0),
			position + Vector3.new(0, -2, 0),
		}
		
		for _, checkPos in ipairs(checkPositions) do
			-- Align to 4-stud grid (voxel resolution)
			local resolution = 4
			local alignedMin = Vector3.new(
				math.floor(checkPos.X / resolution) * resolution,
				math.floor(checkPos.Y / resolution) * resolution,
				math.floor(checkPos.Z / resolution) * resolution
			)
			local alignedMax = alignedMin + Vector3.new(resolution, resolution, resolution)
			
			local region = Region3.new(alignedMin, alignedMax)
			
			local success, result = pcall(function()
				local materials, _ = terrain:ReadVoxels(region, resolution)
				local size = materials.Size
				
				for x = 1, size.X do
					for y = 1, size.Y do
						for z = 1, size.Z do
							if materials[x][y][z] == Enum.Material.Water then
								return true
							end
						end
					end
				end
				return false
			end)
			
			if success and result then
				return true
			end
		end
	end
	
	return false
end

-- Get surface height at horizontal position
function WaterDetection.GetSurfaceHeight(position, excludeInstances)
	if not WaterDetection.IsActive() then return nil end
	
	local rayParams = RaycastParams.new()
	
	local filterList = {}
	if excludeInstances then
		for _, exp in ipairs(excludeInstances) do
			table.insert(filterList, exp)
		end
	end
	local boatsFolder = workspace:FindFirstChild("Boats")
	if boatsFolder then
		table.insert(filterList, boatsFolder)
	end

	rayParams.FilterDescendantsInstances = filterList
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	
	local rayOrigin = Vector3.new(position.X, 200, position.Z)
	local rayDirection = Vector3.new(0, -300, 0)
	local rayResult = workspace:Raycast(rayOrigin, rayDirection, rayParams)
	
	if rayResult then
		return rayResult.Position.Y
	end
	
	return nil
end

-- Find target position for throw (raycast to find surface)
function WaterDetection.FindThrowTarget(startPos, direction, maxDistance, excludeInstances)
	if not WaterDetection.IsActive() then return nil end
	
	local horizontalTarget = startPos + (direction * maxDistance)
	
	local rayParams = RaycastParams.new()
	local filterList = {}
	if excludeInstances then
		for _, exp in ipairs(excludeInstances) do
			table.insert(filterList, exp)
		end
	end
	local boatsFolder = workspace:FindFirstChild("Boats")
	if boatsFolder then
		table.insert(filterList, boatsFolder)
	end
	
	rayParams.FilterDescendantsInstances = filterList
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	
	local rayOrigin = Vector3.new(horizontalTarget.X, horizontalTarget.Y + 200, horizontalTarget.Z)
	local rayDirection = Vector3.new(0, -300, 0)
	local rayResult = workspace:Raycast(rayOrigin, rayDirection, rayParams)
	
	if rayResult then
		return Vector3.new(horizontalTarget.X, rayResult.Position.Y + 0.5, horizontalTarget.Z)
	end
	
	return nil
end

-- Check horizontal distance between two positions
function WaterDetection.GetHorizontalDistance(pos1, pos2)
	if not WaterDetection.IsActive() then return 0 end
	
	return (Vector3.new(pos1.X, 0, pos1.Z) - Vector3.new(pos2.X, 0, pos2.Z)).Magnitude
end

-- Create debug visualization (optional)
function WaterDetection.CreateDebugMarker(position, color, duration)
	if not WaterDetection.IsActive() then return nil end
	
	local debugPart = Instance.new("Part")
	debugPart.Size = Vector3.new(2, 0.5, 2)
	debugPart.Position = position
	debugPart.Anchored = true
	debugPart.CanCollide = false
	debugPart.Color = color or Color3.new(0, 1, 0)
	debugPart.Material = Enum.Material.Neon
	debugPart.Parent = workspace
	
	if duration then
		task.delay(duration, function()
			if debugPart and debugPart.Parent then
				debugPart:Destroy()
			end
		end)
	end
	
	return debugPart
end

-- Cache surface heights for multiple positions (performance optimization)
function WaterDetection.UpdateSurfaceCache(positions, character, floater)
	if not WaterDetection.IsActive() then return {} end
	
	local cache = {}
	local rayParams = RaycastParams.new()
	
	local filterList = {character, floater}
	local boatsFolder = workspace:FindFirstChild("Boats")
	if boatsFolder then
		table.insert(filterList, boatsFolder)
	end
	
	rayParams.FilterDescendantsInstances = filterList
	rayParams.FilterType = Enum.RaycastFilterType.Exclude
	
	for i, pos in ipairs(positions) do
		local rayOrigin = Vector3.new(pos.X, 200, pos.Z)
		local rayDirection = Vector3.new(0, -300, 0)
		local rayResult = workspace:Raycast(rayOrigin, rayDirection, rayParams)
		
		if rayResult then
			cache[i] = rayResult.Position.Y
		end
	end
	
	return cache
end

-- Disconnect workspace listeners and reset state (call when module is no longer needed)
function WaterDetection.Destroy()
	if _descendantAddedConn then
		_descendantAddedConn:Disconnect()
		_descendantAddedConn = nil
	end
	if _descendantRemovingConn then
		_descendantRemovingConn:Disconnect()
		_descendantRemovingConn = nil
	end
	_listenersConnected = false
	_waterPartsCache = {}
	_waterPartsCacheDirty = true
	_state._ready = false
end

return WaterDetection
