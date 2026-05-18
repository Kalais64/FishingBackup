-- Legacy module wrapper (auto-generated)
return function()
--[[
    TITLE CLIENT (Refactored)
    Place in StarterPlayerScripts/TitleClient
    
    - Receives title updates from server
    - Displays titles above player heads
    - Integrates with Data Handler

]]

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local LocalizationService = game:GetService("LocalizationService")
local StarterGui = game:GetService("StarterGui")

local player = Players.LocalPlayer

local DEBUG_ENABLED = false -- Set to true to enable debug output
local __print = print
local __warn = warn

local function gatedPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function gatedWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = gatedPrint
local warn = gatedWarn

-- HIDE DEFAULT ROBLOX OVERHEAD NAMES
-- Hide the default Roblox display name/health bar above characters
-- Only our custom TitleBillboard will be visible

local function hideDefaultOverheadName(character)
	local humanoid = character:FindFirstChildOfClass("Humanoid")
	if humanoid then
		humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
	end
end

-- Also hide when humanoid is added later
local function setupOverheadHiding(targetPlayer)
	local function onChar(character)
		-- Wait for humanoid
		local humanoid = character:WaitForChild("Humanoid", 5)
		if humanoid then
			humanoid.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
		end
	end
	
	targetPlayer.CharacterAdded:Connect(onChar)
	if targetPlayer.Character then
		onChar(targetPlayer.Character)
	end
end

-- Hide for all current and future players
for _, p in ipairs(Players:GetPlayers()) do
	setupOverheadHiding(p)
end
Players.PlayerAdded:Connect(setupOverheadHiding)

local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))

local remoteFolder = ReplicatedStorage:WaitForChild("TitleRemotes")
local updateTitleEvent = remoteFolder:WaitForChild("UpdateTitle")
local updateOtherPlayerTitleEvent = remoteFolder:WaitForChild("UpdateOtherPlayerTitle")
local getTitleFunc = remoteFolder:WaitForChild("GetTitle")

local playerTitles = {}
local playerCountries = {}

-- Colors
local COLORS = {
	Background = Color3.fromRGB(20, 25, 35),
	BackgroundTransparency = 0.5,
	TextStroke = 0.7,
	NameColor = Color3.fromRGB(255, 255, 255),
	MoneyColor = Color3.fromRGB(100, 200, 130),
}

-- Distance culling constants
local MAX_VISIBLE_DISTANCE = 20 -- studs

-- Create Title Billboard (REDESIGNED v3 - TEXT ONLY, NO BACKGROUND)
local function createTitleBillboard(character)
	local head = character:WaitForChild("Head", 5)
	if not head then return end

	-- Remove existing
	local existing = head:FindFirstChild("TitleBillboard")
	if existing then existing:Destroy() end

	-- Get player from character
	local targetPlayer = Players:GetPlayerFromCharacter(character)
	local displayName = targetPlayer and targetPlayer.DisplayName or character.Name

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TitleBillboard"
	billboard.Size = UDim2.new(0, 200, 0, 80)
	billboard.StudsOffset = Vector3.new(0, 2.8, 0)
	billboard.AlwaysOnTop = true
	billboard.MaxDistance = MAX_VISIBLE_DISTANCE
	billboard.Parent = head

	-- MAIN CONTAINER (TRANSPARENT - NO BACKGROUND)
	local mainFrame = Instance.new("Frame")
	mainFrame.Name = "MainFrame"
	mainFrame.Size = UDim2.new(1, 0, 1, 0)
	mainFrame.BackgroundTransparency = 1 -- TRANSPARENT
	mainFrame.BorderSizePixel = 0
	mainFrame.Parent = billboard
	
	local mainLayout = Instance.new("UIListLayout")
	mainLayout.FillDirection = Enum.FillDirection.Vertical
	mainLayout.HorizontalAlignment = Enum.HorizontalAlignment.Center
	mainLayout.VerticalAlignment = Enum.VerticalAlignment.Center
	mainLayout.SortOrder = Enum.SortOrder.LayoutOrder -- Ensure correct ordering
	mainLayout.Padding = UDim.new(0, 2)
	mainLayout.Parent = mainFrame

	-- ROW 1: TITLE (Small, at top) - PALING ATAS
	local titleLabel = Instance.new("TextLabel")
	titleLabel.Name = "TitleLabel"
	titleLabel.Size = UDim2.new(1, 0, 0, 14)
	titleLabel.BackgroundTransparency = 1 -- TRANSPARENT
	titleLabel.Font = Enum.Font.GothamBold
	titleLabel.TextSize = 12
	titleLabel.TextColor3 = Color3.fromRGB(255, 200, 100) -- Default title color (akan di-update)
	titleLabel.TextStrokeTransparency = 0.3 -- Outline sedikit lebih jelas
	titleLabel.TextStrokeColor3 = Color3.fromRGB(30, 30, 30) -- Dark outline
	titleLabel.Text = "" -- Will be updated
	titleLabel.LayoutOrder = 1 -- PALING ATAS
	titleLabel.Parent = mainFrame

	-- ROW 2: PLAYER NAME (Bigger, prominent) - DI BAWAH TITLE
	local nameLabel = Instance.new("TextLabel")
	nameLabel.Name = "NameLabel"
	nameLabel.Size = UDim2.new(1, 0, 0, 22)
	nameLabel.BackgroundTransparency = 1 -- TRANSPARENT
	nameLabel.Font = Enum.Font.GothamBlack
	nameLabel.TextSize = 20
	nameLabel.TextColor3 = Color3.fromRGB(255, 255, 255) -- PUTIH
	nameLabel.TextStrokeTransparency = 0.5 -- Stroke tidak terlalu tebal
	nameLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0) -- Stroke hitam
	nameLabel.Text = displayName
	nameLabel.LayoutOrder = 2 -- DI BAWAH TITLE
	nameLabel.Parent = mainFrame

	-- ROW 3: MONEY (Left) | FISH CAUGHT (Right)
	local statsRow = Instance.new("Frame")
	statsRow.Name = "StatsRow"
	statsRow.Size = UDim2.new(1, 0, 0, 16)
	statsRow.BackgroundTransparency = 1 -- TRANSPARENT
	statsRow.LayoutOrder = 3
	statsRow.Parent = mainFrame
	
	-- Fish Caught (Left side) - KIRI
	local fishLabel = Instance.new("TextLabel")
	fishLabel.Name = "FishLabel"
	fishLabel.Size = UDim2.new(0.48, 0, 1, 0)
	fishLabel.Position = UDim2.new(0, 0, 0, 0)
	fishLabel.BackgroundTransparency = 1 -- TRANSPARENT
	fishLabel.Font = Enum.Font.GothamBold
	fishLabel.TextSize = 13
	fishLabel.TextColor3 = Color3.fromRGB(100, 180, 255) -- Blue color for fish
	fishLabel.TextStrokeTransparency = 0.5
	fishLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	fishLabel.TextXAlignment = Enum.TextXAlignment.Left -- RATA KIRI
	fishLabel.Text = "🐟 0"
	fishLabel.Parent = statsRow
	
	-- Money (Right side) - KANAN
	local moneyLabel = Instance.new("TextLabel")
	moneyLabel.Name = "MoneyLabel"
	moneyLabel.Size = UDim2.new(0.48, 0, 1, 0)
	moneyLabel.Position = UDim2.new(0.52, 0, 0, 0)
	moneyLabel.BackgroundTransparency = 1 -- TRANSPARENT
	moneyLabel.Font = Enum.Font.GothamBold
	moneyLabel.TextSize = 13
	moneyLabel.TextColor3 = COLORS.MoneyColor
	moneyLabel.TextStrokeTransparency = 0.5
	moneyLabel.TextStrokeColor3 = Color3.fromRGB(0, 0, 0)
	moneyLabel.TextXAlignment = Enum.TextXAlignment.Left -- RATA KIRI
	moneyLabel.Text = "💰 $0"
	moneyLabel.Parent = statsRow

	-- DISTANCE CULLING (RunService)
	local camera = workspace.CurrentCamera
	local distanceConnection
	
	distanceConnection = RunService.Heartbeat:Connect(function()
		if not head or not head.Parent then
			distanceConnection:Disconnect()
			return
		end
		
		if camera then
			local distance = (camera.CFrame.Position - head.Position).Magnitude
			billboard.Enabled = distance <= MAX_VISIBLE_DISTANCE
		end
	end)

	return billboard
end

-- title display (NEW STRUCTURE v3 - TEXT ONLY)
local function updateTitleDisplay(character, titleName)
	-- Early return if titleName is nil or empty
	if not titleName or titleName == "" then
		warn("[TITLE CLIENT] updateTitleDisplay called with nil/empty titleName")
		return
	end
	
	local head = character:FindFirstChild("Head")
	if not head then return end

	local billboard = head:FindFirstChild("TitleBillboard")
	if not billboard then return end

	local mainFrame = billboard:FindFirstChild("MainFrame")
	if not mainFrame then return end

	local titleLabel = mainFrame:FindFirstChild("TitleLabel")
	if not titleLabel then return end

	-- Get title data from config
	local titleData = nil

	-- Check Fisherman Titles first
	for _, data in ipairs(TitleConfig.FishermanTitles or {}) do
		if data.Name == titleName then
			titleData = data
			break
		end
	end

	-- If not found, check Special Titles
	if not titleData and TitleConfig.SpecialTitles[titleName] then
		local specialData = TitleConfig.SpecialTitles[titleName]
		titleData = {
			Name = titleName,
			DisplayName = specialData.DisplayName,
			Color = specialData.Color,
			Icon = specialData.Icon
		}
	end

	if titleData then
		if titleName == "Pemula" then
			-- Hide title for Pemula (beginner)
			titleLabel.Text = ""
			titleLabel.Visible = false
		else
			-- Show title text with icon and color
			titleLabel.Text = titleData.Icon .. " " .. titleData.DisplayName
			titleLabel.TextColor3 = titleData.Color
			titleLabel.Visible = true
		end
	else
		-- Fallback if title not found
		warn(string.format("[TITLE CLIENT] Unknown title: %s", tostring(titleName)))
		titleLabel.Text = titleName -- Show raw name as fallback
		titleLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
		titleLabel.Visible = true
	end

	print(string.format("[TITLE CLIENT] Updated title display for %s: %s", character.Name, tostring(titleName)))
end


-- money display (NEW STRUCTURE v3)
local function updateMoneyDisplay(character, money)
	local head = character:FindFirstChild("Head")
	if not head then return end

	local billboard = head:FindFirstChild("TitleBillboard")
	if not billboard then return end

	local mainFrame = billboard:FindFirstChild("MainFrame")
	if not mainFrame then return end

	local statsRow = mainFrame:FindFirstChild("StatsRow")
	if not statsRow then return end

	local moneyLabel = statsRow:FindFirstChild("MoneyLabel")
	if not moneyLabel then return end

	local formattedMoney = "$" .. tostring(money)
	if money >= 1000000 then
		formattedMoney = "$" .. string.format("%.1fm", money / 1000000)
	elseif money >= 1000 then
		formattedMoney = "$" .. string.format("%.1fk", money / 1000)
	end

	moneyLabel.Text = "💰 " .. formattedMoney
end

-- fish caught display (NEW)
local function updateFishCaughtDisplay(character, fishCaught)
	local head = character:FindFirstChild("Head")
	if not head then return end

	local billboard = head:FindFirstChild("TitleBillboard")
	if not billboard then return end

	local mainFrame = billboard:FindFirstChild("MainFrame")
	if not mainFrame then return end

	local statsRow = mainFrame:FindFirstChild("StatsRow")
	if not statsRow then return end

	local fishLabel = statsRow:FindFirstChild("FishLabel")
	if not fishLabel then return end

	local formattedFish = tostring(fishCaught or 0)
	if (fishCaught or 0) >= 1000000 then
		formattedFish = string.format("%.1fm", fishCaught / 1000000)
	elseif (fishCaught or 0) >= 1000 then
		formattedFish = string.format("%.1fk", fishCaught / 1000)
	end

	fishLabel.Text = "🐟 " .. formattedFish
end

-- NOTE: getPlayerCountry function removed - not used in new text-only design


-- Setup player title (SIMPLIFIED - no more flag)
local function setupPlayerTitle(targetPlayer)
	local function onCharacterAdded(character)
		local billboard = createTitleBillboard(character)
		if not billboard then return end

		-- money (from leaderstats, not direct player child)
		local leaderstats = targetPlayer:FindFirstChild("leaderstats") or targetPlayer:WaitForChild("leaderstats", 10)
		local moneyValue = leaderstats and leaderstats:FindFirstChild("Money")
		if moneyValue then
			updateMoneyDisplay(character, moneyValue.Value)
			moneyValue:GetPropertyChangedSignal("Value"):Connect(function()
				updateMoneyDisplay(character, moneyValue.Value)
			end)
		end
		
		-- fish caught
		local fishCaughtValue = targetPlayer:FindFirstChild("TotalFishCaught") or targetPlayer:FindFirstChild("FishCaught")
		if fishCaughtValue then
			updateFishCaughtDisplay(character, fishCaughtValue.Value)
			fishCaughtValue:GetPropertyChangedSignal("Value"):Connect(function()
				updateFishCaughtDisplay(character, fishCaughtValue.Value)
			end)
		end

		-- Request title from server
		task.spawn(function()
			task.wait(2)

			local success, title = pcall(function()
				return getTitleFunc:InvokeServer(targetPlayer)
			end)

			if success and title and title ~= "" then
				playerTitles[targetPlayer] = title
				if character and character.Parent then
					updateTitleDisplay(character, title)
				end
				print(string.format("[TITLE CLIENT] Got title for %s: %s", targetPlayer.Name, tostring(title)))
			end
		end)
	end

	targetPlayer.CharacterAdded:Connect(onCharacterAdded)
	if targetPlayer.Character then
		onCharacterAdded(targetPlayer.Character)
	end
end

-- Listen for title updates (self)
updateTitleEvent.OnClientEvent:Connect(function(titleName)
	-- Better nil handling
	local titleStr = titleName and tostring(titleName) or "None"
	print(string.format("[TITLE CLIENT] Received title update for SELF: %s", titleStr))
	
	if titleName and titleName ~= "" then
		playerTitles[player] = titleName
		if player.Character then
			updateTitleDisplay(player.Character, titleName)
		end
	else
		-- Handle unequip (nil title)
		playerTitles[player] = nil
		if player.Character then
			local head = player.Character:FindFirstChild("Head")
			if head then
				local billboard = head:FindFirstChild("TitleBillboard")
				if billboard then
					local mainFrame = billboard:FindFirstChild("MainFrame")
					if mainFrame then
						local titleLabel = mainFrame:FindFirstChild("TitleLabel")
						if titleLabel then
							titleLabel.Text = ""
							titleLabel.Visible = false
						end
					end
				end
			end
		end
	end
end)


-- Listen for other players' title updates
updateOtherPlayerTitleEvent.OnClientEvent:Connect(function(targetPlayer, titleName)
	-- Comprehensive nil checks to prevent string.format error
	if not targetPlayer then
		warn("[TITLE CLIENT] Received nil targetPlayer in title update")
		return
	end
	
	-- Ensure targetPlayer is still valid (not left the game)
	if not targetPlayer:IsA("Player") or not targetPlayer.Parent then
		warn("[TITLE CLIENT] Target player is invalid or left the game")
		return
	end
	
	local titleStr = titleName and tostring(titleName) or "None"
	print(string.format("[TITLE CLIENT] Received title update for %s: %s", targetPlayer.Name, titleStr))

	if targetPlayer ~= player then
		if titleName and titleName ~= "" then
			playerTitles[targetPlayer] = titleName
			if targetPlayer.Character then
				updateTitleDisplay(targetPlayer.Character, titleName)
			end
		else
			-- Handle unequip (nil title) for other player
			playerTitles[targetPlayer] = nil
			if targetPlayer.Character then
				local head = targetPlayer.Character:FindFirstChild("Head")
				if head then
					local billboard = head:FindFirstChild("TitleBillboard")
					if billboard then
						local mainFrame = billboard:FindFirstChild("MainFrame")
						if mainFrame then
							local titleLabel = mainFrame:FindFirstChild("TitleLabel")
							if titleLabel then
								titleLabel.Text = ""
								titleLabel.Visible = false
							end
						end
					end
				end
			end
		end
	end
end)

-- Setup for all players
for _, targetPlayer in ipairs(Players:GetPlayers()) do
	setupPlayerTitle(targetPlayer)
end

Players.PlayerAdded:Connect(setupPlayerTitle)

print("[TITLE CLIENT] System loaded")
end
