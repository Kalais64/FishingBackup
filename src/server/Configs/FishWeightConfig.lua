--[[
    FISH WEIGHT CONFIG
    Place in ReplicatedStorage/Modules/FishWeightConfig

    Sistem berat ikan (kilogram):
    - Setiap ikan punya StandardWeight (kg) - "ukuran normal" fish.
    - Saat player menangkap ikan, berat diacak antara 0.1 kg sampai 999.000 kg (999 ton).
        distribusinya bias ke sekitar StandardWeight, dengan chance kecil untuk mini
        atau trophy/mega specimen.
    - Jika berat fish == StandardWeight : ukuran model 3D = normal (scale 1.0).
        Jika lebih ringan : model lebih kecil (minimum scale 0.1).
        Jika lebih berat : model lebih besar (maximum scale 50.0).
    - Ukuran scale = clamp(weight / StandardWeight, MIN_SCALE, MAX_SCALE).
]]

local FishWeightConfig = {}

-- Server copy: reference sibling config in same Configs folder

-- LIMITS

-- Absolute weight range yang pernah bisa didapat player
FishWeightConfig.MIN_WEIGHT = 0.1          -- 0.1 kg (100 gram)
FishWeightConfig.MAX_WEIGHT = 999000       -- 999 ton = 999.000 kg

-- Scale factor relatif terhadap model normal (berbasis weight / standardWeight)
FishWeightConfig.MIN_SCALE = 0.1           -- terkecil = 10% dari ukuran normal
FishWeightConfig.MAX_SCALE = 50.0          -- terbesar = 50x dari ukuran normal

-- BASE WEIGHT PER RARITY
-- Digunakan sebagai baseline jika per-fish override tidak ada.
-- Dihitung lebih lanjut menggunakan FishPower scaling.

local BASE_BY_RARITY = {
    Common    = 2,         -- ~2 kg baseline
    Uncommon  = 10,        -- ~10 kg
    Rare      = 80,        -- ~80 kg
    Epic      = 600,       -- ~600 kg
    Legendary = 1500,      -- ~1.5 ton
    Mythic    = 5000,      -- ~5 ton
    Secret    = 15000,     -- ~15 ton
    Monster   = 150000,    -- ~150 ton
}

-- PER-FISH OVERRIDES
-- Nilai eksplisit (dalam kg) berdasarkan ukuran bounding box 3D model yang masuk akal
-- untuk species yang bersangkutan. Fish yang tidak tercantum di sini akan menggunakan
-- baseline rarity FishPower scaling.

local OVERRIDES = {
    -- Common (kecil, 0.1 - 5 kg)
    ["Achilles_Tang"]             = 0.3,
    ["Asfur_Angelfish"]           = 0.4,
    ["Axolotl"]                   = 0.25,
    ["Barred_Halmet"]             = 0.6,
    ["Blacktip_Grouper"]          = 1.2,
    ["Blue_Ring_Angelfish"]       = 0.4,
    ["Bluespotted_Angel_Fish"]    = 0.35,
    ["Bluespotted_Dottyback"]     = 0.2,
    ["Bluestone_Fish"]            = 0.9,
    ["Copperband"]                = 0.5,
    ["Damsel_Fish"]               = 0.15,
    ["Doctor_Fish"]               = 0.3,
    ["Fish_Injel"]                = 0.6,
    ["Fliying_Fish"]              = 0.5,
    ["Indigo_Dottyback"]          = 0.25,
    ["Kole_Tang"]                 = 0.4,
    ["Leafy_Sea_Dragon"]          = 0.3,
    ["Mandarin_Fish"]             = 0.3,
    ["Marine_Betta"]              = 0.4,
    ["Neon_Dottyback"]            = 0.2,
    ["Orbict_Bat_Fish"]           = 1.5,
    ["Spotfin_Hogfish"]           = 2.0,
    ["Spotted_Scat"]              = 1.8,
    ["Squid"]                     = 3.0,
    ["Star_Fish"]                 = 0.5,
    ["Striped_Pufferfish"]        = 1.2,
    ["Threadfin_Bream"]           = 0.8,
    ["White_Spotted_Rabbit_fish"] = 2.5,

    -- Uncommon (5 - 40 kg)
    ["Barracuda"]              = 8,
    ["Big_Eyes_Soldier_Fish"]  = 3,
    ["Clown_Fish"]             = 0.5,
    ["Halibut"]                = 20,
    ["Kerapu"]                 = 12,
    ["Lion_Fish"]              = 1.5,
    ["Mackerel"]               = 2.5,
    ["Moorish_Idol"]           = 0.6,
    ["Napoleon_Wrassee"]       = 150,       -- napoleon wrasse bisa besar
    ["Puffer_Fish"]            = 3,
    ["Red_Snapper"]            = 7,
    ["Seahorse"]               = 0.2,
    ["Spanish_Mackerel"]       = 10,
    ["Stingray"]               = 40,
    ["Tuna"]                   = 150,

    -- Rare (30 - 1000 kg)
    ["Angler_Fish"]  = 18,
    ["BelugaWhiale"] = 1200,                -- beluga whale ~1.2 ton
    ["Dragon_Fish"]  = 15,
    ["Dugong"]       = 400,
    ["Marlin"]       = 300,
    ["Sun_Fish"]     = 1000,                -- mola mola ~1 ton

    -- Epic (300 - 15000 kg)
    ["Goblin_Shark"]      = 200,
    ["Hammerhead_Shark"]  = 400,
    ["Narwehal_Whale"]    = 1500,
    ["Pink_Stingray"]     = 150,
    ["Whale_Shark"]       = 15000,          -- whale shark ~15 ton

    -- Legendary (800 - 4000 kg) - semi-mythical
    ["Abyssal_Monarch"]    = 2500,
    ["Aetherial_Moon"]     = 1800,
    ["Aetherial_Star"]     = 1800,
    ["Glacier"]            = 3500,
    ["Luminous_Archon"]    = 2000,
    ["Midnight_Soul"]      = 2200,
    ["Nova_Koi"]           = 900,
    ["Oracle_Koi"]         = 1000,
    ["Phantom_Mirror"]     = 1500,
    ["PinkDragonStingray"] = 1800,
    ["Slayer_Bass"]        = 1100,
    ["Solaris_Great_Fin"]  = 2800,
    ["Verdant"]            = 2000,
    ["Void_Eater"]         = 4000,

    -- Mythic (3000 - 12000 kg)
    ["BlueDragonWhale"]    = 12000,
    ["Crocodile_Obsidian"] = 4500,
    ["Crystalline_Prism"]  = 3000,
    ["Galaxtic_Squid"]     = 8000,
    ["Magma_Core"]         = 6000,
    ["Nebula_Squid"]       = 9000,
    ["Obsidian_Depth"]     = 10000,
    ["Obsidian_Gold"]      = 5000,
    ["Titan_Remnant"]      = 11000,

    -- Secret (5000 - 50000 kg)
    ["AbysalShark"]          = 8000,
    ["Atomic_Shark"]         = 9000,
    ["BabyCroc"]             = 500,             -- baby, masih kecil
    ["BlackMagicShark"]      = 10000,
    ["BlueWhale"]            = 50000,           -- terbesar dari secret
    ["CosmicAlan"]           = 12000,
    ["DunkyB"]               = 14000,
    ["Frenzy_Shark"]         = 9000,
    ["Ghost_Leviathan"]      = 25000,
    ["GreatHammer"]          = 11000,
    ["HammerheadMecha"]      = 13000,
    ["Ichthyosaurus"]        = 18000,
    ["KomainuFish"]          = 7000,
    ["Leviatan"]             = 40000,
    ["Pumpkin_Crab"]         = 3500,
    ["Hamerhead_Abbys"]      = 12000,
    ["Spectral_Jaws"]        = 15000,
    ["MechaShark_High"]      = 11000,
    ["MrSnappy"]             = 4000,
    ["NurseShark"]           = 8000,
    ["Plasma_Serpent"]       = 15000,
    ["PorBeagle"]            = 10000,
    ["RadiaFin"]             = 9000,
    ["Retro_Octopus"]        = 7000,
    ["Robo_Shark"]           = 12000,
    ["Shark_Chain"]          = 13000,
    ["Sharkjira"]            = 35000,
    ["Squid_Dark"]           = 14000,
    ["Transparent_Octopus"]  = 7500,
    ["Zombie_Meg"]           = 30000,
    ["crocodile"]            = 6000,
    ["greatWhite"]           = 11000,
    ["killerWhaleMagic"]     = 20000,
    ["leopluradon"]          = 45000,
    ["whaleShark"]           = 40000,

    -- Monster (50000 - 500000 kg / 50 - 500 ton)
    ["Limadon"]           = 80000,
    ["Crab"]              = 60000,
    ["Crocodile_Monster"] = 150000,
    ["Tellurop"]          = 180000,
    ["Squid_Tentacle"]    = 250000,
    ["Kentriplokame"]     = 350000,
    ["Scolokarck"]        = 500000,
}

-- STANDARD WEIGHT LOOKUP

-- Compute standard weight (kg) untuk sebuah fish berdasarkan config-nya.
-- Prioritas: Min/Max Weight Average > Override > rarity baseline (1 + FishPower/50)
function FishWeightConfig.GetStandardWeight(fishId, fishData)
    if not fishData then
        local FishConfig = require(script.Parent:WaitForChild("FishConfig"))
        fishData = FishConfig.Fish[fishId]
    end

    if fishData and fishData.MinWeight and fishData.MaxWeight then
        return (fishData.MinWeight + fishData.MaxWeight) / 2
    end

    if OVERRIDES[fishId] then
        return OVERRIDES[fishId]
    end

    if not fishData then return 1 end

    local base = BASE_BY_RARITY[fishData.Rarity] or 1
    local power = fishData.FishPower or 1
    -- Semakin tinggi FishPower, semakin besar species-nya (ballpark saja)
    local standard = base * (1 + power / 50)
    return math.max(FishWeightConfig.MIN_WEIGHT, standard)
end

-- RANDOM WEIGHT ROLL

--[[
    Roll random weight untuk fish yang baru ditangkap.
    Distribusi:
        Jika ada MinWeight & MaxWeight: Menggunakan distribusi segitiga (triangular distribution)
        yang condong ke nilai tengah (StandardWeight) agar variasi berat terasa natural.
        Jika tidak ada: Menggunakan strict +-30% variance dari StandardWeight (fallback).
    Hasil di-clamp ke [MIN_WEIGHT, MAX_WEIGHT].
]]
function FishWeightConfig.RollRandomWeight(fishId, fishData)
    if not fishData then
        local FishConfig = require(script.Parent:WaitForChild("FishConfig"))
        fishData = FishConfig.Fish[fishId]
    end

    local minW, maxW
    if fishData and fishData.MinWeight and fishData.MaxWeight then
        minW = fishData.MinWeight
        maxW = fishData.MaxWeight
    else
        local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
        minW = standard * 0.70
        maxW = standard * 1.30
    end

    -- Triangular distribution centered at the average:
    local r1 = math.random()
    local r2 = math.random()
    local weight = minW + (r1 + r2) / 2 * (maxW - minW)

    if weight < FishWeightConfig.MIN_WEIGHT then weight = FishWeightConfig.MIN_WEIGHT end
    if weight > FishWeightConfig.MAX_WEIGHT then weight = FishWeightConfig.MAX_WEIGHT end

    -- Round to 2 decimal places for weight precision
    weight = math.floor(weight * 100 + 0.5) / 100
    if weight < FishWeightConfig.MIN_WEIGHT then weight = FishWeightConfig.MIN_WEIGHT end
    return weight
end

-- SIZE SCALE

-- Hitung scale multiplier untuk model 3D fish berdasarkan weight vs standard.
function FishWeightConfig.GetSizeScale(fishId, weight, fishData)
    if type(weight) ~= "number" or weight <= 0 then return 1 end
    local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
    if standard <= 0 then return 1 end
    local scale = weight / standard
    if scale < FishWeightConfig.MIN_SCALE then scale = FishWeightConfig.MIN_SCALE end
    if scale > FishWeightConfig.MAX_SCALE then scale = FishWeightConfig.MAX_SCALE end
    return scale
end

-- FORMATTING

-- Format weight untuk display: "0.3 kg", "12.5 kg", "3.4 t", "120 t", "999 t"
function FishWeightConfig.FormatWeight(weight)
    if type(weight) ~= "number" then return "? kg" end
    if weight < 1 then
        return string.format("%.2f kg", weight)
    elseif weight < 1000 then
        return string.format("%.1f kg", weight)
    else
        local ton = weight / 1000
        if ton < 10 then
            return string.format("%.2f t", ton)
        elseif ton < 100 then
            return string.format("%.1f t", ton)
        else
            return string.format("%d t", math.floor(ton + 0.5))
        end
    end
end

-- Klasifikasi kategori berat untuk UI:
-- Returns "mega", "trophy", "large", "normal", "small", "mini"
function FishWeightConfig.GetWeightTier(fishId, weight, fishData)
    local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
    if standard <= 0 then return "normal" end
    local ratio = weight / standard
    
    if ratio >= 1.25 then return "mega"
    elseif ratio >= 1.15 then return "trophy"
    elseif ratio >= 1.05 then return "large"
    elseif ratio >= 0.95 then return "normal"
    elseif ratio >= 0.80 then return "small"
    else return "mini"
    end
end

-- Warna untuk tier (untuk highlight di UI)
FishWeightConfig.TierColors = {
    mega    = Color3.fromRGB(255, 100, 255),
    trophy  = Color3.fromRGB(255, 200,  50),
    large   = Color3.fromRGB(120, 220, 120),
    normal  = Color3.fromRGB(200, 200, 200),
    small   = Color3.fromRGB(150, 180, 220),
    mini    = Color3.fromRGB(100, 150, 220),
}

-- UTILITY UNTUK LIST OF WEIGHTS

-- Tambah weight ke list (mutating).
function FishWeightConfig.PushWeight(list, weight)
    if type(list) ~= "table" then return end
    if type(weight) ~= "number" then return end
    table.insert(list, weight)
end

-- Hapus n ikan terberat (dipakai oleh trade / showcase trophy).
-- Returns array berat yang dihapus.
function FishWeightConfig.PopHeaviest(list, n)
    local removed = {}
    if type(list) ~= "table" or #list == 0 then return removed end
    n = math.min(n or 1, #list)
    -- Sort descending
    table.sort(list, function(a, b) return a > b end)
    for _ = 1, n do
        local w = table.remove(list, 1)
        if w then table.insert(removed, w) end
    end
    return removed
end

-- Hapus n ikan teringan (dipakai untuk sell - player biasanya pertahankan trophy).
-- Returns array berat yang dihapus.
function FishWeightConfig.PopLightest(list, n)
    local removed = {}
    if type(list) ~= "table" or #list == 0 then return removed end
    n = math.min(n or 1, #list)
    -- Sort ascending
    table.sort(list, function(a, b) return a < b end)
    for _ = 1, n do
        local w = table.remove(list, 1)
        if w then table.insert(removed, w) end
    end
    return removed
end

-- Hitung statistik cepat dari list weight.
function FishWeightConfig.StatsOf(list)
    if type(list) ~= "table" or #list == 0 then
        return { count = 0, min = 0, max = 0, avg = 0, total = 0 }
    end
    local min, max, total = math.huge, -math.huge, 0
    for _, w in ipairs(list) do
        if w < min then min = w end
        if w > max then max = w end
        total = total + w
    end
    return {
        count = #list,
        min   = min,
        max   = max,
        avg   = total / #list,
        total = total,
    }
end

-- Pastikan list weight sinkron dengan count:
-- - Jika weightList terlalu pendek, isi dengan standardWeight (legacy data).
-- - Jika terlalu panjang, potong dari yang paling ringan.
function FishWeightConfig.SyncWeightList(list, count, fishId, fishData)
    list = type(list) == "table" and list or {}
    count = math.max(0, math.floor(count or 0))

    -- Bersihkan entry non-number dan round ke 1 desimal untuk compact storage
    local clean = {}
    for _, w in ipairs(list) do
        if type(w) == "number" and w > 0 then
            w = math.floor(w * 10 + 0.5) / 10
            table.insert(clean, w)
        end
    end
    list = clean

    if #list < count then
        local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
        standard = math.floor(standard * 10 + 0.5) / 10
        for _ = 1, count - #list do
            table.insert(list, standard)
        end
    elseif #list > count then
        -- Buang yang paling ringan
        table.sort(list, function(a, b) return a > b end) -- descending
        while #list > count do
            table.remove(list) -- remove last (lightest)
        end
    end

    return list
end

-- Export internal data for client proxy reconstruction
FishWeightConfig._OVERRIDES = OVERRIDES
FishWeightConfig._BASE_BY_RARITY = BASE_BY_RARITY

return FishWeightConfig
