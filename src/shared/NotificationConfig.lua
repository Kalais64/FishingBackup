--[[
    NOTIFICATION CONFIG
    Place in ReplicatedStorage/Modules/NotificationConfig
]]
local NotificationConfig = {
	-- Notification Types
	Types = {
		success = {
			Color = Color3.fromRGB(67, 181, 129),
			Icon = "✅",
			Sound = "rbxassetid://6026984224", -- Success sound
		},
		error = {
			Color = Color3.fromRGB(237, 66, 69),
			Icon = "❌",
			Sound = "rbxassetid://6026984224", -- Error sound
		},
		warning = {
			Color = Color3.fromRGB(255, 170, 0),
			Icon = "⚠️",
			Sound = "rbxassetid://6026984224",
		},
		info = {
			Color = Color3.fromRGB(70, 130, 255),
			Icon = "ℹ️",
			Sound = "rbxassetid://6026984224",
		},
		admin = {
			Color = Color3.fromRGB(138, 43, 226),
			Icon = "👑",
			Sound = "rbxassetid://6026984224",
		},
		shop = {
			Color = Color3.fromRGB(255, 215, 0),
			Icon = "🛒",
			Sound = "rbxassetid://6026984224",
		},
	},
	-- Default settings
	DefaultDuration = 5,
	MaxNotifications = 5, -- Max notifications shown at once
	NotificationSpacing = 10,
	AnimationDuration = 0.3,
}
return NotificationConfig
