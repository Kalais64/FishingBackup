-- LIGHTING CONTROLLER
-- Replaces: LightingClient.client.lua (purely local, no server)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local Lighting = game:GetService("Lighting")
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

local LightingConfig = require(RS:WaitForChild("Modules"):WaitForChild("LightingConfig"))
local PanelManager = require(Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("PanelManager"))
local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local skyboxesFolder = RS:FindFirstChild("Skyboxes")
local currentTheme = LightingConfig.DefaultTheme
local COLORS = {
	Button = Color3.fromRGB(45,45,50), ButtonHover = Color3.fromRGB(55,55,60),
	ButtonActive = Color3.fromRGB(88,101,242), Accent = Color3.fromRGB(255,170,80),
}
local THEME_COLORS = { Siang=Color3.fromRGB(255,200,100), Sore=Color3.fromRGB(255,120,80), Malam=Color3.fromRGB(80,100,180) }

local LightingController = Knit.CreateController({ Name = "LightingController", _trove = Janitor.new() })

function LightingController:KnitInit() end

function LightingController:KnitStart()
	local screenGui = playerGui:WaitForChild("LightingGui")
	screenGui.Enabled = true
	local popupPanel = screenGui:WaitForChild("LightingPopup")
	local header = popupPanel:WaitForChild("Header")
	local closeButton = header:WaitForChild("CloseButton")
	local scrollFrame = popupPanel:WaitForChild("ContentContainer"):WaitForChild("ScrollFrame")
	local templates = screenGui:WaitForChild("Templates")
	local themeButtonTemplate = templates:WaitForChild("ThemeButtonTemplate")
	local panelOpen = false
	popupPanel.Visible = false

	local themeButtons = {}
	local updateThemeVisuals

	local function applyLightingLocal(themeKey)
		local theme = LightingConfig.Themes[themeKey]
		if not theme then return end
		local ti = TweenInfo.new(1, Enum.EasingStyle.Quad, Enum.EasingDirection.Out)
		TweenService:Create(Lighting, ti, {
			Ambient=theme.Ambient, Brightness=theme.Brightness,
			ExposureCompensation=theme.ExposureCompensation, OutdoorAmbient=theme.OutdoorAmbient,
			ColorShift_Top=theme.ColorShift_Top, GeographicLatitude=theme.GeographicLatitude,
		}):Play()
		Lighting.TimeOfDay = theme.TimeOfDay
		local atmo = Lighting:FindFirstChildOfClass("Atmosphere")
		if atmo then TweenService:Create(atmo, ti, {Density=theme.AtmosphereDensity, Offset=theme.AtmosphereOffset}):Play() end
		if skyboxesFolder then
			local st = skyboxesFolder:FindFirstChild(theme.Skybox)
			if st and st:IsA("Sky") then
				for _, c in ipairs(Lighting:GetChildren()) do if c:IsA("Sky") then c:Destroy() end end
				task.wait()
				st:Clone().Parent = Lighting
			end
		end
		currentTheme = themeKey
		if updateThemeVisuals then updateThemeVisuals(themeKey) end
	end

	for index, themeKey in ipairs(LightingConfig.ThemeOrder) do
		local theme = LightingConfig.Themes[themeKey]
		if not theme then continue end
		local buttonColor = THEME_COLORS[themeKey] or COLORS.Accent
		local btn = themeButtonTemplate:Clone()
		btn.Visible = true; btn.Name = themeKey.."Button"; btn.LayoutOrder = index
		btn.Size = UDim2.new(1,0,0,90); btn.Parent = scrollFrame
		btn:WaitForChild("ActiveBar").BackgroundColor3 = buttonColor
		btn:WaitForChild("BtnIcon").Text = theme.Icon
		btn:WaitForChild("BtnTitle").Text = theme.DisplayName
		btn:WaitForChild("BtnDesc").Text = theme.Description
		local checkmark = btn:WaitForChild("Checkmark")
		self._trove:Add(btn.MouseButton1Click:Connect(function()
			if currentTheme == themeKey then return end
			applyLightingLocal(themeKey)
			if panelOpen then
				panelOpen = false
				TweenService:Create(popupPanel, TweenInfo.new(0.2), {Size=UDim2.new(0,0,0,0)}):Play()
				task.delay(0.2, function() popupPanel.Visible = false end)
				PanelManager:Close("LightingPanel")
			end
		end))
		themeButtons[themeKey] = { Button=btn, ActiveBar=btn:WaitForChild("ActiveBar"), Checkmark=checkmark, Color=buttonColor }
	end

	updateThemeVisuals = function(themeKey)
		for key, data in pairs(themeButtons) do
			if key == themeKey then
				data.ActiveBar.BackgroundTransparency = 0
				data.Checkmark.Visible = true
			else
				data.ActiveBar.BackgroundTransparency = 0.7
				data.Checkmark.Visible = false
			end
		end
	end

	local function closePanel() panelOpen = false; TweenService:Create(popupPanel, TweenInfo.new(0.2),{Size=UDim2.new(0,0,0,0)}):Play(); task.delay(0.2, function() popupPanel.Visible = false end); PanelManager:Close("LightingPanel") end
	local function openPanel() PanelManager:Open("LightingPanel"); panelOpen = true; popupPanel.Size = UDim2.new(0,0,0,0); popupPanel.Visible = true; TweenService:Create(popupPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back),{Size=UDim2.new(0.38,0,0.55,0)}):Play() end
	PanelManager:Register("LightingPanel", closePanel)
	self._trove:Add(closeButton.MouseButton1Click:Connect(closePanel))

	-- HUD button
	local hudGui = playerGui:WaitForChild("HUD", 10)
	local rightFrame = hudGui and hudGui:FindFirstChild("Right")
	local buttonTemplate = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")
	if buttonTemplate then
		buttonTemplate.Visible = false
		local bc = buttonTemplate:Clone()
		bc.Name = "LightButton"; bc.Visible = true; bc.LayoutOrder = 4
		bc.BackgroundTransparency = 1; bc.Parent = rightFrame
		local fb = bc:FindFirstChild("ImageButton")
		if fb then fb.Image = "rbxassetid://96662038912013"; fb.BackgroundTransparency = 1 end
		local bt = bc:FindFirstChild("TextLabel")
		if bt then bt.Text = "Light" end
		if fb then self._trove:Add(fb.MouseButton1Click:Connect(function() if panelOpen then closePanel() else openPanel() end end)) end
	end

	task.spawn(function() task.wait(1); applyLightingLocal(LightingConfig.DefaultTheme); updateThemeVisuals(LightingConfig.DefaultTheme) end)
	print("[LIGHTING CONTROLLER] Started")
end

function LightingController:Destroy() self._trove:Destroy() end
return LightingController
