-- REWARDCLIENTCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local RewardClientController = Knit.CreateController({ Name = "RewardClientController", _trove = Janitor.new() })

local function runRewardLegacyUI()
local refreshRewardData, updateDailyCards

--[[
    REWARD CLIENT - Premium Daily & Time Reward UI
    Place in StarterPlayerScripts/RewardClient
    
    Features:
    - HUD button above Redeem (right side)
    - Two tabs: Daily Reward (30 days grid) & Time Reward
    - Premium hover animations, glow effects, claim particles
    - Dark theme matching existing UI style
]]

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local RunService = game:GetService("RunService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local RewardConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RewardConfig"))
local FishConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))

-- Wait for remotes
local rewardRemotes = ReplicatedStorage:WaitForChild("RewardRemotes", 15)
if not rewardRemotes then
	warn("[REWARD CLIENT] RewardRemotes not found!")
	return
end

local getRewardDataFunc = rewardRemotes:WaitForChild("GetRewardData")
local claimDailyFunc = rewardRemotes:WaitForChild("ClaimDaily")
local claimTimeFunc = rewardRemotes:WaitForChild("ClaimTime")

local COLORS = RewardConfig.Colors

-- State
local isOpen = false
local currentTab = "Daily"
local rewardData = nil
local timeUpdateConnection = nil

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

local function createGradient(c1, c2, rotation)
	local grad = Instance.new("UIGradient")
	grad.Color = ColorSequence.new(c1, c2)
	grad.Rotation = rotation or 90
	return grad
end

local function formatTime(seconds)
	seconds = math.max(0, math.floor(seconds))
	local h = math.floor(seconds / 3600)
	local m = math.floor((seconds % 3600) / 60)
	local s = seconds % 60
	if h > 0 then
		return string.format("%dh %dm %ds", h, m, s)
	elseif m > 0 then
		return string.format("%dm %ds", m, s)
	else
		return string.format("%ds", s)
	end
end

-- Try to locate a FloaterConfig module (optional - only if project defines it)
local FloaterConfig
do
	local Modules = ReplicatedStorage:FindFirstChild("Modules")
	local fc = Modules and (Modules:FindFirstChild("FloaterConfig") or Modules:FindFirstChild("Floater.config"))
	if fc then
		local ok, mod = pcall(require, fc)
		if ok then FloaterConfig = mod end
	end
end

local MONEY_ICON_ID   = "" -- Use $ text fallback
local FLOATER_ICON_ID = "rbxassetid://6022668945" -- Generic bobber icon (Roblox stock)

-- FISH MODEL VIEWPORT
local fishModelsFolder = nil -- lazy-loaded

local function getFishModelsFolder()
	if fishModelsFolder then return fishModelsFolder end
	-- Try FindFirstChild first (instant)
	fishModelsFolder = ReplicatedStorage:FindFirstChild("FishModels")
	if not fishModelsFolder then
		-- Wait up to 10s for replication
		debugPrint("[DEBUG (RewardClient) " .. tick() .. "] getFishModelsFolder: FishModels not found, waiting...")
		fishModelsFolder = ReplicatedStorage:WaitForChild("FishModels", 10)
		if fishModelsFolder then
			debugPrint("[DEBUG (RewardClient) " .. tick() .. "] getFishModelsFolder: FishModels found after wait")
		else
			debugWarn("[ERROR (RewardClient) " .. tick() .. "] getFishModelsFolder: FishModels NOT found after 10s wait!")
		end
	else
		debugPrint("[DEBUG (RewardClient) " .. tick() .. "] getFishModelsFolder: FishModels found immediately")
	end
	return fishModelsFolder
end

local function findFishModel(fishId)
	local folder = getFishModelsFolder()
	if not folder then return nil end
	for _, rarityFolder in folder:GetChildren() do
		local model = rarityFolder:FindFirstChild(fishId)
		if model then
			debugPrint("[DEBUG (RewardClient) " .. tick() .. "] findFishModel: Found '" .. fishId .. "' in " .. rarityFolder.Name)
			return model
		end
	end
	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] findFishModel: Model NOT found for '" .. tostring(fishId) .. "'")
	return nil
end

local function setupFishViewport(container, fishId)
	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] setupFishViewport: entering for fishId=" .. tostring(fishId))

	local model = findFishModel(fishId)
	if not model then
		debugPrint("[DEBUG (RewardClient) " .. tick() .. "] setupFishViewport: No model, returning false for " .. tostring(fishId))
		return false
	end

	-- Remove old viewport if any
	local oldVp = container:FindFirstChild("FishViewport")
	if oldVp then oldVp:Destroy() end

	-- Clone model safely
	local cloneOk, fishClone = pcall(function() return model:Clone() end)
	if not cloneOk or not fishClone then
		debugWarn("[ERROR (RewardClient) " .. tick() .. "] setupFishViewport: Clone failed for " .. tostring(fishId) .. ": " .. tostring(fishClone))
		return false
	end

	-- GetBoundingBox safely
	local bbOk, cf, size = pcall(function() return fishClone:GetBoundingBox() end)
	if not bbOk or not size then
		debugWarn("[ERROR (RewardClient) " .. tick() .. "] setupFishViewport: GetBoundingBox failed for " .. tostring(fishId) .. ": " .. tostring(cf))
		fishClone:Destroy()
		return false
	end

	local maxDim = math.max(size.X, size.Y, size.Z)
	if maxDim <= 0.001 then
		debugWarn("[ERROR (RewardClient) " .. tick() .. "] setupFishViewport: Model has zero/tiny bounding box for " .. tostring(fishId))
		fishClone:Destroy()
		return false
	end

	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] setupFishViewport: Creating viewport for " .. fishId .. " (maxDim=" .. string.format("%.2f", maxDim) .. ")")

	-- DON'T hide IconImg - keep it as fallback behind viewport
	-- Viewport will overlay on top with higher ZIndex

	-- Create ViewportFrame
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "FishViewport"
	viewport.Size = UDim2.new(1, 0, 1, 0)
	viewport.Position = UDim2.new(0, 0, 0, 0)
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = (container.ZIndex or 1) + 5

	-- Camera
	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Scriptable
	local dist = maxDim * 1.4
	cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, maxDim * 0.15, dist), cf.Position)
	cam.Parent = viewport
	viewport.CurrentCamera = cam

	-- Use WorldModel for modern Roblox compatibility
	local worldModel = Instance.new("WorldModel")
	worldModel.Parent = viewport
	fishClone.Parent = worldModel

	-- Light for visibility
	local ambient = Instance.new("PointLight")
	ambient.Brightness = 1.2
	ambient.Range = maxDim * 5
	ambient.Parent = cam

	viewport.Parent = container

	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] setupFishViewport: SUCCESS for " .. fishId)
	return true
end

local function getRewardImageId(rewardInfo)
	if rewardInfo.Type == "Fish" then
		local fishData = FishConfig.Fish[rewardInfo.FishId]
		local img = fishData and fishData.ImageID
		if img and img ~= "" then
			debugPrint("[DEBUG (RewardClient) " .. tick() .. "] getRewardImageId: Fish '" .. tostring(rewardInfo.FishId) .. "' has ImageID=" .. img)
			return img
		end
		local fallback = FishConfig.DefaultImageID or ""
		debugPrint("[DEBUG (RewardClient) " .. tick() .. "] getRewardImageId: Fish '" .. tostring(rewardInfo.FishId) .. "' using DefaultImageID=" .. tostring(fallback) .. " (fishData exists=" .. tostring(fishData ~= nil) .. ")")
		return fallback
	elseif rewardInfo.Type == "Rod" then
		local rodData = FishingRodConfig.Rods[rewardInfo.RodId]
		return rodData and rodData.ImageID or ""
	elseif rewardInfo.Type == "Money" then
		return MONEY_ICON_ID
	elseif rewardInfo.Type == "Floater" then
		if FloaterConfig then
			local floaters = FloaterConfig.Floaters or FloaterConfig
			local data = floaters and floaters[rewardInfo.FloaterId]
			if data and data.ImageID and data.ImageID ~= "" then
				return data.ImageID
			end
		end
		return FLOATER_ICON_ID
	end
	return ""
end

local function getRewardFallbackEmoji(rewardInfo)
	if rewardInfo.Type == "Rod" then return "🎣"
	elseif rewardInfo.Type == "Money" then return "$"
	elseif rewardInfo.Type == "Floater" then return "🎯"
	else return "🐟" end
end

local function getRarityColor(rarity)
	return RewardConfig.RarityColors[rarity] or COLORS.Text
end

-- Lighten/darken a Color3
local function tintColor(c, amount)
	amount = amount or 0
	if amount >= 0 then
		return Color3.new(
			c.R + (1 - c.R) * amount,
			c.G + (1 - c.G) * amount,
			c.B + (1 - c.B) * amount
		)
	else
		local k = 1 + amount
		return Color3.new(c.R * k, c.G * k, c.B * k)
	end
end

-- CARD BEAUTIFICATION

-- Helper: style an icon frame - transparent bg, image fills card area (like Equipment)
local function styleIconFrame(iconFrame, rarityColor)
	if not iconFrame then return end

	local iconCorner = iconFrame:FindFirstChildOfClass("UICorner")
	if iconCorner then iconCorner.CornerRadius = UDim.new(0, 8) end

	-- Transparent bg - image sits directly on the dark card (like Equipment)
	iconFrame.BackgroundTransparency = 1

	-- Image fills frame nicely
	local iconImg = iconFrame:FindFirstChild("IconImg")
	if iconImg and iconImg:IsA("ImageLabel") then
		iconImg.Size = UDim2.new(1, -4, 1, -4)
		iconImg.AnchorPoint = Vector2.new(0.5, 0.5)
		iconImg.Position = UDim2.new(0.5, 0, 0.5, 0)
		iconImg.BackgroundTransparency = 1
		iconImg.ScaleType = Enum.ScaleType.Fit
		iconImg.ZIndex = (iconFrame.ZIndex or 1) + 2
	end

	-- Emoji fallback text
	local iconTxt = iconFrame:FindFirstChild("IconTxt")
	if iconTxt then
		iconTxt.Size = UDim2.new(1, 0, 1, 0)
		iconTxt.AnchorPoint = Vector2.new(0.5, 0.5)
		iconTxt.Position = UDim2.new(0.5, 0, 0.5, 0)
		iconTxt.TextScaled = true
		iconTxt.ZIndex = (iconFrame.ZIndex or 1) + 2
	end
end

-- Daily card tile - Equipment style: dark bg, rarity stroke, image centered
local function beautifyDailyCard(card, rarityColor)
	if card:GetAttribute("Beautified") then return end
	card:SetAttribute("Beautified", true)

	-- Match Equipment card bg: dark navy
	card.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
	card.BackgroundTransparency = 0

	local corner = card:FindFirstChildOfClass("UICorner")
	if corner then corner.CornerRadius = UDim.new(0, 10) end

	-- Rarity-coloured stroke (thickness 2 like Equipment)
	local cardStroke = card:FindFirstChildOfClass("UIStroke")
	if cardStroke then
		cardStroke.Color = rarityColor
		cardStroke.Thickness = 2
		cardStroke.Transparency = 0
	end

	-- Icon frame
	local iconFrame = card:FindFirstChild("IconFrame")
	styleIconFrame(iconFrame, rarityColor)

	-- Day badge: small pill, dark bg, rarity text
	local dayBadge = card:FindFirstChild("DayBadge")
	if dayBadge then
		dayBadge.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
		local dbCorner = dayBadge:FindFirstChildOfClass("UICorner")
		if dbCorner then dbCorner.CornerRadius = UDim.new(1, 0) end
		local dbStroke = dayBadge:FindFirstChildOfClass("UIStroke")
		if not dbStroke then
			dbStroke = Instance.new("UIStroke")
			dbStroke.Parent = dayBadge
		end
		dbStroke.Color = Color3.fromRGB(50, 50, 55)
		dbStroke.Thickness = 1
		dbStroke.Transparency = 0
	end

	-- Rarity bar at bottom - thin strip
	local rarityBar = card:FindFirstChild("RarityBar")
	if rarityBar then
		rarityBar.BackgroundColor3 = rarityColor
		local rbCorner = rarityBar:FindFirstChildOfClass("UICorner")
		if rbCorner then rbCorner.CornerRadius = UDim.new(1, 0) end
	end

	-- Claim button: blue like Equipment's "Equip" button
	local claimBtn = card:FindFirstChild("ClaimBtn")
	if claimBtn then
		local cbCorner = claimBtn:FindFirstChildOfClass("UICorner")
		if cbCorner then cbCorner.CornerRadius = UDim.new(0, 6) end
	end

	-- Name label - white with no stroke (clean like Equipment)
	local nameLabel = card:FindFirstChild("NameLabel")
	if nameLabel then
		nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
end

-- Time reward row card - Equipment style (reworked: taller card, bigger icon)
local function beautifyTimeCard(card, rarityColor)
	if card:GetAttribute("Beautified") then return end
	card:SetAttribute("Beautified", true)

	-- Card: dark bg, rounded
	card.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
	card.BackgroundTransparency = 0
	card.ClipsDescendants = true

	local corner = card:FindFirstChildOfClass("UICorner")
	if not corner then
		corner = Instance.new("UICorner")
		corner.Parent = card
	end
	corner.CornerRadius = UDim.new(0, 10)

	-- Rarity stroke
	local cardStroke = card:FindFirstChildOfClass("UIStroke")
	if not cardStroke then
		cardStroke = Instance.new("UIStroke")
		cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		cardStroke.Parent = card
	end
	cardStroke.Color = rarityColor
	cardStroke.Thickness = 2
	cardStroke.Transparency = 0
end

-- Premium shimmer effect
local function addShimmerEffect(frame)
	local shimmer = Instance.new("Frame")
	shimmer.Name = "Shimmer"
	shimmer.Size = UDim2.new(0.3, 0, 1, 0)
	shimmer.Position = UDim2.new(-0.3, 0, 0, 0)
	shimmer.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
	shimmer.BackgroundTransparency = 0.85
	shimmer.BorderSizePixel = 0
	shimmer.ZIndex = 3
	shimmer.Parent = frame

	local shimmerGrad = Instance.new("UIGradient")
	shimmerGrad.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.3, 0.7),
		NumberSequenceKeypoint.new(0.5, 0.5),
		NumberSequenceKeypoint.new(0.7, 0.7),
		NumberSequenceKeypoint.new(1, 1),
	})
	shimmerGrad.Parent = shimmer

	return shimmer
end

local function playShimmer(shimmer)
	shimmer.Position = UDim2.new(-0.3, 0, 0, 0)
	TweenService:Create(shimmer, TweenInfo.new(0.8, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = UDim2.new(1.3, 0, 0, 0)
	}):Play()
end

-- Claim burst effect
local function playClaimEffect(parentFrame)
	-- Create multiple particles
	for i = 1, 8 do
		local particle = Instance.new("Frame")
		particle.Size = UDim2.new(0, 6, 0, 6)
		particle.Position = UDim2.new(0.5, 0, 0.5, 0)
		particle.AnchorPoint = Vector2.new(0.5, 0.5)
		particle.BackgroundColor3 = COLORS.AccentGold
		particle.BorderSizePixel = 0
		particle.ZIndex = 10
		particle.Parent = parentFrame
		createCorner(3).Parent = particle

		local angle = (i / 8) * math.pi * 2
		local distance = 60
		local targetX = 0.5 + math.cos(angle) * 0.5
		local targetY = 0.5 + math.sin(angle) * 0.5

		TweenService:Create(particle, TweenInfo.new(0.6, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
			Position = UDim2.new(targetX, 0, targetY, 0),
			BackgroundTransparency = 1,
			Size = UDim2.new(0, 2, 0, 2),
		}):Play()

		task.delay(0.6, function()
			particle:Destroy()
		end)
	end

	-- Flash effect
	local flash = Instance.new("Frame")
	flash.Size = UDim2.new(1, 0, 1, 0)
	flash.BackgroundColor3 = COLORS.AccentGold
	flash.BackgroundTransparency = 0.5
	flash.BorderSizePixel = 0
	flash.ZIndex = 9
	flash.Parent = parentFrame
	createCorner(10).Parent = flash

	TweenService:Create(flash, TweenInfo.new(0.4, Enum.EasingStyle.Quad), {
		BackgroundTransparency = 1
	}):Play()

	task.delay(0.4, function()
		flash:Destroy()
	end)
end

-- CREATE GUI

local screenGui = playerGui:WaitForChild("RewardGui")
screenGui.Enabled = true
local mainPanel = screenGui:WaitForChild("RewardPanel")
local header = mainPanel:WaitForChild("Header")
local closeBtn = header:WaitForChild("CloseBtn")

local tabFrame = mainPanel:WaitForChild("TabFrame")
local tabPill = tabFrame:WaitForChild("TabPill")
local dailyTabBtn = tabFrame:WaitForChild("DailyTabBtn")
local timeTabBtn = tabFrame:WaitForChild("TimeTabBtn")

local contentArea = mainPanel:WaitForChild("ContentArea")

local dailyContent = contentArea:WaitForChild("DailyContent")
local dayInfoLabel = dailyContent:WaitForChild("DayInfoLabel")
local dailyScroll = dailyContent:WaitForChild("DailyScroll")

local timeContent = contentArea:WaitForChild("TimeContent")
local timeScroll = timeContent:WaitForChild("TimeScroll")

local hudBtn = screenGui:WaitForChild("BtnReward")
local notifBadge = hudBtn:WaitForChild("NotifBadge")
local notifText = notifBadge:WaitForChild("NotifText")

local templates = screenGui:WaitForChild("Templates")
local dailyCardTemplate = templates:WaitForChild("DailyCardTemplate")
local timeCardTemplate = templates:WaitForChild("TimeCardTemplate")

-- PANEL BEAUTIFICATION (Equipment Style)
do
	-- Main panel: dark bg, rounded, with border stroke - ENLARGED to ~80% of screen
	mainPanel.Size = UDim2.new(0.75, 0, 0.82, 0)
	mainPanel.AnchorPoint = Vector2.new(0.5, 0.5)
	mainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
	mainPanel.BackgroundColor3 = Color3.fromRGB(20, 20, 23)
	local mpCorner = mainPanel:FindFirstChildOfClass("UICorner")
	if not mpCorner then
		mpCorner = Instance.new("UICorner")
		mpCorner.Parent = mainPanel
	end
	mpCorner.CornerRadius = UDim.new(0, 12)
	local mpStroke = mainPanel:FindFirstChildOfClass("UIStroke")
	if not mpStroke then
		mpStroke = Instance.new("UIStroke")
		mpStroke.Parent = mainPanel
	end
	mpStroke.Color = Color3.fromRGB(50, 50, 55)
	mpStroke.Thickness = 1.5
	mpStroke.Transparency = 0

	-- Header: dark, clean
	if header then
		header.BackgroundColor3 = Color3.fromRGB(30, 30, 33)
		local hCorner = header:FindFirstChildOfClass("UICorner")
		if hCorner then hCorner.CornerRadius = UDim.new(0, 10) end
	end

	-- Tab frame: dark bg with rounded pill shape
	if tabFrame then
		tabFrame.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
		local tfCorner = tabFrame:FindFirstChildOfClass("UICorner")
		if tfCorner then tfCorner.CornerRadius = UDim.new(0, 8) end
		-- Remove old strokes
		local tfStroke = tabFrame:FindFirstChildOfClass("UIStroke")
		if tfStroke then tfStroke:Destroy() end
	end

	-- Tab pill: blue accent (like Equipment active tab)
	if tabPill then
		tabPill.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
		local tpCorner = tabPill:FindFirstChildOfClass("UICorner")
		if tpCorner then tpCorner.CornerRadius = UDim.new(0, 6) end
		-- Remove any gradient from pill (solid blue)
		local oldGrad = tabPill:FindFirstChild("PillGradient")
		if oldGrad then oldGrad:Destroy() end
		local anyGrad = tabPill:FindFirstChildOfClass("UIGradient")
		if anyGrad then anyGrad:Destroy() end
	end

	-- Tab button text colors (active = white, inactive = SubText gray)
	if dailyTabBtn then
		dailyTabBtn.BackgroundTransparency = 1
		dailyTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
	if timeTabBtn then
		timeTabBtn.BackgroundTransparency = 1
		timeTabBtn.TextColor3 = Color3.fromRGB(180, 180, 185)
	end

	-- Scroll frames: thin scrollbar, border-less
	for _, sc in ipairs({dailyScroll, timeScroll}) do
		if sc and sc:IsA("ScrollingFrame") then
			sc.BackgroundColor3 = Color3.fromRGB(20, 20, 23)
			sc.BackgroundTransparency = 1
			sc.ScrollBarThickness = 4
			sc.ScrollBarImageColor3 = Color3.fromRGB(70, 130, 255)
			sc.ScrollBarImageTransparency = 0.4
			sc.BorderSizePixel = 0
		end
	end

	-- Ensure TimeScroll has a 3-column grid layout (like reference image)
	if timeScroll then
		-- Remove any old layout
		for _, child in timeScroll:GetChildren() do
			if child:IsA("UIListLayout") or child:IsA("UIGridLayout") then
				child:Destroy()
			end
		end

		local gridLayout = Instance.new("UIGridLayout")
		gridLayout.CellSize = UDim2.new(0.32, 0, 0, 180)
		gridLayout.CellPadding = UDim2.new(0.02, 0, 0, 10)
		gridLayout.FillDirection = Enum.FillDirection.Horizontal
		gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
		gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
		gridLayout.FillDirectionMaxCells = 3
		gridLayout.Parent = timeScroll

		-- Padding inside scroll
		local oldPad = timeScroll:FindFirstChildOfClass("UIPadding")
		if not oldPad then
			local pad = Instance.new("UIPadding")
			pad.PaddingTop = UDim.new(0, 8)
			pad.PaddingBottom = UDim.new(0, 8)
			pad.PaddingLeft = UDim.new(0, 8)
			pad.PaddingRight = UDim.new(0, 8)
			pad.Parent = timeScroll
		end

		-- Auto canvas size
		timeScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	end

	-- Content area: transparent to show panel bg
	if contentArea then
		contentArea.BackgroundTransparency = 1
	end
	if dailyContent then
		dailyContent.BackgroundTransparency = 1
	end
	if timeContent then
		timeContent.BackgroundTransparency = 1
	end

	-- Day info label: white, clean
	if dayInfoLabel then
		dayInfoLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	end

	-- Close button: red like Equipment (237, 66, 69)
	if closeBtn then
		closeBtn.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
		local cbCorner = closeBtn:FindFirstChildOfClass("UICorner")
		if cbCorner then cbCorner.CornerRadius = UDim.new(0, 6) end
		-- Remove any gradient on close btn
		local cg = closeBtn:FindFirstChild("CloseGradient")
		if cg then cg:Destroy() end
		local ag = closeBtn:FindFirstChildOfClass("UIGradient")
		if ag then ag:Destroy() end

		closeBtn.MouseEnter:Connect(function()
			TweenService:Create(closeBtn, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(200, 50, 55)
			}):Play()
		end)
		closeBtn.MouseLeave:Connect(function()
			TweenService:Create(closeBtn, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(237, 66, 69)
			}):Play()
		end)
	end
end

-- CREATE DAILY REWARD CARDS

-- Ensure dailyScroll has a proper 5-column grid layout
do
	for _, child in dailyScroll:GetChildren() do
		if child:IsA("UIGridLayout") or child:IsA("UIListLayout") then child:Destroy() end
	end
	local gridLayout = Instance.new("UIGridLayout")
	gridLayout.CellSize = UDim2.new(0, 150, 0, 185)
	gridLayout.CellPadding = UDim2.new(0, 8, 0, 8)
	gridLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	gridLayout.SortOrder = Enum.SortOrder.LayoutOrder
	gridLayout.Parent = dailyScroll

	local pad = dailyScroll:FindFirstChildOfClass("UIPadding")
	if not pad then
		pad = Instance.new("UIPadding")
		pad.Parent = dailyScroll
	end
	pad.PaddingTop = UDim.new(0, 8)
	pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8)
	pad.PaddingRight = UDim.new(0, 8)
	dailyScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
end

local dailyCards = {}

local function createDailyCard(day)
	local rewardInfo = RewardConfig.DailyRewards[day]
	if not rewardInfo then return end

	local rarityColor = getRarityColor(rewardInfo.Rarity)

	-- ---- Card root (Equipment card style) ----
	local card = Instance.new("Frame")
	card.Name = "Day_" .. day
	card.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.LayoutOrder = day
	card.Parent = dailyScroll

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 10)
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.Name = "CardStroke"
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Color = rarityColor
	cardStroke.Thickness = 2
	cardStroke.Parent = card

	-- ---- Day badge (top-left pill, like Equipment's "BASIC" rarity pill) ----
	local dayBadge = Instance.new("Frame")
	dayBadge.Name = "DayBadge"
	dayBadge.Size = UDim2.new(0, 32, 0, 18)
	dayBadge.Position = UDim2.new(0, 8, 0, 8)
	dayBadge.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
	dayBadge.BorderSizePixel = 0
	dayBadge.ZIndex = 4
	dayBadge.Parent = card
	local dbCorner = Instance.new("UICorner")
	dbCorner.CornerRadius = UDim.new(1, 0)
	dbCorner.Parent = dayBadge

	local dayLabel = Instance.new("TextLabel")
	dayLabel.Name = "DayLabel"
	dayLabel.Size = UDim2.new(1, 0, 1, 0)
	dayLabel.BackgroundTransparency = 1
	dayLabel.Font = Enum.Font.GothamBold
	dayLabel.TextSize = 11
	dayLabel.TextColor3 = Color3.fromRGB(180, 180, 185)
	dayLabel.Text = "D" .. day
	dayLabel.ZIndex = 5
	dayLabel.Parent = dayBadge

	-- ---- Image container (centered, like Equipment's ImageContainer) ----
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "IconFrame"
	iconFrame.Size = UDim2.new(0, 90, 0, 90)
	iconFrame.Position = UDim2.new(0.5, 0, 0, 14)
	iconFrame.AnchorPoint = Vector2.new(0.5, 0)
	iconFrame.BackgroundTransparency = 1
	iconFrame.BorderSizePixel = 0
	iconFrame.ZIndex = 2
	iconFrame.Parent = card

	-- Icon image (fallback flat image)
	local iconImg = Instance.new("ImageLabel")
	iconImg.Name = "IconImg"
	iconImg.Size = UDim2.new(1, 0, 1, 0)
	iconImg.Position = UDim2.new(0.5, 0, 0.5, 0)
	iconImg.AnchorPoint = Vector2.new(0.5, 0.5)
	iconImg.BackgroundTransparency = 1
	iconImg.ScaleType = Enum.ScaleType.Fit
	iconImg.ZIndex = 3
	iconImg.Parent = iconFrame

	-- Emoji/text fallback
	local iconTxt = Instance.new("TextLabel")
	iconTxt.Name = "IconTxt"
	iconTxt.Size = UDim2.new(1, 0, 1, 0)
	iconTxt.Position = UDim2.new(0.5, 0, 0.5, 0)
	iconTxt.AnchorPoint = Vector2.new(0.5, 0.5)
	iconTxt.BackgroundTransparency = 1
	iconTxt.TextScaled = true
	iconTxt.Font = Enum.Font.GothamBold
	iconTxt.Text = ""
	iconTxt.ZIndex = 3
	iconTxt.Parent = iconFrame

	-- ---- Name label (below icon, like Equipment NameLabel) ----
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, -12, 0, 18)
	nameLabel.Position = UDim2.new(0.5, 0, 0, 108)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamSemibold
	nameLabel.TextSize = 12
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
	nameLabel.Text = RewardConfig.GetRewardDescription(rewardInfo)
	nameLabel.ZIndex = 2
	nameLabel.Parent = card

	-- ---- Rarity label (like Equipment RarityLabel) ----
	local rarityLabel = Instance.new("TextLabel")
	rarityLabel.Name = "RarityLabel"
	rarityLabel.Size = UDim2.new(1, -12, 0, 15)
	rarityLabel.Position = UDim2.new(0.5, 0, 0, 128)
	rarityLabel.AnchorPoint = Vector2.new(0.5, 0)
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.Font = Enum.Font.GothamBold
	rarityLabel.TextSize = 11
	rarityLabel.TextColor3 = rarityColor
	rarityLabel.Text = (rewardInfo.Rarity or "Common"):upper()
	rarityLabel.ZIndex = 2
	rarityLabel.Parent = card

	-- ---- Claim button at bottom (like Equipment ActionButton) ----
	local claimBtn = Instance.new("TextButton")
	claimBtn.Name = "ClaimBtn"
	claimBtn.Size = UDim2.new(1, -16, 0, 26)
	claimBtn.Position = UDim2.new(0.5, 0, 1, -10)
	claimBtn.AnchorPoint = Vector2.new(0.5, 1)
	claimBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
	claimBtn.BorderSizePixel = 0
	claimBtn.Font = Enum.Font.GothamBold
	claimBtn.TextSize = 12
	claimBtn.Text = "CLAIM"
	claimBtn.TextColor3 = Color3.fromRGB(120, 120, 125)
	claimBtn.Visible = false
	claimBtn.ZIndex = 4
	claimBtn.AutoButtonColor = false
	claimBtn.Parent = card

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = claimBtn

	-- ---- Claimed overlay (semi-transparent green, like Equipment EquippedBadge) ----
	local claimedOverlay = Instance.new("Frame")
	claimedOverlay.Name = "ClaimedOverlay"
	claimedOverlay.Size = UDim2.new(1, 0, 1, 0)
	claimedOverlay.BackgroundColor3 = Color3.fromRGB(67, 181, 129)
	claimedOverlay.BackgroundTransparency = 1
	claimedOverlay.BorderSizePixel = 0
	claimedOverlay.Visible = false
	claimedOverlay.ZIndex = 6
	claimedOverlay.Parent = card
	local ocCorner = Instance.new("UICorner")
	ocCorner.CornerRadius = UDim.new(0, 10)
	ocCorner.Parent = claimedOverlay

	local checkLabel = Instance.new("TextLabel")
	checkLabel.Size = UDim2.new(1, 0, 1, 0)
	checkLabel.BackgroundTransparency = 1
	checkLabel.Font = Enum.Font.GothamBold
	checkLabel.TextSize = 28
	checkLabel.Text = "✓"
	checkLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	checkLabel.ZIndex = 7
	checkLabel.Parent = claimedOverlay

	-- ---- Set icon ----
	local imageId = getRewardImageId(rewardInfo)
	if imageId and imageId ~= "" and imageId ~= "123" then
		iconImg.Image = imageId
		iconImg.ImageColor3 = Color3.fromRGB(255, 255, 255)
		iconImg.ImageTransparency = 0
		iconImg.Visible = true
		iconTxt.Text = ""
	else
		iconImg.Image = ""
		iconTxt.Text = getRewardFallbackEmoji(rewardInfo)
	end

	if rewardInfo.Type == "Fish" then
		setupFishViewport(iconFrame, rewardInfo.FishId)
	end

	-- ---- Hover effects ----
	card.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(card, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(35, 35, 40)
			}):Play()
			TweenService:Create(cardStroke, TweenInfo.new(0.15), {
				Thickness = 3
			}):Play()
		end
	end)
	card.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(card, TweenInfo.new(0.15), {
				BackgroundColor3 = card:GetAttribute("CurrentBg") or Color3.fromRGB(25, 25, 28)
			}):Play()
			TweenService:Create(cardStroke, TweenInfo.new(0.15), {
				Thickness = 2
			}):Play()
		end
	end)

	-- ---- Claim button hover ----
	claimBtn.MouseEnter:Connect(function()
		if claimBtn.Text == "CLAIM" then
			TweenService:Create(claimBtn, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(90, 150, 255)
			}):Play()
		end
	end)
	claimBtn.MouseLeave:Connect(function()
		if claimBtn.Text == "CLAIM" then
			TweenService:Create(claimBtn, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(70, 130, 255)
			}):Play()
		end
	end)

	-- ---- Click to claim ----
	claimBtn.MouseButton1Click:Connect(function()
		if claimBtn.Text ~= "CLAIM" then return end
		if not rewardData then return end
		if not rewardData.CanClaimDaily then return end
		if rewardData.CurrentDay ~= day then return end
		if table.find(rewardData.DailyClaimedDays, day) then return end

		playClaimEffect(card)
		local result = claimDailyFunc:InvokeServer()
		if result and result.Success then
			table.insert(rewardData.DailyClaimedDays, day)
			rewardData.CanClaimDaily = false
			claimedOverlay.BackgroundTransparency = 0.5
			claimedOverlay.Visible = true
			updateDailyCards()
		end
	end)

	dailyCards[day] = {
		Card = card,
		CardStroke = cardStroke,
		DayLabel = dayLabel,
		DayBadge = dayBadge,
		NameLabel = nameLabel,
		RarityLabel = rarityLabel,
		ClaimedOverlay = claimedOverlay,
		ClaimBtn = claimBtn,
		IconFrame = iconFrame,
	}
end

-- Create all 30 daily cards
for day = 1, 30 do
	createDailyCard(day)
end

-- CREATE TIME REWARD CARDS

local timeCards = {}

-- Time progress label (bottom of time content)
local timeProgressLabel = Instance.new("TextLabel")
timeProgressLabel.Name = "TimeProgressLabel"
timeProgressLabel.Size = UDim2.new(1, 0, 0, 28)
timeProgressLabel.Position = UDim2.new(0, 0, 1, -28)
timeProgressLabel.AnchorPoint = Vector2.new(0, 0)
timeProgressLabel.BackgroundTransparency = 1
timeProgressLabel.Font = Enum.Font.GothamSemibold
timeProgressLabel.TextSize = 13
timeProgressLabel.TextColor3 = Color3.fromRGB(180, 180, 185)
timeProgressLabel.Text = "Claim all rewards for a daily bonus!"
timeProgressLabel.ZIndex = 5
timeProgressLabel.Parent = timeContent

local function createTimeCard(index, timeRewardInfo)
	local rewardInfo = timeRewardInfo.Reward
	local rarityColor = getRarityColor(rewardInfo.Rarity)

	-- Build a tall grid card (like reference image)
	local card = Instance.new("Frame")
	card.Name = "TimeReward_" .. index
	card.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
	card.BorderSizePixel = 0
	card.LayoutOrder = index
	card.ClipsDescendants = true
	card.Parent = timeScroll

	local cardCorner = Instance.new("UICorner")
	cardCorner.CornerRadius = UDim.new(0, 10)
	cardCorner.Parent = card

	local cardStroke = Instance.new("UIStroke")
	cardStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	cardStroke.Color = Color3.fromRGB(50, 50, 55)
	cardStroke.Thickness = 2
	cardStroke.Parent = card

	-- Corner diamond decorations (like reference)
	for _, pos in ipairs({
		{UDim2.new(0.5, 0, 0, 2), "Top"},
		{UDim2.new(0.5, 0, 1, -2), "Bottom"},
	}) do
		local diamond = Instance.new("TextLabel")
		diamond.Name = "Diamond" .. pos[2]
		diamond.Size = UDim2.new(0, 12, 0, 12)
		diamond.Position = pos[1]
		diamond.AnchorPoint = Vector2.new(0.5, 0.5)
		diamond.BackgroundTransparency = 1
		diamond.Text = "◆"
		diamond.TextColor3 = rarityColor
		diamond.TextSize = 10
		diamond.Font = Enum.Font.GothamBold
		diamond.ZIndex = 4
		diamond.Parent = card
	end

	-- Icon container (centered at top, 70x70)
	local iconFrame = Instance.new("Frame")
	iconFrame.Name = "IconFrame"
	iconFrame.Size = UDim2.new(0, 70, 0, 70)
	iconFrame.Position = UDim2.new(0.5, 0, 0, 16)
	iconFrame.AnchorPoint = Vector2.new(0.5, 0)
	iconFrame.BackgroundTransparency = 1
	iconFrame.BorderSizePixel = 0
	iconFrame.ZIndex = 2
	iconFrame.Parent = card

	-- Icon image (fallback)
	local iconImg = Instance.new("ImageLabel")
	iconImg.Name = "IconImg"
	iconImg.Size = UDim2.new(1, -4, 1, -4)
	iconImg.Position = UDim2.new(0.5, 0, 0.5, 0)
	iconImg.AnchorPoint = Vector2.new(0.5, 0.5)
	iconImg.BackgroundTransparency = 1
	iconImg.ScaleType = Enum.ScaleType.Fit
	iconImg.ZIndex = 3
	iconImg.Parent = iconFrame

	-- Icon emoji fallback
	local iconTxt = Instance.new("TextLabel")
	iconTxt.Name = "IconTxt"
	iconTxt.Size = UDim2.new(1, 0, 1, 0)
	iconTxt.Position = UDim2.new(0.5, 0, 0.5, 0)
	iconTxt.AnchorPoint = Vector2.new(0.5, 0.5)
	iconTxt.BackgroundTransparency = 1
	iconTxt.TextScaled = true
	iconTxt.Font = Enum.Font.GothamBold
	iconTxt.Text = ""
	iconTxt.ZIndex = 3
	iconTxt.Parent = iconFrame

	-- Reward description (e.g. "3x Squid") - below icon
	local rewardDescLabel = Instance.new("TextLabel")
	rewardDescLabel.Name = "RewardDescLabel"
	rewardDescLabel.Size = UDim2.new(1, -12, 0, 18)
	rewardDescLabel.Position = UDim2.new(0.5, 0, 0, 90)
	rewardDescLabel.AnchorPoint = Vector2.new(0.5, 0)
	rewardDescLabel.BackgroundTransparency = 1
	rewardDescLabel.Font = Enum.Font.GothamSemibold
	rewardDescLabel.TextSize = 12
	rewardDescLabel.TextColor3 = rarityColor
	rewardDescLabel.TextTruncate = Enum.TextTruncate.AtEnd
	rewardDescLabel.Text = RewardConfig.GetRewardDescription(rewardInfo)
	rewardDescLabel.ZIndex = 2
	rewardDescLabel.Parent = card

	-- Time name label (e.g. "15 MENIT") - big, centered
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, -8, 0, 22)
	nameLabel.Position = UDim2.new(0.5, 0, 0, 110)
	nameLabel.AnchorPoint = Vector2.new(0.5, 0)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBold
	nameLabel.TextSize = 16
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
	nameLabel.Text = string.upper(timeRewardInfo.Name)
	nameLabel.ZIndex = 2
	nameLabel.Parent = card

	-- Timer label (below time name, small)
	local timerLabel = Instance.new("TextLabel")
	timerLabel.Name = "TimerLabel"
	timerLabel.Size = UDim2.new(1, -8, 0, 14)
	timerLabel.Position = UDim2.new(0.5, 0, 0, 132)
	timerLabel.AnchorPoint = Vector2.new(0.5, 0)
	timerLabel.BackgroundTransparency = 1
	timerLabel.Font = Enum.Font.Gotham
	timerLabel.TextSize = 11
	timerLabel.TextColor3 = Color3.fromRGB(180, 180, 185)
	timerLabel.Text = "⏳ --:--"
	timerLabel.ZIndex = 2
	timerLabel.Parent = card

	-- Claim button at bottom
	local claimBtn = Instance.new("TextButton")
	claimBtn.Name = "ClaimBtn"
	claimBtn.Size = UDim2.new(1, -20, 0, 28)
	claimBtn.Position = UDim2.new(0.5, 0, 1, -12)
	claimBtn.AnchorPoint = Vector2.new(0.5, 1)
	claimBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
	claimBtn.BorderSizePixel = 0
	claimBtn.Font = Enum.Font.GothamBold
	claimBtn.TextSize = 12
	claimBtn.Text = "WAITING..."
	claimBtn.TextColor3 = Color3.fromRGB(120, 120, 125)
	claimBtn.ZIndex = 3
	claimBtn.AutoButtonColor = false
	claimBtn.Parent = card

	local btnCorner = Instance.new("UICorner")
	btnCorner.CornerRadius = UDim.new(0, 6)
	btnCorner.Parent = claimBtn

	-- Set icon image
	local imageId = getRewardImageId(rewardInfo)
	if imageId and imageId ~= "" then
		iconImg.Image = imageId
		iconImg.ImageColor3 = Color3.fromRGB(255, 255, 255)
		iconImg.ImageTransparency = 0
		iconImg.Visible = true
		iconTxt.Text = ""
	else
		iconImg.Image = ""
		iconTxt.Text = getRewardFallbackEmoji(rewardInfo)
	end

	-- Try ViewportFrame overlay for fish (3D model)
	if rewardInfo.Type == "Fish" then
		setupFishViewport(iconFrame, rewardInfo.FishId)
	end

	-- Hover effects
	card.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(card, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(38, 38, 44)
			}):Play()
			TweenService:Create(cardStroke, TweenInfo.new(0.15), {
				Thickness = 3
			}):Play()
		end
	end)

	card.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			TweenService:Create(card, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(28, 28, 32)
			}):Play()
			TweenService:Create(cardStroke, TweenInfo.new(0.15), {
				Thickness = 2
			}):Play()
		end
	end)

	-- Claim handler
	claimBtn.MouseButton1Click:Connect(function()
		if claimBtn.Text ~= "CLAIM" then return end

		playClaimEffect(card)

		local result = claimTimeFunc:InvokeServer(index)
		if result and result.Success then
			claimBtn.Text = "CLAIMED ✓"
			claimBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
			claimBtn.TextColor3 = Color3.fromRGB(67, 181, 129)

			task.spawn(function()
				task.wait(0.5)
				refreshRewardData()
			end)
		end
	end)

	-- Claim button hover
	claimBtn.MouseEnter:Connect(function()
		if claimBtn.Text == "CLAIM" then
			TweenService:Create(claimBtn, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(90, 150, 255),
			}):Play()
		end
	end)

	claimBtn.MouseLeave:Connect(function()
		if claimBtn.Text == "CLAIM" then
			TweenService:Create(claimBtn, TweenInfo.new(0.15), {
				BackgroundColor3 = Color3.fromRGB(70, 130, 255),
			}):Play()
		end
	end)

	timeCards[index] = {
		Card = card,
		CardStroke = cardStroke,
		ClaimBtn = claimBtn,
		TimerLabel = timerLabel,
		IconFrame = iconFrame,
		RarityColor = rarityColor,
	}
end

-- Create all time cards
for i, timeReward in ipairs(RewardConfig.TimeRewards) do
	createTimeCard(i, timeReward)
end

-- FUNCTIONS

updateDailyCards = function()
	if not rewardData then return end

	local currentDay = rewardData.CurrentDay or 1
	local claimedDays = rewardData.DailyClaimedDays or {}
	local canClaim = rewardData.CanClaimDaily

	dayInfoLabel.Text = string.format("📅 Day %d of 30", currentDay)

	for day = 1, 30 do
		local cardData = dailyCards[day]
		if not cardData then continue end

		local isClaimed = table.find(claimedDays, day) ~= nil
		local isToday = (day == currentDay)

		if isClaimed then
			-- Claimed: green overlay with checkmark
			cardData.Card:SetAttribute("CurrentBg", Color3.fromRGB(22, 22, 25))
			cardData.Card.BackgroundColor3 = Color3.fromRGB(22, 22, 25)
			cardData.CardStroke.Color = Color3.fromRGB(67, 181, 129)
			cardData.ClaimedOverlay.Visible = true
			cardData.ClaimedOverlay.BackgroundTransparency = 0.5
			cardData.DayLabel.TextColor3 = Color3.fromRGB(67, 181, 129)
			cardData.ClaimBtn.Visible = false
		elseif isToday and canClaim then
			-- Today - ready to claim: blue accent like Equipment "Equip"
			cardData.Card:SetAttribute("CurrentBg", Color3.fromRGB(25, 25, 28))
			cardData.Card.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
			cardData.ClaimedOverlay.Visible = false
			cardData.DayLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
			cardData.DayBadge.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
			cardData.ClaimBtn.Visible = true
			cardData.ClaimBtn.Text = "CLAIM"
			cardData.ClaimBtn.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
			cardData.ClaimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			cardData.CardStroke.Color = Color3.fromRGB(70, 130, 255)

			-- Pulse glow for today's card
			task.spawn(function()
				while cardData.Card and cardData.Card.Parent do
					if cardData.Card:GetAttribute("CurrentBg") ~= Color3.fromRGB(25, 25, 28) then break end
					TweenService:Create(cardData.CardStroke, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
						Thickness = 3
					}):Play()
					task.wait(0.8)
					TweenService:Create(cardData.CardStroke, TweenInfo.new(0.8, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {
						Thickness = 2
					}):Play()
					task.wait(0.8)
				end
			end)
		elseif isToday and not canClaim then
			-- Today but already claimed this session
			cardData.Card:SetAttribute("CurrentBg", Color3.fromRGB(22, 22, 25))
			cardData.Card.BackgroundColor3 = Color3.fromRGB(22, 22, 25)
			cardData.CardStroke.Color = Color3.fromRGB(67, 181, 129)
			cardData.ClaimedOverlay.Visible = true
			cardData.ClaimedOverlay.BackgroundTransparency = 0.5
			cardData.DayLabel.TextColor3 = Color3.fromRGB(67, 181, 129)
			cardData.ClaimBtn.Visible = false
		else
			-- Locked / future
			cardData.Card:SetAttribute("CurrentBg", Color3.fromRGB(25, 25, 28))
			cardData.Card.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
			cardData.ClaimedOverlay.Visible = false
			cardData.DayLabel.TextColor3 = Color3.fromRGB(130, 130, 135)
			cardData.DayBadge.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
			cardData.ClaimBtn.Visible = false
			cardData.CardStroke.Color = getRarityColor(RewardConfig.DailyRewards[day] and RewardConfig.DailyRewards[day].Rarity or "Common")
		end
	end
end

local function updateTimeCards()
	if not rewardData then return end

	local timeStatus = rewardData.TimeRewardStatus or {}
	local claimedCount = 0
	local totalCount = #timeStatus

	for i, status in ipairs(timeStatus) do
		local cardData = timeCards[i]
		if not cardData then continue end

		if status.Claimed then
			-- Already claimed
			claimedCount = claimedCount + 1
			cardData.ClaimBtn.Text = "CLAIMED ✓"
			cardData.ClaimBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
			cardData.ClaimBtn.TextColor3 = Color3.fromRGB(67, 181, 129)
			cardData.TimerLabel.Text = "Claimed!"
			cardData.TimerLabel.TextColor3 = Color3.fromRGB(67, 181, 129)
			cardData.CardStroke.Color = Color3.fromRGB(50, 50, 55)
			cardData.Card.BackgroundColor3 = Color3.fromRGB(22, 22, 25)
		elseif status.CanClaim then
			-- Ready to claim - highlight with rarity border glow
			claimedCount = claimedCount + 1
			cardData.ClaimBtn.Text = "CLAIM"
			cardData.ClaimBtn.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
			cardData.ClaimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
			cardData.TimerLabel.Text = ""
			cardData.CardStroke.Color = cardData.RarityColor
			cardData.CardStroke.Thickness = 2
			cardData.Card.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
		else
			-- Locked - waiting
			cardData.ClaimBtn.Text = "WAITING..."
			cardData.ClaimBtn.BackgroundColor3 = Color3.fromRGB(35, 35, 38)
			cardData.ClaimBtn.TextColor3 = Color3.fromRGB(120, 120, 125)
			cardData.TimerLabel.Text = "⏳ " .. formatTime(status.RemainingSeconds)
			cardData.TimerLabel.TextColor3 = Color3.fromRGB(180, 180, 185)
			cardData.CardStroke.Color = Color3.fromRGB(50, 50, 55)
			cardData.Card.BackgroundColor3 = Color3.fromRGB(28, 28, 32)
		end
	end

	-- progress label
	timeProgressLabel.Text = string.format("Claim all rewards for a daily bonus! (%d/%d)", claimedCount, totalCount)
end

refreshRewardData = function()
	task.spawn(function()
		local success, data = pcall(function()
			return getRewardDataFunc:InvokeServer()
		end)

		if success and data then
			rewardData = data
			updateDailyCards()
			updateTimeCards()

			print("[REWARD CLIENT] Data refreshed")
		else
			warn("[REWARD CLIENT] Failed to get reward data")
		end
	end)
end

-- Time reward live updating (countdown)
local function startTimeUpdater()
	if timeUpdateConnection then
		timeUpdateConnection:Disconnect()
	end

	timeUpdateConnection = RunService.Heartbeat:Connect(function(dt)
		if not isOpen or not rewardData or currentTab ~= "Time" then return end

		local timeStatus = rewardData.TimeRewardStatus or {}
		for i, status in ipairs(timeStatus) do
			if not status.CanClaim and status.RemainingSeconds > 0 then
				status.RemainingSeconds = status.RemainingSeconds - dt
				if status.RemainingSeconds <= 0 then
					status.CanClaim = true
					status.RemainingSeconds = 0
				end

				local cardData = timeCards[i]
				if cardData then
					if status.CanClaim then
						cardData.ClaimBtn.Text = "CLAIM"
						cardData.ClaimBtn.BackgroundColor3 = Color3.fromRGB(70, 130, 255)
						cardData.ClaimBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
						cardData.TimerLabel.Text = ""
						cardData.CardStroke.Color = cardData.RarityColor
					else
						cardData.TimerLabel.Text = "⏳ " .. formatTime(status.RemainingSeconds)
					end
				end
			end
		end
	end)
end

-- TAB SWITCHING

local function switchTab(tab)
	currentTab = tab

	if tab == "Daily" then
		dailyContent.Visible = true
		timeContent.Visible = false

		TweenService:Create(tabPill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Position = UDim2.new(0, 3, 0, 3)
		}):Play()

		-- Equipment style: active = white text, inactive = gray (180,180,185)
		dailyTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		timeTabBtn.TextColor3 = Color3.fromRGB(180, 180, 185)
	else
		dailyContent.Visible = false
		timeContent.Visible = true

		TweenService:Create(tabPill, TweenInfo.new(0.25, Enum.EasingStyle.Quad), {
			Position = UDim2.new(0.5, 1, 0, 3)
		}):Play()

		dailyTabBtn.TextColor3 = Color3.fromRGB(180, 180, 185)
		timeTabBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
	end
end

dailyTabBtn.MouseButton1Click:Connect(function()
	switchTab("Daily")
end)

timeTabBtn.MouseButton1Click:Connect(function()
	switchTab("Time")
end)

-- SHOW / HIDE PANEL

local function showPanel()
	mainPanel.Visible = true
	mainPanel.Position = UDim2.new(0.5, 0, 1.5, 0)
	isOpen = true

	refreshRewardData()
	startTimeUpdater()

	task.wait()

	TweenService:Create(mainPanel, TweenInfo.new(RewardConfig.AnimationDuration, Enum.EasingStyle.Back), {
		Position = UDim2.new(0.5, 0, 0.5, 0)
	}):Play()
end

local function hidePanel()
	isOpen = false

	local slideDown = TweenService:Create(mainPanel, TweenInfo.new(RewardConfig.AnimationDuration, Enum.EasingStyle.Quad), {
		Position = UDim2.new(0.5, 0, 1.5, 0)
	})

	slideDown:Play()
	slideDown.Completed:Connect(function()
		mainPanel.Visible = false
	end)
end

closeBtn.MouseButton1Click:Connect(function()
	hidePanel()
end)

-- HUD BUTTON (Above Redeem)

local hudGui = playerGui:WaitForChild("HUD", 10)
local rightFrame = hudGui and hudGui:FindFirstChild("Right")
local buttonTemplate = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")

local floatingButton = nil

if buttonTemplate then
	-- Clone the template
	local buttonContainer = buttonTemplate:Clone()
	buttonContainer.Name = "RewardButton"
	buttonContainer.Visible = false -- hidden temporarily
	buttonContainer.LayoutOrder = 0 -- ABOVE Redeem (which is 1)
	buttonContainer.BackgroundTransparency = 1
	buttonContainer.Parent = rightFrame

	-- Get references
	floatingButton = buttonContainer:FindFirstChild("ImageButton")
	local buttonText = buttonContainer:FindFirstChild("TextLabel")

	-- Set button properties
	if floatingButton then
		floatingButton.Image = "rbxassetid://136899792221594" -- Gift/reward icon
		floatingButton.BackgroundTransparency = 1
	end

	if buttonText then
		buttonText.Text = "Reward"
	end

	print("[REWARD] Using HUD template button (Right, above Redeem)")
else
	-- Fallback: Create button manually
	warn("[REWARD] HUD template not found, creating button manually")

	floatingButton = Instance.new("ImageButton")
	floatingButton.Name = "RewardButton"
	floatingButton.Size = UDim2.new(0.1, 0, 0.1, 0)
	floatingButton.Position = UDim2.new(0.99, 0, 0.35, 0)
	floatingButton.AnchorPoint = Vector2.new(1, 0)
	floatingButton.BackgroundTransparency = 1
	floatingButton.BorderSizePixel = 0
	floatingButton.Image = "rbxassetid://136899792221594"
	floatingButton.ScaleType = Enum.ScaleType.Fit
	floatingButton.Visible = false -- hidden temporarily
	floatingButton.Parent = screenGui

	local buttonText = Instance.new("TextLabel")
	buttonText.Size = UDim2.new(1, 0, 0.3, 0)
	buttonText.Position = UDim2.new(0, 0, 1, 2)
	buttonText.BackgroundTransparency = 1
	buttonText.Font = Enum.Font.GothamBold
	buttonText.Text = "Reward"
	buttonText.TextColor3 = Color3.fromRGB(255, 255, 255)
	buttonText.TextScaled = true
	buttonText.Parent = floatingButton
end

-- Toggle panel on click
if floatingButton then
	floatingButton.MouseButton1Click:Connect(function()
		if isOpen then
			hidePanel()
		else
			showPanel()
		end
	end)
end

-- INITIALIZATION

-- Preload data when player joins
task.spawn(function()
	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] Init: Waiting 3s before refreshRewardData...")
	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] Init: FishConfig.DefaultImageID=" .. tostring(FishConfig.DefaultImageID))
	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] Init: FishModels folder=" .. tostring(getFishModelsFolder()))
	task.wait(3) -- Wait for server to be ready
	refreshRewardData()
	debugPrint("[DEBUG (RewardClient) " .. tick() .. "] Init: refreshRewardData completed")
end)

print("[REWARD CLIENT] System loaded (Premium UI with ViewportFrame fish icons)")
end

function RewardClientController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[RewardClientController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function RewardClientController:KnitStart()
    startUiBlock("RewardLegacy", runRewardLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[REWARDCLIENTCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function RewardClientController:Destroy() self._trove:Destroy() end
return RewardClientController
