--[[
    AQUARIUM CONFIG
    Place in ReplicatedStorage/Modules/AquariumConfig

    Configuration for aquarium system:
    - Upgrade tiers & pricing
    - Fish visual settings
    - Housing settings
    - UI colors
]]

local DEBUG_ENABLED = false -- Set to true to enable debug output
local AquariumConfig = {}

-- UPGRADE TIERS
-- Level 0 = default (gratis), upgrade pakai in-game money
AquariumConfig.UpgradeTiers = {
	{ Level = 0, MaxSlots = 20, Cost = 0 },
	{ Level = 1, MaxSlots = 30, Cost = 5000 },
	{ Level = 2, MaxSlots = 40, Cost = 15000 },
	{ Level = 3, MaxSlots = 50, Cost = 35000 },
	{ Level = 4, MaxSlots = 60, Cost = 60000 },
	{ Level = 5, MaxSlots = 75, Cost = 100000 },
}

AquariumConfig.MaxUpgradeLevel = 5

-- FISH VISUAL SETTINGS
AquariumConfig.FishSwimSpeed = 6         -- studs per second (base)
AquariumConfig.FishBobAmplitude = 0.4    -- vertical bobbing amplitude
AquariumConfig.FishBobFrequency = 1.5    -- bobbing cycles per second
AquariumConfig.FishTurnSpeed = 2.5       -- how fast fish turn to face target
AquariumConfig.MaxVisibleFish = 20       -- max 3D fish rendered per aquarium
AquariumConfig.FishMaxSize = 80           -- max ukuran ikan aquarium
AquariumConfig.FishCycleInterval = 8     -- seconds to cycle visible fish jika > max
AquariumConfig.SwimBoundsPadding = 1.5   -- studs padding inside aquarium walls

-- RARITY SWIM SPEEDS
-- Semakin rare, semakin lambat & anggun (studs per second)
AquariumConfig.RaritySwimSpeed = {
	Common = 8,
	Uncommon = 7,
	Rare = 5.5,
	Epic = 4.5,
	Legendary = 3.5,
	Mythic = 3,
	Secret = 2.5,
}

-- SWIM BEHAVIOR
AquariumConfig.FishSwimSpeedVariation = 0.3    -- +/-30% speed variation per fish
AquariumConfig.FishIdleTimeMin = 0.5           -- min idle seconds sebelum target baru
AquariumConfig.FishIdleTimeMax = 2.0           -- max idle seconds
AquariumConfig.FishArrivalThreshold = 2.0      -- studs, dianggap "sampai"
AquariumConfig.FishVerticalRange = 0.7         -- gunakan 70% tinggi aquarium
AquariumConfig.FishBobAmplitudeVariation = 0.2 -- +/-20% variasi bob amplitude
AquariumConfig.FishBobFrequencyVariation = 0.2 -- +/-20% variasi bob frequency

-- WALL AVOIDANCE
AquariumConfig.WallAvoidanceDistance = 1.5     -- studs, mulai menghindari dinding
AquariumConfig.WallAvoidanceStrength = 2.0     -- kekuatan repulsion dari dinding

-- TAIL WAG / BODY SWAY
AquariumConfig.TailWagFrequency = 3.0          -- oscillations per second
AquariumConfig.TailWagAngle = 8                -- degrees, max yaw swing

-- SIZE-BASED WIGGLE REDUCTION
-- Ikan besar tidak boleh bergetar, terlihat aneh. Gradual reduction.
AquariumConfig.WiggleFullSizeThreshold = 11    -- studs, di bawah ini wiggle 100%
AquariumConfig.WiggleZeroSizeThreshold = 14    -- studs, di atas ini wiggle 0%

-- BANKING (ROLL ON TURN)
AquariumConfig.BankingMaxAngle = 20            -- degrees, max roll saat belok
AquariumConfig.BankingSensitivity = 3           -- how responsive banking is to turns

-- PITCH (NOSE UP/DOWN)
AquariumConfig.PitchSensitivity = 8             -- how responsive pitch is to vertical movement

-- BURST & GLIDE
AquariumConfig.BurstDuration = 2.5             -- seconds in burst (fast) phase
AquariumConfig.GlideDuration = 1.5             -- seconds in glide (slow) phase
AquariumConfig.BurstSpeedMultiplier = 1.4      -- speed multiplier during burst
AquariumConfig.GlideSpeedMultiplier = 0.5      -- speed multiplier during glide

-- IDLE IMPROVEMENTS
AquariumConfig.IdleDriftSpeed = 0.15           -- studs/sec, slow idle drift
AquariumConfig.IdleSwayAngle = 4               -- degrees, gentle body sway saat idle

-- SCHOOLING
AquariumConfig.SchoolRadius = 15               -- studs, max distance for school attraction
AquariumConfig.SchoolStrength = 0.3            -- force strength toward same-type fish

-- PROXIMITY PROMPT
AquariumConfig.PromptDistance = 37       -- studs activation distance
AquariumConfig.PromptHoldDuration = 0.3  -- seconds to hold

-- HOUSING
AquariumConfig.MaxPlotsPerServer = 10
AquariumConfig.BaseFolderName = "Base"   -- Folder name in Workspace
-- Nama child/descendant di dalam model Base yang merupakan aquarium box
AquariumConfig.AquariumSearchNames = {
	"Aquarium", "AquariumBox", "FishTank", "Tank", "aquarium"
}

-- RENDER DISTANCE
AquariumConfig.RenderDistance = 150      -- studs, beyond this fish not animated
AquariumConfig.SpawnDistance = 200       -- studs, beyond this fish not spawned

-- LOD (Level of Detail)
AquariumConfig.LODCheckInterval = 0.5          -- seconds antara LOD checks
AquariumConfig.LODFullAnimDistance = 200        -- studs, full animation
AquariumConfig.LODSimpleAnimDistance = 250      -- studs, simplified bob only
AquariumConfig.LODInvisibleDistance = 300       -- studs, completely hidden

-- UI COLORS
AquariumConfig.Colors = {
	Background = Color3.fromRGB(10, 20, 35),
	Panel = Color3.fromRGB(18, 30, 50),
	Header = Color3.fromRGB(12, 35, 60),
	CardBg = Color3.fromRGB(25, 42, 65),
	CardBgHover = Color3.fromRGB(35, 55, 80),
	Accent = Color3.fromRGB(0, 170, 255),
	AccentHover = Color3.fromRGB(40, 195, 255),
	Success = Color3.fromRGB(80, 200, 120),
	Danger = Color3.fromRGB(255, 80, 80),
	Warning = Color3.fromRGB(255, 200, 50),
	Text = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(150, 170, 195),
	Border = Color3.fromRGB(40, 65, 100),
	Upgrade = Color3.fromRGB(255, 170, 0),
	AquariumBg = Color3.fromRGB(8, 25, 45),
	InventoryBg = Color3.fromRGB(12, 22, 38),

	-- Rarity Colors (match FishConfig)
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(100, 255, 100),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(200, 100, 255),
	Legendary = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100),
	Secret = Color3.fromRGB(255, 255, 100),
}

-- HELPER FUNCTIONS

function AquariumConfig.GetUpgradeTier(level)
	for _, tier in ipairs(AquariumConfig.UpgradeTiers) do
		if tier.Level == level then
			return tier
		end
	end
	return AquariumConfig.UpgradeTiers[1]
end

function AquariumConfig.GetNextUpgradeTier(currentLevel)
	for _, tier in ipairs(AquariumConfig.UpgradeTiers) do
		if tier.Level == currentLevel + 1 then
			return tier
		end
	end
	return nil -- Already max level
end

function AquariumConfig.GetMaxSlots(level)
	local tier = AquariumConfig.GetUpgradeTier(level)
	return tier and tier.MaxSlots or 20
end

if DEBUG_ENABLED then print("[AQUARIUM CONFIG] Loaded") end

return AquariumConfig
