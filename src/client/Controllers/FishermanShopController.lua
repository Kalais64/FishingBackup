-- FISHERMANSHOPCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local FishermanShopController = Knit.CreateController({ Name = "FishermanShopController", _trove = Janitor.new() })

local function runFishermanShopLegacyUI()
local updateCartDisplay, updateCartInfo, updateShopDisplay

--[[
    FISHERMAN SHOP CLIENT
    Place in StarterPlayerScripts
    
    UI for selling fish at the Fisherman Shop
    - ProximityPrompt interaction
    - Cart system with quantity slider
    - Fish disappears from list when added to cart
    - Two-step confirmation
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")
local ProximityPromptService = game:GetService("ProximityPromptService")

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
local SoundConfig = require(modulesFolder:WaitForChild("SoundConfig"))
local FishInventorySerializer = require(modulesFolder:WaitForChild("FishInventorySerializer"))
local HUDVisibilityManager = require(game.Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("HUDVisibilityManager"))

local HUD_HIDE_REASON = "FishermanShop"

-- FISH MODEL VIEWPORT
local fishModelsFolder = ReplicatedStorage:WaitForChild("FishModels", 10)

local function findFishModel(fishId)
	if not fishModelsFolder then 
		-- Try to find it again if it wasn't there at start
		fishModelsFolder = ReplicatedStorage:FindFirstChild("FishModels")
		if not fishModelsFolder then return nil end
	end
	for _, rarityFolder in fishModelsFolder:GetChildren() do
		local model = rarityFolder:FindFirstChild(fishId)
		if model then return model end
	end
	return nil
end

local function setupViewportFish(container, fishId)
	local model = findFishModel(fishId)
	if not model then return false end

	-- Create ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "FishViewport"
	viewport.Size = UDim2.new(1, 0, 1, 0)
	viewport.Position = UDim2.new(0, 0, 0, 0)
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = 2
	
	-- Better lighting for viewports
	viewport.Ambient = Color3.fromRGB(150, 150, 150)
	viewport.LightColor = Color3.fromRGB(255, 255, 255)
	viewport.LightDirection = Vector3.new(1, -1, -1)
	
	viewport.Parent = container

	-- Clone model
	local fishClone = model:Clone()

	-- Calculate bounding box for camera framing
	local cf, size = fishClone:GetBoundingBox()
	local maxDim = math.max(size.X, size.Y, size.Z)

	-- Position camera to frame the fish
	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Scriptable
	local dist = maxDim * 1.4
	cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, maxDim * 0.15, dist), cf.Position)
	cam.Parent = viewport
	viewport.CurrentCamera = cam

	fishClone.Parent = viewport

	-- Add light for extra visibility
	local ambient = Instance.new("PointLight")
	ambient.Brightness = 1
	ambient.Range = maxDim * 4
	ambient.Parent = cam

	return true
end

-- Wait for remotes
local remoteFolder = ReplicatedStorage:WaitForChild("FishermanShopRemotes", 10)
if not remoteFolder then
	warn("[FISHERMAN SHOP CLIENT] FishermanShopRemotes not found!")
	return
end

local getFishInventoryFunc = remoteFolder:WaitForChild("GetFishInventory", 5)
local sellFishEvent = remoteFolder:FindFirstChild("SellFish")
local sellAllFishEvent = remoteFolder:FindFirstChild("SellAllFish")
local sellSelectedFishEvent = remoteFolder:FindFirstChild("SellSelectedFish")
local fishSoldEvent = remoteFolder:FindFirstChild("FishSold")

-- State
local isShopOpen = false
local fishermanShop = nil
local fishermanPrompt = nil
local isCartOpen = false
local isQuantityPopupOpen = false
local fishInventoryData = nil
local shopEntries = {}
local shopEntryMap = {}
local cart = {} -- { [entryKey] = entry }
local selectedFilter = "All"
local currentSelectingFish = nil

-- Colors (SAME AS FISH COLLECTION)
local COLORS = {
	Background = Color3.fromRGB(15, 25, 40),
	CardBg = Color3.fromRGB(25, 40, 60),
	CardBgDark = Color3.fromRGB(15, 25, 35),
	Accent = Color3.fromRGB(50, 150, 220),
	Success = Color3.fromRGB(80, 200, 120),
	Danger = Color3.fromRGB(255, 80, 80),
	Warning = Color3.fromRGB(255, 200, 50),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(150, 170, 190),
	Common = Color3.fromRGB(180, 180, 180),
	Uncommon = Color3.fromRGB(100, 255, 100),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(200, 100, 255),
	Legendary = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100)
}

print("[FISHERMAN SHOP CLIENT] Starting initialization...")

-- HELPER FUNCTIONS

local function createCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	return corner
end

local function getRarityColor(rarity)
	return COLORS[rarity] or COLORS.Common
end

local function formatMoney(amount)
	if amount >= 1000000 then
		return string.format("$%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fK", amount / 1000)
	else
		return "$" .. tostring(amount)
	end
end

local function getCartTotal()
	local total = 0
	local count = 0
	for _, entry in pairs(cart) do
		if type(entry) == "table" then
			local itemCount = tonumber(entry.Count) or 1
			total += (tonumber(entry.Price) or 0) * itemCount
			count += itemCount
		end
	end
	return total, count
end

local function normalizeShopEntry(fishData, fallbackIndex)
	if type(fishData) ~= "table" or not fishData.FishId then
		return nil
	end

	return {
		EntryKey = tostring(fishData.InstanceId or fishData.EntryKey or (fishData.FishId .. ":" .. tostring(fallbackIndex))),
		FishId = fishData.FishId,
		InstanceId = fishData.InstanceId,
		Name = fishData.Name or fishData.FishId,
		Rarity = fishData.Rarity or "Common",
		Price = fishData.Price or 0,
		ImageID = fishData.ImageID,
		Count = tonumber(fishData.Count) or 1,
		Weight = tonumber(fishData.Weight or fishData.MaxWeight) or 0,
		WeightFormatted = fishData.WeightFormatted or fishData.MaxWeightFormatted,
		WeightTier = fishData.WeightTier,
	}
end

local function rebuildShopEntries()
	shopEntries = {}
	shopEntryMap = {}
	if not fishInventoryData or type(fishInventoryData.FishList) ~= "table" then
		return
	end

	for index, fishData in ipairs(FishInventorySerializer.ExpandFishList(fishInventoryData.FishList)) do
		local entry = normalizeShopEntry(fishData, index)
		if entry then
			table.insert(shopEntries, entry)
			shopEntryMap[entry.EntryKey] = entry
		end
	end

	table.sort(shopEntries, function(a, b)
		local rarityOrder = {
			Common = 1,
			Uncommon = 2,
			Rare = 3,
			Epic = 4,
			Legendary = 5,
			Mythic = 6,
			Secret = 7,
			Monster = 8,
		}
		local orderA = rarityOrder[a.Rarity] or 0
		local orderB = rarityOrder[b.Rarity] or 0
		if orderA ~= orderB then
			return orderA > orderB
		end
		if a.Weight ~= b.Weight then
			return a.Weight > b.Weight
		end
		if a.Name ~= b.Name then
			return a.Name < b.Name
		end
		return a.EntryKey < b.EntryKey
	end)
end

local function getAvailableEntriesForFish(fishId)
	local availableEntries = {}
	for _, entry in ipairs(shopEntries) do
		if entry.FishId == fishId and not cart[entry.EntryKey] then
			table.insert(availableEntries, entry)
		end
	end
	return availableEntries
end

local function getAvailableFishCount(fishId)
	return #getAvailableEntriesForFish(fishId)
end

-- RETRIEVE UI
local screenGui = playerGui:WaitForChild("FishermanShopGUI", 30)
if not screenGui then
	__warn("[FishermanShopController] 'FishermanShopGUI' tidak ditemukan di PlayerGui setelah 30 detik — jalankan SafeUIGen.lua di Studio untuk membuatnya. Shop UI dan proximity prompt toko dinonaktifkan.")
	return
end
screenGui.Enabled = true
local shopPanel = screenGui:WaitForChild("ShopPanel")
local headerFrame = shopPanel:WaitForChild("Header")
local titleLabel = headerFrame:WaitForChild("TitleLabel")
local closeButton = headerFrame:WaitForChild("CloseButton")

local filterFrame = shopPanel:WaitForChild("FilterFrame")
local filterButtons = {}
local filters = {"All", "Common", "Uncommon", "Rare", "Epic", "Legendary"}

for _, filterName in ipairs(filters) do
	local btn = filterFrame:WaitForChild("Filter_" .. filterName)
	filterButtons[filterName] = btn
	
	btn.MouseButton1Click:Connect(function()
		selectedFilter = filterName
		for name, button in pairs(filterButtons) do
			button.BackgroundColor3 = name == filterName and COLORS.Accent or COLORS.CardBg
			button.TextColor3 = name == filterName and COLORS.Text or COLORS.SubText
		end
		updateShopDisplay()
	end)
end

local contentFrame = shopPanel:WaitForChild("ContentFrame")
local actionBar = shopPanel:WaitForChild("ActionBar")

local cartInfoLabel = actionBar:WaitForChild("CartInfo")
local playerMoneyLabel = actionBar:WaitForChild("PlayerMoney")

local function updatePlayerMoney()
	local leaderstats = player:FindFirstChild("leaderstats")
	local moneyStat = leaderstats and leaderstats:FindFirstChild("Money")
	if moneyStat and (moneyStat:IsA("NumberValue") or moneyStat:IsA("IntValue") or moneyStat:IsA("DoubleConstrainedValue")) then
		playerMoneyLabel.Text = "💵 Your Money: " .. formatMoney(moneyStat.Value)
	end
end

local function setPlayerMoney(amount)
	playerMoneyLabel.Text = "💵 Your Money: " .. formatMoney(amount)
end

task.spawn(function()
	local leaderstats = player:WaitForChild("leaderstats", 10)
	if leaderstats then
		local moneyStat = leaderstats:WaitForChild("Money", 10)
		if moneyStat then
			updatePlayerMoney()
			moneyStat.Changed:Connect(updatePlayerMoney)
		end
	end
end)

local btnFrame = actionBar:WaitForChild("BtnFrame")
local sellAllBtn = btnFrame:WaitForChild("SellAll")
local viewCartBtn = btnFrame:WaitForChild("ViewCart")
local clearCartBtn = btnFrame:WaitForChild("ClearCart")

local quantityPopup = screenGui:WaitForChild("QuantityPopup")
local quantityTitle = quantityPopup:WaitForChild("QuantityTitle")
local quantityCloseBtn = quantityPopup:WaitForChild("QuantityCloseBtn")
local popupFishName = quantityPopup:WaitForChild("PopupFishName")
local popupAvailable = quantityPopup:WaitForChild("PopupAvailable")

local sliderFrame = quantityPopup:WaitForChild("SliderFrame")
local sliderFill = sliderFrame:WaitForChild("SliderFill")
local sliderKnob = sliderFrame:WaitForChild("SliderKnob")

local quantityDisplay = quantityPopup:WaitForChild("QuantityDisplay")
local maxBtn = quantityPopup:WaitForChild("MaxBtn")
local popupAddBtn = quantityPopup:WaitForChild("PopupAddBtn")

local selectedQuantity = 1
local maxQuantity = 1
local isDraggingSlider = false

local function updateSliderVisual(percent)
	percent = math.clamp(percent, 0, 1)
	sliderFill.Size = UDim2.new(percent, 0, 1, 0)
	sliderKnob.Position = UDim2.new(percent, -12, 0.5, -12)
	selectedQuantity = math.max(1, math.floor(percent * maxQuantity + 0.5))
	quantityDisplay.Text = "Quantity: " .. selectedQuantity
end

sliderKnob.MouseButton1Down:Connect(function()
	isDraggingSlider = true
end)

sliderFrame.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isDraggingSlider = true
		local relX = (input.Position.X - sliderFrame.AbsolutePosition.X) / sliderFrame.AbsoluteSize.X
		updateSliderVisual(relX)
	end
end)

game:GetService("UserInputService").InputChanged:Connect(function(input)
	if isDraggingSlider and input.UserInputType == Enum.UserInputType.MouseMovement then
		local relX = (input.Position.X - sliderFrame.AbsolutePosition.X) / sliderFrame.AbsoluteSize.X
		updateSliderVisual(relX)
	end
end)

game:GetService("UserInputService").InputEnded:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 then
		isDraggingSlider = false
	end
end)

maxBtn.MouseButton1Click:Connect(function()
	updateSliderVisual(1)
end)

quantityCloseBtn.MouseButton1Click:Connect(function()
	quantityPopup.Visible = false
	isQuantityPopupOpen = false
end)

local cartPanel = screenGui:WaitForChild("CartPanel")
local cartHeader = cartPanel:WaitForChild("CartHeader")
local cartTitle = cartHeader:WaitForChild("CartTitle")
local cartClose = cartHeader:WaitForChild("CartClose")
local cartContent = cartPanel:WaitForChild("CartContent")

local cartTotalFrame = cartPanel:WaitForChild("CartTotalFrame")
local cartTotalLabel = cartTotalFrame:WaitForChild("CartTotalLabel")

local cartActionFrame = cartPanel:WaitForChild("CartActionFrame")
local confirmSellBtn = cartActionFrame:WaitForChild("ConfirmSellBtn")
local discardCartBtn = cartActionFrame:WaitForChild("DiscardCartBtn")

local templatesFolder = screenGui:WaitForChild("Templates")
local shopFishCardTemplate = templatesFolder:WaitForChild("ShopFishCardTemplate")
local cartItemTemplate = templatesFolder:WaitForChild("CartItemTemplate")

-- FISH CARD FOR SHOP (SAME STYLE AS FISH COLLECTION)

local function createShopFishCard(fishData)
	if not fishData or not fishData.EntryKey or cart[fishData.EntryKey] then return nil end
	local available = getAvailableFishCount(fishData.FishId)
	
	local card = shopFishCardTemplate:Clone()
	card.Visible = true
	card.Name = "FishCard_" .. fishData.EntryKey:gsub("[^%w_]", "_")
	
	-- Enlarge card UI aesthetics dynamically
	local cardCorner = card:FindFirstChildOfClass("UICorner")
	if not cardCorner then
		cardCorner = Instance.new("UICorner")
		cardCorner.CornerRadius = UDim.new(0, 10)
		cardCorner.Parent = card
	else
		cardCorner.CornerRadius = UDim.new(0, 10)
	end
	
	if card:FindFirstChild("CardStroke") then
		card.CardStroke.Color = getRarityColor(fishData.Rarity)
		card.CardStroke.Thickness = 2 -- Thicker premium border
	end
	
	-- Follow Inventory logic: Prioritize 2D image icon if available
	local fishImage = card.ImageContainer:FindFirstChild("FishImage")
	local hasImage = fishData.ImageID and fishData.ImageID ~= ""
	
	if hasImage then
		-- Use 2D image
		if fishImage then
			fishImage.Image = fishData.ImageID
			fishImage.Visible = true
		end
		-- Remove any existing viewport
		local oldVp = card.ImageContainer:FindFirstChild("FishViewport")
		if oldVp then oldVp:Destroy() end
	else
		-- Try 3D viewport fallback
		local usedViewport = setupViewportFish(card.ImageContainer, fishData.FishId)
		if usedViewport then
			if fishImage then fishImage.Visible = false end
		else
			-- Last resort: fallback to placeholder image
			if fishImage then 
				fishImage.Image = FishConfig.GetFishImage(fishData.FishId) 
				fishImage.Visible = true
			end
		end
	end
	
	-- Position & Size elements programmatically to eliminate overlap
	card.ImageContainer.Size = UDim2.new(1, -16, 0, 110)
	card.ImageContainer.Position = UDim2.new(0, 8, 0, 8)
	card.ImageContainer.BorderSizePixel = 0
	
	card.ImageContainer.CountBadge.Visible = fishData.InstanceId == nil and available > 1
	card.ImageContainer.CountBadge.Text = "x" .. available
	
	card.NameLabel.Text = fishData.Name
	card.NameLabel.TextColor3 = getRarityColor(fishData.Rarity)
	card.NameLabel.Size = UDim2.new(1, -16, 0, 20)
	card.NameLabel.Position = UDim2.new(0, 8, 0, 126)
	card.NameLabel.Font = Enum.Font.GothamBold
	card.NameLabel.TextSize = 14
	card.NameLabel.TextXAlignment = Enum.TextXAlignment.Center
	
	card.PriceLabel.Text = formatMoney(fishData.Price or 0) .. " each"
	card.PriceLabel.Size = UDim2.new(1, -16, 0, 16)
	card.PriceLabel.Position = UDim2.new(0, 8, 0, 168)
	card.PriceLabel.Font = Enum.Font.Gotham
	card.PriceLabel.TextSize = 11
	card.PriceLabel.TextColor3 = COLORS.SubText or Color3.fromRGB(150, 170, 190)
	card.PriceLabel.TextXAlignment = Enum.TextXAlignment.Center

	-- Weight info for this exact fish entry.
	local maxW = fishData.Weight
	local maxWStr = fishData.WeightFormatted
	if type(maxW) == "number" and maxW > 0 then
		if not maxWStr or maxWStr == "" then
			if maxW >= 1000 then
				maxWStr = string.format("%.2f t", maxW / 1000)
			elseif maxW >= 10 then
				maxWStr = string.format("%.1f kg", maxW)
			else
				maxWStr = string.format("%.2f kg", maxW)
			end
		end
		local existingW = card:FindFirstChild("WeightLabel")
		if not existingW then
			existingW = Instance.new("TextLabel")
			existingW.Name = "WeightLabel"
			existingW.BackgroundTransparency = 1
			existingW.ZIndex = 3
			existingW.Parent = card
		end
		existingW.Size = UDim2.new(1, -16, 0, 16)
		existingW.Position = UDim2.new(0, 8, 0, 150)
		existingW.Font = Enum.Font.GothamMedium
		existingW.TextSize = 11
		existingW.TextXAlignment = Enum.TextXAlignment.Center
		existingW.TextColor3 = Color3.fromRGB(255, 200, 50)
		existingW.Text = "⚖️ " .. maxWStr
	else
		local existingW = card:FindFirstChild("WeightLabel")
		if existingW then existingW:Destroy() end
	end
	
	card.BtnContainer.Size = UDim2.new(1, -16, 0, 32)
	card.BtnContainer.Position = UDim2.new(0, 8, 0, 198)
	
	local quickAddBtn = card.BtnContainer.QuickAddBtn
	local qtyBtn = card.BtnContainer.QtyBtn

	-- Set clear button labels
	local ql = quickAddBtn:FindFirstChild("ButtonLabel")
	if ql then ql.Text = "🛒 +1" end
	local qql = qtyBtn:FindFirstChild("ButtonLabel")
	if qql then qql.Text = "📦 QTY" end

	-- Differentiate QtyBtn with orange color so its purpose is visually distinct
	qtyBtn.BackgroundColor3 = Color3.fromRGB(200, 120, 20)
	local qtyStroke = qtyBtn:FindFirstChildWhichIsA("UIStroke")
	if qtyStroke then qtyStroke.Color = Color3.fromRGB(255, 180, 60) end
	local qtyGrad = qtyBtn:FindFirstChildWhichIsA("UIGradient")
	if qtyGrad then
		qtyGrad.Color = ColorSequence.new{
			ColorSequenceKeypoint.new(0, Color3.fromRGB(220, 140, 30)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(180, 90, 10))
		}
	end

	-- Equal-width buttons (50/50 split)
	quickAddBtn.Size = UDim2.new(0.5, -4, 1, 0)
	quickAddBtn.Position = UDim2.new(0, 0, 0, 0)
	qtyBtn.Size = UDim2.new(0.5, -4, 1, 0)
	qtyBtn.Position = UDim2.new(0.5, 4, 0, 0)

	quickAddBtn.MouseButton1Click:Connect(function()
		if not cart[fishData.EntryKey] then
			cart[fishData.EntryKey] = fishData
			updateCartInfo()
			updateShopDisplay()
			
			local origColor = quickAddBtn.BackgroundColor3
			TweenService:Create(quickAddBtn, TweenInfo.new(0.1), {BackgroundColor3 = COLORS.Success}):Play()
			task.delay(0.15, function()
				if quickAddBtn.Parent then
					TweenService:Create(quickAddBtn, TweenInfo.new(0.15), {BackgroundColor3 = origColor}):Play()
				end
			end)
		end
	end)

	if fishData.InstanceId then
		qtyBtn.Visible = false
		quickAddBtn.Size = UDim2.new(1, 0, 1, 0)
		quickAddBtn.Position = UDim2.new(0, 0, 0, 0)
		local fullLabel = quickAddBtn:FindFirstChild("ButtonLabel")
		if fullLabel then fullLabel.Text = "🛒 Add Fish" end
	else
		qtyBtn.Visible = true
		qtyBtn.MouseButton1Click:Connect(function()
			local currentAvailable = getAvailableFishCount(fishData.FishId)
			if currentAvailable > 0 then
				currentSelectingFish = fishData.FishId
				maxQuantity = currentAvailable
				selectedQuantity = 1
				
				popupFishName.Text = fishData.Name
				popupAvailable.Text = "Available: " .. currentAvailable .. " (Price: " .. formatMoney(fishData.Price or 0) .. " each)"
				updateSliderVisual(1 / maxQuantity)
				
				quantityPopup.Visible = true
				isQuantityPopupOpen = true
			end
		end)
	end
	
	card.Parent = contentFrame
	return card
end

-- Popup add to cart
popupAddBtn.MouseButton1Click:Connect(function()
	if currentSelectingFish and selectedQuantity > 0 then
		local availableEntries = getAvailableEntriesForFish(currentSelectingFish)
		for index = 1, math.min(selectedQuantity, #availableEntries) do
			local entry = availableEntries[index]
			cart[entry.EntryKey] = entry
		end
		updateCartInfo()
		updateShopDisplay()
		
		quantityPopup.Visible = false
		isQuantityPopupOpen = false
		currentSelectingFish = nil
	end
end)

-- CART ITEM

local function createCartItem(entry)
	if type(entry) ~= "table" or not entry.EntryKey then return nil end
	local fishId = entry.FishId
	local fishData = FishConfig.Fish[fishId]
	if not fishData then return nil end
	
	local item = cartItemTemplate:Clone()
	item.Visible = true
	item.Name = "CartItem_" .. entry.EntryKey:gsub("[^%w_]", "_")
	
	-- Enlarge card UI aesthetics dynamically for cart items
	item.Size = UDim2.new(1, -12, 0, 64) -- Spacious layout heights!
	item.BackgroundColor3 = COLORS.CardBgDark or Color3.fromRGB(15, 25, 35)
	item.BorderSizePixel = 0
	
	local itemCorner = item:FindFirstChildOfClass("UICorner")
	if not itemCorner then
		itemCorner = Instance.new("UICorner")
		itemCorner.CornerRadius = UDim.new(0, 8)
		itemCorner.Parent = item
	else
		itemCorner.CornerRadius = UDim.new(0, 8)
	end
	
	local itemStroke = item:FindFirstChildOfClass("UIStroke")
	if not itemStroke then
		itemStroke = Instance.new("UIStroke")
		itemStroke.Thickness = 1
		itemStroke.Color = Color3.fromRGB(45, 60, 85)
		itemStroke.Parent = item
	else
		itemStroke.Thickness = 1
		itemStroke.Color = Color3.fromRGB(45, 60, 85)
	end

	-- Follow Inventory logic: Prioritize 2D image icon if available
	local itemImage = item.ImageContainer:FindFirstChild("ItemImage")
	local fishConfigEntry = FishConfig.Fish[fishId]
	local hasImage = fishConfigEntry and fishConfigEntry.ImageID and fishConfigEntry.ImageID ~= ""
	
	if hasImage then
		-- Use 2D image
		if itemImage then
			itemImage.Image = fishConfigEntry.ImageID
			itemImage.Visible = true
		end
		-- Remove any existing viewport
		local oldVp = item.ImageContainer:FindFirstChild("FishViewport")
		if oldVp then oldVp:Destroy() end
	else
		-- Try 3D viewport fallback
		local usedViewport = setupViewportFish(item.ImageContainer, fishId)
		if usedViewport then
			if itemImage then itemImage.Visible = false end
		else
			-- Last resort: fallback to placeholder image
			if itemImage then 
				itemImage.Image = FishConfig.GetFishImage(fishId) 
				itemImage.Visible = true
			end
		end
	end
	
	-- Layout items inside item frame programmatically to prevent any overlap
	item.ImageContainer.AnchorPoint = Vector2.new(0, 0.5)
	item.ImageContainer.Size = UDim2.new(0, 44, 0, 44)
	item.ImageContainer.Position = UDim2.new(0, 10, 0.5, 0)
	item.ImageContainer.BorderSizePixel = 0
	
	item.ItemName.Text = entry.Name or fishData.Name
	item.ItemName.AnchorPoint = Vector2.new(0, 0.5)
	item.ItemName.Size = UDim2.new(0.45, 0, 0, 20)
	item.ItemName.Position = UDim2.new(0, 64, 0.32, 0)
	item.ItemName.Font = Enum.Font.GothamBold
	item.ItemName.TextSize = 13
	item.ItemName.TextColor3 = COLORS.Text or Color3.fromRGB(255, 255, 255)
	item.ItemName.TextXAlignment = Enum.TextXAlignment.Left
	
	local value = (entry.Price or 0) * (tonumber(entry.Count) or 1)
	item.ItemPrice.Text = formatMoney(fishData.Price or 0) .. " each"
	item.ItemPrice.AnchorPoint = Vector2.new(0, 0.5)
	item.ItemPrice.Size = UDim2.new(0.25, 0, 0, 16)
	item.ItemPrice.Position = UDim2.new(0, 64, 0.68, 0)
	item.ItemPrice.Font = Enum.Font.Gotham
	item.ItemPrice.TextSize = 10
	item.ItemPrice.TextColor3 = COLORS.SubText or Color3.fromRGB(150, 170, 190)
	item.ItemPrice.TextXAlignment = Enum.TextXAlignment.Left
	
	item.SubtotalLabel.Text = formatMoney(value)
	item.SubtotalLabel.AnchorPoint = Vector2.new(1, 0.5)
	item.SubtotalLabel.Size = UDim2.new(0.2, 0, 0, 20)
	item.SubtotalLabel.Position = UDim2.new(1, -48, 0.5, 0)
	item.SubtotalLabel.Font = Enum.Font.GothamBold
	item.SubtotalLabel.TextSize = 13
	item.SubtotalLabel.TextColor3 = COLORS.Success or Color3.fromRGB(80, 200, 120)
	item.SubtotalLabel.TextXAlignment = Enum.TextXAlignment.Right
	
	local weightLabel = item:FindFirstChild("WeightLabel")
	if not weightLabel then
		weightLabel = Instance.new("TextLabel")
		weightLabel.Name = "WeightLabel"
		weightLabel.BackgroundTransparency = 1
		weightLabel.Parent = item
	end
	weightLabel.AnchorPoint = Vector2.new(0, 0.5)
	weightLabel.Size = UDim2.new(0.25, 0, 0, 16)
	weightLabel.Position = UDim2.new(0, 165, 0.68, 0)
	weightLabel.Font = Enum.Font.GothamMedium
	weightLabel.TextSize = 10
	weightLabel.TextColor3 = Color3.fromRGB(255, 210, 80)
	weightLabel.TextXAlignment = Enum.TextXAlignment.Left
	weightLabel.Text = entry.WeightFormatted and ("⚖️ " .. entry.WeightFormatted) or ""
	
	-- Stylize and position the Remove button to be beautifully aligned on the far right
	item.RemoveBtn.AnchorPoint = Vector2.new(0.5, 0.5)
	item.RemoveBtn.Size = UDim2.new(0, 24, 0, 24)
	item.RemoveBtn.Position = UDim2.new(1, -22, 0.5, 0)
	item.RemoveBtn.BackgroundColor3 = Color3.fromRGB(45, 20, 25)
	item.RemoveBtn.BackgroundTransparency = 0.2
	item.RemoveBtn.Text = "✕"
	item.RemoveBtn.TextColor3 = Color3.fromRGB(255, 80, 80)
	item.RemoveBtn.Font = Enum.Font.GothamBold
	item.RemoveBtn.TextSize = 12
	
	local removeStroke = item.RemoveBtn:FindFirstChildOfClass("UIStroke")
	if not removeStroke then
		removeStroke = Instance.new("UIStroke")
		removeStroke.Thickness = 1.5
		removeStroke.Parent = item.RemoveBtn
	end
	removeStroke.Color = Color3.fromRGB(255, 80, 80)
	removeStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	
	local removeCorner = item.RemoveBtn:FindFirstChildOfClass("UICorner")
	if not removeCorner then
		removeCorner = Instance.new("UICorner")
		removeCorner.CornerRadius = UDim.new(0, 6)
		removeCorner.Parent = item.RemoveBtn
	else
		removeCorner.CornerRadius = UDim.new(0, 6)
	end
	
	item.RemoveBtn.MouseButton1Click:Connect(function()
		cart[entry.EntryKey] = nil
		updateCartDisplay()
		updateCartInfo()
		updateShopDisplay()
	end)
	
	item.Parent = cartContent
	return item
end

-- DISPLAY FUNCTIONS

local function clearContent()
	for _, child in ipairs(contentFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

local function clearCartContent()
	for _, child in ipairs(cartContent:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

updateShopDisplay = function()
	clearContent()
	
	-- Apply premium resizing to shop cards grid layout
	local gridLayout = contentFrame:FindFirstChildOfClass("UIGridLayout")
	if gridLayout then
		gridLayout.CellSize = UDim2.new(0, 195, 0, 245) -- Enlarged cards!
		gridLayout.CellPadding = UDim2.new(0, 14, 0, 14) -- Elegant spacing
		gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	end
	
	if #shopEntries <= 0 then return end
	
	for _, fishData in ipairs(shopEntries) do
		if selectedFilter == "All" or fishData.Rarity == selectedFilter then
			createShopFishCard(fishData)
		end
	end
end

updateCartInfo = function()
	local total, count = getCartTotal()
	cartInfoLabel.Text = string.format("🛒 Cart: %d fish | Total: %s", count, formatMoney(total))
end

updateCartDisplay = function()
	clearCartContent()
	
	-- Setup premium vertical list layout for cart items
	local cartLayout = cartContent:FindFirstChildOfClass("UIListLayout")
	if not cartLayout then
		cartLayout = Instance.new("UIListLayout")
		cartLayout.FillDirection = Enum.FillDirection.Vertical
		cartLayout.SortOrder = Enum.SortOrder.LayoutOrder
		cartLayout.Parent = cartContent
	end
	cartLayout.Padding = UDim.new(0, 8) -- Premium 8px spacing between items
	
	-- Ensure scrolling and sizing is perfect
	cartContent.CanvasSize = UDim2.new(0, 0, 0, 0)
	cartContent.AutomaticCanvasSize = Enum.AutomaticSize.Y
	cartContent.ScrollBarThickness = 6
	
	local total = 0
	local orderedEntries = {}
	local rarityOrder = {
		Common = 1,
		Uncommon = 2,
		Rare = 3,
		Epic = 4,
		Legendary = 5,
		Mythic = 6,
		Secret = 7,
		Monster = 8,
	}
	for _, entry in pairs(cart) do
		if type(entry) == "table" then
			table.insert(orderedEntries, entry)
		end
	end
	table.sort(orderedEntries, function(a, b)
		if a.Rarity ~= b.Rarity then
			return (rarityOrder[a.Rarity] or 0) > (rarityOrder[b.Rarity] or 0)
		end
		if a.Weight ~= b.Weight then
			return a.Weight > b.Weight
		end
		return tostring(a.Name) < tostring(b.Name)
	end)
	for _, entry in ipairs(orderedEntries) do
		createCartItem(entry)
		total += (entry.Price or 0) * (tonumber(entry.Count) or 1)
	end
	
	cartTotalLabel.Text = "TOTAL: " .. formatMoney(total)
end

local function fetchInventory()
	if not getFishInventoryFunc then return end
	
	local success, data = pcall(function()
		return getFishInventoryFunc:InvokeServer()
	end)
	
	if success and data then
		fishInventoryData = data
		rebuildShopEntries()
		if data.Money then
			setPlayerMoney(data.Money)
		end
		updateShopDisplay()
	end
end

-- SHOP OPEN/CLOSE

local function closeShop()
	isShopOpen = false
	shopPanel.Visible = false
	cartPanel.Visible = false
	quantityPopup.Visible = false
	isCartOpen = false
	isQuantityPopupOpen = false
	HUDVisibilityManager:SetHidden(HUD_HIDE_REASON, false)
end

local function openShop()
	isShopOpen = true
	shopPanel.Visible = true
	HUDVisibilityManager:SetHidden(HUD_HIDE_REASON, true)
	cart = {}
	updatePlayerMoney() -- Initial check from leaderstats
	fetchInventory() -- Then sync with exact server data
	updateCartInfo()

	-- Track distance to close shop if player moves > 13 studs away from prompt
	task.spawn(function()
		local promptPart = fishermanPrompt and fishermanPrompt.Parent
		if not promptPart or not promptPart:IsA("BasePart") then
			if fishermanShop then
				if fishermanShop:IsA("Model") then
					promptPart = fishermanShop.PrimaryPart or fishermanShop:FindFirstChildWhichIsA("BasePart", true)
				elseif fishermanShop:IsA("BasePart") then
					promptPart = fishermanShop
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

closeButton.MouseButton1Click:Connect(closeShop)
cartClose.MouseButton1Click:Connect(function()
	cartPanel.Visible = false
	isCartOpen = false
end)

		-- Sync when panel closes from outside
shopPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not shopPanel.Visible then
		HUDVisibilityManager:SetHidden(HUD_HIDE_REASON, false)
	end
end)

-- CART ACTIONS

viewCartBtn.MouseButton1Click:Connect(function()
	updateCartDisplay()
	cartPanel.Visible = true
	isCartOpen = true
end)

clearCartBtn.MouseButton1Click:Connect(function()
	cart = {}
	updateCartInfo()
	updateCartDisplay()
	updateShopDisplay()
end)

discardCartBtn.MouseButton1Click:Connect(function()
	cart = {}
	updateCartInfo()
	updateCartDisplay()
	updateShopDisplay()
	cartPanel.Visible = false
	isCartOpen = false
end)

confirmSellBtn.MouseButton1Click:Connect(function()
	local _, count = getCartTotal()
	if count > 0 and sellSelectedFishEvent then
		local selectedEntries = {}
		for _, entry in pairs(cart) do
			if type(entry) == "table" then
				table.insert(selectedEntries, {
					FishId = entry.FishId,
					InstanceId = entry.InstanceId,
					Count = entry.Count,
				})
			end
		end
		sellSelectedFishEvent:FireServer(selectedEntries)
		-- Play transaction sound
		SoundConfig.PlayLocalSound("Transaction")
		cart = {}
		updateCartInfo()
		cartPanel.Visible = false
		isCartOpen = false
		task.delay(0.5, fetchInventory)
	end
end)

-- SELL ALL CONFIRMATION DIALOG
local sellAllConfirmDialog = nil

local function closeSellAllConfirm()
	if sellAllConfirmDialog then
		sellAllConfirmDialog:Destroy()
		sellAllConfirmDialog = nil
	end
end

local function showSellAllConfirm(onConfirm)
	closeSellAllConfirm()

	local overlay = Instance.new("Frame")
	overlay.Name = "SellAllConfirmOverlay"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.Position = UDim2.new(0, 0, 0, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	overlay.BackgroundTransparency = 0.5
	overlay.ZIndex = 20
	overlay.Parent = screenGui
	sellAllConfirmDialog = overlay

	local dialog = Instance.new("Frame")
	dialog.Name = "Dialog"
	dialog.Size = UDim2.new(0, 320, 0, 160)
	dialog.Position = UDim2.new(0.5, -160, 0.5, -80)
	dialog.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	dialog.BorderSizePixel = 0
	dialog.ZIndex = 21
	dialog.Parent = overlay

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 10)
	corner.Parent = dialog

	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(80, 80, 100)
	stroke.Thickness = 1.5
	stroke.Parent = dialog

	local msgLabel = Instance.new("TextLabel")
	msgLabel.Size = UDim2.new(1, -20, 0, 70)
	msgLabel.Position = UDim2.new(0, 10, 0, 15)
	msgLabel.BackgroundTransparency = 1
	msgLabel.Text = "Sell ALL fish?\nThis action cannot be undone."
	msgLabel.TextColor3 = Color3.fromRGB(220, 220, 220)
	msgLabel.Font = Enum.Font.GothamMedium
	msgLabel.TextSize = 15
	msgLabel.TextWrapped = true
	msgLabel.ZIndex = 22
	msgLabel.Parent = dialog

	local btnContainer = Instance.new("Frame")
	btnContainer.Size = UDim2.new(1, -20, 0, 44)
	btnContainer.Position = UDim2.new(0, 10, 1, -56)
	btnContainer.BackgroundTransparency = 1
	btnContainer.ZIndex = 22
	btnContainer.Parent = dialog

	local layout = Instance.new("UIListLayout")
	layout.FillDirection = Enum.FillDirection.Horizontal
	layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	layout.VerticalAlignment = Enum.VerticalAlignment.Center
	layout.Padding = UDim.new(0, 14)
	layout.Parent = btnContainer

	local function makeBtn(text, bgColor, textColor)
		local btn = Instance.new("TextButton")
		btn.Size = UDim2.new(0, 120, 0, 38)
		btn.BackgroundColor3 = bgColor
		btn.Text = text
		btn.TextColor3 = textColor
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 14
		btn.BorderSizePixel = 0
		btn.ZIndex = 23
		local c = Instance.new("UICorner")
		c.CornerRadius = UDim.new(0, 8)
		c.Parent = btn
		btn.Parent = btnContainer
		return btn
	end

	local yesBtn = makeBtn("✔ Yes, Sell All", Color3.fromRGB(46, 160, 67), Color3.fromRGB(255, 255, 255))
	local noBtn  = makeBtn("✖ Cancel", Color3.fromRGB(180, 50, 50), Color3.fromRGB(255, 255, 255))

	yesBtn.MouseButton1Click:Connect(function()
		closeSellAllConfirm()
		onConfirm()
	end)

	noBtn.MouseButton1Click:Connect(function()
		closeSellAllConfirm()
	end)
end

sellAllBtn.MouseButton1Click:Connect(function()
	if not sellAllFishEvent then return end
	showSellAllConfirm(function()
		sellAllFishEvent:FireServer()
		SoundConfig.PlayLocalSound("Transaction")
		cart = {}
		updateCartInfo()
		task.delay(0.5, fetchInventory)
	end)
end)

-- PROXIMITY PROMPT SETUP

local fishermanShopFound = false

local function setupProximityPrompt()
	print("[FISHERMAN SHOP CLIENT] Starting robust prompt search...")
	
	task.spawn(function()
		-- Terus mencari sampai ketemu (menangani StreamingEnabled)
		while not fishermanShop do
			fishermanShop = workspace:FindFirstChild("FishermanShop", true) -- Search recursive
			if not fishermanShop then
				task.wait(2)
			end
		end
		
		print("[FISHERMAN SHOP CLIENT] Found FishermanShop, setting up prompt...")
		
		-- Find or create proximity prompt
		fishermanPrompt = fishermanShop:FindFirstChildOfClass("ProximityPrompt")
		if not fishermanPrompt then
			fishermanPrompt = Instance.new("ProximityPrompt")
			fishermanPrompt.ObjectText = "Fisherman's Market"
			fishermanPrompt.ActionText = "Sell Fish"
			fishermanPrompt.HoldDuration = 0.2
			fishermanPrompt.MaxActivationDistance = 15 -- Jarak lebih jauh agar aman
			fishermanPrompt.RequiresLineOfSight = false
			fishermanPrompt.Parent = fishermanShop
		end
		
		fishermanPrompt.Triggered:Connect(function(playerWhoTriggered)
			if playerWhoTriggered == player then
				openShop()
			end
		end)
	end)
end

-- SELL SUCCESS POPUP

local sellSuccessGui = nil
local activeAutoHideThread = nil

local function createSellSuccessPopup()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "FishSellSuccessPopup"
	screenGui.DisplayOrder = 100
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui

	local overlay = Instance.new("Frame")
	overlay.Name = "Overlay"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	overlay.BackgroundTransparency = 0.6
	overlay.BorderSizePixel = 0
	overlay.ZIndex = 90
	overlay.Visible = false
	overlay.Parent = screenGui

	local popup = Instance.new("Frame")
	popup.Name = "PopupFrame"
	popup.Size = UDim2.new(0, 320, 0, 170)
	popup.Position = UDim2.new(0.5, 0, 0.5, 0)
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.BackgroundColor3 = Color3.fromRGB(18, 22, 35)
	popup.BorderSizePixel = 0
	popup.ZIndex = 91
	popup.Visible = false
	popup.Parent = screenGui

	local popupCorner = Instance.new("UICorner")
	popupCorner.CornerRadius = UDim.new(0, 14)
	popupCorner.Parent = popup

	local popupStroke = Instance.new("UIStroke")
	popupStroke.Thickness = 2
	popupStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	popupStroke.Color = Color3.fromRGB(80, 200, 80)
	popupStroke.Parent = popup

	local popupScale = Instance.new("UIScale")
	popupScale.Name = "PopupScale"
	popupScale.Scale = 0.5
	popupScale.Parent = popup

	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "Title"
	titleLabel.Size = UDim2.new(1, -20, 0, 36)
	titleLabel.Position = UDim2.new(0, 10, 0, 12)
	titleLabel.BackgroundTransparency = 1
	titleLabel.Text = "💰 SOLD!"
	titleLabel.TextColor3 = Color3.fromRGB(80, 255, 80)
	titleLabel.TextScaled = true
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.ZIndex = 92
	titleLabel.Parent = popup
	
	local titleStroke = Instance.new("UIStroke")
	titleStroke.Color = Color3.fromRGB(0, 60, 10)
	titleStroke.Thickness = 1.5
	titleStroke.Parent = titleLabel

	local amountLabel = Instance.new("TextLabel")
	amountLabel.Name = "Amount"
	amountLabel.Size = UDim2.new(1, -20, 0, 42)
	amountLabel.Position = UDim2.new(0, 10, 0, 52)
	amountLabel.BackgroundTransparency = 1
	amountLabel.Text = "+$0"
	amountLabel.TextColor3 = Color3.fromRGB(255, 240, 80)
	amountLabel.TextScaled = true
	amountLabel.Font = Enum.Font.GothamBold
	amountLabel.ZIndex = 92
	amountLabel.Parent = popup
	
	local amountStroke = Instance.new("UIStroke")
	amountStroke.Color = Color3.fromRGB(100, 80, 0)
	amountStroke.Thickness = 1.5
	amountStroke.Parent = amountLabel

	local okBtn = Instance.new("TextButton")
	okBtn.Name = "OKButton"
	okBtn.Size = UDim2.new(0, 120, 0, 38)
	okBtn.Position = UDim2.new(0.5, 0, 1, -50)
	okBtn.AnchorPoint = Vector2.new(0.5, 0)
	okBtn.BackgroundColor3 = Color3.fromRGB(40, 180, 60)
	okBtn.BorderSizePixel = 0
	okBtn.Text = "OK"
	okBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	okBtn.TextScaled = true
	okBtn.Font = Enum.Font.GothamBold
	okBtn.ZIndex = 92
	okBtn.AutoButtonColor = true
	okBtn.Parent = popup
	
	local okCorner = Instance.new("UICorner")
	okCorner.CornerRadius = UDim.new(0, 10)
	okCorner.Parent = okBtn
	
	local okStroke = Instance.new("UIStroke")
	okStroke.Thickness = 1.5
	okStroke.Color = Color3.fromRGB(60, 220, 80)
	okStroke.Parent = okBtn

	local okBtnScale = Instance.new("UIScale")
	okBtnScale.Name = "AnimationScale"
	okBtnScale.Parent = okBtn

	local TWEEN_INFO = TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
	okBtn.MouseEnter:Connect(function() TweenService:Create(okBtnScale, TWEEN_INFO, {Scale = 1.1}):Play() end)
	okBtn.MouseLeave:Connect(function() TweenService:Create(okBtnScale, TWEEN_INFO, {Scale = 1}):Play() end)
	okBtn.MouseButton1Down:Connect(function() TweenService:Create(okBtnScale, TWEEN_INFO, {Scale = 0.95}):Play() end)
	okBtn.MouseButton1Up:Connect(function() TweenService:Create(okBtnScale, TWEEN_INFO, {Scale = 1.1}):Play() end)

	sellSuccessGui = screenGui
	return screenGui
end

local function showSellSuccess(amount)
	if not sellSuccessGui then
		createSellSuccessPopup()
	end
	if not sellSuccessGui then return end

	local popup = sellSuccessGui:FindFirstChild("PopupFrame")
	local overlay = sellSuccessGui:FindFirstChild("Overlay")
	if not popup or not overlay then return end

	if activeAutoHideThread then
		task.cancel(activeAutoHideThread)
		activeAutoHideThread = nil
	end

	local amountLabel = popup:FindFirstChild("Amount")
	if amountLabel then
		amountLabel.Text = "+$" .. formatMoney(amount)
	end

	overlay.Visible = true
	popup.Visible = true

	local popupScale = popup:FindFirstChild("PopupScale")
	if popupScale then
		popupScale.Scale = 0.5
		TweenService:Create(popupScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	end

	local function dismissPopup()
		if activeAutoHideThread then
			task.cancel(activeAutoHideThread)
			activeAutoHideThread = nil
		end
		if popupScale then
			local tweenOut = TweenService:Create(popupScale, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Scale = 0})
			tweenOut:Play()
			tweenOut.Completed:Wait()
		end
		if popup.Parent then popup.Visible = false end
		if overlay.Parent then overlay.Visible = false end
	end

	local okBtn = popup:FindFirstChild("OKButton")
	if okBtn then
		local conn
		conn = okBtn.MouseButton1Click:Connect(function()
			conn:Disconnect()
			dismissPopup()
		end)
	end

	activeAutoHideThread = task.delay(1, function()
		activeAutoHideThread = nil
		dismissPopup()
	end)
end

-- AUTO-REFRESH

if fishSoldEvent then
	fishSoldEvent.OnClientEvent:Connect(function(data)
		print("[FISHERMAN SHOP] Fish sold, refreshing...")
		task.delay(0.5, fetchInventory)
		if data and data.Earned and data.Earned > 0 then
			showSellSuccess(data.Earned)
		end
		if data and data.NewMoney then
			setPlayerMoney(data.NewMoney)
		else
			updatePlayerMoney()
		end
	end)
end

-- INITIALIZE

task.spawn(setupProximityPrompt)

print("[FISHERMAN SHOP CLIENT] Loaded - Go to FishermanShop to sell fish!")
end

function FishermanShopController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[FishermanShopController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function FishermanShopController:KnitStart()
    startUiBlock("FishermanShopLegacy", runFishermanShopLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[FISHERMANSHOPCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function FishermanShopController:Destroy() self._trove:Destroy() end
return FishermanShopController
