--[[
    SPATIAL RULES (Domain Layer 4)
    Pure math module for distance and position calculations.
    Zero engine dependencies — testable without spawning a game.
    
    Used by: FishingRewardService, FishingReplicationService, TradeService,
             BoatSpawnService, SpawnService, AntiCheatService, and Controllers.
]]

local SpatialRules = {}

--- Check if two positions are within a given range (inclusive).
function SpatialRules.IsWithinRange(posA, posB, maxDistance)
	return (posA - posB).Magnitude <= maxDistance
end

--- Check if two positions exceed a given range.
function SpatialRules.ExceedsRange(posA, posB, maxDistance)
	return (posA - posB).Magnitude > maxDistance
end

--- Get the 3D distance between two positions.
function SpatialRules.GetDistance(posA, posB)
	return (posA - posB).Magnitude
end

--- Get horizontal-only distance (Y axis zeroed out).
function SpatialRules.GetHorizontalDistance(posA, posB)
	local flatA = Vector3.new(posA.X, 0, posA.Z)
	local flatB = Vector3.new(posB.X, 0, posB.Z)
	return (flatA - flatB).Magnitude
end

--- Check if two positions are within a given horizontal range (Y ignored).
function SpatialRules.IsWithinHorizontalRange(posA, posB, maxDistance)
	return SpatialRules.GetHorizontalDistance(posA, posB) <= maxDistance
end

--- Check if two positions exceed a given horizontal range (Y ignored).
function SpatialRules.ExceedsHorizontalRange(posA, posB, maxDistance)
	return SpatialRules.GetHorizontalDistance(posA, posB) > maxDistance
end

--- Flatten a position to the horizontal plane (Y = 0).
function SpatialRules.Flatten(pos)
	return Vector3.new(pos.X, 0, pos.Z)
end

--- Calculate speed from two positions and a time delta.
--- Returns 0 if dt is zero or negative.
function SpatialRules.CalculateSpeed(posA, posB, dt)
	if dt <= 0 then return 0 end
	return (posA - posB).Magnitude / dt
end

--- Find the index and distance of the nearest position from an array of positions.
--- positions: array of Vector3.
--- Returns: bestIndex, bestDistance (or nil, math.huge if empty).
function SpatialRules.FindNearest(origin, positions)
	local bestIndex = nil
	local bestDist = math.huge
	for i, pos in ipairs(positions) do
		local dist = (origin - pos).Magnitude
		if dist < bestDist then
			bestDist = dist
			bestIndex = i
		end
	end
	return bestIndex, bestDist
end

return SpatialRules
