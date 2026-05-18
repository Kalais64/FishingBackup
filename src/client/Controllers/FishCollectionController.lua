-- FISHCOLLECTIONCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local FishCollectionController = Knit.CreateController({ Name = "FishCollectionController", _trove = Janitor.new() })

local function runFishCollectionLegacyUI()
local updateInventoryDisplay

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
local fishInventoryData = nil
local fishIndexData = nil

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

-- FISH MODEL VIEWPORT
local fishModelsFolder = ReplicatedStorage:FindFirstChild("FishModels")

local function findFishModel(fishId)
	if not fishModelsFolder then return nil end
	for _, rarityFolder in fishModelsFolder:GetChildren() do
		local model = rarityFolder:FindFirstChild(fishId)
		if model then return model end
	end
	return nil
end

local function setupViewportFish(container, fishId, isSilhouette)
	local model = findFishModel(fishId)
	if not model then return false end

	-- Hide the ImageLabel thumbnail
	local thumb = container:FindFirstChild("Thumbnail")
	if thumb then thumb.Visible = false end

	-- Create ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "FishViewport"
	viewport.Size = UDim2.new(1, 0, 1, 0)
	viewport.Position = UDim2.new(0, 0, 0, 0)
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = thumb and thumb.ZIndex or 2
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

	-- Silhouette effect for undiscovered fish
	if isSilhouette then
		viewport.ImageColor3 = Color3.fromRGB(0, 0, 0)
	end

	-- Add ambient + directional light for better visibility
	local ambient = Instance.new("PointLight")
	ambient.Brightness = 1
	ambient.Range = maxDim * 4
	ambient.Parent = cam

	return true
end

-- CREATE UI

local screenGui = playerGui:WaitForChild("FishCollectionGUI")
screenGui.Enabled = true
local mainPanel = screenGui:WaitForChild("MainPanel")
local headerFrame = mainPanel:WaitForChild("Header")
local closeButton = headerFrame:WaitForChild("CloseButton")
local tabFrame = mainPanel:WaitForChild("TabFrame")
local inventoryTabBtn = tabFrame:WaitForChild("InventoryTab")
local indexTabBtn = tabFrame:WaitForChild("IndexTab")

-- Pastikan IndexTab punya UIStroke sama seperti InventoryTab
local invStroke = inventoryTabBtn:FindFirstChildOfClass("UIStroke")
local idxStroke = indexTabBtn:FindFirstChildOfClass("UIStroke")
if invStroke and not idxStroke then
	idxStroke = invStroke:Clone()
	idxStroke.Parent = indexTabBtn
elseif not idxStroke then
	idxStroke = Instance.new("UIStroke")
	idxStroke.Color = Color3.fromRGB(255, 255, 255)
	idxStroke.Thickness = 2
	idxStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	idxStroke.Parent = indexTabBtn
end
local sortButton = mainPanel:WaitForChild("SortButton")
local sortPopup = mainPanel:WaitForChild("SortPopup")
local contentFrame = mainPanel:WaitForChild("ContentFrame")
contentFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
contentFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
contentFrame.ScrollingDirection = Enum.ScrollingDirection.Y
local contentGrid = contentFrame:WaitForChild("ContentGrid")
local statsBar = mainPanel:WaitForChild("StatsBar")
local totalValueLabel = statsBar:WaitForChild("TotalValue")
local discoveredLabel = statsBar:WaitForChild("Discovered")

local templatesFolder = screenGui:WaitForChild("Templates")
local fishCardTemplate = templatesFolder:WaitForChild("FishCardTemplate")

local columns = isMobile and 3 or 4
local cellWidthScale = 1 / columns

-- Padding agar border card tidak ter-clip dan tidak nabrak scrollbar
local GRID_PADDING_L = 4
local GRID_PADDING_R = 14 -- lebih besar untuk beri ruang scrollbar
local GRID_PADDING_Y = 4 -- padding atas/bawah agar card tidak terlalu rapat
local contentPadding = contentFrame:FindFirstChildOfClass("UIPadding")
if not contentPadding then
	contentPadding = Instance.new("UIPadding")
	contentPadding.Parent = contentFrame
end
contentPadding.PaddingLeft = UDim.new(0, GRID_PADDING_L)
contentPadding.PaddingRight = UDim.new(0, GRID_PADDING_R)
contentPadding.PaddingTop = UDim.new(0, GRID_PADDING_Y)
contentPadding.PaddingBottom = UDim.new(0, GRID_PADDING_Y)

-- Tambah cell spacing vertikal di UIGridLayout
local contentGridLayout = contentGrid
if contentGridLayout and contentGridLayout:IsA("UIGridLayout") then
	contentGridLayout.CellPadding = UDim2.new(
		contentGridLayout.CellPadding.X.Scale,
		contentGridLayout.CellPadding.X.Offset,
		0, 8 -- vertical gap antar baris card
	)
	-- Paksa urutan visual mengikuti LayoutOrder agar sort benar-benar menggerakkan card
	contentGridLayout.SortOrder = Enum.SortOrder.LayoutOrder
end

local function updateGridCellSize()
	local contentAbsSize = contentFrame.AbsoluteSize
	-- Kurangi total padding horizontal dari lebar yang tersedia
	local availableWidth = contentAbsSize.X - (GRID_PADDING_L + GRID_PADDING_R)
	local cellWidth = (availableWidth / columns) - 8
	local cellHeight = cellWidth * 1.55
	cellHeight = math.clamp(cellHeight, 130, 220)
	contentGrid.CellSize = UDim2.new(cellWidthScale, -6, 0, cellHeight)
end

mainPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateGridCellSize)
task.spawn(function()
	task.wait(0.1)
	updateGridCellSize()
end)

-- CLOSE BUTTON CONFIG
-- Ubah nilai di sini untuk menyesuaikan posisi dan ukuran tombol close
local CLOSE_BTN_SIZE     = UDim2.new(0, 30, .8, 0) -- ukuran tombol close
local CLOSE_BTN_POSITION = UDim2.new(1, -40, 0.2, 0) -- pojok kanan header
local CLOSE_BTN_ANCHOR   = Vector2.new(0, 0)

-- Besarkan CloseButton agar memenuhi tinggi header, posisi di pojok kanan
closeButton.Size        = CLOSE_BTN_SIZE
closeButton.Position    = CLOSE_BTN_POSITION
closeButton.AnchorPoint = CLOSE_BTN_ANCHOR

-- Paksa icon X putih bersih (CloseButton adalah ImageButton; UIGradient bisa mentint merah)
task.defer(function()
	if closeButton:IsA("ImageButton") then
		closeButton.ImageColor3 = Color3.fromRGB(255, 255, 255)
		closeButton.ImageTransparency = 0
	end
	closeButton.AutoButtonColor = false
	for _, desc in ipairs(closeButton:GetDescendants()) do
		if desc:IsA("UIGradient") then
			desc.Enabled = false
		elseif desc:IsA("UIStroke") then
			desc.Thickness = 0
		elseif desc:IsA("ImageLabel") or desc:IsA("ImageButton") then
			desc.ImageColor3 = Color3.fromRGB(255, 255, 255)
			desc.ImageTransparency = 0
		end
	end
end)

closeButton.MouseEnter:Connect(function()
	closeButton.BackgroundColor3 = Color3.fromRGB(200, 50, 55)
end)
closeButton.MouseLeave:Connect(function()
	closeButton.BackgroundColor3 = COLORS.Danger
end)

-- SORT POPUP REBUILD
-- Rebuild SortPopup sepenuhnya agar rapi, tidak bertabrakan, dan konsisten
do
	-- Hapus semua children lama (buttons, layout, label, dll)
	for _, child in ipairs(sortPopup:GetChildren()) do
		child:Destroy()
	end

	-- Konfigurasi frame sortPopup
	sortPopup.BackgroundColor3 = COLORS.Panel
	sortPopup.BorderSizePixel = 0
	sortPopup.AutomaticSize = Enum.AutomaticSize.Y
	sortPopup.Size = UDim2.new(0, 110, 0, 0)
	sortPopup.ZIndex = 20
	sortPopup.Visible = false

	local popupCorner = Instance.new("UICorner")
	popupCorner.CornerRadius = UDim.new(0, 6)
	popupCorner.Parent = sortPopup

	local popupStroke = Instance.new("UIStroke")
	popupStroke.Color = COLORS.Border
	popupStroke.Thickness = 1
	popupStroke.Parent = sortPopup

	-- UIListLayout: tombol tersusun vertikal, tidak bertabrakan
	local listLayout = Instance.new("UIListLayout")
	listLayout.FillDirection = Enum.FillDirection.Vertical
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0, 2)
	listLayout.Parent = sortPopup

	-- Padding dalam frame agar tidak mepet di tepi
	local popupPadding = Instance.new("UIPadding")
	popupPadding.PaddingTop = UDim.new(0, 5)
	popupPadding.PaddingBottom = UDim.new(0, 5)
	popupPadding.PaddingLeft = UDim.new(0, 5)
	popupPadding.PaddingRight = UDim.new(0, 5)
	popupPadding.Parent = sortPopup

	-- Header label "Sort"
	local headerLabel = Instance.new("TextLabel")
	headerLabel.Name = "SortHeader"
	headerLabel.Text = "Sort"
	headerLabel.Size = UDim2.new(1, 0, 0, 22)
	headerLabel.BackgroundTransparency = 1
	headerLabel.TextColor3 = COLORS.SubText
	headerLabel.Font = Enum.Font.GothamBold
	headerLabel.TextSize = 11
	headerLabel.TextXAlignment = Enum.TextXAlignment.Center
	headerLabel.LayoutOrder = 0
	headerLabel.ZIndex = 21
	headerLabel.Parent = sortPopup

	-- Fungsi untuk update highlight semua tombol
	local function updateSortHighlight()
		for _, child in ipairs(sortPopup:GetChildren()) do
			if child:IsA("TextButton") then
				child.BackgroundColor3 = child.Text == currentSort and COLORS.Accent or COLORS.Button
				child.TextColor3 = COLORS.Text
			end
		end
	end

	-- Buat tombol untuk setiap opsi sort
	local sortOptions = {"Name", "Price", "Rarity", "Weight"}
	for i, optionName in ipairs(sortOptions) do
		local btn = Instance.new("TextButton")
		btn.Name = optionName .. "SortBtn"
		btn.Text = optionName
		btn.Size = UDim2.new(1, 0, 0, 28)
		btn.BackgroundColor3 = optionName == currentSort and COLORS.Accent or COLORS.Button
		btn.TextColor3 = COLORS.Text
		btn.Font = Enum.Font.GothamBold
		btn.TextSize = 13
		btn.BorderSizePixel = 0
		btn.LayoutOrder = i
		btn.AutoButtonColor = false
		btn.ZIndex = 21

		local btnCorner = Instance.new("UICorner")
		btnCorner.CornerRadius = UDim.new(0, 4)
		btnCorner.Parent = btn

		btn.Parent = sortPopup

		btn.MouseButton1Click:Connect(function()
			currentSort = optionName
			sortPopup.Visible = false
			updateSortHighlight()
			if currentTab == "Inventory" then
				updateInventoryDisplay()
			end
		end)

		btn.MouseEnter:Connect(function()
			if optionName ~= currentSort then
				btn.BackgroundColor3 = COLORS.ButtonHover
			end
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundColor3 = optionName == currentSort and COLORS.Accent or COLORS.Button
		end)
	end
end

sortButton.MouseButton1Click:Connect(function()
	sortPopup.Visible = not sortPopup.Visible
end)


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
	-- Card bg: dark navy dengan sedikit tint warna rarity agar ada karakter
	local cardBg = isDiscovered == false
		and Color3.fromRGB(45, 45, 45)
		or Color3.fromRGB(55, 55, 58)
	card.BackgroundColor3 = cardBg
	card.BackgroundTransparency = 0
	card.CardStroke.Color = isDiscovered == false and Color3.fromRGB(70, 70, 80) or rarityColor
	card.CardStroke.Thickness = isDiscovered == false and 1 or 2

	-- Image area: hitam sempurna agar ikan menonjol
	card.ImageContainer.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	card.ImageContainer.BackgroundTransparency = 0

	-- Try to use 3D ViewportFrame first, fallback to 2D image
	local fishConfig = getFishConfigEntry(fishData.FishId)
	local hasImage = fishConfig and fishConfig.ImageID and fishConfig.ImageID ~= ""
	if not hasImage then
		local usedViewport = setupViewportFish(card.ImageContainer, fishData.FishId, isDiscovered == false)
		if not usedViewport then
			card.ImageContainer.Thumbnail.Image = FishConfig.GetFishImage(fishData.FishId)
			card.ImageContainer.Thumbnail.ImageColor3 = isDiscovered == false and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
		end
	else
		card.ImageContainer.Thumbnail.Image = FishConfig.GetFishImage(fishData.FishId)
		card.ImageContainer.Thumbnail.ImageColor3 = isDiscovered == false and Color3.fromRGB(0, 0, 0) or Color3.fromRGB(255, 255, 255)
	end
	
	local count = tonumber(fishData.Count) or 1
	card.ImageContainer.CountBadge.Visible = isInventory and count > 1
	card.ImageContainer.CountBadge.Text = "x" .. tostring(count)
	
	card.NameLabel.Text = fishName
	card.NameLabel.TextColor3 = isDiscovered == false and COLORS.SubText or Color3.fromRGB(235, 240, 255)

	card.RarityLabel.Text = fishRarity:upper()
	card.RarityLabel.TextColor3 = getRarityColor(fishRarity)
	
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
			local tierColors = {
				mega    = Color3.fromRGB(255, 60, 60),
				trophy  = Color3.fromRGB(255, 180, 50),
				large   = Color3.fromRGB(255, 230, 100),
				normal  = Color3.fromRGB(100, 180, 255),
				small   = Color3.fromRGB(170, 200, 220),
				mini    = Color3.fromRGB(150, 170, 200),
			}
			local tier = fishData.WeightTier or "normal"
			local tierColor = tierColors[tier] or Color3.fromRGB(100, 180, 255)
			-- Style badge like equipment cards: dark tinted bg + colored stroke
			card.PowerBadge.BackgroundColor3 = tierColor:Lerp(Color3.fromRGB(0, 0, 0), 0.7)
			local weightStroke = card.PowerBadge:FindFirstChildOfClass("UIStroke")
			if not weightStroke then
				weightStroke = Instance.new("UIStroke")
				weightStroke.Thickness = 1
				weightStroke.Parent = card.PowerBadge
			end
			weightStroke.Color = tierColor
			local powerLabel = card.PowerBadge:FindFirstChild("PowerLabel")
			if powerLabel and powerLabel:IsA("TextLabel") then
				powerLabel.Text = "⚖️ " .. wStr .. (count > 1 and " max" or "")
				powerLabel.TextColor3 = tierColor
			end
		end
	end
	
	if isDiscovered ~= false then
		card.PriceLabel.Text = isInventory and formatMoney(getFishDisplayValue(fishData)) or formatMoney(fishData.Price or getFishDisplayValue(fishData))
		card.PriceLabel.TextColor3 = COLORS.Success
	else
		card.PriceLabel.Text = "???"
		card.PriceLabel.TextColor3 = COLORS.SubText
	end
	
	if isInventory then
		local clickBtn = card.ClickBtn
		clickBtn.Visible = true
		
		clickBtn.MouseButton1Click:Connect(function()
			holdFish(fishData)
		end)
		local hoverBg = Color3.fromRGB(70, 70, 74)
		local baseBg = cardBg
		clickBtn.MouseEnter:Connect(function()
			TweenService:Create(card, TweenInfo.new(0.12), {BackgroundColor3 = hoverBg}):Play()
			TweenService:Create(card.CardStroke, TweenInfo.new(0.12), {Thickness = 3}):Play()
		end)
		clickBtn.MouseLeave:Connect(function()
			TweenService:Create(card, TweenInfo.new(0.12), {BackgroundColor3 = baseBg}):Play()
			TweenService:Create(card.CardStroke, TweenInfo.new(0.12), {Thickness = 2}):Play()
		end)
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
	
	totalValueLabel.Text = "💰 Total Value: " .. formatMoney(fishInventoryData.TotalValue or 0)
	totalValueLabel.Visible = true
	discoveredLabel.Visible = false
end

local function updateIndexDisplay()
	clearContent()
	sortButton.Visible = false
	sortPopup.Visible = false
	
	if not fishIndexData or not fishIndexData.AllFish then return end

	local allFish = buildDisplayFishList(fishIndexData.AllFish)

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

local function switchTab(tab)
	currentTab = tab
	sortPopup.Visible = false
	
	if tab == "Inventory" then
		inventoryTabBtn.BackgroundColor3 = COLORS.Accent
		inventoryTabBtn.TextColor3 = COLORS.Text
		indexTabBtn.BackgroundColor3 = COLORS.Button
		indexTabBtn.TextColor3 = COLORS.SubText
		fetchInventory()
	else
		indexTabBtn.BackgroundColor3 = COLORS.Accent
		indexTabBtn.TextColor3 = COLORS.Text
		inventoryTabBtn.BackgroundColor3 = COLORS.Button
		inventoryTabBtn.TextColor3 = COLORS.SubText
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
		floatingButton.Image = "rbxassetid://92619850301574"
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
