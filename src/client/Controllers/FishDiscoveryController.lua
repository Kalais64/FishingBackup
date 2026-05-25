-- FISH DISCOVERY CONTROLLER
-- Replaces: NewFishDiscoveryUi.client.lua
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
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

local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishCaughtEvent = RS:WaitForChild("FishCaughtEvent")
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Colors = {
	Background=Color3.fromRGB(18,18,22), CardBg=Color3.fromRGB(28,28,35), Success=Color3.fromRGB(67,181,129),
	TextPrimary=Color3.fromRGB(255,255,255), TextSecondary=Color3.fromRGB(163,166,183),
	Common=Color3.fromRGB(163,166,183), Uncommon=Color3.fromRGB(67,181,129), Rare=Color3.fromRGB(88,166,255),
	Epic=Color3.fromRGB(163,108,229), Legendary=Color3.fromRGB(255,193,7),
}

local FishDiscoveryController = Knit.CreateController({ Name = "FishDiscoveryController", _trove = Janitor.new() })

local function setupViewportModel(viewport, fishID)
	local FMF = (RS:FindFirstChild("ActiveSpawns") and RS.ActiveSpawns:FindFirstChild("FishModels"))
		or RS:FindFirstChild("FishModels")
		or (RS:FindFirstChild("Models") and RS.Models:FindFirstChild("Fish"))
	if not FMF then return false end
	
	local function findFish(folder, fid)
		if not folder then return nil end
		local d = folder:FindFirstChild(fid); if d then return d end
		for _, sub in ipairs(folder:GetChildren()) do 
			if sub:IsA("Folder") or sub:IsA("Model") then 
				local f = sub:FindFirstChild(fid)
				if f then return f end 
			end 
		end
		return nil
	end
	
	local fm = findFish(FMF, fishID)
	if not fm then return false end
	
	local wm = Instance.new("WorldModel")
	wm.Parent = viewport
	
	local cm = fm:Clone()
	cm.Parent = wm
	
	if cm:IsA("Model") then 
		cm:PivotTo(CFrame.new(0, 0, 0)) 
	elseif cm:IsA("BasePart") then 
		cm.CFrame = CFrame.new(0, 0, 0) 
	end
	
	local ms = cm:GetExtentsSize()
	local md = math.max(ms.X, ms.Y, ms.Z)
	local dist = (md / 2) / math.tan(math.rad(32.5)) * 1.15
	
	local cam = Instance.new("Camera")
	cam.FieldOfView = 65
	cam.CFrame = CFrame.new(Vector3.new(dist * 0.8, md * 0.15, dist * 0.9), Vector3.new(0, 0, 0))
	cam.Parent = viewport
	viewport.CurrentCamera = cam
	
	-- Clear any existing lighting elements in the viewport to avoid duplicates
	for _, child in ipairs(cam:GetChildren()) do
		if child:IsA("Light") then
			child:Destroy()
		end
	end
	
	-- Add a proper PointLight parented to the camera to illuminate the model beautifully
	local ambient = Instance.new("PointLight")
	ambient.Color = Color3.fromRGB(255, 255, 255)
	ambient.Brightness = 3.0
	ambient.Range = md * 6
	ambient.Parent = cam

	task.spawn(function() 
		while viewport.Parent do 
			if cm and cm.Parent then 
				cm:PivotTo(cm:GetPivot() * CFrame.Angles(0, math.rad(0.8), 0)) 
			end
			task.wait(0.016) 
		end 
	end)
	
	return true
end

local function showSimpleNotification(fishID, fishData, quantity, weightInfo, isNewDiscovery)
	if type(fishData) ~= "table" then return end
	quantity = tonumber(quantity) or 1

	local rarityColor = Colors[fishData.Rarity] or Colors.Common
	local catchGui = Instance.new("ScreenGui")
	catchGui.Name = "FishCaughtCenter_Display"
	catchGui.ResetOnSpawn = false
	catchGui.DisplayOrder = 1000
	catchGui.IgnoreGuiInset = true
	catchGui.Parent = playerGui

	local backdrop = Instance.new("Frame")
	backdrop.Name = "Backdrop"
	backdrop.Size = UDim2.new(1, 0, 1, 0)
	backdrop.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
	backdrop.BackgroundTransparency = 1
	backdrop.BorderSizePixel = 0
	backdrop.Parent = catchGui

	local card = Instance.new("Frame")
	card.Name = "Card"
	card.AnchorPoint = Vector2.new(0.5, 0.5)
	card.Position = UDim2.new(0.5, 0, 0.48, 0)
	card.Size = UDim2.new(0.46, 0, 0.36, 0)
	card.BackgroundColor3 = Colors.CardBg
	card.BorderSizePixel = 0
	card.ClipsDescendants = true
	card.Parent = catchGui

	local cardScale = Instance.new("UIScale")
	cardScale.Scale = 0
	cardScale.Parent = card

	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(300, 300)
	sizeConstraint.MaxSize = Vector2.new(560, 340)
	sizeConstraint.Parent = card

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 12)
	corner.Parent = card

	local stroke = Instance.new("UIStroke")
	stroke.Color = rarityColor
	stroke.Thickness = 3
	stroke.Transparency = 0.1
	stroke.Parent = card

	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(36, 38, 46)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(18, 18, 22)),
	})
	gradient.Rotation = 90
	gradient.Parent = card

	local accent = Instance.new("Frame")
	accent.Name = "Accent"
	accent.Size = UDim2.new(1, 0, 0, 6)
	accent.BackgroundColor3 = rarityColor
	accent.BorderSizePixel = 0
	accent.Parent = card

	local header = Instance.new("TextLabel")
	header.Name = "Header"
	header.Size = UDim2.new(1, -48, 0, 36)
	header.Position = UDim2.new(0, 24, 0, 20)
	header.BackgroundTransparency = 1
	header.Font = Enum.Font.GothamBlack
	header.Text = isNewDiscovery and "NEW DISCOVERY!" or "FISH CAUGHT!"
	header.TextColor3 = rarityColor
	header.TextScaled = true
	header.Parent = card

	local imageFrame = Instance.new("Frame")
	imageFrame.Name = "ImageFrame"
	imageFrame.AnchorPoint = Vector2.new(0.5, 0)
	imageFrame.Position = UDim2.new(0.5, 0, 0, 68)
	imageFrame.Size = UDim2.new(0, 126, 0, 126)
	imageFrame.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
	imageFrame.BorderSizePixel = 0
	imageFrame.Parent = card

	local imageCorner = Instance.new("UICorner")
	imageCorner.CornerRadius = UDim.new(1, 0)
	imageCorner.Parent = imageFrame

	local imageStroke = Instance.new("UIStroke")
	imageStroke.Color = rarityColor
	imageStroke.Thickness = 2
	imageStroke.Transparency = 0.25
	imageStroke.Parent = imageFrame

	-- Setup high fidelity 3D ViewportFrame if model is available, otherwise fall back to 2D image
	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "FishViewport"
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Position = UDim2.new(0.5, 0, 0.5, 0)
	viewport.Size = UDim2.new(0.9, 0, 0.9, 0)
	viewport.BackgroundTransparency = 1
	viewport.Parent = imageFrame

	local hasModel = false
	if fishID then
		hasModel = setupViewportModel(viewport, fishID)
	end

	if not hasModel then
		viewport:Destroy()
		local fishImage = Instance.new("ImageLabel")
		fishImage.Name = "FishImage"
		fishImage.AnchorPoint = Vector2.new(0.5, 0.5)
		fishImage.Position = UDim2.new(0.5, 0, 0.5, 0)
		fishImage.Size = UDim2.new(0.82, 0, 0.82, 0)
		fishImage.BackgroundTransparency = 1
		fishImage.ScaleType = Enum.ScaleType.Fit
		fishImage.Image = (fishData.ImageID and fishData.ImageID ~= "" and fishData.ImageID) or FishConfig.DefaultImageID
		fishImage.Parent = imageFrame
	end

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, -40, 0, 42)
	nameLabel.Position = UDim2.new(0, 20, 0, 202)
	nameLabel.BackgroundTransparency = 1
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.Text = tostring(fishData.Name or "Fish") .. " x" .. tostring(quantity)
	nameLabel.TextColor3 = Colors.TextPrimary
	nameLabel.TextScaled = true
	nameLabel.TextWrapped = true
	nameLabel.Parent = card

	local weightText = "Weight: ?"
	if weightInfo and weightInfo.WeightFormatted and weightInfo.WeightFormatted ~= "" then
		weightText = "Weight: " .. weightInfo.WeightFormatted
	end
	if weightInfo and weightInfo.WeightTier and weightInfo.WeightTier ~= "normal" then
		local tierLabels = {mega="MEGA!", trophy="TROPHY!", large="BIG", small="small", mini="mini"}
		local tag = tierLabels[weightInfo.WeightTier]
		if tag then weightText = weightText .. "  [" .. tag .. "]" end
	end

	local detailLabel = Instance.new("TextLabel")
	detailLabel.Name = "DetailLabel"
	detailLabel.Size = UDim2.new(1, -40, 0, 30)
	detailLabel.Position = UDim2.new(0, 20, 0, 250)
	detailLabel.BackgroundTransparency = 1
	detailLabel.Font = Enum.Font.GothamBold
	detailLabel.Text = string.format("%s  |  %s  |  $%s", fishData.Rarity or "Common", weightText, tostring(fishData.Price or 0))
	detailLabel.TextColor3 = Colors.TextSecondary
	detailLabel.TextScaled = true
	detailLabel.Parent = card

	local closeButton = Instance.new("TextButton")
	closeButton.Name = "CloseButton"
	closeButton.AnchorPoint = Vector2.new(1, 0)
	closeButton.Position = UDim2.new(1, -12, 0, 12)
	closeButton.Size = UDim2.new(0, 34, 0, 34)
	closeButton.BackgroundColor3 = Color3.fromRGB(45, 47, 56)
	closeButton.BorderSizePixel = 0
	closeButton.Font = Enum.Font.GothamBold
	closeButton.Text = "X"
	closeButton.TextColor3 = Colors.TextPrimary
	closeButton.TextScaled = true
	closeButton.Parent = card

	local closeCorner = Instance.new("UICorner")
	closeCorner.CornerRadius = UDim.new(1, 0)
	closeCorner.Parent = closeButton

	local closing = false
	local function closePopup()
		if closing then return end
		closing = true
		TweenService:Create(backdrop, TweenInfo.new(0.2), {BackgroundTransparency = 1}):Play()
		local closeTween = TweenService:Create(cardScale, TweenInfo.new(0.25, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Scale = 0})
		closeTween:Play()
		closeTween.Completed:Wait()
		catchGui:Destroy()
	end

	closeButton.MouseButton1Click:Connect(closePopup)
	TweenService:Create(backdrop, TweenInfo.new(0.25), {BackgroundTransparency = 0.45}):Play()
	TweenService:Create(cardScale, TweenInfo.new(0.35, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = 1}):Play()
	task.delay((_G.afkMode and 2) or 3.5, closePopup)
end

local function showNewDiscoveryBanner(fishID, fishData, quantity, weightInfo)
	local rarityColor = Colors[fishData.Rarity] or Colors.Common
	local bannerTemplate = playerGui:WaitForChild("NewFishDiscovery", 10)
	if not bannerTemplate then
		showSimpleNotification(fishID, fishData, quantity, weightInfo, true)
		return
	end
	bannerTemplate.Enabled = false -- Ensure the template itself remains disabled and hidden
	local bannerGui = Instance.new("ScreenGui"); bannerGui.Name="NewFishDiscovery_Display"; bannerGui.ResetOnSpawn=false; bannerGui.DisplayOrder=1000; bannerGui.IgnoreGuiInset=true; bannerGui.Parent=playerGui
	local backdrop = bannerTemplate.Backdrop:Clone(); backdrop.Parent = bannerGui
	local card = bannerTemplate.Card:Clone(); card.Parent = bannerGui
	local vc = card:WaitForChild("VisualContainer"); local rc = vc:WaitForChild("RaysContainer")
	for i=1,8 do rc:WaitForChild("Ray"..i).BackgroundColor3 = rarityColor end
	task.spawn(function() local r=0; while rc.Parent do r=r+0.5; rc.Rotation=r; task.wait(0.016) end end)
	local viewport = vc:WaitForChild("Viewport")
	local ic = card:WaitForChild("InfoContainer")
	ic:WaitForChild("NameLabel").Text = fishData.Name
	ic:WaitForChild("NameLabel"):WaitForChild("NameShadow").Text = fishData.Name
	ic:WaitForChild("NameLabel"):WaitForChild("NameShadow").TextColor3 = rarityColor
	local mc = ic:WaitForChild("MetaContainer")
	mc:WaitForChild("RarityBadge").BackgroundColor3 = rarityColor
	mc:WaitForChild("RarityBadge"):WaitForChild("RarityTextLabel").Text = fishData.Rarity or "Common"
	mc:WaitForChild("PriceTag").Text = "💰 $"..tostring(fishData.Price)
	local wt = "⚖️ Weight: ?"
	if weightInfo and weightInfo.WeightFormatted and weightInfo.WeightFormatted ~= "" then wt = "⚖️ Weight: "..weightInfo.WeightFormatted end
	mc:WaitForChild("PowerBadge").Text = wt

	-- Setup 3D model in discovery viewport using our high fidelity function
	setupViewportModel(viewport, fishID)

	TweenService:Create(backdrop, TweenInfo.new(0.5), {BackgroundTransparency=0.4}):Play()
	card.Size = UDim2.new(0,0,0,0); card.Visible = true
	TweenService:Create(card, TweenInfo.new(0.5, Enum.EasingStyle.Back), {Size=UDim2.new(0.55,0,0.38,0)}):Play()
	local shine = card:WaitForChild("Shine")
	task.delay(0.3, function() TweenService:Create(shine, TweenInfo.new(0.7, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut), {Position=UDim2.new(1.5,0,-0.5,0)}):Play() end)
	local closeButton = bannerTemplate.CloseButton:Clone(); closeButton.Visible = true; closeButton.Parent = bannerGui
	local closing = false
	local function closeBanner()
		if closing then return end; closing = true
		TweenService:Create(backdrop, TweenInfo.new(0.3), {BackgroundTransparency=1}):Play()
		local ct = TweenService:Create(card, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Size=UDim2.new(0,0,0,0)}); ct:Play(); ct.Completed:Wait(); bannerGui:Destroy()
	end
	closeButton.MouseButton1Click:Connect(closeBanner)
	task.delay(_G.afkMode and 2 or 8, closeBanner)
end

function FishDiscoveryController:KnitInit() end

function FishDiscoveryController:KnitStart()
	-- Ensure the template ScreenGui is disabled at startup so it doesn't show placeholders
	local bannerTemplate = playerGui:FindFirstChild("NewFishDiscovery") or playerGui:WaitForChild("NewFishDiscovery", 5)
	if bannerTemplate then
		bannerTemplate.Enabled = false
	end

	self._trove:Add(FishCaughtEvent.OnClientEvent:Connect(function(data)
		if data.IsNewDiscovery then
			showNewDiscoveryBanner(data.FishID, data.FishData, data.Quantity, {Weight=data.Weight, WeightFormatted=data.WeightFormatted, WeightTier=data.WeightTier, StandardWeight=data.StandardWeight})
		else
			showSimpleNotification(data.FishID, data.FishData, data.Quantity, {Weight=data.Weight, WeightFormatted=data.WeightFormatted, WeightTier=data.WeightTier, StandardWeight=data.StandardWeight}, false)
		end
	end), "Disconnect")
	print("[FISH DISCOVERY CONTROLLER] Started")
end

function FishDiscoveryController:Destroy() self._trove:Destroy() end
return FishDiscoveryController
