-- DONATE SERVICE
-- Layer 2 (Application) - Orchestrates donation flow
-- Replaces: DonateServer.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local MarketplaceService = game:GetService("MarketplaceService")
local DataStoreService = game:GetService("DataStoreService")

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
local DonateConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("DonateConfig"))
local DataStoreConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("DataStoreConfig"))

local DonateService = Knit.CreateService({
	Name = "DonateService",
	Client = {
		-- Signals (replaces RemoteEvents)
		DonationProcessed = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local DonationLeaderboard = DataStoreService:GetOrderedDataStore(DataStoreConfig.Leaderboards.Donation)

-- CLIENT-FACING METHODS

-- Replaces the legacy donate data request endpoint
function DonateService.Client:GetDonateData(player)
	local data = DataHandler:GetData(player)
	if not data then
		return {
			TotalDonations = 0,
			HasDonaturTitle = false,
		}
	end

	local hasDonatur = data.TotalDonations >= DonateConfig.DonationThreshold

	return {
		TotalDonations = data.TotalDonations or 0,
		HasDonaturTitle = hasDonatur,
	}
end

-- Replaces the legacy donate purchase endpoint
function DonateService.Client:PurchaseDonation(player, productId)
	if not productId or productId == 0 then
		-- Use NotificationServer if available (legacy bridge)
		local ok, NotificationService = pcall(function()
			return require(script.Parent.Parent:WaitForChild("NotificationServer"))
		end)
		if ok then
			NotificationService:Send(player, {
				Message = "Product ID not configured!",
				Type = "error",
				Duration = 3,
			})
		end
		return
	end

	print(string.format("[DONATE SERVICE] Purchase request: %s - Product %d", player.Name, productId))
	MarketplaceService:PromptProductPurchase(player, productId)
end

-- PRIVATE METHODS

local function updateDonationLeaderboard()
	local leaderboardPart = workspace:FindFirstChild("DonationLeaderboard")
	if not leaderboardPart then return end

	local surfaceGui = leaderboardPart:FindFirstChild("SurfaceGui")
	if not surfaceGui then return end

	local scrollingFrame = surfaceGui:FindFirstChild("ScrollingFrame")
	if not scrollingFrame then return end

	local sample = scrollingFrame:FindFirstChild("Sample")
	if not sample then return end

	sample.Visible = false

	for _, child in pairs(scrollingFrame:GetChildren()) do
		if child:IsA("Frame") and child.Name ~= "Sample" then
			child:Destroy()
		end
	end

	local success, data = pcall(function()
		return DonationLeaderboard:GetSortedAsync(false, 10)
	end)

	if not success then return end

	local page = data:GetCurrentPage()

	for rank, entry in ipairs(page) do
		local userId = tonumber(entry.key)
		local totalDonated = entry.value

		local nameSuccess, username = pcall(function()
			return Players:GetNameFromUserIdAsync(userId)
		end)

		local displayName = nameSuccess and username or "Player"

		local newFrame = sample:Clone()
		newFrame.Name = "Entry" .. rank
		newFrame.Visible = true

		local rankLabel = newFrame:FindFirstChild("Rank")
		if rankLabel then rankLabel.Text = "#" .. rank end

		local nameLabel = newFrame:FindFirstChild("PlayerName")
		if nameLabel then nameLabel.Text = displayName end

		local valueLabel = newFrame:FindFirstChild("Amount")
		if valueLabel then valueLabel.Text = "R$" .. tostring(totalDonated) end

		newFrame.Parent = scrollingFrame
	end

	print("[DONATE SERVICE] Leaderboard updated")
end

-- LIFECYCLE

function DonateService:KnitStart()
	-- Auto update leaderboard every 60 seconds
	self._trove:Add(task.spawn(function()
		task.wait(3)
		updateDonationLeaderboard()
		while task.wait(60) do
			updateDonationLeaderboard()
		end
	end))

	print("[DONATE SERVICE] Started")
end

function DonateService:KnitInit()
	print("[DONATE SERVICE] Initialized")
end

function DonateService:Destroy()
	self._trove:Destroy()
end

return DonateService
