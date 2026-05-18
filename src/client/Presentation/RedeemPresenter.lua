local RedeemPresenter = {}
RedeemPresenter.__index = RedeemPresenter

local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

function RedeemPresenter.new(controller)
	local self = setmetatable({}, RedeemPresenter)
	self._controller = controller
	self._trove = Janitor.new()
	self._isOpen = false
	self._isAdmin = false
	self._selectedReward = nil

	self:InitUI()
	return self
end

function RedeemPresenter:InitUI()
	local player = Players.LocalPlayer
	local playerGui = player:WaitForChild("PlayerGui")
	local screenGui = playerGui:WaitForChild("RedeemGui")
	self._screenGui = screenGui
	screenGui.Enabled = true

	local mainPanel = screenGui:WaitForChild("MainPanel")
	self._mainPanel = mainPanel

	local header = mainPanel:WaitForChild("Header")
	local closeBtn = header:WaitForChild("CloseBtn")
	self._closeBtn = closeBtn

	local mainTabFrame = mainPanel:WaitForChild("MainTabFrame")
	self._mainTabs = {
		["Redeem Codes"] = mainTabFrame:WaitForChild("RedeemCodes"),
		["Create Redeem Code"] = mainTabFrame:WaitForChild("CreateRedeemCode"),
		["Available Codes"] = mainTabFrame:WaitForChild("AvailableCodes"),
	}

	local contentContainer = mainPanel:WaitForChild("ContentContainer")
	self._redeemContent = contentContainer:WaitForChild("RedeemContent")
	self._codeInputBox = self._redeemContent:WaitForChild("CodeInputFrame"):WaitForChild("CodeInputBox")
	self._redeemButton = self._redeemContent:WaitForChild("RedeemButton")

	self._createContent = contentContainer:WaitForChild("CreateContent")
	local rewardTabFrame = self._createContent:WaitForChild("RewardTabFrame")

	local RedeemConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RedeemConfig"))
	self._COLORS = RedeemConfig.Colors
	self._animationDuration = RedeemConfig.AnimationDuration

	self._rewardTabs = {}
	for _, rt in ipairs(RedeemConfig.AdminTabs) do
		self._rewardTabs[rt] = rewardTabFrame:WaitForChild(rt)
	end

	self._rewardScrollFrame = self._createContent:WaitForChild("RewardScrollFrame")

	local codeCreationFrame = self._createContent:WaitForChild("CodeCreationFrame")
	self._createCodeInput = codeCreationFrame:WaitForChild("CodeInputContainer"):WaitForChild("CreateCodeInput")
	self._maxUsesInput = codeCreationFrame:WaitForChild("MaxUsesContainer"):WaitForChild("MaxUsesInput")
	self._createCodeButton = codeCreationFrame:WaitForChild("CreateCodeButton")

	self._availableContent = contentContainer:WaitForChild("AvailableContent")
	self._availableScrollFrame = self._availableContent:WaitForChild("AvailableScrollFrame")
	self._refreshBtn = self._availableContent:WaitForChild("RefreshBtn")

	local templates = screenGui:WaitForChild("Templates")
	self._codeCardTemplate = templates:WaitForChild("CodeCardTemplate")
	self._rewardCardTemplate = templates:WaitForChild("RewardCardTemplate")

	-- Close button hover animations
	self._trove:Add(closeBtn.MouseEnter:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(200,50,55)}):Play()
	end))
	self._trove:Add(closeBtn.MouseLeave:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(237,66,69)}):Play()
	end))

	self._trove:Add(closeBtn.MouseButton1Click:Connect(function()
		self:HidePanel()
	end))

	-- Refresh button click
	self._trove:Add(self._refreshBtn.MouseButton1Click:Connect(function()
		self._controller:RequestRefreshCodes()
	end))

	-- Main tabs click
	for tabName, tab in pairs(self._mainTabs) do
		self._trove:Add(tab.MouseButton1Click:Connect(function()
			self:SetMainTab(tabName)
		end))
	end

	-- Reward tabs click
	for rt, tab in pairs(self._rewardTabs) do
		self._trove:Add(tab.MouseButton1Click:Connect(function()
			self:SetRewardTab(rt)
		end))
	end

	-- Redeem button click
	self._trove:Add(self._redeemButton.MouseButton1Click:Connect(function()
		local code = self._codeInputBox.Text
		if code ~= "" then
			self._controller:RequestRedeem(code)
		end
	end))

	-- Create button click
	self._trove:Add(self._createCodeButton.MouseButton1Click:Connect(function()
		local code = self._createCodeInput.Text
		local maxUses = tonumber(self._maxUsesInput.Text) or 1
		if code ~= "" and self._selectedReward then
			self._controller:RequestCreateCode(code, self._selectedReward.Type, self._selectedReward.Value, maxUses)
		end
	end))

	self:SetupHUDButton(playerGui)
end

function RedeemPresenter:SetupHUDButton(playerGui)
	local hudGui = playerGui:WaitForChild("HUD", 10)
	local rightFrame = hudGui and hudGui:FindFirstChild("Right")
	local buttonTemplate = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")
	if buttonTemplate then
		buttonTemplate.Visible = false
		local bc = buttonTemplate:Clone()
		bc.Name = "RedeemButton"
		bc.Visible = true
		bc.LayoutOrder = 1
		bc.BackgroundTransparency = 1
		bc.Parent = rightFrame
		local fb = bc:FindFirstChild("ImageButton")
		local bt = bc:FindFirstChild("TextLabel")
		if fb then fb.Image = "rbxassetid://97926706883827"; fb.BackgroundTransparency = 1 end
		if bt then bt.Text = "Redeem" end
		if fb then
			self._trove:Add(fb.MouseButton1Click:Connect(function()
				if self._isOpen then
					self:HidePanel()
				else
					self:ShowPanel()
				end
			end))
		end
	end
end

function RedeemPresenter:ShowPanel()
	self._isOpen = true
	self._mainPanel.Visible = true
	self._mainPanel.Position = UDim2.new(0.5,0,1.5,0)
	task.wait()
	TweenService:Create(self._mainPanel, TweenInfo.new(self._animationDuration, Enum.EasingStyle.Back), {
		Position = UDim2.new(0.5,0,0.5,0)
	}):Play()
end

function RedeemPresenter:HidePanel()
	self._isOpen = false
	local t = TweenService:Create(self._mainPanel, TweenInfo.new(self._animationDuration, Enum.EasingStyle.Quad), {
		Position = UDim2.new(0.5,0,1.5,0)
	})
	t:Play()
	self._trove:Add(t.Completed:Connect(function()
		if not self._isOpen then
			self._mainPanel.Visible = false
		end
	end))
end

function RedeemPresenter:SetAdminVisible(adminState)
	self._isAdmin = adminState
	self._mainTabs["Create Redeem Code"].Visible = adminState
	self._mainTabs["Available Codes"].Visible = adminState
end

function RedeemPresenter:SetMainTab(tabName)
	for n, t in pairs(self._mainTabs) do
		t.BackgroundColor3 = (n == tabName) and self._COLORS.Accent or self._COLORS.Button
	end
	self._redeemContent.Visible = (tabName == "Redeem Codes")
	self._createContent.Visible = (tabName == "Create Redeem Code")
	self._availableContent.Visible = (tabName == "Available Codes")
	if tabName == "Available Codes" then
		self._controller:RequestRefreshCodes()
	end
end

function RedeemPresenter:SetRewardTab(rt)
	for t, tb in pairs(self._rewardTabs) do
		tb.BackgroundColor3 = (t == rt) and self._COLORS.Accent or self._COLORS.Button
	end
	self._controller:RequestRewardOptions(rt)
end

function RedeemPresenter:DisplayAvailableCodes(codes)
	for _, c in ipairs(self._availableScrollFrame:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	for _, cd in ipairs(codes) do
		local card = self._codeCardTemplate:Clone()
		card.Visible = true
		card.Parent = self._availableScrollFrame
		card:WaitForChild("CodeLabel").Text = cd.Code
		card:WaitForChild("RewardLabel").Text = string.format("%s: %s", cd.Type, tostring(cd.Reward))
		local rl = card:WaitForChild("RemainingLabel")
		rl.Text = string.format("%d/%d", cd.Remaining, cd.MaxUses)
		rl.TextColor3 = cd.Remaining > 0 and self._COLORS.Success or self._COLORS.Danger
	end
end

function RedeemPresenter:DisplayRewardOptions(rewardType, options)
	for _, c in ipairs(self._rewardScrollFrame:GetChildren()) do
		if c:IsA("Frame") then c:Destroy() end
	end
	self._selectedReward = nil

	for _, opt in ipairs(options) do
		local card = self._rewardCardTemplate:Clone()
		card.Visible = true
		card.Name = opt.Id
		card.Parent = self._rewardScrollFrame
		card:WaitForChild("NameLabel").Text = opt.Name
		card:WaitForChild("ClickBtn").MouseButton1Click:Connect(function()
			for _, ch in ipairs(self._rewardScrollFrame:GetChildren()) do
				if ch:IsA("Frame") then
					local s = ch:FindFirstChildOfClass("UIStroke")
					if s then s.Color = self._COLORS.Border; s.Thickness = 1 end
					ch.BackgroundColor3 = self._COLORS.Panel
				end
			end
			local s = card:FindFirstChildOfClass("UIStroke")
			if s then s.Color = self._COLORS.Accent; s.Thickness = 2 end
			card.BackgroundColor3 = self._COLORS.Selected
			self._selectedReward = (rewardType == "Money" or rewardType == "Summit") and {Type=rewardType, Value=opt.Value} or {Type=rewardType, Value=opt.Id}
		end)
	end
end

function RedeemPresenter:SetRedeemButtonState(text, color)
	self._redeemButton.Text = text
	self._redeemButton.BackgroundColor3 = color
end

function RedeemPresenter:ClearRedeemInput()
	self._codeInputBox.Text = ""
end

function RedeemPresenter:SetCreateButtonState(text, color)
	self._createCodeButton.Text = text
	self._createCodeButton.BackgroundColor3 = color
end

function RedeemPresenter:ClearCreateInputs()
	self._createCodeInput.Text = ""
	self._maxUsesInput.Text = ""
	self._selectedReward = nil
end

function RedeemPresenter:Destroy()
	self._trove:Destroy()
end

return RedeemPresenter
