-- SHOPCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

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

local ShopController = Knit.CreateController({ Name = "ShopController", _trove = Janitor.new() })

local function runShopSystemLegacyUI()
local refreshRodShopData, refreshShopData, updateAurasList, updateGamepassesList, updateMoneyDisplay, updateMoneyPacksList, updateRodsList, updateToolsList

--[[
    SHOP SYSTEM CLIENT - COMPLETE & FINAL FIXED
    Place in StarterPlayerScripts
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local MarketplaceService = game:GetService("MarketplaceService")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Icon = require(ReplicatedStorage:WaitForChild("Icon"))
local ShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ShopConfig"))
local RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))


local remoteFolder = ReplicatedStorage:WaitForChild("ShopRemotes", 15) -- Wait up to 15 seconds
if not remoteFolder then
	warn("[SHOP CLIENT] ShopRemotes folder not found! Server may not be loaded.")
	return
end
local getShopDataEvent = remoteFolder:WaitForChild("GetShopData")
local purchaseItemEvent = remoteFolder:WaitForChild("PurchaseItem")
local purchaseGamepassEvent = remoteFolder:WaitForChild("PurchaseGamepass")
local purchaseMoneyPackEvent = remoteFolder:WaitForChild("PurchaseMoneyPack")
local updatePlayerDataEvent = remoteFolder:WaitForChild("UpdatePlayerData")

-- Rod Shop Remotes
local rodShopRemotes = ReplicatedStorage:WaitForChild("RodShopRemotes", 10)
local getRodShopDataFunc = rodShopRemotes and rodShopRemotes:WaitForChild("GetShopData", 5)
local buyRodRemote = rodShopRemotes and rodShopRemotes:WaitForChild("BuyRod", 5)
local equipRodRemote = rodShopRemotes and rodShopRemotes:WaitForChild("EquipRod", 5)
local shopUpdatedRemote = rodShopRemotes and rodShopRemotes:WaitForChild("ShopUpdated", 5)
local equipmentChangedRemote = rodShopRemotes and rodShopRemotes:WaitForChild("EquipmentChanged", 5)

-- CONSTANTS
local COLORS = {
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
	Danger = Color3.fromRGB(237, 66, 69),
	Premium = Color3.fromRGB(255, 215, 0),
}

-- State - Initialize with empty tables
local currentMoney = 0
local ownedAuras = {}
local ownedTools = {}
local ownedGamepasses = {}
local currentTab = "Auras"
local currentAuraFilter = "All"
local currentToolFilter = "All"
local currentRodFilter = "All"
-- Rod shop state
local ownedRods = {"WoodRod"}
local equippedRod = "WoodRod"

-- HELPER FUNCTIONS
local function createCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	return corner
end

local function createStroke(color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return stroke
end

local function formatMoney(amount)
	if amount >= 1000000 then
		return string.format("$%.1fm", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fk", amount / 1000)
	else
		return "$" .. tostring(amount)
	end
end

local function showNotification(message, color)
	StarterGui:SetCore("SendNotification", {
		Title = "Shop",
		Text = message,
		Duration = 3,
	})
end

local function getUIStroke(parent)
	local stroke = parent:FindFirstChild("UIStroke") or parent:FindFirstChildOfClass("UIStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.Thickness = 2
		stroke.Color = Color3.fromRGB(70, 130, 255) -- Default Accent color
		stroke.Transparency = 1
		stroke.Parent = parent
	end
	return stroke
end

-- CREATE GUI
task.wait(3)
local screenGui = playerGui:WaitForChild("Shop")
local templatesFolder = screenGui:WaitForChild("Templates", 3)
-- local screenGui = Instance.new("ScreenGui")
--screenGui.Name = "ShopGUI"
--screenGui.ResetOnSpawn = false
--screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
--screenGui.Enabled = false
--screenGui.Parent = playerGui

-- Main Panel
local mainPanel = screenGui:WaitForChild("ShopPanel")
-- local mainPanel = Instance.new("Frame")
--mainPanel.Size = UDim2.new(0.45, 0, 0.6, 0)  -- 800/1920, 500/1080
--mainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
--mainPanel.AnchorPoint = Vector2.new(0.5, 0.5)
--mainPanel.BackgroundColor3 = COLORS.Background
--mainPanel.BorderSizePixel = 0
--mainPanel.Visible = false
--mainPanel.Parent = screenGui

--createCorner(15).Parent = mainPanel
--createStroke(COLORS.Border, 2).Parent = mainPanel

-- Header
local header = mainPanel:WaitForChild("Header")
-- local header = Instance.new("Frame")
--header.Size = UDim2.new(1, 0, 0.12, 0)
--header.BackgroundColor3 = COLORS.Panel
--header.BorderSizePixel = 0
--header.Parent = mainPanel

--createCorner(15).Parent = header

-- local headerBottom = Instance.new("Frame")
--headerBottom.Size = UDim2.new(1, 0, 0, 15)
--headerBottom.Position = UDim2.new(0, 0, 1, -15)
--headerBottom.BackgroundColor3 = COLORS.Panel
--headerBottom.BorderSizePixel = 0
--headerBottom.Parent = header

-- local headerTitle = Instance.new("TextLabel")
--headerTitle.Size = UDim2.new(0.25, 0, 1, 0)  -- 200/800
--headerTitle.Position = UDim2.new(0.025, 0, 0, 0)
--headerTitle.BackgroundTransparency = 1
--headerTitle.Font = Enum.Font.GothamBold
--headerTitle.Text = "SHOP"
--headerTitle.TextColor3 = COLORS.Text
--headerTitle.TextSize = 20
--headerTitle.TextXAlignment = Enum.TextXAlignment.Left
--headerTitle.Parent = header

-- Money Display in Header
local moneyFrame = header:WaitForChild("MoneyInfoPanel")
-- local moneyFrame = Instance.new("Frame")
--moneyFrame.Size = UDim2.new(0.25, 0, 0.583, 0)  -- 200/800, 35/60
--moneyFrame.Position = UDim2.new(0.575, 0, 0.5, 0)  -- (800-340)/800
--moneyFrame.AnchorPoint = Vector2.new(0, 0.5)
--moneyFrame.BackgroundColor3 = COLORS.Background
--moneyFrame.BorderSizePixel = 0
--moneyFrame.Parent = header

--createCorner(8).Parent = moneyFrame

-- local moneyIcon = Instance.new("ImageLabel")
--moneyIcon.Size = UDim2.new(0.12, 0, 0.686, 0)  -- 24/200, 24/35
--moneyIcon.Position = UDim2.new(0.95, 0, 0.5, 0)
--moneyIcon.AnchorPoint = Vector2.new(1, 0.5)
--moneyIcon.BackgroundTransparency = 1
--moneyIcon.Image = "rbxassetid://7733964640"
--moneyIcon.ImageColor3 = COLORS.Success
--moneyIcon.Parent = moneyFrame

local moneyLabel = moneyFrame:WaitForChild("TextLabel")
-- local moneyLabel = Instance.new("TextLabel")
--moneyLabel.Size = UDim2.new(0.8, 0, 1, 0)
--moneyLabel.Position = UDim2.new(0.05, 0, 0, 0)
--moneyLabel.BackgroundTransparency = 1
--moneyLabel.Font = Enum.Font.GothamBold
moneyLabel.Text = "$0"
--moneyLabel.TextColor3 = COLORS.Success
--moneyLabel.TextSize = 16
--moneyLabel.TextXAlignment = Enum.TextXAlignment.Left
--moneyLabel.Parent = moneyFrame

-- Add Money Button (Hidden since Premium Shop/Money Packs are disabled)
local addMoneyBtn = header:WaitForChild("AddButton")
addMoneyBtn.Visible = false
-- local addMoneyBtn = Instance.new("TextButton")
--addMoneyBtn.Size = UDim2.new(0.044, 0, 0.583, 0)  -- 35/800, 35/60
--addMoneyBtn.Position = UDim2.new(0.85, 0, 0.5, 0)
--addMoneyBtn.AnchorPoint = Vector2.new(0, 0.5)
--addMoneyBtn.BackgroundColor3 = COLORS.Accent
--addMoneyBtn.BorderSizePixel = 0
--addMoneyBtn.Text = "+"
--addMoneyBtn.Font = Enum.Font.GothamBold
--addMoneyBtn.TextSize = 20
--addMoneyBtn.TextColor3 = COLORS.Text
--addMoneyBtn.Parent = header

--createCorner(8).Parent = addMoneyBtn

-- Close Button
local closeBtn = header:WaitForChild("CloseButton")
-- local closeBtn = Instance.new("TextButton")
--closeBtn.Size = UDim2.new(0.05, 0, 0.667, 0)  -- 40/800, 40/60
--closeBtn.Position = UDim2.new(0.9875, 0, 0.5, 0)
--closeBtn.AnchorPoint = Vector2.new(1, 0.5)
--closeBtn.BackgroundColor3 = COLORS.Button
--closeBtn.BorderSizePixel = 0
-- closeBtn.Text = "X"
--closeBtn.Font = Enum.Font.GothamBold
--closeBtn.TextSize = 20
--closeBtn.TextColor3 = COLORS.Text
--closeBtn.Parent = header

--createCorner(10).Parent = closeBtn

-- Tab Frame
local tabFrame = mainPanel:WaitForChild("Category")
local tabPanels = mainPanel:WaitForChild("Panel")

-- local tabFrame = Instance.new("Frame")
--tabFrame.Size = UDim2.new(0.9625, 0, 0.08, 0)  -- (800-30)/800, 40/500
--tabFrame.Position = UDim2.new(0.019, 0, 0.14, 0)  -- 15/800, 70/500
--tabFrame.BackgroundTransparency = 1
--tabFrame.Parent = mainPanel

-- local tabLayout = Instance.new("UIListLayout")
--tabLayout.FillDirection = Enum.FillDirection.Horizontal
--tabLayout.Padding = UDim.new(0, 8)
--tabLayout.SortOrder = Enum.SortOrder.LayoutOrder
--tabLayout.Parent = tabFrame

-- Content Frame
-- local contentFrame = Instance.new("Frame")
--contentFrame.Size = UDim2.new(0.9625, 0, 0.76, 0)  -- (500-130)/500
--contentFrame.Position = UDim2.new(0.019, 0, 0.24, 0)  -- 120/500
--contentFrame.BackgroundTransparency = 1
--contentFrame.Parent = mainPanel
-- TAB CREATION
local tabs = {}

local function detectTab(tabName, order)
	local tab = tabFrame:WaitForChild(tabName.."Button")
	local stroke = getUIStroke(tab)
	stroke.Transparency = tabName == "Auras" and 0 or 1
	-- local tab = Instance.new("TextButton")
	--tab.Size = UDim2.new(0, 0, 1, 0)
	--tab.BackgroundColor3 = tabName == "Auras" and COLORS.Accent or COLORS.Button
	--tab.BorderSizePixel = 0
	--tab.Font = Enum.Font.GothamBold
	--tab.Text = tabName
	--tab.TextColor3 = COLORS.Text
	--tab.TextSize = 14
	--tab.AutoButtonColor = false
	--tab.LayoutOrder = order
	--tab.Parent = tabFrame

	--createCorner(8).Parent = tab

	-- Auto size
	--tab.Size = UDim2.new(0, textSize.X + 30, 1, 0)

	-- Content container
	local content = tabPanels:WaitForChild(tabName .. "Panel")
	-- local content = Instance.new("Frame")
	--content.Name = tabName .. "Content"
	--content.Size = UDim2.new(1, 0, 1, 0)
	--content.BackgroundTransparency = 1
	--content.Visible = tabName == "Auras"
	--content.Parent = contentFrame

	tabs[tabName] = {Button = tab, Content = content, Stroke = stroke}

	tab.MouseButton1Click:Connect(function()
		-- Hide all tabs
		for _, tabData in pairs(tabs) do
			tabData.Content.Visible = false
			--tabData.Button.BackgroundColor3 = COLORS.Button
			tabData.Stroke.Transparency = 1
		end

		-- Show selected tab
		content.Visible = true
		--tab.BackgroundColor3 = COLORS.Accent
		stroke.Transparency = 0
		currentTab = tabName
	end)

	return content
end

-- Create tabs
local aurasContent = detectTab("Auras", 1)
local toolsContent = detectTab("Tools", 2)
local gamepassesContent = detectTab("Gamepasses", 3)
local moneyContent = detectTab("Money", 4)

-- Hide premium tabs (Gamepasses & Money Packs are deprecated)
if tabs["Gamepasses"] and tabs["Gamepasses"].Button then
	tabs["Gamepasses"].Button.Visible = false
end
if tabs["Money"] and tabs["Money"].Button then
	tabs["Money"].Button.Visible = false
end

-- RODS TAB
local rodTabBtn = tabFrame:WaitForChild("RodsButton")
local rodTabStroke = getUIStroke(rodTabBtn)
local rodsContent = tabPanels:WaitForChild("RodsPanel")
tabs["Rods"] = {Button = rodTabBtn, Content = rodsContent, Stroke = rodTabStroke}

rodTabBtn.MouseButton1Click:Connect(function()
	for _, tabData in pairs(tabs) do
		tabData.Content.Visible = false
		tabData.Stroke.Transparency = 1
	end
	rodsContent.Visible = true
	rodTabStroke.Transparency = 0
	currentTab = "Rods"
	updateRodsList()
end)

local rodFilterFrame = rodsContent:WaitForChild("RodFilterFrame")

local ROD_RARITY_FILTERS = {"All", "Basic", "Advance", "Epic", "Legend", "Mythic"}
local rodFilterButtons = {}

local rarityBtnColors = {
	All    = Color3.fromRGB(70, 130, 255),
	Basic  = Color3.fromRGB(200, 200, 200),
	Advance= Color3.fromRGB(100, 220, 100),
	Epic   = Color3.fromRGB(180, 80, 255),
	Legend = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100),
}

for _, filterName in ipairs(ROD_RARITY_FILTERS) do
    local fBtn = rodFilterFrame:WaitForChild(filterName .. "FilterBtn")
	local fStroke = getUIStroke(fBtn)
	rodFilterButtons[filterName] = {Btn = fBtn, Stroke = fStroke}

	local capturedFilter = filterName
	fBtn.MouseButton1Click:Connect(function()
		currentRodFilter = capturedFilter
		for rn, rd in pairs(rodFilterButtons) do
			rd.Btn.BackgroundColor3 = COLORS.Button
			rd.Stroke.Transparency = 1
		end
		fBtn.BackgroundColor3 = rarityBtnColors[capturedFilter] or COLORS.Accent
		fStroke.Transparency = 0
		updateRodsList()
	end)
end

-- Rod Scrolling Frame
local rodsScroll = rodsContent:WaitForChild("RodsScroll")
local rodsEmptyLabel = rodsScroll:WaitForChild("RodsEmpty")

-- AURAS TAB
-- Filter Frame
local auraFilterFrame = aurasContent:WaitForChild("SubCategoryPanel")
-- local auraFilterFrame = Instance.new("Frame")
--auraFilterFrame.Size = UDim2.new(1, 0, 0.092, 0)
--auraFilterFrame.BackgroundTransparency = 1
--auraFilterFrame.Parent = aurasContent

-- local auraFilterLayout = Instance.new("UIListLayout")
--auraFilterLayout.FillDirection = Enum.FillDirection.Horizontal
--auraFilterLayout.Padding = UDim.new(0, 8)
--auraFilterLayout.Parent = auraFilterFrame

local function detectFilterBtn(text, filter)
	local btn = auraFilterFrame:WaitForChild(filter .. "Button")
	local stroke = getUIStroke(btn)
	-- local btn = Instance.new("TextButton")
	--btn.Size = UDim2.new(0.117, 0, 1, 0)  -- 90/770 (content width)
	--btn.BackgroundColor3 = filter == "All" and COLORS.Accent or COLORS.Button
	--btn.BorderSizePixel = 0
	--btn.Font = Enum.Font.GothamBold
	--btn.Text = text
	--btn.TextColor3 = COLORS.Text
	--btn.TextSize = 13
	--btn.AutoButtonColor = false
	--btn.Parent = auraFilterFrame
	stroke.Transparency = filter == "All" and 0 or 1

	--createCorner(6).Parent = btn

	btn.MouseButton1Click:Connect(function()
		currentAuraFilter = filter
		for _, child in ipairs(auraFilterFrame:GetChildren()) do
			if child:IsA("TextButton") then
				--child.BackgroundColor3 = COLORS.Button
				child:FindFirstChild("UIStroke").Transparency = 1
			end
		end
		--btn.BackgroundColor3 = COLORS.Accent
		stroke.Transparency = 0
		updateAurasList()
	end)

	return btn
end

detectFilterBtn("All", "All")
local premiumAuraBtn = detectFilterBtn("Premium", "Premium")
local freeAuraBtn = detectFilterBtn("Free", "Free")
premiumAuraBtn.Visible = false
freeAuraBtn.Visible = false

-- Auras Scroll
local aurasScroll = aurasContent:WaitForChild("AuraList")
local aurasSlot = templatesFolder and templatesFolder:FindFirstChild("ShopCard") or aurasScroll:WaitForChild("ShopCard", 3)
if aurasSlot then
	aurasSlot.Parent = playerGui
end
for _, child in ipairs(aurasScroll:GetChildren()) do
	if child:IsA("GuiObject") and child ~= aurasSlot then
		child:Destroy()
	end
end
-- local aurasScroll = Instance.new("ScrollingFrame")
--aurasScroll.Size = UDim2.new(1, 0, 0.882, 0)  -- (380-45)/380
--aurasScroll.Position = UDim2.new(0, 0, 0.118, 0)
--aurasScroll.BackgroundTransparency = 1
--aurasScroll.BorderSizePixel = 0
--aurasScroll.ScrollBarThickness = 4
--aurasScroll.ScrollBarImageColor3 = COLORS.Border
--aurasScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
--aurasScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
--aurasScroll.Parent = aurasContent

-- local aurasGrid = Instance.new("UIGridLayout")
--aurasGrid.CellSize = UDim2.new(0.312, 0, 0.737, 0)  -- 240/770, 280/380
--aurasGrid.CellPadding = UDim2.new(0.013, 0, 0.026, 0)  -- 10/770, 10/380
--aurasGrid.SortOrder = Enum.SortOrder.LayoutOrder
--aurasGrid.Parent = aurasScroll

local aurasEmptyLabel = aurasContent:WaitForChild("EmptyLabel")
-- local aurasEmptyLabel = Instance.new("TextLabel")
--aurasEmptyLabel.Size = UDim2.new(1, 0, 0, 100)
--aurasEmptyLabel.BackgroundTransparency = 1
--aurasEmptyLabel.Font = Enum.Font.Gotham
--aurasEmptyLabel.Text = "Kamu sudah membeli semua aura, Terimakasih"
--aurasEmptyLabel.TextColor3 = COLORS.TextSecondary
--aurasEmptyLabel.TextSize = 14
--aurasEmptyLabel.Visible = false
--aurasEmptyLabel.Parent = aurasScroll

-- TOOLS TAB
-- Filter Frame
local toolFilterFrame = toolsContent:WaitForChild("SubCategoryPanel")
-- local toolFilterFrame = Instance.new("Frame")
--toolFilterFrame.Size = UDim2.new(1, 0, 0.092, 0)
--toolFilterFrame.BackgroundTransparency = 1
--toolFilterFrame.Parent = toolsContent

-- local toolFilterLayout = Instance.new("UIListLayout")
--toolFilterLayout.FillDirection = Enum.FillDirection.Horizontal
--toolFilterLayout.Padding = UDim.new(0, 8)
--toolFilterLayout.Parent = toolFilterFrame

local function detectToolFilterBtn(text, filter)
	local btn = toolFilterFrame:WaitForChild(filter .. "Button")
	local stroke = getUIStroke(btn)
	stroke.Transparency = filter == "All" and 0 or 1
	-- local btn = Instance.new("TextButton")
	--btn.Size = UDim2.new(0.117, 0, 1, 0)
	--btn.BackgroundColor3 = filter == "All" and COLORS.Accent or COLORS.Button
	--btn.BorderSizePixel = 0
	--btn.Font = Enum.Font.GothamBold
	--btn.Text = text
	--btn.TextColor3 = COLORS.Text
	--btn.TextSize = 13
	--btn.AutoButtonColor = false
	--btn.Parent = toolFilterFrame

	--createCorner(6).Parent = btn

	btn.MouseButton1Click:Connect(function()
		currentToolFilter = filter
		for _, child in ipairs(toolFilterFrame:GetChildren()) do
			if child:IsA("TextButton") then
				--child.BackgroundColor3 = COLORS.Button
				child:FindFirstChild("UIStroke").Transparency = 1
			end
		end
		--btn.BackgroundColor3 = COLORS.Accent
		stroke.Transparency = 0
		updateToolsList()
	end)

	return btn
end

detectToolFilterBtn("All", "All")
local premiumToolBtn = detectToolFilterBtn("Premium", "Premium")
local freeToolBtn = detectToolFilterBtn("Free", "Free")
premiumToolBtn.Visible = false
freeToolBtn.Visible = false

-- Tools Scroll
local toolsScroll = toolsContent:WaitForChild("ToolList")
local toolSlot = templatesFolder and templatesFolder:FindFirstChild("ShopCard") or toolsScroll:WaitForChild("ShopCard", 3)
if toolSlot then
	toolSlot.Parent = playerGui
end
for _, child in ipairs(toolsScroll:GetChildren()) do
	if child:IsA("GuiObject") and child ~= toolSlot then
		child:Destroy()
	end
end
-- local toolsScroll = Instance.new("ScrollingFrame")
--toolsScroll.Size = UDim2.new(1, 0, 0.882, 0)
--toolsScroll.Position = UDim2.new(0, 0, 0.118, 0)
--toolsScroll.BackgroundTransparency = 1
--toolsScroll.BorderSizePixel = 0
--toolsScroll.ScrollBarThickness = 4
--toolsScroll.ScrollBarImageColor3 = COLORS.Border
--toolsScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
--toolsScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
--toolsScroll.Parent = toolsContent

-- local toolsGrid = Instance.new("UIGridLayout")
--toolsGrid.CellSize = UDim2.new(0.312, 0, 0.737, 0)
--toolsGrid.CellPadding = UDim2.new(0.013, 0, 0.026, 0)
--toolsGrid.SortOrder = Enum.SortOrder.LayoutOrder
--toolsGrid.Parent = toolsScroll

local toolsEmptyLabel = toolsContent:WaitForChild("EmptyLabel")
-- local toolsEmptyLabel = Instance.new("TextLabel")
--toolsEmptyLabel.Size = UDim2.new(1, 0, 0, 100)
--toolsEmptyLabel.BackgroundTransparency = 1
--toolsEmptyLabel.Font = Enum.Font.Gotham
--toolsEmptyLabel.Text = "Kamu sudah membeli semua tools, Terimakasih"
--toolsEmptyLabel.TextColor3 = COLORS.TextSecondary
--toolsEmptyLabel.TextSize = 14
--toolsEmptyLabel.Visible = false
--toolsEmptyLabel.Parent = toolsScroll

-- GAMEPASSES TAB
local gamepassScroll = gamepassesContent:WaitForChild("GamepassList")
local gamepassSlot = templatesFolder and templatesFolder:FindFirstChild("ShopCard") or gamepassScroll:WaitForChild("ShopCard", 3)
if gamepassSlot then
	gamepassSlot.Parent = playerGui
end
for _, child in ipairs(gamepassScroll:GetChildren()) do
	if child:IsA("GuiObject") and child ~= gamepassSlot then
		child:Destroy()
	end
end
-- local gamepassScroll = Instance.new("ScrollingFrame")
--gamepassScroll.Size = UDim2.new(1, 0, 1, 0)
--gamepassScroll.BackgroundTransparency = 1
--gamepassScroll.BorderSizePixel = 0
--gamepassScroll.ScrollBarThickness = 6
--gamepassScroll.ScrollBarImageColor3 = COLORS.Border
--gamepassScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
--gamepassScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
--gamepassScroll.ScrollingDirection = Enum.ScrollingDirection.X
--gamepassScroll.Parent = gamepassesContent

-- local gamepassLayout = Instance.new("UIListLayout")
--gamepassLayout.Padding = UDim.new(0, 10)
--gamepassLayout.FillDirection = Enum.FillDirection.Horizontal
--gamepassLayout.SortOrder = Enum.SortOrder.LayoutOrder
--gamepassLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
--gamepassLayout.VerticalAlignment = Enum.VerticalAlignment.Top
--gamepassLayout.Parent = gamepassScroll

-- local gamepassPadding = Instance.new("UIPadding")
--gamepassPadding.PaddingLeft = UDim.new(0, 5)
--gamepassPadding.PaddingRight = UDim.new(0, 5)
--gamepassPadding.PaddingTop = UDim.new(0, 5)
--gamepassPadding.Parent = gamepassScroll

local gamepassEmptyLabel = gamepassesContent:WaitForChild("EmptyLabel")
-- local gamepassEmptyLabel = Instance.new("TextLabel")
--gamepassEmptyLabel.Size = UDim2.new(1, 0, 0, 100)
--gamepassEmptyLabel.BackgroundTransparency = 1
--gamepassEmptyLabel.Font = Enum.Font.Gotham
--gamepassEmptyLabel.Text = "Kamu sudah membeli semua gamepass, Terimakasih"
--gamepassEmptyLabel.TextColor3 = COLORS.TextSecondary
--gamepassEmptyLabel.TextSize = 14
--gamepassEmptyLabel.Visible = false
--gamepassEmptyLabel.Parent = gamepassScroll

-- MONEY TAB
local moneyScroll = moneyContent:WaitForChild("MoneysList")
local moneySlot = templatesFolder and templatesFolder:FindFirstChild("ShopCard") or moneyScroll:WaitForChild("ShopCard", 3)
if moneySlot then
	moneySlot.Parent = playerGui
end
for _, child in ipairs(moneyScroll:GetChildren()) do
	if child:IsA("GuiObject") and child ~= moneySlot then
		child:Destroy()
	end
end
-- local moneyScroll = Instance.new("ScrollingFrame")
--moneyScroll.Size = UDim2.new(1, 0, 1, 0)
--moneyScroll.BackgroundTransparency = 1
--moneyScroll.BorderSizePixel = 0
--moneyScroll.ScrollBarThickness = 6
--moneyScroll.ScrollBarImageColor3 = COLORS.Border
--moneyScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
--moneyScroll.AutomaticCanvasSize = Enum.AutomaticSize.X
--moneyScroll.ScrollingDirection = Enum.ScrollingDirection.X
--moneyScroll.Parent = moneyContent

-- local moneyLayout = Instance.new("UIListLayout")
--moneyLayout.Padding = UDim.new(0, 10)
--moneyLayout.FillDirection = Enum.FillDirection.Horizontal
--moneyLayout.SortOrder = Enum.SortOrder.LayoutOrder
--moneyLayout.HorizontalAlignment = Enum.HorizontalAlignment.Left
--moneyLayout.VerticalAlignment = Enum.VerticalAlignment.Top
--moneyLayout.Parent = moneyScroll

-- local moneyPadding = Instance.new("UIPadding")
--moneyPadding.PaddingLeft = UDim.new(0, 5)
--moneyPadding.PaddingRight = UDim.new(0, 5)
--moneyPadding.PaddingTop = UDim.new(0, 5)
--moneyPadding.Parent = moneyScroll

-- ITEM CREATION FUNCTIONS

if not aurasSlot and templatesFolder then
	aurasSlot = templatesFolder:WaitForChild("ShopCard", 3)
end

local function createAuraItem(auraData)
	local frame = aurasSlot:Clone()
	frame.Visible = true
	frame.Parent = aurasScroll
	
	local premiumColor = Color3.fromHex("#2fff00")
	local normalColor = Color3.fromHex("#ffe100")
	local premiumStroke = Color3.fromHex("#a5a500")
	local normalStroke = Color3.fromHex("#4d565b")
	local premiumButton =Color3.fromHex("#e2d21f")
	local normalButton = Color3.fromHex("#c5d4e2")

	frame:FindFirstChild("UIStroke").Color = auraData.IsPremium and premiumStroke or normalStroke
	local thumbnailFrame = frame:FindFirstChild("ThumbnailFrame")
	local premiumLabel = thumbnailFrame:FindFirstChild("PremiumLabel")
	premiumLabel.Visible = auraData.IsPremium
	
	frame:FindFirstChild("BuyButton").BackgroundColor3 = auraData.IsPremium and premiumButton or normalButton
	frame:FindFirstChild("ProductPrice").TextColor3 = auraData.IsPremium and premiumColor or normalColor

	frame:FindFirstChild("ProductPrice").Text = auraData.IsPremium and ("" .. auraData.Price) or formatMoney(auraData.Price)
	frame:FindFirstChild("ProductTitle").Text = auraData.Title
	thumbnailFrame:FindFirstChild("Thumbnail").Image = auraData.Thumbnail
	
	frame:FindFirstChild("BuyButton").MouseButton1Click:Connect(function()
		if auraData.IsPremium then
			-- Premium purchase with Robux
			if not auraData.ProductId or auraData.ProductId == 0 then
				showNotification("Product ID not set!", COLORS.Danger)
			else
				purchaseItemEvent:FireServer("Aura", auraData.AuraId, auraData.Price, true, auraData.ProductId)
			end
		else
			-- In-game money purchase
			if currentMoney >= auraData.Price then
				purchaseItemEvent:FireServer("Aura", auraData.AuraId, auraData.Price, false, nil)
				showNotification("Purchased: " .. auraData.Title, COLORS.Success)
			else
				showNotification("Not enough money!", COLORS.Danger)
			end
		end
	end)

	return frame
end

local function createToolItem(toolData)
	local frame = aurasSlot:Clone()
	frame.Visible = true
	frame.Parent = toolsScroll
	
	local premiumColor = Color3.fromHex("#2fff00")
	local normalColor = Color3.fromHex("#ffe100")
	local premiumStroke = Color3.fromHex("#a5a500")
	local normalStroke = Color3.fromHex("#4d565b")
	local premiumButton =Color3.fromHex("#e2d21f")
	local normalButton = Color3.fromHex("#c5d4e2")

	frame:FindFirstChild("UIStroke").Color = toolData.IsPremium and premiumStroke or normalStroke
	local thumbnailFrame = frame:FindFirstChild("ThumbnailFrame")
	local premiumLabel = thumbnailFrame:FindFirstChild("PremiumLabel")
	premiumLabel.Visible = toolData.IsPremium
	
	frame:FindFirstChild("BuyButton").BackgroundColor3 = toolData.IsPremium and premiumButton or normalButton
	frame:FindFirstChild("ProductPrice").TextColor3 = toolData.IsPremium and premiumColor or normalColor

	frame:FindFirstChild("ProductPrice").Text = toolData.IsPremium and ("" .. toolData.Price) or formatMoney(toolData.Price)
	frame:FindFirstChild("ProductTitle").Text = toolData.Title
	thumbnailFrame:FindFirstChild("Thumbnail").Image = toolData.Thumbnail
	
	frame:FindFirstChild("BuyButton").MouseButton1Click:Connect(function()
		if toolData.IsPremium then
			-- Premium purchase with Robux
			if not toolData.ProductId or toolData.ProductId == 0 then
				showNotification("Product ID not set!", COLORS.Danger)
			else
				purchaseItemEvent:FireServer("Tool", toolData.ToolId, toolData.Price, true, toolData.ProductId)
			end
		else
			-- In-game money purchase
			if currentMoney >= toolData.Price then
				purchaseItemEvent:FireServer("Tool", toolData.ToolId, toolData.Price, false, nil)
				showNotification("Purchased: " .. toolData.Title, COLORS.Success)
			else
				showNotification("Not enough money!", COLORS.Danger)
			end
		end
	end)

	return frame
end

local function createGamepassItem(gamepassData)
	local frame = gamepassSlot:Clone()
	frame.Visible = true
	
	-- local frame = Instance.new("Frame")
	--frame.Size = UDim2.new(0.455, 0, 1, 0) -- Kurangi height dari 450 ke 380
	--frame.BackgroundColor3 = COLORS.Panel
	--frame.BorderSizePixel = 0
	frame.Parent = gamepassScroll

	--createCorner(10).Parent = frame
	
	frame:FindFirstChild("ThumbnailFrame"):FindFirstChild("Thumbnail").Image = gamepassData.Thumbnail
	-- Thumbnail
	-- local thumbnail = Instance.new("ImageLabel")
	--thumbnail.Size = UDim2.new(0.943, 0, 0.421, 0)
	--thumbnail.Position = UDim2.new(0.029, 0, 0.026, 0)
	--thumbnail.BackgroundColor3 = COLORS.Button
	--thumbnail.BorderSizePixel = 0
	--thumbnail.Image = gamepassData.Thumbnail
	--thumbnail.Parent = frame

	--createCorner(8).Parent = thumbnail

	-- Title
	-- local titleLabel = Instance.new("TextLabel")
	--titleLabel.Size = UDim2.new(0.943, 0, 0.079, 0)
	--titleLabel.Position = UDim2.new(0.029, 0, 0.474, 0)-- Sesuaikan posisi
	--titleLabel.BackgroundTransparency = 1
	--titleLabel.Font = Enum.Font.GothamBold
	--titleLabel.Text = gamepassData.Name
	--titleLabel.TextColor3 = COLORS.Text
	--titleLabel.TextSize = 18
	--titleLabel.TextXAlignment = Enum.TextXAlignment.Left
	--titleLabel.Parent = frame
	
	frame:FindFirstChild("ProductTitle").Text = gamepassData.Name
	frame:FindFirstChild("ProductDescription").Text = gamepassData.Description or ""

	-- Description
	-- local descLabel = Instance.new("TextLabel")
	--descLabel.Size = UDim2.new(0.943, 0, 0.132, 0)
	--descLabel.Position = UDim2.new(0.029, 0, 0.566, 0)
	--descLabel.BackgroundTransparency = 1
	--descLabel.Font = Enum.Font.Gotham
	--descLabel.Text = gamepassData.Description or ""
	--descLabel.TextColor3 = COLORS.TextSecondary
	--descLabel.TextSize = 12
	--descLabel.TextWrapped = true
	--descLabel.TextXAlignment = Enum.TextXAlignment.Left
	--descLabel.TextYAlignment = Enum.TextYAlignment.Top
	--descLabel.Parent = frame

	-- -- Price
	-- local priceLabel = Instance.new("TextLabel")
	--priceLabel.Size = UDim2.new(0.943, 0, 0.066, 0)
	--priceLabel.Position = UDim2.new(0.029, 0, 0.711, 0)
	--priceLabel.BackgroundTransparency = 1
	--priceLabel.Font = Enum.Font.GothamBold
	--priceLabel.Text = "R$ " .. gamepassData.Price
	--priceLabel.TextColor3 = COLORS.Premium
	--priceLabel.TextSize = 20
	--priceLabel.TextXAlignment = Enum.TextXAlignment.Left
	--priceLabel.Parent = frame

	-- -- Buy Button
	-- local buyBtn = Instance.new("TextButton")
	--buyBtn.Size = UDim2.new(0.943, 0, 0.118, 0)
	--buyBtn.Position = UDim2.new(0.029, 0, 0.803, 0) -- Posisi tetap terlihat
	--buyBtn.BackgroundColor3 = COLORS.Success
	--buyBtn.BorderSizePixel = 0
	--buyBtn.Font = Enum.Font.GothamBold
	--buyBtn.Text = "Purchase"
	--buyBtn.TextColor3 = COLORS.Text
	--buyBtn.TextSize = 16
	--buyBtn.AutoButtonColor = false
	--buyBtn.Parent = frame

	--createCorner(8).Parent = buyBtn
	
	frame:FindFirstChild("BuyButton"):FindFirstChild("TextLabel").Text = "" .. gamepassData.Price

	frame:FindFirstChild("BuyButton").MouseButton1Click:Connect(function()
		purchaseGamepassEvent:FireServer(gamepassData.Name)
	end)

	return frame
end

local function createMoneyPackItem(packData)
	local frame = moneySlot:Clone()
	frame.Visible = true
	frame.Parent = moneyScroll

	local thumbnailFrame = frame:FindFirstChild("ThumbnailFrame")
	local premiumLabel = thumbnailFrame:FindFirstChild("PremiumLabel")
	premiumLabel.Visible = false
	
	frame:FindFirstChild("BuyButton").BackgroundColor3 = COLORS.Success
	frame:FindFirstChild("ProductPrice").TextColor3 = COLORS.Premium

	frame:FindFirstChild("ProductPrice").Text = "R$ " .. packData.Price
	frame:FindFirstChild("ProductTitle").Text = packData.Title
	thumbnailFrame:FindFirstChild("Thumbnail").Image = packData.Thumbnail
	
	frame:FindFirstChild("BuyButton").MouseButton1Click:Connect(function()
		purchaseMoneyPackEvent:FireServer(packData.ProductId)
	end)

	return frame
end

-- FUNCTIONS

updateAurasList = function()
	-- Clear existing
	for _, child in ipairs(aurasScroll:GetChildren()) do
		if child:IsA("GuiObject") and child ~= aurasEmptyLabel then
			child:Destroy()
		end
	end

	local itemsToShow = {}

	-- Safety check
	if not ShopConfig.Auras or type(ShopConfig.Auras) ~= "table" then
		aurasEmptyLabel.Visible = true
		aurasEmptyLabel.Text = "No auras available"
		return
	end

	-- Ensure ownedAuras is a table
	if not ownedAuras or type(ownedAuras) ~= "table" then
		ownedAuras = {}
	end

	for _, aura in ipairs(ShopConfig.Auras) do
		-- Check if already owned (with safety check)
		local isOwned = false
		if ownedAuras and type(ownedAuras) == "table" then
			isOwned = table.find(ownedAuras, aura.AuraId) ~= nil
		end

		if not isOwned then
			-- Check filter
			if currentAuraFilter == "All" then
				table.insert(itemsToShow, aura)
			elseif currentAuraFilter == "Premium" and aura.IsPremium then
				table.insert(itemsToShow, aura)
			elseif currentAuraFilter == "Free" and not aura.IsPremium then
				table.insert(itemsToShow, aura)
			end
		end
	end

	if #itemsToShow == 0 then
		aurasEmptyLabel.Visible = true
	else
		aurasEmptyLabel.Visible = false
		for _, aura in ipairs(itemsToShow) do
			createAuraItem(aura)
		end
	end
end

updateToolsList = function()
	-- Clear existing
	for _, child in ipairs(toolsScroll:GetChildren()) do
		if child:IsA("GuiObject") and child ~= toolsEmptyLabel then
			child:Destroy()
		end
	end

	local itemsToShow = {}

	-- Safety check
	if not ShopConfig.Tools or type(ShopConfig.Tools) ~= "table" then
		toolsEmptyLabel.Visible = true
		toolsEmptyLabel.Text = "No tools available"
		return
	end

	-- Ensure ownedTools is a table
	if not ownedTools or type(ownedTools) ~= "table" then
		ownedTools = {}
	end
	for _, tool in ipairs(ShopConfig.Tools) do
		-- Check if already owned (with safety check)
		local isOwned = false
		if ownedTools and type(ownedTools) == "table" then
			isOwned = table.find(ownedTools, tool.ToolId) ~= nil
		end

		if not isOwned then
			-- Check filter
			if currentToolFilter == "All" then
				table.insert(itemsToShow, tool)
			elseif currentToolFilter == "Premium" and tool.IsPremium then
				table.insert(itemsToShow, tool)
			elseif currentToolFilter == "Free" and not tool.IsPremium then
				table.insert(itemsToShow, tool)
			end
		end
	end

	if #itemsToShow == 0 then
		toolsEmptyLabel.Visible = true
	else
		toolsEmptyLabel.Visible = false
		for _, tool in ipairs(itemsToShow) do
			createToolItem(tool)
		end
	end
end

updateGamepassesList = function()
	-- Clear existing
	for _, child in ipairs(gamepassScroll:GetChildren()) do
		if child:IsA("GuiObject") and child ~= gamepassEmptyLabel then
			child:Destroy()
		end
	end

	local itemsToShow = {}

	-- Safety check
	if not ShopConfig.Gamepasses or type(ShopConfig.Gamepasses) ~= "table" then
		gamepassEmptyLabel.Visible = true
		gamepassEmptyLabel.Text = "No gamepasses available"
		return
	end

	-- Ensure ownedGamepasses is a table
	if not ownedGamepasses or type(ownedGamepasses) ~= "table" then
		ownedGamepasses = {}
	end

	for _, gp in ipairs(ShopConfig.Gamepasses) do
		-- Check if already owned (with safety check)
		local isOwned = false
		if ownedGamepasses and type(ownedGamepasses) == "table" then
			isOwned = table.find(ownedGamepasses, gp.Name) ~= nil
		end

		if not isOwned then
			table.insert(itemsToShow, gp)
		end
	end

	if #itemsToShow == 0 then
		gamepassEmptyLabel.Visible = true
	else
		gamepassEmptyLabel.Visible = false
		for _, gp in ipairs(itemsToShow) do
			createGamepassItem(gp)
		end
	end
end

updateMoneyPacksList = function()
	-- Clear existing
	for _, child in ipairs(moneyScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	-- Safety check
	if not ShopConfig.MoneyPacks or type(ShopConfig.MoneyPacks) ~= "table" then
		return
	end

	for _, pack in ipairs(ShopConfig.MoneyPacks) do
		createMoneyPackItem(pack)
	end
end

updateMoneyDisplay = function()
	moneyLabel.Text = formatMoney(currentMoney)
end

refreshShopData = function()
	local success, result = pcall(function()
		return getShopDataEvent:InvokeServer()
	end)

	if success and result then
		-- with default values if nil
		currentMoney = result.Money or 0
		ownedAuras = result.OwnedAuras or {}
		ownedTools = result.OwnedTools or {}
		ownedGamepasses = result.OwnedGamepasses or {}

		-- Ensure they are tables
		if type(ownedAuras) ~= "table" then ownedAuras = {} end
		if type(ownedTools) ~= "table" then ownedTools = {} end
		if type(ownedGamepasses) ~= "table" then ownedGamepasses = {} end

		updateMoneyDisplay()
		updateAurasList()
		updateToolsList()
		updateGamepassesList()
		updateMoneyPacksList()
	else
		warn("Failed to get shop data:", result)
		-- Set defaults on error
		ownedAuras = {}
		ownedTools = {}
		ownedGamepasses = {}
		currentMoney = 0

		updateMoneyDisplay()
		updateAurasList()
		updateToolsList()
		updateGamepassesList()
		updateMoneyPacksList()
	end
	-- Also refresh rod shop data
	refreshRodShopData()
end

-- EVENTS

closeBtn.MouseButton1Click:Connect(function()
	mainPanel.Visible = false
	screenGui.Enabled = false
end)

addMoneyBtn.MouseButton1Click:Connect(function()
	-- Switch to Money tab
	for _, tabData in pairs(tabs) do
		tabData.Content.Visible = false
		tabData.Button.BackgroundColor3 = COLORS.Button
	end

	tabs["Money"].Content.Visible = true
	tabs["Money"].Button.BackgroundColor3 = COLORS.Accent
	currentTab = "Money"
end)

-- Listen for data updates
updatePlayerDataEvent.OnClientEvent:Connect(function(data)
	if not data then return end

	currentMoney = data.Money or 0
	ownedAuras = data.OwnedAuras or {}
	ownedTools = data.OwnedTools or {}

	-- Ensure they are tables
	if type(ownedAuras) ~= "table" then ownedAuras = {} end
	if type(ownedTools) ~= "table" then ownedTools = {} end

	updateMoneyDisplay()

	-- Refresh current tab
	if currentTab == "Auras" then
		updateAurasList()
	elseif currentTab == "Tools" then
		updateToolsList()
	elseif currentTab == "Gamepasses" then
		updateGamepassesList()
	end
end)

-- Money value changed
local moneyValue = player:WaitForChild("Money", 10)
if moneyValue then
	moneyValue.Changed:Connect(function(value)
		currentMoney = value
		updateMoneyDisplay()
	end)

	-- Initial value
	currentMoney = moneyValue.Value
	updateMoneyDisplay()
end

-- Drag functionality
local function makeDraggable(frame, dragHandle)
	local dragging = false
	local dragInput, mousePos, framePos

	dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			mousePos = input.Position
			framePos = frame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	dragHandle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			dragInput = input
		end
	end)

	UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - mousePos
			local viewport = workspace.CurrentCamera.ViewportSize

			-- Konversi ke scale
			local deltaScaleX = delta.X / viewport.X
			local deltaScaleY = delta.Y / viewport.Y

			frame.Position = UDim2.new(
				framePos.X.Scale + deltaScaleX,
				0, -- Offset 0
				framePos.Y.Scale + deltaScaleY,
				0 -- Offset 0
			)
		end
	end)
end

makeDraggable(mainPanel, header)

-- ROD ITEM CARD CREATION
local rarityGradients = {
	Basic  = {Color3.fromRGB(140, 140, 140), Color3.fromRGB(80, 80, 80)},
	Advance= {Color3.fromRGB(60, 200, 80), Color3.fromRGB(30, 130, 50)},
	Epic   = {Color3.fromRGB(180, 80, 255), Color3.fromRGB(100, 40, 180)},
	Legend = {Color3.fromRGB(255, 180, 0), Color3.fromRGB(200, 120, 0)},
	Mythic = {Color3.fromRGB(255, 60, 100), Color3.fromRGB(180, 20, 60)},
}

local rarityStrokeColors = {
	Basic  = Color3.fromRGB(150, 150, 150),
	Advance= Color3.fromRGB(60, 200, 80),
	Epic   = Color3.fromRGB(180, 80, 255),
	Legend = Color3.fromRGB(255, 180, 0),
	Mythic = Color3.fromRGB(255, 60, 100),
}

local rodCardTemplate = templatesFolder:WaitForChild("RodCardTemplate")

local function createRodCard(rodData, isOwned, isEquipped)
	local card = rodCardTemplate:Clone()
	card.Visible = true
	card.Name = "RodCard_" .. rodData.RodId
	
	card.UIStroke.Color = rarityStrokeColors[rodData.Rarity] or COLORS.Border
	card.UIStroke.Thickness = isEquipped and 2.5 or 1.5
	
	local uiGrad = card.ThumbBg.UIGradient
	local gradColors = rarityGradients[rodData.Rarity] or rarityGradients.Basic
	uiGrad.Color = ColorSequence.new{
		ColorSequenceKeypoint.new(0, gradColors[1]),
		ColorSequenceKeypoint.new(1, gradColors[2])
	}
	
	card.ThumbBg.Thumbnail.Image = rodData.ImageID or ""
	
	card.ThumbBg.RarityBadge.RarityText.Text = (rodData.Rarity or "Basic"):upper()
	card.ThumbBg.EquipBadge.Visible = isEquipped
	
	card.TitleLabel.Text = rodData.Name or "Unknown Rod"
	card.PowerLabel.Text = "🎣 Power: " .. tostring(rodData.Power or 1)
	
	if isOwned then
		card.PriceLabel.Text = "OWNED"
		card.PriceLabel.TextColor3 = Color3.fromRGB(150, 150, 150)
		
		if isEquipped then
			card.BuyButton.Text = "Equipped"
			card.BuyButton.BackgroundColor3 = COLORS.Button
			card.BuyButton.TextColor3 = Color3.fromRGB(150, 150, 150)
		else
			card.BuyButton.Text = "Equip"
			card.BuyButton.BackgroundColor3 = COLORS.Accent
			card.BuyButton.TextColor3 = COLORS.Text
			
			card.BuyButton.MouseButton1Click:Connect(function()
				equipRodRemote:FireServer(rodData.RodId)
			end)
		end
	else
		local isLocked = rodData.AcquisitionType and rodData.AcquisitionType ~= "Coins"
		if isLocked then
			card.PriceLabel.Text = ""
			card.BuyButton.Text = rodData.AcquisitionType:upper()
			card.BuyButton.BackgroundColor3 = Color3.fromRGB(50, 50, 55)
			card.BuyButton.TextColor3 = Color3.fromRGB(150, 150, 150)
		else
			card.PriceLabel.Text = formatMoney(rodData.Price or 0)
			card.PriceLabel.TextColor3 = COLORS.Success
			
			card.BuyButton.Text = "Purchase"
			card.BuyButton.BackgroundColor3 = COLORS.Success
			card.BuyButton.TextColor3 = COLORS.Text
			
			card.BuyButton.MouseButton1Click:Connect(function()
				buyRodRemote:FireServer(rodData.RodId)
			end)
		end
	end
	
	card.Parent = rodsScroll
    return card
end

-- RODS LIST
updateRodsList = function()
	-- Clear existing cards
	for _, child in ipairs(rodsScroll:GetChildren()) do
		if child:IsA("GuiObject") and child.Name ~= "RodsEmpty" then
			child:Destroy()
		end
	end

	local itemsToShow = {}

	for _, rod in ipairs(RodShopConfig.Rods) do
		local matchFilter = (currentRodFilter == "All") or (rod.Rarity == currentRodFilter)
		if matchFilter then
			table.insert(itemsToShow, rod)
		end
	end

	if #itemsToShow == 0 then
		rodsEmptyLabel.Visible = true
	else
		rodsEmptyLabel.Visible = false
		for _, rod in ipairs(itemsToShow) do
			local isOwned = false
			for _, ownedId in ipairs(ownedRods) do
				if ownedId == rod.RodId then
					isOwned = true
					break
				end
			end
			local isEquipped = (equippedRod == rod.RodId)
			createRodCard(rod, isOwned, isEquipped)
		end
	end
end

-- REFRESH ROD SHOP DATA
refreshRodShopData = function()
	if not getRodShopDataFunc then return end
	local success, result = pcall(function()
		return getRodShopDataFunc:InvokeServer()
	end)
	if success and result then
		ownedRods = result.OwnedRods or {"WoodRod"}
		equippedRod = result.EquippedRod or "WoodRod"
		-- Also sync money
		if result.Money then
			currentMoney = result.Money
			updateMoneyDisplay()
		end
		if currentTab == "Rods" then
			updateRodsList()
		end
	else
		warn("[ROD SHOP CLIENT] Failed to get rod shop data:", result)
	end
end

-- Listen for rod shop updates
if shopUpdatedRemote then
	shopUpdatedRemote.OnClientEvent:Connect(function(itemType, itemId)
		refreshRodShopData()
	end)
end

if equipmentChangedRemote then
	equipmentChangedRemote.OnClientEvent:Connect(function(data)
		if data and data.Type == "Rod" then
			equippedRod = data.EquippedRod or ""
			if currentTab == "Rods" then
				updateRodsList()
			end
		end
	end)
end

-- TOPBAR ICON
--[=[
local shopIcon = Icon.new()
	:setImage("rbxassetid://99623444925621")
	:setLabel("Shop")
	:bindEvent("selected", function()
		screenGui.Enabled = true
		mainPanel.Visible = true
		refreshShopData()
	end)
	:bindEvent("deselected", function()
		screenGui.Enabled = false
		mainPanel.Visible = false
	end)
]=]

-- Initial load with delay
task.spawn(function()
	task.wait(2)
	refreshShopData()
	refreshRodShopData()
end)

print("Shop System Client loaded successfully (with Rod Shop)")
end

function ShopController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[ShopController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function ShopController:KnitStart()
    startUiBlock("ShopSystemLegacy", runShopSystemLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[SHOPCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function ShopController:Destroy() self._trove:Destroy() end
return ShopController
