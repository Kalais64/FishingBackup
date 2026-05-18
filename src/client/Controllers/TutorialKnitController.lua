-- TUTORIALKNITCONTROLLER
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

local TutorialKnitController = Knit.CreateController({ Name = "TutorialKnitController", _trove = Janitor.new() })

local function runTutorialLegacyUI()
--[[
	Fishing Village tutorial controller.
	Guides new players through rod equip, first catch, aquarium placement,
	three more catches, shop teleport, and selling fish.
]]

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local Workspace = game:GetService("Workspace")

if not Workspace:FindFirstChild("Base") then
	print("[TUTORIAL] Bukan Fishing Village - tutorial dinonaktifkan.")
	return
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local modulesFolder = ReplicatedStorage:WaitForChild("Modules")
local TutorialConfig = require(modulesFolder:WaitForChild("TutorialConfig"))
local FishingRodConfig = require(modulesFolder:WaitForChild("FishingRod.config"))
local RodShopConfig = require(modulesFolder:WaitForChild("RodShopConfig"))

local DEBUG_MODE = false
local STEP_FIELD = "FishingTutorialStep"
local REMOTE_FOLDER_NAME = "FishingTutorialRemotes"
local SHOP_FALLBACK_CFRAME = CFrame.new(264.108, 201.258, 1489.079)

local currentStep = 0
local isTutorialActive = false
local hasInitialized = false

local activeBeam = nil
local activeAttachment0 = nil
local activeAttachment1 = nil
local activeBeamTarget = nil
local watcherThread = nil
local stepConnections = {}
local localAnchors = {}

local highlightedGui = nil
local highlightOverlayParent = nil
local highlightFrame = nil
local highlightStroke = nil
local highlightThread = nil
-- ================= CONFIGURATION =================
-- Set the Y position (in pixels) for the maximized tutorial dialogue popup.
-- Decrease this value to move it higher up (e.g., 140 or 150). Original was 187.
local TUTORIAL_MAXIMIZED_Y_POSITION = 100
-- =================================================

local INSTRUCTION_EXPANDED_POSITION = UDim2.new(0.5, 0, 0, TUTORIAL_MAXIMIZED_Y_POSITION)
local INSTRUCTION_EXPANDED_SIZE = UDim2.new(0, 560, 0, 92)
local INSTRUCTION_MINIMIZED_POSITION = UDim2.new(0, 126, 0, 72)
local INSTRUCTION_MINIMIZED_SIZE = UDim2.new(0, 220, 0, 42)
local isInstructionMinimized = false
local instructionTween = nil

-- UI

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "FishingTutorialGUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.DisplayOrder = 120
screenGui.Enabled = false
screenGui.Parent = playerGui

local instructionFrame = Instance.new("Frame")
instructionFrame.Name = "InstructionFrame"
instructionFrame.AnchorPoint = Vector2.new(0.5, 0)
instructionFrame.Position = INSTRUCTION_EXPANDED_POSITION
instructionFrame.Size = INSTRUCTION_EXPANDED_SIZE
instructionFrame.BackgroundColor3 = Color3.fromRGB(12, 18, 28)
instructionFrame.BackgroundTransparency = 0.55
instructionFrame.BorderSizePixel = 0
instructionFrame.Active = true
instructionFrame.Parent = screenGui

local frameConstraint = Instance.new("UISizeConstraint")
frameConstraint.MinSize = Vector2.new(160, 34)
frameConstraint.MaxSize = Vector2.new(640, 110)
frameConstraint.Parent = instructionFrame

local frameCorner = Instance.new("UICorner")
frameCorner.CornerRadius = UDim.new(0, 12)
frameCorner.Parent = instructionFrame

local frameStroke = Instance.new("UIStroke")
frameStroke.Color = Color3.fromRGB(76, 187, 255)
frameStroke.Thickness = 2
frameStroke.Transparency = 0.1
frameStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
frameStroke.Parent = instructionFrame

local progressLabel = Instance.new("TextLabel")
progressLabel.Name = "ProgressLabel"
progressLabel.Size = UDim2.new(1, -28, 0, 20)
progressLabel.Position = UDim2.new(0, 14, 0, 10)
progressLabel.BackgroundTransparency = 1
progressLabel.Font = Enum.Font.GothamBold
progressLabel.TextColor3 = Color3.fromRGB(115, 210, 255)
progressLabel.TextSize = 14
progressLabel.TextXAlignment = Enum.TextXAlignment.Center
progressLabel.Parent = instructionFrame

local instructionLabel = Instance.new("TextLabel")
instructionLabel.Name = "InstructionLabel"
instructionLabel.Size = UDim2.new(1, -28, 1, -38)
instructionLabel.Position = UDim2.new(0, 14, 0, 34)
instructionLabel.BackgroundTransparency = 1
instructionLabel.Font = Enum.Font.GothamBold
instructionLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
instructionLabel.TextSize = 20
instructionLabel.TextWrapped = true
instructionLabel.TextXAlignment = Enum.TextXAlignment.Center
instructionLabel.TextYAlignment = Enum.TextYAlignment.Top
instructionLabel.Parent = instructionFrame

local minimizedLabel = Instance.new("TextLabel")
minimizedLabel.Name = "MinimizedLabel"
minimizedLabel.Size = UDim2.new(1, -54, 1, 0)
minimizedLabel.Position = UDim2.new(0, 18, 0, 0)
minimizedLabel.BackgroundTransparency = 1
minimizedLabel.Font = Enum.Font.GothamBold
minimizedLabel.Text = "Tutorial"
minimizedLabel.TextColor3 = Color3.fromRGB(255, 255, 255)
minimizedLabel.TextSize = 16
minimizedLabel.TextXAlignment = Enum.TextXAlignment.Center
minimizedLabel.TextYAlignment = Enum.TextYAlignment.Center
minimizedLabel.Visible = false
minimizedLabel.Parent = instructionFrame

local hideButton = Instance.new("TextButton")
hideButton.Name = "HideButton"
hideButton.AnchorPoint = Vector2.new(1, 0)
hideButton.Position = UDim2.new(1, -8, 0, 8)
hideButton.Size = UDim2.new(0, 30, 0, 30)
hideButton.BackgroundColor3 = Color3.fromRGB(16, 24, 36)
hideButton.BackgroundTransparency = 0.25
hideButton.BorderSizePixel = 0
hideButton.Font = Enum.Font.GothamBold
hideButton.Text = "-"
hideButton.TextColor3 = Color3.fromRGB(255, 255, 255)
hideButton.TextSize = 18
hideButton.AutoButtonColor = true
hideButton.Parent = instructionFrame

local hideButtonCorner = Instance.new("UICorner")
hideButtonCorner.CornerRadius = UDim.new(0, 8)
hideButtonCorner.Parent = hideButton

local function setInstructionMinimized(minimized)
	isInstructionMinimized = minimized
	progressLabel.Visible = not minimized
	instructionLabel.Visible = not minimized
	minimizedLabel.Visible = minimized
	hideButton.Text = minimized and "+" or "-"
	hideButton.Position = minimized and UDim2.new(1, -6, 0.5, 0) or UDim2.new(1, -8, 0, 8)
	hideButton.AnchorPoint = minimized and Vector2.new(1, 0.5) or Vector2.new(1, 0)

	if instructionTween then
		instructionTween:Cancel()
	end

	instructionTween = TweenService:Create(instructionFrame, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
		Position = minimized and INSTRUCTION_MINIMIZED_POSITION or INSTRUCTION_EXPANDED_POSITION,
		Size = minimized and INSTRUCTION_MINIMIZED_SIZE or INSTRUCTION_EXPANDED_SIZE,
	})
	instructionTween:Play()
end

hideButton.MouseButton1Click:Connect(function()
	setInstructionMinimized(not isInstructionMinimized)
end)

local function isPointInsideGuiObject(guiObject, screenPosition)
	if not guiObject or not guiObject:IsA("GuiObject") then return false end
	local absolutePosition = guiObject.AbsolutePosition
	local absoluteSize = guiObject.AbsoluteSize
	return screenPosition.X >= absolutePosition.X
		and screenPosition.X <= absolutePosition.X + absoluteSize.X
		and screenPosition.Y >= absolutePosition.Y
		and screenPosition.Y <= absolutePosition.Y + absoluteSize.Y
end

instructionFrame.InputBegan:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		if isPointInsideGuiObject(hideButton, input.Position) then
			return
		end

		setInstructionMinimized(not isInstructionMinimized)
	end
end)

local function showInstruction(text)
	local totalSteps = TutorialConfig.TotalSteps or 9
	progressLabel.Text = string.format("Tutorial %d/%d", math.clamp(currentStep, 1, totalSteps), totalSteps)
	instructionLabel.Text = text
	screenGui.Enabled = true
end

local function showCompleteInstruction()
	progressLabel.Text = "Tutorial selesai"
	instructionLabel.Text = "Mantap. Kamu sudah bisa memancing, mengisi aquarium, teleport ke shop, jual ikan, dan beli rod baru."
	screenGui.Enabled = true
	task.delay(4, function()
		if not isTutorialActive then
			screenGui.Enabled = false
		end
	end)
end

-- COMMON HELPERS

local function addStepConnection(connection)
	table.insert(stepConnections, connection)
	return connection
end

local function disconnectStepConnections()
	for _, connection in ipairs(stepConnections) do
		connection:Disconnect()
	end
	stepConnections = {}
end

local function getCharacter()
	return player.Character or player.CharacterAdded:Wait()
end

local function getHRP()
	local character = player.Character
	local hrp = character and character:FindFirstChild("HumanoidRootPart")
	if hrp and hrp:IsA("BasePart") then
		return hrp
	end
	return nil
end

local function isNearPart(part, distance)
	local hrp = getHRP()
	return hrp and part and ((hrp.Position - part.Position).Magnitude <= distance)
end

local function getOrCreateAnchor(name, cframe)
	local anchor = localAnchors[name]
	if not anchor or not anchor.Parent then
		anchor = Instance.new("Part")
		anchor.Name = name
		anchor.Size = Vector3.new(0.1, 0.1, 0.1)
		anchor.Anchored = true
		anchor.CanCollide = false
		anchor.CanQuery = false
		anchor.CanTouch = false
		anchor.CastShadow = false
		anchor.Transparency = 1
		anchor.Parent = Workspace
		localAnchors[name] = anchor
	end
	anchor.CFrame = cframe
	return anchor
end

local function targetPartFromInstance(instance, anchorName)
	if not instance then return nil end
	if instance:IsA("BasePart") then
		return instance
	end
	if instance:IsA("Attachment") then
		return getOrCreateAnchor(anchorName, CFrame.new(instance.WorldPosition))
	end
	if instance:IsA("CFrameValue") then
		return getOrCreateAnchor(anchorName, instance.Value)
	end
	if instance:IsA("Model") then
		return instance.PrimaryPart or instance:FindFirstChildWhichIsA("BasePart", true)
	end
	return nil
end

local function findBeamTemplate()
	local template = ReplicatedStorage:FindFirstChild("OnboardingBeam", true)
	if template and template:IsA("Beam") then
		return template
	end

	local templates = ReplicatedStorage:FindFirstChild("Templates")
	if templates then
		template = templates:FindFirstChild("OnboardingBeam", true)
		if template and template:IsA("Beam") then
			return template
		end
	end

	return nil
end

local beamTemplate = findBeamTemplate()

local function cleanupBeam()
	if activeBeam then activeBeam:Destroy() end
	if activeAttachment0 then activeAttachment0:Destroy() end
	if activeAttachment1 then activeAttachment1:Destroy() end
	activeBeam = nil
	activeAttachment0 = nil
	activeAttachment1 = nil
	activeBeamTarget = nil
end

local function setupBeam(targetPart)
	if not beamTemplate then
		beamTemplate = findBeamTemplate()
	end
	if not targetPart or not beamTemplate then return end
	if activeBeamTarget == targetPart and activeBeam then return end

	cleanupBeam()

	local character = getCharacter()
	local root = character:WaitForChild("HumanoidRootPart", 8)
	if not root or not root:IsA("BasePart") then return end

	local playerAttachment = Instance.new("Attachment")
	playerAttachment.Name = "TutorialPlayerAttachment"
	playerAttachment.Parent = root

	local targetAttachment = Instance.new("Attachment")
	targetAttachment.Name = "TutorialTargetAttachment"
	targetAttachment.Parent = targetPart

	local beam = beamTemplate:Clone()
	beam.Attachment0 = targetAttachment
	beam.Attachment1 = playerAttachment
	beam.TextureLength = 10
	beam.Segments = 6
	beam.Enabled = true
	beam.Parent = root

	activeAttachment0 = playerAttachment
	activeAttachment1 = targetAttachment
	activeBeam = beam
	activeBeamTarget = targetPart
end

local function clearGuiHighlight()
	if highlightThread then
		pcall(task.cancel, highlightThread)
		highlightThread = nil
	end
	if highlightFrame then
		highlightFrame:Destroy()
		highlightFrame = nil
	end
	if highlightStroke then
		highlightStroke:Destroy()
		highlightStroke = nil
	end
	highlightOverlayParent = nil
	highlightedGui = nil
end

local function updateHighlightFrame()
	if not highlightedGui or not highlightedGui.Parent or not highlightFrame then return end

	local padding = 18
	local absolutePosition = highlightedGui.AbsolutePosition
	local absoluteSize = highlightedGui.AbsoluteSize
	local positionOffset = Vector2.zero
	local overlayOrigin = Vector2.zero
	if highlightOverlayParent and highlightOverlayParent:IsA("GuiObject") then
		overlayOrigin = highlightOverlayParent.AbsolutePosition
	end

	local overlayScreenGui = highlightedGui:FindFirstAncestorOfClass("ScreenGui")
	if overlayScreenGui and overlayScreenGui.Name == "HotbarGUI" and highlightedGui.Name == "Slot1" then
		positionOffset = Vector2.new(0, absoluteSize.Y)
	end

	highlightFrame.Position = UDim2.fromOffset(
		absolutePosition.X - overlayOrigin.X + absoluteSize.X * 0.5 + positionOffset.X,
		absolutePosition.Y - overlayOrigin.Y + absoluteSize.Y * 0.5 + positionOffset.Y
	)
	highlightFrame.Size = UDim2.fromOffset(absoluteSize.X + padding, absoluteSize.Y + padding)
end

local function setGuiHighlight(guiObject)
	if not guiObject or not guiObject:IsA("GuiObject") then
		clearGuiHighlight()
		return
	end
	if highlightedGui == guiObject and highlightStroke and highlightStroke.Parent then return end

	clearGuiHighlight()
	highlightedGui = guiObject
	local overlayParent = guiObject:FindFirstAncestorOfClass("ScreenGui") or screenGui
	highlightOverlayParent = overlayParent

	local frame = Instance.new("Frame")
	frame.Name = "TutorialHighlightFrame"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.BorderSizePixel = 0
	frame.ZIndex = 1000
	frame.Parent = overlayParent
	highlightFrame = frame
	updateHighlightFrame()

	local frameCorner = guiObject:FindFirstChildWhichIsA("UICorner")
	if frameCorner then
		local corner = Instance.new("UICorner")
		corner.CornerRadius = frameCorner.CornerRadius
		corner.Parent = frame
	end

	local stroke = Instance.new("UIStroke")
	stroke.Name = "TutorialHighlightStroke"
	stroke.Color = Color3.fromRGB(255, 220, 90)
	stroke.Thickness = 4
	stroke.Transparency = 0
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	highlightStroke = stroke

	highlightThread = task.spawn(function()
		while stroke.Parent do
			updateHighlightFrame()
			local outTween = TweenService:Create(stroke, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {
				Thickness = 8,
				Transparency = 0.35,
			})
			outTween:Play()
			while outTween.PlaybackState == Enum.PlaybackState.Playing and stroke.Parent do
				updateHighlightFrame()
				RunService.RenderStepped:Wait()
			end

			if not stroke.Parent then break end

			local inTween = TweenService:Create(stroke, TweenInfo.new(0.45, Enum.EasingStyle.Sine, Enum.EasingDirection.In), {
				Thickness = 4,
				Transparency = 0,
			})
			inTween:Play()
			while inTween.PlaybackState == Enum.PlaybackState.Playing and stroke.Parent do
				updateHighlightFrame()
				RunService.RenderStepped:Wait()
			end
		end
	end)
end

local function cleanupStep()
	disconnectStepConnections()
	if watcherThread then
		pcall(task.cancel, watcherThread)
		watcherThread = nil
	end
	cleanupBeam()
	clearGuiHighlight()
end

local function cleanupLocalAnchors()
	for _, anchor in pairs(localAnchors) do
		if anchor and anchor.Parent then
			anchor:Destroy()
		end
	end
	localAnchors = {}
end

local function startWatcher(interval, callback)
	local watchedStep = currentStep
	watcherThread = task.spawn(function()
		while isTutorialActive and currentStep == watchedStep do
			callback()
			task.wait(interval)
		end
	end)
end

-- WORLD TARGETS

local function findMyPlotModel()
	local baseFolder = Workspace:FindFirstChild("Base")
	if not baseFolder then return nil end

	for _, child in ipairs(baseFolder:GetChildren()) do
		if child:IsA("Model") and child:GetAttribute("OwnerUserId") == player.UserId then
			return child
		end
	end

	return nil
end

local function getPlotId(plotModel)
	if not plotModel then return nil end
	return plotModel:GetAttribute("PlotId") or plotModel.Name
end

local function findPlotSpawnFolder()
	local plotModel = findMyPlotModel()
	local plotId = getPlotId(plotModel)
	if not plotId then return nil end

	local spawnFolder = Workspace:FindFirstChild("BaseFishSpawn")
	return spawnFolder and spawnFolder:FindFirstChild(plotId) or nil
end

local function findDockTarget()
	local plotSpawnFolder = findPlotSpawnFolder()
	if plotSpawnFolder then
		local dockTarget = plotSpawnFolder:FindFirstChild("DockTp")
		local part = targetPartFromInstance(dockTarget, "FishingTutorialDockTarget")
		if part then return part end
	end

	for _, descendant in ipairs(Workspace:GetDescendants()) do
		local lowerName = descendant.Name:lower()
		if lowerName == "docktp" or lowerName:find("dock") then
			local part = targetPartFromInstance(descendant, "FishingTutorialDockTarget")
			if part then return part end
		end
	end

	return nil
end

local findBasePromptTarget

local function findBaseTarget()
	local promptTarget = findBasePromptTarget and findBasePromptTarget()
	if promptTarget then return promptTarget end

	local plotSpawnFolder = findPlotSpawnFolder()
	if plotSpawnFolder then
		for _, name in ipairs({ "UIYourAquariumPosition", "AquariumBoundingBox" }) do
			local target = plotSpawnFolder:FindFirstChild(name)
			local part = targetPartFromInstance(target, "FishingTutorialBaseTarget")
			if part then return part end
		end
	end

	local plotModel = findMyPlotModel()
	if plotModel then
		for _, descendant in ipairs(plotModel:GetDescendants()) do
			if descendant:IsA("ProximityPrompt") and descendant.ActionText:lower():find("aquarium") then
				local part = targetPartFromInstance(descendant.Parent, "FishingTutorialBaseTarget")
				if part then return part end
			end
		end

		for _, descendant in ipairs(plotModel:GetDescendants()) do
			if descendant.Name:lower():find("aquarium") then
				local part = targetPartFromInstance(descendant, "FishingTutorialBaseTarget")
				if part then return part end
			end
		end

		return targetPartFromInstance(plotModel, "FishingTutorialBaseTarget")
	end

	return nil
end

findBasePromptTarget = function()
	local plotSpawnFolder = findPlotSpawnFolder()
	if plotSpawnFolder then
		local target = plotSpawnFolder:FindFirstChild("Proximity Prompt Position Base")
		local part = targetPartFromInstance(target, "FishingTutorialBasePromptTarget")
		if part then return part end
	end

	local plotModel = findMyPlotModel()
	if plotModel then
		for _, descendant in ipairs(plotModel:GetDescendants()) do
			if descendant.Name == "Proximity Prompt Position Base" then
				local part = targetPartFromInstance(descendant, "FishingTutorialBasePromptTarget")
				if part then return part end
			end
		end

		for _, descendant in ipairs(plotModel:GetDescendants()) do
			if descendant:IsA("ProximityPrompt") and descendant.ActionText:lower():find("aquarium") then
				local part = targetPartFromInstance(descendant.Parent, "FishingTutorialBasePromptTarget")
				if part then return part end
			end
		end
	end

	return nil
end

local function findShopTeleportTarget()
	local gameSystemObject = Workspace:FindFirstChild("GameSystemObject")
	local shopTp = gameSystemObject and gameSystemObject:FindFirstChild("ShopTeleportPosition")
	return targetPartFromInstance(shopTp, "FishingTutorialShopTeleport")
		or getOrCreateAnchor("FishingTutorialShopTeleport", SHOP_FALLBACK_CFRAME)
end

local function findFishermanShopTarget()
	local shop = Workspace:FindFirstChild("FishermanShop", true)
	local part = targetPartFromInstance(shop, "FishingTutorialFishermanShop")
	if part then return part end

	for _, descendant in ipairs(Workspace:GetDescendants()) do
		local lowerName = descendant.Name:lower()
		if lowerName:find("fisher") or (lowerName:find("fish") and lowerName:find("shop")) then
			part = targetPartFromInstance(descendant, "FishingTutorialFishermanShop")
			if part then return part end
		end
	end

	return findShopTeleportTarget()
end

local function findRodShopTarget()
	local equipmentShop = Workspace:FindFirstChild("EquipmentShop", true)
	local part = targetPartFromInstance(equipmentShop, "FishingTutorialRodShop")
	if part then return part end

	for _, descendant in ipairs(Workspace:GetDescendants()) do
		local lowerName = descendant.Name:lower()
		if lowerName:find("equipmentshop") or lowerName:find("rodshop") or (lowerName:find("equipment") and lowerName:find("shop")) then
			part = targetPartFromInstance(descendant, "FishingTutorialRodShop")
			if part then return part end
		end
	end

	for _, descendant in ipairs(Workspace:GetDescendants()) do
		if descendant:IsA("ProximityPrompt") then
			local objectText = string.lower(descendant.ObjectText or "")
			local actionText = string.lower(descendant.ActionText or "")
			if objectText:find("equipment") or actionText:find("rod") or actionText:find("equipment") then
				part = targetPartFromInstance(descendant.Parent, "FishingTutorialRodShop")
				if part then return part end
			end
		end
	end

	return findShopTeleportTarget()
end

local function isNearShopArea()
	local shopPart = findFishermanShopTarget()
	local teleportPart = findShopTeleportTarget()
	local shopDistance = TutorialConfig.TargetDistance.FishermanShop or 24
	local teleportDistance = TutorialConfig.TargetDistance.ShopTeleport or 95
	return isNearPart(shopPart, teleportDistance) or isNearPart(teleportPart, teleportDistance) or isNearPart(shopPart, shopDistance)
end

-- GUI TARGETS

local function firstGuiButtonInside(instance)
	if not instance then return nil end
	if instance:IsA("GuiButton") then return instance end
	for _, descendant in ipairs(instance:GetDescendants()) do
		if descendant:IsA("GuiButton") then
			return descendant
		end
	end
	return nil
end

local function findHotbarRodSlot()
	local gui = playerGui:FindFirstChild("HotbarGUI")
	local hotbar = gui and gui:FindFirstChild("HotbarContainer")
	local slot = hotbar and hotbar:FindFirstChild("Slot1")
	if slot and slot:IsA("GuiObject") then
		return slot
	end
	return nil
end

local function findHudButtonContainer(name)
	local hud = playerGui:FindFirstChild("HUD")
	local top = hud and hud:FindFirstChild("Top")
	local button = top and top:FindFirstChild(name)
	if button and button:IsA("GuiObject") then
		return button
	end
	return nil
end

local function findAquariumAddButton()
	local gui = playerGui:FindFirstChild("AquariumSystemGUI")
	local panel = gui and gui:FindFirstChild("AquariumPanel")
	if not panel or not panel:IsA("GuiObject") or not panel.Visible then return nil end

	for _, descendant in ipairs(panel:GetDescendants()) do
		if descendant:IsA("TextButton") and descendant.Visible and descendant.Text:lower():find("add") then
			return descendant
		end
	end

	return nil
end

local function findShopSellButton()
	local gui = playerGui:FindFirstChild("FishermanShopGUI")
	local sellAll = gui and gui:FindFirstChild("SellAll", true)
	if sellAll and sellAll:IsA("GuiObject") and sellAll.Visible then
		return sellAll
	end
	return nil
end

local function getShopGuiParts()
	local gui = playerGui:FindFirstChild("FishermanShopGUI")
	if not gui then return nil, nil, nil end

	local shopPanel = gui:FindFirstChild("ShopPanel")
	local cartPanel = gui:FindFirstChild("CartPanel")
	return gui, shopPanel, cartPanel
end

local function findShopQuickAddButton()
	local _, shopPanel = getShopGuiParts()
	if not shopPanel or not shopPanel:IsA("GuiObject") or not shopPanel.Visible then
		return nil
	end

	local contentFrame = shopPanel:FindFirstChild("ContentFrame")
	if not contentFrame then return nil end

	for _, descendant in ipairs(contentFrame:GetDescendants()) do
		if descendant:IsA("GuiButton") and descendant.Name == "QuickAddBtn" and descendant.Visible then
			return descendant
		end
	end

	return nil
end

local function findShopViewCartButton()
	local _, shopPanel = getShopGuiParts()
	if not shopPanel or not shopPanel:IsA("GuiObject") or not shopPanel.Visible then
		return nil
	end

	local actionBar = shopPanel:FindFirstChild("ActionBar")
	local btnFrame = actionBar and actionBar:FindFirstChild("BtnFrame")
	local button = btnFrame and btnFrame:FindFirstChild("ViewCart")
	if button and button:IsA("GuiButton") and button.Visible then
		return button
	end

	return nil
end

local function findShopConfirmSellButton()
	local _, _, cartPanel = getShopGuiParts()
	if not cartPanel or not cartPanel:IsA("GuiObject") or not cartPanel.Visible then
		return nil
	end

	local actionFrame = cartPanel:FindFirstChild("CartActionFrame")
	local button = actionFrame and actionFrame:FindFirstChild("ConfirmSell")
	if button and button:IsA("GuiButton") and button.Visible then
		return button
	end

	return nil
end

local function isShopCartPanelVisible()
	local _, _, cartPanel = getShopGuiParts()
	return cartPanel and cartPanel:IsA("GuiObject") and cartPanel.Visible
end

local function getRodShopGuiParts()
	local gui = playerGui:FindFirstChild("RodShopGUI")
	if not gui then return nil, nil, nil, nil end

	local mainPanel = gui:FindFirstChild("MainPanel")
	local tabContainer = mainPanel and mainPanel:FindFirstChild("TabContainerFrame")
	local contentContainer = mainPanel and mainPanel:FindFirstChild("ContentContainerFrame")
	local rodsPanel = contentContainer and contentContainer:FindFirstChild("RodsContentPanel")

	return gui, mainPanel, tabContainer, rodsPanel
end

local function isRodShopPanelVisible()
	local _, mainPanel = getRodShopGuiParts()
	return mainPanel and mainPanel:IsA("GuiObject") and mainPanel.Visible
end

local function isRodShopRodsPanelVisible()
	local _, _, _, rodsPanel = getRodShopGuiParts()
	return rodsPanel and rodsPanel:IsA("GuiObject") and rodsPanel.Visible
end

local function findRodShopRodsTabButton()
	local _, mainPanel, tabContainer = getRodShopGuiParts()
	if not mainPanel or not mainPanel:IsA("GuiObject") or not mainPanel.Visible then
		return nil
	end

	local rodsTabButton = tabContainer and tabContainer:FindFirstChild("RodsTabButton")
	if rodsTabButton and rodsTabButton:IsA("GuiButton") and rodsTabButton.Visible then
		return rodsTabButton
	end

	return nil
end

local function findRodShopBuyButton()
	local _, mainPanel, _, rodsPanel = getRodShopGuiParts()
	if not mainPanel or not mainPanel:IsA("GuiObject") or not mainPanel.Visible then
		return nil, "shop-closed"
	end

	if not rodsPanel or not rodsPanel:IsA("GuiObject") or not rodsPanel.Visible then
		return nil, "rods-hidden"
	end

	local rodsScroll = rodsPanel:FindFirstChild("RodsScrollFrame")
	if not rodsScroll then return nil, "missing-scroll" end

	local rodShopRemoteFolder = ReplicatedStorage:FindFirstChild("RodShopRemotes")
	local getShopDataRemote = rodShopRemoteFolder and rodShopRemoteFolder:FindFirstChild("GetShopData")
	local ownedRodLookup = {}
	local currentMoney = nil
	if getShopDataRemote and getShopDataRemote:IsA("RemoteFunction") then
		local success, shopData = pcall(function()
			return getShopDataRemote:InvokeServer()
		end)
		if success and type(shopData) == "table" then
			currentMoney = tonumber(shopData.Money)
			for _, rodId in ipairs(type(shopData.OwnedRods) == "table" and shopData.OwnedRods or {}) do
				if type(rodId) == "string" then
					ownedRodLookup[rodId] = true
				end
			end
		end
	end

	local hasUnownedMoneyRod = false

	for _, rodData in ipairs(RodShopConfig.Rods or {}) do
		local rodId = rodData and rodData.RodId
		local rodPrice = tonumber(rodData and rodData.Price) or math.huge
		local isPremium = rodData and rodData.IsPremium == true
		if type(rodId) == "string" and not ownedRodLookup[rodId] and not isPremium then
			hasUnownedMoneyRod = true
			if currentMoney ~= nil and currentMoney < rodPrice then
				continue
			end

			local card = rodsScroll:FindFirstChild("RodCard_" .. rodId)
			if card and card:IsA("GuiObject") and card.Visible then
				local actionButton = card:FindFirstChild("ActionButton", true)
				if actionButton and actionButton:IsA("GuiButton") and actionButton.Visible then
					return actionButton, "affordable"
				end
			end
		end
	end

	if hasUnownedMoneyRod then
		return nil, "no-affordable"
	end

	for _, card in ipairs(rodsScroll:GetChildren()) do
		if card:IsA("GuiObject") and card.Visible and card.Name:sub(1, 8) == "RodCard_" then
			local actionButton = card:FindFirstChild("ActionButton", true)
			if actionButton and actionButton:IsA("GuiButton") and actionButton.Visible then
				local label = actionButton:FindFirstChild("ButtonLabel")
				local buttonText = ""
				if label and label:IsA("TextLabel") then
					buttonText = label.Text or ""
				elseif actionButton:IsA("TextButton") then
					buttonText = actionButton.Text or ""
				end

				local lowerText = string.lower(buttonText)
				if string.find(lowerText, "buy", 1, true) or string.find(buttonText, "$", 1, true) then
					return actionButton, "fallback"
				end
			end
		end
	end

	return nil, "all-owned"
end

local function getShopCartCount()
	local _, shopPanel = getShopGuiParts()
	if not shopPanel or not shopPanel:IsA("GuiObject") or not shopPanel.Visible then
		return 0
	end

	local actionBar = shopPanel:FindFirstChild("ActionBar")
	local cartInfoLabel = actionBar and actionBar:FindFirstChild("CartInfo")
	if cartInfoLabel and cartInfoLabel:IsA("TextLabel") then
		local count = tonumber(string.match(cartInfoLabel.Text or "", "Cart:%s*(%d+)"))
		if count then return count end
	end

	return 0
end

-- REMOTE / DATA HELPERS

local function getRemoteFolder(name)
	return ReplicatedStorage:FindFirstChild(name)
end

local function getRemoteFunction(folderName, remoteName)
	local folder = getRemoteFolder(folderName)
	local remote = folder and folder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteFunction") then
		return remote
	end
	return nil
end

local function getRemoteEvent(folderName, remoteName)
	local folder = getRemoteFolder(folderName)
	local remote = folder and folder:FindFirstChild(remoteName)
	if remote and remote:IsA("RemoteEvent") then
		return remote
	end
	return nil
end

local function fetchAquariumData()
	local remote = getRemoteFunction("AquariumRemotes", "GetAquariumData")
	if not remote then return nil end

	local success, data = pcall(function()
		return remote:InvokeServer()
	end)

	if success and type(data) == "table" then
		return data
	end
	return nil
end

local function countFishList(list)
	local total = 0
	if type(list) ~= "table" then return total end

	for _, fishData in ipairs(list) do
		if type(fishData) == "table" then
			total += tonumber(fishData.Count) or 1
		end
	end

	return total
end

local function getInventoryFishCount()
	local data = fetchAquariumData()
	return data and countFishList(data.FishInventory) or 0
end

local function getAquariumFishCount()
	local data = fetchAquariumData()
	if not data then return 0 end
	return tonumber(data.TotalFishInAquarium) or countFishList(data.AquariumInventory)
end

local function getShopFishCount()
	local remote = getRemoteFunction("FishermanShopRemotes", "GetFishInventory")
	if not remote then return 0 end

	local success, data = pcall(function()
		return remote:InvokeServer()
	end)

	if not success or type(data) ~= "table" or type(data.FishList) ~= "table" then
		return 0
	end

	return countFishList(data.FishList)
end

local function getOwnedRodsCount()
	local remote = getRemoteFunction("RodShopRemotes", "GetOwnedItems")
	if not remote then return 0 end

	local success, data = pcall(function()
		return remote:InvokeServer()
	end)

	if not success or type(data) ~= "table" then
		return 0
	end

	local ownedRods = data.OwnedRods
	if type(ownedRods) ~= "table" then
		return 0
	end

	return #ownedRods
end

local function getTotalFishCaught()
	local leaderstats = player:FindFirstChild("leaderstats")
	local fishStat = leaderstats and leaderstats:FindFirstChild("Fish")
	if fishStat and (fishStat:IsA("IntValue") or fishStat:IsA("NumberValue")) then
		return fishStat.Value
	end
	return 0
end

local function isAquariumPanelVisible()
	local gui = playerGui:FindFirstChild("AquariumSystemGUI")
	local panel = gui and gui:FindFirstChild("AquariumPanel")
	return panel and panel:IsA("GuiObject") and panel.Visible
end

local function isShopPanelVisible()
	local gui = playerGui:FindFirstChild("FishermanShopGUI")
	local panel = gui and gui:FindFirstChild("ShopPanel")
	return panel and panel:IsA("GuiObject") and panel.Visible
end

local function isFishingRodTool(tool)
	if not tool or not tool:IsA("Tool") then return false end
	if tool:GetAttribute("IsFishTool") then return false end

	local rodId = tool:GetAttribute("RodId")
	if type(rodId) == "string" and FishingRodConfig.Rods[rodId] then
		return true
	end

	return FishingRodConfig.Rods[tool.Name] ~= nil
end

local function getHeldRodTool()
	local character = player.Character
	if not character then return nil end

	for _, child in ipairs(character:GetChildren()) do
		if isFishingRodTool(child) then
			return child
		end
	end

	return nil
end

local function saveStep(step)
	if DEBUG_MODE then return end

	local remote = getRemoteEvent(REMOTE_FOLDER_NAME, "SetTutorialStep")
	if remote then
		remote:FireServer(step)
	end
end

local function loadSavedStep()
	if DEBUG_MODE then return 1 end

	local remoteFolder = ReplicatedStorage:WaitForChild(REMOTE_FOLDER_NAME, 20)
	local remote = remoteFolder and remoteFolder:FindFirstChild("GetTutorialState")
	if remote and remote:IsA("RemoteFunction") then
		local success, state = pcall(function()
			return remote:InvokeServer()
		end)
		if success and type(state) == "table" and type(state.Step) == "number" then
			return math.clamp(math.floor(state.Step), 1, TutorialConfig.DoneStep or 10)
		end
	end

	local attrStep = player:GetAttribute(STEP_FIELD)
	if type(attrStep) == "number" then
		return math.clamp(math.floor(attrStep), 1, TutorialConfig.DoneStep or 10)
	end

	return 1
end

-- STEP FLOW

local startStep

local function completeTutorial()
	cleanupStep()
	cleanupLocalAnchors()
	isTutorialActive = false
	currentStep = TutorialConfig.DoneStep or 10
	if isInstructionMinimized then
		setInstructionMinimized(false)
	end
	saveStep(currentStep)
	showCompleteInstruction()
	print("[TUTORIAL] Completed")
end

local function advanceToStep(nextStep)
	if nextStep >= (TutorialConfig.DoneStep or 10) then
		completeTutorial()
		return
	end

	if isInstructionMinimized then
		setInstructionMinimized(false)
	end

	cleanupStep()
	saveStep(nextStep)
	startStep(nextStep, false)
end

local function startEquipRodStep()
	local stepInfo = TutorialConfig.Steps[1]
	showInstruction(stepInfo.Text)

	local function checkEquippedRod()
		local rodSlot = findHotbarRodSlot()
		if rodSlot then setGuiHighlight(rodSlot) end

		if getHeldRodTool() then
			advanceToStep(2)
		end
	end

	startWatcher(0.25, checkEquippedRod)
end

local function startCatchFirstFishStep(isReconnect)
	local stepInfo = TutorialConfig.Steps[2]
	showInstruction(stepInfo.Text)

	if isReconnect and getInventoryFishCount() > 0 then
		advanceToStep(3)
		return
	end

	local startingInventoryCount = getInventoryFishCount()
	local fishCaughtEvent = ReplicatedStorage:FindFirstChild("FishCaughtEvent")
	if fishCaughtEvent and fishCaughtEvent:IsA("RemoteEvent") then
		addStepConnection(fishCaughtEvent.OnClientEvent:Connect(function()
			if currentStep == 2 then
				advanceToStep(3)
			end
		end))
	end

	local function updateDockGuidance()
		local dockTarget = findDockTarget()
		if dockTarget then setupBeam(dockTarget) end

		if getInventoryFishCount() > startingInventoryCount then
			advanceToStep(3)
		end
	end

	startWatcher(0.6, updateDockGuidance)
end

local function startGoToBaseStep(isReconnect)
	local stepInfo = TutorialConfig.Steps[3]
	showInstruction(stepInfo.Text)

	local function updateBaseGuidance()
		local baseTarget = findBasePromptTarget() or findBaseTarget()
		if baseTarget then setupBeam(baseTarget) end

		local baseButton = findHudButtonContainer("BaseTpButton")
		if baseButton and not isNearPart(baseTarget, TutorialConfig.TargetDistance.Base or 28) then
			setGuiHighlight(baseButton)
		else
			clearGuiHighlight()
		end

		if baseTarget and isNearPart(baseTarget, TutorialConfig.TargetDistance.Base or 28) then
			advanceToStep(4)
		end
	end

	local baseTarget = findBasePromptTarget() or findBaseTarget()
	if isReconnect and baseTarget and isNearPart(baseTarget, TutorialConfig.TargetDistance.Base or 28) then
		advanceToStep(4)
		return
	end

	startWatcher(0.5, updateBaseGuidance)
end

local function startOpenAquariumStep()
	local stepInfo = TutorialConfig.Steps[4]
	showInstruction(stepInfo.Text)

	if isAquariumPanelVisible() then
		advanceToStep(5)
		return
	end

	local function updateAquariumOpenGuidance()
		local baseTarget = findBasePromptTarget() or findBaseTarget()
		if baseTarget then setupBeam(baseTarget) end

		if isAquariumPanelVisible() then
			advanceToStep(5)
		end
	end

	startWatcher(0.35, updateAquariumOpenGuidance)
end

local function startPlaceFishStep(isReconnect)
	local stepInfo = TutorialConfig.Steps[5]
	showInstruction(stepInfo.Text)

	local initialAquariumCount = getAquariumFishCount()
	if isReconnect and initialAquariumCount > 0 then
		advanceToStep(6)
		return
	end

	local aquariumUpdatedEvent = getRemoteEvent("AquariumRemotes", "AquariumUpdated")
	if aquariumUpdatedEvent then
		addStepConnection(aquariumUpdatedEvent.OnClientEvent:Connect(function(_, aquariumData)
			if currentStep ~= 5 or type(aquariumData) ~= "table" then return end
			if aquariumData.OwnerUserId == player.UserId and (tonumber(aquariumData.TotalFish) or 0) > initialAquariumCount then
				advanceToStep(6)
			end
		end))
	end

	local function updatePlaceGuidance()
		if not isAquariumPanelVisible() then
			showInstruction("Tekan E di prompt base untuk membuka Aquarium Fish, lalu masukkan ikan dari inventory.")
			local baseTarget = findBasePromptTarget() or findBaseTarget()
			if baseTarget then setupBeam(baseTarget) end
			clearGuiHighlight()
		else
			showInstruction(stepInfo.Text)
			cleanupBeam()
			local addButton = findAquariumAddButton()
			if addButton then setGuiHighlight(addButton) end
		end

		if getAquariumFishCount() > initialAquariumCount then
			advanceToStep(6)
		end
	end

	startWatcher(0.6, updatePlaceGuidance)
end

local function startCatchThreeFishStep()
	local goal = TutorialConfig.CatchGoalAfterAquarium or 3
	local caughtByEvent = 0
	local startingTotalCaught = getTotalFishCaught()

	local function getProgress()
		local statProgress = math.max(0, getTotalFishCaught() - startingTotalCaught)
		return math.clamp(math.max(caughtByEvent, statProgress), 0, goal)
	end

	local function updateCatchText()
		showInstruction(string.format("Tangkap %d ikan lagi di Dock. Progress: %d/%d", goal, getProgress(), goal))
	end

	updateCatchText()

	local fishCaughtEvent = ReplicatedStorage:FindFirstChild("FishCaughtEvent")
	if fishCaughtEvent and fishCaughtEvent:IsA("RemoteEvent") then
		addStepConnection(fishCaughtEvent.OnClientEvent:Connect(function()
			if currentStep ~= 6 then return end
			caughtByEvent += 1
			updateCatchText()
			if getProgress() >= goal then
				advanceToStep(7)
			end
		end))
	end

	local function updateCatchGuidance()
		local dockTarget = findDockTarget()
		if dockTarget then setupBeam(dockTarget) end
		updateCatchText()

		if getProgress() >= goal then
			advanceToStep(7)
		end
	end

	startWatcher(0.7, updateCatchGuidance)
end

local function startTeleportToShopStep(isReconnect)
	local stepInfo = TutorialConfig.Steps[7]
	showInstruction(stepInfo.Text)
	cleanupBeam()

	if isReconnect and isNearShopArea() then
		advanceToStep(8)
		return
	end

	local wiredButton = nil

	local function updateShopTeleportGuidance()
		local buttonContainer = findHudButtonContainer("ShopTpButton")
		if buttonContainer then
			setGuiHighlight(buttonContainer)

			local clickable = firstGuiButtonInside(buttonContainer)
			if clickable and wiredButton ~= clickable then
				wiredButton = clickable
				addStepConnection(clickable.MouseButton1Click:Connect(function()
					if currentStep == 7 then
						showInstruction("Teleporting ke shop...")
					end
				end))
			end
		end

		if isNearShopArea() then
			advanceToStep(8)
		end
	end

	startWatcher(0.4, updateShopTeleportGuidance)
end

local function startSellFishStep()
	local stepInfo = TutorialConfig.Steps[8]
	showInstruction(stepInfo.Text)

	local initialShopFishCount = getShopFishCount()
	local sellFlowStage = 1 -- 1: +1 cart, 2: View Cart, 3: Confirm Sell
	local fishSoldEvent = getRemoteEvent("FishermanShopRemotes", "FishSold")
	if fishSoldEvent then
		addStepConnection(fishSoldEvent.OnClientEvent:Connect(function(data)
			if currentStep ~= 8 then return end
			if type(data) ~= "table" or (tonumber(data.Quantity) or 0) > 0 or (tonumber(data.Earned) or 0) > 0 then
				advanceToStep(9)
			end
		end))
	end

	local function updateSellGuidance()
		local shopTarget = findFishermanShopTarget()
		if not isShopPanelVisible() then
			if shopTarget then setupBeam(shopTarget) end
		else
			cleanupBeam()
		end

		if isShopPanelVisible() then
			local cartCount = getShopCartCount()
			if sellFlowStage >= 2 and cartCount <= 0 then
				sellFlowStage = 1
			end
			if sellFlowStage == 3 and not isShopCartPanelVisible() then
				sellFlowStage = 2
			end

			if sellFlowStage == 1 then
				showInstruction("Press the '+1 cart' button on one of the fish.")
				local quickAddButton = findShopQuickAddButton()
				if quickAddButton then setGuiHighlight(quickAddButton) end

				if cartCount > 0 then
					sellFlowStage = 2
				end
			elseif sellFlowStage == 2 then
				showInstruction("Great! Now press the 'View Cart' button.")
				local viewCartButton = findShopViewCartButton()
				if viewCartButton then setGuiHighlight(viewCartButton) end

				if isShopCartPanelVisible() then
					sellFlowStage = 3
				end
			else
				showInstruction("Finally, press the 'Confirm Sell' button to sell your fish.")
				local confirmSellButton = findShopConfirmSellButton()
				if confirmSellButton then setGuiHighlight(confirmSellButton) end
			end
		else
			showInstruction(stepInfo.Text)
			clearGuiHighlight()
		end

		if initialShopFishCount > 0 and getShopFishCount() < initialShopFishCount then
			advanceToStep(9)
		end
	end

	startWatcher(0.6, updateSellGuidance)
end

local function startBuyRodStep(isReconnect)
	local stepInfo = TutorialConfig.Steps[9]
	local defaultText = "Now go to the Equipment Shop (Rod Shop), press E, and buy a new rod."
	showInstruction((stepInfo and stepInfo.Text) or defaultText)

	local initialOwnedRods = getOwnedRodsCount()
	if isReconnect and initialOwnedRods > 1 then
		advanceToStep(TutorialConfig.DoneStep or 10)
		return
	end

	local function updateBuyRodGuidance()
		local ownedRodsNow = getOwnedRodsCount()
		if ownedRodsNow > initialOwnedRods then
			advanceToStep(TutorialConfig.DoneStep or 10)
			return
		end

		if not isRodShopPanelVisible() then
			local rodShopTarget = findRodShopTarget()
			if rodShopTarget then
				setupBeam(rodShopTarget)
			end
			showInstruction((stepInfo and stepInfo.Text) or defaultText)
			clearGuiHighlight()
			return
		end

		cleanupBeam()

		if not isRodShopRodsPanelVisible() then
			local rodsTabButton = findRodShopRodsTabButton()
			if rodsTabButton then
				showInstruction("Select the 'RODS' tab, then buy a rod you don't own yet.")
				setGuiHighlight(rodsTabButton)
			else
				showInstruction("Open the 'RODS' tab and buy 1 new rod.")
				clearGuiHighlight()
			end
			return
		end

		local buyButton, buyButtonState = findRodShopBuyButton()
		if buyButton then
			showInstruction("Press the price button on any unowned rod to buy it.")
			setGuiHighlight(buyButton)
		elseif buyButtonState == "no-affordable" then
			showInstruction("You do not have enough money to buy a new rod. Earn some cash first, then buy the cheapest unowned rod.")
			clearGuiHighlight()
		else
			showInstruction("You already own all rods! Skipping the purchase step.")
			clearGuiHighlight()
			advanceToStep(TutorialConfig.DoneStep or 10)
		end
	end

	startWatcher(0.8, updateBuyRodGuidance)
end

startStep = function(step, isReconnect)
	cleanupStep()
	currentStep = step
	isTutorialActive = true
	saveStep(step)

	if step == 1 then
		startEquipRodStep()
	elseif step == 2 then
		startCatchFirstFishStep(isReconnect)
	elseif step == 3 then
		startGoToBaseStep(isReconnect)
	elseif step == 4 then
		startOpenAquariumStep()
	elseif step == 5 then
		startPlaceFishStep(isReconnect)
	elseif step == 6 then
		startCatchThreeFishStep()
	elseif step == 7 then
		startTeleportToShopStep(isReconnect)
	elseif step == 8 then
		startSellFishStep()
	elseif step == 9 then
		startBuyRodStep(isReconnect)
	else
		completeTutorial()
	end
end

local function initializeTutorial()
	task.wait(3)

	local savedStep = loadSavedStep()
	print(string.format("[TUTORIAL] Initializing at step %d", savedStep))
	hasInitialized = true
	if savedStep >= (TutorialConfig.DoneStep or 10) then
		isTutorialActive = false
		screenGui.Enabled = false
		return
	end

	startStep(savedStep, true)
end

player.CharacterAdded:Connect(function()
	task.wait(1)
	if isTutorialActive and currentStep > 0 and currentStep < (TutorialConfig.DoneStep or 10) then
		startStep(currentStep, true)
	end
end)

player:GetAttributeChangedSignal(STEP_FIELD):Connect(function()
	if not hasInitialized then return end

	local attrStep = player:GetAttribute(STEP_FIELD)
	if type(attrStep) ~= "number" then return end

	local doneStep = TutorialConfig.DoneStep or 10
	local nextStep = math.clamp(math.floor(attrStep), 1, doneStep)
	if nextStep >= doneStep then return end

	if nextStep < currentStep or not isTutorialActive then
		print(string.format("[TUTORIAL] Restarting from external step %d", nextStep))
		cleanupStep()
		cleanupLocalAnchors()
		startStep(nextStep, false)
	end
end)

task.spawn(initializeTutorial)

print("[TUTORIAL] Client loaded")
end

function TutorialKnitController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[TutorialKnitController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function TutorialKnitController:KnitStart()
    startUiBlock("TutorialLegacy", runTutorialLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[TUTORIALKNITCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function TutorialKnitController:Destroy() self._trove:Destroy() end
return TutorialKnitController
