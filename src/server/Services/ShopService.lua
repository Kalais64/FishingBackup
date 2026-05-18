-- SHOP SERVICE
-- Layer 2 (Application) - Orchestrates shop purchases
-- Replaces: ShopServer.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local ServerScriptService = game:GetService("ServerScriptService")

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
local NotificationService = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local TitleServer = require(ServerScriptService:WaitForChild("TitleServer"))
local ShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ShopConfig"))

local PASSIVE_INCOME_INTERVAL = 30
local SHOP_INTERACT_DISTANCE = 30 -- studs max distance to shop NPC

-- Rate limiter for shop purchases
local purchaseCooldowns = {} -- { [userId] = lastTime }
local PURCHASE_COOLDOWN = 1.0 -- seconds between purchases

local shopPositionCache = nil -- Vector3 or nil

local ShopService = Knit.CreateService({
	Name = "ShopService",
	Client = {
		PlayerDataUpdated = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

-- PRIVATE METHODS

local function findMoneyPackByProductId(productId)
	local numericProductId = tonumber(productId)
	if not numericProductId then return nil end

	for _, pack in ipairs(ShopConfig.MoneyPacks or {}) do
		if pack.ProductId == numericProductId then
			return pack
		end
	end

	return nil
end

local function hasGamepass(userId, gamepassId)
	if not gamepassId or gamepassId == 0 then return false end

	local success, hasPass = pcall(function()
		return MarketplaceService:UserOwnsGamePassAsync(userId, gamepassId)
	end)

	return success and hasPass
end

local function sendDataUpdate(self, player)
	local data = DataHandler:GetData(player)
	if not data then return end

	pcall(function()
		self.Client.PlayerDataUpdated:Fire(player, {
			Money = data.Money,
			OwnedAuras = data.OwnedAuras,
			OwnedTools = data.OwnedTools,
		})
	end)
end

local function findItemConfig(itemType, itemId)
	local configList, idField
	if itemType == "Aura" then
		configList = ShopConfig.Auras
		idField = "AuraId"
	elseif itemType == "Tool" then
		configList = ShopConfig.Tools
		idField = "ToolId"
	else
		return nil
	end
	if not configList then return nil end
	for _, item in ipairs(configList) do
		if item[idField] == itemId then
			return item
		end
	end
	return nil
end

-- Cari posisi Shop NPC/model di workspace (dipanggil saat KnitStart)
local function findShopPosition()
	-- Cari model "EquipmentShop" atau "Shop" di workspace
	local shopNames = { "EquipmentShop", "Shop", "ShopNPC" }
	for _, name in ipairs(shopNames) do
		local found = game:GetService("Workspace"):FindFirstChild(name, true)
		if found then
			if found:IsA("Model") and found.PrimaryPart then
				return found.PrimaryPart.Position
			elseif found:IsA("Model") then
				local part = found:FindFirstChildWhichIsA("BasePart", true)
				if part then return part.Position end
			elseif found:IsA("BasePart") then
				return found.Position
			end
		end
	end
	return nil
end

-- Validasi jarak pemain ke shop NPC
local function isPlayerNearShop(player)
	if not shopPositionCache then return true end -- graceful degradation
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if not hrp then return false end
	return (hrp.Position - shopPositionCache).Magnitude <= SHOP_INTERACT_DISTANCE
end

local function checkPurchaseRate(player)
	local uid = player.UserId
	local now = os.clock()
	if purchaseCooldowns[uid] and (now - purchaseCooldowns[uid]) < PURCHASE_COOLDOWN then
		return false
	end
	purchaseCooldowns[uid] = now
	return true
end

-- CLIENT-FACING METHODS

function ShopService.Client:GetShopData(player)
	local data = DataHandler:GetData(player)
	if not data then
		return {
			Money = 0,
			OwnedAuras = {},
			OwnedTools = {},
			OwnedGamepasses = {},
		}
	end

	local ownedGamepasses = {}
	if ShopConfig.Gamepasses then
		for _, gamepass in ipairs(ShopConfig.Gamepasses) do
			if hasGamepass(player.UserId, gamepass.GamepassId) then
				table.insert(ownedGamepasses, gamepass.Name)
			end
		end
	end

	return {
		Money = data.Money or 0,
		OwnedAuras = data.OwnedAuras or {},
		OwnedTools = data.OwnedTools or {},
		OwnedGamepasses = ownedGamepasses,
	}
end

function ShopService.Client:PurchaseItem(player, itemType, itemId)
	if itemType ~= "Aura" and itemType ~= "Tool" then return end
	if not checkPurchaseRate(player) then return end

	-- SECURITY: Physicality pillar — validasi jarak ke shop NPC
	if not isPlayerNearShop(player) then
		NotificationService:Send(player, {
			Message = "You are too far from the shop!",
			Type = "error",
			Duration = 3,
		})
		return
	end

	local itemConfig = findItemConfig(itemType, itemId)
	if not itemConfig then
		NotificationService:Send(player, {
			Message = "Item not found!",
			Type = "error",
			Duration = 3,
		})
		return
	end

	local price = itemConfig.Price
	local isPremium = itemConfig.IsPremium
	local productId = itemConfig.ProductId

	local arrayField = itemType == "Aura" and "OwnedAuras" or "OwnedTools"
	if DataHandler:ArrayContains(player, arrayField, itemId) then
		NotificationService:Send(player, {
			Message = "You already own this item!",
			Type = "error",
			Duration = 3,
		})
		return
	end

	if isPremium then
		if not productId or productId == 0 then
			NotificationService:Send(player, {
				Message = "Invalid product ID!",
				Type = "error",
				Duration = 3,
			})
			return
		end
		MarketplaceService:PromptProductPurchase(player, productId)
	else
		local currentMoney = DataHandler:Get(player, "Money") or 0

		if currentMoney >= price then
			DataHandler:Increment(player, "Money", -price)
			DataHandler:AddToArray(player, arrayField, itemId)
			DataHandler:SavePlayer(player)

			NotificationService:Send(player, {
				Message = string.format("Purchased %s for $%d!", itemId, price),
				Type = "success",
				Duration = 5,
				Icon = "✅",
			})

			sendDataUpdate(self, player)
		else
			NotificationService:Send(player, {
				Message = "Not enough money!",
				Type = "error",
				Duration = 3,
			})
		end
	end
end

function ShopService.Client:PurchaseGamepass(player, gamepassName)
	local gamepassData = nil
	for _, gp in ipairs(ShopConfig.Gamepasses) do
		if gp.Name == gamepassName then
			gamepassData = gp
			break
		end
	end

	if not gamepassData then
		NotificationService:Send(player, {
			Message = "Invalid gamepass!",
			Type = "error",
		})
		return
	end

	if gamepassData.GamepassId == 0 then
		NotificationService:Send(player, {
			Message = "Gamepass ID not configured!",
			Type = "error",
		})
		return
	end

	MarketplaceService:PromptGamePassPurchase(player, gamepassData.GamepassId)
end

function ShopService.Client:PurchaseMoneyPack(player, productId)
	local moneyPack = findMoneyPackByProductId(productId)
	if not moneyPack or moneyPack.ProductId == 0 then
		NotificationService:Send(player, {
			Message = "Invalid money pack!",
			Type = "error",
		})
		return
	end

	MarketplaceService:PromptProductPurchase(player, moneyPack.ProductId)
end

-- LIFECYCLE

function ShopService:KnitInit()
	-- Cache posisi shop NPC saat init
	shopPositionCache = findShopPosition()
	if not shopPositionCache then
		__warn("[SHOP SERVICE] WARNING: Shop NPC not found in workspace. Proximity check disabled (graceful degradation).")
	end
	print("[SHOP SERVICE] Initialized")
end

function ShopService:KnitStart()
	-- Handle Gamepass Purchase Success
	self._trove:Add(MarketplaceService.PromptGamePassPurchaseFinished:Connect(function(player, gamepassId, wasPurchased)
		if not wasPurchased then return end

		for _, gp in ipairs(ShopConfig.Gamepasses) do
			if gp.GamepassId == gamepassId then
				DataHandler:AddToArray(player, "OwnedGamepasses", gp.Name)

				if gp.Name ~= "x2 Summit" and gp.Name ~= "x4 Summit" then
					TitleServer:SetTitle(player, gp.Name, "gamepass", true)
				end

				DataHandler:SavePlayer(player)

				NotificationService:Send(player, {
					Message = string.format("You now have %s! 🎉", gp.DisplayName),
					Type = "success",
					Duration = 5,
					Icon = gp.Icon or "🌟",
				})

				sendDataUpdate(self, player)
				break
			end
		end
	end))

	-- Passive income
	self._trove:Add(Players.PlayerAdded:Connect(function(player)
		task.spawn(function()
			while player.Parent do
				task.wait(PASSIVE_INCOME_INTERVAL)
				if not player.Parent then break end
				DataHandler:Increment(player, "Money", PASSIVE_INCOME_INTERVAL)
				sendDataUpdate(self, player)
			end
		end)
	end))

	-- Cleanup on player removal
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		purchaseCooldowns[player.UserId] = nil
	end))

	print("[SHOP SERVICE] Started")
end

function ShopService:Destroy()
	for uid in pairs(purchaseCooldowns) do
		purchaseCooldowns[uid] = nil
	end
	self._trove:Destroy()
end

return ShopService
