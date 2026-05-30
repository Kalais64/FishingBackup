-- HIDE UI CONTROLLER
-- TopbarPlus icon to toggle in-game UI visibility (HUD, panels, ScreenGuis)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local DEBUG_ENABLED = false
local __print = print
local function debugPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end
local print = debugPrint

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local PlayerScripts = player:WaitForChild("PlayerScripts")
local HUDVisibilityManager = require(PlayerScripts:WaitForChild("HUDVisibilityManager"))

local HIDE_REASON = "PlayerHideUI"
local FALLBACK_GUI_NAME = "HideUIFallbackGui"
local ICON_IMAGE_SHOW = "rbxassetid://73673369812526"
local ICON_IMAGE_HIDE = "rbxassetid://111906942676437"

local HideUIController = Knit.CreateController({ Name = "HideUIController", _trove = Janitor.new() })

local isUIHidden = false
local hiddenScreenGuis = {}
local hideIcon = nil

local function isWhitelistedGui(gui)
	if not gui:IsA("ScreenGui") then
		return false
	end
	if gui.Name == FALLBACK_GUI_NAME then
		return true
	end
	if string.find(gui.Name, "Topbar", 1, true) then
		return true
	end
	return false
end

local function hideGameUI()
	if isUIHidden then
		return
	end
	isUIHidden = true

	local uiManager = _G.UIManager
	if uiManager then
		if uiManager.HideAllUIs then
			uiManager.HideAllUIs()
		end
		if uiManager.ForceReset then
			uiManager.ForceReset()
		end
	end

	HUDVisibilityManager:SetHidden(HIDE_REASON, true)

	hiddenScreenGuis = {}
	for _, gui in ipairs(playerGui:GetChildren()) do
		if gui:IsA("ScreenGui") and not isWhitelistedGui(gui) and gui.Enabled then
			table.insert(hiddenScreenGuis, gui)
			gui.Enabled = false
		end
	end
end

local function showGameUI()
	if not isUIHidden then
		return
	end
	isUIHidden = false

	HUDVisibilityManager:SetHidden(HIDE_REASON, false)

	for _, gui in ipairs(hiddenScreenGuis) do
		if gui and gui.Parent then
			gui.Enabled = true
		end
	end
	hiddenScreenGuis = {}
end

local function setHiddenState(hidden)
	if hidden then
		hideGameUI()
	else
		showGameUI()
	end
end

local function loadTopbarPlus()
	local iconModule = RS:FindFirstChild("Icon") or RS:FindFirstChild("TopbarPlus") or RS:FindFirstChild("IconModule")
	if not iconModule then
		return nil
	end
	local ok, iconLib = pcall(require, iconModule)
	if ok and iconLib then
		return iconLib
	end
	return nil
end

local function createFallbackButton(trove)
	local screenGui = Instance.new("ScreenGui")
	screenGui.Name = FALLBACK_GUI_NAME
	screenGui.ResetOnSpawn = false
	screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	screenGui.DisplayOrder = 999
	screenGui.Parent = playerGui

	local button = Instance.new("TextButton")
	button.Name = "ToggleButton"
	button.Size = UDim2.new(0, 44, 0, 44)
	button.Position = UDim2.new(0, 12, 0, 72)
	button.BackgroundColor3 = Color3.fromRGB(35, 35, 43)
	button.BorderSizePixel = 0
	button.Text = "Hide UI"
	button.TextScaled = true
	button.Font = Enum.Font.GothamBold
	button.TextColor3 = Color3.fromRGB(255, 255, 255)
	button.Parent = screenGui

	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 8)
	corner.Parent = button

	trove:Add(button.MouseButton1Click:Connect(function()
		setHiddenState(not isUIHidden)
		button.Text = isUIHidden and "Show UI" or "Hide UI"
	end))

	return screenGui
end

function HideUIController:KnitInit() end

function HideUIController:KnitStart()
	local Icon = loadTopbarPlus()

	if Icon then
		hideIcon = Icon.new()
		hideIcon:setLabel("HIDE UI")
		hideIcon:setImage(ICON_IMAGE_HIDE)

		self._trove:Add(hideIcon.selected:Connect(function()
			hideIcon:setLabel("SHOW UI")
			hideIcon:setImage(ICON_IMAGE_SHOW)
			setHiddenState(true)
		end))
		
		self._trove:Add(hideIcon.deselected:Connect(function()
			hideIcon:setImage(ICON_IMAGE_HIDE)
			hideIcon:setLabel("HIDE UI")
			setHiddenState(false)
		end))

		print("[HIDE UI CONTROLLER] Started (TopbarPlus)")
	else
		createFallbackButton(self._trove)
		warn("[HIDE UI CONTROLLER] TopbarPlus not found, using fallback button")
	end

	self._trove:Add(player.CharacterAdded:Connect(function()
		if isUIHidden then
			if hideIcon then
				pcall(function()
					hideIcon:deselect()
				end)
			else
				setHiddenState(false)
			end
		end
	end))

	_G.HideUI = {
		IsHidden = function()
			return isUIHidden
		end,
		SetHidden = setHiddenState,
		Toggle = function()
			setHiddenState(not isUIHidden)
			if hideIcon then
				if isUIHidden then
					pcall(function()
						hideIcon:select()
					end)
				else
					pcall(function()
						hideIcon:deselect()
					end)
				end
			end
		end,
	}
end

function HideUIController:Destroy()
	self._trove:Destroy()
	if isUIHidden then
		showGameUI()
	end
end

return HideUIController
