-- BOSSFISHEVENTCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local BossFishEventController = Knit.CreateController({ Name = "BossFishEventController", _trove = Janitor.new() })

local function runBossFishEventLegacyUI()
--[[
    BOSS FISH EVENT CLIENT V2
    "Fish Monster" co-op event client
    Place in StarterPlayerScripts

    FITUR:
    - Announcement banner + global VFX marker
    - Ripple effect di air (monster belum kelihatan)
    - Tombol "Fish Monster" muncul saat player dalam radius
    - Ready countdown overlay
    - Synchronized cast animation (kail lempar ke tengah)
    - Waiting bite suspense UI
    - Pull/Tap UI (10-15 detik, decay berat, progress bar boss HP)
    - Monster 3D muncul dari air saat 50% progress
    - Random attack animation + camera shake
    - Rage mode overlay merah
    - Success / Failed result screen
    - Proximity-based VFX fade (semakin dekat semakin transparan)
]]

-- SERVICES
local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local RunService        = game:GetService("RunService")
local UserInputService  = game:GetService("UserInputService")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local Workspace         = game:GetService("Workspace")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera    = Workspace.CurrentCamera

local DEBUG_ENABLED = false -- Enable debug output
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

-- MODULES
local Modules        = ReplicatedStorage:WaitForChild("Modules")
local BossFishConfig = require(Modules:WaitForChild("BossFishConfig"))
local Theme          = BossFishConfig.UITheme

-- REMOTES
local BossEventComm = ReplicatedStorage:WaitForChild("BossEventComm", 20)
if not BossEventComm then
    warn("[BOSS EVENT CLIENT] BossEventComm not found, aborting.")
    return
end

local EventAnnounce         = BossEventComm:WaitForChild("BossEventAnnounce")
local EventReadyUpdate      = BossEventComm:WaitForChild("BossEventReadyUpdate")
local EventCastSync         = BossEventComm:WaitForChild("BossEventCastSync")
local EventBiteAlert        = BossEventComm:WaitForChild("BossEventBiteAlert")
local EventStart            = BossEventComm:WaitForChild("BossEventStart")
local EventProgressUpdate   = BossEventComm:WaitForChild("BossEventProgressUpdate")
local EventRageMode         = BossEventComm:WaitForChild("BossEventRageMode")
local EventMonsterAppear    = BossEventComm:WaitForChild("BossEventMonsterAppear")
local EventEnd              = BossEventComm:WaitForChild("BossEventEnd")
local EventFishMonsterReady = BossEventComm:WaitForChild("BossEventFishMonsterReady", 5)
local EventQuitParticipate  = BossEventComm:WaitForChild("BossEventQuitParticipate", 5)
local EventPlayerTap        = BossEventComm:WaitForChild("BossEventPlayerTap", 5)
local EventDebugTrigger     = BossEventComm:WaitForChild("BossEventDebugTrigger", 5)

-- CLIENT STATE
local isEventActive     = false
local isPulling         = false
local isRaging          = false
local isParticipant     = false -- apakah player ikut event ini
local currentBossData   = nil
local eventPosition     = Vector3.new(0, 0, 0)
local bossMaxHP         = 1
local bossMaxPullTime   = 30 -- Disimpan saat EventStart, dipakai untuk hitung timer bar
local lastTapTime       = 0

-- VFX
local markerParts       = {}
local rippleParts       = {}
local vfxUpdaterConn    = nil
local rippleUpdaterConn = nil

-- Monster 3D
local monsterModel      = nil
local monsterRoot       = nil
local monsterAnimator   = nil
local attackAnimConn    = nil
local idleMoveConn      = nil
local bossVfxClone      = nil -- Clone VFX dari workspace.Boss per monster

-- Camera shake
local shakeIntensity    = 0
local shakeDuration     = 0
local shakeEndTime      = 0
local originalCamCFrame = nil
local cameraShakeConn   = nil
local tapInputConn      = nil

-- UI references
local screenGui         = nil
local fishMonsterButton = nil
local readyPanel        = nil
local pullFrame         = nil
local progressFill      = nil
local timerLabel        = nil
local timerFill         = nil
local playerCountLabel  = nil
local bossNameLabel     = nil
local rageOverlay       = nil
local tapButton         = nil

-- UI HELPERS
local function uiCorner(parent, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = r or UDim.new(0, 12)
    c.Parent = parent
    return c
end

local function uiStroke(parent, color, thickness)
    local s = Instance.new("UIStroke")
    -- Gunakan warna gelap subtle by default, bukan warna boss/putih terang
    s.Color = color or Color3.fromRGB(50, 50, 60)
    s.Thickness = thickness or 1
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Transparency = color and 0 or 0.4 -- Subtle jika default, solid jika eksplisit
    s.Parent = parent
    return s
end

local function uiLabel(parent, props)
    local lbl = Instance.new("TextLabel")
    lbl.BackgroundTransparency = 1
    lbl.TextColor3 = Theme.TextColor
    lbl.Font = Theme.Font
    lbl.TextScaled = true
    for k, v in pairs(props or {}) do lbl[k] = v end
    lbl.Parent = parent
    return lbl
end

local function makeFrame(parent, props)
    local f = Instance.new("Frame")
    f.BackgroundColor3 = Theme.BackgroundColor
    f.BackgroundTransparency = Theme.BackgroundTransparency
    f.BorderSizePixel = 0
    for k, v in pairs(props or {}) do f[k] = v end
    f.Parent = parent
    return f
end

-- CAMERA SHAKE
local function startCameraShake(intensity, duration)
    shakeIntensity = intensity
    shakeDuration  = duration
    shakeEndTime   = tick() + duration

    if cameraShakeConn then cameraShakeConn:Disconnect() end
    cameraShakeConn = RunService.RenderStepped:Connect(function()
        if tick() >= shakeEndTime then
            cameraShakeConn:Disconnect()
            cameraShakeConn = nil
            shakeIntensity = 0
            return
        end
        local remaining = shakeEndTime - tick()
        local t = remaining / shakeDuration
        local i = shakeIntensity * t
        local offset = CFrame.new(
            (math.random() * 2 - 1) * i,
            (math.random() * 2 - 1) * i,
            0
        ) * CFrame.Angles(
            math.rad((math.random() * 2 - 1) * i * 1.5),
            math.rad((math.random() * 2 - 1) * i * 1.5),
            0
        )
        camera.CFrame = camera.CFrame * offset
    end)
end

-- VFX: RIPPLE EFFECT (before monster appears)
local function createRippleVFX(position, color)
    -- Remove old ripple parts
    for _, p in ipairs(rippleParts) do
        if p and p.Parent then p:Destroy() end
    end
    rippleParts = {}
    if rippleUpdaterConn then
        rippleUpdaterConn:Disconnect()
        rippleUpdaterConn = nil
    end

    local markerSettings = BossFishConfig.MarkerSettings
    local rippleCount    = markerSettings.RippleCount or 3
    local maxR           = markerSettings.RippleMaxRadius or 25
    local minR           = markerSettings.RippleMinRadius or 8

    local rippleFolder = Instance.new("Folder")
    rippleFolder.Name  = "BossRippleVFX"
    rippleFolder.Parent = Workspace

    -- Create ring cylinders at different radii
    local rings = {}
    for i = 1, rippleCount do
        local radius = minR + ((maxR - minR) / rippleCount) * (i - 1)
        local segments = 24
        for s = 1, segments do
            local angle    = (s / segments) * math.pi * 2
            local nextAngle = ((s + 1) / segments) * math.pi * 2
            local midAngle = (angle + nextAngle) / 2
            local segLen   = radius * 2 * math.sin(math.pi / segments)

            local part = Instance.new("Part")
            part.Name         = "Ripple"
            part.Size         = Vector3.new(segLen + 0.1, 0.15, 0.8)
            part.Anchored     = true
            part.CanCollide   = false
            part.CanQuery     = false
            part.CanTouch     = false
            part.Material     = Enum.Material.Neon
            part.Color        = color
            part.Transparency = 0.5
            part.CastShadow   = false
            part.Position     = Vector3.new(
                position.X + math.cos(midAngle) * radius,
                position.Y + 0.1,
                position.Z + math.sin(midAngle) * radius
            )
            part.Orientation = Vector3.new(0, -math.deg(midAngle) + 90, 0)
            part.Parent = rippleFolder
            table.insert(rippleParts, part)
        end
        table.insert(rings, { baseRadius = radius, phase = (i / rippleCount) * math.pi * 2 })
    end

    -- Water splash particle at center
    local splashPart = Instance.new("Part")
    splashPart.Name        = "RippleSplash"
    splashPart.Size        = Vector3.new(4, 4, 4)
    splashPart.Position    = position + Vector3.new(0, 0.5, 0)
    splashPart.Anchored    = true
    splashPart.CanCollide  = false
    splashPart.Transparency = 1
    splashPart.Parent      = rippleFolder
    table.insert(rippleParts, splashPart)

    local splash = Instance.new("ParticleEmitter")
    splash.Color   = ColorSequence.new({ ColorSequenceKeypoint.new(0, color), ColorSequenceKeypoint.new(1, Color3.fromRGB(200, 230, 255)) })
    splash.Size    = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.3), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 0) })
    splash.Lifetime = NumberRange.new(1, 2)
    splash.Rate    = 15
    splash.Speed   = NumberRange.new(2, 6)
    splash.SpreadAngle = Vector2.new(60, 360)
    splash.LightEmission = 0.8
    splash.Parent  = splashPart

    -- Animate ripple expand/contract
    local t = 0
    local expandSpeed = markerSettings.RippleExpandSpeed or 2
    rippleUpdaterConn = RunService.RenderStepped:Connect(function(dt)
        if not rippleFolder.Parent then return end
        t = t + dt * expandSpeed

        -- Proximity fade for ripples
        local fadeMult = 0
        local char = player.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - position).Magnitude
                if dist < 15 then
                    fadeMult = 0.95
                elseif dist < 60 then
                    fadeMult = 0.95 * (1 - (dist - 15) / 45)
                end
            end
        end

        local pulse = (math.sin(t) + 1) / 2
        for _, part in ipairs(rippleParts) do
            if part and part.Parent and part.Name == "Ripple" then
                part.Transparency = 0.3 + 0.5 * pulse + (1 - 0.3 - 0.5 * pulse) * fadeMult
            end
        end
    end)
end

local function destroyRippleVFX()
    if rippleUpdaterConn then rippleUpdaterConn:Disconnect(); rippleUpdaterConn = nil end
    for _, p in ipairs(rippleParts) do
        if p and p.Parent then
            TweenService:Create(p, TweenInfo.new(1, Enum.EasingStyle.Quad), { Transparency = 1 }):Play()
        end
    end
    task.delay(1.2, function()
        for _, p in ipairs(rippleParts) do
            if p and p.Parent then p:Destroy() end
        end
        rippleParts = {}
        local rf = Workspace:FindFirstChild("BossRippleVFX")
        if rf then rf:Destroy() end
    end)
end

-- VFX: GLOW MARKERS (sphere, pillar, rings)
local function cleanupMarkers()
    if vfxUpdaterConn then vfxUpdaterConn:Disconnect(); vfxUpdaterConn = nil end
    for _, part in ipairs(markerParts) do
        if part and part.Parent then part:Destroy() end
    end
    markerParts = {}
    local mf = Workspace:FindFirstChild("BossEventMarker")
    if mf then mf:Destroy() end
end

local function createEventMarkers(position, color)
    cleanupMarkers()

    local markerSettings = BossFishConfig.MarkerSettings
    local markerModel    = Instance.new("Folder")
    markerModel.Name     = "BossEventMarker"
    markerModel.Parent   = Workspace

    -- 1. GLOWING SPHERE
    local sphere = Instance.new("Part")
    sphere.Name         = "BossEventSphere"
    sphere.Shape        = Enum.PartType.Ball
    sphere.Size         = Vector3.new(markerSettings.SphereRadius * 2, markerSettings.SphereRadius * 2, markerSettings.SphereRadius * 2)
    sphere.Position     = position + Vector3.new(0, markerSettings.SphereRadius + 2, 0)
    sphere.Anchored     = true
    sphere.CanCollide   = false
    sphere.CanQuery     = false
    sphere.CanTouch     = false
    sphere.Material     = Enum.Material.Neon
    sphere.Color        = color
    sphere.Transparency = 0.35
    sphere.CastShadow   = false
    sphere.Parent       = markerModel
    table.insert(markerParts, sphere)

    local sphereLight = Instance.new("PointLight")
    sphereLight.Color      = color
    sphereLight.Brightness = 3
    sphereLight.Range      = 80
    sphereLight.Parent     = sphere

    local sphereParticles = Instance.new("ParticleEmitter")
    sphereParticles.Color    = ColorSequence.new(color)
    sphereParticles.Size     = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.5), NumberSequenceKeypoint.new(0.5, 1.2), NumberSequenceKeypoint.new(1, 0) })
    sphereParticles.Lifetime = NumberRange.new(1, 2.5)
    sphereParticles.Rate     = markerSettings.ParticleRate
    sphereParticles.Speed    = NumberRange.new(2, 5)
    sphereParticles.SpreadAngle = Vector2.new(360, 360)
    sphereParticles.LightEmission = 1
    sphereParticles.LightInfluence = 0
    sphereParticles.Parent   = sphere

    -- 2. LIGHT PILLAR
    local pillar = Instance.new("Part")
    pillar.Name         = "BossEventPillar"
    pillar.Size         = Vector3.new(3, markerSettings.PillarHeight, 3)
    pillar.Position     = position + Vector3.new(0, markerSettings.PillarHeight / 2, 0)
    pillar.Anchored     = true
    pillar.CanCollide   = false
    pillar.CanQuery     = false
    pillar.CanTouch     = false
    pillar.Material     = Enum.Material.Neon
    pillar.Color        = color
    pillar.Transparency = 0.6
    pillar.CastShadow   = false
    pillar.Parent       = markerModel
    table.insert(markerParts, pillar)

    local topLight = Instance.new("PointLight")
    topLight.Color      = color
    topLight.Brightness = 2
    topLight.Range      = 60
    topLight.Parent     = pillar

    -- 3. OUTER GROUND RING
    local ringRadius   = BossFishConfig.EventRadius
    local ringSegments = 32
    for i = 1, ringSegments do
        local midAngle  = ((i + 0.5) / ringSegments) * math.pi * 2
        local segLength = ringRadius * 2 * math.sin(math.pi / ringSegments)
        local rp = Instance.new("Part")
        rp.Name        = "RingSegment"
        rp.Size        = Vector3.new(segLength + 0.2, 0.3, 1.5)
        rp.Position    = position + Vector3.new(math.cos(midAngle) * ringRadius, 0.2, math.sin(midAngle) * ringRadius)
        rp.Orientation = Vector3.new(0, -math.deg(midAngle) + 90, 0)
        rp.Anchored    = true
        rp.CanCollide  = false
        rp.CanQuery    = false
        rp.CanTouch    = false
        rp.Material    = Enum.Material.Neon
        rp.Color       = color
        rp.Transparency = 0.4
        rp.CastShadow  = false
        rp.Parent      = markerModel
        table.insert(markerParts, rp)
    end

    -- 4. INNER RING
    local innerRadius = 12
    for i = 1, 20 do
        local midAngle  = ((i + 0.5) / 20) * math.pi * 2
        local segLength = innerRadius * 2 * math.sin(math.pi / 20)
        local ip = Instance.new("Part")
        ip.Name        = "InnerRingSegment"
        ip.Size        = Vector3.new(segLength + 0.1, 0.4, 1)
        ip.Position    = position + Vector3.new(math.cos(midAngle) * innerRadius, 0.3, math.sin(midAngle) * innerRadius)
        ip.Orientation = Vector3.new(0, -math.deg(midAngle) + 90, 0)
        ip.Anchored    = true
        ip.CanCollide  = false
        ip.CanQuery    = false
        ip.CanTouch    = false
        ip.Material    = Enum.Material.Neon
        ip.Color       = color
        ip.Transparency = 0.2
        ip.CastShadow  = false
        ip.Parent      = markerModel
        table.insert(markerParts, ip)
    end

    -- 5. SPARKLE PARTICLES
    local sparkHost = Instance.new("Part")
    sparkHost.Size       = Vector3.new(20, 20, 20)
    sparkHost.Position   = position + Vector3.new(0, 10, 0)
    sparkHost.Anchored   = true
    sparkHost.CanCollide = false
    sparkHost.Transparency = 1
    sparkHost.Parent     = markerModel

    local sparkles = Instance.new("ParticleEmitter")
    sparkles.Color   = ColorSequence.new({ ColorSequenceKeypoint.new(0, color), ColorSequenceKeypoint.new(0.5, Color3.new(1,1,1)), ColorSequenceKeypoint.new(1, color) })
    sparkles.Size    = NumberSequence.new({ NumberSequenceKeypoint.new(0, 0.2), NumberSequenceKeypoint.new(0.5, 0.8), NumberSequenceKeypoint.new(1, 0) })
    sparkles.Lifetime = NumberRange.new(2, 4)
    sparkles.Rate    = 25
    sparkles.Speed   = NumberRange.new(1, 3)
    sparkles.SpreadAngle = Vector2.new(360, 360)
    sparkles.LightEmission = 1
    sparkles.Rotation = NumberRange.new(0, 360)
    sparkles.RotSpeed = NumberRange.new(-50, 50)
    sparkles.Parent  = sparkHost

    -- 6. ANIMATION + PROXIMITY FADE LOOP
    local staticParts = {}
    for _, seg in ipairs(markerModel:GetChildren()) do
        if seg.Name == "RingSegment"      then table.insert(staticParts, {part = seg, base = 0.4}) end
        if seg.Name == "InnerRingSegment" then table.insert(staticParts, {part = seg, base = 0.2}) end
    end

    local t = 0
    local minFade, maxFade = 15, 60

    vfxUpdaterConn = RunService.RenderStepped:Connect(function(dt)
        if not markerModel.Parent then return end
        t = t + dt

        local fadeMult = 0
        local char = player.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - position).Magnitude
                if dist < minFade then
                    fadeMult = 0.95
                elseif dist < maxFade then
                    fadeMult = 0.95 * (1 - (dist - minFade) / (maxFade - minFade))
                end
            end
        end

        local function gt(base)
            return math.clamp(base + (1 - base) * fadeMult, 0, 0.98)
        end

        local pI  = markerSettings.PulseSpeed or 1
        local pA  = (math.sin(t * (math.pi / pI)) + 1) / 2
        local sS  = (markerSettings.SphereRadius * 2) + (markerSettings.SphereRadius * 0.6 * pA)
        if sphere and sphere.Parent then
            sphere.Size = Vector3.new(sS, sS, sS)
            sphere.Transparency = gt(0.35 - 0.2 * pA)
        end

        local pilA = (math.sin(t * math.pi) + 1) / 2
        local pSz  = 2.5 + 1.5 * pilA
        if pillar and pillar.Parent then
            pillar.Size = Vector3.new(pSz, markerSettings.PillarHeight, pSz)
            pillar.Transparency = gt(0.7 - 0.3 * pilA)
        end

        for _, pd in ipairs(staticParts) do
            if pd.part and pd.part.Parent then
                pd.part.Transparency = gt(pd.base)
            end
        end

        local lM = 1 - fadeMult * 0.9
        if sphereLight and sphereLight.Parent then sphereLight.Brightness = 3 * lM end
        if topLight    and topLight.Parent    then topLight.Brightness    = 2 * lM end
    end)

    print("[BOSS EVENT CLIENT] VFX markers created")
end

-- MONSTER 3D MODEL SYSTEM
local function destroyMonsterModel()
    if attackAnimConn then attackAnimConn:Disconnect(); attackAnimConn = nil end
    if idleMoveConn then idleMoveConn:Disconnect(); idleMoveConn = nil end
    -- Destroy VFX clone
    if bossVfxClone and bossVfxClone.Parent then
        bossVfxClone:Destroy()
        bossVfxClone = nil
    end
    if monsterModel and monsterModel.Parent then
        TweenService:Create(
            monsterModel:FindFirstChildOfClass("Model") or monsterModel,
            TweenInfo.new(1.5, Enum.EasingStyle.Quad, Enum.EasingDirection.In),
            {}
        )
        task.delay(1.5, function()
            if monsterModel and monsterModel.Parent then
                monsterModel:Destroy()
            end
            monsterModel, monsterRoot, monsterAnimator = nil, nil, nil
            _G.CurrentBossModel = nil
        end)
    else
        _G.CurrentBossModel = nil
    end
end

local function spawnMonster3D(data)
    destroyMonsterModel()

    local position = Vector3.new(data.EventPosition[1], data.EventPosition[2], data.EventPosition[3])
    local offset   = Vector3.new(data.ModelOffset[1], data.ModelOffset[2], data.ModelOffset[3])

    -- Search model folder (First priority: ActiveSpawns.Fish_Monster, fallback: ReplicatedStorage folders)
    local fishMonsterFolder = (ReplicatedStorage:FindFirstChild("ActiveSpawns") and ReplicatedStorage.ActiveSpawns:FindFirstChild("Fish_Monster"))
                           or ReplicatedStorage:FindFirstChild("Fish_Monster")
                           or ReplicatedStorage:FindFirstChild("FishModels")
    if not fishMonsterFolder then
        warn("[BOSS EVENT] Fish_Monster folder not found in ReplicatedStorage! Check folder name.")
        return
    end
    print("[BOSS EVENT] Monster folder found: ".. fishMonsterFolder.Name)

    -- Search model (try exact, then case-insensitive)
    local templateModel = fishMonsterFolder:FindFirstChild(data.ModelFolder)
    if not templateModel then
        -- Case-insensitive fallback
        local searchLower = data.ModelFolder:lower()
        for _, child in ipairs(fishMonsterFolder:GetChildren()) do
            if child.Name:lower() == searchLower then
                templateModel = child
                break
            end
        end
    end
    if not templateModel then
        warn("[BOSS EVENT] Model not found: '".. tostring(data.ModelFolder) .. "'in ".. fishMonsterFolder.Name)
        -- Debug: print first 15 available child names
        local names = {}
        for i, child in ipairs(fishMonsterFolder:GetChildren()) do
            if i <= 15 then table.insert(names, child.Name) end
        end
        warn("Available (first 15): " .. table.concat(names, ", "))
        return
    end
    print("[BOSS EVENT] Monster model found: ".. templateModel.Name)

    -- Clone and position
    monsterModel = templateModel:Clone()
    _G.CurrentBossModel = monsterModel
    -- Scale
    local scale = data.ModelScale or 1.0
    for _, desc in ipairs(monsterModel:GetDescendants()) do
        if desc:IsA("BasePart") then
            desc.Size = desc.Size * scale
        end
    end

    -- Find primary part
    monsterRoot = monsterModel.PrimaryPart or monsterModel:FindFirstChildOfClass("BasePart")
    if not monsterRoot then
        warn("[BOSS EVENT] Monster model has no PrimaryPart: ".. data.ModelFolder)
        monsterModel:Destroy()
        monsterModel = nil
        return
    end

    -- Start below water, then rise up (30 studs deep initially)
    local startPos = position + offset - Vector3.new(0, 30, 0)
    local finalPos = position + offset + Vector3.new(0, 2, 0)

    if monsterModel.PrimaryPart then
        monsterModel:SetPrimaryPartCFrame(CFrame.new(startPos))
    else
        monsterRoot.CFrame = CFrame.new(startPos)
    end

    for _, part in ipairs(monsterModel:GetDescendants()) do
        if part:IsA("BasePart") then
            part.Anchored = true
            part.CanCollide = false
        end
    end

    monsterModel.Parent = Workspace

    -- SPAWN VFX DARI workspace.Boss DI POSISI WATER LEVEL
    if bossVfxClone and bossVfxClone.Parent then
        bossVfxClone:Destroy()
        bossVfxClone = nil
    end
    local vfxName = data.VfxName or ""
    if vfxName ~= "" then
        local bossFolder = Workspace:FindFirstChild("Boss")
        if bossFolder then
            local vfxTemplate = bossFolder:FindFirstChild(vfxName)
            if vfxTemplate then
                bossVfxClone = vfxTemplate:Clone()
                -- Posisi VFX: setara water level (Y = EventPosition.Y) + 2 studs di atasnya
                local vfxPos = Vector3.new(position.X, position.Y + 2, position.Z)
                bossVfxClone:PivotTo(CFrame.new(vfxPos))
                bossVfxClone.Parent = Workspace
                print("[BOSS EVENT] VFX '".. vfxName .. "'spawned at water level + 2")
            else
                warn("[BOSS EVENT] VFX tidak ditemukan di workspace.Boss: ".. vfxName)
            end
        else
            warn("[BOSS EVENT] workspace.Boss folder tidak ditemukan")
        end
    end

    -- Setup animator for looping animation
    monsterAnimator = monsterModel:FindFirstChildOfClass("AnimationController")
    if not monsterAnimator then
        local ctrl = Instance.new("AnimationController")
        ctrl.Parent = monsterModel
        monsterAnimator = ctrl
    end

    local animations = data.Animations or {}
    local loopedTrack = nil

    -- PRELOAD DI AWAL
    if #animations > 0 then
        local firstAnim = animations[1]
        if firstAnim and firstAnim.Id and firstAnim.Id ~= "" then
            local anim = Instance.new("Animation")
            anim.AnimationId = firstAnim.Id
            pcall(function()
                loopedTrack = monsterAnimator:LoadAnimation(anim)
                loopedTrack.Looped = true -- Set Looping On
            end)
        end
    end

    -- AUTO PLAY LOOP ANIMATION SAAT MUNCUL DARI BAWAH
    if loopedTrack then
        loopedTrack:Play()
        print("[BOSS EVENT CLIENT] Playing loop animation while rising!")
    end

    -- Animate rising from water
    local riseTime = 2.0
    local t0 = tick()
    local riseConn
    riseConn = RunService.RenderStepped:Connect(function(dt)
        local elapsed = tick() - t0
        local alpha   = math.clamp(elapsed / riseTime, 0, 1)
        local easedA  = 1 - (1 - alpha) ^ 3 -- ease out cubic
        local curY    = startPos.Y + (finalPos.Y - startPos.Y) * easedA
        if monsterModel and monsterModel.Parent then
            if monsterModel.PrimaryPart then
                monsterModel:SetPrimaryPartCFrame(CFrame.new(Vector3.new(finalPos.X, curY, finalPos.Z)))
            else
                monsterRoot.CFrame = CFrame.new(Vector3.new(finalPos.X, curY, finalPos.Z))
            end
        end
        if alpha >= 1 then
            riseConn:Disconnect()
            startCameraShake(0.6, 1.5)
            
            -- MULLAI IDLE MOVEMENT
            local startIdleTime = tick()
            local baseCFrame = nil
            if monsterModel and monsterModel.PrimaryPart then
                baseCFrame = monsterModel.PrimaryPart.CFrame
            elseif monsterRoot then
                baseCFrame = monsterRoot.CFrame
            end
            
            local lastTargetSwitchTime = 0
            local currentTargetHRP = nil
            local smoothedLookVector = baseCFrame and baseCFrame.LookVector or Vector3.new(0, 0, -1)
            
            if baseCFrame then
                if idleMoveConn then idleMoveConn:Disconnect() end
                idleMoveConn = RunService.RenderStepped:Connect(function(dt)
                    if not monsterModel or not monsterModel.Parent then
                        if idleMoveConn then idleMoveConn:Disconnect() end
                        return
                    end
                    
                    local elapsed = tick() - startIdleTime
                    local now = tick()
                    
                    -- Cek pemain terdekat setiap 3 detik untuk di "tengok" (Look-At)
                    if now - lastTargetSwitchTime > 3 then
                        lastTargetSwitchTime = now
                        local possibleTargets = {}
                        local Players = game:GetService("Players")
                        for _, p in ipairs(Players:GetPlayers()) do
                            local char = p.Character
                            if char and char:FindFirstChild("HumanoidRootPart") then
                                local hrp = char.HumanoidRootPart
                                local dist = (hrp.Position - baseCFrame.Position).Magnitude
                                if dist < (BossFishConfig.EventRadius + 20) then
                                    table.insert(possibleTargets, hrp)
                                end
                            end
                        end
                        if #possibleTargets > 0 then
                            -- Randomly pick a player
                            currentTargetHRP = possibleTargets[math.random(1, #possibleTargets)]
                        end
                    end
                    
                    local targetLookVector = smoothedLookVector
                    if currentTargetHRP then
                        local flatTarget = Vector3.new(currentTargetHRP.Position.X, baseCFrame.Position.Y, currentTargetHRP.Position.Z)
                        if (flatTarget - baseCFrame.Position).Magnitude > 0.1 then
                            targetLookVector = (flatTarget - baseCFrame.Position).Unit
                        end
                    end
                    
                    -- Smooth lerp (putar kepala) menuju pemain tersebut
                    smoothedLookVector = smoothedLookVector:Lerp(targetLookVector, dt * 1.5).Unit
                    local dynamicBaseCFrame = CFrame.lookAt(baseCFrame.Position, baseCFrame.Position + smoothedLookVector)
                    
                    -- Pergerakan lebih jauh (26 stud) seperti permintaan
                    local offsetX = math.sin(elapsed * 0.4) * 26
                    local offsetZ = math.cos(elapsed * 0.35) * 26
                    
                    local rotX = math.sin(elapsed * 0.2) * 0.10 -- Pitch (Nunduk/dangak)
                    local rotY = math.cos(elapsed * 0.25) * 0.15 -- Tambahan sway kanan kiri natural
                    local rotZ = math.cos(elapsed * 0.4) * 0.08 -- Roll (Miring saat berenang)
                    
                    local targetCFrame = dynamicBaseCFrame * CFrame.new(offsetX, 0, offsetZ) * CFrame.Angles(rotX, rotY, rotZ)
                    
                    if monsterModel.PrimaryPart then
                        monsterModel:SetPrimaryPartCFrame(targetCFrame)
                    else
                        monsterRoot.CFrame = targetCFrame
                    end
                end)
            end
        end
    end)

    print("[BOSS EVENT CLIENT] Monster model spawned: ".. data.ModelFolder)
end

-- CLEANUP ALL
local function fullCleanup()
    isEventActive   = false
    isPulling       = false
    isRaging        = false
    isParticipant   = false
    currentBossData = nil
    lastTapTime     = 0
    bossMaxHP       = 1

    cleanupMarkers()
    destroyRippleVFX()
    destroyMonsterModel()

    -- Ensure BossPulling visual state is off in case of sudden cleanup
    if _G.ForceBossPulling then
        _G.ForceBossPulling(false)
    end

    if screenGui then screenGui:Destroy(); screenGui = nil end
    if cameraShakeConn then cameraShakeConn:Disconnect(); cameraShakeConn = nil end
    if tapInputConn then tapInputConn:Disconnect(); tapInputConn = nil end

    fishMonsterButton = nil
    readyPanel        = nil
    pullFrame         = nil
    progressFill      = nil
    timerLabel        = nil
    playerCountLabel  = nil
    bossNameLabel     = nil
    rageOverlay       = nil
    tapButton         = nil
end

-- ENSURE SCREEN GUI
local function ensureGui()
    if screenGui and screenGui.Parent then return screenGui end
    if screenGui then screenGui:Destroy() end
    screenGui = Instance.new("ScreenGui")
    screenGui.Name            = "BossFishEventGUI"
    screenGui.ResetOnSpawn    = false
    screenGui.ZIndexBehavior  = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder    = 90
    screenGui.Parent          = playerGui
    return screenGui
end

-- UI: ANNOUNCEMENT BANNER
-- (Removed Announce Banner, handled via Notification Server natively)

-- UI: FISH MONSTER BUTTON
local function showFishMonsterButton(bossData)
    ensureGui()
    if fishMonsterButton then return end -- Already showing

    -- Container
    local container = makeFrame(screenGui, {
        Name             = "FishMonsterContainer",
        Size             = UDim2.new(0, 180, 0, 40),
        Position         = UDim2.new(0.5, 0, 0.82, 0),
        AnchorPoint      = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
    })

    -- The button
    local btn = Instance.new("TextButton")
    btn.Name              = "FishMonsterBtn"
    btn.Size              = UDim2.new(1, 0, 1, 0)
    btn.BackgroundColor3  = Color3.fromRGB(20, 20, 25)
    btn.TextColor3        = Color3.fromRGB(255, 255, 255)
    btn.Font              = Theme.Font
    btn.TextSize          = 14
    btn.Text              = "PARTICIPATE"
    btn.AutoButtonColor   = false
    btn.Parent            = container
    uiCorner(btn, UDim.new(0, 6))
    uiStroke(btn, Color3.fromRGB(100, 100, 100), 1)

    btn.MouseEnter:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), {
            BackgroundColor3 = Color3.fromRGB(35, 35, 40)
        }):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(btn, TweenInfo.new(0.15), {
            BackgroundColor3 = Color3.fromRGB(20, 20, 25)
        }):Play()
    end)

    btn.Activated:Connect(function()
        if not isEventActive then return end
        
        -- Animate press
        TweenService:Create(btn, TweenInfo.new(0.1), { Size = UDim2.new(0.95, 0, 0.95, 0) }):Play()
        task.delay(0.1, function()
            if btn and btn.Parent then
                TweenService:Create(btn, TweenInfo.new(0.1), { Size = UDim2.new(1, 0, 1, 0) }):Play()
            end
        end)
        
        if isParticipant then
            -- Quit Participate
            if EventQuitParticipate then EventQuitParticipate:FireServer() end
            isParticipant = false
            btn.Text = "PARTICIPATE"
            return
        end

        -- Fire server
        EventFishMonsterReady:FireServer()
        isParticipant = true

        -- Change button to "waiting/quit" state
        btn.Text = "QUIT PARTICIPATE"
    end)

    fishMonsterButton = container

    -- Slide-in animation
    container.Position = UDim2.new(0.5, 0, 1.1, 0)
    TweenService:Create(container, TweenInfo.new(0.4, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Position = UDim2.new(0.5, 0, 0.82, 0),
    }):Play()
end

local function hideFishMonsterButton()
    if fishMonsterButton then
        TweenService:Create(fishMonsterButton, TweenInfo.new(0.3, Enum.EasingStyle.Quad), {
            Position = UDim2.new(0.5, 0, 1.1, 0),
        }):Play()
        task.delay(0.35, function()
            if fishMonsterButton and fishMonsterButton.Parent then
                fishMonsterButton:Destroy()
                fishMonsterButton = nil
            end
        end)
    end
end

-- UI: READY STATUS PANEL
local function updateReadyPanel(data)
    ensureGui()
    if not readyPanel then
        readyPanel = makeFrame(screenGui, {
            Name             = "ReadyPanel",
            Size             = UDim2.new(0, 80, 0, 36),
            Position         = UDim2.new(0.5, 0, 0.12, 0),
            AnchorPoint      = Vector2.new(0.5, 0),
            BackgroundColor3 = Color3.fromRGB(20, 20, 25),
            BackgroundTransparency = 0.1,
        })
        uiCorner(readyPanel, UDim.new(0, 6))
        uiStroke(readyPanel, Color3.fromRGB(100, 100, 100), 1)
        -- label will be parented below
    end

    -- Clear old children
    for _, c in ipairs(readyPanel:GetChildren()) do
        if not c:IsA("UICorner") and not c:IsA("UIStroke") then c:Destroy() end
    end

    local readyCount = data.ReadyCount or 0
    local minP       = data.MinPlayers or 2
    uiLabel(readyPanel, {
        Size       = UDim2.new(1, 0, 1, 0),
        Position   = UDim2.new(0, 0, 0, 0),
        Text       = string.format("🎣 %d/%d", readyCount, minP),
        TextColor3 = Color3.fromRGB(255, 255, 255),
        TextSize   = 14,
        Font       = Theme.Font,
        TextScaled = false
    })
end

-- UI: CAST / BITE OVERLAY
-- (Removed Show Cast Overlay and Bite Alert)

-- UI: PULL PHASE (TAP UI)
local function createPullUI(data)
    ensureGui()

    bossMaxHP   = data.BossHealth or 5000

    -- Main pull frame (Dark and Sleek, smaller size)
    pullFrame = makeFrame(screenGui, {
        Name             = "PullFrame",
        Size             = UDim2.new(0, 320, 0, 80),
        Position         = UDim2.new(0.5, 0, 0.05, 0),
        AnchorPoint      = Vector2.new(0.5, 0),
        BackgroundColor3 = Color3.fromRGB(25, 25, 30),
        BackgroundTransparency = 0.1,
    })
    uiCorner(pullFrame, UDim.new(0, 12))
    uiStroke(pullFrame, Color3.fromRGB(40, 40, 45), 2) -- Subtle dark outline
    
    local aspect = Instance.new("UIAspectRatioConstraint")
    aspect.AspectRatio = 4
    aspect.Parent = pullFrame

    -- Scale factor
    local scale = Instance.new("UIScale")
    scale.Scale = 1
    scale.Parent = pullFrame

    -- Boss Name (No Icon)
    bossNameLabel = uiLabel(pullFrame, {
        Size       = UDim2.new(1, -20, 0, 25),
        Position   = UDim2.new(0, 10, 0, 5),
        Text       = data.BossName:upper(),
        TextColor3 = Color3.fromRGB(230, 230, 230),
        TextXAlignment = Enum.TextXAlignment.Left,
        Font       = Enum.Font.GothamBold,
        TextSize   = 16,
    })

    -- Player count
    playerCountLabel = uiLabel(pullFrame, {
        Size       = UDim2.new(0.5, -10, 0, 25),
        Position   = UDim2.new(0.5, 0, 0, 5),
        Text       = "👥 " .. (data.ParticipantCount or 0) .. " players",
        TextColor3 = Color3.fromRGB(150, 150, 160),
        Font       = Enum.Font.GothamMedium,
        TextSize   = 12,
        TextXAlignment = Enum.TextXAlignment.Right,
    })

    -- Progress bar background
    local progressBg = makeFrame(pullFrame, {
        Size             = UDim2.new(1, -20, 0, 18),
        Position         = UDim2.new(0, 10, 0, 35),
        BackgroundColor3 = Color3.fromRGB(15, 15, 18),
        BackgroundTransparency = 0,
    })
    uiCorner(progressBg, UDim.new(0, 6))

    -- Progress fill (Starts empty, fills right as players tap - like a normal progress bar)
    progressFill = makeFrame(progressBg, {
        AnchorPoint      = Vector2.new(0, 0),
        Position         = UDim2.new(0, 0, 0, 0),
        Size             = UDim2.new(0, 0, 1, 0), -- Start EMPTY
        BackgroundColor3 = Theme.ProgressFillColor, -- Default hijau
        BackgroundTransparency = 0,
    })
    uiCorner(progressFill, UDim.new(0, 6))

    -- Timer Container
    local timerContainer = makeFrame(pullFrame, {
        Size             = UDim2.new(1, -20, 0, 16),
        Position         = UDim2.new(0, 10, 0, 58),
        BackgroundTransparency = 1,
    })

    -- Timer Icon
    uiLabel(timerContainer, {
        Size       = UDim2.new(0, 20, 1, 0),
        Position   = UDim2.new(0, 0, 0, 0),
        Text       = "⏱️",
        TextColor3 = Color3.fromRGB(255, 255, 255),
        Font       = Enum.Font.GothamMedium,
        TextSize   = 12,
        TextXAlignment = Enum.TextXAlignment.Center,
    })

    -- Timer Slider Background
    local timerBg = makeFrame(timerContainer, {
        Size             = UDim2.new(1, -80, 0, 8), -- Sisakan ruang untuk icon (kiri) dan text (kanan)
        Position         = UDim2.new(0, 25, 0.5, 0),
        AnchorPoint      = Vector2.new(0, 0.5),
        BackgroundColor3 = Color3.fromRGB(20, 20, 25),
        BackgroundTransparency = 0,
    })
    uiCorner(timerBg, UDim.new(0, 4))

    -- Timer Slider Fill
    timerFill = makeFrame(timerBg, {
        Size             = UDim2.new(1, 0, 1, 0),
        Position         = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = Color3.fromRGB(80, 255, 80), -- Start Green
        BackgroundTransparency = 0,
    })
    uiCorner(timerFill, UDim.new(0, 4))

    -- Timer Text
    timerLabel = uiLabel(timerContainer, {
        Size       = UDim2.new(0, 50, 1, 0),
        Position   = UDim2.new(1, 0, 0, 0),
        AnchorPoint= Vector2.new(1, 0),
        Text       = (data.PullTime or 12) .. ".0s",
        TextColor3 = Color3.fromRGB(200, 200, 210),
        Font       = Enum.Font.GothamBold,
        TextSize   = 12,
        TextXAlignment = Enum.TextXAlignment.Right,
    })

    -- Listen to input anywhere (disconnect previous to prevent leak)
    if tapInputConn then tapInputConn:Disconnect(); tapInputConn = nil end
    tapInputConn = UserInputService.InputBegan:Connect(function(input, gpe)
        if gpe then return end

        if not isPulling then return end
        if input.KeyCode == Enum.KeyCode.Space or input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
            local now = tick()
            if (now - lastTapTime) < BossFishConfig.ClickCooldown then return end
            lastTapTime = now
            EventPlayerTap:FireServer()
        end
    end)

    -- Rage overlay
    rageOverlay = makeFrame(screenGui, {
        Name             = "RageOverlay",
        Size             = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Color3.fromRGB(150, 0, 0),
        BackgroundTransparency = 1,
        ZIndex           = 100,
    })
    
    -- Tell fishing script to hide the 'TARIK' UI since boss event handles its own UI
    if _G.hideRetrieveButtonFromBoss then
        _G.hideRetrieveButtonFromBoss()
    end
end

-- UI: PROGRESS UPDATE
local function updateProgressUI(data)
    if not progressFill then return end

    -- pct = seberapa banyak progress sudah dikumpulkan (0 = kosong, 1 = boss kalah)
    local pct = math.clamp(data.Progress or 0, 0, 1)

    -- Bar mengisi dari kiri ke kanan seiring player tap
    TweenService:Create(progressFill, TweenInfo.new(0.12, Enum.EasingStyle.Linear), {
        Size = UDim2.new(pct, 0, 1, 0),
    }):Play()

    -- Bahaya jika progress masih rendah (< 20%) - hampir kehabisan waktu dengan progress sedikit
    local fillColor = pct >= 0.2 and Theme.ProgressFillColor or Theme.ProgressDangerColor
    progressFill.BackgroundColor3 = fillColor

    if timerLabel and timerFill then
        local t = data.TimeRemaining or 0
        -- Pakai bossMaxPullTime dari EventStart
        local timePct = math.clamp(t / bossMaxPullTime, 0, 1)

        timerLabel.Text = string.format("%.1fs", t)
        
        TweenService:Create(timerFill, TweenInfo.new(0.12, Enum.EasingStyle.Linear), {
            Size = UDim2.new(timePct, 0, 1, 0),
        }):Play()

        if timePct > 0.5 then
            timerFill.BackgroundColor3 = Color3.fromRGB(80, 255, 80) -- Green
            timerLabel.TextColor3 = Color3.fromRGB(200, 200, 210)
        elseif timePct > 0.25 then
            timerFill.BackgroundColor3 = Color3.fromRGB(255, 200, 50) -- Orange
            timerLabel.TextColor3 = Color3.fromRGB(255, 200, 50)
        else
            timerFill.BackgroundColor3 = Color3.fromRGB(255, 80, 80) -- Red
            timerLabel.TextColor3 = Color3.fromRGB(255, 80, 80)
        end
    end

    if playerCountLabel then
        playerCountLabel.Text = "👥 " .. (data.ParticipantCount or 0) .. " players"
    end

    -- Rage overlay
    if rageOverlay then
        local targetTrans = data.IsRaging and Theme.RageOverlayTransparency or 1
        TweenService:Create(rageOverlay, TweenInfo.new(0.3), {
            BackgroundTransparency = targetTrans,
        }):Play()
    end
end

-- UI: ENDGAME WIN / LOSE
local endgameUIInstance = nil
local endgameScreenGui = nil
local hiddenUserGuis = {}

local function createAvatarViewport(userId, animId, parentFrame)
    local vpf = Instance.new("ViewportFrame")
    vpf.Size = UDim2.new(1, 0, 1, 0)
    vpf.BackgroundTransparency = 1
    vpf.LightColor = Color3.fromRGB(255, 255, 255)
    vpf.LightDirection = Vector3.new(-1, -1, -1)
    vpf.Ambient = Color3.fromRGB(200, 200, 200) -- Agak terang agar tidak gelap
    
    local cam = Instance.new("Camera")
    vpf.CurrentCamera = cam
    cam.Parent = vpf
    vpf.Parent = parentFrame

    local worldModel = Instance.new("WorldModel")
    worldModel.Parent = vpf

    task.spawn(function()
        local success, model = pcall(function()
            -- for local Studio testing where UserIds are negative
            if userId <= 0 then
                local dummyPlr = Players:GetPlayerByUserId(userId)
                if dummyPlr and dummyPlr.Character then
                    dummyPlr.Character.Archivable = true
                    local cloned = dummyPlr.Character:Clone()
                    return cloned
                end
            end
            return Players:CreateHumanoidModelFromUserId(userId)
        end)
        
        -- Cek apakah UI sudah hancur saat fetch avatar selesai
        if not vpf or not vpf.Parent then
            if model then model:Destroy() end
            return
        end
        if not success or not model then return end
        
        model.Parent = worldModel
        
        -- Reset posisi
        if model.PrimaryPart then
            model:SetPrimaryPartCFrame(CFrame.new(0, 0, 0))
        end
        
        -- Kamera awal menghadap karakter (tampak depan utuh)
        local rootY = model.PrimaryPart and model.PrimaryPart.Position.Y or 0
        local offsetCenter = Vector3.new(0, rootY + 0.1, 0)
        local baseCameraOffset = Vector3.new(0, 0, -6.5) -- Zoom jauh lebih dekat
        cam.CFrame = CFrame.lookAt(offsetCenter + baseCameraOffset, offsetCenter)

        local hum = model:FindFirstChildOfClass("Humanoid")
        if hum then
            local animator = hum:FindFirstChildOfClass("Animator") or Instance.new("Animator", hum)
            local anim = Instance.new("Animation")
            anim.AnimationId = animId
            local track = animator:LoadAnimation(anim)
            track.Looped = true
            track:Play()
        end

        -- Animate the camera rotating around the character
        local t = 0
        local conn
        conn = RunService.RenderStepped:Connect(function(dt)
            if not vpf or not vpf.Parent then
                conn:Disconnect()
                return
            end
            t = t + dt
            local angle = math.sin(t * 0.5) * 0.5 -- Gentle sway left and right
            -- Rotasi posisi kamera di sekitar karakter
            local rotCFrame = CFrame.Angles(0, angle, 0)
            local finalOffset = rotCFrame * baseCameraOffset
            cam.CFrame = CFrame.lookAt(offsetCenter + finalOffset, offsetCenter)
        end)
    end)
    return vpf
end

local function drawEndgameUI(data)
    if endgameScreenGui then endgameScreenGui:Destroy() end
    
    -- Restore previous guis if somehow triggered twice
    for _, gui in ipairs(hiddenUserGuis) do
        if gui and gui.Parent then gui.Enabled = true end
    end
    hiddenUserGuis = {}
    
    -- Hide all other ScreenGuis in PlayerGui
    for _, child in ipairs(playerGui:GetChildren()) do
        if child:IsA("ScreenGui") and child.Enabled then
            child.Enabled = false
            table.insert(hiddenUserGuis, child)
        end
    end

    endgameScreenGui = Instance.new("ScreenGui")
    endgameScreenGui.Name = "BossEndgameGUI"
    endgameScreenGui.ResetOnSpawn = false
    endgameScreenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    endgameScreenGui.DisplayOrder = 999
    endgameScreenGui.IgnoreGuiInset = true
    endgameScreenGui.Parent = playerGui

    local isSuccess = (data.State == "success")
    local bossName = data.BossDisplayName or data.BossName or "Monster"
    local stats = data.Stats or {}
    local totalContrib = data.TotalContrib or 1
    if totalContrib <= 0 then totalContrib = 1 end

    local maxPlayers = BossFishConfig.MaxPlayers or 10

    local mainUI = makeFrame(endgameScreenGui, {
        Name = "EndgameUI",
        Size = UDim2.new(1, 0, 1, 0),
        BackgroundColor3 = Color3.fromRGB(0, 0, 0),
        BackgroundTransparency = 0.1, -- 10% transparency (gelap bgt)
        ZIndex = 100
    })
    
    endgameUIInstance = mainUI

    local centerContainer = makeFrame(mainUI, {
        Size = UDim2.new(0.6, 0, 0.8, 0),
        Position = UDim2.new(0.5, 0, 0.5, 0),
        AnchorPoint = Vector2.new(0.5, 0.5),
        BackgroundTransparency = 1,
    })

    -- Layout
    local layout = Instance.new("UIListLayout")
    layout.Parent = centerContainer
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.SortOrder = Enum.SortOrder.LayoutOrder
    layout.Padding = UDim.new(0, 5)

    -- TOP BANNER
    local bannerFrame = makeFrame(centerContainer, {
        Size = UDim2.new(1, 0, 0, 50), -- Di-press jauh lebih kecil lagi
        BackgroundTransparency = 1,
        LayoutOrder = 1
    })

    if isSuccess then
        -- CAPTURED Title
        uiLabel(bannerFrame, {
            Size = UDim2.new(1, 0, 0, 15),
            Position = UDim2.new(0,0,0,0),
            Text = string.upper(bossName) .. " CAPTURED!",
            TextColor3 = Color3.fromRGB(240, 240, 240),
            Font = Enum.Font.GothamBlack,
            TextSize = 18,
            TextStrokeTransparency = 0
        })
        -- VICTORY
        local vicLabel = uiLabel(bannerFrame, {
            Size = UDim2.new(1, 0, 0, 35),
            Position = UDim2.new(0,0,0,15),
            Text = "VICTORY!",
            TextColor3 = Color3.fromRGB(150, 255, 150),
            Font = Enum.Font.GothamBlack,
            TextSize = 34,
        })
        uiStroke(vicLabel, Color3.fromRGB(0,100,0), 2).Transparency = 0
    else
        -- FAILURE Title
        uiLabel(bannerFrame, {
            Size = UDim2.new(1, 0, 0, 15),
            Position = UDim2.new(0,0,0,0),
            Text = "FAILURE!",
            TextColor3 = Color3.fromRGB(255, 255, 255),
            Font = Enum.Font.GothamBlack,
            TextSize = 18,
            TextStrokeTransparency = 0
        })
        local escapeLabel = uiLabel(bannerFrame, {
            Size = UDim2.new(1, 0, 0, 35),
            Position = UDim2.new(0,0,0,15),
            Text = string.upper(bossName) .. " ESCAPED!",
            TextColor3 = Color3.fromRGB(255, 100, 100),
            Font = Enum.Font.GothamBlack,
            TextSize = 34,
        })
        uiStroke(escapeLabel, Color3.fromRGB(100,0,0), 2).Transparency = 0
        
        uiLabel(bannerFrame, {
            Size = UDim2.new(1, 0, 0, 20),
            Position = UDim2.new(0,0,0,50),
            Text = "HALL OF SHAME (Si Beban)",
            TextColor3 = Color3.fromRGB(255, 150, 150),
            Font = Enum.Font.GothamBold,
            TextSize = 16,
            TextStrokeTransparency = 0
        })
    end

    -- AVATAR AREA (Scaled space)
    local avatarArea = makeFrame(centerContainer, {
        Size = UDim2.new(1, 0, 0, 420), -- Ruang ekstra agar teks tidak menyentuh batas bawah
        BackgroundTransparency = 1,
        LayoutOrder = 2
    })

    if isSuccess then
        local mvp = stats[1]
        if mvp then
            local vpfContainer = makeFrame(avatarArea, {
                Size = UDim2.new(0, 420, 0, 420), -- MVP besar
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, -20), 
                BackgroundTransparency = 1
            })
            createAvatarViewport(mvp.UserId, "rbxassetid://507772104", vpfContainer)

            local pct = math.floor((mvp.Contribution / totalContrib) * 100)

            uiLabel(avatarArea, {
                Size = UDim2.new(1, 0, 0, 24),
                Position = UDim2.new(0, 0, 0, 360),
                Text = "MVP: " .. mvp.Name,
                TextColor3 = Color3.fromRGB(255, 215, 0), -- Gold
                Font = Enum.Font.GothamBlack,
                TextSize = 26,
                TextStrokeTransparency = 0
            })
            
            uiLabel(avatarArea, {
                Size = UDim2.new(1, 0, 0, 20),
                Position = UDim2.new(0, 0, 0, 390),
                Text = string.format("TOTAL CONTRIBUTED: +%d POIN PULLING (%d%% TEAM EFFORT!)", mvp.Contribution, pct),
                TextColor3 = Color3.fromRGB(255, 255, 255),
                Font = Enum.Font.GothamBold,
                TextSize = 18,
                TextStrokeTransparency = 0
            })
        end
    else
        -- Bottom 3 players (Beban)
        local bebanCount = math.min(3, #stats)
        local frameW = 300 -- Lebar bingkai avatar diperbesar untuk avatarnya yang semakin besar
        local padding = 15
        local totalW = (frameW * bebanCount) + (padding * (math.max(0, bebanCount - 1)))
        
        local bebanContainer = makeFrame(avatarArea, {
            Size = UDim2.new(0, totalW, 1, 0),
            Position = UDim2.new(0.5, 0, 0, 0), -- Mulai normal
            AnchorPoint = Vector2.new(0.5, 0),
            BackgroundTransparency = 1
        })

        local blayout = Instance.new("UIListLayout")
        blayout.Parent = bebanContainer
        blayout.FillDirection = Enum.FillDirection.Horizontal
        blayout.Padding = UDim.new(0, padding)
        blayout.SortOrder = Enum.SortOrder.LayoutOrder
        blayout.HorizontalAlignment = Enum.HorizontalAlignment.Center

        -- We iterate stats from the BOTTOM
        local bebanIndex = 1
        for i = #stats, math.max(1, #stats - 2), -1 do
            local pstat = stats[i]
            local bFrame = makeFrame(bebanContainer, {
                Size = UDim2.new(0, frameW, 1, 0),
                BackgroundTransparency = 1, -- Transparan penuh, tanpa outline kotak luar
                LayoutOrder = bebanIndex
            })
            bebanIndex = bebanIndex + 1

            local vpfContainer = makeFrame(bFrame, {
                Size = UDim2.new(0, 320, 0, 320), -- Diperbesar signifikan
                AnchorPoint = Vector2.new(0.5, 0),
                Position = UDim2.new(0.5, 0, 0, -20), -- Agak geser ke atas sedikit dari kotak awalnya
                BackgroundTransparency = 1
            })
            createAvatarViewport(pstat.UserId, "rbxassetid://507770239", vpfContainer)

            -- Skull dihilangkan atas permintaan pengguna
            -- Teks disesuaikan
            local bebText = pstat.Name
            if pstat.Contribution == 0 then bebText = "AFK" end

            uiLabel(bFrame, {
                Size = UDim2.new(1, 0, 0, 24),
                Position = UDim2.new(0, 0, 0, 300), -- Di bawah avatar persis
                Text = bebText,
                TextColor3 = Color3.fromRGB(200, 200, 200),
                Font = Enum.Font.GothamBold,
                TextSize = 22,
                TextStrokeTransparency = 0
            })
            
            uiLabel(bFrame, {
                Size = UDim2.new(1, 0, 0, 20),
                Position = UDim2.new(0, 0, 0, 330), -- Menjauhi teks nama
                Text = pstat.Contribution .. " Poin",
                TextColor3 = Color3.fromRGB(255, 100, 100),
                Font = Enum.Font.Gotham,
                TextSize = 18,
                TextStrokeTransparency = 0
            })
        end
        
        uiLabel(avatarArea, {
            Size = UDim2.new(1, 0, 0, 20),
            Position = UDim2.new(0, 0, 0, 390), -- Di bawah semua avatar dan teks
            Text = "FAILED TENSION CHECKS!",
            TextColor3 = Color3.fromRGB(255, 80, 80),
            Font = Enum.Font.GothamBlack,
            TextSize = 22,
            TextStrokeTransparency = 0
        })
    end

    -- LEADERBOARD
    local lbArea = makeFrame(centerContainer, {
        Size = UDim2.new(1, 0, 0, 100), -- Di-press jauh lebih kecil lagi
        BackgroundTransparency = 1,
        LayoutOrder = 3
    })

    -- Two columns
    local leftCol = makeFrame(lbArea, {
        Size = UDim2.new(0.48, 0, 1, 0),
        Position = UDim2.new(0, 0, 0, 0),
        BackgroundColor3 = Color3.fromRGB(20, 20, 20),
        BackgroundTransparency = 0.5
    })
    uiCorner(leftCol, UDim.new(0, 8))
    uiStroke(leftCol, Color3.fromRGB(200, 200, 200), 1)

    local rightCol = makeFrame(lbArea, {
        Size = UDim2.new(0.48, 0, 1, 0),
        Position = UDim2.new(1, 0, 0, 0),
        AnchorPoint = Vector2.new(1, 0),
        BackgroundColor3 = Color3.fromRGB(20, 20, 20),
        BackgroundTransparency = 0.5
    })
    uiCorner(rightCol, UDim.new(0, 8))
    uiStroke(rightCol, Color3.fromRGB(200, 200, 200), 1)

    -- Split maxPlayers into half
    local half = math.ceil(maxPlayers / 2)

    local lLayout = Instance.new("UIListLayout")
    lLayout.Parent = leftCol
    lLayout.SortOrder = Enum.SortOrder.LayoutOrder
    lLayout.Padding = UDim.new(0, 0)
    
    local paddingOffset = 10 -- total padding spaces
    local slotSizeRatio = 1 / half

    local rLayout = Instance.new("UIListLayout")
    rLayout.Parent = rightCol
    rLayout.SortOrder = Enum.SortOrder.LayoutOrder
    rLayout.Padding = UDim.new(0, 0)

    -- Populating
    for i = 1, maxPlayers do
        local isLeft = i <= half
        local parentCol = isLeft and leftCol or rightCol
        local stat = stats[i]

        local slot = makeFrame(parentCol, {
            Size = UDim2.new(1, 0, slotSizeRatio, 0),
            BackgroundTransparency = 1,
            LayoutOrder = i
        })

        local tColor = Color3.fromRGB(255,255,255)
        if i == 1 then tColor = Color3.fromRGB(255,215,0) end -- Gold
        if i == 2 then tColor = Color3.fromRGB(192,192,192) end -- Silver
        if i == 3 then tColor = Color3.fromRGB(205,127,50) end -- Bronze

        -- Rank Number
        uiLabel(slot, {
            Size = UDim2.new(0, 30, 1, 0),
            Position = UDim2.new(0, 10, 0, 0),
            Text = tostring(i),
            TextColor3 = tColor,
            Font = Enum.Font.GothamBold,
            TextSize = 14,
            TextXAlignment = Enum.TextXAlignment.Left
        })

        if stat then
            local prefix = (i == 1) and "[MVP: " or ""
            local suffix = (i == 1) and "]" or ""
            
            -- Avatar Headshot Icon
            local headshot = Instance.new("ImageLabel")
            headshot.Size = UDim2.new(0, 20, 0, 20)
            headshot.Position = UDim2.new(0, 35, 0.5, 0)
            headshot.AnchorPoint = Vector2.new(0, 0.5)
            headshot.BackgroundTransparency = 1
            headshot.Image = "rbxasset://textures/ui/GuiImagePlaceholder.png" -- Fallback placeholder
            headshot.Parent = slot
            
            local hCorner = Instance.new("UICorner")
            hCorner.CornerRadius = UDim.new(1, 0)
            hCorner.Parent = headshot

            task.spawn(function()
                local realId = stat.UserId
                -- Handle dummy player fallback
                if realId <= 0 then 
                    realId = 1 
                end
                local success, content = pcall(function()
                    return Players:GetUserThumbnailAsync(realId, Enum.ThumbnailType.HeadShot, Enum.ThumbnailSize.Size48x48)
                end)
                if success and content and headshot.Parent then
                    headshot.Image = content
                end
            end)

            uiLabel(slot, {
                Size = UDim2.new(0.6, 0, 1, 0),
                Position = UDim2.new(0, 60, 0, 0), -- Geser teks ke kanan untuk ngasih ruang ke Headshot
                Text = prefix .. stat.Name .. suffix,
                TextColor3 = tColor,
                Font = Enum.Font.GothamSemibold,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left,
                TextTruncate = Enum.TextTruncate.AtEnd
            })

            local rewardText = ""
            if isSuccess then
                rewardText = "+" .. stat.Contribution .. " (Reward)"
            else
                rewardText = stat.Contribution .. " Pts"
            end

            uiLabel(slot, {
                Size = UDim2.new(0.3, 0, 1, 0),
                Position = UDim2.new(1, -10, 0, 0),
                AnchorPoint = Vector2.new(1, 0),
                Text = rewardText,
                TextColor3 = isSuccess and Color3.fromRGB(100, 255, 100) or Color3.fromRGB(255, 100, 100),
                Font = Enum.Font.GothamBold,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Right
            })
        else
            -- Empty Slot
            uiLabel(slot, {
                Size = UDim2.new(0.6, 0, 1, 0),
                Position = UDim2.new(0, 40, 0, 0),
                Text = "---",
                TextColor3 = Color3.fromRGB(100, 100, 100),
                Font = Enum.Font.Gotham,
                TextSize = 14,
                TextXAlignment = Enum.TextXAlignment.Left
            })
        end
    end

    -- Close Button (Top Right)
    local closeContainer = makeFrame(mainUI, {
        Size = UDim2.new(0, 50, 0, 50),
        Position = UDim2.new(1, -30, 0, 30),
        AnchorPoint = Vector2.new(1, 0),
        BackgroundTransparency = 1
    })

    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 60, 0, 60)
    closeBtn.Position = UDim2.new(0.5, 0, 0.5, 0)
    closeBtn.AnchorPoint = Vector2.new(0.5, 0.5)
    closeBtn.BackgroundColor3 = Color3.fromRGB(200, 50, 50)
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    closeBtn.Font = Enum.Font.GothamBlack
    closeBtn.TextSize = 28
    closeBtn.Text = "X"
    closeBtn.Parent = closeContainer
    uiCorner(closeBtn, UDim.new(0, 12))
    uiStroke(closeBtn, Color3.fromRGB(50, 0, 0), 2)

    closeBtn.Activated:Connect(function()
        if endgameUIInstance == mainUI then
            TweenService:Create(mainUI, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play()
            for _, v in pairs(mainUI:GetDescendants()) do
                if v:IsA("TextLabel") or v:IsA("ImageLabel") or v:IsA("TextButton") then
                    pcall(function() TweenService:Create(v, TweenInfo.new(0.4), {TextTransparency = 1, ImageTransparency = 1, TextStrokeTransparency = 1}):Play() end)
                elseif v:IsA("Frame") then
                    pcall(function() TweenService:Create(v, TweenInfo.new(0.4), {BackgroundTransparency = 1}):Play() end)
                elseif v:IsA("UIStroke") then
                    pcall(function() TweenService:Create(v, TweenInfo.new(0.4), {Transparency = 1}):Play() end)
                end
            end
            task.delay(0.45, function()
                if endgameScreenGui then endgameScreenGui:Destroy() end
                
                -- Restore user GUIs
                for _, gui in ipairs(hiddenUserGuis) do
                    if gui and gui.Parent then gui.Enabled = true end
                end
                hiddenUserGuis = {}
            end)
        end
    end)
end

-- UI: RESULT SCREEN
local function showResult(data)
    -- Periksa apakah player partisipan ATAU sedang berada di radius boss
    local shouldShow = false
    
    if isParticipant then
        shouldShow = true
    else
        local char = player.Character
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp and eventPosition then
                local dist = (hrp.Position - eventPosition).Magnitude
                if dist <= BossFishConfig.EventRadius then
                    shouldShow = true
                end
            end
        end
    end
    
    if not shouldShow then return end

    local isSuccess = data.State == "success"
    local bossName = data.BossDisplayName or data.BossName or "Monster"
    
    local msg = ""
    local notifType = "info"
    
    if isSuccess then 
        startCameraShake(0.6, 1.5)
        msg = string.format("🏆 %s was successfully caught!", bossName)
        notifType = "success"
    else
        msg = string.format("💀 %s has escaped!", bossName)
        notifType = "error"
    end
    
    -- Gunakan notifikasi normal/biasa yang ada di game
    local notifEvent = ReplicatedStorage:FindFirstChild("Events") and ReplicatedStorage.Events:FindFirstChild("Notification")
    if notifEvent then
        notifEvent:Fire(msg, notifType, 5)
    else
        warn(msg)
    end
    
    if isParticipant then
        drawEndgameUI(data)
    end
end

-- PROXIMITY CHECK LOOP: show/hide Fish Monster button
task.spawn(function()
    while true do
        task.wait(0.5)
        if not isEventActive then
            if fishMonsterButton then hideFishMonsterButton() end
        elseif currentBossData and not isPulling and not isParticipant then
            local char = player.Character
            if char then
                local hrp = char:FindFirstChild("HumanoidRootPart")
                if hrp then
                    local dist = (hrp.Position - eventPosition).Magnitude
                    if dist <= BossFishConfig.EventRadius then
                        if not fishMonsterButton then
                            showFishMonsterButton(currentBossData)
                        end
                    else
                        if fishMonsterButton then hideFishMonsterButton() end
                    end
                end
            end
        end
    end
end)

-- GLOBAL INPUT HANDLER (DEBUG KEYBINDS)
UserInputService.InputBegan:Connect(function(input, gpe)
    if gpe then return end
    
    -- Custom J keybind for Debug event spawn (Global accessibility)
    if input.KeyCode == Enum.KeyCode.J and EventDebugTrigger then
        EventDebugTrigger:FireServer()
        return
    end
end)

-- REMOTE EVENT HANDLERS

-- ANNOUNCE
EventAnnounce.OnClientEvent:Connect(function(data)
    currentBossData = data
    eventPosition   = Vector3.new(data.EventPosition[1], data.EventPosition[2], data.EventPosition[3])
    isEventActive   = true
    isPulling       = false
    isParticipant   = false
    bossMaxHP       = 1

    local color = Color3.new(data.BossColor[1], data.BossColor[2], data.BossColor[3])

    createRippleVFX(eventPosition, color)
    createEventMarkers(eventPosition, color)

    print(string.format("[BOSS EVENT CLIENT] %s event announced! Area: %s", data.BossDisplayName, tostring(eventPosition)))
end)

-- READY UPDATE (hanya tampil jika player dekat area monster, sama seperti Fish Monster button)
EventReadyUpdate.OnClientEvent:Connect(function(data)
    if isEventActive and not isPulling then
        -- Cek apakah player ada dalam radius event
        local char = player.Character
        local isNearArea = false
        if char then
            local hrp = char:FindFirstChild("HumanoidRootPart")
            if hrp then
                local dist = (hrp.Position - eventPosition).Magnitude
                isNearArea = dist <= BossFishConfig.EventRadius
            end
        end

        if isNearArea then
            updateReadyPanel(data)
        else
            -- Jauh dari area, sembunyikan ready panel
            if readyPanel then
                readyPanel:Destroy()
                readyPanel = nil
            end
        end
    end
end)

-- CAST SYNC (only sent to participants)
EventCastSync.OnClientEvent:Connect(function(data)
    isParticipant = true
    hideFishMonsterButton()
    if readyPanel then readyPanel:Destroy(); readyPanel = nil end
    
    -- Auto Equip & Fix Orientation & Real Throw (AFK mode style)
    local char = player.Character
    if char then
        local hum = char:FindFirstChildOfClass("Humanoid")
        if hum then hum.Sit = false end

        local hrp = char.PrimaryPart or char:FindFirstChild("HumanoidRootPart")
        if hrp then
            local lookPos = Vector3.new(eventPosition.X, hrp.Position.Y, eventPosition.Z)
            hrp.CFrame = CFrame.lookAt(hrp.Position, lookPos)
        end

        local rod = char:FindFirstChildOfClass("Tool")
        if not rod then
            local bp = player:FindFirstChild("Backpack")
            if bp then
                local firstRod = bp:FindFirstChildOfClass("Tool")
                if firstRod and hum then 
                    hum:EquipTool(firstRod) 
                    rod = firstRod
                end
            end
        end

        if rod and hrp then
            -- Panggil fishing handler lokal untuk melempar floater ke posisi bos
            -- Ini akan membuat visual tali pancing dan floater muncul di layar pemain sendiri!
            if _G.ForceBossCast then
                -- throwPower=1.0 (full), overrideTargetPos=eventPosition
                task.wait(0.2)
                _G.ForceBossCast(1.0, eventPosition)
                print("[BOSS EVENT CLIENT] Called _G.ForceBossCast -> ".. tostring(eventPosition))
            else
                warn("[BOSS EVENT CLIENT] _G.ForceBossCast is not available! Is FishingSystemHandler loaded?")
            end
        end
    end

    startCameraShake(0.2, 0.5)
 print("[BOSS EVENT CLIENT] CastSync complete - rotated + equipped + threw!")
end)

-- BITE ALERT
EventBiteAlert.OnClientEvent:Connect(function(data)
    startCameraShake(0.3, 0.8)
    print("[BOSS EVENT CLIENT] BITE!")
end)

-- PULL START
EventStart.OnClientEvent:Connect(function(data)
    isPulling = true
    -- Simpan PullTime agar bisa dipakai oleh updateProgressUI untuk hitung timer bar
    bossMaxPullTime = data.PullTime or 30

    -- Trigger visual pulling state on the character via FishingSystemHandler
    if _G.ForceBossPulling and isParticipant then
        local pos = Vector3.new(data.EventPosition[1], data.EventPosition[2], data.EventPosition[3])
        _G.ForceBossPulling(true, false, pos)
    end

    -- Destroy ripple (monster about to show)
    destroyRippleVFX()

    -- Build tap UI (for all - spectators can see progress, only participants can tap)
    createPullUI(data)

    print(string.format("[BOSS EVENT CLIENT] Pull phase! Boss: %s, HP: %d, Time: %ds",
        data.BossName, data.BossHealth, data.PullTime))
        
    -- Handle AFK Mode (Auto Tap-Tap) for Boss Events
    task.spawn(function()
        while isPulling do
            if _G.afkMode and isParticipant then
                local now = tick()
                if (now - lastTapTime) >= BossFishConfig.ClickCooldown then
                    lastTapTime = now
                    EventPlayerTap:FireServer()
                end
            end
            task.wait(BossFishConfig.ClickCooldown + 0.02)
        end
    end)
end)

-- PROGRESS UPDATE
EventProgressUpdate.OnClientEvent:Connect(function(data)
    updateProgressUI(data)
    isRaging = data.IsRaging or false
end)

-- RAGE MODE
EventRageMode.OnClientEvent:Connect(function(data)
    if data.IsRaging then
        startCameraShake(0.6, data.Duration or 3)
    end
end)

-- MONSTER APPEAR (3D model from water)
EventMonsterAppear.OnClientEvent:Connect(function(data)
    destroyRippleVFX()
    spawnMonster3D(data)
    startCameraShake(0.5, 1.5)
    print("[BOSS EVENT CLIENT] Monster rising from water!")
end)

-- EVENT END
EventEnd.OnClientEvent:Connect(function(data)
    isPulling     = false
    isRaging      = false

    local isSuccess = (data.State == "success")

    if isSuccess then
        -- Clean up VFX and UI immediately on success
        cleanupMarkers()
        destroyRippleVFX()
        hideFishMonsterButton()
        if pullFrame then pullFrame:Destroy() pullFrame = nil end
        if readyPanel then readyPanel:Destroy() readyPanel = nil end
        
        -- Animate death: freeze movement, sink slightly, slow down animation
        if idleMoveConn then idleMoveConn:Disconnect(); idleMoveConn = nil end
        if attackAnimConn then attackAnimConn:Disconnect(); attackAnimConn = nil end
        
        if monsterModel and monsterRoot then
            local partToTween = monsterModel.PrimaryPart or monsterRoot
            -- Sink slightly
            local deathTarget = partToTween.CFrame * CFrame.new(0, -3, 0)
            TweenService:Create(partToTween, TweenInfo.new(5, Enum.EasingStyle.Sine, Enum.EasingDirection.Out), {CFrame = deathTarget}):Play()
            
            -- Slow down animation to 0
            if monsterAnimator then
                task.spawn(function()
                    for i = 1, 40 do
                        task.wait(0.125)
                        pcall(function()
                            for _, track in ipairs(monsterAnimator:GetPlayingAnimationTracks()) do
                                track:AdjustSpeed(math.max(0, 1 - (i/40)))
                            end
                        end)
                    end
                end)
            end
        end
    end

    -- Restore character state & camera
    if _G.ForceBossPulling and isParticipant then
        _G.ForceBossPulling(false, isSuccess, nil)
    end

    if isSuccess or data.State == "failed" then
        -- Show result if player was participant or just nearby
        showResult(data)
    end

    -- Destroy 3D monster with delay (longer if dead)
    local delayTime = isSuccess and 7 or 2
    task.delay(delayTime, destroyMonsterModel)

    -- Full cleanup after result display
    task.delay(delayTime + 5, function()
        if data.State ~= "cleanup" then
            fullCleanup()
        end
    end)

    if data.State == "cleanup" then
        fullCleanup()
    end
end)

print("[BOSS FISH EVENT CLIENT V2] Fish Monster system loaded!")
end

function BossFishEventController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[BossFishEventController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function BossFishEventController:KnitStart()
    startUiBlock("BossFishEventLegacy", runBossFishEventLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[BOSSFISHEVENTCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function BossFishEventController:Destroy() self._trove:Destroy() end
return BossFishEventController
