-- TITLE SERVICE
-- Replaces: TitleServer.lua (806 lines) - NOTE: TitleServer.lua is a ModuleScript
-- Note: TitleServer.lua must remain active as legacy bridge because many scripts require() it
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local DEBUG_ENABLED = false -- Set to true to enable debug output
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

local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local TitleConfig = require(RS:WaitForChild("Modules"):WaitForChild("TitleConfig"))
local TitleServer = require(script.Parent.Parent:WaitForChild("TitleServer"))

local TitleService = Knit.CreateService({
	Name = "TitleService",
	Client = { UpdateTitle = Knit.CreateSignal(), UpdateOtherPlayerTitle = Knit.CreateSignal(), BroadcastTitle = Knit.CreateSignal() },
	_trove = Janitor.new(),
})

function TitleService.Client:GetTitle(player, targetPlayer)
	local target = (typeof(targetPlayer) == "Instance" and targetPlayer:IsA("Player")) and targetPlayer or player
	return TitleServer:GetTitle(target) or ""
end

function TitleService.Client:GetUnlockedTitles(player)
	local data = DataHandler:GetData(player)
	if not data then
		return { UnlockedTitles = {}, EquippedTitle = nil }
	end
	return {
		UnlockedTitles = data.UnlockedTitles or {},
		EquippedTitle = data.EquippedTitle
	}
end

function TitleService.Client:EquipTitle(player, titleName)
	if type(titleName) ~= "string" then return end
	local data = DataHandler:GetData(player); if not data then return end
	-- Check if player has this title
	local unlocked = data.UnlockedTitles or {}
	local hasTitle = false
	for _, t in ipairs(unlocked) do if t == titleName then hasTitle = true; break end end
	-- Also check fisherman titles
	if not hasTitle and TitleConfig.FishermanTitles then
		local totalFish = data.TotalFishCaught or 0
		for _, ft in ipairs(TitleConfig.FishermanTitles) do
			if ft.Name == titleName and totalFish >= ft.MinFishCaught then hasTitle = true; break end
		end
	end
	if not hasTitle then return end
	DataHandler:Set(player, "EquippedTitle", titleName); DataHandler:SavePlayer(player)
	-- Broadcast to all
	self.Server:BroadcastTitle(player, titleName)
end

function TitleService.Client:UnequipTitle(player)
	DataHandler:Set(player, "EquippedTitle", nil); DataHandler:SavePlayer(player)
	self.Server:BroadcastTitle(player, "")
end

function TitleService:BroadcastTitle(player, titleName)
	for _, p in ipairs(Players:GetPlayers()) do
		pcall(function()
			self.Client.BroadcastTitle:Fire(p, player.UserId, titleName)
		end)
		pcall(function()
			if p == player then
				self.Client.UpdateTitle:Fire(p, titleName or "")
			else
				self.Client.UpdateOtherPlayerTitle:Fire(p, player, titleName or "")
			end
		end)
	end
end

function TitleService:SetTitle(player, titleName, source, save)
	DataHandler:Set(player, "EquippedTitle", titleName)
	if not DataHandler:ArrayContains(player, "UnlockedTitles", titleName) then
		DataHandler:AddToArray(player, "UnlockedTitles", titleName)
	end
	if save then DataHandler:SavePlayer(player) end
	self:BroadcastTitle(player, titleName)
end

function TitleService:KnitInit() end
function TitleService:KnitStart()
	local function onPlayerAdded(player)
		task.wait(3)
		local data = DataHandler:GetData(player); if not data then return end
		local title = TitleServer:GetTitle(player)
		if title and title ~= "" then self:BroadcastTitle(player, title) end
	end

	-- Initialize titles for existing players
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, player)
	end

	self._trove:Add(Players.PlayerAdded:Connect(onPlayerAdded))
	print("[TITLE SERVICE] Started")
end

function TitleService:Destroy() self._trove:Destroy() end
return TitleService
