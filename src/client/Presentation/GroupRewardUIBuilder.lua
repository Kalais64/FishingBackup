local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local Players = game:GetService("Players")

local GroupRewardConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GroupRewardConfig"))

local GroupRewardUIBuilder = {}

local C = {
    BG        = Color3.fromRGB(20, 20, 23),
    Panel     = Color3.fromRGB(27, 27, 32),
    Card      = Color3.fromRGB(36, 36, 43),
    CardHover = Color3.fromRGB(43, 43, 51),
    Border    = Color3.fromRGB(50, 50, 60),
    Accent    = Color3.fromRGB(70, 130, 255),
    Text      = Color3.fromRGB(255, 255, 255),
    TextSub   = Color3.fromRGB(155, 155, 170),
    Success   = Color3.fromRGB(67, 181, 129),
    Danger    = Color3.fromRGB(237, 66, 69),
}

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

local function mkLabel(parent, text, font, color, size, pos, xalign)
    local l = Instance.new("TextLabel")
    l.BackgroundTransparency = 1
    l.Text       = text or ""
    l.Font       = font  or Enum.Font.Gotham
    l.TextColor3 = color or C.Text
    l.TextScaled = true
    l.TextXAlignment = xalign or Enum.TextXAlignment.Center
    l.TextYAlignment = Enum.TextYAlignment.Center
    l.Size     = size or UDim2.new(1,0,1,0)
    l.Position = pos  or UDim2.new(0,0,0,0)
    l.Parent   = parent
    return l
end

function GroupRewardUIBuilder.Build(player, onClaimClicked)
    local playerGui = player:WaitForChild("PlayerGui")
    
    local screenGui = playerGui:FindFirstChild("GroupRewardGui")
    if not screenGui then
        screenGui = Instance.new("ScreenGui")
        screenGui.Name = "GroupRewardGui"
        screenGui.ResetOnSpawn = false
        screenGui.DisplayOrder = 200
        screenGui.Enabled = false
        screenGui.Parent = playerGui
    else
        screenGui:ClearAllChildren()
    end
    
    -- Overlay (Background blur/dim)
    local overlay = Instance.new("Frame")
    overlay.Size = UDim2.new(1, 0, 1, 0)
    overlay.BackgroundColor3 = Color3.fromRGB(0, 0, 0)
    overlay.BackgroundTransparency = 0.5
    overlay.Parent = screenGui
    
    local closeBtnOverlay = Instance.new("TextButton")
    closeBtnOverlay.Size = UDim2.new(1, 0, 1, 0)
    closeBtnOverlay.BackgroundTransparency = 1
    closeBtnOverlay.Text = ""
    closeBtnOverlay.Parent = overlay
    
    -- Main Panel
    local mainPanel = Instance.new("Frame")
    mainPanel.Name = "MainPanel"
    mainPanel.Size = UDim2.new(0, 400, 0, 250)
    mainPanel.Position = UDim2.new(0.5, 0, 0.5, 0)
    mainPanel.AnchorPoint = Vector2.new(0.5, 0.5)
    mainPanel.BackgroundColor3 = C.Panel
    mainPanel.Parent = screenGui
    mkCorner(mainPanel, 12)
    mkStroke(mainPanel, C.Accent, 2)
    
    -- Title
    local titleLbl = mkLabel(mainPanel, GroupRewardConfig.UI.Title, Enum.Font.GothamBold, C.Accent, UDim2.new(1, 0, 0, 40), UDim2.new(0, 0, 0.05, 0), Enum.TextXAlignment.Center)
    mkTSC(titleLbl, 24, 14)
    
    -- Description
    local descLbl = mkLabel(mainPanel, GroupRewardConfig.UI.Description, Enum.Font.Gotham, C.Text, UDim2.new(0.9, 0, 0, 60), UDim2.new(0.05, 0, 0.25, 0), Enum.TextXAlignment.Center)
    descLbl.TextWrapped = true
    mkTSC(descLbl, 16, 10)
    
    -- Status Message
    local statusLbl = mkLabel(mainPanel, "", Enum.Font.GothamBold, C.Danger, UDim2.new(0.9, 0, 0, 20), UDim2.new(0.05, 0, 0.55, 0), Enum.TextXAlignment.Center)
    mkTSC(statusLbl, 14, 10)
    
    -- Claim Button
    local claimBtn = Instance.new("TextButton")
    claimBtn.Size = UDim2.new(0.6, 0, 0, 45)
    claimBtn.Position = UDim2.new(0.2, 0, 0.7, 0)
    claimBtn.BackgroundColor3 = C.Accent
    claimBtn.Text = GroupRewardConfig.UI.ButtonText
    claimBtn.Font = Enum.Font.GothamBold
    claimBtn.TextColor3 = C.Text
    claimBtn.TextScaled = true
    claimBtn.Parent = mainPanel
    mkCorner(claimBtn, 8)
    mkTSC(claimBtn, 18, 12)
    
    -- Close Button
    local closeBtn = Instance.new("TextButton")
    closeBtn.Size = UDim2.new(0, 30, 0, 30)
    closeBtn.Position = UDim2.new(1, -40, 0, 10)
    closeBtn.BackgroundColor3 = C.Danger
    closeBtn.Text = "X"
    closeBtn.Font = Enum.Font.GothamBold
    closeBtn.TextColor3 = C.Text
    closeBtn.TextScaled = true
    closeBtn.Parent = mainPanel
    mkCorner(closeBtn, 6)
    mkTSC(closeBtn, 16, 12)
    
    local function closeUI()
        TweenService:Create(mainPanel, TweenInfo.new(0.2, Enum.EasingStyle.Quad, Enum.EasingDirection.In), {Size = UDim2.new(0, 0, 0, 0)}):Play()
        task.delay(0.2, function()
            screenGui.Enabled = false
            mainPanel.Size = UDim2.new(0, 400, 0, 250)
            statusLbl.Text = ""
        end)
    end
    
    closeBtn.MouseButton1Click:Connect(closeUI)
    closeBtnOverlay.MouseButton1Click:Connect(closeUI)
    
    claimBtn.MouseButton1Click:Connect(function()
        if onClaimClicked then
            claimBtn.Text = "Checking..."
            claimBtn.BackgroundColor3 = C.TextSub
            claimBtn.Active = false
            
            local success, msg = onClaimClicked()
            
            claimBtn.Active = true
            claimBtn.Text = GroupRewardConfig.UI.ButtonText
            
            if success then
                claimBtn.BackgroundColor3 = C.Success
                claimBtn.Text = "Claimed!"
                statusLbl.TextColor3 = C.Success
                statusLbl.Text = msg
                task.delay(2, closeUI)
            else
                claimBtn.BackgroundColor3 = C.Accent
                statusLbl.TextColor3 = C.Danger
                statusLbl.Text = msg
            end
        end
    end)
    
    local function openUI()
        statusLbl.Text = ""
        screenGui.Enabled = true
        mainPanel.Size = UDim2.new(0, 0, 0, 0)
        TweenService:Create(mainPanel, TweenInfo.new(0.25, Enum.EasingStyle.Quad, Enum.EasingDirection.Out), {Size = UDim2.new(0, 400, 0, 250)}):Play()
    end
    
    return screenGui, openUI
end

return GroupRewardUIBuilder
