-- TRADEKNITCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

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

local TradeKnitController = Knit.CreateController({ Name = "TradeKnitController", _trove = Janitor.new() })

local function runTradeLegacyUI()
local closeTrade

--[[
    TRADE CONTROLLER (CLIENT)
    Place in StarterPlayerScripts/TradeController
    
    Handles all client-side trade UI interactions, animations, and remote events.
    All logic decisions are delegated to the server. This script only renders state.
]]

local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local UserInputService  = game:GetService("UserInputService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- Modules
local Modules     = ReplicatedStorage:WaitForChild("Modules")
local TradeConfig = require(Modules:WaitForChild("TradeConfig"))
local FishConfig  = require(Modules:WaitForChild("FishConfig"))
local Builder     = require(Modules:WaitForChild("TradeUIBuilder"))

local C = TradeConfig.Colors

local function findFishModel(fishId)
	local AssetPreviewService = Knit.GetService("AssetPreviewService")
	if not AssetPreviewService then return nil end

	local previewModel = AssetPreviewService:RequestPreview("FishModels", fishId)
	if not previewModel then
		previewModel = AssetPreviewService:RequestPreview("Fish_Monster", fishId)
	end

	-- Release the preview model on the server immediately since we will clone it locally for the viewport
	if previewModel then
		task.spawn(function()
			AssetPreviewService:ReleasePreview(fishId)
		end)
	end

	return previewModel
end

-- Creates a ViewportFrame inside container showing the fish 3D model.
-- Returns true if successful, false if no model found (caller should fall back to ImageLabel).
local function setupFishViewport(container, fishId, zIndex, size, position)
	local existing = container:FindFirstChild("FishViewport")
	if existing then existing:Destroy() end

	local model = findFishModel(fishId)
	if not model then return false end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "FishViewport"
	viewport.Size = size or UDim2.new(1, -12, 1, -26)
	viewport.Position = position or UDim2.new(0, 6, 0, 4)
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = zIndex
	viewport.Parent = container

	local fishClone = model:Clone()
	local cf, sz = fishClone:GetBoundingBox()
	local maxDim = math.max(sz.X, sz.Y, sz.Z)

	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Scriptable
	local dist = maxDim * 1.4
	cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, maxDim * 0.15, dist), cf.Position)
	cam.Parent = viewport
	viewport.CurrentCamera = cam

	fishClone.Parent = viewport

	local light = Instance.new("PointLight")
	light.Brightness = 1
	light.Range = maxDim * 4
	light.Parent = cam

	return true
end

-- Remotes
local tradeRemotes = ReplicatedStorage:WaitForChild("TradeRemotes", 15)
if not tradeRemotes then
	warn("[TRADE CLIENT] TradeRemotes not found!")
	return
end

local sendRequestEvent    = tradeRemotes:WaitForChild("TradeRequest")
local respondRequestEvent = tradeRemotes:WaitForChild("TradeRespondRequest")
local updateOfferEvent    = tradeRemotes:WaitForChild("TradeUpdateOffer")
local setReadyEvent       = tradeRemotes:WaitForChild("TradeSetReady")
local cancelTradeEvent    = tradeRemotes:WaitForChild("TradeCancelTrade")

local showRequestEvent    = tradeRemotes:WaitForChild("TradeShowRequest")
local openTradeUIEvent    = tradeRemotes:WaitForChild("TradeOpenUI")
local syncOfferEvent      = tradeRemotes:WaitForChild("TradeSyncOffer")
local syncReadyEvent      = tradeRemotes:WaitForChild("TradeSyncReady")
local tradeResultEvent    = tradeRemotes:WaitForChild("TradeResult")
local closeTradeUIEvent   = tradeRemotes:WaitForChild("TradeCloseUI")
local countdownEvent      = tradeRemotes:WaitForChild("TradeCountdown")
local getPlayersFunc      = tradeRemotes:WaitForChild("TradeGetNearbyPlayers")
local getInventoryFunc    = tradeRemotes:WaitForChild("TradeGetMyInventory")

-- STATE
local isTrading = false
local isReady = false
local currentSessionId = nil
local partnerName = ""
local myOffer  = {} -- { [instanceId] = { FishId, InstanceId, Weight, ... } }
local theirOffer = {}

-- BUILD UI (reuse dari StarterGui)
local screenGui       = playerGui:WaitForChild("TradeGUI")
local requestOverlay  = screenGui:WaitForChild("RequestOverlay")
local tradeOverlay    = screenGui:WaitForChild("TradeOverlay")
local inventoryPicker = screenGui:WaitForChild("InventoryPicker")
local tooltip         = screenGui:WaitForChild("Tooltip")
local playerPicker    = screenGui:WaitForChild("PlayerPicker")
local hudButton       = Builder.createTradeHudButton(screenGui)

-- Quick references
local requestPopup    = requestOverlay:FindFirstChild("RequestPopup")
local mainPanel       = tradeOverlay:FindFirstChild("MainTradePanel")
local mySlotsFrame    = mainPanel.Content.MySide.SlotsFrame
local theirSlotsFrame = mainPanel.Content.TheirSide.SlotsFrame
local readyBtn        = mainPanel.BottomBar.ReadyBtn
local cancelBtn       = mainPanel.BottomBar.CancelBtn
local closeBtn        = mainPanel.Header.CloseBtn
local countdownLabel  = mainPanel.BottomBar.CountdownLabel

-- SOUND HELPER
local function playSound(soundId, vol)
	local s = Instance.new("Sound")
	s.SoundId = soundId
	s.Volume = vol or 0.4
	s.Parent = SoundService
	s:Play()
	s.Ended:Connect(function() s:Destroy() end)
end

-- TWEEN HELPERS
local function tweenIn(guiObj, duration)
	guiObj.BackgroundTransparency = 1
	guiObj.Visible = true
	local info = TweenInfo.new(duration or TradeConfig.AnimDuration, Enum.EasingStyle.Back, Enum.EasingDirection.Out)
	TweenService:Create(guiObj, info, {BackgroundTransparency = 0}):Play()
end

local function tweenScale(guiObj, fromScale, toScale, duration)
	if not guiObj:FindFirstChild("_UIScale") then
		local sc = Instance.new("UIScale")
		sc.Name = "_UIScale"
		sc.Parent = guiObj
	end
	local uiScale = guiObj:FindFirstChild("_UIScale")
	uiScale.Scale = fromScale
	TweenService:Create(uiScale, TweenInfo.new(duration or TradeConfig.AnimDuration, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {Scale = toScale}):Play()
end

local function fadeOverlay(overlay, show, duration)
	if show then
		overlay.Visible = true
		overlay.BackgroundTransparency = 1
		TweenService:Create(overlay, TweenInfo.new(duration or 0.2), {BackgroundTransparency = 0.4}):Play()
	else
		TweenService:Create(overlay, TweenInfo.new(duration or 0.15), {BackgroundTransparency = 1}):Play()
		task.delay(duration or 0.15, function()
			overlay.Visible = false
		end)
	end
end

-- TOOLTIP
local function showTooltip(fishId, absPos, instanceData)
	local data = FishConfig.Fish[fishId]
	if not data then return end
	local tip = tooltip
	tip.FishName.Text = data.Name
	tip.Rarity.Text = data.Rarity
	tip.Rarity.TextColor3 = TradeConfig.RarityColors[data.Rarity] or C.Text
	tip.Price.Text = "💰 Value: $" .. tostring(data.Price)
	if instanceData and instanceData.WeightFormatted then
		tip.CountInfo.Text = "⚖ " .. instanceData.WeightFormatted
	elseif instanceData and instanceData.Weight then
		tip.CountInfo.Text = "⚖ " .. tostring(instanceData.Weight) .. " kg"
	else
		tip.CountInfo.Text = ""
	end
	tip.Position = UDim2.new(0, absPos.X + 10, 0, absPos.Y - 95)
	tip.Visible = true
end

local function hideTooltip()
	tooltip.Visible = false
end

-- SLOT RENDERING
local function buildOfferList(offer)
	local fishList = {}
	if type(offer) ~= "table" then
		return fishList
	end

	for key, value in pairs(offer) do
		if type(value) == "table" then
			local fishId = value.FishId or value.fishId or value.id
			if fishId and FishConfig.Fish[fishId] then
				table.insert(fishList, {
					id = fishId,
					instanceId = value.InstanceId or value.instanceId or key,
					count = 1,
					weight = value.Weight,
					weightFormatted = value.WeightFormatted,
					weightTier = value.WeightTier,
					data = FishConfig.Fish[fishId],
				})
			end
		elseif FishConfig.Fish[key] then
			table.insert(fishList, {id = key, count = tonumber(value) or 1, data = FishConfig.Fish[key]})
		end
	end

	table.sort(fishList, function(a, b)
		local ra = TradeConfig.RarityOrder[a.data.Rarity] or 0
		local rb = TradeConfig.RarityOrder[b.data.Rarity] or 0
		if ra ~= rb then return ra > rb end
		if a.id ~= b.id then return a.id < b.id end
		local wa = tonumber(a.weight) or 0
		local wb = tonumber(b.weight) or 0
		if wa ~= wb then return wa > wb end
		return tostring(a.instanceId or "") < tostring(b.instanceId or "")
	end)

	return fishList
end

local function renderSlots(slotsFrame, offer, isMine, zBase)
	local slotIndex = 1
	local fishList = buildOfferList(offer)

	for i = 1, TradeConfig.MaxTradeSlots do
		local slot = slotsFrame:FindFirstChild("Slot_" .. i)
		if not slot then continue end
		local img       = slot:FindFirstChild("FishImage")
		local countLbl  = slot:FindFirstChild("CountLabel")
		local emptyIcon = slot:FindFirstChild("EmptyIcon")

		local entry = fishList[i]
		if entry then
			local fishData = FishConfig.Fish[entry.id]
			if fishData then
				-- Try 3D ViewportFrame first (same as fish inventory); fall back to ImageLabel
				local vpOk = setupFishViewport(slot, entry.id, zBase + 1,
					UDim2.new(1, -12, 1, -26), UDim2.new(0, 6, 0, 4))
				if vpOk then
					img.Visible = false
				else
					local old = slot:FindFirstChild("FishViewport")
					if old then old:Destroy() end
					img.Image = FishConfig.GetFishImage(entry.id)
					img.Visible = true
				end
				countLbl.Text = entry.weightFormatted or ("x" .. entry.count)
				countLbl.Visible = true
				emptyIcon.Visible = false
				slot.BackgroundColor3 = C.SlotFilled
				slot.BackgroundTransparency = 0.20

				-- Rarity border
				local stroke = slot:FindFirstChildOfClass("UIStroke")
				if stroke then
					stroke.Color = TradeConfig.RarityColors[fishData.Rarity] or C.Border
				end
			end
		else
			-- Clear viewport when slot becomes empty
			local old = slot:FindFirstChild("FishViewport")
			if old then old:Destroy() end
			img.Visible = false
			countLbl.Visible = false
			emptyIcon.Visible = true
			slot.BackgroundColor3 = C.SlotEmpty
			slot.BackgroundTransparency = 0.40
			local stroke = slot:FindFirstChildOfClass("UIStroke")
			if stroke then stroke.Color = C.Border end
		end
	end
end

local function refreshUI()
	renderSlots(mySlotsFrame, myOffer, true, 35)
	renderSlots(theirSlotsFrame, theirOffer, false, 35)

	-- ready button text (via ButtonLabel child, not TextButton.Text)
	local readyLabel = readyBtn:FindFirstChild("ButtonLabel")
	if isReady then
		if readyLabel then readyLabel.Text = "🔓 Unready" end
		readyBtn.BackgroundColor3 = C.Warning
	else
		if readyLabel then readyLabel.Text = "🔒 Ready" end
		readyBtn.BackgroundColor3 = C.Ready
	end

	-- header with partner name
	local headerTitle = mainPanel.Header.HeaderTitle
	headerTitle.Text = "🐟 Trade with " .. partnerName
end

-- INVENTORY PICKER
local function openInventoryPicker()
	inventoryPicker.Visible = true
	tweenScale(inventoryPicker, 0.85, 1, 0.2)
	playSound(TradeConfig.Sounds.RequestPop, 0.3)

	-- Fetch available fish
	local ok, fishInv = pcall(function()
		return getInventoryFunc:InvokeServer()
	end)
	if not ok or type(fishInv) ~= "table" then
		warn("[TRADE CLIENT] Failed to fetch inventory:", fishInv)
		fishInv = {}
	end
	local scroll = inventoryPicker:FindFirstChild("FishScroll")
	if not scroll then return end

	-- Clear old items
	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("GuiObject") and not child:IsA("UIGridLayout") then
			child:Destroy()
		end
	end

	-- Build sorted list
	local fishList = {}
	if type(fishInv.FishList) == "table" then
		for _, entry in ipairs(fishInv.FishList) do
			local fishId = entry.FishId
			if fishId and FishConfig.Fish[fishId] then
				if type(entry.Instances) == "table" and #entry.Instances > 0 then
					for _, instance in ipairs(entry.Instances) do
						table.insert(fishList, {
							id = fishId,
							instanceId = instance.InstanceId,
							count = 1,
							weight = instance.Weight,
							weightFormatted = instance.WeightFormatted,
							weightTier = instance.WeightTier,
							data = FishConfig.Fish[fishId],
						})
					end
				else
					table.insert(fishList, {id = fishId, count = tonumber(entry.Count) or 1, data = FishConfig.Fish[fishId]})
				end
			end
		end
	else
		for fishId, count in pairs(fishInv) do
			if FishConfig.Fish[fishId] then
				table.insert(fishList, {id = fishId, count = count, data = FishConfig.Fish[fishId]})
			end
		end
	end
	table.sort(fishList, function(a, b)
		local ra = TradeConfig.RarityOrder[a.data.Rarity] or 0
		local rb = TradeConfig.RarityOrder[b.data.Rarity] or 0
		if ra ~= rb then return ra > rb end
		local wa = tonumber(a.weight) or 0
		local wb = tonumber(b.weight) or 0
		if wa ~= wb then return wa > wb end
		return a.id < b.id
	end)

	if #fishList == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 60)
		empty.BackgroundTransparency = 1
		empty.Text = "No fish in inventory!"
		empty.TextColor3 = C.TextMuted
		empty.TextSize = 14
		empty.Font = Enum.Font.FredokaOne
		empty.ZIndex = 62
		empty.Parent = scroll
		return
	end

	for idx, entry in ipairs(fishList) do
		local btn = Instance.new("TextButton")
		btn.Name = "FishBtn_" .. entry.id
		btn.BackgroundColor3 = C.SlotEmpty
		btn.BackgroundTransparency = 0.40
		btn.BorderSizePixel = 0
		btn.Text = ""
		btn.ZIndex = 62
		btn.LayoutOrder = idx
		btn.Parent = scroll
		Builder.corner(8, btn)

		local rarityColor = TradeConfig.RarityColors[entry.data.Rarity] or C.Border
		Builder.stroke(rarityColor, 1.0, btn)

		-- Try 3D ViewportFrame; fall back to ImageLabel if no model available
		local vpOk = setupFishViewport(btn, entry.id, 63,
			UDim2.new(1, -8, 0, 58), UDim2.new(0, 4, 0, 4))
		if not vpOk then
			local fishImg = Instance.new("ImageLabel")
			fishImg.Size = UDim2.new(1, -8, 0, 58)
			fishImg.Position = UDim2.new(0, 4, 0, 4)
			fishImg.BackgroundTransparency = 1
			fishImg.Image = FishConfig.GetFishImage(entry.id)
			fishImg.ScaleType = Enum.ScaleType.Fit
			fishImg.ZIndex = 63
			fishImg.Parent = btn
		end

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(1, -4, 0, 14)
		nameLabel.Position = UDim2.new(0, 2, 0, 62)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = entry.data.Name
		nameLabel.TextColor3 = rarityColor
		nameLabel.TextSize = 9
		nameLabel.Font = Enum.Font.FredokaOne
		nameLabel.TextTruncate = Enum.TextTruncate.AtEnd
		nameLabel.ZIndex = 63
		nameLabel.Parent = btn

		local countBadge = Instance.new("TextLabel")
		countBadge.Size = UDim2.new(0, entry.weightFormatted and 48 or 24, 0, 16)
		countBadge.Position = UDim2.new(1, entry.weightFormatted and -50 or -26, 0, 2)
		countBadge.BackgroundColor3 = C.Header
		countBadge.BackgroundTransparency = 0.03
		countBadge.Text = entry.weightFormatted or ("x" .. entry.count)
		countBadge.TextColor3 = C.Text
		countBadge.TextSize = entry.weightFormatted and 8 or 10
		countBadge.Font = Enum.Font.FredokaOne
		countBadge.BorderSizePixel = 0
		countBadge.ZIndex = 64
		countBadge.Parent = btn
		Builder.corner(4, countBadge)

		-- Hover tooltip
		btn.MouseEnter:Connect(function()
			btn.BackgroundColor3 = C.SlotHover
			btn.BackgroundTransparency = 0.15
			local absPos = btn.AbsolutePosition
			showTooltip(entry.id, absPos, entry)
		end)
		btn.MouseLeave:Connect(function()
			btn.BackgroundColor3 = C.SlotEmpty
			btn.BackgroundTransparency = 0.40
			hideTooltip()
		end)

		-- Click to add
		btn.MouseButton1Click:Connect(function()
			playSound(TradeConfig.Sounds.PlaceFish, 0.4)
			updateOfferEvent:FireServer("add", entry.id, 1, entry.instanceId)
			inventoryPicker.Visible = false
			hideTooltip()
		end)
	end
end

-- Inventory picker close
local closePickerBtn = inventoryPicker:FindFirstChild("ClosePickerBtn")
if closePickerBtn then
	closePickerBtn.MouseButton1Click:Connect(function()
		inventoryPicker.Visible = false
		hideTooltip()
	end)
end

-- MY SLOT CLICK HANDLERS
for i = 1, TradeConfig.MaxTradeSlots do
	local slot = mySlotsFrame:FindFirstChild("Slot_" .. i)
	if not slot then continue end

	-- Convert to TextButton for click
	local clickArea = Instance.new("TextButton")
	clickArea.Name = "ClickArea"
	clickArea.Size = UDim2.new(1, 0, 1, 0)
	clickArea.BackgroundTransparency = 1
	clickArea.Text = ""
	clickArea.ZIndex = 38
	clickArea.Parent = slot

	clickArea.MouseButton1Click:Connect(function()
		if not isTrading or isReady then return end

		-- Check if slot has a fish -> remove it
		local fishList = buildOfferList(myOffer)

		if fishList[i] then
			-- Remove this fish
			playSound(TradeConfig.Sounds.RemoveFish, 0.3)
			updateOfferEvent:FireServer("remove", fishList[i].id, 1, fishList[i].instanceId)
		else
			-- Open picker
			openInventoryPicker()
		end
	end)

	-- Hover effects on their side slots
	local theirSlot = theirSlotsFrame:FindFirstChild("Slot_" .. i)
	if theirSlot then
		theirSlot.InputBegan:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				-- Find which fish is in this slot
				local fl = buildOfferList(theirOffer)
				if fl[i] then
					showTooltip(fl[i].id, theirSlot.AbsolutePosition, fl[i])
				end
			end
		end)
		theirSlot.InputEnded:Connect(function(input)
			if input.UserInputType == Enum.UserInputType.MouseMovement then
				hideTooltip()
			end
		end)
	end
end

-- READY / CANCEL / CLOSE
readyBtn.MouseButton1Click:Connect(function()
	if not isTrading then return end
	isReady = not isReady
	setReadyEvent:FireServer(isReady)
	if isReady then
		playSound(TradeConfig.Sounds.LockReady, 0.5)
	end
	refreshUI()
end)

cancelBtn.MouseButton1Click:Connect(function()
	cancelTradeEvent:FireServer()
end)

closeBtn.MouseButton1Click:Connect(function()
	cancelTradeEvent:FireServer()
end)

-- PLAYER PICKER
local function openPlayerPicker()
	playerPicker.Visible = true
	tweenScale(playerPicker, 0.85, 1, 0.2)

	local scroll = playerPicker:FindFirstChild("PlayerScroll")
	if not scroll then return end

	for _, child in ipairs(scroll:GetChildren()) do
		if child:IsA("GuiObject") and not child:IsA("UIListLayout") then
			child:Destroy()
		end
	end

	local playersList = getPlayersFunc:InvokeServer()
	if not playersList or #playersList == 0 then
		local empty = Instance.new("TextLabel")
		empty.Size = UDim2.new(1, 0, 0, 50)
		empty.BackgroundTransparency = 1
		empty.Text = "No other players in server"
		empty.TextColor3 = C.TextMuted
		empty.TextSize = 14
		empty.Font = Enum.Font.FredokaOne
		empty.ZIndex = 47
		empty.Parent = scroll
		return
	end

	for idx, pData in ipairs(playersList) do
		local row = Instance.new("TextButton")
		row.Name = "Player_" .. pData.UserId
		row.Size = UDim2.new(1, 0, 0, 50)
		row.BackgroundColor3 = C.SlotEmpty
		row.BackgroundTransparency = 0.40
		row.BorderSizePixel = 0
		row.Text = ""
		row.ZIndex = 47
		row.LayoutOrder = idx
		row.Parent = scroll
		Builder.corner(8, row)

		-- Avatar
		local avatar = Instance.new("ImageLabel")
		avatar.Size = UDim2.new(0, 36, 0, 36)
		avatar.Position = UDim2.new(0, 8, 0.5, -18)
		avatar.BackgroundColor3 = C.Border
		avatar.ZIndex = 48
		avatar.Parent = row
		Builder.corner(18, avatar)
		pcall(function()
			avatar.Image = Players:GetUserThumbnailAsync(pData.UserId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
		end)

		local nameLabel = Instance.new("TextLabel")
		nameLabel.Size = UDim2.new(1, -120, 1, 0)
		nameLabel.Position = UDim2.new(0, 52, 0, 0)
		nameLabel.BackgroundTransparency = 1
		nameLabel.Text = pData.DisplayName
		nameLabel.TextColor3 = C.Text
		nameLabel.TextSize = 14
		nameLabel.Font = Enum.Font.FredokaOne
		nameLabel.TextXAlignment = Enum.TextXAlignment.Left
		nameLabel.ZIndex = 48
		nameLabel.Parent = row

		local statusText = pData.InTrade and "In Trade" or "Available"
		local statusColor = pData.InTrade and C.Cancel or C.Ready
		local statusLabel = Instance.new("TextLabel")
		statusLabel.Size = UDim2.new(0, 60, 0, 20)
		statusLabel.Position = UDim2.new(1, -68, 0.5, -10)
		statusLabel.BackgroundTransparency = 1
		statusLabel.Text = statusText
		statusLabel.TextColor3 = statusColor
		statusLabel.TextSize = 11
		statusLabel.Font = Enum.Font.FredokaOne
		statusLabel.ZIndex = 48
		statusLabel.Parent = row

		row.MouseEnter:Connect(function()
			row.BackgroundColor3 = C.SlotHover
			row.BackgroundTransparency = 0.15
		end)
		row.MouseLeave:Connect(function()
			row.BackgroundColor3 = C.SlotEmpty
			row.BackgroundTransparency = 0.40
		end)

		row.MouseButton1Click:Connect(function()
			if pData.InTrade then return end
			playerPicker.Visible = false
			sendRequestEvent:FireServer(pData.UserId)
		end)
	end
end

-- Close player picker
local closePlayerBtn = playerPicker:FindFirstChild("ClosePicker")
if closePlayerBtn then
	closePlayerBtn.MouseButton1Click:Connect(function()
		playerPicker.Visible = false
	end)
end

-- HUD Button
hudButton.MouseButton1Click:Connect(function()
	if isTrading then return end
	openPlayerPicker()
end)

hudButton.MouseEnter:Connect(function()
	pcall(function() TweenService:Create(hudButton, TweenInfo.new(0.15), {BackgroundColor3 = C.AccentHover}):Play() end)
	tweenScale(hudButton, 1, 1.1, 0.15)
end)
hudButton.MouseLeave:Connect(function()
	pcall(function() TweenService:Create(hudButton, TweenInfo.new(0.15), {BackgroundColor3 = C.Accent}):Play() end)
	tweenScale(hudButton, 1.1, 1, 0.15)
end)

-- SERVER EVENT HANDLERS

-- Receive trade request popup
showRequestEvent.OnClientEvent:Connect(function(data)
	playSound(TradeConfig.Sounds.RequestPop, 0.5)
	requestOverlay.Visible = true
	tweenScale(requestPopup, 0.8, 1, 0.25)

	local msg = requestPopup:FindFirstChild("Message")
	if msg then
		msg.Text = data.fromName .. " wants to trade fish with you!"
	end

	-- Timer animation
	local timerFill = requestPopup.TimerBg.TimerFill
	timerFill.Size = UDim2.new(1, 0, 1, 0)
	TweenService:Create(timerFill, TweenInfo.new(data.timeout, Enum.EasingStyle.Linear), {
		Size = UDim2.new(0, 0, 1, 0)
	}):Play()

	local fromUserId = data.fromUserId

	-- Accept
	local acceptConn, declineConn
	local acceptBtn = requestPopup.ButtonFrame.AcceptBtn
	local declineBtn = requestPopup.ButtonFrame.DeclineBtn

	local function cleanup()
		if acceptConn then acceptConn:Disconnect() end
		if declineConn then declineConn:Disconnect() end
		requestOverlay.Visible = false
	end

	acceptConn = acceptBtn.MouseButton1Click:Connect(function()
		respondRequestEvent:FireServer(fromUserId, true)
		cleanup()
	end)

	declineConn = declineBtn.MouseButton1Click:Connect(function()
		respondRequestEvent:FireServer(fromUserId, false)
		cleanup()
	end)

	-- Auto-decline on timeout
	task.delay(data.timeout, function()
		if requestOverlay.Visible then
			respondRequestEvent:FireServer(fromUserId, false)
			cleanup()
		end
	end)
end)

-- Trade UI opened
openTradeUIEvent.OnClientEvent:Connect(function(info)
	-- Determine if we are playerA (requester) or playerB (accepter)
	-- If we received a showRequestEvent before this, we accepted -> we are playerB
	_G._tradeIsPlayerB = (_G._lastTradeRequestFrom ~= nil)
	_G._lastTradeRequestFrom = nil

	isTrading = true
	isReady = false
	currentSessionId = info.sessionId
	partnerName = info.partnerName
	myOffer = {}
	theirOffer = {}

	playerPicker.Visible = false
	fadeOverlay(tradeOverlay, true, 0.2)
	tweenScale(mainPanel, 0.85, 1, 0.3)
	playSound(TradeConfig.Sounds.RequestPop, 0.4)
	refreshUI()
end)

-- Sync offers
syncOfferEvent.OnClientEvent:Connect(function(data)
	if _G._tradeIsPlayerB then
		myOffer = data.offerB or {}
		theirOffer = data.offerA or {}
	else
		myOffer = data.offerA or {}
		theirOffer = data.offerB or {}
	end
	refreshUI()
end)

-- Track who requested us
showRequestEvent.OnClientEvent:Connect(function(data)
	_G._lastTradeRequestFrom = data.fromUserId
end)

-- Sync ready status
syncReadyEvent.OnClientEvent:Connect(function(data)
	local myReadyFromServer, theirReady
	if _G._tradeIsPlayerB then
		myReadyFromServer = data.readyB
		theirReady = data.readyA
	else
		myReadyFromServer = data.readyA
		theirReady = data.readyB
	end
	isReady = myReadyFromServer

	-- their side label
	local theirLabel = mainPanel.Content.TheirSide.Label
	if theirReady then
		theirLabel.Text = "Their Offer ✅ READY"
		theirLabel.TextColor3 = C.Ready
	else
		theirLabel.Text = "Their Offer"
		theirLabel.TextColor3 = C.Warning
	end

	-- my label
	local myLabel = mainPanel.Content.MySide.Label
	if isReady then
		myLabel.Text = "Your Offer 🔒 LOCKED"
		myLabel.TextColor3 = C.Ready
	else
		myLabel.Text = "Your Offer"
		myLabel.TextColor3 = C.Accent
	end

	refreshUI()
end)

-- Countdown
countdownEvent.OnClientEvent:Connect(function(data)
	if data.cancelled then
		countdownLabel.Text = ""
		return
	end
	if data.tick then
		countdownLabel.Text = "⏱️ Trading in " .. data.tick .. "..."
		playSound(TradeConfig.Sounds.Countdown, 0.3)
		tweenScale(countdownLabel, 1.2, 1, 0.2)
	end
end)

-- Trade result
tradeResultEvent.OnClientEvent:Connect(function(data)
	if data.success then
		playSound(TradeConfig.Sounds.TradeSuccess, 0.6)
		countdownLabel.Text = "✅ Trade Complete!"
		countdownLabel.TextColor3 = C.Success

		-- Show success animation for a bit, then close
		task.delay(2, function()
			closeTrade()
		end)
	end
end)

-- Force close (disconnection, timeout, etc.)
closeTradeUIEvent.OnClientEvent:Connect(function(reason)
	closeTrade()
end)

-- CLOSE TRADE
closeTrade = function()
	isTrading = false
	isReady = false
	currentSessionId = nil
	myOffer = {}
	theirOffer = {}
	_G._tradeIsPlayerB = nil

	fadeOverlay(tradeOverlay, false, 0.15)
	inventoryPicker.Visible = false
	hideTooltip()
	countdownLabel.Text = ""
	countdownLabel.TextColor3 = C.Warning
end

-- REGISTER WITH GLOBAL UI MANAGER
task.spawn(function()
	task.wait(4)
	if _G.UIManager then
		-- Register TradeGUI so it auto-hides other panels
		_G.UIManager.HideAllUIs = _G.UIManager.HideAllUIs -- keep reference
	end
end)

print("[TRADE CONTROLLER] Client loaded")
end

function TradeKnitController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[TradeKnitController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function TradeKnitController:KnitStart()
    startUiBlock("TradeLegacy", runTradeLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[TRADEKNITCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function TradeKnitController:Destroy() self._trove:Destroy() end
return TradeKnitController
