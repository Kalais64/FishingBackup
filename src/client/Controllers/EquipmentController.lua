-- EQUIPMENTCONTROLLER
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

local EquipmentController = Knit.CreateController({ Name = "EquipmentController", _trove = Janitor.new() })

local function runEquipmentSystemLegacyUI()
	--[[
    EQUIPMENT SYSTEM CLIENT (ADAPTIVE VERSION)
    Place in StarterPlayerScripts
    
    Handles Equipment UI for Rods & Floaters only
    Floating circular button on left side of screen
    
    Fully adaptive layout.
]]

	local Players = game:GetService("Players")
	local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
	local TweenService = game:GetService("TweenService")
	local UserInputService = game:GetService("UserInputService")

	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))
	local PowerSystem = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PowerSystem"))
	local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))
	local HUDVisibilityManager =
		require(game.Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("HUDVisibilityManager"))

	local HUD_HIDE_REASON = "EquipmentShop"

	-- RemoteEvents
	local rodShopRemotes = ReplicatedStorage:WaitForChild("RodShopRemotes", 10)
	if not rodShopRemotes then
		warn("[EQUIPMENT CLIENT] RodShopRemotes not found!")
		return
	end

	local getOwnedItemsFunc = rodShopRemotes:WaitForChild("GetOwnedItems", 5)
	local equipRodEvent = rodShopRemotes:WaitForChild("EquipRod", 5)
	local unequipRodEvent = rodShopRemotes:WaitForChild("UnequipRod", 5)
	local equipFloaterEvent = rodShopRemotes:WaitForChild("EquipFloater", 5)
	local unequipFloaterEvent = rodShopRemotes:WaitForChild("UnequipFloater", 5)
	local equipmentChangedEvent = rodShopRemotes:FindFirstChild("EquipmentChanged")
	local shopUpdatedEvent = rodShopRemotes:FindFirstChild("ShopUpdated")

	-- State
	local isOpen = false
	local currentTab = "Rods"
	local equipmentData = {
		OwnedRods = {},
		OwnedFloaters = {},
		EquippedRod = nil,
		EquippedFloater = nil,
	}

	local updateDisplay -- Forward declaration
	local buttonConnections = {}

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
	}

	print("[EQUIPMENT CLIENT] Starting initialization (ADAPTIVE VERSION)...")

	-- HELPER FUNCTIONS

	local function createCorner(radius)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, radius)
		return corner
	end

	local function createScaledCorner(scale)
		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(scale, 0)
		return corner
	end

	local function getRarityColor(rarity)
		return COLORS[rarity] or COLORS.Common
	end

	local function isRodHeld(rodId)
		local character = player.Character
		if not character then
			return false
		end

		-- Check for the tool in character
		local tool = character:FindFirstChildOfClass("Tool")
		if tool and tool:IsA("Tool") then
			-- Some rods might have different internal names than rodId,
			-- but we'll check both for safety
			return tool.Name == rodId or tool:GetAttribute("RodId") == rodId
		end

		return false
	end

	-- local ROD_RARITY_ORDER = {
	-- 	Basic = 1,
	-- 	Advance = 2,
	-- 	Epic = 3,
	-- 	Legend = 4,
	-- 	Mythic = 5,
	-- }

	local ROD_RARITY_ORDER = {
		Mythic = 1,
		Legend = 2,
		Epic = 3,
		Advance = 4,
		Basic = 5,
	}

	local function getRodLuck(rodConfig)
		if not rodConfig then
			return 0
		end
		return rodConfig.Luck
			or rodConfig.LuckBonus
			or (rodConfig.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[rodConfig.Rarity])
			or 0
	end

	local function getRodSortMetrics(rodId)
		local rodConfig = RodShopConfig.GetRodById(rodId)
		if not rodConfig then
			return 0, 0, 0, rodId -- rarity, luck, price, name
		end

		local luck = getRodLuck(rodConfig)
		local rarityRank = ROD_RARITY_ORDER[rodConfig.Rarity] or 0
		local price = rodConfig.Price or 0
		local displayName = rodConfig.DisplayName or rodId
		return rarityRank, luck, price, displayName
	end

	local function compareOwnedRods(a, b)
		local rarityA, luckA, priceA, nameA = getRodSortMetrics(a)
		local rarityB, luckB, priceB, nameB = getRodSortMetrics(b)
		if rarityA ~= rarityB then
			return rarityA > rarityB
		end
		if luckA ~= luckB then
			return luckA > luckB
		end
		if priceA ~= priceB then
			return priceA > priceB
		end
		return nameA < nameB
	end

	local function getSortedOwnedRods(ownedRods)
		local sorted = table.clone(ownedRods or {})
		table.sort(sorted, compareOwnedRods)
		return sorted
	end

	-- MOBILE DETECTION
	local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled

	-- CREATE UI

	local screenGui = playerGui:WaitForChild("EquipmentGUI")
	screenGui.Enabled = true
	local mainPanel = screenGui:WaitForChild("MainPanel")
	local headerFrame = mainPanel:WaitForChild("Header")
	local closeButton = headerFrame:WaitForChild("CloseButton")
	local tabFrame = mainPanel:WaitForChild("TabFrame")
	local rodsTabBtn = tabFrame:WaitForChild("RodsTab")
	local floatersTabBtn = tabFrame:WaitForChild("FloatersTab")

	local contentFrame = mainPanel:WaitForChild("ContentFrame")
	local contentGrid = contentFrame:FindFirstChild("ContentGrid") or contentFrame:FindFirstChildOfClass("UIGridLayout")
	local statsBar = mainPanel:WaitForChild("StatsBar")
	local equippedLabel = statsBar:WaitForChild("EquippedInfo")

	local templatesFolder = screenGui:WaitForChild("Templates")
	local rodCardTemplate = templatesFolder:WaitForChild("RodCardTemplate")
	local floaterCardTemplate = templatesFolder:WaitForChild("FloaterCardTemplate")
	local lastCardTemplate = templatesFolder:FindFirstChild("LastCardTemplate")

	local function setupRodViewport(container, rodId)
		local thumbnail = container:FindFirstChild("Thumbnail")
			or container:FindFirstChild("Icon")
			or container:FindFirstChild("FishImage")
		if thumbnail then
			thumbnail.Visible = false
		end

		local oldVpf = container:FindFirstChild("RodViewport")
		if oldVpf then
			oldVpf:Destroy()
		end

		local vpf = Instance.new("ViewportFrame")
		vpf.Name = "RodViewport"
		vpf.Size = UDim2.new(1, 0, 1, 0)
		vpf.Position = UDim2.new(0, 0, 0, 0)
		vpf.BackgroundTransparency = 1
		vpf.ZIndex = (thumbnail and thumbnail.ZIndex) or 10
		vpf.Parent = container

		task.spawn(function()
			local AssetPreviewService = Knit.GetService("AssetPreviewService")
			if not AssetPreviewService then
				return
			end

			local previewModel = AssetPreviewService:RequestPreview("Rods", rodId)
			if not previewModel then
				return
			end

			if not vpf or not vpf.Parent then
				AssetPreviewService:ReleasePreview(rodId)
				return
			end

			local modelClone = previewModel:Clone()

			task.spawn(function()
				AssetPreviewService:ReleasePreview(rodId)
			end)

			for _, part in ipairs(modelClone:GetDescendants()) do
				if part:IsA("BasePart") then
					part.Anchored = true
					part.CanCollide = false
					part.CanTouch = false
					part.CanQuery = false
				end
			end

			local tiltRotation = CFrame.Angles(math.rad(15), math.rad(-45), math.rad(45))

			local currentCF, size = modelClone:GetBoundingBox()
			modelClone:PivotTo(tiltRotation * (currentCF - currentCF.Position))

			local newCF, newSize = modelClone:GetBoundingBox()
			local maxDim = math.max(newSize.X, newSize.Y, newSize.Z)

			local camera = Instance.new("Camera")
			camera.CameraType = Enum.CameraType.Scriptable
			camera.FieldOfView = 35

			local fov = camera.FieldOfView
			local distance = (maxDim / 2) / math.tan(math.rad(fov / 2))

			camera.CFrame = CFrame.new(newCF.Position + Vector3.new(0, 0, distance * 1.15), newCF.Position)
			camera.Parent = vpf
			vpf.CurrentCamera = camera

			modelClone.Parent = vpf

			local lightPart = Instance.new("Part")
			lightPart.Size = Vector3.new(0.1, 0.1, 0.1)
			lightPart.Transparency = 1
			lightPart.CanCollide = false
			lightPart.CanTouch = false
			lightPart.CanQuery = false
			lightPart.Anchored = true
			lightPart.CFrame = camera.CFrame * CFrame.new(maxDim, maxDim, 0)
			lightPart.Parent = vpf

			local light = Instance.new("PointLight")
			light.Color = Color3.fromRGB(255, 255, 255)
			light.Brightness = 2.8
			light.Range = maxDim * 5
			light.Parent = lightPart

			local fillLightPart = Instance.new("Part")
			fillLightPart.Size = Vector3.new(0.1, 0.1, 0.1)
			fillLightPart.Transparency = 1
			fillLightPart.CanCollide = false
			fillLightPart.CanTouch = false
			fillLightPart.CanQuery = false
			fillLightPart.Anchored = true
			fillLightPart.CFrame = camera.CFrame * CFrame.new(-maxDim, -maxDim, 0)
			fillLightPart.Parent = vpf

			local fillLight = Instance.new("PointLight")
			fillLight.Color = Color3.fromRGB(150, 200, 255)
			fillLight.Brightness = 1.2
			fillLight.Range = maxDim * 5
			fillLight.Parent = fillLightPart

			vpf.Ambient = Color3.fromRGB(140, 140, 140)
		end)
	end

	-- ITEM CARD CREATION (ADAPTIVE)

	local function createRodCard(rodId, isEquipped, index)
		local rodConfig = RodShopConfig.GetRodById(rodId)
		if not rodConfig then
			return nil
		end

		local isActuallyHeld = isRodHeld(rodId)

		local cardName = "RodCard_" .. rodId
		local card = contentFrame:FindFirstChild(cardName)
		local isNew = false
		if not card then
			card = rodCardTemplate:Clone()
			card.Name = cardName
			isNew = true
		end
		card.Visible = true
		card.LayoutOrder = index or 0

		local bottom = card:FindFirstChild("BottomContainer") or card
		local imgContainer = card:FindFirstChild("ImageContainer") or card

		local thumbnail = imgContainer:FindFirstChild("Thumbnail")
		local equippedBadge = imgContainer:FindFirstChild("EquippedBadge")
		local nameLabel = imgContainer:FindFirstChild("NameLabel") or card:FindFirstChild("NameLabel")
		local rarityLabel = imgContainer:FindFirstChild("RarityLabel") or card:FindFirstChild("RarityLabel")
		local powerBadge = bottom:FindFirstChild("PowerBadge")
		local luckyBadge = bottom:FindFirstChild("LuckyBadge")
			or bottom:FindFirstChild("LuckBadge")
			or card:FindFirstChild("LuckBadge")
		local actionButton = bottom:FindFirstChild("ActionButton") or card:FindFirstChild("ActionButton")

		local rawRodCfg = FishingRodConfig.Rods[rodId]
		local hasImage = rawRodCfg and rawRodCfg.ImageID and rawRodCfg.ImageID ~= ""

		local hasViewport = imgContainer and imgContainer:FindFirstChild("RodViewport")
		if isNew or (not hasViewport and not hasImage) then
			if imgContainer then
				local oldVpf = imgContainer:FindFirstChild("RodViewport")
				if oldVpf then
					oldVpf:Destroy()
				end
			end

			if hasImage then
				if thumbnail then
					thumbnail.Visible = true
					thumbnail.Image = rodConfig.Thumbnail or ""
				end
			else
				if imgContainer then
					setupRodViewport(imgContainer, rodId)
				end
			end
		end

		if equippedBadge then
			equippedBadge.Visible = false -- Hapus tanda E di equipped rod
		end

		if nameLabel then
			nameLabel.Text = rodConfig.DisplayName
		end
		if rarityLabel then
			rarityLabel.Text = rodConfig.Rarity:upper()
		end

		local rodPower = rodConfig.MaxKg or rodConfig.WeightCapacity or rodConfig.Power or 0
		local formattedCapacity = tostring(rodPower)
		if rodPower >= 1000 then
			formattedCapacity = string.format("%.1f t", rodPower / 1000)
		else
			formattedCapacity = string.format("%.0f kg", rodPower)
		end

		if powerBadge then
			local powerLabel = powerBadge:FindFirstChild("PowerLabel")
			if powerLabel then
				powerLabel.Text = "⚖️ CAPACITY: " .. formattedCapacity
			end
		end

		-- Luck Badge
		local rodLuck = rodConfig.Luck
			or rodConfig.LuckBonus
			or (rodConfig.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[rodConfig.Rarity])
			or 0

		if luckyBadge then
			local luckLabel = luckyBadge:FindFirstChild("LuckLabel") or luckyBadge:FindFirstChild("LuckyLabel")
			if luckLabel then
				luckLabel.Text = "🍀 LUCK: +" .. rodLuck .. "%"
			end
		end

		if actionButton then
			local buttonLabel = actionButton:FindFirstChild("ButtonLabel")
			if isActuallyHeld then
				if buttonLabel then
					buttonLabel.Text = "Equipped"
				end
				actionButton.BackgroundColor3 = Color3.fromRGB(140, 140, 145) -- Silver color
				if buttonConnections[actionButton] then
					buttonConnections[actionButton]:Disconnect()
					buttonConnections[actionButton] = nil
				end
			else
				if buttonLabel then
					buttonLabel.Text = "Equip"
				end
				actionButton.BackgroundColor3 = COLORS.Success or Color3.fromRGB(67, 181, 129) -- Green color
				if buttonConnections[actionButton] then
					buttonConnections[actionButton]:Disconnect()
					buttonConnections[actionButton] = nil
				end

				buttonConnections[actionButton] = actionButton.MouseButton1Click:Connect(function()
					-- Optimistic local update
					equipmentData.EquippedRod = rodId
					updateDisplay()
					equipRodEvent:FireServer(rodId)
				end)
			end
		end

		card.Parent = contentFrame
		return card
	end

	local function createFloaterCard(floaterId, isEquipped, index)
		local floaterConfig = RodShopConfig.GetFloaterById(floaterId)
		if not floaterConfig then
			return nil
		end

		local cardName = "FloaterCard_" .. floaterId
		local card = contentFrame:FindFirstChild(cardName)
		local isNew = false
		if not card then
			card = floaterCardTemplate:Clone()
			card.Name = cardName
			isNew = true
		end
		card.Visible = true
		card.LayoutOrder = index or 0

		local bottom = card:FindFirstChild("BottomContainer") or card
		local imgContainer = card:FindFirstChild("ImageContainer") or card

		local thumbnail = imgContainer:FindFirstChild("Thumbnail")
		local equippedBadge = imgContainer:FindFirstChild("EquippedBadge")
		local nameLabel = imgContainer:FindFirstChild("NameLabel") or card:FindFirstChild("NameLabel")
		local rarityLabel = imgContainer:FindFirstChild("RarityLabel") or card:FindFirstChild("RarityLabel")
		local luckyBadge = bottom:FindFirstChild("LuckyBadge")
			or bottom:FindFirstChild("LuckBadge")
			or card:FindFirstChild("LuckBadge")
		local actionButton = bottom:FindFirstChild("ActionButton") or card:FindFirstChild("ActionButton")

		if isNew and thumbnail then
			thumbnail.Image = floaterConfig.Thumbnail or ""
		end
		if equippedBadge then
			equippedBadge.Visible = isEquipped
		end

		if nameLabel then
			nameLabel.Text = floaterConfig.DisplayName
		end
		if rarityLabel then
			rarityLabel.Text = floaterConfig.Rarity:upper()
		end

		-- Luck Badge
		local floaterLuck = floaterConfig.Luck or floaterConfig.LuckBonus or 0

		if luckyBadge then
			local luckLabel = luckyBadge:FindFirstChild("LuckLabel") or luckyBadge:FindFirstChild("LuckyLabel")
			if luckLabel then
				luckLabel.Text = "🍀 LUCK: +" .. floaterLuck .. "%"
			end
		end

		if actionButton then
			local buttonLabel = actionButton:FindFirstChild("ButtonLabel")
			if isEquipped then
				if buttonLabel then
					buttonLabel.Text = "Equipped"
				end
				if buttonConnections[actionButton] then
					buttonConnections[actionButton]:Disconnect()
					buttonConnections[actionButton] = nil
				end
			else
				if buttonLabel then
					buttonLabel.Text = "Equip"
				end

				if buttonConnections[actionButton] then
					buttonConnections[actionButton]:Disconnect()
					buttonConnections[actionButton] = nil
				end

				buttonConnections[actionButton] = actionButton.MouseButton1Click:Connect(function()
					-- Optimistic local update
					equipmentData.EquippedFloater = floaterId
					updateDisplay()
					equipFloaterEvent:FireServer(floaterId)
				end)
			end
		end

		card.Parent = contentFrame
		return card
	end

	-- DATA FUNCTIONS

	updateDisplay = function()
		local activeCardNames = {}

		if currentTab == "Rods" then
			local sortedRods = getSortedOwnedRods(equipmentData.OwnedRods)
			for idx, rodId in ipairs(sortedRods) do
				local isEquipped = (equipmentData.EquippedRod == rodId)
				local card = createRodCard(rodId, isEquipped, idx)
				if card then
					activeCardNames[card.Name] = true
				end
			end

			-- equipped info
			local equippedRodConfig = RodShopConfig.GetRodById(equipmentData.EquippedRod)
			if equippedRodConfig then
				local rodPower = equippedRodConfig.MaxKg
					or equippedRodConfig.WeightCapacity
					or equippedRodConfig.Power
					or 0
				local formattedCapacity = tostring(rodPower)
				if rodPower >= 1000 then
					formattedCapacity = string.format("%.1f t", rodPower / 1000)
				else
					formattedCapacity = string.format("%.0f kg", rodPower)
				end
				local rodLuck = equippedRodConfig.Luck
					or equippedRodConfig.LuckBonus
					or (equippedRodConfig.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[equippedRodConfig.Rarity])
					or 0
				equippedLabel.Text = string.format(
					"🎣 Equipped Rod: %s (⚖️ %s | 🍀 +%d%%)",
					equippedRodConfig.DisplayName,
					formattedCapacity,
					rodLuck
				)
			else
				equippedLabel.Text = "🎣 No Rod Equipped"
			end
		else
			for idx, floaterId in ipairs(equipmentData.OwnedFloaters or {}) do
				local isEquipped = (equipmentData.EquippedFloater == floaterId)
				local card = createFloaterCard(floaterId, isEquipped, idx)
				if card then
					activeCardNames[card.Name] = true
				end
			end

			-- equipped info
			local equippedFloaterConfig = RodShopConfig.GetFloaterById(equipmentData.EquippedFloater)
			if equippedFloaterConfig then
				local floaterLuck = equippedFloaterConfig.Luck or equippedFloaterConfig.LuckBonus or 0
				equippedLabel.Text = string.format(
					"🎈 Equipped Floater: %s (🍀 +%d%%)",
					equippedFloaterConfig.DisplayName,
					floaterLuck
				)
			else
				equippedLabel.Text = "🎈 No Floater Equipped"
			end
		end

		-- Destroy any card in contentFrame that was NOT reused in this update
		for _, child in ipairs(contentFrame:GetChildren()) do
			if child:IsA("GuiObject") and child.Name ~= "LastCardTemplate" then
				if not activeCardNames[child.Name] then
					child:Destroy()
				end
			end
		end

		-- Clone LastCardTemplate exactly 1 time to bottom of contentFrame as a spacing/divider
		local spacer = contentFrame:FindFirstChild("LastCardSpacer")
		if not spacer and lastCardTemplate then
			spacer = lastCardTemplate:Clone()
			spacer.Name = "LastCardSpacer"
			spacer.Visible = true
			spacer.Parent = contentFrame
		end
		if spacer then
			spacer.LayoutOrder = 999999 -- Always at the very end
		end
	end

	local function fetchData()
		if not getOwnedItemsFunc then
			return
		end

		local success, data = pcall(function()
			return getOwnedItemsFunc:InvokeServer()
		end)

		if success and data then
			equipmentData = data
			updateDisplay()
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
				ColorSequenceKeypoint.new(1, Color3.fromRGB(60, 240, 210)),
			})
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0),
				NumberSequenceKeypoint.new(1, 0),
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
				ColorSequenceKeypoint.new(1, Color3.fromRGB(255, 255, 255)),
			})
			gradient.Transparency = NumberSequence.new({
				NumberSequenceKeypoint.new(0, 0.75),
				NumberSequenceKeypoint.new(1, 0.95),
			})
			gradient.Enabled = true
		end
	end

	local function switchTab(tab)
		currentTab = tab

		if tab == "Rods" then
			updateTabStyle(rodsTabBtn, true)
			updateTabStyle(floatersTabBtn, false)
		else
			updateTabStyle(rodsTabBtn, false)
			updateTabStyle(floatersTabBtn, true)
		end

		updateDisplay()
	end

	rodsTabBtn.MouseButton1Click:Connect(function()
		switchTab("Rods")
	end)

	floatersTabBtn.MouseButton1Click:Connect(function()
		switchTab("Floaters")
	end)

	-- Initial tab setup
	switchTab(currentTab)

	-- HUD BUTTON
	local hudGui = playerGui:WaitForChild("HUD", 10)
	local leftFrame = hudGui and hudGui:FindFirstChild("Left")
	local btnTemplate = leftFrame and leftFrame:FindFirstChild("ButtonTemplate")

	local floatingButton = nil

	if btnTemplate then
		local container = btnTemplate:Clone()
		container.Name = "EquipmentBtn"
		container.Visible = true
		container.LayoutOrder = 1 -- paling atas di kiri
		container.BackgroundTransparency = 1
		container.Parent = leftFrame

		floatingButton = container:FindFirstChild("ImageButton")
		local textLbl = container:FindFirstChild("TextLabel")

		if floatingButton then
			floatingButton.Image = "rbxassetid://87421461467538"
			floatingButton.BackgroundTransparency = 1
		end
		if textLbl then
			textLbl.Text = "Equip"
		end
	end

	-- OPEN/CLOSE

	local function setPanelVisible(visible)
		isOpen = visible
		mainPanel.Visible = visible
		HUDVisibilityManager:SetHidden(HUD_HIDE_REASON, visible)

		if visible then
			fetchData()
		end
	end

	local function togglePanel()
		setPanelVisible(not isOpen)
	end

	-- EXPOSE API (for Hotbar long-press)
	_G.OpenEquipmentUI = function(tab)
		if tab ~= "Rods" and tab ~= "Floaters" then
			tab = "Rods"
		end
		switchTab(tab)
		if not isOpen then
			setPanelVisible(true)
		else
			HUDVisibilityManager:SetHidden(HUD_HIDE_REASON, true)
		end
		fetchData()
	end

	if floatingButton then
		floatingButton.MouseButton1Click:Connect(togglePanel)
	end
	closeButton.MouseButton1Click:Connect(function()
		setPanelVisible(false)
	end)

	-- Sync when panel closes from outside
	mainPanel:GetPropertyChangedSignal("Visible"):Connect(function()
		if not mainPanel.Visible then
			HUDVisibilityManager:SetHidden(HUD_HIDE_REASON, false)
		end
	end)

	-- AUTO-REFRESH

	if equipmentChangedEvent then
		equipmentChangedEvent.OnClientEvent:Connect(function(data)
			print("[EQUIPMENT] Equipment changed!")
			if data then
				if data.Type == "Rod" then
					equipmentData.EquippedRod = data.EquippedRod or ""
				elseif data.Type == "Floater" then
					equipmentData.EquippedFloater = data.EquippedFloater
				end
				updateDisplay()
			else
				fetchData()
			end
		end)
	end

	if shopUpdatedEvent then
		shopUpdatedEvent.OnClientEvent:Connect(function(itemType, itemId)
			print("[EQUIPMENT] Shop updated! Type:", itemType, "Item:", itemId)
			-- Force refresh equipment data from server
			fetchData()
		end)
	end

	-- Also auto-refresh periodically when panel is open
	task.spawn(function()
		while true do
			task.wait(5) -- Refresh every 5 seconds when open
			if isOpen then
				fetchData()
			end
		end
	end)

	-- KEYBIND

	UserInputService.InputBegan:Connect(function(input, gameProcessed)
		if gameProcessed then
			return
		end

		if input.KeyCode == Enum.KeyCode.G then
			togglePanel()
		end
	end)

	-- CHARACTER LISTENERS
	-- Auto-refresh UI when character swaps tools (e.g. holding a fish)

	local function setupCharacterListeners(character)
		if not character then
			return
		end

		local function onChildChanged()
			-- Faster refresh when character equipment changes
			task.wait(0.1) -- Small delay to allow Tool to be fully parented
			updateDisplay()
		end

		character.ChildAdded:Connect(onChildChanged)
		character.ChildRemoved:Connect(onChildChanged)
	end

	player.CharacterAdded:Connect(setupCharacterListeners)
	if player.Character then
		setupCharacterListeners(player.Character)
	end

	print("[EQUIPMENT CLIENT] Loaded (ADAPTIVE VERSION) - Press G or click button to open")
end

function EquipmentController:KnitInit() end

local function startUiBlock(label, runner)
	task.spawn(function()
		local ok, err = pcall(runner)
		if not ok then
			warn("[EquipmentController] UI duplicate error (" .. label .. "): " .. tostring(err))
		end
	end)
end

function EquipmentController:KnitStart()
	startUiBlock("EquipmentSystemLegacy", runEquipmentSystemLegacyUI)
	if _G.UI_DEBUG_ENABLED then
		print("[EQUIPMENTCONTROLLER] Started (UI duplicated from legacy)")
	end
end

function EquipmentController:Destroy()
	self._trove:Destroy()
end
return EquipmentController
