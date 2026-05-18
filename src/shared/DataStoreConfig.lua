--[[
    DATASTORE CONFIG
    Place in ReplicatedStorage/Modules/DataStoreConfig.lua
    
    Centralized configuration for all DataStores used in the game
    
    VERSIONING SYSTEM:
    - Ubah DATA_VERSION untuk reset SEMUA data sekaligus
    - Atau ubah version individual jika hanya ingin reset satu tipe data
]]

local DataStoreConfig = {}

-- CENTRALIZED VERSION
-- UBAH ANGKA INI UNTUK RESET SEMUA DATA SEKALIGUS
DataStoreConfig.DATA_VERSION = 3

-- STUDIO SAVE BEHAVIOR
-- false = test Studio memakai DataStore/ProfileStore asli
-- true = test Studio memakai mock in-memory dan tidak persist antar sesi
DataStoreConfig.UseMockDataStoreInStudio = false

-- Individual versions (untuk fine-grained control)
-- Jika ingin reset satu tipe saja tanpa mempengaruhi yang lain
DataStoreConfig.Versions = {
	PlayerData = 3,           -- Player save data version
	LeaderboardFishCaught = 1,
	LeaderboardDonation = 1,
	LeaderboardPlaytime = 1,
	LeaderboardRichest = 1,
	RedeemCodes = 1,          -- Redeem codes data
	AdminLogs = 1,            -- Admin logs data
	AdminList = 1,            -- Admin activity summary
	BanList = 1,              -- Ban list data
	MarketplaceReceipts = 1,  -- Developer product receipt ledger
}

-- HELPER: Generate DataStore Name
-- Combines: BaseName + Individual Version + Global Version
local function generateName(baseName, individualVersion)
	return string.format("%s_v%d_g%d", baseName, individualVersion, DataStoreConfig.DATA_VERSION)
end

-- DATASTORE NAMES (Auto-generated)
-- PlayerData
DataStoreConfig.PlayerData = generateName("PlayerData", DataStoreConfig.Versions.PlayerData)

-- Leaderboards
DataStoreConfig.Leaderboards = {
	FishCaught = generateName("Leaderboard_FishCaught", DataStoreConfig.Versions.LeaderboardFishCaught),
	Donation = generateName("Leaderboard_Donation", DataStoreConfig.Versions.LeaderboardDonation),
	Playtime = generateName("Leaderboard_Playtime", DataStoreConfig.Versions.LeaderboardPlaytime),
	Richest = generateName("Leaderboard_Richest", DataStoreConfig.Versions.LeaderboardRichest),
}

-- Other DataStores
DataStoreConfig.RedeemCodes = generateName("RedeemCodes", DataStoreConfig.Versions.RedeemCodes)
DataStoreConfig.AdminLogs = generateName("AdminLogs", DataStoreConfig.Versions.AdminLogs)
DataStoreConfig.AdminList = generateName("AdminList", DataStoreConfig.Versions.AdminList)
DataStoreConfig.BanList = generateName("BanList", DataStoreConfig.Versions.BanList)
DataStoreConfig.MarketplaceReceipts = generateName("MarketplaceReceipts", DataStoreConfig.Versions.MarketplaceReceipts)

-- LEADERBOARD UPDATE SETTINGS
DataStoreConfig.LeaderboardUpdateInterval = 60 -- seconds
DataStoreConfig.LeaderboardDisplayCount = 100 -- how many players to show on leaderboard

-- DEBUG: Print all DataStore names
function DataStoreConfig.PrintAllNames()
	print("========================================")
	print("DATASTORE NAMES (Global Version:", DataStoreConfig.DATA_VERSION, ")")
	print("========================================")
	print("PlayerData:", DataStoreConfig.PlayerData)
	print("RedeemCodes:", DataStoreConfig.RedeemCodes)
	print("AdminLogs:", DataStoreConfig.AdminLogs)
	print("AdminList:", DataStoreConfig.AdminList)
	print("BanList:", DataStoreConfig.BanList)
	print("MarketplaceReceipts:", DataStoreConfig.MarketplaceReceipts)
	print("--- Leaderboards ---")
	for name, datastoreName in pairs(DataStoreConfig.Leaderboards) do
		print(name .. ":", datastoreName)
	end
	print("========================================")
end

-- UTILITY: Get version info
function DataStoreConfig.GetVersionInfo()
	return {
		GlobalVersion = DataStoreConfig.DATA_VERSION,
		IndividualVersions = DataStoreConfig.Versions,
	}
end

return DataStoreConfig
