-- CAMERA CINEMATIC CONTROLLER
-- Replaces: CameraCinematicClient.client.lua (purely local)
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UIS = game:GetService("UserInputService")
local StarterGui = game:GetService("StarterGui")
local RS = game:GetService("ReplicatedStorage")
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
local playerGui = player:WaitForChild("PlayerGui")

local CinematicController = Knit.CreateController({ Name = "CinematicController", _trove = Janitor.new() })
local isCinematicMode = false
local hiddenGuis = {}
local originalCoreGuiState = {}
local coreGuiTypes = { Enum.CoreGuiType.PlayerList, Enum.CoreGuiType.Health, Enum.CoreGuiType.Backpack, Enum.CoreGuiType.Chat, Enum.CoreGuiType.EmotesMenu }

function CinematicController:KnitInit() end

function CinematicController:KnitStart()
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = "CameraCinematicGUI"; screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling; screenGui.DisplayOrder = 100; screenGui.Parent = playerGui

	local modeIndicator = Instance.new("TextLabel")
	modeIndicator.Size = UDim2.new(0.3,0,0.05,0); modeIndicator.Position = UDim2.new(0.5,0,0.02,0)
	modeIndicator.AnchorPoint = Vector2.new(0.5,0); modeIndicator.BackgroundColor3 = Color3.fromRGB(0,0,0)
	modeIndicator.BackgroundTransparency = 0.5; modeIndicator.Font = Enum.Font.GothamBold
	modeIndicator.Text = "📷 PHOTO MODE - Click button again to exit"
	modeIndicator.TextColor3 = Color3.fromRGB(255,255,255); modeIndicator.TextScaled = true
	modeIndicator.Visible = false; modeIndicator.Parent = screenGui
	Instance.new("UICorner", modeIndicator).CornerRadius = UDim.new(0,8)

	local exitButton = Instance.new("TextButton")
	exitButton.Size = UDim2.new(0,140,0,40); exitButton.Position = UDim2.new(0.5,0,0.95,0)
	exitButton.AnchorPoint = Vector2.new(0.5,1); exitButton.BackgroundColor3 = Color3.fromRGB(237,66,69)
	exitButton.BorderSizePixel = 0; exitButton.Font = Enum.Font.GothamBold
	exitButton.Text = "✕  Exit Photo"; exitButton.TextColor3 = Color3.fromRGB(255,255,255)
	exitButton.TextSize = 15; exitButton.Visible = false; exitButton.ZIndex = 10; exitButton.Parent = screenGui
	Instance.new("UICorner", exitButton).CornerRadius = UDim.new(0,8)

	local floatingButton, buttonText
	local hudGui = playerGui:WaitForChild("HUD", 10)
	local rightFrame = hudGui and hudGui:FindFirstChild("Right")
	local bt = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")
	if bt then
		bt.Visible = false
		local bc = bt:Clone(); bc.Name = "PhotoButton"; bc.Visible = true; bc.LayoutOrder = 3
		bc.BackgroundTransparency = 1; bc.Parent = rightFrame
		floatingButton = bc:FindFirstChild("ImageButton")
		buttonText = bc:FindFirstChild("TextLabel")
		if floatingButton then floatingButton.Image = "rbxassetid://139242732181104"; floatingButton.BackgroundTransparency = 1 end
		if buttonText then buttonText.Text = "Photo" end
	end

	local function hideAllUI()
		hiddenGuis = {}
		for _, gui in ipairs(playerGui:GetChildren()) do
			if gui:IsA("ScreenGui") and gui ~= screenGui and gui.Enabled then
				table.insert(hiddenGuis, gui); gui.Enabled = false
			end
		end
		originalCoreGuiState = {}
		for _, ct in ipairs(coreGuiTypes) do
			local ok, en = pcall(function() return StarterGui:GetCoreGuiEnabled(ct) end)
			if ok then originalCoreGuiState[ct] = en; if en then pcall(function() StarterGui:SetCoreGuiEnabled(ct, false) end) end end
		end
	end

	local function showAllUI()
		for _, gui in ipairs(hiddenGuis) do if gui and gui.Parent then gui.Enabled = true end end
		hiddenGuis = {}
		for ct, was in pairs(originalCoreGuiState) do if was then pcall(function() StarterGui:SetCoreGuiEnabled(ct, true) end) end end
		originalCoreGuiState = {}
	end

	local function toggleCinematicMode()
		isCinematicMode = not isCinematicMode
		if isCinematicMode then
			hideAllUI(); modeIndicator.Visible = true; exitButton.Visible = true
			if floatingButton then floatingButton.ImageColor3 = Color3.fromRGB(100,255,100) end
			if buttonText then buttonText.TextColor3 = Color3.fromRGB(100,255,100) end
			task.delay(3, function() if isCinematicMode then TweenService:Create(modeIndicator, TweenInfo.new(0.5), {BackgroundTransparency=1, TextTransparency=1}):Play() end end)
		else
			showAllUI(); modeIndicator.Visible = false; modeIndicator.BackgroundTransparency = 0.5; modeIndicator.TextTransparency = 0
			exitButton.Visible = false
			if floatingButton then floatingButton.ImageColor3 = Color3.fromRGB(255,255,255) end
			if buttonText then buttonText.TextColor3 = Color3.fromRGB(255,255,255) end
		end
	end

	if floatingButton then self._trove:Add(floatingButton.MouseButton1Click:Connect(toggleCinematicMode)) end
	self._trove:Add(exitButton.MouseButton1Click:Connect(toggleCinematicMode))
	self._trove:Add(UIS.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.KeyCode == Enum.KeyCode.P then toggleCinematicMode() end
		if input.KeyCode == Enum.KeyCode.Escape and isCinematicMode then toggleCinematicMode() end
	end))
	self._trove:Add(player.CharacterAdded:Connect(function()
		if isCinematicMode then isCinematicMode = false; showAllUI(); modeIndicator.Visible = false; exitButton.Visible = false
			if floatingButton then floatingButton.ImageColor3 = Color3.fromRGB(255,255,255) end
			if buttonText then buttonText.TextColor3 = Color3.fromRGB(255,255,255) end
		end
	end))
	print("[CINEMATIC CONTROLLER] Started")
end

function CinematicController:Destroy() self._trove:Destroy() end
return CinematicController
