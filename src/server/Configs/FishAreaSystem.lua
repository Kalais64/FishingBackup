--[[
    FISH AREA SYSTEM
    Place in ReplicatedStorage/Modules/FishAreaSystem.lua
    
    Sistem untuk mendeteksi apakah posisi berada di dalam Fish Area tertentu
    dan memodifikasi chance ikan berdasarkan area tersebut.
    
    CARA PAKAI:
    1. Di FishingServer, saat mau kasih reward ikan:
       local FishAreaSystem = require(path.to.FishAreaSystem)
       local fishId, fishData = FishAreaSystem.GetRandomFishInArea(floaterPosition)
    
    2. Sistem akan otomatis:
       - Deteksi apakah floater ada di area khusus
       - Modifikasi rarity weights berdasarkan area
       - Tambahkan bonus chance untuk ikan tertentu
       - Return ikan yang sudah dimodifikasi chance-nya
]]

-- Server copy: reference sibling configs in same Configs folder

local FishAreaSystem = {}

-- Lazy load configs to avoid circular dependencies
local _FishConfig = nil
local _FishAreaConfig = nil
local _AfkFishingConfig = nil

local function getFishConfig()
	if not _FishConfig then
		_FishConfig = require(script.Parent:WaitForChild("FishConfig"))
	end
	return _FishConfig
end

local function getFishAreaConfig()
	if not _FishAreaConfig then
		_FishAreaConfig = require(script.Parent:WaitForChild("FishAreaConfig"))
	end
	return _FishAreaConfig
end

local function getAfkFishingConfig()
	if not _AfkFishingConfig then
		_AfkFishingConfig = require(script.Parent:WaitForChild("AfkFishingConfig"))
	end
	return _AfkFishingConfig
end

-- AREA DETECTION

-- Cache untuk FishArea parts (untuk performa)
local areaCache = {}
local cacheValid = false

-- Rebuild area cache dari workspace
local function rebuildAreaCache()
	areaCache = {}
	
	-- Model name di workspace adalah "Location" yang berisi folder Area1, Area2, dll
	local fishAreaModel = workspace:FindFirstChild("Location")
	if not fishAreaModel then
		return
	end
	
	-- Iterate through all area folders
	for _, areaFolder in ipairs(fishAreaModel:GetChildren()) do
		if areaFolder:IsA("Folder") or areaFolder:IsA("Model") then
			local areaName = areaFolder.Name
			areaCache[areaName] = {}
			
			-- Collect all parts in this area folder
			for _, child in ipairs(areaFolder:GetChildren()) do
				if child:IsA("BasePart") then
					table.insert(areaCache[areaName], child)
				end
			end
		end
	end
	
	cacheValid = true
end

-- Check if position is inside a part (simplified box check)
local function isPositionInPart(position, part)
	-- Convert position to part's local space
	local localPos = part.CFrame:PointToObjectSpace(position)
	local halfSize = part.Size / 2
	
	-- Check if within bounds
	return math.abs(localPos.X) <= halfSize.X
		and math.abs(localPos.Y) <= halfSize.Y
		and math.abs(localPos.Z) <= halfSize.Z
end

-- Get the area name that contains this position (if any)
function FishAreaSystem.GetAreaAtPosition(position)
	if not cacheValid then
		rebuildAreaCache()
	end
	
	for areaName, areaParts in pairs(areaCache) do
		for _, part in ipairs(areaParts) do
			if isPositionInPart(position, part) then
				return areaName
			end
		end
	end
	
	return nil -- Not in any special area
end

-- Check if position is in a specific area
function FishAreaSystem.IsPositionInArea(position, areaName)
	if not cacheValid then
		rebuildAreaCache()
	end
	
	local areaParts = areaCache[areaName]
	if not areaParts then return false end
	
	for _, part in ipairs(areaParts) do
		if isPositionInPart(position, part) then
			return true
		end
	end
	
	return false
end

-- FISH SELECTION WITH AREA MODIFIERS

-- Get modified rarity weights based on area and AFK status
local function getModifiedRarityWeights(areaName, isAfk)
	local FishConfig = getFishConfig()
	local FishAreaConfig = getFishAreaConfig()
	
	local modifiedWeights = {}
	
	-- Start with base weights
	for rarity, weight in pairs(FishConfig.RarityWeights) do
		modifiedWeights[rarity] = weight
	end
	
	-- Apply area multipliers if in an area
	if areaName then
		local areaConfig = FishAreaConfig.GetAreaConfig(areaName)
		if areaConfig and areaConfig.RarityMultipliers then
			for rarity, multiplier in pairs(areaConfig.RarityMultipliers) do
				if modifiedWeights[rarity] then
					modifiedWeights[rarity] = modifiedWeights[rarity] * multiplier
				end
			end
		end
	end
	
	-- Apply AFK multipliers if player is AFK
	if isAfk then
		local AfkFishingConfig = getAfkFishingConfig()
		if AfkFishingConfig and AfkFishingConfig.RarityMultipliers then
			for rarity, multiplier in pairs(AfkFishingConfig.RarityMultipliers) do
				if modifiedWeights[rarity] then
					modifiedWeights[rarity] = modifiedWeights[rarity] * multiplier
				end
			end
		end
	end
	
	return modifiedWeights
end

-- Get fish with bonus weights applied
local function getFishPoolWithBonuses(selectedRarity, areaName)
	local FishConfig = getFishConfig()
	local FishAreaConfig = getFishAreaConfig()
	
	local fishPool = {}
	local totalWeight = 0
	
	-- Bug #14: Build a set of locations in this area for fast lookup
	local areaLocations = {}
	if areaName then
		local locs = FishAreaConfig.GetLocationsInArea(areaName)
		for _, loc in ipairs(locs) do
			areaLocations[loc] = true
		end
	end
	
	-- Get all fish of the selected rarity
	for fishId, fishData in pairs(FishConfig.Fish) do
		if fishData.Rarity == selectedRarity then
			-- Base weight of 1 for each fish
			local weight = 1
			
			-- Add bonus weight if in special area
			if areaName then
				local bonus = FishAreaConfig.GetFishChanceBonus(areaName, fishId)
				weight = weight + bonus
			end
			
			-- Check location restriction
			-- Rules:
			-- 1. "Anywhere" fish can spawn everywhere (Open Waters or any area)
			-- 2. Fish with specific location can ONLY spawn in matching area
			-- 3. In Open Waters (areaName = nil), ONLY "Anywhere" fish can spawn
			-- NOTE: Semua aturan di atas hanya berlaku jika LOCATION_RESTRICTION_ENABLED = true.
			-- Jika false, semua ikan bisa muncul di mana saja.
			local location = fishData.Location or "Anywhere"
			local canSpawnHere = false
			
			if not FishAreaConfig.LOCATION_RESTRICTION_ENABLED then
				-- Toggle OFF: abaikan semua restriction, semua ikan boleh muncul
				canSpawnHere = true
			elseif location == "Anywhere" then
				-- "Anywhere" fish can spawn in any location
				canSpawnHere = true
			elseif areaName and areaLocations[location] then
				-- Check if fish location is in the area's location list
				-- e.g. fish Location="DeepSea" matches Area1 which has {"DeepSea","River"}
				canSpawnHere = true
			end
			-- If areaName is nil (Open Waters) and location is NOT "Anywhere", fish cannot spawn
			
			if canSpawnHere then
				table.insert(fishPool, {
					fishId = fishId,
					weight = weight
				})
				totalWeight = totalWeight + weight
			end
		end
	end
	
	return fishPool, totalWeight
end

-- Main function: Get random fish considering area modifiers and AFK status
-- @param position: Vector3 position of the floater
-- @param isAfk: boolean, true if player is in AFK mode (server-detected or client-reported)
-- @param playerLuck: number, player luck bonus percentage (e.g. 50 for +50% luck)
function FishAreaSystem.GetRandomFishInArea(position, isAfk, playerLuck)
	local FishConfig = getFishConfig()
	local FishAreaConfig = getFishAreaConfig()
	local AfkFishingConfig = getAfkFishingConfig()
	
	playerLuck = playerLuck or 0
	local luckMultiplier = 1 + (playerLuck / 100)
	
	-- Detect if position is in special area
	local areaName = nil
	if position then
		areaName = FishAreaSystem.GetAreaAtPosition(position)
	end
	
	-- Build a set of locations in this area for fast lookup
	local areaLocations = {}
	local areaConfig = nil
	if areaName then
		areaConfig = FishAreaConfig.GetAreaConfig(areaName)
		local locs = FishAreaConfig.GetLocationsInArea(areaName)
		for _, loc in ipairs(locs) do
			areaLocations[loc] = true
		end
	end
	
	local fishPool = {}
	local totalWeight = 0
	
	-- Evaluate all configured fish (except monsters which are only from events)
	for fishId, fishData in pairs(FishConfig.Fish) do
		if fishData.Rarity ~= "Monster" then
			local location = fishData.Location or "Anywhere"
			local canSpawnHere = false
			
			if not FishAreaConfig.LOCATION_RESTRICTION_ENABLED then
				-- Location restriction is disabled: all fish can spawn anywhere
				canSpawnHere = true
			elseif location == "Anywhere" then
				-- "Anywhere" fish can spawn anywhere
				canSpawnHere = true
			elseif areaName and areaLocations[location] then
				-- Fish matches one of the area's allowed locations
				canSpawnHere = true
			end
			
			if canSpawnHere then
				-- 1. Base weight is mathematically inverse to Odds (1 in X)
				local baseOdds = fishData.BaseOdds or 1000
				if baseOdds <= 0 then baseOdds = 1 end
				local weight = 1 / baseOdds
				
				-- 2. Apply Luck Multiplier (Rare to Secret rarity)
				if fishData.Rarity ~= "Common" and fishData.Rarity ~= "Uncommon" then
					weight = weight * luckMultiplier
				end
				
				-- 3. Apply Area Multipliers
				if areaName and areaConfig and areaConfig.RarityMultipliers then
					local areaMul = areaConfig.RarityMultipliers[fishData.Rarity] or 1.0
					weight = weight * areaMul
				end
				
				-- 4. Apply AFK Multipliers
				if isAfk and AfkFishingConfig and AfkFishingConfig.RarityMultipliers then
					local afkMul = AfkFishingConfig.RarityMultipliers[fishData.Rarity] or 1.0
					weight = weight * afkMul
				end
				
				-- 5. Apply Area Specific Chance Bonus (preserves spatial area compatibility)
				if areaName and areaConfig and areaConfig.FishChanceBonus then
					local areaBonus = areaConfig.FishChanceBonus[fishId] or 0
					if areaBonus > 0 then
						-- A bonus of +15 multiplies weight by 2.5x (1 + 1.5)
						weight = weight * (1 + (areaBonus / 10))
					end
				end
				
				table.insert(fishPool, {
					fishId = fishId,
					fishData = fishData,
					weight = weight
				})
				totalWeight = totalWeight + weight
			end
		end
	end
	
	-- FALLBACK LOGIC
	if totalWeight <= 0 or #fishPool == 0 then
		-- Ultimate fallback: gather all "Anywhere" Common fish
		fishPool = {}
		totalWeight = 0
		for fishId, fishData in pairs(FishConfig.Fish) do
			if fishData.Rarity == "Common" and (fishData.Location or "Anywhere") == "Anywhere" then
				local baseOdds = fishData.BaseOdds or 2
				local weight = 1 / baseOdds
				table.insert(fishPool, { fishId = fishId, fishData = fishData, weight = weight })
				totalWeight = totalWeight + weight
			end
		end
	end
	
	-- If still empty (should be impossible), return first fish
	if totalWeight <= 0 or #fishPool == 0 then
		local firstFish = next(FishConfig.Fish)
		return firstFish, FishConfig.Fish[firstFish], areaName
	end
	
	-- Weighted random selection
	local poolRandom = math.random() * totalWeight
	local poolCurrent = 0
	local selectedEntry = fishPool[1]
	
	for _, entry in ipairs(fishPool) do
		poolCurrent = poolCurrent + entry.weight
		if poolRandom <= poolCurrent then
			selectedEntry = entry
			break
		end
	end
	
	return selectedEntry.fishId, selectedEntry.fishData, areaName
end

-- UTILITY FUNCTIONS

-- Force rebuild cache (call if FishArea model changes at runtime)
function FishAreaSystem.RefreshAreaCache()
	cacheValid = false
	rebuildAreaCache()
end

-- Get info about current area at position
function FishAreaSystem.GetAreaInfo(position)
	local FishAreaConfig = getFishAreaConfig()
	
	local areaName = FishAreaSystem.GetAreaAtPosition(position)
	if not areaName then
		return nil
	end
	
	local areaConfig = FishAreaConfig.GetAreaConfig(areaName)
	return {
		Name = areaName,
		DisplayName = areaConfig and areaConfig.DisplayName or areaName,
		Description = areaConfig and areaConfig.Description or "",
		Color = areaConfig and areaConfig.Color or Color3.fromRGB(100, 100, 100)
	}
end

-- Initialize system
task.spawn(function()
	task.wait(1) -- Wait for workspace to be ready
	rebuildAreaCache()
end)

-- Watch for changes to Location model
task.spawn(function()
	local fishAreaModel = workspace:WaitForChild("Location", 30)
	if fishAreaModel then
		fishAreaModel.ChildAdded:Connect(function()
			task.wait(0.5)
			FishAreaSystem.RefreshAreaCache()
		end)
		fishAreaModel.ChildRemoved:Connect(function()
			task.wait(0.5)
			FishAreaSystem.RefreshAreaCache()
		end)
	end
end)

return FishAreaSystem
