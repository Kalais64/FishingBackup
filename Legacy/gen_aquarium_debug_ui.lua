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

local function createCorner(parent, radiusScale)
	local corner = Instance.new("UICorner")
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

	return btn
end

local StarterGui = game:GetService("StarterGui")
local existing = StarterGui:FindFirstChild("AquariumDebugGUI")
if existing then existing:Destroy() end

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AquariumDebugGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 100
screenGui.Parent = StarterGui

local debugWindow = Instance.new("Frame")
debugWindow.Name = "DebugWindow"
debugWindow.Size = UDim2.fromScale(0.6, 0.6)
debugWindow.Position = UDim2.fromScale(0.5, 0.5)
debugWindow.AnchorPoint = Vector2.new(0.5, 0.5)
debugWindow.BackgroundColor3 = DEBUG_COLORS.Background
debugWindow.BorderSizePixel = 0
debugWindow.Visible = false
debugWindow.Parent = screenGui
createCorner(debugWindow, 0.03)
createStroke(debugWindow, DEBUG_COLORS.Border, 2)

local windowAspect = Instance.new("UIAspectRatioConstraint")
windowAspect.AspectRatio = 1.4
windowAspect.Parent = debugWindow

local shadow = Instance.new("ImageLabel")
shadow.Name = "Shadow"
shadow.Size = UDim2.new(1, 40, 1, 40)
shadow.Position = UDim2.new(0.5, 0, 0.5, 0)
shadow.AnchorPoint = Vector2.new(0.5, 0.5)
shadow.BackgroundTransparency = 1
shadow.ImageColor3 = Color3.fromRGB(0, 0, 0)
shadow.ImageTransparency = 0.5
shadow.Image = "rbxassetid://5028857084"
shadow.ZIndex = -1
shadow.Parent = debugWindow

local headerBar = Instance.new("Frame")
headerBar.Name = "Header"
headerBar.Size = UDim2.fromScale(1, 0.088)
headerBar.BackgroundColor3 = DEBUG_COLORS.Header
headerBar.BorderSizePixel = 0
headerBar.Parent = debugWindow
createCorner(headerBar, 0.3)

local headerFix = Instance.new("Frame")
headerFix.Size = UDim2.new(1, 0, 0.5, 0)
headerFix.Position = UDim2.fromScale(0, 0.5)
headerFix.BackgroundColor3 = DEBUG_COLORS.Header
headerFix.BorderSizePixel = 0
headerFix.Parent = headerBar

local headerTitle = createTextLabel({
	Parent = headerBar,
	Text = "🛠️ Aquarium Debug System",
	TextSize = 18,
	TextColor3 = DEBUG_COLORS.Accent,
	Size = UDim2.fromScale(0.8, 1),
	Position = UDim2.fromScale(0.02, 0),
})
headerTitle.Name = "TitleLabel"
headerTitle.Font = Enum.Font.GothamBold

local closeBtn = Instance.new("TextButton")
closeBtn.Name = "CloseButton"
closeBtn.Size = UDim2.fromScale(0.06, 0.7)
closeBtn.Position = UDim2.fromScale(0.98, 0.5)
closeBtn.AnchorPoint = Vector2.new(1, 0.5)
closeBtn.BackgroundColor3 = DEBUG_COLORS.Danger
closeBtn.Font = Enum.Font.GothamBold
closeBtn.TextScaled = true
closeBtn.TextColor3 = DEBUG_COLORS.Text
closeBtn.Text = "✕"
closeBtn.AutoButtonColor = false
closeBtn.Parent = headerBar
createCorner(closeBtn, 0.3)

local closeConstraint = Instance.new("UITextSizeConstraint")
closeConstraint.MaxTextSize = 16
closeConstraint.MinTextSize = 1
closeConstraint.Parent = closeBtn

local optionsFrame = Instance.new("Frame")
optionsFrame.Name = "OptionsFrame"
optionsFrame.Size = UDim2.fromScale(0.98, 0.08)
optionsFrame.Position = UDim2.fromScale(0.01, 0.1)
optionsFrame.BackgroundTransparency = 1
optionsFrame.BorderSizePixel = 0
optionsFrame.Parent = debugWindow

local optLayout = Instance.new("UIListLayout")
optLayout.FillDirection = Enum.FillDirection.Horizontal
optLayout.SortOrder = Enum.SortOrder.LayoutOrder
optLayout.Padding = UDim.new(0.02, 0)
optLayout.Parent = optionsFrame

local togglePromptBtn = createButton({
	Parent = optionsFrame,
	Text = "🌐 Prompts: ON",
	TextSize = 12,
	Size = UDim2.fromScale(0.18, 1),
	BackgroundColor3 = DEBUG_COLORS.ToggleOn,
})
togglePromptBtn.Name = "TogglePromptBtn"

local toggleBBoxBtn = createButton({
	Parent = optionsFrame,
	Text = "📦 BBox: OFF",
	TextSize = 12,
	Size = UDim2.fromScale(0.18, 1),
	BackgroundColor3 = DEBUG_COLORS.ToggleOff,
})
toggleBBoxBtn.Name = "ToggleBBoxBtn"

local toggleLabelBtn = createButton({
	Parent = optionsFrame,
	Text = "🏷️ Labels: OFF",
	TextSize = 12,
	Size = UDim2.fromScale(0.18, 1),
	BackgroundColor3 = DEBUG_COLORS.ToggleOff,
})
toggleLabelBtn.Name = "ToggleLabelBtn"

local goToBaseBtn = createButton({
	Parent = optionsFrame,
	Text = "🏠 Go To Base",
	TextSize = 12,
	Size = UDim2.fromScale(0.18, 1),
	BackgroundColor3 = DEBUG_COLORS.ButtonBg,
	HoverColor = DEBUG_COLORS.Accent,
})
goToBaseBtn.Name = "GoToBaseBtn"

local refreshBtn = createButton({
	Parent = optionsFrame,
	Text = "🔄 Refresh List",
	TextSize = 12,
	Size = UDim2.fromScale(0.18, 1),
	BackgroundColor3 = DEBUG_COLORS.ButtonBg,
	HoverColor = DEBUG_COLORS.Success,
})
refreshBtn.Name = "RefreshBtn"
refreshBtn.LayoutOrder = 100

local statusLabel = createTextLabel({
	Parent = debugWindow,
	Text = "",
	TextSize = 13,
	TextColor3 = DEBUG_COLORS.TextDim,
	Size = UDim2.fromScale(0.98, 0.04),
	Position = UDim2.fromScale(0.01, 0.19),
})
statusLabel.Name = "StatusLabel"
statusLabel.TextXAlignment = Enum.TextXAlignment.Left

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

for i, col in ipairs(columns) do
	local lbl = createTextLabel({
		Parent = columnHeader,
		Text = col.Text,
		TextSize = 11,
		TextColor3 = DEBUG_COLORS.Accent,
		Size = col.Size,
		Position = col.Pos,
	})
	lbl.Name = "Col_" .. tostring(i)
	lbl.Font = Enum.Font.GothamBold
end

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

local goToBasePopup = Instance.new("Frame")
goToBasePopup.Name = "GoToBasePopup"
goToBasePopup.Size = UDim2.fromScale(0.4, 0.6)
goToBasePopup.Position = UDim2.fromScale(0.5, 0.5)
goToBasePopup.AnchorPoint = Vector2.new(0.5, 0.5)
goToBasePopup.BackgroundColor3 = DEBUG_COLORS.Panel
goToBasePopup.BorderSizePixel = 0
goToBasePopup.Visible = false
goToBasePopup.ZIndex = 20
goToBasePopup.Parent = screenGui
createCorner(goToBasePopup, 0.03)
createStroke(goToBasePopup, DEBUG_COLORS.Border, 1.5)

local popupAspect = Instance.new("UIAspectRatioConstraint")
popupAspect.AspectRatio = 1
popupAspect.Parent = goToBasePopup

local popupHeader = Instance.new("Frame")
popupHeader.Name = "Header"
popupHeader.Size = UDim2.fromScale(1, 0.09)
popupHeader.BackgroundColor3 = DEBUG_COLORS.Header
popupHeader.BorderSizePixel = 0
popupHeader.ZIndex = 21
popupHeader.Parent = goToBasePopup
createCorner(popupHeader, 0.3)
local popupHeaderFix = Instance.new("Frame")
popupHeaderFix.Size = UDim2.fromScale(1, 0.5)
popupHeaderFix.Position = UDim2.fromScale(0, 0.5)
popupHeaderFix.BackgroundColor3 = DEBUG_COLORS.Header
popupHeaderFix.BorderSizePixel = 0
popupHeaderFix.ZIndex = 21
popupHeaderFix.Parent = popupHeader

local popupTitle = createTextLabel({
	Parent = popupHeader,
	Text = "🏠 Pilih Base Tujuan",
	TextSize = 16,
	TextColor3 = DEBUG_COLORS.Text,
	Size = UDim2.fromScale(0.8, 1),
	Position = UDim2.fromScale(0.04, 0),
})
popupTitle.Name = "TitleLabel"
popupTitle.Font = Enum.Font.GothamBold
popupTitle.ZIndex = 22

local popupCloseBtn = Instance.new("TextButton")
popupCloseBtn.Name = "CloseButton"
popupCloseBtn.Size = UDim2.fromScale(0.06, 0.7)
popupCloseBtn.Position = UDim2.fromScale(0.98, 0.5)
popupCloseBtn.AnchorPoint = Vector2.new(1, 0.5)
popupCloseBtn.BackgroundColor3 = DEBUG_COLORS.Danger
popupCloseBtn.Font = Enum.Font.GothamBold
popupCloseBtn.TextScaled = true
popupCloseBtn.TextColor3 = DEBUG_COLORS.Text
popupCloseBtn.Text = "✕"
popupCloseBtn.AutoButtonColor = false
popupCloseBtn.ZIndex = 22
popupCloseBtn.Parent = popupHeader
createCorner(popupCloseBtn, 0.3)

local popupCloseConstraint = Instance.new("UITextSizeConstraint")
popupCloseConstraint.MaxTextSize = 16
popupCloseConstraint.MinTextSize = 1
popupCloseConstraint.Parent = popupCloseBtn

local popupSearchBox = Instance.new("TextBox")
popupSearchBox.Name = "SearchBox"
popupSearchBox.Size = UDim2.fromScale(0.96, 0.065)
popupSearchBox.Position = UDim2.fromScale(0.02, 0.11)
popupSearchBox.BackgroundColor3 = DEBUG_COLORS.ButtonBg
popupSearchBox.Font = Enum.Font.Gotham
popupSearchBox.TextScaled = true
popupSearchBox.TextColor3 = DEBUG_COLORS.Text
popupSearchBox.PlaceholderText = "🔍 Cari base (PlotId / nama)..."
popupSearchBox.PlaceholderColor3 = DEBUG_COLORS.TextDim
popupSearchBox.Text = ""
popupSearchBox.ClearTextOnFocus = false
popupSearchBox.ZIndex = 22
popupSearchBox.Parent = goToBasePopup
createCorner(popupSearchBox, 0.2)
createStroke(popupSearchBox, DEBUG_COLORS.Accent, 1)

local searchConstraint = Instance.new("UITextSizeConstraint")
searchConstraint.MaxTextSize = 12
searchConstraint.MinTextSize = 1
searchConstraint.Parent = popupSearchBox

local popupScroll = Instance.new("ScrollingFrame")
popupScroll.Name = "PopupScroll"
popupScroll.Size = UDim2.fromScale(0.96, 0.75)
popupScroll.Position = UDim2.fromScale(0.02, 0.19)
popupScroll.BackgroundTransparency = 1
popupScroll.BorderSizePixel = 0
popupScroll.ScrollBarThickness = 4
popupScroll.ScrollBarImageColor3 = DEBUG_COLORS.Accent
popupScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
popupScroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
popupScroll.ZIndex = 21
popupScroll.Parent = goToBasePopup

local popupScrollLayout = Instance.new("UIListLayout")
popupScrollLayout.FillDirection = Enum.FillDirection.Vertical
popupScrollLayout.SortOrder = Enum.SortOrder.LayoutOrder
popupScrollLayout.Padding = UDim.new(0, 3)
popupScrollLayout.Parent = popupScroll

local popupPadding = Instance.new("UIPadding")
popupPadding.PaddingTop = UDim.new(0, 2)
popupPadding.PaddingBottom = UDim.new(0, 4)
popupPadding.Parent = popupScroll

local transferStatusLabel = createTextLabel({
	Parent = goToBasePopup,
	Text = "",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.Success,
	Size = UDim2.fromScale(0.96, 0.05),
	Position = UDim2.fromScale(0.02, 0.94),
})
transferStatusLabel.Name = "StatusLabel"
transferStatusLabel.ZIndex = 22
transferStatusLabel.TextXAlignment = Enum.TextXAlignment.Center

-- Create Templates List
local templatesFolder = Instance.new("Folder")
templatesFolder.Name = "Templates"
templatesFolder.Parent = screenGui

local popRow = Instance.new("Frame")
popRow.Name = "PopupRowTemplate"
popRow.Size = UDim2.new(1, 0, 0, 38)
popRow.BackgroundColor3 = DEBUG_COLORS.Row
popRow.BorderSizePixel = 0
popRow.ZIndex = 22
popRow.Parent = templatesFolder
createCorner(popRow, 0.1)

local badgeBg = Instance.new("Frame")
badgeBg.Name = "BadgeBg"
badgeBg.Size = UDim2.fromScale(0.12, 0.6)
badgeBg.Position = UDim2.fromScale(0.02, 0.5)
badgeBg.AnchorPoint = Vector2.new(0, 0.5)
badgeBg.BackgroundColor3 = DEBUG_COLORS.Accent
badgeBg.BackgroundTransparency = 0.75
badgeBg.BorderSizePixel = 0
badgeBg.ZIndex = 23
badgeBg.Parent = popRow
createCorner(badgeBg, 0.2)

local badgeLabel = createTextLabel({
	Parent = badgeBg,
	Text = "PlotId",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.Accent,
	Size = UDim2.fromScale(1, 1),
})
badgeLabel.Name = "BadgeLabel"
badgeLabel.Font = Enum.Font.GothamBold
badgeLabel.TextXAlignment = Enum.TextXAlignment.Center
badgeLabel.ZIndex = 24

local ownerLbl = createTextLabel({
	Parent = popRow,
	Text = "Owner",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.Text,
	Size = UDim2.fromScale(0.4, 1),
	Position = UDim2.fromScale(0.16, 0),
})
ownerLbl.Name = "OwnerLabel"
ownerLbl.Font = Enum.Font.Gotham
ownerLbl.ZIndex = 23

local tpPopBtn = createButton({
	Parent = popRow,
	Text = "📍 TP",
	TextSize = 11,
	Size = UDim2.fromScale(0.12, 0.7),
	Position = UDim2.fromScale(0.85, 0.5),
	BackgroundColor3 = DEBUG_COLORS.ButtonBg,
	HoverColor = DEBUG_COLORS.Accent,
})
tpPopBtn.Name = "TpBtn"
tpPopBtn.AnchorPoint = Vector2.new(0, 0.5)
tpPopBtn.ZIndex = 23

local transferBtn = createButton({
	Parent = popRow,
	Text = "🔄 Transfer",
	TextSize = 10,
	Size = UDim2.fromScale(0.18, 0.7),
	Position = UDim2.fromScale(0.65, 0.5),
	BackgroundColor3 = DEBUG_COLORS.Success,
	HoverColor = DEBUG_COLORS.ButtonHover,
})
transferBtn.Name = "TransferBtn"
transferBtn.AnchorPoint = Vector2.new(0, 0.5)
transferBtn.BackgroundTransparency = 0.7
transferBtn.TextColor3 = DEBUG_COLORS.Success
transferBtn.ZIndex = 23

local row = Instance.new("Frame")
row.Name = "PlotRowTemplate"
row.Size = UDim2.new(1, 0, 0, 34)
row.BackgroundColor3 = DEBUG_COLORS.Row
row.BorderSizePixel = 0
row.Parent = templatesFolder
createCorner(row, 0.1)

local indexLbl = createTextLabel({
	Parent = row,
	Text = "1",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.TextDim,
	Size = UDim2.fromScale(0.04, 1),
	Position = UDim2.fromScale(0.01, 0),
})
indexLbl.Name = "IndexLabel"

local plotIdLbl = createTextLabel({
	Parent = row,
	Text = "PlotId",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.Accent,
	Size = UDim2.fromScale(0.1, 1),
	Position = UDim2.fromScale(0.05, 0),
})
plotIdLbl.Name = "PlotIdLabel"
plotIdLbl.Font = Enum.Font.GothamBold

local ownerRowLbl = createTextLabel({
	Parent = row,
	Text = "Owner",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.Text,
	Size = UDim2.fromScale(0.15, 1),
	Position = UDim2.fromScale(0.16, 0),
})
ownerRowLbl.Name = "OwnerLabel"

local posLbl = createTextLabel({
	Parent = row,
	Text = "Position",
	TextSize = 11,
	TextColor3 = DEBUG_COLORS.TextDim,
	Size = UDim2.fromScale(0.2, 1),
	Position = UDim2.fromScale(0.32, 0),
})
posLbl.Name = "PosLabel"

local bboxLbl = createTextLabel({
	Parent = row,
	Text = "✅",
	TextSize = 14,
	Size = UDim2.fromScale(0.06, 1),
	Position = UDim2.fromScale(0.53, 0),
})
bboxLbl.Name = "BBoxLabel"
bboxLbl.TextXAlignment = Enum.TextXAlignment.Center

local promptLbl = createTextLabel({
	Parent = row,
	Text = "✅",
	TextSize = 14,
	TextColor3 = DEBUG_COLORS.Success,
	Size = UDim2.fromScale(0.07, 1),
	Position = UDim2.fromScale(0.6, 0),
})
promptLbl.Name = "PromptLabel"
promptLbl.TextXAlignment = Enum.TextXAlignment.Center

local fishLbl = createTextLabel({
	Parent = row,
	Text = "0",
	TextSize = 12,
	TextColor3 = DEBUG_COLORS.TextDim,
	Size = UDim2.fromScale(0.06, 1),
	Position = UDim2.fromScale(0.68, 0),
})
fishLbl.Name = "FishLabel"
fishLbl.TextXAlignment = Enum.TextXAlignment.Center

local tpBtn = createButton({
	Parent = row,
	Text = "📍 TP",
	TextSize = 11,
	Size = UDim2.fromScale(0.1, 0.7),
	Position = UDim2.fromScale(0.75, 0.15),
	BackgroundColor3 = DEBUG_COLORS.ButtonBg,
	HoverColor = DEBUG_COLORS.Accent,
})
tpBtn.Name = "TpBtn"

local selectBtn = createButton({
	Parent = row,
	Text = "🔍 Select",
	TextSize = 11,
	Size = UDim2.fromScale(0.12, 0.7),
	Position = UDim2.fromScale(0.86, 0.15),
	BackgroundColor3 = DEBUG_COLORS.ButtonBg,
	HoverColor = DEBUG_COLORS.Success,
})
selectBtn.Name = "SelectBtn"

print("AquariumDebugGUI generated successfully in StarterGui")
