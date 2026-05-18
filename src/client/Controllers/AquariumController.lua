-- AQUARIUMCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local AquariumController = Knit.CreateController({ Name = "AquariumController", _trove = Janitor.new() })

local function runAquariumSystemLegacyUI()
local refreshUI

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

-- PLACE GUARD
-- Hanya aktif di Fishing Village. Cek folder "Base" di Workspace sebagai penanda.
local _baseFolderCheck = workspace:FindFirstChild("Base") or workspace:WaitForChild("Base", 30)
if not _baseFolderCheck then
    -- Bukan Fishing Village (mungkin Sea), keluar tanpa error
	if DEBUG_ENABLED then
		print("[AQUARIUM CLIENT] Bukan Fishing Village - script dinonaktifkan.")
	end
    return
end

if DEBUG_ENABLED then
	warn("[AQUARIUM SYSTEM] Client script starting...")
end

local Players = game:GetService("Players")
local ActualReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(ActualReplicatedStorage)
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- LOGGING

local function log(msg)
	if DEBUG_ENABLED then
		print("[AQUARIUM CLIENT] ".. msg)
	end
end

local function logErr(msg)
	if DEBUG_ENABLED then
		warn("[AQUARIUM CLIENT] ".. msg)
	end
end

local function debugWarn(...)
	if DEBUG_ENABLED then
		warn(...)
	end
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

local FishInventorySerializer = require(modulesFolder:WaitForChild("FishInventorySerializer"))
log("FishInventorySerializer loaded")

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

local function buildDisplayFishList(source)
	local fishList = {}
	if type(source) ~= "table" then
		return fishList
	end

	if #source > 0 then
		return FishInventorySerializer.ExpandFishList(source)
	end

	for fishId, count in pairs(source) do
		local fishData = FishConfig.Fish[fishId]
		if fishData then
			table.insert(fishList, {
				FishId = fishId,
				Count = count,
				Name = fishData.Name,
				Rarity = fishData.Rarity,
			})
		end
	end

	return fishList
end

local function compareFishEntries(a, b)
	local rarityOrder = { Common = 1, Uncommon = 2, Rare = 3, Epic = 4, Legendary = 5, Mythic = 6, Secret = 7, Monster = 8 }
	local orderA = rarityOrder[a.Rarity] or 0
	local orderB = rarityOrder[b.Rarity] or 0
	if orderA ~= orderB then
		return orderB < orderA
	end

	local weightA = tonumber(a.Weight or a.MaxWeight) or 0
	local weightB = tonumber(b.Weight or b.MaxWeight) or 0
	if weightA ~= weightB then
		return weightA > weightB
	end

	return tostring(a.Name) < tostring(b.Name)
end

-- EARLY PROXIMITY PROMPT SETUP
-- Dijalankan SEBELUM GUI loading; memastikan proximity prompts aquarium selalu
-- tersedia bahkan jika AquariumSystemGUI belum di-generate di StarterGui.
-- _deferredOpenPanel akan di-set ke openPanel setelah GUI selesai loading.
local _deferredOpenPanel = nil

task.spawn(function()
	local earlyContainer = workspace:WaitForChild("BaseFishSpawn", 20)
	if not earlyContainer then
		__warn("[AquariumController] BaseFishSpawn tidak ditemukan — early proximity prompts gagal.")
		return
	end

	-- Tunggu server assign PlotIds (setelah Knit.Start)
	task.wait(3)

	local baseFolder = workspace:FindFirstChild(AquariumConfig.BaseFolderName)
		or workspace:WaitForChild(AquariumConfig.BaseFolderName, 10)
	if not baseFolder then
		__warn("[AquariumController] Folder '" .. AquariumConfig.BaseFolderName .. "' tidak ditemukan di Workspace.")
		return
	end

	local count = 0
	for _, baseModel in ipairs(baseFolder:GetChildren()) do
		if not baseModel:IsA("Model") then continue end

		local plotId = baseModel:GetAttribute("PlotId")
		for _ = 1, 10 do
			if plotId then break end
			task.wait(0.5)
			plotId = baseModel:GetAttribute("PlotId")
		end
		if not plotId then continue end

		local plotFolder = earlyContainer:FindFirstChild(plotId)
		if not plotFolder then continue end

		local promptPos = plotFolder:FindFirstChild("Proximity Prompt Position")
		if not (promptPos and promptPos:IsA("BasePart")) then continue end

		-- Bersihkan prompt lama jika ada
		local existing = promptPos:FindFirstChildOfClass("ProximityPrompt")
		if existing then existing:Destroy() end

		local prompt = Instance.new("ProximityPrompt")
		prompt.MaxActivationDistance = AquariumConfig.PromptDistance
		prompt.HoldDuration          = AquariumConfig.PromptHoldDuration
		prompt.RequiresLineOfSight   = false

		local function updateText()
			local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
			local ownerName   = baseModel:GetAttribute("OwnerName") or ""
			if ownerUserId == player.UserId then
				prompt.ActionText = "Manage Aquarium"
				prompt.ObjectText  = "Your Aquarium 🐟"
				prompt.Enabled    = true
			elseif ownerUserId ~= 0 then
				prompt.ActionText = "View Aquarium"
				prompt.ObjectText  = ownerName .. "'s Aquarium"
				prompt.Enabled    = true
			else
				prompt.ActionText = ""
				prompt.ObjectText  = "Empty Plot"
				prompt.Enabled    = false
			end
		end
		updateText()
		baseModel:GetAttributeChangedSignal("OwnerUserId"):Connect(updateText)

		prompt.Triggered:Connect(function()
			local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
			if ownerUserId == 0 then return end
			local isOwner = (ownerUserId == player.UserId)
			if _deferredOpenPanel then
				_deferredOpenPanel(plotId, not isOwner, promptPos.Position)
			else
				__warn("[AquariumController] Panel aquarium belum siap — GUI sedang loading, coba lagi dalam beberapa detik.")
			end
		end)

		prompt.Parent = promptPos
		count += 1
	end

	debugWarn(string.format("[AquariumController] Early setup selesai: %d proximity prompt(s) dibuat.", count))
end)

-- SCREEN GUI (reuse dari StarterGui)

log("Finding ScreenGui from StarterGui...")

local screenGui = playerGui:WaitForChild("AquariumSystemGUI", 30)
if not screenGui then
	__warn("[AquariumController] 'AquariumSystemGUI' tidak ditemukan di PlayerGui setelah 30 detik — jalankan SafeUIGen.lua di Studio untuk membuatnya. Aquarium UI dinonaktifkan.")
	return
end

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

-- MAIN PANEL (reuse dari StarterGui)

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

local mainPanel = screenGui:WaitForChild("AquariumPanel")
mainPanel.Visible = false

-- HEADER (reuse dari StarterGui)

local header       = mainPanel:WaitForChild("Header")
local avatarIcon   = header:WaitForChild("AvatarIcon")
local headerSubLabel = header:WaitForChild("HeaderSubLabel")
local closeBtn     = header:WaitForChild("CloseBtn")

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
		headerSubLabel.Text = displayName
		headerSubLabel.TextColor3 = INV_TEXTSEC
		createStroke(INV_BORDER, 1.5).Parent = avatarIcon
	else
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

-- PANELS + SLOTS (reuse dari StarterGui)

local slotsLabel   = mainPanel:WaitForChild("SlotsLabel")
local leftPanel    = mainPanel:WaitForChild("InventorySide")
local leftScroll   = leftPanel:WaitForChild("InventoryScroll")
local leftEmptyLabel = leftPanel:WaitForChild("EmptyLabel")
local rightPanel   = mainPanel:WaitForChild("AquariumSide")
local rightScroll  = rightPanel:WaitForChild("AquariumScroll")
local rightEmptyLabel = rightPanel:WaitForChild("EmptyLabel")
local upgradeBtn   = mainPanel:WaitForChild("UpgradeBtn")

-- Tambah padding di scroll frame agar card tidak terpotong di pinggir
local function addScrollPadding(scroll)
	if not scroll:FindFirstChildOfClass("UIPadding") then
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.Parent = scroll
	end
end
addScrollPadding(leftScroll)
addScrollPadding(rightScroll)

-- RUNTIME STYLE OVERRIDE (Monster Showcase Style)
-- Override semua elemen PlayerGui agar match visual Monster Showcase

-- Monster Showcase palette (exact colors)
local M_BG         = Color3.fromRGB(6, 10, 19)
local M_HEADER     = Color3.fromRGB(7, 10, 19)
local M_PANEL      = Color3.fromRGB(7, 10, 19)
local M_TITLE_BG   = Color3.fromRGB(30, 30, 30)
local M_SLOTS_BG   = Color3.fromRGB(22, 22, 22)
local M_SLOTS_STR  = Color3.fromRGB(74, 74, 74)
local M_TEXT       = Color3.fromRGB(255, 255, 255)
local M_TEXTSEC    = Color3.fromRGB(160, 160, 170)
local M_PSTROKE    = Color3.fromRGB(39, 39, 39)
local M_CLOSE_STR  = Color3.fromRGB(255, 150, 155)

-- Override main panel background & stroke
mainPanel.BackgroundColor3 = M_BG
for _, child in ipairs(mainPanel:GetChildren()) do
	if child:IsA("UIStroke") then
		child.Color = Color3.fromRGB(255, 255, 255)
		child.Thickness = 2
		-- Add gradient like Monster
		local existingGrad = child:FindFirstChildOfClass("UIGradient")
		if existingGrad then existingGrad:Destroy() end
		local g = Instance.new("UIGradient")
		g.Color = ColorSequence.new({
			ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
			ColorSequenceKeypoint.new(0.5, Color3.fromRGB(180,180,220)),
			ColorSequenceKeypoint.new(1, Color3.fromRGB(255,255,255))
		})
		g.Rotation = 45
		g.Parent = child
	end
end

-- Override header background
header.BackgroundColor3 = M_HEADER
for _, child in ipairs(header:GetChildren()) do
	if child:IsA("Frame") then
		child.BackgroundColor3 = M_HEADER
	end
end

-- Override close button style
closeBtn.BackgroundColor3 = INV_DANGER
closeBtn.Size = UDim2.new(0, 30, 0, 30)
for _, child in ipairs(closeBtn:GetChildren()) do
	if child:IsA("UICorner") then
		child.CornerRadius = UDim.new(0, 10)
	end
	if child:IsA("UIStroke") then child:Destroy() end
end
local cs = Instance.new("UIStroke")
cs.Color = M_CLOSE_STR
cs.Thickness = 2
cs.Parent = closeBtn

-- Override slots label - WHITE text like Monster
slotsLabel.BackgroundColor3 = M_SLOTS_BG
slotsLabel.TextColor3 = M_TEXT
slotsLabel.Font = Enum.Font.GothamBold
slotsLabel.TextSize = 13
for _, child in ipairs(slotsLabel:GetChildren()) do
	if child:IsA("UIStroke") then child:Destroy() end
end
local slotStroke = Instance.new("UIStroke")
slotStroke.Color = M_SLOTS_STR
slotStroke.Thickness = 1.5
slotStroke.Parent = slotsLabel

-- Override left panel (Inventory side)
leftPanel.BackgroundColor3 = M_PANEL
for _, child in ipairs(leftPanel:GetChildren()) do
	if child:IsA("UIStroke") then
		child.Color = M_PSTROKE
		child.Thickness = 1
	end
end

-- Override left panel title
local leftTitle = leftPanel:FindFirstChildOfClass("TextLabel")
if leftTitle and leftTitle.Name ~= "EmptyLabel" then
	leftTitle.BackgroundColor3 = M_TITLE_BG
	leftTitle.TextColor3 = M_TEXT
	leftTitle.Font = Enum.Font.GothamBold
	leftTitle.TextSize = 13
	leftTitle.Text = "FISH INVENTORY"
	for _, child in ipairs(leftTitle:GetChildren()) do
		if child:IsA("Frame") then
			child.BackgroundColor3 = M_TITLE_BG
		end
	end
end

-- Override right panel (Aquarium side)
rightPanel.BackgroundColor3 = M_PANEL
for _, child in ipairs(rightPanel:GetChildren()) do
	if child:IsA("UIStroke") then
		child.Color = M_PSTROKE
		child.Thickness = 1
	end
end

-- Override right panel title - WHITE text (NOT blue/accent)
local rightTitle = nil
for _, child in ipairs(rightPanel:GetChildren()) do
	if child:IsA("TextLabel") and child.Name ~= "EmptyLabel" then
		rightTitle = child
		break
	end
end
if rightTitle then
	rightTitle.BackgroundColor3 = M_TITLE_BG
	rightTitle.TextColor3 = M_TEXT
	rightTitle.Font = Enum.Font.GothamBold
	rightTitle.TextSize = 13
	rightTitle.Text = "YOUR AQUARIUM"
	for _, child in ipairs(rightTitle:GetChildren()) do
		if child:IsA("Frame") then
			child.BackgroundColor3 = M_TITLE_BG
		end
	end
end

-- Override empty labels
leftEmptyLabel.BackgroundTransparency = 1
leftEmptyLabel.TextColor3 = M_TEXTSEC
leftEmptyLabel.Font = Enum.Font.GothamMedium
leftEmptyLabel.TextSize = 13
rightEmptyLabel.BackgroundTransparency = 1
rightEmptyLabel.TextColor3 = M_TEXTSEC
rightEmptyLabel.Font = Enum.Font.GothamMedium
rightEmptyLabel.TextSize = 13

-- Override scroll bar colors
leftScroll.ScrollBarImageColor3 = M_PSTROKE
rightScroll.ScrollBarImageColor3 = M_PSTROKE

-- Override upgrade button style
upgradeBtn.BackgroundColor3 = INV_ACCENT
upgradeBtn.TextColor3 = M_TEXT
upgradeBtn.Font = Enum.Font.GothamBold
upgradeBtn.TextSize = 14
for _, child in ipairs(upgradeBtn:GetChildren()) do
	if child:IsA("UICorner") then
		child.CornerRadius = UDim.new(0, 8)
	end
end

-- Override avatar icon background
avatarIcon.BackgroundColor3 = Color3.fromRGB(22, 22, 22)
for _, child in ipairs(avatarIcon:GetChildren()) do
	if child:IsA("UICorner") then
		child.CornerRadius = UDim.new(0, 21)
	end
end

log("Monster Showcase style overrides applied")

-- END STYLE OVERRIDE

-- Override upgrade button style (prominent accent button)
upgradeBtn.BackgroundColor3 = INV_ACCENT
upgradeBtn.TextColor3 = INV_TEXT
upgradeBtn.Font = Enum.Font.GothamBold
upgradeBtn.TextSize = 14
for _, child in ipairs(upgradeBtn:GetChildren()) do
	if child:IsA("UICorner") then
		child.CornerRadius = UDim.new(0, 8)
	end
end

-- Override empty labels
leftEmptyLabel.TextColor3 = INV_TEXTSEC
leftEmptyLabel.Font = Enum.Font.GothamMedium
leftEmptyLabel.TextSize = 13
rightEmptyLabel.TextColor3 = INV_TEXTSEC
rightEmptyLabel.Font = Enum.Font.GothamMedium
rightEmptyLabel.TextSize = 13

-- Override avatar icon style
avatarIcon.BackgroundColor3 = INV_BUTTON
for _, child in ipairs(avatarIcon:GetChildren()) do
	if child:IsA("UICorner") then
		child.CornerRadius = UDim.new(0, 21)
	end
end

log("Monster Showcase style overrides applied")

-- END STYLE OVERRIDE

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
	local count = tonumber(fishData.Count) or 1
	local weightText = fishData.WeightFormatted or fishData.MaxWeightFormatted
	if weightText and weightText ~= "" then
		if count > 1 then
			infoLabel.Text = string.format("%s  •  %s  •  x%d", rarity, weightText, count)
		else
			infoLabel.Text = string.format("%s  •  %s", rarity, weightText)
		end
	else
		infoLabel.Text = string.format("%s  •  x%d", rarity, count)
	end
	infoLabel.TextColor3 = rarityColor
	infoLabel.TextSize = 11
	infoLabel.TextXAlignment = Enum.TextXAlignment.Left
	infoLabel.TextTruncate = Enum.TextTruncate.AtEnd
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
					removeFishEvent:FireServer(fishData.FishId, 1, fishData.InstanceId)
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
					addFishEvent:FireServer(fishData.FishId, 1, fishData.InstanceId)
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

refreshUI = function()
	if not isOpen then return end

	-- Fetch fresh data
	local success, data = pcall(function()
		return getAquariumDataFunc:InvokeServer()
	end)

	if not success or not data then return end

	cachedAquariumData = data

	-- Inventory side (left)
	clearScrollFrame(leftScroll)

	local inventoryList = buildDisplayFishList(data.FishInventory)
	table.sort(inventoryList, compareFishEntries)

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

	local aquariumList = buildDisplayFishList(data.AquariumInventory)
	table.sort(aquariumList, compareFishEntries)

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

	local fishList = buildDisplayFishList(data.AquariumInventory)
	table.sort(fishList, compareFishEntries)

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

-- Aktifkan deferred callback: GUI sudah siap, prompt bisa membuka panel sekarang
_deferredOpenPanel = openPanel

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

-- Handle external visibility changes (e.g. from UIManagerController closing it)
mainPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not mainPanel.Visible and isOpen then
		isOpen = false
		isViewOnly = false
		currentPlotId = nil
		openedFromPosition = nil
		log("Panel closed via external visibility change")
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
	debugWarn("[FISH DEBUG] BaseFishSpawn container ready (".. #fishVisualsContainer:GetChildren() .. "plot folders)")
else
	debugWarn("[FISH DEBUG] BaseFishSpawn folder NOT FOUND in Workspace!")
end

local function getFishVisualsContainer(timeout)
	if fishVisualsContainer and fishVisualsContainer.Parent then
		return fishVisualsContainer
	end
	local container = workspace:FindFirstChild("BaseFishSpawn")
	if not container and timeout and timeout > 0 then
		container = workspace:WaitForChild("BaseFishSpawn", timeout)
	end
	if container then
		fishVisualsContainer = container
	end
	return fishVisualsContainer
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
		debugWarn("[FISH DEBUG] Clearing ".. #activeFishVisuals[plotId] .. "swim states for ".. plotId)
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
		debugWarn("[FISH DEBUG] Update sedang berjalan untuk ".. plotId .. " - queue pending update")
		pendingVisualSetup[plotId] = aquariumData -- jalankan setelah setup selesai
		return
	end
	updateDebounce[plotId] = true

	-- Wrap in pcall so debounce ALWAYS gets released
	local ok, err = pcall(function()
		debugWarn("[FISH DEBUG] ========== updatePlotFishVisuals START ==========")
		debugWarn("[FISH DEBUG] plotId: ".. tostring(plotId))
		clearFishVisuals(plotId)

		if not aquariumData then
			debugWarn("[FISH DEBUG] aquariumData is nil (plot released) - cleared animations")
			return
		end

		if not fishVisualsContainer then
			debugWarn("[FISH DEBUG] ABORT: BaseFishSpawn container not found!")
			return
		end

		-- Find the plot folder in BaseFishSpawn
		local plotFolder = fishVisualsContainer:FindFirstChild(plotId)
		if not plotFolder then
			debugWarn("[FISH DEBUG] Plot folder '".. plotId .. "'NOT FOUND in BaseFishSpawn!")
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
				debugWarn("[FISH DEBUG] Aquarium bounds not found on Plot, using hardcoded fallback!")
				aquariumCF = CFrame.new(-798, 198, 1806) -- Near Plot_2 position as global fallback
				aquariumSize = Vector3.new(80, 30, 80)
				boundSource = "Hardcoded"
			end
		end
		debugWarn(string.format("[FISH DEBUG] Bounds via %s: Pos=%s, Size=%s", boundSource, tostring(aquariumCF.Position), tostring(aquariumSize)))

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
			debugWarn("[FISH DEBUG] Attempt ".. attempt .. "/3: No fish found yet, waiting 1s...")
			task.wait(1)
		end

		debugWarn("[FISH DEBUG] Found ".. #fishModels .. "server-spawned fish in BaseFishSpawn.".. plotId)

		if #fishModels == 0 then
			debugWarn("[FISH DEBUG] No fish models found after retries - server may not have spawned them")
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
				debugWarn("[FISH DEBUG] Waiting for parts to stream in: " .. serverFishModel.Name)
				local waited = 0
				while waited < 3 do
					task.wait(0.2)
					waited = waited + 0.2
					hasParts = serverFishModel:FindFirstChildWhichIsA("BasePart", true)
					if hasParts then break end
				end
				if not hasParts then
					debugWarn("[FISH DEBUG] SKIPPED ".. serverFishModel.Name .. " - no parts after 3s wait")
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
				debugWarn("[FISH DEBUG] Local clone + swim state for: ".. localClone.Name .. "(rarity=".. rarity .. ")")
			else
				-- Clone failed - destroy clone but KEEP server model visible as fallback
				localClone:Destroy()
				debugWarn("[FISH DEBUG] Swim state FAILED for: ".. serverFishModel.Name .. "(server model kept visible)")
			end
		end

		activeFishVisuals[plotId] = fishStates
		hiddenServerModels[plotId] = serverModelsHidden
		debugWarn("[FISH DEBUG] ========== RESULT: ".. #fishStates .. "fish animated for ".. plotId .. "==========")

		-- Debug: verify heartbeat will process these fish
		if #fishStates > 0 then
			local firstFish = fishStates[1]
			debugWarn("[SWIM DEBUG] First fish state check:")
			debugWarn("   model=" .. tostring(firstFish.model) .. " parent=" .. tostring(firstFish.model and firstFish.model.Parent))
			debugWarn("   visible=" .. tostring(firstFish.visible) .. " speed=" .. tostring(firstFish.baseSpeed))
			debugWarn("   basePos=" .. tostring(firstFish.position))
			debugWarn("   target=" .. tostring(firstFish.currentTarget))
			debugWarn("   aquariumCF=" .. tostring(firstFish.aquariumCF))
			debugWarn("   halfSize=" .. tostring(firstFish.aquariumHalfSize))
		end
	end)

	-- ALWAYS release debounce, even on error
	updateDebounce[plotId] = nil

	-- Jika ada pending setup yang menunggu, jalankan dengan data terbaru
	if pendingVisualSetup[plotId] then
		local pendingData = pendingVisualSetup[plotId]
		pendingVisualSetup[plotId] = nil
		debugWarn("[FISH DEBUG] Running pending setup for ".. plotId)
		task.spawn(function()
			task.wait(0.5)
			updatePlotFishVisuals(plotId, pendingData)
		end)
	end

	if not ok then
		debugWarn("[FISH DEBUG] updatePlotFishVisuals ERROR for ".. plotId .. ": ".. tostring(err))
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
	local container = getFishVisualsContainer(5)
	if plotId and container then
		local plotFolder = container:FindFirstChild(plotId)
			or container:WaitForChild(plotId, 5)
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
	bgFrame.BackgroundColor3 = Color3.fromRGB(18, 18, 22) -- Lebih gelap, konsisten dark UI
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
	billboard.Enabled = false -- TEMP HIDE] Sembunyikan UI info player/aquarium sementara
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
	if not plotId then
		return false -- Retry needed; PlotId often replicates slightly after the model.
	end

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
	local container = getFishVisualsContainer(5)
	if container then
		local plotFolder = container:FindFirstChild(plotId)
		if plotFolder then
			waypointPart = plotFolder:FindFirstChild("UIYourAquariumPosition")
		end
	end
	
	-- Fallback to promptParent if UIYourAquariumPosition not found
	createWaypoint(waypointPart or promptParent, baseModel, plotId)

	-- PROMPT ON "Proximity Prompt Position Base"
	-- Tambahan: buat ProximityPrompt juga di "Proximity Prompt Position Base"
	-- agar player bisa buka inventory aquarium dari posisi Base
	if not container then
		return false
	end

	local plotFolder = container:FindFirstChild(plotId)
		or container:WaitForChild(plotId, 5)
	if not plotFolder then
		log(string.format("Plot folder %s not found in BaseFishSpawn", plotId))
		return false
	end

	local basePromptPart = plotFolder:FindFirstChild("Proximity Prompt Position Base")
		or plotFolder:WaitForChild("Proximity Prompt Position Base", 5)

	if not basePromptPart then
		log(string.format("Proximity Prompt Position Base NOT FOUND for %s", plotId))
		return false
	end
	if not (basePromptPart:IsA("BasePart") or basePromptPart:IsA("Attachment")) then
		log(string.format("Proximity Prompt Position Base is %s (not BasePart/Attachment) for %s", basePromptPart.ClassName, plotId))
		return false
	end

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

	log(string.format("Prompt + waypoint setup for %s on %s", plotId, promptParent.Name))
	return true
end

local function setupProximityPrompts()
	debugWarn("[AquariumController] setupProximityPrompts() dipanggil...")
	local baseFolder = workspace:FindFirstChild(AquariumConfig.BaseFolderName)
		or workspace:WaitForChild(AquariumConfig.BaseFolderName, 10)
	if not baseFolder then
		__warn("[AquariumController] Folder '" .. AquariumConfig.BaseFolderName .. "' tidak ditemukan di Workspace — proximity prompts dinonaktifkan.")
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

	debugWarn(string.format("[AquariumController] Proximity prompts first pass: %d/%d berhasil. %d gagal.", successCount, #bases, #failedBases))

	-- Retry failed bases (package links might load late)
	if #failedBases > 0 then
		__warn(string.format("[AquariumController] Retrying %d failed bases...", #failedBases))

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
					__warn(string.format("[AquariumController] GAGAL PERMANEN: %s (PlotId=%s) — tidak ada BasePart setelah 5 retry",
						baseModel.Name, tostring(baseModel:GetAttribute("PlotId") or "nil")))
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

local function retryPromptSetupForPlot(plotId)
	if type(plotId) ~= "string" or plotId == "" then return end
	local baseFolder = workspace:FindFirstChild(AquariumConfig.BaseFolderName)
	if not baseFolder then return end

	for _, baseModel in ipairs(baseFolder:GetChildren()) do
		if baseModel:IsA("Model") and baseModel:GetAttribute("PlotId") == plotId then
			task.spawn(function()
				setupSingleBase(baseModel)
			end)
			return
		end
	end
end

-- Helper: trigger visual setup dengan debounce yang benar
local function triggerVisualSetup(plotFolderName)
	-- Jika sedang update, tandai sebagai pending
	if updateDebounce[plotFolderName] then
		pendingVisualSetup[plotFolderName] = true
		debugWarn("[FISH DEBUG] Marked pending setup for ".. plotFolderName)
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
	debugWarn("[FISH DEBUG] Detected new fish model in ".. plotFolderName .. ", triggering visual setup")
	task.spawn(function()
		updatePlotFishVisuals(plotFolderName, { PlotId = plotFolderName })
	end)
end

if fishVisualsContainer then
	-- Watch for new fish models added to any EXISTING plot folder
	for _, plotFolder in ipairs(fishVisualsContainer:GetChildren()) do
		if plotFolder:IsA("Folder") then
			plotFolder.ChildAdded:Connect(function(child)
				if child.Name == "Proximity Prompt Position Base" or child.Name == "Proximity Prompt Position" then
					task.delay(0.25, function()
						retryPromptSetupForPlot(plotFolder.Name)
					end)
				end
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
			task.delay(0.25, function()
				retryPromptSetupForPlot(plotFolder.Name)
			end)
			plotFolder.ChildAdded:Connect(function(child)
				if child.Name == "Proximity Prompt Position Base" or child.Name == "Proximity Prompt Position" then
					task.delay(0.25, function()
						retryPromptSetupForPlot(plotFolder.Name)
					end)
				end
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
	debugWarn("[FISH DEBUG] Initial load: waiting for server data...")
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
		debugWarn("[FISH DEBUG] Attempt ".. attempt .. "/5: No plots data yet, retrying in 2s...")
		task.wait(2)
	end

	if allPlotsData then
		debugWarn("[FISH DEBUG] Received ".. #allPlotsData .. "active plots")
		for _, plotData in ipairs(allPlotsData) do
			if plotData.PlotId then
				-- Initial teleport to own plot
				if plotData.OwnerUserId == player.UserId then
					task.spawn(teleportToOwnPlot, plotData.PlotId)
				end

				-- Always try to initialize visuals if not already present
				if not activeFishVisuals[plotData.PlotId] or #activeFishVisuals[plotData.PlotId] == 0 then
					debugWarn("[FISH DEBUG] Triggering initial visuals for: ".. plotData.PlotId)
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
			debugWarn("[FISH DEBUG] All fish lost for ".. plotId .. "after respawn, re-initializing...")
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
end

local function runAquariumDebugLegacyUI()
--[[
    [FISHING VILLAGE] AQUARIUM DEBUG SYSTEM CLIENT
    Place in StarterPlayerScripts

    Khusus Fishing Village.

    Features:
    - Toggle button to open/close debug window
    - Lists all Base plots with PlotId, owner info, position
    - Show/Hide all proximity prompts
    - Show BillboardGui labels above each plot
    - Show BoundingBox & Proximity Prompt Position status
]]

local DEBUG_ENABLED = false

-- PLACE GUARD
local _baseFolderCheck = workspace:FindFirstChild("Base")
if not _baseFolderCheck then
	if DEBUG_ENABLED then
		print("[AQUARIUM DEBUG CLIENT] Bukan Fishing Village - script dinonaktifkan.")
	end
    return
end

local Players = game:GetService("Players")
local ActualReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(ActualReplicatedStorage)
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- ADMIN CHECK

-- Admin check via server (admin IDs are server-only, never exposed to client)
local _aquariumRemotes = ReplicatedStorage:WaitForChild("AquariumRemotes", 30)
if not _aquariumRemotes then return end
local _isAdminCheckFunc = _aquariumRemotes:WaitForChild("IsAdminCheck", 10)
if not _isAdminCheckFunc then return end
local _adminOk, _isAdmin = pcall(function()
	return _isAdminCheckFunc:InvokeServer()
end)
if not _adminOk or not _isAdmin then
	-- Not an admin, don't show debug system
	return
end

-- ADMIN REMOTE

local adminTransferPlotFunc = nil
task.spawn(function()
	local remoteFolder = ReplicatedStorage:WaitForChild("AquariumRemotes", 30)
	if remoteFolder then
		adminTransferPlotFunc = remoteFolder:WaitForChild("AdminTransferPlot", 10)
	end
end)

-- CONFIG

local DEBUG_COLORS = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Row = Color3.fromRGB(28, 28, 31),
	RowHover = Color3.fromRGB(40, 40, 44),
	RowAlt = Color3.fromRGB(23, 23, 26),
	Accent = Color3.fromRGB(70, 130, 255),
	AccentHover = Color3.fromRGB(90, 150, 255),
	Success = Color3.fromRGB(67, 181, 129),
	Warning = Color3.fromRGB(255, 180, 60),
	Danger = Color3.fromRGB(237, 66, 69),
	Text = Color3.fromRGB(255, 255, 255),
	TextDim = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(50, 50, 55),
	ButtonBg = Color3.fromRGB(35, 35, 38),
	ButtonHover = Color3.fromRGB(45, 45, 50),
	ToggleOn = Color3.fromRGB(67, 181, 129),
	ToggleOff = Color3.fromRGB(50, 50, 55),
	Close = Color3.fromRGB(237, 66, 69),
}

-- STATE

local isDebugOpen = false
local debugLabels = {} -- { plotId = BillboardGui }
local promptsVisible = true
local boundingBoxesVisible = false
local labelsVisible = false

-- DRAGGABLE HELPER

local function makeDraggable(frame, handle)
	local dragging, dragInput, dragStart, startPos
	handle = handle or frame

	handle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			dragging = true
			dragStart = input.Position
			startPos = frame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end)

	handle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch then
			dragInput = input
		end
	end)

	game:GetService("UserInputService").InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - dragStart
			frame.Position = UDim2.new(startPos.X.Scale, startPos.X.Offset + delta.X, startPos.Y.Scale, startPos.Y.Offset + delta.Y)
		end
	end)
end

-- WINDOW MANAGER

local WindowManager = {
	MainWindow = nil,
	CurrentSubWindow = nil
}

function WindowManager:ShowMain()
	if self.CurrentSubWindow then
		self.CurrentSubWindow.Visible = false
		self.CurrentSubWindow = nil
	end
	if self.MainWindow then
		self.MainWindow.Visible = true
	end
end

function WindowManager:ShowSub(subWindow)
	if self.MainWindow then
		self.MainWindow.Visible = false
	end
	if self.CurrentSubWindow then
		self.CurrentSubWindow.Visible = false
	end
	self.CurrentSubWindow = subWindow
	subWindow.Visible = true
end

-- HELPERS

local function createCorner(parent, radiusScale)
	local corner = Instance.new("UICorner")
	-- Using Scale for corner if possible or small offset
	corner.CornerRadius = UDim.new(radiusScale or 0.02, 0)
	corner.Parent = parent
	return corner
end

local function createStroke(parent, color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or DEBUG_COLORS.Border
	stroke.Thickness = thickness or 1.5
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = parent
	return stroke
end

local function createTextLabel(props)
	local label = Instance.new("TextLabel")
	label.BackgroundTransparency = 1
	label.Font = props.Font or Enum.Font.GothamMedium
	label.TextScaled = true
	label.TextColor3 = props.TextColor3 or DEBUG_COLORS.Text
	label.TextXAlignment = props.TextXAlignment or Enum.TextXAlignment.Left
	label.TextTruncate = Enum.TextTruncate.AtEnd
	label.Size = props.Size or UDim2.fromScale(1, 1)
	label.Position = props.Position or UDim2.fromScale(0, 0)
	label.Text = props.Text or ""
	label.Parent = props.Parent

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = props.TextSize or 14
	constraint.MinTextSize = 1
	constraint.Parent = label

	return label
end

local function createButton(props)
	local btn = Instance.new("TextButton")
	btn.Size = props.Size or UDim2.new(0, 120, 0, 30)
	btn.Position = props.Position or UDim2.new(0, 0, 0, 0)
	btn.BackgroundColor3 = props.BackgroundColor3 or DEBUG_COLORS.ButtonBg
	btn.Font = Enum.Font.GothamBold
	btn.TextScaled = true
	btn.TextColor3 = props.TextColor3 or DEBUG_COLORS.Text
	btn.Text = props.Text or "Button"
	btn.AutoButtonColor = false
	btn.Parent = props.Parent
	createCorner(btn, 0.2)
	createStroke(btn, DEBUG_COLORS.Border, 1)

	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MaxTextSize = props.TextSize or 12
	constraint.MinTextSize = 1
	constraint.Parent = btn

	-- Hover effect
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.15), {
			BackgroundColor3 = props.HoverColor or DEBUG_COLORS.ButtonHover
		}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.15), {
			BackgroundColor3 = props.BackgroundColor3 or DEBUG_COLORS.ButtonBg
		}):Play()
	end)

	return btn
end

-- SCREEN GUI

local screenGui = playerGui:WaitForChild("AquariumDebugGUI")
screenGui.Enabled = true
local debugWindow = screenGui:WaitForChild("DebugWindow")
local shadow = debugWindow:WaitForChild("Shadow")
local headerBar = debugWindow:WaitForChild("Header")
local headerTitle = headerBar:WaitForChild("TitleLabel")
local closeBtn = headerBar:WaitForChild("CloseButton")
local optionsFrame = debugWindow:WaitForChild("OptionsFrame")
local refreshBtn = optionsFrame:WaitForChild("RefreshBtn")
local togglePromptsBtn = optionsFrame:WaitForChild("TogglePromptBtn")
local toggleLabelsBtn = optionsFrame:WaitForChild("ToggleLabelBtn")
local toggleBBoxBtn = optionsFrame:WaitForChild("ToggleBBoxBtn")
local goToBaseBtn = optionsFrame:WaitForChild("GoToBaseBtn")

local statusLabel = debugWindow:WaitForChild("StatusLabel")
local scrollFrame = debugWindow:WaitForChild("PlotList")

local goToBasePopup = screenGui:WaitForChild("GoToBasePopup")
local popupHeader = goToBasePopup:WaitForChild("Header")
local popupTitle = popupHeader:WaitForChild("TitleLabel")
local popupCloseBtn = popupHeader:WaitForChild("CloseButton")
local popupSearchBox = goToBasePopup:WaitForChild("SearchBox")
local popupScroll = goToBasePopup:WaitForChild("PopupScroll")
local transferStatusLabel = goToBasePopup:WaitForChild("StatusLabel")

local templatesFolder = screenGui:WaitForChild("Templates")
local popupRowTemplate = templatesFolder:WaitForChild("PopupRowTemplate")
local plotRowTemplate = templatesFolder:WaitForChild("PlotRowTemplate")

makeDraggable(debugWindow, headerBar)
makeDraggable(goToBasePopup, popupHeader)

local function bindButtonHover(btn, defaultColor, hoverColor)
	btn.MouseEnter:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = hoverColor}):Play()
	end)
	btn.MouseLeave:Connect(function()
		TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = defaultColor}):Play()
	end)
end

bindButtonHover(closeBtn, DEBUG_COLORS.Danger, Color3.fromRGB(200, 50, 55))
bindButtonHover(popupCloseBtn, DEBUG_COLORS.Danger, Color3.fromRGB(200, 50, 55))
bindButtonHover(refreshBtn, DEBUG_COLORS.ButtonBg, DEBUG_COLORS.Success)
bindButtonHover(togglePromptsBtn, DEBUG_COLORS.ToggleOn, Color3.fromRGB(80, 230, 140))
bindButtonHover(toggleLabelsBtn, DEBUG_COLORS.ToggleOff, Color3.fromRGB(100, 100, 120))
bindButtonHover(toggleBBoxBtn, DEBUG_COLORS.ToggleOff, Color3.fromRGB(100, 100, 120))
bindButtonHover(goToBaseBtn, DEBUG_COLORS.ButtonBg, DEBUG_COLORS.ButtonHover)

-- State
local isGoToBaseOpen = false
local allPopupPlots = {}

-- Forward declaration: getPlotData didefinisikan di bawah (setelah UI selesai dibuat)
-- tapi dipanggil dari openGoToBasePopup yang ada di atas
local getPlotData

local function buildPopupRows(filterText)
	-- Clear existing rows
	for _, child in ipairs(popupScroll:GetChildren()) do
		if child:IsA("Frame") then child:Destroy() end
	end

	local filter = filterText and filterText:lower() or ""
	local rowIndex = 0

	for _, plotData in ipairs(allPopupPlots) do
		local plotIdStr = tostring(plotData.PlotId):lower()
		local ownerStr = tostring(plotData.OwnerName):lower()
		if filter == "" or plotIdStr:find(filter, 1, true) or ownerStr:find(filter, 1, true) then
			rowIndex = rowIndex + 1
			local isAlt = rowIndex % 2 == 0

			local popRow = popupRowTemplate:Clone()
	popRow.Visible = true
			popRow.BackgroundColor3 = isAlt and DEBUG_COLORS.RowAlt or DEBUG_COLORS.Row
			popRow.LayoutOrder = rowIndex
			popRow.Parent = popupScroll

			popRow.BadgeBg.BadgeLabel.Text = tostring(plotData.PlotId)

			-- Owner info
			local ownerText = plotData.OwnerName
			local ownerColor = DEBUG_COLORS.TextDim
			if plotData.OwnerUserId == 0 or ownerText == "" then
				ownerText = "— Kosong —"
				ownerColor = DEBUG_COLORS.TextDim
			elseif plotData.OwnerUserId == player.UserId then
				ownerText = "⭐ " .. ownerText .. " (Kamu)"
				ownerColor = DEBUG_COLORS.Success
			else
				ownerText = "👤 " .. ownerText
				ownerColor = DEBUG_COLORS.Text
			end

			popRow.OwnerLabel.Text = ownerText
			popRow.OwnerLabel.TextColor3 = ownerColor

			-- Teleport button
			local tpPopBtn = popRow.TpBtn
			bindButtonHover(tpPopBtn, DEBUG_COLORS.ButtonBg, DEBUG_COLORS.Accent)

			local capturedPlotData = plotData
			tpPopBtn.MouseButton1Click:Connect(function()
				local character = player.Character
				if not character then return end
				local hrp = character:FindFirstChild("HumanoidRootPart")
				if not hrp then return end

				local targetCFrame = nil
				local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
				if baseFishSpawn then
					local plotFolder = baseFishSpawn:FindFirstChild(capturedPlotData.PlotId)
					if plotFolder then
						local baseTpPart = plotFolder:FindFirstChild("Proximity Prompt Position Base")
						if baseTpPart then
							if baseTpPart:IsA("BasePart") then
								targetCFrame = baseTpPart.CFrame
							elseif baseTpPart:IsA("CFrameValue") then
								targetCFrame = baseTpPart.Value
							end
						end
					end
				end

				if not targetCFrame then
					targetCFrame = capturedPlotData.Model:GetPivot()
				end

				hrp.CFrame = targetCFrame + Vector3.new(0, 4, 0)
				
				TweenService:Create(tpPopBtn, TweenInfo.new(0.1), {BackgroundColor3 = DEBUG_COLORS.Success}):Play()
				task.delay(0.4, function()
					TweenService:Create(tpPopBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(50, 30, 80)}):Play()
				end)

				game:GetService("StarterGui"):SetCore("SendNotification", {Title = "🏠 Go To Base", Text = "Teleport ke Base " .. capturedPlotData.PlotId, Duration = 2})
			end)

			-- Transfer button
			local transferBtn = popRow.TransferBtn

			if capturedPlotData.OwnerUserId == player.UserId then
				transferBtn.Text = "✅ Disini"
				transferBtn.BackgroundColor3 = DEBUG_COLORS.ButtonBg
				transferBtn.BackgroundTransparency = 0
				transferBtn.TextColor3 = DEBUG_COLORS.Success
				transferBtn.Active = false
			elseif capturedPlotData.OwnerUserId ~= 0 then
				transferBtn.Text = "⚠️ Occupied"
				transferBtn.BackgroundColor3 = DEBUG_COLORS.ButtonBg
				transferBtn.BackgroundTransparency = 0
				transferBtn.TextColor3 = DEBUG_COLORS.Warning
			else
				bindButtonHover(transferBtn, DEBUG_COLORS.ButtonBg, DEBUG_COLORS.ButtonHover)
			end

			transferBtn.MouseButton1Click:Connect(function()
				if capturedPlotData.OwnerUserId == player.UserId then return end

				if not adminTransferPlotFunc then
					transferStatusLabel.Text = "❌ Remote belum siap, coba lagi"
					transferStatusLabel.TextColor3 = DEBUG_COLORS.Danger
					return
				end

				if capturedPlotData.OwnerUserId ~= 0 then
					transferStatusLabel.Text = "⚠️ Plot occupied — klik lagi untuk paksa transfer"
					transferStatusLabel.TextColor3 = DEBUG_COLORS.Warning
					task.delay(3, function() if transferStatusLabel.Text:find("occupied") then transferStatusLabel.Text = "" end end)
					return
				end

				transferBtn.Text = "⏳ ..."
				transferBtn.Active = false
				transferStatusLabel.Text = "⏳ Memindahkan ke " .. capturedPlotData.PlotId .. "..."
				transferStatusLabel.TextColor3 = DEBUG_COLORS.TextDim

				task.spawn(function()
					local ok, result = pcall(function() return adminTransferPlotFunc:InvokeServer(capturedPlotData.PlotId) end)
					if ok and result and result.Success then
						transferStatusLabel.Text = "✅ " .. (result.Message or "Transfer berhasil!")
						transferStatusLabel.TextColor3 = DEBUG_COLORS.Success
						local character = player.Character
						if character then
							local hrp = character:FindFirstChild("HumanoidRootPart")
							if hrp then
								local targetCFrame = capturedPlotData.Model:GetPivot()
								task.wait(1.5)
								hrp.CFrame = targetCFrame + Vector3.new(0, 4, 0)
							end
						end
						task.delay(2, function()
							allPopupPlots = getPlotData()
							buildPopupRows(popupSearchBox.Text)
							transferStatusLabel.Text = ""
						end)
					else
						local errMsg = (result and result.Message) or "Transfer gagal"
						transferStatusLabel.Text = "❌ " .. errMsg
						transferStatusLabel.TextColor3 = DEBUG_COLORS.Danger
						transferBtn.Text = "🔄 Transfer"
						transferBtn.Active = true
						task.delay(4, function() if transferStatusLabel.Text:find("gagal") or transferStatusLabel.Text:find("❌") then transferStatusLabel.Text = "" end end)
					end
				end)
			end)
		end
	end
end


local function openGoToBasePopup()
	if isGoToBaseOpen then
		-- Use WindowManager to close and return to main
		WindowManager:ShowMain()
		isGoToBaseOpen = false
		goToBaseBtn.BackgroundColor3 = DEBUG_COLORS.ButtonBg
		return
	end

	-- Refresh data
	allPopupPlots = getPlotData()
	popupSearchBox.Text = ""
	buildPopupRows("")

	isGoToBaseOpen = true
	goToBaseBtn.BackgroundColor3 = DEBUG_COLORS.Accent
	
	WindowManager:ShowSub(goToBasePopup)
	
	-- Simple entrance animation
	goToBasePopup.GroupTransparency = 1
	TweenService:Create(goToBasePopup, TweenInfo.new(0.2), {Position = UDim2.fromScale(0.5, 0.5)}):Play()
end

popupCloseBtn.MouseButton1Click:Connect(function()
	isGoToBaseOpen = false
	goToBaseBtn.BackgroundColor3 = DEBUG_COLORS.ButtonBg
	WindowManager:ShowMain()
end)

popupSearchBox:GetPropertyChangedSignal("Text"):Connect(function()
	buildPopupRows(popupSearchBox.Text)
end)

-- COLUMN HEADER

local columnHeader = Instance.new("Frame")
columnHeader.Name = "ColumnHeader"
columnHeader.Size = UDim2.fromScale(0.98, 0.052)
columnHeader.Position = UDim2.fromScale(0.01, 0.235)
columnHeader.BackgroundColor3 = DEBUG_COLORS.Header
columnHeader.BorderSizePixel = 0
columnHeader.Parent = debugWindow
createCorner(columnHeader, 0.2)

local columns = {
	{ Text = "#",         Pos = UDim2.fromScale(0.01, 0), Size = UDim2.fromScale(0.04, 1) },
	{ Text = "PlotId",    Pos = UDim2.fromScale(0.05, 0), Size = UDim2.fromScale(0.1, 1) },
	{ Text = "Owner",     Pos = UDim2.fromScale(0.16, 0), Size = UDim2.fromScale(0.15, 1) },
	{ Text = "Position",  Pos = UDim2.fromScale(0.32, 0), Size = UDim2.fromScale(0.2, 1) },
	{ Text = "BBox",      Pos = UDim2.fromScale(0.53, 0), Size = UDim2.fromScale(0.06, 1) },
	{ Text = "Prompt",    Pos = UDim2.fromScale(0.6, 0),  Size = UDim2.fromScale(0.07, 1) },
	{ Text = "Fish",      Pos = UDim2.fromScale(0.68, 0), Size = UDim2.fromScale(0.06, 1) },
	{ Text = "Actions",   Pos = UDim2.fromScale(0.75, 0), Size = UDim2.fromScale(0.24, 1) },
}

for _, col in ipairs(columns) do
	createTextLabel({
		Parent = columnHeader,
		Text = col.Text,
		TextSize = 11,
		TextColor3 = DEBUG_COLORS.Accent,
		Size = col.Size,
		Position = col.Pos,
	}).Font = Enum.Font.GothamBold
end

-- SCROLL FRAME

local scrollFrame = Instance.new("ScrollingFrame")
scrollFrame.Name = "PlotList"
scrollFrame.Size = UDim2.fromScale(0.98, 0.68)
scrollFrame.Position = UDim2.fromScale(0.01, 0.3)
scrollFrame.BackgroundTransparency = 1
scrollFrame.BorderSizePixel = 0
scrollFrame.ScrollBarThickness = 6
scrollFrame.ScrollBarImageColor3 = DEBUG_COLORS.Accent
scrollFrame.CanvasSize = UDim2.new(0, 0, 0, 0)
scrollFrame.AutomaticCanvasSize = Enum.AutomaticSize.Y
scrollFrame.Parent = debugWindow

local scrollLayout = Instance.new("UIListLayout")
scrollLayout.FillDirection = Enum.FillDirection.Vertical
scrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
scrollLayout.Padding = UDim.new(0, 2)
scrollLayout.Parent = scrollFrame

-- PLOT DATA GATHERING

getPlotData = function()
	local baseFolder = workspace:FindFirstChild("Base")
	if not baseFolder then return {} end

	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")

	local plots = {}
	for _, baseModel in ipairs(baseFolder:GetChildren()) do
		if baseModel:IsA("Model") then
			local plotId = baseModel:GetAttribute("PlotId") or "N/A"
			local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
			local ownerName = baseModel:GetAttribute("OwnerName") or ""
			local pos = baseModel:GetPivot().Position

			-- Check BaseFishSpawn for BoundingBox & Proximity Prompt Position
			local hasBBox = false
			local hasPromptPos = false
			local fishCount = 0

			if baseFishSpawn and plotId ~= "N/A" then
				local plotFolder = baseFishSpawn:FindFirstChild(plotId)
				if plotFolder then
					hasBBox = plotFolder:FindFirstChild("AquariumBoundingBox") ~= nil
					hasPromptPos = plotFolder:FindFirstChild("Proximity Prompt Position") ~= nil

					-- Count fish models
					for _, child in ipairs(plotFolder:GetChildren()) do
						if child.Name:sub(1, 13) == "AquariumFish_" then
							fishCount = fishCount + 1
						end
					end
				end
			end

			-- Check for active proximity prompt
			local hasPrompt = false
			if baseFishSpawn and plotId ~= "N/A" then
				local plotFolder = baseFishSpawn:FindFirstChild(plotId)
				if plotFolder then
					local promptPos = plotFolder:FindFirstChild("Proximity Prompt Position")
					if promptPos then
						hasPrompt = promptPos:FindFirstChildOfClass("ProximityPrompt") ~= nil
					end
				end
			end

			table.insert(plots, {
				Model = baseModel,
				PlotId = plotId,
				OwnerUserId = ownerUserId,
				OwnerName = ownerName,
				Position = pos,
				HasBBox = hasBBox,
				HasPromptPos = hasPromptPos,
				HasPrompt = hasPrompt,
				FishCount = fishCount,
			})
		end
	end

	-- Sort by PlotId
	table.sort(plots, function(a, b)
		local numA = tonumber(a.PlotId:match("%d+")) or 0
		local numB = tonumber(b.PlotId:match("%d+")) or 0
		return numA < numB
	end)

	return plots
end

-- CREATE PLOT ROW

local function createPlotRow(plotData, index)
	local row = plotRowTemplate:Clone()
	row.Visible = true
	row.Name = "Row_" .. plotData.PlotId
	row.BackgroundColor3 = (index % 2 == 0) and DEBUG_COLORS.RowAlt or DEBUG_COLORS.Row
	row.LayoutOrder = index
	row.Parent = scrollFrame

	row.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(row, TweenInfo.new(0.1), {BackgroundColor3 = DEBUG_COLORS.RowHover}):Play()
		end
	end)
	row.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			local origColor = (index % 2 == 0) and DEBUG_COLORS.RowAlt or DEBUG_COLORS.Row
			TweenService:Create(row, TweenInfo.new(0.1), {BackgroundColor3 = origColor}):Play()
		end
	end)

	row.IndexLabel.Text = tostring(index)
	row.PlotIdLabel.Text = plotData.PlotId

	local ownerText = plotData.OwnerName
	local ownerColor = DEBUG_COLORS.Text
	if plotData.OwnerUserId == 0 or ownerText == "" then
		ownerText = "— Empty —"
		ownerColor = DEBUG_COLORS.TextDim
	elseif plotData.OwnerUserId == player.UserId then
		ownerText = "⭐ " .. ownerText
		ownerColor = DEBUG_COLORS.Success
	end

	row.OwnerLabel.Text = ownerText
	row.OwnerLabel.TextColor3 = ownerColor

	row.PosLabel.Text = string.format("%.0f, %.0f, %.0f", plotData.Position.X, plotData.Position.Y, plotData.Position.Z)
	row.BBoxLabel.Text = plotData.HasBBox and "✅" or "❌"

	local promptStatusText = "❌"
	local promptStatusColor = DEBUG_COLORS.Danger
	if plotData.HasPrompt then
		promptStatusText = "✅"
		promptStatusColor = DEBUG_COLORS.Success
	elseif plotData.HasPromptPos then
		promptStatusText = "⚠️"
		promptStatusColor = DEBUG_COLORS.Warning
	end
	row.PromptLabel.Text = promptStatusText
	row.PromptLabel.TextColor3 = promptStatusColor

	row.FishLabel.Text = tostring(plotData.FishCount)
	row.FishLabel.TextColor3 = plotData.FishCount > 0 and DEBUG_COLORS.Success or DEBUG_COLORS.TextDim

	local tpBtn = row.TpBtn
	bindButtonHover(tpBtn, DEBUG_COLORS.ButtonBg, DEBUG_COLORS.Accent)
	tpBtn.MouseButton1Click:Connect(function()
		local character = player.Character
		if character then
			local hrp = character:FindFirstChild("HumanoidRootPart")
			if hrp then hrp.CFrame = CFrame.new(plotData.Position + Vector3.new(0, 5, 0)) end
		end
	end)

	local selectBtn = row.SelectBtn
	bindButtonHover(selectBtn, DEBUG_COLORS.ButtonBg, DEBUG_COLORS.Success)
	selectBtn.MouseButton1Click:Connect(function()
		for _, child in ipairs(workspace:GetDescendants()) do
			if child.Name == "DebugHighlight" and child:IsA("Highlight") then child:Destroy() end
		end

		local highlight = Instance.new("Highlight")
		highlight.Name = "DebugHighlight"
		highlight.FillColor = DEBUG_COLORS.Accent
		highlight.FillTransparency = 0.7
		highlight.OutlineColor = DEBUG_COLORS.Accent
		highlight.OutlineTransparency = 0.2
		highlight.Parent = plotData.Model

		task.delay(5, function() if highlight and highlight.Parent then highlight:Destroy() end end)
	end)

	return row
end


local function refreshPlotList()
	-- Clear existing rows
	for _, child in ipairs(scrollFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end

	local plots = getPlotData()

	local ownedCount = 0
	local promptCount = 0
	local bboxCount = 0

	for i, plotData in ipairs(plots) do
		createPlotRow(plotData, i)
		if plotData.OwnerUserId ~= 0 then ownedCount = ownedCount + 1 end
		if plotData.HasPrompt then promptCount = promptCount + 1 end
		if plotData.HasBBox then bboxCount = bboxCount + 1 end
	end

	statusLabel.Text = string.format(
		"📊 Total: %d plots | 👥 Owned: %d | 🔔 Prompts: %d | 📦 BBox: %d | ⏰ %s",
		#plots, ownedCount, promptCount, bboxCount,
		os.date("%H:%M:%S")
	)
end

-- TOGGLE PROMPTS

local function toggleAllPrompts()
	promptsVisible = not promptsVisible

	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
	if not baseFishSpawn then return end

	for _, plotFolder in ipairs(baseFishSpawn:GetChildren()) do
		if plotFolder:IsA("Folder") then
			-- Check Proximity Prompt Position
			local promptPos = plotFolder:FindFirstChild("Proximity Prompt Position")
			if promptPos then
				local prompt = promptPos:FindFirstChildOfClass("ProximityPrompt")
				if prompt then
					prompt.Enabled = promptsVisible
				end
			end

			-- Also check AquariumBoundingBox (legacy)
			local bbox = plotFolder:FindFirstChild("AquariumBoundingBox")
			if bbox then
				local prompt = bbox:FindFirstChildOfClass("ProximityPrompt")
				if prompt then
					prompt.Enabled = promptsVisible
				end
			end
		end
	end

	-- Also check Base folder (old fallback)
	local baseFolder = workspace:FindFirstChild("Base")
	if baseFolder then
		for _, baseModel in ipairs(baseFolder:GetChildren()) do
			for _, desc in ipairs(baseModel:GetDescendants()) do
				if desc:IsA("ProximityPrompt") then
					desc.Enabled = promptsVisible
				end
			end
		end
	end

	if promptsVisible then
		togglePromptsBtn.Text = "👁️ Prompts: ON"
		togglePromptsBtn.BackgroundColor3 = DEBUG_COLORS.ToggleOn
	else
		togglePromptsBtn.Text = "👁️ Prompts: OFF"
		togglePromptsBtn.BackgroundColor3 = DEBUG_COLORS.ToggleOff
	end
end

-- TOGGLE LABELS

local function clearDebugLabels()
	for plotId, billboard in pairs(debugLabels) do
		if billboard and billboard.Parent then
			billboard:Destroy()
		end
	end
	debugLabels = {}
end

local function createDebugLabel(plotData)
	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
	local adornee = nil

	-- Try to find Proximity Prompt Position or BoundingBox
	if baseFishSpawn then
		local plotFolder = baseFishSpawn:FindFirstChild(plotData.PlotId)
		if plotFolder then
			adornee = plotFolder:FindFirstChild("Proximity Prompt Position")
				or plotFolder:FindFirstChild("AquariumBoundingBox")
		end
	end

	-- Fallback to base model PrimaryPart
	if not adornee then
		adornee = plotData.Model.PrimaryPart or plotData.Model:FindFirstChildWhichIsA("BasePart", true)
	end

	if not adornee then return end

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "DebugLabel_" .. plotData.PlotId
	billboard.Size = UDim2.new(0, 180, 0, 70)
	billboard.StudsOffset = Vector3.new(0, 12, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = 1000
	billboard.Adornee = adornee
	billboard.Active = false

	local bg = Instance.new("Frame")
	bg.Size = UDim2.new(1, 0, 1, 0)
	bg.BackgroundColor3 = DEBUG_COLORS.Panel
	bg.BackgroundTransparency = 0.15
	bg.BorderSizePixel = 0
	bg.Parent = billboard
	createCorner(bg, 8)

	local accentColor = DEBUG_COLORS.Accent
	if plotData.OwnerUserId == player.UserId then
		accentColor = DEBUG_COLORS.Success
	elseif plotData.OwnerUserId ~= 0 then
		accentColor = DEBUG_COLORS.Warning
	else
		accentColor = DEBUG_COLORS.TextDim
	end
	-- Dark subtle border (warna aksen hanya di text)
	createStroke(bg, DEBUG_COLORS.Border, 1)

	-- Plot ID
	local plotLabel = Instance.new("TextLabel")
	plotLabel.Size = UDim2.new(1, -10, 0, 22)
	plotLabel.Position = UDim2.new(0, 5, 0, 4)
	plotLabel.BackgroundTransparency = 1
	plotLabel.Font = Enum.Font.GothamBold
	plotLabel.TextSize = 15
	plotLabel.TextColor3 = accentColor
	plotLabel.Text = "🏷️ " .. plotData.PlotId
	plotLabel.TextXAlignment = Enum.TextXAlignment.Left
	plotLabel.Parent = bg

	-- Owner
	local ownerLabel = Instance.new("TextLabel")
	ownerLabel.Size = UDim2.new(1, -10, 0, 16)
	ownerLabel.Position = UDim2.new(0, 5, 0, 26)
	ownerLabel.BackgroundTransparency = 1
	ownerLabel.Font = Enum.Font.Gotham
	ownerLabel.TextSize = 11
	ownerLabel.TextColor3 = DEBUG_COLORS.TextDim
	ownerLabel.TextXAlignment = Enum.TextXAlignment.Left
	ownerLabel.Parent = bg

	if plotData.OwnerUserId == player.UserId then
		ownerLabel.Text = "⭐ " .. plotData.OwnerName .. " (YOU)"
		ownerLabel.TextColor3 = DEBUG_COLORS.Success
	elseif plotData.OwnerName ~= "" then
		ownerLabel.Text = "👤 " .. plotData.OwnerName
	else
		ownerLabel.Text = "— Empty —"
	end

	-- Status
	local statusLbl = Instance.new("TextLabel")
	statusLbl.Size = UDim2.new(1, -10, 0, 16)
	statusLbl.Position = UDim2.new(0, 5, 0, 44)
	statusLbl.BackgroundTransparency = 1
	statusLbl.Font = Enum.Font.Gotham
	statusLbl.TextSize = 10
	statusLbl.TextColor3 = DEBUG_COLORS.TextDim
	statusLbl.TextXAlignment = Enum.TextXAlignment.Left
	statusLbl.Parent = bg
	statusLbl.Text = string.format("BBox:%s | Prompt:%s | Fish:%d",
		plotData.HasBBox and "✅" or "❌",
		plotData.HasPrompt and "✅" or "❌",
		plotData.FishCount)

	billboard.Parent = screenGui
	debugLabels[plotData.PlotId] = billboard
end

local function toggleDebugLabels()
	labelsVisible = not labelsVisible

	if labelsVisible then
		clearDebugLabels()
		local plots = getPlotData()
		for _, plotData in ipairs(plots) do
			createDebugLabel(plotData)
		end
		toggleLabelsBtn.Text = "🏷️ Labels: ON"
		toggleLabelsBtn.BackgroundColor3 = DEBUG_COLORS.ToggleOn
	else
		clearDebugLabels()
		toggleLabelsBtn.Text = "🏷️ Labels: OFF"
		toggleLabelsBtn.BackgroundColor3 = DEBUG_COLORS.ToggleOff
	end
end

-- TOGGLE BOUNDING BOXES

local originalTransparencies = {} -- track original transparencies

local function toggleBoundingBoxes()
	boundingBoxesVisible = not boundingBoxesVisible

	local baseFishSpawn = workspace:FindFirstChild("BaseFishSpawn")
	if not baseFishSpawn then return end

	for _, plotFolder in ipairs(baseFishSpawn:GetChildren()) do
		if plotFolder:IsA("Folder") then
			local bbox = plotFolder:FindFirstChild("AquariumBoundingBox")
			if bbox and bbox:IsA("BasePart") then
				local key = bbox:GetFullName()
				if boundingBoxesVisible then
					-- Save original transparency
					if originalTransparencies[key] == nil then
						originalTransparencies[key] = bbox.Transparency
					end
					bbox.Transparency = 0.5
					-- Add selection box
					local selBox = bbox:FindFirstChild("DebugSelectionBox")
					if not selBox then
						selBox = Instance.new("SelectionBox")
						selBox.Name = "DebugSelectionBox"
						selBox.Color3 = DEBUG_COLORS.Accent
						selBox.LineThickness = 0.05
						selBox.Transparency = 0.3
						selBox.Adornee = bbox
						selBox.Parent = bbox
					end
				else
					-- Restore original transparency
					if originalTransparencies[key] ~= nil then
						bbox.Transparency = originalTransparencies[key]
						originalTransparencies[key] = nil
					end
					local selBox = bbox:FindFirstChild("DebugSelectionBox")
					if selBox then selBox:Destroy() end
				end
			end

			-- Also highlight Proximity Prompt Position
			local promptPos = plotFolder:FindFirstChild("Proximity Prompt Position")
			if promptPos and promptPos:IsA("BasePart") then
				local key = promptPos:GetFullName()
				if boundingBoxesVisible then
					if originalTransparencies[key] == nil then
						originalTransparencies[key] = promptPos.Transparency
					end
					promptPos.Transparency = 0.3
					promptPos.Color = Color3.fromRGB(255, 200, 50)
					local selBox = promptPos:FindFirstChild("DebugSelectionBox")
					if not selBox then
						selBox = Instance.new("SelectionBox")
						selBox.Name = "DebugSelectionBox"
						selBox.Color3 = DEBUG_COLORS.Warning
						selBox.LineThickness = 0.05
						selBox.Transparency = 0.2
						selBox.Adornee = promptPos
						selBox.Parent = promptPos
					end
				else
					if originalTransparencies[key] ~= nil then
						promptPos.Transparency = originalTransparencies[key]
						originalTransparencies[key] = nil
					end
					local selBox = promptPos:FindFirstChild("DebugSelectionBox")
					if selBox then selBox:Destroy() end
				end
			end
		end
	end

	if boundingBoxesVisible then
		toggleBBoxBtn.Text = "📦 BBox: ON"
		toggleBBoxBtn.BackgroundColor3 = DEBUG_COLORS.ToggleOn
	else
		toggleBBoxBtn.Text = "📦 BBox: OFF"
		toggleBBoxBtn.BackgroundColor3 = DEBUG_COLORS.ToggleOff
	end
end

-- OPEN / CLOSE

local function openDebugWindow()
	if isDebugOpen then return end
	isDebugOpen = true

	WindowManager:ShowMain()
	debugWindow.Size = UDim2.fromScale(0.1, 0.1)
	
	TweenService:Create(debugWindow, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
		Size = UDim2.fromScale(0.6, 0.6),
	}):Play()

	refreshPlotList()
end

local function closeDebugWindow()
	if not isDebugOpen then return end

	TweenService:Create(debugWindow, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
		Size = UDim2.fromScale(0.1, 0.1),
	}):Play()

	task.delay(0.2, function()
		debugWindow.Visible = false
		if WindowManager.CurrentSubWindow then
			WindowManager.CurrentSubWindow.Visible = false
			WindowManager.CurrentSubWindow = nil
		end
		isDebugOpen = false
	end)
end

-- BINDABLE EVENT

local toggleDebugEvent = ActualReplicatedStorage:FindFirstChild("ToggleAquariumDebug")
if not toggleDebugEvent then
	toggleDebugEvent = Instance.new("BindableEvent")
	toggleDebugEvent.Name = "ToggleAquariumDebug"
	toggleDebugEvent.Parent = ActualReplicatedStorage
end

toggleDebugEvent.Event:Connect(function()
	if isDebugOpen then
		closeDebugWindow()
	else
		openDebugWindow()
	end
end)

closeBtn.MouseButton1Click:Connect(function()
	closeDebugWindow()
end)

refreshBtn.MouseButton1Click:Connect(function()
	refreshPlotList()
	-- Refresh labels if they are visible
	if labelsVisible then
		clearDebugLabels()
		local plots = getPlotData()
		for _, plotData in ipairs(plots) do
			createDebugLabel(plotData)
		end
	end
end)

togglePromptsBtn.MouseButton1Click:Connect(function()
	toggleAllPrompts()
end)

toggleLabelsBtn.MouseButton1Click:Connect(function()
	toggleDebugLabels()
end)

toggleBBoxBtn.MouseButton1Click:Connect(function()
	toggleBoundingBoxes()
end)

goToBaseBtn.MouseButton1Click:Connect(function()
	openGoToBasePopup()
end)

-- Escape to close
game:GetService("UserInputService").InputBegan:Connect(function(input, gameProcessed)
	if gameProcessed then return end
	if input.KeyCode == Enum.KeyCode.Escape and isDebugOpen then
		closeDebugWindow()
	end
end)

if DEBUG_ENABLED then
	warn("[AQUARIUM DEBUG] Debug system initialized!")
end
end

function AquariumController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[AquariumController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function AquariumController:KnitStart()
    startUiBlock("AquariumSystemLegacy", runAquariumSystemLegacyUI)
    startUiBlock("AquariumDebugLegacy", runAquariumDebugLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[AQUARIUMCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function AquariumController:Destroy() self._trove:Destroy() end
return AquariumController
