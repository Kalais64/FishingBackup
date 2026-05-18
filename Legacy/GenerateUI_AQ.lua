--[[
    [FISHING VILLAGE] AQUARIUM SYSTEM CLIENT (UI + ProximityPrompt + 3D Fish Visualizer)
    Place in StarterPlayerScripts

    Khusus Fishing Village.
        Di place lain script langsung keluar.

    Handles:
    - ProximityPrompt on each Base's aquarium
    - Split-view UI: Aquarium fish (left) + Player inventory (right)
    - Upgrade button
    - 3D fish rendering inside aquarium with swimming animation
    - View-only mode for other players' aquariums
    
    MULTIPLAYER-SAFE:
    - Server fish models are HIDDEN (not destroyed) so all clients can see them
    - Each client creates its own local clones for animation
    - Proper debounce & error handling prevents race conditions
]]

-- PLACE GUARD
-- Hanya aktif di Fishing Village. Cek folder "Base" di Workspace sebagai penanda.
local _baseFolderCheck = workspace:FindFirstChild("Base")
if not _baseFolderCheck then
    -- Bukan Fishing Village (mungkin Sea), keluar tanpa error
 print("[AQUARIUM CLIENT] Bukan Fishing Village - script dinonaktifkan.")
    return
end

warn("[AQUARIUM SYSTEM] Client script starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- LOGGING

local function log(msg)
	print("[AQUARIUM CLIENT] ".. msg)
end

local function logErr(msg)
	warn("[AQUARIUM CLIENT] ".. msg)
end

-- MODULE REQUIRES

log("Loading modules...")

local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 10)
if not modulesFolder then
	logErr("ReplicatedStorage.Modules not found!")
	return
end

local FishConfig = require(modulesFolder:WaitForChild("FishConfig"))
log("FishConfig loaded")

local AquariumConfig = require(modulesFolder:WaitForChild("AquariumConfig"))
log("AquariumConfig loaded")

local FishSwimController = require(modulesFolder:WaitForChild("FishSwimController"))
FishSwimController.Init(AquariumConfig)
log("FishSwimController loaded")

-- STATE

local isOpen = false
local isViewOnly = false
local currentPlotId = nil
local cachedAquariumData = nil

-- COLORS

local COLORS = AquariumConfig.Colors

-- UI HELPERS

local function createCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	return corner
end

local function createStroke(color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or COLORS.Border
	stroke.Thickness = thickness or 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return stroke
end

local function getRarityColor(rarity)
	return COLORS[rarity] or COLORS.Common
end

-- CREATE SCREEN GUI

log("Creating ScreenGui...")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AquariumSystemGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = playerGui

-- WAIT FOR REMOTES

log("Waiting for remotes...")

local remoteFolder = ReplicatedStorage:WaitForChild("AquariumRemotes", 30)
if not remoteFolder then
	logErr("AquariumRemotes not found! Aquarium features disabled.")
	return
end

local getAquariumDataFunc = remoteFolder:WaitForChild("GetAquariumData", 5)
local addFishEvent = remoteFolder:WaitForChild("AddFishToAquarium", 5)
local removeFishEvent = remoteFolder:WaitForChild("RemoveFishFromAquarium", 5)
local upgradeAquariumEvent = remoteFolder:WaitForChild("UpgradeAquarium", 5)
local aquariumUpdatedEvent = remoteFolder:WaitForChild("AquariumUpdated", 5)
local getPlotAquariumDataFunc = remoteFolder:WaitForChild("GetPlotAquariumData", 5)
local getAllPlotsDataFunc = remoteFolder:WaitForChild("GetAllPlotsData", 5)

log("Remotes connected")

-- MAIN PANEL

-- Override COLORS agar match persis dengan InventoryConfig
local INV_BG     = Color3.fromRGB(20, 20, 23)
local INV_PANEL  = Color3.fromRGB(25, 25, 28)
local INV_HEADER = Color3.fromRGB(30, 30, 33)
local INV_BUTTON = Color3.fromRGB(35, 35, 38)
local INV_ACCENT = Color3.fromRGB(70, 130, 255)
local INV_TEXT   = Color3.fromRGB(255, 255, 255)
local INV_TEXTSEC= Color3.fromRGB(180, 180, 185)
local INV_BORDER = Color3.fromRGB(50, 50, 55)
local INV_SUCCESS= Color3.fromRGB(67, 181, 129)
local INV_DANGER = Color3.fromRGB(237, 66, 69)

local mainPanel = Instance.new("Frame")
mainPanel.Name = "AquariumPanel"
mainPanel.Size = UDim2.new(0, 820, 0, 520)
mainPanel.Position = UDim2.new(0.5, -410, 0.5, -260)
mainPanel.BackgroundColor3 = INV_BG
mainPanel.BorderSizePixel = 0
mainPanel.Visible = false
mainPanel.Parent = screenGui
createCorner(15).Parent = mainPanel
createStroke(INV_BORDER, 2).Parent = mainPanel

-- HEADER

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 60)
header.BackgroundColor3 = INV_HEADER
header.BorderSizePixel = 0
header.Parent = mainPanel
createCorner(15).Parent = header

-- Patch bawah header agar tidak ada gap rounded corner
local headerBottom = Instance.new("Frame")
headerBottom.Size = UDim2.new(1, 0, 0, 15)
headerBottom.Position = UDim2.new(0, 0, 1, -15)
headerBottom.BackgroundColor3 = INV_HEADER
headerBottom.BorderSizePixel = 0
headerBottom.Parent = header

-- Avatar icon (foto kepala player, bulat)
local avatarIcon = Instance.new("ImageLabel")
avatarIcon.Name = "AvatarIcon"
avatarIcon.Size = UDim2.new(0, 42, 0, 42)
avatarIcon.Position = UDim2.new(0, 12, 0.5, -21)
avatarIcon.BackgroundColor3 = INV_BUTTON
avatarIcon.BorderSizePixel = 0
avatarIcon.Image = ""
avatarIcon.ScaleType = Enum.ScaleType.Fit
avatarIcon.Parent = header
createCorner(21).Parent = avatarIcon
createStroke(INV_BORDER, 1.5).Parent = avatarIcon  -- Subtle dark border, bukan accent biru

-- Title "AQUARIUM"
local headerTitle = Instance.new("TextLabel")
headerTitle.Size = UDim2.new(1, -160, 0, 30)
headerTitle.Position = UDim2.new(0, 62, 0, 8)
headerTitle.BackgroundTransparency = 1
headerTitle.Font = Enum.Font.GothamBold
headerTitle.Text = "AQUARIUM"
headerTitle.TextColor3 = INV_TEXT
headerTitle.TextSize = 20
headerTitle.TextXAlignment = Enum.TextXAlignment.Left
headerTitle.TextTruncate = Enum.TextTruncate.AtEnd
headerTitle.Parent = header

-- Sub-label (nama player)
local headerSubLabel = Instance.new("TextLabel")
headerSubLabel.Name = "HeaderSubLabel"
headerSubLabel.Size = UDim2.new(1, -160, 0, 18)
headerSubLabel.Position = UDim2.new(0, 62, 0, 36)
headerSubLabel.BackgroundTransparency = 1
headerSubLabel.Font = Enum.Font.Gotham
headerSubLabel.Text = ""
headerSubLabel.TextColor3 = INV_TEXTSEC
headerSubLabel.TextSize = 12
headerSubLabel.TextXAlignment = Enum.TextXAlignment.Left
headerSubLabel.TextTruncate = Enum.TextTruncate.AtEnd
headerSubLabel.Parent = header


-- Close button
local closeBtn = Instance.new("ImageButton")
closeBtn.Name = "CloseBtn"
closeBtn.Size = UDim2.new(0, 30, 0, 30)
closeBtn.Position = UDim2.new(1, -40, 0.5, 0)
closeBtn.AnchorPoint = Vector2.new(0, 0.5)
closeBtn.BackgroundColor3 = INV_DANGER
closeBtn.BorderSizePixel = 0
closeBtn.Image = "rbxassetid://6031094678"
closeBtn.AutoButtonColor = false
closeBtn.Parent = header
closeBtn.ZIndex = 2

local closePadding = Instance.new("UIPadding")
closePadding.PaddingTop = UDim.new(0.2, 0)
closePadding.PaddingBottom = UDim.new(0.2, 0)
closePadding.PaddingLeft = UDim.new(0.2, 0)
closePadding.PaddingRight = UDim.new(0.2, 0)
closePadding.Parent = closeBtn

createCorner(10).Parent = closeBtn

closeBtn.MouseEnter:Connect(function()
	TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(200, 50, 55)}):Play()
end)
closeBtn.MouseLeave:Connect(function()
	TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = INV_DANGER}):Play()
end)

-- Helper: update avatar + nama di header
local function updateHeaderPlayer(userId, displayName, isOwn)
	avatarIcon.Image = ""
	-- Reset stroke
	for _, c in ipairs(avatarIcon:GetChildren()) do
		if c:IsA("UIStroke") then c:Destroy() end
	end
	if isOwn then
		headerTitle.Text = "AQUARIUM"
		headerSubLabel.Text = displayName
		headerSubLabel.TextColor3 = INV_TEXTSEC
		createStroke(INV_BORDER, 1.5).Parent = avatarIcon
	else
		headerTitle.Text = "AQUARIUM"
		headerSubLabel.Text = displayName .. "'s Aquarium  •  View Only"
		headerSubLabel.TextColor3 = INV_TEXTSEC
		createStroke(INV_BORDER, 1.5).Parent = avatarIcon
	end
	task.spawn(function()
		local ok, thumb = pcall(function()
			return Players:GetUserThumbnailAsync(
				userId,
				Enum.ThumbnailType.HeadShot,
				Enum.ThumbnailSize.Size100x100
			)
		end)
		if ok and thumb then
			avatarIcon.Image = thumb
		end
	end)
end

-- SLOTS LABEL (di bawah header, tengah)

local slotsLabel = Instance.new("TextLabel")
slotsLabel.Size = UDim2.new(0, 180, 0, 28)
slotsLabel.Position = UDim2.new(0.5, -90, 0, 65)
slotsLabel.BackgroundColor3 = INV_BUTTON
slotsLabel.Font = Enum.Font.GothamBold
slotsLabel.Text = "Slots: 0/20"
slotsLabel.TextColor3 = INV_ACCENT
slotsLabel.TextSize = 13
slotsLabel.Parent = mainPanel
createCorner(8).Parent = slotsLabel

-- LEFT PANEL (Fish Inventory)

local leftPanel = Instance.new("Frame")
leftPanel.Name = "InventorySide"
leftPanel.Size = UDim2.new(0.48, 0, 0, 370)
leftPanel.Position = UDim2.new(0.01, 0, 0, 100)
leftPanel.BackgroundColor3 = INV_PANEL
leftPanel.BorderSizePixel = 0
leftPanel.Parent = mainPanel
createCorner(12).Parent = leftPanel
createStroke(INV_BORDER, 1).Parent = leftPanel

local leftTitle = Instance.new("TextLabel")
leftTitle.Size = UDim2.new(1, 0, 0, 40)
leftTitle.BackgroundColor3 = INV_HEADER
leftTitle.BackgroundTransparency = 0
leftTitle.Font = Enum.Font.GothamBold
leftTitle.Text = "FISH INVENTORY"
leftTitle.TextColor3 = INV_TEXT
leftTitle.TextSize = 13
leftTitle.ClipsDescendants = false
leftTitle.Parent = leftPanel
createCorner(12).Parent = leftTitle

-- Patch bawah title agar tidak ada gap
local leftTitlePatch = Instance.new("Frame")
leftTitlePatch.Size = UDim2.new(1, 0, 0, 15)
leftTitlePatch.Position = UDim2.new(0, 0, 1, -15)
leftTitlePatch.BackgroundColor3 = INV_HEADER
leftTitlePatch.BorderSizePixel = 0
leftTitlePatch.Parent = leftTitle

local leftScroll = Instance.new("ScrollingFrame")
leftScroll.Name = "InventoryScroll"
leftScroll.Size = UDim2.new(1, -12, 1, -44)
leftScroll.Position = UDim2.new(0, 6, 0, 42)
leftScroll.BackgroundTransparency = 1
leftScroll.BorderSizePixel = 0
leftScroll.ScrollBarThickness = 5
leftScroll.ScrollBarImageColor3 = INV_BORDER
leftScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
leftScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
leftScroll.Parent = leftPanel

local leftGrid = Instance.new("UIGridLayout")
leftGrid.CellSize = UDim2.new(1, 0, 0, 58)
leftGrid.CellPadding = UDim2.new(0, 0, 0, 4)
leftGrid.SortOrder = Enum.SortOrder.LayoutOrder
leftGrid.Parent = leftScroll

local leftEmptyLabel = Instance.new("TextLabel")
leftEmptyLabel.Size = UDim2.new(1, -20, 0, 60)
leftEmptyLabel.Position = UDim2.new(0, 10, 0, 50)
leftEmptyLabel.BackgroundTransparency = 1
leftEmptyLabel.Font = Enum.Font.GothamMedium
leftEmptyLabel.Text = "No fish in inventory!\nCatch some fish first 🎣"
leftEmptyLabel.TextColor3 = INV_TEXTSEC
leftEmptyLabel.TextSize = 13
leftEmptyLabel.TextXAlignment = Enum.TextXAlignment.Center
leftEmptyLabel.Visible = false
leftEmptyLabel.Parent = leftPanel

-- RIGHT PANEL (Aquarium Contents)

local rightPanel = Instance.new("Frame")
rightPanel.Name = "AquariumSide"
rightPanel.Size = UDim2.new(0.48, 0, 0, 370)
rightPanel.Position = UDim2.new(0.51, 0, 0, 100)
rightPanel.BackgroundColor3 = INV_PANEL
rightPanel.BorderSizePixel = 0
rightPanel.Parent = mainPanel
createCorner(12).Parent = rightPanel
createStroke(INV_BORDER, 1).Parent = rightPanel -- Border kanan

local rightTitle = Instance.new("TextLabel")
rightTitle.Size = UDim2.new(1, 0, 0, 40)
rightTitle.BackgroundColor3 = INV_HEADER
rightTitle.BackgroundTransparency = 0
rightTitle.Font = Enum.Font.GothamBold
rightTitle.Text = "YOUR AQUARIUM"
rightTitle.TextColor3 = INV_ACCENT
rightTitle.TextSize = 13
rightTitle.ClipsDescendants = false
rightTitle.Parent = rightPanel
createCorner(12).Parent = rightTitle

local rightTitlePatch = Instance.new("Frame")
rightTitlePatch.Size = UDim2.new(1, 0, 0, 15)
rightTitlePatch.Position = UDim2.new(0, 0, 1, -15)
rightTitlePatch.BackgroundColor3 = INV_HEADER
rightTitlePatch.BorderSizePixel = 0
rightTitlePatch.Parent = rightTitle

local rightScroll = Instance.new("ScrollingFrame")
rightScroll.Name = "AquariumScroll"
rightScroll.Size = UDim2.new(1, -12, 1, -44)
rightScroll.Position = UDim2.new(0, 6, 0, 42)
rightScroll.BackgroundTransparency = 1
rightScroll.BorderSizePixel = 0
rightScroll.ScrollBarThickness = 5
rightScroll.ScrollBarImageColor3 = INV_BORDER
rightScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
rightScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
rightScroll.Parent = rightPanel

local rightGrid = Instance.new("UIGridLayout")
rightGrid.CellSize = UDim2.new(1, 0, 0, 58)
rightGrid.CellPadding = UDim2.new(0, 0, 0, 4)
rightGrid.SortOrder = Enum.SortOrder.LayoutOrder
rightGrid.Parent = rightScroll

local rightEmptyLabel = Instance.new("TextLabel")
rightEmptyLabel.Size = UDim2.new(1, -20, 0, 60)
rightEmptyLabel.Position = UDim2.new(0, 10, 0, 50)
rightEmptyLabel.BackgroundTransparency = 1
rightEmptyLabel.Font = Enum.Font.GothamMedium
rightEmptyLabel.Text = "No fish in aquarium yet!\n← Add fish from your inventory"
rightEmptyLabel.TextColor3 = INV_TEXTSEC
rightEmptyLabel.TextSize = 13
rightEmptyLabel.TextXAlignment = Enum.TextXAlignment.Center
rightEmptyLabel.Visible = false
rightEmptyLabel.Parent = rightPanel

-- UPGRADE BUTTON

local upgradeBtn = Instance.new("TextButton")
upgradeBtn.Name = "UpgradeBtn"
upgradeBtn.Size = UDim2.new(0, 240, 0, 38)
upgradeBtn.Position = UDim2.new(0.5, -120, 1, -50)
upgradeBtn.BackgroundColor3 = INV_ACCENT
upgradeBtn.BorderSizePixel = 0
upgradeBtn.Font = Enum.Font.GothamBold
upgradeBtn.Text = "⬆️ Upgrade Aquarium"
upgradeBtn.TextSize = 14
upgradeBtn.TextColor3 = INV_TEXT
upgradeBtn.AutoButtonColor = false
upgradeBtn.Parent = mainPanel
createCorner(8).Parent = upgradeBtn

upgradeBtn.MouseEnter:Connect(function()
	TweenService:Create(upgradeBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(90, 150, 255)}):Play()
end)

upgradeBtn.MouseLeave:Connect(function()
	TweenService:Create(upgradeBtn, TweenInfo.new(0.2), {BackgroundColor3 = INV_ACCENT}):Play()
end)

upgradeBtn.MouseButton1Click:Connect(function()
	if upgradeAquariumEvent then
		upgradeAquariumEvent:FireServer()
		task.delay(0.5, function()
			refreshUI()
		end)
	end
end)


-- FISH MODEL LOADER (sama dengan NewFishDiscoveryUi)

local FishModelsFolder = ReplicatedStorage:FindFirstChild("FishModels")
	or (ReplicatedStorage:FindFirstChild("Models") and ReplicatedStorage.Models:FindFirstChild("Fish"))
	or (ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("FishModels"))
	or workspace:FindFirstChild("FishModels")

local function findFishModelRecursive(folder, fishId)
	if not folder then return nil end
	local spaceName = fishId:gsub("_", " ")
	-- Direct child (underscore)
	local m = folder:FindFirstChild(fishId)
	if m then return m end
	-- Direct child (space)
	m = folder:FindFirstChild(spaceName)
	if m then return m end
	-- Search in sub-folders (Common/, Rare/, Legendary/, dll.)
	for _, sub in ipairs(folder:GetChildren()) do
		if sub:IsA("Folder") or sub:IsA("Model") then
			m = sub:FindFirstChild(fishId) or sub:FindFirstChild(spaceName)
			if m then return m end
		end
	end
	return nil
end

-- Buat ViewportFrame dengan model 3D ikan yang berputar OR ImageID if available
local function createFishViewport(parent, fishId, rarityColor)
	local fishData = FishConfig.Fish[fishId]
	
	-- Jika ada ImageID, gunakan ImageLabel
	if fishData and fishData.ImageID and fishData.ImageID ~= "" then
		local icon = Instance.new("ImageLabel")
		icon.Size = UDim2.new(0, 50, 0, 50)
		icon.Position = UDim2.new(0, 8, 0.5, -25)
		icon.BackgroundColor3 = Color3.fromRGB(20, 10, 10)
		icon.BorderSizePixel = 0
		icon.Image = fishData.ImageID
		icon.Parent = parent
		createCorner(6).Parent = icon
		createStroke(rarityColor, 1.5).Parent = icon
		
		return icon
	end

	-- Fallback ke ViewportFrame 3D
	local vpFrame = Instance.new("ViewportFrame")
	vpFrame.Size = UDim2.new(0, 50, 0, 50)
	vpFrame.Position = UDim2.new(0, 8, 0.5, -25)
	vpFrame.BackgroundColor3 = Color3.fromRGB(20, 10, 10)
	vpFrame.BorderSizePixel = 0
	vpFrame.Ambient = Color3.fromRGB(180, 180, 180)
	vpFrame.LightColor = Color3.fromRGB(255, 255, 255)
	vpFrame.LightDirection = Vector3.new(-1, -1, -0.5)
	vpFrame.Parent = parent
	createCorner(6).Parent = vpFrame
	createStroke(rarityColor, 1.5).Parent = vpFrame

	-- Load model
	if FishModelsFolder then
		local fishModel = findFishModelRecursive(FishModelsFolder, fishId)
		if fishModel then
			local worldModel = Instance.new("WorldModel")
			worldModel.Parent = vpFrame

			local cloned = fishModel:Clone()
			cloned.Parent = worldModel

			-- Reset pivot ke origin
			if cloned:IsA("Model") then
				cloned:PivotTo(CFrame.new(0, 0, 0))
			elseif cloned:IsA("BasePart") then
				cloned.CFrame = CFrame.new(0, 0, 0)
			end

			-- Auto-fit camera
			local modelSize = cloned:GetExtentsSize()
			local maxDim = math.max(modelSize.X, modelSize.Y, modelSize.Z)
			local fov = 60
			local distance = (maxDim / 2) / math.tan(math.rad(fov / 2)) * 1.3

			local camera = Instance.new("Camera")
			camera.FieldOfView = fov
			local angle = math.rad(15)
			camera.CFrame = CFrame.new(
				Vector3.new(distance * 0.8, maxDim * 0.1, distance * 0.6),
				Vector3.new(0, 0, 0)
			)
			camera.Parent = vpFrame
			vpFrame.CurrentCamera = camera

			-- Rotasi perlahan
			task.spawn(function()
				while vpFrame.Parent do
					if cloned and cloned.Parent then
						cloned:PivotTo(cloned:GetPivot() * CFrame.Angles(0, math.rad(1.2), 0))
					end
					task.wait(0.016)
				end
			end)
		end
	end

	return vpFrame
end

-- FISH CARD CREATION

local function createFishCard(fishData, parent, isAquariumSide)
	local rarity = fishData.Rarity or "Common"
	local rarityColor = getRarityColor(rarity)

	local card = Instance.new("Frame")
	card.Size = UDim2.new(1, 0, 0, 58)
	card.BackgroundColor3 = INV_PANEL
	card.BorderSizePixel = 0
	card.Parent = parent
	createCorner(8).Parent = card

	-- ViewportFrame / ImageLabel ikan dengan border rarity
	createFishViewport(card, fishData.FishId, rarityColor)

	-- Fish name
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Size = UDim2.new(0.5, -10, 0, 22)
	nameLabel.Position = UDim2.new(0, 68, 0, 8)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.Text = fishData.Name or "Unknown"
	nameLabel.TextColor3 = INV_TEXT
	nameLabel.TextSize = 12
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Parent = card

	-- Rarity + count
	local infoLabel = Instance.new("TextLabel")
	infoLabel.Size = UDim2.new(0.5, -10, 0, 18)
	infoLabel.Position = UDim2.new(0, 68, 0, 32)
	infoLabel.BackgroundTransparency = 1
	infoLabel.Font = Enum.Font.Gotham
	infoLabel.Text = string.format("%s  •  x%d", rarity, fishData.Count or 1)
	infoLabel.TextColor3 = rarityColor
	infoLabel.TextSize = 11
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.Parent = card

	-- Action button (Add / Remove) - hanya jika bukan view-only
	if not isViewOnly then
		local actionBtn = Instance.new("TextButton")
		actionBtn.AnchorPoint = Vector2.new(1, 0.5)
		actionBtn.Size = UDim2.new(0, 90, 0, 34)
		actionBtn.Position = UDim2.new(1, -8, 0.5, 0)
		actionBtn.Font = Enum.Font.GothamBold
		actionBtn.TextSize = 14
		actionBtn.TextScaled = false
		actionBtn.TextWrapped = false
		actionBtn.AutoButtonColor = false
		actionBtn.Parent = card
		createCorner(6).Parent = actionBtn

		if isAquariumSide then
			actionBtn.BackgroundColor3 = INV_DANGER
			actionBtn.Text = "← Remove"
			actionBtn.TextColor3 = INV_TEXT

			actionBtn.MouseButton1Click:Connect(function()
				if removeFishEvent then
					removeFishEvent:FireServer(fishData.FishId, 1)
					task.delay(0.3, refreshUI)
				end
			end)
			actionBtn.MouseEnter:Connect(function()
				TweenService:Create(actionBtn, TweenInfo.new(0.1), { BackgroundColor3 = Color3.fromRGB(255, 100, 100) }):Play()
			end)
			actionBtn.MouseLeave:Connect(function()
				TweenService:Create(actionBtn, TweenInfo.new(0.1), { BackgroundColor3 = INV_DANGER }):Play()
			end)
		else
			actionBtn.BackgroundColor3 = INV_SUCCESS
			actionBtn.Text = "+ Add"
			actionBtn.TextColor3 = INV_TEXT

			actionBtn.MouseButton1Click:Connect(function()
				if addFishEvent then
					addFishEvent:FireServer(fishData.FishId, 1)
					task.delay(0.3, refreshUI)
				end
			end)
			actionBtn.MouseEnter:Connect(function()
				TweenService:Create(actionBtn, TweenInfo.new(0.1), { BackgroundColor3 = Color3.fromRGB(90, 210, 150) }):Play()
			end)
			actionBtn.MouseLeave:Connect(function()
				TweenService:Create(actionBtn, TweenInfo.new(0.1), { BackgroundColor3 = INV_SUCCESS }):Play()
			end)
		end
	end

	return card
end




-- UI UPDATE FUNCTIONS

local function clearScrollFrame(scrollFrame)
	for _, child in ipairs(scrollFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

function refreshUI()
	if not isOpen then return end

	-- Fetch fresh data
	local success, data = pcall(function()
		return getAquariumDataFunc:InvokeServer()
	end)

	if not success or not data then return end

	cachedAquariumData = data

	local rarityOrder = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7, Monster = 8 }

	-- Inventory side (left)
	clearScrollFrame(leftScroll)

	local inventoryList = data.FishInventory or {}
	table.sort(inventoryList, function(a, b)
		local orderA = rarityOrder[a.Rarity] or 0
		local orderB = rarityOrder[b.Rarity] or 0
		if orderA == orderB then return a.Name < b.Name end
		return orderB < orderA
	end)

	if #inventoryList == 0 then
		leftEmptyLabel.Visible = true
	else
		leftEmptyLabel.Visible = false
		for _, fishData in ipairs(inventoryList) do
			createFishCard(fishData, leftScroll, false)
		end
	end

	-- Aquarium side (right)
	clearScrollFrame(rightScroll)

	local aquariumList = data.AquariumInventory or {}
	table.sort(aquariumList, function(a, b)
		local orderA = rarityOrder[a.Rarity] or 0
		local orderB = rarityOrder[b.Rarity] or 0
		if orderA == orderB then return a.Name < b.Name end
		return orderB < orderA
	end)

	if #aquariumList == 0 then
		rightEmptyLabel.Visible = true
	else
		rightEmptyLabel.Visible = false
		for _, fishData in ipairs(aquariumList) do
			createFishCard(fishData, rightScroll, true)
		end
	end

	-- slots label
	local totalFish = data.TotalFishInAquarium or 0
	local maxSlots = data.AquariumMaxSlots or 20
	slotsLabel.Text = string.format("Slots: %d/%d", totalFish, maxSlots)

	-- upgrade button
	local level = data.AquariumUpgradeLevel or 0
	local nextTier = AquariumConfig.GetNextUpgradeTier(level)
	if nextTier then
		upgradeBtn.Text = string.format("⬆️ Upgrade (Lv.%d) - $%d", nextTier.Level, nextTier.Cost)
		upgradeBtn.Visible = true
	else
		upgradeBtn.Text = "⬆️ MAX LEVEL"
		upgradeBtn.Visible = true
	end

	log("UI refreshed")
end

local function refreshViewOnlyUI(plotId)
	if not isOpen or not isViewOnly then return end

	local success, data = pcall(function()
		return getPlotAquariumDataFunc:InvokeServer(plotId)
	end)

	if not success or not data then return end

	clearScrollFrame(rightScroll)

	local aqInv = data.AquariumInventory or {}
	local fishList = {}
	for fishId, count in pairs(aqInv) do
		local fishData = FishConfig.Fish[fishId]
		if fishData then
			table.insert(fishList, { FishId = fishId, Count = count, Name = fishData.Name, Rarity = fishData.Rarity })
		end
	end

	if #fishList == 0 then
		rightEmptyLabel.Visible = true
	else
		rightEmptyLabel.Visible = false
		for _, fish in ipairs(fishList) do
			createFishCard(fish, rightScroll, true)
		end
	end

	local totalFish = data.TotalFish or 0
	local maxSlots = data.AquariumMaxSlots or 20
	slotsLabel.Text = string.format("Slots: %d/%d", totalFish, maxSlots)

	-- View-only: sembunyikan upgrade + left panel, expand right panel
	upgradeBtn.Visible = false
	leftPanel.Visible = false
	rightPanel.Size = UDim2.new(0.98, 0, 0, 370)
	rightPanel.Position = UDim2.new(0.01, 0, 0, 100)

	-- header: nama + avatar player lain
	local ownerName = data.OwnerName or "Player"
	local ownerUserId = data.OwnerUserId or 0
	updateHeaderPlayer(ownerUserId, ownerName, false)
end

-- OPEN / CLOSE

local openedFromPosition = nil -- Posisi dari mana panel dibuka (untuk auto-close check)

local function openPanel(plotId, viewOnly, triggerPosition)
	if isOpen then return end

	isOpen = true
	isViewOnly = viewOnly or false
	currentPlotId = plotId

	-- Simpan posisi asal buka panel
	if triggerPosition then
		openedFromPosition = triggerPosition
	else
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		openedFromPosition = hrp and hrp.Position or nil
	end

	-- Reset panel layout ke default (dua panel kiri-kanan)
	leftPanel.Size = UDim2.new(0.48, 0, 0, 370)
	leftPanel.Position = UDim2.new(0.01, 0, 0, 100)
	rightPanel.Size = UDim2.new(0.48, 0, 0, 370)
	rightPanel.Position = UDim2.new(0.51, 0, 0, 100)
	leftPanel.Visible = not isViewOnly
	rightPanel.Visible = true
	upgradeBtn.Visible = not isViewOnly

	if isViewOnly then
		-- View-only: expand right panel
		rightPanel.Size = UDim2.new(0.98, 0, 0, 370)
		rightPanel.Position = UDim2.new(0.01, 0, 0, 100)
		refreshViewOnlyUI(plotId)
	else
		-- Own aquarium
		updateHeaderPlayer(player.UserId, player.DisplayName, true)
		refreshUI()
	end

	mainPanel.Visible = true
	mainPanel.Size = UDim2.new(0, 0, 0, 0)
	mainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)

	TweenService:Create(mainPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.new(0, 820, 0, 520),
		Position = UDim2.new(0.5, -410, 0.5, -260),
	}):Play()

	log("Panel opened for " .. plotId)
end

local function closePanel()
	if not isOpen then return end

	TweenService:Create(mainPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.new(0, 0, 0, 0),
		Position = UDim2.new(0.5, 0, 0.5, 0),
	}):Play()

	task.delay(0.2, function()
		mainPanel.Visible = false
		isOpen = false
		isViewOnly = false
		currentPlotId = nil
		openedFromPosition = nil
	end)

	log("Panel closed")
end

closeBtn.MouseButton1Click:Connect(function()
	closePanel()
end)

-- Close with Escape key
UserInputService.InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Escape and isOpen then
		closePanel()
	end
end)

-- 3D FISH VISUALIZATION (MULTIPLAYER-SAFE)
-- Fish MODELS are spawned by the SERVER (visible to ALL players).
-- This client HIDES server models (transparency=1) and creates LOCAL clones for animation.
-- Server models are NEVER destroyed by clients - they stay for replication to all players.

local activeFishVisuals = {} -- { plotId = { fishStates } }
local hiddenServerModels = {} -- hidden models per plot
local lodTimer = 0
local LOD_CHECK_INTERVAL = AquariumConfig.LODCheckInterval or 0.5

-- Use existing BaseFishSpawn folder in Workspace for server-spawned fish
local fishVisualsContainer = workspace:WaitForChild("BaseFishSpawn", 10)
if fishVisualsContainer then
	warn("[FISH DEBUG] BaseFishSpawn container ready (".. #fishVisualsContainer:GetChildren() .. "plot folders)")
else
	warn("[FISH DEBUG] BaseFishSpawn folder NOT FOUND in Workspace!")
end

local updateDebounce = {} -- debounce per plotId (true = currently updating)
local pendingVisualSetup = {} -- plotId = true jika ada pending setup menunggu debounce selesai

-- Helper: Hide a server model (set all parts to Transparency=1) - does NOT destroy
local function hideServerModel(model)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			desc.Transparency = 1
		end
	end
end

-- Helper: Show a server model (restore original transparency)
local function showServerModel(model)
	for _, desc in ipairs(model:GetDescendants()) do
		if desc:IsA("BasePart") then
			-- Server fish are always visible by default (Transparency 0)
			-- For special parts, check attribute
			local origTrans = desc:GetAttribute("OriginalTransparency")
			desc.Transparency = origTrans or 0
		end
	end
end

local function clearFishVisuals(plotId)
	-- Clean up local clones and animation states
	if activeFishVisuals[plotId] then
		warn("[FISH DEBUG] Clearing ".. #activeFishVisuals[plotId] .. "swim states for ".. plotId)
		for _, fishState in ipairs(activeFishVisuals[plotId]) do
			if fishState then
				-- Destroy the local clone
				if fishState.model and fishState.model.Parent then
					fishState.model:Destroy()
				end
				fishState.model = nil
				fishState.rootPart = nil
				fishState.partOffsets = nil
				fishState.origTransparencies = nil
			end
		end
		activeFishVisuals[plotId] = nil
	end

	-- Restore visibility of server models we previously hid
	if hiddenServerModels[plotId] then
		for _, serverModel in ipairs(hiddenServerModels[plotId]) do
			if serverModel and serverModel.Parent then
				showServerModel(serverModel)
			end
		end
		hiddenServerModels[plotId] = nil
	end

	-- Also remove the local plot folder
	local localFishFolder = workspace:FindFirstChild("LocalFishVisuals_" .. player.UserId)
	if localFishFolder then
		local localPlotFolder = localFishFolder:FindFirstChild(plotId)
		if localPlotFolder then
			localPlotFolder:Destroy()
		end
	end
end

local function updatePlotFishVisuals(plotId, aquariumData)
	-- Debounce: jika sedang berjalan, tandai pending dengan data terbaru lalu return
	if updateDebounce[plotId] then
		warn("[FISH DEBUG] Update sedang berjalan untuk ".. plotId .. " - queue pending update")
		pendingVisualSetup[plotId] = aquariumData -- jalankan setelah setup selesai
		return
	end
	updateDebounce[plotId] = true

	-- Wrap in pcall so debounce ALWAYS gets released
	local ok, err = pcall(function()
		warn("[FISH DEBUG] ========== updatePlotFishVisuals START ==========")
		warn("[FISH DEBUG] plotId: ".. tostring(plotId))
		clearFishVisuals(plotId)

		if not aquariumData then
			warn("[FISH DEBUG] aquariumData is nil (plot released) - cleared animations")
			return
		end

		if not fishVisualsContainer then
			warn("[FISH DEBUG] ABORT: BaseFishSpawn container not found!")
			return
		end

		-- Find the plot folder in BaseFishSpawn
		local plotFolder = fishVisualsContainer:FindFirstChild(plotId)
		if not plotFolder then
			warn("[FISH DEBUG] Plot folder '".. plotId .. "'NOT FOUND in BaseFishSpawn!")
			return
		end

		-- Get swim bounds (Prioritize Server Attributes for Streaming stability)
		local aquariumCF = plotFolder:GetAttribute("AquariumCF")
		local aquariumSize = plotFolder:GetAttribute("AquariumSize")
		local boundSource = "Attributes"

		if not aquariumCF or not aquariumSize then
			-- Fallback to finding the part
			local boundingBox = plotFolder:FindFirstChild("AquariumBoundingBox")
				or plotFolder:WaitForChild("AquariumBoundingBox", 3)
			
			if boundingBox then
				aquariumCF = boundingBox.CFrame
				aquariumSize = boundingBox.Size
				boundSource = "Part"
			else
				warn("[FISH DEBUG] Aquarium bounds not found on Plot, using hardcoded fallback!")
				aquariumCF = CFrame.new(-798, 198, 1806) -- Near Plot_2 position as global fallback
				aquariumSize = Vector3.new(80, 30, 80)
				boundSource = "Hardcoded"
			end
		end
		warn(string.format("[FISH DEBUG] Bounds via %s: Pos=%s, Size=%s", boundSource, tostring(aquariumCF.Position), tostring(aquariumSize)))

		-- Wait for server to finish spawning fish models (they replicate to client)
		task.wait(1)

		-- Find server-spawned fish models in the plot folder (with retry)
		local fishModels = {}
		for attempt = 1, 3 do
			fishModels = {}
			for _, child in ipairs(plotFolder:GetChildren()) do
				if child:IsA("Model") and child.Name:sub(1, 13) == "AquariumFish_" then
					table.insert(fishModels, child)
				end
			end
			if #fishModels > 0 then break end
			warn("[FISH DEBUG] Attempt ".. attempt .. "/3: No fish found yet, waiting 1s...")
			task.wait(1)
		end

		warn("[FISH DEBUG] Found ".. #fishModels .. "server-spawned fish in BaseFishSpawn.".. plotId)

		if #fishModels == 0 then
			warn("[FISH DEBUG] No fish models found after retries - server may not have spawned them")
			return
		end

		-- Create LOCAL folder for animated clones (client-owned = can PivotTo freely)
		-- Use player-specific folder name to avoid conflicts between players
		local localFolderName = "LocalFishVisuals_" .. player.UserId
		local localFishFolder = workspace:FindFirstChild(localFolderName)
		if not localFishFolder then
			localFishFolder = Instance.new("Folder")
			localFishFolder.Name = localFolderName
			localFishFolder.Parent = workspace
		end

		local localPlotFolder = localFishFolder:FindFirstChild(plotId)
		if localPlotFolder then
			localPlotFolder:Destroy()
		end
		localPlotFolder = Instance.new("Folder")
		localPlotFolder.Name = plotId
		localPlotFolder.Parent = localFishFolder

		-- Clone server fish models locally, then HIDE the server originals (NOT destroy!)
		local fishStates = {}
		local serverModelsHidden = {}

		for _, serverFishModel in ipairs(fishModels) do
			local fishId = serverFishModel:GetAttribute("FishId") or serverFishModel.Name:sub(14)
			local rarity = serverFishModel:GetAttribute("Rarity") or "Common"

			-- Wait for model's parts to stream in (StreamingEnabled can delay MeshParts)
			local hasParts = serverFishModel:FindFirstChildWhichIsA("BasePart", true)
			if not hasParts then
				warn("[FISH DEBUG] Waiting for parts to stream in: " .. serverFishModel.Name)
				local waited = 0
				while waited < 3 do
					task.wait(0.2)
					waited = waited + 0.2
					hasParts = serverFishModel:FindFirstChildWhichIsA("BasePart", true)
					if hasParts then break end
				end
				if not hasParts then
					warn("[FISH DEBUG] SKIPPED ".. serverFishModel.Name .. " - no parts after 3s wait")
					continue
				end
			end

			-- Clone (parts are now available)
			local localClone = serverFishModel:Clone()
			localClone.Name = serverFishModel.Name
			localClone.Parent = localPlotFolder

			-- Let FishSwimController handle model setup
			local fishState = FishSwimController.CreateFish(localClone, fishId, rarity, aquariumCF, aquariumSize)
			if fishState then
				table.insert(fishStates, fishState)
				-- HIDE server model (set Transparency=1) instead of destroying
				-- This keeps the model in the server's replication tree for OTHER clients
				hideServerModel(serverFishModel)
				table.insert(serverModelsHidden, serverFishModel)
				warn("[FISH DEBUG] Local clone + swim state for: ".. localClone.Name .. "(rarity=".. rarity .. ")")
			else
				-- Clone failed - destroy clone but KEEP server model visible as fallback
				localClone:Destroy()
				warn("[FISH DEBUG] Swim state FAILED for: ".. serverFishModel.Name .. "(server model kept visible)")
			end
		end

		activeFishVisuals[plotId] = fishStates
		hiddenServerModels[plotId] = serverModelsHidden
		warn("[FISH DEBUG] ========== RESULT: ".. #fishStates .. "fish animated for ".. plotId .. "==========")

		-- Debug: verify heartbeat will process these fish
		if #fishStates > 0 then
			local firstFish = fishStates[1]
			warn("[SWIM DEBUG] First fish state check:")
			warn("   model=" .. tostring(firstFish.model) .. " parent=" .. tostring(firstFish.model and firstFish.model.Parent))
			warn("   visible=" .. tostring(firstFish.visible) .. " speed=" .. tostring(firstFish.baseSpeed))
			warn("   basePos=" .. tostring(firstFish.position))
			warn("   target=" .. tostring(firstFish.currentTarget))
			warn("   aquariumCF=" .. tostring(firstFish.aquariumCF))
			warn("   halfSize=" .. tostring(firstFish.aquariumHalfSize))
		end
	end)

	-- ALWAYS release debounce, even on error
	updateDebounce[plotId] = nil

	-- Jika ada pending setup yang menunggu, jalankan dengan data terbaru
	if pendingVisualSetup[plotId] then
		local pendingData = pendingVisualSetup[plotId]
		pendingVisualSetup[plotId] = nil
		warn("[FISH DEBUG] Running pending setup for ".. plotId)
		task.spawn(function()
			task.wait(0.5)
			updatePlotFishVisuals(plotId, pendingData)
		end)
	end

	if not ok then
		warn("[FISH DEBUG] updatePlotFishVisuals ERROR for ".. plotId .. ": ".. tostring(err))
	end
end


-- Fish swim animation + LOD heartbeat loop
local swimConnection = nil
local swimDebugTimer = 0

local function startSwimLoop()
	if swimConnection then return end

	swimConnection = RunService.Heartbeat:Connect(function(dt)
		local camera = workspace.CurrentCamera
		if not camera then return end
		local cameraPos = camera.CFrame.Position

		-- Periodic LOD check (not every frame, for performance)
		lodTimer = lodTimer + dt
		local doLodCheck = lodTimer >= LOD_CHECK_INTERVAL
		if doLodCheck then
			lodTimer = 0
		end

		-- Recurring debug status (every 10s instead of 5s to reduce spam)
		swimDebugTimer = swimDebugTimer + dt
		if swimDebugTimer >= 10 then
			swimDebugTimer = 0
			local totalFish = 0
			local visibleCount = 0
			local activePlotsCount = 0
			for plotId, fishStates in pairs(activeFishVisuals) do
				activePlotsCount = activePlotsCount + 1
				totalFish = totalFish + #fishStates
				for _, fs in ipairs(fishStates) do
					if fs.visible then visibleCount = visibleCount + 1 end
				end
			end
			if totalFish > 0 then
				warn(string.format("[FISH STATUS] Plots:%d | Total:%d | Visible:%d", 
					activePlotsCount, totalFish, visibleCount))
			end
		end

		for plotId, fishStates in pairs(activeFishVisuals) do
			-- LOD update (periodic)
			if doLodCheck then
				FishSwimController.UpdateLOD(fishStates, cameraPos)
			end

			-- ALL fish (movement always runs; PivotTo only when visible)
			for _, fishState in ipairs(fishStates) do
				FishSwimController.UpdateFish(fishState, dt)
			end
		end
	end)
end

-- Start the movement loop IMMEDIATELY so it's ready when fish spawn
startSwimLoop()

-- PROXIMITY PROMPT SETUP

local activeWaypoints = {} -- { plotId = BillboardGui }

-- Find the Proximity Prompt Position part for prompt attachment
local function findPromptParent(baseModel, plotId)
	-- Step 1: Try "Proximity Prompt Position" in BaseFishSpawn/{plotId}
	if plotId and fishVisualsContainer then
		local plotFolder = fishVisualsContainer:FindFirstChild(plotId)
			or fishVisualsContainer:WaitForChild(plotId, 5)
		if plotFolder then
			local promptPos = plotFolder:FindFirstChild("Proximity Prompt Position")
				or plotFolder:WaitForChild("Proximity Prompt Position", 5)
			if promptPos and promptPos:IsA("BasePart") then
				log(string.format("Prompt parent: Proximity Prompt Position for %s", plotId))
				return promptPos
			end
		end
	end

	-- Step 2: Fallback - search for Aquarium by config names inside Base model
	for _, searchName in ipairs(AquariumConfig.AquariumSearchNames) do
		local found = baseModel:FindFirstChild(searchName, true)
		if found then
			if found:IsA("BasePart") then
				return found
			elseif found:IsA("Model") then
				local innerPart = found:FindFirstChildWhichIsA("BasePart", true)
				if innerPart then
					return innerPart
				end
			end
		end
	end

	-- Step 3: Fallback to PrimaryPart or any BasePart descendant
	if baseModel.PrimaryPart then
		return baseModel.PrimaryPart
	end

	return baseModel:FindFirstChildWhichIsA("BasePart", true)
end

-- Create waypoint BillboardGui on a BasePart
local function createWaypoint(basePart, baseModel, plotId)
	-- Remove existing waypoint if any
	if activeWaypoints[plotId] then
		activeWaypoints[plotId]:Destroy()
		activeWaypoints[plotId] = nil
	end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "AquariumWaypoint_" .. plotId
	billboard.Size = UDim2.new(0, 220, 0, 80)
	billboard.StudsOffset = Vector3.new(0, 8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 500
	billboard.Adornee = basePart
	billboard.Active = false

	-- Background frame
	local bgFrame = Instance.new("Frame")
	bgFrame.Size = UDim2.new(1, 0, 1, 0)
	bgFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22)  -- Lebih gelap, konsisten dark UI
	bgFrame.BackgroundTransparency = 0.1
	bgFrame.BorderSizePixel = 0
	bgFrame.Parent = billboard
	createCorner(12).Parent = bgFrame
	-- Simple dark border, bukan warna warni
	local bgStroke = createStroke(Color3.fromRGB(50, 50, 60), 1)
	bgStroke.Transparency = 0.35
	bgStroke.Parent = bgFrame

	-- Avatar ImageLabel (foto kepala player, bulat)
	local avatarImg = Instance.new("ImageLabel")
	avatarImg.Name = "AvatarImg"
	avatarImg.Size = UDim2.new(0, 54, 0, 54)
	avatarImg.Position = UDim2.new(0, 6, 0.5, -27)
	avatarImg.BackgroundColor3 = Color3.fromRGB(20, 30, 50)
	avatarImg.BorderSizePixel = 0
	avatarImg.Image = ""
	avatarImg.ScaleType = Enum.ScaleType.Fit
	avatarImg.Parent = bgFrame
	createCorner(27).Parent = avatarImg -- Bulat penuh
	-- Avatar border gelap subtle
	local avatarStroke = createStroke(Color3.fromRGB(60, 60, 70), 1.5)
	avatarStroke.Transparency = 0.2
	avatarStroke.Parent = avatarImg

	-- Nama aquarium (baris atas)
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "WaypointText"
	nameLabel.Size = UDim2.new(1, -70, 0, 28)
	nameLabel.Position = UDim2.new(0, 66, 0, 8)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 13
	nameLabel.TextColor3 = COLORS.Text
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Parent = bgFrame

	-- Sub-label (baris bawah: "Your Aquarium" / "PlayerName's Aquarium")
	local subLabel = Instance.new("TextLabel")
	subLabel.Name = "SubLabel"
	subLabel.Size = UDim2.new(1, -70, 0, 18)
	subLabel.Position = UDim2.new(0, 66, 0, 36)
	subLabel.BackgroundTransparency = 1
	subLabel.Font = Enum.Font.Gotham
	subLabel.TextSize = 11
	subLabel.TextColor3 = COLORS.TextSecondary
	subLabel.TextXAlignment = Enum.TextXAlignment.Left
	subLabel.TextTruncate = Enum.TextTruncate.AtEnd
	subLabel.Parent = bgFrame

	-- Distance label (bawah)
	local distLabel = Instance.new("TextLabel")
	distLabel.Name = "DistanceText"
	distLabel.Size = UDim2.new(1, -70, 0, 14)
	distLabel.Position = UDim2.new(0, 66, 0, 56)
	distLabel.BackgroundTransparency = 1
	distLabel.Font = Enum.Font.Gotham
	distLabel.TextSize = 10
	distLabel.TextColor3 = COLORS.TextSecondary
	distLabel.TextXAlignment = Enum.TextXAlignment.Left
	distLabel.Parent = bgFrame

	-- Track last loaded userId to avoid redundant thumbnail requests
	local lastLoadedUserId = nil

	-- Load avatar thumbnail async
	local function loadAvatar(userId)
		if lastLoadedUserId == userId then return end
		lastLoadedUserId = userId
		avatarImg.Image = "" -- Reset sementara
		if userId == 0 then return end
		task.spawn(function()
			local ok, thumb = pcall(function()
				return Players:GetUserThumbnailAsync(
					userId,
					Enum.ThumbnailType.HeadShot,
					Enum.ThumbnailSize.Size100x100
				)
			end)
			if ok and thumb and lastLoadedUserId == userId then
				avatarImg.Image = thumb
			end
		end)
	end

	-- waypoint appearance + avatar berdasarkan ownership
	local function updateWaypoint()
		local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
		local ownerName = baseModel:GetAttribute("OwnerName") or ""

		if ownerUserId == player.UserId then
			-- YOUR aquarium
			nameLabel.Text = ownerName -- Nama player sendiri
			subLabel.Text = "⭐ Your Aquarium"
			subLabel.TextColor3 = Color3.fromRGB(100, 255, 160)
			nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			bgFrame.BackgroundColor3 = Color3.fromRGB(5, 30, 20)
			bgStroke.Color = Color3.fromRGB(80, 255, 130)
			avatarStroke.Color = Color3.fromRGB(80, 255, 130)
			billboard.MaxDistance = 150
			loadAvatar(ownerUserId)
		elseif ownerUserId ~= 0 then
			-- Other player's aquarium
			nameLabel.Text = ownerName
			subLabel.Text = "🐟 Aquarium"
			subLabel.TextColor3 = COLORS.Accent
			nameLabel.TextColor3 = COLORS.Text
			bgFrame.BackgroundColor3 = Color3.fromRGB(10, 20, 35)
			bgStroke.Color = COLORS.Accent
			avatarStroke.Color = COLORS.Accent
			billboard.MaxDistance = 150
			loadAvatar(ownerUserId)
		else
			-- Empty plot - hide waypoint
			billboard.Enabled = false
			lastLoadedUserId = nil
			avatarImg.Image = ""
			return
		end
		billboard.Enabled = true
	end

	updateWaypoint()

	-- Watch for ownership changes (saat plot di-assign/release)
	baseModel:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		updateWaypoint()
	end)

	billboard.Parent = screenGui
	billboard.Enabled = false -- [TEMP HIDE] Sembunyikan UI info player/aquarium sementara
	activeWaypoints[plotId] = billboard

	return billboard
end

-- Setup prompt + waypoint untuk single base model (returns true jika sukses)
local function setupSingleBase(baseModel)
	-- Tunggu PlotId attribute tersedia (bisa terlambat saat streaming)
	local plotId = baseModel:GetAttribute("PlotId")
	if not plotId then
		-- Coba tunggu sebentar
		for _ = 1, 10 do
			task.wait(0.5)
			plotId = baseModel:GetAttribute("PlotId")
			if plotId then break end
		end
	end
	if not plotId then return true end -- No plotId = not relevant, skip (not a failure)

	local promptParent = findPromptParent(baseModel, plotId)
	if not promptParent then
		return false -- retry needed
	end

	-- Avoid duplicate prompts
	local existingPrompt = promptParent:FindFirstChildOfClass("ProximityPrompt")
	if existingPrompt then existingPrompt:Destroy() end

	-- Create proximity prompt
	local prompt = Instance.new("ProximityPrompt")
	prompt.MaxActivationDistance = AquariumConfig.PromptDistance
	prompt.HoldDuration = AquariumConfig.PromptHoldDuration
	prompt.RequiresLineOfSight = false

	-- Set text based on ownership
	local function updatePromptText()
		local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
		local ownerName = baseModel:GetAttribute("OwnerName") or ""

		if ownerUserId == player.UserId then
			prompt.ActionText = "Manage Aquarium"
			prompt.ObjectText = "Your Aquarium 🐟"
		elseif ownerUserId ~= 0 then
			prompt.ActionText = "View Aquarium"
			prompt.ObjectText = ownerName .. "'s Aquarium"
		else
			prompt.ActionText = ""
			prompt.ObjectText = "Empty Plot"
			prompt.Enabled = false
			return
		end
		prompt.Enabled = true
	end

	updatePromptText()

	-- Watch for ownership changes
	baseModel:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
		updatePromptText()
	end)

	-- Handle trigger
	prompt.Triggered:Connect(function()
		local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
		if ownerUserId == 0 then return end

		local isOwner = (ownerUserId == player.UserId)
		openPanel(plotId, not isOwner, promptParent.Position)
	end)

	prompt.Parent = promptParent

	-- Create waypoint marker (Primary position: UIYourAquariumPosition)
	local waypointPart = nil
	if fishVisualsContainer then
		local plotFolder = fishVisualsContainer:FindFirstChild(plotId)
		if plotFolder then
			waypointPart = plotFolder:FindFirstChild("UIYourAquariumPosition")
		end
	end
	
	-- Fallback to promptParent if UIYourAquariumPosition not found
	createWaypoint(waypointPart or promptParent, baseModel, plotId)

	-- PROMPT ON "Proximity Prompt Position Base"
	-- Tambahan: buat ProximityPrompt juga di "Proximity Prompt Position Base"
	-- agar player bisa buka inventory aquarium dari posisi Base
	if fishVisualsContainer then
		local plotFolder = fishVisualsContainer:FindFirstChild(plotId)
			or fishVisualsContainer:WaitForChild(plotId, 5)
		if plotFolder then
			local basePromptPart = plotFolder:FindFirstChild("Proximity Prompt Position Base")
				or plotFolder:WaitForChild("Proximity Prompt Position Base", 5)

			if not basePromptPart then
				log(string.format("Proximity Prompt Position Base NOT FOUND for %s", plotId))
			elseif not (basePromptPart:IsA("BasePart") or basePromptPart:IsA("Attachment")) then
				log(string.format("Proximity Prompt Position Base is %s (not BasePart/Attachment) for %s", basePromptPart.ClassName, plotId))
			else
				-- Remove existing prompt jika ada
				local existingBasePrompt = basePromptPart:FindFirstChildOfClass("ProximityPrompt")
				if existingBasePrompt then existingBasePrompt:Destroy() end

				local basePrompt = Instance.new("ProximityPrompt")
				basePrompt.MaxActivationDistance = AquariumConfig.PromptDistance
				basePrompt.HoldDuration = AquariumConfig.PromptHoldDuration
				basePrompt.RequiresLineOfSight = false

				-- Set text based on ownership
				local function updateBasePromptText()
					local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
					local ownerName = baseModel:GetAttribute("OwnerName") or ""

					if ownerUserId == player.UserId then
						basePrompt.ActionText = "Manage Aquarium"
						basePrompt.ObjectText = "Your Aquarium 🐟"
					elseif ownerUserId ~= 0 then
						basePrompt.ActionText = "View Aquarium"
						basePrompt.ObjectText = ownerName .. "'s Aquarium"
					else
						basePrompt.ActionText = ""
						basePrompt.ObjectText = "Empty Plot"
						basePrompt.Enabled = false
						return
					end
					basePrompt.Enabled = true
				end

				updateBasePromptText()

				baseModel:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
					updateBasePromptText()
				end)

				basePrompt.Triggered:Connect(function()
					local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
					if ownerUserId == 0 then return end

					local isOwner = (ownerUserId == player.UserId)
					-- Dapatkan posisi: BasePart punya .Position, Attachment punya .WorldPosition
					local triggerPos = basePromptPart:IsA("BasePart") and basePromptPart.Position or basePromptPart.WorldPosition
					openPanel(plotId, not isOwner, triggerPos)
				end)

				basePrompt.Parent = basePromptPart
				log(string.format("Base prompt setup for %s on Proximity Prompt Position Base (%s)", plotId, basePromptPart.ClassName))
			end
		else
			log(string.format("Plot folder %s not found in BaseFishSpawn", plotId))
		end
	end

	log(string.format("Prompt + waypoint setup for %s on %s", plotId, promptParent.Name))
	return true -- Success
end

local function setupProximityPrompts()
	log("Setting up proximity prompts...")
	local baseFolder = workspace:FindFirstChild(AquariumConfig.BaseFolderName)
	if not baseFolder then
		logErr("Base folder not found for proximity prompts!")
		return
	end

	local bases = {}
	for _, child in ipairs(baseFolder:GetChildren()) do
		if child:IsA("Model") then
			table.insert(bases, child)
		end
	end

	-- First pass: try all bases
	local failedBases = {}
	local successCount = 0

	for _, baseModel in ipairs(bases) do
		if setupSingleBase(baseModel) then
			successCount = successCount + 1
		else
			table.insert(failedBases, baseModel)
		end
	end

	log(string.format("%d/%d proximity prompts configured (first pass)", successCount, #bases))

	-- Retry failed bases (package links might load late)
	if #failedBases > 0 then
		log(string.format("Retrying %d failed bases...", #failedBases))

		task.spawn(function()
			for retryAttempt = 1, 5 do
				task.wait(3) -- Wait 3 seconds between retries

				local stillFailed = {}
				for _, baseModel in ipairs(failedBases) do
					if setupSingleBase(baseModel) then
						successCount = successCount + 1
						log(string.format("Retry #%d: Setup succeeded for %s",
							retryAttempt, baseModel:GetAttribute("PlotId") or baseModel.Name))
					else
						table.insert(stillFailed, baseModel)
					end
				end

				failedBases = stillFailed

				if #failedBases == 0 then
					log("All bases successfully configured after retries!")
					break
				end

				log(string.format("Retry #%d: Still %d bases failed", retryAttempt, #failedBases))
			end

			-- Report any permanently failed bases
			if #failedBases > 0 then
				for _, baseModel in ipairs(failedBases) do
					logErr(string.format("Permanently failed: %s (%s) - no BasePart found after 5 retries",
						baseModel.Name, baseModel:GetAttribute("PlotId") or "no PlotId"))
				end
			end
		end)
	end
end

-- DISTANCE UPDATER

-- waypoint distance labels periodically + Auto-close if too far
task.spawn(function()
	while true do
		task.wait(0.5)

		local character = player.Character
		if not character then continue end
		local humanoidRootPart = character:FindFirstChild("HumanoidRootPart")
		if not humanoidRootPart then continue end

		local playerPos = humanoidRootPart.Position

		-- Auto-close check (menggunakan posisi dari mana panel dibuka)
		if isOpen and currentPlotId then
			local referencePos = openedFromPosition
			
			-- Fallback ke billboard jika openedFromPosition tidak ada
			if not referencePos then
				local billboard = activeWaypoints[currentPlotId]
				if billboard and billboard.Adornee then
					referencePos = billboard.Adornee.Position
				end
			end
			
			if referencePos then
				local dist = (playerPos - referencePos).Magnitude
				local maxDist = (AquariumConfig.PromptDistance or 12) + 2 -- Buffer for walking away
				
				if dist > maxDist then
					log("Auto-closing due to distance: " .. math.floor(dist) .. " studs")
					closePanel()
				end
			end
		end

		-- Waypoint updates
		for plotId, billboard in pairs(activeWaypoints) do
			if billboard and billboard.Parent and billboard.Adornee then
				local adorneePos = billboard.Adornee.Position
				local dist = (playerPos - adorneePos).Magnitude
				local distLabelFrame = billboard:FindFirstChild("Frame", true)

				if distLabelFrame then
					local distText = distLabelFrame:FindFirstChild("DistanceText")
					if distText then
						distText.Text = string.format("📍 %d studs away", math.floor(dist))
					end
				end
			end
		end
	end
end)

-- EVENT HANDLERS

-- Listen for aquarium updates from server
if aquariumUpdatedEvent then
	aquariumUpdatedEvent.OnClientEvent:Connect(function(plotId, aquariumData)
		log(string.format("Received update for plot %s", plotId))

		-- 3D fish visuals
		task.spawn(function()
			updatePlotFishVisuals(plotId, aquariumData)
		end)

		-- If we have the UI open for this plot, refresh it
		if isOpen and currentPlotId == plotId then
			if isViewOnly then
				refreshViewOnlyUI(plotId)
			else
				refreshUI()
			end
		end
	end)
end

-- HANDLE LATE-JOINING PLAYERS
-- When a new player joins, they need to pick up fish visuals for ALL existing plots
-- We listen for new children being added to BaseFishSpawn plot folders

-- Helper: trigger visual setup dengan debounce yang benar
local function triggerVisualSetup(plotFolderName)
	-- Jika sedang update, tandai sebagai pending
	if updateDebounce[plotFolderName] then
		pendingVisualSetup[plotFolderName] = true
		warn("[FISH DEBUG] Marked pending setup for ".. plotFolderName)
		return
	end
	-- Jika sudah ada visuals yang valid, skip
	local existing = activeFishVisuals[plotFolderName]
	if existing and #existing > 0 then
		-- Cek apakah visuals masih valid
		local validCount = 0
		for _, fs in ipairs(existing) do
			if fs.rootPart and fs.rootPart.Parent then
				validCount = validCount + 1
			end
		end
		if validCount > 0 then return end -- Sudah ada visuals valid
	end
	warn("[FISH DEBUG] Detected new fish model in ".. plotFolderName .. ", triggering visual setup")
	task.spawn(function()
		updatePlotFishVisuals(plotFolderName, { PlotId = plotFolderName })
	end)
end

if fishVisualsContainer then
	-- Watch for new fish models added to any EXISTING plot folder
	for _, plotFolder in ipairs(fishVisualsContainer:GetChildren()) do
		if plotFolder:IsA("Folder") then
			plotFolder.ChildAdded:Connect(function(child)
				if child:IsA("Model") and child.Name:sub(1, 13) == "AquariumFish_" then
					-- Tunggu server selesai spawn semua ikan
					task.delay(2.5, function()
						triggerVisualSetup(plotFolder.Name)
					end)
				end
			end)
			-- Juga watch ChildRemoved untuk clear visuals saat ikan dihapus
			plotFolder.ChildRemoved:Connect(function(child)
				if child:IsA("Model") and child.Name:sub(1, 13) == "AquariumFish_" then
					-- Cek apakah semua ikan sudah hilang
					local remainingFish = 0
					for _, c in ipairs(plotFolder:GetChildren()) do
						if c:IsA("Model") and c.Name:sub(1, 13) == "AquariumFish_" then
							remainingFish = remainingFish + 1
						end
					end
					if remainingFish == 0 then
						-- Plot dirilis, clear visuals
						task.delay(0.5, function()
							clearFishVisuals(plotFolder.Name)
						end)
					end
				end
			end)
		end
	end

	-- Also watch for NEW plot folders being added (shouldn't happen often but just in case)
	fishVisualsContainer.ChildAdded:Connect(function(plotFolder)
		if plotFolder:IsA("Folder") then
			plotFolder.ChildAdded:Connect(function(child)
				if child:IsA("Model") and child.Name:sub(1, 13) == "AquariumFish_" then
					task.delay(2.5, function()
						triggerVisualSetup(plotFolder.Name)
					end)
				end
			end)
		end
	end)
end

-- INITIAL LOAD

local hasTeleportedToOwnPlot = false

local function teleportToOwnPlot(plotId)
	if hasTeleportedToOwnPlot then return end
	
	local baseFolder = workspace:FindFirstChild(AquariumConfig.BaseFolderName)
	if not baseFolder then return end
	
	-- Find the plot model
	local targetPlot = nil
	for _, child in ipairs(baseFolder:GetChildren()) do
		if child:IsA("Model") and child:GetAttribute("PlotId") == plotId then
			targetPlot = child
			break
		end
	end
	
	if targetPlot then
		local character = player.Character or player.CharacterAdded:Wait()
		local hrp = character:WaitForChild("HumanoidRootPart", 10)
		if hrp then
			-- Cari Proximity Prompt Position Base di BaseFishSpawn (posisi TP yang benar)
			local spawnCF = nil
			if fishVisualsContainer then
				local plotFolder = fishVisualsContainer:FindFirstChild(plotId)
				if plotFolder then
					local baseTpPart = plotFolder:FindFirstChild("Proximity Prompt Position Base")
					if baseTpPart then
						if baseTpPart:IsA("BasePart") then
							spawnCF = baseTpPart.CFrame
						elseif baseTpPart:IsA("Attachment") then
							spawnCF = baseTpPart.WorldCFrame
						end
					end
				end
			end

			-- Fallback ke model pivot jika part tidak ditemukan
			if not spawnCF then
				spawnCF = targetPlot:GetPivot() * CFrame.new(0, 5, 15)
			end

			hasTeleportedToOwnPlot = true
			-- Teleport ke posisi (dengan offset vertical sedikit agar tidak nyangkut)
			hrp.CFrame = spawnCF + Vector3.new(0, 3, 0)
			
			warn("[AQUARIUM] First spawn teleport to ".. plotId .. "at Base Position")
		end
	end
end

task.spawn(function()
	-- Wait slightly for server to assign plots
	warn("[FISH DEBUG] Initial load: waiting for server data...")
	task.wait(1)

	-- Setup proximity prompts + waypoints
	setupProximityPrompts()

	-- Load initial aquarium data for all active plots
	-- Retry beberapa kali karena player 2 mungkin join sebelum server selesai assign plot
	log("Fetching all plots data from server...")
	local allPlotsData = nil
	for attempt = 1, 5 do
		local success, result = pcall(function()
			return getAllPlotsDataFunc:InvokeServer()
		end)
		if success and result and #result > 0 then
			allPlotsData = result
			break
		end
		warn("[FISH DEBUG] Attempt ".. attempt .. "/5: No plots data yet, retrying in 2s...")
		task.wait(2)
	end

	if allPlotsData then
		warn("[FISH DEBUG] Received ".. #allPlotsData .. "active plots")
		for _, plotData in ipairs(allPlotsData) do
			if plotData.PlotId then
				-- Initial teleport to own plot
				if plotData.OwnerUserId == player.UserId then
					task.spawn(teleportToOwnPlot, plotData.PlotId)
				end

				-- Always try to initialize visuals if not already present
				if not activeFishVisuals[plotData.PlotId] or #activeFishVisuals[plotData.PlotId] == 0 then
					warn("[FISH DEBUG] Triggering initial visuals for: ".. plotData.PlotId)
					-- Spawn each in its own thread to avoid blocking
					task.spawn(updatePlotFishVisuals, plotData.PlotId, plotData)
				end
			end
		end
	else
		logErr("Failed to load plots data on initial login after 5 attempts!")
	end
end)

-- CLEANUP ON CHARACTER RESPAWN
-- When the player respawns, local fish visuals are still in workspace
-- but the references should be fine since we track them in activeFishVisuals

player.CharacterAdded:Connect(function()
	-- Small delay for character to fully load
	task.wait(2)

	-- Re-check all visuals are still valid
	for plotId, fishStates in pairs(activeFishVisuals) do
		local validCount = 0
		for _, fs in ipairs(fishStates) do
			if fs.rootPart and fs.rootPart.Parent then
				validCount = validCount + 1
			end
		end

		if validCount == 0 and #fishStates > 0 then
			warn("[FISH DEBUG] All fish lost for ".. plotId .. "after respawn, re-initializing...")
			task.spawn(function()
				updatePlotFishVisuals(plotId, { PlotId = plotId })
			end)
		end
	end

	-- Re-setup proximity prompts (karena ProximityPrompt hilang saat respawn di beberapa kasus)
	task.delay(1, function()
		setupProximityPrompts()
	end)
end)

warn("[AQUARIUM SYSTEM] Client fully initialized and running (MULTIPLAYER-SAFE)!")
