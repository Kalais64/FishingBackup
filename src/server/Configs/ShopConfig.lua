--[[
    SHOP CONFIG - UPDATED WITH PREMIUM PRODUCT IDS
    Place in ReplicatedStorage
]]

local ShopConfig = {}

-- Gamepass Configuration
ShopConfig.Gamepasses = {}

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
ShopConfig.MoneyPacks = {}

return ShopConfig
