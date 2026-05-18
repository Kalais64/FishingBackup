-- Legacy module wrapper (auto-generated)
return function()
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
local ReplicatedStorage = game:GetService("ReplicatedStorage")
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

local toggleDebugEvent = ReplicatedStorage:FindFirstChild("ToggleAquariumDebug")
if not toggleDebugEvent then
	toggleDebugEvent = Instance.new("BindableEvent")
	toggleDebugEvent.Name = "ToggleAquariumDebug"
	toggleDebugEvent.Parent = ReplicatedStorage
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
