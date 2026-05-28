--[[
    AFK FISHING CONFIG
    Place in ReplicatedStorage/Modules/AfkFishingConfig.lua
    
    Konfigurasi khusus untuk AFK fishing mode.
    Saat player dalam mode AFK, ikan langka 25% lebih susah didapat.
    
    Config ini HANYA mengubah peluang rarity ikan.
    TIDAK mengubah:
    - Harga jual ikan (tetap sama)
    - Minigame difficulty/win rate (tetap sama)
    - Cooldown antar cast (tetap sama)
]]

local AfkFishingConfig = {}
local DEBUG_ENABLED = false -- Set to true to enable config load logging

-- RARITY MULTIPLIERS SAAT AFK
-- Multiplier ini diaplikasikan ke base RarityWeights (FishConfig.RarityWeights)
-- SETELAH area multiplier sudah diterapkan.
-- Contoh perhitungan:
-- Base Mythic weight = 3
-- Area4 multiplier = 4.0 -> 3 * 4.0 = 12
-- AFK multiplier = 0.75 -> 12 * 0.75 = 9
-- Jadi player AFK di Area4 tetap punya chance Mythic lebih tinggi dari Open Waters,
-- tapi 25% lebih rendah dibanding player aktif di Area4.

AfkFishingConfig.RarityMultipliers = {
	Common = 0.55,      -- 55% dari peluang aktif (Sesuai GDD)
	Uncommon = 0.42,    -- 42% dari peluang aktif (Sesuai GDD)
	Rare = 0.32,        -- 32% dari peluang aktif (Sesuai GDD)
	Epic = 0.23,        -- 23% dari peluang aktif (Sesuai GDD)
	Legendary = 0.16,   -- 16% dari peluang aktif (Sesuai GDD)
	Mythic = 0.10,      -- 10% dari peluang aktif (Sesuai GDD)
	Secret = 0.06,      -- 6% dari peluang aktif (Sesuai GDD)
}

if DEBUG_ENABLED then
    print("[AFK FISHING CONFIG] Loaded")
end

return AfkFishingConfig
