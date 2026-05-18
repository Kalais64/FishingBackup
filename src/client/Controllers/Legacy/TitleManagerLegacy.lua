-- Legacy module wrapper (auto-generated)
return function()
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local DEBUG_ENABLED = false -- Set to true to enable debug output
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
			equippedLabel.Text = string.format("🏷️ Equipped: %s %s", titleInfo.Icon, titleInfo.DisplayName)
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
		if child:IsA("Frame") then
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

function fetchTitles()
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
	container.Visible = false -- hidden temporarily
	container.LayoutOrder = 5
	container.BackgroundTransparency = 1
	container.Parent = rightFrame

	titleManagerButton = container:FindFirstChild("ImageButton")
	local textLbl = container:FindFirstChild("TextLabel")

	if titleManagerButton then
		titleManagerButton.Image = "rbxassetid://18929686504"
		titleManagerButton.BackgroundTransparency = 1
	end
	if textLbl then textLbl.Text = "Titles" end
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
