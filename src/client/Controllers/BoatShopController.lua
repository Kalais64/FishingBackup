-- BOATSHOPCONTROLLER
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local SeaLobbyConfig = require(RS:WaitForChild("Modules"):WaitForChild("SeaLobbyConfig"))

local BoatShopController = Knit.CreateController({ Name = "BoatShopController", _trove = Janitor.new() })

local function runBoatShopLegacyUI()
--[[
    [FISHING VILLAGE] BOAT SHOP CLIENT (PHYSICAL GUI VERSION)
    Place in StarterPlayerScripts

    Handles browsing and purchasing of boats.
    References the physical BoatShopGUI ScreenGui inside StarterGui.
]]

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

-- PLACE GUARD
if SeaLobbyConfig.IsSeaPlace(game.PlaceId) then
    print("[BOAT SHOP CLIENT] Di Sea - script dinonaktifkan.")
    return
end

local _baseCheck = workspace:FindFirstChild("Base") or workspace:WaitForChild("Base", 30)
if not _baseCheck then
    print("[BOAT SHOP CLIENT] Bukan Fishing Village - script dinonaktifkan.")
    return
end

debugPrint("[DEBUG (BoatShopClient) " .. tick() .. "] Script starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")
local isShopOpen = false

local BoatConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BoatConfig"))

-- REMOTES
local remoteFolder = ReplicatedStorage:WaitForChild("BoatRemotes", 15)
if not remoteFolder then
    warn("[ERROR (BoatShopClient)] BoatRemotes folder not found! Aborting.")
    return
end
local purchaseBoatEvent = remoteFolder:WaitForChild("PurchaseBoat", 10)
local getBoatDataFunc = remoteFolder:WaitForChild("GetBoatData", 10)

local COLORS = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	Accent = Color3.fromRGB(70, 130, 255),
	Text = Color3.fromRGB(255, 255, 255),
	Success = Color3.fromRGB(15, 140, 120),
	Danger = Color3.fromRGB(185, 35, 45),
	Locked = Color3.fromRGB(100, 100, 105),
}

local function formatMoney(amount)
	if amount >= 1000000 then
		return string.format("$%.1fm", amount / 1000000)
	elseif amount >= 1000 then
		return string.format("$%.1fk", amount / 1000)
	else
		return "$" .. tostring(amount)
	end
end

-- REFERENCE PHYSICAL GUI
local screenGui = PlayerGui:WaitForChild("BoatShopGUI")
screenGui.Enabled = true

local mainPanel = screenGui:WaitForChild("MainPanel")
local header = mainPanel:WaitForChild("Header")
local titleLabel = header:WaitForChild("TitleLabel")
local closeBtn = header:WaitForChild("CloseButton")

local shopControls = mainPanel:WaitForChild("ShopControls")
local moneyBadge = shopControls:WaitForChild("MoneyBadge")
local countBadge = shopControls:WaitForChild("CountBadge")

local contentFrame = mainPanel:WaitForChild("ContentFrame")

local templatesFolder = screenGui:WaitForChild("Templates")
local boatCardTemplate = templatesFolder:WaitForChild("BoatCardTemplate")

local RefreshShopList -- Forward declaration

closeBtn.MouseButton1Click:Connect(function()
	mainPanel.Visible = false
	isShopOpen = false
end)

-- REFRESH SHOP LIST
RefreshShopList = function()
    -- Clear content list
    for _, child in ipairs(contentFrame:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    -- Fetch Data
    if not getBoatDataFunc then return end

    local ok, playerData = pcall(function()
        return getBoatDataFunc:InvokeServer()
    end)
    if not ok or not playerData then
        warn("[ERROR (BoatShopClient)] Failed to get boat data: " .. tostring(playerData))
        return
    end

    local owned = playerData.OwnedBoats or {}
    local currentMoney = playerData.Money or 0

    -- badges
    local ownedCount = 0
    for _, id in ipairs(owned) do
        for _, b in ipairs(BoatConfig.Boats) do
            if b.Id == id then
                ownedCount += 1
                break
            end
        end
    end
    moneyBadge.Text = "💰 " .. formatMoney(currentMoney)
    countBadge.Text = "Owned: " .. ownedCount .. " / " .. #BoatConfig.Boats

    for idx, boatData in ipairs(BoatConfig.Boats) do
        local isOwned = table.find(owned, boatData.Id) ~= nil
        local canAfford = currentMoney >= boatData.Price

        local card = boatCardTemplate:Clone()
        card.Name = "BoatCard_" .. boatData.Id
        card.Visible = true
        card.LayoutOrder = idx
        card.Parent = contentFrame

        local imgContainer = card:FindFirstChild("ImageContainer")
        local bottom = card:FindFirstChild("BottomContainer")

        -- Thumbnail
        local thumbnail = imgContainer and imgContainer:FindFirstChild("Thumbnail")
        if thumbnail then
            thumbnail.Visible = true
            thumbnail.Image = boatData.Thumbnail or ""
        end

        -- Name
        local nameLabel = (imgContainer and imgContainer:FindFirstChild("NameLabel")) or card:FindFirstChild("NameLabel")
        if nameLabel then
            nameLabel.Text = boatData.Name
        end

        -- Speed Display (in RarityLabel slot)
        local rarityLabel = (imgContainer and imgContainer:FindFirstChild("RarityLabel")) or card:FindFirstChild("RarityLabel")
        if rarityLabel then
            rarityLabel.Text = "⚡ SPEED: " .. tostring(boatData.Speed or "?")
            rarityLabel.TextColor3 = COLORS.Accent
        end

        -- Action Button
        local actionBtn = bottom and bottom:FindFirstChild("ActionButton")
        if actionBtn then
            local abLabel = actionBtn:FindFirstChild("ButtonLabel") or actionBtn:FindFirstChild("TextLabel") or actionBtn
            local isGamepass = boatData.AcquireMethod and string.find(boatData.AcquireMethod:lower(), "gamepass") ~= nil
            local btnBg = isOwned and Color3.fromRGB(60, 60, 65) or (isGamepass and COLORS.Accent or (canAfford and COLORS.Success or COLORS.Locked))
            local btnTxt
            if isOwned then
                btnTxt = "Owned ✓"
            elseif not boatData.IsAvailable then
                btnTxt = "Locked"
            elseif isGamepass then
                btnTxt = "R$ " .. tostring(boatData.Price)
            else
                btnTxt = "💰 " .. formatMoney(boatData.Price)
            end

            actionBtn.BackgroundColor3 = btnBg
            if abLabel:IsA("TextLabel") then
                abLabel.Text = btnTxt
            elseif actionBtn:IsA("TextButton") then
                actionBtn.Text = btnTxt
            end

            if not isOwned and boatData.IsAvailable then
                actionBtn.MouseButton1Click:Connect(function()
                    if isGamepass then
                        game.StarterGui:SetCore("SendNotification", {
                            Title = "Boat Shop",
                            Text = "This boat can be purchased via Gamepass!",
                            Duration = 3,
                        })
                        return
                    end
                    if not canAfford then
                        game.StarterGui:SetCore("SendNotification", {
                            Title = "Boat Shop",
                            Text = "Not enough money!",
                            Duration = 3,
                        })
                        return
                    end
                    purchaseBoatEvent:FireServer(boatData.Id)
                    task.wait(0.5)
                    RefreshShopList()
                end)
            end
        end
    end
end

-- CLOSE SHOP FUNCTION
local function closeBoatShop()
	isShopOpen = false
	mainPanel.Visible = false
end

-- OPEN SHOP FUNCTION
local function openBoatShop()
	isShopOpen = true
	mainPanel.Visible = true
	RefreshShopList()

	-- Track distance to close shop if player moves too far away (> 15 studs)
	task.spawn(function()
		local shopPart = workspace:FindFirstChild("BoatShop", true)
		while isShopOpen do
			task.wait(0.2)
			if not isShopOpen then break end

			local char = player.Character
			local hrp = char and char:FindFirstChild("HumanoidRootPart")
			if hrp and shopPart then
				local distance = (hrp.Position - shopPart.Position).Magnitude
				if distance > 15 then
					closeBoatShop()
					break
				end
			elseif not char or not hrp then
				closeBoatShop()
				break
			end
		end
	end)
end

-- TELEPORT TO BOAT SHOP FUNCTION
local function teleportToBoatShop()
	local char = player.Character
	local hrp = char and char:FindFirstChild("HumanoidRootPart")
	if hrp then
		local boatShop = workspace:FindFirstChild("BoatShop", true)
		if boatShop then
			-- Teleport with safety offset of Y+3.5 and offset relative to the rotation of the shop part
			hrp.CFrame = boatShop.CFrame * CFrame.new(0, 3.5, 6)
			game.StarterGui:SetCore("SendNotification", {
				Title = "Boat Shop",
				Text = "Teleported to Boat Shop!",
				Duration = 3,
			})
		else
			warn("[BOAT SHOP] BoatShop part not found in workspace!")
		end
	end
end

-- PROXIMITY PROMPT SETUP
local boatShopPrompt = nil
local function setupProximityPrompt()
	task.spawn(function()
		local boatShop = nil
		while not boatShop do
			boatShop = workspace:FindFirstChild("BoatShop", true)
			if not boatShop then
				task.wait(2)
			end
		end

		print("[BOAT SHOP CLIENT] Found BoatShop, setting up prompt...")

		boatShopPrompt = boatShop:FindFirstChildOfClass("ProximityPrompt")
		if not boatShopPrompt then
			boatShopPrompt = Instance.new("ProximityPrompt")
			boatShopPrompt.ObjectText = "Boat Shop"
			boatShopPrompt.ActionText = "Buy Boat"
			boatShopPrompt.HoldDuration = 0.2
			boatShopPrompt.MaxActivationDistance = 15
			boatShopPrompt.RequiresLineOfSight = false
			boatShopPrompt.Parent = boatShop
		end

		boatShopPrompt.Triggered:Connect(function(playerWhoTriggered)
			if playerWhoTriggered == player then
				openBoatShop()
			end
		end)
	end)
end

-- HUD BOAT SHOP BUTTON (TELEPORT ONLY)
task.spawn(function()
	local hudGui = PlayerGui:WaitForChild("HUD", 15)
	if not hudGui then
		warn("[BOAT SHOP] HUD not found, creating standalone button")
		return
	end

	local leftFrame = hudGui:FindFirstChild("Left")
	if not leftFrame then
		warn("[BOAT SHOP] HUD/Left not found")
		return
	end

	local buttonTemplate = leftFrame:FindFirstChild("ButtonTemplate")
	if buttonTemplate then
		local buttonContainer = buttonTemplate:Clone()
		buttonContainer.Name = "BoatShopButton"
		buttonContainer.Visible = true
		buttonContainer.LayoutOrder = 4 -- Below AFK (which is 3)
		buttonContainer.BackgroundTransparency = 1
		buttonContainer.Parent = leftFrame

		local imgBtn = buttonContainer:FindFirstChild("ImageButton")
		local lbl = buttonContainer:FindFirstChild("TextLabel")

		if imgBtn then
			imgBtn.Image = "rbxassetid://103853872271374"
			imgBtn.BackgroundTransparency = 1
			imgBtn.MouseButton1Click:Connect(function()
				teleportToBoatShop()
			end)
		end

		if lbl then
			lbl.Text = "Boat"
		end

		print("[BOAT SHOP] HUD button created from template")
	else
		warn("[BOAT SHOP] ButtonTemplate not found, creating manually")

		local btnFrame = Instance.new("Frame")
		btnFrame.Name = "BoatShopButton"
		btnFrame.Size = UDim2.new(0, 50, 0, 60)
		btnFrame.BackgroundTransparency = 1
		btnFrame.LayoutOrder = 4
		btnFrame.Visible = true
		btnFrame.Parent = leftFrame

		local imgBtn = Instance.new("ImageButton")
		imgBtn.Name = "ImageButton"
		imgBtn.Size = UDim2.new(0, 42, 0, 42)
		imgBtn.Position = UDim2.new(0.5, 0, 0, 0)
		imgBtn.AnchorPoint = Vector2.new(0.5, 0)
		imgBtn.BackgroundColor3 = Color3.fromRGB(30, 50, 80)
		imgBtn.BorderSizePixel = 0
		imgBtn.Image = ""
		imgBtn.Parent = btnFrame

		local corner = Instance.new("UICorner")
		corner.CornerRadius = UDim.new(0, 10)
		corner.Parent = imgBtn

		local emoji = Instance.new("TextLabel")
		emoji.Name = "Emoji"
		emoji.Size = UDim2.new(1, 0, 1, 0)
		emoji.BackgroundTransparency = 1
		emoji.Text = "⛵"
		emoji.TextSize = 22
		emoji.Font = Enum.Font.GothamBold
		emoji.TextColor3 = Color3.fromRGB(255, 255, 255)
		emoji.Parent = imgBtn

		local lbl = Instance.new("TextLabel")
		lbl.Name = "TextLabel"
		lbl.Size = UDim2.new(1, 0, 0, 14)
		lbl.Position = UDim2.new(0, 0, 1, -14)
		lbl.BackgroundTransparency = 1
		lbl.Text = "Shop"
		lbl.TextSize = 10
		lbl.Font = Enum.Font.GothamSemibold
		lbl.TextColor3 = Color3.fromRGB(200, 200, 200)
		lbl.Parent = btnFrame

		imgBtn.MouseButton1Click:Connect(function()
			teleportToBoatShop()
		end)

		print("[BOAT SHOP] HUD button created manually (fallback)")
	end
end)

-- INITIALIZE PROXIMITY PROMPT
task.spawn(setupProximityPrompt)

print("[BOAT SHOP CLIENT] Started")
end

function BoatShopController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[BoatShopController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function BoatShopController:KnitStart()
    startUiBlock("BoatShopLegacy", runBoatShopLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[BOATSHOPCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function BoatShopController:Destroy() self._trove:Destroy() end
return BoatShopController
