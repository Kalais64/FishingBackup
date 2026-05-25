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

local ServerStorage = game:GetService("ServerStorage")
local ServerAssets = ServerStorage:FindFirstChild("ServerAssets")

local function removeAuraFromCharacter(character)
	if not character then return end
	local oldAura = character:FindFirstChild("EquippedAuraInstance")
	if oldAura then
		oldAura:Destroy()
	end
end

local function applyAuraToCharacter(player, character, auraId)
	removeAuraFromCharacter(character)
	if not auraId or auraId == "" then return end

	local humanoidRootPart = character:WaitForChild("HumanoidRootPart", 5)
	if not humanoidRootPart then
		warn("[INVENTORY SERVICE] HumanoidRootPart not found for player character:", player.Name)
		return
	end

	-- Try to find the aura template in ServerAssets.Auras or ServerAssets.Asset.Aura
	local aurasFolder = ServerAssets and ServerAssets:FindFirstChild("Auras")
	local auraTemplate = aurasFolder and aurasFolder:FindFirstChild(auraId)
	
	if not auraTemplate then
		-- Fallback to ServerAssets.Asset.Aura
		local assetFolder = ServerAssets and ServerAssets:FindFirstChild("Asset")
		local auraAssetFolder = assetFolder and assetFolder:FindFirstChild("Aura")
		auraTemplate = auraAssetFolder and auraAssetFolder:FindFirstChild(auraId)
	end

	if not auraTemplate then
		warn("[INVENTORY SERVICE] Aura template not found for Id:", auraId)
		return
	end

	local auraClone = auraTemplate:Clone()
	auraClone.Name = "EquippedAuraInstance"

	local rootPart = nil
	if auraClone:IsA("Model") then
		rootPart = auraClone.PrimaryPart or auraClone:FindFirstChildWhichIsA("BasePart", true)
		for _, part in ipairs(auraClone:GetDescendants()) do
			if part:IsA("BasePart") then
				part.CanCollide = false
				part.Anchored = false
				part.Massless = true
			end
		end
	elseif auraClone:IsA("BasePart") then
		rootPart = auraClone
		rootPart.CanCollide = false
		rootPart.Anchored = false
		rootPart.Massless = true
	end

	if not rootPart then
		warn("[INVENTORY SERVICE] Root part not found for aura clone:", auraId)
		auraClone:Destroy()
		return
	end

	-- Position the aura
	if auraClone:IsA("Model") then
		auraClone:PivotTo(humanoidRootPart.CFrame)
	else
		rootPart.CFrame = humanoidRootPart.CFrame
	end

	-- Weld
	local weld = Instance.new("WeldConstraint")
	weld.Part0 = humanoidRootPart
	weld.Part1 = rootPart
	weld.Parent = rootPart

	auraClone.Parent = character
end

function InventoryService.Client:GetInventory(player)
	local data = DataHandler:GetData(player); if not data then return {} end
	return { OwnedAuras = data.OwnedAuras or {}, OwnedTools = data.OwnedTools or {}, EquippedAura = data.EquippedAura, EquippedTool = data.EquippedTool, FishInventory = data.FishInventory or {}, DiscoveredFish = data.DiscoveredFish or {} }
end

function InventoryService.Client:EquipAura(player, auraId)
	if type(auraId) ~= "string" then return end
	if not DataHandler:ArrayContains(player, "OwnedAuras", auraId) then NotificationServer:Send(player, {Message="You don't own this aura!", Type="error", Duration=3}); return end
	DataHandler:Set(player, "EquippedAura", auraId); DataHandler:SavePlayer(player)
	self.Server.Client.InventoryUpdated:Fire(player, {EquippedAura=auraId})

	-- Update character aura immediately
	local character = player.Character
	if character then
		applyAuraToCharacter(player, character, auraId)
	end
end

function InventoryService.Client:UnequipAura(player)
	DataHandler:Set(player, "EquippedAura", nil); DataHandler:SavePlayer(player)
	self.Server.Client.InventoryUpdated:Fire(player, {EquippedAura=""})

	-- Remove character aura immediately
	local character = player.Character
	if character then
		removeAuraFromCharacter(character)
	end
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

function InventoryService:KnitStart()
	local Players = game:GetService("Players")
	
	local function onPlayerAdded(player)
		player.CharacterAdded:Connect(function(character)
			-- Spawn equipped aura when player spawns
			local data = DataHandler:GetData(player)
			if not data then
				for _ = 1, 10 do
					task.wait(0.5)
					data = DataHandler:GetData(player)
					if data then break end
				end
			end
			local equippedAura = data and data.EquippedAura
			if equippedAura and equippedAura ~= "" then
				applyAuraToCharacter(player, character, equippedAura)
			end
		end)

		-- If player already has character when script starts
		local character = player.Character
		if character then
			local data = DataHandler:GetData(player)
			local equippedAura = data and data.EquippedAura
			if equippedAura and equippedAura ~= "" then
				applyAuraToCharacter(player, character, equippedAura)
			end
		end
	end

	Players.PlayerAdded:Connect(onPlayerAdded)
	for _, player in ipairs(Players:GetPlayers()) do
		onPlayerAdded(player)
	end

	print("[INVENTORY SERVICE] Started with aura welding system")
end

function InventoryService:Destroy() self._trove:Destroy() end
return InventoryService
