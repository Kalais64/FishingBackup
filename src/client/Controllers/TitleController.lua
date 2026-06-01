-- TITLECONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local TitleController = Knit.CreateController({ Name = "TitleController", _trove = Janitor.new() })

local function runTitleManagerLegacyUI()
local fetchTitles

--[[
    TITLE MANAGER CLIENT
    Standalone UI for managing player titles
    Style matches Equipment UI exactly
    
    - Dedicated Title Manager panel (separate from Inventory)
    - Tabs: ALL / FISHERMAN / SPECIAL (like FLOATERS / RODS)
    - Equip/Unequip titles
    - Hides default Roblox PlayerList display names
    - HUD button integration
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local DEBUG_ENABLED = false -- Enable debug output
local __print = print
local __warn = warn

local function gatedPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function gatedWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = gatedPrint
local warn = gatedWarn

-- Hide default Roblox PlayerList name display
pcall(function()
	StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.PlayerList, false)
end)

local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))

-- RemoteEvents
local titleRemotes = ReplicatedStorage:WaitForChild("TitleRemotes", 10)
if not titleRemotes then
	warn("[TITLE MANAGER] TitleRemotes not found!")
	return
end

local getUnlockedTitlesFunc = titleRemotes:WaitForChild("GetUnlockedTitles", 5)
local equipTitleEvent = titleRemotes:WaitForChild("EquipTitle", 5)
local unequipTitleEvent = titleRemotes:WaitForChild("UnequipTitle", 5)

-- State
local isOpen = false
local currentTab = "All"
local titleData = {
	UnlockedTitles = {},
	EquippedTitle = nil
}

-- Colors (SAME AS EQUIPMENT UI)
local COLORS = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	ButtonHover = Color3.fromRGB(45, 45, 48),
	Accent = Color3.fromRGB(70, 130, 255),
	AccentHover = Color3.fromRGB(90, 150, 255),
	Success = Color3.fromRGB(67, 181, 129),
	Danger = Color3.fromRGB(237, 66, 69),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(50, 50, 55),
	CardBg = Color3.fromRGB(25, 25, 28),
}

print("[TITLE MANAGER] Starting initialization...")

-- HELPER FUNCTIONS

local function createCorner(parent, radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	corner.Parent = parent
	return corner
end

local function createStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color
	stroke.Thickness = thickness
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

-- MOBILE DETECTION
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

-- BUILD GUI

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "TitleManagerGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- Main Panel (matches Equipment: 50% width, 80% height, centered)
local mainPanel = Instance.new("Frame")
mainPanel.Name = "MainPanel"
mainPanel.Size = UDim2.new(0.5, 0, 0.8, 0)
mainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
mainPanel.AnchorPoint = Vector2.new(0.5, 0.5)
mainPanel.BackgroundColor3 = COLORS.Background
mainPanel.BorderSizePixel = 0
mainPanel.ClipsDescendants = true
mainPanel.Visible = false
mainPanel.Parent = screenGui
createCorner(mainPanel, 10)
createStroke(mainPanel, COLORS.Border, 2)

-- HEADER (scale-based, 8% height)
local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0.08, 0)
header.Position = UDim2.new(0, 0, 0, 0)
header.BackgroundColor3 = COLORS.Header
header.BorderSizePixel = 0
header.Parent = mainPanel

local headerCorner = Instance.new("UICorner")
headerCorner.CornerRadius = UDim.new(0.2, 0)
headerCorner.Parent = header

-- header bottom corners
local headerFix = Instance.new("Frame")
headerFix.Name = "HeaderFix"
headerFix.Size = UDim2.new(1, 0, 0.5, 0)
headerFix.Position = UDim2.new(0, 0, 0.5, 0)
headerFix.BackgroundColor3 = COLORS.Header
headerFix.BorderSizePixel = 0
headerFix.Parent = header

local headerLabel = Instance.new("TextLabel")
headerLabel.Name = "HeaderLabel"
headerLabel.Size = UDim2.new(0.7, 0, 0.8, 0)
headerLabel.Position = UDim2.new(0.03, 0, 0.1, 0)
headerLabel.BackgroundTransparency = 1
headerLabel.Font = Enum.Font.GothamBlack
headerLabel.Text = "TITLE MANAGER"
headerLabel.TextColor3 = COLORS.Text
headerLabel.TextScaled = true
headerLabel.TextXAlignment = Enum.TextXAlignment.Left
headerLabel.Parent = header

local headerTextConstraint = Instance.new("UITextSizeConstraint")
headerTextConstraint.MaxTextSize = 22
headerTextConstraint.MinTextSize = 10
headerTextConstraint.Parent = headerLabel

-- Close Button (matches Equipment: scale-based, red X)
local closeBtn = Instance.new("ImageButton")
closeBtn.Name = "CloseButton"
closeBtn.Size = UDim2.new(0.035, 0, 0.5, 0)
closeBtn.Position = UDim2.new(0.958, 0, 0.5, 0)
closeBtn.AnchorPoint = Vector2.new(0, 0.5)
closeBtn.BackgroundColor3 = COLORS.Danger
closeBtn.BorderSizePixel = 0
closeBtn.Image = "rbxassetid://6031094678"
closeBtn.ImageColor3 = COLORS.Text
closeBtn.ScaleType = Enum.ScaleType.Fit
closeBtn.AutoButtonColor = false
closeBtn.Parent = header

local closeBtnCorner = Instance.new("UICorner")
closeBtnCorner.CornerRadius = UDim.new(0.25, 0)
closeBtnCorner.Parent = closeBtn

createStroke(closeBtn, Color3.fromRGB(255, 150, 155), 1)

local closeBtnAspect = Instance.new("UIAspectRatioConstraint")
closeBtnAspect.AspectRatio = 1
closeBtnAspect.Parent = closeBtn

local closeBtnPad = Instance.new("UIPadding")
closeBtnPad.PaddingTop = UDim.new(0.2, 0)
closeBtnPad.PaddingBottom = UDim.new(0.2, 0)
closeBtnPad.PaddingLeft = UDim.new(0.2, 0)
closeBtnPad.PaddingRight = UDim.new(0.2, 0)
closeBtnPad.Parent = closeBtn

closeBtn.MouseEnter:Connect(function()
	closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 55)
end)
closeBtn.MouseLeave:Connect(function()
	closeBtn.BackgroundColor3 = COLORS.Danger
end)
closeBtn.MouseButton1Click:Connect(function()
	isOpen = false
	mainPanel.Visible = false
end)

-- TAB FRAME (scale-based, matches Equipment)
local tabFrame = Instance.new("Frame")
tabFrame.Name = "TabFrame"
tabFrame.Size = UDim2.new(0.94, 0, 0.065, 0)
tabFrame.Position = UDim2.new(0.03, 0, 0.095, 0)
tabFrame.BackgroundTransparency = 1
tabFrame.BorderSizePixel = 0
tabFrame.Parent = mainPanel

local tabLayout = Instance.new("UIListLayout")
tabLayout.FillDirection = Enum.FillDirection.Horizontal
tabLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
tabLayout.Padding = UDim.new(0.02, 0)
tabLayout.Parent = tabFrame

local tabButtons = {}
local tabNames = {"All", "Fisherman", "Special"}

for i, tabName in ipairs(tabNames) do
	local btn = Instance.new("TextButton")
	btn.Name = tabName .. "Tab"
	btn.Size = UDim2.new(0.32, 0, 1, 0)
	btn.BackgroundColor3 = (tabName == "All") and COLORS.Accent or COLORS.Button
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.LayoutOrder = i
	btn.Parent = tabFrame

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0.14, 0)
	btnCorner.Parent = btn

	createStroke(btn, Color3.fromRGB(60, 60, 65), 1)

	local btnLabel = Instance.new("TextLabel")
	btnLabel.Name = "ButtonLabel"
	btnLabel.Size = UDim2.new(1, 0, 1, 0)
	btnLabel.BackgroundTransparency = 1
	btnLabel.Font = Enum.Font.GothamBold
	btnLabel.Text = tabName:upper()
	btnLabel.TextColor3 = (tabName == "All") and COLORS.Text or COLORS.SubText
	btnLabel.TextScaled = true
	btnLabel.Parent = btn

	local btnTextConstraint = Instance.new("UITextSizeConstraint")
	btnTextConstraint.MaxTextSize = 16
	btnTextConstraint.MinTextSize = 8
	btnTextConstraint.Parent = btnLabel

	tabButtons[tabName] = btn
end

-- CONTENT FRAME (scale-based, matches Equipment: 94% width, 72% height)
local contentFrame = Instance.new("ScrollingFrame")
contentFrame.Name = "ContentFrame"
contentFrame.Size = UDim2.new(0.94, 0, 0.72, 0)
contentFrame.Position = UDim2.new(0.03, 0, 0.17, 0)
contentFrame.BackgroundTransparency = 1
contentFrame.BorderSizePixel = 0
contentFrame.ScrollBarThickness = 4
contentFrame.ScrollBarImageColor3 = COLORS.Border
contentFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
contentFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
contentFrame.ClipsDescendants = true
contentFrame.Parent = mainPanel

local columns = isMobile and 3 or 4
local cellWidthScale = 1 / columns

local contentGrid = Instance.new("UIGridLayout")
contentGrid.Name = "ContentGrid"
contentGrid.CellSize = UDim2.new(cellWidthScale, -6, 0, 150)
contentGrid.CellPadding = UDim2.new(0.01, 0, 0.015, 0)
contentGrid.SortOrder = Enum.SortOrder.LayoutOrder
contentGrid.Parent = contentFrame

local contentPadding = Instance.new("UIPadding")
contentPadding.PaddingTop = UDim.new(0, 8)
contentPadding.PaddingLeft = UDim.new(0, 6)
contentPadding.PaddingRight = UDim.new(0, 6)
contentPadding.PaddingBottom = UDim.new(0, 10)
contentPadding.Parent = contentFrame

-- Dynamic cell size (compact cards to avoid overflow)
local function updateGridCellSize()
	local contentAbsSize = contentFrame.AbsoluteSize
	local cellWidth = (contentAbsSize.X / columns) - 8
	local cellHeight = cellWidth * 1.15
	cellHeight = math.clamp(cellHeight, 90, 155)
	contentGrid.CellSize = UDim2.new(cellWidthScale, -6, 0, cellHeight)
end

mainPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateGridCellSize)
task.spawn(function()
	task.wait(0.1)
	updateGridCellSize()
end)

-- STATS BAR (at bottom, matches Equipment: 94% width, 7% height at Y=91%)
local statsBar = Instance.new("Frame")
statsBar.Name = "StatsBar"
statsBar.Size = UDim2.new(0.94, 0, 0.07, 0)
statsBar.Position = UDim2.new(0.03, 0, 0.91, 0)
statsBar.BackgroundColor3 = COLORS.Header
statsBar.BorderSizePixel = 0
statsBar.Parent = mainPanel

local statsBarCorner = Instance.new("UICorner")
statsBarCorner.CornerRadius = UDim.new(0.165, 0)
statsBarCorner.Parent = statsBar

local equippedLabel = Instance.new("TextLabel")
equippedLabel.Name = "EquippedInfo"
equippedLabel.Size = UDim2.new(0.94, 0, 0.85, 0)
equippedLabel.Position = UDim2.new(0.03, 0, 0.075, 0)
equippedLabel.BackgroundTransparency = 1
equippedLabel.Font = Enum.Font.GothamBold
equippedLabel.Text = "🏷️ No Title Equipped"
equippedLabel.TextColor3 = COLORS.SubText
equippedLabel.TextScaled = true
equippedLabel.TextXAlignment = Enum.TextXAlignment.Left
equippedLabel.Parent = statsBar

local equippedTextConstraint = Instance.new("UITextSizeConstraint")
equippedTextConstraint.MaxTextSize = 14
equippedTextConstraint.MinTextSize = 8
equippedTextConstraint.Parent = equippedLabel

-- TITLE CARD CREATION (scale-based, matches Equipment card template)

local function createTitleCard(titleName)
	local titleInfo = nil

	-- Check Fisherman titles
	for _, data in ipairs(TitleConfig.FishermanTitles or {}) do
		if data.Name == titleName then
			titleInfo = data
			break
		end
	end

	-- Check Special titles
	if not titleInfo and TitleConfig.SpecialTitles[titleName] then
		local data = TitleConfig.SpecialTitles[titleName]
		titleInfo = {
			Name = titleName,
			DisplayName = data.DisplayName,
			Color = data.Color,
			Icon = data.Icon
		}
	end

	if not titleInfo then return nil end

	local isEquipped = titleData.EquippedTitle == titleName

	-- Card frame (matches Equipment card template)
	local card = Instance.new("Frame")
	card.Name = "Title_" .. titleName
	card.BackgroundColor3 = COLORS.CardBg
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Parent = contentFrame
	createCorner(card, 10)

	local strokeColor = isEquipped and COLORS.Success or titleInfo.Color
	local strokeThickness = isEquipped and 3 or 2
	createStroke(card, strokeColor, strokeThickness)

	-- Card internal padding
	local cardPad = Instance.new("UIPadding")
	cardPad.PaddingTop = UDim.new(0.02, 0)
	cardPad.PaddingBottom = UDim.new(0.02, 0)
	cardPad.PaddingLeft = UDim.new(0.05, 0)
	cardPad.PaddingRight = UDim.new(0.05, 0)
	cardPad.Parent = card

	-- Icon container (matches Equipment ImageContainer: 90% width, 45% height)
	local iconContainer = Instance.new("Frame")
	iconContainer.Name = "ImageContainer"
	iconContainer.Size = UDim2.new(0.9, 0, 0.42, 0)
	iconContainer.Position = UDim2.new(0.05, 0, 0.02, 0)
	iconContainer.BackgroundTransparency = 1
	iconContainer.BorderSizePixel = 0
	iconContainer.Parent = card

	local iconLabel = Instance.new("TextLabel")
	iconLabel.Name = "IconLabel"
	iconLabel.Size = UDim2.new(0.8, 0, 0.8, 0)
	iconLabel.Position = UDim2.new(0.5, 0, 0.5, 0)
	iconLabel.AnchorPoint = Vector2.new(0.5, 0.5)
	iconLabel.BackgroundTransparency = 1
	iconLabel.Font = Enum.Font.GothamBold
	iconLabel.Text = titleInfo.Icon
	iconLabel.TextScaled = true
	iconLabel.Parent = iconContainer

	-- Equipped badge (matches Equipment EquippedBadge: top-right)
	if isEquipped then
		local badge = Instance.new("TextLabel")
		badge.Name = "EquippedBadge"
		badge.Size = UDim2.new(0.55, 0, 0.25, 0)
		badge.Position = UDim2.new(0.5, 0, 0, 0)
		badge.AnchorPoint = Vector2.new(0.5, 0)
		badge.BackgroundColor3 = COLORS.Success
		badge.BorderSizePixel = 0
		badge.Font = Enum.Font.GothamBold
		badge.Text = "EQUIPPED"
		badge.TextColor3 = Color3.fromRGB(0, 0, 0)
		badge.TextScaled = true
		badge.Parent = iconContainer
		createCorner(badge, 4)

		local badgeTextConstraint = Instance.new("UITextSizeConstraint")
		badgeTextConstraint.MaxTextSize = 11
		badgeTextConstraint.MinTextSize = 6
		badgeTextConstraint.Parent = badge
	end

	-- Title name (matches Equipment NameLabel: 94% width, 12% height at Y=52%)
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(0.94, 0, 0.12, 0)
	nameLabel.Position = UDim2.new(0.03, 0, 0.46, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Text = titleInfo.DisplayName
	nameLabel.TextColor3 = COLORS.Text
	nameLabel.TextScaled = true
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Parent = card

	local nameTextConstraint = Instance.new("UITextSizeConstraint")
	nameTextConstraint.MaxTextSize = 13
	nameTextConstraint.MinTextSize = 7
	nameTextConstraint.Parent = nameLabel

	-- Category label (matches Equipment RarityLabel: 94% width, 10% height at Y=58%)
	local isSpecial = TitleConfig.SpecialTitles[titleName] ~= nil
	local categoryText = isSpecial and "SPECIAL" or "FISHERMAN"

	local categoryLabel = Instance.new("TextLabel")
	categoryLabel.Name = "RarityLabel"
	categoryLabel.Size = UDim2.new(0.94, 0, 0.10, 0)
	categoryLabel.Position = UDim2.new(0.03, 0, 0.58, 0)
	categoryLabel.BackgroundTransparency = 1
	categoryLabel.Font = Enum.Font.Gotham
	categoryLabel.Text = categoryText
	categoryLabel.TextColor3 = titleInfo.Color
	categoryLabel.TextScaled = true
	categoryLabel.Parent = card

	local catTextConstraint = Instance.new("UITextSizeConstraint")
	catTextConstraint.MaxTextSize = 11
	catTextConstraint.MinTextSize = 6
	catTextConstraint.Parent = categoryLabel

	-- Action button (matches Equipment ActionButton: 90% width, 15% height at Y=80%)
	local btn = Instance.new("TextButton")
	btn.Name = "ActionButton"
	btn.Size = UDim2.new(0.9, 0, 0.16, 0)
	btn.Position = UDim2.new(0.05, 0, 0.78, 0)
	btn.BackgroundColor3 = isEquipped and COLORS.Danger or COLORS.Accent
	btn.BorderSizePixel = 0
	btn.Text = ""
	btn.AutoButtonColor = false
	btn.Parent = card
	createCorner(btn, 5)
	createStroke(btn, isEquipped and Color3.fromRGB(255, 130, 130) or Color3.fromRGB(160, 255, 235), 1)

	local btnLabel = Instance.new("TextLabel")
	btnLabel.Name = "ButtonLabel"
	btnLabel.Size = UDim2.new(1, 0, 1, 0)
	btnLabel.BackgroundTransparency = 1
	btnLabel.Font = Enum.Font.GothamBold
	btnLabel.Text = isEquipped and "Unequip" or "Equip"
	btnLabel.TextColor3 = COLORS.Text
	btnLabel.TextScaled = true
	btnLabel.Parent = btn

	local btnTextConstraint = Instance.new("UITextSizeConstraint")
	btnTextConstraint.MaxTextSize = 14
	btnTextConstraint.MinTextSize = 7
	btnTextConstraint.Parent = btnLabel

	btn.MouseButton1Click:Connect(function()
		if isEquipped then
			unequipTitleEvent:FireServer()
		else
			equipTitleEvent:FireServer(titleName)
		end
		task.wait(0.3)
		fetchTitles()
	end)

	return card
end

-- FUNCTIONS

local function updateEquippedDisplay()
	if titleData.EquippedTitle then
		local titleInfo = nil
		for _, data in ipairs(TitleConfig.FishermanTitles or {}) do
			if data.Name == titleData.EquippedTitle then
				titleInfo = data
				break
			end
		end
		if not titleInfo and TitleConfig.SpecialTitles[titleData.EquippedTitle] then
			local data = TitleConfig.SpecialTitles[titleData.EquippedTitle]
			titleInfo = {
				DisplayName = data.DisplayName,
				Color = data.Color,
				Icon = data.Icon
			}
		end

		if titleInfo then
			local displayText = titleInfo.DisplayName
			if titleInfo.Icon and titleInfo.Icon ~= "" then
				displayText = titleInfo.Icon .. " " .. titleInfo.DisplayName
			end
			equippedLabel.Text = "🏷️ Equipped: " .. displayText
			equippedLabel.TextColor3 = titleInfo.Color
		else
			equippedLabel.Text = "🏷️ Equipped: " .. titleData.EquippedTitle
			equippedLabel.TextColor3 = COLORS.SubText
		end
	else
		equippedLabel.Text = "🏷️ No Title Equipped"
		equippedLabel.TextColor3 = COLORS.SubText
	end
end

local function clearContent()
	for _, child in ipairs(contentFrame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
end

local function updateDisplay()
	clearContent()

	local itemsToShow = {}

	for _, titleName in ipairs(titleData.UnlockedTitles or {}) do
		local isSpecial = TitleConfig.SpecialTitles[titleName] ~= nil
		local isFisherman = false

		for _, fishermanTitle in ipairs(TitleConfig.FishermanTitles or {}) do
			if fishermanTitle.Name == titleName then
				isFisherman = true
				break
			end
		end

		if currentTab == "All" then
			table.insert(itemsToShow, titleName)
		elseif currentTab == "Special" and isSpecial then
			table.insert(itemsToShow, titleName)
		elseif currentTab == "Fisherman" and isFisherman then
			table.insert(itemsToShow, titleName)
		end
	end

	if #itemsToShow == 0 then
		-- Show empty message inside content
		local emptyLabel = Instance.new("Frame")
		emptyLabel.Size = UDim2.new(1, 0, 0, 100)
		emptyLabel.BackgroundTransparency = 1
		emptyLabel.Parent = contentFrame

		local emptyText = Instance.new("TextLabel")
		emptyText.Size = UDim2.new(1, 0, 1, 0)
		emptyText.BackgroundTransparency = 1
		emptyText.Font = Enum.Font.Gotham
		emptyText.Text = currentTab == "All"
			and "No titles unlocked yet"
			or ("No " .. currentTab .. " titles unlocked")
		emptyText.TextColor3 = COLORS.SubText
		emptyText.TextSize = 14
		emptyText.Parent = emptyLabel
	else
		for _, titleName in ipairs(itemsToShow) do
			createTitleCard(titleName)
		end
	end

	updateEquippedDisplay()
end

-- FETCH DATA

fetchTitles = function()
	if not getUnlockedTitlesFunc then return end

	local success, data = pcall(function()
		return getUnlockedTitlesFunc:InvokeServer()
	end)

	if success and data then
		titleData = data
		updateDisplay()
	end
end

-- TAB SWITCHING (like Equipment)

local function switchTab(tab)
	currentTab = tab

	for name, btn in pairs(tabButtons) do
		local label = btn:FindFirstChild("ButtonLabel")
		if name == tab then
			btn.BackgroundColor3 = COLORS.Accent
			if label then label.TextColor3 = COLORS.Text end
		else
			btn.BackgroundColor3 = COLORS.Button
			if label then label.TextColor3 = COLORS.SubText end
		end
	end

	updateDisplay()
end

for tabName, btn in pairs(tabButtons) do
	btn.MouseButton1Click:Connect(function()
		switchTab(tabName)
	end)
end

-- HUD BUTTON

local hudGui = playerGui:WaitForChild("HUD", 10)
local rightFrame = hudGui and hudGui:FindFirstChild("Right")
local btnTemplate = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")

local titleManagerButton = nil

if btnTemplate then
	local container = btnTemplate:Clone()
	container.Name = "TitleManagerBtn"
	container.Visible = true
	container.LayoutOrder = 5
	container.BackgroundTransparency = 1
	container.Parent = rightFrame

	titleManagerButton = container:FindFirstChild("ImageButton")
	local textLbl = container:FindFirstChild("TextLabel")

	if titleManagerButton then
		titleManagerButton.Image = "rbxassetid://18929686504"
		titleManagerButton.BackgroundTransparency = 1
		titleManagerButton.Visible = true
	end
	if textLbl then
		textLbl.Visible = true
		textLbl.Text = "Titles"
	end
end

-- OPEN/CLOSE

local function toggleTitleManager()
	isOpen = not isOpen
	mainPanel.Visible = isOpen

	if isOpen then
		fetchTitles()
	end
end

if titleManagerButton then
	titleManagerButton.MouseButton1Click:Connect(toggleTitleManager)
end

-- LISTEN FOR TITLE UPDATES

local updateTitleEvent = titleRemotes:FindFirstChild("UpdateTitle")
if updateTitleEvent then
	updateTitleEvent.OnClientEvent:Connect(function(titleName)
		task.wait(0.2)
		fetchTitles()
	end)
end

-- KEYBIND (like Equipment uses G)

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.T then
		toggleTitleManager()
	end
end)

print("[TITLE MANAGER] System loaded - Press T or click button to open")
end

local function runTitleLegacyUI()
--[[
    TITLE CLIENT (Refactored)
    Place in StarterPlayerScripts/TitleClient
    
    - Receives title updates from server
    - Displays titles above player heads
    - Integrates with Data Handler

]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local RunService = game:GetService("RunService")
local LocalizationService = game:GetService("LocalizationService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer

local DEBUG_ENABLED = false -- Enable debug output
local __print = print
local __warn = warn

local function gatedPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function gatedWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = gatedPrint
local warn = gatedWarn

-- HIDE DEFAULT ROBLOX OVERHEAD NAMES
-- Hide the default Roblox display name/health bar above characters
-- Only our custom TitleBillboard will be visible

local function hideDefaultOverheadName(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

-- Also hide when humanoid is added later
local function setupOverheadHiding(targetPlayer)
	local function onChar(character)
		-- Wait for humanoid
		local humanoid = character:WaitForChild("Humanoid", 5)
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	
	targetPlayer.CharacterAdded:Connect(onChar)
	if targetPlayer.Character then
		onChar(targetPlayer.Character)
	end
end

-- Hide for all current and future players
for _, p in ipairs(Players:GetPlayers()) do
	setupOverheadHiding(p)
end
Players.PlayerAdded:Connect(setupOverheadHiding)

local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))

local remoteFolder = ReplicatedStorage:WaitForChild("TitleRemotes")
local updateTitleEvent = remoteFolder:WaitForChild("UpdateTitle")
local updateOtherPlayerTitleEvent = remoteFolder:WaitForChild("UpdateOtherPlayerTitle")
local getTitleFunc = remoteFolder:WaitForChild("GetTitle")

local playerTitles = {}
local playerCountries = {}

-- Colors
local COLORS = {
	Background = Color3.fromRGB(20, 25, 35),
	BackgroundTransparency = 0.5,
	TextStroke = 0.7,
	NameColor = Color3.fromRGB(255, 255, 255),
	MoneyColor = Color3.fromRGB(100, 200, 130),
}

-- Distance culling constants
local MAX_VISIBLE_DISTANCE = 100 -- studs

-- Create Title Billboard (REDESIGNED v3 - TEXT ONLY, NO BACKGROUND)
local function createTitleBillboard(character)
	local head = character:WaitForChild("Head", 5)
	if not head then return end

	-- Remove existing
	local existing = head:FindFirstChild("TitleBillboard")
	if existing then existing:Destroy() end

	-- Get player from character
	local targetPlayer = Players:GetPlayerFromCharacter(character)
	local displayName = targetPlayer and targetPlayer.DisplayName or character.Name

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TitleBillboard"
	billboard.Size = UDim2.new(0, 200, 0, 80)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = MAX_VISIBLE_DISTANCE
	billboard.Parent = head

	-- MAIN CONTAINER (TRANSPARENT - NO BACKGROUND)
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(1, 0, 1, 0)
	mainFrame.BackgroundTransparency = 1 -- TRANSPARENT
	mainFrame.BorderSizePixel = 0
	mainFrame.Parent = billboard
	
	local mainLayout = Instance.new("UIListLayout")
	mainLayout.FillDirection = Enum.FillDirection.Vertical
	mainLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	mainLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	mainLayout.SortOrder = Enum.SortOrder.LayoutOrder -- Ensure correct ordering
	mainLayout.Padding = UDim.new(0, 2)
	mainLayout.Parent = mainFrame

	-- ROW 1: TITLE (Small, at top) - PALING ATAS
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(1, 0, 0, 14)
	titleLabel.BackgroundTransparency = 1 -- TRANSPARENT
	titleLabel.Font = Enum.Font.FredokaOne
	titleLabel.TextSize = 12
	titleLabel.TextColor3 = Color3.fromRGB(255, 200, 100) -- Default title color (akan di-update)
	titleLabel.TextStrokeTransparency = 0.3 -- Outline sedikit lebih jelas
	titleLabel.TextStrokeColor3 = Color3.fromRGB(30, 30, 30) -- Dark outline
	titleLabel.Text = "" -- Will be updated
	titleLabel.LayoutOrder = 1 -- PALING ATAS
	titleLabel.Parent = mainFrame

	-- ROW 2: PLAYER NAME (Bigger, prominent) - DI BAWAH TITLE
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.BackgroundTransparency = 1 -- TRANSPARENT
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextSize = 20
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255) -- PUTIH
	nameLabel.TextStrokeTransparency = 0.5 -- Stroke tidak terlalu tebal
	nameLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0) -- Stroke hitam
	nameLabel.Text = displayName
	nameLabel.LayoutOrder = 2 -- DI BAWAH TITLE
	nameLabel.Parent = mainFrame

	-- ROW 3: MONEY (Left) | FISH CAUGHT (Right)
	local statsRow = Instance.new("Frame")
	statsRow.Name = "StatsRow"
	statsRow.Size = UDim2.new(1, 0, 0, 16)
	statsRow.BackgroundTransparency = 1 -- TRANSPARENT
	statsRow.LayoutOrder = 3
	statsRow.Parent = mainFrame
	
	-- Fish Caught (Left side) - KIRI
	local fishLabel = Instance.new("TextLabel")
	fishLabel.Name = "FishLabel"
	fishLabel.Size = UDim2.new(0.48, 0, 1, 0)
	fishLabel.Position = UDim2.new(0, 0, 0, 0)
	fishLabel.BackgroundTransparency = 1 -- TRANSPARENT
	fishLabel.Font = Enum.Font.FredokaOne
	fishLabel.TextSize = 13
	fishLabel.TextColor3 = Color3.fromRGB(100, 180, 255) -- Blue color for fish
	fishLabel.TextStrokeTransparency = 0.5
	fishLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	fishLabel.TextXAlignment = Enum.TextXAlignment.Left -- RATA KIRI
	fishLabel.Text = "🐟 0"
	fishLabel.Parent = statsRow
	
	-- Money (Right side) - KANAN
	local moneyLabel = Instance.new("TextLabel")
	moneyLabel.Name = "MoneyLabel"
	moneyLabel.Size = UDim2.new(0.48, 0, 1, 0)
	moneyLabel.Position = UDim2.new(0.52, 0, 0, 0)
	moneyLabel.BackgroundTransparency = 1 -- TRANSPARENT
	moneyLabel.Font = Enum.Font.FredokaOne
	moneyLabel.TextSize = 13
	moneyLabel.TextColor3 = COLORS.MoneyColor
	moneyLabel.TextStrokeTransparency = 0.5
	moneyLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	moneyLabel.TextXAlignment = Enum.TextXAlignment.Left -- RATA KIRI
	moneyLabel.Text = "💰 $0"
	moneyLabel.Parent = statsRow

	-- DISTANCE CULLING (RunService)
	local camera = workspace.CurrentCamera
	local distanceConnection
	
	distanceConnection = RunService.Heartbeat:Connect(function()
		if not head or not head.Parent then
			distanceConnection:Disconnect()
			return
		end
		
		if camera then
			local distance = (camera.CFrame.Position - head.Position).Magnitude
			billboard.Enabled = distance <= MAX_VISIBLE_DISTANCE
		end
	end)

	return billboard
end

-- title display (NEW STRUCTURE v3 - TEXT ONLY)
local function updateTitleDisplay(character, titleName)
	-- Early return if titleName is nil or empty
	if not titleName or titleName == "" then
		warn("[TITLE CLIENT] updateTitleDisplay called with nil/empty titleName")
		return
	end
	
	local head = character:FindFirstChild("Head")
	if not head then return end

	local billboard = head:FindFirstChild("TitleBillboard")
	if not billboard then return end

	local mainFrame = billboard:FindFirstChild("MainFrame")
	if not mainFrame then return end

	local titleLabel = mainFrame:FindFirstChild("TitleLabel")
	if not titleLabel then return end

	-- Get title data from config
	local titleData = nil

	-- Check Fisherman Titles first
	for _, data in ipairs(TitleConfig.FishermanTitles or {}) do
		if data.Name == titleName then
			titleData = data
			break
		end
	end

	-- If not found, check Special Titles
	if not titleData and TitleConfig.SpecialTitles[titleName] then
		local specialData = TitleConfig.SpecialTitles[titleName]
		titleData = {
			Name = titleName,
			DisplayName = specialData.DisplayName,
			Color = specialData.Color,
			Icon = specialData.Icon
		}
	end

	if titleData then
		-- Show title text (only prepend icon if not empty)
		local displayText = titleData.DisplayName
		if titleData.Icon and titleData.Icon ~= "" then
			displayText = titleData.Icon .. " " .. titleData.DisplayName
		end
		titleLabel.Text = displayText
		titleLabel.TextColor3 = titleData.Color
		titleLabel.Visible = true
	else
		-- Fallback if title not found
		warn(string.format("[TITLE CLIENT] Unknown title: %s", tostring(titleName)))
		titleLabel.Text = titleName -- Show raw name as fallback
		titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		titleLabel.Visible = true
	end

	print(string.format("[TITLE CLIENT] Updated title display for %s: %s", character.Name, tostring(titleName)))
end


-- money display (NEW STRUCTURE v3)
local function updateMoneyDisplay(character, money)
	local head = character:FindFirstChild("Head")
	if not head then return end

	local billboard = head:FindFirstChild("TitleBillboard")
	if not billboard then return end

	local mainFrame = billboard:FindFirstChild("MainFrame")
	if not mainFrame then return end

	local statsRow = mainFrame:FindFirstChild("StatsRow")
	if not statsRow then return end

	local moneyLabel = statsRow:FindFirstChild("MoneyLabel")
	if not moneyLabel then return end

	local formattedMoney = "$" .. tostring(money)
	if money >= 1000000 then
		formattedMoney = "$" .. string.format("%.1fm", money / 1000000)
	elseif money >= 1000 then
		formattedMoney = "$" .. string.format("%.1fk", money / 1000)
	end

	moneyLabel.Text = "💰 " .. formattedMoney
end

-- fish caught display (NEW)
local function updateFishCaughtDisplay(character, fishCaught)
	local head = character:FindFirstChild("Head")
	if not head then return end

	local billboard = head:FindFirstChild("TitleBillboard")
	if not billboard then return end

	local mainFrame = billboard:FindFirstChild("MainFrame")
	if not mainFrame then return end

	local statsRow = mainFrame:FindFirstChild("StatsRow")
	if not statsRow then return end

	local fishLabel = statsRow:FindFirstChild("FishLabel")
	if not fishLabel then return end

	local formattedFish = tostring(fishCaught or 0)
	if (fishCaught or 0) >= 1000000 then
		formattedFish = string.format("%.1fm", fishCaught / 1000000)
	elseif (fishCaught or 0) >= 1000 then
		formattedFish = string.format("%.1fk", fishCaught / 1000)
	end

	fishLabel.Text = "🐟 " .. formattedFish
end

-- NOTE: getPlayerCountry function removed - not used in new text-only design


-- Setup player title (SIMPLIFIED - no more flag)
local function setupPlayerTitle(targetPlayer)
	local function onCharacterAdded(character)
		local billboard = createTitleBillboard(character)
		if not billboard then return end

		-- money (from leaderstats, not direct player child)
		local leaderstats = targetPlayer:FindFirstChild("leaderstats") or targetPlayer:WaitForChild("leaderstats", 10)
		local moneyValue = leaderstats and leaderstats:FindFirstChild("Money")
		if moneyValue then
			updateMoneyDisplay(character, moneyValue.Value)
			moneyValue:GetPropertyChangedSignal("Value"):Connect(function()
				updateMoneyDisplay(character, moneyValue.Value)
			end)
		end
		
		-- fish caught
		local fishCaughtValue = targetPlayer:FindFirstChild("TotalFishCaught") or targetPlayer:FindFirstChild("FishCaught")
		if fishCaughtValue then
			updateFishCaughtDisplay(character, fishCaughtValue.Value)
			fishCaughtValue:GetPropertyChangedSignal("Value"):Connect(function()
				updateFishCaughtDisplay(character, fishCaughtValue.Value)
			end)
		end

		-- Request title from server
		task.spawn(function()
			task.wait(2)

			local success, title = pcall(function()
				return getTitleFunc:InvokeServer(targetPlayer)
			end)

			if success and title and title ~= "" then
				playerTitles[targetPlayer] = title
				if character and character.Parent then
					updateTitleDisplay(character, title)
				end
				print(string.format("[TITLE CLIENT] Got title for %s: %s", targetPlayer.Name, tostring(title)))
			end
		end)
	end

	targetPlayer.CharacterAdded:Connect(onCharacterAdded)
	if targetPlayer.Character then
		onCharacterAdded(targetPlayer.Character)
	end
end

-- Listen for title updates (self)
updateTitleEvent.OnClientEvent:Connect(function(titleName)
	-- Better nil handling
	local titleStr = titleName and tostring(titleName) or "None"
	print(string.format("[TITLE CLIENT] Received title update for SELF: %s", titleStr))
	
	if titleName and titleName ~= "" then
		playerTitles[player] = titleName
		if player.Character then
			updateTitleDisplay(player.Character, titleName)
		end
	else
		-- Handle unequip (nil title)
		playerTitles[player] = nil
		if player.Character then
			local head = player.Character:FindFirstChild("Head")
			if head then
				local billboard = head:FindFirstChild("TitleBillboard")
				if billboard then
					local mainFrame = billboard:FindFirstChild("MainFrame")
					if mainFrame then
						local titleLabel = mainFrame:FindFirstChild("TitleLabel")
						if titleLabel then
							titleLabel.Text = ""
							titleLabel.Visible = false
						end
					end
				end
			end
		end
	end
end)


-- Listen for other players' title updates
updateOtherPlayerTitleEvent.OnClientEvent:Connect(function(targetPlayer, titleName)
	-- Comprehensive nil checks to prevent string.format error
	if not targetPlayer then
		warn("[TITLE CLIENT] Received nil targetPlayer in title update")
		return
	end
	
	-- Ensure targetPlayer is still valid (not left the game)
	if not targetPlayer:IsA("Player") or not targetPlayer.Parent then
		warn("[TITLE CLIENT] Target player is invalid or left the game")
		return
	end
	
	local titleStr = titleName and tostring(titleName) or "None"
	print(string.format("[TITLE CLIENT] Received title update for %s: %s", targetPlayer.Name, titleStr))

	if targetPlayer ~= player then
		if titleName and titleName ~= "" then
			playerTitles[targetPlayer] = titleName
			if targetPlayer.Character then
				updateTitleDisplay(targetPlayer.Character, titleName)
			end
		else
			-- Handle unequip (nil title) for other player
			playerTitles[targetPlayer] = nil
			if targetPlayer.Character then
				local head = targetPlayer.Character:FindFirstChild("Head")
				if head then
					local billboard = head:FindFirstChild("TitleBillboard")
					if billboard then
						local mainFrame = billboard:FindFirstChild("MainFrame")
						if mainFrame then
							local titleLabel = mainFrame:FindFirstChild("TitleLabel")
							if titleLabel then
								titleLabel.Text = ""
								titleLabel.Visible = false
							end
						end
					end
				end
			end
		end
	end
end)

-- Setup for all players
for _, targetPlayer in ipairs(Players:GetPlayers()) do
	setupPlayerTitle(targetPlayer)
end

Players.PlayerAdded:Connect(setupPlayerTitle)

print("[TITLE CLIENT] System loaded")
end

function TitleController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[TitleController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function TitleController:KnitStart()
    startUiBlock("TitleManagerLegacy", runTitleManagerLegacyUI)
    startUiBlock("TitleLegacy", runTitleLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[TITLECONTROLLER] Started (UI duplicated from legacy)")
    end
end

function TitleController:Destroy() self._trove:Destroy() end
return TitleController
