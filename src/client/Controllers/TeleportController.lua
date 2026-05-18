-- TELEPORT CONTROLLER
-- Replaces: BaseTeleportHUD.client.lua (purely local)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local Promise = require(RS:WaitForChild("Packages"):WaitForChild("Promise"))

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

local SeaLobbyConfig = require(RS:WaitForChild("Modules"):WaitForChild("SeaLobbyConfig"))
local player = Players.LocalPlayer

if SeaLobbyConfig.IsSeaPlace(game.PlaceId) or not workspace:FindFirstChild("Base") then
	local C = Knit.CreateController({ Name = "TeleportController" })
	function C:KnitInit() end; function C:KnitStart() end
	return C
end
-- ================= CONFIGURATION =================
-- Set to a negative number to raise the teleport buttons higher (e.g. -20 moves it up by 20 pixels)
local TELEPORT_BUTTONS_Y_OFFSET = -45
-- =================================================

local TeleportController = Knit.CreateController({ Name = "TeleportController", _trove = Janitor.new() })

local SpawnService

function TeleportController:KnitInit()
	SpawnService = Knit.GetService("SpawnService")
end

function TeleportController:KnitStart()
	local playerGui = player:WaitForChild("PlayerGui")
	local hudGui = playerGui:WaitForChild("HUD", 10)
	local topFrame = hudGui and hudGui:FindFirstChild("Top")
	
	-- Reposition Top Frame to raise the teleport buttons higher
	if topFrame then
		local currentPosition = topFrame.Position
		topFrame.Position = UDim2.new(
			currentPosition.X.Scale,
			currentPosition.X.Offset,
			currentPosition.Y.Scale,
			currentPosition.Y.Offset + TELEPORT_BUTTONS_Y_OFFSET
		)
	end

	local bt = topFrame and topFrame:FindFirstChild("ButtonTemplate")
	if not bt then return end
	bt.Visible = false
	local isTeleporting = false

	local function requestTeleport(destination)
		if isTeleporting then return end
		
		-- 1. Cancel AFK mode if enabled
		if _G.afkMode and _G.toggleAfkMode then
			print("[TELEPORT] Player is in AFK mode. Disabling AFK mode before teleporting.")
			_G.toggleAfkMode()
		end
		
		-- 2. Retract fishing rod / cancel active fishing session if fishing
		if _G.cancelFishing then
			print("[TELEPORT] Player is fishing. Canceling fishing session and retracting rod before teleporting.")
			_G.cancelFishing()
		end
		
		isTeleporting = true

		Promise.try(function()
			return SpawnService:RequestHudTeleport(destination)
		end):andThen(function()
			isTeleporting = false
		end):catch(function()
			isTeleporting = false
		end)
	end

	local function createBtn(name, label, icon, order)
		local bc = bt:Clone(); bc.Name = name; bc.Visible = true; bc.LayoutOrder = order
		bc.BackgroundTransparency = 1; bc.Parent = topFrame
		local ib = bc:FindFirstChild("ImageButton")
		local tl = bc:FindFirstChild("TextLabel")
		if ib then ib.Image = icon; ib.BackgroundTransparency = 1 end
		if tl then tl.Text = label end
		return ib or bc
	end

	-- Base button
	local baseBtn = createBtn("BaseTpButton", "Base", "rbxassetid://140713151575938", 10)
	self._trove:Add(baseBtn.MouseButton1Click:Connect(function()
		requestTeleport("base")
	end))

	-- Dock button
	local dockBtn = createBtn("DockTpButton", "Dock", "rbxassetid://82747696670309", 11)
	self._trove:Add(dockBtn.MouseButton1Click:Connect(function()
		requestTeleport("dock")
	end))

	-- Shop button
	local shopBtn = createBtn("ShopTpButton", "Shop", "rbxassetid://71978591582016", 12)
	self._trove:Add(shopBtn.MouseButton1Click:Connect(function()
		requestTeleport("shop")
	end))

	print("[TELEPORT CONTROLLER] Started")
end

function TeleportController:Destroy() self._trove:Destroy() end
return TeleportController
