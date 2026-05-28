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
	["Achilles_Tang"] = {
		Name = "Achilles Tang",
		Rarity = "Common",
		FishPower = 1,
		Price = 35,
		ImageID = "rbxassetid://103517627747533",
		Location = "Anywhere",
		MinWeight = 0.25,
		MaxWeight = 2.5,
	},
	["Asfur_Angelfish"] = {
		Name = "Asfur Angelfish",
		Rarity = "Common",
		FishPower = 1,
		Price = 40,
		ImageID = "rbxassetid://82887710732370",
		Location = "Anywhere",
		MinWeight = 0.2,
		MaxWeight = 2.2,
	},
	["Axolotl"] = {
		Name = "Axolotl",
		Rarity = "Common",
		FishPower = 2,
		Price = 45,
		ImageID = "rbxassetid://84296793638195",
		Location = "Lake",
		MinWeight = 0.2,
		MaxWeight = 3.5,
	},
	["Barred_Halmet"] = {
		Name = "Barred Halmet",
		Rarity = "Common",
		FishPower = 2,
		Price = 50,
		ImageID = "rbxassetid://106555979755553",
		Location = "Anywhere",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Blacktip_Grouper"] = {
		Name = "Blacktip Grouper",
		Rarity = "Common",
		FishPower = 3,
		Price = 60,
		ImageID = "rbxassetid://113264812247586",
		Location = "Anywhere",
		MinWeight = 4.0,
		MaxWeight = 45.0,
	},
	["Blue_Ring_Angelfish"] = {
		Name = "Blue Ring Angelfish",
		Rarity = "Common",
		FishPower = 3,
		Price = 55,
		ImageID = "rbxassetid://106304342295142",
		Location = "CoralReef",
		MinWeight = 0.2,
		MaxWeight = 2.2,
	},
	["Bluespotted_Angel_Fish"] = {
		Name = "Bluespotted Angel Fish",
		Rarity = "Common",
		FishPower = 3,
		Price = 60,
		ImageID = "rbxassetid://90626087616763",
		Location = "CoralReef",
		MinWeight = 0.2,
		MaxWeight = 2.2,
	},
	["Bluespotted_Dottyback"] = {
		Name = "Bluespotted Dottyback",
		Rarity = "Common",
		FishPower = 4,
		Price = 55,
		ImageID = "rbxassetid://97133097741312",
		Location = "CoralReef",
		MinWeight = 0.08,
		MaxWeight = 1.1,
	},
	["Bluestone_Fish"] = {
		Name = "Bluestone Fish",
		Rarity = "Common",
		FishPower = 4,
		Price = 70,
		ImageID = "rbxassetid://104815606190268",
		Location = "Anywhere",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Copperband"] = {
		Name = "Copperband",
		Rarity = "Common",
		FishPower = 4,
		Price = 75,
		ImageID = "rbxassetid://121567377783684",
		Location = "CoralReef",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Damsel_Fish"] = {
		Name = "Damsel Fish",
		Rarity = "Common",
		FishPower = 5,
		Price = 70,
		ImageID = "rbxassetid://72473602620744",
		Location = "CoralReef",
		MinWeight = 0.08,
		MaxWeight = 1.1,
	},
	["Doctor_Fish"] = {
		Name = "Doctor Fish",
		Rarity = "Common",
		FishPower = 5,
		Price = 85,
		ImageID = "rbxassetid://119795267516655",
		Location = "Anywhere",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Fish_Injel"] = {
		Name = "Fish Injel",
		Rarity = "Common",
		FishPower = 5,
		Price = 90,
		ImageID = "rbxassetid://123793499407078",
		Location = "Anywhere",
		MinWeight = 0.2,
		MaxWeight = 2.2,
	},
	["Fliying_Fish"] = {
		Name = "Flying Fish",
		Rarity = "Common",
		FishPower = 6,
		Price = 95,
		ImageID = "rbxassetid://83222594566570",
		Location = "Anywhere",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Indigo_Dottyback"] = {
		Name = "Indigo Dottyback",
		Rarity = "Common",
		FishPower = 6,
		Price = 85,
		ImageID = "rbxassetid://132681359869810",
		Location = "CoralReef",
		MinWeight = 0.08,
		MaxWeight = 1.1,
	},
	["Kole_Tang"] = {
		Name = "Kole Tang",
		Rarity = "Common",
		FishPower = 6,
		Price = 110,
		ImageID = "rbxassetid://79920017049761",
		Location = "Anywhere",
		MinWeight = 0.25,
		MaxWeight = 2.5,
	},
	["Leafy_Sea_Dragon"] = {
		Name = "Leafy Sea Dragon",
		Rarity = "Common",
		FishPower = 7,
		Price = 95,
		ImageID = "rbxassetid://82989903206640",
		Location = "Anywhere",
		MinWeight = 0.05,
		MaxWeight = 0.7,
	},
	["Mandarin_Fish"] = {
		Name = "Mandarin Fish",
		Rarity = "Common",
		FishPower = 7,
		Price = 120,
		ImageID = "rbxassetid://140016974392277",
		Location = "CoralReef",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Marine_Betta"] = {
		Name = "Marine Betta",
		Rarity = "Common",
		FishPower = 7,
		Price = 100,
		ImageID = "rbxassetid://93546635269458",
		Location = "Anywhere",
		MinWeight = 0.08,
		MaxWeight = 1.1,
	},
	["Neon_Dottyback"] = {
		Name = "Neon Dottyback",
		Rarity = "Common",
		FishPower = 8,
		Price = 110,
		ImageID = "rbxassetid://92969697399464",
		Location = "Anywhere",
		MinWeight = 0.08,
		MaxWeight = 1.1,
	},
	["Orbict_Bat_Fish"] = {
		Name = "Orbict Bat Fish",
		Rarity = "Common",
		FishPower = 8,
		Price = 130,
		ImageID = "rbxassetid://135155314174734",
		Location = "Anywhere",
		MinWeight = 0.5,
		MaxWeight = 6.0,
	},
	["Spotfin_Hogfish"] = {
		Name = "Spotfin Hogfish",
		Rarity = "Common",
		FishPower = 8,
		Price = 140,
		ImageID = "rbxassetid://73821612253499",
		Location = "Anywhere",
		MinWeight = 0.5,
		MaxWeight = 6.0,
	},
	["Spotted_Scat"] = {
		Name = "Spotted Scat",
		Rarity = "Common",
		FishPower = 9,
		Price = 140,
		ImageID = "rbxassetid://132336397518878",
		Location = "Anywhere",
		MinWeight = 0.5,
		MaxWeight = 6.0,
	},
	["Squid"] = {
		Name = "Squid",
		Rarity = "Common",
		FishPower = 9,
		Price = 170,
		ImageID = "rbxassetid://98555945968076",
		Location = "Anywhere",
		MinWeight = 3.0,
		MaxWeight = 45.0,
	},
	["Star_Fish"] = {
		Name = "Star Fish",
		Rarity = "Common",
		FishPower = 9,
		Price = 130,
		ImageID = "rbxassetid://138891910849189",
		Location = "CoralReef",
		MinWeight = 0.1,
		MaxWeight = 1.2,
	},
	["Striped_Pufferfish"] = {
		Name = "Striped Pufferfish",
		Rarity = "Common",
		FishPower = 9,
		Price = 160,
		ImageID = "rbxassetid://74716863947210",
		Location = "Anywhere",
		MinWeight = 0.4,
		MaxWeight = 4.0,
	},
	["Threadfin_Bream"] = {
		Name = "Threadfin Bream",
		Rarity = "Common",
		FishPower = 10,
		Price = 170,
		ImageID = "rbxassetid://93162883614490",
		Location = "Anywhere",
		MinWeight = 0.6,
		MaxWeight = 4.0,
	},
	["White_Spotted_Rabbit_fish"] = {
		Name = "White Spotted Rabbit fish",
		Rarity = "Common",
		FishPower = 10,
		Price = 170,
		ImageID = "rbxassetid://119401636355282",
		Location = "Anywhere",
		MinWeight = 0.4,
		MaxWeight = 2.8,
	},

	-- UNCOMMON (15 fish) - Price: 200-1,000
	["Barracuda"] = {
		Name = "Barracuda",
		Rarity = "Uncommon",
		FishPower = 8,
		Price = 200,
		ImageID = "rbxassetid://114961107128093",
		Location = "River",
		MinWeight = 6.0,
		MaxWeight = 35.0,
	},
	["Big_Eyes_Soldier_Fish"] = {
		Name = "Big Eyes Soldier Fish",
		Rarity = "Uncommon",
		FishPower = 9,
		Price = 250,
		ImageID = "rbxassetid://92661898337398",
		Location = "Anywhere",
		MinWeight = 1.0,
		MaxWeight = 12.0,
	},
	["Clown_Fish"] = {
		Name = "Clown Fish",
		Rarity = "Uncommon",
		FishPower = 10,
		Price = 230,
		ImageID = "rbxassetid://119910343668478",
		Location = "CoralReef",
		MinWeight = 0.05,
		MaxWeight = 0.4,
	},
	["Halibut"] = {
		Name = "Halibut",
		Rarity = "Uncommon",
		FishPower = 11,
		Price = 350,
		ImageID = "rbxassetid://108670122352220",
		Location = "Anywhere",
		MinWeight = 8.0,
		MaxWeight = 70.0,
	},
	["Kerapu"] = {
		Name = "Kerapu",
		Rarity = "Uncommon",
		FishPower = 12,
		Price = 390,
		ImageID = "rbxassetid://96781967671535",
		Location = "River",
		MinWeight = 4.0,
		MaxWeight = 45.0,
	},
	["Lion_Fish"] = {
		Name = "Lion Fish",
		Rarity = "Uncommon",
		FishPower = 14,
		Price = 390,
		ImageID = "rbxassetid://132466848621936",
		Location = "CoralReef",
		MinWeight = 0.2,
		MaxWeight = 2.5,
	},
	["Mackerel"] = {
		Name = "Mackerel",
		Rarity = "Uncommon",
		FishPower = 15,
		Price = 490,
		ImageID = "rbxassetid://105897449442695",
		Location = "Anywhere",
		MinWeight = 1.2,
		MaxWeight = 14.0,
	},
	["Moorish_Idol"] = {
		Name = "Moorish Idol",
		Rarity = "Uncommon",
		FishPower = 16,
		Price = 490,
		ImageID = "rbxassetid://81594460040741",
		Location = "CoralReef",
		MinWeight = 0.2,
		MaxWeight = 2.0,
	},
	["Napoleon_Wrassee"] = {
		Name = "Napoleon Wrassee",
		Rarity = "Uncommon",
		FishPower = 17,
		Price = 590,
		ImageID = "rbxassetid://133290265659812",
		Location = "River",
		MinWeight = 8.0,
		MaxWeight = 70.0,
	},
	["Puffer_Fish"] = {
		Name = "Puffer Fish",
		Rarity = "Uncommon",
		FishPower = 18,
		Price = 580,
		ImageID = "rbxassetid://106671987402531",
		Location = "Anywhere",
		MinWeight = 0.4,
		MaxWeight = 4.0,
	},
	["Red_Snapper"] = {
		Name = "Red Snapper",
		Rarity = "Uncommon",
		FishPower = 19,
		Price = 700,
		ImageID = "rbxassetid://114158139750505",
		Location = "River",
		MinWeight = 1.0,
		MaxWeight = 16.0,
	},
	["Seahorse"] = {
		Name = "Seahorse",
		Rarity = "Uncommon",
		FishPower = 20,
		Price = 570,
		ImageID = "rbxassetid://77432686944521",
		Location = "Lake",
		MinWeight = 0.05,
		MaxWeight = 0.7,
	},
	["Spanish_Mackerel"] = {
		Name = "Spanish Mackerel",
		Rarity = "Uncommon",
		FishPower = 20,
		Price = 800,
		ImageID = "rbxassetid://73553733426687",
		Location = "Anywhere",
		MinWeight = 1.2,
		MaxWeight = 14.0,
	},
	["Stingray"] = {
		Name = "Stingray",
		Rarity = "Uncommon",
		FishPower = 21,
		Price = 990,
		ImageID = "rbxassetid://136918641696763",
		Location = "Swamp",
		MinWeight = 40.0,
		MaxWeight = 800.0,
	},
	["Tuna"] = {
		Name = "Tuna",
		Rarity = "Uncommon",
		FishPower = 22,
		Price = 1050,
		ImageID = "rbxassetid://82964110361057",
		Location = "Anywhere",
		MinWeight = 20.0,
		MaxWeight = 220.0,
	},

	-- RARE (6 fish) - Price: 1,500-3,500
	["Angler_Fish"] = {
		Name = "Angler Fish",
		Rarity = "Rare",
		FishPower = 25,
		Price = 1100,
		ImageID = "rbxassetid://98654578899124",
		Location = "DeepSea",
		MinWeight = 5.0,
		MaxWeight = 60.0,
	},
	["BelugaWhiale"] = {
		Name = "Beluga Whale",
		Rarity = "Rare",
		FishPower = 30,
		Price = 2000,
		ImageID = "rbxassetid://106897395359258",
		Location = "Arctic",
		MinWeight = 600.0,
		MaxWeight = 1600.0,
	},
	["Dragon_Fish"] = {
		Name = "Dragon Fish",
		Rarity = "Rare",
		FishPower = 35,
		Price = 2000,
		ImageID = "rbxassetid://100575084754969",
		Location = "DeepSea",
		MinWeight = 5.0,
		MaxWeight = 60.0,
	},
	["Dugong"] = {
		Name = "Dugong",
		Rarity = "Rare",
		FishPower = 38,
		Price = 2800,
		ImageID = "rbxassetid://92263238431344",
		Location = "Lake",
		MinWeight = 250.0,
		MaxWeight = 650.0,
	},
	["Marlin"] = {
		Name = "Marlin",
		Rarity = "Rare",
		FishPower = 44,
		Price = 3350,
		ImageID = "rbxassetid://80862130252953",
		Location = "Anywhere",
		MinWeight = 45.0,
		MaxWeight = 350.0,
	},
	["Sun_Fish"] = {
		Name = "Sun Fish",
		Rarity = "Rare",
		FishPower = 50,
		Price = 4400,
		ImageID = "rbxassetid://122175644141832",
		Location = "Anywhere",
		MinWeight = 300.0,
		MaxWeight = 2300.0,
	},

	-- EPIC (5 fish) - Price: 5,000-10,000
	["Goblin_Shark"] = {
		Name = "Goblin Shark",
		Rarity = "Epic",
		FishPower = 55,
		Price = 4500,
		ImageID = "rbxassetid://86687749943150",
		Location = "DeepSea",
		MinWeight = 80.0,
		MaxWeight = 320.0,
	},
	["Hammerhead_Shark"] = {
		Name = "Hammerhead Shark",
		Rarity = "Epic",
		FishPower = 65,
		Price = 7250,
		ImageID = "rbxassetid://132282993743808",
		Location = "Anywhere",
		MinWeight = 120.0,
		MaxWeight = 1200.0,
	},
	["Narwehal_Whale"] = {
		Name = "Narwhal Whale",
		Rarity = "Epic",
		FishPower = 75,
		Price = 9500,
		ImageID = "rbxassetid://93699152472664",
		Location = "Arctic",
		MinWeight = 700.0,
		MaxWeight = 1800.0,
	},
	["Pink_Stingray"] = {
		Name = "Pink Stingray",
		Rarity = "Epic",
		FishPower = 85,
		Price = 10500,
		ImageID = "rbxassetid://79835538583353",
		Location = "Swamp",
		MinWeight = 40.0,
		MaxWeight = 800.0,
	},
	["Whale_Shark"] = {
		Name = "Whale Shark",
		Rarity = "Epic",
		FishPower = 95,
		Price = 16000,
		ImageID = "rbxassetid://122742071977770",
		Location = "Anywhere",
		MinWeight = 7000.0,
		MaxWeight = 21000.0,
	},

	-- LEGENDARY (14 fish) - Price: 25,000-40,000
	["Abyssal_Monarch"] = {
		Name = "Abyssal Monarch",
		Rarity = "Legendary",
		FishPower = 95,
		Price = 15500,
		ImageID = "rbxassetid://96337278159447",
		Location = "DeepSea",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Aetherial_Moon"] = {
		Name = "Aetherial Moon",
		Rarity = "Legendary",
		FishPower = 98,
		Price = 17500,
		ImageID = "rbxassetid://128582939655913",
		Location = "Anywhere",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Aetherial_Star"] = {
		Name = "Aetherial Star",
		Rarity = "Legendary",
		FishPower = 102,
		Price = 20000,
		ImageID = "rbxassetid://105297546083881",
		Location = "Anywhere",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Glacier"] = {
		Name = "Glacier",
		Rarity = "Legendary",
		FishPower = 105,
		Price = 22000,
		ImageID = "rbxassetid://85655734561688",
		Location = "Antarctic",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Luminous_Archon"] = {
		Name = "Luminous Archon",
		Rarity = "Legendary",
		FishPower = 108,
		Price = 24500,
		ImageID = "rbxassetid://132184856870713",
		Location = "Cave",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Midnight_Soul"] = {
		Name = "Midnight Soul",
		Rarity = "Legendary",
		FishPower = 112,
		Price = 27000,
		ImageID = "rbxassetid://122159561061777",
		Location = "Cave",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Nova_Koi"] = {
		Name = "Nova Koi",
		Rarity = "Legendary",
		FishPower = 115,
		Price = 25500,
		ImageID = "rbxassetid://82856863243775",
		Location = "Lake",
		MinWeight = 2.1,
		MaxWeight = 24.0,
	},
	["Oracle_Koi"] = {
		Name = "Oracle Koi",
		Rarity = "Legendary",
		FishPower = 118,
		Price = 28000,
		ImageID = "rbxassetid://98028439374383",
		Location = "Lake",
		MinWeight = 2.1,
		MaxWeight = 24.0,
	},
	["Phantom_Mirror"] = {
		Name = "Phantom Mirror",
		Rarity = "Legendary",
		FishPower = 122,
		Price = 34500,
		ImageID = "rbxassetid://84199971434135",
		Location = "Cave",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["PinkDragonStingray"] = {
		Name = "PinkDragonStingray",
		Rarity = "Legendary",
		FishPower = 125,
		Price = 37000,
		ImageID = "rbxassetid://130935733573709",
		Location = "Swamp",
		MinWeight = 40.0,
		MaxWeight = 800.0,
	},
	["Slayer_Bass"] = {
		Name = "Slayer Bass",
		Rarity = "Legendary",
		FishPower = 128,
		Price = 35000,
		ImageID = "rbxassetid://102144387774674",
		Location = "River",
		MinWeight = 2.1,
		MaxWeight = 24.0,
	},
	["Solaris_Great_Fin"] = {
		Name = "Solaris Great Fin",
		Rarity = "Legendary",
		FishPower = 132,
		Price = 42500,
		ImageID = "rbxassetid://90612352970800",
		Location = "DeepSea",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Verdant"] = {
		Name = "Verdant",
		Rarity = "Legendary",
		FishPower = 136,
		Price = 45000,
		ImageID = "rbxassetid://135559506947105",
		Location = "Swamp",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},
	["Void_Eater"] = {
		Name = "Void Eater",
		Rarity = "Legendary",
		FishPower = 140,
		Price = 47500,
		ImageID = "rbxassetid://79300828044140",
		Location = "Cave",
		MinWeight = 25.0,
		MaxWeight = 450.0,
	},

	-- MYTHIC (9 fish) - Price: 50,000-80,000
	["BlueDragonWhale"] = {
		Name = "BlueDragonWhale",
		Rarity = "Mythic",
		FishPower = 140,
		Price = 61000,
		ImageID = "rbxassetid://104545387770248",
		Location = "DeepSea",
		MinWeight = 100.0,
		MaxWeight = 2000.0,
	},
	["Crocodile_Obsidian"] = {
		Name = "Crocodile Obsidian",
		Rarity = "Mythic",
		FishPower = 152,
		Price = 64000,
		ImageID = "rbxassetid://136198358960206",
		Location = "Swamp",
		MinWeight = 80.0,
		MaxWeight = 900.0,
	},
	["Crystalline_Prism"] = {
		Name = "Crystalline Prism",
		Rarity = "Mythic",
		FishPower = 163,
		Price = 84500,
		ImageID = "rbxassetid://128429461904274",
		Location = "Cave",
		MinWeight = 50.0,
		MaxWeight = 1350.0,
	},
	["Galaxtic_Squid"] = {
		Name = "Galaxtic Squid",
		Rarity = "Mythic",
		FishPower = 175,
		Price = 85500,
		ImageID = "rbxassetid://138481281291035",
		Location = "DeepSea",
		MinWeight = 6.0,
		MaxWeight = 135.0,
	},
	["Magma_Core"] = {
		Name = "Magma Core",
		Rarity = "Mythic",
		FishPower = 185,
		Price = 110000,
		ImageID = "rbxassetid://95646776543931",
		Location = "Cave",
		MinWeight = 50.0,
		MaxWeight = 1350.0,
	},
	["Nebula_Squid"] = {
		Name = "Nebula Squid",
		Rarity = "Mythic",
		FishPower = 196,
		Price = 105000,
		ImageID = "rbxassetid://135101969526547",
		Location = "DeepSea",
		MinWeight = 6.0,
		MaxWeight = 135.0,
	},
	["Obsidian_Depth"] = {
		Name = "Obsidian Depth",
		Rarity = "Mythic",
		FishPower = 208,
		Price = 135000,
		ImageID = "rbxassetid://108188364820454",
		Location = "DeepSea",
		MinWeight = 50.0,
		MaxWeight = 1350.0,
	},
	["Obsidian_Gold"] = {
		Name = "Obsidian Gold",
		Rarity = "Mythic",
		FishPower = 219,
		Price = 145000,
		ImageID = "rbxassetid://126366832016893",
		Location = "Cave",
		MinWeight = 50.0,
		MaxWeight = 1350.0,
	},
	["Titan_Remnant"] = {
		Name = "Titan Remnant",
		Rarity = "Mythic",
		FishPower = 230,
		Price = 160000,
		ImageID = "rbxassetid://92799989373595",
		Location = "Anywhere",
		MinWeight = 1500.0,
		MaxWeight = 8000.0,
	},

	-- SECRET (35 fish) - Price: 200,000-500,000
	["AbysalShark"] = {
		Name = "AbysalShark",
		Rarity = "Secret",
		FishPower = 230,
		Price = 250000,
		ImageID = "rbxassetid://132136752950883",
		Location = "DeepSea",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["Atomic_Shark"] = {
		Name = "Atomic Shark",
		Rarity = "Secret",
		FishPower = 232,
		Price = 250000,
		ImageID = "rbxassetid://80197542128278",
		Location = "DeepSea",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["BabyCroc"] = {
		Name = "BabyCroc",
		Rarity = "Secret",
		FishPower = 234,
		Price = 280000,
		ImageID = "rbxassetid://96718008019055",
		Location = "Swamp",
		MinWeight = 240.0,
		MaxWeight = 4050.0,
	},
	["BlackMagicShark"] = {
		Name = "BlackMagicShark",
		Rarity = "Secret",
		FishPower = 236,
		Price = 315000,
		ImageID = "rbxassetid://128987217322033",
		Location = "DeepSea",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["BlueWhale"] = {
		Name = "BlueWhale",
		Rarity = "Secret",
		FishPower = 238,
		Price = 395000,
		ImageID = "rbxassetid://117701989829129",
		Location = "Arctic",
		MinWeight = 18000.0,
		MaxWeight = 52000.0,
	},
	["CosmicAlan"] = {
		Name = "CosmicAlan",
		Rarity = "Secret",
		FishPower = 240,
		Price = 380000,
		ImageID = "rbxassetid://123213914744923",
		Location = "Anywhere",
		MinWeight = 75.0,
		MaxWeight = 2025.0,
	},
	["DunkyB"] = {
		Name = "DunkyB",
		Rarity = "Secret",
		FishPower = 242,
		Price = 470000,
		ImageID = "rbxassetid://90135333592940",
		Location = "DeepSea",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["Frenzy_Shark"] = {
		Name = "Frenzy Shark",
		Rarity = "Secret",
		FishPower = 244,
		Price = 450000,
		ImageID = "rbxassetid://106918521626475",
		Location = "Anywhere",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["Ghost_Leviathan"] = {
		Name = "Ghost Leviathan",
		Rarity = "Secret",
		FishPower = 246,
		Price = 550000,
		ImageID = "rbxassetid://118891628665878",
		Location = "DeepSea",
		MinWeight = 8000.0,
		MaxWeight = 42000.0,
	},
	["GreatHammer"] = {
		Name = "GreatHammer",
		Rarity = "Secret",
		FishPower = 248,
		Price = 590000,
		ImageID = "rbxassetid://83900732010176",
		Location = "Anywhere",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["HammerheadMecha"] = {
		Name = "HammerheadMecha",
		Rarity = "Secret",
		FishPower = 250,
		Price = 560000,
		ImageID = "rbxassetid://135080463578359",
		Location = "DeepSea",
		MinWeight = 360.0,
		MaxWeight = 5400.0,
	},
	["Ichthyosaurus"] = {
		Name = "Ichthyosaurus",
		Rarity = "Secret",
		FishPower = 252,
		Price = 675000,
		ImageID = "rbxassetid://135577696104771",
		Location = "Anywhere",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["KomainuFish"] = {
		Name = "KomainuFish",
		Rarity = "Secret",
		FishPower = 254,
		Price = 715000,
		ImageID = "rbxassetid://84156464158312",
		Location = "Lake",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["Leviatan"] = {
		Name = "Leviatan",
		Rarity = "Secret",
		FishPower = 256,
		Price = 760000,
		ImageID = "rbxassetid://89339968945663",
		Location = "DeepSea",
		MinWeight = 8000.0,
		MaxWeight = 42000.0,
	},
	["Pumpkin_Crab"] = {
		Name = "Pumpkin Crab",
		Rarity = "Secret",
		FishPower = 258,
		Price = 800000,
		ImageID = "rbxassetid://78835287084933",
		Location = "CoralReef",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["Hamerhead_Abbys"] = {
		Name = "Hammerhead Abyss",
		Rarity = "Secret",
		FishPower = 260,
		Price = 850000,
		ImageID = "rbxassetid://108997947659402",
		Location = "DeepSea",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["Spectral_Jaws"] = {
		Name = "Spectral Jaws",
		Rarity = "Secret",
		FishPower = 262,
		Price = 780000,
		ImageID = "rbxassetid://138761741178301",
		Location = "Cave",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["MechaShark_High"] = {
		Name = "MechaShark High",
		Rarity = "Secret",
		FishPower = 264,
		Price = 815000,
		ImageID = "rbxassetid://124158340175850",
		Location = "DeepSea",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["MrSnappy"] = {
		Name = "MrSnappy",
		Rarity = "Secret",
		FishPower = 266,
		Price = 970000,
		ImageID = "rbxassetid://87802175325756",
		Location = "Swamp",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["NurseShark"] = {
		Name = "NurseShark",
		Rarity = "Secret",
		FishPower = 268,
		Price = 1025000,
		ImageID = "rbxassetid://74116040975606",
		Location = "Anywhere",
		MinWeight = 300.0,
		MaxWeight = 10000.0,
	},
	["Plasma_Serpent"] = {
		Name = "Plasma Serpent",
		Rarity = "Secret",
		FishPower = 270,
		Price = 940000,
		ImageID = "rbxassetid://128288416733694",
		Location = "Cave",
		MinWeight = 75.0,
		MaxWeight = 2025.0,
	},
	["PorBeagle"] = {
		Name = "PorBeagle",
		Rarity = "Secret",
		FishPower = 272,
		Price = 985000,
		ImageID = "rbxassetid://70978731647434",
		Location = "Arctic",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["RadiaFin"] = {
		Name = "RadiaFin",
		Rarity = "Secret",
		FishPower = 274,
		Price = 1015000,
		ImageID = "rbxassetid://136050650191654",
		Location = "Anywhere",
		MinWeight = 75.0,
		MaxWeight = 2025.0,
	},
	["Retro_Octopus"] = {
		Name = "Retro Octopus",
		Rarity = "Secret",
		FishPower = 276,
		Price = 935000,
		ImageID = "rbxassetid://84540542313208",
		Location = "CoralReef",
		MinWeight = 9.0,
		MaxWeight = 202.0,
	},
	["Robo_Shark"] = {
		Name = "Robo Shark",
		Rarity = "Secret",
		FishPower = 278,
		Price = 1110000,
		ImageID = "rbxassetid://120612321001665",
		Location = "DeepSea",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["Shark_Chain"] = {
		Name = "Shark Chain",
		Rarity = "Secret",
		FishPower = 280,
		Price = 1140000,
		ImageID = "rbxassetid://126480099523725",
		Location = "DeepSea",
		MinWeight = 360.0,
		MaxWeight = 6300.0,
	},
	["Sharkjira"] = {
		Name = "Sharkjira",
		Rarity = "Secret",
		FishPower = 282,
		Price = 1360000,
		ImageID = "rbxassetid://93587313818183",
		Location = "DeepSea",
		MinWeight = 15000.0,
		MaxWeight = 65000.0,
	},
	["Squid_Dark"] = {
		Name = "Squid Dark",
		Rarity = "Secret",
		FishPower = 284,
		Price = 1090000,
		ImageID = "rbxassetid://88417371388102",
		Location = "DeepSea",
		MinWeight = 9.0,
		MaxWeight = 202.0,
	},
	["Transparent_Octopus"] = {
		Name = "Transparent Octopus",
		Rarity = "Secret",
		FishPower = 286,
		Price = 1125000,
		ImageID = "rbxassetid://79127063471115",
		Location = "CoralReef",
		MinWeight = 9.0,
		MaxWeight = 202.0,
	},
	["Zombie_Meg"] = {
		Name = "Zombie Meg",
		Rarity = "Secret",
		FishPower = 288,
		Price = 1515000,
		ImageID = "rbxassetid://132005074824242",
		Location = "DeepSea",
		MinWeight = 12000.0,
		MaxWeight = 55000.0,
	},
	["crocodile"] = {
		Name = "Crocodile",
		Rarity = "Secret",
		FishPower = 290,
		Price = 1370000,
		ImageID = "rbxassetid://79638174250148",
		Location = "Swamp",
		MinWeight = 240.0,
		MaxWeight = 4050.0,
	},
	["greatWhite"] = {
		Name = "Great White",
		Rarity = "Secret",
		FishPower = 293,
		Price = 1420000,
		ImageID = "rbxassetid://139896604228845",
		Location = "Anywhere",
		MinWeight = 1500.0,
		MaxWeight = 8100.0,
	},
	["killerWhaleMagic"] = {
		Name = "Killer Whale Magic",
		Rarity = "Secret",
		FishPower = 296,
		Price = 1660000,
		ImageID = "rbxassetid://76809281746705",
		Location = "Arctic",
		MinWeight = 3500.0,
		MaxWeight = 9000.0,
	},
	["leopluradon"] = {
		Name = "Leopluradon",
		Rarity = "Secret",
		FishPower = 298,
		Price = 1715000,
		ImageID = "rbxassetid://75750610311932",
		Location = "DeepSea",
		MinWeight = 6000.0,
		MaxWeight = 24000.0,
	},
	["whaleShark"] = {
		Name = "Whale Shark",
		Rarity = "Secret",
		FishPower = 300,
		Price = 1785000,
		ImageID = "rbxassetid://123887854924620",
		Location = "DeepSea",
		MinWeight = 7000.0,
		MaxWeight = 21000.0,
	},

	-- MONSTER (7 fish) - Price: 2,000,000 - 10,000,000
	-- TIDAK bisa didapat dari fishing biasa! Weight = 0 di RarityWeights.
	-- HANYA didapat sebagai Reward dari memenangkan Boss Fish Event co-op.
	-- Harga 10-20x lipat dari Secret fish termahal (500,000).
	["Limadon"] = {
		Name = "Limadon",
		Rarity = "Monster",
		FishPower = 500,
		Price = 2000000,
		ImageID = "rbxassetid://105166452541646",
		Location = "Anywhere",
	},
	["Crab"] = {
		Name = "CrabMonster",
		Rarity = "Monster",
		FishPower = 550,
		Price = 2500000,
		ImageID = "rbxassetid://99695477760695",
		Location = "Anywhere",
	},
	["Crocodile_Monster"] = {
		Name = "CrocodileMonster",
		Rarity = "Monster",
		FishPower = 700,
		Price = 4000000,
		ImageID = "rbxassetid://74667642181466",
		Location = "Anywhere",
	},
	["Tellurop"] = {
		Name = "Tellurrop",
		Rarity = "Monster",
		FishPower = 750,
		Price = 4500000,
		ImageID = "rbxassetid://119313905645216",
		Location = "Anywhere",
	},
	["Squid_Tentacle"] = {
		Name = "Krakern",
		Rarity = "Monster",
		FishPower = 850,
		Price = 5500000,
		ImageID = "rbxassetid://129556763102550",
		Location = "Anywhere",
	},
	["Kentriplokame"] = {
		Name = "Kentriplokame",
		Rarity = "Monster",
		FishPower = 1000,
		Price = 7500000,
		ImageID = "",
		Location = "Anywhere",
	},
	["Scolokarck"] = {
		Name = "Scolocrack",
		Rarity = "Monster",
		FishPower = 1200,
		Price = 10000000,
		ImageID = "rbxassetid://84515477176710",
		Location = "Anywhere",
	},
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
