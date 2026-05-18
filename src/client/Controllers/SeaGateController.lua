-- SEAGATECONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local SeaGateController = Knit.CreateController({ Name = "SeaGateController", _trove = Janitor.new() })

local function runSeaGateLegacyUI()
--[[
    [FISHING VILLAGE] SEA GATE CLIENT
    Place in StarterPlayerScripts

    Khusus Fishing Village.
        Menampilkan tombol "Explore The Sea" saat player mendekati model "SeaGate".

    MEKANIK:
    - Deteksi proximity ke model "SeaGate" di workspace
    - Tombol muncul di kanan bawah layar (di atas hotbar)
    - Klik untuk teleport ke Place Sea
    - ImageButton transparent (BackgroundTransparency = 1) dengan text label
]]

-- PLACE GUARD
local _baseFolderCheck = workspace:FindFirstChild("Base")
if not _baseFolderCheck then
    -- Bukan Fishing Village, keluar
    return
end

-- SERVICES
local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

-- CONFIG

local SeaLobbyConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("SeaLobbyConfig"))
local SeaTeleportTransition = require(game.Players.LocalPlayer:WaitForChild("PlayerScripts"):WaitForChild("SeaTeleportTransition"))
local SEA_PLACE_ID = SeaLobbyConfig.PLACE_2_ID

-- Nama model SeaGate di Workspace
local SEA_GATE_MODEL_NAME = "SeaGate"

-- Jarak horizontal (XZ) agar tombol muncul - abaikan perbedaan Y (gate bisa di atas)
local PROXIMITY_DISTANCE = 60

-- Seberapa sering cek jarak (detik)
local CHECK_INTERVAL = 0.3

-- Debug logging interval (detik) - akan print posisi player & gate ke console
local DEBUG_LOG_INTERVAL = 5
local DEBUG_ENABLED = false -- Enable debug output
local __print = print
local __warn = warn

local function debugPrint(...)
    if DEBUG_ENABLED then
        __print(...)
    end
end

local function debugWarnInternal(...)
    if DEBUG_ENABLED then
        __warn(...)
    end
end

local print = debugPrint
local warn = debugWarnInternal

-- LOGGING
local function log(msg)
    print("[SEA GATE] ".. msg)
end

local function debugLog(msg)
    if DEBUG_ENABLED then
        log(msg)
    end
end

local function debugWarn(msg)
    if DEBUG_ENABLED then
        warn(msg)
    end
end

-- FIND SEA GATE (Recursive)
-- Cari SeaGate di seluruh workspace secara rekursif (support nested model)
local function findSeaGate()
    -- Coba langsung dulu (paling cepat)
    local found = workspace:FindFirstChild(SEA_GATE_MODEL_NAME, true) -- true = recursive
    if found then return found end

    -- Fallback: loop manual (jaga-jaga)
    for _, desc in ipairs(workspace:GetDescendants()) do
        if desc.Name == SEA_GATE_MODEL_NAME then
            return desc
        end
    end
    return nil
end

local seaGateModel = findSeaGate()

if seaGateModel then
    log("SeaGate ditemukan: ".. seaGateModel:GetFullName())
else
    warn("[SEA GATE] Model '".. SEA_GATE_MODEL_NAME .. "'TIDAK ditemukan di Workspace!")
    warn("[SEA GATE] Pastikan ada Model/Part bernama 'SeaGate'(case-sensitive) di workspace.")
end

-- Dapatkan posisi SeaGate
local function getSeaGatePosition()
    if not seaGateModel then
        -- Coba cari ulang (mungkin baru di-stream in)
        seaGateModel = findSeaGate()
        if seaGateModel then
            log("SeaGate ditemukan (retry): ".. seaGateModel:GetFullName())
        end
        if not seaGateModel then return nil end
    end

    -- Jika yang ditemukan Model (bukan Part langsung)
    if seaGateModel:IsA("Model") then
        -- Prioritas 1: PrimaryPart (set manual di Studio)
        if seaGateModel.PrimaryPart then
            return seaGateModel.PrimaryPart.Position
        end

        -- Prioritas 2: Cari Part bernama sama di dalam Model
        local innerPart = seaGateModel:FindFirstChild(SEA_GATE_MODEL_NAME)
        if innerPart and innerPart:IsA("BasePart") then
            return innerPart.Position
        end

        -- Prioritas 3: BasePart pertama apapun di dalam Model
        local anyPart = seaGateModel:FindFirstChildWhichIsA("BasePart", true)
        if anyPart then
            return anyPart.Position
        end

        -- Prioritas 4: GetPivot (fallback, mungkin tidak akurat tanpa PrimaryPart)
        local ok, pivot = pcall(function() return seaGateModel:GetPivot() end)
        if ok and pivot then
            return pivot.Position
        end

    -- Jika yang ditemukan langsung Part/Union
    elseif seaGateModel:IsA("BasePart") then
        return seaGateModel.Position
    end

    return nil
end

-- GUI SETUP

local screenGui = playerGui:WaitForChild("SeaGateGUI")
screenGui.Enabled = true
local buttonContainer = screenGui:WaitForChild("SeaGateButtonContainer")
local exploreBtn = buttonContainer:WaitForChild("ExploreSeaButton")
local bgFrame = buttonContainer:WaitForChild("BgFrame")
local bgStroke = bgFrame:WaitForChild("UIStroke")
local iconLabel = buttonContainer:WaitForChild("Icon")
local titleLabel = buttonContainer:WaitForChild("TitleLabel")
local subLabel = buttonContainer:WaitForChild("SubLabel")
local glowFrame = buttonContainer:WaitForChild("GlowFrame")

-- ANIMATIONS

-- Pulse glow animation loop
local function startPulseAnim()
    local pulseTween1 = TweenService:Create(glowFrame, TweenInfo.new(1.2, Enum.EasingStyle.Sine, Enum.EasingDirection.InOut, -1, true), {
        BackgroundTransparency = 0.65
    })
    pulseTween1:Play()
end

-- Hover effects
local function onHoverEnter()
    TweenService:Create(bgFrame, TweenInfo.new(0.2), {
        BackgroundTransparency = 0.15,
        BackgroundColor3 = Color3.fromRGB(15, 50, 100)
    }):Play()
    TweenService:Create(bgStroke, TweenInfo.new(0.2), {
        Color = Color3.fromRGB(140, 220, 255)
    }):Play()
    TweenService:Create(buttonContainer, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 272, 0, 74),
        Position = UDim2.new(1, -292, 1, -107)
    }):Play()
end

local function onHoverLeave()
    TweenService:Create(bgFrame, TweenInfo.new(0.2), {
        BackgroundTransparency = 0.35,
        BackgroundColor3 = Color3.fromRGB(10, 30, 60)
    }):Play()
    TweenService:Create(bgStroke, TweenInfo.new(0.2), {
        Color = Color3.fromRGB(80, 180, 255)
    }):Play()
    TweenService:Create(buttonContainer, TweenInfo.new(0.15, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {
        Size = UDim2.new(0, 260, 0, 70),
        Position = UDim2.new(1, -280, 1, -105)
    }):Play()
end

exploreBtn.MouseEnter:Connect(onHoverEnter)
exploreBtn.MouseLeave:Connect(onHoverLeave)

-- SHOW / HIDE BUTTON

local isVisible = false
local isTeleporting = false

local function showButton()
    if isVisible then return end
    isVisible = true
    buttonContainer.Visible = true

    -- Slide in dari kanan
    buttonContainer.Position = UDim2.new(1, 10, 1, -105)
    TweenService:Create(buttonContainer, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(1, -280, 1, -105)
    }):Play()

    startPulseAnim()
    log("Tombol 'Explore The Sea' muncul")
end

local function hideButton()
    if not isVisible then return end
    isVisible = false

    TweenService:Create(buttonContainer, TweenInfo.new(0.3, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Position = UDim2.new(1, 20, 1, -105)
    }):Play()

    task.delay(0.3, function()
        if not isVisible then
            buttonContainer.Visible = false
        end
    end)

    log("Tombol 'Explore The Sea' disembunyikan")
end

-- CLICK HANDLER

local function requestSeaLobbyTeleport()
    local remotesFolder = ReplicatedStorage:WaitForChild(SeaLobbyConfig.REMOTE_FOLDER, 3)
    local requestEvent = remotesFolder and remotesFolder:FindFirstChild(SeaLobbyConfig.REMOTE_REQUEST_SEA)
    if requestEvent and requestEvent:IsA("RemoteEvent") then
        requestEvent:FireServer()
        return true
    end

    return false
end

local function doTeleportToSea()
    if requestSeaLobbyTeleport() then
        task.delay(6, function()
            if player.Parent and game.PlaceId ~= SEA_PLACE_ID then
                isTeleporting = false
                subLabel.Text = "Click to explore the sea →"
                titleLabel.TextColor3 = Color3.fromRGB(200, 235, 255)
                onHoverLeave()
            end
        end)
        return
    end

    SeaTeleportTransition.Cancel()
    subLabel.Text = "⚠️ Sea Lobby not ready"
    warn("[SEA GATE] SeaLobbyRemotes not available, teleport cancelled.")
    task.delay(3, function()
        isTeleporting = false
        subLabel.Text = "Click to explore the sea →"
        titleLabel.TextColor3 = Color3.fromRGB(200, 235, 255)
        onHoverLeave()
    end)
end

exploreBtn.MouseButton1Click:Connect(function()
    if isTeleporting then return end
    isTeleporting = true
    SeaTeleportTransition.Begin()

    -- Visual feedback: flash biru
    TweenService:Create(bgFrame, TweenInfo.new(0.1), {
        BackgroundColor3 = Color3.fromRGB(50, 150, 255),
        BackgroundTransparency = 0
    }):Play()
    titleLabel.TextColor3 = Color3.fromRGB(255, 255, 255)

    if SEA_PLACE_ID == 0 then
        SeaTeleportTransition.Cancel()
        subLabel.Text = "⚠️ Place ID not set!"
        task.delay(2, function()
            isTeleporting = false
            subLabel.Text = "Click to explore the sea →"
            titleLabel.TextColor3 = Color3.fromRGB(200, 235, 255)
            onHoverLeave()
        end)
        return
    end

    task.spawn(function()
        -- STEP 1: Coba spawn boat player
        local boatRemotes  = ReplicatedStorage:FindFirstChild("BoatRemotes")
        local getBoatData  = boatRemotes and boatRemotes:FindFirstChild("GetBoatData")
        local spawnBoatEvt = boatRemotes and boatRemotes:FindFirstChild("SpawnBoat")

        local equippedBoat = nil
        local boatSpawned  = false

        if getBoatData and spawnBoatEvt then
            -- Ambil data boat yang sedang dipakai
            local ok, data = pcall(function() return getBoatData:InvokeServer() end)
            if ok and data then
                equippedBoat = data.EquippedBoat
            end

            if equippedBoat then
                subLabel.Text = "🚢 Spawning boat..."
                pcall(function() spawnBoatEvt:FireServer(equippedBoat) end)
                boatSpawned = true
                log("Spawning boat: " .. equippedBoat)
            end
        end

        -- STEP 2: Tunggu 2 detik agar boat muncul di workspace
        if boatSpawned then
            task.wait(2)

            -- STEP 3: Temukan boat dan teleport player ke atasnya
            subLabel.Text = "🚢 Boarding boat..."

            local boatsFolder = workspace:FindFirstChild("Boats")
            local boatModel   = boatsFolder and boatsFolder:FindFirstChild(player.Name .. "_Boat")

            if boatModel then
                -- Cari Part bernama "Boat" di dalam model (bisa nested)
                local boatPart = boatModel:FindFirstChild("Boat", true)

                if boatPart and boatPart:IsA("BasePart") then
                    local char = player.Character
                    local hrp  = char and char:FindFirstChild("HumanoidRootPart")
                    if hrp then
                        -- Teleport player ke ATAS part "Boat" + 15 studs drop dari atas
                        -- CFrame dengan arah yang sama dengan boat (agar menghadap sama)
                        local boatCF = boatPart.CFrame
                        hrp.CFrame = boatCF + Vector3.new(0, 15, 0)
                        log("Player di-teleport ke atas Boat part: " .. boatPart:GetFullName())
                        task.wait(0.3) -- Beri waktu fisik settle
                    else
                        log("HumanoidRootPart tidak ditemukan, skip teleport ke boat")
                    end
                else
                    log("Part 'Boat' tidak ditemukan di model: " .. boatModel.Name)
                end
            else
                log("Boat model tidak ditemukan di workspace.Boats - langsung teleport")
            end
        else
            -- Tidak ada boat, langsung teleport tanpa boat
            subLabel.Text = "🌀 Traveling to the Sea..."
            log("Tidak ada boat, langsung teleport.")
            task.wait(0.3)
        end

        -- STEP 4: Teleport ke place Sea
        subLabel.Text = "🌊 Crossing to the Sea..."
        task.wait(0.2)
        doTeleportToSea()
    end)
end)

-- PROXIMITY CHECK LOOP

task.spawn(function()
    local lastDebugLog = 0
    while true do
        task.wait(CHECK_INTERVAL)

        local gatePos = getSeaGatePosition()
        if not gatePos then
            if isVisible then hideButton() end
            local now = tick()
            if now - lastDebugLog >= DEBUG_LOG_INTERVAL then
                lastDebugLog = now
                debugWarn("[SEA GATE DEBUG] Gate not found in workspace. Check model name 'SeaGate'.")
            end
            continue
        end

        local char = player.Character
        if not char then
            if isVisible then hideButton() end
            continue
        end

        local hrp = char:FindFirstChild("HumanoidRootPart")
        if not hrp then
            if isVisible then hideButton() end
            continue
        end

        -- Hitung jarak HORIZONTAL saja (abaikan Y) agar gate yang tinggi tetap terdeteksi
        local hrpFlat  = Vector3.new(hrp.Position.X, 0, hrp.Position.Z)
        local gateFlat = Vector3.new(gatePos.X, 0, gatePos.Z)
        local dist = (hrpFlat - gateFlat).Magnitude

        -- Debug: print jarak setiap 5 detik
        local now = tick()
        if now - lastDebugLog >= DEBUG_LOG_INTERVAL then
            lastDebugLog = now
            debugLog(string.format("📏 DEBUG | Jarak XZ ke SeaGate: %.1f studs (threshold: %d) | Gate pos: %.0f, %.0f, %.0f",
                dist, PROXIMITY_DISTANCE, gatePos.X, gatePos.Y, gatePos.Z))
        end

        if dist <= PROXIMITY_DISTANCE then
            showButton()
        else
            hideButton()
        end
    end
end)

log("SeaGate Client loaded - deteksi model '" .. SEA_GATE_MODEL_NAME .. "', jarak: " .. PROXIMITY_DISTANCE .. " studs")
end

function SeaGateController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[SeaGateController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function SeaGateController:KnitStart()
    startUiBlock("SeaGateLegacy", runSeaGateLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[SEAGATECONTROLLER] Started (UI duplicated from legacy)")
    end
end

function SeaGateController:Destroy() self._trove:Destroy() end
return SeaGateController
