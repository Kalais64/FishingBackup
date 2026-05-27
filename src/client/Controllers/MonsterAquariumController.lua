-- MONSTERAQUARIUMCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local MonsterAquariumController = Knit.CreateController({ Name = "MonsterAquariumController", _trove = Janitor.new() })

local function runMonsterAquariumLegacyUI()
local refreshUI

--[[
    MONSTER AQUARIUM CLIENT
    Place in StarterPlayerScripts

    Khusus Fishing Village.

    Handles:
    - ProximityPrompt on AquariumMonsterBoundingBox
    - UI for managing Monster Aquarium (add/remove monster fish)
    - 3D showcase rendering: floating + slow rotation + boss animation
    - Showcase transition effects
]]

local DEBUG_ENABLED = false -- Debug output disabled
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
local _baseFolderCheck = workspace:FindFirstChild("Base") or workspace:WaitForChild("Base", 30)
if not _baseFolderCheck then
    if DEBUG_ENABLED then
 print("[MONSTER AQUARIUM CLIENT] Bukan Fishing Village - script dinonaktifkan.")
    end
    return
end

if DEBUG_ENABLED then
    warn("[MONSTER AQUARIUM] Client script starting...")
end

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local ProximityPromptService = game:GetService("ProximityPromptService")

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- LOGGING
local function log(msg)
    if DEBUG_ENABLED then
        print("[MONSTER AQUARIUM CLIENT] ".. msg)
    end
end
local function logErr(msg)
    if DEBUG_ENABLED then
        warn("[MONSTER AQUARIUM CLIENT] ".. msg)
    end
end

-- MODULE REQUIRES
log("Loading modules...")

local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 10)
if not modulesFolder then
    logErr("ReplicatedStorage.Modules not found!")
    return
end

local FishConfig = require(modulesFolder:WaitForChild("FishConfig"))
local BossFishConfig = require(modulesFolder:WaitForChild("BossFishConfig"))
local FishInventorySerializer = require(modulesFolder:WaitForChild("FishInventorySerializer"))

log("Modules loaded")

-- STATE
local isOpen = false
local isViewOnly = false

-- COLORS (match existing Aquarium UI)
local INV_BG      = Color3.fromRGB(20, 20, 23)
local INV_PANEL   = Color3.fromRGB(25, 25, 28)
local INV_HEADER  = Color3.fromRGB(30, 30, 33)
local INV_BUTTON  = Color3.fromRGB(35, 35, 38)
local INV_ACCENT  = Color3.fromRGB(200, 20, 20) -- Crimson Red for Monster theme
local INV_ACCENT_HOVER = Color3.fromRGB(240, 40, 40)
local INV_TEXT    = Color3.fromRGB(255, 255, 255)
local INV_TEXTSEC = Color3.fromRGB(180, 180, 185)
local INV_BORDER  = Color3.fromRGB(60, 30, 30) -- Reddish dark border
local INV_SUCCESS = Color3.fromRGB(67, 181, 129)
local INV_DANGER  = Color3.fromRGB(237, 66, 69)
local MONSTER_COLOR = Color3.fromRGB(200, 20, 20)

-- UI HELPERS
local function createCorner(radius)
    local corner = Instance.new("UICorner")
    corner.CornerRadius = UDim.new(0, radius or 8)
    return corner
end

local function createStroke(color, thickness)
    local stroke = Instance.new("UIStroke")
    stroke.Color = color or INV_BORDER
    stroke.Thickness = thickness or 1
    stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    return stroke
end

local function buildDisplayFishList(source)
    local fishList = {}
    if type(source) ~= "table" then
        return fishList
    end

    if #source > 0 then
        return FishInventorySerializer.ExpandFishList(source)
    end

    for fishId, count in pairs(source) do
        local fishData = FishConfig.Fish[fishId]
        if fishData then
            table.insert(fishList, {
                FishId = fishId,
                Count = count,
                Name = fishData.Name,
                Rarity = fishData.Rarity,
            })
        end
    end

    return fishList
end

local function compareFishEntries(a, b)
    local weightA = tonumber(a.Weight or a.MaxWeight) or 0
    local weightB = tonumber(b.Weight or b.MaxWeight) or 0
    if weightA ~= weightB then
        return weightA > weightB
    end
    return tostring(a.Name) < tostring(b.Name)
end

-- WAIT FOR KNIT SERVICE (using modern Knit approach instead of legacy RemoteEvents)
log("Waiting for Knit service...")
local MonsterAquariumService = Knit.GetService("MonsterAquariumService")
if not MonsterAquariumService then
    logErr("MonsterAquariumService not found!")
    -- Continue anyway - proximity prompts don't need remotes
else
    local function getLocalPlayerPlotId()
        local baseFolder = workspace:FindFirstChild("Base")
        if not baseFolder then return nil end
        for _, baseModel in ipairs(baseFolder:GetChildren()) do
            if baseModel:GetAttribute("OwnerUserId") == player.UserId then
                return baseModel:GetAttribute("PlotId")
            end
        end
        return nil
    end

    MonsterAquariumService.MonsterAquariumUpdated:Connect(function(plotId, payload)
        if not isOpen then return end
        
        -- Hanya refresh UI jika ini adalah update data penuh (FullUpdate)
        if payload and payload.Action ~= "FullUpdate" then
            return
        end
        
        -- Hanya refresh UI jika plotId yang diperbarui adalah plot milik pemain lokal ini
        local localPlotId = getLocalPlayerPlotId()
        if localPlotId and plotId ~= localPlotId then
            return
        end
        
        if refreshUI then
            refreshUI()
        end
    end)
end

log("Knit service connected (proximity prompts will setup regardless)")

-- SCREEN GUI
	local screenGui = playerGui:WaitForChild("MonsterAquariumGUI")
	screenGui.Enabled = true
	local mainPanel = screenGui:WaitForChild("MonsterAquariumPanel")
	
	local header = mainPanel:WaitForChild("Header")
	local closeBtn = header:WaitForChild("CloseBtn")
	
	-- Dynamically hide MonsterIcon and shift header labels left
	local monsterIcon = header:FindFirstChild("MonsterIcon")
	if monsterIcon then
		monsterIcon.Visible = false
	end
	local headerTitle = header:FindFirstChild("HeaderTitle")
	if headerTitle then
		headerTitle.Position = UDim2.new(0.02, 0, 0.133, 0)
		headerTitle.Size = UDim2.new(0.88, 0, 0.5, 0)
	end
	local headerSubLabel = header:FindFirstChild("HeaderSubLabel")
	if headerSubLabel then
		headerSubLabel.Position = UDim2.new(0.02, 0, 0.6, 0)
		headerSubLabel.Size = UDim2.new(0.88, 0, 0.3, 0)
	end
	
	closeBtn.MouseEnter:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = Color3.fromRGB(200, 50, 55)}):Play()
	end)
	closeBtn.MouseLeave:Connect(function()
		TweenService:Create(closeBtn, TweenInfo.new(0.2), {BackgroundColor3 = INV_DANGER}):Play()
	end)

	local slotsLabel = mainPanel:WaitForChild("SlotsLabel")
	
	local leftPanel = mainPanel:WaitForChild("InventorySide")
	local leftScroll = leftPanel:WaitForChild("InventoryScroll")
	local leftEmptyLabel = leftPanel:WaitForChild("EmptyLabel")
	
	local rightPanel = mainPanel:WaitForChild("AquariumSide")
	local rightScroll = rightPanel:WaitForChild("AquariumScroll")
	local rightEmptyLabel = rightPanel:WaitForChild("EmptyLabel")
	
	-- Dynamically fix scrolling frame layout constraints to avoid cutoffs
	leftScroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	rightScroll.CanvasSize = UDim2.new(0, 0, 0, 0)

	if leftScroll:FindFirstChild("UIGridLayout") then
		local grid = leftScroll.UIGridLayout
		grid.CellSize = UDim2.new(1, 0, 0, 58)
		grid.CellPadding = UDim2.new(0, 0, 0, 6)
	end
	if rightScroll:FindFirstChild("UIGridLayout") then
		local grid = rightScroll.UIGridLayout
		grid.CellSize = UDim2.new(1, 0, 0, 58)
		grid.CellPadding = UDim2.new(0, 0, 0, 6)
	end

	-- Tambah padding di scroll frame agar card tidak terpotong di pinggir
	local function addScrollPadding(scroll)
		local existing = scroll:FindFirstChildOfClass("UIPadding")
		if existing then
			existing:Destroy()
		end
		local pad = Instance.new("UIPadding")
		pad.PaddingLeft = UDim.new(0, 6)
		pad.PaddingRight = UDim.new(0, 6)
		pad.PaddingTop = UDim.new(0, 6)
		pad.PaddingBottom = UDim.new(0, 6)
		pad.Parent = scroll
	end
	addScrollPadding(leftScroll)
	addScrollPadding(rightScroll)
	
	local templates = screenGui:WaitForChild("Templates")
	local fishCardTemplate = templates:WaitForChild("FishCardTemplate")

local function findMonsterModelRecursive(fishId)
	local AssetPreviewService = Knit.GetService("AssetPreviewService")
	if not AssetPreviewService then return nil end

	local previewModel = AssetPreviewService:RequestPreview("Fish_Monster", fishId)
	if not previewModel then
		previewModel = AssetPreviewService:RequestPreview("FishModels", fishId)
	end

	-- Release the preview model on the server immediately since we will clone it locally for the viewport
	if previewModel then
		task.spawn(function()
			AssetPreviewService:ReleasePreview(fishId)
		end)
	end

	return previewModel
end

-- Create ViewportFrame with 3D fish model OR ImageID if available
local function createFishViewport(parent, fishId)
    local fishData = FishConfig.Fish[fishId]
    
    -- Jika ada ImageID, gunakan ImageLabel (prioritas untuk Monster fish dengan custom icon)
    if fishData and fishData.ImageID and fishData.ImageID ~= "" then
        local icon = Instance.new("ImageLabel")
        icon.Size = UDim2.new(0, 50, 0, 50)
        icon.Position = UDim2.new(0, 8, 0.5, -25)
        icon.BackgroundColor3 = Color3.fromRGB(20, 10, 10)
        icon.BorderSizePixel = 0
        icon.Image = fishData.ImageID
        icon.Parent = parent
        createCorner(6).Parent = icon
        createStroke(MONSTER_COLOR, 1.5).Parent = icon
        return icon
    end

    -- Fallback ke ViewportFrame 3D
    local vpFrame = Instance.new("ViewportFrame")
    vpFrame.Size = UDim2.new(0, 50, 0, 50)
    vpFrame.Position = UDim2.new(0, 8, 0.5, -25)
    vpFrame.BackgroundColor3 = Color3.fromRGB(20, 10, 10)
    vpFrame.BorderSizePixel = 0
    vpFrame.Ambient = Color3.fromRGB(180, 180, 180)
    vpFrame.LightColor = Color3.fromRGB(255, 255, 255)
    vpFrame.LightDirection = Vector3.new(-1, -1, -0.5)
    vpFrame.Parent = parent
    createCorner(6).Parent = vpFrame
    createStroke(MONSTER_COLOR, 1.5).Parent = vpFrame

    local fishModel = findMonsterModelRecursive(fishId)
    if fishModel then
        local worldModel = Instance.new("WorldModel")
        worldModel.Parent = vpFrame

        local cloned = fishModel:Clone()
        cloned.Parent = worldModel

        if cloned:IsA("Model") then
            cloned:PivotTo(CFrame.new(0, 0, 0))
        elseif cloned:IsA("BasePart") then
            cloned.CFrame = CFrame.new(0, 0, 0)
        end

        local modelSize = cloned:GetExtentsSize()
        local maxDim = math.max(modelSize.X, modelSize.Y, modelSize.Z)
        local fov = 60
        local distance = (maxDim / 2) / math.tan(math.rad(fov / 2)) * 1.3

        local camera = Instance.new("Camera")
        camera.FieldOfView = fov
        camera.CFrame = CFrame.new(
            Vector3.new(distance * 0.8, maxDim * 0.1, distance * 0.6),
            Vector3.new(0, 0, 0)
        )
        camera.Parent = vpFrame
        vpFrame.CurrentCamera = camera

        task.spawn(function()
            while vpFrame.Parent do
                if cloned and cloned.Parent then
                    cloned:PivotTo(cloned:GetPivot() * CFrame.Angles(0, math.rad(1.2), 0))
                end
                task.wait(0.016)
            end
        end)
    end

    return vpFrame
end

-- FISH CARD CREATION
local function createFishCard(fishData, parent, isAquariumSide)
	local card = fishCardTemplate:Clone()
	card.Visible = true
	-- Perkecil tinggi card agar pas di dalam window
	card.Size = UDim2.new(1, 0, 0, 58)
	card.AutomaticSize = Enum.AutomaticSize.None
	card.Parent = parent
	
	local nameLabel = card:WaitForChild("NameLabel")
	nameLabel.Text = fishData.Name or "Unknown"
	nameLabel.Position = UDim2.new(0, 70, 0, 10)
	nameLabel.Size = UDim2.new(1, -170, 0, 20)
	nameLabel.TextYAlignment = Enum.TextYAlignment.Bottom
	
	local infoLabel = card:WaitForChild("InfoLabel")
    local count = tonumber(fishData.Count) or 1
    local weightText = fishData.WeightFormatted or fishData.MaxWeightFormatted
    if weightText and weightText ~= "" then
        if count > 1 then
            infoLabel.Text = string.format("Monster  •  %s  •  x%d", weightText, count)
        else
            infoLabel.Text = string.format("Monster  •  %s", weightText)
        end
    else
        infoLabel.Text = string.format("Monster  •  x%d", count)
    end
    infoLabel.TextTruncate = Enum.TextTruncate.AtEnd
	infoLabel.Position = UDim2.new(0, 70, 0, 32)
	infoLabel.Size = UDim2.new(1, -170, 0, 16)
	infoLabel.TextYAlignment = Enum.TextYAlignment.Top
	
	createFishViewport(card, fishData.FishId)
	
	local actionBtn = card:WaitForChild("ActionBtn")
	actionBtn.Visible = not isViewOnly
	-- Hapus child label bawaan template (tulisan "Button" default)
	for _, child in ipairs(actionBtn:GetChildren()) do
		if child:IsA("TextLabel") or child:IsA("TextButton") then
			child:Destroy()
		end
	end
	-- Anchor tombol ke kanan tengah agar tidak kepotong
	actionBtn.AnchorPoint = Vector2.new(1, 0.5)
	actionBtn.Position = UDim2.new(1, -8, 0.5, 0)
	actionBtn.Size = UDim2.new(0, 90, 0, 34)
	actionBtn.Text = ""
	actionBtn.TextSize = 14
	actionBtn.Font = Enum.Font.GothamBold
	actionBtn.TextScaled = false
	actionBtn.TextWrapped = false
	actionBtn.AutoButtonColor = false
	
	-- Action button (Add / Remove) - only if not view-only
    if not isViewOnly then

        if isAquariumSide then
            actionBtn.BackgroundColor3 = INV_DANGER
            actionBtn.Text = "← Remove"
            actionBtn.TextColor3 = INV_TEXT

            actionBtn.MouseButton1Click:Connect(function()
                if MonsterAquariumService then
                    MonsterAquariumService:RemoveMonsterFish(fishData.FishId, fishData.InstanceId)
                end
            end)
            actionBtn.MouseEnter:Connect(function()
                TweenService:Create(actionBtn, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(255, 100, 100)}):Play()
            end)
            actionBtn.MouseLeave:Connect(function()
                TweenService:Create(actionBtn, TweenInfo.new(0.1), {BackgroundColor3 = INV_DANGER}):Play()
            end)
        else
            actionBtn.BackgroundColor3 = INV_SUCCESS
            actionBtn.Text = "+ Add"
            actionBtn.TextColor3 = INV_TEXT

            actionBtn.MouseButton1Click:Connect(function()
                if MonsterAquariumService then
                    MonsterAquariumService:AddMonsterFish(fishData.FishId, fishData.InstanceId)
                end
            end)
            actionBtn.MouseEnter:Connect(function()
                TweenService:Create(actionBtn, TweenInfo.new(0.1), {BackgroundColor3 = Color3.fromRGB(90, 210, 150)}):Play()
            end)
            actionBtn.MouseLeave:Connect(function()
                TweenService:Create(actionBtn, TweenInfo.new(0.1), {BackgroundColor3 = INV_SUCCESS}):Play()
            end)
        end
    end

    return card
end

-- UI UPDATE
local function clearScrollFrame(scrollFrame)
    for _, child in ipairs(scrollFrame:GetChildren()) do
		if child:IsA("Frame") and child.Name == "FishCardTemplate" then
			child:Destroy()
		end
	end
end

refreshUI = function()
    if not isOpen then return end

    local success, data = pcall(function()
        return MonsterAquariumService:GetMonsterAquariumData()
    end)

    if not success or not data then return end

    -- Inventory side (left) - only monster fish
    clearScrollFrame(leftScroll)

    local inventoryList = buildDisplayFishList(data.MonsterInventory)
	table.sort(inventoryList, compareFishEntries)
    if #inventoryList == 0 then
        leftEmptyLabel.Visible = true
    else
        leftEmptyLabel.Visible = false
        for _, fishData in ipairs(inventoryList) do
            createFishCard(fishData, leftScroll, false)
        end
    end

    -- Aquarium side (right)
    clearScrollFrame(rightScroll)

    local aquariumList = buildDisplayFishList(data.MonsterAquariumInventory)
	table.sort(aquariumList, compareFishEntries)
    if #aquariumList == 0 then
        rightEmptyLabel.Visible = true
    else
        rightEmptyLabel.Visible = false
        for _, fishData in ipairs(aquariumList) do
            createFishCard(fishData, rightScroll, true)
        end
    end

    -- slots label
    local totalFish = data.TotalFish or 0
    local maxSlots = data.MaxSlots or 5
    slotsLabel.Text = string.format("Monster Slots: %d/%d", totalFish, maxSlots)

    log("UI refreshed")
end

-- OPEN / CLOSE
local openedFromPosition = nil

local function openPanel(triggerPosition)
    if isOpen then return end
    isOpen = true
    isViewOnly = false

    if triggerPosition then
        openedFromPosition = triggerPosition
    else
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        openedFromPosition = hrp and hrp.Position or nil
    end

    leftPanel.Visible = true
    rightPanel.Visible = true

    mainPanel.Visible = true
    mainPanel.BackgroundTransparency = 1
    TweenService:Create(mainPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        BackgroundTransparency = 0,
    }):Play()

    refreshUI()
    log("Panel opened")
end

local function closePanel()
    if not isOpen then return end

    TweenService:Create(mainPanel, TweenInfo.new(0.2), {
        BackgroundTransparency = 1,
    }):Play()

    task.delay(0.22, function()
        mainPanel.Visible = false
        mainPanel.BackgroundTransparency = 0
    end)

    isOpen = false
    isViewOnly = false
    openedFromPosition = nil
    log("Panel closed")
end

closeBtn.MouseButton1Click:Connect(closePanel)

-- Close on Escape
UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    if input.KeyCode == Enum.KeyCode.Escape and isOpen then
        closePanel()
    end
end)

-- Handle external visibility changes (e.g. from UIManagerController closing it)
mainPanel:GetPropertyChangedSignal("Visible"):Connect(function()
	if not mainPanel.Visible and isOpen then
		isOpen = false
		isViewOnly = false
		openedFromPosition = nil
		log("Panel closed via external visibility change")
	end
end)

-- Auto-close if player walks too far
task.spawn(function()
    while true do
        task.wait(1)
        if isOpen and openedFromPosition then
            local char = player.Character
            if char then
                local hrp = char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local dist = (hrp.Position - openedFromPosition).Magnitude
                    if dist > 90 then
                        closePanel()
                    end
                end
            end
        end
    end
end)

-- 3D SHOWCASE ANIMATION (OPITMIZED)
-- Optimization #2 (Distance) & #4 (Tweens) implemented
local LOD_DISTANCE = 200 -- Jarak maksimal animasi aktif (studs)

local activeShowcaseStates = {} -- { [plotId] = stateObject }

local function animateShowcaseModel(model, plotId)
    if not model then return end

    local root = model.PrimaryPart or model:FindFirstChildOfClass("BasePart")
    if not root then return end

    local baseCFrame = root.CFrame
    local startTime = tick()
    
    local state = {
        Model = model,
        Root = root,
        BaseCF = baseCFrame,
        Connection = nil,
        BobTween = nil,
        AnimTrack = nil,
        IsActive = true
    }

    -- SETUP ANIMATION TRACK (BOSS ANIM)
    local animId = model:GetAttribute("AnimationId")
    if animId and animId ~= "" then
        local animController = model:FindFirstChildOfClass("AnimationController") or Instance.new("AnimationController", model)
        pcall(function()
            local anim = Instance.new("Animation")
            anim.AnimationId = animId
            state.AnimTrack = animController:LoadAnimation(anim)
            state.AnimTrack.Looped = true
            state.AnimTrack:Play()
        end)
    end

    -- SETUP BOBBING TWEEN (Optimization #4)
    -- Gerakan naik turun menggunakan TweenService (native C++)
    local bobInfo = TweenInfo.new(2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true)
    state.BobTween = TweenService:Create(root, bobInfo, {
        -- Kita akan mengupdate offset di loop, tapi tween ini membantu kelancaran
    })
    
    -- Sebetulnya untuk rotasi + bobbing gabungan paling stabil di loop,
    -- tp kita optimalkan loop-nya agar berhenti saat jauh.
    
    state.Connection = RunService.RenderStepped:Connect(function(dt)
        if not model or not model.Parent then
            if state.Connection then state.Connection:Disconnect() end
            return
        end

        -- OPTIMISASI #2: CEK JARAK (LOD)
        local char = player.Character
        local hrp = char and char:FindFirstChild("HumanoidRootPart")
        if not hrp then return end

        local dist = (hrp.Position - root.Position).Magnitude
        
        -- Jeda jika terlalu jauh
        if dist > LOD_DISTANCE then
            if state.IsActive then
                state.IsActive = false
                if state.AnimTrack then state.AnimTrack:AdjustSpeed(0) end -- Pause anim
                log(string.format("Paused showcase anim for %s (Distance: %d)", plotId, math.floor(dist)))
            end
            return
        else
            if not state.IsActive then
                state.IsActive = true
                if state.AnimTrack then state.AnimTrack:AdjustSpeed(1) end -- Resume anim
                log(string.format("Resumed showcase anim for %s", plotId))
            end
        end

        -- ANIMASI AKTIF (Hanya jalan jika dekat)
        local elapsed = tick() - startTime

        -- Rotation (Slow)
        local rotY = elapsed * (math.pi * 2 / 20)
        
        -- Bobbing Math (Simple & Smooth)
        local bobY = math.sin(elapsed * 1.2) * 1.2
        
        -- Subtle Tilt
        local tiltX = math.sin(elapsed * 0.4) * 0.04
        local tiltZ = math.cos(elapsed * 0.5) * 0.03

        local targetCFrame = baseCFrame
            * CFrame.new(0, bobY, 0)
            * CFrame.Angles(tiltX, rotY, tiltZ)

        if model.PrimaryPart then
            model:SetPrimaryPartCFrame(targetCFrame)
        else
            root.CFrame = targetCFrame
        end
    end)

    -- OPTIMISASI #3: STREAMING CLEANUP (Memory Leak Prevention)
    -- Jika model di-destroy (di-stream out oleh StreamingEnabled atau di-ganti server),
    -- semua referensi di-clear otomatis tanpa menunggu GC.
    model.Destroying:Connect(function()
        -- Putus RenderStepped connection
        if state.Connection then
            state.Connection:Disconnect()
            state.Connection = nil
        end
        -- Hentikan AnimationTrack
        if state.AnimTrack then
            pcall(function() state.AnimTrack:Stop() end)
            state.AnimTrack = nil
        end
        -- Bersihkan entri dari tabel global
        if activeShowcaseStates[plotId] and activeShowcaseStates[plotId].Model == model then
            activeShowcaseStates[plotId] = nil
        end
        log(string.format("Cleaned up showcase state for %s (model destroyed)", plotId))
    end)

    return state
end

-- Wait for BaseFishSpawn properly (same pattern as regular aquarium client)
local baseFishSpawn = workspace:WaitForChild("BaseFishSpawn", 15)
if baseFishSpawn then
    log("BaseFishSpawn found (" .. #baseFishSpawn:GetChildren() .. " plot folders)")
else
    logErr("BaseFishSpawn folder NOT FOUND in Workspace after 15s!")
end

local function getBaseFishSpawn(timeout)
    if baseFishSpawn and baseFishSpawn.Parent then
        return baseFishSpawn
    end
    local container = workspace:FindFirstChild("BaseFishSpawn")
    if not container and timeout and timeout > 0 then
        container = workspace:WaitForChild("BaseFishSpawn", timeout)
    end
    if container then
        baseFishSpawn = container
    end
    return baseFishSpawn
end

local watchedMonsterPromptPlots = setmetatable({}, { __mode = "k" })

local function setupShowcaseWatcherForPlot(plotFolder)
    -- Watch for new showcase models added
    plotFolder.ChildAdded:Connect(function(child)
        if child.Name:sub(1, 16) == "MonsterShowcase_" then
            task.wait(0.1) -- Wait for attributes to replicate
            local plotId = plotFolder.Name

            -- Disconnect previous animation state
            if activeShowcaseStates[plotId] then
                if activeShowcaseStates[plotId].Connection then
                    activeShowcaseStates[plotId].Connection:Disconnect()
                end
                activeShowcaseStates[plotId] = nil
            end

            -- Start new optimized animation
            local state = animateShowcaseModel(child, plotId)
            if state then
                activeShowcaseStates[plotId] = state
            end

            log(string.format("Animating showcase model in %s: %s", plotId, child.Name))
        end
    end)

    -- Animate existing showcase models
    for _, child in ipairs(plotFolder:GetChildren()) do
        if child.Name:sub(1, 16) == "MonsterShowcase_" then
            local plotId = plotFolder.Name
            local state = animateShowcaseModel(child, plotId)
            if state then
                activeShowcaseStates[plotId] = state
            end
        end
    end
end

local function setupShowcaseWatcher()
    local spawnFolder = getBaseFishSpawn(5)
    if not spawnFolder then return end

    for _, plotFolder in ipairs(spawnFolder:GetChildren()) do
        setupShowcaseWatcherForPlot(plotFolder)
    end

    -- Also watch for new plot folders being added
    spawnFolder.ChildAdded:Connect(function(plotFolder)
        task.wait(0.5)
        setupShowcaseWatcherForPlot(plotFolder)
    end)

    log("Showcase watcher initialized")
end

-- PROXIMITY PROMPTS
-- Create ProximityPrompts on AquariumMonsterBoundingBox parts
-- Follow the same pattern as the regular Aquarium: iterate workspace.Base models,
-- Attach prompt to matching monster aquarium box

local function setupMonsterPromptForBase(baseModel)
    -- Wait for PlotId attribute (may be late due to streaming)
    local plotId = baseModel:GetAttribute("PlotId")
    if not plotId then
        -- Watch for replication immediately
        local conn
        conn = baseModel:GetAttributeChangedSignal("PlotId"):Connect(function()
            local currentPlotId = baseModel:GetAttribute("PlotId")
            if currentPlotId then
                conn:Disconnect()
                setupMonsterPromptForBase(baseModel)
            end
        end)

        -- Fallback check loop
        for _ = 1, 10 do
            task.wait(0.5)
            plotId = baseModel:GetAttribute("PlotId")
            if plotId then 
                if conn then conn:Disconnect() end
                break 
            end
        end
    end
    if not plotId then return false end

    -- Find the matching plot folder in BaseFishSpawn
    local spawnFolder = getBaseFishSpawn(5)
    if not spawnFolder then return false end
    local plotFolder = spawnFolder:FindFirstChild(plotId)
    if not plotFolder then
        plotFolder = spawnFolder:WaitForChild(plotId, 5)
    end
    if not plotFolder then
        logErr("Plot folder '" .. plotId .. "' not found in BaseFishSpawn")
        return false
    end

    -- Find AquariumMonsterProximity
    local monsterBox = plotFolder:FindFirstChild("AquariumMonsterProximity")
    if not monsterBox then
        monsterBox = plotFolder:WaitForChild("AquariumMonsterProximity", 5)
    end
    if not monsterBox then
        logErr("AquariumMonsterProximity not found in " .. plotId)
        return false
    end

    -- Must be a BasePart to host ProximityPrompt
    if not monsterBox:IsA("BasePart") then
        logErr("AquariumMonsterProximity is " .. monsterBox.ClassName .. " (not BasePart) in " .. plotId)
        return false
    end

    -- Avoid duplicate prompts
    local existingPrompt = monsterBox:FindFirstChildOfClass("ProximityPrompt")
    if existingPrompt then existingPrompt:Destroy() end

    -- Create ProximityPrompt
    local prompt = Instance.new("ProximityPrompt")
    prompt.MaxActivationDistance = 6
    prompt.HoldDuration = 0.3
    prompt.RequiresLineOfSight = false
    prompt.KeyboardKeyCode = Enum.KeyCode.E

    -- Set text based on ownership (dynamic)
    local function updatePromptText()
        local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
        local ownerName = baseModel:GetAttribute("OwnerName") or ""

        if ownerUserId == player.UserId then
            prompt.ActionText = "Manage Monster Showcase"
            prompt.ObjectText = "🐉 Monster Showcase"
            prompt.Enabled = true
        elseif ownerUserId ~= 0 then
            prompt.ActionText = "View Monster Showcase"
            prompt.ObjectText = "🐉 " .. ownerName .. "'s Showcase"
            prompt.Enabled = true
        else
            prompt.ActionText = ""
            prompt.ObjectText = "Empty Plot"
            prompt.Enabled = false
        end
    end

    updatePromptText()

    -- Watch for ownership changes
    baseModel:GetAttributeChangedSignal("OwnerUserId"):Connect(function()
        updatePromptText()
    end)

    -- Handle prompt trigger -> open panel
    prompt.Triggered:Connect(function(triggerPlayer)
        if triggerPlayer ~= player then return end

        local ownerUserId = baseModel:GetAttribute("OwnerUserId") or 0
        if ownerUserId == 0 then return end

        local isOwner = (ownerUserId == player.UserId)
        isViewOnly = not isOwner
        openPanel(monsterBox.Position)
    end)

    prompt.Parent = monsterBox

    log(string.format("Monster prompt setup for %s on AquariumMonsterProximity", plotId))
    return true
end

local function retryMonsterPromptSetupForPlot(plotId)
    if type(plotId) ~= "string" or plotId == "" then return end

    local baseFolder = workspace:FindFirstChild("Base")
    if not baseFolder then return end

    for _, baseModel in ipairs(baseFolder:GetChildren()) do
        if baseModel:IsA("Model") and baseModel:GetAttribute("PlotId") == plotId then
            task.spawn(function()
                setupMonsterPromptForBase(baseModel)
            end)
            return
        end
    end
end

local function watchMonsterPromptPlot(plotFolder)
    if not (plotFolder:IsA("Folder") or plotFolder:IsA("Model")) then return end
    if watchedMonsterPromptPlots[plotFolder] then return end

    watchedMonsterPromptPlots[plotFolder] = true

    -- Handle already existing child immediately (prevents misses)
    local existingProximity = plotFolder:FindFirstChild("AquariumMonsterProximity")
    if existingProximity then
        task.spawn(function()
            retryMonsterPromptSetupForPlot(plotFolder.Name)
        end)
    end

    plotFolder.ChildAdded:Connect(function(child)
        if child.Name == "AquariumMonsterProximity" then
            task.delay(0.25, function()
                retryMonsterPromptSetupForPlot(plotFolder.Name)
            end)
        end
    end)
end

local function setupMonsterPromptWatcher()
    local spawnFolder = getBaseFishSpawn(5)
    if not spawnFolder then return end

    for _, plotFolder in ipairs(spawnFolder:GetChildren()) do
        watchMonsterPromptPlot(plotFolder)
    end

    spawnFolder.ChildAdded:Connect(function(plotFolder)
        if not (plotFolder:IsA("Folder") or plotFolder:IsA("Model")) then return end

        watchMonsterPromptPlot(plotFolder)
        task.delay(0.25, function()
            retryMonsterPromptSetupForPlot(plotFolder.Name)
        end)
    end)
end

local function setupProximityPrompts()
    log("Setting up monster proximity prompts...")
    local baseFolder = workspace:FindFirstChild("Base") or workspace:WaitForChild("Base", 10)
    if not baseFolder then
        logErr("Base folder not found for proximity prompts!")
        return
    end

    local bases = {}
    for _, child in ipairs(baseFolder:GetChildren()) do
        if child:IsA("Model") then
            table.insert(bases, child)
        end
    end

    -- First pass
    local failedBases = {}
    local successCount = 0

    for _, baseModel in ipairs(bases) do
        if setupMonsterPromptForBase(baseModel) then
            successCount = successCount + 1
        else
            table.insert(failedBases, baseModel)
        end
    end

    log(string.format("%d/%d monster prompts configured (first pass)", successCount, #bases))

    -- Stream-in Watcher: Watch for newly streamed-in / added models in workspace.Base folder
    baseFolder.ChildAdded:Connect(function(child)
        if child:IsA("Model") then
            task.spawn(function()
                setupMonsterPromptForBase(child)
            end)
        end
    end)

    -- Continuous self-healing loop: guarantees prompt configuration under high lag/streaming issues
    task.spawn(function()
        while true do
            task.wait(6)
            if not baseFolder.Parent then break end

            for _, child in ipairs(baseFolder:GetChildren()) do
                if child:IsA("Model") then
                    local plotId = child:GetAttribute("PlotId")
                    if plotId then
                        local spawnFolder = getBaseFishSpawn()
                        local plotFolder = spawnFolder and spawnFolder:FindFirstChild(plotId)
                        local monsterBox = plotFolder and plotFolder:FindFirstChild("AquariumMonsterProximity")
                        if monsterBox and monsterBox:IsA("BasePart") then
                            local existingPrompt = monsterBox:FindFirstChildOfClass("ProximityPrompt")
                            if not existingPrompt then
                                setupMonsterPromptForBase(child)
                            end
                        end
                    end
                end
            end
        end
    end)
end

-- REMOTE EVENT LISTENERS (legacy remotes not created in Knit-based architecture)
-- These will be replaced with Knit methods when UI is fully ported
-- For now, proximity prompts work independently without needing remotes

-- INITIALIZE
task.spawn(function()
    task.wait(1) -- Small wait for server to be ready
    setupProximityPrompts()
    setupMonsterPromptWatcher()
    setupShowcaseWatcher()
end)

-- Re-setup on character respawn (prompts may be lost)
player.CharacterAdded:Connect(function()
    task.delay(2, function()
        setupProximityPrompts()
    end)
end)

warn("[MONSTER AQUARIUM] Client fully initialized!")
end

function MonsterAquariumController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[MonsterAquariumController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function MonsterAquariumController:KnitStart()
    startUiBlock("MonsterAquariumLegacy", runMonsterAquariumLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[MONSTERAQUARIUMCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function MonsterAquariumController:Destroy() self._trove:Destroy() end
return MonsterAquariumController
