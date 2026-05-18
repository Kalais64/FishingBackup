--[[
    TRADE CONFIG
    Place in ReplicatedStorage/Modules/TradeConfig
    
    Shared configuration for the Fish Trading System.
    Both server and client reference these settings.
]]

local TradeConfig = {}

-- TRADE LIMITS
TradeConfig.MaxTradeSlots = 6          -- Max fish per side in a trade
TradeConfig.RequestTimeout = 15        -- Seconds to accept/decline a request
TradeConfig.RequestCooldown = 10       -- Seconds between sending requests
TradeConfig.MaxDistance = 50           -- Studs; 0 = no distance check
TradeConfig.CountdownDuration = 4      -- Seconds for the confirmation countdown
TradeConfig.TradeSessionTimeout = 300  -- 5 minutes max per trade session

-- UI COLORS
-- House style: matches FishCollection, Equipment, Redeem, FishermanShop GUIs
TradeConfig.Colors = {
	Background      = Color3.fromRGB(6, 10, 19),      -- Dark navy (house BG)
	Panel           = Color3.fromRGB(6, 10, 19),      -- Same as background
	PanelLight      = Color3.fromRGB(36, 48, 88),     -- Card / side panel (semi-transparent)
	Header          = Color3.fromRGB(7, 10, 19),      -- Slightly lighter navy header
	SlotEmpty       = Color3.fromRGB(27, 38, 68),     -- Empty slot (darker card tint)
	SlotFilled      = Color3.fromRGB(36, 48, 88),     -- Filled slot (card color)
	SlotHover       = Color3.fromRGB(50, 65, 110),    -- Hover slot
	Border          = Color3.fromRGB(180, 180, 180),  -- Card border (house style)
	BorderWhite     = Color3.fromRGB(255, 255, 255),  -- Main panel thick outline
	BorderActive    = Color3.fromRGB(160, 235, 220),  -- Active/selected border = teal stroke
	BorderPink      = Color3.fromRGB(255, 150, 155),  -- Close button / cancel stroke
	BorderTeal      = Color3.fromRGB(160, 255, 235),  -- Tab/accent button stroke
	Text            = Color3.fromRGB(255, 255, 255),  -- White text
	TextSecondary   = Color3.fromRGB(180, 180, 185),  -- SubText
	TextMuted       = Color3.fromRGB(120, 120, 130),  -- Muted/placeholder text
	Accent          = Color3.fromRGB(15, 140, 120),   -- Teal accent (house style)
	AccentHover     = Color3.fromRGB(20, 160, 140),   -- Teal hover
	Ready           = Color3.fromRGB(15, 140, 120),   -- Teal (same as accent)
	ReadyHover      = Color3.fromRGB(20, 160, 140),   -- Teal hover
	Cancel          = Color3.fromRGB(185, 35, 45),    -- Dark red (house style)
	CancelHover     = Color3.fromRGB(210, 50, 60),    -- Red hover
	Success         = Color3.fromRGB(15, 140, 120),   -- Teal success
	Warning         = Color3.fromRGB(255, 200, 50),   -- Yellow warning
	Overlay         = Color3.fromRGB(0, 0, 0),        -- Overlay tint
	Locked          = Color3.fromRGB(20, 40, 30),     -- Locked slot tint
	Separator       = Color3.fromRGB(60, 75, 110),    -- Divider line
}

-- Rarity colours (mirror FishConfig)
TradeConfig.RarityColors = {
	Common    = Color3.fromRGB(200, 200, 200),
	Uncommon  = Color3.fromRGB(100, 255, 100),
	Rare      = Color3.fromRGB(80, 150, 255),
	Epic      = Color3.fromRGB(200, 100, 255),
	Legendary = Color3.fromRGB(255, 170, 0),
	Mythic    = Color3.fromRGB(255, 50, 100),
	Secret    = Color3.fromRGB(255, 255, 100),
}

TradeConfig.RarityOrder = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Secret = 7,
}

-- ANIMATION
TradeConfig.AnimDuration     = 0.3
TradeConfig.AnimDurationFast = 0.15
TradeConfig.AnimDurationSlow = 0.5

-- SOUND IDS
TradeConfig.Sounds = {
	PlaceFish   = "rbxassetid://6895079853",    -- click / plop
	RemoveFish  = "rbxassetid://6895079853",
	LockReady   = "rbxassetid://9114074523",    -- chain lock
	TradeSuccess = "rbxassetid://87187038402856", -- coins
	TradeCancel = "rbxassetid://6895079853",
	RequestPop  = "rbxassetid://6895079853",
	Countdown   = "rbxassetid://9114074523",
}

return TradeConfig
