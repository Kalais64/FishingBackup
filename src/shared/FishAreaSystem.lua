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

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FishAreaSystem = {}

-- Lazy load configs to avoid circular dependencies
local _FishConfig = nil
local _FishAreaConfig = nil
local _AfkFishingConfig = nil

local function getFishConfig()
	if not _FishConfig then
		local Modules = ReplicatedStorage:WaitForChild("Modules")
		_FishConfig = require(Modules:WaitForChild("FishConfig"))
	end
	return _FishConfig
end

local function getFishAreaConfig()
	if not _FishAreaConfig then
		local Modules = ReplicatedStorage:WaitForChild("Modules")
		_FishAreaConfig = require(Modules:WaitForChild("FishAreaConfig"))
	end
	return _FishAreaConfig
end

local function getAfkFishingConfig()
	if not _AfkFishingConfig then
		local Modules = ReplicatedStorage:WaitForChild("Modules")
		_AfkFishingConfig = require(Modules:WaitForChild("AfkFishingConfig"))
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
function FishAreaSystem.GetRandomFishInArea(position, isAfk)
	local FishConfig = getFishConfig()
	local FishAreaConfig = getFishAreaConfig()
	
	-- Detect if position is in special area
	local areaName = nil
	if position then
		areaName = FishAreaSystem.GetAreaAtPosition(position)
	end
	
	-- Get modified rarity weights (with AFK multipliers if applicable)
	local modifiedWeights = getModifiedRarityWeights(areaName, isAfk)
	
	-- Calculate total weight
	local totalWeight = 0
	for _, weight in pairs(modifiedWeights) do
		totalWeight = totalWeight + weight
	end
	
	-- Random selection for rarity
	local random = math.random() * totalWeight
	local currentWeight = 0
	local selectedRarity = "Common"
	
	for rarity, weight in pairs(modifiedWeights) do
		currentWeight = currentWeight + weight
		if random <= currentWeight then
			selectedRarity = rarity
			break
		end
	end
	
	-- Get fish pool with bonuses applied
	local fishPool, poolWeight = getFishPoolWithBonuses(selectedRarity, areaName)
	
	-- FALLBACK LOGIC
	-- RULE: If NOT in any specific area (Open Waters), you can ONLY get "Anywhere" fish
		-- Fallback Open Waters ke pool umum
	-- NOTE: Fallback ini hanya relevan jika LOCATION_RESTRICTION_ENABLED = true.
	-- Jika false, pool tidak akan pernah kosong karena semua ikan diizinkan.
	
	if #fishPool == 0 then
		if areaName == nil or not FishAreaConfig.LOCATION_RESTRICTION_ENABLED then
			-- In Open Waters (atau restriction dinonaktifkan): ambil semua ikan rarity ini
			for fishId, fishData in pairs(FishConfig.Fish) do
				if fishData.Rarity == selectedRarity then
					table.insert(fishPool, { fishId = fishId, weight = 1 })
					poolWeight = poolWeight + 1
				end
			end
			-- Jika masih kosong (tidak ada ikan rarity ini), ambil semua "Anywhere"
			if #fishPool == 0 then
				for fishId, fishData in pairs(FishConfig.Fish) do
					if (fishData.Location or "Anywhere") == "Anywhere" then
						table.insert(fishPool, { fishId = fishId, weight = 1 })
						poolWeight = poolWeight + 1
					end
				end
			end
		else
			-- In specific area but no fish of that rarity in this area
			-- Build area locations set for fallback check
			local areaLocs = {}
			local FishAreaConfig = getFishAreaConfig()
			for _, loc in ipairs(FishAreaConfig.GetLocationsInArea(areaName)) do
				areaLocs[loc] = true
			end
			
			-- Try to get any fish of that rarity that can spawn here
			for fishId, fishData in pairs(FishConfig.Fish) do
				local loc = fishData.Location or "Anywhere"
				if fishData.Rarity == selectedRarity and (loc == "Anywhere" or areaLocs[loc]) then
					table.insert(fishPool, { fishId = fishId, weight = 1 })
					poolWeight = poolWeight + 1
				end
			end
			
			-- If still empty, get any Anywhere fish (fallback to common/uncommon)
			if #fishPool == 0 then
				for fishId, fishData in pairs(FishConfig.Fish) do
					if (fishData.Location or "Anywhere") == "Anywhere" then
						table.insert(fishPool, { fishId = fishId, weight = 1 })
						poolWeight = poolWeight + 1
					end
				end
			end
		end
	end
	
	-- Still empty? Use first fish (ultimate fallback)
	if #fishPool == 0 then
		local firstFish = next(FishConfig.Fish)
		return firstFish, FishConfig.Fish[firstFish], areaName
	end
	
	-- Weighted random selection from pool
	local poolRandom = math.random() * poolWeight
	local poolCurrent = 0
	local selectedFishId = fishPool[1].fishId
	
	for _, fishEntry in ipairs(fishPool) do
		poolCurrent = poolCurrent + fishEntry.weight
		if poolRandom <= poolCurrent then
			selectedFishId = fishEntry.fishId
			break
		end
	end
	
	return selectedFishId, FishConfig.Fish[selectedFishId], areaName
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
