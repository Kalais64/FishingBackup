-- NOTIFICATION CONTROLLER
-- Layer 2 (Application) - Orchestrates notification display on client
-- Replaces: NotificationClient.client.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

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
local playerGui = player:WaitForChild("PlayerGui")

local NotificationController = Knit.CreateController({
	Name = "NotificationController",
	_trove = Janitor.new(),
})

-- STATE
local notificationQueue = {}
local activeNotifications = {}
local NotificationConfig
local container
local notificationTemplate

-- PRIVATE METHODS

local function playSound(soundId)
	if not soundId then return end

	local sound = Instance.new("Sound")
	sound.SoundId = soundId
	sound.Volume = 0.5
	sound.Parent = SoundService
	sound:Play()

	sound.Ended:Connect(function()
		sound:Destroy()
	end)
end

local function createNotification(data)
	local typeConfig = NotificationConfig.Types[data.Type] or NotificationConfig.Types.info

	local finalColor = typeConfig.Color
	if data.CustomColor then
		if type(data.CustomColor) == "table" then
			finalColor = Color3.new(data.CustomColor[1], data.CustomColor[2], data.CustomColor[3])
		else
			finalColor = data.CustomColor
		end
	end

	local notif = notificationTemplate:Clone()
	notif.Visible = true
	notif.Name = "Notification"
	notif.BackgroundTransparency = 1
	notif.Parent = container

	local accentBar = notif:WaitForChild("AccentBar")
	accentBar.BackgroundColor3 = finalColor

	local icon = notif:WaitForChild("IconLabel")
	icon.Text = data.Icon or typeConfig.Icon

	local message = notif:WaitForChild("Message")
	message.Text = data.Message

	local progressBg = notif:WaitForChild("ProgressBg")
	local progress = progressBg:WaitForChild("ProgressBar")
	progress.BackgroundColor3 = finalColor

	return notif, progress, typeConfig
end

local function showNotification(data)
	if #activeNotifications >= NotificationConfig.MaxNotifications then
		table.insert(notificationQueue, data)
		return
	end

	local notif, progress, typeConfig = createNotification(data)
	table.insert(activeNotifications, notif)

	-- Add Skip button for global notifications
	if data.Type == "info" and data.Icon == "📢" then
		local skipBtn = Instance.new("TextButton")
		skipBtn.Size = UDim2.new(0, 50, 0, 20)
		skipBtn.Position = UDim2.new(1, -55, 0, 5)
		skipBtn.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
		skipBtn.BorderSizePixel = 0
		skipBtn.Font = Enum.Font.GothamBold
		skipBtn.Text = "SKIP"
		skipBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
		skipBtn.TextSize = 10
		skipBtn.ZIndex = 53
		skipBtn.Parent = notif

		local skipCorner = Instance.new("UICorner")
		skipCorner.CornerRadius = UDim.new(0, 4)
		skipCorner.Parent = skipBtn

		skipBtn.MouseButton1Click:Connect(function()
			local slideOut = TweenService:Create(notif, TweenInfo.new(0.2, Enum.EasingStyle.Quad), {
				BackgroundTransparency = 1,
				Position = UDim2.new(0, 50, 0, 0),
			})

			slideOut:Play()
			slideOut.Completed:Connect(function()
				notif:Destroy()

				local index = table.find(activeNotifications, notif)
				if index then
					table.remove(activeNotifications, index)
				end

				if #notificationQueue > 0 then
					local nextData = table.remove(notificationQueue, 1)
					showNotification(nextData)
				end
			end)
		end)
	end

	-- Play sound
	playSound(typeConfig.Sound)

	-- Slide in animation
	notif.BackgroundTransparency = 1
	notif.Position = UDim2.new(0, 50, 0, 0)

	TweenService:Create(notif, TweenInfo.new(NotificationConfig.AnimationDuration, Enum.EasingStyle.Back), {
		BackgroundTransparency = 0.1,
		Position = UDim2.new(0, 0, 0, 0),
	}):Play()

	-- Duration countdown
	local duration = data.Duration or NotificationConfig.DefaultDuration

	TweenService:Create(progress, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Size = UDim2.new(0, 0, 1, 0),
	}):Play()

	-- Remove after duration
	task.delay(duration, function()
		local slideOut = TweenService:Create(notif, TweenInfo.new(NotificationConfig.AnimationDuration, Enum.EasingStyle.Quad), {
			BackgroundTransparency = 1,
			Position = UDim2.new(0, 50, 0, 0),
		})

		slideOut:Play()
		slideOut.Completed:Connect(function()
			notif:Destroy()

			local index = table.find(activeNotifications, notif)
			if index then
				table.remove(activeNotifications, index)
			end

			if #notificationQueue > 0 then
				local nextData = table.remove(notificationQueue, 1)
				showNotification(nextData)
			end
		end)
	end)
end

-- LIFECYCLE

function NotificationController:KnitInit()
	print("[NOTIFICATION CONTROLLER] Initialized")
end

function NotificationController:KnitStart()
	-- Wait for server Knit to be ready before calling GetService
	task.spawn(function()
		local NotificationService
		for attempt = 1, 20 do
			local ok, svc = pcall(function()
				return Knit.GetService("NotificationService")
			end)
			if ok and svc then
				NotificationService = svc
				break
			end
			task.wait(0.5)
		end

		if not NotificationService then
			warn("[NOTIFICATION CONTROLLER] NotificationService not found after retries")
			return
		end

		-- Load NotificationConfig from legacy location (NotificationComm folder)
		NotificationConfig = require(ReplicatedStorage:WaitForChild("NotificationComm"):WaitForChild("NotificationConfig"))

		local screenGui = playerGui:WaitForChild("NotificationGui")
		screenGui.Enabled = true
		container = screenGui:WaitForChild("NotificationContainer")
		local templates = screenGui:WaitForChild("Templates")
		notificationTemplate = templates:WaitForChild("NotificationTemplate")

		-- Listen for notifications from Knit Signal
		self._trove:Add(NotificationService.ShowNotification:Connect(function(data)
			if not data or not data.Message then
				return
			end
			showNotification(data)
		end))

		print("[NOTIFICATION CONTROLLER] Started")
	end)
end

function NotificationController:Destroy()
	self._trove:Destroy()
end

return NotificationController
