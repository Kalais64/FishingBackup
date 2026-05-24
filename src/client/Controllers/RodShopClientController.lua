-- RODSHOPCLIENTCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local RodShopClientController = Knit.CreateController({ Name = "RodShopClientController", _trove = Janitor.new() })

local function runRodShopLegacyUI()
local fetchShopData, updateShopDisplay

--[[
    ROD SHOP CLIENT
    Place in StarterPlayerScripts
    
    UI for purchasing fishing rods and floaters
    Uses existing UI from StarterGui/RodShopGUI
    Uses centralized data from DataHandler
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- No longer using TopbarPlus, using ProximityPrompt instead
local RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))
local SoundConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SoundConfig"))
local PowerSystem = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PowerSystem"))
local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))

local DEBUG_ENABLED = false -- Enable debug output
local __print = print
local __warn = warn

local function debugPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function debugWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = debugPrint
local warn = debugWarn

-- Wait for remotes
local remoteFolder = ReplicatedStorage:WaitForChild("RodShopRemotes", 10)
if not remoteFolder then
	warn("[ROD SHOP CLIENT] RodShopRemotes not found!")
	return
end

local getShopDataFunc = remoteFolder:WaitForChild("GetShopData", 5)
local buyRodEvent = remoteFolder:WaitForChild("BuyRod", 5)
local buyFloaterEvent = remoteFolder:WaitForChild("BuyFloater", 5)
local equipRodEvent = remoteFolder:WaitForChild("EquipRod", 5)
local equipFloaterEvent = remoteFolder:WaitForChild("EquipFloater", 5)
local unequipFloaterEvent = remoteFolder:WaitForChild("UnequipFloater", 5)
local unequipRodEvent = remoteFolder:WaitForChild("UnequipRod", 5)
local getOwnedItemsFunc = remoteFolder:WaitForChild("GetOwnedItems", 5)
local shopUpdatedEvent = remoteFolder:WaitForChild("ShopUpdated", 5)
local equipmentChangedEvent = remoteFolder:WaitForChild("EquipmentChanged", 5)

-- State
local currentTab = "Rods"
local shopData = nil

-- Colors for dynamic elements (house style matching EquipmentGUI)
local COLORS = {
	Background = Color3.fromRGB(6, 10, 19),
	Header = Color3.fromRGB(7, 10, 19),
	PanelLight = Color3.fromRGB(36, 48, 88),
	SlotEmpty = Color3.fromRGB(27, 38, 68),
	Accent = Color3.fromRGB(15, 140, 120),
	AccentHover = Color3.fromRGB(20, 160, 140),
	Cancel = Color3.fromRGB(185, 35, 45),
	Text = Color3.fromRGB(255, 255, 255),
	TextMuted = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(180, 180, 180),
	Success = Color3.fromRGB(15, 140, 120),
	Danger = Color3.fromRGB(185, 35, 45),
	Premium = Color3.fromRGB(255, 215, 0),
	Equipped = Color3.fromRGB(15, 140, 120),
	Owned = Color3.fromRGB(15, 140, 120),
	Warning = Color3.fromRGB(255, 200, 50),
	Button = Color3.fromRGB(35, 35, 38),
	SubText = Color3.fromRGB(180, 180, 185),
	-- Rod rarity colors (must match FishingRod.config rarity names)
	Basic = Color3.fromRGB(200, 200, 200),
	Advance = Color3.fromRGB(100, 255, 100),
	Epic = Color3.fromRGB(200, 100, 255),
	Legend = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100),
	-- Fish rarity colors (for shared UI)
	Common = Color3.fromRGB(200, 200, 200),
	Uncommon = Color3.fromRGB(100, 255, 100),
	Rare = Color3.fromRGB(80, 150, 255),
	Legendary = Color3.fromRGB(255, 170, 0),
}

print("[ROD SHOP CLIENT] Starting initialization...")

-- HELPER FUNCTIONS

local function formatMoney(amount)
	if amount >= 1000000 then
		return string.format("$%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fK", amount / 1000)
	else
		return "$" .. amount
	end
end

local function getRarityColor(rarity)
	return COLORS[rarity] or COLORS.Common
end

local function isRodHeld(rodId)
	local character = player.Character
	if not character then return false end
	local tool = character:FindFirstChildOfClass("Tool")
	if tool and tool:IsA("Tool") then
		return tool.Name == rodId or tool:GetAttribute("RodId") == rodId
	end
	return false
end

-- HOUSE STYLE HELPERS

local function mainStroke(parent)
	local s = Instance.new("UIStroke")
	s.Name = "MainStroke"
	s.Color = Color3.fromRGB(255, 255, 255)
	s.Thickness = 4
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(200,200,220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120,120,160)),
	})
	g.Rotation = 90
	g.Parent = s
	return s
end

local function buttonGradient(parent)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(180,180,190)),
	})
	g.Rotation = 90
	g.Parent = parent
	return g
end

local function styledButton(name, text, bgColor, parent, size, position, zIndex)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.Position = position or UDim2.new(0, 0, 0, 0)
	btn.BackgroundColor3 = bgColor
	btn.Text = ""
	btn.BorderSizePixel = 0
	btn.ZIndex = zIndex or 2
	btn.Parent = parent
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0.142, 0)
	c.Parent = btn
	buttonGradient(btn)
	local lbl = Instance.new("TextLabel")
	lbl.Name = "ButtonLabel"
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = COLORS.Text
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.ZIndex = (zIndex or 2) + 1
	lbl.Parent = btn
	local tsc = Instance.new("UITextSizeConstraint")
	tsc.MaxTextSize = 16
	tsc.MinTextSize = 8
	tsc.Parent = lbl
	return btn
end

-- CREATE / GET GUI

local function createRodShopGUI()
	local gui = Instance.new("ScreenGui")
	gui.Name = "RodShopGUI"
	gui.ResetOnSpawn = false
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Parent = playerGui

	-- Main Panel (matching EquipmentGUI style)
	local panel = Instance.new("Frame")
	panel.Name = "MainPanel"
	panel.Size = UDim2.new(0.5, 0, 0.8, 0)
	panel.Position = UDim2.new(0.5, 0, 0.5, 0)
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.BackgroundColor3 = COLORS.Background
	panel.BackgroundTransparency = 0.03
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.Parent = gui
	local panelCorner = Instance.new("UICorner")
	panelCorner.CornerRadius = UDim.new(0.0174, 0)
	panelCorner.Parent = panel
	mainStroke(panel)
	local panelArc = Instance.new("UIAspectRatioConstraint")
	panelArc.AspectRatio = 1.111
	panelArc.Parent = panel
	local panelSc = Instance.new("UISizeConstraint")
	panelSc.MinSize = Vector2.new(300, 200)
	panelSc.MaxSize = Vector2.new(1200, 900)
	panelSc.Parent = panel

	-- Header Frame
	local header = Instance.new("Frame")
	header.Name = "HeaderFrame"
	header.Size = UDim2.new(1, 0, 0.08, 0)
	header.BackgroundColor3 = COLORS.Header
	header.BackgroundTransparency = 0.03
	header.BorderSizePixel = 0
	header.Parent = panel
	local headerCorner = Instance.new("UICorner")
	headerCorner.CornerRadius = UDim.new(0.217, 0)
	headerCorner.Parent = header
	local headerBot = Instance.new("Frame")
	headerBot.Name = "HeaderBottom"
	headerBot.Size = UDim2.new(1, 0, 0.5, 0)
	headerBot.Position = UDim2.new(0, 0, 0.5, 0)
	headerBot.BackgroundColor3 = COLORS.Header
	headerBot.BackgroundTransparency = 0.03
	headerBot.BorderSizePixel = 0
	headerBot.Parent = header

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(0.7, 0, 0.8, 0)
	titleLabel.Position = UDim2.new(0.03, 0, 0.1, 0)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "EQUIPMENT SHOP"
	titleLabel.TextColor3 = COLORS.Text
	titleLabel.TextScaled = true
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	titleLabel.Parent = header
	local titleTsc = Instance.new("UITextSizeConstraint")
	titleTsc.MaxTextSize = 22
	titleTsc.MinTextSize = 10
	titleTsc.Parent = titleLabel

	-- Money Display (in header)
	local moneyFrame = Instance.new("Frame")
	moneyFrame.Name = "MoneyDisplayFrame"
	moneyFrame.Size = UDim2.new(0.18, 0, 0.6, 0)
	moneyFrame.Position = UDim2.new(0.72, 0, 0.5, 0)
	moneyFrame.AnchorPoint = Vector2.new(0, 0.5)
	moneyFrame.BackgroundColor3 = COLORS.Background
	moneyFrame.BackgroundTransparency = 0.03
	moneyFrame.BorderSizePixel = 0
	moneyFrame.Parent = header
	local mfCorner = Instance.new("UICorner")
	mfCorner.CornerRadius = UDim.new(0.176, 0)
	mfCorner.Parent = moneyFrame

	local moneyLabel = Instance.new("TextLabel")
	moneyLabel.Name = "MoneyAmountLabel"
	moneyLabel.Size = UDim2.new(1, 0, 1, 0)
	moneyLabel.BackgroundTransparency = 1
	moneyLabel.Text = "$0"
	moneyLabel.TextColor3 = COLORS.Accent
	moneyLabel.TextScaled = true
	moneyLabel.Font = Enum.Font.FredokaOne
	moneyLabel.Parent = moneyFrame
	local mlTsc = Instance.new("UITextSizeConstraint")
	mlTsc.MaxTextSize = 16
	mlTsc.MinTextSize = 8
	mlTsc.Parent = moneyLabel

	-- Close Button (ImageButton with X icon)
	local closeBtn = Instance.new("ImageButton")
	closeBtn.Name = "CloseButton"
	closeBtn.AnchorPoint = Vector2.new(0, 0.5)
	closeBtn.Size = UDim2.new(0.03125, 0, 0.434, 0)
	closeBtn.Position = UDim2.new(0.958, 0, 0.5, 0)
	closeBtn.BackgroundColor3 = COLORS.Cancel
	closeBtn.Image = "rbxassetid://6031094678"
	closeBtn.ScaleType = Enum.ScaleType.Fit
	closeBtn.BorderSizePixel = 0
	closeBtn.Parent = header
	local cbCorner = Instance.new("UICorner")
	cbCorner.CornerRadius = UDim.new(0.267, 0)
	cbCorner.Parent = closeBtn
	buttonGradient(closeBtn)
	local cbStroke = Instance.new("UIStroke")
	cbStroke.Color = Color3.fromRGB(255, 150, 155)
	cbStroke.Thickness = 1.2
	cbStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cbStroke.Parent = closeBtn

	-- Tab Container
	local tabFrame = Instance.new("Frame")
	tabFrame.Name = "TabContainerFrame"
	tabFrame.Size = UDim2.new(0.94, 0, 0.065, 0)
	tabFrame.Position = UDim2.new(0.03, 0, 0.095, 0)
	tabFrame.BackgroundTransparency = 1
	tabFrame.Parent = panel

	local tabLayout = Instance.new("UIListLayout")
	tabLayout.FillDirection = Enum.FillDirection.Horizontal
	tabLayout.Padding = UDim.new(0.02, 0)
	tabLayout.Parent = tabFrame

	-- Rods tab (active by default)
	local rodsTab = Instance.new("TextButton")
	rodsTab.Name = "RodsTabButton"
	rodsTab.Size = UDim2.new(0.49, 0, 1, 0)
	rodsTab.BackgroundColor3 = COLORS.Accent
	rodsTab.BorderSizePixel = 0
	rodsTab.Text = ""
	rodsTab.Parent = tabFrame
	local rtCorner = Instance.new("UICorner")
	rtCorner.CornerRadius = UDim.new(0.142, 0)
	rtCorner.Parent = rodsTab
	buttonGradient(rodsTab)
	local rtStroke = Instance.new("UIStroke")
	rtStroke.Color = Color3.fromRGB(160, 255, 235)
	rtStroke.Thickness = 1.2
	rtStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	rtStroke.Parent = rodsTab
	local rtLabel = Instance.new("TextLabel")
	rtLabel.Name = "ButtonLabel"
	rtLabel.Size = UDim2.new(1, 0, 1, 0)
	rtLabel.BackgroundTransparency = 1
	rtLabel.Text = "RODS"
	rtLabel.TextColor3 = COLORS.Text
	rtLabel.TextScaled = true
	rtLabel.Font = Enum.Font.FredokaOne
	rtLabel.Parent = rodsTab
	local rtTsc = Instance.new("UITextSizeConstraint")
	rtTsc.MaxTextSize = 16
	rtTsc.MinTextSize = 8
	rtTsc.Parent = rtLabel

	-- Floaters tab (inactive)
	local floatersTab = Instance.new("TextButton")
	floatersTab.Name = "FloatersTabButton"
	floatersTab.Size = UDim2.new(0.49, 0, 1, 0)
	floatersTab.BackgroundColor3 = COLORS.Button
	floatersTab.BorderSizePixel = 0
	floatersTab.Text = ""
	floatersTab.Parent = tabFrame
	local ftCorner = Instance.new("UICorner")
	ftCorner.CornerRadius = UDim.new(0.142, 0)
	ftCorner.Parent = floatersTab
	local ftLabel = Instance.new("TextLabel")
	ftLabel.Name = "ButtonLabel"
	ftLabel.Size = UDim2.new(1, 0, 1, 0)
	ftLabel.BackgroundTransparency = 1
	ftLabel.Text = "FLOATERS"
	ftLabel.TextColor3 = COLORS.SubText
	ftLabel.TextScaled = true
	ftLabel.Font = Enum.Font.FredokaOne
	ftLabel.Parent = floatersTab
	local ftTabTsc = Instance.new("UITextSizeConstraint")
	ftTabTsc.MaxTextSize = 16
	ftTabTsc.MinTextSize = 8
	ftTabTsc.Parent = ftLabel

	-- Content Container
	local contentFrame = Instance.new("Frame")
	contentFrame.Name = "ContentContainerFrame"
	contentFrame.Size = UDim2.new(0.94, 0, 0.72, 0)
	contentFrame.Position = UDim2.new(0.03, 0, 0.17, 0)
	contentFrame.BackgroundTransparency = 1
	contentFrame.ClipsDescendants = true
	contentFrame.Parent = panel

	-- Rods Content Panel
	local rodsPanel = Instance.new("Frame")
	rodsPanel.Name = "RodsContentPanel"
	rodsPanel.Size = UDim2.new(1, 0, 1, 0)
	rodsPanel.BackgroundTransparency = 1
	rodsPanel.Visible = true
	rodsPanel.Parent = contentFrame

	local rodsScroll = Instance.new("ScrollingFrame")
	rodsScroll.Name = "RodsScrollFrame"
	rodsScroll.Size = UDim2.new(1, 0, 1, 0)
	rodsScroll.BackgroundTransparency = 1
	rodsScroll.ScrollBarThickness = 5
	rodsScroll.ScrollBarImageColor3 = COLORS.Border
	rodsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	rodsScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	rodsScroll.Parent = rodsPanel

	local rodTemplate = Instance.new("Frame")
	rodTemplate.Name = "RodCardTemplate"
	rodTemplate.Size = UDim2.new(0, 326, 0, 290)
	rodTemplate.BackgroundColor3 = COLORS.PanelLight
	rodTemplate.BackgroundTransparency = 0.60
	rodTemplate.BorderSizePixel = 0
	rodTemplate.Visible = false
	rodTemplate.Parent = rodsScroll

	-- Floaters Content Panel
	local floatersPanel = Instance.new("Frame")
	floatersPanel.Name = "FloatersContentPanel"
	floatersPanel.Size = UDim2.new(1, 0, 1, 0)
	floatersPanel.BackgroundTransparency = 1
	floatersPanel.Visible = false
	floatersPanel.Parent = contentFrame

	local floatersScroll = Instance.new("ScrollingFrame")
	floatersScroll.Name = "FloatersScrollFrame"
	floatersScroll.Size = UDim2.new(1, 0, 1, 0)
	floatersScroll.BackgroundTransparency = 1
	floatersScroll.ScrollBarThickness = 5
	floatersScroll.ScrollBarImageColor3 = COLORS.Border
	floatersScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	floatersScroll.AutomaticCanvasSize = Enum.AutomaticSize.None
	floatersScroll.Parent = floatersPanel

	local floaterTemplate = Instance.new("Frame")
	floaterTemplate.Name = "FloaterCardTemplate"
	floaterTemplate.Size = UDim2.new(0, 326, 0, 290)
	floaterTemplate.BackgroundColor3 = COLORS.PanelLight
	floaterTemplate.BackgroundTransparency = 0.60
	floaterTemplate.BorderSizePixel = 0
	floaterTemplate.Visible = false
	floaterTemplate.Parent = floatersScroll

	-- Floater template children
	Instance.new("UICorner", floaterTemplate).CornerRadius = UDim.new(0, 10)
	local ftStroke = Instance.new("UIStroke")
	ftStroke.Name = "UIStroke"
	ftStroke.Color = COLORS.Border
	ftStroke.Thickness = 1
	ftStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	ftStroke.Parent = floaterTemplate

	local ftThumb = Instance.new("ImageLabel")
	ftThumb.Name = "ThumbnailImage"
	ftThumb.Size = UDim2.new(0.9, 0, 0.40, 0)
	ftThumb.Position = UDim2.new(0.05, 0, 0.02, 0)
	ftThumb.BackgroundColor3 = Color3.fromRGB(7, 11, 20)
	ftThumb.BackgroundTransparency = 0.03
	ftThumb.BorderSizePixel = 0
	ftThumb.ScaleType = Enum.ScaleType.Fit
	ftThumb.Parent = floaterTemplate
	Instance.new("UICorner", ftThumb).CornerRadius = UDim.new(0, 6)

	local ftRarity = Instance.new("TextLabel")
	ftRarity.Name = "RarityLabel"
	ftRarity.Size = UDim2.new(0.94, 0, 0.07, 0)
	ftRarity.Position = UDim2.new(0.03, 0, 0.43, 0)
	ftRarity.BackgroundTransparency = 1
	ftRarity.Font = Enum.Font.FredokaOne
	ftRarity.TextScaled = true
	ftRarity.TextXAlignment = Enum.TextXAlignment.Left
	ftRarity.TextColor3 = Color3.fromRGB(200, 200, 200)
	ftRarity.Parent = floaterTemplate
	local ftRarTsc = Instance.new("UITextSizeConstraint")
	ftRarTsc.MaxTextSize = 12
	ftRarTsc.MinTextSize = 8
	ftRarTsc.Parent = ftRarity

	local ftName = Instance.new("TextLabel")
	ftName.Name = "ItemNameLabel"
	ftName.Size = UDim2.new(0.94, 0, 0.10, 0)
	ftName.Position = UDim2.new(0.03, 0, 0.51, 0)
	ftName.BackgroundTransparency = 1
	ftName.Font = Enum.Font.FredokaOne
	ftName.TextScaled = true
	ftName.TextXAlignment = Enum.TextXAlignment.Left
	ftName.TextColor3 = COLORS.Text
	ftName.Parent = floaterTemplate
	local ftNmTsc = Instance.new("UITextSizeConstraint")
	ftNmTsc.MaxTextSize = 15
	ftNmTsc.MinTextSize = 8
	ftNmTsc.Parent = ftName

	local ftBonus = Instance.new("TextLabel")
	ftBonus.Name = "BonusInfoLabel"
	ftBonus.Size = UDim2.new(0.94, 0, 0.07, 0)
	ftBonus.Position = UDim2.new(0.03, 0, 0.62, 0)
	ftBonus.BackgroundTransparency = 1
	ftBonus.Font = Enum.Font.FredokaOne
	ftBonus.TextScaled = true
	ftBonus.TextXAlignment = Enum.TextXAlignment.Left
	ftBonus.TextColor3 = COLORS.Accent
	ftBonus.Parent = floaterTemplate
	local ftBnTsc = Instance.new("UITextSizeConstraint")
	ftBnTsc.MaxTextSize = 12
	ftBnTsc.MinTextSize = 8
	ftBnTsc.Parent = ftBonus

	local ftPrice = Instance.new("TextLabel")
	ftPrice.Name = "PriceLabel"
	ftPrice.Size = UDim2.new(0.94, 0, 0.07, 0)
	ftPrice.Position = UDim2.new(0.03, 0, 0.70, 0)
	ftPrice.BackgroundTransparency = 1
	ftPrice.Font = Enum.Font.FredokaOne
	ftPrice.TextScaled = true
	ftPrice.TextColor3 = COLORS.Accent
	ftPrice.Parent = floaterTemplate
	local ftPrTsc = Instance.new("UITextSizeConstraint")
	ftPrTsc.MaxTextSize = 13
	ftPrTsc.MinTextSize = 8
	ftPrTsc.Parent = ftPrice

	local ftAction = Instance.new("TextButton")
	ftAction.Name = "ActionButton"
	ftAction.Size = UDim2.new(0.9, 0, 0.12, 0)
	ftAction.Position = UDim2.new(0.05, 0, 0.80, 0)
	ftAction.BackgroundColor3 = COLORS.Accent
	ftAction.BorderSizePixel = 0
	ftAction.Text = ""
	ftAction.AutoButtonColor = false
	ftAction.Parent = floaterTemplate
	Instance.new("UICorner", ftAction).CornerRadius = UDim.new(0, 5)
	buttonGradient(ftAction)
	local ftActStroke = Instance.new("UIStroke")
	ftActStroke.Color = Color3.fromRGB(160, 255, 235)
	ftActStroke.Thickness = 1.2
	ftActStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	ftActStroke.Parent = ftAction
	local ftActLabel = Instance.new("TextLabel")
	ftActLabel.Name = "ButtonLabel"
	ftActLabel.Size = UDim2.new(1, 0, 1, 0)
	ftActLabel.BackgroundTransparency = 1
	ftActLabel.Text = "Buy"
	ftActLabel.TextColor3 = COLORS.Text
	ftActLabel.TextScaled = true
	ftActLabel.Font = Enum.Font.FredokaOne
	ftActLabel.Parent = ftAction
	local ftActTsc = Instance.new("UITextSizeConstraint")
	ftActTsc.MaxTextSize = 14
	ftActTsc.MinTextSize = 8
	ftActTsc.Parent = ftActLabel

	-- Stats Bar
	local statsBar = Instance.new("Frame")
	statsBar.Name = "StatsBar"
	statsBar.Size = UDim2.new(0.94, 0, 0.07, 0)
	statsBar.Position = UDim2.new(0.03, 0, 0.91, 0)
	statsBar.BackgroundColor3 = COLORS.Header
	statsBar.BackgroundTransparency = 0.03
	statsBar.BorderSizePixel = 0
	statsBar.Parent = panel
	local sbCorner = Instance.new("UICorner")
	sbCorner.CornerRadius = UDim.new(0.165, 0)
	sbCorner.Parent = statsBar
	local equippedInfo = Instance.new("TextLabel")
	equippedInfo.Name = "EquippedInfo"
	equippedInfo.Size = UDim2.new(0.94, 0, 0.85, 0)
	equippedInfo.Position = UDim2.new(0.03, 0, 0.075, 0)
	equippedInfo.BackgroundTransparency = 1
	equippedInfo.TextColor3 = COLORS.Text
	equippedInfo.TextScaled = true
	equippedInfo.Font = Enum.Font.FredokaOne
	equippedInfo.TextXAlignment = Enum.TextXAlignment.Left
	equippedInfo.Text = ""
	equippedInfo.Parent = statsBar
	local eiTsc = Instance.new("UITextSizeConstraint")
	eiTsc.MaxTextSize = 14
	eiTsc.MinTextSize = 8
	eiTsc.Parent = equippedInfo

	print("[ROD SHOP CLIENT] Created RodShopGUI programmatically")
	return gui
end

-- Try to find existing GUI first, create if missing
local screenGui = playerGui:FindFirstChild("RodShopGUI")
if not screenGui then
	screenGui = createRodShopGUI()
end

-- Ensure GUI survives respawn
screenGui.ResetOnSpawn = false

-- Main Panel
local mainPanel = screenGui:WaitForChild("MainPanel")

-- Header elements (optional - may not exist in new hierarchy)
local headerFrame = mainPanel:FindFirstChild("HeaderFrame")
local moneyAmountLabel = nil
local closeButton = nil

if headerFrame then
	local moneyDisplayFrame = headerFrame:FindFirstChild("MoneyDisplayFrame")
	if moneyDisplayFrame then
		moneyAmountLabel = moneyDisplayFrame:FindFirstChild("MoneyAmountLabel")
	end
	closeButton = headerFrame:FindFirstChild("CloseButton")
end

-- Tab buttons (optional)
local tabContainerFrame = mainPanel:FindFirstChild("TabContainerFrame")
local rodsTabButton = nil
local floatersTabButton = nil

if tabContainerFrame then
	rodsTabButton = tabContainerFrame:FindFirstChild("RodsTabButton")
	floatersTabButton = tabContainerFrame:FindFirstChild("FloatersTabButton")
end

-- Content Container
local contentContainerFrame = mainPanel:WaitForChild("ContentContainerFrame")

-- Rods Content Panel
local rodsContentPanel = contentContainerFrame:WaitForChild("RodsContentPanel")
local rodsScrollFrame = rodsContentPanel:WaitForChild("RodsScrollFrame")
local rodCardTemplate = rodsScrollFrame:WaitForChild("RodCardTemplate")
local rodsEmptyLabel = rodsScrollFrame:FindFirstChild("RodsEmptyLabel")

-- Floaters Content Panel
local floatersContentPanel = contentContainerFrame:WaitForChild("FloatersContentPanel")
local floatersScrollFrame = floatersContentPanel:WaitForChild("FloatersScrollFrame")
local floaterCardTemplate = floatersScrollFrame:WaitForChild("FloaterCardTemplate")
local floatersEmptyLabel = floatersScrollFrame:FindFirstChild("RodsEmptyLabel") or floatersScrollFrame:FindFirstChild("FloatersEmptyLabel")

-- Hide templates
rodCardTemplate.Visible = false
floaterCardTemplate.Visible = false

-- Store templates in a safe ScreenGui that won't reset on respawn
local templateStorage = Instance.new("ScreenGui")
templateStorage.Name = "RodShopTemplateStorage"
templateStorage.ResetOnSpawn = false
templateStorage.Enabled = false
templateStorage.Parent = playerGui
rodCardTemplate.Parent = templateStorage
floaterCardTemplate.Parent = templateStorage

-- GRID LAYOUT SETUP
local function setupGridLayout(scrollFrame)
	for _, child in ipairs(scrollFrame:GetChildren()) do
		if child:IsA("UIGridLayout") or child:IsA("UIListLayout") then child:Destroy() end
		if child:IsA("UIPadding") then child:Destroy() end
	end
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft   = UDim.new(0.01, 0)
	pad.PaddingRight  = UDim.new(0.01, 0)
	pad.PaddingTop    = UDim.new(0.01, 0)
	pad.PaddingBottom = UDim.new(0.01, 0)
	pad.Parent = scrollFrame

	local grid = Instance.new("UIGridLayout")
	grid.CellSize            = UDim2.new(0.243, 0, 0, 250)
	grid.CellPadding         = UDim2.new(0.008, 0, 0, 8)
	grid.FillDirection       = Enum.FillDirection.Horizontal
	grid.HorizontalAlignment = Enum.HorizontalAlignment.Center
	grid.VerticalAlignment   = Enum.VerticalAlignment.Top
	grid.SortOrder           = Enum.SortOrder.LayoutOrder
	grid.Parent = scrollFrame
	return grid
end

setupGridLayout(rodsScrollFrame)
setupGridLayout(floatersScrollFrame)

print("[ROD SHOP CLIENT] Found all UI elements")

-- Close button handler is set up later via closeShop() to properly track isShopOpen state

-- TAB SWITCHING

local function switchToTab(tabName)
	currentTab = tabName
	
	-- tab button colors (if they exist)
	if rodsTabButton and floatersTabButton then
		if tabName == "Rods" then
			-- Active rods tab
			rodsTabButton.BackgroundColor3 = COLORS.Accent
			local rs = rodsTabButton:FindFirstChildOfClass("UIStroke")
			if not rs then
				rs = Instance.new("UIStroke")
				rs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				rs.Parent = rodsTabButton
			end
			rs.Color = Color3.fromRGB(160, 255, 235)
			rs.Thickness = 1.2
			local rg = rodsTabButton:FindFirstChildOfClass("UIGradient")
			if not rg then buttonGradient(rodsTabButton) end
			local rl = rodsTabButton:FindFirstChild("ButtonLabel")
			if rl then rl.TextColor3 = COLORS.Text end
			-- Inactive floaters tab
			floatersTabButton.BackgroundColor3 = COLORS.Button
			local fs = floatersTabButton:FindFirstChildOfClass("UIStroke")
			if fs then fs:Destroy() end
			local fg = floatersTabButton:FindFirstChildOfClass("UIGradient")
			if fg then fg:Destroy() end
			local fl = floatersTabButton:FindFirstChild("ButtonLabel")
			if fl then fl.TextColor3 = COLORS.SubText end
		else
			-- Active floaters tab
			floatersTabButton.BackgroundColor3 = COLORS.Accent
			local fs = floatersTabButton:FindFirstChildOfClass("UIStroke")
			if not fs then
				fs = Instance.new("UIStroke")
				fs.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
				fs.Parent = floatersTabButton
			end
			fs.Color = Color3.fromRGB(160, 255, 235)
			fs.Thickness = 1.2
			local fg = floatersTabButton:FindFirstChildOfClass("UIGradient")
			if not fg then buttonGradient(floatersTabButton) end
			local fl = floatersTabButton:FindFirstChild("ButtonLabel")
			if fl then fl.TextColor3 = COLORS.Text end
			-- Inactive rods tab
			rodsTabButton.BackgroundColor3 = COLORS.Button
			local rs = rodsTabButton:FindFirstChildOfClass("UIStroke")
			if rs then rs:Destroy() end
			local rg = rodsTabButton:FindFirstChildOfClass("UIGradient")
			if rg then rg:Destroy() end
			local rl = rodsTabButton:FindFirstChild("ButtonLabel")
			if rl then rl.TextColor3 = COLORS.SubText end
		end
	end
	
	-- visibility
	rodsContentPanel.Visible = (tabName == "Rods")
	floatersContentPanel.Visible = (tabName == "Floaters")
	
	updateShopDisplay()
end

if rodsTabButton then
	rodsTabButton.MouseButton1Click:Connect(function()
		switchToTab("Rods")
	end)
end

if floatersTabButton then
	floatersTabButton.MouseButton1Click:Connect(function()
		switchToTab("Floaters")
	end)
end

-- Initialize visibility
rodsContentPanel.Visible = true
floatersContentPanel.Visible = false

-- ITEM CREATION (USING TEMPLATES)

local function createRodItem(rodData, isOwned, isEquipped)
	local isActuallyHeld = isRodHeld(rodData.RodId)
	local rarityColor = getRarityColor(rodData.Rarity)

	-- Card frame (house style)
	local rodCard = Instance.new("Frame")
	rodCard.Name = "RodCard_" .. rodData.RodId
	rodCard.Visible = true
	rodCard.Size = UDim2.new(1, 0, 1, 0)
	rodCard.BackgroundColor3 = COLORS.PanelLight
	rodCard.BackgroundTransparency = 0.60
	rodCard.BorderSizePixel = 0
	rodCard.ClipsDescendants = true
	rodCard.Parent = rodsScrollFrame
	Instance.new("UICorner", rodCard).CornerRadius = UDim.new(0, 10)
	local cardStroke = Instance.new("UIStroke")
	cardStroke.Name = "CardStroke"
	cardStroke.Color = COLORS.Border
	cardStroke.Thickness = 1.0
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	cardStroke.Parent = rodCard

	-- Image Container (house style)
	local imgContainer = Instance.new("Frame")
	imgContainer.Name = "ImageContainer"
	imgContainer.Size = UDim2.new(0.9, 0, 0.45, 0)
	imgContainer.Position = UDim2.new(0.05, 0, 0.02, 0)
	imgContainer.BackgroundColor3 = Color3.fromRGB(7, 11, 20)
	imgContainer.BorderSizePixel = 0
	imgContainer.Parent = rodCard
	Instance.new("UICorner", imgContainer).CornerRadius = UDim.new(0, 6)

	-- 3D Viewport inside ImageContainer
	local vpFrame = Instance.new("ViewportFrame")
	vpFrame.Name = "RodViewport"
	vpFrame.Size = UDim2.new(1, 0, 1, 0)
	vpFrame.BackgroundTransparency = 1
	vpFrame.BorderSizePixel = 0
	vpFrame.ZIndex = 2
	vpFrame.LightColor = Color3.fromRGB(255, 235, 200)
	vpFrame.LightDirection = Vector3.new(-1, -2, -1.5)
	vpFrame.Ambient = Color3.fromRGB(110, 120, 200)
	vpFrame.Parent = imgContainer

	-- 3D Camera for viewport
	local vpCamera = Instance.new("Camera")
	vpCamera.FieldOfView = 45
	vpCamera.Parent = vpFrame
	vpFrame.CurrentCamera = vpCamera

	-- Load rod 3D model
	local modelLoaded = false
	local rodsFolder = ReplicatedStorage:FindFirstChild("FishingRods")
				and ReplicatedStorage.FishingRods:FindFirstChild("Rods")

	if rodsFolder then
		local rodTool = RodShopConfig.FindRodInFolder(rodsFolder, rodData.RodId)
		if rodTool then
			local cloned = rodTool:Clone()
			for _, d in ipairs(cloned:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CastShadow = false
				end
			end
			if cloned:IsA("BasePart") then
				cloned.Anchored = true
				cloned.CanCollide = false
				cloned.CastShadow = false
			end
			cloned.Parent = vpFrame
			modelLoaded = true

			task.defer(function()
				local parts = {}
				for _, d in ipairs(cloned:GetDescendants()) do
					if d:IsA("BasePart") then table.insert(parts, d) end
				end
				if cloned:IsA("BasePart") then table.insert(parts, cloned) end

				if #parts > 0 then
					local mn = Vector3.new(math.huge, math.huge, math.huge)
					local mx = Vector3.new(-math.huge, -math.huge, -math.huge)
					for _, p in ipairs(parts) do
						local pos, sz = p.CFrame.Position, p.Size
						mn = Vector3.new(math.min(mn.X, pos.X-sz.X/2), math.min(mn.Y, pos.Y-sz.Y/2), math.min(mn.Z, pos.Z-sz.Z/2))
						mx = Vector3.new(math.max(mx.X, pos.X+sz.X/2), math.max(mx.Y, pos.Y+sz.Y/2), math.max(mx.Z, pos.Z+sz.Z/2))
					end
					local center = (mn + mx) / 2

					local tiltCF = CFrame.Angles(math.rad(15), math.rad(0), math.rad(-40))
					local pivotCF = CFrame.new(center)
					for _, p in ipairs(parts) do
						local relCF = pivotCF:ToObjectSpace(p.CFrame)
						p.CFrame = pivotCF * tiltCF * relCF
					end

					mn = Vector3.new(math.huge, math.huge, math.huge)
					mx = Vector3.new(-math.huge, -math.huge, -math.huge)
					for _, p in ipairs(parts) do
						local pos, sz = p.CFrame.Position, p.Size
						mn = Vector3.new(math.min(mn.X, pos.X-sz.X/2), math.min(mn.Y, pos.Y-sz.Y/2), math.min(mn.Z, pos.Z-sz.Z/2))
						mx = Vector3.new(math.max(mx.X, pos.X+sz.X/2), math.max(mx.Y, pos.Y+sz.Y/2), math.max(mx.Z, pos.Z+sz.Z/2))
					end
					local newCenter = (mn + mx) / 2
					local sz3 = mx - mn
					local maxDim = math.max(sz3.X, sz3.Y, sz3.Z)
					if maxDim < 0.1 then maxDim = 3 end

					local dist = maxDim * 1.12
					vpCamera.CFrame = CFrame.new(
						newCenter + Vector3.new(0, maxDim * 0.75, dist),
						newCenter
					)
				end
			end)
		end
	end

	if not modelLoaded then
		local fallback = Instance.new("TextLabel")
		fallback.Size = UDim2.new(1, 0, 1, 0)
		fallback.BackgroundTransparency = 1
		fallback.Text = "🎣"
		fallback.TextScaled = true
		fallback.Font = Enum.Font.FredokaOne
		fallback.TextColor3 = rarityColor
		fallback.ZIndex = 3
		fallback.Parent = vpFrame
	end

	-- Equipped / Owned badge overlay (top-right of ImageContainer)
	if isActuallyHeld then
		local eb = Instance.new("Frame")
		eb.Name = "EquippedBadge"
		eb.Size = UDim2.new(0, 0, 0, 20)
		eb.AutomaticSize = Enum.AutomaticSize.X
		eb.Position = UDim2.new(1, -4, 0, 4)
		eb.AnchorPoint = Vector2.new(1, 0)
		eb.BackgroundColor3 = COLORS.Equipped
		eb.BorderSizePixel = 0
		eb.ZIndex = 7
		Instance.new("UICorner", eb).CornerRadius = UDim.new(1, 0)
		local ep = Instance.new("UIPadding", eb)
		ep.PaddingLeft = UDim.new(0, 7)
		ep.PaddingRight = UDim.new(0, 7)
		local el = Instance.new("TextLabel", eb)
		el.Size = UDim2.new(1, 0, 1, 0)
		el.BackgroundTransparency = 1
		el.Text = "✓ EQUIPPED"
		el.TextColor3 = COLORS.Text
		el.Font = Enum.Font.FredokaOne
		el.TextSize = 10
		el.ZIndex = 8
		eb.Parent = imgContainer
	elseif isOwned then
		local ob = Instance.new("Frame")
		ob.Name = "OwnedBadge"
		ob.Size = UDim2.new(0, 0, 0, 20)
		ob.AutomaticSize = Enum.AutomaticSize.X
		ob.Position = UDim2.new(1, -4, 0, 4)
		ob.AnchorPoint = Vector2.new(1, 0)
		ob.BackgroundColor3 = COLORS.Owned
		ob.BorderSizePixel = 0
		ob.ZIndex = 7
		Instance.new("UICorner", ob).CornerRadius = UDim.new(1, 0)
		local op = Instance.new("UIPadding", ob)
		op.PaddingLeft = UDim.new(0, 7)
		op.PaddingRight = UDim.new(0, 7)
		local ol = Instance.new("TextLabel", ob)
		ol.Size = UDim2.new(1, 0, 1, 0)
		ol.BackgroundTransparency = 1
		ol.Text = "OWNED"
		ol.TextColor3 = COLORS.Text
		ol.Font = Enum.Font.FredokaOne
		ol.TextSize = 10
		ol.ZIndex = 8
		ob.Parent = imgContainer
	end

	-- Name Label
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(0.94, 0, 0.09, 0)
	nameLabel.Position = UDim2.new(0.03, 0, 0.46, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Text = rodData.DisplayName
	nameLabel.TextColor3 = COLORS.Text
	nameLabel.TextScaled = true
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.ZIndex = 3
	nameLabel.Parent = rodCard
	local nmTsc = Instance.new("UITextSizeConstraint")
	nmTsc.MaxTextSize = 15
	nmTsc.MinTextSize = 8
	nmTsc.Parent = nameLabel

	-- Rarity Label
	local rarLabel = Instance.new("TextLabel")
	rarLabel.Name = "RarityLabel"
	rarLabel.Size = UDim2.new(0.94, 0, 0.07, 0)
	rarLabel.Position = UDim2.new(0.03, 0, 0.55, 0)
	rarLabel.BackgroundTransparency = 1
	rarLabel.Text = (rodData.Rarity or "Basic"):upper()
	rarLabel.TextColor3 = rarityColor
	rarLabel.TextScaled = true
	rarLabel.Font = Enum.Font.FredokaOne
	rarLabel.TextXAlignment = Enum.TextXAlignment.Left
	rarLabel.ZIndex = 3
	rarLabel.Parent = rodCard
	local rarTsc = Instance.new("UITextSizeConstraint")
	rarTsc.MaxTextSize = 12
	rarTsc.MinTextSize = 8
	rarTsc.Parent = rarLabel

	-- Power Badge (house style)
	local rodPower = rodData.WeightCapacity or rodData.Power or 0
	local formattedCapacity = tostring(rodPower)
	if rodPower >= 1000 then
		formattedCapacity = string.format("%.1f t", rodPower / 1000)
	else
		formattedCapacity = string.format("%.0f kg", rodPower)
	end

	local powerBadge = Instance.new("Frame")
	powerBadge.Name = "PowerBadge"
	powerBadge.Size = UDim2.new(0.9, 0, 0.08, 0)
	powerBadge.Position = UDim2.new(0.05, 0, 0.62, 0)
	powerBadge.BackgroundColor3 = Color3.fromRGB(8, 12, 22)
	powerBadge.BorderSizePixel = 0
	powerBadge.ZIndex = 3
	powerBadge.Parent = rodCard
	Instance.new("UICorner", powerBadge).CornerRadius = UDim.new(0.3, 0)
	local pwrStroke = Instance.new("UIStroke")
	pwrStroke.Name = "PowerStroke"
	pwrStroke.Color = COLORS.Border
	pwrStroke.Thickness = 1
	pwrStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	pwrStroke.Parent = powerBadge
	local pwrLabel = Instance.new("TextLabel")
	pwrLabel.Size = UDim2.new(1, 0, 1, 0)
	pwrLabel.BackgroundTransparency = 1
	pwrLabel.Text = "⚖️ CAPACITY " .. formattedCapacity
	pwrLabel.TextColor3 = COLORS.Text
	pwrLabel.TextScaled = true
	pwrLabel.Font = Enum.Font.FredokaOne
	pwrLabel.ZIndex = 4
	pwrLabel.Parent = powerBadge
	local pwrTsc = Instance.new("UITextSizeConstraint")
	pwrTsc.MaxTextSize = 12
	pwrTsc.MinTextSize = 8
	pwrTsc.Parent = pwrLabel

	-- Luck Badge (below power badge)
	local rodLuck = rodData.LuckBonus or FishingRodConfig.RodLuckByRarity[rodData.Rarity] or 0
	local luckBadge = Instance.new("Frame")
	luckBadge.Name = "LuckBadge"
	luckBadge.Size = UDim2.new(0.9, 0, 0.08, 0)
	luckBadge.Position = UDim2.new(0.05, 0, 0.71, 0)
	luckBadge.BackgroundColor3 = Color3.fromRGB(8, 22, 12)
	luckBadge.BorderSizePixel = 0
	luckBadge.ZIndex = 3
	luckBadge.Parent = rodCard
	Instance.new("UICorner", luckBadge).CornerRadius = UDim.new(0.3, 0)
	local luckStroke = Instance.new("UIStroke")
	luckStroke.Name = "LuckStroke"
	luckStroke.Color = COLORS.Success
	luckStroke.Thickness = 1
	luckStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	luckStroke.Parent = luckBadge
	local luckLabel = Instance.new("TextLabel")
	luckLabel.Size = UDim2.new(1, 0, 1, 0)
	luckLabel.BackgroundTransparency = 1
	luckLabel.Text = "\240\159\141\128 LUCK +" .. rodLuck .. "%"
	luckLabel.TextColor3 = COLORS.Success
	luckLabel.TextScaled = true
	luckLabel.Font = Enum.Font.FredokaOne
	luckLabel.ZIndex = 4
	luckLabel.Parent = luckBadge
	local lkTsc = Instance.new("UITextSizeConstraint")
	lkTsc.MaxTextSize = 12
	lkTsc.MinTextSize = 8
	lkTsc.Parent = luckLabel

	-- Color luck badge by value
	local lkColor = COLORS.Success
	if rodLuck >= 40 then lkColor = COLORS.Mythic
	elseif rodLuck >= 30 then lkColor = COLORS.Legendary
	elseif rodLuck >= 15 then lkColor = COLORS.Epic
	elseif rodLuck >= 8 then lkColor = COLORS.Rare
	end
	luckStroke.Color = lkColor
	luckLabel.TextColor3 = lkColor

	-- Action Button (house style teal with gradient)
	local btnBg  = isActuallyHeld and COLORS.Danger or COLORS.Accent
	local btnTxt = isActuallyHeld and "Unequip" or (isOwned and "Equip" or "Buy Now")
	if isOwned and not isActuallyHeld then
		btnBg = COLORS.Accent
	end

	local actionBtn = Instance.new("TextButton")
	actionBtn.Name = "ActionButton"
	actionBtn.Size = UDim2.new(0.9, 0, 0.12, 0)
	actionBtn.Position = UDim2.new(0.05, 0, 0.81, 0)
	actionBtn.BackgroundColor3 = btnBg
	actionBtn.BorderSizePixel = 0
	actionBtn.Text = ""
	actionBtn.ZIndex = 3
	actionBtn.AutoButtonColor = false
	actionBtn.Parent = rodCard
	Instance.new("UICorner", actionBtn).CornerRadius = UDim.new(0, 5)
	buttonGradient(actionBtn)
	local abStroke = Instance.new("UIStroke")
	abStroke.Color = isActuallyHeld and Color3.fromRGB(255, 150, 155) or Color3.fromRGB(160, 255, 235)
	abStroke.Thickness = 1.2
	abStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	abStroke.Parent = actionBtn
	local abLabel = Instance.new("TextLabel")
	abLabel.Name = "ButtonLabel"
	abLabel.Size = UDim2.new(1, 0, 1, 0)
	abLabel.BackgroundTransparency = 1
	abLabel.Text = btnTxt
	abLabel.TextColor3 = COLORS.Text
	abLabel.TextScaled = true
	abLabel.Font = Enum.Font.FredokaOne
	abLabel.ZIndex = 4
	abLabel.Parent = actionBtn
	local abTsc = Instance.new("UITextSizeConstraint")
	abTsc.MaxTextSize = 14
	abTsc.MinTextSize = 8
	abTsc.Parent = abLabel

	-- Price display below action button or inline
	local priceColor = rodData.IsPremium and COLORS.Premium or COLORS.Accent
	local priceStr
	if rodData.AcquisitionType and rodData.AcquisitionType ~= "Coins" then
		priceStr = "🎁 " .. rodData.AcquisitionType:upper()
	else
		priceStr = rodData.IsPremium and ("💎 R$ " .. rodData.Price) or ("💰 " .. formatMoney(rodData.Price))
	end
	if not isOwned then
		abLabel.Text = priceStr
	end

	actionBtn.MouseEnter:Connect(function()
		TweenService:Create(actionBtn, TweenInfo.new(0.15), {
			BackgroundColor3 = btnBg:Lerp(Color3.fromRGB(255, 255, 255), 0.18)
		}):Play()
	end)
	actionBtn.MouseLeave:Connect(function()
		TweenService:Create(actionBtn, TweenInfo.new(0.15), {BackgroundColor3 = btnBg}):Play()
	end)

	if isOwned then
		actionBtn.MouseButton1Click:Connect(function()
			if isActuallyHeld then
				-- Optimistic local update
				if shopData then
					shopData.EquippedRod = ""
					updateShopDisplay()
				end
				if unequipRodEvent then unequipRodEvent:FireServer() end
			else
				-- Optimistic local update
				if shopData then
					shopData.EquippedRod = rodData.RodId
					updateShopDisplay()
				end
				equipRodEvent:FireServer(rodData.RodId)
			end
		end)
	else
		actionBtn.MouseButton1Click:Connect(function()
			buyRodEvent:FireServer(rodData.RodId)
			task.wait(0.5)
			fetchShopData()
		end)
	end

	return rodCard
end

local function createFloaterItem(floaterData, isOwned, isEquipped)
	local floaterCard = floaterCardTemplate:Clone()
	floaterCard.Name = "FloaterCard_" .. floaterData.FloaterId
	floaterCard.Visible = true
	floaterCard.Parent = floatersScrollFrame
	
	local rarityColor = getRarityColor(floaterData.Rarity)
	
	-- UIStroke color for rarity
	local uiStroke = floaterCard:FindFirstChild("UIStroke")
	if uiStroke then
		uiStroke.Color = rarityColor
	end
	
	-- Thumbnail
	local thumbnailImage = floaterCard:FindFirstChild("ThumbnailImage")
	if thumbnailImage then
		thumbnailImage.Image = floaterData.Thumbnail or ""
	end
	
	-- Rarity Label
	local rarityLabel = floaterCard:FindFirstChild("RarityLabel")
	if rarityLabel then
		rarityLabel.Text = floaterData.Rarity:upper()
		rarityLabel.TextColor3 = rarityColor
	end
	
	-- Item Name
	local itemNameLabel = floaterCard:FindFirstChild("ItemNameLabel")
	if itemNameLabel then
		itemNameLabel.Text = floaterData.DisplayName
	end
	
	-- Bonus Info
	local bonusInfoLabel = floaterCard:FindFirstChild("BonusInfoLabel")
	if bonusInfoLabel then
		bonusInfoLabel.Text = string.format("+%d%% Luck Bonus", floaterData.LuckBonus or 0)
		bonusInfoLabel.TextColor3 = COLORS.Accent
	end
	
	-- Price
	local priceLabel = floaterCard:FindFirstChild("PriceLabel")
	if priceLabel then
		priceLabel.Text = floaterData.IsPremium and ("R$ " .. floaterData.Price) or formatMoney(floaterData.Price)
		priceLabel.TextColor3 = floaterData.IsPremium and COLORS.Premium or COLORS.Success
	end
	
	-- Action Button
	local actionButton = floaterCard:FindFirstChild("ActionButton")
	if actionButton then
		local buttonTextLabel = actionButton:FindFirstChild("ButtonLabel") or actionButton:FindFirstChild("TextLabel") or actionButton
		
		if isEquipped then
			-- Floater cannot be unequipped - show disabled "Equipped" button
			actionButton.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
			actionButton.AutoButtonColor = false
			local abStr = actionButton:FindFirstChildOfClass("UIStroke")
			if abStr then abStr.Color = Color3.fromRGB(100, 100, 105) end
			if buttonTextLabel:IsA("TextLabel") then
				buttonTextLabel.Text = "Equipped"
				buttonTextLabel.TextColor3 = Color3.fromRGB(140, 140, 145)
			elseif actionButton:IsA("TextButton") then
				actionButton.Text = "Equipped"
				actionButton.TextColor3 = Color3.fromRGB(140, 140, 145)
			end
			-- No click handler - button is intentionally disabled
		elseif isOwned then
			actionButton.BackgroundColor3 = COLORS.Accent
			if buttonTextLabel:IsA("TextLabel") then
				buttonTextLabel.Text = "Equip"
			elseif actionButton:IsA("TextButton") then
				actionButton.Text = "Equip"
			end
			
			actionButton.MouseButton1Click:Connect(function()
				-- Optimistic local update
				if shopData then
					shopData.EquippedFloater = floaterData.FloaterId
					updateShopDisplay()
				end
				equipFloaterEvent:FireServer(floaterData.FloaterId)
			end)
		else
			actionButton.BackgroundColor3 = COLORS.Success
			if buttonTextLabel:IsA("TextLabel") then
				buttonTextLabel.Text = "Buy"
			elseif actionButton:IsA("TextButton") then
				actionButton.Text = "Buy"
			end
			
			actionButton.MouseButton1Click:Connect(function()
				buyFloaterEvent:FireServer(floaterData.FloaterId)
				task.wait(0.5)
				fetchShopData()
			end)
		end
	end
	
	-- Handle badge display on thumbnail
	if thumbnailImage then
		local existingBadge = thumbnailImage:FindFirstChild("StatusBadge")
		if existingBadge then existingBadge:Destroy() end
		
		if isEquipped or isOwned or floaterData.IsPremium then
			local badge = Instance.new("Frame")
			badge.Name = "StatusBadge"
			badge.Size = UDim2.new(0.5, 0, 0.2, 0)
			badge.Position = UDim2.new(0.25, 0, 0.05, 0)
			badge.BorderSizePixel = 0
			badge.Parent = thumbnailImage
			
			local badgeCorner = Instance.new("UICorner")
			badgeCorner.CornerRadius = UDim.new(0, 4)
			badgeCorner.Parent = badge
			
			local badgeLabel = Instance.new("TextLabel")
			badgeLabel.Name = "BadgeLabel"
			badgeLabel.Size = UDim2.new(1, 0, 1, 0)
			badgeLabel.BackgroundTransparency = 1
			badgeLabel.Font = Enum.Font.FredokaOne
			badgeLabel.TextSize = 10
			badgeLabel.Parent = badge
			
			if isEquipped then
				badge.BackgroundColor3 = COLORS.Equipped
				badgeLabel.Text = "EQUIPPED"
				badgeLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
			elseif isOwned then
				badge.BackgroundColor3 = COLORS.Owned
				badgeLabel.Text = "OWNED"
				badgeLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			elseif floaterData.IsPremium then
				badge.BackgroundColor3 = COLORS.Premium
				badgeLabel.Text = "PREMIUM"
				badgeLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
			end
		end
	end
	
	return floaterCard
end

-- FUNCTIONS

updateShopDisplay = function()
	if not shopData then return end
	
	-- money display (if it exists)
	if moneyAmountLabel then
		moneyAmountLabel.Text = formatMoney(shopData.Money or 0)
	end
	
	-- Clear existing rod items (except template and layout)
	for _, child in ipairs(rodsScrollFrame:GetChildren()) do
		if child:IsA("Frame") and child.Name:find("RodCard_") then
			child:Destroy()
		end
	end
	
	-- Clear existing floater items (except template and layout)
	for _, child in ipairs(floatersScrollFrame:GetChildren()) do
		if child:IsA("Frame") and child.Name:find("FloaterCard_") then
			child:Destroy()
		end
	end
	
	if currentTab == "Rods" then
		-- Hide empty label if we have items
		if rodsEmptyLabel then
			rodsEmptyLabel.Visible = (#RodShopConfig.Rods == 0)
		end
		
		-- Display rods
		for _, rodData in ipairs(RodShopConfig.Rods) do
			local isOwned = table.find(shopData.OwnedRods or {}, rodData.RodId) ~= nil
			local isEquipped = shopData.EquippedRod == rodData.RodId
			createRodItem(rodData, isOwned, isEquipped)
		end

		-- SCROLL: Tambah extra bottom padding agar item terakhir bisa di-scroll penuh
		task.defer(function()
			local layout = rodsScrollFrame:FindFirstChildOfClass("UIGridLayout") or rodsScrollFrame:FindFirstChildOfClass("UIListLayout")
			if layout then
				local contentSize = layout.AbsoluteContentSize
				local paddingOffset = 80 -- pixel padding ekstra di bawah
				rodsScrollFrame.CanvasSize = UDim2.new(0, 0, 0, contentSize.Y + paddingOffset)
			else
				-- Fallback: hitung manual dari children
				local maxY = 0
				for _, child in ipairs(rodsScrollFrame:GetChildren()) do
					if child:IsA("GuiObject") and child.Visible then
						local bottom = child.AbsolutePosition.Y + child.AbsoluteSize.Y - rodsScrollFrame.AbsolutePosition.Y
						if bottom > maxY then maxY = bottom end
					end
				end
				rodsScrollFrame.CanvasSize = UDim2.new(0, 0, 0, maxY + 80)
			end
		end)
	else
		-- Hide empty label if we have items
		if floatersEmptyLabel then
			floatersEmptyLabel.Visible = (#RodShopConfig.Floaters == 0)
		end
		
		-- Display floaters
		for _, floaterData in ipairs(RodShopConfig.Floaters) do
			local isOwned = table.find(shopData.OwnedFloaters or {}, floaterData.FloaterId) ~= nil
			local isEquipped = shopData.EquippedFloater == floaterData.FloaterId
			createFloaterItem(floaterData, isOwned, isEquipped)
		end

		-- SCROLL: Tambah extra bottom padding agar item terakhir bisa di-scroll penuh
		task.defer(function()
			local layout = floatersScrollFrame:FindFirstChildOfClass("UIGridLayout") or floatersScrollFrame:FindFirstChildOfClass("UIListLayout")
			if layout then
				local contentSize = layout.AbsoluteContentSize
				local paddingOffset = 80
				floatersScrollFrame.CanvasSize = UDim2.new(0, 0, 0, contentSize.Y + paddingOffset)
			else
				local maxY = 0
				for _, child in ipairs(floatersScrollFrame:GetChildren()) do
					if child:IsA("GuiObject") and child.Visible then
						local bottom = child.AbsolutePosition.Y + child.AbsoluteSize.Y - floatersScrollFrame.AbsolutePosition.Y
						if bottom > maxY then maxY = bottom end
					end
				end
				floatersScrollFrame.CanvasSize = UDim2.new(0, 0, 0, maxY + 80)
			end
		end)
	end
end

fetchShopData = function()
	if not getShopDataFunc then return end
	
	local success, data = pcall(function()
		return getShopDataFunc:InvokeServer()
	end)
	
	if success and data then
		shopData = data
		updateShopDisplay()
	end
end

-- SHOP STATE

local isShopOpen = false
local equipmentShopInstance = nil
local equipmentShopPrompt = nil

local function closeShop()
	if not isShopOpen then return end
	isShopOpen = false
	mainPanel.Visible = false
	print("[ROD SHOP] Shop closed")
end

local function openShop()
	if isShopOpen then return end
	isShopOpen = true
	mainPanel.Visible = true
	fetchShopData()
	print("[ROD SHOP] Shop opened")

	-- Track distance to close shop if player moves > 13 studs away from prompt
	task.spawn(function()
		local promptPart = equipmentShopPrompt and equipmentShopPrompt.Parent
		if not promptPart or not promptPart:IsA("BasePart") then
			if equipmentShopInstance then
				if equipmentShopInstance:IsA("Model") then
					promptPart = equipmentShopInstance.PrimaryPart or equipmentShopInstance:FindFirstChildWhichIsA("BasePart", true)
				elseif equipmentShopInstance:IsA("BasePart") then
					promptPart = equipmentShopInstance
				end
			end
		end

		while isShopOpen do
			task.wait(0.1)
			if not isShopOpen then break end

			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and promptPart then
				local distance = (hrp.Position - promptPart.Position).Magnitude
				if distance > 13 then
					closeShop()
					break
				end
			elseif not char or not hrp then
				closeShop()
				break
			end
		end
	end)
end

-- CLOSE BUTTON

-- Find close button if exists (check both header and main panel)
local closeButton = mainPanel:FindFirstChild("CloseButton") or mainPanel:FindFirstChild("CloseBtn")
if closeButton then
	closeButton.MouseButton1Click:Connect(function()
		closeShop()
	end)
end

-- Also check header close button (may be a different element)
if headerFrame then
	local headerCloseBtn = headerFrame:FindFirstChild("CloseButton")
	if headerCloseBtn and headerCloseBtn ~= closeButton then
		headerCloseBtn.MouseButton1Click:Connect(function()
			closeShop()
		end)
	end
end

-- PROXIMITY PROMPT SETUP

local function attachPromptToShop(equipmentShop)
	equipmentShopInstance = equipmentShop
	-- ProximityPrompt must be on a BasePart or Attachment, not a Model.
	-- Resolve the target part: PrimaryPart, or first BasePart descendant.
	local promptParent
	if equipmentShop:IsA("BasePart") then
		promptParent = equipmentShop
	elseif equipmentShop:IsA("Model") then
		promptParent = equipmentShop.PrimaryPart
			or equipmentShop:FindFirstChildWhichIsA("BasePart", true)
	end

	if not promptParent then
		warn("[ROD SHOP CLIENT] EquipmentShop has no BasePart - cannot attach ProximityPrompt!")
		return
	end

	-- Find existing prompt anywhere inside the shop, or create one on the part
	local prompt = equipmentShop:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = "Equipment Shop"
		prompt.ActionText = "Browse Rods & Floaters"
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 15
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptParent
	end
	equipmentShopPrompt = prompt

	-- On LocalScript, Triggered fires with no arguments (only fires for the local player)
	prompt.Triggered:Connect(function()
		if isShopOpen then
			closeShop()
		else
			openShop()
		end
	end)

	print("[ROD SHOP CLIENT] ProximityPrompt attached to", promptParent:GetFullName())
end

local function setupProximityPrompt()
	print("[ROD SHOP CLIENT] Starting robust prompt search...")

	task.spawn(function()
		-- Quick check first: try to find immediately or with short timeout
		local equipmentShop = workspace:FindFirstChild("EquipmentShop", true)
		if equipmentShop then
			attachPromptToShop(equipmentShop)
			return
		end

		-- Not found immediately - listen for it to stream in
		print("[ROD SHOP CLIENT] EquipmentShop not found yet, waiting for stream-in...")
		local conn
		conn = workspace.DescendantAdded:Connect(function(descendant)
			if descendant.Name == "EquipmentShop" then
				conn:Disconnect()
				attachPromptToShop(descendant)
			end
		end)
	end)
end

-- INITIAL STATE

-- Hide main panel initially
mainPanel.Visible = false

-- Initial fetch
task.spawn(function()
	task.wait(1)
	fetchShopData()
end)

-- AUTO-REFRESH ON SERVER EVENTS

-- When player buys something, auto-refresh shop
if shopUpdatedEvent then
	shopUpdatedEvent.OnClientEvent:Connect(function(itemType, itemId)
		print("[ROD SHOP CLIENT] Shop updated! Type:", itemType, "ID:", itemId)
		-- Play transaction sound
		SoundConfig.PlayLocalSound("Transaction")
		fetchShopData()
	end)
end

-- When player equips something, auto-refresh shop
if equipmentChangedEvent then
	equipmentChangedEvent.OnClientEvent:Connect(function(data)
		print("[ROD SHOP CLIENT] Equipment changed!", data.Type)
		if shopData and data then
			if data.Type == "Rod" then
				shopData.EquippedRod = data.EquippedRod or ""
			elseif data.Type == "Floater" then
				shopData.EquippedFloater = data.EquippedFloater
			end
			updateShopDisplay()
		else
			fetchShopData()
		end
	end)
end

-- INITIALIZE PROXIMITY PROMPT

-- CHARACTER LISTENERS

local function setupCharacterListeners(character)
	if not character then return end
	local function onChildChanged()
		if mainPanel.Visible then
			updateShopDisplay()
		end
	end
	character.ChildAdded:Connect(onChildChanged)
	character.ChildRemoved:Connect(onChildChanged)
end

player.CharacterAdded:Connect(setupCharacterListeners)
if player.Character then
	setupCharacterListeners(player.Character)
end

task.spawn(setupProximityPrompt)

print("[ROD SHOP CLIENT] Loaded - Go to EquipmentShop to browse rods & floaters!")
end

function RodShopClientController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[RodShopClientController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function RodShopClientController:KnitStart()
    startUiBlock("RodShopLegacy", runRodShopLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[RODSHOPCLIENTCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function RodShopClientController:Destroy() self._trove:Destroy() end
return RodShopClientController
