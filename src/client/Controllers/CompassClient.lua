--!strict
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))

local CompassController = Knit.CreateController({
	Name = "CompassController",
})

export type CompassMarker = {
	id: string,
	name: string,
	target: BasePart?,
	dirVector: Vector3?,
	color: Color3,
	isCardinal: boolean,
	isMinorTick: boolean?,
	uiElement: Frame?,
}

local COMPASS_FOV: number = math.pi / 4
local CARDINAL_DIRECTIONS = {
	{ id = "N", name = "N", angle = 0 },
	{ id = "NE", name = "NE", angle = -math.pi / 4 },
	{ id = "E", name = "E", angle = -math.pi / 2 },
	{ id = "SE", name = "SE", angle = -3 * math.pi / 4 },
	{ id = "S", name = "S", angle = math.pi },
	{ id = "SW", name = "SW", angle = 3 * math.pi / 4 },
	{ id = "W", name = "W", angle = math.pi / 2 },
	{ id = "NW", name = "NW", angle = math.pi / 4 },
}

local isActive = false
local markers: { [string]: CompassMarker } = {}
local compassGui: ScreenGui?
local compassCanvas: CanvasGroup?
local renderConnection: RBXScriptConnection?

-----------------------------------
-- FUNGSI INTERNAL UI & LOGIKA
-----------------------------------

local function createMarkerUI(marker: CompassMarker)
	if not compassCanvas then
		return
	end

	-- Frame pembungkus setiap marker
	local frame = Instance.new("Frame")
	frame.Size = UDim2.fromScale(0.12, 1)
	frame.AnchorPoint = Vector2.new(0.5, 0.5)
	frame.Position = UDim2.fromScale(0.5, 0.5)
	frame.BackgroundTransparency = 1
	frame.Parent = compassCanvas

	-- Menggunakan UIListLayout agar teks dan garis tersusun rapi otomatis (tidak numpuk)
	local listLayout = Instance.new("UIListLayout")
	listLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	listLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	listLayout.SortOrder = Enum.SortOrder.LayoutOrder
	listLayout.Padding = UDim.new(0.05, 0) -- Jarak antara teks dan garis
	listLayout.Parent = frame

	if marker.isCardinal then
		local textLabel = Instance.new("TextLabel")
		textLabel.Size = UDim2.fromScale(1, 0.6) -- Teks memakan 60% tinggi
		textLabel.BackgroundTransparency = 1
		textLabel.Text = marker.name
		textLabel.TextColor3 = marker.color
		textLabel.TextTransparency = 0.1
		textLabel.TextScaled = true
		textLabel.Font = Enum.Font.GothamBold
		textLabel.LayoutOrder = 1
		textLabel.Parent = frame

		local textStroke = Instance.new("UIStroke")
		textStroke.Color = Color3.fromRGB(0, 0, 0)
		textStroke.Thickness = 1.2
		textStroke.Transparency = 0.3
		textStroke.Parent = textLabel
	elseif marker.isMinorTick then
		local tickLine = Instance.new("Frame")
		tickLine.Size = UDim2.fromScale(0.05, 0.25)
		tickLine.BackgroundColor3 = marker.color
		tickLine.BorderSizePixel = 0
		tickLine.BackgroundTransparency = 0.6
		tickLine.LayoutOrder = 1
		tickLine.Parent = frame

		local textLabel = Instance.new("TextLabel")
		textLabel.Size = UDim2.fromScale(1, 0.4)
		textLabel.BackgroundTransparency = 1
		textLabel.Text = marker.name
		textLabel.TextColor3 = marker.color
		textLabel.TextTransparency = 0.5
		textLabel.TextScaled = true
		textLabel.Font = Enum.Font.GothamMedium
		textLabel.LayoutOrder = 2
		textLabel.Parent = frame

		local textStroke = Instance.new("UIStroke")
		textStroke.Color = Color3.fromRGB(0, 0, 0)
		textStroke.Thickness = 0.8
		textStroke.Transparency = 0.7
		textStroke.Parent = textLabel
	else
		-- Untuk Custom Marker (seperti Island Biru)
		local tickLine = Instance.new("Frame")
		tickLine.Size = UDim2.fromScale(0.05, 0.25)
		tickLine.BackgroundColor3 = marker.color
		tickLine.BorderSizePixel = 0
		tickLine.LayoutOrder = 1
		tickLine.Parent = frame

		local textLabel = Instance.new("TextLabel")
		textLabel.Size = UDim2.fromScale(1, 0.4)
		textLabel.BackgroundTransparency = 1
		textLabel.Text = marker.name
		textLabel.TextColor3 = marker.color
		textLabel.TextScaled = true
		textLabel.Font = Enum.Font.GothamBold
		textLabel.LayoutOrder = 2
		textLabel.Parent = frame

		local textStroke = Instance.new("UIStroke")
		textStroke.Color = Color3.fromRGB(0, 0, 0)
		textStroke.Thickness = 1
		textStroke.Parent = textLabel
	end

	marker.uiElement = frame
end

local function createUI()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")

	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CompassUI"
	screenGui.ResetOnSpawn = false
	screenGui.IgnoreGuiInset = true
	screenGui.Parent = playerGui
	compassGui = screenGui

	local compassFrame = Instance.new("CanvasGroup")
	compassFrame.Name = "CompassBar"

	-- Frame menggunakan proporsi tetap di layar manapun
	compassFrame.Size = UDim2.fromScale(0.25, 0.05)
	compassFrame.AnchorPoint = Vector2.new(0.5, 0)
	compassFrame.Position = UDim2.fromScale(0.5, 0.12)
	compassFrame.BackgroundTransparency = 1
	compassFrame.Parent = screenGui
	compassCanvas = compassFrame

	-- Memastikan kompas tidak jadi gepeng kalau layar HP super panjang
	local aspectRatio = Instance.new("UIAspectRatioConstraint")
	aspectRatio.AspectRatio = 6 -- Rasio lebar : tinggi
	aspectRatio.AspectType = Enum.AspectType.FitWithinMaxSize
	aspectRatio.DominantAxis = Enum.DominantAxis.Width
	aspectRatio.Parent = compassFrame

	local uiGradient = Instance.new("UIGradient")
	uiGradient.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 1),
		NumberSequenceKeypoint.new(0.2, 0),
		NumberSequenceKeypoint.new(0.8, 0),
		NumberSequenceKeypoint.new(1, 1),
	})
	uiGradient.Parent = compassFrame

	local centerIndicator = Instance.new("Frame")
	centerIndicator.Size = UDim2.fromScale(0.012, 0.3)
	centerIndicator.AnchorPoint = Vector2.new(0.5, 0)
	-- Posisi kuturunkan agar tidak nabrak teks (dari 1 ke 0.7)
	centerIndicator.Position = UDim2.fromScale(0.5, 0.7)
	centerIndicator.BackgroundColor3 = Color3.fromRGB(255, 215, 0)
	centerIndicator.BorderSizePixel = 0
	centerIndicator.ZIndex = 2
	centerIndicator.Parent = compassFrame

	local centerStroke = Instance.new("UIStroke")
	centerStroke.Color = Color3.fromRGB(0, 0, 0)
	centerStroke.Thickness = 1.2
	centerStroke.Parent = centerIndicator
end

local function registerCardinals()
	for _, dir in ipairs(CARDINAL_DIRECTIONS) do
		local directionVector = Vector3.new(math.sin(dir.angle), 0, -math.cos(dir.angle))
		local marker: CompassMarker = {
			id = "cardinal_" .. dir.id,
			name = dir.name,
			dirVector = directionVector,
			color = dir.id == "N" and Color3.fromRGB(255, 80, 80) or Color3.fromRGB(220, 220, 220),
			isCardinal = true,
		}
		markers[marker.id] = marker
		createMarkerUI(marker)
	end

	for deg = 0, 359, 15 do
		if deg % 45 == 0 then
			continue
		end

		local radAngle = -math.rad(deg)
		local directionVector = Vector3.new(math.sin(radAngle), 0, -math.cos(radAngle))
		local marker: CompassMarker = {
			id = "minortick_" .. deg,
			name = tostring(deg),
			dirVector = directionVector,
			color = Color3.fromRGB(220, 220, 220),
			isCardinal = false,
			isMinorTick = true,
		}
		markers[marker.id] = marker
		createMarkerUI(marker)
	end
end

local function updateCompass()
	local camera = Workspace.CurrentCamera
	if not camera or not compassCanvas then
		return
	end

	local camCFrame = camera.CFrame
	local camLook = camCFrame.LookVector
	local camYaw = math.atan2(camLook.X, -camLook.Z)

	for _, marker in pairs(markers) do
		if not marker.uiElement then
			continue
		end

		local markerYaw: number

		if marker.dirVector then
			markerYaw = math.atan2(marker.dirVector.X, -marker.dirVector.Z)
		elseif marker.target then
			local toTarget = marker.target.Position - camCFrame.Position
			markerYaw = math.atan2(toTarget.X, -toTarget.Z)
		else
			continue
		end

		local angleDiff = markerYaw - camYaw

		while angleDiff > math.pi do
			angleDiff -= math.pi * 2
		end
		while angleDiff < -math.pi do
			angleDiff += math.pi * 2
		end

		if angleDiff > COMPASS_FOV * 1.5 or angleDiff < -COMPASS_FOV * 1.5 then
			marker.uiElement.Visible = false
		else
			marker.uiElement.Visible = true
			local normalized = angleDiff / COMPASS_FOV
			local scaleX = 0.5 + (normalized * 0.5)
			marker.uiElement.Position = UDim2.fromScale(scaleX, 0.5)
		end
	end
end

-----------------------------------
-- FUNGSI PUBLIK & KNIT LIFECYCLE
-----------------------------------

function CompassController:RegisterPartMarker(id: string, name: string, targetPart: BasePart, color: Color3?)
	if markers[id] then
		warn(`[CompassController] Marker dengan ID {id} sudah ada.`)
		return
	end

	local markerColor = color or Color3.fromRGB(0, 255, 150)
	local marker: CompassMarker = {
		id = id,
		name = name,
		target = targetPart,
		color = markerColor,
		isCardinal = false,
	}

	markers[id] = marker
	createMarkerUI(marker)
end

function CompassController:RemoveMarker(id: string)
	local marker = markers[id]
	if marker then
		if marker.uiElement then
			marker.uiElement:Destroy()
		end
		markers[id] = nil
	end
end

function CompassController:KnitStart()
	if isActive then
		return
	end
	isActive = true

	createUI()
	registerCardinals()
	renderConnection = RunService.RenderStepped:Connect(updateCompass)

	task.spawn(function()
		local islandBiru = Workspace:WaitForChild("Island Biru", 10) :: BasePart
		if islandBiru then
			self:RegisterPartMarker("island_biru_marker", "Island Biru", islandBiru, Color3.fromRGB(0, 162, 255))
		end
	end)

	print("CompassController successfully initialized via Knit (Responsive Layout Fixed).")
end

return CompassController
