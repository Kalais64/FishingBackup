-- SEALOBBYCONTROLLER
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

local SeaLobbyController = Knit.CreateController({ Name = "SeaLobbyController", _trove = Janitor.new() })

local openLobbyWindow, closeLobbyWindow

local function runSeaLobbyLegacyUI()
local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")
local StarterGui = game:GetService("StarterGui")

local Config
local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 5)
local configModule = modulesFolder and modulesFolder:WaitForChild("SeaLobbyConfig", 5)
if configModule then
	pcall(function()
		Config = require(configModule)
	end)
end
if not Config then
	Config = {
		SYSTEM_VERSION = "0.1.20",
		PLACE_2_ID = 90457367396205,
		IsSeaPlace = function(id) return id == 90457367396205 end,
		REMOTE_FOLDER = "SeaLobbyRemotes",
		REMOTE_REQUEST_SEA = "RequestSeaLobby",
		REMOTE_JOIN_CODE = "JoinSeaByCode",
		REMOTE_SET_SHARE_CODE = "SetSeaShareCode",
		REMOTE_RETURN_BASE = "ReturnToBase",
		REMOTE_CLIENT_NOTIFICATION = "SeaLobbyNotification",
		REMOTE_GET_INFO = "GetSeaLobbyInfo",
	}
end

local SeaTeleportTransition
local playerScripts = game.Players.LocalPlayer:WaitForChild("PlayerScripts", 5)
local transitionModule = playerScripts and playerScripts:WaitForChild("SeaTeleportTransition", 5)
if transitionModule then
	pcall(function()
		SeaTeleportTransition = require(transitionModule)
	end)
end

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui", 5)

local requestSeaEvent, joinByCodeEvent, setShareCodeEvent, returnToBaseEvent, clientNotificationEvent, getInfoFunction

local COLORS = {
	Background = Color3.fromRGB(16, 22, 30),
	Panel = Color3.fromRGB(25, 34, 44),
	PanelSoft = Color3.fromRGB(34, 45, 56),
	Text = Color3.fromRGB(240, 246, 250),
	SubText = Color3.fromRGB(168, 185, 198),
	Accent = Color3.fromRGB(58, 178, 166),
	AccentHover = Color3.fromRGB(74, 206, 191),
	Blue = Color3.fromRGB(72, 139, 218),
	Warning = Color3.fromRGB(224, 169, 70),
	Danger = Color3.fromRGB(218, 88, 93),
	Input = Color3.fromRGB(12, 17, 24),
}

local currentInfo = nil
local isOpen = false
local busy = false

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "SeaLobbyGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 17
screenGui.Parent = playerGui

local function corner(parent, radius)
	local uiCorner = Instance.new("UICorner")
	uiCorner.CornerRadius = UDim.new(0, radius)
	uiCorner.Parent = parent
	return uiCorner
end

local function stroke(parent, color, thickness, transparency)
	local uiStroke = Instance.new("UIStroke")
	uiStroke.Color = color
	uiStroke.Thickness = thickness or 1
	uiStroke.Transparency = transparency or 0
	uiStroke.Parent = parent
	return uiStroke
end

local function textConstraint(parent, minSize, maxSize)
	local constraint = Instance.new("UITextSizeConstraint")
	constraint.MinTextSize = minSize or 10
	constraint.MaxTextSize = maxSize or 18
	constraint.Parent = parent
	return constraint
end

local function makeLabel(parent, name, text, size, position, font, color, textSize, zIndex)
	local label = Instance.new("TextLabel")
	label.Name = name
	label.BackgroundTransparency = 1
	label.Size = size
	label.Position = position
	label.Text = text or ""
	label.TextColor3 = color or COLORS.Text
	label.TextSize = textSize or 14
	label.Font = font or Enum.Font.GothamMedium
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.TextYAlignment = Enum.TextYAlignment.Center
	label.TextWrapped = true
	label.ZIndex = zIndex or 22
	label.Parent = parent
	return label
end

local function makeButton(parent, name, text, color)
	local button = Instance.new("TextButton")
	button.Name = name
	button.BackgroundColor3 = color or COLORS.Accent
	button.BorderSizePixel = 0
	button.Text = ""
	button.AutoButtonColor = true
	button.ZIndex = 24
	button.Parent = parent
	corner(button, 8)
	stroke(button, Color3.fromRGB(255, 255, 255), 1, 0.82)

	local label = makeLabel(button, "ButtonLabel", text, UDim2.fromScale(1, 1), UDim2.fromScale(0, 0), Enum.Font.GothamBold, COLORS.Text, 14, 25)
	label.TextXAlignment = Enum.TextXAlignment.Center
	label.TextScaled = true
	textConstraint(label, 9, 15)
	return button
end

local function makeInput(parent, name, placeholder)
	local input = Instance.new("TextBox")
	input.Name = name
	input.BackgroundColor3 = COLORS.Input
	input.BorderSizePixel = 0
	input.Text = ""
	input.PlaceholderText = placeholder
	input.PlaceholderColor3 = Color3.fromRGB(105, 121, 132)
	input.TextColor3 = COLORS.Text
	input.TextSize = 14
	input.Font = Enum.Font.GothamMedium
	input.ClearTextOnFocus = false
	input.ZIndex = 24
	input.Parent = parent
	corner(input, 8)
	stroke(input, Color3.fromRGB(70, 91, 105), 1, 0.25)
	return input
end

local overlay = Instance.new("TextButton")
overlay.Name = "Overlay"
overlay.Text = ""
overlay.AutoButtonColor = false
overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
overlay.BackgroundTransparency = 0.45
overlay.BorderSizePixel = 0
overlay.Active = true
overlay.Size = UDim2.fromScale(1, 1)
overlay.Visible = false
overlay.ZIndex = 18
overlay.Parent = screenGui

local mainPanel = Instance.new("Frame")
mainPanel.Name = "MainPanel"
mainPanel.AnchorPoint = Vector2.new(0.5, 0.5)
mainPanel.Position = UDim2.fromScale(0.5, 0.5)
mainPanel.Size = UDim2.new(0, 560, 0, 560)
mainPanel.BackgroundColor3 = COLORS.Background
mainPanel.BorderSizePixel = 0
mainPanel.Visible = false
mainPanel.ZIndex = 20
mainPanel.Parent = screenGui
corner(mainPanel, 10)
stroke(mainPanel, Color3.fromRGB(104, 197, 190), 1.4, 0.2)

local sizeConstraint = Instance.new("UISizeConstraint")
sizeConstraint.MinSize = Vector2.new(330, 470)
sizeConstraint.MaxSize = Vector2.new(620, 620)
sizeConstraint.Parent = mainPanel

local panelScale = Instance.new("UIScale")
panelScale.Scale = 1
panelScale.Parent = mainPanel

local header = Instance.new("Frame")
header.Name = "Header"
header.Size = UDim2.new(1, 0, 0, 74)
header.BackgroundColor3 = COLORS.Panel
header.BorderSizePixel = 0
header.ZIndex = 21
header.Parent = mainPanel
corner(header, 10)

local headerMask = Instance.new("Frame")
headerMask.Name = "HeaderBottomMask"
headerMask.Size = UDim2.new(1, 0, 0, 10)
headerMask.Position = UDim2.new(0, 0, 1, -10)
headerMask.BackgroundColor3 = COLORS.Panel
headerMask.BorderSizePixel = 0
headerMask.ZIndex = 21
headerMask.Parent = header

local headerIcon = makeLabel(header, "HeaderIcon", "🌐", UDim2.new(0, 52, 0, 52), UDim2.new(0, 16, 0, 11), Enum.Font.GothamBold, COLORS.Accent, 34, 23)
headerIcon.TextXAlignment = Enum.TextXAlignment.Center
headerIcon.TextScaled = true
textConstraint(headerIcon, 20, 34)

makeLabel(header, "Title", "Sea Lobby", UDim2.new(1, -140, 0, 28), UDim2.new(0, 74, 0, 12), Enum.Font.GothamBold, COLORS.Text, 22, 23)
makeLabel(header, "Subtitle", "Reserved sea server, private code, and return to base", UDim2.new(1, -150, 0, 22), UDim2.new(0, 74, 0, 42), Enum.Font.GothamMedium, COLORS.SubText, 12, 23)

local closeButton = makeButton(header, "CloseButton", "X", COLORS.Danger)
closeButton.AnchorPoint = Vector2.new(1, 0.5)
closeButton.Size = UDim2.new(0, 36, 0, 36)
closeButton.Position = UDim2.new(1, -18, 0, 37)

local content = Instance.new("Frame")
content.Name = "Content"
content.BackgroundTransparency = 1
content.Size = UDim2.new(1, -32, 1, -102)
content.Position = UDim2.new(0, 16, 0, 86)
content.ZIndex = 21
content.Parent = mainPanel

local statusLabel = makeLabel(content, "Status", "Fetching server details...", UDim2.new(1, 0, 0, 34), UDim2.new(0, 0, 0, 0), Enum.Font.GothamMedium, COLORS.SubText, 13, 23)
statusLabel.BackgroundColor3 = COLORS.PanelSoft
statusLabel.BackgroundTransparency = 0.08
statusLabel.BorderSizePixel = 0
statusLabel.TextXAlignment = Enum.TextXAlignment.Center
corner(statusLabel, 8)

local infoFrame = Instance.new("Frame")
infoFrame.Name = "InfoFrame"
infoFrame.BackgroundColor3 = COLORS.Panel
infoFrame.BorderSizePixel = 0
infoFrame.Size = UDim2.new(1, 0, 0, 142)
infoFrame.Position = UDim2.new(0, 0, 0, 46)
infoFrame.ZIndex = 22
infoFrame.Parent = content
corner(infoFrame, 8)
stroke(infoFrame, Color3.fromRGB(72, 91, 105), 1, 0.55)

local infoGrid = Instance.new("UIGridLayout")
infoGrid.CellSize = UDim2.new(0.5, -12, 0, 34)
infoGrid.CellPadding = UDim2.new(0, 10, 0, 8)
infoGrid.SortOrder = Enum.SortOrder.LayoutOrder
infoGrid.Parent = infoFrame

local infoPadding = Instance.new("UIPadding")
infoPadding.PaddingTop = UDim.new(0, 12)
infoPadding.PaddingBottom = UDim.new(0, 12)
infoPadding.PaddingLeft = UDim.new(0, 12)
infoPadding.PaddingRight = UDim.new(0, 12)
infoPadding.Parent = infoFrame

local infoLabels = {}
local function addInfoTile(order, key, title)
	local tile = Instance.new("Frame")
	tile.Name = key .. "Tile"
	tile.BackgroundColor3 = COLORS.PanelSoft
	tile.BorderSizePixel = 0
	tile.LayoutOrder = order
	tile.ZIndex = 23
	tile.Parent = infoFrame
	corner(tile, 7)

	local titleLabel = makeLabel(tile, "Title", title, UDim2.new(0.43, -8, 1, 0), UDim2.new(0, 10, 0, 0), Enum.Font.GothamBold, COLORS.SubText, 11, 24)
	titleLabel.TextWrapped = false

	local valueLabel = makeLabel(tile, "Value", "-", UDim2.new(0.57, -12, 1, 0), UDim2.new(0.43, 0, 0, 0), Enum.Font.GothamBold, COLORS.Text, 12, 24)
	valueLabel.TextXAlignment = Enum.TextXAlignment.Right
	valueLabel.TextWrapped = false
	infoLabels[key] = valueLabel
end

addInfoTile(1, "role", "MODE")
addInfoTile(2, "players", "PLAYER")
addInfoTile(3, "share", "CODE")
addInfoTile(4, "return", "RETURN")
addInfoTile(5, "slots", "SLOT")
addInfoTile(6, "server", "SERVER")

local actionsFrame = Instance.new("Frame")
actionsFrame.Name = "ActionsFrame"
actionsFrame.BackgroundTransparency = 1
actionsFrame.Size = UDim2.new(1, 0, 0, 252)
actionsFrame.Position = UDim2.new(0, 0, 0, 204)
actionsFrame.ZIndex = 22
actionsFrame.Parent = content

local joinSeaButton = makeButton(actionsFrame, "JoinSeaButton", "Join Sea Lobby", COLORS.Accent)
joinSeaButton.Size = UDim2.new(1, 0, 0, 44)
joinSeaButton.Position = UDim2.new(0, 0, 0, 0)

local returnButton = makeButton(actionsFrame, "ReturnButton", "Return to Lobby", COLORS.Blue)
returnButton.Size = UDim2.new(1, 0, 0, 44)
returnButton.Position = UDim2.new(0, 0, 0, 0)
returnButton.Visible = false

local shareLabel = makeLabel(actionsFrame, "ShareLabel", "Private lobby code", UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 0, 58), Enum.Font.GothamBold, COLORS.Text, 12, 23)
local shareInput = makeInput(actionsFrame, "ShareCodeInput", "example: MYSEA")
shareInput.Size = UDim2.new(1, -140, 0, 38)
shareInput.Position = UDim2.new(0, 0, 0, 84)
local saveShareButton = makeButton(actionsFrame, "SaveShareButton", "Save", COLORS.Warning)
saveShareButton.Size = UDim2.new(0, 128, 0, 38)
saveShareButton.Position = UDim2.new(1, -128, 0, 84)

local joinLabel = makeLabel(actionsFrame, "JoinLabel", "Target lobby for Join Sea (owner)", UDim2.new(1, 0, 0, 22), UDim2.new(0, 0, 0, 136), Enum.Font.GothamBold, COLORS.Text, 12, 23)
local joinCodeInput = makeInput(actionsFrame, "JoinCodeInput", "leave empty to reset target")
joinCodeInput.Size = UDim2.new(1, -140, 0, 38)
joinCodeInput.Position = UDim2.new(0, 0, 0, 162)
local joinCodeButton = makeButton(actionsFrame, "JoinCodeButton", "Set Target", COLORS.Blue)
joinCodeButton.Size = UDim2.new(0, 128, 0, 38)
joinCodeButton.Position = UDim2.new(1, -128, 0, 162)
local joinCodeButtonLabel = joinCodeButton:FindFirstChild("ButtonLabel")

local refreshButton = makeButton(actionsFrame, "RefreshButton", "Refresh Info", COLORS.PanelSoft)
refreshButton.Size = UDim2.new(1, 0, 0, 38)
refreshButton.Position = UDim2.new(0, 0, 0, 214)

local versionLabel = makeLabel(mainPanel, "VersionLabel", "lobby version " .. tostring(Config.SYSTEM_VERSION), UDim2.new(1, -32, 0, 18), UDim2.new(0, 16, 1, -20), Enum.Font.GothamMedium, COLORS.SubText, 11, 23)
versionLabel.TextXAlignment = Enum.TextXAlignment.Right

local function setStatus(message, isError)
	statusLabel.Text = message or ""
	statusLabel.TextColor3 = isError and Color3.fromRGB(255, 178, 182) or COLORS.SubText
end

local function shortId(value)
	if type(value) ~= "string" or value == "" then
		return "-"
	end

	if #value <= 8 then
		return value
	end

	return string.sub(value, 1, 8) .. "..."
end

local function applyInfo(info)
	currentInfo = info
	local isSea = info and (info.role == "Sea" or info.isSeaPlace == true)
	local isPrivateBase = info and info.isPrivateServer == true and not isSea
	local isPrivateOwner = isPrivateBase and tonumber(info and info.privateOwnerUserId) == player.UserId
	local privateText = info and info.isPrivateServer and "Private" or "Public"
	local roleText = isSea and ("Sea " .. tostring(info.mode or "")) or ("Base " .. privateText)
	local activeJoinTargetCode = (info and info.joinTargetCode and info.joinTargetCode ~= "") and info.joinTargetCode or nil
	local displayCode = activeJoinTargetCode or ((info and info.shareCode and info.shareCode ~= "") and info.shareCode or "-")

	infoLabels.role.Text = roleText
	infoLabels.players.Text = string.format("%d/%d", tonumber(info and info.playerCount) or 0, tonumber(info and info.maxPlayers) or 0)
	infoLabels.share.Text = displayCode
	infoLabels["return"].Text = (info and info.returnReady) and "Ready" or "Not Ready"
	infoLabels.slots.Text = isSea and tostring(info.slotsRemaining or 0) or "-"
	infoLabels.server.Text = shortId(info and info.serverId)

	joinSeaButton.Visible = not isSea
	returnButton.Visible = isSea

	local canShare = not isSea and ((info and info.canManageShareCode == true) or isPrivateOwner)
	local canManageJoinTarget = not isSea and ((info and info.canManageJoinTarget == true) or isPrivateOwner)
	shareLabel.Visible = canShare
	shareInput.Visible = canShare
	saveShareButton.Visible = canShare
	if canShare and info.shareCode and info.shareCode ~= "" and shareInput.Text == "" then
		shareInput.Text = info.shareCode
	end

	joinLabel.Visible = canManageJoinTarget
	joinCodeInput.Visible = canManageJoinTarget
	joinCodeButton.Visible = canManageJoinTarget
	refreshButton.Position = canManageJoinTarget and UDim2.new(0, 0, 0, 214) or UDim2.new(0, 0, 0, 58)

	if canManageJoinTarget then
		joinLabel.Text = "Target lobby for Join Sea (owner)"
		local joinFocused = false
		local okFocused, isFocused = pcall(function()
			return joinCodeInput:IsFocused()
		end)
		if okFocused and isFocused then
			joinFocused = true
		end

		if not joinFocused then
			joinCodeInput.Text = activeJoinTargetCode or ""
		end

		if joinCodeButtonLabel then
			joinCodeButtonLabel.Text = activeJoinTargetCode and "Update Target" or "Set Target"
		end
	elseif joinCodeButtonLabel then
		joinCodeButtonLabel.Text = "Set Target"
	end

	if isSea then
		setStatus("You are in the Sea. Use the return button to go back to Lobby.", false)
	elseif canShare then
		if activeJoinTargetCode then
			setStatus("Active join target code: " .. activeJoinTargetCode .. ". All private server players will join this lobby.", false)
		else
			setStatus("Private server detected. You can create a lobby code, or leave target empty to join your own private lobby.", false)
		end
	elseif isPrivateBase then
		if activeJoinTargetCode then
			setStatus("Active owner join target: " .. activeJoinTargetCode .. ". The 'Join Sea Lobby' button will route to this target.", false)
		else
			setStatus("Join target code input is for server owner only. The 'Join Sea' button will route to the owner's private lobby if unset.", false)
		end
	else
		setStatus("Public Mode: joining with a lobby code is only available in private servers.", false)
	end
end

local function refreshInfo()
	if not getInfoFunction then
		setStatus("Failed to fetch Sea Lobby details (Server offline).", true)
		return false
	end

	local ok, info = pcall(function()
		return getInfoFunction:InvokeServer()
	end)

	if ok and type(info) == "table" then
		applyInfo(info)
		return true
	end

	setStatus("Failed to fetch Sea Lobby details.", true)
	return false
end

local function openWindow()
	if isOpen then
		return
	end

	isOpen = true
	overlay.Visible = true
	mainPanel.Visible = true
	panelScale.Scale = 0.96
	TweenService:Create(panelScale, TweenInfo.new(0.16, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), { Scale = 1 }):Play()
	refreshInfo()
end

local function closeWindow()
	isOpen = false
	mainPanel.Visible = false
	overlay.Visible = false
end

openLobbyWindow = openWindow
closeLobbyWindow = closeWindow

local function fireWithBusy(action)
	if busy then
		setStatus("Please wait for the previous process to complete.", true)
		return
	end

	busy = true
	action()
	task.delay(2, function()
		busy = false
	end)
end

joinSeaButton.MouseButton1Click:Connect(function()
	fireWithBusy(function()
		if SeaTeleportTransition then
			SeaTeleportTransition.Begin()
		end
		if requestSeaEvent then
			requestSeaEvent:FireServer()
		else
			setStatus("Server offline - Cannot teleport", true)
		end
	end)
end)

returnButton.MouseButton1Click:Connect(function()
	fireWithBusy(function()
		setStatus("Requesting return to Lobby...", false)
		if returnToBaseEvent then
			returnToBaseEvent:FireServer()
		else
			setStatus("Server offline - Cannot return", true)
		end
	end)
end)

saveShareButton.MouseButton1Click:Connect(function()
	fireWithBusy(function()
		setStatus("Saving lobby code...", false)
		if setShareCodeEvent then
			setShareCodeEvent:FireServer(shareInput.Text)
		else
			setStatus("Server offline - Cannot save share code", true)
		end
	end)
end)

joinCodeButton.MouseButton1Click:Connect(function()
	fireWithBusy(function()
		setStatus("Saving join target code...", false)
		if joinByCodeEvent then
			joinByCodeEvent:FireServer(joinCodeInput.Text)
		else
			setStatus("Server offline - Cannot save join target", true)
		end
	end)
end)

refreshButton.MouseButton1Click:Connect(function()
	setStatus("Refreshing server details...", false)
	refreshInfo()
end)

closeButton.MouseButton1Click:Connect(closeWindow)
overlay.MouseButton1Click:Connect(closeWindow)

-- Event listener connected dynamically when remotes are loaded below

local function createFallbackHudButton()
	print("[SEA LOBBY HUD] createFallbackHudButton called")
	local button = Instance.new("TextButton")
	button.Name = "SeaLobbyFallbackButton"
	button.AnchorPoint = Vector2.new(1, 0)
	button.Position = UDim2.new(1, -18, 0, 120)
	button.Size = UDim2.new(0, 58, 0, 58)
	button.BackgroundColor3 = COLORS.Panel
	button.BorderSizePixel = 0
	button.Text = "🌐"
	button.TextScaled = true
	button.TextColor3 = COLORS.Accent
	button.Font = Enum.Font.GothamBold
	button.ZIndex = 10
	button.Visible = true
	button.Parent = screenGui
	corner(button, 14)
	stroke(button, COLORS.Accent, 1.3, 0.15)
	textConstraint(button, 20, 34)
	button.MouseButton1Click:Connect(function()
		print("[SEA LOBBY HUD] fallback button clicked")
		if isOpen then
			closeWindow()
		else
			openWindow()
		end
	end)
	print("[SEA LOBBY HUD] fallback button created and parented to screenGui")
end

local function createManualHudButton(parentFrame)
	print("[SEA LOBBY HUD] createManualHudButton called")
	if parentFrame:FindFirstChild("SeaLobbyButton") then 
		print("[SEA LOBBY HUD] button already exists in parentFrame")
		return 
	end

	local container = Instance.new("Frame")
	container.Name = "SeaLobbyButton"
	container.Size = UDim2.new(0, 50, 0, 60)
	container.BackgroundTransparency = 1
	container.LayoutOrder = 6
	container.Visible = true
	container.Parent = parentFrame

	local imageButton = Instance.new("ImageButton")
	imageButton.Name = "ImageButton"
	imageButton.Size = UDim2.new(0, 42, 0, 42)
	imageButton.Position = UDim2.new(0.5, 0, 0, 0)
	imageButton.AnchorPoint = Vector2.new(0.5, 0)
	imageButton.BackgroundColor3 = Color3.fromRGB(25, 34, 44)
	imageButton.BorderSizePixel = 0
	imageButton.Image = "rbxassetid://115731468843440"
	imageButton.Visible = true
	imageButton.Parent = container

	corner(imageButton, 10)
	stroke(imageButton, COLORS.Accent, 1.3, 0.15)

	local label = Instance.new("TextLabel")
	label.Name = "TextLabel"
	label.Size = UDim2.new(1, 0, 0, 14)
	label.Position = UDim2.new(0, 0, 1, -14)
	label.BackgroundTransparency = 1
	label.Text = "Base"
	label.TextSize = 10
	label.Font = Enum.Font.GothamSemibold
	label.TextColor3 = Color3.fromRGB(200, 200, 200)
	label.Visible = true
	label.Parent = container

	imageButton.MouseButton1Click:Connect(function()
		print("[SEA LOBBY HUD] manual button clicked")
		if isOpen then
			closeWindow()
		else
			openWindow()
		end
	end)
	print("[SEA LOBBY HUD] manual button created and parented to", tostring(parentFrame))
end

local function createHudButton()
	print("[SEA LOBBY HUD] createHudButton started")
	if not Config or not Config.IsSeaPlace(game.PlaceId) then
		print("[SEA LOBBY HUD] Not in Sea place, skipping button creation")
		return
	end
	local hudGui = playerGui:WaitForChild("HUD", 10)
	print("[SEA LOBBY HUD] hudGui found:", tostring(hudGui))
	local rightFrame = hudGui and hudGui:FindFirstChild("Right")
	print("[SEA LOBBY HUD] rightFrame found:", tostring(rightFrame))
	if not rightFrame then
		print("[SEA LOBBY HUD] rightFrame not found, using fallback button")
		createFallbackHudButton()
		return
	end

	local template = rightFrame:FindFirstChild("ButtonTemplate")
	print("[SEA LOBBY HUD] template found:", tostring(template))
	if not template then
		print("[SEA LOBBY HUD] template not found, creating manual button in rightFrame")
		createManualHudButton(rightFrame)
		return
	end

	local ok, err = pcall(function()
		template.Visible = false
		local container = template:Clone()
		container.Name = "SeaLobbyButton"
		container.Visible = true
		container.LayoutOrder = 6
		container.BackgroundTransparency = 1
		container.Parent = rightFrame

		local imageButton = container:FindFirstChild("ImageButton")
		local label = container:FindFirstChild("TextLabel")

		if imageButton then
			imageButton.Image = "rbxassetid://115731468843440"
			imageButton.BackgroundTransparency = 1
			imageButton.Visible = true

			imageButton.MouseButton1Click:Connect(function()
				print("[SEA LOBBY HUD] cloned button clicked")
				if isOpen then
					closeWindow()
				else
					openWindow()
				end
			end)
		else
			error("ImageButton missing from template")
		end

		if label then
			label.Visible = true
			label.Text = "Base"
		end
		print("[SEA LOBBY HUD] cloned button created successfully and parented to rightFrame")
	end)

	if not ok then
		warn("[SEA LOBBY] Failed to clone template, creating manually: " .. tostring(err))
		local partial = rightFrame:FindFirstChild("SeaLobbyButton")
		if partial then partial:Destroy() end
		createManualHudButton(rightFrame)
	end
end


createHudButton()

-- Safely retrieve remotes in background
task.spawn(function()
	local remotesFolder = ReplicatedStorage:WaitForChild(Config.REMOTE_FOLDER, 10)
	if remotesFolder then
		requestSeaEvent = remotesFolder:WaitForChild(Config.REMOTE_REQUEST_SEA, 5)
		joinByCodeEvent = remotesFolder:WaitForChild(Config.REMOTE_JOIN_CODE, 5)
		setShareCodeEvent = remotesFolder:WaitForChild(Config.REMOTE_SET_SHARE_CODE, 5)
		returnToBaseEvent = remotesFolder:WaitForChild(Config.REMOTE_RETURN_BASE, 5)
		clientNotificationEvent = remotesFolder:WaitForChild(Config.REMOTE_CLIENT_NOTIFICATION, 5)
		getInfoFunction = remotesFolder:WaitForChild(Config.REMOTE_GET_INFO, 5)

		-- Connect notification listener if available
		if clientNotificationEvent then
			clientNotificationEvent.OnClientEvent:Connect(function(payload)
				if type(payload) ~= "table" then
					return
				end

				if payload.IsError == true and SeaTeleportTransition and not Config.IsSeaPlace(game.PlaceId) then
					SeaTeleportTransition.Cancel()
				end

				setStatus(payload.Message or "", payload.IsError == true)
				pcall(function()
					StarterGui:SetCore("SendNotification", {
						Title = payload.Title or "Sea Lobby",
						Text = payload.Message or "",
						Duration = 4,
					})
				end)

				task.delay(0.4, refreshInfo)
			end)
		end
	else
		warn("[SEA LOBBY CLIENT] Remote folder not found. Running in offline/disconnected state.")
	end

	refreshInfo()
end)

task.spawn(function()
	while true do
		task.wait(3)
		if isOpen then
			refreshInfo()
		end
	end
end)

print("[SEA LOBBY CLIENT] Loaded")
end

function SeaLobbyController:KnitInit() end

function SeaLobbyController:Open()
	if openLobbyWindow then
		openLobbyWindow()
	end
end

function SeaLobbyController:Close()
	if closeLobbyWindow then
		closeLobbyWindow()
	end
end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[SeaLobbyController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function SeaLobbyController:KnitStart()
    startUiBlock("SeaLobbyLegacy", runSeaLobbyLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[SEALOBBYCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function SeaLobbyController:Destroy() self._trove:Destroy() end
return SeaLobbyController
