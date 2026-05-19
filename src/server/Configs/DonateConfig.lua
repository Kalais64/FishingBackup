--[[
    DONATE CONFIG
    Place in ReplicatedStorage/DonateConfig
]]

local DonateConfig = {}

-- Donation threshold untuk unlock title "Donatur"
DonateConfig.DonationThreshold = 1000 -- Robux

-- Donation Packages
DonateConfig.Packages = {
	{
		Title = "Supporter",
		Description = "Thank you for your support!",
		Amount = 10,
		ProductId = 3485229483,
		Thumbnail = "rbxassetid://3485152669",
		Color = Color3.fromRGB(100, 149, 237)
	},
	{
		Title = "Supporter Plus",
		Description = "A meaningful support",
		Amount = 25,
		ProductId = 3485230239,
		Thumbnail = "rbxassetid://3485154890",
		Color = Color3.fromRGB(205, 127, 50)
	},
	{
		Title = "Generous",
		Description = "True kindness",
		Amount = 50,
		ProductId = 3485230507,
		Thumbnail = "rbxassetid://3485153932",
		Color = Color3.fromRGB(192, 192, 192)
	},
	{
		Title = "Donor",
		Description = "Major contribution",
		Amount = 100,
		ProductId = 3485230875,
		Thumbnail = "rbxassetid://3485154263",
		Color = Color3.fromRGB(255, 215, 0)
	},
	{
		Title = "Patron",
		Description = "Loyal supporter",
		Amount = 250,
		ProductId = 3485231146,
		Thumbnail = "rbxassetid://3485154629",
		Color = Color3.fromRGB(229, 228, 226)
	},
	{
		Title = "Sponsor",
		Description = "Premium support",
		Amount = 500,
		ProductId = 3485231445,
		Thumbnail = "rbxassetid://3485154890",
		Color = Color3.fromRGB(185, 242, 255)
	},
	{
		Title = "Elite",
		Description = "Elite tier",
		Amount = 1000,
		ProductId = 3485231706,
		Thumbnail = "rbxassetid://3485155280",
		Color = Color3.fromRGB(138, 43, 226)
	},
	{
		Title = "VIP",
		Description = "VIP status",
		Amount = 2500,
		ProductId = 3485155625,
		Thumbnail = "rbxassetid://3485155625",
		Color = Color3.fromRGB(255, 69, 0)
	},
	{
		Title = "Legend",
		Description = "Legendary tier",
		Amount = 5000,
		ProductId = 3485232235,
		Thumbnail = "rbxassetid://3485155939",
		Color = Color3.fromRGB(255, 0, 255)
	},
	{
		Title = "Mythic",
		Description = "Mythical tier",
		Amount = 10000,
		ProductId = 3485232431,
		Thumbnail = "rbxassetid://3485156210",
		Color = Color3.fromRGB(255, 20, 147)
	},
	{
		Title = "Supreme",
		Description = "Supreme tier",
		Amount = 25000,
		ProductId = 3485233579,
		Thumbnail = "rbxassetid://3485156493",
		Color = Color3.fromRGB(255, 255, 0)
	},
	{
		Title = "Ultimate",
		Description = "Highest tier",
		Amount = 50000,
		ProductId = 3485234257,
		Thumbnail = "rbxassetid://80414324814070",
		Color = Color3.fromRGB(255, 0, 0)
	},
}
-- UI Colors
DonateConfig.Colors = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	ButtonHover = Color3.fromRGB(45, 45, 48),
	Accent = Color3.fromRGB(70, 130, 255),
	AccentHover = Color3.fromRGB(90, 150, 255),
	Text = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(50, 50, 55),
	Success = Color3.fromRGB(67, 181, 129),
	Premium = Color3.fromRGB(255, 215, 0),
}

DonateConfig.AnimationDuration = 0.3

return DonateConfig