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

-- Helper function to find a rod's 3D Model/Tool in any of the game's asset directories
local function findRodTool(rodId)
	local fishingRodsFolder = ReplicatedStorage:FindFirstChild("FishingRods")
	local rodsFolder = fishingRodsFolder and fishingRodsFolder:FindFirstChild("Rods")
	
	-- 1. Try default folder first
	if rodsFolder then
		local rod = RodShopConfig.FindRodInFolder(rodsFolder, rodId)
		if rod then return rod end
	end
	
	-- 2. Try fallback asset folders if not found
	local assetRodFolder = ReplicatedStorage:FindFirstChild("Asset")
		and ReplicatedStorage.Asset:FindFirstChild("Rod_Use")
		and ReplicatedStorage.Asset.Rod_Use:FindFirstChild("Fishing_Rod")
		and ReplicatedStorage.Asset.Rod_Use.Fishing_Rod:FindFirstChild("Rod")
		
	if assetRodFolder then
		local rod = assetRodFolder:FindFirstChild(rodId)
		if rod then return rod end
		
		rod = assetRodFolder:FindFirstChild(rodId .. "Rod")
		if rod then return rod end
		
		rod = assetRodFolder:FindFirstChild(rodId .. "_FishingRod")
		if rod then return rod end
		
		local rodConfig = RodShopConfig.GetRodById(rodId)
		if rodConfig and rodConfig.DisplayName then
			rod = assetRodFolder:FindFirstChild(rodConfig.DisplayName)
			if rod then return rod end
			
			rod = assetRodFolder:FindFirstChild(rodConfig.DisplayName .. "Rod")
			if rod then return rod end
			
			rod = assetRodFolder:FindFirstChild(rodConfig.DisplayName .. "_FishingRod")
			if rod then return rod end
		end
	end
	
	return nil
end

-- ITEM CREATION (USING TEMPLATES)

local function createRodItem(rodData, isOwned, isEquipped, index)
	local isActuallyHeld = isRodHeld(rodData.RodId)
	local rarityColor = getRarityColor(rodData.Rarity)

	local rodCard = rodCardTemplate:Clone()
	rodCard.Name = "RodCard_" .. rodData.RodId
	rodCard.Visible = true
	rodCard.LayoutOrder = index or 0
	rodCard.Parent = contentFrame

	local cardStroke = rodCard:FindFirstChild("CardStroke") or rodCard:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Color = rarityColor
	end

	local imgContainer = rodCard:FindFirstChild("ImageContainer")
	local bottom = rodCard:FindFirstChild("BottomContainer")

	-- Hide 2D thumbnail to display premium 3D ViewportFrame
	local thumbnail = imgContainer and imgContainer:FindFirstChild("Thumbnail")
	if thumbnail then
		thumbnail.Visible = false
	end

	-- Viewport Frame for 3D rod preview
	if imgContainer then
		local vpFrame = Instance.new("ViewportFrame")
		vpFrame.Name = "RodViewport"
		vpFrame.Size = UDim2.new(1, 0, 1, 0)
		vpFrame.BackgroundTransparency = 1
		vpFrame.BorderSizePixel = 0
		vpFrame.ZIndex = 2
		vpFrame.LightColor = Color3.fromRGB(255, 235, 200)
		vpFrame.LightDirection = Vector3.new(-1, -2, -1.5)
		vpFrame.Ambient = Color3.fromRGB(110, 120, 200)
		vpFrame.Parent = imgContainer

		local vpCamera = Instance.new("Camera")
		vpCamera.FieldOfView = 45
		vpCamera.Parent = vpFrame
		vpFrame.CurrentCamera = vpCamera

		local modelLoaded = false
		local rodTool = findRodTool(rodData.RodId)

		if rodTool then
			local cloned = rodTool:Clone()
			for _, d in ipairs(cloned:GetDescendants()) do
				if d:IsA("BasePart") then
					d.Anchored = true
					d.CanCollide = false
					d.CastShadow = false
				end
			end
			if cloned:IsA("BasePart") then
				cloned.Anchored = true
				cloned.CanCollide = false
				cloned.CastShadow = false
			end
			local worldModel = Instance.new("WorldModel")
			worldModel.Parent = vpFrame
			cloned.Parent = worldModel
			modelLoaded = true

			task.defer(function()
				local parts = {}
				for _, d in ipairs(cloned:GetDescendants()) do
					if d:IsA("BasePart") then table.insert(parts, d) end
				end
				if cloned:IsA("BasePart") then table.insert(parts, cloned) end

				if #parts > 0 then
					local mn = Vector3.new(math.huge, math.huge, math.huge)
					local mx = Vector3.new(-math.huge, -math.huge, -math.huge)
					for _, p in ipairs(parts) do
						local pos, sz = p.CFrame.Position, p.Size
						mn = Vector3.new(math.min(mn.X, pos.X-sz.X/2), math.min(mn.Y, pos.Y-sz.Y/2), math.min(mn.Z, pos.Z-sz.Z/2))
						mx = Vector3.new(math.max(mx.X, pos.X+sz.X/2), math.max(mx.Y, pos.Y+sz.Y/2), math.max(mx.Z, pos.Z+sz.Z/2))
					end
					local center = (mn + mx) / 2

					local tiltCF = CFrame.Angles(math.rad(15), math.rad(0), math.rad(-40))
					local pivotCF = CFrame.new(center)
					for _, p in ipairs(parts) do
						local relCF = pivotCF:ToObjectSpace(p.CFrame)
						p.CFrame = CFrame.new(0, 0, 0) * tiltCF * relCF
					end

					mn = Vector3.new(math.huge, math.huge, math.huge)
					mx = Vector3.new(-math.huge, -math.huge, -math.huge)
					for _, p in ipairs(parts) do
						local pos, sz = p.CFrame.Position, p.Size
						mn = Vector3.new(math.min(mn.X, pos.X-sz.X/2), math.min(mn.Y, pos.Y-sz.Y/2), math.min(mn.Z, pos.Z-sz.Z/2))
						mx = Vector3.new(math.max(mx.X, pos.X+sz.X/2), math.max(mx.Y, pos.Y+sz.Y/2), math.max(mx.Z, pos.Z+sz.Z/2))
					end
					local newCenter = (mn + mx) / 2
					local sz3 = mx - mn
					local maxDim = math.max(sz3.X, sz3.Y, sz3.Z)
					if maxDim < 0.1 then maxDim = 3 end

					local dist = maxDim * 1.15
					vpCamera.CFrame = CFrame.new(
						newCenter + Vector3.new(0, maxDim * 0.15, dist),
						newCenter
					)
				end
			end)
		end

		if not modelLoaded then
			local fallback = Instance.new("TextLabel")
			fallback.Size = UDim2.new(1, 0, 1, 0)
			fallback.BackgroundTransparency = 1
			fallback.Text = "🎣"
			fallback.TextScaled = true
			fallback.Font = Enum.Font.FredokaOne
			fallback.TextColor3 = rarityColor
			fallback.ZIndex = 3
			fallback.Parent = vpFrame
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
			local rodPower = rodData.WeightCapacity or rodData.Power or 0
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
			local rodLuck = rodData.LuckBonus or FishingRodConfig.RodLuckByRarity[rodData.Rarity] or 0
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
		local btnBg = isActuallyHeld and COLORS.Danger or COLORS.Accent
		local btnTxt = isActuallyHeld and "Unequip" or (isOwned and "Equip" or "Buy Now")

		local priceStr
		if rodData.AcquisitionType and rodData.AcquisitionType ~= "Coins" then
			priceStr = "🎁 " .. rodData.AcquisitionType:upper()
		else
			priceStr = rodData.IsPremium and ("💎 R$ " .. rodData.Price) or ("💰 " .. formatMoney(rodData.Price))
		end
		
		if not isOwned then
			btnTxt = priceStr
		end

		actionBtn.BackgroundColor3 = btnBg
		if abLabel:IsA("TextLabel") then
			abLabel.Text = btnTxt
		elseif actionBtn:IsA("TextButton") then
			actionBtn.Text = btnTxt
		end

		if isOwned then
			actionBtn.MouseButton1Click:Connect(function()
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
		else
			actionBtn.MouseButton1Click:Connect(function()
				buyRodEvent:FireServer(rodData.RodId)
				task.wait(0.5)
				fetchShopData()
			end)
		end
	end

	return rodCard
end

local function createFloaterItem(floaterData, isOwned, isEquipped, index)
	local floaterCard = floaterCardTemplate:Clone()
	floaterCard.Name = "FloaterCard_" .. floaterData.FloaterId
	floaterCard.Visible = true
	floaterCard.LayoutOrder = index or 0
	floaterCard.Parent = contentFrame
	
	local rarityColor = getRarityColor(floaterData.Rarity)
	
	local uiStroke = floaterCard:FindFirstChild("CardStroke") or floaterCard:FindFirstChildOfClass("UIStroke")
	if uiStroke then
		uiStroke.Color = rarityColor
	end
	
	local imgContainer = floaterCard:FindFirstChild("ImageContainer")
	local bottom = floaterCard:FindFirstChild("BottomContainer")

	local thumbnailImage = imgContainer and (imgContainer:FindFirstChild("Thumbnail") or imgContainer:FindFirstChild("ThumbnailImage"))
	if thumbnailImage then
		thumbnailImage.Image = floaterData.Thumbnail or ""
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
			luckLabel.Text = "🍀 LUCK +" .. (floaterData.LuckBonus or 0) .. "%"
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
		
		if isEquipped then
			-- No click handler
		elseif isOwned then
			actionButton.MouseButton1Click:Connect(function()
				if shopData then
					shopData.EquippedFloater = floaterData.FloaterId
					updateShopDisplay()
				end
				equipFloaterEvent:FireServer(floaterData.FloaterId)
			end)
		else
			actionButton.MouseButton1Click:Connect(function()
				buyFloaterEvent:FireServer(floaterData.FloaterId)
				task.wait(0.5)
				fetchShopData()
			end)
		end
	end
	
	return floaterCard
end

-- FUNCTIONS

updateShopDisplay = function()
	if not shopData then return end
	
	if moneyAmountLabel then
		moneyAmountLabel.Text = formatMoney(shopData.Money or 0)
	end
	
	-- Clear existing cards
	for _, child in ipairs(contentFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
	
	if currentTab == "Rods" then
		for idx, rodData in ipairs(RodShopConfig.Rods) do
			local isOwned = table.find(shopData.OwnedRods or {}, rodData.RodId) ~= nil
			local isEquipped = shopData.EquippedRod == rodData.RodId
			createRodItem(rodData, isOwned, isEquipped, idx)
		end
		
		-- Equipped info
		local equippedRodConfig = RodShopConfig.GetRodById(shopData.EquippedRod)
		if equippedRodConfig then
			local rodPower = equippedRodConfig.Power or 0
			local formattedCapacity = tostring(rodPower)
			if rodPower >= 1000 then
				formattedCapacity = string.format("%.1f t", rodPower / 1000)
			else
				formattedCapacity = string.format("%.0f kg", rodPower)
			end
			local rodLuck = equippedRodConfig.LuckBonus or FishingRodConfig.RodLuckByRarity[equippedRodConfig.Rarity] or 0
			equippedLabel.Text = string.format("🎣 Equipped Rod: %s (⚖️ %s | 🍀 +%d%%)", equippedRodConfig.DisplayName, formattedCapacity, rodLuck)
		else
			equippedLabel.Text = "🎣 No Rod Equipped"
		end
	else
		for idx, floaterData in ipairs(RodShopConfig.Floaters) do
			local isOwned = table.find(shopData.OwnedFloaters or {}, floaterData.FloaterId) ~= nil
			local isEquipped = shopData.EquippedFloater == floaterData.FloaterId
			createFloaterItem(floaterData, isOwned, isEquipped, idx)
		end
		
		-- Equipped info
		local equippedFloaterConfig = RodShopConfig.GetFloaterById(shopData.EquippedFloater)
		if equippedFloaterConfig then
			local floaterLuck = equippedFloaterConfig.LuckBonus or 0
			equippedLabel.Text = string.format("🎈 Equipped Floater: %s (🍀 +%d%%)", equippedFloaterConfig.DisplayName, floaterLuck)
		else
			equippedLabel.Text = "🎈 No Floater Equipped"
		end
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

local function setupProximityPrompt()
	local workspace = game:GetService("Workspace")
	local map = workspace:WaitForChild("Map", 10)
	local npcFolder = map and map:WaitForChild("NPCs", 10)
	
	if not npcFolder then
		warn("[ROD SHOP] NPCs folder not found in Workspace.Map!")
		return
	end
	
	local function attachPromptToShop(npc)
		local interactionPart = npc:FindFirstChild("InteractionPart") or npc:FindFirstChild("HumanoidRootPart") or npc:FindFirstChildWhichIsA("BasePart", true)
		if not interactionPart then
			warn("[ROD SHOP] No part to attach ProximityPrompt on NPC: " .. npc.Name)
			return
		end
		
		local prompt = npc:FindFirstChildWhichIsA("ProximityPrompt", true)
		if not prompt then
			prompt = Instance.new("ProximityPrompt")
			prompt.ActionText = "Browse Shop"
			prompt.ObjectText = "Equipment Seller"
			prompt.HoldDuration = 0
			prompt.MaxActivationDistance = 10
			prompt.Parent = interactionPart
		end
		
		equipmentShopPrompt = prompt
		equipmentShopInstance = npc
		
		prompt.Triggered:Connect(function(triggeringPlayer)
			if triggeringPlayer == player then
				openShop()
			end
		end)
		
		print("[ROD SHOP] Attached ProximityPrompt to " .. npc.Name)
	end
	
	local shopNpc = npcFolder:FindFirstChild("EquipmentShop")
	if shopNpc then
		attachPromptToShop(shopNpc)
	else
		local conn
		conn = npcFolder.ChildAdded:Connect(function(child)
			if child.Name == "EquipmentShop" then
				conn:Disconnect()
				attachPromptToShop(child)
			end
		end)
	end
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
