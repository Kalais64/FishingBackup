-- INVENTORY SERVICE
-- Replaces: InventorySystem.server.lua (409 lines)
local RS = game:GetService("ReplicatedStorage")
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
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))

local InventoryService = Knit.CreateService({ Name = "InventoryService", Client = { InventoryUpdated = Knit.CreateSignal() }, _trove = Janitor.new() })

function InventoryService.Client:GetInventory(player)
	local data = DataHandler:GetData(player); if not data then return {} end
	return { OwnedAuras = data.OwnedAuras or {}, OwnedTools = data.OwnedTools or {}, EquippedAura = data.EquippedAura, EquippedTool = data.EquippedTool, FishInventory = data.FishInventory or {}, DiscoveredFish = data.DiscoveredFish or {} }
end

function InventoryService.Client:EquipAura(player, auraId)
	if type(auraId) ~= "string" then return end
	if not DataHandler:ArrayContains(player, "OwnedAuras", auraId) then NotificationServer:Send(player, {Message="You don't own this aura!", Type="error", Duration=3}); return end
	DataHandler:Set(player, "EquippedAura", auraId); DataHandler:SavePlayer(player)
	self.Server.Client.InventoryUpdated:Fire(player, {EquippedAura=auraId})
end

function InventoryService.Client:UnequipAura(player)
	DataHandler:Set(player, "EquippedAura", nil); DataHandler:SavePlayer(player)
	self.Server.Client.InventoryUpdated:Fire(player, {EquippedAura=""})
end

function InventoryService.Client:EquipTool(player, toolId)
	if type(toolId) ~= "string" then return end
	if not DataHandler:ArrayContains(player, "OwnedTools", toolId) then return end
	DataHandler:Set(player, "EquippedTool", toolId); DataHandler:SavePlayer(player)
end

function InventoryService.Client:UnequipTool(player)
	DataHandler:Set(player, "EquippedTool", nil); DataHandler:SavePlayer(player)
end

function InventoryService:KnitInit() end
function InventoryService:KnitStart() print("[INVENTORY SERVICE] Started") end
function InventoryService:Destroy() self._trove:Destroy() end
return InventoryService
