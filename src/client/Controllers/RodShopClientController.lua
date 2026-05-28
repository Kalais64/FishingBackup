-- RODSHOPCLIENTCONTROLLER
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local RodShopClientController = Knit.CreateController({ Name = "RodShopClientController", _trove = Janitor.new() })

local function runRodShopLegacyUI()
local fetchShopData, updateShopDisplay

--[[
    ROD SHOP CLIENT (PHYSICAL GUI VERSION)
    Place in StarterPlayerScripts
    
    UI for purchasing fishing rods and floaters.
    References the physical EquipmentShopGUI inside StarterGui.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))
local SoundConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SoundConfig"))
local PowerSystem = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PowerSystem"))
local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))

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

-- Wait for remotes
local remoteFolder = ReplicatedStorage:WaitForChild("RodShopRemotes", 10)
if not remoteFolder then
	warn("[ROD SHOP CLIENT] RodShopRemotes not found!")
	return
end

local getShopDataFunc = remoteFolder:WaitForChild("GetShopData", 5)
local buyRodEvent = remoteFolder:WaitForChild("BuyRod", 5)
local buyFloaterEvent = remoteFolder:WaitForChild("BuyFloater", 5)
local equipRodEvent = remoteFolder:WaitForChild("EquipRod", 5)
local equipFloaterEvent = remoteFolder:WaitForChild("EquipFloater", 5)
local unequipFloaterEvent = remoteFolder:WaitForChild("UnequipFloater", 5)
local unequipRodEvent = remoteFolder:WaitForChild("UnequipRod", 5)
local getOwnedItemsFunc = remoteFolder:WaitForChild("GetOwnedItems", 5)
local shopUpdatedEvent = remoteFolder:WaitForChild("ShopUpdated", 5)
local equipmentChangedEvent = remoteFolder:WaitForChild("EquipmentChanged", 5)

-- State
local currentTab = "Rods"
local shopData = nil
local buttonConnections = {}

-- Colors for dynamic elements (house style matching EquipmentGUI)
local COLORS = {
	Background = Color3.fromRGB(20, 20, 23),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	Success = Color3.fromRGB(15, 140, 120),
	Danger = Color3.fromRGB(185, 35, 45),
	Accent = Color3.fromRGB(70, 130, 255),
	Text = Color3.fromRGB(255, 255, 255),
	SubText = Color3.fromRGB(180, 180, 185),
	Equipped = Color3.fromRGB(15, 140, 120),
	Owned = Color3.fromRGB(15, 140, 120),
	Common = Color3.fromRGB(180, 180, 180),
	Uncommon = Color3.fromRGB(100, 255, 100),
	Rare = Color3.fromRGB(80, 150, 255),
	Epic = Color3.fromRGB(200, 100, 255),
	Legendary = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100),
}

local function formatMoney(amount)
	if amount >= 1000000 then
		return string.format("$%.1fM", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fK", amount / 1000)
	else
		return "$" .. amount
	end
end

local function getRarityColor(rarity)
	return COLORS[rarity] or COLORS.Common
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

-- REFERENCE PHYSICAL GUI
local screenGui = playerGui:WaitForChild("EquipmentShopGUI")
screenGui.Enabled = true
local mainPanel = screenGui:WaitForChild("MainPanel")
local headerFrame = mainPanel:WaitForChild("Header")
local closeButton = headerFrame:WaitForChild("CloseButton")
local tabFrame = mainPanel:WaitForChild("TabFrame")
local rodsTabBtn = tabFrame:WaitForChild("RodsTab")
local floatersTabBtn = tabFrame:WaitForChild("FloatersTab")
local contentFrame = mainPanel:WaitForChild("ContentFrame")
local statsBar = mainPanel:WaitForChild("StatsBar")
local equippedLabel = statsBar:WaitForChild("EquippedInfo")

local templatesFolder = screenGui:WaitForChild("Templates")
local rodCardTemplate = templatesFolder:WaitForChild("RodCardTemplate")
local floaterCardTemplate = templatesFolder:WaitForChild("FloaterCardTemplate")
local lastCardTemplate = templatesFolder:FindFirstChild("LastCardTemplate")

-- Inject Money Display to Header programmatically for ease of layout management
local moneyAmountLabel = nil
local moneyFrame = headerFrame:FindFirstChild("MoneyDisplayFrame")
if not moneyFrame then
	moneyFrame = Instance.new("Frame")
	moneyFrame.Name = "MoneyDisplayFrame"
	moneyFrame.Size = UDim2.new(0.18, 0, 0.6, 0)
	moneyFrame.Position = UDim2.new(0.72, 0, 0.5, 0)
	moneyFrame.AnchorPoint = Vector2.new(0, 0.5)
	moneyFrame.BackgroundColor3 = Color3.fromRGB(20, 20, 23)
	moneyFrame.BackgroundTransparency = 0.03
	moneyFrame.BorderSizePixel = 0
	moneyFrame.Parent = headerFrame
	local mfCorner = Instance.new("UICorner")
	mfCorner.CornerRadius = UDim.new(0.176, 0)
	mfCorner.Parent = moneyFrame

	moneyAmountLabel = Instance.new("TextLabel")
	moneyAmountLabel.Name = "MoneyAmountLabel"
	moneyAmountLabel.Size = UDim2.new(1, 0, 1, 0)
	moneyAmountLabel.BackgroundTransparency = 1
	moneyAmountLabel.Text = "$0"
	moneyAmountLabel.TextColor3 = Color3.fromRGB(70, 130, 255)
	moneyAmountLabel.TextScaled = true
	moneyAmountLabel.Font = Enum.Font.FredokaOne
	moneyAmountLabel.Parent = moneyFrame
	local mlTsc = Instance.new("UITextSizeConstraint")
	mlTsc.MaxTextSize = 16
	mlTsc.MinTextSize = 8
	mlTsc.Parent = moneyAmountLabel
else
	moneyAmountLabel = moneyFrame:FindFirstChild("MoneyAmountLabel")
end

-- Helper function to find a rod's 3D Model/Tool in any of the game's asset directories (Legacy fallback)
local function findRodTool(rodId)
	local ActiveSpawns = ReplicatedStorage:FindFirstChild("ActiveSpawns")
	local Previews = ActiveSpawns and ActiveSpawns:FindFirstChild("Previews")
	local playerPreviews = Previews and Previews:FindFirstChild(tostring(Players.LocalPlayer.UserId))
	if playerPreviews then
		local rod = playerPreviews:FindFirstChild(rodId)
		if rod then return rod end
	end
	return nil
end

local function setupRodViewport(container, rodId)
	local thumbnail = container:FindFirstChild("Thumbnail") or container:FindFirstChild("Icon") or container:FindFirstChild("FishImage")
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
		if not AssetPreviewService then return end

		local previewModel = AssetPreviewService:RequestPreview("Rods", rodId)
		if not previewModel then return end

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

-- ITEM CREATION (USING TEMPLATES)

local function createRodItem(rodData, isOwned, isEquipped, index)
	local isActuallyHeld = isRodHeld(rodData.RodId)
	local rarityColor = getRarityColor(rodData.Rarity)

	local cardName = "RodCard_" .. rodData.RodId
	local rodCard = contentFrame:FindFirstChild(cardName)
	local isNew = false
	if not rodCard then
		rodCard = rodCardTemplate:Clone()
		rodCard.Name = cardName
		isNew = true
	end
	rodCard.Visible = true
	rodCard.LayoutOrder = index or 0

	local imgContainer = rodCard:FindFirstChild("ImageContainer")
	local bottom = rodCard:FindFirstChild("BottomContainer")

	local rodId = rodData.RodId
	local rawRodCfg = FishingRodConfig.Rods[rodId]
	local hasImage = rawRodCfg and rawRodCfg.ImageID and rawRodCfg.ImageID ~= ""

	-- Only setup the viewport if the card is newly created or missing the viewport/thumbnail
	local hasViewport = imgContainer and imgContainer:FindFirstChild("RodViewport")
	if isNew or (not hasViewport and not hasImage) then
		local thumbnail = imgContainer and imgContainer:FindFirstChild("Thumbnail")
		if imgContainer then
			local oldVpf = imgContainer:FindFirstChild("RodViewport")
			if oldVpf then oldVpf:Destroy() end
		end

		if hasImage then
			if thumbnail then
				thumbnail.Visible = true
				thumbnail.Image = rodData.Thumbnail or ""
			end
		else
			if imgContainer then
				setupRodViewport(imgContainer, rodId)
			end
		end
	end

	local equippedBadge = imgContainer and imgContainer:FindFirstChild("EquippedBadge")
	if equippedBadge then
		if isActuallyHeld then
			equippedBadge.Visible = true
			equippedBadge.Text = "✓ EQUIPPED"
			equippedBadge.BackgroundColor3 = COLORS.Equipped
		elseif isOwned then
			equippedBadge.Visible = true
			equippedBadge.Text = "OWNED"
			equippedBadge.BackgroundColor3 = COLORS.Owned
		else
			equippedBadge.Visible = false
		end
	end

	local nameLabel = (imgContainer and imgContainer:FindFirstChild("NameLabel")) or rodCard:FindFirstChild("NameLabel")
	if nameLabel then
		nameLabel.Text = rodData.DisplayName
	end

	local rarityLabel = (imgContainer and imgContainer:FindFirstChild("RarityLabel")) or rodCard:FindFirstChild("RarityLabel")
	if rarityLabel then
		rarityLabel.Text = (rodData.Rarity or "Basic"):upper()
		rarityLabel.TextColor3 = rarityColor
	end

	local powerBadge = bottom and bottom:FindFirstChild("PowerBadge")
	if powerBadge then
		local powerLabel = powerBadge:FindFirstChild("PowerLabel")
		if powerLabel then
			local rodPower = rodData.MaxKg or rodData.WeightCapacity or rodData.Power or 0
			local formattedCapacity = tostring(rodPower)
			if rodPower >= 1000 then
				formattedCapacity = string.format("%.1f t", rodPower / 1000)
			else
				formattedCapacity = string.format("%.0f kg", rodPower)
			end
			powerLabel.Text = "⚖️ CAPACITY " .. formattedCapacity
		end
	end

	local luckBadge = bottom and (bottom:FindFirstChild("LuckBadge") or bottom:FindFirstChild("LuckyBadge"))
	if luckBadge then
		local luckLabel = luckBadge:FindFirstChild("LuckLabel") or luckBadge:FindFirstChild("LuckyLabel")
		if luckLabel then
			local rodLuck = rodData.Luck or rodData.LuckBonus or (rodData.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[rodData.Rarity]) or 0
			luckLabel.Text = "🍀 LUCK +" .. rodLuck .. "%"

			local lkColor = COLORS.Success
			if rodLuck >= 40 then lkColor = COLORS.Mythic
			elseif rodLuck >= 30 then lkColor = COLORS.Legendary
			elseif rodLuck >= 15 then lkColor = COLORS.Epic
			elseif rodLuck >= 8 then lkColor = COLORS.Rare
			end
			luckLabel.TextColor3 = lkColor
		end
	end

	local actionBtn = bottom and bottom:FindFirstChild("ActionButton")
	if actionBtn then
		local abLabel = actionBtn:FindFirstChild("ButtonLabel") or actionBtn:FindFirstChild("TextLabel") or actionBtn
		local isLocked = not isOwned and rodData.AcquisitionType and rodData.AcquisitionType ~= "Coins"

		local btnBg = isLocked and Color3.fromRGB(50, 50, 55) or (isActuallyHeld and COLORS.Danger or COLORS.Accent)
		local btnTextColor = isLocked and Color3.fromRGB(150, 150, 150) or (COLORS.Text or Color3.fromRGB(255, 255, 255))
		local btnTxt = isActuallyHeld and "Unequip" or (isOwned and "Equip" or "Buy Now")

		if isLocked then
			btnTxt = rodData.AcquisitionType:upper()
		elseif not isOwned then
			btnTxt = rodData.IsPremium and ("💎 R$ " .. rodData.Price) or ("💰 " .. formatMoney(rodData.Price))
		end

		actionBtn.BackgroundColor3 = btnBg
		if abLabel:IsA("TextLabel") then
			abLabel.Text = btnTxt
			abLabel.TextColor3 = btnTextColor
		elseif actionBtn:IsA("TextButton") then
			actionBtn.Text = btnTxt
			actionBtn.TextColor3 = btnTextColor
		end

		if buttonConnections[actionBtn] then
			buttonConnections[actionBtn]:Disconnect()
			buttonConnections[actionBtn] = nil
		end

		if isOwned then
			buttonConnections[actionBtn] = actionBtn.MouseButton1Click:Connect(function()
				if isActuallyHeld then
					if shopData then
						shopData.EquippedRod = ""
						updateShopDisplay()
					end
					unequipRodEvent:FireServer()
				else
					if shopData then
						shopData.EquippedRod = rodData.RodId
						updateShopDisplay()
					end
					equipRodEvent:FireServer(rodData.RodId)
				end
			end)
		elseif isLocked then
			-- Locked! Do nothing on click
		else
			buttonConnections[actionBtn] = actionBtn.MouseButton1Click:Connect(function()
				buyRodEvent:FireServer(rodData.RodId)
				task.wait(0.5)
				fetchShopData()
			end)
		end
	end

	rodCard.Parent = contentFrame
	return rodCard
end

local function createFloaterItem(floaterData, isOwned, isEquipped, index)
	local cardName = "FloaterCard_" .. floaterData.FloaterId
	local floaterCard = contentFrame:FindFirstChild(cardName)
	local isNew = false
	if not floaterCard then
		floaterCard = floaterCardTemplate:Clone()
		floaterCard.Name = cardName
		isNew = true
	end
	floaterCard.Visible = true
	floaterCard.LayoutOrder = index or 0
	
	local rarityColor = getRarityColor(floaterData.Rarity)
	local imgContainer = floaterCard:FindFirstChild("ImageContainer")
	local bottom = floaterCard:FindFirstChild("BottomContainer")

	if isNew then
		local thumbnailImage = imgContainer and (imgContainer:FindFirstChild("Thumbnail") or imgContainer:FindFirstChild("ThumbnailImage"))
		if thumbnailImage then
			thumbnailImage.Image = floaterData.Thumbnail or ""
		end
	end
	
	local equippedBadge = imgContainer and imgContainer:FindFirstChild("EquippedBadge")
	if equippedBadge then
		if isEquipped then
			equippedBadge.Visible = true
			equippedBadge.Text = "✓ EQUIPPED"
			equippedBadge.BackgroundColor3 = COLORS.Equipped
		elseif isOwned then
			equippedBadge.Visible = true
			equippedBadge.Text = "OWNED"
			equippedBadge.BackgroundColor3 = COLORS.Owned
		else
			equippedBadge.Visible = false
		end
	end
	
	local rarityLabel = (imgContainer and imgContainer:FindFirstChild("RarityLabel")) or floaterCard:FindFirstChild("RarityLabel")
	if rarityLabel then
		rarityLabel.Text = floaterData.Rarity:upper()
		rarityLabel.TextColor3 = rarityColor
	end
	
	local itemNameLabel = (imgContainer and imgContainer:FindFirstChild("NameLabel")) or floaterCard:FindFirstChild("ItemNameLabel") or floaterCard:FindFirstChild("NameLabel")
	if itemNameLabel then
		itemNameLabel.Text = floaterData.DisplayName
	end
	
	local luckyBadge = bottom and (bottom:FindFirstChild("LuckyBadge") or bottom:FindFirstChild("LuckBadge") or floaterCard:FindFirstChild("LuckBadge"))
	if luckyBadge then
		local luckLabel = luckyBadge:FindFirstChild("LuckLabel") or luckyBadge:FindFirstChild("LuckyLabel")
		if luckLabel then
			luckLabel.Text = "🍀 LUCK +" .. (floaterData.Luck or floaterData.LuckBonus or 0) .. "%"
			luckLabel.TextColor3 = COLORS.Accent
		end
	end
	
	local actionButton = bottom and bottom:FindFirstChild("ActionButton") or floaterCard:FindFirstChild("ActionButton")
	if actionButton then
		local buttonTextLabel = actionButton:FindFirstChild("ButtonLabel") or actionButton:FindFirstChild("TextLabel") or actionButton
		local btnBg = isEquipped and Color3.fromRGB(60, 60, 65) or (isOwned and COLORS.Accent or COLORS.Success)
		local btnTxt = isEquipped and "Equipped" or (isOwned and "Equip" or "Buy")

		if not isOwned then
			local priceStr = floaterData.IsPremium and ("💎 R$ " .. floaterData.Price) or ("💰 " .. formatMoney(floaterData.Price))
			btnTxt = priceStr
		end

		actionButton.BackgroundColor3 = btnBg
		if buttonTextLabel:IsA("TextLabel") then
			buttonTextLabel.Text = btnTxt
			if isEquipped then
				buttonTextLabel.TextColor3 = Color3.fromRGB(140, 140, 145)
			else
				buttonTextLabel.TextColor3 = COLORS.Text
			end
		elseif actionButton:IsA("TextButton") then
			actionButton.Text = btnTxt
			if isEquipped then
				actionButton.TextColor3 = Color3.fromRGB(140, 140, 145)
			else
				actionButton.TextColor3 = COLORS.Text
			end
		end
		
		if buttonConnections[actionButton] then
			buttonConnections[actionButton]:Disconnect()
			buttonConnections[actionButton] = nil
		end

		if isEquipped then
			-- No click handler
		elseif isOwned then
			buttonConnections[actionButton] = actionButton.MouseButton1Click:Connect(function()
				if shopData then
					shopData.EquippedFloater = floaterData.FloaterId
					updateShopDisplay()
				end
				equipFloaterEvent:FireServer(floaterData.FloaterId)
			end)
		else
			buttonConnections[actionButton] = actionButton.MouseButton1Click:Connect(function()
				buyFloaterEvent:FireServer(floaterData.FloaterId)
				task.wait(0.5)
				fetchShopData()
			end)
		end
	end
	
	floaterCard.Parent = contentFrame
	return floaterCard
end

-- FUNCTIONS

updateShopDisplay = function()
	if not shopData then return end
	
	if moneyAmountLabel then
		moneyAmountLabel.Text = formatMoney(shopData.Money or 0)
	end
	
	local activeCardNames = {}
	
	if currentTab == "Rods" then
		for idx, rodData in ipairs(RodShopConfig.Rods) do
			local isOwned = table.find(shopData.OwnedRods or {}, rodData.RodId) ~= nil
			local isEquipped = shopData.EquippedRod == rodData.RodId
			local card = createRodItem(rodData, isOwned, isEquipped, idx)
			if card then
				activeCardNames[card.Name] = true
			end
		end
		
		-- Equipped info
		local equippedRodConfig = RodShopConfig.GetRodById(shopData.EquippedRod)
		if equippedRodConfig then
			local rodPower = equippedRodConfig.MaxKg or equippedRodConfig.WeightCapacity or equippedRodConfig.Power or 0
			local formattedCapacity = tostring(rodPower)
			if rodPower >= 1000 then
				formattedCapacity = string.format("%.1f t", rodPower / 1000)
			else
				formattedCapacity = string.format("%.0f kg", rodPower)
			end
			local rodLuck = equippedRodConfig.Luck or equippedRodConfig.LuckBonus or (equippedRodConfig.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[equippedRodConfig.Rarity]) or 0
			equippedLabel.Text = string.format("🎣 Equipped Rod: %s (⚖️ %s | 🍀 +%d%%)", equippedRodConfig.DisplayName, formattedCapacity, rodLuck)
		else
			equippedLabel.Text = "🎣 No Rod Equipped"
		end
	else
		for idx, floaterData in ipairs(RodShopConfig.Floaters) do
			local isOwned = table.find(shopData.OwnedFloaters or {}, floaterData.FloaterId) ~= nil
			local isEquipped = shopData.EquippedFloater == floaterData.FloaterId
			local card = createFloaterItem(floaterData, isOwned, isEquipped, idx)
			if card then
				activeCardNames[card.Name] = true
			end
		end
		
		-- Equipped info
		local equippedFloaterConfig = RodShopConfig.GetFloaterById(shopData.EquippedFloater)
		if equippedFloaterConfig then
			local floaterLuck = equippedFloaterConfig.Luck or equippedFloaterConfig.LuckBonus or 0
			equippedLabel.Text = string.format("🎈 Equipped Floater: %s (🍀 +%d%%)", equippedFloaterConfig.DisplayName, floaterLuck)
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

fetchShopData = function()
	if not getShopDataFunc then return end
	
	local success, data = pcall(function()
		return getShopDataFunc:InvokeServer()
	end)
	
	if success and data then
		shopData = data
		updateShopDisplay()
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

local function switchToTab(tabName)
	currentTab = tabName
	
	if tabName == "Rods" then
		updateTabStyle(rodsTabBtn, true)
		updateTabStyle(floatersTabBtn, false)
	else
		updateTabStyle(rodsTabBtn, false)
		updateTabStyle(floatersTabBtn, true)
	end
	
	updateShopDisplay()
end

rodsTabBtn.MouseButton1Click:Connect(function()
	switchToTab("Rods")
end)

floatersTabBtn.MouseButton1Click:Connect(function()
	switchToTab("Floaters")
end)

-- Initial tab setup
switchToTab(currentTab)

-- SHOP STATE

local isShopOpen = false
local equipmentShopInstance = nil
local equipmentShopPrompt = nil

local function closeShop()
	if not isShopOpen then return end
	isShopOpen = false
	mainPanel.Visible = false
	print("[ROD SHOP] Shop closed")
end

local function openShop()
	if isShopOpen then return end
	isShopOpen = true
	mainPanel.Visible = true
	fetchShopData()
	print("[ROD SHOP] Shop opened")

	-- Track distance to close shop if player moves > 13 studs away from prompt
	task.spawn(function()
		local promptPart = equipmentShopPrompt and equipmentShopPrompt.Parent
		if not promptPart or not promptPart:IsA("BasePart") then
			if equipmentShopInstance then
				if equipmentShopInstance:IsA("Model") then
					promptPart = equipmentShopInstance.PrimaryPart or equipmentShopInstance:FindFirstChildWhichIsA("BasePart", true)
				elseif equipmentShopInstance:IsA("BasePart") then
					promptPart = equipmentShopInstance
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

if closeButton then
	closeButton.MouseButton1Click:Connect(function()
		closeShop()
	end)
end

-- EXPOSE API
_G.OpenEquipmentShop = function()
	openShop()
end

-- PROXIMITY PROMPT SETUP

local function attachPromptToShop(equipmentShop)
	local promptParent
	if equipmentShop:IsA("BasePart") then
		promptParent = equipmentShop
	elseif equipmentShop:IsA("Model") then
		promptParent = equipmentShop.PrimaryPart
			or equipmentShop:FindFirstChildWhichIsA("BasePart", true)
	end

	if not promptParent then
		warn("[ROD SHOP CLIENT] EquipmentShop has no BasePart - cannot attach ProximityPrompt!")
		return
	end

	local prompt = equipmentShop:FindFirstChildWhichIsA("ProximityPrompt", true)
	if not prompt then
		prompt = Instance.new("ProximityPrompt")
		prompt.ObjectText = "Equipment Shop"
		prompt.ActionText = "Browse Rods & Floaters"
		prompt.HoldDuration = 0.2
		prompt.MaxActivationDistance = 15
		prompt.RequiresLineOfSight = false
		prompt.Parent = promptParent
	end

	equipmentShopPrompt = prompt
	equipmentShopInstance = equipmentShop

	prompt.Triggered:Connect(function()
		if isShopOpen then
			closeShop()
		else
			openShop()
		end
	end)

	print("[ROD SHOP CLIENT] ProximityPrompt attached to", promptParent:GetFullName())
end

local function setupProximityPrompt()
	print("[ROD SHOP CLIENT] Starting robust prompt search...")

	task.spawn(function()
		local equipmentShop = workspace:FindFirstChild("EquipmentShop", true)
		if equipmentShop then
			attachPromptToShop(equipmentShop)
			return
		end

		print("[ROD SHOP CLIENT] EquipmentShop not found yet, waiting for stream-in...")
		local conn
		conn = workspace.DescendantAdded:Connect(function(descendant)
			if descendant.Name == "EquipmentShop" then
				conn:Disconnect()
				attachPromptToShop(descendant)
			end
		end)
	end)
end

-- INITIAL STATE

mainPanel.Visible = false

task.spawn(function()
	task.wait(1)
	fetchShopData()
end)

-- AUTO-REFRESH ON SERVER EVENTS

if shopUpdatedEvent then
	shopUpdatedEvent.OnClientEvent:Connect(function(itemType, itemId)
		print("[ROD SHOP CLIENT] Shop updated! Type:", itemType, "ID:", itemId)
		SoundConfig.PlayLocalSound("Transaction")
		fetchShopData()
	end)
end

if equipmentChangedEvent then
	equipmentChangedEvent.OnClientEvent:Connect(function(data)
		print("[ROD SHOP CLIENT] Equipment changed!", data.Type)
		if shopData and data then
			if data.Type == "Rod" then
				shopData.EquippedRod = data.EquippedRod or ""
			elseif data.Type == "Floater" then
				shopData.EquippedFloater = data.EquippedFloater
			end
			updateShopDisplay()
		else
			fetchShopData()
		end
	end)
end

local function setupCharacterListeners(character)
	if not character then return end
	local function onChildChanged()
		if mainPanel.Visible then
			updateShopDisplay()
		end
	end
	character.ChildAdded:Connect(onChildChanged)
	character.ChildRemoved:Connect(onChildChanged)
end

player.CharacterAdded:Connect(setupCharacterListeners)
if player.Character then
	setupCharacterListeners(player.Character)
end

task.spawn(setupProximityPrompt)

print("[ROD SHOP CLIENT] Loaded - Go to EquipmentShop to browse rods & floaters!")
end

function RodShopClientController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[RodShopClientController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function RodShopClientController:KnitStart()
    startUiBlock("RodShopLegacy", runRodShopLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[RODSHOPCLIENTCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function RodShopClientController:Destroy() self._trove:Destroy() end
return RodShopClientController
