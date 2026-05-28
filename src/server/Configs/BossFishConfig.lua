--[[
    BOSS FISH EVENT CONFIG V2
    Shared configuration for Boss Fish Co-op "Fish Monster" Event
    Place in ReplicatedStorage/Modules

    SISTEM BARU:
    - Player bebas di mana saja, jalan ke area monster
    - Tombol "Fish Monster" muncul saat masuk radius
    - Semua lempar kail bersamaan setelah countdown
    - Jeda menunggu gigitan (suspense)
    - Tap-tap bersama 10-15 detik, decay berat
    - Monster 3D muncul dari air saat progress >= 50%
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

local BossFishConfig = {}

-- GENERAL EVENT SETTINGS
BossFishConfig.DebugMode = true         -- Enable only in development servers
BossFishConfig.MinPlayers = 3            -- Global minimum (override per-boss)
BossFishConfig.MaxPlayers = 10           -- Maximum participants
BossFishConfig.GatherTime = 120          -- Seconds to gather players
BossFishConfig.ReadyCountdown = 5        -- Countdown setelah cukup pemain READY
BossFishConfig.BiteWaitMin = 5           -- Min detik menunggu gigitan
BossFishConfig.BiteWaitMax = 15          -- Max detik menunggu gigitan
BossFishConfig.PullTime = 30             -- Default pull time (detik)
BossFishConfig.EventCooldown = 1800      -- Cooldown antar event (30 menit)
BossFishConfig.EventRadius = 140         -- Radius area event (studs)
BossFishConfig.ClickCooldown = 0.08      -- Min detik antar tap (anti-spam)
BossFishConfig.DecayRate = 15            -- Progress decay per second (berat!)
BossFishConfig.RageModeChance = 0.30     -- 30% chance setiap cek interval
BossFishConfig.RageCheckInterval = 3     -- Cek rage setiap 3 detik
BossFishConfig.RageModeDuration = 3      -- Durasi rage mode (singkat tapi brutal)
BossFishConfig.RagePenalty = 3           -- Decay multiplier saat rage
BossFishConfig.MonsterAppearProgress = 0.01  -- Monster muncul saat tarikan mulai

-- VFX MARKER SETTINGS
BossFishConfig.MarkerSettings = {
    PillarHeight = 80,
    SphereRadius = 5,
    PulseSpeed = 1.5,
    ParticleRate = 40,
    -- Ripple settings
    RippleCount = 3,         -- Jumlah ring ripple
    RippleMaxRadius = 25,    -- Radius ripple terbesar
    RippleMinRadius = 8,     -- Radius ripple terkecil
    RippleExpandSpeed = 2,   -- Kecepatan expand/contract
}

-- 7 MONSTER BOSS DEFINITIONS
BossFishConfig.Bosses = {

    -- EASY
    Limadon = {
        Name = "Limadon",
        DisplayName = "🐚 Limadon",
        Description = "Giant sea snail with sharp horns from the depths!",
        Icon = "🐌",
        Health = 4500,
        Strength = 1800,        -- Kekuatan boss (dibagi Rod Power untuk hitung damage)
        Difficulty = 2,
        MinPlayers = 3,
        PullTime = 30,
        Color = Color3.fromRGB(200, 150, 255),
        AccentColor = Color3.fromRGB(160, 100, 220),
        ModelFolder = "Limadon",
        ModelScale = 1.3,
        ModelOffset = Vector3.new(0, -8, 0),
        AquariumYOffset = -17,
        AttackInterval = {Min = 4, Max = 7},
        Animations = {
            {Id = "rbxassetid://82502011148426", Name = "Limadon Attack"},
        },
        Rewards = {
            Money = {Min = 2500, Max = 7000},
            Gems = {Min = 5, Max = 12},
            FishId = "Limadon",
        },
        RageModeChance = 0.20,
        VfxName = "Vfx Kuning",
    },

    Crab = {
        Name = "Crab",
        DisplayName = "🦀 CrabMonster",
        Description = "Giant crab with lethal claws!",
        Icon = "🦀",
        Health = 5000,
        Strength = 2000,
        Difficulty = 2,
        MinPlayers = 3,
        PullTime = 30,
        Color = Color3.fromRGB(255, 120, 50),
        AccentColor = Color3.fromRGB(200, 80, 30),
        ModelFolder = "Crab",
        ModelScale = 1.2,
        ModelOffset = Vector3.new(0, -8, 0),
        AquariumYOffset = -30,
        AttackInterval = {Min = 4, Max = 8},
        Animations = {
            {Id = "rbxassetid://110541607744741", Name = "Crab Attack"},
        },
        Rewards = {
            Money = {Min = 3000, Max = 8000},
            Gems = {Min = 5, Max = 15},
            FishId = "Crab",
        },
        RageModeChance = 0.20,
        VfxName = "Vfx Merah Darah",
    },

    -- MEDIUM
    Crocodile = {
        Name = "Crocodile",
        DisplayName = "🐊 CrocodileMonster",
        Description = "Fierce crocodile, ruler of the wild sea swamps!",
        Icon = "🐊",
        Health = 7000,
        Strength = 3000,
        Difficulty = 3,
        MinPlayers = 3,
        PullTime = 40,
        Color = Color3.fromRGB(80, 160, 60),
        AccentColor = Color3.fromRGB(50, 120, 40),
        ModelFolder = "Crocodile",
        ModelScale = 1.5,
        ModelOffset = Vector3.new(0, -10, 0),
        AquariumYOffset = -16,
        AttackInterval = {Min = 4, Max = 7},
        Animations = {
            {Id = "rbxassetid://75828146060505", Name = "Crocodile Attack"},
        },
        Rewards = {
            Money = {Min = 5000, Max = 15000},
            Gems = {Min = 10, Max = 25},
            FishId = "Crocodile_Monster",
        },
        RageModeChance = 0.25,
        VfxName = "Vfx Hijau",
    },

    Tellurop = {
        Name = "Tellurop",
        DisplayName = "👾 Tellurrop",
        Description = "Mysterious creature from the deep abyss!",
        Icon = "👾",
        Health = 7500,
        Strength = 3200,
        Difficulty = 3,
        MinPlayers = 3,
        PullTime = 40,
        Color = Color3.fromRGB(100, 200, 255),
        AccentColor = Color3.fromRGB(60, 150, 220),
        ModelFolder = "Tellurop",
        ModelScale = 1.6,
        ModelOffset = Vector3.new(0, -10, 0),
        AquariumYOffset = -13,
        AttackInterval = {Min = 4, Max = 8},
        Animations = {
            {Id = "rbxassetid://123871849605757", Name = "Tellurop Attack"},
        },
        Rewards = {
            Money = {Min = 5500, Max = 16000},
            Gems = {Min = 10, Max = 28},
            FishId = "Tellurop",
        },
        RageModeChance = 0.25,
        VfxName = "Vfx biru",
    },

    Squid_Tentacle = {
        Name = "Squid_Tentacle",
        DisplayName = "🦑 Krakern",
        Description = "Giant squid with destructive tentacles!",
        Icon = "🦑",
        Health = 8000,
        Strength = 3500,
        Difficulty = 3,
        MinPlayers = 3,
        PullTime = 40,
        Color = Color3.fromRGB(255, 80, 120),
        AccentColor = Color3.fromRGB(200, 50, 90),
        ModelFolder = "Squid_Tentacle",
        ModelScale = 1.8,
        ModelOffset = Vector3.new(0, -12, 0),
        AquariumYOffset = 0,
        AttackInterval = {Min = 4, Max = 7},
        Animations = {
            {Id = "rbxassetid://101072939920198", Name = "Squid Tentacle Attack"},
        },
        Rewards = {
            Money = {Min = 6000, Max = 18000},
            Gems = {Min = 12, Max = 30},
            FishId = "Squid_Tentacle",
        },
        RageModeChance = 0.28,
        VfxName = "Vfx Ungu",
    },

    -- HARD
    Kentriplokame = {
        Name = "Kentriplokame",
        DisplayName = "🐢 Kentriplokame",
        Description = "Ancient turtle with an impenetrable steel shell!",
        Icon = "🐢",
        Health = 12000,
        Strength = 5000,
        Difficulty = 4,
        MinPlayers = 4,
        PullTime = 50,
        Color = Color3.fromRGB(60, 180, 120),
        AccentColor = Color3.fromRGB(40, 140, 90),
        ModelFolder = "Kentriplokame",
        ModelScale = 2.0,
        ModelOffset = Vector3.new(0, -12, 0),
        AquariumYOffset = 0,
        AttackInterval = {Min = 5, Max = 8},
        Animations = {
            {Id = "rbxassetid://96575646320820", Name = "Kentriplokame Roar"},
        },
        Rewards = {
            Money = {Min = 10000, Max = 25000},
            Gems = {Min = 20, Max = 50},
            FishId = "Kentriplokame",
        },
        RageModeChance = 0.30,
        VfxName = "Vfx Merah Pulse",
    },

    -- EXTREME
    Scolokarck = {
        Name = "Scolokarck",
        DisplayName = "🦂 Scolocrack",
        Description = "Legendary sea scorpion with lethal venom!",
        Icon = "🦂",
        Health = 15000,
        Strength = 6000,
        Difficulty = 5,
        MinPlayers = 5,
        PullTime = 60,
        Color = Color3.fromRGB(180, 40, 255),
        AccentColor = Color3.fromRGB(130, 20, 200),
        ModelFolder = "Scolokarck",
        ModelScale = 2.5,
        ModelOffset = Vector3.new(0, -15, 0),
        AquariumYOffset = 0,
        AttackInterval = {Min = 3, Max = 6},
        Animations = {
            {Id = "rbxassetid://136431826977326", Name = "Scolokarck Attack"},
        },
        Rewards = {
            Money = {Min = 15000, Max = 35000},
            Gems = {Min = 30, Max = 70},
            FishId = "Scolokarck",
        },
        RageModeChance = 0.35,
        VfxName = "Vfx Merah Darah",  -- Shared dengan Crab (6 VFX untuk 7 monster)
    },
}

-- UI THEME
BossFishConfig.UITheme = {
    BackgroundColor = Color3.fromRGB(18, 18, 22),
    BackgroundTransparency = 0.05,
    SecondaryBg = Color3.fromRGB(28, 28, 35),
    TextColor = Color3.fromRGB(255, 255, 255),
    SubTextColor = Color3.fromRGB(180, 180, 190),
    CornerRadius = UDim.new(0, 12),
    StrokeThickness = 2,
    Font = Enum.Font.GothamBold,
    SubFont = Enum.Font.GothamMedium,

    -- Progress bar
    ProgressBgColor = Color3.fromRGB(35, 35, 42),
    ProgressFillColor = Color3.fromRGB(50, 200, 100),
    ProgressDangerColor = Color3.fromRGB(255, 80, 80),

    -- Rage mode
    RageOverlayColor = Color3.fromRGB(220, 0, 0),
    RageOverlayTransparency = 0.80,

    -- Fish Monster button
    FishMonsterButtonColor = Color3.fromRGB(255, 165, 0),
    FishMonsterButtonTextColor = Color3.fromRGB(255, 255, 255),
}

-- EVENT STATES
BossFishConfig.States = {
    IDLE = "Idle",
    ANNOUNCING = "Announcing",
    GATHERING = "Gathering",
    READY_CHECK = "ReadyCheck",   -- Countdown setelah cukup pemain ready
    WAITING_BITE = "WaitingBite", -- Kail di air, menunggu gigitan
    PULLING = "Pulling",
    SUCCESS = "Success",
    FAILED = "Failed",
}

-- HELPER FUNCTIONS

-- Get boss config with defaults merged in
function BossFishConfig.GetBossConfig(bossName)
    local boss = BossFishConfig.Bosses[bossName]
    if not boss then return nil end

    return {
        Name            = boss.Name,
        DisplayName     = boss.DisplayName,
        Description     = boss.Description,
        Icon            = boss.Icon,
        Health          = boss.Health,
        Strength        = boss.Strength,
        Difficulty      = boss.Difficulty,
        MinPlayers      = boss.MinPlayers or BossFishConfig.MinPlayers,
        PullTime        = boss.PullTime   or BossFishConfig.PullTime,
        Color           = boss.Color,
        AccentColor     = boss.AccentColor,
        ModelFolder     = boss.ModelFolder,
        ModelScale      = boss.ModelScale  or 1.0,
        ModelOffset     = boss.ModelOffset or Vector3.new(0, -10, 0),
        AquariumYOffset = boss.AquariumYOffset or 0,
        AttackInterval  = boss.AttackInterval or {Min = 5, Max = 8},
        Animations      = boss.Animations  or {},
        Rewards         = boss.Rewards,
        RageModeChance  = boss.RageModeChance or BossFishConfig.RageModeChance,
        VfxName         = boss.VfxName or "",
    }
end

-- Get all boss names as sorted list (by Difficulty)
function BossFishConfig.GetBossNames()
    local names = {}
    for name, _ in pairs(BossFishConfig.Bosses) do
        table.insert(names, name)
    end
    table.sort(names, function(a, b)
        local da = BossFishConfig.Bosses[a].Difficulty or 0
        local db = BossFishConfig.Bosses[b].Difficulty or 0
        return da < db
    end)
    return names
end

-- Pick a random animation from boss animations list
function BossFishConfig.GetRandomAnimation(bossName)
    local boss = BossFishConfig.Bosses[bossName]
    if not boss or not boss.Animations or #boss.Animations == 0 then return nil end
    return boss.Animations[math.random(1, #boss.Animations)]
end

print("[BOSS FISH CONFIG V2] Loaded - ".. #BossFishConfig.GetBossNames() .. " monsters ready")

return BossFishConfig
