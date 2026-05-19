local DEBUG_ENABLED = false -- Set to true to enable debug output
local FishConfig = {}

-- Rarity weight untuk random selection
-- Monster = 0: TIDAK ada di random pool! Hanya dari Boss Fish Event.
FishConfig.RarityWeights = {
	Common = 35,      -- 35%
	Uncommon = 28,    -- 28%
	Rare = 18,        -- 18%
	Epic = 10,        -- 10%
	Legendary = 5,    -- 5%
	Mythic = 3,       -- 3%
	Secret = 1,       -- 1%
	-- Monster = 0 (tidak masuk random pool)
}

-- Rarity colors
FishConfig.RarityColors = {
	Common    = Color3.fromRGB(200, 200, 200),  -- Gray
	Uncommon  = Color3.fromRGB(100, 255, 100),  -- Green
	Rare      = Color3.fromRGB(80,  150, 255),  -- Blue
	Epic      = Color3.fromRGB(200, 100, 255),  -- Purple
	Legendary = Color3.fromRGB(255, 170,   0),  -- Orange/Gold
	Mythic    = Color3.fromRGB(255,  50, 100),  -- Red/Pink
	Secret    = Color3.fromRGB(255, 255, 100),  -- Yellow glow
	Monster   = Color3.fromRGB(200,  20,  20),  -- Crimson Red (TERTINGGI)
}

--[[
	PRICE RANGES (dari ListIkan.csv):
	Common: 10 - 140
	Uncommon: 200 - 1,000
	Rare: 1,500 - 3,500
	Epic: 5,000 - 10,000
	Legendary: 25,000 - 40,000
	Mythic: 50,000 - 80,000
	Secret: 200,000 - 500,000
	Monster: 2,000,000 - 10,000,000 (HANYA dari Boss Event)

	LOCATION VALUES (sesuai FishAreaConfig):
	"Anywhere"   = Bisa spawn di mana saja (Open Waters + semua area)
	"DeepSea"    = Area1 (Deep Waters)
	"River"      = Area1 (Deep Waters)
	"Lake"       = Area2 (Tropical Waters)
	"CoralReef"  = Area2 (Tropical Waters)
	"Swamp"      = Area3 (Swamp)
	"Cave"       = Area4 (Extreme Waters)
	"Arctic"     = Area4 (Extreme Waters)
	"Antarctic"  = Area4 (Extreme Waters)
]]

-- Bug #16: Default placeholder image for fish with empty ImageID
FishConfig.DefaultImageID = "rbxassetid://14978880647" -- Placeholder fish icon

FishConfig.Fish = {
	-- COMMON (28 fish) - Price: 10-140
	["Achilles_Tang"]             = { Name = "Achilles Tang",             Rarity = "Common", FishPower = 1,  Price = 10,  ImageID = "", Location = "Anywhere" },
	["Asfur_Angelfish"]           = { Name = "Asfur Angelfish",           Rarity = "Common", FishPower = 1,  Price = 15,  ImageID = "", Location = "Anywhere" },
	["Axolotl"]                   = { Name = "Axolotl",                   Rarity = "Common", FishPower = 2,  Price = 20,  ImageID = "", Location = "Lake" },
	["Barred_Halmet"]             = { Name = "Barred Halmet",             Rarity = "Common", FishPower = 2,  Price = 25,  ImageID = "", Location = "Anywhere" },
	["Blacktip_Grouper"]          = { Name = "Blacktip Grouper",          Rarity = "Common", FishPower = 3,  Price = 30,  ImageID = "", Location = "Anywhere" },
	["Blue_Ring_Angelfish"]       = { Name = "Blue Ring Angelfish",       Rarity = "Common", FishPower = 3,  Price = 35,  ImageID = "", Location = "CoralReef" },
	["Bluespotted_Angel_Fish"]    = { Name = "Bluespotted Angel Fish",    Rarity = "Common", FishPower = 3,  Price = 40,  ImageID = "", Location = "CoralReef" },
	["Bluespotted_Dottyback"]     = { Name = "Bluespotted Dottyback",     Rarity = "Common", FishPower = 4,  Price = 45,  ImageID = "", Location = "CoralReef" },
	["Bluestone_Fish"]            = { Name = "Bluestone Fish",            Rarity = "Common", FishPower = 4,  Price = 50,  ImageID = "", Location = "Anywhere" },
	["Copperband"]                = { Name = "Copperband",                Rarity = "Common", FishPower = 4,  Price = 55,  ImageID = "", Location = "CoralReef" },
	["Damsel_Fish"]               = { Name = "Damsel Fish",              Rarity = "Common", FishPower = 5,  Price = 60,  ImageID = "", Location = "CoralReef" },
	["Doctor_Fish"]               = { Name = "Doctor Fish",               Rarity = "Common", FishPower = 5,  Price = 65,  ImageID = "", Location = "Anywhere" },
	["Fish_Injel"]                = { Name = "Fish Injel",                Rarity = "Common", FishPower = 5,  Price = 70,  ImageID = "", Location = "Anywhere" },
	["Fliying_Fish"]              = { Name = "Flying Fish",               Rarity = "Common", FishPower = 6,  Price = 75,  ImageID = "", Location = "Anywhere" },
	["Indigo_Dottyback"]          = { Name = "Indigo Dottyback",          Rarity = "Common", FishPower = 6,  Price = 80,  ImageID = "", Location = "CoralReef" },
	["Kole_Tang"]                 = { Name = "Kole Tang",                 Rarity = "Common", FishPower = 6,  Price = 85,  ImageID = "", Location = "Anywhere" },
	["Leafy_Sea_Dragon"]          = { Name = "Leafy Sea Dragon",          Rarity = "Common", FishPower = 7,  Price = 90,  ImageID = "", Location = "Anywhere" },
	["Mandarin_Fish"]             = { Name = "Mandarin Fish",             Rarity = "Common", FishPower = 7,  Price = 95,  ImageID = "", Location = "CoralReef" },
	["Marine_Betta"]              = { Name = "Marine Betta",              Rarity = "Common", FishPower = 7,  Price = 100, ImageID = "", Location = "Anywhere" },
	["Neon_Dottyback"]            = { Name = "Neon Dottyback",            Rarity = "Common", FishPower = 8,  Price = 105, ImageID = "", Location = "Anywhere" },
	["Orbict_Bat_Fish"]           = { Name = "Orbict Bat Fish",           Rarity = "Common", FishPower = 8,  Price = 110, ImageID = "", Location = "Anywhere" },
	["Spotfin_Hogfish"]           = { Name = "Spotfin Hogfish",           Rarity = "Common", FishPower = 8,  Price = 115, ImageID = "", Location = "Anywhere" },
	["Spotted_Scat"]              = { Name = "Spotted Scat",              Rarity = "Common", FishPower = 9,  Price = 118, ImageID = "", Location = "Anywhere" },
	["Squid"]                     = { Name = "Squid",                     Rarity = "Common", FishPower = 9,  Price = 120, ImageID = "rbxassetid://125441059957043", Location = "Anywhere" },
	["Star_Fish"]                 = { Name = "Star Fish",                 Rarity = "Common", FishPower = 9,  Price = 125, ImageID = "rbxassetid://72548076286017", Location = "CoralReef" },
	["Striped_Pufferfish"]        = { Name = "Striped Pufferfish",        Rarity = "Common", FishPower = 9,  Price = 130, ImageID = "", Location = "Anywhere" },
	["Threadfin_Bream"]           = { Name = "Threadfin Bream",           Rarity = "Common", FishPower = 10, Price = 135, ImageID = "rbxassetid://98513035709021", Location = "Anywhere" },
	["White_Spotted_Rabbit_fish"] = { Name = "White Spotted Rabbit fish", Rarity = "Common", FishPower = 10, Price = 140, ImageID = "", Location = "Anywhere" },

	-- UNCOMMON (15 fish) - Price: 200-1,000
	["Barracuda"]              = { Name = "Barracuda",              Rarity = "Uncommon", FishPower = 8,  Price = 200,  ImageID = "", Location = "River" },
	["Big_Eyes_Soldier_Fish"]  = { Name = "Big Eyes Soldier Fish",  Rarity = "Uncommon", FishPower = 9,  Price = 260,  ImageID = "", Location = "Anywhere" },
	["Clown_Fish"]             = { Name = "Clown Fish",             Rarity = "Uncommon", FishPower = 10, Price = 320,  ImageID = "", Location = "CoralReef" },
	["Halibut"]                = { Name = "Halibut",                Rarity = "Uncommon", FishPower = 11, Price = 380,  ImageID = "", Location = "Anywhere" },
	["Kerapu"]                 = { Name = "Kerapu",                 Rarity = "Uncommon", FishPower = 12, Price = 440,  ImageID = "", Location = "River" },
	["Lion_Fish"]              = { Name = "Lion Fish",              Rarity = "Uncommon", FishPower = 14, Price = 500,  ImageID = "", Location = "CoralReef" },
	["Mackerel"]               = { Name = "Mackerel",               Rarity = "Uncommon", FishPower = 15, Price = 560,  ImageID = "", Location = "Anywhere" },
	["Moorish_Idol"]           = { Name = "Moorish Idol",           Rarity = "Uncommon", FishPower = 16, Price = 620,  ImageID = "", Location = "CoralReef" },
	["Napoleon_Wrassee"]       = { Name = "Napoleon Wrassee",       Rarity = "Uncommon", FishPower = 17, Price = 680,  ImageID = "", Location = "River" },
	["Puffer_Fish"]            = { Name = "Puffer Fish",            Rarity = "Uncommon", FishPower = 18, Price = 720,  ImageID = "", Location = "Anywhere" },
	["Red_Snapper"]            = { Name = "Red Snapper",            Rarity = "Uncommon", FishPower = 19, Price = 780,  ImageID = "", Location = "River" },
	["Seahorse"]               = { Name = "Seahorse",               Rarity = "Uncommon", FishPower = 20, Price = 840,  ImageID = "", Location = "Lake" },
	["Spanish_Mackerel"]       = { Name = "Spanish Mackerel",       Rarity = "Uncommon", FishPower = 20, Price = 900,  ImageID = "", Location = "Anywhere" },
	["Stingray"]               = { Name = "Stingray",               Rarity = "Uncommon", FishPower = 21, Price = 950,  ImageID = "", Location = "Swamp" },
	["Tuna"]                   = { Name = "Tuna",                   Rarity = "Uncommon", FishPower = 22, Price = 1000, ImageID = "", Location = "Anywhere" },

	-- RARE (6 fish) - Price: 1,500-3,500
	["Angler_Fish"]  = { Name = "Angler Fish",   Rarity = "Rare", FishPower = 25, Price = 1500, ImageID = "", Location = "DeepSea" },
	["BelugaWhiale"] = { Name = "Beluga Whale",   Rarity = "Rare", FishPower = 30, Price = 1900, ImageID = "", Location = "Arctic" },
	["Dragon_Fish"]  = { Name = "Dragon Fish",   Rarity = "Rare", FishPower = 35, Price = 2300, ImageID = "", Location = "DeepSea" },
	["Dugong"]       = { Name = "Dugong",         Rarity = "Rare", FishPower = 38, Price = 2700, ImageID = "", Location = "Lake" },
	["Marlin"]       = { Name = "Marlin",         Rarity = "Rare", FishPower = 44, Price = 3100, ImageID = "", Location = "Anywhere" },
	["Sun_Fish"]     = { Name = "Sun Fish",       Rarity = "Rare", FishPower = 50, Price = 3500, ImageID = "", Location = "Anywhere" },

	-- EPIC (5 fish) - Price: 5,000-10,000
	["Goblin_Shark"]      = { Name = "Goblin Shark",     Rarity = "Epic", FishPower = 55,  Price = 5000,  ImageID = "", Location = "DeepSea" },
	["Hammerhead_Shark"]  = { Name = "Hammerhead Shark",  Rarity = "Epic", FishPower = 65,  Price = 6500,  ImageID = "", Location = "Anywhere" },
	["Narwehal_Whale"]    = { Name = "Narwhal Whale",     Rarity = "Epic", FishPower = 75,  Price = 7500,  ImageID = "", Location = "Arctic" },
	["Pink_Stingray"]     = { Name = "Pink Stingray",     Rarity = "Epic", FishPower = 85,  Price = 8500,  ImageID = "", Location = "Swamp" },
	["Whale_Shark"]       = { Name = "Whale Shark",       Rarity = "Epic", FishPower = 95,  Price = 10000, ImageID = "", Location = "Anywhere" },

	-- LEGENDARY (14 fish) - Price: 25,000-40,000
	["Abyssal_Monarch"]    = { Name = "Abyssal Monarch",    Rarity = "Legendary", FishPower = 95,  Price = 25000, ImageID = "", Location = "DeepSea" },
	["Aetherial_Moon"]     = { Name = "Aetherial Moon",     Rarity = "Legendary", FishPower = 98,  Price = 26000, ImageID = "", Location = "Anywhere" },
	["Aetherial_Star"]     = { Name = "Aetherial Star",     Rarity = "Legendary", FishPower = 102, Price = 27000, ImageID = "", Location = "Anywhere" },
	["Glacier"]            = { Name = "Glacier",            Rarity = "Legendary", FishPower = 105, Price = 28000, ImageID = "", Location = "Antarctic" },
	["Luminous_Archon"]    = { Name = "Luminous Archon",    Rarity = "Legendary", FishPower = 108, Price = 29500, ImageID = "", Location = "Cave" },
	["Midnight_Soul"]      = { Name = "Midnight Soul",      Rarity = "Legendary", FishPower = 112, Price = 31000, ImageID = "", Location = "Cave" },
	["Nova_Koi"]           = { Name = "Nova Koi",           Rarity = "Legendary", FishPower = 115, Price = 32000, ImageID = "", Location = "Lake" },
	["Oracle_Koi"]         = { Name = "Oracle Koi",         Rarity = "Legendary", FishPower = 118, Price = 33000, ImageID = "", Location = "Lake" },
	["Phantom_Mirror"]     = { Name = "Phantom Mirror",     Rarity = "Legendary", FishPower = 122, Price = 34000, ImageID = "", Location = "Cave" },
	["PinkDragonStingray"] = { Name = "PinkDragonStingray", Rarity = "Legendary", FishPower = 125, Price = 35000, ImageID = "", Location = "Swamp" },
	["Slayer_Bass"]        = { Name = "Slayer Bass",        Rarity = "Legendary", FishPower = 128, Price = 36500, ImageID = "", Location = "River" },
	["Solaris_Great_Fin"]  = { Name = "Solaris Great Fin",  Rarity = "Legendary", FishPower = 132, Price = 37500, ImageID = "", Location = "DeepSea" },
	["Verdant"]            = { Name = "Verdant",            Rarity = "Legendary", FishPower = 136, Price = 38500, ImageID = "", Location = "Swamp" },
	["Void_Eater"]         = { Name = "Void Eater",         Rarity = "Legendary", FishPower = 140, Price = 40000, ImageID = "", Location = "Cave" },

	-- MYTHIC (9 fish) - Price: 50,000-80,000
	["BlueDragonWhale"]    = { Name = "BlueDragonWhale",    Rarity = "Mythic", FishPower = 140, Price = 50000, ImageID = "", Location = "DeepSea" },
	["Crocodile_Obsidian"] = { Name = "Crocodile Obsidian", Rarity = "Mythic", FishPower = 152, Price = 53500, ImageID = "", Location = "Swamp" },
	["Crystalline_Prism"]  = { Name = "Crystalline Prism",  Rarity = "Mythic", FishPower = 163, Price = 57000, ImageID = "", Location = "Cave" },
	["Galaxtic_Squid"]     = { Name = "Galaxtic Squid",     Rarity = "Mythic", FishPower = 175, Price = 61000, ImageID = "", Location = "DeepSea" },
	["Magma_Core"]         = { Name = "Magma Core",         Rarity = "Mythic", FishPower = 185, Price = 65000, ImageID = "", Location = "Cave" },
	["Nebula_Squid"]       = { Name = "Nebula Squid",       Rarity = "Mythic", FishPower = 196, Price = 69000, ImageID = "", Location = "DeepSea" },
	["Obsidian_Depth"]     = { Name = "Obsidian Depth",     Rarity = "Mythic", FishPower = 208, Price = 73000, ImageID = "", Location = "DeepSea" },
	["Obsidian_Gold"]      = { Name = "Obsidian Gold",      Rarity = "Mythic", FishPower = 219, Price = 76500, ImageID = "", Location = "Cave" },
	["Titan_Remnant"]      = { Name = "Titan Remnant",      Rarity = "Mythic", FishPower = 230, Price = 80000, ImageID = "", Location = "Anywhere" },

	-- SECRET (35 fish) - Price: 200,000-500,000
	["AbysalShark"]          = { Name = "AbysalShark",          Rarity = "Secret", FishPower = 230, Price = 200000, ImageID = "", Location = "DeepSea" },
	["Atomic_Shark"]         = { Name = "Atomic Shark",         Rarity = "Secret", FishPower = 232, Price = 209000, ImageID = "", Location = "DeepSea" },
	["BabyCroc"]             = { Name = "BabyCroc",             Rarity = "Secret", FishPower = 234, Price = 218000, ImageID = "", Location = "Swamp" },
	["BlackMagicShark"]      = { Name = "BlackMagicShark",      Rarity = "Secret", FishPower = 236, Price = 226000, ImageID = "", Location = "DeepSea" },
	["BlueWhale"]            = { Name = "BlueWhale",            Rarity = "Secret", FishPower = 238, Price = 235000, ImageID = "", Location = "Arctic" },
	["CosmicAlan"]           = { Name = "CosmicAlan",           Rarity = "Secret", FishPower = 240, Price = 244000, ImageID = "", Location = "Anywhere" },
	["DunkyB"]               = { Name = "DunkyB",               Rarity = "Secret", FishPower = 242, Price = 253000, ImageID = "", Location = "DeepSea" },
	["Frenzy_Shark"]         = { Name = "Frenzy Shark",         Rarity = "Secret", FishPower = 244, Price = 262000, ImageID = "", Location = "Anywhere" },
	["Ghost_Leviathan"]      = { Name = "Ghost Leviathan",      Rarity = "Secret", FishPower = 246, Price = 271000, ImageID = "", Location = "DeepSea" },
	["GreatHammer"]          = { Name = "GreatHammer",          Rarity = "Secret", FishPower = 248, Price = 280000, ImageID = "", Location = "Anywhere" },
	["HammerheadMecha"]      = { Name = "HammerheadMecha",      Rarity = "Secret", FishPower = 250, Price = 288000, ImageID = "", Location = "DeepSea" },
	["Ichthyosaurus"]        = { Name = "Ichthyosaurus",        Rarity = "Secret", FishPower = 252, Price = 297000, ImageID = "", Location = "Anywhere" },
	["KomainuFish"]          = { Name = "KomainuFish",          Rarity = "Secret", FishPower = 254, Price = 306000, ImageID = "", Location = "Lake" },
	["Leviatan"]             = { Name = "Leviatan",             Rarity = "Secret", FishPower = 256, Price = 315000, ImageID = "", Location = "DeepSea" },
	["Pumpkin_Crab"]         = { Name = "Pumpkin Crab",         Rarity = "Secret", FishPower = 258, Price = 324000, ImageID = "", Location = "CoralReef" },
	["Hamerhead_Abbys"]      = { Name = "Hammerhead Abyss",     Rarity = "Secret", FishPower = 260, Price = 332000, ImageID = "", Location = "DeepSea" },
	["Spectral_Jaws"]        = { Name = "Spectral Jaws",        Rarity = "Secret", FishPower = 262, Price = 341000, ImageID = "", Location = "Cave" },
	["MechaShark_High"]      = { Name = "MechaShark High",      Rarity = "Secret", FishPower = 264, Price = 350000, ImageID = "", Location = "DeepSea" },
	["MrSnappy"]             = { Name = "MrSnappy",             Rarity = "Secret", FishPower = 266, Price = 359000, ImageID = "", Location = "Swamp" },
	["NurseShark"]           = { Name = "NurseShark",           Rarity = "Secret", FishPower = 268, Price = 368000, ImageID = "", Location = "Anywhere" },
	["Plasma_Serpent"]       = { Name = "Plasma Serpent",       Rarity = "Secret", FishPower = 270, Price = 377000, ImageID = "", Location = "Cave" },
	["PorBeagle"]            = { Name = "PorBeagle",            Rarity = "Secret", FishPower = 272, Price = 385000, ImageID = "", Location = "Arctic" },
	["RadiaFin"]             = { Name = "RadiaFin",             Rarity = "Secret", FishPower = 274, Price = 394000, ImageID = "", Location = "Anywhere" },
	["Retro_Octopus"]        = { Name = "Retro Octopus",        Rarity = "Secret", FishPower = 276, Price = 403000, ImageID = "", Location = "CoralReef" },
	["Robo_Shark"]           = { Name = "Robo Shark",           Rarity = "Secret", FishPower = 278, Price = 412000, ImageID = "", Location = "DeepSea" },
	["Shark_Chain"]          = { Name = "Shark Chain",          Rarity = "Secret", FishPower = 280, Price = 421000, ImageID = "", Location = "DeepSea" },
	["Sharkjira"]            = { Name = "Sharkjira",            Rarity = "Secret", FishPower = 282, Price = 429000, ImageID = "", Location = "DeepSea" },
	["Squid_Dark"]           = { Name = "Squid Dark",           Rarity = "Secret", FishPower = 284, Price = 438000, ImageID = "", Location = "DeepSea" },
	["Transparent_Octopus"]  = { Name = "Transparent Octopus",  Rarity = "Secret", FishPower = 286, Price = 447000, ImageID = "", Location = "CoralReef" },
	["Zombie_Meg"]           = { Name = "Zombie Meg",           Rarity = "Secret", FishPower = 288, Price = 456000, ImageID = "", Location = "DeepSea" },
	["crocodile"]            = { Name = "Crocodile",            Rarity = "Secret", FishPower = 290, Price = 465000, ImageID = "", Location = "Swamp" },
	["greatWhite"]           = { Name = "Great White",          Rarity = "Secret", FishPower = 293, Price = 474000, ImageID = "", Location = "Anywhere" },
	["killerWhaleMagic"]     = { Name = "Killer Whale Magic",   Rarity = "Secret", FishPower = 296, Price = 482000, ImageID = "", Location = "Arctic" },
	["leopluradon"]          = { Name = "Leopluradon",          Rarity = "Secret", FishPower = 298, Price = 491000, ImageID = "", Location = "DeepSea" },
	["whaleShark"]           = { Name = "Whale Shark",          Rarity = "Secret", FishPower = 300, Price = 500000, ImageID = "", Location = "DeepSea" },

	-- MONSTER (7 fish) - Price: 2,000,000 - 10,000,000
	-- TIDAK bisa didapat dari fishing biasa! Weight = 0 di RarityWeights.
	-- HANYA didapat sebagai Reward dari memenangkan Boss Fish Event co-op.
	-- Harga 10-20x lipat dari Secret fish termahal (500,000).
	["Limadon"]           = { Name = "Limadon",           Rarity = "Monster", FishPower = 500,  Price = 2000000,  ImageID = "rbxassetid://105166452541646", Location = "Anywhere" },
	["Crab"]              = { Name = "CrabMonster",        Rarity = "Monster", FishPower = 550,  Price = 2500000,  ImageID = "rbxassetid://99695477760695",  Location = "Anywhere" },
	["Crocodile_Monster"] = { Name = "CrocodileMonster",   Rarity = "Monster", FishPower = 700,  Price = 4000000,  ImageID = "rbxassetid://74667642181466",  Location = "Anywhere" },
	["Tellurop"]          = { Name = "Tellurrop",          Rarity = "Monster", FishPower = 750,  Price = 4500000,  ImageID = "rbxassetid://119313905645216", Location = "Anywhere" },
	["Squid_Tentacle"]    = { Name = "Krakern",            Rarity = "Monster", FishPower = 850,  Price = 5500000,  ImageID = "rbxassetid://129556763102550", Location = "Anywhere" },
	["Kentriplokame"]     = { Name = "Kentriplokame",      Rarity = "Monster", FishPower = 1000, Price = 7500000,  ImageID = "",                            Location = "Anywhere" },
	["Scolokarck"]        = { Name = "Scolocrack",         Rarity = "Monster", FishPower = 1200, Price = 10000000, ImageID = "rbxassetid://84515477176710",  Location = "Anywhere" },
}


-- Function untuk get random fish berdasarkan rarity weight
function FishConfig.GetRandomFish()
	-- Calculate total weight
	local totalWeight = 0
	for _, weight in pairs(FishConfig.RarityWeights) do
		totalWeight = totalWeight + weight
	end

	-- Random selection
	local random = math.random(1, totalWeight)
	local currentWeight = 0
	local selectedRarity = "Common"

	for rarity, weight in pairs(FishConfig.RarityWeights) do
		currentWeight = currentWeight + weight
		if random <= currentWeight then
			selectedRarity = rarity
			break
		end
	end

	-- Get all fish of selected rarity
	local fishPool = {}
	for fishId, fishData in pairs(FishConfig.Fish) do
		if fishData.Rarity == selectedRarity then
			table.insert(fishPool, fishId)
		end
	end

	-- Return random fish from pool
	if #fishPool > 0 then
		local randomFish = fishPool[math.random(1, #fishPool)]
		return randomFish, FishConfig.Fish[randomFish]
	end

	-- Fallback ke ikan pertama
	local firstFish = next(FishConfig.Fish)
	return firstFish, FishConfig.Fish[firstFish]
end

-- Count fish per rarity
function FishConfig.GetFishCount()
	local counts = {}
	for fishId, fishData in pairs(FishConfig.Fish) do
		counts[fishData.Rarity] = (counts[fishData.Rarity] or 0) + 1
	end
	return counts
end

-- Get a random fish ID by specific rarity (used for migration)
-- If rarity not found, falls back to Common
function FishConfig.GetRandomFishByRarity(targetRarity)
	local pool = {}
	for fishId, fishData in pairs(FishConfig.Fish) do
		if fishData.Rarity == targetRarity then
			table.insert(pool, fishId)
		end
	end

	-- Fallback ke Common jika rarity tidak ditemukan (e.g. Monster tidak masuk pool normal)
	if #pool == 0 then
		for fishId, fishData in pairs(FishConfig.Fish) do
			if fishData.Rarity == "Common" then
				table.insert(pool, fishId)
			end
		end
	end

	if #pool > 0 then
		return pool[math.random(1, #pool)]
	end

	-- Last resort: return first fish ever
	return next(FishConfig.Fish)
end

-- Bug #16: Helper to get fish image with fallback for empty ImageID
function FishConfig.GetFishImage(fishId)
	local fishData = FishConfig.Fish[fishId]
	if fishData and fishData.ImageID and fishData.ImageID ~= "" then
		return fishData.ImageID
	end
	return FishConfig.DefaultImageID
end

local _counts = FishConfig.GetFishCount()
local _total = 0
for _, v in pairs(_counts) do _total = _total + v end
if DEBUG_ENABLED then print(string.format("[FISH CONFIG] Loaded with %d fish (%d total rarities) + 7 Monsters", _total - (_counts["Monster"] or 0), _total)) end

return FishConfig
