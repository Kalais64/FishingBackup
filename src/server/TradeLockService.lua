local TradeLockService = {}

local lockedFish = setmetatable({}, { __mode = "k" })
local lockedInstances = setmetatable({}, { __mode = "k" })

function TradeLockService:GetLockedCount(player, fishId)
	if not player or type(fishId) ~= "string" then
		return 0
	end

	local playerLocks = lockedFish[player]
	if not playerLocks then
		return 0
	end

	return playerLocks[fishId] or 0
end

function TradeLockService:GetLockedFish(player)
	return lockedFish[player] or {}
end

function TradeLockService:GetLockedInstanceIds(player, fishId)
	local result = {}
	if not player or type(fishId) ~= "string" then
		return result
	end

	local playerLocks = lockedInstances[player]
	local fishLocks = playerLocks and playerLocks[fishId]
	if not fishLocks then
		return result
	end

	for instanceId in pairs(fishLocks) do
		result[instanceId] = true
	end

	return result
end

function TradeLockService:IsFishInstanceLocked(player, fishId, instanceId)
	if not player or type(fishId) ~= "string" or type(instanceId) ~= "string" then
		return false
	end

	local playerLocks = lockedInstances[player]
	local fishLocks = playerLocks and playerLocks[fishId]
	return fishLocks and fishLocks[instanceId] == true or false
end

function TradeLockService:LockFish(player, fishId, amount)
	if not player or type(fishId) ~= "string" or type(amount) ~= "number" or amount <= 0 then
		return false
	end

	lockedFish[player] = lockedFish[player] or {}
	lockedFish[player][fishId] = (lockedFish[player][fishId] or 0) + math.floor(amount)
	return true
end

function TradeLockService:LockFishInstance(player, fishId, instanceId)
	if not player or type(fishId) ~= "string" or type(instanceId) ~= "string" or instanceId == "" then
		return false
	end

	lockedInstances[player] = lockedInstances[player] or {}
	lockedInstances[player][fishId] = lockedInstances[player][fishId] or {}
	if lockedInstances[player][fishId][instanceId] then
		return false
	end

	lockedInstances[player][fishId][instanceId] = true
	lockedFish[player] = lockedFish[player] or {}
	lockedFish[player][fishId] = (lockedFish[player][fishId] or 0) + 1
	return true
end

function TradeLockService:UnlockFish(player, fishId, amount)
	if not player or type(fishId) ~= "string" or type(amount) ~= "number" or amount <= 0 then
		return false
	end

	local playerLocks = lockedFish[player]
	if not playerLocks then
		return false
	end

	local newCount = math.max(0, (playerLocks[fishId] or 0) - math.floor(amount))
	if newCount <= 0 then
		playerLocks[fishId] = nil
	else
		playerLocks[fishId] = newCount
	end

	if next(playerLocks) == nil then
		lockedFish[player] = nil
	end

	return true
end

function TradeLockService:UnlockFishInstance(player, fishId, instanceId)
	if not player or type(fishId) ~= "string" or type(instanceId) ~= "string" or instanceId == "" then
		return false
	end

	local playerLocks = lockedInstances[player]
	local fishLocks = playerLocks and playerLocks[fishId]
	if not fishLocks or not fishLocks[instanceId] then
		return false
	end

	fishLocks[instanceId] = nil
	if next(fishLocks) == nil then
		playerLocks[fishId] = nil
	end
	if playerLocks and next(playerLocks) == nil then
		lockedInstances[player] = nil
	end

	self:UnlockFish(player, fishId, 1)
	return true
end

function TradeLockService:UnlockAll(player)
	if not player then
		return false
	end

	lockedFish[player] = nil
	lockedInstances[player] = nil
	return true
end

return TradeLockService
