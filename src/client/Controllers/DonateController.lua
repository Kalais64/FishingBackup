-- DONATE CONTROLLER
-- Layer 2 (Application) - Orchestrates donation UI flow on client
-- Replaces: DonateClient.client.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local UserInputService = game:GetService("UserInputService")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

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

local DonateConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("DonateConfig"))
local Icon = require(ReplicatedStorage:WaitForChild("Icon"))

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local COLORS = DonateConfig.Colors

local DonateController = Knit.CreateController({
	Name = "DonateController",
	_trove = Janitor.new(),
})

local donationData = {
	TotalDonations = 0,
	HasDonaturTitle = false,
}

-- PRIVATE METHODS

local function createCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius)
	return corner
end

local function createDonationCard(self, packageData, index, scrollFrame, donationCardTemplate)
	local DonateService = Knit.GetService("DonateService")
	local card = donationCardTemplate:Clone()
	card.Visible = true
	card.Name = packageData.Title
	card.LayoutOrder = index
	card.Parent = scrollFrame

	local uiStroke = card:WaitForChild("UIStroke")
	uiStroke.Color = packageData.Color

	local icon = card:WaitForChild("Icon")
	icon.TextColor3 = packageData.Color

	-- Thumbnail image
	local thumbImg = Instance.new("ImageLabel")
	thumbImg.Name = "ThumbnailImage"
	thumbImg.AnchorPoint = Vector2.new(0.5, 0.5)
	thumbImg.Size = UDim2.new(0.85, 0, 0.85, 0)
	thumbImg.Position = UDim2.new(0.5, 0, 0.5, 0)
	thumbImg.BackgroundTransparency = 1
	thumbImg.Image = packageData.Thumbnail
	thumbImg.ImageColor3 = Color3.fromRGB(255, 255, 255)
	thumbImg.ScaleType = Enum.ScaleType.Fit
	thumbImg.ZIndex = 5
	createCorner(6).Parent = thumbImg
	thumbImg.Parent = icon

	local titleLabel = card:WaitForChild("TitleLabel")
	titleLabel.Text = packageData.Title

	local descLabel = card:WaitForChild("DescLabel")
	descLabel.Text = packageData.Description

	local priceLabel = card:WaitForChild("PriceLabel")
	priceLabel.Text = "R$" .. tostring(packageData.Amount)

	local donateBtn = card:WaitForChild("DonateBtn")
	donateBtn.BackgroundColor3 = packageData.Color

	self._trove:Add(donateBtn.MouseEnter:Connect(function()
		TweenService:Create(donateBtn, TweenInfo.new(0.2), {BackgroundTransparency = 0.3}):Play()
	end))

	self._trove:Add(donateBtn.MouseLeave:Connect(function()
		TweenService:Create(donateBtn, TweenInfo.new(0.2), {BackgroundTransparency = 0}):Play()
	end))

	self._trove:Add(donateBtn.MouseButton1Click:Connect(function()
		if packageData.ProductId == 0 then
			game.StarterGui:SetCore("SendNotification", {
				Title = "Donate",
				Text = "Product ID has not been set yet! Please contact an admin.",
				Duration = 3,
			})
		else
			DonateService:PurchaseDonation(packageData.ProductId)
		end
	end))
end

local function makeDraggable(self, frame, dragHandle)
	local dragging = false
	local dragInput, mousePos, framePos

	self._trove:Add(dragHandle.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1 then
			dragging = true
			mousePos = input.Position
			framePos = frame.Position

			input.Changed:Connect(function()
				if input.UserInputState == Enum.UserInputState.End then
					dragging = false
				end
			end)
		end
	end))

	self._trove:Add(dragHandle.InputChanged:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseMovement then
			dragInput = input
		end
	end))

	self._trove:Add(UserInputService.InputChanged:Connect(function(input)
		if input == dragInput and dragging then
			local delta = input.Position - mousePos
			local viewport = workspace.CurrentCamera.ViewportSize

			local deltaScaleX = delta.X / viewport.X
			local deltaScaleY = delta.Y / viewport.Y

			frame.Position = UDim2.new(
				framePos.X.Scale + deltaScaleX,
				0,
				framePos.Y.Scale + deltaScaleY,
				0
			)
		end
	end))
end

-- LIFECYCLE

function DonateController:KnitInit()
	print("[DONATE CONTROLLER] Initialized")
end

function DonateController:KnitStart()
	local DonateService = Knit.GetService("DonateService")

	local screenGui = playerGui:WaitForChild("DonateGUI")
	local mainPanel = screenGui:WaitForChild("MainPanel")
	local header = mainPanel:WaitForChild("Header")
	local progressFrame = header:WaitForChild("ProgressFrame")
	local progressLabel = progressFrame:WaitForChild("ProgressLabel")
	local closeBtn = header:WaitForChild("CloseBtn")
	local infoLabel = mainPanel:WaitForChild("InfoLabel")
	local scrollFrame = mainPanel:WaitForChild("ScrollFrame")
	local templates = screenGui:WaitForChild("Templates")
	local donationCardTemplate = templates:WaitForChild("DonationCardTemplate")

	-- Close button hover
	self._trove:Add(closeBtn.MouseEnter:Connect(function()
		closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 55)
	end))
	self._trove:Add(closeBtn.MouseLeave:Connect(function()
		closeBtn.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
	end))

	-- display
	local function updateDisplay()
		progressLabel.Text = string.format("R$%d / R$%d", donationData.TotalDonations, DonateConfig.DonationThreshold)
		if donationData.HasDonaturTitle then
			infoLabel.Text = "✅ You already have the 'Donor' title! Thank you for your support! 💎"
			infoLabel.TextColor3 = COLORS.Success
		end
	end

	-- Refresh data from server via Knit
	local function refreshData()
		local success, data = pcall(function()
			return DonateService:GetDonateData()
		end)
		if success and data then
			donationData = data
			updateDisplay()
		end
	end

	-- Show/Hide panel
	local function showPanel()
		screenGui.Enabled = true
		mainPanel.Visible = true
		refreshData()
	end

	local function hidePanel()
		mainPanel.Visible = false
		screenGui.Enabled = false
	end

	self._trove:Add(closeBtn.MouseButton1Click:Connect(hidePanel))

	-- Create donation cards
	for index, package in ipairs(DonateConfig.Packages) do
		createDonationCard(self, package, index, scrollFrame, donationCardTemplate)
	end

	-- Draggable
	makeDraggable(self, mainPanel, header)

	-- TopbarPlus Icon
	local donateIcon = Icon.new()
		:setImage("rbxassetid://105261272857289")
		:setLabel("Donate")
		:bindEvent("selected", showPanel)
		:bindEvent("deselected", hidePanel)

	print("[DONATE CONTROLLER] Started")
end

function DonateController:Destroy()
	self._trove:Destroy()
end

return DonateController
