-- BOAT DRIVE CONTROLLER
-- Replaces: BoatDriveHUD.client.lua
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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

local player = Players.LocalPlayer

local _baseCheck = workspace:FindFirstChild("Base") or workspace:WaitForChild("Base", 30)
if not _baseCheck then
	local BoatDriveController = Knit.CreateController({ Name = "BoatDriveController", _trove = Janitor.new() })
	function BoatDriveController:KnitInit() end
	function BoatDriveController:KnitStart() end
	function BoatDriveController:Destroy() end
	return BoatDriveController
end

local DETECTION_RADIUS = 25
local CHECK_INTERVAL = 0.2
local BUTTON_Y_POSITION_SHOW = -125 -- Configurable shown Y offset from the bottom of the screen (default was -100)
local BUTTON_Y_POSITION_HIDE = 40  -- Configurable hidden Y offset from the bottom of the screen (default was -30)

local BoatDriveController = Knit.CreateController({ Name = "BoatDriveController", _trove = Janitor.new() })

function BoatDriveController:KnitInit() end

function BoatDriveController:KnitStart()
	local remoteFolder = RS:WaitForChild("BoatRemotes", 15)
	if not remoteFolder then return end
	local driveBoatEvent = remoteFolder:WaitForChild("DriveBoat", 10)
	if not driveBoatEvent then return end

	local PlayerGui = player:WaitForChild("PlayerGui")
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "BoatDriveHUD"; screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; screenGui.DisplayOrder = 15; screenGui.Parent = PlayerGui

	local container = Instance.new("Frame")
	container.Name = "DriveContainer"; container.Size = UDim2.new(0,140,0,48)
	container.Position = UDim2.new(0.5,0,1,BUTTON_Y_POSITION_SHOW); container.AnchorPoint = Vector2.new(0.5,0.5)
	container.BackgroundTransparency = 1; container.Visible = false; container.Parent = screenGui

	local driveBtn = Instance.new("TextButton")
	driveBtn.Size = UDim2.new(1,0,1,0); driveBtn.BackgroundColor3 = Color3.fromRGB(34,139,60)
	driveBtn.BorderSizePixel = 0; driveBtn.Text = "Drive"; driveBtn.TextSize = 17
	driveBtn.Font = Enum.Font.GothamBold; driveBtn.TextColor3 = Color3.fromRGB(255,255,255)
	driveBtn.AutoButtonColor = false; driveBtn.Parent = container
	Instance.new("UICorner", driveBtn).CornerRadius = UDim.new(0,12)

	local driveBtnStroke = Instance.new("UIStroke")
	driveBtnStroke.Color = Color3.fromRGB(255, 255, 255)
	driveBtnStroke.Thickness = 2.5
	driveBtnStroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	driveBtnStroke.Parent = driveBtn

	local debounce = false
	self._trove:Add(driveBtn.MouseButton1Click:Connect(function()
		if debounce then return end
		debounce = true; driveBoatEvent:FireServer(); task.wait(0.5); debounce = false
	end))

	local isNearOwnBoat = false
	local showTween = TweenService:Create(container, TweenInfo.new(0.25, Enum.EasingStyle.Back), {Position=UDim2.new(0.5,0,1,BUTTON_Y_POSITION_SHOW)})
	local hideTween = TweenService:Create(container, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {Position=UDim2.new(0.5,0,1,BUTTON_Y_POSITION_HIDE)})

	local lastCheck = 0
	self._trove:Add(RunService.Heartbeat:Connect(function()
		lastCheck += 1
		if lastCheck < (CHECK_INTERVAL * 60) then return end
		lastCheck = 0
		local char = player.Character
		if not char then return end
		local hrp = char:FindFirstChild("HumanoidRootPart")
		if not hrp then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if hum and hum.Sit then
			if isNearOwnBoat then isNearOwnBoat = false; hideTween:Play() end
			return
		end
		local boatsFolder = workspace:FindFirstChild("Boats")
		local found = false
		if boatsFolder then
			for _, boat in ipairs(boatsFolder:GetChildren()) do
				if boat:IsA("Model") and boat:GetAttribute("Owner") == player.Name then
					local pp = boat.PrimaryPart or boat:FindFirstChild("Drive") or boat:FindFirstChild("Body")
					if pp and (pp.Position - hrp.Position).Magnitude <= DETECTION_RADIUS then found = true; break end
				end
			end
		end
		if found and not isNearOwnBoat then
			isNearOwnBoat = true; container.Position = UDim2.new(0.5,0,1,BUTTON_Y_POSITION_HIDE); container.Visible = true; showTween:Play()
		elseif not found and isNearOwnBoat then
			isNearOwnBoat = false; hideTween:Play()
			hideTween.Completed:Once(function() if not isNearOwnBoat then container.Visible = false end end)
		end
	end))

	-- Client-side speed clamping to guarantee velocity magnitude never exceeds MaxSpeed
	self._trove:Add(RunService.Heartbeat:Connect(function()
		local char = player.Character
		if not char then return end
		local hum = char:FindFirstChildOfClass("Humanoid")
		if not hum or not hum.Sit then return end
		local seat = hum.SeatPart
		if not seat or not seat:IsA("VehicleSeat") then return end
		
		local boat = seat.Parent
		if not boat or boat:GetAttribute("Owner") ~= player.Name then return end
		
		local maxSpeed = seat.MaxSpeed
		if maxSpeed and maxSpeed > 0 then
			local cappedMaxSpeed = maxSpeed - 2.0
			local velocity = seat.AssemblyLinearVelocity
			if velocity.Magnitude > cappedMaxSpeed then
				seat.AssemblyLinearVelocity = velocity.Unit * cappedMaxSpeed
			end
		end
	end))

	print("[BOAT DRIVE CONTROLLER] Started")
end

function BoatDriveController:Destroy() self._trove:Destroy() end
return BoatDriveController
