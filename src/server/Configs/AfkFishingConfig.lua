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
	Common = 1.25,      -- +25% lebih sering muncul (kompensasi)
	Uncommon = 1.10,    -- +10% lebih sering muncul
	Rare = 0.75,        -- 25% lebih jarang
	Epic = 0.75,        -- 25% lebih jarang
	Legendary = 0.75,   -- 25% lebih jarang
	Mythic = 0.75,      -- 25% lebih jarang
	Secret = 0.75,      -- 25% lebih jarang
}

if DEBUG_ENABLED then
    print("[AFK FISHING CONFIG] Loaded")
end

return AfkFishingConfig
