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
local HUDVisibilityManager = require(game.Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("HUDVisibilityManager"))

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
	EquippedFloater = nil
}

local updateDisplay -- Forward declaration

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
	if not character then return false end
	
	-- Check for the tool in character
	local tool = character:FindFirstChildOfClass("Tool")
	if tool and tool:IsA("Tool") then
		-- Some rods might have different internal names than rodId,
		-- but we'll check both for safety
		return tool.Name == rodId or tool:GetAttribute("RodId") == rodId
	end
	
	return false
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

-- Pastikan FloatersTab memiliki UIStroke seperti RodsTab
if not floatersTabBtn:FindFirstChildOfClass("UIStroke") then
	local rodsStroke = rodsTabBtn:FindFirstChildOfClass("UIStroke")
	if rodsStroke then
		local stroke = rodsStroke:Clone()
		stroke.Parent = floatersTabBtn
	else
		local stroke = Instance.new("UIStroke")
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Color = Color3.fromRGB(67, 181, 129)
		stroke.Thickness = 2
		stroke.Parent = floatersTabBtn
	end
end

local contentFrame = mainPanel:WaitForChild("ContentFrame")
local contentGrid = contentFrame:FindFirstChild("ContentGrid") or contentFrame:FindFirstChildOfClass("UIGridLayout")
local statsBar = mainPanel:WaitForChild("StatsBar")
local equippedLabel = statsBar:WaitForChild("EquippedInfo")

local templatesFolder = screenGui:WaitForChild("Templates")
local rodCardTemplate = templatesFolder:WaitForChild("RodCardTemplate")
local floaterCardTemplate = templatesFolder:WaitForChild("FloaterCardTemplate")

-- DYNAMIC: Update grid cell size based on panel size
local columns = isMobile and 3 or 4
local cellWidthScale = 1 / columns

local function updateGridCellSize()
	if not contentGrid then return end
	local panelAbsSize = mainPanel.AbsoluteSize
	local contentAbsSize = contentFrame.AbsoluteSize
	
	local cellWidth = (contentAbsSize.X / columns) - 8
	local cellHeight = cellWidth * 1.55
	cellHeight = math.clamp(cellHeight, 130, 230)
	
	contentGrid.CellSize = UDim2.new(cellWidthScale, -6, 0, cellHeight)
end

mainPanel:GetPropertyChangedSignal("AbsoluteSize"):Connect(updateGridCellSize)
task.spawn(function()
	task.wait(0.1)
	updateGridCellSize()
end)

-- CLOSE BUTTON CONFIG
-- Ubah nilai di sini untuk menyesuaikan posisi dan ukuran tombol close
local CLOSE_BTN_SIZE     = UDim2.new(0, 30, 0, 30) -- lebar x tinggi (pixel)
local CLOSE_BTN_POSITION = UDim2.new(1, -8, 0, 8) -- kanan atas panel
local CLOSE_BTN_ANCHOR   = Vector2.new(1, 0) -- (1,0) = anchor pojok kanan-atas button

-- CloseButton: paksa putih bersih menggunakan approach rekursif
-- CloseButton adalah ImageButton; warna icon = ImageColor3, bukan TextColor3
task.defer(function()
	-- Tunggu satu frame agar semua child siap
	-- Pindahkan closeButton ke mainPanel agar bisa diposisikan di pojok kanan atas window
	closeButton.Parent = mainPanel
	closeButton.Size     = CLOSE_BTN_SIZE
	closeButton.Position = CLOSE_BTN_POSITION
	closeButton.AnchorPoint = CLOSE_BTN_ANCHOR
	closeButton.ZIndex = 10
	if closeButton:IsA("ImageButton") then
		closeButton.ImageColor3 = Color3.fromRGB(255, 255, 255)
		closeButton.ImageTransparency = 0
	end
	closeButton.AutoButtonColor = false
	-- Disable SEMUA UIGradient dan UIStroke di seluruh descendant (bukan hanya direct children)
	for _, desc in ipairs(closeButton:GetDescendants()) do
		if desc:IsA("UIGradient") then
			desc.Enabled = false
		elseif desc:IsA("UIStroke") then
			desc.Thickness = 0
		elseif desc:IsA("TextLabel") or desc:IsA("TextButton") then
			desc.TextColor3 = Color3.fromRGB(255, 255, 255)
			desc.TextTransparency = 0
		elseif desc:IsA("ImageLabel") or desc:IsA("ImageButton") then
			desc.ImageColor3 = Color3.fromRGB(255, 255, 255)
			desc.ImageTransparency = 0
		end
	end
	-- Pastikan ZIndex lebih tinggi dari semua sibling di header agar tidak tertimpa
	local maxZ = 0
	for _, sib in ipairs(headerFrame:GetChildren()) do
		if sib ~= closeButton and sib:IsA("GuiObject") and sib.ZIndex > maxZ then
			maxZ = sib.ZIndex
		end
	end
	closeButton.ZIndex = maxZ + 1
end)

closeButton.MouseEnter:Connect(function()
	closeButton.BackgroundColor3 = Color3.fromRGB(200, 50, 55)
end)
closeButton.MouseLeave:Connect(function()
	closeButton.BackgroundColor3 = COLORS.Danger
end)



-- ITEM CARD CREATION (ADAPTIVE)

local function createRodCard(rodId, isEquipped)
	local rodConfig = RodShopConfig.GetRodById(rodId)
	if not rodConfig then return nil end
	
	local isActuallyHeld = isRodHeld(rodId)
	
	local card = rodCardTemplate:Clone()
	card.Visible = true
	card.Name = "RodCard_" .. rodId
	card.CardStroke.Color = isActuallyHeld and COLORS.Success or getRarityColor(rodConfig.Rarity)
	card.CardStroke.Thickness = isActuallyHeld and 3 or 2
	
	local bottom = card:FindFirstChild("BottomContainer") or card
	local imgContainer = card:FindFirstChild("ImageContainer") or card
	
	local thumbnail = imgContainer:FindFirstChild("Thumbnail")
	local equippedBadge = imgContainer:FindFirstChild("EquippedBadge")
	local nameLabel = imgContainer:FindFirstChild("NameLabel") or card:FindFirstChild("NameLabel")
	local rarityLabel = imgContainer:FindFirstChild("RarityLabel") or card:FindFirstChild("RarityLabel")
	local powerBadge = bottom:FindFirstChild("PowerBadge")
	local luckyBadge = bottom:FindFirstChild("LuckyBadge") or bottom:FindFirstChild("LuckBadge") or card:FindFirstChild("LuckBadge")
	local actionButton = bottom:FindFirstChild("ActionButton") or card:FindFirstChild("ActionButton")
	
	if thumbnail then
		thumbnail.Image = rodConfig.Thumbnail or ""
	end
	if equippedBadge then
		equippedBadge.Visible = isActuallyHeld
	end
	
	if nameLabel then
		nameLabel.Text = rodConfig.DisplayName
	end
	if rarityLabel then
		rarityLabel.Text = rodConfig.Rarity:upper()
		rarityLabel.TextColor3 = getRarityColor(rodConfig.Rarity)
	end
	
	local rodPower = rodConfig.Power or 0
	local pColor = COLORS.Common
	if rodPower >= 200 then pColor = COLORS.Mythic
	elseif rodPower >= 100 then pColor = COLORS.Legendary
	elseif rodPower >= 50 then pColor = COLORS.Epic
	elseif rodPower >= 20 then pColor = COLORS.Rare
	end
	
	if powerBadge then
		powerBadge.BackgroundColor3 = pColor:Lerp(Color3.fromRGB(0, 0, 0), 0.7)
		local powerStroke = powerBadge:FindFirstChild("PowerStroke")
		if powerStroke then
			powerStroke.Color = pColor
		end
		local powerLabel = powerBadge:FindFirstChild("PowerLabel")
		if powerLabel then
			powerLabel.Text = "⚡ PULL POWER: " .. rodPower
			powerLabel.TextColor3 = pColor
		end
	end
	
	-- Luck Badge
	local rodLuck = rodConfig.LuckBonus or FishingRodConfig.RodLuckByRarity[rodConfig.Rarity] or 0
	local luckColor = COLORS.Success
	if rodLuck >= 40 then luckColor = COLORS.Mythic
	elseif rodLuck >= 30 then luckColor = COLORS.Legendary
	elseif rodLuck >= 15 then luckColor = COLORS.Epic
	elseif rodLuck >= 8 then luckColor = COLORS.Rare
	end
	
	if luckyBadge then
		luckyBadge.BackgroundColor3 = luckColor:Lerp(Color3.fromRGB(0, 0, 0), 0.7)
		local luckStroke = luckyBadge:FindFirstChild("LuckStroke") or luckyBadge:FindFirstChild("LuckyStroke")
		if luckStroke then
			luckStroke.Color = luckColor
		end
		local luckLabel = luckyBadge:FindFirstChild("LuckLabel") or luckyBadge:FindFirstChild("LuckyLabel")
		if luckLabel then
			luckLabel.Text = "🍀 LUCK: +" .. rodLuck .. "%"
			luckLabel.TextColor3 = luckColor
		end
	end
	
	if actionButton then
		actionButton.BackgroundColor3 = isActuallyHeld and COLORS.Danger or COLORS.Accent
		local buttonLabel = actionButton:FindFirstChild("ButtonLabel")
		if buttonLabel then
			buttonLabel.Text = isActuallyHeld and "Unequip" or "Equip"
		end
		
		actionButton.MouseButton1Click:Connect(function()
			if isActuallyHeld then
				-- Optimistic local update
				equipmentData.EquippedRod = ""
				updateDisplay()
				unequipRodEvent:FireServer()
			else
				-- Optimistic local update
				equipmentData.EquippedRod = rodId
				updateDisplay()
				equipRodEvent:FireServer(rodId)
			end
		end)
	end
	
	card.Parent = contentFrame
	return card
end

local function createFloaterCard(floaterId, isEquipped)
	local floaterConfig = RodShopConfig.GetFloaterById(floaterId)
	if not floaterConfig then return nil end
	
	local card = floaterCardTemplate:Clone()
	card.Visible = true
	card.Name = "FloaterCard_" .. floaterId
	card.CardStroke.Color = isEquipped and COLORS.Success or getRarityColor(floaterConfig.Rarity)
	card.CardStroke.Thickness = isEquipped and 3 or 2
	
	local bottom = card:FindFirstChild("BottomContainer") or card
	local imgContainer = card:FindFirstChild("ImageContainer") or card
	
	local thumbnail = imgContainer:FindFirstChild("Thumbnail")
	local equippedBadge = imgContainer:FindFirstChild("EquippedBadge")
	local nameLabel = imgContainer:FindFirstChild("NameLabel") or card:FindFirstChild("NameLabel")
	local rarityLabel = imgContainer:FindFirstChild("RarityLabel") or card:FindFirstChild("RarityLabel")
	local luckyBadge = bottom:FindFirstChild("LuckyBadge") or bottom:FindFirstChild("LuckBadge") or card:FindFirstChild("LuckBadge")
	local actionButton = bottom:FindFirstChild("ActionButton") or card:FindFirstChild("ActionButton")
	
	if thumbnail then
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
		rarityLabel.TextColor3 = getRarityColor(floaterConfig.Rarity)
	end
	
	-- Luck Badge
	local floaterLuck = floaterConfig.LuckBonus or 0
	local luckColor = COLORS.Success
	if floaterLuck >= 75 then luckColor = COLORS.Mythic
	elseif floaterLuck >= 40 then luckColor = COLORS.Legendary
	elseif floaterLuck >= 25 then luckColor = COLORS.Epic
	elseif floaterLuck >= 10 then luckColor = COLORS.Rare
	end
	
	if luckyBadge then
		luckyBadge.BackgroundColor3 = luckColor:Lerp(Color3.fromRGB(0, 0, 0), 0.7)
		local luckStroke = luckyBadge:FindFirstChild("LuckStroke") or luckyBadge:FindFirstChild("LuckyStroke")
		if luckStroke then
			luckStroke.Color = luckColor
		end
		local luckLabel = luckyBadge:FindFirstChild("LuckLabel") or luckyBadge:FindFirstChild("LuckyLabel")
		if luckLabel then
			luckLabel.Text = "🍀 LUCK: +" .. floaterLuck .. "%"
			luckLabel.TextColor3 = luckColor
		end
	end
	
	if actionButton then
		if isEquipped then
			-- Floater cannot be unequipped - show disabled "Equipped" button
			actionButton.BackgroundColor3 = Color3.fromRGB(60, 60, 65)
			actionButton.AutoButtonColor = false
			local buttonLabel = actionButton:FindFirstChild("ButtonLabel")
			if buttonLabel then
				buttonLabel.Text = "Equipped"
				buttonLabel.TextColor3 = Color3.fromRGB(140, 140, 145)
			end
			-- No click handler - button is intentionally disabled
		else
			actionButton.BackgroundColor3 = COLORS.Accent
			actionButton.AutoButtonColor = true -- In case it was disabled previously
			local buttonLabel = actionButton:FindFirstChild("ButtonLabel")
			if buttonLabel then
				buttonLabel.Text = "Equip"
				buttonLabel.TextColor3 = COLORS.Text -- Restore normal color
			end
			
			actionButton.MouseButton1Click:Connect(function()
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

local function clearContent()
	for _, child in ipairs(contentFrame:GetChildren()) do
		if child:IsA("Frame") then
			child:Destroy()
		end
	end
end

updateDisplay = function()
	clearContent()
	
	if currentTab == "Rods" then
		for _, rodId in ipairs(equipmentData.OwnedRods or {}) do
			local isEquipped = (equipmentData.EquippedRod == rodId)
			createRodCard(rodId, isEquipped)
		end
		
		-- equipped info
		local equippedRodConfig = RodShopConfig.GetRodById(equipmentData.EquippedRod)
		if equippedRodConfig then
			local rodPower = equippedRodConfig.Power or 0
			local rodLuck = equippedRodConfig.LuckBonus or FishingRodConfig.RodLuckByRarity[equippedRodConfig.Rarity] or 0
			equippedLabel.Text = string.format("🎣 Equipped Rod: %s (⚡ %d | 🍀 +%d%%)", equippedRodConfig.DisplayName, rodPower, rodLuck)
		else
			equippedLabel.Text = "🎣 No Rod Equipped"
		end
	else
		for _, floaterId in ipairs(equipmentData.OwnedFloaters or {}) do
			local isEquipped = (equipmentData.EquippedFloater == floaterId)
			createFloaterCard(floaterId, isEquipped)
		end
		
		-- equipped info
		local equippedFloaterConfig = RodShopConfig.GetFloaterById(equipmentData.EquippedFloater)
		if equippedFloaterConfig then
			local floaterLuck = equippedFloaterConfig.LuckBonus or 0
			equippedLabel.Text = string.format("🎈 Equipped Floater: %s (🍀 +%d%%)", equippedFloaterConfig.DisplayName, floaterLuck)
		else
			equippedLabel.Text = "🎈 No Floater Equipped"
		end
	end
end

local function fetchData()
	if not getOwnedItemsFunc then return end
	
	local success, data = pcall(function()
		return getOwnedItemsFunc:InvokeServer()
	end)
	
	if success and data then
		equipmentData = data
		updateDisplay()
	end
end

-- TAB SWITCHING

local function switchTab(tab)
	currentTab = tab
	
	if tab == "Rods" then
		rodsTabBtn.BackgroundColor3 = COLORS.Accent
		rodsTabBtn.TextColor3 = COLORS.Text
		floatersTabBtn.BackgroundColor3 = COLORS.Button
		floatersTabBtn.TextColor3 = COLORS.SubText
	else
		floatersTabBtn.BackgroundColor3 = COLORS.Accent
		floatersTabBtn.TextColor3 = COLORS.Text
		rodsTabBtn.BackgroundColor3 = COLORS.Button
		rodsTabBtn.TextColor3 = COLORS.SubText
	end
	
	updateDisplay()
end

rodsTabBtn.MouseButton1Click:Connect(function()
	switchTab("Rods")
end)

floatersTabBtn.MouseButton1Click:Connect(function()
	switchTab("Floaters")
end)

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
		floatingButton.Image = "rbxassetid://78045136390052"
		floatingButton.BackgroundTransparency = 1
	end
	if textLbl then textLbl.Text = "Equip" end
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
	if tab ~= "Rods" and tab ~= "Floaters" then tab = "Rods" end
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
	if gameProcessed then return end
	
	if input.KeyCode == Enum.KeyCode.G then
		togglePanel()
	end
end)

-- CHARACTER LISTENERS
-- Auto-refresh UI when character swaps tools (e.g. holding a fish)

local function setupCharacterListeners(character)
	if not character then return end
	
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

function EquipmentController:Destroy() self._trove:Destroy() end
return EquipmentController
