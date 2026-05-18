--[[
    REWARD CONFIG
    Place in ReplicatedStorage/Modules/RewardConfig.lua

    Config untuk Daily Reward (30 hari) dan Time Reward
    Daily: Fish rarity Rare-Epic-Legendary + Rod Advance/Epic
    Time: Fish Common/Uncommon murah (setiap interval waktu)
]]

local DEBUG_ENABLED = false -- Set to true to enable debug output
local __print = print

local function debugPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local print = debugPrint

local RewardConfig = {}

-- UI Colors (match dark theme)
RewardConfig.Colors = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	ButtonHover = Color3.fromRGB(45, 45, 48),
	Accent = Color3.fromRGB(70, 130, 255),
	AccentHover = Color3.fromRGB(90, 150, 255),
	AccentGold = Color3.fromRGB(255, 200, 50),
	AccentGoldHover = Color3.fromRGB(255, 220, 80),
	Text = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(50, 50, 55),
	Success = Color3.fromRGB(67, 181, 129),
	Danger = Color3.fromRGB(237, 66, 69),
	Selected = Color3.fromRGB(50, 80, 150),
	Claimed = Color3.fromRGB(60, 60, 65),
	Available = Color3.fromRGB(40, 120, 80),
	Locked = Color3.fromRGB(40, 40, 45),
}

RewardConfig.AnimationDuration = 0.3

-- Rarity Colors
RewardConfig.RarityColors = {
	Common    = Color3.fromRGB(200, 200, 200),
	Uncommon  = Color3.fromRGB(100, 255, 100),
	Rare      = Color3.fromRGB(80,  150, 255),
	Epic      = Color3.fromRGB(200, 100, 255),
	Legendary = Color3.fromRGB(255, 170,   0),
	Mythic    = Color3.fromRGB(255,  50, 100),
	Rod       = Color3.fromRGB(100, 220, 255),
	Money     = Color3.fromRGB(255, 215, 0),
}

--[[
    DAILY REWARD - 30 Hari
    Reward Type:
      "Fish" = { Type = "Fish", FishId = "...", Amount = N }
      "Rod"  = { Type = "Rod", RodId = "..." }
      "Money" = { Type = "Money", Amount = N }
]]
RewardConfig.DailyRewards = {
	-- Day 1-5: Rare Fish
	[1]  = { Type = "Fish", FishId = "Angler_Fish",     Amount = 2, Rarity = "Rare" },
	[2]  = { Type = "Fish", FishId = "Dragon_Fish",     Amount = 2, Rarity = "Rare" },
	[3]  = { Type = "Fish", FishId = "Sun_Fish",        Amount = 3, Rarity = "Rare" },
	[4]  = { Type = "Money", Amount = 5000, Rarity = "Money" },
	[5]  = { Type = "Fish", FishId = "Marlin",          Amount = 2, Rarity = "Rare" },

	-- Day 6-10: Rare + Rod
	[6]  = { Type = "Fish", FishId = "Dugong",          Amount = 3, Rarity = "Rare" },
	[7]  = { Type = "Rod",  RodId = "BloodthreadLineRod", Rarity = "Rod" },
	[8]  = { Type = "Fish", FishId = "BelugaWhiale",    Amount = 2, Rarity = "Rare" },
	[9]  = { Type = "Fish", FishId = "Angler_Fish",     Amount = 3, Rarity = "Rare" },
	[10] = { Type = "Money", Amount = 10000, Rarity = "Money" },

	-- Day 11-15: Epic Fish
	[11] = { Type = "Fish", FishId = "Goblin_Shark",           Amount = 1, Rarity = "Epic" },
	[12] = { Type = "Fish", FishId = "Hammerhead_Shark",       Amount = 1, Rarity = "Epic" },
	[13] = { Type = "Fish", FishId = "Narwehal_Whale",         Amount = 2, Rarity = "Epic" },
	[14] = { Type = "Rod",  RodId = "CelestialStarRod", Rarity = "Rod" },
	[15] = { Type = "Fish", FishId = "Pink_Stingray",          Amount = 1, Rarity = "Epic" },

	-- Day 16-20: Epic + Money
	[16] = { Type = "Fish", FishId = "Whale_Shark",            Amount = 2, Rarity = "Epic" },
	[17] = { Type = "Money", Amount = 25000, Rarity = "Money" },
	[18] = { Type = "Fish", FishId = "Goblin_Shark",           Amount = 1, Rarity = "Epic" },
	[19] = { Type = "Fish", FishId = "Hammerhead_Shark",       Amount = 1, Rarity = "Epic" },
	[20] = { Type = "Rod",  RodId = "EternalLineRod", Rarity = "Rod" },

	-- Day 21-25: Legendary Fish
	[21] = { Type = "Fish", FishId = "Abyssal_Monarch",        Amount = 1, Rarity = "Legendary" },
	[22] = { Type = "Fish", FishId = "Aetherial_Moon",         Amount = 1, Rarity = "Legendary" },
	[23] = { Type = "Money", Amount = 50000, Rarity = "Money" },
	[24] = { Type = "Fish", FishId = "Void_Eater",             Amount = 1, Rarity = "Legendary" },
	[25] = { Type = "Rod",  RodId = "BallonRod", Rarity = "Rod" },

	-- Day 26-30: Legendary + Grand Prize
	[26] = { Type = "Fish", FishId = "Slayer_Bass",            Amount = 1, Rarity = "Legendary" },
	[27] = { Type = "Fish", FishId = "Phantom_Mirror",         Amount = 1, Rarity = "Legendary" },
	[28] = { Type = "Money", Amount = 75000, Rarity = "Money" },
	[29] = { Type = "Fish", FishId = "Glacier",                Amount = 1, Rarity = "Legendary" },
	[30] = { Type = "Rod",  RodId = "CelestialSinewRod", Rarity = "Rod" }, -- Grand Prize: Epic Rod
}

--[[
    TIME REWARD - Cheap Common/Uncommon Fish
    interval = seconds between each claim
]]
RewardConfig.TimeRewards = {
	{
		Name = "5 Minutes",
		Interval = 300, -- 5 menit
		Reward = { Type = "Fish", FishId = "Squid", Amount = 3, Rarity = "Common" },
	},
	{
		Name = "15 Minutes",
		Interval = 900, -- 15 menit
		Reward = { Type = "Fish", FishId = "Achilles_Tang", Amount = 5, Rarity = "Common" },
	},
	{
		Name = "30 Minutes",
		Interval = 1800, -- 30 menit
		Reward = { Type = "Fish", FishId = "Axolotl", Amount = 5, Rarity = "Common" },
	},
	{
		Name = "1 Hour",
		Interval = 3600, -- 1 jam
		Reward = { Type = "Fish", FishId = "Mandarin_Fish", Amount = 4, Rarity = "Common" },
	},
	{
		Name = "2 Hours",
		Interval = 7200, -- 2 jam
		Reward = { Type = "Fish", FishId = "Puffer_Fish", Amount = 3, Rarity = "Uncommon" },
	},
	{
		Name = "4 Hours",
		Interval = 14400, -- 4 jam
		Reward = { Type = "Fish", FishId = "Red_Snapper", Amount = 3, Rarity = "Uncommon" },
	},
}

-- Get display name for fish/rod
function RewardConfig.GetRewardDisplayName(rewardData)
	if rewardData.Type == "Fish" then
		return rewardData.FishId:gsub("_", " ")
	elseif rewardData.Type == "Rod" then
		return rewardData.RodId:gsub("_", " ")
	elseif rewardData.Type == "Money" then
		return "$" .. tostring(rewardData.Amount)
	end
	return "Unknown"
end

-- Get reward description
function RewardConfig.GetRewardDescription(rewardData)
	if rewardData.Type == "Fish" then
		return string.format("%dx %s", rewardData.Amount, rewardData.FishId:gsub("_", " "))
	elseif rewardData.Type == "Rod" then
		return rewardData.RodId:gsub("_", " ")
	elseif rewardData.Type == "Money" then
		return string.format("$%s", tostring(rewardData.Amount))
	end
	return "Unknown Reward"
end

print("[REWARD CONFIG] Loaded")

return RewardConfig
