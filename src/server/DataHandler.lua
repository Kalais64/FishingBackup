--[[
    DATA HANDLER SYSTEM
    Place in ServerScriptService/DataHandler
    
    Centralized data management system
    - All DataStore operations go through here
    - Automatic save & backup
    - Session locking
    - Data validation
]]

local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local HttpService = game:GetService("HttpService")
local ReplicatedStorageEarly = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("ProfileStore"))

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

-- FISH CONFIG: dibutuhkan untuk migrasi data ikan
-- Di-load secara lazy (setelah Modules folder tersedia)
local FishConfigModule = nil
local function getFishConfig()
	if FishConfigModule then return FishConfigModule end
	local modules = ReplicatedStorageEarly:FindFirstChild("Modules")
	if modules then
		local ok, mod = pcall(require, modules:WaitForChild("FishConfig", 5))
		if ok and mod then
			FishConfigModule = mod
			return FishConfigModule
		end
	end
	return nil
end

-- FISH WEIGHT CONFIG: untuk sinkronisasi berat ikan dengan inventory
local FishWeightConfigModule = nil
local function getFishWeightConfig()
	if FishWeightConfigModule then return FishWeightConfigModule end
	local modules = ReplicatedStorageEarly:FindFirstChild("Modules")
	if modules then
		local ok, mod = pcall(require, modules:WaitForChild("FishWeightConfig", 5))
		if ok and mod then
			FishWeightConfigModule = mod
			return FishWeightConfigModule
		end
	end
	return nil
end

local RodShopConfigModule = nil
local function getRodShopConfig()
	if RodShopConfigModule then
		return RodShopConfigModule
	end
	local configs = ServerScriptService:FindFirstChild("Configs")
	if configs then
		local ok, mod = pcall(require, configs:WaitForChild("RodShopConfig", 5))
		if ok and mod then
			RodShopConfigModule = mod
			return RodShopConfigModule
		end
	end
	return nil
end

local DataStoreConfigModule = nil
local function getDataStoreConfig()
	if DataStoreConfigModule then return DataStoreConfigModule end
	local modules = ReplicatedStorageEarly:FindFirstChild("Modules") or ReplicatedStorageEarly:WaitForChild("Modules", 5)
	if modules then
		local configModule = modules:WaitForChild("DataStoreConfig", 5)
		local ok, mod = false, nil
		if configModule then
			ok, mod = pcall(require, configModule)
		end
		if ok and mod then
			DataStoreConfigModule = mod
			return DataStoreConfigModule
		end
	end
	return nil
end

local DataHandler = {}
DataHandler.__index = DataHandler

-- VERSIONING / DATA RESET
--[[
	DataStoreConfig adalah sumber tunggal versi dan nama DataStore.
	Reset data global dilakukan dengan mengubah DATA_VERSION di DataStoreConfig,
	karena nama PlayerData DataStore ikut berubah mengikuti versi tersebut.
]]
local DATASTORE_CONFIG = getDataStoreConfig()
local RESET_VERSION = (DATASTORE_CONFIG and DATASTORE_CONFIG.DATA_VERSION) or 1
local PLAYER_DATASTORE_NAME = (DATASTORE_CONFIG and DATASTORE_CONFIG.PlayerData) or string.format("PlayerData_v%d_g%d", RESET_VERSION, RESET_VERSION)
local USE_MOCK_DATASTORE_IN_STUDIO = DATASTORE_CONFIG and DATASTORE_CONFIG.UseMockDataStoreInStudio == true

-- Configuration
local CONFIG = {
	DataStoreName = PLAYER_DATASTORE_NAME,
	AutoSaveInterval = 300, -- 5 minutes
	DirtySaveDelay = 8,
	SaveWaitTimeout = 30,
	EndSessionWaitTimeout = 30,
	UseProfileStoreMockInStudio = USE_MOCK_DATASTORE_IN_STUDIO,
}

-- INVENTORY LIMITS
-- Hard caps to prevent DataStore 4MB overflow.
-- AquariumInventory already has its own slot system (20-75 via upgrade).
local INVENTORY_LIMITS = {
	FishInventory = 1000,               -- max total fish in main inventory
	MonsterAquariumInventory = 50,      -- max total monster fish in showcase
}

ProfileStore.SetConstant("AUTO_SAVE_PERIOD", CONFIG.AutoSaveInterval)

-- ProfileStore-backed data cache (in-memory references)
local PlayerProfileStore = nil
local PlayerProfiles = {}
local PlayerDataCache = {}
local LoadingProfiles = {}
local DirtyPlayers = {}
local PendingDirtySaves = {}
local ActiveSaves = {}

local function getProfileKey(userId)
	return "Player_" .. tostring(userId)
end

local function queueDirtySave(player, delaySeconds)
	if not player or not player.Parent or not PlayerDataCache[player] then
		return false
	end

	DirtyPlayers[player] = true
	if PendingDirtySaves[player] then
		return true
	end

	PendingDirtySaves[player] = true
	task.delay(delaySeconds or CONFIG.DirtySaveDelay, function()
		PendingDirtySaves[player] = nil
		if DirtyPlayers[player] and player.Parent and PlayerDataCache[player] then
			if DataHandler:SavePlayer(player) then
				DirtyPlayers[player] = nil
			end
		end
	end)

	return true
end

-- Default data template
local function getDefaultData(userId)
	return {
		UserId = userId,

		-- Money
		Money = 0,
		Gems = 0,
		TotalDonations = 0,
		ReceivedStartBonus = false, -- Flag untuk bonus awal main

		-- Inventory
		OwnedAuras = {},
		OwnedTools = {},
		OwnedGamepasses = {},
		EquippedAura = nil,
		
		-- Fishing System (RodId HARUS SAMA dengan nama di folder FishingRods/Rods)
		OwnedRods = {"WoodRod"}, -- Default starter rod
		OwnedFloaters = {"Floater_Doll"}, -- Default starter floater
		EquippedRod = "", -- Default unequipped rod
		EquippedFloater = "Floater_Doll", -- Default equipped floater
		DiscoveredFish = {}, -- Fish that player has seen/caught (for Index)
		FishInventory = {}, -- Fish currently in inventory {fishId = count}
		FishWeights = {},   -- { [fishId] = { weight1, weight2, ... } } paralel dengan FishInventory
		FishInstanceIds = {}, -- { [fishId] = { id1, id2, ... } } paralel dengan FishWeights
		TotalFishCaught = 0, -- Total fish ever caught (stat)
		FishingTutorialStep = 1, -- New-player tutorial progress
		
		UnlockedTitles = {"Amateur"}, -- Array of unlocked title names
		EquippedTitle = nil, -- Currently equipped title (nil = no title)

		-- Boat System
		OwnedBoats = {"Boat_Basic"}, -- Default starter boat id
		EquippedBoat = "Boat_Basic", -- Currently equipped boat id

		-- Title System (UPDATED)
		Title = "Amateur",
		TitleSource = "fisherman", -- "fisherman", "special", "admin"
		SpecialTitle = nil, -- Untuk VIP, VVIP, Donatur, Admin, dll

		TotalPlaytime = 0,

		-- Clan (future feature)
		Clan = nil,
		
		-- Group Reward
		ClaimedGroupReward = false,
		
		--Dance
		FavoriteDances = {},
		
		--Music
		FavoriteMusic = {},

		-- Redeem System
		RedeemedCodes = {}, -- Array of redeemed code IDs
		ProcessedReceipts = {}, -- Developer product purchase IDs already persisted

		-- Reward System (Daily & Time)
		RewardData = {
			DailyClaimedDays = {},  -- {1, 2, 3, ...} days claimed in current cycle
			DailyLastClaimTime = 0, -- os.time() of last daily claim
			DailyCycleStart = 0,    -- os.time() when current 30-day cycle started
			TimeLastClaim = {},     -- { [index] = os.time() } last claim per time reward
		},

		-- Aquarium System
		AquariumInventory = {}, -- { [fishId] = count } ikan di dalam aquarium
		AquariumFishWeights = {}, -- paralel dengan AquariumInventory
		AquariumFishInstanceIds = {}, -- paralel dengan AquariumFishWeights
		MonsterAquariumInventory = {}, -- { [fishId] = count } ikan monster di showcase
		MonsterAquariumFishWeights = {}, -- paralel dengan MonsterAquariumInventory
		MonsterAquariumFishInstanceIds = {}, -- paralel dengan MonsterAquariumFishWeights
		AquariumMaxSlots = 20,  -- Default 20, max 75 via upgrade
		AquariumUpgradeLevel = 0, -- 0-5
		HousingPlotId = nil,    -- "Plot_1" sampai "Plot_10"

		-- Metadata
		FirstJoin = os.time(),
		LastJoin = os.time(),
		PlayTime = 0,
		DataVersion = RESET_VERSION, -- Mirrors DataStoreConfig.DATA_VERSION.
		SaveRevision = 0,
	}
end

local function getPlayerProfileStore()
	if PlayerProfileStore then
		return PlayerProfileStore
	end

	local store = ProfileStore.New(CONFIG.DataStoreName, getDefaultData(0))
	if RunService:IsStudio() and CONFIG.UseProfileStoreMockInStudio then
		store = store.Mock
	end

	PlayerProfileStore = store
	return PlayerProfileStore
end

-- FISH MIGRATION
--[[
	Migrasi otomatis:
	- Jika fishId di FishInventory / AquariumInventory tidak ada di FishConfig baru,
	  ikan tersebut otomatis diganti dengan ikan random setara rarity-nya.
	- Jika rarity-nya tidak bisa diketahui (ID benar-benar asing), fallback ke Common.
]]
local function migrateFishInventory(inventory, fishConfig, label)
	if not inventory or not fishConfig then return inventory or {} end

	local migratedInventory = {}
	local replacedCount = 0

	for fishId, count in pairs(inventory) do
		if count and count > 0 then
			if fishConfig.Fish[fishId] then
				-- ID valid, simpan apa adanya
				migratedInventory[fishId] = (migratedInventory[fishId] or 0) + count
			else
				-- ID tidak ada di config baru - cari rarity dari prefix/nama
				-- Karena kita tidak tahu rarity lama, kita coba tebak dari nama ID
				-- Prioritas: coba common dulu sebagai fallback aman
				local guessedRarity = "Common"

				-- Heuristic: tebak rarity dari keywords di nama ID lama
				local lowerFishId = fishId:lower()
				if lowerFishId:find("monster") or lowerFishId:find("squid_tent") or lowerFishId:find("kentrip") or lowerFishId:find("scolok") or lowerFishId:find("limadon") or lowerFishId:find("tellurop") or lowerFishId:find("crocodile_monster") or lowerFishId:find("crab") then
					guessedRarity = "Monster"
				elseif lowerFishId:find("secret") or lowerFishId:find("eternal") or lowerFishId:find("void_eternity") or lowerFishId:find("deepfang") then
					guessedRarity = "Secret"
				elseif lowerFishId:find("mythic") or lowerFishId:find("abys_croc") or lowerFishId:find("zombie_shark") or lowerFishId:find("tide_ray") then
					guessedRarity = "Mythic"
				elseif lowerFishId:find("legendary") or lowerFishId:find("abys_squid") or lowerFishId:find("blue_abys_lob") or lowerFishId:find("dark_sea_axo") or lowerFishId:find("voidstorm") or lowerFishId:find("crocodile") then
					guessedRarity = "Legendary"
				elseif lowerFishId:find("epic") or lowerFishId:find("abyss_lurk") or lowerFishId:find("starforged") or lowerFishId:find("witch_zombie") then
					guessedRarity = "Epic"
				elseif lowerFishId:find("rare") or lowerFishId:find("dark_abys_ray") or lowerFishId:find("vampire") or lowerFishId:find("brine_serp") or lowerFishId:find("void_piran") then
					guessedRarity = "Rare"
				elseif lowerFishId:find("uncommon") or lowerFishId:find("thunder_mist") or lowerFishId:find("wave_nibbler") or lowerFishId:find("catfish") then
					guessedRarity = "Uncommon"
				end

				-- Monster tidak masuk ke pool pengganti normal -> fallback ke Mythic
				if guessedRarity == "Monster" then
					guessedRarity = "Mythic"
				end

				for i = 1, count do
					local replacementId = fishConfig.GetRandomFishByRarity(guessedRarity)
					if replacementId then
						migratedInventory[replacementId] = (migratedInventory[replacementId] or 0) + 1
						replacedCount = replacedCount + 1
						print(string.format("[DATA MIGRATION] %s: '%s'(missing) -> '%s'(%s)", label, fishId, replacementId, guessedRarity))
					end
				end
			end
		end
	end

	if replacedCount > 0 then
		print(string.format("[DATA MIGRATION] %s: %d ikan diganti dengan ikan valid setara rarity.", label, replacedCount))
	end

	return migratedInventory
end

-- Generate a short 8-char hex instance ID instead of a full 36-char GUID.
-- 16^8 = 4.29 billion combinations — collision chance is negligible per player.
-- Saves ~74% storage per instance ID in DataStore JSON.
local function generateFishInstanceId()
	local HEX = "0123456789abcdef"
	local chars = table.create(8)
	for i = 1, 8 do
		local idx = math.random(1, 16)
		chars[i] = HEX:sub(idx, idx)
	end
	return table.concat(chars)
end

local function normalizeUniqueArray(value, defaultValue)
	local source = type(value) == "table" and value or defaultValue or {}
	local result = {}
	local seen = {}

	for _, item in ipairs(source) do
		if item ~= nil and seen[item] ~= true then
			seen[item] = true
			table.insert(result, item)
		end
	end

	if #result == 0 and type(defaultValue) == "table" then
		for _, item in ipairs(defaultValue) do
			if item ~= nil and seen[item] ~= true then
				seen[item] = true
				table.insert(result, item)
			end
		end
	end

	return result
end

local function normalizeWeightValue(value)
	if type(value) == "table" then
		return tonumber(value.Weight or value.weight or value[1])
	end
	return tonumber(value)
end

local function normalizeWeightList(list)
	local result = {}
	if type(list) ~= "table" then
		return result
	end

	for _, value in ipairs(list) do
		local weight = normalizeWeightValue(value)
		if weight and weight > 0 then
			-- Round to 1 decimal place to minimize DataStore JSON bytes.
			-- Prevents floating-point drift like 12.5000000001 → stored as 12.5
			weight = math.floor(weight * 10 + 0.5) / 10
			table.insert(result, weight)
		end
	end

	return result
end

-- Count total fish across all species in an inventory table.
local function getTotalInventoryCount(inventoryTable)
	if type(inventoryTable) ~= "table" then return 0 end
	local total = 0
	for _, count in pairs(inventoryTable) do
		total = total + math.max(0, math.floor(tonumber(count) or 0))
	end
	return total
end

local function extractWeightRecord(record)
	if type(record) == "table" then
		local weight = normalizeWeightValue(record)
		local instanceId = record.InstanceId or record.instanceId or record.Id or record.id
		if type(instanceId) ~= "string" or instanceId == "" then
			instanceId = nil
		end
		return weight, instanceId
	end

	return normalizeWeightValue(record), nil
end

local function syncInstanceIdList(idList, weightList, count)
	local result = {}
	idList = type(idList) == "table" and idList or {}
	weightList = type(weightList) == "table" and weightList or {}
	count = math.max(0, math.floor(count or 0))

	for index = 1, count do
		local instanceId = idList[index]
		local weightRecord = weightList[index]
		if type(instanceId) == "table" then
			instanceId = instanceId.InstanceId or instanceId.instanceId or instanceId.Id or instanceId.id
		end
		if (type(instanceId) ~= "string" or instanceId == "") and type(weightRecord) == "table" then
			instanceId = weightRecord.InstanceId or weightRecord.instanceId or weightRecord.Id or weightRecord.id
		end
		if type(instanceId) ~= "string" or instanceId == "" then
			instanceId = generateFishInstanceId()
		end
		result[index] = instanceId
	end

	return result
end

local function syncInstanceIdsForInventory(inventory, weights, instanceIds)
	for fishId in pairs(instanceIds) do
		if not inventory[fishId] or (inventory[fishId] or 0) <= 0 then
			instanceIds[fishId] = nil
		end
	end

	for fishId, count in pairs(inventory) do
		count = math.max(0, math.floor(tonumber(count) or 0))
		if count > 0 then
			weights[fishId] = normalizeWeightList(weights[fishId])
			instanceIds[fishId] = syncInstanceIdList(instanceIds[fishId], weights[fishId], count)
		else
			instanceIds[fishId] = nil
		end
	end
end


--[[
    Validate and migrate data structure
]]
local function validateData(data, userId)
	if not data then
		print(string.format("[DATA HANDLER] New player %s - generating default data", tostring(userId)))
		return getDefaultData(userId)
	end

	local originalUserId = tonumber(data.UserId)
	local isTemplateProfile = originalUserId == nil or originalUserId == 0
	data.UserId = userId

	-- VERSION / RESET CHECK
	-- DATA_VERSION disimpan sebagai metadata. Reset global dikontrol oleh nama DataStore
	-- dari DataStoreConfig, jadi mismatch di sini dimigrasikan tanpa wipe data.
	local savedVersion = data.DataVersion
	if savedVersion ~= RESET_VERSION then
		warn(string.format("[DATA VERSION] Player %s: DataVersion %s -> %s. Metadata diperbarui tanpa reset data.",
			tostring(userId), tostring(savedVersion), tostring(RESET_VERSION)))
		data.DataVersion = RESET_VERSION
	end

	local hadFishingTutorialStep = data.FishingTutorialStep ~= nil

	-- Ensure all fields exist
	local template = getDefaultData(userId)
	for key, defaultValue in pairs(template) do
		if data[key] == nil then
			data[key] = defaultValue
		end
	end

	if not hadFishingTutorialStep and (data.TotalFishCaught or 0) > 0 then
		data.FishingTutorialStep = 10
	end

	if type(data.FirstJoin) ~= "number" or data.FirstJoin <= 0 or isTemplateProfile then
		data.FirstJoin = os.time()
	end

	-- Type validation
	if type(data.Money) ~= "number" then data.Money = 0 end
	if type(data.Gems) ~= "number" then data.Gems = 0 end
	if type(data.TotalDonations) ~= "number" then data.TotalDonations = 0 end
	data.OwnedAuras = normalizeUniqueArray(data.OwnedAuras, {})
	data.OwnedTools = normalizeUniqueArray(data.OwnedTools, {})
	data.OwnedGamepasses = normalizeUniqueArray(data.OwnedGamepasses, {})
	data.OwnedRods = normalizeUniqueArray(data.OwnedRods, {"WoodRod"})
	data.OwnedFloaters = normalizeUniqueArray(data.OwnedFloaters, {"Floater_Doll"})
	data.OwnedBoats = normalizeUniqueArray(data.OwnedBoats, {"Boat_Basic"})
	
	-- Keep saved boat ids stable even if the Workspace model name changes.
	local perahuIndex = table.find(data.OwnedBoats, "Perahu")
	if perahuIndex then
		data.OwnedBoats[perahuIndex] = "Boat_Basic"
		if data.EquippedBoat == "Perahu" then
			data.EquippedBoat = "Boat_Basic"
		end
	end
	local basic2Index = table.find(data.OwnedBoats, "Boat_Basic2")
	if basic2Index then
		data.OwnedBoats[basic2Index] = "Boat_Basic"
		if data.EquippedBoat == "Boat_Basic2" then
			data.EquippedBoat = "Boat_Basic"
		end
	end
	data.OwnedBoats = normalizeUniqueArray(data.OwnedBoats, {"Boat_Basic"})
	if not table.find(data.OwnedBoats, data.EquippedBoat) then
		data.EquippedBoat = data.OwnedBoats[1] or "Boat_Basic"
	end

	-- Migrate old default titles "Pemula" and "Novice" to "Amateur"
	if data.Title == "Pemula" or data.Title == "Novice" then
		data.Title = "Amateur"
	end
	if data.EquippedTitle == "Pemula" or data.EquippedTitle == "Novice" then
		data.EquippedTitle = "Amateur"
	end
	if type(data.UnlockedTitles) == "table" then
		local pemulaIndex = table.find(data.UnlockedTitles, "Pemula")
		if pemulaIndex then
			data.UnlockedTitles[pemulaIndex] = "Amateur"
		end
		local noviceIndex = table.find(data.UnlockedTitles, "Novice")
		if noviceIndex then
			data.UnlockedTitles[noviceIndex] = "Amateur"
		end
		-- Ensure "Amateur" is unlocked
		if not table.find(data.UnlockedTitles, "Amateur") then
			table.insert(data.UnlockedTitles, 1, "Amateur")
		end
	end

	data.UnlockedTitles = normalizeUniqueArray(data.UnlockedTitles, {"Amateur"})
	data.RedeemedCodes = normalizeUniqueArray(data.RedeemedCodes, {})
	data.FavoriteDances = normalizeUniqueArray(data.FavoriteDances, {})
	data.FavoriteMusic = normalizeUniqueArray(data.FavoriteMusic, {})
	if type(data.ProcessedReceipts) ~= "table" then
		data.ProcessedReceipts = {}
	end
	if type(data.SaveRevision) ~= "number" then
		data.SaveRevision = 0
	end
	if type(data.ClaimedGroupReward) ~= "boolean" then
		data.ClaimedGroupReward = false
	end

	-- Reward Data validation
	if type(data.RewardData) ~= "table" then
		data.RewardData = {
			DailyClaimedDays = {},
			DailyLastClaimTime = 0,
			DailyCycleStart = 0,
			TimeLastClaim = {},
		}
	else
		if type(data.RewardData.DailyClaimedDays) ~= "table" then data.RewardData.DailyClaimedDays = {} end
		if type(data.RewardData.DailyLastClaimTime) ~= "number" then data.RewardData.DailyLastClaimTime = 0 end
		if type(data.RewardData.DailyCycleStart) ~= "number" then data.RewardData.DailyCycleStart = 0 end
		if type(data.RewardData.TimeLastClaim) ~= "table" then data.RewardData.TimeLastClaim = {} end
	end

	-- Aquarium validation
	if type(data.AquariumInventory) ~= "table" then data.AquariumInventory = {} end
	if type(data.MonsterAquariumInventory) ~= "table" then data.MonsterAquariumInventory = {} end
	if type(data.AquariumMaxSlots) ~= "number" then data.AquariumMaxSlots = 20 end
	if type(data.AquariumUpgradeLevel) ~= "number" then data.AquariumUpgradeLevel = 0 end
	if type(data.FishingTutorialStep) ~= "number" then data.FishingTutorialStep = 1 end

	-- Weight tables validation (FishWeights, AquariumFishWeights)
	if type(data.FishWeights) ~= "table" then data.FishWeights = {} end
	if type(data.AquariumFishWeights) ~= "table" then data.AquariumFishWeights = {} end
	if type(data.MonsterAquariumFishWeights) ~= "table" then data.MonsterAquariumFishWeights = {} end
	if type(data.FishInstanceIds) ~= "table" then data.FishInstanceIds = {} end
	if type(data.AquariumFishInstanceIds) ~= "table" then data.AquariumFishInstanceIds = {} end
	if type(data.MonsterAquariumFishInstanceIds) ~= "table" then data.MonsterAquariumFishInstanceIds = {} end

	-- FISH MIGRATION
	-- Jalankan migrasi ikan: hapus ID lama, ganti dengan ID baru setara rarity
	local fishConfig = getFishConfig()
	if fishConfig then
		if next(data.FishInventory) then
			data.FishInventory = migrateFishInventory(data.FishInventory, fishConfig, "FishInventory[" .. tostring(userId) .. "]")
		end
		if next(data.AquariumInventory) then
			data.AquariumInventory = migrateFishInventory(data.AquariumInventory, fishConfig, "AquariumInventory[" .. tostring(userId) .. "]")
		end
		if next(data.MonsterAquariumInventory) then
			data.MonsterAquariumInventory = migrateFishInventory(data.MonsterAquariumInventory, fishConfig, "MonsterAquariumInventory[" .. tostring(userId) .. "]")
		end
	else
		warn("[DATA MIGRATION] FishConfig belum tersedia - migrasi ditunda sampai load berikutnya.")
	end

	-- FISH WEIGHT SYNC
	-- Pastikan FishWeights[fishId] list memiliki jumlah entry == FishInventory[fishId].
	-- Legacy data / fish hasil migrasi akan diberikan berat default = StandardWeight.
	local fishWeightConfig = getFishWeightConfig()
	if fishWeightConfig then
		local syncWeightsFor = function(inventory, weights, instanceIds, label)
			-- Bersihkan weight untuk fish yang sudah tidak ada di inventory
			for fishId in pairs(weights) do
				if not inventory[fishId] or (inventory[fishId] or 0) <= 0 then
					weights[fishId] = nil
				end
			end
			-- Sinkronkan length tiap fish
			for fishId, count in pairs(inventory) do
				if count and count > 0 then
					local fishData = fishConfig and fishConfig.Fish and fishConfig.Fish[fishId]
					weights[fishId] = fishWeightConfig.SyncWeightList(normalizeWeightList(weights[fishId]), count, fishId, fishData)
				end
			end
			syncInstanceIdsForInventory(inventory, weights, instanceIds)
		end
		syncWeightsFor(data.FishInventory, data.FishWeights, data.FishInstanceIds, "FishWeights")
		syncWeightsFor(data.AquariumInventory, data.AquariumFishWeights, data.AquariumFishInstanceIds, "AquariumFishWeights")
		syncWeightsFor(data.MonsterAquariumInventory, data.MonsterAquariumFishWeights, data.MonsterAquariumFishInstanceIds, "MonsterAquariumFishWeights")
	else
		syncInstanceIdsForInventory(data.FishInventory, data.FishWeights, data.FishInstanceIds)
		syncInstanceIdsForInventory(data.AquariumInventory, data.AquariumFishWeights, data.AquariumFishInstanceIds)
		syncInstanceIdsForInventory(data.MonsterAquariumInventory, data.MonsterAquariumFishWeights, data.MonsterAquariumFishInstanceIds)
	end

	-- Berikan bonus 99999 money di awal main jika belum pernah
	if data.ReceivedStartBonus ~= true then
		data.Money = data.Money + 99999
		data.ReceivedStartBonus = true
		print("[DATA HANDLER] Memberikan Bonus Awal 99999 Money ke ".. tostring(userId))
	end

	-- last join
	data.LastJoin = os.time()

	return data
end

local function clearPlayerState(player)
	if not player then return end
	LoadingProfiles[player.UserId] = nil
	PlayerProfiles[player] = nil
	PlayerDataCache[player] = nil
	DirtyPlayers[player] = nil
	PendingDirtySaves[player] = nil
	ActiveSaves[player] = nil
end

local function prepareDataForSave(data)
	if type(data) ~= "table" then
		return false
	end

	data.DataVersion = RESET_VERSION
	data.SaveRevision = (tonumber(data.SaveRevision) or 0) + 1
	return true
end

local function waitForProfileSave(profile, timeoutSeconds, isExpectedSave)
	if not profile or profile:IsActive() ~= true then
		return false
	end

	local completed = false
	local function markIfExpected(lastSavedData)
		if type(isExpectedSave) ~= "function" or isExpectedSave(lastSavedData) then
			completed = true
		end
	end

	markIfExpected(profile.LastSavedData)
	local connection = profile.OnAfterSave:Connect(function(lastSavedData)
		markIfExpected(lastSavedData)
	end)

	local ok, err = pcall(function()
		profile:Save()
	end)

	if not ok then
		connection:Disconnect()
		warn("[DATA HANDLER] ProfileStore save failed to start: " .. tostring(err))
		return false
	end

	local deadline = os.clock() + (timeoutSeconds or CONFIG.SaveWaitTimeout)
	while not completed and profile:IsActive() == true and os.clock() < deadline do
		task.wait(0.1)
	end

	connection:Disconnect()
	return completed
end

local function endProfileSessionAndWait(profile, timeoutSeconds)
	if not profile then
		return true
	end
	if profile:IsActive() ~= true then
		return true
	end

	local ended = false
	local connection = profile.OnSessionEnd:Connect(function()
		ended = true
	end)

	local ok, err = pcall(function()
		profile:EndSession()
	end)

	if not ok then
		connection:Disconnect()
		warn("[DATA HANDLER] ProfileStore session failed to end: " .. tostring(err))
		return false
	end

	local deadline = os.clock() + (timeoutSeconds or CONFIG.EndSessionWaitTimeout)
	while not ended and os.clock() < deadline do
		task.wait(0.1)
	end

	connection:Disconnect()
	return ended
end

--[[
    Load player data through ProfileStore session locking
]]
function DataHandler:LoadPlayer(player)
	local userId = player.UserId
	local key = getProfileKey(userId)

	if PlayerProfiles[player] then
		return true
	end

	if LoadingProfiles[userId] then
		warn(string.format("[DATA HANDLER] Profile load already in progress for %s", player.Name))
		player:Kick("Your data is already loading. Please rejoin.")
		return false
	end

	LoadingProfiles[userId] = true

	local profile = getPlayerProfileStore():StartSessionAsync(key, {
		Cancel = function()
			return player.Parent ~= Players
		end,
	})

	LoadingProfiles[userId] = nil

	if not profile then
		warn(string.format("[DATA HANDLER] ProfileStore failed to start session for %s", player.Name))
		if player.Parent == Players then
			player:Kick("Your data is still being saved on another server. Please rejoin in a few seconds.")
		end
		return false
	end

	profile:AddUserId(userId)
	profile:Reconcile()

	profile.OnSessionEnd:Connect(function()
		if PlayerProfiles[player] == profile then
			clearPlayerState(player)
			if player.Parent == Players then
				player:Kick("Your data session ended. Please rejoin.")
			end
		end
	end)

	if player.Parent ~= Players then
		endProfileSessionAndWait(profile, CONFIG.EndSessionWaitTimeout)
		return false
	end

	validateData(profile.Data, userId)

	if player.Name == "0MRX0" or player.Name == "sumanius" then
		local rodShopConfig = getRodShopConfig()
		if rodShopConfig and rodShopConfig.GetAllRodIds then
			local owned = profile.Data.OwnedRods or { "WoodRod" }
			local added = 0
			for _, rodId in ipairs(rodShopConfig.GetAllRodIds()) do
				if not table.find(owned, rodId) then
					table.insert(owned, rodId)
					added += 1
				end
			end
			if added > 0 then
				profile.Data.OwnedRods = normalizeUniqueArray(owned, { "WoodRod" })
				print(string.format(
					"[DATA HANDLER] Grant %d pancingan baru ke %s (total owned: %d)",
					added,
					player.Name,
					#profile.Data.OwnedRods
				))
			end
		end
	end

	PlayerProfiles[player] = profile
	PlayerDataCache[player] = profile.Data
	queueDirtySave(player, CONFIG.DirtySaveDelay)

	-- NOTE: Money is exposed via leaderstats only (created by PlayerStatsServer)
	-- No direct IntValue on player to avoid exposing exact money to exploiters

	return true
end

--[[
    Save player data through ProfileStore
]]
function DataHandler:SavePlayer(player)
	local cachedData = PlayerDataCache[player]
	local profile = PlayerProfiles[player]
	if not cachedData or not profile then
		warn(string.format("[DATA HANDLER] No active profile for %s", player and player.Name or "unknown"))
		return false
	end

	if profile:IsActive() ~= true then
		warn(string.format("[DATA HANDLER] Inactive profile for %s", player.Name))
		return false
	end

	if ActiveSaves[player] then
		DirtyPlayers[player] = true
		local deadline = os.clock() + CONFIG.SaveWaitTimeout
		while ActiveSaves[player] and os.clock() < deadline do
			task.wait(0.1)
		end
		if ActiveSaves[player] then
			warn(string.format("[DATA HANDLER] Save already in progress for %s", player.Name))
			return false
		end

		cachedData = PlayerDataCache[player]
		profile = PlayerProfiles[player]
		if not cachedData or not profile or profile:IsActive() ~= true then
			warn(string.format("[DATA HANDLER] Cached data cleared before save for %s", player.Name))
			return false
		end
	end

	ActiveSaves[player] = true
	DirtyPlayers[player] = nil
	prepareDataForSave(cachedData)
	local targetRevision = tonumber(cachedData.SaveRevision) or 0

	local success = waitForProfileSave(profile, CONFIG.SaveWaitTimeout, function(lastSavedData)
		return type(lastSavedData) == "table" and (tonumber(lastSavedData.SaveRevision) or 0) >= targetRevision
	end)
	ActiveSaves[player] = nil

	if success then
		return true
	end

	if PlayerDataCache[player] then
		DirtyPlayers[player] = true
	end
	warn(string.format("[DATA HANDLER] ProfileStore save timed out for %s", player.Name))
	return false
end

function DataHandler:MarkDirty(player, delaySeconds)
	return queueDirtySave(player, delaySeconds)
end

--[[
    Get cached player data
]]
function DataHandler:GetData(player)
	return PlayerDataCache[player]
end

function DataHandler:GetProfile(player)
	return PlayerProfiles[player]
end

function DataHandler:IsProfileActive(player)
	local profile = PlayerProfiles[player]
	return profile ~= nil and profile:IsActive() == true
end

function DataHandler:IsProcessedReceiptSaved(player, receiptKey)
	local profile = PlayerProfiles[player]
	local lastSavedData = profile and profile.LastSavedData
	local processedReceipts = type(lastSavedData) == "table" and lastSavedData.ProcessedReceipts
	return type(processedReceipts) == "table" and processedReceipts[tostring(receiptKey)] ~= nil
end

function DataHandler:GetProfileKey(userId)
	return getProfileKey(userId)
end

function DataHandler:GetProfileStore()
	return getPlayerProfileStore()
end

--[[
    Set a specific field
]]
function DataHandler:Set(player, field, value)
	if not PlayerDataCache[player] then
		warn(string.format("[DATA HANDLER] No cached data for %s", player.Name))
		return false
	end

	PlayerDataCache[player][field] = value
	queueDirtySave(player)

	-- leaderstats Money if it's Money
	if field == "Money" then
		local leaderstats = player:FindFirstChild("leaderstats")
		local moneyValue = leaderstats and leaderstats:FindFirstChild("Money")
		if moneyValue then
			moneyValue.Value = value
		end
	end

	print(string.format("[DATA HANDLER] Set %s.%s = %s", player.Name, field, tostring(value)))
	return true
end

--[[
    Get a specific field
]]
function DataHandler:Get(player, field)
	if not PlayerDataCache[player] then
		warn(string.format("[DATA HANDLER] No cached data for %s", player.Name))
		return nil
	end

	return PlayerDataCache[player][field]
end

--[[
    Increment a numeric field
]]
function DataHandler:Increment(player, field, amount)
	if not PlayerDataCache[player] then
		warn(string.format("[DATA HANDLER] No cached data for %s", player.Name))
		return false
	end

	local currentValue = PlayerDataCache[player][field] or 0
	if type(currentValue) ~= "number" then
		warn(string.format("[DATA HANDLER] Field %s is not a number", field))
		return false
	end

	local newValue = currentValue + amount
	PlayerDataCache[player][field] = newValue
	queueDirtySave(player)

	-- leaderstats Money if it's Money
	if field == "Money" then
		local leaderstats = player:FindFirstChild("leaderstats")
		local moneyValue = leaderstats and leaderstats:FindFirstChild("Money")
		if moneyValue then
			moneyValue.Value = newValue
		end
	end
	return true
end

--[[
    Add item to array field
]]
function DataHandler:AddToArray(player, field, value)
	if not PlayerDataCache[player] then
		warn(string.format("[DATA HANDLER] No cached data for %s", player.Name))
		return false
	end

	local array = PlayerDataCache[player][field]
	if type(array) ~= "table" then
		warn(string.format("[DATA HANDLER] Field %s is not an array", field))
		return false
	end

	-- Check if already exists
	if table.find(array, value) then
		warn(string.format("[DATA HANDLER] Value already exists in %s.%s", player.Name, field))
		return false
	end

	table.insert(array, value)
	queueDirtySave(player)
	print(string.format("[DATA HANDLER] Added %s to %s.%s", tostring(value), player.Name, field))
	return true
end

--[[
    Remove item from array field
]]
function DataHandler:RemoveFromArray(player, field, value)
	if not PlayerDataCache[player] then
		warn(string.format("[DATA HANDLER] No cached data for %s", player.Name))
		return false
	end

	local array = PlayerDataCache[player][field]
	if type(array) ~= "table" then
		warn(string.format("[DATA HANDLER] Field %s is not an array", field))
		return false
	end

	local index = table.find(array, value)
	if not index then
		warn(string.format("[DATA HANDLER] Value not found in %s.%s", player.Name, field))
		return false
	end

	table.remove(array, index)
	queueDirtySave(player)
	print(string.format("[DATA HANDLER] Removed %s from %s.%s", tostring(value), player.Name, field))
	return true
end

--[[
    Check if array contains value
]]
function DataHandler:ArrayContains(player, field, value)
	if not PlayerDataCache[player] then
		return false
	end

	local array = PlayerDataCache[player][field]
	if type(array) ~= "table" then
		return false
	end

	return table.find(array, value) ~= nil
end

-- FISH WEIGHT HELPERS
--[[
    FishInventory[fishId] = count  (integer)
	FishWeights[fishId]   = { w1, w2, ... }  (array of kg, paralel dengan count)
	FishInstanceIds[fishId] = { id1, id2, ... } (array paralel dengan FishWeights)

    AquariumInventory[fishId] = count
    AquariumFishWeights[fishId] = { w1, w2, ... }
	AquariumFishInstanceIds[fishId] = { id1, id2, ... }

	Remove helpers keep moved/traded fish identity.

    Gunakan helper di bawah agar count & list of weights selalu tersinkronisasi.
]]

local FISH_FIELD = { inv = "FishInventory", weights = "FishWeights", ids = "FishInstanceIds" }
local AQ_FIELD = { inv = "AquariumInventory", weights = "AquariumFishWeights", ids = "AquariumFishInstanceIds" }
local MONSTER_AQ_FIELD = { inv = "MonsterAquariumInventory", weights = "MonsterAquariumFishWeights", ids = "MonsterAquariumFishInstanceIds" }

local function getBucket(data, field)
	if type(data[field]) ~= "table" then
		data[field] = {}
	end
	return data[field]
end

local function syncFishBuckets(data, pair, fishId)
	local inv = getBucket(data, pair.inv)
	local weights = getBucket(data, pair.weights)
	local ids = getBucket(data, pair.ids)
	local currentCount = math.max(0, math.floor(tonumber(inv[fishId]) or 0))

	if currentCount <= 0 then
		inv[fishId] = nil
		weights[fishId] = nil
		ids[fishId] = nil
		return inv, weights, ids, {}, {}, 0
	end

	local list = normalizeWeightList(weights[fishId])
	local fishWeightConfig = getFishWeightConfig()
	if fishWeightConfig then
		list = fishWeightConfig.SyncWeightList(list, currentCount, fishId)
	end
	weights[fishId] = list
	ids[fishId] = syncInstanceIdList(ids[fishId], list, currentCount)
	inv[fishId] = currentCount

	return inv, weights, ids, list, ids[fishId], currentCount
end

local function makeFishRecord(fishId, weight, instanceId)
	return {
		FishId = fishId,
		Weight = weight,
		InstanceId = instanceId,
	}
end

local function normalizeExcludedInstanceIds(excludedInstanceIds)
	local result = {}
	if type(excludedInstanceIds) ~= "table" then
		return result
	end

	for key, value in pairs(excludedInstanceIds) do
		if type(key) == "string" and value then
			result[key] = true
		elseif type(value) == "string" then
			result[value] = true
		end
	end

	return result
end

-- Tambahkan satu fish ke inventory/aquarium dengan berat tertentu.
-- Returns false, "INVENTORY_FULL" if the inventory cap has been reached.
local function addFishWithWeight(data, pair, fishId, weightRecord)
	local weight, instanceId = extractWeightRecord(weightRecord)
	if type(fishId) ~= "string" or type(weight) ~= "number" then return false end

	-- Enforce inventory cap
	local cap = INVENTORY_LIMITS[pair.inv]
	if cap then
		local currentTotal = getTotalInventoryCount(getBucket(data, pair.inv))
		if currentTotal >= cap then
			warn(string.format("[DATA HANDLER] Inventory cap reached for %s (%d/%d)", pair.inv, currentTotal, cap))
			return false, "INVENTORY_FULL"
		end
	end

	-- Round weight to 1 decimal for compact storage
	weight = math.floor(weight * 10 + 0.5) / 10

	local inv = getBucket(data, pair.inv)
	local weights = getBucket(data, pair.weights)
	local ids = getBucket(data, pair.ids)
	inv[fishId] = (inv[fishId] or 0) + 1
	weights[fishId] = weights[fishId] or {}
	ids[fishId] = ids[fishId] or {}
	table.insert(weights[fishId], weight)
	table.insert(ids[fishId], instanceId or generateFishInstanceId())
	return true
end

-- Hapus n ikan dari inventory/aquarium, mengembalikan list record ikan yang dihapus.
-- mode: "lightest" (default, untuk sell) atau "heaviest" (untuk trade/trophy).
local function removeFishWeights(data, pair, fishId, count, mode, excludedInstanceIds)
	count = math.floor(count or 0)
	if count <= 0 then return {} end
	local inv, weights, ids, list, idList, currentCount = syncFishBuckets(data, pair, fishId)
	count = math.min(count, currentCount)
	if count <= 0 then return {} end

	local excluded = normalizeExcludedInstanceIds(excludedInstanceIds)
	local candidates = {}
	for index = 1, currentCount do
		local instanceId = idList[index]
		if instanceId and not excluded[instanceId] then
			table.insert(candidates, {
				Index = index,
				Weight = tonumber(list[index]) or 0,
				InstanceId = instanceId,
			})
		end
	end

	if #candidates == 0 then
		return {}
	end

	if mode == "heaviest" then
		table.sort(candidates, function(a, b)
			if a.Weight == b.Weight then return a.Index < b.Index end
			return a.Weight > b.Weight
		end)
	else
		table.sort(candidates, function(a, b)
			if a.Weight == b.Weight then return a.Index < b.Index end
			return a.Weight < b.Weight
		end)
	end

	local removed = {}
	local selected = {}
	for index = 1, math.min(count, #candidates) do
		local candidate = candidates[index]
		table.insert(selected, candidate)
		table.insert(removed, makeFishRecord(fishId, candidate.Weight, candidate.InstanceId))
	end

	table.sort(selected, function(a, b) return a.Index > b.Index end)
	for _, candidate in ipairs(selected) do
		table.remove(list, candidate.Index)
		table.remove(idList, candidate.Index)
	end

	inv[fishId] = currentCount - #removed
	if inv[fishId] <= 0 then
		inv[fishId] = nil
		weights[fishId] = nil
		ids[fishId] = nil
	else
		weights[fishId] = list
		ids[fishId] = idList
	end

	return removed
end

local function removeFishInstances(data, pair, fishId, requestedInstanceIds)
	if type(requestedInstanceIds) ~= "table" then return {}, {} end
	local inv, weights, ids, list, idList, currentCount = syncFishBuckets(data, pair, fishId)
	if currentCount <= 0 then return {}, requestedInstanceIds end

	local requested = {}
	local requestedOrder = {}
	for _, instanceId in ipairs(requestedInstanceIds) do
		if type(instanceId) == "string" and instanceId ~= "" and not requested[instanceId] then
			requested[instanceId] = true
			table.insert(requestedOrder, instanceId)
		end
	end

	local selected = {}
	local removed = {}
	for index = 1, currentCount do
		local instanceId = idList[index]
		if requested[instanceId] then
			table.insert(selected, {
				Index = index,
				Weight = tonumber(list[index]) or 0,
				InstanceId = instanceId,
			})
			requested[instanceId] = nil
		end
	end

	local missing = {}
	for _, instanceId in ipairs(requestedOrder) do
		if requested[instanceId] then
			table.insert(missing, instanceId)
		end
	end

	table.sort(selected, function(a, b) return a.Index > b.Index end)
	for _, candidate in ipairs(selected) do
		table.remove(list, candidate.Index)
		table.remove(idList, candidate.Index)
		table.insert(removed, makeFishRecord(fishId, candidate.Weight, candidate.InstanceId))
	end

	if #removed > 0 then
		inv[fishId] = currentCount - #removed
		if inv[fishId] <= 0 then
			inv[fishId] = nil
			weights[fishId] = nil
			ids[fishId] = nil
		else
			weights[fishId] = list
			ids[fishId] = idList
		end
	end

	return removed, missing
end

-- Ambil list weight yang tersimpan (read-only reference).
local function getWeightList(data, pair, fishId)
	local _, _, _, list = syncFishBuckets(data, pair, fishId)
	return list
end

local function getFishInstanceRecords(data, pair, fishIdFilter)
	local inv = getBucket(data, pair.inv)
	local records = {}

	local function appendForFish(fishId)
		local _, _, _, list, idList, count = syncFishBuckets(data, pair, fishId)
		for index = 1, count do
			table.insert(records, {
				FishId = fishId,
				Weight = tonumber(list[index]) or 0,
				InstanceId = idList[index],
				Index = index,
			})
		end
	end

	if type(fishIdFilter) == "string" then
		appendForFish(fishIdFilter)
	else
		for fishId in pairs(inv) do
			appendForFish(fishId)
		end
	end

	return records
end

local function findFishInstance(data, pair, fishId, instanceId)
	if type(instanceId) ~= "string" or instanceId == "" then return nil end
	for _, record in ipairs(getFishInstanceRecords(data, pair, fishId)) do
		if record.InstanceId == instanceId then
			return record
		end
	end
	return nil
end

local function pushFishRecords(data, pair, fishId, weightList)
	if type(weightList) ~= "table" then return 0 end
	local added = 0
	for _, record in ipairs(weightList) do
		if addFishWithWeight(data, pair, fishId, record) then
			added += 1
		end
	end
	return added
end

-- PUBLIC API

function DataHandler:AddFishWeight(player, fishId, weight)
	local data = PlayerDataCache[player]
	if not data then return false end
	local ok, reason = addFishWithWeight(data, FISH_FIELD, fishId, weight)
	if ok then queueDirtySave(player) end
	return ok, reason
end

function DataHandler:AddAquariumFishWeight(player, fishId, weight)
	local data = PlayerDataCache[player]
	if not data then return false end
	local ok, reason = addFishWithWeight(data, AQ_FIELD, fishId, weight)
	if ok then queueDirtySave(player) end
	return ok, reason
end

function DataHandler:AddFishInstance(player, fishId, instanceId, weight)
	local data = PlayerDataCache[player]
	if not data then return false end
	local ok, reason = addFishWithWeight(data, FISH_FIELD, fishId, {
		InstanceId = instanceId,
		Weight = weight,
	})
	if ok then queueDirtySave(player) end
	return ok, reason
end

function DataHandler:RemoveFishWeights(player, fishId, count, mode, excludedInstanceIds)
	local data = PlayerDataCache[player]
	if not data then return {} end
	local removed = removeFishWeights(data, FISH_FIELD, fishId, count, mode, excludedInstanceIds)
	if #removed > 0 then queueDirtySave(player) end
	return removed
end

function DataHandler:RemoveAquariumFishWeights(player, fishId, count, mode, excludedInstanceIds)
	local data = PlayerDataCache[player]
	if not data then return {} end
	local removed = removeFishWeights(data, AQ_FIELD, fishId, count, mode, excludedInstanceIds)
	if #removed > 0 then queueDirtySave(player) end
	return removed
end

function DataHandler:RemoveMonsterAquariumFishWeights(player, fishId, count, mode, excludedInstanceIds)
	local data = PlayerDataCache[player]
	if not data then return {} end
	local removed = removeFishWeights(data, MONSTER_AQ_FIELD, fishId, count, mode, excludedInstanceIds)
	if #removed > 0 then queueDirtySave(player) end
	return removed
end

function DataHandler:RemoveFishInstances(player, fishId, instanceIds)
	local data = PlayerDataCache[player]
	if not data then return {}, instanceIds or {} end
	local removed, missing = removeFishInstances(data, FISH_FIELD, fishId, instanceIds)
	if #removed > 0 then queueDirtySave(player) end
	return removed, missing
end

function DataHandler:RemoveFishInstance(player, fishId, instanceId)
	local removed = self:RemoveFishInstances(player, fishId, { instanceId })
	return removed[1]
end

function DataHandler:RemoveAquariumFishInstances(player, fishId, instanceIds)
	local data = PlayerDataCache[player]
	if not data then return {}, instanceIds or {} end
	local removed, missing = removeFishInstances(data, AQ_FIELD, fishId, instanceIds)
	if #removed > 0 then queueDirtySave(player) end
	return removed, missing
end

function DataHandler:RemoveMonsterAquariumFishInstances(player, fishId, instanceIds)
	local data = PlayerDataCache[player]
	if not data then return {}, instanceIds or {} end
	local removed, missing = removeFishInstances(data, MONSTER_AQ_FIELD, fishId, instanceIds)
	if #removed > 0 then queueDirtySave(player) end
	return removed, missing
end

function DataHandler:GetFishWeights(player, fishId)
	local data = PlayerDataCache[player]
	if not data then return {} end
	return getWeightList(data, FISH_FIELD, fishId)
end

function DataHandler:GetAquariumFishWeights(player, fishId)
	local data = PlayerDataCache[player]
	if not data then return {} end
	return getWeightList(data, AQ_FIELD, fishId)
end

function DataHandler:GetMonsterAquariumFishWeights(player, fishId)
	local data = PlayerDataCache[player]
	if not data then return {} end
	return getWeightList(data, MONSTER_AQ_FIELD, fishId)
end

function DataHandler:GetFishInstances(player, fishId)
	local data = PlayerDataCache[player]
	if not data then return {} end
	return getFishInstanceRecords(data, FISH_FIELD, fishId)
end

function DataHandler:GetFishInstance(player, fishId, instanceId)
	local data = PlayerDataCache[player]
	if not data then return nil end
	return findFishInstance(data, FISH_FIELD, fishId, instanceId)
end

-- Push a list of weight records directly (used by trade/aquarium after remove helpers)
function DataHandler:PushFishWeights(player, fishId, weightList)
	local data = PlayerDataCache[player]
	if not data then return false end
	if type(weightList) ~= "table" then return false end
	local added = pushFishRecords(data, FISH_FIELD, fishId, weightList)
	if added > 0 then queueDirtySave(player) end
	return true
end

function DataHandler:PushAquariumFishWeights(player, fishId, weightList)
	local data = PlayerDataCache[player]
	if not data then return false end
	if type(weightList) ~= "table" then return false end
	local added = pushFishRecords(data, AQ_FIELD, fishId, weightList)
	if added > 0 then queueDirtySave(player) end
	return true
end

function DataHandler:PushMonsterAquariumFishWeights(player, fishId, weightList)
	local data = PlayerDataCache[player]
	if not data then return false end
	if type(weightList) ~= "table" then return false end
	local added = pushFishRecords(data, MONSTER_AQ_FIELD, fishId, weightList)
	if added > 0 then queueDirtySave(player) end
	return true
end

-- Dapatkan berat terberat (max) dari daftar weight fish - dipakai untuk scale tool.
function DataHandler:GetHeaviestFishWeight(player, fishId)
	local list = self:GetFishWeights(player, fishId)
	local heaviest = 0
	for _, w in ipairs(list) do
		if w > heaviest then heaviest = w end
	end
	return heaviest
end

-- INVENTORY STATUS HELPERS

function DataHandler:GetInventoryLimit(inventoryField)
	return INVENTORY_LIMITS[inventoryField] or math.huge
end

function DataHandler:GetInventoryCount(player, inventoryField)
	local data = PlayerDataCache[player]
	if not data then return 0 end
	return getTotalInventoryCount(data[inventoryField])
end

function DataHandler:IsInventoryFull(player, inventoryField)
	local cap = INVENTORY_LIMITS[inventoryField]
	if not cap then return false end
	return self:GetInventoryCount(player, inventoryField) >= cap
end

--[[
    Cleanup on player leave
]]
function DataHandler:CleanupPlayer(player)
	local profile = PlayerProfiles[player]
	local data = PlayerDataCache[player]
	if data then
		prepareDataForSave(data)
	end

	if profile then
		endProfileSessionAndWait(profile, CONFIG.EndSessionWaitTimeout)
	end

	clearPlayerState(player)
end

-- Close ProfileStore sessions on server shutdown
game:BindToClose(function()
	local playersToClose = {}
	for player, profile in pairs(PlayerProfiles) do
		if player and profile then
			table.insert(playersToClose, player)
		end
	end

	for _, player in ipairs(playersToClose) do
		local profile = PlayerProfiles[player]
		local data = PlayerDataCache[player]
		if data then
			prepareDataForSave(data)
		end

		local ended = endProfileSessionAndWait(profile, CONFIG.EndSessionWaitTimeout)
		clearPlayerState(player)
		if not ended then
			warn(string.format("[BIND TO CLOSE] Profile session did not confirm close for %s", player.Name))
		end
	end

	if RunService:IsStudio() then
		task.wait(2)
	else
		task.wait(5)
	end
end)

-- Player events
Players.PlayerAdded:Connect(function(player)
	DataHandler:LoadPlayer(player)
end)

Players.PlayerRemoving:Connect(function(player)
	DataHandler:CleanupPlayer(player)
end)

print("[DATA HANDLER] System initialized")

-- MODULE LOADER SYSTEM
-- Provides centralized access to shared modules

local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Module cache for performance
local ModuleCache = {}

-- Public module loader function
function DataHandler:GetModule(moduleName)
	if ModuleCache[moduleName] then
		return ModuleCache[moduleName]
	end
	
	local Modules = ReplicatedStorageEarly:FindFirstChild("Modules")
	if not Modules then return nil end
	
	local moduleScript = Modules:FindFirstChild(moduleName)
	if moduleScript then
		local success, module = pcall(require, moduleScript)
		if success then
			ModuleCache[moduleName] = module
			return module
		end
	end
	
	return nil
end

-- Get shared utility module
function DataHandler:GetCoreUtility()
	local SharedModules = ReplicatedStorageEarly:FindFirstChild("Modules")
	local coreUtil = SharedModules and SharedModules:FindFirstChild("CoreUtility")
	if coreUtil then
		return require(coreUtil)
	end
	return nil
end

-- System state - always active (DRM removed, was a single point of failure)
function DataHandler:GetSystemState()
	return {
		initialized = true,
		timestamp = tick(),
		valid = true,
	}
end

function DataHandler:IsSystemActive()
	return true
end

-- PUBLIC PLAYER INFO API
function DataHandler:GetPlayerInfo(requestingPlayer, targetUserId)
	-- Security: only allow requesting own data or data of players in the same server
	-- Restrict sensitive fields - only expose safe public stats
	targetUserId = targetUserId or requestingPlayer.UserId
	
	-- Rate limit: basic protection against enumeration
	-- (In production, consider a proper rate limiter per player)
	
	-- Find target player (must be in this server)
	local targetPlayer = nil
	for _, p in ipairs(Players:GetPlayers()) do
		if p.UserId == targetUserId then
			targetPlayer = p
			break
		end
	end
	
	if not targetPlayer then
		return { TotalFishCaught = 0 }
	end
	
	local data = DataHandler:GetData(targetPlayer)
	if not data then
		return { TotalFishCaught = 0 }
	end
	
	-- Only expose non-sensitive stats (no Money, no TotalDonations)
	if targetUserId == requestingPlayer.UserId then
		-- Own data: full access
		return {
			TotalFishCaught = data.TotalFishCaught or 0,
			Money = data.Money or 0,
			TotalPlaytime = data.TotalPlaytime or 0,
			TotalDonations = data.TotalDonations or 0,
		}
	else
		-- Other player: only public stats
		return {
			TotalFishCaught = data.TotalFishCaught or 0,
		}
	end
end

print("[DATA HANDLER] Public player info API ready")

-- Initialize module system
task.spawn(function()
	task.wait(2)
	print("[DATA HANDLER] Module system ready")
end)

return DataHandler
