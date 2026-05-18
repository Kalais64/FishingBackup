-- REDEEM CONTROLLER
-- Thin application coordinator connecting server services and client presenters
local RS = game:GetService("ReplicatedStorage")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local RedeemConfig = require(RS:WaitForChild("Modules"):WaitForChild("RedeemConfig"))
local RedeemPresenter = require(script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("RedeemPresenter"))

local RedeemController = Knit.CreateController({ Name = "RedeemController", _trove = Janitor.new() })

function RedeemController:KnitInit() end

function RedeemController:KnitStart()
	self._redeemService = Knit.GetService("RedeemService")

	-- Instantiate Layer 1 Presenter
	self._presenter = RedeemPresenter.new(self)
	self._trove:Add(self._presenter)

	-- Check admin privileges asynchronously
	task.spawn(function()
		task.wait(2)
		local ok, result = pcall(function() return self._redeemService:CheckAdmin() end)
		if ok and result then
			self._presenter:SetAdminVisible(true)
		else
			self._presenter:SetAdminVisible(false)
		end
	end)

	print("[REDEEM CONTROLLER] Started and bound to RedeemPresenter")
end

function RedeemController:RequestRefreshCodes()
	task.spawn(function()
		local ok, codes = pcall(function() return self._redeemService:GetAllCodes() end)
		if ok and codes then
			self._presenter:DisplayAvailableCodes(codes)
		end
	end)
end

function RedeemController:RequestRewardOptions(rewardType)
	task.spawn(function()
		local ok, options = pcall(function() return self._redeemService:GetRewardOptions(rewardType) end)
		if ok and options then
			self._presenter:DisplayRewardOptions(rewardType, options)
		end
	end)
end

function RedeemController:RequestRedeem(code)
	local COLORS = RedeemConfig.Colors
	self._presenter:SetRedeemButtonState("REDEEMING...", COLORS.Button)

	task.spawn(function()
		local ok, result = pcall(function() return self._redeemService:RedeemCode(code) end)
		task.wait(0.5)
		self._presenter:SetRedeemButtonState("REDEEM", COLORS.Accent)
		self._presenter:ClearRedeemInput()
	end)
end

function RedeemController:RequestCreateCode(code, rewardType, rewardValue, maxUses)
	local COLORS = RedeemConfig.Colors
	self._presenter:SetCreateButtonState("CREATING...", COLORS.Button)

	task.spawn(function()
		local ok, result = pcall(function() return self._redeemService:CreateCode(code, rewardType, rewardValue, maxUses) end)
		task.wait(0.5)
		self._presenter:SetCreateButtonState("CREATE CODE", COLORS.Success)
		self._presenter:ClearCreateInputs()
	end)
end

function RedeemController:Destroy()
	self._trove:Destroy()
end

return RedeemController
