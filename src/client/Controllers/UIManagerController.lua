-- UI MANAGER CONTROLLER
-- Replaces: GlobalUIManager.client.lua
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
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

local UIManagerController = Knit.CreateController({ Name = "UIManagerController", _trove = Janitor.new() })

local ManagedUIs = {
	EquipmentGUI="MainPanel", FishCollectionGUI="MainPanel", EquipmentShopGUI="MainPanel",
	FishermanShopGUI="MainPanel", InventoryGUI="MainPanel", RedeemGui="MainPanel",
	Shop="ShopPanel", TradeGUI="TradeOverlay",
	InventoryGUI_V3="MainPanel", SettingsGUI="MainPanel", BoatShopGUI="MainPanel",
	BoatSpawnUI="MainPanel", TitleManagerGUI="MainPanel", SeaLobbyGUI="MainPanel",
	AquariumSystemGUI="AquariumPanel", MonsterAquariumGUI="MonsterAquariumPanel",
}
local MusicGUIName = "MusicPlayer"
local MusicMainPanel = "MainPanel"
local MusicLibraryPanel = "MyLibraryPanel"
local MusicPlaylistPopup = "PlaylistPopupPanel"
local HUD_FRAMES = {"Top","Right","Left"}
local EXTRA_HUD_GUIS = {"SeaGateGUI","HotbarGUI"}
local currentOpenUI = nil

local function setHUDVisible(visible)
	local hud = playerGui:FindFirstChild("HUD")
	if hud then for _, fn in ipairs(HUD_FRAMES) do local f = hud:FindFirstChild(fn); if f and f:IsA("GuiObject") then f.Visible = visible end end end
	for _, gn in ipairs(EXTRA_HUD_GUIS) do local g = playerGui:FindFirstChild(gn); if g then g.Enabled = visible end end
end

local function hideAllUIs(exceptGUI)
	for gn, pn in pairs(ManagedUIs) do
		if gn ~= exceptGUI then local g = playerGui:FindFirstChild(gn); if g then local p = g:FindFirstChild(pn); if p and p:IsA("GuiObject") then p.Visible = false end end end
	end
	if exceptGUI ~= MusicGUIName then
		local mg = playerGui:FindFirstChild(MusicGUIName)
		if mg then
			local mp = mg:FindFirstChild(MusicMainPanel); if mp then mp.Visible = false end
			local lp = mg:FindFirstChild(MusicLibraryPanel); if lp then lp.Visible = false end
			local pp = mg:FindFirstChild(MusicPlaylistPopup); if pp then pp.Visible = false end
		end
	end
end

local function onUIOpened(gn) if currentOpenUI == gn then return end; hideAllUIs(gn); setHUDVisible(false); currentOpenUI = gn end
local function onUIClosed(gn) if currentOpenUI == gn then currentOpenUI = nil; setHUDVisible(true) end end

function UIManagerController:KnitInit() end

function UIManagerController:KnitStart()
	local function setupMonitoring()
		for gn, pn in pairs(ManagedUIs) do
			local g = playerGui:FindFirstChild(gn)
			if g then local p = g:FindFirstChild(pn); if p and p:IsA("GuiObject") then
				self._trove:Add(p:GetPropertyChangedSignal("Visible"):Connect(function() if p.Visible then onUIOpened(gn) else onUIClosed(gn) end end))
			end end
		end
		local mg = playerGui:FindFirstChild(MusicGUIName)
		if mg then
			local mp = mg:FindFirstChild(MusicMainPanel)
			if mp then self._trove:Add(mp:GetPropertyChangedSignal("Visible"):Connect(function() if mp.Visible then onUIOpened(MusicGUIName) else onUIClosed(MusicGUIName) end end)) end
			local lp = mg:FindFirstChild(MusicLibraryPanel)
			if lp then self._trove:Add(lp:GetPropertyChangedSignal("Visible"):Connect(function() if lp.Visible then onUIOpened(MusicGUIName) end end)) end
		end
	end

	local function closeAllOnStart()
		for gn, pn in pairs(ManagedUIs) do
			local g = playerGui:FindFirstChild(gn); if g then local p = g:FindFirstChild(pn); if p and p:IsA("GuiObject") and p.Visible then p.Visible = false end end
		end
		local mg = playerGui:FindFirstChild(MusicGUIName)
		if mg then
			local mp = mg:FindFirstChild(MusicMainPanel); if mp and mp.Visible then mp.Visible = false end
			local lp = mg:FindFirstChild(MusicLibraryPanel); if lp and lp.Visible then lp.Visible = false end
			local pp = mg:FindFirstChild(MusicPlaylistPopup); if pp and pp.Visible then pp.Visible = false end
		end
		currentOpenUI = nil; setHUDVisible(true)
	end

	-- Click outside to close
	self._trove:Add(UIS.InputBegan:Connect(function(input)
		if input.UserInputType ~= Enum.UserInputType.MouseButton1 and input.UserInputType ~= Enum.UserInputType.Touch then return end
		if not currentOpenUI then return end
		local pn = (currentOpenUI == MusicGUIName) and MusicMainPanel or ManagedUIs[currentOpenUI]
		if not pn then return end
		local g = playerGui:FindFirstChild(currentOpenUI); if not g then return end
		local panel = g:FindFirstChild(pn); if not panel or not panel:IsA("GuiObject") or not panel.Visible then return end
		local cp = input.Position
		
		-- Helper to check if position is within a GuiObject's bounds
		local function isClickInside(guiObject)
			if not guiObject.Visible then return false end
			local gp = guiObject.AbsolutePosition
			local gs = guiObject.AbsoluteSize
			return cp.X >= gp.X and cp.X <= gp.X+gs.X and cp.Y >= gp.Y and cp.Y <= gp.Y+gs.Y
		end

		if isClickInside(panel) then return end
		
		-- Also check any visible child GUI elements that may be positioned outside the panel's bounds (like Filter frame)
		local clickedInsideChild = false
		for _, child in ipairs(panel:GetChildren()) do
			if child:IsA("GuiObject") and child.Visible then
				if isClickInside(child) then
					clickedInsideChild = true
					break
				end
			end
		end
		if clickedInsideChild then return end

		panel.Visible = false
	end))

	self._trove:Add(playerGui.ChildAdded:Connect(function(child)
		if ManagedUIs[child.Name] or child.Name == MusicGUIName then task.wait(0.5); setupMonitoring() end
	end))

	task.spawn(function() task.wait(3); closeAllOnStart(); setupMonitoring() end)

	-- Expose global API for legacy compatibility
	_G.UIManager = {
		HideAllUIs = hideAllUIs,
		CloseAllUIs = closeAllOnStart,
		SetHUDVisible = setHUDVisible,
		GetCurrentOpenUI = function() return currentOpenUI end,
		IsAnyUIOpen = function()
			if currentOpenUI then
				local pn = ManagedUIs[currentOpenUI]
				if pn then local g = playerGui:FindFirstChild(currentOpenUI); if g then local p = g:FindFirstChild(pn); if p and p:IsA("GuiObject") and p.Visible then return true end end end
				currentOpenUI = nil; setHUDVisible(true)
			end
			return false
		end,
		ForceReset = function() currentOpenUI = nil; setHUDVisible(true) end,
	}

	print("[UI MANAGER CONTROLLER] Started")
end

function UIManagerController:Destroy() self._trove:Destroy() end
return UIManagerController
