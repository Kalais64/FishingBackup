--[[
    GRAPHICS SETTINGS CLIENT
    Pengaturan grafis - sepenuhnya lokal, tidak mempengaruhi server.
    Simpan ke _G.GraphicsSettings agar bisa dibaca script lain.
]]

local Players        = game:GetService("Players")
local TweenService   = game:GetService("TweenService")
local Lighting       = game:GetService("Lighting")
local UserInputService = game:GetService("UserInputService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local PanelManager = require(script.Parent:WaitForChild("PanelManager"))

-- DEFAULT SETTINGS
_G.GraphicsSettings = _G.GraphicsSettings or {
    QualityLevel        = 15,   -- Roblox engine quality (1-21)
    GlobalShadows       = true,
    RenderDistance      = 150,
    RenderOtherAquariums = true,
    LineSegments        = 25,
    AnimatedLine        = true,
    LineRenderDistance  = 500,
}

-- COLORS (match existing dark UI)
local C = {
    BG        = Color3.fromRGB(20, 20, 23),
    Panel     = Color3.fromRGB(27, 27, 32),
    Header    = Color3.fromRGB(32, 32, 38),
    Card      = Color3.fromRGB(36, 36, 43),
    CardHover = Color3.fromRGB(43, 43, 51),
    Border    = Color3.fromRGB(50, 50, 60),
    Accent    = Color3.fromRGB(70, 130, 255),
    AccentLit = Color3.fromRGB(110, 165, 255),
    Orange    = Color3.fromRGB(255, 170, 80),
    Success   = Color3.fromRGB(67, 181, 129),
    Danger    = Color3.fromRGB(237, 66, 69),
    Track     = Color3.fromRGB(42, 42, 52),
    ToggleOff = Color3.fromRGB(58, 58, 68),
    Text      = Color3.fromRGB(255, 255, 255),
    TextSub   = Color3.fromRGB(155, 155, 170),
    DropBg    = Color3.fromRGB(30, 30, 36),
    DropHover = Color3.fromRGB(45, 45, 55),
    DropSel   = Color3.fromRGB(40, 50, 75),
}

local TAB_COLOR = {
    Grafik   = Color3.fromRGB(70, 130, 255),
    Gameplay = Color3.fromRGB(67, 181, 129),
    Suara    = Color3.fromRGB(255, 170, 80),
}

-- Quality level enum map (1-21)
local QL_ENUM = {}
for i = 1, 21 do
    local name = string.format("Level%02d", i)
    local ok, val = pcall(function() return Enum.QualityLevel[name] end)
    if ok then QL_ENUM[i] = val end
end

local PRESETS = {
    Low    = { QualityLevel=4,  GlobalShadows=false, RenderDistance=50,  RenderOtherAquariums=false, LineSegments=5,  AnimatedLine=false, LineRenderDistance=100 },
    Medium = { QualityLevel=10, GlobalShadows=true,  RenderDistance=100, RenderOtherAquariums=true,  LineSegments=12, AnimatedLine=true,  LineRenderDistance=250 },
    High   = { QualityLevel=15, GlobalShadows=true,  RenderDistance=150, RenderOtherAquariums=true,  LineSegments=20, AnimatedLine=true,  LineRenderDistance=350 },
    Max    = { QualityLevel=21, GlobalShadows=true,  RenderDistance=200, RenderOtherAquariums=true,  LineSegments=25, AnimatedLine=true,  LineRenderDistance=500 },
}

local PRESET_OPTIONS = {
    { key="Low",    label="Low    — Performa Optimal" },
    { key="Medium", label="Medium — Seimbang"         },
    { key="High",   label="High   — Visual Baik"      },
    { key="Max",    label="Max    — Kualitas Penuh"    },
}

-- HELPERS
local function mkCorner(parent, r)
    local c = Instance.new("UICorner")
    c.CornerRadius = UDim.new(0, r or 8)
    c.Parent = parent
    return c
end

local function mkStroke(parent, col, thick)
    local s = Instance.new("UIStroke")
    s.Color = col or C.Border
    s.Thickness = thick or 1.5
    s.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
    s.Parent = parent
    return s
end

local function mkTSC(parent, mx, mn)
    local tc = Instance.new("UITextSizeConstraint")
    tc.MaxTextSize = mx or 18
    tc.MinTextSize = mn or 6
    tc.Parent = parent
    return tc
end

local function mkLabel(parent, text, font, color, size, pos, xalign, mx, mn)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text       = text or ""
    l.Font       = font  or Enum.Font.Gotham
    l.TextColor3 = color or C.Text
    l.TextScaled = true
    l.TextXAlignment = xalign or Enum.TextXAlignment.Left
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.Size     = size or UDim2.new(1,0,1,0)
    l.Position = pos  or UDim2.new(0,0,0,0)
    l.Parent   = parent
    mkTSC(l, mx or 18, mn or 6)
    return l
end

-- SCREEN GUI
local screenGui = Instance.new("ScreenGui")
screenGui.Name           = "GraphicsSettingsGui"
screenGui.ResetOnSpawn   = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder   = 150
screenGui.Parent         = playerGui

-- MAIN PANEL
local mainPanel = Instance.new("Frame")
mainPanel.Name            = "SettingsPanel"
mainPanel.Size            = UDim2.new(0.58, 0, 0.65, 0)
mainPanel.Position        = UDim2.new(0.5, 0, 0.5, 0)
mainPanel.AnchorPoint     = Vector2.new(0.5, 0.5)
mainPanel.BackgroundColor3 = C.BG
mainPanel.BorderSizePixel = 0
mainPanel.Visible         = false
mainPanel.Parent          = screenGui
mkCorner(mainPanel, 14)
mkStroke(mainPanel, C.Border, 2)

-- Aspect Ratio Constraint -> panel selalu 1.55:1
local arc = Instance.new("UIAspectRatioConstraint")
arc.AspectRatio  = 1.55
arc.AspectType   = Enum.AspectType.FitWithinMaxSize
arc.DominantAxis = Enum.DominantAxis.Width
arc.Parent       = mainPanel

-- HEADER (11% ketinggian panel)
local headerFrame = Instance.new("Frame")
headerFrame.Name            = "Header"
headerFrame.Size            = UDim2.new(1, 0, 0.11, 0)
headerFrame.BackgroundColor3 = C.Header
headerFrame.BorderSizePixel = 0
headerFrame.Parent          = mainPanel
mkCorner(headerFrame, 14)

-- patch (buat sudut bawah header datar)
local hPatch = Instance.new("Frame")
hPatch.Size            = UDim2.new(1,0, 0.5,0)
hPatch.Position        = UDim2.new(0,0, 0.5,0)
hPatch.BackgroundColor3 = C.Header
hPatch.BorderSizePixel = 0
hPatch.Parent          = headerFrame

mkLabel(headerFrame, "⚙️",         Enum.Font.GothamBold, C.Text,
    UDim2.new(0.07,0,0.7,0), UDim2.new(0.02,0,0.15,0),
    Enum.TextXAlignment.Center, 24, 8)

mkLabel(headerFrame, "PENGATURAN", Enum.Font.GothamBold, C.Text,
    UDim2.new(0.55,0,0.6,0), UDim2.new(0.1,0,0.2,0),
    Enum.TextXAlignment.Left, 22, 8)

local closeBtnH = Instance.new("ImageButton")
closeBtnH.Name             = "CloseBtn"
closeBtnH.Size             = UDim2.new(0.055,0, 0.62,0)
closeBtnH.Position         = UDim2.new(0.93,0, 0.19,0)
closeBtnH.BackgroundColor3 = C.Danger
closeBtnH.BorderSizePixel  = 0
closeBtnH.Image            = "rbxassetid://6031094678"
closeBtnH.AutoButtonColor  = false
closeBtnH.ZIndex           = 3
closeBtnH.Parent           = headerFrame
mkCorner(closeBtnH, 6)
local cp = Instance.new("UIPadding")
cp.PaddingTop    = UDim.new(0.2,0)
cp.PaddingBottom = UDim.new(0.2,0)
cp.PaddingLeft   = UDim.new(0.2,0)
cp.PaddingRight  = UDim.new(0.2,0)
cp.Parent = closeBtnH

closeBtnH.MouseEnter:Connect(function()
    TweenService:Create(closeBtnH,TweenInfo.new(0.15),{BackgroundColor3=Color3.fromRGB(200,50,55)}):Play()
end)
closeBtnH.MouseLeave:Connect(function()
    TweenService:Create(closeBtnH,TweenInfo.new(0.15),{BackgroundColor3=C.Danger}):Play()
end)

-- TAB BAR (8% tinggi, y=0.12)
local tabBar = Instance.new("Frame")
tabBar.Name            = "TabBar"
tabBar.Size            = UDim2.new(0.94,0, 0.08,0)
tabBar.Position        = UDim2.new(0.03,0, 0.12,0)
tabBar.BackgroundColor3 = C.Panel
tabBar.BorderSizePixel = 0
tabBar.Parent          = mainPanel
mkCorner(tabBar, 8)
mkStroke(tabBar, C.Border, 1)

local tabLL = Instance.new("UIListLayout")
tabLL.FillDirection        = Enum.FillDirection.Horizontal
tabLL.SortOrder            = Enum.SortOrder.LayoutOrder
tabLL.HorizontalAlignment  = Enum.HorizontalAlignment.Center
tabLL.VerticalAlignment    = Enum.VerticalAlignment.Center
tabLL.Padding              = UDim.new(0.015,0)
tabLL.Parent               = tabBar

local tabPad = Instance.new("UIPadding")
tabPad.PaddingLeft   = UDim.new(0.015,0)
tabPad.PaddingRight  = UDim.new(0.015,0)
tabPad.PaddingTop    = UDim.new(0.08,0)
tabPad.PaddingBottom = UDim.new(0.08,0)
tabPad.Parent        = tabBar

-- CONTENT AREA (76% tinggi, y=0.22 - ambil ruang footer)
local contentArea = Instance.new("Frame")
contentArea.Name            = "ContentArea"
contentArea.Size            = UDim2.new(0.94,0, 0.76,0)
contentArea.Position        = UDim2.new(0.03,0, 0.22,0)
contentArea.BackgroundColor3 = C.Panel
contentArea.BorderSizePixel = 0
contentArea.ClipsDescendants = true
contentArea.Parent          = mainPanel
mkCorner(contentArea, 10)
mkStroke(contentArea, C.Border, 1)

-- Dropdown state (only one open at a time)
local activeDropdown = nil

-- COMPONENT BUILDERS

-- Category Separator
local function mkCatHeader(parent, icon, title, accentColor, order)
    local f = Instance.new("Frame")
    f.Name             = "CatHeader_"..title
    f.Size             = UDim2.new(1,0, 0,38)
    f.BackgroundTransparency = 1
    f.LayoutOrder      = order or 1
    f.Parent           = parent

    local bar = Instance.new("Frame")
    bar.Size            = UDim2.new(0,3, 0.65,0)
    bar.Position        = UDim2.new(0,4, 0.175,0)
    bar.BackgroundColor3 = accentColor or C.Accent
    bar.BorderSizePixel = 0
    bar.Parent          = f
    mkCorner(bar, 2)

    mkLabel(f, icon,  Enum.Font.GothamBold, accentColor,
        UDim2.new(0.08,0,1,0), UDim2.new(0.015,0,0,0),
        Enum.TextXAlignment.Center, 18, 6)

    mkLabel(f, title, Enum.Font.GothamBold, accentColor,
        UDim2.new(0.75,0, 0.65,0), UDim2.new(0.1,0, 0.17,0),
        Enum.TextXAlignment.Left, 15, 6)

    return f
end

-- Toggle Row
local function mkToggle(parent, label, desc, default, onChange, order)
    local f = Instance.new("Frame")
    f.Name             = "Toggle_"..label:gsub("%s","")
    f.Size             = UDim2.new(1,0, 0,62)
    f.BackgroundColor3 = C.Card
    f.BorderSizePixel  = 0
    f.LayoutOrder      = order or 1
    f.Parent           = parent
    mkCorner(f, 8)

    -- accent dot
    local dot = Instance.new("Frame")
    dot.Size            = UDim2.new(0,4, 0.5,0)
    dot.Position        = UDim2.new(0,8, 0.25,0)
    dot.BackgroundColor3 = default and C.Success or C.ToggleOff
    dot.BorderSizePixel = 0
    dot.Parent          = f
    mkCorner(dot, 2)

    mkLabel(f, label, Enum.Font.GothamBold, C.Text,
        UDim2.new(0.62,0, 0.44,0), UDim2.new(0.04,0, 0.05,0),
        Enum.TextXAlignment.Left, 15, 5)

    if desc and desc ~= "" then
        mkLabel(f, desc, Enum.Font.Gotham, C.TextSub,
            UDim2.new(0.62,0, 0.35,0), UDim2.new(0.04,0, 0.55,0),
            Enum.TextXAlignment.Left, 12, 5)
    end

    -- pill background
    local pill = Instance.new("Frame")
    pill.Name            = "Pill"
    pill.Size            = UDim2.new(0.14,0, 0.52,0)
    pill.Position        = UDim2.new(0.84,0, 0.24,0)
    pill.BackgroundColor3 = default and C.Success or C.ToggleOff
    pill.BorderSizePixel = 0
    pill.Parent          = f
    mkCorner(pill, 20)

    -- knob inside pill
    local knob = Instance.new("Frame")
    knob.Name            = "Knob"
    knob.Size            = UDim2.new(0.45,0, 0.8,0)
    knob.Position        = default and UDim2.new(0.51,0, 0.1,0) or UDim2.new(0.04,0, 0.1,0)
    knob.BackgroundColor3 = Color3.fromRGB(255,255,255)
    knob.BorderSizePixel = 0
    knob.ZIndex          = 2
    knob.Parent          = pill
    mkCorner(knob, 20)

    -- clickable overlay
    local btn = Instance.new("TextButton")
    btn.Size               = UDim2.new(1,0,1,0)
    btn.BackgroundTransparency = 1
    btn.Text               = ""
    btn.ZIndex             = 3
    btn.Parent             = f

    local val = default
    local function setVal(v)
        val = v
        TweenService:Create(pill, TweenInfo.new(0.2), {BackgroundColor3 = v and C.Success or C.ToggleOff}):Play()
        TweenService:Create(knob, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.Out),
            {Position = v and UDim2.new(0.51,0,0.1,0) or UDim2.new(0.04,0,0.1,0)}):Play()
        TweenService:Create(dot, TweenInfo.new(0.2), {BackgroundColor3 = v and C.Success or C.ToggleOff}):Play()
        if onChange then onChange(v) end
    end

    btn.MouseButton1Click:Connect(function() setVal(not val) end)
    btn.MouseEnter:Connect(function()
        TweenService:Create(f, TweenInfo.new(0.15), {BackgroundColor3 = C.CardHover}):Play()
    end)
    btn.MouseLeave:Connect(function()
        TweenService:Create(f, TweenInfo.new(0.15), {BackgroundColor3 = C.Card}):Play()
    end)

    return f, function() return val end, setVal
end

-- Slider Row
local function mkSlider(parent, label, desc, minV, maxV, defV, step, unit, onChange, order)
    local f = Instance.new("Frame")
    f.Name            = "Slider_"..label:gsub("%s","")
    f.Size            = UDim2.new(1,0, 0,80)
    f.BackgroundColor3 = C.Card
    f.BorderSizePixel = 0
    f.LayoutOrder     = order or 1
    f.Parent          = parent
    mkCorner(f, 8)

    -- label
    mkLabel(f, label, Enum.Font.GothamBold, C.Text,
        UDim2.new(0.58,0, 0.4,0), UDim2.new(0.04,0, 0.04,0),
        Enum.TextXAlignment.Left, 15, 5)

    -- description
    if desc and desc ~= "" then
        mkLabel(f, desc, Enum.Font.Gotham, C.TextSub,
            UDim2.new(0.58,0, 0.3,0), UDim2.new(0.04,0, 0.48,0),
            Enum.TextXAlignment.Left, 12, 5)
    end

    -- value display
    local valLbl = mkLabel(f, tostring(defV)..(unit or ""), Enum.Font.GothamBold, C.Accent,
        UDim2.new(0.28,0, 0.4,0), UDim2.new(0.68,0, 0.04,0),
        Enum.TextXAlignment.Right, 15, 5)

    -- track
    local track = Instance.new("Frame")
    track.Name            = "Track"
    track.Size            = UDim2.new(0.92,0, 0,10)
    track.Position        = UDim2.new(0.04,0, 0,56)
    track.BackgroundColor3 = C.Track
    track.BorderSizePixel = 0
    track.Parent          = f
    mkCorner(track, 5)

    -- fill
    local defAlpha = (defV - minV) / (maxV - minV)
    local fillFr = Instance.new("Frame")
    fillFr.Name            = "Fill"
    fillFr.Size            = UDim2.new(defAlpha,0, 1,0)
    fillFr.BackgroundColor3 = C.Accent
    fillFr.BorderSizePixel = 0
    fillFr.Parent          = track
    mkCorner(fillFr, 5)

    local grad = Instance.new("UIGradient")
    grad.Color  = ColorSequence.new({
        ColorSequenceKeypoint.new(0, C.Accent),
        ColorSequenceKeypoint.new(1, C.AccentLit),
    })
    grad.Rotation = 0
    grad.Parent   = fillFr

    -- knob
    local knob = Instance.new("Frame")
    knob.Name            = "Knob"
    knob.Size            = UDim2.new(0,14, 0,14)
    knob.AnchorPoint     = Vector2.new(0.5, 0.5)
    knob.Position        = UDim2.new(defAlpha,0, 0.5,0)
    knob.BackgroundColor3 = Color3.fromRGB(220,230,255)
    knob.BorderSizePixel = 0
    knob.ZIndex          = 3
    knob.Parent          = track
    mkCorner(knob, 7)
    mkStroke(knob, C.Accent, 2)

    local currentVal = defV
    local dragging   = false

    local function applyAlpha(alpha)
        alpha = math.clamp(alpha, 0, 1)
        local raw = minV + (maxV - minV) * alpha
        if step then raw = math.floor(raw / step + 0.5) * step end
        raw = math.clamp(math.round(raw), minV, maxV)
        currentVal = raw
        local a = (raw - minV) / (maxV - minV)
        fillFr.Size     = UDim2.new(a, 0, 1, 0)
        knob.Position   = UDim2.new(a, 0, 0.5, 0)
        valLbl.Text     = tostring(raw)..(unit or "")
        if onChange then onChange(raw) end
    end

    track.InputBegan:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1
        or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = true
            local a = (inp.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
            applyAlpha(a)
        end
    end)
    UserInputService.InputChanged:Connect(function(inp)
        if dragging and (inp.UserInputType == Enum.UserInputType.MouseMovement
            or inp.UserInputType == Enum.UserInputType.Touch) then
            local a = (inp.Position.X - track.AbsolutePosition.X) / track.AbsoluteSize.X
            applyAlpha(a)
        end
    end)
    UserInputService.InputEnded:Connect(function(inp)
        if inp.UserInputType == Enum.UserInputType.MouseButton1
        or inp.UserInputType == Enum.UserInputType.Touch then
            dragging = false
        end
    end)

    return f, function() return currentVal end, function(v) applyAlpha((v-minV)/(maxV-minV)) end
end

-- Coming Soon placeholder
local function mkComingSoon(parent, accentColor)
    local f = Instance.new("Frame")
    f.Size               = UDim2.new(1,0,1,0)
    f.BackgroundTransparency = 1
    f.Parent             = parent

    mkLabel(f, "🚧", Enum.Font.GothamBold, accentColor or C.TextSub,
        UDim2.new(0.3,0,0.25,0), UDim2.new(0.35,0,0.22,0),
        Enum.TextXAlignment.Center, 48, 18)

    mkLabel(f, "Segera Hadir", Enum.Font.GothamBold, accentColor or C.TextSub,
        UDim2.new(0.7,0, 0.15,0), UDim2.new(0.15,0, 0.5,0),
        Enum.TextXAlignment.Center, 20, 8)

    mkLabel(f, "Pengaturan kategori ini akan\nditambahkan dalam update berikutnya.", Enum.Font.Gotham, C.TextSub,
        UDim2.new(0.8,0, 0.2,0), UDim2.new(0.1,0, 0.66,0),
        Enum.TextXAlignment.Center, 13, 6)

    return f
end

-- Dropdown Row
local function mkDropdown(parent, label, desc, options, defaultKey, onChange, order)
    -- options = { {key="X", label="X - desc"}, ... }
    local f = Instance.new("Frame")
    f.Name            = "Drop_"..label:gsub("%s","")
    f.Size            = UDim2.new(1,0, 0,70)
    f.BackgroundColor3 = C.Card
    f.BorderSizePixel = 0
    f.LayoutOrder     = order or 1
    f.Parent          = parent
    mkCorner(f, 8)

    -- Left accent bar
    local dot = Instance.new("Frame")
    dot.Size            = UDim2.new(0,4, 0.5,0)
    dot.Position        = UDim2.new(0,8, 0.25,0)
    dot.BackgroundColor3 = C.Accent
    dot.BorderSizePixel = 0
    dot.Parent          = f
    mkCorner(dot, 2)

    mkLabel(f, label, Enum.Font.GothamBold, C.Text,
        UDim2.new(0.55,0, 0.44,0), UDim2.new(0.04,0, 0.05,0),
        Enum.TextXAlignment.Left, 15, 5)

    if desc and desc ~= "" then
        mkLabel(f, desc, Enum.Font.Gotham, C.TextSub,
            UDim2.new(0.55,0, 0.36,0), UDim2.new(0.04,0, 0.55,0),
            Enum.TextXAlignment.Left, 12, 5)
    end

    -- Value chip (right)
    local chip = Instance.new("TextButton")
    chip.Name            = "Chip"
    chip.Size            = UDim2.new(0.36,0, 0.55,0)
    chip.Position        = UDim2.new(0.62,0, 0.225,0)
    chip.BackgroundColor3 = C.Panel
    chip.BorderSizePixel = 0
    chip.Font            = Enum.Font.GothamBold
    chip.Text            = defaultKey.."  ▾"
    chip.TextColor3      = C.Text
    chip.TextScaled      = true
    chip.AutoButtonColor = false
    chip.ZIndex          = 2
    chip.Parent          = f
    mkCorner(chip, 6)
    mkStroke(chip, C.Border, 1)
    mkTSC(chip, 13, 5)

    local currentKey  = defaultKey
    local listFrame   = nil
    local dropOpen    = false

    local function closeList()
        if listFrame then listFrame:Destroy(); listFrame = nil end
        dropOpen   = false
        activeDropdown = nil
        chip.Text  = currentKey.."  ▾"
    end

    local function openList()
        if activeDropdown then activeDropdown() end  -- close other
        dropOpen       = true
        activeDropdown = closeList

        -- Build floating list parented to screenGui (never clipped)
        listFrame = Instance.new("Frame")
        listFrame.Name            = "DropList"
        listFrame.BackgroundColor3 = C.DropBg
        listFrame.BorderSizePixel = 0
        listFrame.ZIndex          = 200
        listFrame.ClipsDescendants = true
        listFrame.Parent          = screenGui
        mkCorner(listFrame, 7)
        mkStroke(listFrame, C.Border, 1.5)

        local ll = Instance.new("UIListLayout")
        ll.SortOrder = Enum.SortOrder.LayoutOrder
        ll.Padding   = UDim.new(0,0)
        ll.Parent    = listFrame

        local ITEM_H = 34
        local LIST_W = chip.AbsoluteSize.X
        local LIST_H = #options * ITEM_H + 2
        local absX   = chip.AbsolutePosition.X
        local absY   = chip.AbsolutePosition.Y
        local vpH    = workspace.CurrentCamera.ViewportSize.Y
        local goDown = (absY + chip.AbsoluteSize.Y + LIST_H + 4) < vpH
        local listY  = goDown and (absY + chip.AbsoluteSize.Y + 4) or (absY - LIST_H - 4)

        listFrame.Position = UDim2.new(0, absX, 0, listY)
        listFrame.Size     = UDim2.new(0, LIST_W, 0, LIST_H)

        for i, opt in ipairs(options) do
            local isCurrent = (opt.key == currentKey)
            local optBtn = Instance.new("TextButton")
            optBtn.Size            = UDim2.new(1,0, 0, ITEM_H)
            optBtn.BackgroundColor3 = isCurrent and C.DropSel or C.DropBg
            optBtn.BorderSizePixel = 0
            optBtn.Font            = isCurrent and Enum.Font.GothamBold or Enum.Font.Gotham
            optBtn.Text            = isCurrent and ("✓  "..opt.label) or ("   "..opt.label)
            optBtn.TextColor3      = isCurrent and C.Accent or C.Text
            optBtn.TextScaled      = true
            optBtn.TextXAlignment  = Enum.TextXAlignment.Left
            optBtn.AutoButtonColor = false
            optBtn.LayoutOrder     = i
            optBtn.ZIndex          = 201
            optBtn.Parent          = listFrame
            mkTSC(optBtn, 13, 5)

            local optPad = Instance.new("UIPadding")
            optPad.PaddingLeft = UDim.new(0,10)
            optPad.Parent = optBtn

            optBtn.MouseEnter:Connect(function()
                TweenService:Create(optBtn,TweenInfo.new(0.1),{BackgroundColor3=C.DropHover}):Play()
            end)
            optBtn.MouseLeave:Connect(function()
                TweenService:Create(optBtn,TweenInfo.new(0.1),
                    {BackgroundColor3 = (opt.key==currentKey) and C.DropSel or C.DropBg}):Play()
            end)
            optBtn.MouseButton1Click:Connect(function()
                currentKey = opt.key
                closeList()
                if onChange then onChange(opt.key) end
            end)
        end

        chip.Text = currentKey.."  ▴"
    end

    -- Overlay to catch clicks on the whole card row
    local overlay = Instance.new("TextButton")
    overlay.Size               = UDim2.new(1,0,1,0)
    overlay.BackgroundTransparency = 1
    overlay.Text               = ""
    overlay.ZIndex             = 3
    overlay.Parent             = f

    overlay.MouseButton1Click:Connect(function()
        if dropOpen then closeList() else openList() end
    end)
    overlay.MouseEnter:Connect(function()
        TweenService:Create(f,TweenInfo.new(0.15),{BackgroundColor3=C.CardHover}):Play()
    end)
    overlay.MouseLeave:Connect(function()
        TweenService:Create(f,TweenInfo.new(0.15),{BackgroundColor3=C.Card}):Play()
    end)

    -- Expose setter for external use (e.g. presets)
    local function setKey(k)
        currentKey = k
        chip.Text  = k.."  ▾"
        if dropOpen then closeList() end
    end

    return f, function() return currentKey end, setKey, closeList
end

-- TAB CONTAINERS (ScrollingFrame per tab)
local TAB_ORDER = {"Grafik", "Gameplay", "Suara"}
local tabScrolls  = {}
local tabBtns     = {}
local currentTab  = "Grafik"

for _, tabName in ipairs(TAB_ORDER) do
    local sf = Instance.new("ScrollingFrame")
    sf.Name                = tabName.."Scroll"
    sf.Size                = UDim2.new(1,0,1,0)
    sf.BackgroundTransparency = 1
    sf.BorderSizePixel     = 0
    sf.ScrollBarThickness  = 4
    sf.ScrollBarImageColor3 = TAB_COLOR[tabName] or C.Accent
    sf.CanvasSize          = UDim2.new(0,0,0,0)
    sf.AutomaticCanvasSize = Enum.AutomaticSize.Y
    sf.ScrollingDirection  = Enum.ScrollingDirection.Y
    sf.Visible             = (tabName == "Grafik")
    sf.Parent              = contentArea

    local ll = Instance.new("UIListLayout")
    ll.SortOrder = Enum.SortOrder.LayoutOrder
    ll.Padding   = UDim.new(0, 7)
    ll.Parent    = sf

    local pad = Instance.new("UIPadding")
    pad.PaddingLeft   = UDim.new(0.025,0)
    pad.PaddingRight  = UDim.new(0.03,0)
    pad.PaddingTop    = UDim.new(0,10)
    pad.PaddingBottom = UDim.new(0,14)
    pad.Parent        = sf

    tabScrolls[tabName] = sf
end

-- GRAFIK CONTENT (built once with setter refs)
local gs    = tabScrolls["Grafik"]
local order = 1

-- setterFunctions table declared early so applyPreset (built later) can ref it

-- TAB BUTTONS
local function switchTab(name)
    currentTab = name
    for _, tn in ipairs(TAB_ORDER) do
        local btn = tabBtns[tn]
        local sf  = tabScrolls[tn]
        local col = TAB_COLOR[tn] or C.Accent
        if tn == name then
            TweenService:Create(btn, TweenInfo.new(0.18), {BackgroundColor3 = col}):Play()
            btn.TextColor3 = Color3.fromRGB(255,255,255)
            sf.Visible     = true
        else
            TweenService:Create(btn, TweenInfo.new(0.18), {BackgroundColor3 = C.Panel}):Play()
            btn.TextColor3 = C.TextSub
            sf.Visible     = false
        end
    end
end

local TAB_ICONS_MAP = { Grafik="🖥️ Grafik", Gameplay="🎮 Gameplay", Suara="🔊 Suara" }

for i, tabName in ipairs(TAB_ORDER) do
    local btn = Instance.new("TextButton")
    btn.Name            = "Tab_"..tabName
    btn.Size            = UDim2.new(0.31,0, 1,0)
    btn.BackgroundColor3 = i == 1 and (TAB_COLOR[tabName] or C.Accent) or C.Panel
    btn.BorderSizePixel = 0
    btn.Font            = Enum.Font.GothamBold
    btn.Text            = TAB_ICONS_MAP[tabName]
    btn.TextColor3      = i == 1 and Color3.fromRGB(255,255,255) or C.TextSub
    btn.TextScaled      = true
    btn.AutoButtonColor = false
    btn.LayoutOrder     = i
    btn.Parent          = tabBar
    mkCorner(btn, 7)
    mkTSC(btn, 14, 6)

    tabBtns[tabName] = btn

    btn.MouseButton1Click:Connect(function()
        switchTab(tabName)
    end)
    btn.MouseEnter:Connect(function()
        if currentTab ~= tabName then
            TweenService:Create(btn, TweenInfo.new(0.15), {
                BackgroundColor3 = Color3.fromRGB(42,42,50)
            }):Play()
        end
    end)
    btn.MouseLeave:Connect(function()
        if currentTab ~= tabName then
            TweenService:Create(btn, TweenInfo.new(0.15), {BackgroundColor3 = C.Panel}):Play()
        end
    end)
end

-- SETTER REFS + APPLY PRESET
local setterFunctions = {}

local function applyRobloxQL(level)
    -- level: integer 1-21
    local qlVal = QL_ENUM[math.clamp(math.floor(level), 1, 21)]
    if qlVal then
        pcall(function()
            settings()["Rendering"].QualityLevel = qlVal
        end)
    end
end

local function applyPreset(presetName)
    local p = PRESETS[presetName]
    if not p then return end
    for k, v in pairs(p) do
        _G.GraphicsSettings[k] = v
    end
    -- Apply engine settings immediately
    Lighting.GlobalShadows = p.GlobalShadows
    applyRobloxQL(p.QualityLevel)
    -- all UI elements
    if setterFunctions.setQL       then setterFunctions.setQL(p.QualityLevel) end
    if setterFunctions.setShadow   then setterFunctions.setShadow(p.GlobalShadows) end
    if setterFunctions.setRenderD  then setterFunctions.setRenderD(p.RenderDistance) end
    if setterFunctions.setOtherAq  then setterFunctions.setOtherAq(p.RenderOtherAquariums) end
    if setterFunctions.setSegs     then setterFunctions.setSegs(p.LineSegments) end
    if setterFunctions.setAnimLine then setterFunctions.setAnimLine(p.AnimatedLine) end
    if setterFunctions.setLineRD   then setterFunctions.setLineRD(p.LineRenderDistance) end
    print(string.format("[GRAPHICS] Preset applied: %s", presetName))
end

-- Dropdown: Preset Grafik (paling atas)
local _, _, _setPresetDrop, _closePresetDrop = mkDropdown(gs,
    "Preset Grafik",
    "Terapkan sekumpulan pengaturan sekaligus",
    PRESET_OPTIONS, "High",
    function(key) applyPreset(key) end,
    order) order += 1
setterFunctions.setPreset = _setPresetDrop

-- Category: Rendering & Bayangan
mkCatHeader(gs, "🖥️", "Rendering & Bayangan", C.Accent, order) order += 1

-- Roblox engine quality level
local _, _, _setQL = mkSlider(gs,
    "Kualitas Grafik Roblox",
    "Override kualitas grafis bawaan Roblox (1 = minimum, 21 = ultra)",
    1, 21, _G.GraphicsSettings.QualityLevel, 1, "",
    function(v)
        _G.GraphicsSettings.QualityLevel = v
        applyRobloxQL(v)
    end,
    order) order += 1
setterFunctions.setQL = _setQL

local _, _, _setShadow = mkToggle(gs,
    "Bayangan Global",
    "Aktifkan shadow rendering di seluruh map",
    _G.GraphicsSettings.GlobalShadows,
    function(v) _G.GraphicsSettings.GlobalShadows = v; Lighting.GlobalShadows = v end,
    order) order += 1
setterFunctions.setShadow = _setShadow

local _, _, _setRD = mkSlider(gs,
    "Jarak Render Aquarium",
    "Seberapa jauh ikan di aquarium di-render",
    50, 200, _G.GraphicsSettings.RenderDistance, 10, " studs",
    function(v) _G.GraphicsSettings.RenderDistance = v end,
    order) order += 1
setterFunctions.setRenderD = _setRD

local _, _, _setOtherAq = mkToggle(gs,
    "Tampilkan Aquarium Pemain Lain",
    "Render ikan 3D di aquarium milik player lain",
    _G.GraphicsSettings.RenderOtherAquariums,
    function(v) _G.GraphicsSettings.RenderOtherAquariums = v end,
    order) order += 1
setterFunctions.setOtherAq = _setOtherAq

-- Category: Detail Tali Pancing
mkCatHeader(gs, "🎣", "Detail Tali Pancing", Color3.fromRGB(100, 210, 255), order) order += 1

local _, _, _setSegs = mkSlider(gs,
    "Kualitas Tali Pancing",
    "Jumlah segmen tali (lebih tinggi = lebih halus)",
    5, 25, _G.GraphicsSettings.LineSegments, 1, " seg",
    function(v) _G.GraphicsSettings.LineSegments = v end,
    order) order += 1
setterFunctions.setSegs = _setSegs

local _, _, _setAnimLine = mkToggle(gs,
    "Animasi Angin Tali",
    "Tali bergerak mengikuti angin saat melayang",
    _G.GraphicsSettings.AnimatedLine,
    function(v) _G.GraphicsSettings.AnimatedLine = v end,
    order) order += 1
setterFunctions.setAnimLine = _setAnimLine

local _, _, _setLineRD = mkSlider(gs,
    "Jarak Render Tali",
    "Seberapa jauh tali pemain lain terlihat",
    100, 500, _G.GraphicsSettings.LineRenderDistance, 50, " studs",
    function(v) _G.GraphicsSettings.LineRenderDistance = v end,
    order) order += 1
setterFunctions.setLineRD = _setLineRD

-- Coming Soon tabs
mkComingSoon(tabScrolls["Gameplay"], TAB_COLOR["Gameplay"])
mkComingSoon(tabScrolls["Suara"],    TAB_COLOR["Suara"])

-- PANEL OPEN / CLOSE
local panelOpen = false

local function openPanel()
    PanelManager:Open("GraphicsSettings")
    panelOpen = true
    mainPanel.Size    = UDim2.new(0, 0, 0, 0)
    mainPanel.Visible = true
    TweenService:Create(mainPanel, TweenInfo.new(0.3, Enum.EasingStyle.Back, Enum.EasingDirection.Out), {
        Size = UDim2.new(0.58, 0, 0.65, 0)
    }):Play()
end

local function closePanel()
    if not panelOpen then return end
    panelOpen = false
    -- Close any open dropdown before hiding
    if activeDropdown then activeDropdown(); activeDropdown = nil end
    TweenService:Create(mainPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {
        Size = UDim2.new(0, 0, 0, 0)
    }):Play()
    task.delay(0.21, function()
        mainPanel.Visible = false
    end)
    PanelManager:Close("GraphicsSettings")
end

local function togglePanel()
    if panelOpen then closePanel() else openPanel() end
end

PanelManager:Register("GraphicsSettings", closePanel)
closeBtnH.MouseButton1Click:Connect(closePanel)

-- Escape key
UserInputService.InputBegan:Connect(function(inp, gp)
    if gp then return end
    if inp.KeyCode == Enum.KeyCode.Escape and panelOpen then
        closePanel()
    end
end)

-- HUD BUTTON (gunakan ButtonTemplate seperti LightingClient)
local hudGui       = playerGui:WaitForChild("HUD", 10)
local rightFrame   = hudGui and hudGui:FindFirstChild("Right")
local btnTemplate  = rightFrame and rightFrame:FindFirstChild("ButtonTemplate")

if btnTemplate then
    local container = btnTemplate:Clone()
    container.Name             = "SettingsBtn"
    container.Visible          = true
    container.LayoutOrder      = 10   -- terakhir di kanan
    container.BackgroundTransparency = 1
    container.Parent           = rightFrame

    local imgBtn  = container:FindFirstChild("ImageButton")
    local textLbl = container:FindFirstChild("TextLabel")

    if imgBtn then
        imgBtn.Image                = "rbxassetid://109938338788071"
        imgBtn.BackgroundTransparency = 1

        imgBtn.MouseButton1Click:Connect(togglePanel)
    end
    if textLbl then textLbl.Text = "Settings" end
else
    -- Fallback floating button
    local fallback = Instance.new("TextButton")
    fallback.Name             = "SettingsFallbackBtn"
    fallback.Size             = UDim2.new(0.055,0, 0.058,0)
    fallback.Position         = UDim2.new(0.99,0, 0.83,0)
    fallback.AnchorPoint      = Vector2.new(1,0)
    fallback.BackgroundColor3 = Color3.fromRGB(35,35,43)
    fallback.BorderSizePixel  = 0
    fallback.Text             = "⚙️"
    fallback.TextScaled       = true
    fallback.Font             = Enum.Font.GothamBold
    fallback.TextColor3       = C.Text
    fallback.Parent           = screenGui
    mkCorner(fallback, 8)
    mkStroke(fallback, C.Border, 1.5)
    mkTSC(fallback, 24, 10)

    fallback.MouseButton1Click:Connect(togglePanel)
end

-- Apply default settings on load
task.spawn(function()
    task.wait(1)
    Lighting.GlobalShadows = _G.GraphicsSettings.GlobalShadows
    applyRobloxQL(_G.GraphicsSettings.QualityLevel)
 print("[GRAPHICS SETTINGS] Loaded - default settings applied (QL=".._G.GraphicsSettings.QualityLevel..")")
end)

print("[GRAPHICS SETTINGS CLIENT] Script loaded")
