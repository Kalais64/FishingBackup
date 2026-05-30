local Players = game:GetService("Players")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local HUDVisibilityManager = {}

local HIDE_TARGETS = {
	HUD = true,
	HotbarGUI = true,
	BoatDriveHUD = true,
	SeaGateGUI = true,
}

local hiddenReasons = {}
local originalEnabledByName = {}

local function shouldHide()
	return next(hiddenReasons) ~= nil
end

local function applyToGui(gui)
	if not gui:IsA("ScreenGui") or not HIDE_TARGETS[gui.Name] then
		return
	end

	if shouldHide() then
		if originalEnabledByName[gui.Name] == nil then
			originalEnabledByName[gui.Name] = gui.Enabled
		end
		gui.Enabled = false
	else
		local originalEnabled = originalEnabledByName[gui.Name]
		if originalEnabled ~= nil then
			gui.Enabled = originalEnabled
			originalEnabledByName[gui.Name] = nil
		end
	end
end

local function applyVisibility()
	for _, child in ipairs(playerGui:GetChildren()) do
		applyToGui(child)
	end
end

playerGui.ChildAdded:Connect(function(child)
	if child:IsA("ScreenGui") and HIDE_TARGETS[child.Name] then
		task.defer(applyVisibility)
	end
end)

function HUDVisibilityManager:SetHidden(reason, hidden)
	if type(reason) ~= "string" or reason == "" then
		return
	end

	if hidden then
		hiddenReasons[reason] = true
	else
		hiddenReasons[reason] = nil
	end

	applyVisibility()
end

return HUDVisibilityManager
