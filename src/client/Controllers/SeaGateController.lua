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

-- GUI SETUP FROM HUD
local hudGui = playerGui:WaitForChild("HUD", 15)
local bottomFrame = hudGui and hudGui:WaitForChild("Bottom", 5)
local exploreFrame = nil
if bottomFrame then
    exploreFrame = bottomFrame:FindFirstChild("explore the sea button") or bottomFrame:FindFirstChild("ExploreTheSeaButton") or bottomFrame:FindFirstChild("Explore the sea button")
end

if not exploreFrame then
    warn("[SEA GATE] Frame 'explore the sea button' not found inside HUD.Bottom!")
end

local exploreBtn = exploreFrame and exploreFrame:FindFirstChildOfClass("TextButton")
if exploreFrame then
    exploreFrame.Visible = false
end

-- SHOW / HIDE BUTTON

local isVisible = false

local function showButton()
    if isVisible then return end
    isVisible = true
    if exploreFrame then
        exploreFrame.Visible = true
    end
    log("Tombol 'Explore The Sea' muncul")
end

local function hideButton()
    if not isVisible then return end
    isVisible = false
    if exploreFrame then
        exploreFrame.Visible = false
    end
    log("Tombol 'Explore The Sea' disembunyikan")
end

-- CLICK HANDLER
if exploreBtn then
    exploreBtn.MouseButton1Click:Connect(function()
        local SeaLobbyController = Knit.GetController("SeaLobbyController")
        if SeaLobbyController then
            SeaLobbyController:Open()
        else
            warn("[SEA GATE] SeaLobbyController not found!")
        end
    end)
end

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
