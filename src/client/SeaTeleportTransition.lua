local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local Config = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaLobbyConfig"))
local HUDVisibilityManager = require(script.Parent:WaitForChild("HUDVisibilityManager"))

local SeaTeleportTransition = {}

local HIDE_REASON = "SeaTeleportTransition"
local RESTORE_TIMEOUT = 12

local active = false
local restoreToken = 0
local originalEnabledByGui = {}

local function hideManagedUiPanels()
	local uiManager = _G.UIManager
	if not uiManager then
		return
	end

	uiManager.HideAllUIs()
	uiManager.SetHUDVisible(false)
	uiManager.ForceReset()
end

local function hideScreenGui(gui)
	if not gui:IsA("ScreenGui") then
		return
	end

	if originalEnabledByGui[gui] == nil then
		originalEnabledByGui[gui] = gui.Enabled
	end

	gui.Enabled = false
end

local function restoreScreenGuis()
	for gui, wasEnabled in pairs(originalEnabledByGui) do
		if gui and gui.Parent == playerGui then
			gui.Enabled = wasEnabled
		end
		originalEnabledByGui[gui] = nil
	end
end

local function beginInternal()
	if active then
		hideManagedUiPanels()
		return
	end

	active = true
	hideManagedUiPanels()
	HUDVisibilityManager:SetHidden(HIDE_REASON, true)

	for _, child in ipairs(playerGui:GetChildren()) do
		hideScreenGui(child)
	end
end

local function endInternal()
	if not active then
		return
	end

	active = false
	HUDVisibilityManager:SetHidden(HIDE_REASON, false)
	restoreScreenGuis()

	local uiManager = _G.UIManager
	if uiManager then
		uiManager.ForceReset()
	end
end

function SeaTeleportTransition.Begin()
	restoreToken += 1
	local token = restoreToken

	beginInternal()

	task.delay(RESTORE_TIMEOUT, function()
		if restoreToken ~= token then
			return
		end

		if Config.IsSeaPlace(game.PlaceId) then
			return
		end

		if player:GetAttribute(Config.TELEPORTING_TO_SEA_ATTRIBUTE) == true then
			return
		end

		endInternal()
	end)
end

function SeaTeleportTransition.Cancel()
	restoreToken += 1
	endInternal()
end

playerGui.ChildAdded:Connect(function(child)
	if not active or not child:IsA("ScreenGui") then
		return
	end

	task.defer(function()
		if active and child.Parent == playerGui then
			hideScreenGui(child)
		end
	end)
end)

player:GetAttributeChangedSignal(Config.TELEPORTING_TO_SEA_ATTRIBUTE):Connect(function()
	if player:GetAttribute(Config.TELEPORTING_TO_SEA_ATTRIBUTE) == true then
		beginInternal()
		return
	end

	if not Config.IsSeaPlace(game.PlaceId) then
		endInternal()
	end
end)

if player:GetAttribute(Config.TELEPORTING_TO_SEA_ATTRIBUTE) == true then
	beginInternal()
end

return SeaTeleportTransition