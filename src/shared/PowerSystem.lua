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
PowerSystem.IMPOSSIBLE_THRESHOLD  = 0.05  -- Sedikit dipermudah (sebelumnya 0.10)
PowerSystem.AUTO_CATCH_THRESHOLD  = 2.00  -- ratio >= 2.0 auto-catch (skip minigame)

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
    VERY_HARD  = "SANGAT SULIT",
    EXTREME    = "EKSTRIM",
    IMPOSSIBLE = "TERLALU KUAT!",
}

-- FUNGSI UTAMA

-- Hitung Power Ratio dari rod power dan fish power
function PowerSystem.GetPowerRatio(rodPower, fishPower)
    -- Hindari division by zero
    if not fishPower or fishPower <= 0 then fishPower = 1 end
    if not rodPower  or rodPower  <= 0 then rodPower  = 1 end
    return rodPower / fishPower
end

-- Tentukan Difficulty Tier berdasarkan ratio
function PowerSystem.GetDifficultyTier(powerRatio)
    if powerRatio < PowerSystem.IMPOSSIBLE_THRESHOLD then
        return PowerSystem.DifficultyTier.IMPOSSIBLE
    elseif powerRatio < 0.25 then
        return PowerSystem.DifficultyTier.EXTREME
    elseif powerRatio < 0.40 then
        return PowerSystem.DifficultyTier.VERY_HARD
    elseif powerRatio < 0.60 then
        return PowerSystem.DifficultyTier.HARD
    elseif powerRatio < 0.90 then
        return PowerSystem.DifficultyTier.NORMAL
    elseif powerRatio < PowerSystem.AUTO_CATCH_THRESHOLD then
        return PowerSystem.DifficultyTier.EASY
    else
        return PowerSystem.DifficultyTier.TRIVIAL
    end
end

-- Hitung settings minigame berdasarkan Power Ratio
-- Returns: table { progressPerTap, decayRate, timeLimit, isImpossible, isAutoCatch }
-- atau nil jika IMPOSSIBLE
function PowerSystem.GetDifficultySettings(rodPower, fishPower)
    local ratio = PowerSystem.GetPowerRatio(rodPower, fishPower)
    local tier  = PowerSystem.GetDifficultyTier(ratio)

    -- IMPOSSIBLE: tetap bisa dicoba tapi sangat sulit (pro level)
    if tier == PowerSystem.DifficultyTier.IMPOSSIBLE then
        return {
            isImpossible   = true,
            isAutoCatch    = false,
            tier           = tier,
            ratio          = ratio,
            progressPerTap = 0.01,   -- 100 tap untuk menang
            decayRate      = 0.4,    -- Turun cukup cepat
            timeLimit      = 8,      -- Waktu standard
        }
    end

    -- TRIVIAL: rod jauh lebih kuat, tapi player tetap harus tap minimal ~8x
    -- Tidak ada decay (sangat mudah), tapi minigame tetap muncul
    if tier == PowerSystem.DifficultyTier.TRIVIAL then
        return {
            isImpossible   = false,
            isAutoCatch    = false,
            tier           = tier,
            ratio          = ratio,
            progressPerTap = 0.075,  -- ~8 tap dari progress awal 0.4 ke 1.0 (0.6 / 0.075 = 8)
            decayRate      = 0.0,    -- Tidak ada decay, tapi tetap harus tap
            timeLimit      = 15,     -- Waktu longgar
        }
    end

    -- Clamp ratio untuk kalkulasi (agar tidak overflow)
    local clampedRatio = math.clamp(ratio, PowerSystem.IMPOSSIBLE_THRESHOLD, 1.99)

    -- Progress per tap scale
    local progressPerTap = PowerSystem.BASE_PROGRESS_PER_TAP * math.clamp(clampedRatio, 0.2, 2.0)
    progressPerTap = math.clamp(progressPerTap, 0.05, 0.5)

    -- Decay rate scale
    local decayRate = PowerSystem.BASE_DECAY_RATE / math.clamp(clampedRatio, 0.2, 2.0)
    decayRate = math.clamp(decayRate, 0.03, 1.0)

    -- Time limit scale
    local timeLimit = PowerSystem.BASE_TIME_LIMIT * math.clamp(clampedRatio * 0.8, 0.4, 1.5)
    timeLimit = math.clamp(timeLimit, 4, 15)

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

-- Ambil Pull Power dari rod config (dengan fallback aman)
function PowerSystem.GetRodPower(rodConfig)
    if not rodConfig then return 5 end
    return rodConfig.Power or 5  -- fallback ke 5 (setara starter rod)
end

-- Ambil FishPower dari fish data (dengan fallback aman)
function PowerSystem.GetFishPower(fishData)
    if not fishData then return 1 end
    return fishData.FishPower or 1  -- fallback ke 1 (ikan mudah)
end

print("[PULL POWER SYSTEM] Module loaded")

return PowerSystem
