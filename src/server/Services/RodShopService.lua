-- ROD SHOP SERVICE
-- Knit service for rod and floater shop/equipment UI.
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local MarketplaceService = game:GetService("MarketplaceService")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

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
local RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))
local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))

local RodShopService = Knit.CreateService({
	Name = "RodShopService",
	Client = {
		ShopUpdated = Knit.CreateSignal(),
		EquipmentChanged = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local function getRodData(rodId)
	if type(rodId) ~= "string" then return nil end
	if RodShopConfig.GetRodById then
		local rodData = RodShopConfig.GetRodById(rodId)
		if rodData then return rodData end
	end
	for _, rodData in ipairs(RodShopConfig.Rods or {}) do
		if rodData.RodId == rodId or rodData.Name == rodId or rodData.DisplayName == rodId then
			return rodData
		end
	end
	return nil
end

local function getFloaterData(floaterId)
	if type(floaterId) ~= "string" then return nil end
	if RodShopConfig.GetFloaterById then
		local floaterData = RodShopConfig.GetFloaterById(floaterId)
		if floaterData then return floaterData end
	end
	for _, floaterData in ipairs(RodShopConfig.Floaters or {}) do
		if floaterData.FloaterId == floaterId or floaterData.Name == floaterId or floaterData.DisplayName == floaterId then
			return floaterData
		end
	end
	return nil
end

local function sendNotification(player, message, notificationType)
	NotificationServer:Send(player, {
		Message = message,
		Type = notificationType or "info",
		Duration = 3,
	})
end

local function autoWeldRodParts(tool)
	if not tool then return end
	local handle = tool:FindFirstChild("Handle")
	if not handle then return end

	for _, part in ipairs(tool:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = false
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end

	for _, part in ipairs(tool:GetDescendants()) do
		if part:IsA("BasePart") and part ~= handle then
			local alreadyWelded = false
			for _, constraint in ipairs(part:GetChildren()) do
				if constraint:IsA("WeldConstraint") or constraint:IsA("Weld") then
					if constraint.Part0 == handle or constraint.Part1 == handle then
						alreadyWelded = true
						break
					end
				end
			end

			if not alreadyWelded then
				local weld = Instance.new("WeldConstraint")
				weld.Name = "AutoWeld_" .. part.Name
				weld.Part0 = handle
				weld.Part1 = part
				weld.Parent = part
			end
		end
	end
end

local function isFishingRod(tool)
	if not tool:IsA("Tool") then return false end
	if FishingRodConfig.Rods[tool.Name] ~= nil then return true end
	-- Fallback check for DisplayName or Name
	for rodId, rodData in pairs(FishingRodConfig.Rods) do
		if rodData.DisplayName == tool.Name or rodData.Name == tool.Name then
			return true
		end
	end
	return false
end

local function removeRodTools(player)
	local character = player.Character
	if character then
		local humanoid = character:FindFirstChildOfClass("Humanoid")
		if humanoid then
			humanoid:UnequipTools()
		end
	end

	local backpack = player:FindFirstChild("Backpack")
	if backpack then
		for _, tool in ipairs(backpack:GetChildren()) do
			if isFishingRod(tool) then
				tool:Destroy()
			end
		end
	end

	if character then
		for _, tool in ipairs(character:GetChildren()) do
			if isFishingRod(tool) then
				tool:Destroy()
			end
		end
	end
end

local function giveRodTool(player, rodId, equipNow)
	local ServerStorage = game:GetService("ServerStorage")
	local ServerAssets = ServerStorage:FindFirstChild("ServerAssets")

	-- Compile all possible folders containing rod models/tools
	local possibleFolders = {}

	-- 1. ServerStorage.ServerAssets.Rods
	if ServerAssets then
		local sf = ServerAssets:FindFirstChild("Rods")
		if sf then table.insert(possibleFolders, sf) end
	end

	-- 2. ReplicatedStorage.FishingRods.Rods
	local replicatedRodsFolder = ReplicatedStorage:FindFirstChild("FishingRods")
	if replicatedRodsFolder then
		local sf = replicatedRodsFolder:FindFirstChild("Rods")
		if sf then table.insert(possibleFolders, sf) end
	end

	-- 3. ReplicatedStorage.Assets.FishingRods.Rods
	local replicatedAssets = ReplicatedStorage:FindFirstChild("Assets")
	if replicatedAssets then
		local replicatedRodsFolder2 = replicatedAssets:FindFirstChild("FishingRods")
		if replicatedRodsFolder2 then
			local sf = replicatedRodsFolder2:FindFirstChild("Rods")
			if sf then table.insert(possibleFolders, sf) end
		end
	end

	-- 4. workspace.FishingRods.Rods
	local wsRodsFolder = workspace:FindFirstChild("FishingRods")
	if wsRodsFolder then
		local sf = wsRodsFolder:FindFirstChild("Rods")
		if sf then table.insert(possibleFolders, sf) end
	end

	-- 5. Fallback asset folder in ServerStorage
	local assetRodFolder = ServerAssets
		and ServerAssets:FindFirstChild("Asset")
		and ServerAssets.Asset:FindFirstChild("Rod_Use")
		and ServerAssets.Asset.Rod_Use:FindFirstChild("Fishing_Rod")
		and ServerAssets.Asset.Rod_Use.Fishing_Rod:FindFirstChild("Rod")
	if assetRodFolder then
		table.insert(possibleFolders, assetRodFolder)
	end

	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return false end

	removeRodTools(player)

	local rodTemplate = nil
	for _, folder in ipairs(possibleFolders) do
		if RodShopConfig.FindRodInFolder then
			rodTemplate = RodShopConfig.FindRodInFolder(folder, rodId)
		end
		rodTemplate = rodTemplate or folder:FindFirstChild(rodId)

		local rodData = getRodData(rodId)
		if not rodTemplate and rodData and rodData.DisplayName then
			rodTemplate = folder:FindFirstChild(rodData.DisplayName)
		end

		if rodTemplate then
			break
		end
	end

	if not rodTemplate then
		warn(string.format("[ROD SHOP SERVICE] ERROR: Rod template/model not found for ID '%s'!", rodId))
		warn("[ROD SHOP SERVICE] Searched folders and their contents:")
		for i, folder in ipairs(possibleFolders) do
			local childrenNames = {}
			for _, child in ipairs(folder:GetChildren()) do
				table.insert(childrenNames, string.format("%s (%s)", child.Name, child.ClassName))
			end
			warn(string.format("  Folder %d: %s -> Contents: [%s]", i, folder:GetFullName(), table.concat(childrenNames, ", ")))
		end
		return false
	end

	local newRod = rodTemplate:Clone()
	-- Models need special handling to convert them to Tools for equipping
	if newRod:IsA("Model") then
		local tool = Instance.new("Tool")
		tool.Name = rodId
		tool.CanBeDropped = false
		tool.RequiresHandle = true
		
		-- Move all parts and elements to the new tool
		for _, child in ipairs(newRod:GetChildren()) do
			child.Parent = tool
		end
		
		-- Resolve or create Handle
		local handle = tool:FindFirstChild("Handle")
		if not handle then
			handle = tool:FindFirstChildWhichIsA("BasePart", true)
			if handle then
				handle.Name = "Handle"
			else
				handle = Instance.new("Part")
				handle.Name = "Handle"
				handle.Size = Vector3.new(0.5, 0.5, 1)
				handle.Transparency = 1
				handle.CanCollide = false
				handle.Anchored = false
				handle.Parent = tool
			end
		end
		
		newRod:Destroy()
		newRod = tool
	else
		newRod.Name = rodId
		local handle = newRod:FindFirstChild("Handle")
		if not handle then
			handle = newRod:FindFirstChildWhichIsA("BasePart", true)
			if handle then
				handle.Name = "Handle"
				handle.Parent = newRod
			end
		end
	end

	autoWeldRodParts(newRod)
	newRod.Parent = backpack

	local character = player.Character
	local humanoid = character and character:FindFirstChildOfClass("Humanoid")
	if equipNow and humanoid then
		humanoid:EquipTool(newRod)
	end

	return true
end

local function normalizeEquipmentData(data)
	return {
		OwnedRods = data.OwnedRods or { "WoodRod" },
		OwnedFloaters = data.OwnedFloaters or { "Floater_Doll" },
		EquippedRod = data.EquippedRod or "",
		EquippedFloater = data.EquippedFloater,
		Money = data.Money or 0,
	}
end

local function giveSavedRodForPlayer(player)
	task.defer(function()
		local backpack = player:FindFirstChild("Backpack") or player:WaitForChild("Backpack", 5)
		if not backpack then return end

		local data = nil
		for _ = 1, 20 do
			data = DataHandler:GetData(player)
			if data then break end
			task.wait(0.25)
		end

		local rodId = data and data.EquippedRod
		if rodId and rodId ~= "" then
			giveRodTool(player, rodId, false)
		end
	end)
end

function RodShopService:GetShopData(player)
	local data = DataHandler:GetData(player)
	if not data then return nil end

	local equipmentData = normalizeEquipmentData(data)
	equipmentData.Rods = RodShopConfig.Rods or {}
	equipmentData.Floaters = RodShopConfig.Floaters or {}
	return equipmentData
end

function RodShopService:GetOwnedItems(player)
	local data = DataHandler:GetData(player)
	if not data then return nil end
	return normalizeEquipmentData(data)
end

function RodShopService:BuyRod(player, rodId)
	if type(rodId) ~= "string" then return false end
	local data = DataHandler:GetData(player)
	if not data then return false end

	local rodData = getRodData(rodId)
	if not rodData then
		sendNotification(player, "Invalid rod!", "error")
		return false
	end

	if rodData.AcquisitionType and rodData.AcquisitionType ~= "Coins" then
		sendNotification(player, string.format("This rod must be acquired via %s!", rodData.AcquisitionType:upper()), "error")
		return false
	end

	-- Enforce Level Unlock Check
	local unlockLevel = rodData.UnlockLevel or 1
	local playerLevel = data.Level or (data.TotalFishCaught and math.floor(data.TotalFishCaught / 5) + 1) or 1
	if playerLevel < unlockLevel then
		sendNotification(player, string.format("Level %d Required to buy this rod! (Your Level: %d)", unlockLevel, playerLevel), "error")
		return false
	end

	if not data.OwnedRods then
		DataHandler:Set(player, "OwnedRods", { "WoodRod" })
	end
	if DataHandler:ArrayContains(player, "OwnedRods", rodId) then
		sendNotification(player, "You already own this rod!", "warning")
		return false
	end

	if rodData.IsPremium then
		if rodData.ProductId and rodData.ProductId ~= 0 then
			MarketplaceService:PromptProductPurchase(player, rodData.ProductId)
		else
			sendNotification(player, "This item is not available yet!", "error")
		end
		return false
	end

	local price = rodData.Price or 0
	if (data.Money or 0) < price then
		sendNotification(player, string.format("Not enough money! Need $%d", price), "error")
		return false
	end

	DataHandler:Increment(player, "Money", -price)
	DataHandler:AddToArray(player, "OwnedRods", rodId)
	DataHandler:SavePlayer(player)

	self.Client.ShopUpdated:Fire(player, "Rod", rodId)
	sendNotification(player, string.format("Purchased %s for $%d!", rodData.DisplayName or rodId, price), "success")
	return true
end

function RodShopService:BuyFloater(player, floaterId)
	if type(floaterId) ~= "string" then return false end
	local data = DataHandler:GetData(player)
	if not data then return false end

	local floaterData = getFloaterData(floaterId)
	if not floaterData then
		sendNotification(player, "Invalid floater!", "error")
		return false
	end

	if not data.OwnedFloaters then
		DataHandler:Set(player, "OwnedFloaters", { "Floater_Doll" })
	end
	if DataHandler:ArrayContains(player, "OwnedFloaters", floaterId) then
		sendNotification(player, "You already own this floater!", "warning")
		return false
	end

	if floaterData.IsPremium then
		if floaterData.ProductId and floaterData.ProductId ~= 0 then
			MarketplaceService:PromptProductPurchase(player, floaterData.ProductId)
		else
			sendNotification(player, "This item is not available yet!", "error")
		end
		return false
	end

	local price = floaterData.Price or 0
	if (data.Money or 0) < price then
		sendNotification(player, string.format("Not enough money! Need $%d", price), "error")
		return false
	end

	DataHandler:Increment(player, "Money", -price)
	DataHandler:AddToArray(player, "OwnedFloaters", floaterId)
	DataHandler:SavePlayer(player)

	self.Client.ShopUpdated:Fire(player, "Floater", floaterId)
	sendNotification(player, string.format("Purchased %s for $%d!", floaterData.DisplayName or floaterId, price), "success")
	return true
end

function RodShopService:EquipRod(player, rodId)
	if type(rodId) ~= "string" then return false end
	local data = DataHandler:GetData(player)
	if not data then return false end

	if not data.OwnedRods then
		DataHandler:Set(player, "OwnedRods", { "WoodRod" })
		data.OwnedRods = { "WoodRod" }
	end

	if not DataHandler:ArrayContains(player, "OwnedRods", rodId) then
		sendNotification(player, "You don't own this rod!", "error")
		return false
	end

	local rodData = getRodData(rodId)
	if not rodData then
		sendNotification(player, "Invalid rod!", "error")
		return false
	end

	DataHandler:Set(player, "EquippedRod", rodId)

	local gaveTool = giveRodTool(player, rodId, true)
	if not gaveTool and rodId ~= "WoodRod" then
		DataHandler:Set(player, "EquippedRod", "WoodRod")
		if not DataHandler:ArrayContains(player, "OwnedRods", "WoodRod") then
			DataHandler:AddToArray(player, "OwnedRods", "WoodRod")
		end
		giveRodTool(player, "WoodRod", true)
		rodId = "WoodRod"
		rodData = getRodData(rodId) or rodData
		sendNotification(player, "Rod not found. Equipped WoodRod as fallback.", "warning")
	end

	local payload = {
		Type = "Rod",
		RodId = rodId,
		EquippedRod = rodId,
		EquippedFloater = data.EquippedFloater,
	}
	self.Client.EquipmentChanged:Fire(player, payload)
	sendNotification(player, string.format("Equipped %s!", rodData.DisplayName or rodId), "success")
	return true
end

function RodShopService:UnequipRod(player)
	local data = DataHandler:GetData(player)
	if not data then return false end

	DataHandler:Set(player, "EquippedRod", "")
	removeRodTools(player)

	local payload = {
		Type = "Rod",
		RodId = nil,
		EquippedRod = "",
		EquippedFloater = data.EquippedFloater,
	}
	self.Client.EquipmentChanged:Fire(player, payload)
	sendNotification(player, "Rod unequipped!", "info")
	return true
end

function RodShopService:EquipFloater(player, floaterId)
	if type(floaterId) ~= "string" then return false end
	local data = DataHandler:GetData(player)
	if not data then return false end

	if not data.OwnedFloaters then
		DataHandler:Set(player, "OwnedFloaters", { "Floater_Doll" })
		data.OwnedFloaters = { "Floater_Doll" }
	end

	if not DataHandler:ArrayContains(player, "OwnedFloaters", floaterId) then
		sendNotification(player, "You don't own this floater!", "error")
		return false
	end

	local floaterData = getFloaterData(floaterId)
	if not floaterData then
		sendNotification(player, "Invalid floater!", "error")
		return false
	end

	DataHandler:Set(player, "EquippedFloater", floaterId)

	-- Register with AssetPreviewService
	local AssetPreviewService = Knit.GetService("AssetPreviewService")
	if AssetPreviewService then
		AssetPreviewService:RegisterActiveFloater(player, floaterId)
	end

	local payload = {
		Type = "Floater",
		FloaterId = floaterId,
		EquippedRod = data.EquippedRod,
		EquippedFloater = floaterId,
	}
	self.Client.EquipmentChanged:Fire(player, payload)
	sendNotification(player, string.format("Equipped %s!", floaterData.DisplayName or floaterId), "success")
	return true
end

function RodShopService:UnequipFloater(player)
	-- Floaters cannot be unequipped. Players must swap to a different floater instead.
	sendNotification(player, "Floater cannot be unequipped! Swap to another floater instead.", "warning")
	return false
end

function RodShopService.Client:GetShopData(player)
	return RodShopService:GetShopData(player)
end

function RodShopService.Client:GetOwnedItems(player)
	return RodShopService:GetOwnedItems(player)
end

function RodShopService.Client:BuyRod(player, rodId)
	return RodShopService:BuyRod(player, rodId)
end

function RodShopService.Client:BuyFloater(player, floaterId)
	return RodShopService:BuyFloater(player, floaterId)
end

function RodShopService.Client:EquipRod(player, rodId)
	return RodShopService:EquipRod(player, rodId)
end

function RodShopService.Client:UnequipRod(player)
	return RodShopService:UnequipRod(player)
end

function RodShopService.Client:EquipFloater(player, floaterId)
	return RodShopService:EquipFloater(player, floaterId)
end

function RodShopService.Client:UnequipFloater(player)
	return RodShopService:UnequipFloater(player)
end

function RodShopService:KnitInit() end

local playerJanitors = {}

function RodShopService:KnitStart()
	local function setupPlayer(player)
		local pJanitor = Janitor.new()
		playerJanitors[player] = pJanitor

		pJanitor:Add(player.CharacterAdded:Connect(function()
			giveSavedRodForPlayer(player)
		end))

		giveSavedRodForPlayer(player)

		-- Register active floater
		task.spawn(function()
			local data = DataHandler:GetData(player)
			if not data then
				for _ = 1, 10 do
					task.wait(0.5)
					data = DataHandler:GetData(player)
					if data then break end
				end
			end
			local equippedFloater = data and data.EquippedFloater or "Floater_Doll"
			local AssetPreviewService = Knit.GetService("AssetPreviewService")
			if AssetPreviewService then
				AssetPreviewService:RegisterActiveFloater(player, equippedFloater)
			end
		end)
	end

	self._trove:Add(Players.PlayerAdded:Connect(setupPlayer))
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		local pJanitor = playerJanitors[player]
		if pJanitor then
			pJanitor:Destroy()
			playerJanitors[player] = nil
		end
	end))

	for _, player in ipairs(Players:GetPlayers()) do
		setupPlayer(player)
	end
	print("[ROD SHOP SERVICE] Started")
end

function RodShopService:Destroy()
	for player, pJanitor in pairs(playerJanitors) do
		pJanitor:Destroy()
	end
	playerJanitors = nil
	self._trove:Destroy()
end

return RodShopService