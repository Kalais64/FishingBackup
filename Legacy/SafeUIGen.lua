local StarterGui = game:GetService("StarterGui")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Modules = ReplicatedStorage:FindFirstChild("Modules")

-- 1. Generate TradeGUI (Without HUD button to prevent infinite yield)
pcall(function()
    if StarterGui:FindFirstChild("TradeGUI") then StarterGui.TradeGUI:Destroy() end
    local TradeUIBuilder = require(Modules.TradeUIBuilder)
    local screenGui = TradeUIBuilder.createScreenGui(StarterGui)
    TradeUIBuilder.createRequestPopup(screenGui)
    TradeUIBuilder.createMainTradePanel(screenGui)
    TradeUIBuilder.createInventoryPicker(screenGui)
    TradeUIBuilder.createTooltip(screenGui)
    TradeUIBuilder.createPlayerPicker(screenGui)
    -- We skip `createTradeHudButton` here because it looks for LocalPlayer in Edit mode!
    print("TradeGUI berhasill dibuat!")
end)

-- 2. Generate GraphicsSettingsGUI
pcall(function()
    if StarterGui:FindFirstChild("GraphicsSettingsGUI") then StarterGui.GraphicsSettingsGUI:Destroy() end
    local sg = Instance.new("ScreenGui", StarterGui)
    sg.Name = "GraphicsSettingsGUI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    
    local mainPanel = Instance.new("Frame", sg)
    mainPanel.Name = "SettingsPanel"
    mainPanel.Size = UDim2.new(0, 400, 0, 500)
    mainPanel.Position = UDim2.new(0.5, -200, 0.5, -250)
    mainPanel.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
    Instance.new("UICorner", mainPanel).CornerRadius = UDim.new(0, 8)
    
    local header = Instance.new("Frame", mainPanel)
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 50)
    header.BackgroundColor3 = Color3.fromRGB(40, 40, 45)
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 8)
    
    local closeBtn = Instance.new("TextButton", header)
    closeBtn.Name = "CloseBtn"
    closeBtn.Size = UDim2.new(0, 40, 0, 40)
    closeBtn.Position = UDim2.new(1, -45, 0.5, -20)
    closeBtn.Text = "X"
    closeBtn.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)
    
    local scroll = Instance.new("ScrollingFrame", mainPanel)
    scroll.Name = "Scroll"
    scroll.Size = UDim2.new(1, -20, 1, -70)
    scroll.Position = UDim2.new(0, 10, 0, 60)
    scroll.BackgroundTransparency = 1
    print("GraphicsSettingsGUI berhasil dibuat!")
end)

-- 3. AquariumSystemGUI
pcall(function()
    if StarterGui:FindFirstChild("AquariumSystemGUI") then StarterGui.AquariumSystemGUI:Destroy() end
    local sg = Instance.new("ScreenGui", StarterGui)
    sg.Name = "AquariumSystemGUI"
    sg.ResetOnSpawn = false
    sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    
    local mainPanel = Instance.new("Frame", sg)
    mainPanel.Name = "AquariumPanel"
    mainPanel.Size = UDim2.new(0, 820, 0, 520)
    mainPanel.Position = UDim2.new(0.5, -410, 0.5, -260)
    mainPanel.BackgroundColor3 = Color3.fromRGB(25, 25, 28)
    Instance.new("UICorner", mainPanel).CornerRadius = UDim.new(0, 15)
    
    local header = Instance.new("Frame", mainPanel)
    header.Name = "Header"
    header.Size = UDim2.new(1, 0, 0, 60)
    header.BackgroundColor3 = Color3.fromRGB(30, 30, 33)
    Instance.new("UICorner", header).CornerRadius = UDim.new(0, 15)
    
    local closeBtn = Instance.new("TextButton", header)
    closeBtn.Name = "CloseBtn"
    closeBtn.Size = UDim2.new(0, 40, 0, 40)
    closeBtn.Position = UDim2.new(1, -50, 0.5, -20)
    closeBtn.Text = "X"
    closeBtn.BackgroundColor3 = Color3.fromRGB(237, 66, 69)
    closeBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    Instance.new("UICorner", closeBtn).CornerRadius = UDim.new(0, 8)
    
    local title = Instance.new("TextLabel", header)
    title.Name = "TitleLabel"
    title.Size = UDim2.new(0, 200, 1, 0)
    title.Position = UDim2.new(0, 60, 0, 0)
    title.BackgroundTransparency = 1
    title.Text = "AQUARIUM"
    title.TextColor3 = Color3.fromRGB(255,255,255)
    title.Font = Enum.Font.GothamBold
    title.TextSize = 20
    title.TextXAlignment = Enum.TextXAlignment.Left

    local avatar = Instance.new("ImageLabel", header)
    avatar.Name = "AvatarIcon"
    avatar.Size = UDim2.new(0, 40, 0, 40)
    avatar.Position = UDim2.new(0, 10, 0.5, -20)
    Instance.new("UICorner", avatar).CornerRadius = UDim.new(1, 0)
    
    local capLabel = Instance.new("TextLabel", header)
    capLabel.Name = "CapacityLabel"
    capLabel.Size = UDim2.new(0, 150, 0, 20)
    capLabel.Position = UDim2.new(1, -220, 0.5, -10)
    capLabel.BackgroundTransparency = 1
    capLabel.Text = "Fish: 0/10"
    capLabel.TextColor3 = Color3.fromRGB(200, 200, 200)

    local lvlLabel = Instance.new("TextLabel", header)
    lvlLabel.Name = "LevelLabel"
    lvlLabel.Size = UDim2.new(0, 100, 0, 20)
    lvlLabel.Position = UDim2.new(1, -330, 0.5, -10)
    lvlLabel.BackgroundTransparency = 1
    lvlLabel.Text = "Lv. 1"
    lvlLabel.TextColor3 = Color3.fromRGB(255, 215, 0)

    local invSide = Instance.new("Frame", mainPanel)
    invSide.Name = "InventorySide"
    invSide.Size = UDim2.new(0, 390, 1, -70)
    invSide.Position = UDim2.new(0, 10, 0, 65)
    invSide.BackgroundTransparency = 1
    
    local invScroll = Instance.new("ScrollingFrame", invSide)
    invScroll.Name = "Scroll"
    invScroll.Size = UDim2.new(1, 0, 1, 0)
    invScroll.BackgroundTransparency = 1
    
    local invEmpty = Instance.new("TextLabel", invSide)
    invEmpty.Name = "EmptyLabel"
    invEmpty.Size = UDim2.new(1, 0, 1, 0)
    invEmpty.BackgroundTransparency = 1
    invEmpty.Text = "Inventory Empty"
    invEmpty.TextColor3 = Color3.fromRGB(150, 150, 150)
    
    local invTemplate = Instance.new("Frame", invScroll)
    invTemplate.Name = "Template"
    invTemplate.Size = UDim2.new(0.3, -5, 0.3, -5)
    invTemplate.Visible = false

    local aqSide = Instance.new("Frame", mainPanel)
    aqSide.Name = "AquariumSide"
    aqSide.Size = UDim2.new(0, 390, 1, -70)
    aqSide.Position = UDim2.new(1, -400, 0, 65)
    aqSide.BackgroundTransparency = 1
    
    local aqScroll = Instance.new("ScrollingFrame", aqSide)
    aqScroll.Name = "Scroll"
    aqScroll.Size = UDim2.new(1, 0, 1, -50)
    aqScroll.BackgroundTransparency = 1
    
    local upgBtn = Instance.new("TextButton", aqSide)
    upgBtn.Name = "UpgradeBtn"
    upgBtn.Size = UDim2.new(1, 0, 0, 40)
    upgBtn.Position = UDim2.new(0, 0, 1, -40)
    upgBtn.Text = "Upgrade Aquarium"
    upgBtn.BackgroundColor3 = Color3.fromRGB(67, 181, 129)
    upgBtn.TextColor3 = Color3.fromRGB(255, 255, 255)
    Instance.new("UICorner", upgBtn).CornerRadius = UDim.new(0, 6)
    
    local plotInd = Instance.new("TextLabel", aqSide)
    plotInd.Name = "PlotIndicator"
    plotInd.Size = UDim2.new(1, 0, 0, 20)
    plotInd.Position = UDim2.new(0, 0, 0, -25)
    plotInd.BackgroundTransparency = 1
    plotInd.Text = "My Aquarium"
    plotInd.TextColor3 = Color3.fromRGB(200, 200, 255)
    
    local aqEmpty = Instance.new("TextLabel", aqSide)
    aqEmpty.Name = "EmptyLabel"
    aqEmpty.Size = UDim2.new(1, 0, 1, -50)
    aqEmpty.BackgroundTransparency = 1
    aqEmpty.Text = "Aquarium Empty"
    aqEmpty.TextColor3 = Color3.fromRGB(150, 150, 150)
    print("AquariumSystemGUI berhasil dibuat!")
end)
