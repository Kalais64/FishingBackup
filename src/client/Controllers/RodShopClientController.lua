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
local rodsEmptyLabel = rodsScrollFrame:FindFirstChild("RodsEmptyLabel")

-- Floaters Content Panel
local floatersContentPanel = contentContainerFrame:WaitForChild("FloatersContentPanel")
local floatersScrollFrame = floatersContentPanel:WaitForChild("FloatersScrollFrame")
local floatersEmptyLabel = floatersScrollFrame:FindFirstChild("RodsEmptyLabel") or floatersScrollFrame:FindFirstChild("FloatersEmptyLabel")

-- Retrieve templates from EquipmentGUI
local equipmentGui = playerGui:WaitForChild("EquipmentGUI")
local equipTemplates = equipmentGui:WaitForChild("Templates")
local rodCardTemplate = equipTemplates:WaitForChild("RodCardTemplate")
local floaterCardTemplate = equipTemplates:WaitForChild("FloaterCardTemplate")

-- HORIZONTAL LIST LAYOUT SETUP
local function setupGridLayout(scrollFrame)
	for _, child in ipairs(scrollFrame:GetChildren()) do
		if child:IsA("UIGridLayout") or child:IsA("UIListLayout") then child:Destroy() end
		if child:IsA("UIPadding") then child:Destroy() end
	end

	scrollFrame.ScrollingDirection = Enum.ScrollingDirection.X
	scrollFrame.CanvasSize = UDim2.new(30, 0, 0, 0)
	scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.None
	scrollFrame.ScrollBarThickness = 6
	scrollFrame.ScrollBarImageColor3 = COLORS.Accent
	
	local pad = Instance.new("UIPadding")
	pad.PaddingLeft   = UDim.new(0.001, 0)
	pad.PaddingRight  = UDim.new(0.01, 0)
	pad.PaddingTop    = UDim.new(0.01, 0)
	pad.PaddingBottom = UDim.new(0.03, 0)
	pad.Parent = scrollFrame

	local list = Instance.new("UIListLayout")
	list.FillDirection       = Enum.FillDirection.Horizontal
	list.HorizontalAlignment = Enum.HorizontalAlignment.Left
	list.VerticalAlignment   = Enum.VerticalAlignment.Bottom
	list.VerticalFlex         = Enum.UIFlexAlignment.Fill
	list.SortOrder           = Enum.SortOrder.LayoutOrder
	list.Padding             = UDim.new(0.0005, 0)
	list.Parent = scrollFrame
	return list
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

-- Helper function to find a rod's 3D Model/Tool in any of the game's asset directories
local function findRodTool(rodId)
	local fishingRodsFolder = ReplicatedStorage:FindFirstChild("FishingRods")
	local rodsFolder = fishingRodsFolder and fishingRodsFolder:FindFirstChild("Rods")
	
	-- 1. Try default folder first
	if rodsFolder then
		local rod = RodShopConfig.FindRodInFolder(rodsFolder, rodId)
		if rod then return rod end
	end
	
	-- 2. Try fallback asset folders if not found
	local assetRodFolder = ReplicatedStorage:FindFirstChild("Asset")
		and ReplicatedStorage.Asset:FindFirstChild("Rod_Use")
		and ReplicatedStorage.Asset.Rod_Use:FindFirstChild("Fishing_Rod")
		and ReplicatedStorage.Asset.Rod_Use.Fishing_Rod:FindFirstChild("Rod")
		
	if assetRodFolder then
		-- Try direct match
		local rod = assetRodFolder:FindFirstChild(rodId)
		if rod then return rod end
		
		-- Try name + "Rod" (e.g. Seal -> SealRod)
		rod = assetRodFolder:FindFirstChild(rodId .. "Rod")
		if rod then return rod end
		
		-- Try name + "_FishingRod" (e.g. Candle -> Candle_FishingRod)
		rod = assetRodFolder:FindFirstChild(rodId .. "_FishingRod")
		if rod then return rod end
		
		-- Try display name matches
		local rodConfig = RodShopConfig.GetRodById(rodId)
		if rodConfig and rodConfig.DisplayName then
			rod = assetRodFolder:FindFirstChild(rodConfig.DisplayName)
			if rod then return rod end
			
			rod = assetRodFolder:FindFirstChild(rodConfig.DisplayName .. "Rod")
			if rod then return rod end
			
			rod = assetRodFolder:FindFirstChild(rodConfig.DisplayName .. "_FishingRod")
			if rod then return rod end
		end
	end
	
	return nil
end

-- ITEM CREATION (USING TEMPLATES)

local function createRodItem(rodData, isOwned, isEquipped, index)
	local isActuallyHeld = isRodHeld(rodData.RodId)
	local rarityColor = getRarityColor(rodData.Rarity)

	local rodCard = rodCardTemplate:Clone()
	rodCard.Name = "RodCard_" .. rodData.RodId
	rodCard.Visible = true
	rodCard.LayoutOrder = index or 0
	rodCard.Parent = rodsScrollFrame

	-- Custom rarity colors and styling
	local cardStroke = rodCard:FindFirstChild("CardStroke") or rodCard:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Color = rarityColor
	end

	local imgContainer = rodCard:FindFirstChild("ImageContainer")
	local bottom = rodCard:FindFirstChild("BottomContainer")

	-- Hide 2D thumbnail to display premium 3D ViewportFrame
	local thumbnail = imgContainer and imgContainer:FindFirstChild("Thumbnail")
	if thumbnail then
		thumbnail.Visible = false
	end

	-- Viewport Frame for 3D rod preview
	if imgContainer then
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
		local rodTool = findRodTool(rodData.RodId)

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
			-- Create WorldModel inside ViewportFrame
			local worldModel = Instance.new("WorldModel")
			worldModel.Parent = vpFrame
			cloned.Parent = worldModel
			modelLoaded = true

			task.defer(function()
				local parts = {}
				for _, d in ipairs(cloned:GetDescendants()) do
					if d:IsA("BasePart") then table.insert(parts, d) end
				end
				if cloned:IsA("BasePart") then table.insert(parts, cloned) end

				if #parts > 0 then
					-- First pass: find global center
					local mn = Vector3.new(math.huge, math.huge, math.huge)
					local mx = Vector3.new(-math.huge, -math.huge, -math.huge)
					for _, p in ipairs(parts) do
						local pos, sz = p.CFrame.Position, p.Size
						mn = Vector3.new(math.min(mn.X, pos.X-sz.X/2), math.min(mn.Y, pos.Y-sz.Y/2), math.min(mn.Z, pos.Z-sz.Z/2))
						mx = Vector3.new(math.max(mx.X, pos.X+sz.X/2), math.max(mx.Y, pos.Y+sz.Y/2), math.max(mx.Z, pos.Z+sz.Z/2))
					end
					local center = (mn + mx) / 2

					-- Tilt and reposition all parts relative to the local origin (0, 0, 0)
					local tiltCF = CFrame.Angles(math.rad(15), math.rad(0), math.rad(-40))
					local pivotCF = CFrame.new(center)
					for _, p in ipairs(parts) do
						local relCF = pivotCF:ToObjectSpace(p.CFrame)
						-- Move to origin, apply tilt, then apply original relative offset
						p.CFrame = CFrame.new(0, 0, 0) * tiltCF * relCF
					end

					-- Second pass: find new local center and bounds at the origin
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

					-- Point camera at the centered local model
					local dist = maxDim * 1.15
					vpCamera.CFrame = CFrame.new(
						newCenter + Vector3.new(0, maxDim * 0.15, dist),
						newCenter
					)
				end
			end)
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
	end

	-- Equipped / Owned badge overlay (top-right of ImageContainer)
	local equippedBadge = imgContainer and imgContainer:FindFirstChild("EquippedBadge")
	if equippedBadge then
		if isActuallyHeld then
			equippedBadge.Visible = true
			equippedBadge.Text = "✓ EQUIPPED"
			equippedBadge.BackgroundColor3 = COLORS.Equipped
		elseif isOwned then
			equippedBadge.Visible = true
			equippedBadge.Text = "OWNED"
			equippedBadge.BackgroundColor3 = COLORS.Owned
		else
			equippedBadge.Visible = false
		end
	end

	-- Name Label
	local nameLabel = (imgContainer and imgContainer:FindFirstChild("NameLabel")) or rodCard:FindFirstChild("NameLabel")
	if nameLabel then
		nameLabel.Text = rodData.DisplayName
	end

	-- Rarity Label
	local rarityLabel = (imgContainer and imgContainer:FindFirstChild("RarityLabel")) or rodCard:FindFirstChild("RarityLabel")
	if rarityLabel then
		rarityLabel.Text = (rodData.Rarity or "Basic"):upper()
		rarityLabel.TextColor3 = rarityColor
	end

	-- Power Badge
	local powerBadge = bottom and bottom:FindFirstChild("PowerBadge")
	if powerBadge then
		local powerLabel = powerBadge:FindFirstChild("PowerLabel")
		if powerLabel then
			local rodPower = rodData.WeightCapacity or rodData.Power or 0
			local formattedCapacity = tostring(rodPower)
			if rodPower >= 1000 then
				formattedCapacity = string.format("%.1f t", rodPower / 1000)
			else
				formattedCapacity = string.format("%.0f kg", rodPower)
			end
			powerLabel.Text = "⚖️ CAPACITY " .. formattedCapacity
		end
	end

	-- Luck Badge
	local luckBadge = bottom and (bottom:FindFirstChild("LuckBadge") or bottom:FindFirstChild("LuckyBadge"))
	if luckBadge then
		local luckLabel = luckBadge:FindFirstChild("LuckLabel") or luckBadge:FindFirstChild("LuckyLabel")
		if luckLabel then
			local rodLuck = rodData.LuckBonus or FishingRodConfig.RodLuckByRarity[rodData.Rarity] or 0
			luckLabel.Text = "🍀 LUCK +" .. rodLuck .. "%"

			local lkColor = COLORS.Success
			if rodLuck >= 40 then lkColor = COLORS.Mythic
			elseif rodLuck >= 30 then lkColor = COLORS.Legendary
			elseif rodLuck >= 15 then lkColor = COLORS.Epic
			elseif rodLuck >= 8 then lkColor = COLORS.Rare
			end
			luckLabel.TextColor3 = lkColor
		end
	end

	-- Action Button
	local actionBtn = bottom and bottom:FindFirstChild("ActionButton")
	if actionBtn then
		local abLabel = actionBtn:FindFirstChild("ButtonLabel") or actionBtn:FindFirstChild("TextLabel") or actionBtn
		local btnBg = isActuallyHeld and COLORS.Danger or COLORS.Accent
		local btnTxt = isActuallyHeld and "Unequip" or (isOwned and "Equip" or "Buy Now")

		local priceColor = rodData.IsPremium and COLORS.Premium or COLORS.Accent
		local priceStr
		if rodData.AcquisitionType and rodData.AcquisitionType ~= "Coins" then
			priceStr = "🎁 " .. rodData.AcquisitionType:upper()
		else
			priceStr = rodData.IsPremium and ("💎 R$ " .. rodData.Price) or ("💰 " .. formatMoney(rodData.Price))
		end
		
		if not isOwned then
			btnTxt = priceStr
		end

		actionBtn.BackgroundColor3 = btnBg
		if abLabel:IsA("TextLabel") then
			abLabel.Text = btnTxt
		elseif actionBtn:IsA("TextButton") then
			actionBtn.Text = btnTxt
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
					if shopData then
						shopData.EquippedRod = ""
						updateShopDisplay()
					end
					if unequipRodEvent then unequipRodEvent:FireServer() end
				else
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
	end

	return rodCard
end

local function createFloaterItem(floaterData, isOwned, isEquipped, index)
	local floaterCard = floaterCardTemplate:Clone()
	floaterCard.Name = "FloaterCard_" .. floaterData.FloaterId
	floaterCard.Visible = true
	floaterCard.LayoutOrder = index or 0
	floaterCard.Parent = floatersScrollFrame
	
	local rarityColor = getRarityColor(floaterData.Rarity)
	
	local uiStroke = floaterCard:FindFirstChild("CardStroke") or floaterCard:FindFirstChildOfClass("UIStroke")
	if uiStroke then
		uiStroke.Color = rarityColor
	end
	
	local imgContainer = floaterCard:FindFirstChild("ImageContainer")
	local bottom = floaterCard:FindFirstChild("BottomContainer")

	-- Thumbnail
	local thumbnailImage = imgContainer and (imgContainer:FindFirstChild("Thumbnail") or imgContainer:FindFirstChild("ThumbnailImage"))
	if thumbnailImage then
		thumbnailImage.Image = floaterData.Thumbnail or ""
	end
	
	-- Equipped / Owned badge overlay
	local equippedBadge = imgContainer and imgContainer:FindFirstChild("EquippedBadge")
	if equippedBadge then
		if isEquipped then
			equippedBadge.Visible = true
			equippedBadge.Text = "✓ EQUIPPED"
			equippedBadge.BackgroundColor3 = COLORS.Equipped
		elseif isOwned then
			equippedBadge.Visible = true
			equippedBadge.Text = "OWNED"
			equippedBadge.BackgroundColor3 = COLORS.Owned
		else
			equippedBadge.Visible = false
		end
	end
	
	-- Rarity Label
	local rarityLabel = (imgContainer and imgContainer:FindFirstChild("RarityLabel")) or floaterCard:FindFirstChild("RarityLabel")
	if rarityLabel then
		rarityLabel.Text = floaterData.Rarity:upper()
		rarityLabel.TextColor3 = rarityColor
	end
	
	-- Item Name
	local itemNameLabel = (imgContainer and imgContainer:FindFirstChild("NameLabel")) or floaterCard:FindFirstChild("ItemNameLabel") or floaterCard:FindFirstChild("NameLabel")
	if itemNameLabel then
		itemNameLabel.Text = floaterData.DisplayName
	end
	
	-- Luck Badge
	local luckyBadge = bottom and (bottom:FindFirstChild("LuckyBadge") or bottom:FindFirstChild("LuckBadge") or floaterCard:FindFirstChild("LuckBadge"))
	if luckyBadge then
		local luckLabel = luckyBadge:FindFirstChild("LuckLabel") or luckyBadge:FindFirstChild("LuckyLabel")
		if luckLabel then
			luckLabel.Text = "🍀 LUCK +" .. (floaterData.LuckBonus or 0) .. "%"
			luckLabel.TextColor3 = COLORS.Accent
		end
	end
	
	-- Action Button
	local actionButton = bottom and bottom:FindFirstChild("ActionButton") or floaterCard:FindFirstChild("ActionButton")
	if actionButton then
		local buttonTextLabel = actionButton:FindFirstChild("ButtonLabel") or actionButton:FindFirstChild("TextLabel") or actionButton
		local btnBg = isEquipped and Color3.fromRGB(60, 60, 65) or (isOwned and COLORS.Accent or COLORS.Success)
		local btnTxt = isEquipped and "Equipped" or (isOwned and "Equip" or "Buy")

		-- Price display
		if not isOwned then
			local priceStr = floaterData.IsPremium and ("💎 R$ " .. floaterData.Price) or ("💰 " .. formatMoney(floaterData.Price))
			btnTxt = priceStr
		end

		actionButton.BackgroundColor3 = btnBg
		if buttonTextLabel:IsA("TextLabel") then
			buttonTextLabel.Text = btnTxt
			if isEquipped then
				buttonTextLabel.TextColor3 = Color3.fromRGB(140, 140, 145)
			else
				buttonTextLabel.TextColor3 = COLORS.Text
			end
		elseif actionButton:IsA("TextButton") then
			actionButton.Text = btnTxt
			if isEquipped then
				actionButton.TextColor3 = Color3.fromRGB(140, 140, 145)
			else
				actionButton.TextColor3 = COLORS.Text
			end
		end
		
		if isEquipped then
			-- No click handler - button is intentionally disabled
		elseif isOwned then
			actionButton.MouseButton1Click:Connect(function()
				if shopData then
					shopData.EquippedFloater = floaterData.FloaterId
					updateShopDisplay()
				end
				equipFloaterEvent:FireServer(floaterData.FloaterId)
			end)
		else
			actionButton.MouseButton1Click:Connect(function()
				buyFloaterEvent:FireServer(floaterData.FloaterId)
				task.wait(0.5)
				fetchShopData()
			end)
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
		for idx, rodData in ipairs(RodShopConfig.Rods) do
			local isOwned = table.find(shopData.OwnedRods or {}, rodData.RodId) ~= nil
			local isEquipped = shopData.EquippedRod == rodData.RodId
			createRodItem(rodData, isOwned, isEquipped, idx)
		end
	else
		-- Hide empty label if we have items
		if floatersEmptyLabel then
			floatersEmptyLabel.Visible = (#RodShopConfig.Floaters == 0)
		end
		
		-- Display floaters
		for idx, floaterData in ipairs(RodShopConfig.Floaters) do
			local isOwned = table.find(shopData.OwnedFloaters or {}, floaterData.FloaterId) ~= nil
			local isEquipped = shopData.EquippedFloater == floaterData.FloaterId
			createFloaterItem(floaterData, isOwned, isEquipped, idx)
		end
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
