-- INVENTORYCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local InventoryController = Knit.CreateController({ Name = "InventoryController", _trove = Janitor.new() })

local function runInventorySystemLegacyUI()
local fetchFishingData, fetchInventory, updateFishingTab, updateInventory

--[[
    INVENTORY CLIENT v3.0 - WITH TITLES TAB & EQUIP SYSTEM
    Place in StarterPlayerScripts/InventoryClientV3
    
    PENTING: Hapus script InventorySystemClient yang lama!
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

-- DISABLE DEFAULT BACKPACK/HOTBAR
-- Karena kita menggunakan sistem inventory custom, nonaktifkan hotbar Roblox default
local function disableDefaultBackpack()
	local success, err = pcall(function()
		StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
	end)
	
	if not success then
		-- Retry jika gagal (mungkin karena CoreGui belum ready)
		task.delay(1, function()
			pcall(function()
				StarterGui:SetCoreGuiEnabled(Enum.CoreGuiType.Backpack, false)
			end)
		end)
	else
		print("[INVENTORY] Default backpack/hotbar disabled")
	end
end

disableDefaultBackpack()

local Icon = require(ReplicatedStorage:WaitForChild("Icon"))
local InventoryConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("InventoryConfig"))

-- RemoteEvents
local inventoryRemotes = ReplicatedStorage:WaitForChild("InventoryRemotes", 10)
if not inventoryRemotes then
	warn("[INVENTORY CLIENT v3] InventoryRemotes not found!")
	return
end

local getInventoryFunc = inventoryRemotes:WaitForChild("GetInventory", 5)
local equipAuraEvent = inventoryRemotes:WaitForChild("EquipAura", 5)
local unequipAuraEvent = inventoryRemotes:WaitForChild("UnequipAura", 5)
local equipToolEvent = inventoryRemotes:WaitForChild("EquipTool", 5)
local unequipToolEvent = inventoryRemotes:WaitForChild("UnequipTool", 5)

if not equipAuraEvent or not unequipAuraEvent or not equipToolEvent or not unequipToolEvent then
	warn("[INVENTORY CLIENT v3] Inventory equip remotes incomplete - Aura/Tool equip disabled")
end

-- State
local currentCategory = "All"
local inventoryData = {
	OwnedAuras = {},
	OwnedTools = {},
	EquippedAura = nil,
	EquippedTool = nil
}

-- Colors (extend with rarity colors)
local COLORS = InventoryConfig.Colors
COLORS.Common = Color3.fromRGB(200, 200, 200)
COLORS.Uncommon = Color3.fromRGB(100, 255, 100)
COLORS.Rare = Color3.fromRGB(80, 150, 255)
COLORS.Epic = Color3.fromRGB(200, 100, 255)
COLORS.Legendary = Color3.fromRGB(255, 170, 0)

print("[INVENTORY CLIENT v4] Starting initialization...")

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

local function isRodHeld(rodId)
	local character = player.Character
	if not character then return false end
	local tool = character:FindFirstChildOfClass("Tool")
	if tool and tool:IsA("Tool") then
		return tool.Name == rodId or tool:GetAttribute("RodId") == rodId
	end
	return false
end

-- CREATE GUI

local screenGui = playerGui:WaitForChild("InventoryGUI_V3")
screenGui.Enabled = true

local mainPanel = screenGui:WaitForChild("MainPanel")
local header = mainPanel:WaitForChild("Header")
local closeBtn = header:WaitForChild("CloseButton")
local categoryFrame = mainPanel:WaitForChild("CategoryFrame")
local contentFrame = mainPanel:WaitForChild("ContentFrame")

local allContent = contentFrame:WaitForChild("AllContent")
local aurasContent = contentFrame:WaitForChild("AurasContent")
local toolsContent = contentFrame:WaitForChild("ToolsContent")
local rodsContent = contentFrame:WaitForChild("RodsContent")
local floatersContent = contentFrame:WaitForChild("FloatersContent")
local allScroll = allContent:WaitForChild("Scroll")
local aurasScroll = aurasContent:WaitForChild("Scroll")
local toolsScroll = toolsContent:WaitForChild("Scroll")
local rodsScroll = rodsContent:WaitForChild("Scroll")
local floatersScroll = floatersContent:WaitForChild("Scroll")

local templatesFolder = screenGui:WaitForChild("Templates")
local itemFrameTemplate = templatesFolder:WaitForChild("ItemFrameTemplate")

local categoryTabs = {}

-- Forward declarations (avoid implicit globals)
local updateInventory
local updateFishingTab
local fetchFishingData
local fetchInventory

local function setupCategoryTab(categoryName)
	local tab = categoryFrame:WaitForChild(categoryName .. "Tab")
	local content = contentFrame:WaitForChild(categoryName .. "Content")
	
	categoryTabs[categoryName] = {Button = tab, Content = content}

	tab.MouseButton1Click:Connect(function()
		for _, tabData in pairs(categoryTabs) do
			tabData.Content.Visible = false
			tabData.Button.BackgroundColor3 = COLORS.Button
		end

		content.Visible = true
		tab.BackgroundColor3 = COLORS.Accent
		currentCategory = categoryName

		if categoryName == "Rods" or categoryName == "Floaters" then
			updateFishingTab()
		else
			updateInventory()
		end
	end)
end

setupCategoryTab("All")
setupCategoryTab("Auras")
setupCategoryTab("Tools")
setupCategoryTab("Rods")
setupCategoryTab("Floaters")

closeBtn.MouseEnter:Connect(function()
	closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 55)
end)
closeBtn.MouseLeave:Connect(function()
	closeBtn.BackgroundColor3 = COLORS.Danger
end)
closeBtn.MouseButton1Click:Connect(function()
	mainPanel.Visible = false
end)


-- ADD LAYOUTS TO EXISTING SCROLL FRAMES
-- (Using scroll frames obtained via WaitForChild above - no duplicate Instance.new)

local allGrid = Instance.new("UIGridLayout")
allGrid.CellSize = UDim2.new(0, 100, 0, 120)
allGrid.CellPadding = UDim2.new(0, 10, 0, 10)
allGrid.SortOrder = Enum.SortOrder.LayoutOrder
allGrid.Parent = allScroll

local aurasGrid = Instance.new("UIGridLayout")
aurasGrid.CellSize = UDim2.new(0, 100, 0, 120)
aurasGrid.CellPadding = UDim2.new(0, 10, 0, 10)
aurasGrid.SortOrder = Enum.SortOrder.LayoutOrder
aurasGrid.Parent = aurasScroll

local toolsGrid = Instance.new("UIGridLayout")
toolsGrid.CellSize = UDim2.new(0, 100, 0, 120)
toolsGrid.CellPadding = UDim2.new(0, 10, 0, 10)
toolsGrid.SortOrder = Enum.SortOrder.LayoutOrder
toolsGrid.Parent = toolsScroll

local rodsGrid = Instance.new("UIGridLayout")
rodsGrid.CellSize = UDim2.new(0, 100, 0, 120)
rodsGrid.CellPadding = UDim2.new(0, 10, 0, 10)
rodsGrid.SortOrder = Enum.SortOrder.LayoutOrder
rodsGrid.Parent = rodsScroll

local rodsEmptyLabel = Instance.new("TextLabel")
rodsEmptyLabel.Size = UDim2.new(1, 0, 0, 100)
rodsEmptyLabel.BackgroundTransparency = 1
rodsEmptyLabel.Font = Enum.Font.Gotham
rodsEmptyLabel.Text = "No rods owned"
rodsEmptyLabel.TextColor3 = COLORS.TextSecondary
rodsEmptyLabel.TextSize = 14
rodsEmptyLabel.Visible = false
rodsEmptyLabel.Parent = rodsScroll

local floatersGrid = Instance.new("UIGridLayout")
floatersGrid.CellSize = UDim2.new(0, 100, 0, 120)
floatersGrid.CellPadding = UDim2.new(0, 10, 0, 10)
floatersGrid.SortOrder = Enum.SortOrder.LayoutOrder
floatersGrid.Parent = floatersScroll

local floatersEmptyLabel = Instance.new("TextLabel")
floatersEmptyLabel.Size = UDim2.new(1, 0, 0, 100)
floatersEmptyLabel.BackgroundTransparency = 1
floatersEmptyLabel.Font = Enum.Font.Gotham
floatersEmptyLabel.Text = "No floaters owned"
floatersEmptyLabel.TextColor3 = COLORS.TextSecondary
floatersEmptyLabel.TextSize = 14
floatersEmptyLabel.Visible = false
floatersEmptyLabel.Parent = floatersScroll

-- ITEM CREATION

local function createAuraItem(auraId, parentFrame)
	if not equipAuraEvent or not unequipAuraEvent then return nil end

	local frame = itemFrameTemplate:Clone()
	frame.Visible = true
	frame.Parent = parentFrame
	
	local isEquipped = inventoryData.EquippedAura == auraId
	frame.EquippedBadge.Visible = isEquipped
	
	frame.IconLabel.Text = "✨"
	frame.IconLabel.TextColor3 = COLORS.Accent
	
	frame.NameLabel.Text = auraId
	
	local btn = frame.ActionButton
	btn.BackgroundColor3 = isEquipped and COLORS.Danger or COLORS.Accent
	btn.Text = isEquipped and "Unequip" or "Equip"

	btn.MouseButton1Click:Connect(function()
		if isEquipped then
			unequipAuraEvent:FireServer()
		else
			equipAuraEvent:FireServer(auraId)
		end
		task.delay(0.25, fetchInventory)
	end)

	return frame
end

local function createToolItem(toolId, parentFrame)
	if not equipToolEvent or not unequipToolEvent then return nil end

	local frame = itemFrameTemplate:Clone()
	frame.Visible = true
	frame.Parent = parentFrame

	local isEquipped = inventoryData.EquippedTool == toolId
	frame.EquippedBadge.Visible = isEquipped

	frame.IconLabel.Text = "🔧"
	frame.IconLabel.TextColor3 = COLORS.Success

	frame.NameLabel.Text = toolId

	local btn = frame.ActionButton
	btn.BackgroundColor3 = isEquipped and COLORS.Danger or COLORS.Accent
	btn.Text = isEquipped and "Unequip" or "Equip"

	btn.MouseButton1Click:Connect(function()
		if isEquipped then
			unequipToolEvent:FireServer()
		else
			equipToolEvent:FireServer(toolId)
		end
		task.delay(0.25, fetchInventory)
	end)

	return frame
end

-- FUNCTIONS

updateInventory = function()
	for _, child in ipairs(allScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	for _, child in ipairs(aurasScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	for _, child in ipairs(toolsScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end

	if inventoryData.OwnedAuras then
		for _, auraId in ipairs(inventoryData.OwnedAuras) do
			if currentCategory == "All" or currentCategory == "Auras" then
				local targetParent = currentCategory == "All" and allScroll or aurasScroll
				createAuraItem(auraId, targetParent)
			end
		end
	end

	if inventoryData.OwnedTools then
		for _, toolId in ipairs(inventoryData.OwnedTools) do
			if currentCategory == "All" or currentCategory == "Tools" then
				local targetParent = currentCategory == "All" and allScroll or toolsScroll
				createToolItem(toolId, targetParent)
			end
		end
	end
end

-- FISHING TAB (RODS & FLOATERS)

-- Try to get RodShop remotes
local rodShopRemotes = ReplicatedStorage:FindFirstChild("RodShopRemotes")
local getOwnedItemsFunc = rodShopRemotes and rodShopRemotes:FindFirstChild("GetOwnedItems")
local equipRodEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipRod")
local equipFloaterEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipFloater")
local unequipFloaterEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("UnequipFloater")
local shopUpdatedEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("ShopUpdated")
local equipmentChangedEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipmentChanged")

-- Try to get RodShopConfig
local RodShopConfig = nil
pcall(function()
	RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))
end)

-- Fishing data
local fishingData = {
	OwnedRods = {},
	OwnedFloaters = {},
	EquippedRod = nil,
	EquippedFloater = nil
}

local function createRodItem(rodId, parentFrame)
	if not RodShopConfig then return nil end
	
	local rodData = RodShopConfig.GetRodById(rodId)
	if not rodData then return nil end
	
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = COLORS.Panel
	frame.BorderSizePixel = 0
	frame.Parent = parentFrame

	createCorner(10).Parent = frame
	
	local isEquipped = fishingData.EquippedRod == rodId
	
	-- Rarity stroke
	local rarityColor = COLORS[rodData.Rarity] or COLORS.Text
	createStroke(rarityColor, 2).Parent = frame

	local isActuallyHeld = isRodHeld(rodId)

	if isActuallyHeld then
		local equippedBadge = Instance.new("Frame")
		equippedBadge.Size = UDim2.new(0, 70, 0, 20)
		equippedBadge.Position = UDim2.new(0.5, 0, 0, 5)
		equippedBadge.AnchorPoint = Vector2.new(0.5, 0)
		equippedBadge.BackgroundColor3 = COLORS.Success
		equippedBadge.BorderSizePixel = 0
		equippedBadge.Parent = frame

		createCorner(6).Parent = equippedBadge

		local badgeLabel = Instance.new("TextLabel")
		badgeLabel.Size = UDim2.new(1, 0, 1, 0)
		badgeLabel.BackgroundTransparency = 1
		badgeLabel.Font = Enum.Font.GothamBold
		badgeLabel.Text = "EQUIPPED"
		badgeLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
		badgeLabel.TextSize = 10
		badgeLabel.Parent = equippedBadge
	end

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.new(1, 0, 0, 40)
	icon.Position = UDim2.new(0, 0, 0, 25)
	icon.BackgroundTransparency = 1
	icon.Font = Enum.Font.GothamBold
	icon.Text = "🎣"
	icon.TextColor3 = rarityColor
	icon.TextSize = 30
	icon.Parent = frame

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, -10, 0, 20)
	nameLabel.Position = UDim2.new(0, 5, 0, 70)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Text = rodData.DisplayName
	nameLabel.TextColor3 = COLORS.Text
	nameLabel.TextSize = 11
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Parent = frame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.9, 0, 0, 25)
	btn.Position = UDim2.new(0.5, 0, 1, -30)
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.BackgroundColor3 = isActuallyHeld and COLORS.Success or COLORS.Accent
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.Text = isActuallyHeld and "Equipped" or "Equip"
	btn.TextColor3 = COLORS.Text
	btn.TextSize = 12
	btn.AutoButtonColor = false
	btn.Parent = frame

	createCorner(6).Parent = btn

	if (not isEquipped or not isActuallyHeld) and equipRodEvent then
		btn.MouseButton1Click:Connect(function()
			equipRodEvent:FireServer(rodId)
			task.wait(0.3)
			fetchFishingData()
			updateFishingTab()
		end)
	end

	return frame
end

local function createFloaterItem(floaterId, parentFrame)
	if not RodShopConfig then return nil end
	
	local floaterData = RodShopConfig.GetFloaterById(floaterId)
	if not floaterData then return nil end
	
	local frame = Instance.new("Frame")
	frame.BackgroundColor3 = COLORS.Panel
	frame.BorderSizePixel = 0
	frame.Parent = parentFrame

	createCorner(10).Parent = frame
	
	local isEquipped = fishingData.EquippedFloater == floaterId
	
	-- Rarity stroke
	local rarityColor = COLORS[floaterData.Rarity] or COLORS.Text
	createStroke(rarityColor, 2).Parent = frame

	if isEquipped then
		local equippedBadge = Instance.new("Frame")
		equippedBadge.Size = UDim2.new(0, 70, 0, 20)
		equippedBadge.Position = UDim2.new(0.5, 0, 0, 5)
		equippedBadge.AnchorPoint = Vector2.new(0.5, 0)
		equippedBadge.BackgroundColor3 = COLORS.Success
		equippedBadge.BorderSizePixel = 0
		equippedBadge.Parent = frame

		createCorner(6).Parent = equippedBadge

		local badgeLabel = Instance.new("TextLabel")
		badgeLabel.Size = UDim2.new(1, 0, 1, 0)
		badgeLabel.BackgroundTransparency = 1
		badgeLabel.Font = Enum.Font.GothamBold
		badgeLabel.Text = "EQUIPPED"
		badgeLabel.TextColor3 = Color3.fromRGB(0, 0, 0)
		badgeLabel.TextSize = 10
		badgeLabel.Parent = equippedBadge
	end

	local icon = Instance.new("TextLabel")
	icon.Size = UDim2.new(1, 0, 0, 40)
	icon.Position = UDim2.new(0, 0, 0, 25)
	icon.BackgroundTransparency = 1
	icon.Font = Enum.Font.GothamBold
	icon.Text = "🎈"
	icon.TextColor3 = rarityColor
	icon.TextSize = 30
	icon.Parent = frame

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(1, -10, 0, 20)
	nameLabel.Position = UDim2.new(0, 5, 0, 70)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.Gotham
	nameLabel.Text = floaterData.DisplayName
	nameLabel.TextColor3 = COLORS.Text
	nameLabel.TextSize = 11
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Parent = frame

	local btn = Instance.new("TextButton")
	btn.Size = UDim2.new(0.9, 0, 0, 25)
	btn.Position = UDim2.new(0.5, 0, 1, -30)
	btn.AnchorPoint = Vector2.new(0.5, 0)
	btn.BorderSizePixel = 0
	btn.Font = Enum.Font.GothamBold
	btn.TextSize = 12
	btn.AutoButtonColor = false
	btn.Parent = frame

	createCorner(6).Parent = btn

	if isEquipped then
		-- Floater cannot be unequipped - show disabled "Equipped" button
		btn.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
		btn.Text = "Equipped"
		btn.TextColor3 = Color3.fromRGB(140, 140, 145)
		-- No click handler - button is intentionally disabled
	else
		btn.BackgroundColor3 = COLORS.Accent
		btn.Text = "Equip"
		btn.TextColor3 = COLORS.Text
		
		btn.MouseButton1Click:Connect(function()
			if equipFloaterEvent then
				equipFloaterEvent:FireServer(floaterId)
			end
			task.wait(0.3)
			fetchFishingData()
			updateFishingTab()
		end)
	end

	return frame
end

fetchFishingData = function()
	if not getOwnedItemsFunc then return end
	
	local success, data = pcall(function()
		return getOwnedItemsFunc:InvokeServer()
	end)
	
	if success and data then
		fishingData = data
	end
end

updateFishingTab = function()
	-- Clear rods scroll
	for _, child in ipairs(rodsScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	
	-- Clear floaters scroll
	for _, child in ipairs(floatersScroll:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	
	if currentCategory == "Rods" then
		if not fishingData.OwnedRods or #fishingData.OwnedRods == 0 then
			rodsEmptyLabel.Visible = true
		else
			rodsEmptyLabel.Visible = false
			for _, rodId in ipairs(fishingData.OwnedRods) do
				createRodItem(rodId, rodsScroll)
			end
		end
	elseif currentCategory == "Floaters" then
		if not fishingData.OwnedFloaters or #fishingData.OwnedFloaters == 0 then
			floatersEmptyLabel.Visible = true
		else
			floatersEmptyLabel.Visible = false
			for _, floaterId in ipairs(fishingData.OwnedFloaters) do
				createFloaterItem(floaterId, floatersScroll)
			end
		end
	end
end

-- FETCH DATA

fetchInventory = function()
	if not getInventoryFunc then return end

	local success, data = pcall(function()
		return getInventoryFunc:InvokeServer()
	end)

	if success and data then
		inventoryData = data
		updateInventory()
	end
end

-- HUD BUTTON
local hudGui = playerGui:WaitForChild("HUD", 10)
local rightFrame = hudGui and hudGui:FindFirstChild("Right")
local btnTemplate = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")

local inventoryButton = nil

if btnTemplate then
	local container = btnTemplate:Clone()
	container.Name = "InventoryBtn"
	container.Visible = false -- Hidden: inventory no longer used as main UI
	container.LayoutOrder = 1
	container.BackgroundTransparency = 1
	container.Parent = rightFrame

	inventoryButton = container:FindFirstChild("ImageButton")
	local textLbl = container:FindFirstChild("TextLabel")

	if inventoryButton then
		inventoryButton.Image = "rbxassetid://18929686504"
		inventoryButton.BackgroundTransparency = 1
	end
	if textLbl then textLbl.Text = "Inventory" end
end

-- OPEN/CLOSE

local function toggleInventory()
	if mainPanel.Visible then
		mainPanel.Visible = false
	else
		mainPanel.Visible = true
		fetchInventory()
		fetchFishingData()
	end
end

if inventoryButton then
	InventoryController._trove:Add(inventoryButton.MouseButton1Click:Connect(toggleInventory))
end

-- AUTO-REFRESH ON SERVER EVENTS

-- When player buys/equips something, auto-refresh fishing data
if shopUpdatedEvent then
	InventoryController._trove:Add(shopUpdatedEvent.OnClientEvent:Connect(function(itemType, itemId)
		print("[INVENTORY CLIENT] Shop updated, refreshing fishing data...")
		fetchFishingData()
		if currentCategory == "Rods" or currentCategory == "Floaters" then
			updateFishingTab()
		end
	end), "Disconnect")
end

if equipmentChangedEvent then
	InventoryController._trove:Add(equipmentChangedEvent.OnClientEvent:Connect(function(data)
		print("[INVENTORY CLIENT] Equipment changed, refreshing fishing data...")
		fetchFishingData()
		if currentCategory == "Rods" or currentCategory == "Floaters" then
			updateFishingTab()
		end
	end), "Disconnect")
end

-- CHARACTER LISTENERS

local characterJanitor = Janitor.new()
InventoryController._trove:Add(characterJanitor)

local function setupCharacterListeners(character)
	if not character then return end

	-- Disconnect old connections to avoid leak
	characterJanitor:Cleanup()

	local function onChildChanged()
		if mainPanel.Visible then
			if currentCategory == "Rods" then
				updateFishingTab()
			end
		end
	end
	characterJanitor:Add(character.ChildAdded:Connect(onChildChanged))
	characterJanitor:Add(character.ChildRemoved:Connect(onChildChanged))
end

InventoryController._trove:Add(player.CharacterAdded:Connect(setupCharacterListeners))
if player.Character then
	setupCharacterListeners(player.Character)
end

print("[INVENTORY CLIENT] Character listeners active")
print("[INVENTORY CLIENT v5] Loaded with Titles, Rods & Floaters tabs + Auto-refresh")
end

function InventoryController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[InventoryController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function InventoryController:KnitStart()
    startUiBlock("InventorySystemLegacy", runInventorySystemLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[INVENTORYCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function InventoryController:Destroy() self._trove:Destroy() end
return InventoryController
