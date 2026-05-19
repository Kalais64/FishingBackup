--[[
    SHOP CONFIG - UPDATED WITH PREMIUM PRODUCT IDS
    Place in ReplicatedStorage
]]

local ShopConfig = {}

-- Gamepass Configuration
ShopConfig.Gamepasses = {
	{
		Name = "VIP",
		Price = 100,
		Thumbnail = "rbxassetid://1638367750",
		GamepassId = 1638741902, -- GANTI DENGAN GAMEPASS ID
		Description = "Unlock VIP features and exclusive perks!",
	},
	{
		Name = "VVIP",
		Price = 500,
		Thumbnail = "rbxassetid://1638375791",
		GamepassId = 1638537900, -- GANTI DENGAN GAMEPASS ID
		Description = "Ultimate VIP with premium benefits!",
	},
}

-- Auras Configuration
ShopConfig.Auras = {
	{
		Title = "Fire Aura",
		IsPremium = false,
		Price = 1000, -- In-game money
		Thumbnail = "rbxassetid://92031641833338",
		AuraId = "FireAura",
	},
	{
		Title = "Ice Aura",
		IsPremium = false,
		Price = 1500,
		Thumbnail = "rbxassetid://92031641833338",
		AuraId = "IceAura",
	},
	{
		Title = "Lightning Aura",
		IsPremium = false,
		Price = 2000,
		Thumbnail = "rbxassetid://92031641833338",
		AuraId = "LightningAura",
	},
	{
		Title = "Shadow Aura",
		IsPremium = false,
		Price = 2500,
		Thumbnail = "rbxassetid://92031641833338",
		AuraId = "ShadowAura",
	},
	{
		Title = "Rainbow Aura",
		IsPremium = true,
		Price = 100, -- Robux price
		ProductId = 3465227826, -- GANTI DENGAN DEVELOPER PRODUCT ID
		Thumbnail = "rbxassetid://92031641833338",
		AuraId = "RainbowAura",
	},
	{
		Title = "Galaxy Aura",
		IsPremium = true,
		Price = 250, -- Robux price
		ProductId = 3465227441, -- GANTI DENGAN DEVELOPER PRODUCT ID
		Thumbnail = "rbxassetid://92031641833338",
		AuraId = "GalaxyAura",
	},
}

-- Tools Configuration
ShopConfig.Tools = {
	{
		Title = "Speed Coil",
		IsPremium = false,
		Price = 500,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "SpeedCoil",
	},
	{
		Title = "Gravity Coil",
		IsPremium = false,
		Price = 750,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "GravityCoil",
	},
	{
		Title = "Double Coil",
		IsPremium = false,
		Price = 1000,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "DoubleCoil",
	},
	{
		Title = "Flashlight",
		IsPremium = false,
		Price = 300,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "Flashlight",
	},
	{
		Title = "Sign Board",
		IsPremium = false,
		Price = 400,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "SignBoard",
	},
	{
		Title = "Summit Board",
		IsPremium = false,
		Price = 600,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "SummitBoard",
	},
	{
		Title = "Selfie Stick",
		IsPremium = false,
		Price = 2000,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "SelfieStick",
	},
	{
		Title = "Boombox",
		IsPremium = false,
		Price = 200,
		Thumbnail = "rbxassetid://72190200747830",
		ToolId = "Boombox",
	},
}
-- Money Packs Configuration (Developer Products)
ShopConfig.MoneyPacks = {
	{
		Title = "Starter Pack",
		Price = 50,
		Thumbnail = "rbxassetid://3485161818",
		MoneyReward = 1000,
		ProductId = 3485235753, -- GANTI DENGAN PRODUCT ID
	},
	{
		Title = "Medium Pack",
		Price = 150,
		Thumbnail = "rbxassetid://3485162556",
		MoneyReward = 5000,
		ProductId = 3485236172, -- GANTI DENGAN PRODUCT ID
	},
	{
		Title = "Large Pack",
		Price = 400,
		Thumbnail = "rbxassetid://3485162906",
		MoneyReward = 15000,
		ProductId = 3485236768, -- GANTI DENGAN PRODUCT ID
	},
	{
		Title = "Mega Pack",
		Price = 1000,
		Thumbnail = "rbxassetid://3485163454",
		MoneyReward = 50000,
		ProductId = 3485237179, -- GANTI DENGAN PRODUCT ID
	},
}

return ShopConfig
