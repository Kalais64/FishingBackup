-- MARKETPLACE HANDLER SERVICE
-- Replaces: MarketplaceHandler.server.lua (552 lines)
-- This handles ProcessReceipt - no remotes, internal only
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MPS = game:GetService("MarketplaceService")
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
local ShopConfig = require(RS:WaitForChild("Modules"):WaitForChild("ShopConfig"))
local DonateConfig = require(RS:WaitForChild("Modules"):WaitForChild("DonateConfig"))

local MarketplaceHandlerService = Knit.CreateService({ Name = "MarketplaceHandlerService", Client = {}, _trove = Janitor.new() })

function MarketplaceHandlerService:KnitInit() end

function MarketplaceHandlerService:KnitStart()
	-- ProcessReceipt handler
	MPS.ProcessReceipt = function(receiptInfo)
		local player = Players:GetPlayerByUserId(receiptInfo.PlayerId)
		if not player then return Enum.ProductPurchaseDecision.NotProcessedYet end

		local data = DataHandler:GetData(player)
		if not data then return Enum.ProductPurchaseDecision.NotProcessedYet end

		-- Deduplication: idempotent grant — if already processed, return PurchaseGranted immediately
		local receiptKey = tostring(receiptInfo.PurchaseId)
		if type(data.ProcessedReceipts) == "table" and data.ProcessedReceipts[receiptKey] then
			if DataHandler:IsProcessedReceiptSaved(player, receiptKey) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end

			if DataHandler:SavePlayer(player) and DataHandler:IsProcessedReceiptSaved(player, receiptKey) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end

			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		local productId = receiptInfo.ProductId
		local granted = false

		-- Check MoneyPacks
		if ShopConfig.MoneyPacks then
			for _, pack in ipairs(ShopConfig.MoneyPacks) do
				if pack.ProductId == productId then
					DataHandler:Increment(player, "Money", pack.Amount)
					NotificationServer:Send(player, {Message=string.format("Received $%d!", pack.Amount), Type="success", Duration=5, Icon="💰"})
					granted = true
					break
				end
			end
		end

		-- Check DonateConfig
		if not granted and DonateConfig.Products then
			for _, prod in ipairs(DonateConfig.Products) do
				if prod.ProductId == productId then
					-- Handle donate product (reward logic goes here)
					granted = true
					break
				end
			end
		end

		if granted then
			-- Record receipt before saving so it persists even if the game crashes mid-save
			if type(data.ProcessedReceipts) ~= "table" then
				data.ProcessedReceipts = {}
			end
			data.ProcessedReceipts[receiptKey] = os.time()
			if DataHandler:SavePlayer(player) and DataHandler:IsProcessedReceiptSaved(player, receiptKey) then
				return Enum.ProductPurchaseDecision.PurchaseGranted
			end
			return Enum.ProductPurchaseDecision.NotProcessedYet
		end

		return Enum.ProductPurchaseDecision.NotProcessedYet
	end
	print("[MARKETPLACE HANDLER SERVICE] Started")
end

function MarketplaceHandlerService:Destroy() self._trove:Destroy() end
return MarketplaceHandlerService
