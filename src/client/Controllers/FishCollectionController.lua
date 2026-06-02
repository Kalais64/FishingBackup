-- FISHCOLLECTIONCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local FishCollectionController = Knit.CreateController({ Name = "FishCollectionController", _trove = Janitor.new() })

local function runFishCollectionLegacyUI()
local updateInventoryDisplay, updateIndexDisplay

--[[
    FISH COLLECTION CLIENT (ADAPTIVE VERSION)
    Place in StarterPlayerScripts
    
    UI for Fish Inventory and Fish Index (Pokedex-style)
    - Inventory: Fish player owns, can hold
    - Index: All fish types, discovered/undiscovered
    
    Fully adaptive layout.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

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

local modulesFolder = ReplicatedStorage:WaitForChild("Modules")
local FishConfig = require(modulesFolder:WaitForChild("FishConfig"))
local PowerSystem = require(modulesFolder:WaitForChild("PowerSystem"))
local FishInventorySerializer = require(modulesFolder:WaitForChild("FishInventorySerializer"))

-- Wait for remotes
local remoteFolder = ReplicatedStorage:WaitForChild("FishermanShopRemotes", 10)
if not remoteFolder then
	warn("[FISH COLLECTION] FishermanShopRemotes not found!")
	return
end

local getFishInventoryFunc = remoteFolder:WaitForChild("GetFishInventory", 5)
local getDiscoveredFishFunc = remoteFolder:WaitForChild("GetDiscoveredFish", 5)
local fishSoldEvent = remoteFolder:FindFirstChild("FishSold")
local fishCaughtEvent = ReplicatedStorage:WaitForChild("FishCaughtEvent", 5)

-- State
local isOpen = false
local currentTab = "Inventory"
local currentSort = "Rarity"
local currentFilter = "All"
local fishInventoryData = nil
local fishIndexData = nil

local FILTERS = {
	{ Name = "All", DisplayName = "All", LayoutOrder = 1 },
	{ Name = "Sea", DisplayName = "Sea", LayoutOrder = 2 },
	{ Name = "Lost Whale Island", DisplayName = "Lost Whale Island", LayoutOrder = 3 },
	{ Name = "Bamboo Island", DisplayName = "Bamboo Island", LayoutOrder = 4 },
	{ Name = "Bora Reef Island", DisplayName = "Bora Reef Island", LayoutOrder = 5 },
	{ Name = "Iceberg Island", DisplayName = "Iceberg Island", LayoutOrder = 6 }
}

-- Fish holding state
local isHoldingFish = false
local heldFishTool = nil
local previouslyHeldRod = nil

-- Colors (SAME AS SHOP / INVENTORY STYLE)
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
	Warning = Color3.fromRGB(255, 200, 50),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(50, 50, 55),
	Common = Color3.fromRGB(180, 180, 180),
	Uncommon = Color3.fromRGB(100, 255, 100),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(200, 100, 255),
	Legendary = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100),
	-- Alias untuk kompatibilitas kode lama
	CardBg = Color3.fromRGB(25, 25, 28),
	CardBgDark = Color3.fromRGB(20, 20, 23),
}

local RARITY_ORDER = {
	Common = 1,
	Uncommon = 2,
	Rare = 3,
	Epic = 4,
	Legendary = 5,
	Mythic = 6,
	Secret = 7,
	Monster = 8,
}

print("[FISH COLLECTION] Starting initialization (ADAPTIVE VERSION)...")

-- HELPER FUNCTIONS

local function createCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	return corner
end

local function getRarityColor(rarity)
	return COLORS[rarity] or COLORS.Common
end

local function getFishConfigEntry(fishId)
	if not fishId then
		return nil
	end

	return FishConfig.Fish[fishId]
end

local function getFishDisplayName(fishData)
	local fishConfig = getFishConfigEntry(fishData and fishData.FishId)
	return (fishData and fishData.Name) or (fishConfig and fishConfig.Name) or (fishData and fishData.FishId) or "Unknown Fish"
end

local function getFishDisplayRarity(fishData)
	local fishConfig = getFishConfigEntry(fishData and fishData.FishId)
	return (fishData and fishData.Rarity) or (fishConfig and fishConfig.Rarity) or "Common"
end

local function getFishDisplayValue(fishData)
	local fishConfig = getFishConfigEntry(fishData and fishData.FishId)
	if fishData then
		if fishData.TotalValue ~= nil then
			return fishData.TotalValue
		end
		if fishData.Price ~= nil then
			return fishData.Price
		end
	end

	return (fishConfig and fishConfig.Price) or 0
end

local function buildDisplayFishList(sourceList)
	local fishList = {}
	if type(sourceList) ~= "table" then
		return fishList
	end

	for _, fishData in ipairs(FishInventorySerializer.ExpandFishList(sourceList)) do
		if type(fishData) == "table" and fishData.FishId then
			local normalized = {}
			for key, value in pairs(fishData) do
				normalized[key] = value
			end
			normalized.Count = tonumber(normalized.Count) or 1
			if normalized.MaxWeight == nil and normalized.Weight ~= nil then
				normalized.MaxWeight = normalized.Weight
			end
			if normalized.MaxWeightFormatted == nil and normalized.WeightFormatted ~= nil then
				normalized.MaxWeightFormatted = normalized.WeightFormatted
			end

			local fishConfig = getFishConfigEntry(normalized.FishId)
			normalized.Name = getFishDisplayName(normalized)
			normalized.Rarity = getFishDisplayRarity(normalized)
			if normalized.Price == nil and fishConfig then
				normalized.Price = fishConfig.Price or 0
			end
			if normalized.TotalValue == nil then
				normalized.TotalValue = (normalized.Price or 0) * normalized.Count
			end
			if normalized.FishPower == nil and fishConfig then
				normalized.FishPower = fishConfig.FishPower or 0
			end
			table.insert(fishList, normalized)
		else
			warn("[FISH COLLECTION] Skipping invalid fish record in display list")
		end
	end

	return fishList
end

local function compareFishNamesAscending(a, b)
	local nameA = getFishDisplayName(a)
	local nameB = getFishDisplayName(b)
	if nameA == nameB then
		local weightA = tonumber(a.MaxWeight) or tonumber(a.Weight) or 0
		local weightB = tonumber(b.MaxWeight) or tonumber(b.Weight) or 0
		if weightA == weightB then
			return tostring(a.InstanceId or "") < tostring(b.InstanceId or "")
		end
		return weightA > weightB
	end
	return nameA < nameB
end

local function formatMoney(amount)
	if amount >= 1000000 then
		return string.format("$%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fK", amount / 1000)
	else
		return "$" .. amount
	end
end

-- MOBILE DETECTION
local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled





-- CREATE UI

local screenGui = playerGui:WaitForChild("FishCollectionGUI")
screenGui.Enabled = true
local mainPanel = screenGui:WaitForChild("MainPanel")
local headerFrame = mainPanel:WaitForChild("Header")
local closeButton = headerFrame:WaitForChild("CloseButton")
local tabFrame = mainPanel:WaitForChild("TabFrame")
local inventoryTabBtn = tabFrame:WaitForChild("InventoryTab")
local indexTabBtn = tabFrame:WaitForChild("IndexTab")

local sortButton = mainPanel:WaitForChild("SortButton")
local sortPopup = mainPanel:WaitForChild("SortPopup")
local contentFrame = mainPanel:WaitForChild("ContentFrame")
local contentGrid = contentFrame:WaitForChild("ContentGrid")
local statsBar = mainPanel:WaitForChild("StatsBar")
local totalValueLabel = statsBar:WaitForChild("TotalValue")
local discoveredLabel = statsBar:WaitForChild("Discovered")

local templatesFolder = screenGui:WaitForChild("Templates")
local fishCardTemplate = templatesFolder:WaitForChild("FishCardTemplate")

local contentGridLayout = contentGrid
if contentGridLayout and contentGridLayout:IsA("UIGridLayout") then
	contentGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
end

-- Hide SortPopup initially
sortPopup.Visible = false

-- Connect sort button actions to existing UI buttons
local sortButtons = {
	Name = sortPopup:WaitForChild("Name", 5),
	Price = sortPopup:WaitForChild("Price", 5),
	Rarity = sortPopup:WaitForChild("Rarity", 5),
}

for optionName, btn in pairs(sortButtons) do
	if btn then
		btn.MouseButton1Click:Connect(function()
			currentSort = optionName
			sortPopup.Visible = false
			if currentTab == "Inventory" then
				updateInventoryDisplay()
			end
		end)
	end
end

sortButton.MouseButton1Click:Connect(function()
	sortPopup.Visible = not sortPopup.Visible
end)

-- FILTER GUI SETUP
local filterFrame = mainPanel:WaitForChild("Filter")
local filterScrollingFrame = filterFrame:WaitForChild("ScrollingFrame")
local selectedFilterTemplate = templatesFolder:FindFirstChild("SelectedFIlterTemplate") or templatesFolder:FindFirstChild("SelectedFilterTemplate")
local normalFilterTemplate = templatesFolder:FindFirstChild("NormalFilterTemplate")

local filterListLayout = filterScrollingFrame:FindFirstChildOfClass("UIListLayout")
if filterListLayout then
	filterListLayout.SortOrder = Enum.SortOrder.LayoutOrder
end

local function updateFilterButtons()
	-- Clear existing filter buttons
	for _, child in ipairs(filterScrollingFrame:GetChildren()) do
		if child:IsA("GuiObject") then
			child:Destroy()
		end
	end
	
	for _, filter in ipairs(FILTERS) do
		local isSelected = (currentFilter == filter.Name)
		local template = isSelected and selectedFilterTemplate or normalFilterTemplate
		if template then
			local btn = template:Clone()
			btn.Name = filter.Name .. "FilterBtn"
			btn.LayoutOrder = filter.LayoutOrder
			btn.Visible = true
			
			local label = btn:FindFirstChild("ButtonLabel")
			if label then
				label.Text = filter.DisplayName
			end
			
			btn.MouseButton1Click:Connect(function()
				if currentFilter ~= filter.Name then
					currentFilter = filter.Name
					updateFilterButtons()
					if currentTab == "Inventory" then
						updateInventoryDisplay()
					else
						updateIndexDisplay()
					end
				end
			end)
			
			btn.Parent = filterScrollingFrame
		end
	end
end

updateFilterButtons()


-- HOLD FISH FUNCTION

local function holdFish(fishData)
	if type(fishData) ~= "table" then return end
	local fishId = fishData.FishId
	local fishName = getFishDisplayName(fishData)
	local targetInstanceId = fishData.InstanceId
	local character = player.Character
	if not character then return end

	local humanoid = character:FindFirstChild("Humanoid")
	local backpack = player:FindFirstChild("Backpack")
	if not humanoid or not backpack then return end

	-- Search name variants (handles spaces vs underscores)
	local searchNames = {
		fishName,
		fishName:gsub(" ", "_"),
		fishName:gsub("_", " "),
		fishId,
	}

	local function matchesFishTool(tool)
		if not tool:IsA("Tool") then
			return false
		end

		if tool:GetAttribute("IsFishTool") then
			if type(targetInstanceId) == "string" and targetInstanceId ~= "" then
				return tool:GetAttribute("FishInstanceId") == targetInstanceId
			end
			return tool:GetAttribute("FishId") == fishId
		end

		for _, searchName in ipairs(searchNames) do
			if tool.Name == searchName then
				return true
			end
		end

		return false
	end

	-- Find an unequipped copy in backpack
	local fishToolInBackpack = nil
	for _, tool in ipairs(backpack:GetChildren()) do
		if matchesFishTool(tool) then
			fishToolInBackpack = tool
		end
		if fishToolInBackpack then break end
	end

	-- Find a copy currently held in character
	local fishToolInHand = nil
	for _, tool in ipairs(character:GetChildren()) do
		if matchesFishTool(tool) then
			fishToolInHand = tool
		end
		if fishToolInHand then break end
	end

	-- No tool of this type anywhere -> warn and reset state
	if not fishToolInBackpack and not fishToolInHand then
		warn(string.format("[FISH COLLECTION] Fish tool not found: %s", fishName))
		isHoldingFish = false
		heldFishTool = nil
		return
	end

	-- Toggle OFF only when the tool is already in hand AND there is no backup in
	-- backpack (i.e. only one copy of this fish). If there IS a copy in backpack,
	-- fall through and equip that one instead of unequipping.
	if fishToolInHand and not fishToolInBackpack then
		humanoid:UnequipTools()
		if previouslyHeldRod then
			local rodTool = backpack:FindFirstChild(previouslyHeldRod)
			if rodTool then
				humanoid:EquipTool(rodTool)
			end
			previouslyHeldRod = nil
		end
		isHoldingFish = false
		heldFishTool = nil
		print("[FISH COLLECTION] Unequipped fish:", fishName)
		return
	end

	-- Save the currently held rod so we can restore it later
	local currentTool = character:FindFirstChildOfClass("Tool")
	if currentTool and (currentTool.Name:find("Rod") or currentTool.Name:find("FishingRod")) then
		previouslyHeldRod = currentTool.Name
	elseif not isHoldingFish then
		previouslyHeldRod = nil
	end

	-- Equip the fish from backpack (UnequipTools moves any held tool back first)
	humanoid:UnequipTools()
	task.wait(0.05)
	humanoid:EquipTool(fishToolInBackpack)
	isHoldingFish = true
	heldFishTool = fishToolInBackpack
	print("[FISH COLLECTION] Equipped fish:", fishName)
end

-- FISH CARD CREATION (ADAPTIVE)

local function createFishCard(fishData, isInventory, isDiscovered)
	local card = fishCardTemplate:Clone()
	card.Visible = true
	local fishName = getFishDisplayName(fishData)
	local fishRarity = getFishDisplayRarity(fishData)
	card.Name = "FishCard_" .. tostring(fishData.FishId or fishName)
	local rarityColor = getRarityColor(fishRarity)

	-- Set 2D Thumbnail directly from config without generating 3D Viewports
	local thumbnail = card.ImageContainer:FindFirstChild("Thumbnail")
	if thumbnail then
		thumbnail.Visible = true
		
		-- Fetch real image ID from server-sent data, client proxy, or default fallback
		local imageId = fishData.ImageID
		if not imageId or imageId == "" then
			local fishConfig = getFishConfigEntry(fishData.FishId)
			imageId = fishConfig and fishConfig.ImageID
		end
		if not imageId or imageId == "" then
			imageId = FishConfig.GetFishImage(fishData.FishId)
		end
		
		thumbnail.Image = imageId
		thumbnail.ImageColor3 = Color3.fromRGB(255, 255, 255) -- Show all images in full color
	end

	-- Destroy any leftover ViewportFrames inside the template
	local existingViewport = card.ImageContainer:FindFirstChild("FishViewport")
	if existingViewport then
		existingViewport:Destroy()
	end
	
	local count = tonumber(fishData.Count) or 1
	if card.ImageContainer:FindFirstChild("CountBadge") then
		card.ImageContainer.CountBadge.Visible = isInventory and count > 1
		card.ImageContainer.CountBadge.Text = "x" .. tostring(count)
	end
	
	card.NameLabel.Text = fishName

	card.RarityLabel.Text = fishRarity:upper()
	card.RarityLabel.TextColor3 = rarityColor -- "untuk rarity warna yang kamu ubah hanya warna text label rarity nya, jangna ubah apapun selain itu"
	
	if card:FindFirstChild("PowerBadge") then
		card.PowerBadge.Visible = false

		-- Weight badge: grouped inventory shows the best recorded weight for this fish type.
		if isInventory then
			local wStr = fishData.MaxWeightFormatted or fishData.WeightFormatted
			local w = fishData.MaxWeight or fishData.Weight
			if (wStr and wStr ~= "") or (type(w) == "number" and w > 0) then
				if not wStr or wStr == "" then
					wStr = w >= 1000 and string.format("%.2f t", w / 1000) or string.format("%.2f kg", w)
				end
				card.PowerBadge.Visible = true
				local powerLabel = card.PowerBadge:FindFirstChild("PowerLabel")
				if powerLabel and powerLabel:IsA("TextLabel") then
					powerLabel.Text = "⚖️ " .. wStr .. (count > 1 and " max" or "")
				end
			end
		end
	end
	
	if isDiscovered ~= false then
		card.PriceLabel.Text = isInventory and formatMoney(getFishDisplayValue(fishData)) or formatMoney(fishData.Price or getFishDisplayValue(fishData))
	else
		card.PriceLabel.Text = "???"
	end
	
	if isInventory then
		local clickBtn = card:FindFirstChild("ClickBtn")
		if clickBtn then
			clickBtn.Visible = true
			clickBtn.BackgroundTransparency = 1
			clickBtn.MouseButton1Click:Connect(function()
				holdFish(fishData)
			end)
		end
	end
	
	card.Parent = contentFrame
	return card
end

-- DISPLAY FUNCTIONS

local function clearContent()
	for _, child in ipairs(contentFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

updateInventoryDisplay = function()
	clearContent()
	sortButton.Visible = true
	
	if not fishInventoryData or not fishInventoryData.FishList then return end

	local fishList = buildDisplayFishList(fishInventoryData.FishList)
	
	if currentFilter ~= "All" then
		local filtered = {}
		for _, fish in ipairs(fishList) do
			local fishConfig = getFishConfigEntry(fish.FishId)
			local loc = fishConfig and fishConfig.Location or "Sea"
			if loc == currentFilter then
				table.insert(filtered, fish)
			end
		end
		fishList = filtered
	end
	
	if currentSort == "Rarity" then
		-- Low rarity dulu (Common -> Uncommon -> ... -> Monster)
		table.sort(fishList, function(a, b)
			local orderA = RARITY_ORDER[getFishDisplayRarity(a)] or 0
			local orderB = RARITY_ORDER[getFishDisplayRarity(b)] or 0
			if orderA == orderB then
				return compareFishNamesAscending(a, b)
			end
			return orderA < orderB
		end)
	elseif currentSort == "Price" then
		table.sort(fishList, function(a, b)
			local valueA = getFishDisplayValue(a)
			local valueB = getFishDisplayValue(b)
			if valueA == valueB then
				return compareFishNamesAscending(a, b)
			end
			return valueA > valueB
		end)
	elseif currentSort == "Weight" then
		table.sort(fishList, function(a, b)
			local weightA = tonumber(a.MaxWeight) or tonumber(a.Weight) or 0
			local weightB = tonumber(b.MaxWeight) or tonumber(b.Weight) or 0
			if weightA == weightB then
				return compareFishNamesAscending(a, b)
			end
			return weightA > weightB
		end)
	elseif currentSort == "Name" then
		table.sort(fishList, function(a, b)
			return compareFishNamesAscending(a, b)
		end)
	end
	
	for i, fishData in ipairs(fishList) do
		local card = createFishCard(fishData, true, true)
		if card then card.LayoutOrder = i end
	end
	
	-- Append 3 Empty frames at the end to prevent cut-off
	local emptyTemplate = templatesFolder:FindFirstChild("Empty")
	if emptyTemplate then
		for j = 1, 3 do
			local emptyFrame = emptyTemplate:Clone()
			emptyFrame.Name = "EmptySpace_" .. j
			emptyFrame.LayoutOrder = 999999 + j
			emptyFrame.Visible = true
			emptyFrame.Parent = contentFrame
		end
	end
	
	totalValueLabel.Text = "💰 Total Value: " .. formatMoney(fishInventoryData.TotalValue or 0)
	totalValueLabel.Visible = true
	discoveredLabel.Visible = false
end

updateIndexDisplay = function()
	clearContent()
	sortButton.Visible = false
	sortPopup.Visible = false
	
	if not fishIndexData or not fishIndexData.AllFish then return end

	local allFish = buildDisplayFishList(fishIndexData.AllFish)

	if currentFilter ~= "All" then
		local filtered = {}
		for _, fish in ipairs(allFish) do
			local fishConfig = getFishConfigEntry(fish.FishId)
			local loc = fishConfig and fishConfig.Location or "Sea"
			if loc == currentFilter then
				table.insert(filtered, fish)
			end
		end
		allFish = filtered
	end

	-- Sort Index: Common -> Uncommon -> Rare -> Epic -> Legendary -> Mythic -> Secret -> Monster
	table.sort(allFish, function(a, b)
		local orderA = RARITY_ORDER[getFishDisplayRarity(a)] or 0
		local orderB = RARITY_ORDER[getFishDisplayRarity(b)] or 0
		if orderA == orderB then
			return compareFishNamesAscending(a, b)
		end
		return orderA < orderB
	end)

	local discoveredCount = 0
	
	for i, fishData in ipairs(allFish) do
		local card = createFishCard(fishData, false, fishData.IsDiscovered)
		if card then card.LayoutOrder = i end
		if fishData.IsDiscovered then
			discoveredCount = discoveredCount + 1
		end
	end
	
	-- Append 3 Empty frames at the end to prevent cut-off
	local emptyTemplate = templatesFolder:FindFirstChild("Empty")
	if emptyTemplate then
		for j = 1, 3 do
			local emptyFrame = emptyTemplate:Clone()
			emptyFrame.Name = "EmptySpace_" .. j
			emptyFrame.LayoutOrder = 999999 + j
			emptyFrame.Visible = true
			emptyFrame.Parent = contentFrame
		end
	end
	
	totalValueLabel.Visible = false
	discoveredLabel.Visible = true
	discoveredLabel.Text = string.format("📖 Discovered: %d/%d", discoveredCount, #allFish)
end

-- DATA FETCHING

local function fetchInventory()
	if not getFishInventoryFunc then return end
	
	local success, data = pcall(function()
		return getFishInventoryFunc:InvokeServer()
	end)
	
	if success and data then
		fishInventoryData = data
		if currentTab == "Inventory" then
			updateInventoryDisplay()
		end
	end
end

local function fetchIndex()
	if not getDiscoveredFishFunc then return end
	
	local success, data = pcall(function()
		return getDiscoveredFishFunc:InvokeServer()
	end)
	
	if success and data then
		fishIndexData = data
		if currentTab == "Index" then
			updateIndexDisplay()
		end
	end
end

-- TAB SWITCHING

local function updateTabStyle(button, isActive)
	local stroke = button:FindFirstChildOfClass("UIStroke")
	local gradient = button:FindFirstChildOfClass("UIGradient")
	
	if isActive then
		button.BackgroundColor3 = Color3.fromRGB(15, 140, 120)
		
		if not stroke then
			stroke = Instance.new("UIStroke")
			stroke.Thickness = 1.2
			stroke.Parent = button
		end
		stroke.Color = Color3.fromRGB(160, 255, 235)
		stroke.Enabled = true
		
		if not gradient then
			gradient = Instance.new("UIGradient")
			gradient.Parent = button
		end
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(15, 140, 120)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 240, 210))
		})
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0),
			NumberSequenceKeypoint.new(1, 0)
		})
		gradient.Enabled = true
	else
		button.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
		
		if stroke then
			stroke.Enabled = false
		end
		
		if not gradient then
			gradient = Instance.new("UIGradient")
			gradient.Parent = button
		end
		gradient.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255, 255, 255)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255))
		})
		gradient.Transparency = NumberSequence.new({
			NumberSequenceKeypoint.new(0, 0.75),
			NumberSequenceKeypoint.new(1, 0.95)
		})
		gradient.Enabled = true
	end
end

local function switchTab(tab)
	currentTab = tab
	sortPopup.Visible = false
	
	if tab == "Inventory" then
		updateTabStyle(inventoryTabBtn, true)
		updateTabStyle(indexTabBtn, false)
		fetchInventory()
	else
		updateTabStyle(inventoryTabBtn, false)
		updateTabStyle(indexTabBtn, true)
		fetchIndex()
	end
end

inventoryTabBtn.MouseButton1Click:Connect(function()
	switchTab("Inventory")
end)

indexTabBtn.MouseButton1Click:Connect(function()
	switchTab("Index")
end)

-- HUD BUTTON
local hudGui = playerGui:WaitForChild("HUD", 10)
local leftFrame = hudGui and hudGui:FindFirstChild("Left")
local btnTemplate = leftFrame and leftFrame:FindFirstChild("ButtonTemplate")

local floatingButton = nil

if btnTemplate then
	local container = btnTemplate:Clone()
	container.Name = "FishCollectionBtn"
	container.Visible = true
	container.LayoutOrder = 2 -- di kiri, di atas AFK (3), di bawah Equip (1)
	container.BackgroundTransparency = 1
	container.Parent = leftFrame

	floatingButton = container:FindFirstChild("ImageButton")
	local textLbl = container:FindFirstChild("TextLabel")

	if floatingButton then
		floatingButton.Image = "rbxassetid://139034223680839"
		floatingButton.BackgroundTransparency = 1
	end
	if textLbl then textLbl.Text = "Fish" end
end

-- OPEN/CLOSE

local function togglePanel()
	isOpen = not isOpen
	mainPanel.Visible = isOpen
	
	if isOpen then
		switchTab(currentTab)
	end
end

if floatingButton then
	floatingButton.MouseButton1Click:Connect(togglePanel)
end
closeButton.MouseButton1Click:Connect(function()
	isOpen = false
	mainPanel.Visible = false
	sortPopup.Visible = false
end)

-- AUTO-REFRESH

if fishSoldEvent then
	fishSoldEvent.OnClientEvent:Connect(function(data)
		print("[FISH COLLECTION] Fish sold, refreshing...")
		fetchInventory()
	end)
end

-- Refresh when fish is caught (to update Index & Inventory)
if fishCaughtEvent then
	fishCaughtEvent.OnClientEvent:Connect(function(data)
		print("[FISH COLLECTION] Fish caught! Refreshing data if panel is active...")
		if isOpen then
			fetchInventory()
			fetchIndex()
		else
			-- If panel is closed, just clear cache so it fetches fresh data next time it opens
			fishInventoryData = nil
			fishIndexData = nil
		end
	end)
end

-- KEYBIND

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	
	if input.KeyCode == Enum.KeyCode.F then
		togglePanel()
	end
end)

print("[FISH COLLECTION] Loaded (ADAPTIVE VERSION) - Press F or click button to open")
end

function FishCollectionController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[FishCollectionController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function FishCollectionController:KnitStart()
    startUiBlock("FishCollectionLegacy", runFishCollectionLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[FISHCOLLECTIONCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function FishCollectionController:Destroy() self._trove:Destroy() end
return FishCollectionController
