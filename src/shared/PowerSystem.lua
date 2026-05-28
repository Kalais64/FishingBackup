--[[
    POWER SYSTEM MODULE
    Place in ReplicatedStorage/Modules/PowerSystem.lua

    Sistem Pull Power untuk Rod dan Fish.
    Rod memiliki Pull Power, Fish memiliki FishPower.
    Pull Power Ratio menentukan difficulty minigame dan apakah ikan bisa ditangkap.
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

local PowerSystem = {}

-- KONSTANTA BASE MINIGAME

-- Nilai dasar saat Power Ratio = 1.0 (NORMAL)
PowerSystem.BASE_PROGRESS_PER_TAP = 0.25   -- progress per tap
PowerSystem.BASE_DECAY_RATE       = 0.10   -- decay per detik
PowerSystem.BASE_TIME_LIMIT       = 8      -- Detik waktu minigame

-- Threshold ratio
PowerSystem.IMPOSSIBLE_THRESHOLD  = 0.50  -- Fish weight > 2.0x capacity -> IMPOSSIBLE
PowerSystem.AUTO_CATCH_THRESHOLD  = 2.00  -- Fish weight <= 0.5x capacity -> TRIVIAL/AUTO-CATCH

-- DIFFICULTY TIERS

PowerSystem.DifficultyTier = {
    TRIVIAL    = "TRIVIAL",
    EASY       = "EASY",
    NORMAL     = "NORMAL",
    HARD       = "HARD",
    VERY_HARD  = "VERY_HARD",
    EXTREME    = "EXTREME",
    IMPOSSIBLE = "IMPOSSIBLE",
}

-- Warna tiap difficulty tier
PowerSystem.DifficultyColors = {
    TRIVIAL    = Color3.fromRGB(50,  220, 110),  -- Hijau cerah
    EASY       = Color3.fromRGB(80,  200, 80),   -- Hijau
    NORMAL     = Color3.fromRGB(80,  150, 255),  -- Biru
    HARD       = Color3.fromRGB(255, 200, 50),   -- Kuning
    VERY_HARD  = Color3.fromRGB(255, 130, 30),   -- Oranye
    EXTREME    = Color3.fromRGB(220, 50,  50),   -- Merah
    IMPOSSIBLE = Color3.fromRGB(120, 20,  20),   -- Merah gelap
}

-- Teks label tiap difficulty
PowerSystem.DifficultyLabels = {
    TRIVIAL    = "TRIVIAL",
    EASY       = "EASY",
    NORMAL     = "NORMAL",
    HARD       = "HARD",
    VERY_HARD  = "VERY HARD",
    EXTREME    = "EXTREME",
    IMPOSSIBLE = "TOO STRONG!",
}

-- FUNGSI UTAMA

-- Hitung Power Ratio dari rod power dan fish power
function PowerSystem.GetPowerRatio(rodPower, fishPower)
    -- Hindari division by zero
    if not fishPower or fishPower <= 0 then fishPower = 1 end
    if not rodPower  or rodPower  <= 0 then rodPower  = 1 end
    -- Power ratio is Rod Capacity / Fish Weight
    return rodPower / fishPower
end

-- Tentukan Difficulty Tier berdasarkan ratio
function PowerSystem.GetDifficultyTier(powerRatio)
    if powerRatio < PowerSystem.IMPOSSIBLE_THRESHOLD then
        return PowerSystem.DifficultyTier.IMPOSSIBLE
    elseif powerRatio < 0.60 then
        return PowerSystem.DifficultyTier.EXTREME
    elseif powerRatio < 0.80 then
        return PowerSystem.DifficultyTier.VERY_HARD
    elseif powerRatio < 1.00 then
        return PowerSystem.DifficultyTier.HARD
    elseif powerRatio < 1.50 then
        return PowerSystem.DifficultyTier.NORMAL
    elseif powerRatio < PowerSystem.AUTO_CATCH_THRESHOLD then
        return PowerSystem.DifficultyTier.EASY
    else
        return PowerSystem.DifficultyTier.TRIVIAL
    end
end

-- Hitung settings minigame berdasarkan Power Ratio
-- Returns: table { progressPerTap, decayRate, timeLimit, isImpossible, isAutoCatch }
function PowerSystem.GetDifficultySettings(rodPower, fishPower, rodConfig)
    local ratio = PowerSystem.GetPowerRatio(rodPower, fishPower)
    local tier  = PowerSystem.GetDifficultyTier(ratio)

    -- Extract ReelSpeed multiplier (default to 1.0)
    local reelSpeedMultiplier = (rodConfig and (rodConfig.ReelSpeed or rodConfig.reelSpeed)) or 1.0

    -- IMPOSSIBLE: tetap bisa dicoba tapi sangat susah (pro level)
    if tier == PowerSystem.DifficultyTier.IMPOSSIBLE then
        return {
            isImpossible   = true,
            isAutoCatch    = false,
            tier           = tier,
            ratio          = ratio,
            progressPerTap = 0.005 * reelSpeedMultiplier,   -- 200 tap untuk menang (sangat susah)
            decayRate      = math.max(0.01, 0.5 / reelSpeedMultiplier),     -- Turun sangat cepat
            timeLimit      = 6,       -- Waktu sempit
        }
    end

    -- TRIVIAL: rod jauh lebih kuat, tapi player tetap harus tap minimal ~5x
    if tier == PowerSystem.DifficultyTier.TRIVIAL then
        return {
            isImpossible   = false,
            isAutoCatch    = false,
            tier           = tier,
            ratio          = ratio,
            progressPerTap = 0.12 * reelSpeedMultiplier,   -- ~5 tap dari progress awal 0.4 ke 1.0
            decayRate      = 0.0,    -- Tidak ada decay
            timeLimit      = 15,     -- Waktu sangat longgar
        }
    end

    -- Clamp ratio untuk kalkulasi (agar tidak overflow)
    local clampedRatio = math.clamp(ratio, PowerSystem.IMPOSSIBLE_THRESHOLD, 1.99)

    -- Progress per tap scale
    local progressPerTap = PowerSystem.BASE_PROGRESS_PER_TAP * (clampedRatio / 1.5)
    progressPerTap = math.clamp(progressPerTap, 0.015, 0.4) * reelSpeedMultiplier

    -- Decay rate scale
    local decayRate = PowerSystem.BASE_DECAY_RATE / (clampedRatio / 1.5)
    decayRate = math.clamp(decayRate, 0.03, 0.35) / reelSpeedMultiplier

    -- Time limit scale
    local timeLimit = PowerSystem.BASE_TIME_LIMIT * (clampedRatio * 0.8)
    timeLimit = math.clamp(timeLimit, 5, 12)

    return {
        isImpossible   = false,
        isAutoCatch    = false,
        tier           = tier,
        ratio          = ratio,
        progressPerTap = progressPerTap,
        decayRate      = decayRate,
        timeLimit      = timeLimit,
    }
end

-- Hitung minimum Rod Power yang diperlukan untuk menangkap ikan dengan FishPower ini
function PowerSystem.GetMinRodPower(fishPower)
    return math.ceil((fishPower or 1) * PowerSystem.IMPOSSIBLE_THRESHOLD)
end

-- Ambil warna UI untuk tier tertentu
function PowerSystem.GetTierColor(tier)
    return PowerSystem.DifficultyColors[tier] or Color3.fromRGB(200, 200, 200)
end

-- Ambil label teks untuk tier tertentu
function PowerSystem.GetTierLabel(tier)
    return PowerSystem.DifficultyLabels[tier] or tier or "?"
end

local cachedFishWeightConfig = nil

-- Ambil Pull Power dari rod config (dengan fallback aman)
function PowerSystem.GetRodPower(rodConfig)
    if not rodConfig then return 5 end
    return rodConfig.MaxKg or rodConfig.WeightCapacity or rodConfig.Power or 5
end

-- Ambil FishPower dari fish data (dengan fallback aman)
function PowerSystem.GetFishPower(fishData, fishId)
    if not fishData then return 1 end

    if not cachedFishWeightConfig then
        local RunService = game:GetService("RunService")
        local success, mod
        if RunService:IsServer() then
            success, mod = pcall(function()
                return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("FishWeightConfig"))
            end)
        else
            success, mod = pcall(function()
                return require(game:GetService("ReplicatedStorage"):WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
            end)
        end
        if success and mod then
            cachedFishWeightConfig = mod
        end
    end

    if cachedFishWeightConfig and cachedFishWeightConfig.GetStandardWeight then
        return cachedFishWeightConfig.GetStandardWeight(fishId, fishData)
    end

    return fishData.StandardWeight or fishData.Weight or fishData.FishPower or 1
end

print("[PULL POWER SYSTEM] Module loaded")

return PowerSystem
