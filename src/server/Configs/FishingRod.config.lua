--[[
    FISHING ROD CONFIG
    Place in ReplicatedStorage/Modules/FishingRod.config.lua
    
    Configuration for each fishing rod's stats and LINE STYLE
    LineStyle: Color, Neon, Width settings for fishing line customization
    
    RARITY PRICE RANGES:
    Basic: 5,000 - 50,000
    Advance: 65,000 - 150,000
    Epic: 200,000 - 500,000
    Legend: 750,000 - 2,000,000
    Mythic: 2,500,000 - 50,000,000
]]

local DEBUG_ENABLED = false -- Set to true to enable debug output
local __print = print
local __warn = warn

local function gatedPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function gatedWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = gatedPrint
local warn = gatedWarn

local FishingRodConfig = {}

-- Rarity colors for rods
FishingRodConfig.RarityColors = {
	Basic = Color3.fromRGB(200, 200, 200), -- Gray
	Advance = Color3.fromRGB(100, 255, 100), -- Green
	Epic = Color3.fromRGB(200, 100, 255), -- Purple
	Legend = Color3.fromRGB(255, 170, 0), -- Orange/Gold
	Mythic = Color3.fromRGB(255, 50, 100), -- Red/Pink
}

-- Default Line Style (used if not specified per rod)
FishingRodConfig.DefaultLineStyle = {
	Color = Color3.fromRGB(0, 255, 255),
	Width = 0.16,
	Transparency = 0.12,
	LightEmission = 10,
	IsNeon = true,
}

-- Default floater if not specified
FishingRodConfig.DefaultFloater = "Floater_Doll"

-- Default starter rod (HARUS SAMA dengan nama di folder FishingRods/Rods)
FishingRodConfig.DefaultRod = "WoodRod"

-- Luck Bonus default per Rarity (untuk rod yang tidak set LuckBonus individual)
FishingRodConfig.RodLuckByRarity = {
	Basic = 5,
	Advance = 10,
	Epic = 20,
	Legend = 35,
	Mythic = 50,
}

FishingRodConfig.Rods = {
	-- BASIC RODS
	["WoodRod"] = {
		Name = "Wood Rod",
		Rarity = "Basic",
		LuckBonus = 0,
		Price = 0,
		UnlockLevel = 1,
		ReelSpeed = 1.0,
		Power = 10,
		MaxKg = 10,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://128312526759343",
		FloaterObject = "Floater_Doll",
		MaxThrowDistance = 35,
		ThrowHeight = 9,
		LureSpeed = 2.5,
		BobHeight = 0.4,
		LineStyle = {
			Color = Color3.fromRGB(139, 90, 43),
			Width = 0.12,
			Transparency = 0.2,
			LightEmission = 0,
			IsNeon = false,
		},
		BackWeldOffset = {
			Position = Vector3.new(1, -1.5, 0.55),
			Rotation = Vector3.new(-15, 0, 35),
		},
	},
	["BaconRod"] = {
		Name = "Bacon Rod",
		Rarity = "Basic",
		LuckBonus = 30,
		Price = 0,
		UnlockLevel = 1,
		ReelSpeed = 1.0,
		Power = 18,
		MaxKg = 18,
		AcquisitionType = "Group / Like Reward",
		ImageID = "rbxassetid://83642529308149",
		FloaterObject = "Floater_Candy",
		MaxThrowDistance = 35,
		ThrowHeight = 10,
		LureSpeed = 2.5,
		BobHeight = 0.4,
		LineStyle = {
			Color = Color3.fromRGB(200, 80, 60),
			Width = 0.12,
			Transparency = 0.2,
			LightEmission = 0,
			IsNeon = false,
		},
		BackWeldOffset = {
			Position = Vector3.new(1, -1.5, 0.55),
			Rotation = Vector3.new(-15, 0, 35),
		},
	},
	["BambooRod"] = {
		Name = "Bamboo Rod",
		Rarity = "Mythic",
		LuckBonus = 760,
		Price = 12000000,
		UnlockLevel = 90,
		ReelSpeed = 1.0,
		Power = 760,
		MaxKg = 500000,
		AcquisitionType = "Sacred Temple Quest",
		ImageID = "rbxassetid://99887940699601",
		FloaterObject = "Floater_Doll",
		MaxThrowDistance = 38,
		ThrowHeight = 10,
		LureSpeed = 2.4,
		BobHeight = 0.4,
		LineStyle = {
			Color = Color3.fromRGB(107, 142, 35),
			Width = 0.12,
			Transparency = 0.2,
			LightEmission = 0,
			IsNeon = false,
		},
		BackWeldOffset = {
			Position = Vector3.new(1, -1.5, 0.55),
			Rotation = Vector3.new(-15, 0, 35),
		},
	},
	["BananaRod"] = {
		Name = "Banana Rod",
		Rarity = "Basic",
		LuckBonus = 60,
		Price = 5000,
		UnlockLevel = 10,
		ReelSpeed = 1.0,
		Power = 60,
		MaxKg = 750,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://87022030945252",
		FloaterObject = "Floater_Candy",
		MaxThrowDistance = 40,
		ThrowHeight = 11,
		LureSpeed = 2.3,
		BobHeight = 0.4,
		LineStyle = {
			Color = Color3.fromRGB(255, 225, 53),
			Width = 0.12,
			Transparency = 0.15,
			LightEmission = 2,
			IsNeon = false,
		},
	},
	["AncorRod"] = {
		Name = "Ancor Rod",
		Rarity = "Basic",
		LuckBonus = 50,
		Price = 250,
		UnlockLevel = 1,
		ReelSpeed = 1.0,
		Power = 15,
		MaxKg = 15,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_Cooper",
		MaxThrowDistance = 42,
		ThrowHeight = 11,
		LureSpeed = 2.2,
		BobHeight = 0.4,
		LineStyle = {
			Color = Color3.fromRGB(112, 128, 144),
			Width = 0.14,
			Transparency = 0.15,
			LightEmission = 0,
			IsNeon = false,
		},
	},
	["Candle"] = {
		Name = "Candle",
		Rarity = "Basic",
		LuckBonus = 130,
		Price = 10000,
		UnlockLevel = 20,
		ReelSpeed = 1.0,
		Power = 130,
		MaxKg = 5000,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://85923897298480",
		FloaterObject = "Floater_Cooper",
		MaxThrowDistance = 44,
		ThrowHeight = 12,
		LureSpeed = 2.1,
		BobHeight = 0.45,
		LineStyle = {
			Color = Color3.fromRGB(255, 140, 0),
			Width = 0.14,
			Transparency = 0.15,
			LightEmission = 3,
			IsNeon = true,
		},
	},
	["Seal"] = {
		Name = "Seal",
		Rarity = "Basic",
		LuckBonus = 100,
		Price = 50000,
		UnlockLevel = 25,
		ReelSpeed = 1.0,
		Power = 100,
		MaxKg = 10000,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_Pinguin",
		MaxThrowDistance = 46,
		ThrowHeight = 12,
		LureSpeed = 2.0,
		BobHeight = 0.45,
		LineStyle = {
			Color = Color3.fromRGB(240, 248, 255),
			Width = 0.14,
			Transparency = 0.1,
			LightEmission = 2,
			IsNeon = false,
		},
	},

	-- ADVANCE RODS
	["Chopper"] = {
		Name = "Chopper",
		Rarity = "Advance",
		LuckBonus = 100,
		Price = 50000,
		UnlockLevel = 25,
		ReelSpeed = 1.1,
		Power = 100,
		MaxKg = 10000,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_skeleton",
		MaxThrowDistance = 56,
		ThrowHeight = 15,
		LureSpeed = 1.8,
		BobHeight = 0.55,
		LineStyle = {
			Color = Color3.fromRGB(169, 169, 169),
			Width = 0.16,
			Transparency = 0.1,
			LightEmission = 4,
			IsNeon = true,
		},
	},
	["Crab"] = {
		Name = "Crab",
		Rarity = "Advance",
		LuckBonus = 229,
		Price = 437000,
		UnlockLevel = 45,
		ReelSpeed = 1.1,
		Power = 229,
		MaxKg = 190000,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_Candy",
		MaxThrowDistance = 58,
		ThrowHeight = 16,
		LureSpeed = 1.7,
		BobHeight = 0.55,
		LineStyle = {
			Color = Color3.fromRGB(255, 69, 0),
			Width = 0.16,
			Transparency = 0.08,
			LightEmission = 5,
			IsNeon = true,
		},
	},
	["Wing"] = {
		Name = "Wing",
		Rarity = "Advance",
		LuckBonus = 229,
		Price = 437000,
		UnlockLevel = 45,
		ReelSpeed = 1.1,
		Power = 229,
		MaxKg = 190000,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://75248039211519",
		FloaterObject = "Floater_Fantasy",
		MaxThrowDistance = 58,
		ThrowHeight = 16,
		LureSpeed = 1.7,
		BobHeight = 0.55,
		LineStyle = {
			Color = Color3.fromRGB(255, 250, 205),
			Width = 0.16,
			Transparency = 0.05,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["Sience"] = {
		Name = "Sience",
		Rarity = "Advance",
		LuckBonus = 380,
		Price = 1300000,
		UnlockLevel = 65,
		ReelSpeed = 1.1,
		Power = 380,
		MaxKg = 300000,
		AcquisitionType = "Traveling Merchant",
		ImageID = "",
		FloaterObject = "Floater_Space",
		MaxThrowDistance = 60,
		ThrowHeight = 17,
		LureSpeed = 1.6,
		BobHeight = 0.6,
		LineStyle = {
			Color = Color3.fromRGB(0, 255, 255),
			Width = 0.18,
			Transparency = 0.05,
			LightEmission = 8,
			IsNeon = true,
		},
	},
	["LightRod"] = {
		Name = "Light Rod",
		Rarity = "Advance",
		LuckBonus = 350,
		Price = 1000000,
		UnlockLevel = 60,
		ReelSpeed = 1.1,
		Power = 350,
		MaxKg = 350000,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://88484647289107",
		FloaterObject = "Floater_Fantasy",
		MaxThrowDistance = 62,
		ThrowHeight = 17,
		LureSpeed = 1.6,
		BobHeight = 0.6,
		LineStyle = {
			Color = Color3.fromRGB(255, 255, 255),
			Width = 0.18,
			Transparency = 0.03,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["LoveRod"] = {
		Name = "Love Rod",
		Rarity = "Advance",
		LuckBonus = 130,
		Price = 149,
		UnlockLevel = 0,
		ReelSpeed = 1.1,
		Power = 180,
		MaxKg = 1000,
		AcquisitionType = "Gamepass",
		IsPremium = true,
		ImageID = "rbxassetid://92464052890860",
		FloaterObject = "Floater_Candy",
		MaxThrowDistance = 64,
		ThrowHeight = 18,
		LureSpeed = 1.5,
		BobHeight = 0.6,
		LineStyle = {
			Color = Color3.fromRGB(255, 105, 180),
			Width = 0.18,
			Transparency = 0.05,
			LightEmission = 10,
			IsNeon = true,
		},
	},

	-- EPIC RODS
	["TribeRod"] = {
		Name = "TribeRod",
		Rarity = "Epic",
		LuckBonus = 530,
		Price = 8000000,
		UnlockLevel = 85,
		ReelSpeed = 1.25,
		Power = 530,
		MaxKg = 500000,
		AcquisitionType = "Lost Isle",
		ImageID = "",
		FloaterObject = "Floater_Cooper",
		MaxThrowDistance = 75,
		ThrowHeight = 21,
		LureSpeed = 1.2,
		BobHeight = 0.7,
		LineStyle = {
			Color = Color3.fromRGB(139, 69, 19),
			Width = 0.20,
			Transparency = 0.05,
			LightEmission = 4,
			IsNeon = false,
		},
	},
	["BatRod"] = {
		Name = "Bat Rod",
		Rarity = "Epic",
		LuckBonus = 175,
		Price = 215000,
		UnlockLevel = 40,
		ReelSpeed = 1.25,
		Power = 175,
		MaxKg = 25000,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://118199578308603",
		FloaterObject = "Floater_skeleton",
		MaxThrowDistance = 76,
		ThrowHeight = 21,
		LureSpeed = 1.2,
		BobHeight = 0.7,
		LineStyle = {
			Color = Color3.fromRGB(75, 0, 130),
			Width = 0.20,
			Transparency = 0.05,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["Knight"] = {
		Name = "Knight",
		Rarity = "Epic",
		LuckBonus = 130,
		Price = 10000,
		UnlockLevel = 20,
		ReelSpeed = 1.25,
		Power = 130,
		MaxKg = 5000,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_Fish_Bone",
		MaxThrowDistance = 78,
		ThrowHeight = 22,
		LureSpeed = 1.1,
		BobHeight = 0.75,
		LineStyle = {
			Color = Color3.fromRGB(192, 192, 192),
			Width = 0.20,
			Transparency = 0.05,
			LightEmission = 6,
			IsNeon = true,
		},
	},
	["Monster"] = {
		Name = "Monster",
		Rarity = "Epic",
		LuckBonus = 1111,
		Price = 0,
		UnlockLevel = 100,
		ReelSpeed = 1.25,
		Power = 1111,
		MaxKg = 900000,
		AcquisitionType = "Secret",
		ImageID = "",
		FloaterObject = "Floater_Fish_Bone",
		MaxThrowDistance = 79,
		ThrowHeight = 22,
		LureSpeed = 1.1,
		BobHeight = 0.75,
		LineStyle = {
			Color = Color3.fromRGB(34, 139, 34),
			Width = 0.20,
			Transparency = 0.05,
			LightEmission = 5,
			IsNeon = true,
		},
	},
	["KnightLight"] = {
		Name = "Knight Light",
		Rarity = "Epic",
		LuckBonus = 175,
		Price = 215000,
		UnlockLevel = 40,
		ReelSpeed = 1.25,
		Power = 175,
		MaxKg = 25000,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_Fantasy",
		MaxThrowDistance = 80,
		ThrowHeight = 22,
		LureSpeed = 1.1,
		BobHeight = 0.75,
		LineStyle = {
			Color = Color3.fromRGB(255, 250, 205),
			Width = 0.20,
			Transparency = 0.03,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["DryardRod"] = {
		Name = "Dryard Rod",
		Rarity = "Epic",
		LuckBonus = 300,
		Price = 715000,
		UnlockLevel = 55,
		ReelSpeed = 1.25,
		Power = 300,
		MaxKg = 160000,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://126176007927574",
		FloaterObject = "Floater_Doll",
		MaxThrowDistance = 83,
		ThrowHeight = 23,
		LureSpeed = 1.0,
		BobHeight = 0.8,
		LineStyle = {
			Color = Color3.fromRGB(0, 255, 127),
			Width = 0.22,
			Transparency = 0.03,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["Ghost"] = {
		Name = "Ghost",
		Rarity = "Epic",
		LuckBonus = 610,
		Price = 0,
		UnlockLevel = 85,
		ReelSpeed = 1.25,
		Power = 610,
		MaxKg = 600000,
		AcquisitionType = "Deep Sea Quest",
		ImageID = "rbxassetid://119619860230501",
		FloaterObject = "Floater_skeleton",
		MaxThrowDistance = 84,
		ThrowHeight = 24,
		LureSpeed = 0.9,
		BobHeight = 0.8,
		LineStyle = {
			Color = Color3.fromRGB(248, 248, 255),
			Width = 0.22,
			Transparency = 0.2,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["IceRod"] = {
		Name = "Ice Rod",
		Rarity = "Epic",
		LuckBonus = 60,
		Price = 5000,
		UnlockLevel = 10,
		ReelSpeed = 1.25,
		Power = 60,
		MaxKg = 750,
		AcquisitionType = "Coins",
		ImageID = "rbxassetid://70783253593845",
		FloaterObject = "Floater_Pinguin",
		MaxThrowDistance = 85,
		ThrowHeight = 24,
		LureSpeed = 0.9,
		BobHeight = 0.8,
		LineStyle = {
			Color = Color3.fromRGB(176, 224, 230),
			Width = 0.22,
			Transparency = 0.03,
			LightEmission = 10,
			IsNeon = true,
		},
	},

	-- LEGEND RODS
	["Marlin"] = {
		Name = "Marlin",
		Rarity = "Legend",
		LuckBonus = 229,
		Price = 437000,
		UnlockLevel = 45,
		ReelSpeed = 1.5,
		Power = 229,
		MaxKg = 190000,
		AcquisitionType = "Coins",
		ImageID = "",
		FloaterObject = "Floater_Shark",
		MaxThrowDistance = 96,
		ThrowHeight = 28,
		LureSpeed = 0.6,
		BobHeight = 0.95,
		LineStyle = {
			Color = Color3.fromRGB(30, 144, 255),
			Width = 0.24,
			Transparency = 0.03,
			LightEmission = 8,
			IsNeon = true,
		},
	},
	["PixieRod"] = {
		Name = "PixieRod",
		Rarity = "Legend",
		LuckBonus = 300,
		Price = 715000,
		UnlockLevel = 55,
		ReelSpeed = 1.5,
		Power = 300,
		MaxKg = 160000,
		AcquisitionType = "Traveling Merchant",
		ImageID = "",
		FloaterObject = "Floater_Fantasy",
		MaxThrowDistance = 98,
		ThrowHeight = 28,
		LureSpeed = 0.5,
		BobHeight = 1.0,
		LineStyle = {
			Color = Color3.fromRGB(238, 130, 238),
			Width = 0.24,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["Scorpio"] = {
		Name = "Scorpio",
		Rarity = "Legend",
		LuckBonus = 455,
		Price = 3000000,
		UnlockLevel = 75,
		ReelSpeed = 1.5,
		Power = 455,
		MaxKg = 400000,
		AcquisitionType = "Tropical Grove",
		ImageID = "",
		FloaterObject = "Floater_Scorpio",
		MaxThrowDistance = 100,
		ThrowHeight = 29,
		LureSpeed = 0.4,
		BobHeight = 1.05,
		LineStyle = {
			Color = Color3.fromRGB(255, 69, 0),
			Width = 0.24,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["Fantasy2"] = {
		Name = "Fantasy2",
		Rarity = "Legend",
		LuckBonus = 300,
		Price = 399,
		UnlockLevel = 0,
		ReelSpeed = 1.5,
		Power = 300,
		MaxKg = 160000,
		AcquisitionType = "Bundle",
		IsPremium = true,
		ImageID = "",
		FloaterObject = "Floater_Fantasy",
		MaxThrowDistance = 104,
		ThrowHeight = 30,
		LureSpeed = 0.3,
		BobHeight = 1.1,
		LineStyle = {
			Color = Color3.fromRGB(218, 112, 214),
			Width = 0.24,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["RobotRod"] = {
		Name = "Robot Rod",
		Rarity = "Legend",
		LuckBonus = 380,
		Price = 499,
		UnlockLevel = 0,
		ReelSpeed = 1.5,
		Power = 380,
		MaxKg = 300000,
		AcquisitionType = "Bundle",
		IsPremium = true,
		ImageID = "",
		FloaterObject = "Floater_Space",
		MaxThrowDistance = 108,
		ThrowHeight = 32,
		LureSpeed = 0.2,
		BobHeight = 1.15,
		LineStyle = {
			Color = Color3.fromRGB(192, 192, 192),
			Width = 0.26,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},

	-- MYTHIC RODS
	["AngelRod"] = {
		Name = "Angel Rod",
		Rarity = "Mythic",
		LuckBonus = 180,
		Price = 199,
		UnlockLevel = 0,
		ReelSpeed = 1.8,
		Power = 280,
		MaxKg = 75000,
		AcquisitionType = "Gamepass",
		IsPremium = true,
		ImageID = "rbxassetid://74859502126814",
		FloaterObject = "Floater_Fantasy",
		MaxThrowDistance = 110,
		ThrowHeight = 32,
		LureSpeed = 0.2,
		BobHeight = 1.2,
		LineStyle = {
			Color = Color3.fromRGB(255, 255, 255),
			Width = 0.28,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["ScifiRod"] = {
		Name = "Scifi Rod",
		Rarity = "Mythic",
		LuckBonus = 530,
		Price = 599,
		UnlockLevel = 0,
		ReelSpeed = 1.8,
		Power = 530,
		MaxKg = 500000,
		AcquisitionType = "Bundle",
		IsPremium = true,
		ImageID = "",
		FloaterObject = "Floater_Space",
		MaxThrowDistance = 112,
		ThrowHeight = 33,
		LureSpeed = 0.2,
		BobHeight = 1.2,
		LineStyle = {
			Color = Color3.fromRGB(0, 255, 127),
			Width = 0.28,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["DevilFruit"] = {
		Name = "Devil Fruit",
		Rarity = "Mythic",
		LuckBonus = 455,
		Price = 499,
		UnlockLevel = 0,
		ReelSpeed = 1.8,
		Power = 455,
		MaxKg = 400000,
		AcquisitionType = "Bundle",
		IsPremium = true,
		ImageID = "",
		FloaterObject = "Floater_skeleton",
		MaxThrowDistance = 114,
		ThrowHeight = 33,
		LureSpeed = 0.15,
		BobHeight = 1.25,
		LineStyle = {
			Color = Color3.fromRGB(148, 0, 211),
			Width = 0.28,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},
	},
	["Devil"] = {
		Name = "Devil",
		Rarity = "Mythic",
		LuckBonus = 380,
		Price = 1300000,
		UnlockLevel = 65,
		ReelSpeed = 1.8,
		Power = 380,
		MaxKg = 300000,
		AcquisitionType = "Traveling Merchant",
		ImageID = "rbxassetid://107838579444071",
		FloaterObject = "Floater_skeleton",
		MaxThrowDistance = 116,
		ThrowHeight = 34,
		LureSpeed = 0.15,
		BobHeight = 1.25,
		LineStyle = {
			Color = Color3.fromRGB(255, 0, 0),
			Width = 0.28,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},

		BackWeldOffset = {
			Position = Vector3.new(0, 0, 1.3),
			Rotation = Vector3.new(-25, 0, 0),
		},
	},
	["Dragon"] = {
		Name = "Dragon",
		Rarity = "Mythic",
		LuckBonus = 530,
		Price = 3000000,
		UnlockLevel = 75,
		ReelSpeed = 1.8,
		Power = 530,
		MaxKg = 500000,
		AcquisitionType = "Bundle",
		ImageID = "",
		FloaterObject = "Floater_Shark",
		MaxThrowDistance = 120,
		ThrowHeight = 35,
		LureSpeed = 0.12,
		BobHeight = 1.3,
		LineStyle = {
			Color = Color3.fromRGB(220, 20, 60),
			Width = 0.28,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},

		BackWeldOffset = {
			Position = Vector3.new(-1, -1.5, 1.3),
			Rotation = Vector3.new(-4, 0, -35),
		},
	},
	["SharkRod"] = {
		Name = "Shark Rod",
		Rarity = "Mythic",
		LuckBonus = 455,
		Price = 3000000,
		UnlockLevel = 75,
		ReelSpeed = 1.8,
		Power = 455,
		MaxKg = 400000,
		AcquisitionType = "Bundle",
		ImageID = "",
		FloaterObject = "Floater_Shark",
		MaxThrowDistance = 122,
		ThrowHeight = 35,
		LureSpeed = 0.12,
		BobHeight = 1.3,
		LineStyle = {
			Color = Color3.fromRGB(32, 178, 170),
			Width = 0.30,
			Transparency = 0.02,
			LightEmission = 10,
			IsNeon = true,
		},

		BackWeldOffset = {
			Position = Vector3.new(1, -1.5, 1.3),
			Rotation = Vector3.new(-4, 0, 35),
		},
	},
}

-- Helper function to get LineStyle for a rod
function FishingRodConfig.GetLineStyle(rodName)
	local rodConfig = FishingRodConfig.Rods[rodName]
	if rodConfig and rodConfig.LineStyle then
		return rodConfig.LineStyle
	end
	return FishingRodConfig.DefaultLineStyle
end

-- Get rod by name
function FishingRodConfig.GetRod(rodName)
	return FishingRodConfig.Rods[rodName]
end

-- Get all rods by rarity
function FishingRodConfig.GetRodsByRarity(rarity)
	local rods = {}
	for rodId, rodData in pairs(FishingRodConfig.Rods) do
		if rodData.Rarity == rarity then
			rods[rodId] = rodData
		end
	end
	return rods
end

-- Count rods
function FishingRodConfig.GetRodCount()
	local counts = {}
	for rodId, rodData in pairs(FishingRodConfig.Rods) do
		counts[rodData.Rarity] = (counts[rodData.Rarity] or 0) + 1
	end
	return counts
end

-- Get rod luck bonus (individual override or rarity default)
function FishingRodConfig.GetRodLuck(rodName)
	local rodConfig = FishingRodConfig.Rods[rodName]
	if rodConfig then
		if rodConfig.Luck then
			return rodConfig.Luck
		end
		if rodConfig.LuckBonus then
			return rodConfig.LuckBonus
		end
		return (
			rodConfig.Rarity
			and FishingRodConfig.RodLuckByRarity
			and FishingRodConfig.RodLuckByRarity[rodConfig.Rarity]
		) or 0
	end
	return 0
end

print("[FISHING ROD CONFIG] Loaded with hardcoded prices")

return FishingRodConfig
