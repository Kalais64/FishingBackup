-- BOATSHOPCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local BoatShopController = Knit.CreateController({ Name = "BoatShopController", _trove = Janitor.new() })

local function runBoatShopLegacyUI()
--[[
    [FISHING VILLAGE] BOAT SHOP CLIENT
    Place in StarterPlayerScripts

    Khusus Fishing Village.
    
    Menampilkan window shop boat untuk membeli boat baru.
    Juga menambahkan tombol icon boat di HUD (Left, di bawah AFK).
]]

-- PLACE GUARD
local _baseCheck = workspace:FindFirstChild("Base")
if not _baseCheck then
 print("[BOAT SHOP CLIENT] Bukan Fishing Village - script dinonaktifkan.")
    return
end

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

debugPrint("[DEBUG (BoatShopClient) " .. tick() .. "] Script starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))

local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")

local BoatConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BoatConfig"))

-- REMOTES
local remoteFolder = ReplicatedStorage:WaitForChild("BoatRemotes", 15)
if not remoteFolder then
    debugWarn("[ERROR (BoatShopClient)] BoatRemotes folder not found! Aborting.")
    return
end
local purchaseBoatEvent = remoteFolder:WaitForChild("PurchaseBoat", 10)
local getBoatDataFunc = remoteFolder:WaitForChild("GetBoatData", 10)

local COLORS = {
    Background = Color3.fromRGB(20, 20, 23),
    Panel = Color3.fromRGB(25, 25, 28),
    Header = Color3.fromRGB(30, 30, 33),
    Button = Color3.fromRGB(35, 35, 38),
    ButtonHover = Color3.fromRGB(45, 45, 48),
    Accent = Color3.fromRGB(50, 130, 220),
    AccentHover = Color3.fromRGB(70, 150, 240),
    Text = Color3.fromRGB(255, 255, 255),
    TextSecondary = Color3.fromRGB(180, 180, 185),
    Border = Color3.fromRGB(40, 60, 100),
    Success = Color3.fromRGB(67, 181, 129),
    Danger = Color3.fromRGB(237, 66, 69),
    Premium = Color3.fromRGB(255, 215, 0),
    Subtitle = Color3.fromRGB(140, 140, 145),
    BadgeBg = Color3.fromRGB(40, 40, 45),
    BadgeBorder = Color3.fromRGB(80, 80, 90),
    Owned = Color3.fromRGB(67, 181, 129),
    Locked = Color3.fromRGB(100, 100, 105),
    SpeedBg = Color3.fromRGB(30, 50, 80),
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

-- CREATE GUI
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "BoatShopGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 10
screenGui.Parent = PlayerGui

local function newInstance(className, name, props, parent)
    local inst = Instance.new(className)
    inst.Name = name or className
    if props then
        for k, v in pairs(props) do
            inst[k] = v
        end
    end
    if parent then inst.Parent = parent end
    return inst
end

-- MainPanel
local mainPanel = newInstance("Frame", "MainPanel", {
    Size = UDim2.new(0, 580, 0, 520),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = COLORS.Panel,
    BorderSizePixel = 0,
    Visible = false,
}, screenGui)
newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(0, 16) }, mainPanel)
newInstance("UIStroke", "UIStroke", {
    Thickness = 1.5,
    Color = COLORS.Border,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
}, mainPanel)

-- Header
local header = newInstance("Frame", "Header", {
    Size = UDim2.new(1, 0, 0, 65),
    BackgroundColor3 = COLORS.Header,
    BorderSizePixel = 0,
}, mainPanel)
newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(0, 16) }, header)

-- Header Icon
local headerIcon = newInstance("Frame", "HeaderIcon", {
    Size = UDim2.new(0, 40, 0, 40),
    Position = UDim2.new(0, 15, 0.5, 0),
    AnchorPoint = Vector2.new(0, 0.5),
    BackgroundColor3 = Color3.fromRGB(30, 50, 80),
    BorderSizePixel = 0,
}, header)
newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) }, headerIcon)
newInstance("TextLabel", "IconEmoji", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "🚢",
    TextSize = 20,
    Font = Enum.Font.GothamBold,
    TextColor3 = COLORS.Text,
}, headerIcon)

-- Title
newInstance("TextLabel", "TitleLabel", {
    Size = UDim2.new(1, -120, 0, 22),
    Position = UDim2.new(0, 65, 0, 10),
    BackgroundTransparency = 1,
    Text = "BOAT SHOP",
    TextColor3 = COLORS.Text,
    TextSize = 18,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

-- Subtitle
newInstance("TextLabel", "SubtitleLabel", {
    Size = UDim2.new(1, -120, 0, 16),
    Position = UDim2.new(0, 65, 0, 34),
    BackgroundTransparency = 1,
    Text = "Browse and buy new boats",
    TextColor3 = COLORS.Subtitle,
    TextSize = 13,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
}, header)

-- Close Button
local closeBtn = newInstance("TextButton", "CloseBtn", {
    Size = UDim2.new(0, 36, 0, 36),
    Position = UDim2.new(1, -15, 0, -10),
    AnchorPoint = Vector2.new(1, 0),
    BackgroundColor3 = COLORS.Danger,
    Text = "✕",
    TextColor3 = COLORS.Text,
    TextSize = 20,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
}, header)
newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) }, closeBtn)

-- Money Badge
local moneyBadge = newInstance("TextLabel", "MoneyBadge", {
    Size = UDim2.new(0, 160, 0, 32),
    Position = UDim2.new(0, 20, 0, 72),
    BackgroundColor3 = COLORS.BadgeBg,
    BorderSizePixel = 0,
    Text = "💰 $0",
    TextColor3 = COLORS.Premium,
    TextSize = 14,
    Font = Enum.Font.GothamSemibold,
}, mainPanel)
newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) }, moneyBadge)
newInstance("UIStroke", "UIStroke", {
    Thickness = 1,
    Color = COLORS.BadgeBorder,
}, moneyBadge)

-- Boats Count Badge
local countBadge = newInstance("TextLabel", "CountBadge", {
    Size = UDim2.new(0, 160, 0, 32),
    Position = UDim2.new(1, -20, 0, 72),
    AnchorPoint = Vector2.new(1, 0),
    BackgroundColor3 = COLORS.BadgeBg,
    BorderSizePixel = 0,
    Text = "Owned: 0/" .. #BoatConfig.Boats,
    TextColor3 = COLORS.Text,
    TextSize = 14,
    Font = Enum.Font.GothamSemibold,
}, mainPanel)
newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) }, countBadge)
newInstance("UIStroke", "UIStroke", {
    Thickness = 1,
    Color = COLORS.BadgeBorder,
}, countBadge)

-- ScrollList
local scrollList = newInstance("ScrollingFrame", "ScrollList", {
    Size = UDim2.new(1, -24, 1, -120),
    Position = UDim2.new(0, 12, 0, 112),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = COLORS.Accent,
}, mainPanel)
newInstance("UIListLayout", "UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
}, scrollList)
newInstance("UIPadding", "UIPadding", {
    PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4),
    PaddingTop = UDim.new(0, 4),
    PaddingBottom = UDim.new(0, 4),
}, scrollList)

-- REFRESH SHOP LIST
local function RefreshShopList()
    -- Clear List
    for _, child in ipairs(scrollList:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    -- Fetch Data
    if not getBoatDataFunc then return end

    local ok, playerData = pcall(function()
        return getBoatDataFunc:InvokeServer()
    end)
    if not ok or not playerData then
        debugWarn("[ERROR (BoatShopClient)] Failed to get boat data: " .. tostring(playerData))
        return
    end

    local owned = playerData.OwnedBoats or {}
    local currentMoney = playerData.Money or 0

    -- badges
    moneyBadge.Text = "💰 " .. formatMoney(currentMoney)
    countBadge.Text = "Owned: " .. #owned .. "/" .. #BoatConfig.Boats

    for i, boatData in ipairs(BoatConfig.Boats) do
        local isOwned = table.find(owned, boatData.Id) ~= nil
        local canAfford = currentMoney >= boatData.Price

        -- Card frame (taller to fit speed info)
        local card = newInstance("Frame", "Boat_" .. boatData.Id, {
            Size = UDim2.new(1, -8, 0, 82),
            BackgroundColor3 = COLORS.Button,
            BorderSizePixel = 0,
            LayoutOrder = i,
        }, scrollList)
        newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(0, 10) }, card)
        newInstance("UIStroke", "UIStroke", {
            Thickness = 1,
            Color = isOwned and COLORS.Owned or COLORS.Border,
        }, card)

        -- Thumbnail
        local thumb = newInstance("ImageLabel", "Thumbnail", {
            Size = UDim2.new(0, 58, 0, 58),
            Position = UDim2.new(0, 10, 0.5, 0),
            AnchorPoint = Vector2.new(0, 0.5),
            BackgroundColor3 = Color3.fromRGB(20, 20, 25),
            BorderSizePixel = 0,
            ScaleType = Enum.ScaleType.Fit,
            Image = boatData.Thumbnail or "",
        }, card)
        newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(0, 6) }, thumb)
        newInstance("UIStroke", "ThumbStroke", {
            Thickness = 1.5,
            Color = COLORS.Accent,
        }, thumb)

        -- Name
        newInstance("TextLabel", "NameLabel", {
            Size = UDim2.new(0, 200, 0, 20),
            Position = UDim2.new(0, 78, 0, 10),
            BackgroundTransparency = 1,
            TextColor3 = COLORS.Text,
            TextSize = 15,
            Font = Enum.Font.GothamBold,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = boatData.Name,
        }, card)

        -- Price
        local priceText = isOwned and "✅ Owned" or ("💰 " .. formatMoney(boatData.Price))
        local priceColor = isOwned and COLORS.Owned or (canAfford and COLORS.Premium or COLORS.Danger)
        newInstance("TextLabel", "PriceLabel", {
            Size = UDim2.new(0, 200, 0, 16),
            Position = UDim2.new(0, 78, 0, 32),
            BackgroundTransparency = 1,
            TextColor3 = priceColor,
            TextSize = 12,
            Font = Enum.Font.GothamSemibold,
            TextXAlignment = Enum.TextXAlignment.Left,
            Text = priceText,
        }, card)

        -- Speed info badge
        local speedBadge = newInstance("Frame", "SpeedBadge", {
            Size = UDim2.new(0, 100, 0, 20),
            Position = UDim2.new(0, 78, 0, 52),
            BackgroundColor3 = COLORS.SpeedBg,
            BorderSizePixel = 0,
        }, card)
        newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) }, speedBadge)
        newInstance("TextLabel", "SpeedText", {
            Size = UDim2.new(1, 0, 1, 0),
            BackgroundTransparency = 1,
            TextColor3 = COLORS.Accent,
            TextSize = 11,
            Font = Enum.Font.GothamSemibold,
            Text = "⚡ Speed: " .. tostring(boatData.Speed or "?"),
        }, speedBadge)

        -- Action Button
        local actionBtn
        if isOwned then
            actionBtn = newInstance("TextButton", "ActionBtn", {
                Size = UDim2.new(0, 90, 0, 36),
                Position = UDim2.new(1, -14, 0.5, 0),
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundColor3 = COLORS.Owned,
                TextColor3 = COLORS.Text,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
                Text = "Owned ✓",
                BorderSizePixel = 0,
                AutoButtonColor = false,
            }, card)
        elseif not boatData.IsAvailable then
            actionBtn = newInstance("TextButton", "ActionBtn", {
                Size = UDim2.new(0, 90, 0, 36),
                Position = UDim2.new(1, -14, 0.5, 0),
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundColor3 = COLORS.Locked,
                TextColor3 = COLORS.TextSecondary,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
                Text = "Locked",
                BorderSizePixel = 0,
                AutoButtonColor = false,
            }, card)
        else
            actionBtn = newInstance("TextButton", "ActionBtn", {
                Size = UDim2.new(0, 90, 0, 36),
                Position = UDim2.new(1, -14, 0.5, 0),
                AnchorPoint = Vector2.new(1, 0.5),
                BackgroundColor3 = canAfford and COLORS.Accent or COLORS.Locked,
                TextColor3 = COLORS.Text,
                TextSize = 13,
                Font = Enum.Font.GothamBold,
                Text = "Buy",
                BorderSizePixel = 0,
            }, card)

            actionBtn.MouseButton1Click:Connect(function()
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

        if actionBtn then
            newInstance("UICorner", "UICorner", { CornerRadius = UDim.new(0, 8) }, actionBtn)
        end
    end

    -- canvas size
    task.wait()
    local layout = scrollList:FindFirstChild("UIListLayout")
    if layout then
        scrollList.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 20)
    end
end

-- CLOSE BUTTON
closeBtn.MouseButton1Click:Connect(function()
    mainPanel.Visible = false
end)

-- OPEN SHOP FUNCTION
local function openBoatShop()
    screenGui.Enabled = true
    mainPanel.Visible = true
    RefreshShopList()
end

-- HUD BOAT SHOP BUTTON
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
        -- Clone from template (same style as AFK button)
        local buttonContainer = buttonTemplate:Clone()
        buttonContainer.Name = "BoatShopButton"
        buttonContainer.Visible = false -- TODO: unhide when boat shop is ready
        buttonContainer.LayoutOrder = 4 -- Below AFK (which is 3)
        buttonContainer.BackgroundTransparency = 1
        buttonContainer.Parent = leftFrame

        local imgBtn = buttonContainer:FindFirstChild("ImageButton")
        local lbl = buttonContainer:FindFirstChild("TextLabel")

        if imgBtn then
            imgBtn.Image = "rbxassetid://98033273507939" -- Placeholder icon
            imgBtn.BackgroundTransparency = 1
            imgBtn.MouseButton1Click:Connect(function()
                if mainPanel.Visible then
                    mainPanel.Visible = false
                else
                    openBoatShop()
                end
            end)
        end

        if lbl then
            lbl.Text = "⛵"
        end

        print("[BOAT SHOP] HUD button created from template")
    else
        -- Fallback: Create button manually
        warn("[BOAT SHOP] ButtonTemplate not found, creating manually")

        local btnFrame = Instance.new("Frame")
        btnFrame.Name = "BoatShopButton"
        btnFrame.Size = UDim2.new(0, 50, 0, 60)
        btnFrame.BackgroundTransparency = 1
        btnFrame.LayoutOrder = 4
        btnFrame.Visible = false -- TODO: unhide when boat shop is ready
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
            if mainPanel.Visible then
                mainPanel.Visible = false
            else
                openBoatShop()
            end
        end)

        print("[BOAT SHOP] HUD button created manually (fallback)")
    end
end)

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
