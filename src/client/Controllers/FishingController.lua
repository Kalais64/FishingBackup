-- FISHINGCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local FishingController = Knit.CreateController({ Name = "FishingController", _trove = Janitor.new() })

local function runFishingSystemLegacyUI()
local hideRetrieveButton, showRetrieveButton
local updateButtonVisual

local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local CollectionService = game:GetService("CollectionService")

-- Bug #5: Single player variable, no dual declaration
local Player = Players.LocalPlayer

-- Bug #4: Character/Humanoid/HRP refreshed on respawn
local Character = Player.Character or Player.CharacterAdded:Wait()
local Humanoid = Character:WaitForChild("Humanoid")
local HRP = Character:WaitForChild("HumanoidRootPart")

local stateChangedConn = nil
local swimmingCheckConnection = nil

local camera = workspace.CurrentCamera

-- Bug #4: Character/Humanoid/HRP are refreshed in CharacterAdded handler below
-- (see Player.CharacterAdded near end of file for full state reset on respawn)

local FishingRodConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishingRod.config"))
local SoundConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SoundConfig"))
local PowerSystem = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("PowerSystem"))
local RodShopConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("RodShopConfig"))

local DEBUG_ENABLED = false

local function debugPrint(...)
	if DEBUG_ENABLED then
		print(...)
	end
end

local function debugWarn(...)
	if DEBUG_ENABLED then
		warn(...)
	end
end

local print = debugPrint

-- Search Floaters folder inside ActiveSpawns first with fallback
local ActiveSpawns = ReplicatedStorage:FindFirstChild("ActiveSpawns") or ReplicatedStorage:WaitForChild("ActiveSpawns", 10)
local FloatersFolder = ActiveSpawns and ActiveSpawns:FindFirstChild("Floaters")
if not FloatersFolder and ActiveSpawns then
	FloatersFolder = ActiveSpawns:WaitForChild("Floaters", 10)
end
if not FloatersFolder then
	FloatersFolder = ReplicatedStorage:FindFirstChild("Floaters") or ReplicatedStorage:WaitForChild("Floaters", 5)
end
if not FloatersFolder then
	FloatersFolder = workspace:FindFirstChild("Floaters")
end
if not FloatersFolder then
	warn("[FISHING HANDLER] Floaters folder not found!")
end

-- Module Loader for optimized systems
local ModuleLoader = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("ClientModuleLoader"))
local LineRenderer = ModuleLoader.GetLineRenderer()
local WaterDetect = ModuleLoader.GetWaterDetection()

-- Sound state tracking
local currentPullingSound = nil

-- RodShop Remote for getting equipped floater
local rodShopRemotes = ReplicatedStorage:WaitForChild("RodShopRemotes", 5)
local getOwnedItemsFunc = rodShopRemotes and rodShopRemotes:FindFirstChild("GetOwnedItems")
local equipmentChangedEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipmentChanged")

-- Current equipped floater (dynamically updated)
local equippedFloaterId = nil

-- Fetch equipped floater
local function fetchEquippedFloater()
	if not getOwnedItemsFunc then return end
	
	local success, data = pcall(function()
		return getOwnedItemsFunc:InvokeServer()
	end)
	
	if success and data then
		equippedFloaterId = data.EquippedFloater
	end
end

-- Listen for equipment changes (Moved below cancelFishing to have cancelFishing and states in scope)

-- Fetch initial equipped floater
task.spawn(fetchEquippedFloater)

-- Variables
local currentTool = nil
local currentConfig = nil
local isFishing = false
local isThrowing = false
local isFloating = false
local isRecovering = false
local isRetrieving = false
local currentFloater = nil
local edgePart = nil
local fishingBeam = nil
local beamAttachment0 = nil
local beamAttachment1 = nil
local bobConnection = nil
local beamUpdateConnection = nil
local throwAnimation = nil
local idleAnimation = nil
local pullingAnimation = nil -- TAMBAH INI
local catchAnimation = nil 
local animator = nil
local baitLineBeam = nil
local baitLineAttachment0 = nil
local baitLineAttachment1 = nil
local baitLinePart = nil
local isPulling = false
local isBossCasted = false
local pullConnection = nil
local throwConnection = nil
local pullingInputConn = nil -- Track input connection during pulling for proper cleanup
local pullingTouchTapConn = nil
local bobbingState = {
	DistanceWarned = false,
	FloaterInWater = false,
	PullAutoTimer = 0,
	PullTimerElapsed = 0,
	PullingStarted = false,
	FishBiteRequested = false,
}

local BAIT_LINE_LENGTH = 5
local Cooldown = 1

local afkMode = false -- Control ON/OFF AFK mode
local toggleAfkMode = nil -- Forward declaration for button UI

-- UI tracking to prevent throwing when UI is open
local isAnyUIOpen = false

-- fish reward tracking for AFK mode
local isNewFishUIVisible = false
local lastNewFishTime = 0

-- Saved rotation for AFK mode - reset after pulling
local savedPlayerRotation = nil -- CFrame Y-rotation yang disimpan sebelum throw
local afkSavedRotation = nil -- Rotasi yang disimpan saat AFK mode aktif

-- Dynamic LineStyle (updated when rod changes)
local LineStyle = {
	Width = 0.16,
	Color = Color3.fromRGB(0, 255, 255),
	Transparency = 0.12,
	LightInfluence = 0,
	LightEmission = 10,
	FaceCamera = true
}

-- REPLICATION HELPERS (SIMPLIFIED)
-- Server only receives STATE changes, not position updates
-- All animation runs locally on each client
local function notifyReplication(method, ...)
	local args = {...}
	task.spawn(function()
		if _G.FishingReplication and _G.FishingReplication[method] then
			pcall(function()
				_G.FishingReplication[method](table.unpack(args))
			end)
		end
	end)
end

-- These are now no-ops since animation runs locally
local function notifyFloaterPosition(floaterPos, edgePos)
	-- Animation runs locally
end

local function notifyLineSegments(segments)
	-- Animation runs locally
end

-- LineStyle from rod config
local function updateLineStyle()
	if currentConfig and currentConfig.LineStyle then
		local rodStyle = currentConfig.LineStyle
		LineStyle.Width = rodStyle.Width or 0.16
		LineStyle.Color = rodStyle.Color or Color3.fromRGB(0, 255, 255)
		LineStyle.Transparency = rodStyle.Transparency or 0.12
		LineStyle.LightEmission = rodStyle.LightEmission or 10
		LineStyle.LightInfluence = rodStyle.IsNeon and 0 or 1

	else
		-- Default style
		LineStyle = {
			Width = 0.16,
			Color = Color3.fromRGB(0, 255, 255),
			Transparency = 0.12,
			LightInfluence = 0,
			LightEmission = 10,
			FaceCamera = true
		}
	end
end




-- Bug #5: Reuse Player variable instead of redeclaring
-- Create FishingPanel programmatically if it doesn't exist in StarterGui
local fishingPanel = Player.PlayerGui:FindFirstChild("FishingPanel")
if not fishingPanel then
	debugPrint("[DEBUG (FishingInit) " .. tick() .. "] FishingPanel not found in PlayerGui - creating programmatically")
	fishingPanel = Instance.new("ScreenGui")
	fishingPanel.Name = "FishingPanel"
	fishingPanel.ResetOnSpawn = false
	fishingPanel.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	fishingPanel.Parent = Player.PlayerGui
end

-- Create PullFrame if missing
local pullFrame = fishingPanel:FindFirstChild("PullFrame")
if not pullFrame then
	pullFrame = Instance.new("Frame")
	pullFrame.Name = "PullFrame"
	pullFrame.Size = UDim2.new(0.5, 0, 0.08, 0)
	pullFrame.Position = UDim2.new(0.25, 0, 0.85, -189)
	pullFrame.AnchorPoint = Vector2.new(0, 0)
	pullFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
	pullFrame.BackgroundTransparency = 0.2
	pullFrame.BorderSizePixel = 0
	pullFrame.Visible = false
	pullFrame.Parent = fishingPanel

	local pullCorner = Instance.new("UICorner")
	pullCorner.CornerRadius = UDim.new(0, 8)
	pullCorner.Parent = pullFrame

	local pullStroke = Instance.new("UIStroke")
	pullStroke.Color = Color3.fromRGB(80, 80, 90)
	pullStroke.Thickness = 2
	pullStroke.Parent = pullFrame
end
pullFrame.Active = true

-- Create Fillbar inside PullFrame if missing
local fillBar = pullFrame:FindFirstChild("Fillbar")
if not fillBar then
	fillBar = Instance.new("Frame")
	fillBar.Name = "Fillbar"
	fillBar.Size = UDim2.new(0, 0, 1, 0)
	fillBar.Position = UDim2.new(0, 0, 0, 0)
	fillBar.BackgroundColor3 = Color3.fromRGB(50, 200, 100)
	fillBar.BorderSizePixel = 0
	fillBar.Parent = pullFrame

	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0, 8)
	fillCorner.Parent = fillBar
end

-- Create TimerBar inside PullFrame if missing
local timerBar = pullFrame:FindFirstChild("TimerBar")
if not timerBar then
	timerBar = Instance.new("Frame")
	timerBar.Name = "TimerBar"
	timerBar.Size = UDim2.new(1, 0, 0.25, 0)
	timerBar.Position = UDim2.new(0, 0, 1.05, 0)
	timerBar.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
	timerBar.BorderSizePixel = 0
	timerBar.Visible = false
	timerBar.Parent = pullFrame

	local timerCorner = Instance.new("UICorner")
	timerCorner.CornerRadius = UDim.new(0, 4)
	timerCorner.Parent = timerBar
end

-- Create TimerSlider inside TimerBar if missing
local timerSlider = timerBar:FindFirstChild("TimerSlider")
if not timerSlider then
	timerSlider = Instance.new("Frame")
	timerSlider.Name = "TimerSlider"
	timerSlider.Size = UDim2.new(1, 0, 1, 0)
	timerSlider.Position = UDim2.new(0, 0, 0, 0)
	timerSlider.BackgroundColor3 = Color3.fromRGB(255, 100, 100)
	timerSlider.BorderSizePixel = 0
	timerSlider.Parent = timerBar

	local sliderCorner = Instance.new("UICorner")
	sliderCorner.CornerRadius = UDim.new(0, 4)
	sliderCorner.Parent = timerSlider
end

-- Create TimerCounter inside TimerBar if missing
local timerCounter = timerBar:FindFirstChild("TimerCounter")
if not timerCounter then
	timerCounter = Instance.new("TextLabel")
	timerCounter.Name = "TimerCounter"
	timerCounter.Size = UDim2.new(1, 0, 1, 0)
	timerCounter.Position = UDim2.new(0, 0, 0, 0)
	timerCounter.BackgroundTransparency = 1
	timerCounter.Text = "10s"
	timerCounter.TextColor3 = Color3.fromRGB(255, 255, 255)
	timerCounter.Font = Enum.Font.GothamBold
	timerCounter.TextScaled = true
	timerCounter.Parent = timerBar
end

-- Create TapTapLabel inside PullFrame if missing
local tapTapLabel = pullFrame:FindFirstChild("TapTapLabel")
if not tapTapLabel then
	tapTapLabel = Instance.new("TextLabel")
	tapTapLabel.Name = "TapTapLabel"
	tapTapLabel.Size = UDim2.new(1, 0, 0.5, 0)
	tapTapLabel.Position = UDim2.new(0, 0, -0.6, 0)
	tapTapLabel.BackgroundTransparency = 1
	tapTapLabel.Text = "TAP TAP TAP!"
	tapTapLabel.TextColor3 = Color3.fromRGB(255, 255, 100)
	tapTapLabel.Font = Enum.Font.GothamBold
	tapTapLabel.TextSize = 18
	tapTapLabel.Parent = pullFrame
end

debugPrint("[DEBUG (FishingInit) " .. tick() .. "] FishingPanel UI ready: pullFrame=" .. tostring(pullFrame ~= nil) .. " fillBar=" .. tostring(fillBar ~= nil))

-- THROW POWER UI
local throwFrame = fishingPanel:FindFirstChild("ThrowFrame")
local throwFillBar = throwFrame and throwFrame:FindFirstChild("Fillbar")

-- Create ThrowFrame if it doesn't exist
if not throwFrame then
	throwFrame = Instance.new("Frame")
	throwFrame.Name = "ThrowFrame"
	throwFrame.Size = UDim2.new(0, 30, 0.3, 0) -- Vertical bar
	throwFrame.Position = UDim2.new(0.05, 0, 0.35, 0) -- Left side of screen
	throwFrame.AnchorPoint = Vector2.new(0, 0)
	throwFrame.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
	throwFrame.BorderSizePixel = 0
	throwFrame.Visible = false
	throwFrame.Parent = fishingPanel
	
	-- Corner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.1, 0)
	corner.Parent = throwFrame
	
	-- Stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(100, 100, 110)
	stroke.Thickness = 2
	stroke.Parent = throwFrame
	
	-- Fillbar container (fills from bottom to top)
	local fillContainer = Instance.new("Frame")
	fillContainer.Name = "FillContainer"
	fillContainer.Size = UDim2.new(1, -8, 1, -8)
	fillContainer.Position = UDim2.new(0.5, 0, 0.5, 0)
	fillContainer.AnchorPoint = Vector2.new(0.5, 0.5)
	fillContainer.BackgroundTransparency = 1
	fillContainer.ClipsDescendants = true
	fillContainer.Parent = throwFrame
	
	-- The actual fill bar
	throwFillBar = Instance.new("Frame")
	throwFillBar.Name = "Fillbar"
	throwFillBar.Size = UDim2.new(1, 0, 0, 0) -- Starts empty
	throwFillBar.Position = UDim2.new(0, 0, 1, 0) -- Anchored to bottom
	throwFillBar.AnchorPoint = Vector2.new(0, 1)
	throwFillBar.BackgroundColor3 = Color3.fromRGB(50, 200, 100)
	throwFillBar.BorderSizePixel = 0
	throwFillBar.Parent = fillContainer
	
	-- Fillbar corner
	local fillCorner = Instance.new("UICorner")
	fillCorner.CornerRadius = UDim.new(0.1, 0)
	fillCorner.Parent = throwFillBar
	
	-- Gradient for premium look
	local gradient = Instance.new("UIGradient")
	gradient.Color = ColorSequence.new({
		ColorSequenceKeypoint.new(0, Color3.fromRGB(50, 200, 100)),
		ColorSequenceKeypoint.new(0.5, Color3.fromRGB(100, 255, 150)),
		ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 255, 50))
	})
	gradient.Rotation = 90
	gradient.Parent = throwFillBar
	
	-- Power label
	local powerLabel = Instance.new("TextLabel")
	powerLabel.Name = "PowerLabel"
	powerLabel.Size = UDim2.new(3, 0, 0.1, 0)
	powerLabel.Position = UDim2.new(0.5, 0, -0.02, 0)
	powerLabel.AnchorPoint = Vector2.new(0.5, 1)
	powerLabel.BackgroundTransparency = 1
	powerLabel.Text = "POWER"
	powerLabel.TextColor3 = Color3.fromRGB(200, 200, 200)
	powerLabel.Font = Enum.Font.GothamBold
	powerLabel.TextScaled = true
	powerLabel.Parent = throwFrame
end

-- Throw power state
local isCharging = false
local chargeStartTime = 0
local chargeConnection = nil
local CHARGE_DURATION = 2.0 -- 2 seconds to fully charge
local MIN_THROW_DISTANCE = 5 -- Minimum throw distance (studs)
local currentThrowPower = 0 -- 0 to 1

-- Retrieve button UI
local retrieveButtonGui = nil
local retrieveButton = nil


assert(fillBar, "ERROR: Fillbar not found! Periksa struktur dan penamaan GUI")





local initialScale = 0.4
local maxScale = 1
local tapIncrease = 0.08 -- Dynamic: diupdate dari PowerSystem
local decayRate = 0.30 -- Dynamic: diupdate dari PowerSystem
local timeLimit = 8 -- Dynamic: diupdate dari PowerSystem
local progress = initialScale
-- Bug #6: isPulling already declared at top-level, reuse it (removed duplicate)
local lastTapTime = tick()
local startTime = 0

-- POWER SYSTEM STATE
local RequestFishBiteFunc = ReplicatedStorage:WaitForChild("RequestFishBite", 10)
local fishingPullRemotes = {
	Input = ReplicatedStorage:WaitForChild("FishingPullInput", 10),
	State = ReplicatedStorage:WaitForChild("FishingPullState", 10),
}
local SetAfkModeEvent = ReplicatedStorage:FindFirstChild("SetAfkMode")
local currentFishBiteData = nil -- Data ikan dari server (pre-selected)
local CLIENT_MIN_TAP_INTERVAL = 0.05
local bounceFill
local handleAuthoritativePullResolution
local fishingPullState = {
	ActiveSessionId = nil,
	AuthoritativeProgressBase = initialScale,
	AuthoritativeProgressAt = tick(),
	LastSentPullTapTime = 0,
	AwaitingServerFull = false, -- true saat bar penuh lokal, tunggu server confirm
	QueuedPullTapCount = 0,
	PullTapDrainRunning = false,
	LastHandledPullInputAt = 0,
	FirstTapDone = false,
}

local function setAuthoritativePullProgress(newProgress)
	fishingPullState.AuthoritativeProgressBase = math.clamp(tonumber(newProgress) or initialScale, 0, maxScale)
	fishingPullState.AuthoritativeProgressAt = tick()
end

local function getDisplayedPullProgress()
	if not fishingPullState.FirstTapDone then
		return fishingPullState.AuthoritativeProgressBase
	end
	local elapsedSinceUpdate = math.max(0, tick() - fishingPullState.AuthoritativeProgressAt)
	return math.clamp(fishingPullState.AuthoritativeProgressBase - (decayRate * elapsedSinceUpdate), 0, maxScale)
end

local function sendFishingSessionAction(action)
	if not fishingPullState.ActiveSessionId or not fishingPullRemotes.Input then return end
	fishingPullRemotes.Input:FireServer(fishingPullState.ActiveSessionId, action)
end

local function cancelAuthoritativeFishingSession()
	if not fishingPullState.ActiveSessionId then return end
	sendFishingSessionAction("cancel")
	fishingPullState.ActiveSessionId = nil
	setAuthoritativePullProgress(initialScale)
end

local function sendPullTapInput()
	if not isPulling or not fishingPullState.ActiveSessionId then return false end
	-- Jangan terima tap baru kalau bar sudah penuh dan menunggu server
	if fishingPullState.AwaitingServerFull then return false end
	local now = tick()
	if (now - fishingPullState.LastSentPullTapTime) < CLIENT_MIN_TAP_INTERVAL then return false end
	fishingPullState.LastSentPullTapTime = now
	
	fishingPullState.FirstTapDone = true
	sendFishingSessionAction("tap")

	-- OPTIMISTIC PREDICTION: Langsung tambah progress lokal tanpa tunggu server
	local predicted = math.clamp(getDisplayedPullProgress() + tapIncrease, 0, maxScale)
	setAuthoritativePullProgress(predicted)
	fillBar.Size = UDim2.new(predicted, 0, 1, 0)

	-- Bar penuh secara lokal: langsung berikan feedback visual instan
	if predicted >= maxScale then
		fishingPullState.AwaitingServerFull = true
		-- Flash hijau lalu sembunyikan bar sebagai tanda ikan tertangkap
		if fillBar then
			fillBar.BackgroundColor3 = Color3.fromRGB(80, 255, 100)
			fillBar.Size = UDim2.new(maxScale, 0, 1, 0)
		end
		if timerBar then
			timerBar.Visible = false
		end
		if pullFrame then
			pullFrame.Visible = false
		end
		return true
	end

	bounceFill(predicted)
	return true
end

local function handlePullTapInput(input, isFallbackTap)
	if not isFallbackTap then
		if not input then return end
		if input.UserInputType ~= Enum.UserInputType.MouseButton1
			and input.UserInputType ~= Enum.UserInputType.Touch then
			return
		end
	end
	if not isPulling or not fishingPullState.ActiveSessionId then return end
	if fishingPullState.AwaitingServerFull then return end

	local now = tick()
	if (now - fishingPullState.LastHandledPullInputAt) < 0.02 then
		return
	end
	fishingPullState.LastHandledPullInputAt = now
	fishingPullState.QueuedPullTapCount = math.min(fishingPullState.QueuedPullTapCount + 1, 8)

	if fishingPullState.PullTapDrainRunning then return end
	fishingPullState.PullTapDrainRunning = true
	local drainSessionId = fishingPullState.ActiveSessionId

	task.spawn(function()
		while isPulling
			and fishingPullState.ActiveSessionId == drainSessionId
			and fishingPullState.QueuedPullTapCount > 0
			and not fishingPullState.AwaitingServerFull do

			local waitTime = CLIENT_MIN_TAP_INTERVAL - (tick() - fishingPullState.LastSentPullTapTime)
			if waitTime > 0 then
				task.wait(waitTime)
			end

			if not isPulling
				or fishingPullState.ActiveSessionId ~= drainSessionId
				or fishingPullState.AwaitingServerFull then
				break
			end

			fishingPullState.QueuedPullTapCount = math.max(0, fishingPullState.QueuedPullTapCount - 1)
			if not sendPullTapInput() then
				fishingPullState.QueuedPullTapCount = math.min(fishingPullState.QueuedPullTapCount + 1, 8)
				task.wait(0.01)
			end
		end

		fishingPullState.PullTapDrainRunning = false
		if isPulling
			and fishingPullState.ActiveSessionId == drainSessionId
			and fishingPullState.QueuedPullTapCount > 0
			and not fishingPullState.AwaitingServerFull then
			fishingPullState.LastHandledPullInputAt = 0
			handlePullTapInput(input, isFallbackTap)
		end
	end)
end

-- Tampilkan / update indikasi difficulty melalui border PullFrame
local function showDifficultyBadge(tier)
	local color = PowerSystem.GetTierColor(tier)

	-- stroke bar tap-tap dengan warna difficulty
	local stroke = pullFrame:FindFirstChild("UIStroke")
	if not stroke then
		stroke = Instance.new("UIStroke")
		stroke.Thickness = 3
		stroke.Parent = pullFrame
	end
	
	-- Gunakan warna difficulty untuk garis luar PullFrame (bar minigame)
	stroke.Color = color
end

local function hideDifficultyBadge()
	-- Kembalikan stroke PullFrame ke warna abu-abu default (opsional)
	local stroke = pullFrame:FindFirstChild("UIStroke")
	if stroke then
		stroke.Color = Color3.fromRGB(40, 40, 45) -- Warna default asli
	end
end

-- minigame parameters berdasarkan difficulty settings dari server
local function applyDifficultySettings(biteData)
	if not biteData then return end


	if biteData.isAutoCatch then
		-- Auto-catch settings (sangat mudah)
		tapIncrease = 1.0
		decayRate   = 0.0
		timeLimit   = 99
	else
		-- Apply scaled settings dari PowerSystem
		tapIncrease = biteData.progressPerTap or PowerSystem.BASE_PROGRESS_PER_TAP
		decayRate   = biteData.decayRate      or PowerSystem.BASE_DECAY_RATE
		timeLimit   = biteData.timeLimit      or PowerSystem.BASE_TIME_LIMIT
	end

	print(string.format(
		"⚡ [PULL POWER] Minigame settings: tap=%.3f decay=%.3f time=%.1fs tier=%s",
		tapIncrease, decayRate, timeLimit, tostring(biteData.tier)
	))
end


local cameraShakeEnabled = true -- untuk enable/disable global, bisa ubah di UI/config
local shakeMagnitude = 0.15 -- besar getaran (misal 0.2, dicoba-coba)
local shakeSpeed = 20 -- kecepatan getaran (misal 20)
local isShaking = false -- Untuk menyimpan posisi awal camera
local pullCam = false
local pullCamConn = nil


local TweenService = game:GetService("TweenService")

local function rotatePlayerToFloater()
	if not HRP or not currentFloater then return end
	local target = (currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater).Position

	-- Hitung arah hadapan
	local lookVec = (target - HRP.Position) * Vector3.new(1, 0, 1)
	if lookVec.Magnitude < 0.1 then return end

	-- Buat CFrame baru dengan rotasi ke arah floater (Y axis only)
	local goalCFrame = CFrame.new(HRP.Position, HRP.Position + lookVec)

	local tween = TweenService:Create(
		HRP,
		TweenInfo.new(0.35, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{CFrame = goalCFrame}
	)
	tween:Play()
end

-- Bug #7: pullCamConn already declared above, reuse (removed duplicate)
local previousCameraCFrame = nil
local previousCameraSubject = nil

-- THROW CAMERA LOOK-AT SYSTEM (LOCKED POSITION, ROTATION ONLY)
local throwCamActive = false
local throwCamConn = nil
local throwCamTargetPos = nil
local throwCamSavedCFrame = nil -- CFrame kamera LENGKAP sebelum throw (untuk restore)
local throwCamSavedPosition = nil -- Posisi kamera yang di-lock saat throw

-- Bug #8: All functions declared with 'local' to avoid polluting global scope
local function startThrowCameraLookAt(targetPos)
	if throwCamActive then return end
	throwCamActive = true
	throwCamTargetPos = targetPos
	
	-- SAVE current camera CFrame (FULL) - for restoring later
	throwCamSavedCFrame = camera.CFrame
	throwCamSavedPosition = camera.CFrame.Position
	
	print("[CAMERA] Starting throw look-at (locked position)")
	
	-- Set camera to Scriptable so player can't move it
	camera.CameraType = Enum.CameraType.Scriptable
	
	if throwCamConn then throwCamConn:Disconnect() end
	
	throwCamConn = RunService.RenderStepped:Connect(function()
		if not throwCamActive then return end
		if not throwCamSavedPosition then return end
		
		local floaterPart = currentFloater and (currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater)
		
		-- Use floater position if available, otherwise use target position
		local lookTarget
		if floaterPart then
			lookTarget = floaterPart.Position
		elseif throwCamTargetPos then
			lookTarget = throwCamTargetPos
		else
			return
		end
		
		-- Create CFrame: LOCKED SAVED POSITION, looking at floater
		local targetCFrame = CFrame.new(throwCamSavedPosition, lookTarget)
		
		-- Smoothly rotate camera towards floater
		camera.CFrame = camera.CFrame:Lerp(targetCFrame, 0.12)
	end)
end

local function stopThrowCameraLookAt()
	if not throwCamActive then return end
	throwCamActive = false
	throwCamTargetPos = nil
	
	print("[CAMERA] Stopping throw look-at effect (smooth transition)")
	
	if throwCamConn then
		throwCamConn:Disconnect()
		throwCamConn = nil
	end
	
	-- SMOOTH TRANSITION: Lerp camera back to ORIGINAL position (before throw)
	local humanoid = Character and Character:FindFirstChild("Humanoid")
	local savedCFrame = throwCamSavedCFrame
	
	if savedCFrame then
		-- Ensure final CFrame matches saved exactly
		camera.CameraType = Enum.CameraType.Scriptable
		camera.CFrame = savedCFrame
		
		-- Now switch to Custom mode for player control
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
		
		print("[CAMERA] Instant transition complete, restored to original position")
	else
		-- Fallback: No saved CFrame, just restore immediately
		camera.CameraType = Enum.CameraType.Custom
		camera.CameraSubject = humanoid
	end
	
	throwCamSavedCFrame = nil
	throwCamSavedPosition = nil
end

local function startPullCamera(offsetDistance, offsetSide)
	-- SIMPAN camera state sebelum cinematic!
	previousCameraCFrame = camera.CFrame
	previousCameraSubject = camera.CameraSubject
	-- Zoom TIDAK dikunci agar player bisa tetap zoom in/out bebas

	pullCam = true
	camera.CameraType = Enum.CameraType.Scriptable

	if pullCamConn then pullCamConn:Disconnect() end
	pullCamConn = RunService.RenderStepped:Connect(function()
		if not pullCam then return end
		local root = Character and Character:FindFirstChild("HumanoidRootPart")
		local floaterPart = currentFloater and (currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater)
		if not root or not floaterPart then return end

		local toFloater = (floaterPart.Position - root.Position).Unit
		local perp = Vector3.new(-toFloater.Z, 0, toFloater.X)
		local campos = root.Position - toFloater * offsetDistance + perp * offsetSide + Vector3.new(0, 3, 0)
		camera.CFrame = CFrame.new(campos, floaterPart.Position + Vector3.new(0,2,0))
	end)
end


local function stopPullCamera()
	pullCam = false
	if pullCamConn then pullCamConn:Disconnect() end
	-- Zoom tidak pernah dikunci, tidak perlu di-restore

	-- Lacak kamera kembali secara lgsg
	camera.CameraType = Enum.CameraType.Scriptable
	if previousCameraCFrame then
		camera.CFrame = previousCameraCFrame
	end
	camera.CameraSubject = previousCameraSubject or Character:FindFirstChild("Humanoid") or Character
	camera.CameraType = Enum.CameraType.Custom
end






local function animateTapLabel()
	local minSize, maxSize = 18, 32
	local animSpeed = .05

	coroutine.wrap(function()
		while isPulling do
			-- Tween naik ke maxSize
			for t = 0, 1, 0.05 do
				if not isPulling then break end
				local val = minSize + (maxSize-minSize) * t
				tapTapLabel.TextSize = val
				task.wait(animSpeed*0.05)
			end
			-- Tween turun ke minSize
			for t = 0, 1, 0.05 do
				if not isPulling then break end
				local val = maxSize - (maxSize-minSize) * t
				tapTapLabel.TextSize = val
				task.wait(animSpeed*0.05)
			end
		end
		tapTapLabel.TextSize = minSize
	end)()
end

-- bouncy animation helper
bounceFill = function(newScale)
	fillBar:TweenSize(
		UDim2.new(newScale, 0, 1, 0),
		Enum.EasingDirection.Out,
		Enum.EasingStyle.Elastic, -- bouncy effect
		0.24, true)
end

local RunService = game:GetService("RunService")
local shakeName = "CameraShake"

local function cameraShake(deltaTime)
	if not isShaking then return end -- extra safety
	local time = tick()
	local offsetX = math.sin(time * shakeSpeed) * shakeMagnitude
	local offsetY = math.cos(time * shakeSpeed * 1.1) * shakeMagnitude
	local shakeOffset = Vector3.new(offsetX, offsetY, 0)
	local cam = workspace.CurrentCamera
	cam.CFrame = cam.CFrame * CFrame.new(shakeOffset)
end

local function startCameraShake()
	if not cameraShakeEnabled then return end
	if isShaking then return end
	isShaking = true
	RunService:BindToRenderStep(shakeName, Enum.RenderPriority.Camera.Value + 1, cameraShake)
end

local function stopCameraShake()
	if not isShaking then return end
	isShaking = false
	pcall(function()
		RunService:UnbindFromRenderStep(shakeName)
	end)
end



local function startTapPull()
	progress = currentFishBiteData and (currentFishBiteData.InitialProgress or initialScale) or initialScale
	setAuthoritativePullProgress(progress)
	bounceFill(progress)
	fillBar.Size = UDim2.new(progress, 0, 1, 0)

	timerBar.Visible = true
	timerSlider.Size = UDim2.new(1, 0, 1, 0)
	timerCounter.Text = string.format("%ds", math.ceil(timeLimit))

	-- Warna fillbar berdasarkan difficulty
	if currentFishBiteData and currentFishBiteData.tier then
		local tierColor = PowerSystem.GetTierColor(currentFishBiteData.tier)
		fillBar.BackgroundColor3 = tierColor
	end

	isPulling = true
	startTime = tick()
	lastTapTime = tick()
	fishingPullState.FirstTapDone = false
	fishingPullState.LastSentPullTapTime = 0
	fishingPullState.AwaitingServerFull = false -- reset untuk sesi baru
	fishingPullState.QueuedPullTapCount = 0
	fishingPullState.PullTapDrainRunning = false
	fishingPullState.LastHandledPullInputAt = 0

	animateTapLabel()
end


pullFrame.Visible = false

pullFrame.InputBegan:Connect(function(input)
	if not isPulling then return end
	handlePullTapInput(input)
end)


-- Animation IDs (ubah sesuai animasi kamu)
local THROW_ANIM_ID = "rbxassetid://121234790819274" -- Animasi lempar
local IDLE_ANIM_ID = "rbxassetid://134418276124011" 
local PULLING_ANIM_ID = "rbxassetid://116056711791672" -- TAMBAH INI - Animasi pulling (loop)
local CATCH_ANIM_ID = "rbxassetid://108828087359536" -- TAMBAH INI - Animasi catch (1x)

-- Line renderer variables (HANYA 1x DECLARE)
local middlePoints = {}
local beamSegments = {}
local numMiddlePoints = 30

-- FORWARD DECLARATIONS
local cleanupBaitLine
local createBaitLine
local updateBaitLine
local startBobbing
local retrieveFloater
local startPulling

-- Forward declarations for retrieve button
local createRetrieveButtonUI
local showRetrieveButton
local hideRetrieveButton

-- Forward declarations for charging
local startCharging
local stopCharging
local cancelCharging


-- WIND ANIMATION CONFIG (Delegated to Module)
local function getWindSettings()
	if LineRenderer and LineRenderer.GetWindSettings then
		return LineRenderer.GetWindSettings()
	end
	-- Fallback default
	return { SwayStrength = 0.3, WindSpeed1 = 1.2, WindSpeed2 = 0.8, WaveCount = 2 }
end


-- HELPER FUNCTIONS (Using Optimized Modules)

-- Water Detection: Delegates to optimized module
local function isPositionInWater(position)
	if WaterDetect and WaterDetect.IsPositionInWater then
		return WaterDetect.IsPositionInWater(position)
	end
	return false
end


local function findEdgePart(tool)
	-- First: Check if Edge is direct child of tool
	local directEdge = tool:FindFirstChild("Edge")
	if directEdge and directEdge:IsA("BasePart") then
		return directEdge
	end
	
	-- Second: Check if Edge is in Handle
	local handle = tool:FindFirstChild("Handle")
	if handle then
		local handleEdge = handle:FindFirstChild("Edge")
		if handleEdge and handleEdge:IsA("BasePart") then
			return handleEdge
		end
		
		-- Third: Check nested in Handle's children (original logic)
		for _, child in ipairs(handle:GetChildren()) do
			if child:IsA("MeshPart") or child:IsA("Part") then
				local edge = child:FindFirstChild("Edge")
				if edge and edge:IsA("BasePart") then
					return edge
				end
			end
		end
	end
	
	-- Fourth: Deep search anywhere in tool
	local deepEdge = tool:FindFirstChild("Edge", true) -- recursive search
	if deepEdge and deepEdge:IsA("BasePart") then
		return deepEdge
	end
	
	return nil
end

local function loadFishingAnimations()
	if not Character then return end

	local humanoid = Character:FindFirstChild("Humanoid")
	if not humanoid then return end

	animator = humanoid:FindFirstChildOfClass("Animator")
	if not animator then
		animator = Instance.new("Animator")
		animator.Parent = humanoid
	end

	-- Create and load throw animation (TIDAK LOOP)
	local throwAnim = Instance.new("Animation")
	throwAnim.AnimationId = THROW_ANIM_ID
	throwAnimation = animator:LoadAnimation(throwAnim)
	throwAnimation.Looped = false
	throwAnimation.Priority = Enum.AnimationPriority.Action

	-- Create and load idle animation (LOOP)
	local idleAnim = Instance.new("Animation")
	idleAnim.AnimationId = IDLE_ANIM_ID
	idleAnimation = animator:LoadAnimation(idleAnim)
	idleAnimation.Looped = true
	idleAnimation.Priority = Enum.AnimationPriority.Idle

	-- Create and load pulling animation (LOOP) - TAMBAH INI
	local pullingAnim = Instance.new("Animation")
	pullingAnim.AnimationId = PULLING_ANIM_ID
	pullingAnimation = animator:LoadAnimation(pullingAnim)
	pullingAnimation.Looped = true -- Loop terus saat pulling
	pullingAnimation.Priority = Enum.AnimationPriority.Action

	-- Create and load catch animation (TIDAK LOOP) - TAMBAH INI
	local catchAnim = Instance.new("Animation")
	catchAnim.AnimationId = CATCH_ANIM_ID
	catchAnimation = animator:LoadAnimation(catchAnim)
	catchAnimation.Looped = false -- Play 1x saja
	catchAnimation.Priority = Enum.AnimationPriority.Action
end



local function cleanupAnimations()
	if throwAnimation then
		throwAnimation:Stop()
	end
	if idleAnimation then
		idleAnimation:Stop()
	end
	if pullingAnimation then -- TAMBAH INI
		pullingAnimation:Stop()
	end
	if catchAnimation then -- TAMBAH INI
		catchAnimation:Stop()
	end
end




local function cleanupConnections()
	if bobConnection then
		bobConnection:Disconnect()
		bobConnection = nil
	end

	if beamUpdateConnection then
		beamUpdateConnection:Disconnect()
		beamUpdateConnection = nil
	end

	-- TAMBAH INI
	if pullConnection then
		pullConnection:Disconnect()
		pullConnection = nil
	end

	isPulling = false
end


local function cleanupFishingLine()
	for _, beam in ipairs(beamSegments) do
		if beam then 
			pcall(function() beam:Destroy() end)
		end
	end
	beamSegments = {}

	for _, point in ipairs(middlePoints) do
		if point then 
			pcall(function() point:Destroy() end)
		end
	end
	middlePoints = {}

	if beamAttachment0 then
		pcall(function() beamAttachment0:Destroy() end)
		beamAttachment0 = nil
	end
	if beamAttachment1 then
		pcall(function() beamAttachment1:Destroy() end)
		beamAttachment1 = nil
	end

	if fishingBeam then
		fishingBeam = nil
	end
end


local function cleanupBaitLine()
	if baitLineBeam then
		pcall(function() baitLineBeam:Destroy() end)
		baitLineBeam = nil
	end
	if baitLineAttachment0 then
		pcall(function() baitLineAttachment0:Destroy() end)
		baitLineAttachment0 = nil
	end
	if baitLineAttachment1 then
		pcall(function() baitLineAttachment1:Destroy() end)
		baitLineAttachment1 = nil
	end
	if baitLinePart then
		pcall(function() baitLinePart:Destroy() end)
		baitLinePart = nil
	end
end

local function cleanupFishing(skipStopReplication)
	cancelAuthoritativeFishingSession()
	currentFishBiteData = nil
	setAuthoritativePullProgress(initialScale)
	hideDifficultyBadge()

	-- Restore player movement when fishing is cleaned up
	local activeChar = Player.Character
	local activeHum = activeChar and activeChar:FindFirstChildOfClass("Humanoid")
	if activeHum and not _G.afkMode then
		activeHum.AutoRotate = true
		activeHum.WalkSpeed = 22
		activeHum.JumpPower = 50
		print("[FISHING] Player movement and AutoRotate restored in cleanupFishing")
	end

	-- Stop throw camera look-at if active
	stopThrowCameraLookAt()
	
	isBossCasted = false -- Reset state saat cleanup

	-- Disconnect semua connection
	if bobConnection then
		bobConnection:Disconnect()
		bobConnection = nil
	end
	if beamUpdateConnection then
		beamUpdateConnection:Disconnect()
		beamUpdateConnection = nil
	end
	if pullConnection then
		pullConnection:Disconnect()
		pullConnection = nil
	end
	if throwConnection then
		throwConnection:Disconnect()
		throwConnection = nil
	end
	isPulling = false

	-- Destroy fishing line (beam/attachments/middle points)
	for _, beam in ipairs(beamSegments) do
		if beam then pcall(function() beam:Destroy() end) end
	end
	beamSegments = {}
	for _, point in ipairs(middlePoints) do
		if point then pcall(function() point:Destroy() end) end
	end
	middlePoints = {}
	if beamAttachment0 then pcall(function() beamAttachment0:Destroy() end) beamAttachment0 = nil end
	if beamAttachment1 then pcall(function() beamAttachment1:Destroy() end) beamAttachment1 = nil end
	fishingBeam = nil

	-- Destroy bait line (beam/parts/attachments)
	if baitLineBeam then pcall(function() baitLineBeam:Destroy() end) baitLineBeam = nil end
	if baitLineAttachment0 then pcall(function() baitLineAttachment0:Destroy() end) baitLineAttachment0 = nil end
	if baitLineAttachment1 then pcall(function() baitLineAttachment1:Destroy() end) baitLineAttachment1 = nil end
	if baitLinePart then pcall(function() baitLinePart:Destroy() end) baitLinePart = nil end

	-- Destroy floater (bobber) utama
	if currentFloater then
		pcall(function() currentFloater:Destroy() end)
		currentFloater = nil
	end

	-- Bug #9: Use CollectionService tags instead of scanning entire workspace
	for _, obj in ipairs(CollectionService:GetTagged("FishingFloater")) do
		pcall(function() obj:Destroy() end)
	end
	for _, obj in ipairs(CollectionService:GetTagged("FishingBeam")) do
		pcall(function() obj:Destroy() end)
	end


	-- Hide retrieve button on cleanup
	hideRetrieveButton()
	
	-- REPLICATION: Notify server that fishing stopped
	if not skipStopReplication then
		notifyReplication("NotifyStopFishing")
	end
end


-- Restore player rotation after pulling (for AFK mode)
local function restorePlayerRotation()
	if not savedPlayerRotation then return end
	if not HRP then return end
	
	-- Smooth tween back to saved rotation
	local currentPos = HRP.Position
	local lookVector = savedPlayerRotation.LookVector
	local targetCFrame = CFrame.new(currentPos) * CFrame.Angles(0, math.atan2(-lookVector.X, -lookVector.Z), 0)
	
	local tween = TweenService:Create(
		HRP,
		TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
		{CFrame = CFrame.new(currentPos, currentPos + savedPlayerRotation.LookVector * Vector3.new(1, 0, 1))}
	)
	tween:Play()
	
	print("[FISHING] Player rotation restored to saved direction")
end

-- Comprehensive pulling state cleanup (fixes frozen UI bug)
local function cleanupPullingState()
	-- Hide pulling UI
	if pullFrame then
		pullFrame.Visible = false
	end
	if timerBar then
		timerBar.Visible = false
	end
	
	-- Stop camera effects
	stopCameraShake()
	stopPullCamera()
	
	-- Stop pulling animation
	if pullingAnimation and pullingAnimation.IsPlaying then
		pullingAnimation:Stop()
	end
	
	-- Stop pulling sound
	if currentPullingSound then
		SoundConfig.StopSound(currentPullingSound)
		currentPullingSound = nil
	end
	
	-- Restore player movement
	local activeChar = Player.Character
	local activeHum = activeChar and activeChar:FindFirstChildOfClass("Humanoid")
	if activeHum and not _G.afkMode then
		activeHum.AutoRotate = true
		activeHum.WalkSpeed = 22
		activeHum.JumpPower = 50
		print("[FISHING] Player movement and AutoRotate restored in cleanupPullingState")
	end
	
	-- Disconnect input connection (module-level variable)
	if pullingInputConn then
		pullingInputConn:Disconnect()
		pullingInputConn = nil
	end
	if pullingTouchTapConn then
		pullingTouchTapConn:Disconnect()
		pullingTouchTapConn = nil
	end
	
	-- Disconnect beam update connection
	if beamUpdateConnection then
		beamUpdateConnection:Disconnect()
		beamUpdateConnection = nil
	end
	
	if pullConnection then
		pullConnection:Disconnect()
		pullConnection = nil
	end
	
	-- Reset state flags
	isPulling = false
	isFishing = false
	fishingPullState.ActiveSessionId = nil
	
	-- POWER SYSTEM: clear difficulty badge dan fish bite data
	hideDifficultyBadge()
	currentFishBiteData = nil
	
	-- Reset optimistic full flag
	fishingPullState.AwaitingServerFull = false
	fishingPullState.QueuedPullTapCount = 0
	fishingPullState.PullTapDrainRunning = false
	fishingPullState.LastHandledPullInputAt = 0

end

local function calculateParabolicPosition(startPos, targetPos, height, alpha)
	if LineRenderer and LineRenderer.CalculateParabolicPosition then
		return LineRenderer.CalculateParabolicPosition(startPos, targetPos, height, alpha)
	end
	-- Fallback basic calculation
	local x = startPos.X + (targetPos.X - startPos.X) * alpha
	local z = startPos.Z + (targetPos.Z - startPos.Z) * alpha
	local baseY = startPos.Y + (targetPos.Y - startPos.Y) * alpha
	return Vector3.new(x, baseY, z)
end




-- FISHING LINE CREATION (Delegated to Module)

-- bait line position helper
local function updateBaitLine()
	if not baitLinePart or not currentFloater then return end
	local floaterPart = currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater
	if not floaterPart then return end
	local floaterPos = floaterPart.Position
	baitLinePart.Position = floaterPos - Vector3.new(0, BAIT_LINE_LENGTH, 0)
end

-- Create fishing line using optimized module
local function createFishingLine()
	cleanupFishingLine()
	
	if not edgePart or not currentFloater then return end
	
	local floaterPart = currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater
	if not floaterPart then return end
	
	-- Use module to create complete fishing line with physics
	if LineRenderer and LineRenderer.CreateCompleteFishingLineWithPhysics then
		local lineData = LineRenderer.CreateCompleteFishingLineWithPhysics(
			edgePart, 
			floaterPart, 
			LineStyle, 
			numMiddlePoints, 
			Character, 
			currentFloater
		)
		
		if lineData then
			-- Store returned data to local variables for cleanup
			beamAttachment0 = lineData.attachment0
			beamAttachment1 = lineData.attachment1
			middlePoints = lineData.middlePoints
			beamSegments = lineData.beamSegments
			beamUpdateConnection = lineData.physicsConnection
			fishingBeam = lineData.fishingBeam

			-- Tag beams for CollectionService cleanup
			for _, seg in ipairs(beamSegments) do
				if seg:IsA("Beam") then
					CollectionService:AddTag(seg, "FishingBeam")
				end
			end
			if fishingBeam and fishingBeam:IsA("Beam") then
				CollectionService:AddTag(fishingBeam, "FishingBeam")
			end
		end
	end
end


-- FISHING ACTIONS


-- Create bait line using optimized module
local function createBaitLine()
	cleanupBaitLine()
	
	if not currentFloater then return end
	
	local floaterPart = currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater
	if not floaterPart then return end
	
	-- Use module to create bait line
	if LineRenderer and LineRenderer.CreateBaitLine then
		local baitData = LineRenderer.CreateBaitLine(floaterPart, LineStyle, BAIT_LINE_LENGTH)
		
		if baitData then
			baitLineAttachment0 = baitData.attachment0
			baitLineAttachment1 = baitData.attachment1
			baitLinePart = baitData.endPart
			baitLineBeam = baitData.beam
		end
	end
end


local function retrieveFloater()
	isRetrieving = true -- START LOCK

	if throwConnection then
		throwConnection:Disconnect()
		throwConnection = nil
	end

	if not currentFloater or not edgePart then
		cleanupFishing()
		isRetrieving = false -- RELEASE LOCK (penting)
		isFishing = false
		isPulling = false
		isThrowing = false
		isFloating = false
		isRecovering = true
		task.delay(3, function()
			isRecovering = false
			print("Jeda recovery selesai, boleh lempar lagi.")
		end)
		return
	end
	-- Matikan baitline dulu
	cleanupBaitLine()

	if idleAnimation and idleAnimation.IsPlaying then
		idleAnimation:Stop()
	end
	if bobConnection then
		bobConnection:Disconnect()
		bobConnection = nil
	end
	if beamUpdateConnection then
		beamUpdateConnection:Disconnect()
		beamUpdateConnection = nil
	end

	print("Menarik kembali - tali tegang...")

	for _, beam in ipairs(beamSegments) do
		if beam then
			pcall(function() beam:Destroy() end)
		end
	end
	beamSegments = {}

	for _, point in ipairs(middlePoints) do
		if point then
			pcall(function() point:Destroy() end)
		end
	end
	middlePoints = {}

	if beamAttachment0 and beamAttachment1 then
		local straightBeam = Instance.new("Beam")
		straightBeam.Attachment0 = beamAttachment0
		straightBeam.Attachment1 = beamAttachment1
		straightBeam.Width0 = LineStyle.Width
		straightBeam.Width1 = LineStyle.Width
		straightBeam.Color = ColorSequence.new(LineStyle.Color)
		straightBeam.Transparency = NumberSequence.new(LineStyle.Transparency)
		straightBeam.FaceCamera = LineStyle.FaceCamera
		straightBeam.Segments = 1
		straightBeam.CurveSize0 = 0
		straightBeam.CurveSize1 = 0
		straightBeam.LightInfluence = LineStyle.LightInfluence
		straightBeam.LightEmission = LineStyle.LightEmission
		straightBeam.Parent = edgePart

		fishingBeam = straightBeam
		CollectionService:AddTag(straightBeam, "FishingBeam")
	end

	local retrieveDuration = 0.3
	local elapsed = 0
	local startRetrievePos = currentFloater:IsA("Model") and currentFloater.PrimaryPart.Position or currentFloater.Position

	local retrieveConnection
	retrieveConnection = RunService.Heartbeat:Connect(function(dt)
		elapsed = elapsed + dt
		local alpha = math.min(elapsed / retrieveDuration, 1)

		if not currentFloater or not edgePart then
			retrieveConnection:Disconnect()
			cleanupFishing()
			isRetrieving = false -- RELEASE LOCK (penting)
			isFishing = false
			isPulling = false
			isThrowing = false
			isFloating = false
			isRecovering = true
			task.delay(Cooldown, function()
				isRecovering = false
				print("Jeda recovery selesai, boleh lempar lagi.")
			end)
			return
		end

		local targetPos = edgePart.Position
		local newPos = startRetrievePos:Lerp(targetPos, alpha)

		if currentFloater:IsA("Model") then
			currentFloater:PivotTo(CFrame.new(newPos))
		else
			currentFloater.CFrame = CFrame.new(newPos)
		end

		if alpha >= 1 then
			retrieveConnection:Disconnect()
			cleanupFishing()
			isRetrieving = false -- RELEASE LOCK (penting)
			isFishing = false
			isPulling = false
			isThrowing = false
			isFloating = false
			isRecovering = true
			task.delay(Cooldown, function()
				isRecovering = false
				print("Jeda recovery selesai, boleh lempar lagi.")
			end)
		end
	end)
end

handleAuthoritativePullResolution = function(payload)
	if type(payload) ~= "table" then return end

	print("[FISHING] Client received resolution from server. Success:", payload.success, "Reason:", payload.reason, "SessionId:", payload.sessionId)

	setAuthoritativePullProgress(payload.progress or (payload.success and maxScale or 0))
	if not isPulling then
		return
	end

	cleanupPullingState()
	if payload.success then
		SoundConfig.PlayLocalSound("FishCaught")
	end
	retrieveFloater()
end

if fishingPullRemotes.State then
	fishingPullRemotes.State.OnClientEvent:Connect(function(payload)
		if type(payload) ~= "table" then return end
		if payload.sessionId and fishingPullState.ActiveSessionId and payload.sessionId ~= fishingPullState.ActiveSessionId then
			return
		end

		if payload.type == "progress" then
			local authProgress = payload.progress or initialScale
			-- Anti-rubberbanding: update only if server progress is higher or if player is inactive (> 0.5s since last tap)
			if not fishingPullState.AwaitingServerFull then
				local currentLocal = getDisplayedPullProgress()
				if authProgress > currentLocal or (tick() - lastTapTime > 0.5) then
					setAuthoritativePullProgress(authProgress)
					bounceFill(getDisplayedPullProgress())
				end
			elseif authProgress > fishingPullState.AuthoritativeProgressBase then
				setAuthoritativePullProgress(authProgress)
			end
			return
		end

		if payload.type == "resolved" then
			if payload.sessionId and fishingPullState.ActiveSessionId == payload.sessionId then
				fishingPullState.ActiveSessionId = nil
			end
			handleAuthoritativePullResolution(payload)
		end
	end)
end


local function startPulling()
	debugPrint("[DEBUG (FishingPull) " .. tick() .. "] startPulling: entering | isPulling=" .. tostring(isPulling) .. " currentFloater=" .. tostring(currentFloater ~= nil))
	if isPulling or not currentFloater then
		debugWarn("[DEBUG (FishingPull) " .. tick() .. "] startPulling: BLOCKED - isPulling=" .. tostring(isPulling) .. " currentFloater=" .. tostring(currentFloater ~= nil))
		return
	end
	isPulling = true
	rotatePlayerToFloater()
	startTime = tick()
	print("STRIKE! Ikan melawan!")
	
	-- PULL POWER SYSTEM
	-- Apply difficulty settings dari data yang sudah di-request saat bobbing
	if currentFishBiteData and type(currentFishBiteData.SessionId) == "string" then
		fishingPullState.ActiveSessionId = currentFishBiteData.SessionId
		setAuthoritativePullProgress(currentFishBiteData.InitialProgress or initialScale)
		applyDifficultySettings(currentFishBiteData)
		
		-- Tampilkan difficulty badge
		showDifficultyBadge(
			currentFishBiteData.tier
		)
		

		-- AUTO-CATCH: Langsung berhasil jika ratio 2x
		if currentFishBiteData.isAutoCatch then
			print("[PULL POWER] Auto-catch! Menunggu resolve dari server.")
			sendFishingSessionAction("begin")
			return
		end
	else
		warn("[PULL POWER] Missing authoritative fishing session, cancelling pull.")
		isPulling = false
		retrieveFloater()
		return
	end
	
	-- AUTO CLOSE ALL UIs WHEN TAPTAP STARTS (keep screen clean)
	if _G.closeAllUIsOnFishCaught then
		_G.closeAllUIsOnFishCaught()
	end
	
	-- Freeze player movement during pulling/taptap
	if Humanoid then
		Humanoid.WalkSpeed = 0
		Humanoid.JumpPower = 0
		print("[FISHING] Player movement frozen during pulling")
	end
	
	if cameraShakeEnabled then
		startCameraShake()
	end
	startPullCamera(7, 10)
	-- Cleanup baitline saat pull
	cleanupBaitLine()

	-- Stop bobbing
	if bobConnection then
		bobConnection:Disconnect()
		bobConnection = nil
	end
	
	-- Hide manual Retrieve Button if we are pulling (or boss pulling)
	local isBossEventActive = false
	if _G.currentBossData or isBossCasted then isBossEventActive = true end
	hideRetrieveButton()

	-- STOP IDLE & PLAY PULLING ANIMATION
	if idleAnimation and idleAnimation.IsPlaying then
		idleAnimation:Stop()
	end

	if pullingAnimation then
		pullingAnimation:Play()
		print("Playing pulling animation (loop)")
	end

	-- REPLICATION: Notify server that pulling started
	notifyReplication("NotifyStartPulling")
	
	-- Play fish bite sound at floater position (3D)
	local floaterPos = currentFloater:IsA("Model") and currentFloater.PrimaryPart.Position or currentFloater.Position
	SoundConfig.PlaySoundAtPosition("FishBite", floaterPos)
	
	-- Start looping pulling sound (will stop when pulling ends)
	if currentPullingSound then
		SoundConfig.StopSound(currentPullingSound)
	end
	currentPullingSound = SoundConfig.PlayLocalSound("Pulling")

	-- Tampilkan UI PullFrame dan jalankan tapTap pulling
	pullFrame.Visible = true
	sendFishingSessionAction("begin")
	startTapPull()

	-- Use module-level variable for proper cleanup on line snap
	if pullingInputConn then
		pullingInputConn:Disconnect()
		pullingInputConn = nil
	end
	if pullingTouchTapConn then
		pullingTouchTapConn:Disconnect()
		pullingTouchTapConn = nil
	end
	pullingTouchTapConn = UserInputService.TouchTap:Connect(function()
		if not isPulling then return end
		handlePullTapInput(nil, true)
	end)
	pullingInputConn = UserInputService.InputBegan:Connect(function(input, processed)
		if not isPulling then return end
		handlePullTapInput(input)
	end)

	local pullStartPos = currentFloater:IsA("Model") and currentFloater.PrimaryPart.Position or currentFloater.Position
	local pullStartTime = tick()
	local pullDuration = math.max(timeLimit + 1.5, 10)
	local maxRandomDistance = 15
	local moveSpeed = 10

	local verticalPullSpeed = 10
	local maxPullDepth = 3
	local bobTime = 0

	local currentPullIntensity = math.random(0, 100) / 100
	local pullIntensityChangeTime = tick()
	local pullIntensityChangeDuration = 0.5

	local isPaused = false
	local pauseStartTime = 0
	local currentPauseDuration = 0
	local pauseChance = 0.5

	local tensionTransitionTime = 0.2
	local tensionStartTime = tick()
	local currentTensionLevel = 1
	local targetTensionLevel = 0
	local tensionChangeInterval = 0.5
	local lastTensionChangeTime = tick()

	local currentTarget = Vector3.new(
		pullStartPos.X + math.random(-maxRandomDistance, maxRandomDistance),
		pullStartPos.Y,
		pullStartPos.Z + math.random(-maxRandomDistance, maxRandomDistance)
	)

	if beamUpdateConnection then
		beamUpdateConnection:Disconnect()
	end

	local windConfig = getWindSettings()
	local windTime = 0

	beamUpdateConnection = RunService.Heartbeat:Connect(function(dt)
		if not edgePart or not currentFloater or not isPulling then return end
		if #middlePoints == 0 then return end
		if not beamAttachment0 or not beamAttachment1 then return end

		windTime = windTime + dt

		local startPos = beamAttachment0.WorldPosition
		local endPos = beamAttachment1.WorldPosition
		local totalDist = (endPos - startPos).Magnitude

		local baseSag = math.clamp(totalDist * 0.25, 3, 18)
		local currentSag = baseSag * (1 - currentTensionLevel)

		local ropeDir = (endPos - startPos).Unit
		local windDir = ropeDir:Cross(Vector3.new(0, 1, 0))
		if windDir.Magnitude > 0.01 then windDir = windDir.Unit else windDir = Vector3.new(1, 0, 0) end

		for i, point in ipairs(middlePoints) do
			if point and point.Parent then
				local alpha = i / (numMiddlePoints + 1)
				local midX = startPos.X + (endPos.X - startPos.X) * alpha
				local midZ = startPos.Z + (endPos.Z - startPos.Z) * alpha
				local baseY = startPos.Y + (endPos.Y - startPos.Y) * alpha
				local parabolaFactor = -4 * (alpha - 0.5) * (alpha - 0.5) + 1
				local yOffset = currentSag * parabolaFactor

				local windStrength = windConfig.SwayStrength * (1 - currentTensionLevel * 0.7)
				local swayStrength = math.sin(alpha * math.pi) * windStrength
				local combinedWave = 0
				if windConfig.WaveCount >= 1 then combinedWave = combinedWave + math.sin(windTime * windConfig.WindSpeed1 + alpha * 3) end
				if windConfig.WaveCount >= 2 then combinedWave = combinedWave + math.sin(windTime * windConfig.WindSpeed2 + alpha * 5) * 0.6 end
				combinedWave = combinedWave * swayStrength
				local windOffset = windDir * combinedWave
				local basePos = Vector3.new(midX, baseY - yOffset, midZ)
				local calculatedPos = basePos + windOffset
				point.Position = calculatedPos
			end
		end
	end)

	pullConnection = RunService.Heartbeat:Connect(function(dt)
		if not currentConfig or not isPulling then
			if pullConnection then
				pullConnection:Disconnect()
				pullConnection = nil
			end
			return
		end
		if not currentFloater then
			if pullConnection then
				pullConnection:Disconnect()
				pullConnection = nil
			end
			isPulling = false
			return
		end

		bobTime = bobTime + dt
		local elapsedTime = tick() - pullStartTime

		local elapsed = tick() - startTime
		progress = getDisplayedPullProgress()
		fillBar.Size = UDim2.new(progress, 0, 1, 0)

		if progress <= 0 and not fishingPullState.AwaitingServerFull then
			warn("[FISHING] Client progress reached 0, cancelling pull. SessionId:", tostring(fishingPullState.ActiveSessionId))
			if pullConnection then
				pullConnection:Disconnect()
				pullConnection = nil
			end

			if fishingPullState.ActiveSessionId then
				sendFishingSessionAction("cancel")
			end

			cleanupPullingState()
			retrieveFloater()
			return
		end

		-- === BEGIN: UI Countdown TimerBar ===
		local timeLeft = math.max(0, timeLimit - elapsed)
		timerSlider:TweenSize(
			UDim2.new(timeLeft / timeLimit, 0, 1, 0),
			Enum.EasingDirection.Out,
			Enum.EasingStyle.Linear,
			0.18, true
		)
		timerCounter.Text = string.format("%ds", math.ceil(timeLeft))
		-- === END: UI Countdown TimerBar ===


		-- Smooth transition tegangan tali
		if elapsedTime < tensionTransitionTime then
			local transitionAlpha = elapsedTime / tensionTransitionTime
			currentTensionLevel = transitionAlpha * 0.7
		else
			if tick() - lastTensionChangeTime >= tensionChangeInterval then
				targetTensionLevel = math.random(70, 100) / 100
				lastTensionChangeTime = tick()
			end
			currentTensionLevel = currentTensionLevel + (targetTensionLevel - currentTensionLevel) * dt * 3
		end

		-- intensitas tarik secara acak
		if tick() - pullIntensityChangeTime >= pullIntensityChangeDuration then
			currentPullIntensity = math.random(60, 100) / 100
			pullIntensityChangeTime = tick()
		end

		local floaterPart = currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater
		local currentPos = floaterPart.Position

		-- Cek jarak horizontal ke player, auto retrieve kalau terlalu jauh (Dihapus atas permintaan user)
		--[[
		if Character and Character.PrimaryPart and edgePart then
			local playerPos = Character.PrimaryPart.Position
			local floaterPos = currentPos

			local horizontalDistance = (Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(floaterPos.X, 0, floaterPos.Z)).Magnitude
			local maxAllowedDistance = math.max(currentConfig.MaxThrowDistance * 1.6, currentConfig.MaxThrowDistance + 25)

			if horizontalDistance > maxAllowedDistance then
				warn("[FISHING] Line snapped during pull! Distance: " .. tostring(math.floor(horizontalDistance)) .. ", MaxAllowed: " .. tostring(math.floor(maxAllowedDistance)))

				-- Use comprehensive cleanup (fixes frozen UI bug)
				if pullConnection then
					pullConnection:Disconnect()
					pullConnection = nil
				end
				
				cleanupPullingState() -- This cleans up UI, sound, camera, animation, movement
				retrieveFloater()
				return
			end
		end
		--]]

		-- Gerakan vertikal naik turun (tarikan)
		local pullWave = math.abs(math.sin(bobTime * verticalPullSpeed)) * maxPullDepth * currentPullIntensity
		local verticalOffset = -pullWave
		local targetY = math.min(pullStartPos.Y + verticalOffset, pullStartPos.Y)

		-- Logika pause gerak ikan
		if isPaused then
			if tick() - pauseStartTime >= currentPauseDuration then
				isPaused = false
				currentTarget = Vector3.new(
					pullStartPos.X + math.random(-maxRandomDistance, maxRandomDistance),
					pullStartPos.Y,
					pullStartPos.Z + math.random(-maxRandomDistance, maxRandomDistance)
				)
				print("Fish moving again!")
			else
				local pausePos = Vector3.new(currentPos.X, targetY, currentPos.Z)

				if currentFloater:IsA("Model") then
					currentFloater:PivotTo(CFrame.new(pausePos))
				else
					currentFloater.CFrame = CFrame.new(pausePos)
				end
			end
		else
			local horizontalCurrentPos = Vector3.new(currentPos.X, 0, currentPos.Z)
			local horizontalTarget = Vector3.new(currentTarget.X, 0, currentTarget.Z)
			local distance = (horizontalTarget - horizontalCurrentPos).Magnitude

			if distance < 1 then
				if math.random() < pauseChance then
					isPaused = true
					pauseStartTime = tick()
					currentPauseDuration = math.random(30, 120) / 100
					print("Fish paused for", currentPauseDuration, "seconds")
				else
					currentTarget = Vector3.new(
						pullStartPos.X + math.random(-maxRandomDistance, maxRandomDistance),
						pullStartPos.Y,
						pullStartPos.Z + math.random(-maxRandomDistance, maxRandomDistance)
					)
					print("Fish keeps moving!")
				end
			else
				local direction = (currentTarget - currentPos).Unit
				local moveAmount = direction * moveSpeed * dt
				local newPos = currentPos + Vector3.new(moveAmount.X, 0, moveAmount.Z)
				newPos = Vector3.new(newPos.X, targetY, newPos.Z)

				if currentFloater:IsA("Model") then
					currentFloater:PivotTo(CFrame.new(newPos))
				else
					currentFloater.CFrame = CFrame.new(newPos)
				end
			end
		end

		-- Cek durasi tarik, stop dan proses hasil
		if elapsedTime >= pullDuration then
			warn("[FISHING] Client pull duration reached! ElapsedTime: " .. tostring(elapsedTime) .. ", PullDuration: " .. tostring(pullDuration))

			if pullConnection then
				pullConnection:Disconnect()
				pullConnection = nil
			end

			-- Use comprehensive cleanup
			cleanupPullingState()
			
			retrieveFloater()

			print("Cleanup sequence complete")
		end
	end)
end




local function startBobbing()
	debugPrint("[DEBUG (FishingBob) " .. tick() .. "] startBobbing: entering | currentFloater=" .. tostring(currentFloater ~= nil))
	if not currentFloater then 
		debugWarn("[DEBUG (FishingBob) " .. tick() .. "] startBobbing: BLOCKED - no currentFloater")
		return
	end

	local basePos = currentFloater:IsA("Model") and currentFloater.PrimaryPart.Position or currentFloater.Position
	local bobTime = 0
	bobbingState.DistanceWarned = false -- Flag untuk warning
	
	-- Check if floater is in water
	bobbingState.FloaterInWater = isPositionInWater(basePos)
	isFloating = bobbingState.FloaterInWater -- Only set floating if actually in water
	
	if not bobbingState.FloaterInWater then
		print("[FISHING] Floater tidak di atas air! Kail ditarik kembali ke player.")
		isFloating = false
		isFishing = false
		retrieveFloater()
		return
	else
		print("[FISHING] Floater di atas air - fishing dimulai!")
	end

	-- Timer auto-pull random (only if in water) - Scaled by LureSpeed (smaller LureSpeed value = faster)
	local lureSpeedVal = currentConfig and (currentConfig.LureSpeed or currentConfig.BobSpeed) or 2.5
	bobbingState.PullAutoTimer = math.random(4, 8) * (lureSpeedVal / 2.5)
	bobbingState.PullTimerElapsed = 0
	bobbingState.PullingStarted = false
	bobbingState.FishBiteRequested = false -- Power System: sudah request ke server?

	if bobConnection then
		bobConnection:Disconnect()
		bobConnection = nil
	end

	bobConnection = RunService.Heartbeat:Connect(function(dt)
		if not currentFloater then
			if bobConnection then
				bobConnection:Disconnect()
				bobConnection = nil
			end
			isFloating = false
			return
		end
		
		-- Get current floater position
		local currentPos = currentFloater:IsA("Model") and currentFloater.PrimaryPart.Position or currentFloater.Position
		
		-- #5: DISTANCE CHECK FIRST (before water check) (Dihapus atas permintaan user)
		--[[
		if Character and Character.PrimaryPart and edgePart then
			local playerPos = Character.PrimaryPart.Position
			local floaterPos = currentPos

			local horizontalDistance = (Vector3.new(playerPos.X, 0, playerPos.Z) - Vector3.new(floaterPos.X, 0, floaterPos.Z)).Magnitude
			local maxAllowedDistance = math.max(currentConfig.MaxThrowDistance * 1.6, currentConfig.MaxThrowDistance + 25)

			-- AUTO RETRIEVE if too far (regardless of water status)
			if horizontalDistance > maxAllowedDistance then
				if not isPulling then
					print("Too far! Auto-retrieving... Distance:", math.floor(horizontalDistance))

					if bobConnection then
						bobConnection:Disconnect()
						bobConnection = nil
					end

					isFloating = false
					if isFishing then
						isFishing = false
						retrieveFloater()
					end
					return
				end
			end
		end
		--]]
		
		-- Recheck water status periodically
		bobbingState.FloaterInWater = isPositionInWater(currentPos)
		
		-- Only do bobbing and fish detection if in water
		if not bobbingState.FloaterInWater then
			-- Floater not in water - just stay still, no fish, but keep distance check running
			isFloating = false
			return
		end
		
		isFloating = true -- In water, can catch fish

		-- POWER SYSTEM: RequestFishBite
		-- Panggil server SEKALI saat floater pertama kali masuk air (kecuali untuk boss event)
		if not bobbingState.FishBiteRequested and not isBossCasted then
			bobbingState.FishBiteRequested = true
			currentFishBiteData = nil -- reset state lama

			task.spawn(function()
				if not currentFloater then return end
				local floaterPart = currentFloater:IsA("Model") and currentFloater.PrimaryPart or currentFloater
				if not floaterPart then return end

				local pos = floaterPart.Position

				-- Request ke server: pre-select ikan + hitung difficulty
				local ok, biteData = pcall(function()
					if RequestFishBiteFunc then
						return RequestFishBiteFunc:InvokeServer(pos)
					end
					return nil
				end)

				if ok and biteData and type(biteData.SessionId) == "string" then
					currentFishBiteData = biteData
					fishingPullState.ActiveSessionId = biteData.SessionId
					setAuthoritativePullProgress(biteData.InitialProgress or initialScale)
					-- Bug #10: Fish identity no longer sent before minigame
					print(string.format(
						"⚡ [PULL POWER] Fish bite ready: Tier=%s FishPower=%s",
						tostring(biteData.tier),
						tostring(biteData.FishPower)
					))
					
					-- Jika IMPOSSIBLE, persingkat waktu tunggu agar lebih cepat lepas
					if biteData.isImpossible then
						bobbingState.PullAutoTimer = 1.5 -- auto pull cepat supaya langsung gagal
						print("[PULL POWER] Ikan tidak bisa ditangkap dengan rod ini!")
					elseif biteData.isAutoCatch then
						bobbingState.PullAutoTimer = 0.5 -- hampir langsung auto-catch
						print("[PULL POWER] Auto-catch akan terjadi!")
					end
				else
					currentFishBiteData = nil
					fishingPullState.ActiveSessionId = nil
					warn("[PULL POWER] RequestFishBite failed:", tostring(biteData))
				end
			end)
		end

		-- Auto Pull Timer aktif selama floating (only if in water)
		-- Jangan auto-pull ikan biasa kalau lagi mancing boss
		if not isPulling and isFloating and not bobbingState.PullingStarted and not isBossCasted then
			if currentFishBiteData then
				bobbingState.PullTimerElapsed = bobbingState.PullTimerElapsed + dt
				if bobbingState.PullTimerElapsed >= bobbingState.PullAutoTimer then
					bobbingState.PullingStarted = true
					isFloating = false
					print("Auto pulling dimulai (random timer)")
					startPulling() -- Mulai pulling otomatis
					return
				end
			end
		end

		bobTime = bobTime + dt
		local bobSpeedVal = currentConfig and (currentConfig.LureSpeed or currentConfig.BobSpeed) or 2.5
		local bobOffset = math.sin(bobTime * (math.pi / bobSpeedVal)) * (currentConfig and currentConfig.BobHeight or 0.4)
		local newPos = basePos + Vector3.new(0, bobOffset, 0)

		if currentFloater:IsA("Model") then
			currentFloater:PivotTo(CFrame.new(newPos))
		else
			currentFloater.CFrame = CFrame.new(newPos)
		end

		updateBaitLine()
	end)
end
local function throwFloater(throwPower, overrideTargetPos)
	throwPower = throwPower or 1.0 -- Default to max power if not specified
	
	if overrideTargetPos then
	    isBossCasted = true
	else
	    isBossCasted = false
	end
	
	-- #4: Check if character exists (may not exist right after respawn)
	if not Character or not Character.Parent then
		return
	end
	
	if not HRP or not HRP.Parent then
		HRP = Character:FindFirstChild("HumanoidRootPart")
		if not HRP then
			return
		end
	end
	
	if not Humanoid or not Humanoid.Parent then
		Humanoid = Character:FindFirstChildOfClass("Humanoid")
	end

	-- Block if swimming
	if Humanoid and Humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		debugWarn("[DEBUG (FishingThrow) " .. tick() .. "] throwFloater: BLOCKED - swimming")
		return
	end
	
	-- Reset stuck states first (no floater = reset states)
	if not currentFloater then
		if isFloating then
			isFloating = false
		end
		if isFishing then
			isFishing = false
		end
	end
	
	if isThrowing or isPulling then
		debugWarn("[DEBUG (FishingThrow) " .. tick() .. "] throwFloater: BLOCKED - already throwing/pulling")
		return
	end
	
	-- If there's already a floater, retrieve it first
	if currentFloater then
		debugWarn("[DEBUG (FishingThrow) " .. tick() .. "] throwFloater: BLOCKED - floater already exists")
		return
	end
	
	debugPrint("[DEBUG (FishingThrow) " .. tick() .. "] throwFloater: STARTING throw | power=" .. tostring(throwPower) .. " overrideTargetPos=" .. tostring(overrideTargetPos ~= nil))
	isThrowing = true
	
	-- AFK ROTATION: Save player rotation before throw (for AFK mode)
	if _G.afkMode and HRP then
		savedPlayerRotation = HRP.CFrame
		print("[AFK] Saved player rotation before throw")
	end

	if not currentConfig or not currentConfig.ThrowHeight then
		warn("Config/ThrowHeight alat pancing belum lengkap!")
		isThrowing = false
		return
	end

	-- Preserve server-side ready state; the throw remote will update the active cast.
	cleanupFishing(true)
	isFishing = true

	-- Freeze player movement during the entire fishing process
	if Humanoid then
		Humanoid.WalkSpeed = 0
		Humanoid.JumpPower = 0
		print("[FISHING] Player movement frozen at start of fishing")
	end

	if not edgePart or not currentConfig then 
		warn("Edge part atau config tidak ditemukan!")
		isFishing = false
		isThrowing = false
		return 
	end

	Character = Player.Character
	if not Character or not Character.PrimaryPart then 
		warn("Character tidak tersedia!")
		isFishing = false
		isThrowing = false
		return 
	end

	-- Play animation
	if idleAnimation and idleAnimation.IsPlaying then
		idleAnimation:Stop()
	end

	-- Play throw sound IMMEDIATELY (before animation wait)
	SoundConfig.PlayLocalSound("Throw")

	if throwAnimation then
		throwAnimation:Play()
		local animLength = throwAnimation.Length or 1.0
		local throwTiming = animLength * 0.4
		task.wait(throwTiming)
	else
		task.wait(0.3)
	end

	-- Check if we were cancelled/unequipped during wait
	if not currentConfig or not isThrowing then
		return
	end

	-- CALCULATE THROW DISTANCE BASED ON POWER
	-- throwPower: 0 = MIN_THROW_DISTANCE, 1 = MaxThrowDistance
	local maxDist = currentConfig.MaxThrowDistance
	local minDist = MIN_THROW_DISTANCE
	local throwDistance = minDist + (throwPower * (maxDist - minDist))

	-- CALCULATE TARGET POSITION (using calculated throwDistance)
	local startPos = edgePart.Position
	local lookDirection = Character.PrimaryPart.CFrame.LookVector
	
	local targetPos = nil
	local throwDirectionNormal = lookDirection
	
	-- Support for forcing target position (Boss Event)
	if overrideTargetPos then
		isBossCasted = true
		local distanceToBoss = (Vector3.new(overrideTargetPos.X, 0, overrideTargetPos.Z) - Vector3.new(startPos.X, 0, startPos.Z)).Magnitude
		throwDirectionNormal = (overrideTargetPos - startPos).Unit
		
		-- Lempar ke bos sesuai MaxThrowDistance rod
		local finalThrowDist = math.min(distanceToBoss, currentConfig.MaxThrowDistance)
		
		local targetFlatPos = startPos + (throwDirectionNormal * finalThrowDist)
		-- Tetap gunakan Raycast dari sistem base agar Y nya menempel pas di air
		targetPos = Vector3.new(targetFlatPos.X, overrideTargetPos.Y, targetFlatPos.Z)
	end
	
	if not targetPos then
		local horizontalTarget = startPos + (throwDirectionNormal * throwDistance)

		-- IMPROVED RAYCAST: Start from player's Y level, not 200 studs above
		-- This prevents hitting ceilings when fishing indoors
		local rayParams = RaycastParams.new()
		local filterList = {Character, currentFloater}
		local boatsFolder = workspace:FindFirstChild("Boats")
		if boatsFolder then
			table.insert(filterList, boatsFolder)
		end
		rayParams.FilterDescendantsInstances = filterList
		rayParams.FilterType = Enum.RaycastFilterType.Exclude

		-- Start raycast from slightly above player's current Y position
		local playerY = Character.PrimaryPart.Position.Y
		local rayStartY = playerY + 5 -- Start 5 studs above player
		local rayOrigin = Vector3.new(horizontalTarget.X, rayStartY, horizontalTarget.Z)
		local rayDirection = Vector3.new(0, -100, 0) -- Raycast down 100 studs

		local maxAttempts = 10
		local currentOrigin = rayOrigin

		-- Helper function to check if a hit is a valid water surface
		local function isWaterSurface(hitInstance)
			if not hitInstance then return false end

			-- Check if it's terrain water (terrain itself)
			if hitInstance:IsA("Terrain") then
				return true
			end

			-- Check part name for water keywords
			local partName = hitInstance.Name:lower()
			local waterKeywords = {"water", "lake", "river", "sea", "ocean", "pond", "pool", "laut", "sungai", "danau", "kolam"}
			for _, keyword in ipairs(waterKeywords) do
				if partName:find(keyword) then
					return true
				end
			end

			-- Check parent name for water keywords
			if hitInstance.Parent then
				local parentName = hitInstance.Parent.Name:lower()
				for _, keyword in ipairs(waterKeywords) do
					if parentName:find(keyword) then
						return true
					end
				end
			end

			-- Check if it's a non-collidable transparent part (common water setup)
			if hitInstance:IsA("BasePart") and not hitInstance.CanCollide and hitInstance.Transparency > 0.3 then
				return true
			end

			return false
		end

		-- Keep raycasting through non-water surfaces until we find water or ground
		for attempt = 1, maxAttempts do
			local rayResult = workspace:Raycast(currentOrigin, rayDirection, rayParams)

			if not rayResult then
				-- No hit, use fallback position
				break
			end

			local hitInstance = rayResult.Instance

			-- Check if this is a valid water surface
			if isWaterSurface(hitInstance) then
				targetPos = Vector3.new(horizontalTarget.X, rayResult.Position.Y + 0.5, horizontalTarget.Z)
				break
			end

			-- Check if it's a floor/ground (CanCollide = true, not transparent)
			if hitInstance:IsA("BasePart") and hitInstance.CanCollide and hitInstance.Transparency < 0.3 then
				-- This is likely a solid floor, check if it's below player
				local partY = rayResult.Position.Y
				if partY < playerY - 2 then
					targetPos = Vector3.new(horizontalTarget.X, rayResult.Position.Y + 0.5, horizontalTarget.Z)
					break
				else
					-- It's a ceiling or obstacle above us, skip it
					-- Continue raycast from below this obstacle
					currentOrigin = rayResult.Position + Vector3.new(0, -0.5, 0)
				end
			else
				-- Unknown part type, continue raycast
				currentOrigin = rayResult.Position + Vector3.new(0, -0.5, 0)
			end
		end

		-- Fallback: use player's Y level if no valid surface found
		if not targetPos then
			targetPos = Vector3.new(horizontalTarget.X, playerY - 2, horizontalTarget.Z)
		end
	end

	-- CLONE FLOATER (Move this to AFTER animation in boss case, or right before physics)
	debugPrint("[FISHING DEBUG] equippedFloaterId:", equippedFloaterId or "nil")
	debugPrint("[FISHING DEBUG] currentConfig.FloaterObject:", currentConfig.FloaterObject)
	
	local floaterToUse = nil
	local floaterTemplate = nil
	
	-- First try to find by equipped floater ID (if player has equipped one)
	if equippedFloaterId and equippedFloaterId ~= "" then
		floaterTemplate = FloatersFolder:FindFirstChild(equippedFloaterId)
		if floaterTemplate then
			floaterToUse = equippedFloaterId
			print("[FISHING] Using EQUIPPED floater:", equippedFloaterId)
		end
	end
	
	-- Fallback to rod config floater
	if not floaterTemplate then
		floaterTemplate = FloatersFolder:FindFirstChild(currentConfig.FloaterObject)
		if floaterTemplate then
			floaterToUse = currentConfig.FloaterObject
			print("[FISHING] Using DEFAULT floater from rod config:", currentConfig.FloaterObject)
		end
	end
	
	if not floaterTemplate then 
		warn("Floater tidak ditemukan! Equipped:", equippedFloaterId or "nil", "| Default:", currentConfig.FloaterObject)
		isFishing = false
		isThrowing = false
		return 
	end

	-- START CAMERA LOOK-AT EFFECT (do this early before animation completes, if target is known)
	startThrowCameraLookAt(targetPos)

	-- REPLICATION: Notify server IMMEDIATELY when throw starts (before animation)
	notifyReplication("NotifyThrowFloater", startPos, targetPos, currentTool and currentTool.Name, floaterToUse, LineStyle, currentConfig.ThrowHeight)

	-- ANIMASI THROW: lakukan force cleanup orphan bobber SETELAH semua transition selesai
	local throwDuration = 1.5
	local elapsed = 0

	throwConnection = RunService.Heartbeat:Connect(function(dt)
		if not currentConfig or not isThrowing then
			if throwConnection then
				throwConnection:Disconnect()
				throwConnection = nil
			end
			return
		end

		elapsed = elapsed + dt
		local alpha = math.min(elapsed / throwDuration, 1)

		local newPos = calculateParabolicPosition(startPos, targetPos, currentConfig.ThrowHeight, alpha)

		if currentFloater then
			if currentFloater:IsA("Model") then
				currentFloater:PivotTo(CFrame.new(newPos))
			else
				currentFloater.CFrame = CFrame.new(newPos)
			end
		else
		    -- Create floater on first frame of throw movement instead of before animation wait
			currentFloater = floaterTemplate:Clone()
			currentFloater.Parent = workspace
			-- Bug #9: Tag floater for efficient cleanup
			CollectionService:AddTag(currentFloater, "FishingFloater")
			
			if currentFloater:IsA("Model") then
				for _, part in ipairs(currentFloater:GetDescendants()) do
					if part:IsA("BasePart") then
						part.Anchored = true
						part.CanCollide = false
					end
				end
				currentFloater.PrimaryPart = currentFloater:FindFirstChildWhichIsA("BasePart")
				if currentFloater.PrimaryPart then
					currentFloater:SetPrimaryPartCFrame(CFrame.new(newPos))
				end
			else
				currentFloater.Anchored = true
				currentFloater.CanCollide = false
				currentFloater.CFrame = CFrame.new(newPos)
			end
			createFishingLine()
		end

		if alpha >= 1 then
			throwConnection:Disconnect()
			isThrowing = false -- biar click lain bisa diterima di sesi berikutnya
			isFloating = true -- bobbing dimulai (disable klik)
			
			-- Play water splash sound at floater position
			SoundConfig.PlaySoundAtPosition("WaterSplash", targetPos)
			
			-- STOP CAMERA LOOK-AT EFFECT (floater landed)
			stopThrowCameraLookAt()
			
			startBobbing()
			createBaitLine()

			task.delay(0.2, function()
				if idleAnimation and isFishing then
					idleAnimation:Play()
				end
				-- Force cleanup orphan bobber, 1 frame setelah semua pasti selesai!!
				for _, obj in ipairs(workspace:GetChildren()) do
					if obj:IsA("Model") and obj.Name == "Floater" and obj ~= currentFloater then
						pcall(function() obj:Destroy() end)
					end
				end
				
				-- Show retrieve button for manual fishing cancel, BUT NOT DURING BOSS!
				if not isBossCasted then
				    showRetrieveButton()
				end
			end)
		end
	end)
end

-- RETRIEVE BUTTON SYSTEM (Mobile-friendly)

createRetrieveButtonUI = function()
	if retrieveButtonGui then return end
	
	local playerGui = Player:WaitForChild("PlayerGui")
	
	-- Create ScreenGui
	retrieveButtonGui = Instance.new("ScreenGui")
	retrieveButtonGui.Name = "RetrieveButtonGUI"
	retrieveButtonGui.ResetOnSpawn = false
	retrieveButtonGui.DisplayOrder = 50
	retrieveButtonGui.IgnoreGuiInset = true
	retrieveButtonGui.Parent = playerGui
	
	-- Container for button (center-bottom, not at edge)
	local container = Instance.new("Frame")
	container.Name = "ButtonContainer"
	container.Size = UDim2.new(0, 180, 0, 40)
	container.Position = UDim2.new(0.5, 0, 0.82, 0) -- Center-X, 82% from top
	container.AnchorPoint = Vector2.new(0.5, 0.5)
	container.BackgroundTransparency = 1
	container.Parent = retrieveButtonGui
	
	-- Size constraint for min/max
	local sizeConstraint = Instance.new("UISizeConstraint")
	sizeConstraint.MinSize = Vector2.new(100, 35)
	sizeConstraint.MaxSize = Vector2.new(200, 50)
	sizeConstraint.Parent = container
	
	-- Main button
	retrieveButton = Instance.new("TextButton")
	retrieveButton.Name = "RetrieveButton"
	retrieveButton.Size = UDim2.new(1, 0, 1, 0)
	retrieveButton.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
	retrieveButton.BorderSizePixel = 0
	retrieveButton.Text = "CANCEL"
	retrieveButton.TextColor3 = Color3.fromRGB(255, 255, 255)
	retrieveButton.Font = Enum.Font.GothamMedium
	retrieveButton.TextSize = 14
	retrieveButton.TextScaled = false
	retrieveButton.AutoButtonColor = false
	retrieveButton.Parent = container

	retrieveButton.MouseEnter:Connect(function()
		local TweenService = game:GetService("TweenService")
		TweenService:Create(retrieveButton, TweenInfo.new(0.15), {
			BackgroundColor3 = Color3.fromRGB(35, 35, 40)
		}):Play()
	end)
	retrieveButton.MouseLeave:Connect(function()
		local TweenService = game:GetService("TweenService")
		TweenService:Create(retrieveButton, TweenInfo.new(0.15), {
			BackgroundColor3 = Color3.fromRGB(20, 20, 25)
		}):Play()
	end)
	
	-- Button corner
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = retrieveButton
	
	-- Subtle dark stroke
	local stroke = Instance.new("UIStroke")
	stroke.Color = Color3.fromRGB(100, 100, 100)
	stroke.Thickness = 1
	stroke.Parent = retrieveButton
	
	-- Initially hidden
	container.Visible = false
	
	-- Button click handler
	retrieveButton.MouseButton1Click:Connect(function()
		if currentFloater and not isPulling and not isRetrieving then
			if afkMode then
				toggleAfkMode()
			else
				isFloating = false
				isFishing = false
				if bobConnection then
					bobConnection:Disconnect()
					bobConnection = nil
				end
				retrieveFloater()
			end
		end
	end)
end

showRetrieveButton = function()
	if not retrieveButtonGui then
		createRetrieveButtonUI()
	end
	
	local container = retrieveButtonGui and retrieveButtonGui:FindFirstChild("ButtonContainer")
	if container then
		container.Visible = true
		
		-- Pop-in animation
		container.Size = UDim2.new(0, 0, 0, 0)
		container:TweenSize(
			UDim2.new(0, 180, 0, 40),
			Enum.EasingDirection.Out,
			Enum.EasingStyle.Back,
			0.3, true
		)
	end
end

hideRetrieveButton = function()
	local container = retrieveButtonGui and retrieveButtonGui:FindFirstChild("ButtonContainer")
	if container and container.Visible then
		-- Pop-out animation
		container:TweenSize(
			UDim2.new(0, 0, 0, 0),
			Enum.EasingDirection.In,
			Enum.EasingStyle.Back,
			0.2, true
		)
		task.delay(0.2, function()
			if container then
				container.Visible = false
				-- Reset size for next show
				container.Size = UDim2.new(0, 180, 0, 40)
			end
		end)
	end
end
_G.hideRetrieveButtonFromBoss = hideRetrieveButton

-- Create button on load (delay to ensure all functions are defined)
task.delay(3, createRetrieveButtonUI)

-- THROW CHARGING FUNCTIONS

local function updateThrowFillBar(power)
	if not throwFillBar then return end
	-- Animate fillbar Y scale from 0 to 1 with easing
	local targetScale = math.clamp(power, 0, 1)
	throwFillBar:TweenSize(
		UDim2.new(1, 0, targetScale, 0),
		Enum.EasingDirection.Out,
		Enum.EasingStyle.Quad,
		0.05, true
	)
end

startCharging = function()
	debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: entering")
	
	-- Block if swimming
	if not Humanoid or not Humanoid.Parent then
		Humanoid = Character:FindFirstChildOfClass("Humanoid")
	end
	if Humanoid and Humanoid:GetState() == Enum.HumanoidStateType.Swimming then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED swimming")
		return false
	end

	-- Validation checks
	if isAnyUIOpen then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED isAnyUIOpen")
		return false
	end
	if isRecovering then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED isRecovering")
		return false
	end
	if isRetrieving then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED isRetrieving")
		return false
	end
	if isThrowing or isPulling then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED isThrowing/isPulling")
		return false
	end
	if not currentTool or not currentConfig then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED no tool/config")
		return false
	end
	
	-- If floater exists, this is a retrieve action, not charging
	if currentFloater then
		debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] startCharging: BLOCKED floater exists")
		return false
	end
	
	-- Reset stuck states
	if isFloating and not currentFloater then isFloating = false end
	if isFishing and not currentFloater then isFishing = false end
	
	-- Start charging
	isCharging = true
	chargeStartTime = tick()
	currentThrowPower = 0
	
	-- Show throw frame and reset fillbar
	if throwFrame then
		throwFrame.Visible = true
		if throwFillBar then
			throwFillBar.Size = UDim2.new(1, 0, 0, 0)
		end
	end
	
	-- Create charge update loop
	if chargeConnection then
		chargeConnection:Disconnect()
		chargeConnection = nil
	end
	
	chargeConnection = RunService.Heartbeat:Connect(function(dt)
		if not isCharging then
			if chargeConnection then
				chargeConnection:Disconnect()
				chargeConnection = nil
			end
			return
		end
		
		local elapsed = tick() - chargeStartTime
		local power = math.clamp(elapsed / CHARGE_DURATION, 0, 1)
		currentThrowPower = power
		
		-- UI with easing
		updateThrowFillBar(power)
		
		-- Once fully charged, keep at max (don't decrease)
		if power >= 1 then
			currentThrowPower = 1
		end
	end)
	
	return true
end

stopCharging = function()
	debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] stopCharging: entering | isCharging=" .. tostring(isCharging) .. " power=" .. tostring(currentThrowPower))
	if not isCharging then return end
	
	-- Capture final power before stopping
	local finalPower = currentThrowPower
	isCharging = false
	debugPrint("[DEBUG (FishingCharge) " .. tick() .. "] stopCharging: finalPower=" .. tostring(finalPower) .. " -> calling throwFloater")
	
	-- Disconnect charge connection
	if chargeConnection then
		chargeConnection:Disconnect()
		chargeConnection = nil
	end
	
	-- Hide throw frame with animation
	if throwFillBar then
		throwFillBar:TweenSize(
			UDim2.new(1, 0, 0, 0),
			Enum.EasingDirection.In,
			Enum.EasingStyle.Quad,
			0.15, true
		)
	end
	task.delay(0.15, function()
		if throwFrame then
			throwFrame.Visible = false
		end
	end)
	
	-- Execute throw with calculated power
	if finalPower > 0 then
		throwFloater(finalPower)
	end
	
	-- Reset
	currentThrowPower = 0
end

cancelCharging = function()
	if not isCharging then return end
	
	isCharging = false
	currentThrowPower = 0
	
	-- Disconnect charge connection
	if chargeConnection then
		chargeConnection:Disconnect()
		chargeConnection = nil
	end
	
	-- Hide throw frame
	if throwFillBar then
		throwFillBar:TweenSize(
			UDim2.new(1, 0, 0, 0),
			Enum.EasingDirection.In,
			Enum.EasingStyle.Quad,
			0.1, true
		)
	end
	task.delay(0.1, function()
		if throwFrame then
			throwFrame.Visible = false
		end
	end)
end

-- EVENT HANDLERS

_G = _G or {}
_G.afkLoopTask = nil

local function startAfkLoop()
	if _G.afkLoopTask then return end -- jangan run double loop
	
	-- Disable AutoRotate and lock player movement to prevent drift/movement
	if Humanoid then
		Humanoid.AutoRotate = false
		Humanoid.WalkSpeed = 0
		Humanoid.JumpPower = 0
		print("[AFK] AutoRotate disabled, player movement locked")
	end
	
	_G.afkLoopTask = task.spawn(function()
		print("[AFK] Loop started")
		while _G.afkMode do
			task.wait(0.1)
			if not _G.afkMode then break end

			-- Enforce player movement lock to prevent other systems/cleanups from overriding it
			if not Humanoid or not Humanoid.Parent then
				Humanoid = Character and Character:FindFirstChildOfClass("Humanoid")
			end
			if Humanoid then
				Humanoid.WalkSpeed = 0
				Humanoid.JumpPower = 0
			end

			-- Skip if any UI is open
			if isAnyUIOpen then
				task.wait(0.5)
				continue
			end
			
			-- Wait for new fish UI to close before next cast
			if isNewFishUIVisible then
				print("[AFK] Waiting for new fish UI to close...")
				task.wait(3) -- Wait 3 seconds for notification to auto-close
				
				-- Try to auto-close the new fish UI (search for CLONED instances, NOT templates)
				local playerGui = Player.PlayerGui
				-- Search for clone instances, not templates
				-- FishDiscoveryUi creates "NewFishDiscovery_Display" and "SimpleFishNotif_Instance"
				local fishRewardUI = playerGui:FindFirstChild("NewFishDiscovery_Display")
					or playerGui:FindFirstChild("SimpleFishNotif_Instance")
				
				if fishRewardUI then
					print("[AFK] Found fish UI instance:", fishRewardUI.Name, "- attempting to close...")
					
					-- For NewFishDiscovery_Display: find the close button (TextButton with transparent bg)
					for _, child in ipairs(fishRewardUI:GetChildren()) do
						if child:IsA("TextButton") and child.BackgroundTransparency >= 0.9 then
							print("[AFK] Found fullscreen close button, activating...")
							pcall(function() child:Activate() end)
							break
						end
					end
					
					-- If that didn't work, destroy the CLONE (not template)
					task.wait(0.2)
					if fishRewardUI and fishRewardUI.Parent then
						print("[AFK] Force destroying fish UI instance...")
						pcall(function() fishRewardUI:Destroy() end)
					end
				end
				
				isNewFishUIVisible = false
				task.wait(0.5)
				continue
			end

			-- Pastikan player pegang tool rod
			local isRod = (currentTool and currentConfig and FishingRodConfig.Rods[currentTool.Name])
			if isRod then
				-- Cek lemparan otomatis jika idle
				if not isThrowing and not isFishing and not isFloating and not isPulling and not isRecovering and not isRetrieving then
					print("[AFK] Auto throw triggered")
					throwFloater()
				end

				-- Auto tap tap saat isPulling
				if isPulling then
					-- kode tap tap adaptif sesuai diskusi sebelumnya
					local elapsed = tick() - startTime
					local timeLeft = math.max(0, timeLimit - elapsed)
					local progressLeft = maxScale - getDisplayedPullProgress()

					local buffer = 2
					local baseTap = tapIncrease * (0.96 + 0.08 * math.random())
					local estTapCount = math.max(1, math.ceil(progressLeft / baseTap))
					local targetTime = math.max(0.2, timeLeft - buffer)
					local dt = targetTime / estTapCount
					dt = math.max(0.08, math.min(dt, 0.19))

					-- Kirim tap ke server (authoritative) + update visual optimistik
					sendPullTapInput()
					lastTapTime = tick()
					task.wait(dt)
				end
			else
				print("[AFK] Not holding rod, idle.")
			end
		end
		print("[AFK] Loop stopped")
		_G.afkLoopTask = nil
	end)
end



local function stopAfkLoop()
	afkMode = false
	_G.afkMode = false
	
	if _G.afkLoopTask then
		pcall(function()
			task.cancel(_G.afkLoopTask)
		end)
		_G.afkLoopTask = nil
	end
	
	-- Re-enable AutoRotate and restore player movement using a fresh active humanoid
	local activeChar = Player.Character
	local activeHum = activeChar and activeChar:FindFirstChildOfClass("Humanoid")
	local activeHrp = activeChar and activeChar:FindFirstChild("HumanoidRootPart")
	
	if activeHum then
		activeHum.AutoRotate = true
		activeHum.WalkSpeed = 22
		activeHum.JumpPower = 50
		print("[AFK] AutoRotate and movement re-enabled on active humanoid")
	end

	-- Also restore original rotation if saved
	if activeHrp and savedPlayerRotation then
		pcall(restorePlayerRotation)
	end
end

-- Expose functions globally
_G.startAfkLoop = startAfkLoop
_G.stopAfkLoop = stopAfkLoop
_G.ForceBossCast = throwFloater -- Expose the throw function for Boss Event integration!

local function cancelFishing()
	if currentFloater or isFishing or isPulling or isThrowing or isFloating then
		print("[FISHING] Teleport/Cancel detected - canceling fishing and retrieving floater immediately!")
		
		-- Stop pull camera if active
		if isPulling then
			pcall(function()
				if stopPullCamera then stopPullCamera() end
				camera.CameraType = Enum.CameraType.Custom
				camera.CameraSubject = Character and Character:FindFirstChild("Humanoid") or nil
			end)
		end
		
		pcall(cleanupPullingState)
		cleanupFishing()
		isRetrieving = false
		isFishing = false
		isPulling = false
		isThrowing = false
		isFloating = false
		isRecovering = false
	end
end
_G.cancelFishing = cancelFishing

-- Listen for equipment changes to cancel fishing when player swaps rod or floater
if equipmentChangedEvent then
	equipmentChangedEvent.OnClientEvent:Connect(function(data)
		if data.Type == "Floater" then
			equippedFloaterId = data.EquippedFloater
			print("[FISHING] Floater changed to:", equippedFloaterId or "None")
			if isFishing or isPulling or isThrowing or isFloating or currentFloater then
				print("[FISHING] Cancelling active fishing state due to Floater change")
				cancelFishing()
			end
		elseif data.Type == "Rod" then
			print("[FISHING] Rod changed to:", data.RodId or "None")
			if isFishing or isPulling or isThrowing or isFloating or currentFloater then
				print("[FISHING] Cancelling active fishing state due to Rod change")
				cancelFishing()
			end
		end
	end)
end

-- Custom Boss camera connection
local bossCamConn = nil

-- Expose Boss Pulling visual trigger
local function forceBossPulling(state, isSuccess, bossPos)
	if state then
		isPulling = true
		
		-- Freeze player
		if Humanoid then
			Humanoid.WalkSpeed = 0
			Humanoid.JumpPower = 0
		end
		
		if cameraShakeEnabled then
			startCameraShake()
		end
		
		-- Custom Boss Pulling Camera (zoom tidak dikunci, jadi tidak perlu save/restore zoom)
		previousCameraCFrame = camera.CFrame
		previousCameraSubject = camera.CameraSubject
		
		-- DISABLED KAMERA DILOCK (Request user: jadi bisa free rotate)
		-- camera.CameraType = Enum.CameraType.Scriptable
		-- local offsetDistance = 110 -- LEBIH JAUH LAGI (2x LIPOAT)
		
		if bossCamConn then bossCamConn:Disconnect() end
		-- bossCamConn = RunService.RenderStepped:Connect(function()
		-- local root = Character and Character:FindFirstChild("HumanoidRootPart")
		-- if not root or not bossPos then return end
		-- local toBoss = (bossPos - root.Position).Unit
		-- local campos = root.Position - toBoss * offsetDistance + Vector3.new(0, 50, 0)
		-- local lookAtTarget = bossPos + Vector3.new(0, 5, 0)
		-- if _G.CurrentBossModel and _G.CurrentBossModel.PrimaryPart then
		-- lookAtTarget = _G.CurrentBossModel.PrimaryPart.Position + Vector3.new(0, 5, 0)
		-- end
		-- camera.CFrame = camera.CFrame:Lerp(CFrame.new(campos, lookAtTarget), 0.1)
		-- end)
		
		cleanupBaitLine()

		if bobConnection then
			bobConnection:Disconnect()
			bobConnection = nil
		end

		if idleAnimation and idleAnimation.IsPlaying then
			idleAnimation:Stop()
		end
		if pullingAnimation then
			pullingAnimation:Play()
		end

		local pos = bossPos or Vector3.new()
		SoundConfig.PlaySoundAtPosition("FishBite", pos)
		
		if currentPullingSound then
			SoundConfig.StopSound(currentPullingSound)
		end
		currentPullingSound = SoundConfig.PlayLocalSound("Pulling")
		
		notifyReplication("NotifyStartPulling")
	else
		-- Cleanup boss pulling state
		if bossCamConn then
			bossCamConn:Disconnect()
			bossCamConn = nil
		end
		cleanupPullingState()
		retrieveFloater()
		
		-- (Zoom tidak diubah saat boss, jadi tidak perlu di-restore di sini)
		
		-- Shake jika boss berhasil ditangkap
		if isSuccess then
			local t0 = tick()
			local shakeConn
			shakeConn = RunService.RenderStepped:Connect(function()
				if tick() - t0 > 1.2 then
					shakeConn:Disconnect()
					return
				end
				local ox = (math.random() - 0.5) * 0.8
				local oy = (math.random() - 0.5) * 0.8
				camera.CFrame = camera.CFrame * CFrame.new(ox, oy, 0)
			end)
		end
	end
end
_G.ForceBossPulling = forceBossPulling

-- Toggle AFK function for button
toggleAfkMode = function()
	afkMode = not afkMode
	_G.afkMode = afkMode
	
	-- Notify server of AFK state change (for server-side tracking)
	if not SetAfkModeEvent then
		SetAfkModeEvent = ReplicatedStorage:FindFirstChild("SetAfkMode")
	end
	if SetAfkModeEvent then
		SetAfkModeEvent:FireServer(afkMode)
	end
	
	if updateButtonVisual then
		updateButtonVisual()
	end
	
	if afkMode then
		print("[AFK] AFK Mode ENABLED")
		
		-- Save player rotation when AFK mode starts
		if HRP then
			afkSavedRotation = HRP.CFrame
			savedPlayerRotation = HRP.CFrame
			print("[AFK] Initial player rotation saved")
		end
		
		-- Check and equip strongest rod/floater if missing before starting AFK loop
		task.spawn(function()
			local isHoldingRod = false
			if Character then
				local tool = Character:FindFirstChildOfClass("Tool")
				if tool and FishingRodConfig.Rods[tool.Name] then
					isHoldingRod = true
				end
			end
			
			local hasFloater = (equippedFloaterId ~= nil and equippedFloaterId ~= "")
			
			if not isHoldingRod or not hasFloater then
				print("[AFK] Player is missing equipped rod or floater! Auto-equipping strongest items...")
				if getOwnedItemsFunc then
					local success, data = pcall(function()
						return getOwnedItemsFunc:InvokeServer()
					end)
					
					if success and data then
						-- 1. Check & equip rod if not holding one
						if not isHoldingRod then
							local rodToEquip = (data.EquippedRod and data.EquippedRod ~= "") and data.EquippedRod or nil
							if not rodToEquip then
								-- Fallback: Find strongest rod
								local strongestRodId = nil
								local maxPower = -1
								if data.OwnedRods then
									for _, rodId in ipairs(data.OwnedRods) do
										local rodConfig = RodShopConfig.GetRodById(rodId)
										if rodConfig then
											local power = rodConfig.Power or 1
											if power > maxPower then
												maxPower = power
												strongestRodId = rodId
											end
										end
									end
								end
								rodToEquip = strongestRodId
							end
							
							if rodToEquip then
								local equipRodEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipRod")
								if equipRodEvent then
									print("[AFK] Auto-equipping rod:", rodToEquip)
									equipRodEvent:FireServer(rodToEquip)
									task.wait(0.5) -- Wait for tool to replicate to character
								end
							end
						end
						
						-- 2. Check & equip strongest floater if none equipped
						local hasFloaterServer = (data.EquippedFloater ~= nil and data.EquippedFloater ~= "")
						if not hasFloaterServer then
							local strongestFloaterId = nil
							local maxLuck = -1
							if data.OwnedFloaters then
								for _, floaterId in ipairs(data.OwnedFloaters) do
									local floaterConfig = RodShopConfig.GetFloaterById(floaterId)
									if floaterConfig then
										local luck = floaterConfig.LuckBonus or 0
										if luck > maxLuck then
											maxLuck = luck
											strongestFloaterId = floaterId
										end
									end
								end
							end
							
							if strongestFloaterId then
								local equipFloaterEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipFloater")
								if equipFloaterEvent then
									print("[AFK] Auto-equipping strongest owned floater:", strongestFloaterId)
									equipFloaterEvent:FireServer(strongestFloaterId)
									task.wait(0.3) -- Wait for floater equipment to register
								end
							end
						end
					end
				end
			end
			
			-- Start the AFK Loop after equipping is done
			startAfkLoop()
		end)
	else
		print("[AFK] AFK Mode DISABLED")
		
		-- Clear saved rotations
		afkSavedRotation = nil
		savedPlayerRotation = nil
		
		stopAfkLoop()
		cancelFishing()
	end
	
	return afkMode
end

_G.toggleAfkMode = toggleAfkMode

-- CREATE AFK BUTTON (USING HUD TEMPLATE)
local function createAfkButton()
	local playerGui = Player:WaitForChild("PlayerGui")
	
	-- Remove ANY old AFK GUIs (switch, button, etc)
	local existingGui = playerGui:FindFirstChild("AfkButtonGUI")
	if existingGui then existingGui:Destroy() end
	
	local oldSwitchGui = playerGui:FindFirstChild("AfkSwitchGUI")
	if oldSwitchGui then oldSwitchGui:Destroy() end
	
	-- Also check for any GUI with "Afk" in name
	for _, gui in ipairs(playerGui:GetChildren()) do
		if gui:IsA("ScreenGui") and (gui.Name:lower():find("afk") or gui.Name:lower():find("switch")) then
			if gui.Name ~= "AfkButtonGUI" then
				gui:Destroy()
			end
		end
	end
	
	-- Use HUD template
	local hudGui = playerGui:WaitForChild("HUD", 10)
	local leftFrame = hudGui and hudGui:FindFirstChild("Left")
	local buttonTemplate = leftFrame and leftFrame:FindFirstChild("ButtonTemplate")
	
	local afkButton = nil
	local label = nil
	
	if buttonTemplate then
		-- Hide the original template
		buttonTemplate.Visible = false
		
		-- Clone the template
		local buttonContainer = buttonTemplate:Clone()
		buttonContainer.Name = "AfkButton"
		buttonContainer.Visible = true
		buttonContainer.LayoutOrder = 3 -- Third button on left
		buttonContainer.BackgroundTransparency = 1 -- Transparent container
		buttonContainer.Parent = leftFrame
		
		-- Get references
		afkButton = buttonContainer:FindFirstChild("ImageButton")
		label = buttonContainer:FindFirstChild("TextLabel")
		
		-- Set button properties
		if afkButton then
			afkButton.Image = "rbxassetid://98033273507939" -- AFK icon
			afkButton.BackgroundTransparency = 1 -- Transparent button
		end
		
		if label then
			label.Text = "AFK"
		end
		

	else
		-- Fallback: Create button manually if template not found
		warn("[FISHING] HUD template not found, creating AFK button manually")
		
		local isMobile = UserInputService.TouchEnabled and not UserInputService.KeyboardEnabled
		
		local screenGui = Instance.new("ScreenGui")
		screenGui.Name = "AfkButtonGUI"
		screenGui.ResetOnSpawn = false
		screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
		screenGui.Parent = playerGui
		
		afkButton = Instance.new("ImageButton")
		afkButton.Name = "AfkButton"
		afkButton.Size = UDim2.new(0.1, 0, 0.1, 0)
		afkButton.Position = UDim2.new(0.01, 0, 0.6, 0)
		afkButton.BackgroundTransparency = 1
		afkButton.BorderSizePixel = 0
		afkButton.Image = "rbxassetid://98033273507939"
		afkButton.ScaleType = Enum.ScaleType.Fit
		afkButton.Parent = screenGui
		
		local aspect = Instance.new("UIAspectRatioConstraint")
		aspect.AspectRatio = 1
		aspect.Parent = afkButton
		
		label = Instance.new("TextLabel")
		label.Size = UDim2.new(1, 0, 0.3, 0)
		label.Position = UDim2.new(0, 0, 1, 2)
		label.BackgroundTransparency = 1
		label.Font = Enum.Font.GothamBold
		label.Text = "AFK"
		label.TextColor3 = Color3.fromRGB(255, 255, 255)
		label.TextScaled = true
		label.Parent = afkButton
	end
	
	updateButtonVisual = function()
		if afkButton then
			if afkMode then
				afkButton.ImageColor3 = Color3.fromRGB(0, 255, 100) -- Green tint
			else
				afkButton.ImageColor3 = Color3.fromRGB(255, 255, 255) -- Normal
			end
		end
		if label then
			if afkMode then
				label.TextColor3 = Color3.fromRGB(0, 255, 100)
			else
				label.TextColor3 = Color3.fromRGB(255, 255, 255)
			end
		end
	end
	
	-- Support both mouse AND touch
	if afkButton then
		afkButton.MouseButton1Click:Connect(function()
			toggleAfkMode()
		end)
	end
	
	-- Set initial visual state
	updateButtonVisual()
	

end

-- Create AFK button after setup
task.delay(2, createAfkButton)

local function onMouseClick()
	debugPrint("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: entering | isAnyUIOpen=" .. tostring(isAnyUIOpen) .. " isRecovering=" .. tostring(isRecovering) .. " isRetrieving=" .. tostring(isRetrieving) .. " isThrowing=" .. tostring(isThrowing) .. " isPulling=" .. tostring(isPulling) .. " currentTool=" .. tostring(currentTool and currentTool.Name or "nil") .. " currentConfig=" .. tostring(currentConfig ~= nil) .. " currentFloater=" .. tostring(currentFloater ~= nil))

	-- Block throwing if any UI is open
	if isAnyUIOpen then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: BLOCKED - UI sedang terbuka")
		return
	end

	if isRecovering then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: BLOCKED - masa jeda recovery")
		return
	end

	if isRetrieving then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: BLOCKED - retrieve berlangsung")
		return
	end

	-- CHANGED: Left-click NO LONGER retrieves floater
	-- If floater exists, just ignore left-click (use TARIK button instead)
	if currentFloater then
		debugPrint("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: BLOCKED - floater sudah ada, gunakan TARIK")
		return
	end
	
	-- Reset stuck state - if isFloating but no currentFloater, reset state
	if isFloating and not currentFloater then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: State stuck - isFloating true tapi tidak ada floater, reset...")
		isFloating = false
	end
	
	if isFishing and not currentFloater then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: State stuck - isFishing true tapi tidak ada floater, reset...")
		isFishing = false
	end

	if isThrowing or isPulling then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: BLOCKED - Sedang proses lempar/pulling")
		return
	end

	if not currentTool or not currentConfig then
		debugWarn("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: BLOCKED - no rod equipped (currentTool=" .. tostring(currentTool) .. " currentConfig=" .. tostring(currentConfig) .. ")")
		return
	end

	-- Start charging for throw (hold-to-throw)
	debugPrint("[DEBUG (FishingInput) " .. tick() .. "] onMouseClick: calling startCharging()")
	startCharging()
end

-- Handle mouse release to complete throw
local function onMouseRelease()
	-- Release charge and throw
	if isCharging then
		stopCharging()
	end
end





local function onToolEquipped(tool)
	debugPrint("[DEBUG (FishingEquip) " .. tick() .. "] onToolEquipped: tool=" .. tostring(tool.Name))
	
	-- Prevent equipping rod while swimming
	if Humanoid and (Humanoid:GetState() == Enum.HumanoidStateType.Swimming or Humanoid.FloorMaterial == Enum.Material.Water) then
		print("[FISHING CONTROLLER] Blocked equipping rod while swimming!")
		task.defer(function()
			if Humanoid then
				Humanoid:UnequipTools()
			end
		end)
		return
	end

	if afkMode == true then
		
		task.wait(2)
		startAfkLoop()
		
	end

	cleanupFishing()
	currentTool = tool
	currentConfig = FishingRodConfig.Rods[tool.Name]

	if not currentConfig then
		debugWarn("[DEBUG (FishingEquip) " .. tick() .. "] onToolEquipped: Config tidak ditemukan untuk: " .. tool.Name)
		currentTool = nil
		return
	end

	debugPrint("[DEBUG (FishingEquip) " .. tick() .. "] onToolEquipped: config loaded, MaxThrowDistance=" .. tostring(currentConfig.MaxThrowDistance) .. " FloaterObject=" .. tostring(currentConfig.FloaterObject))

	edgePart = findEdgePart(tool)
	if not edgePart then
		debugWarn("[DEBUG (FishingEquip) " .. tick() .. "] onToolEquipped: Edge part tidak ditemukan di: " .. tool.Name)
		currentTool = nil
		currentConfig = nil
		return
	end
	debugPrint("[DEBUG (FishingEquip) " .. tick() .. "] onToolEquipped: edgePart found=" .. tostring(edgePart.Name))

	-- line style based on rod config
	updateLineStyle()
	
	-- Refresh equipped floater from server
	fetchEquippedFloater()

	-- Load dan play idle
	loadFishingAnimations()
	if idleAnimation then
		idleAnimation:Play()
	end

	-- REPLICATION: Notify server that we started fishing
	notifyReplication("NotifyStartFishing", tool.Name, equippedFloaterId)


end



local function onToolUnequipped()
	
	-- Cancel any charging in progress
	cancelCharging()
	
	-- Stop throw camera look-at if active
	stopThrowCameraLookAt()
	
	-- Force cancel pulling immediately
	if isPulling then
		print("[FISHING] Force canceling pulling state!")
		isPulling = false
		bobbingState.PullingStarted = false
		
		-- Hide pull UI
		if pullFrame then
			pullFrame.Visible = false
		end
		
		-- Stop pull camera and restore normal camera IMMEDIATELY
		stopCameraShake()
		stopPullCamera()
		
		-- Force restore camera to normal (in case tween fails)
		task.delay(0.1, function()
			camera.CameraType = Enum.CameraType.Custom
			camera.CameraSubject = Character and Character:FindFirstChild("Humanoid") or nil
		end)
		
		-- Restore player movement
		if Humanoid and not _G.afkMode then
			Humanoid.WalkSpeed = 22 -- Default walk speed
			Humanoid.JumpPower = 50 -- Default jump power
		end
		
		-- Stop animations
		if pullingAnimation and pullingAnimation.IsPlaying then
			pullingAnimation:Stop()
		end
	end
	
	if isFishing then
		retrieveFloater()
	end

	cleanupAnimations()

	currentTool = nil
	currentConfig = nil
	edgePart = nil
	isFishing = false
	isPulling = false
	isThrowing = false
	isFloating = false
	
	-- Restore movement (in case it was frozen)
	if Humanoid and not _G.afkMode then
		Humanoid.WalkSpeed = 22
		Humanoid.JumpPower = 50
	end
end



local function setupCharacterMonitor()
	debugPrint("[DEBUG (FishingSetup) " .. tick() .. "] setupCharacterMonitor: entering")
	Character = Player.Character or Player.CharacterAdded:Wait()
	Humanoid = Character:WaitForChild("Humanoid")
	HRP = Character:WaitForChild("HumanoidRootPart")

	-- Clean up existing swimming state listener
	if stateChangedConn then
		pcall(function() stateChangedConn:Disconnect() end)
		stateChangedConn = nil
	end
	if swimmingCheckConnection then
		pcall(function() swimmingCheckConnection:Disconnect() end)
		swimmingCheckConnection = nil
	end

	-- Listen for swimming state to interrupt fishing
	if Humanoid then
		stateChangedConn = Humanoid.StateChanged:Connect(function(oldState, newState)
			if newState == Enum.HumanoidStateType.Swimming then
				if isFishing or isThrowing or isPulling or isFloating or isCharging then
					print("[FISHING] Player started swimming, cancelling active fishing!")
					if isCharging then
						cancelCharging()
					end
					cleanupFishing(true)
					notifyReplication("NotifyStopFishing")
				end
				if currentTool then
					print("[FISHING] Player started swimming, unequipping rod!")
					Humanoid:UnequipTools()
				end
			end
		end)

		-- Fast frame-perfect check to catch any stuck states, glitches or bypasses
		swimmingCheckConnection = RunService.Heartbeat:Connect(function()
			local isSubmerged = Humanoid:GetState() == Enum.HumanoidStateType.Swimming 
				or Humanoid.FloorMaterial == Enum.Material.Water
			
			if isSubmerged then
				if isFishing or isThrowing or isPulling or isFloating or isCharging then
					print("[FISHING CONTROLLER] Glitch/Swim detected! Force cancelling active fishing state.")
					if isCharging then
						cancelCharging()
					end
					cleanupFishing(true)
					notifyReplication("NotifyStopFishing")
				end
				if currentTool then
					print("[FISHING CONTROLLER] Unequipping rod automatically while swimming!")
					Humanoid:UnequipTools()
				end
			end
		end)
	end

	Character.ChildAdded:Connect(function(child)
		debugPrint("[DEBUG (FishingSetup) " .. tick() .. "] ChildAdded: " .. child.Name .. " isTool=" .. tostring(child:IsA("Tool")) .. " isRod=" .. tostring(FishingRodConfig.Rods[child.Name] ~= nil))
		if child:IsA("Tool") then
			if FishingRodConfig.Rods[child.Name] then
				onToolEquipped(child)
			end
		end
	end)

	Character.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") and child == currentTool then
			onToolUnequipped()
		end
	end)

	for _, child in ipairs(Character:GetChildren()) do
		if child:IsA("Tool") and FishingRodConfig.Rods[child.Name] then
			onToolEquipped(child)
			break
		end
	end
end

-- Helper: Check if a click/tap landed on an interactive UI element (not fishing-related)
local function isClickOnUI(input)
	local playerGui = Player:FindFirstChild("PlayerGui")
	if not playerGui then return false end

	-- Get mouse/touch position
	local pos = input.Position
	local guiObjects = playerGui:GetGuiObjectsAtPosition(pos.X, pos.Y)

	for _, obj in ipairs(guiObjects) do
		-- Skip our own fishing UI elements (FishingPanel children are OK to pass through)
		local isOurUI = false
		local parent = obj
		while parent do
			if parent.Name == "FishingPanel" then
				isOurUI = true
				break
			end
			parent = parent.Parent
		end

		if not isOurUI then
			-- It's a non-fishing GUI element - check if it's interactive or visible
			if obj:IsA("TextButton") or obj:IsA("ImageButton") then
				return true
			end
			if obj:IsA("GuiObject") and obj.Active then
				return true
			end
			-- Check if this is part of a known HUD/UI ScreenGui
			local screenGui = obj:FindFirstAncestorOfClass("ScreenGui")
			if screenGui and screenGui.Name ~= "FishingPanel" then
				-- Check if it's a visible, non-transparent interactive surface
				if obj:IsA("GuiObject") and obj.BackgroundTransparency < 0.9 and obj.Visible then
					return true
				end
			end
		end
	end

	return false
end

UserInputService.InputBegan:Connect(function(input, gameProcessed)
	-- Support both Mouse AND Touch for Android
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		-- If gameProcessed is true AND click is on a UI element, block fishing
		-- gameProcessed is true for BOTH tool activation AND UI clicks.
		-- We only want to allow tool activation through, NOT UI clicks.
		if gameProcessed then
			if not currentTool then
				return -- No rod equipped, ignore all processed input
			end
			-- Rod equipped: gameProcessed could be tool activation OR UI click
			-- Check if click actually landed on a UI element
			if isClickOnUI(input) then
				debugPrint("[DEBUG (FishingInput) " .. tick() .. "] InputBegan: BLOCKED - click is on UI element")
				return
			end
		end

		debugPrint("[DEBUG (FishingInput) " .. tick() .. "] InputBegan: type=" .. tostring(input.UserInputType) .. " gameProcessed=" .. tostring(gameProcessed) .. " currentTool=" .. tostring(currentTool and currentTool.Name or "nil"))
		onMouseClick()
	end
end)

-- Handle input release for hold-to-throw
UserInputService.InputEnded:Connect(function(input, gameProcessed)
	if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
		-- Also block release if clicking on UI (prevents accidental throw after UI click)
		if gameProcessed and currentTool and isClickOnUI(input) then
			-- Cancel charging if it was somehow started
			if isCharging then
				cancelCharging()
			end
			return
		end
		debugPrint("[DEBUG (FishingInput) " .. tick() .. "] InputEnded: type=" .. tostring(input.UserInputType) .. " isCharging=" .. tostring(isCharging))
		onMouseRelease()
	end
end)

-- #4: Complete state reset on respawn/death
Player.CharacterAdded:Connect(function(newCharacter)
	print("[FISHING] Character respawned, resetting all state...")
	
	-- character references
	Character = newCharacter
	HRP = newCharacter:WaitForChild("HumanoidRootPart", 5)
	Humanoid = newCharacter:WaitForChild("Humanoid", 5)
	
	-- Disconnect all connections safely
	if stateChangedConn then
		pcall(function() stateChangedConn:Disconnect() end)
		stateChangedConn = nil
	end
	if swimmingCheckConnection then
		pcall(function() swimmingCheckConnection:Disconnect() end)
		swimmingCheckConnection = nil
	end
	if bobConnection then
		pcall(function() bobConnection:Disconnect() end)
		bobConnection = nil
	end
	if beamUpdateConnection then
		pcall(function() beamUpdateConnection:Disconnect() end)
		beamUpdateConnection = nil
	end
	if pullConnection then
		pcall(function() pullConnection:Disconnect() end)
		pullConnection = nil
	end
	
	-- Cleanup all visuals
	cleanupFishing()
	cleanupAnimations()
	
	-- Force stop pull camera and restore normal camera on respawn
	stopPullCamera()
	task.delay(0.2, function()
		camera.CameraType = Enum.CameraType.Custom
		if newCharacter:FindFirstChild("Humanoid") then
			camera.CameraSubject = newCharacter.Humanoid
		end
	end)
	
	-- Hide pull UI if visible
	if pullFrame then
		pullFrame.Visible = false
	end
	
	-- Reset ALL state variables
	isFishing = false
	isThrowing = false
	isFloating = false
	isPulling = false
	bobbingState.PullingStarted = false
	bobbingState.DistanceWarned = false
	bobbingState.FloaterInWater = false
	bobbingState.FishBiteRequested = false
	fishingPullState.ActiveSessionId = nil
	
	currentTool = nil
	currentConfig = nil
	edgePart = nil
	currentFloater = nil
	
	-- Reset animation references
	throwAnimation = nil
	idleAnimation = nil
	pullingAnimation = nil
	catchAnimation = nil
	animator = nil
	
	-- Reset timer variables
	bobbingState.PullTimerElapsed = 0
	bobbingState.PullAutoTimer = 0
	
	-- Notify server that fishing stopped
	notifyReplication("NotifyStopFishing")
	
	-- Restore player movement on respawn (in case character died while pulling)
	task.delay(0.5, function()
		if Humanoid and not _G.afkMode then
			Humanoid.WalkSpeed = 22
			Humanoid.JumpPower = 50
		end
	end)
	
	-- Re-setup character monitor
	setupCharacterMonitor()
	
	print("[FISHING] State reset complete")
end)

setupCharacterMonitor()

-- UI TRACKING
-- Track when any UI is opened to prevent throwing

local function checkAnyUIOpen()
	-- 1. Check Global UI Manager if available (the most reliable source)
	if _G.UIManager and typeof(_G.UIManager.IsAnyUIOpen) == "function" then
		if _G.UIManager.IsAnyUIOpen() then
			return true
		end
	end

	-- 2. Fallback manual check for specific UIs
	local playerGui = Player.PlayerGui
	
	-- Checklist of UIs to block fishing
	local uiList = {
		"EquipmentGUI", "FishCollectionGUI", "FishermanShopGUI", 
		"EquipmentShopGUI", "InventoryGUI", "InventoryGUI_V3", 
		"SettingsGUI", "RedeemGui", 
		"ShopGUI", "Shop", "MusicPlayer", "TradeGUI",
		"AquariumSystemGUI", "MonsterAquariumGUI", "BoatShopGUI", "BoatSpawnUI"
	}
	
	-- Common panel names to check inside those UIs
	local panelNames = {"MainPanel", "ShopPanel", "Frame", "TradeOverlay", "AquariumPanel", "MonsterAquariumPanel"}

	for _, guiName in ipairs(uiList) do
		local ui = playerGui:FindFirstChild(guiName)
		if ui then
			-- Check common panel names
			for _, panelName in ipairs(panelNames) do
				local panel = ui:FindFirstChild(panelName)
				if panel and panel:IsA("GuiObject") and panel.Visible then
					return true
				end
			end
		end
	end

	-- 3. Check if player is focused on a text box (typing)
	if UserInputService:GetFocusedTextBox() then
		return true
	end
	
	return false
end

-- Force close all UIs on game start to ensure nothing blocks fishing
task.spawn(function()
	task.wait(1) -- Wait for UIs to be created
	debugPrint("[DEBUG (FishingInit) " .. tick() .. "] Force closing all UIs on game start...")
	local playerGuiRef = Player.PlayerGui
	local uiPanelMap = {
		{gui = "EquipmentGUI", panel = "MainPanel"},
		{gui = "FishCollectionGUI", panel = "MainPanel"},
		{gui = "FishermanShopGUI", panel = "ShopPanel"},
		{gui = "EquipmentShopGUI", panel = "MainPanel"},
		{gui = "InventoryGUI", panel = "MainPanel"},
		{gui = "InventoryGUI_V3", panel = "MainPanel"},
		{gui = "SettingsGUI", panel = "MainPanel"},
		{gui = "RedeemGui", panel = "MainPanel"},
		{gui = "Shop", panel = "ShopPanel"},
		{gui = "TradeGUI", panel = "TradeOverlay"},
		{gui = "AquariumSystemGUI", panel = "AquariumPanel"},
		{gui = "MonsterAquariumGUI", panel = "MonsterAquariumPanel"},
		{gui = "BoatShopGUI", panel = "MainPanel"},
		{gui = "BoatSpawnUI", panel = "MainPanel"},
	}
	for _, entry in ipairs(uiPanelMap) do
		local gui = playerGuiRef:FindFirstChild(entry.gui)
		if gui then
			local panel = gui:FindFirstChild(entry.panel)
			if panel and panel:IsA("GuiObject") and panel.Visible then
				panel.Visible = false
				debugPrint("[DEBUG (FishingInit) " .. tick() .. "] Closed UI on start: " .. entry.gui)
			end
		end
	end
	-- Force reset state
	isAnyUIOpen = false
	if _G.UIManager and _G.UIManager.ForceReset then
		_G.UIManager.ForceReset()
	end
	debugPrint("[DEBUG (FishingInit) " .. tick() .. "] All UIs closed, isAnyUIOpen=" .. tostring(isAnyUIOpen))
end)

-- Continuously check UI state with shorter interval for better responsiveness
task.spawn(function()
	while true do
		isAnyUIOpen = checkAnyUIOpen()
		task.wait(0.05)
	end
end)

-- AUTO-CLOSE UI FUNCTION
local function closeAllUIsOnFishCaught()
	print("[FISHING] Closing all UIs (fish caught/pulling success)...")
	
	local playerGui = Player.PlayerGui
	local closedCount = 0
	
	-- List of all UIs to close (except Music Widget)
	-- Note: Some GUIs use different names (RedeemGui vs RedeemGUI)
	local uisToClose = {
		{gui = "EquipmentGUI", panel = "MainPanel"},
		{gui = "FishCollectionGUI", panel = "MainPanel"},
		{gui = "FishermanShopGUI", panel = "ShopPanel"},
		{gui = "EquipmentShopGUI", panel = "MainPanel"},
		{gui = "InventoryGUI", panel = "MainPanel"},
		-- TopbarPlus UIs (need to disable ScreenGui.Enabled)
		{gui = "RedeemGui", panel = "MainPanel", disableGui = true},
		{gui = "ShopGUI", panel = "MainPanel", disableGui = true},
		-- Music main panel (but NOT widget)
		{gui = "MusicPlayer", panel = "MainPanel"},
		{gui = "MusicPlayer", panel = "MyLibraryPanel"},
		{gui = "MusicPlayer", panel = "PlaylistPopupPanel"},
		{gui = "AquariumSystemGUI", panel = "AquariumPanel"},
		{gui = "BoatShopGUI", panel = "MainPanel"},
		{gui = "BoatSpawnUI", panel = "MainPanel"},
		{gui = "MonsterAquariumGUI", panel = "MonsterAquariumPanel"},
	}
	
	debugPrint("[DEBUG] Checking", #uisToClose, "UI configurations...")
	
	for _, uiInfo in ipairs(uisToClose) do
		local gui = playerGui:FindFirstChild(uiInfo.gui)
		if gui then
			local panel = gui:FindFirstChild(uiInfo.panel)
			if panel then
				if panel:IsA("GuiObject") then
					if panel.Visible then
						panel.Visible = false
						-- Also disable ScreenGui for TopbarPlus panels
						if uiInfo.disableGui and gui:IsA("ScreenGui") then
							gui.Enabled = false
						end
						closedCount = closedCount + 1
						print("[CLOSED]", uiInfo.gui, "/", uiInfo.panel)
					else
						print("[ALREADY HIDDEN]", uiInfo.gui, "/", uiInfo.panel)
					end
				end
			else
				print("[PANEL NOT FOUND]", uiInfo.gui, "/", uiInfo.panel)
			end
		end
	end
	
	-- TopbarPlus icons - try to deselect all active icons
	-- TopbarPlus stores icons in a global table
	local IconModule = ReplicatedStorage:FindFirstChild("Icon")
	if IconModule then
		local success, iconLib = pcall(function()
			return require(IconModule)
		end)
		
		if success and iconLib and iconLib.getIcons then
			local getIconsSuccess, icons = pcall(function()
				return iconLib.getIcons()
			end)
			
			if getIconsSuccess and icons then
				for _, icon in pairs(icons) do
					-- isSelected can be a property OR a method, handle both
					local isSelected = false
					pcall(function()
						if type(icon.isSelected) == "function" then
							isSelected = icon:isSelected()
						elseif type(icon.isSelected) == "boolean" then
							isSelected = icon.isSelected
						end
					end)
					
					if isSelected and icon.deselect then
						pcall(function()
							icon:deselect()
							closedCount = closedCount + 1
							print("[DESELECTED] TopbarPlus icon")
						end)
					end
				end
			end
		end
	end
	

end

-- Expose globally so pulling success can call it
_G.closeAllUIsOnFishCaught = closeAllUIsOnFishCaught

-- FISH CAUGHT EVENT LISTENER
local FishCaughtEvent = ReplicatedStorage:FindFirstChild("FishCaughtEvent")

if FishCaughtEvent then
	FishCaughtEvent.OnClientEvent:Connect(function(data)
		-- Track UI visibility for ALL catches (discovery + simple notification)
		isNewFishUIVisible = true
		lastNewFishTime = tick()
		closeAllUIsOnFishCaught()
		
		-- Auto-reset flag after notification display time
		task.delay(4, function()
			isNewFishUIVisible = false
		end)
	end)
else
	
	task.spawn(function()
		local event = ReplicatedStorage:WaitForChild("FishCaughtEvent", 10)
		if event then
			event.OnClientEvent:Connect(function(data)
				isNewFishUIVisible = true
				lastNewFishTime = tick()
				closeAllUIsOnFishCaught()
				
				task.delay(4, function()
					isNewFishUIVisible = false
				end)
			end)
		else
			warn("[FISHING] FishCaughtEvent not found after 10s!")
		end
	end)
end

print("Fishing System Handler Loaded!")
end

function FishingController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[FishingController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function FishingController:KnitStart()
    startUiBlock("FishingSystemLegacy", runFishingSystemLegacyUI)
	if _G.UI_DEBUG_ENABLED then
		print("[FISHINGCONTROLLER] Started (UI duplicated from legacy)")
	end
end

function FishingController:Destroy() self._trove:Destroy() end
return FishingController
