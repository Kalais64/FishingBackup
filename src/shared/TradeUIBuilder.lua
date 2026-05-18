--[[
    TRADE UI BUILDER
    Shared helper module that creates all UI elements for the Trade System.
    Called by TradeController.client.lua
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TradeConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TradeConfig"))
local FishConfig  = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishConfig"))

local C = TradeConfig.Colors
local Builder = {}

-- PRIMITIVES
function Builder.corner(r, parent)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(0, r)
	c.Parent = parent
	return c
end

function Builder.cornerScale(scale, parent)
	local c = Instance.new("UICorner")
	c.CornerRadius = UDim.new(scale, 0)
	c.Parent = parent
	return c
end

function Builder.stroke(color, thick, parent)
	local s = Instance.new("UIStroke")
	s.Color = color
	s.Thickness = thick
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	return s
end

-- White gradient stroke (house style for main panels)
function Builder.mainStroke(parent)
	local s = Instance.new("UIStroke")
	s.Name = "MainStroke"
	s.Color = Color3.fromRGB(255, 255, 255)
	s.Thickness = 4
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Contextual
	s.Parent = parent
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(200,200,220)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(120,120,160)),
	})
	g.Rotation = 90
	g.Parent = s
	return s
end

-- Action stroke (teal outline, for primary buttons)
function Builder.tealStroke(parent)
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(160, 235, 220)
	s.Thickness = 1.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Danger stroke (pink outline, for close/cancel buttons)
function Builder.dangerStroke(parent)
	local s = Instance.new("UIStroke")
	s.Color = Color3.fromRGB(255, 150, 155)
	s.Thickness = 1.2
	s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	s.Parent = parent
	return s
end

-- Button gradient (same as FishCollection active tabs/buttons)
function Builder.buttonGradient(parent)
	local g = Instance.new("UIGradient")
	g.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(255,255,255)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(180,180,190)),
	})
	g.Rotation = 90
	g.Parent = parent
	return g
end

-- ImageButton close (house style: red X icon with gradient)
function Builder.closeButton(parent, size, position, zIndex)
	local btn = Instance.new("ImageButton")
	btn.Name = "CloseBtn"
	btn.AnchorPoint = Vector2.new(0, 0.5)
	btn.Size = size or UDim2.new(0.03125, 0, 0.434, 0)
	btn.Position = position or UDim2.new(0.958, 0, 0.5, 0)
	btn.BackgroundColor3 = C.Cancel
	btn.Image = "rbxassetid://6031094678"
	btn.ScaleType = Enum.ScaleType.Fit
	btn.BorderSizePixel = 0
	btn.ZIndex = zIndex or 33
	btn.Parent = parent
	Builder.cornerScale(0.267, btn)
	Builder.buttonGradient(btn)
	Builder.dangerStroke(btn)
	return btn
end

-- TextButton with ButtonLabel child (house style)
function Builder.styledButton(name, text, bgColor, parent, size, position, zIndex)
	local btn = Instance.new("TextButton")
	btn.Name = name
	btn.Size = size
	btn.Position = position or UDim2.new(0, 0, 0, 0)
	btn.BackgroundColor3 = bgColor
	btn.Text = ""
	btn.Font = Enum.Font.FredokaOne
	btn.BorderSizePixel = 0
	btn.ZIndex = zIndex or 33
	btn.Parent = parent
	Builder.cornerScale(0.142, btn)
	Builder.buttonGradient(btn)
	local lbl = Instance.new("TextLabel")
	lbl.Name = "ButtonLabel"
	lbl.Size = UDim2.new(1, 0, 1, 0)
	lbl.BackgroundTransparency = 1
	lbl.Text = text
	lbl.TextColor3 = C.Text
	lbl.TextScaled = true
	lbl.Font = Enum.Font.FredokaOne
	lbl.ZIndex = (zIndex or 33) + 1
	lbl.Parent = btn
	local tsc = Instance.new("UITextSizeConstraint")
	tsc.MaxTextSize = 16
	tsc.MinTextSize = 8
	tsc.Parent = lbl
	return btn
end

function Builder.padding(t, b, l, r, parent)
	local p = Instance.new("UIPadding")
	p.PaddingTop = UDim.new(0, t)
	p.PaddingBottom = UDim.new(0, b)
	p.PaddingLeft = UDim.new(0, l)
	p.PaddingRight = UDim.new(0, r)
	p.Parent = parent
	return p
end

-- SCREEN GUI
function Builder.createScreenGui(playerGui)
	local sg = Instance.new("ScreenGui")
	sg.Name = "TradeGUI"
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.DisplayOrder = 15
	sg.Parent = playerGui
	return sg
end

-- REQUEST POPUP
function Builder.createRequestPopup(screenGui)
	local overlay = Instance.new("Frame")
	overlay.Name = "RequestOverlay"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.BackgroundColor3 = C.Overlay
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 50
	overlay.Parent = screenGui

	local popup = Instance.new("Frame")
	popup.Name = "RequestPopup"
	popup.AnchorPoint = Vector2.new(0.5, 0.5)
	popup.Position = UDim2.new(0.5, 0, 0.5, 0)
	popup.Size = UDim2.new(0.3, 0, 0.35, 0)
	popup.BackgroundColor3 = C.Background
	popup.BackgroundTransparency = 0.03
	popup.BorderSizePixel = 0
	popup.ZIndex = 51
	popup.Parent = overlay
	Builder.cornerScale(0.0174, popup)
	Builder.mainStroke(popup)
	do
		local sc = Instance.new("UISizeConstraint")
		sc.MinSize = Vector2.new(280, 180)
		sc.MaxSize = Vector2.new(420, 260)
		sc.Parent = popup
		local arc = Instance.new("UIAspectRatioConstraint")
		arc.AspectRatio = 1.7
		arc.Parent = popup
	end

	-- Icon
	local icon = Instance.new("TextLabel")
	icon.Name = "Icon"
	icon.Size = UDim2.new(1, 0, 0.22, 0)
	icon.Position = UDim2.new(0, 0, 0.05, 0)
	icon.BackgroundTransparency = 1
	icon.Text = "🐟"
	icon.TextScaled = true
	icon.Font = Enum.Font.FredokaOne
	icon.TextColor3 = C.Accent
	icon.ZIndex = 52
	icon.Parent = popup
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 36
		tsc.MinTextSize = 16
		tsc.Parent = icon
	end

	-- Title
	local title = Instance.new("TextLabel")
	title.Name = "Title"
	title.Size = UDim2.new(0.85, 0, 0.12, 0)
	title.Position = UDim2.new(0.075, 0, 0.28, 0)
	title.BackgroundTransparency = 1
	title.Text = "Trade Request"
	title.TextColor3 = C.Text
	title.TextScaled = true
	title.Font = Enum.Font.FredokaOne
	title.ZIndex = 52
	title.Parent = popup
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 20
		tsc.MinTextSize = 10
		tsc.Parent = title
	end

	-- Message
	local msg = Instance.new("TextLabel")
	msg.Name = "Message"
	msg.Size = UDim2.new(0.85, 0, 0.15, 0)
	msg.Position = UDim2.new(0.075, 0, 0.4, 0)
	msg.BackgroundTransparency = 1
	msg.Text = ""
	msg.TextColor3 = C.TextSecondary
	msg.TextScaled = true
	msg.Font = Enum.Font.FredokaOne
	msg.TextWrapped = true
	msg.ZIndex = 52
	msg.Parent = popup
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 16
		tsc.MinTextSize = 9
		tsc.Parent = msg
	end

	-- Timer bar
	local timerBg = Instance.new("Frame")
	timerBg.Name = "TimerBg"
	timerBg.Size = UDim2.new(0.85, 0, 0.02, 0)
	timerBg.Position = UDim2.new(0.075, 0, 0.56, 0)
	timerBg.BackgroundColor3 = C.SlotEmpty
	timerBg.BorderSizePixel = 0
	timerBg.ZIndex = 52
	timerBg.Parent = popup
	Builder.corner(2, timerBg)

	local timerFill = Instance.new("Frame")
	timerFill.Name = "TimerFill"
	timerFill.Size = UDim2.new(1, 0, 1, 0)
	timerFill.BackgroundColor3 = C.Accent
	timerFill.BorderSizePixel = 0
	timerFill.ZIndex = 53
	timerFill.Parent = timerBg
	Builder.corner(2, timerFill)

	-- Buttons container
	local btnFrame = Instance.new("Frame")
	btnFrame.Name = "ButtonFrame"
	btnFrame.Size = UDim2.new(0.85, 0, 0.2, 0)
	btnFrame.Position = UDim2.new(0.075, 0, 0.62, 0)
	btnFrame.BackgroundTransparency = 1
	btnFrame.ZIndex = 52
	btnFrame.Parent = popup

	local btnLayout = Instance.new("UIListLayout")
	btnLayout.FillDirection = Enum.FillDirection.Horizontal
	btnLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	btnLayout.Padding = UDim.new(0.04, 0)
	btnLayout.Parent = btnFrame

	-- Accept button
	local acceptBtn = Builder.styledButton("AcceptBtn", "✅ Accept", C.Ready, btnFrame,
		UDim2.new(0.48, 0, 1, 0), nil, 53)
	Builder.tealStroke(acceptBtn)

	-- Decline button
	local declineBtn = Builder.styledButton("DeclineBtn", "❌ Decline", C.Cancel, btnFrame,
		UDim2.new(0.48, 0, 1, 0), nil, 53)
	Builder.dangerStroke(declineBtn)

	return overlay
end

-- TRADE SLOT
function Builder.createSlot(index, parentFrame, zBase)
	local slot = Instance.new("Frame")
	slot.Name = "Slot_" .. index
	slot.BackgroundColor3 = C.SlotEmpty
	slot.BackgroundTransparency = 0.40
	slot.BorderSizePixel = 0
	slot.ZIndex = zBase
	slot.Parent = parentFrame
	Builder.corner(8, slot)
	Builder.stroke(C.Border, 1, slot)

	local img = Instance.new("ImageLabel")
	img.Name = "FishImage"
	img.Size = UDim2.new(1, -12, 1, -26)
	img.Position = UDim2.new(0, 6, 0, 4)
	img.BackgroundTransparency = 1
	img.ScaleType = Enum.ScaleType.Fit
	img.ZIndex = zBase + 1
	img.Visible = false
	img.Parent = slot

	local countLabel = Instance.new("TextLabel")
	countLabel.Name = "CountLabel"
	countLabel.Size = UDim2.new(1, -4, 0, 16)
	countLabel.Position = UDim2.new(0, 2, 1, -18)
	countLabel.BackgroundTransparency = 1
	countLabel.Text = ""
	countLabel.TextColor3 = C.TextSecondary
	countLabel.TextSize = 11
	countLabel.Font = Enum.Font.FredokaOne
	countLabel.ZIndex = zBase + 1
	countLabel.Visible = false
	countLabel.Parent = slot

	local emptyIcon = Instance.new("TextLabel")
	emptyIcon.Name = "EmptyIcon"
	emptyIcon.Size = UDim2.new(1, 0, 1, 0)
	emptyIcon.BackgroundTransparency = 1
	emptyIcon.Text = "+"
	emptyIcon.TextColor3 = C.TextMuted
	emptyIcon.TextSize = 22
	emptyIcon.Font = Enum.Font.FredokaOne
	emptyIcon.ZIndex = zBase + 1
	emptyIcon.Parent = slot

	return slot
end

-- MAIN TRADE PANEL
function Builder.createMainTradePanel(screenGui)
	-- Overlay
	local overlay = Instance.new("Frame")
	overlay.Name = "TradeOverlay"
	overlay.Size = UDim2.new(1, 0, 1, 0)
	overlay.BackgroundColor3 = C.Overlay
	overlay.BackgroundTransparency = 0.45
	overlay.BorderSizePixel = 0
	overlay.Visible = false
	overlay.ZIndex = 30
	overlay.Parent = screenGui

	-- Main panel - responsive sizing
	local panel = Instance.new("Frame")
	panel.Name = "MainTradePanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.new(0.5, 0, 0.5, 0)
	panel.Size = UDim2.new(0.85, 0, 0.78, 0)
	panel.BackgroundColor3 = C.Background
	panel.BackgroundTransparency = 0.03
	panel.BorderSizePixel = 0
	panel.ZIndex = 31
	panel.ClipsDescendants = true
	panel.Parent = overlay
	Builder.cornerScale(0.018, panel)
	Builder.mainStroke(panel)

	-- Aspect ratio keeps the panel proportional on all screen sizes
	local arc = Instance.new("UIAspectRatioConstraint")
	arc.AspectRatio = 1.52
	arc.AspectType = Enum.AspectType.FitWithinMaxSize
	arc.DominantAxis = Enum.DominantAxis.Width
	arc.Parent = panel

	-- Size constraints as safety net
	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(580, 380)
	sc.MaxSize = Vector2.new(960, 640)
	sc.Parent = panel

	-- Header bar
	local header = Instance.new("Frame")
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0.08, 0)
	header.BackgroundColor3 = C.Header
	header.BackgroundTransparency = 0.03
	header.BorderSizePixel = 0
	header.ZIndex = 32
	header.Parent = panel
	Builder.cornerScale(0.217, header)

	-- bottom of header corners (square off the bottom edge)
	local hBot = Instance.new("Frame")
	hBot.Name = "HeaderBottom"
	hBot.Size = UDim2.new(1, 0, 0.5, 0)
	hBot.Position = UDim2.new(0, 0, 0.5, 0)
	hBot.BackgroundColor3 = C.Header
	hBot.BackgroundTransparency = 0.03
	hBot.BorderSizePixel = 0
	hBot.ZIndex = 32
	hBot.Parent = header

	local headerTitle = Instance.new("TextLabel")
	headerTitle.Name = "HeaderTitle"
	headerTitle.Size = UDim2.new(0.75, 0, 0.8, 0)
	headerTitle.Position = UDim2.new(0.03, 0, 0.1, 0)
	headerTitle.BackgroundTransparency = 1
	headerTitle.Text = "FISH TRADE"
	headerTitle.TextColor3 = C.Text
	headerTitle.TextScaled = true
	headerTitle.Font = Enum.Font.FredokaOne
	headerTitle.TextXAlignment = Enum.TextXAlignment.Left
	headerTitle.ZIndex = 33
	headerTitle.Parent = header
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 22
		tsc.MinTextSize = 10
		tsc.Parent = headerTitle
	end

	-- Close button (ImageButton with X icon, matching FishCollection)
	local closeBtn = Builder.closeButton(header,
		UDim2.new(0.03125, 0, 0.434, 0),
		UDim2.new(0.958, 0, 0.5, 0), 33)

	-- Content area
	local content = Instance.new("Frame")
	content.Name = "Content"
	content.Size = UDim2.new(0.94, 0, 0.72, 0)
	content.Position = UDim2.new(0.03, 0, 0.11, 0)
	content.BackgroundTransparency = 1
	content.ZIndex = 32
	content.Parent = panel

	-- MY SIDE
	local mySide = Instance.new("Frame")
	mySide.Name = "MySide"
	mySide.Size = UDim2.new(0.48, 0, 1, 0)
	mySide.BackgroundColor3 = C.PanelLight
	mySide.BackgroundTransparency = 0.55
	mySide.BorderSizePixel = 0
	mySide.ZIndex = 33
	mySide.Parent = content
	Builder.cornerScale(0.03, mySide)
	Builder.stroke(C.Border, 1, mySide)

	local myLabel = Instance.new("TextLabel")
	myLabel.Name = "Label"
	myLabel.Size = UDim2.new(1, 0, 0.1, 0)
	myLabel.BackgroundTransparency = 1
	myLabel.Text = "Your Offer"
	myLabel.TextColor3 = C.Accent
	myLabel.TextScaled = true
	myLabel.Font = Enum.Font.FredokaOne
	myLabel.ZIndex = 34
	myLabel.Parent = mySide
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 18
		tsc.MinTextSize = 10
		tsc.Parent = myLabel
	end

	local mySlotsFrame = Instance.new("Frame")
	mySlotsFrame.Name = "SlotsFrame"
	mySlotsFrame.Size = UDim2.new(0.94, 0, 0.85, 0)
	mySlotsFrame.Position = UDim2.new(0.03, 0, 0.12, 0)
	mySlotsFrame.BackgroundTransparency = 1
	mySlotsFrame.AutomaticSize = Enum.AutomaticSize.Y
	mySlotsFrame.ZIndex = 34
	mySlotsFrame.Parent = mySide

	local myGrid = Instance.new("UIGridLayout")
	myGrid.CellSize = UDim2.new(0.3, 0, 0, 72)
	myGrid.CellPadding = UDim2.new(0.02, 0, 0, 6)
	myGrid.SortOrder = Enum.SortOrder.LayoutOrder
	myGrid.Parent = mySlotsFrame

	for i = 1, TradeConfig.MaxTradeSlots do
		Builder.createSlot(i, mySlotsFrame, 35)
	end

	-- SEPARATOR
	local sep = Instance.new("Frame")
	sep.Name = "Separator"
	sep.Size = UDim2.new(0, 3, 0.8, 0)
	sep.AnchorPoint = Vector2.new(0.5, 0.5)
	sep.Position = UDim2.new(0.5, 0, 0.45, 0)
	sep.BackgroundColor3 = C.Separator
	sep.BorderSizePixel = 0
	sep.ZIndex = 33
	sep.Parent = content
	Builder.corner(2, sep)

	local sepIcon = Instance.new("TextLabel")
	sepIcon.Size = UDim2.new(0, 30, 0, 30)
	sepIcon.AnchorPoint = Vector2.new(0.5, 0.5)
	sepIcon.Position = UDim2.new(0.5, 0, 0.45, 0)
	sepIcon.BackgroundColor3 = C.Background
	sepIcon.Text = "⇄"
	sepIcon.TextColor3 = C.Accent
	sepIcon.TextScaled = true
	sepIcon.Font = Enum.Font.FredokaOne
	sepIcon.BorderSizePixel = 0
	sepIcon.ZIndex = 34
	sepIcon.Parent = content
	Builder.corner(15, sepIcon)

	-- THEIR SIDE
	local theirSide = Instance.new("Frame")
	theirSide.Name = "TheirSide"
	theirSide.Size = UDim2.new(0.48, 0, 1, 0)
	theirSide.Position = UDim2.new(0.52, 0, 0, 0)
	theirSide.BackgroundColor3 = C.PanelLight
	theirSide.BackgroundTransparency = 0.55
	theirSide.BorderSizePixel = 0
	theirSide.ZIndex = 33
	theirSide.Parent = content
	Builder.cornerScale(0.03, theirSide)
	Builder.stroke(C.Border, 1, theirSide)

	local theirLabel = Instance.new("TextLabel")
	theirLabel.Name = "Label"
	theirLabel.Size = UDim2.new(1, 0, 0.1, 0)
	theirLabel.BackgroundTransparency = 1
	theirLabel.Text = "Their Offer"
	theirLabel.TextColor3 = C.Warning
	theirLabel.TextScaled = true
	theirLabel.Font = Enum.Font.FredokaOne
	theirLabel.ZIndex = 34
	theirLabel.Parent = theirSide
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 18
		tsc.MinTextSize = 10
		tsc.Parent = theirLabel
	end

	local theirSlotsFrame = Instance.new("Frame")
	theirSlotsFrame.Name = "SlotsFrame"
	theirSlotsFrame.Size = UDim2.new(0.94, 0, 0.85, 0)
	theirSlotsFrame.Position = UDim2.new(0.03, 0, 0.12, 0)
	theirSlotsFrame.BackgroundTransparency = 1
	theirSlotsFrame.AutomaticSize = Enum.AutomaticSize.Y
	theirSlotsFrame.ZIndex = 34
	theirSlotsFrame.Parent = theirSide

	local theirGrid = Instance.new("UIGridLayout")
	theirGrid.CellSize = UDim2.new(0.3, 0, 0, 72)
	theirGrid.CellPadding = UDim2.new(0.02, 0, 0, 6)
	theirGrid.SortOrder = Enum.SortOrder.LayoutOrder
	theirGrid.Parent = theirSlotsFrame

	for i = 1, TradeConfig.MaxTradeSlots do
		Builder.createSlot(i, theirSlotsFrame, 35)
	end

	-- BOTTOM BAR
	local bottomBar = Instance.new("Frame")
	bottomBar.Name = "BottomBar"
	bottomBar.Size = UDim2.new(0.94, 0, 0.1, 0)
	bottomBar.Position = UDim2.new(0.03, 0, 0.87, 0)
	bottomBar.BackgroundTransparency = 1
	bottomBar.ZIndex = 32
	bottomBar.Parent = panel

	-- Countdown label
	local countdownLabel = Instance.new("TextLabel")
	countdownLabel.Name = "CountdownLabel"
	countdownLabel.Size = UDim2.new(0.3, 0, 1, 0)
	countdownLabel.AnchorPoint = Vector2.new(0.5, 0)
	countdownLabel.Position = UDim2.new(0.5, 0, 0, 0)
	countdownLabel.BackgroundTransparency = 1
	countdownLabel.Text = ""
	countdownLabel.TextColor3 = C.Warning
	countdownLabel.TextScaled = true
	countdownLabel.Font = Enum.Font.FredokaOne
	countdownLabel.ZIndex = 33
	countdownLabel.Parent = bottomBar
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 20
		tsc.MinTextSize = 10
		tsc.Parent = countdownLabel
	end

	-- Ready button
	local readyBtn = Builder.styledButton("ReadyBtn", "🔒 Ready", C.Ready, bottomBar,
		UDim2.new(0.28, 0, 0.85, 0), UDim2.new(0, 0, 0.075, 0), 33)
	Builder.tealStroke(readyBtn)

	-- Cancel button
	local cancelBtn = Builder.styledButton("CancelBtn", "❌ Cancel", C.Cancel, bottomBar,
		UDim2.new(0.24, 0, 0.85, 0), UDim2.new(0.76, 0, 0.075, 0), 33)
	Builder.dangerStroke(cancelBtn)

	return overlay
end

-- INVENTORY PICKER PANEL
function Builder.createInventoryPicker(screenGui)
	local picker = Instance.new("Frame")
	picker.Name = "InventoryPicker"
	picker.AnchorPoint = Vector2.new(0.5, 0.5)
	picker.Position = UDim2.new(0.5, 0, 0.5, 0)
	picker.Size = UDim2.new(0.5, 0, 0.6, 0)
	picker.BackgroundColor3 = C.Background
	picker.BackgroundTransparency = 0.03
	picker.BorderSizePixel = 0
	picker.Visible = false
	picker.ZIndex = 60
	picker.Parent = screenGui
	Builder.cornerScale(0.0174, picker)
	Builder.mainStroke(picker)

	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(300, 200)
	sc.MaxSize = Vector2.new(600, 500)
	sc.Parent = picker

	local parc = Instance.new("UIAspectRatioConstraint")
	parc.AspectRatio = 1.111
	parc.Parent = picker

	-- Header
	local hdr = Instance.new("TextLabel")
	hdr.Name = "Header"
	hdr.Size = UDim2.new(1, 0, 0.08, 0)
	hdr.BackgroundColor3 = C.Header
	hdr.BackgroundTransparency = 0.03
	hdr.Text = "SELECT FISH"
	hdr.TextColor3 = C.Text
	hdr.TextScaled = true
	hdr.Font = Enum.Font.FredokaOne
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.BorderSizePixel = 0
	hdr.ZIndex = 61
	hdr.Parent = picker
	Builder.cornerScale(0.217, hdr)
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 20
		tsc.MinTextSize = 9
		tsc.Parent = hdr
	end

	-- Close button (small ImageButton)
	local closePickerBtn = Builder.closeButton(picker,
		UDim2.new(0.055, 0, 0.055, 0),
		UDim2.new(0.935, 0, 0.04, 0), 62)
	closePickerBtn.Name = "ClosePickerBtn"

	-- Scroll
	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "FishScroll"
	scroll.Size = UDim2.new(0.94, 0, 0.87, 0)
	scroll.Position = UDim2.new(0.03, 0, 0.1, 0)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = C.Border
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 61
	scroll.Parent = picker

	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 80, 0, 100)
	grid.CellPadding = UDim2.new(0, 6, 0, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	return picker
end

-- TOOLTIP
function Builder.createTooltip(screenGui)
	local tip = Instance.new("Frame")
	tip.Name = "Tooltip"
	tip.Size = UDim2.new(0, 200, 0, 90)
	tip.BackgroundColor3 = C.Panel
	tip.BorderSizePixel = 0
	tip.Visible = false
	tip.ZIndex = 100
	tip.Parent = screenGui
	Builder.corner(8, tip)
	Builder.stroke(C.Border, 1, tip)

	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "FishName"
	nameLabel.Size = UDim2.new(1, -10, 0, 22)
	nameLabel.Position = UDim2.new(0, 8, 0, 6)
	nameLabel.BackgroundTransparency = 1
	nameLabel.TextColor3 = C.Text
	nameLabel.TextSize = 14
	nameLabel.Font = Enum.Font.FredokaOne
	nameLabel.TextXAlignment = Enum.TextXAlignment.Left
	nameLabel.ZIndex = 101
	nameLabel.Parent = tip

	local rarityLabel = Instance.new("TextLabel")
	rarityLabel.Name = "Rarity"
	rarityLabel.Size = UDim2.new(1, -10, 0, 18)
	rarityLabel.Position = UDim2.new(0, 8, 0, 28)
	rarityLabel.BackgroundTransparency = 1
	rarityLabel.TextSize = 12
	rarityLabel.Font = Enum.Font.FredokaOne
	rarityLabel.TextXAlignment = Enum.TextXAlignment.Left
	rarityLabel.ZIndex = 101
	rarityLabel.Parent = tip

	local priceLabel = Instance.new("TextLabel")
	priceLabel.Name = "Price"
	priceLabel.Size = UDim2.new(1, -10, 0, 18)
	priceLabel.Position = UDim2.new(0, 8, 0, 48)
	priceLabel.BackgroundTransparency = 1
	priceLabel.TextColor3 = C.TextSecondary
	priceLabel.TextSize = 12
	priceLabel.Font = Enum.Font.FredokaOne
	priceLabel.TextXAlignment = Enum.TextXAlignment.Left
	priceLabel.ZIndex = 101
	priceLabel.Parent = tip

	local countInfoLabel = Instance.new("TextLabel")
	countInfoLabel.Name = "CountInfo"
	countInfoLabel.Size = UDim2.new(1, -10, 0, 18)
	countInfoLabel.Position = UDim2.new(0, 8, 0, 66)
	countInfoLabel.BackgroundTransparency = 1
	countInfoLabel.TextColor3 = C.TextMuted
	countInfoLabel.TextSize = 11
	countInfoLabel.Font = Enum.Font.FredokaOne
	countInfoLabel.TextXAlignment = Enum.TextXAlignment.Left
	countInfoLabel.ZIndex = 101
	countInfoLabel.Parent = tip

	return tip
end

-- PLAYER PICKER (for sending trade requests)
function Builder.createPlayerPicker(screenGui)
	local frame = Instance.new("Frame")
	frame.Name = "PlayerPicker"
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.new(0.5, 0, 0.5, 0)
	frame.Size = UDim2.new(0.3, 0, 0.55, 0)
	frame.BackgroundColor3 = C.Background
	frame.BackgroundTransparency = 0.03
	frame.BorderSizePixel = 0
	frame.Visible = false
	frame.ZIndex = 45
	frame.Parent = screenGui
	Builder.cornerScale(0.0174, frame)
	Builder.mainStroke(frame)
	do
		local ppSC = Instance.new("UISizeConstraint")
		ppSC.MinSize = Vector2.new(280, 300)
		ppSC.MaxSize = Vector2.new(400, 440)
		ppSC.Parent = frame
	end

	local hdr = Instance.new("TextLabel")
	hdr.Name = "Header"
	hdr.Size = UDim2.new(1, 0, 0.08, 0)
	hdr.BackgroundColor3 = C.Header
	hdr.BackgroundTransparency = 0.03
	hdr.Text = "TRADE WITH..."
	hdr.TextColor3 = C.Text
	hdr.TextScaled = true
	hdr.Font = Enum.Font.FredokaOne
	hdr.TextXAlignment = Enum.TextXAlignment.Left
	hdr.BorderSizePixel = 0
	hdr.ZIndex = 46
	hdr.Parent = frame
	Builder.cornerScale(0.217, hdr)
	do
		local tsc = Instance.new("UITextSizeConstraint")
		tsc.MaxTextSize = 20
		tsc.MinTextSize = 10
		tsc.Parent = hdr
	end

	local closeBtn = Builder.closeButton(frame,
		UDim2.new(0.055, 0, 0.055, 0),
		UDim2.new(0.935, 0, 0.04, 0), 47)
	closeBtn.Name = "ClosePicker"

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "PlayerScroll"
	scroll.Size = UDim2.new(0.94, 0, 0.87, 0)
	scroll.Position = UDim2.new(0.03, 0, 0.1, 0)
	scroll.BackgroundTransparency = 1
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 5
	scroll.ScrollBarImageColor3 = C.Border
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 46
	scroll.Parent = frame

	local layout = Instance.new("UIListLayout")
	layout.Padding = UDim.new(0, 6)
	layout.SortOrder = Enum.SortOrder.LayoutOrder
	layout.Parent = scroll

	return frame
end

-- TRADE BUTTON (HUD)
function Builder.createTradeHudButton(screenGui)
	local Players = game:GetService("Players")
	local playerGui = Players.LocalPlayer:WaitForChild("PlayerGui")

	local hudGui = playerGui:WaitForChild("HUD", 10)
	local leftFrame = hudGui and hudGui:FindFirstChild("Left")
	local buttonTemplate = leftFrame and leftFrame:FindFirstChild("ButtonTemplate")

	if buttonTemplate then
		-- Pakai template HUD yang sama seperti Music/Settings/Vibe (kiri)
		local buttonContainer = buttonTemplate:Clone()
		buttonContainer.Name = "TradeButton"
		buttonContainer.Visible = true
		buttonContainer.LayoutOrder = 1
		buttonContainer.BackgroundTransparency = 1
		buttonContainer.Parent = leftFrame

		local imageButton = buttonContainer:FindFirstChild("ImageButton")
		local buttonText = buttonContainer:FindFirstChild("TextLabel")

		if imageButton then
			imageButton.Image = "rbxassetid://137354961189938"
			imageButton.BackgroundTransparency = 1
		end

		if buttonText then
			buttonText.Text = "Trade"
		end

		return imageButton or buttonContainer
	else
		-- Fallback jika HUD template tidak ditemukan
		warn("[TRADE] HUD Left template not found, using fallback button")
		local btn = Instance.new("TextButton")
		btn.Name = "TradeHudBtn"
		btn.AnchorPoint = Vector2.new(0, 1)
		btn.Position = UDim2.new(0, 15, 1, -15)
		btn.Size = UDim2.new(0, 52, 0, 52)
		btn.BackgroundColor3 = C.Accent
		btn.Text = "🤝"
		btn.TextSize = 24
		btn.Font = Enum.Font.FredokaOne
		btn.TextColor3 = C.Text
		btn.BorderSizePixel = 0
		btn.ZIndex = 10
		btn.Parent = screenGui
		Builder.corner(26, btn)
		return btn
	end
end

return Builder
