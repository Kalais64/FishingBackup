-- BOATSPAWNCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local BoatSpawnController = Knit.CreateController({ Name = "BoatSpawnController", _trove = Janitor.new() })

local function runBoatSpawnLegacyUI()
--[[
    [FISHING VILLAGE] BOAT SPAWN & SHOP CLIENT
    Place in StarterPlayerScripts

    Khusus Fishing Village.
    
    Self-contained: creates its own UI if BoatSpawnUI ScreenGui is missing.
]]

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

-- PLACE GUARD
local _baseCheck = workspace:FindFirstChild("Base") or workspace:WaitForChild("Base", 30)
if not _baseCheck then
 print("[BOAT SPAWN CLIENT] Bukan Fishing Village - script dinonaktifkan.")
    return
end

debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] Script starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(game:GetService("ReplicatedStorage"))
local TweenService = game:GetService("TweenService")

local player = Players.LocalPlayer
local PlayerGui = player:WaitForChild("PlayerGui")

local BoatConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("BoatConfig"))

-- REMOTES (with timeout)
debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] Waiting for BoatRemotes...")
local remoteFolder = ReplicatedStorage:WaitForChild("BoatRemotes", 15)
if not remoteFolder then
    debugWarn("[ERROR (BoatSpawnClient) " .. tick() .. "] BoatRemotes folder not found after 15s! Aborting.")
    return
end
local openUIEvent = remoteFolder:WaitForChild("OpenBoatSpawnUI", 10)
local purchaseBoatEvent = remoteFolder:WaitForChild("PurchaseBoat", 10)
local spawnBoatEvent = remoteFolder:WaitForChild("SpawnBoat", 10)
local despawnBoatEvent = remoteFolder:WaitForChild("DespawnBoat", 10)
local getBoatDataFunc = remoteFolder:WaitForChild("GetBoatData", 10)
debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] Remotes found: openUI=" .. tostring(openUIEvent ~= nil) .. " purchase=" .. tostring(purchaseBoatEvent ~= nil) .. " spawn=" .. tostring(spawnBoatEvent ~= nil) .. " despawn=" .. tostring(despawnBoatEvent ~= nil) .. " getData=" .. tostring(getBoatDataFunc ~= nil))

local COLORS = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	ButtonHover = Color3.fromRGB(45, 45, 48),
	Accent = Color3.fromRGB(200, 20, 20),
	AccentHover = Color3.fromRGB(240, 40, 40),
	Text = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 185),
	Border = Color3.fromRGB(60, 30, 30),
	Success = Color3.fromRGB(67, 181, 129),
	Danger = Color3.fromRGB(237, 66, 69),
	Premium = Color3.fromRGB(255, 215, 0),
	Subtitle = Color3.fromRGB(140, 140, 145),
	BadgeBg = Color3.fromRGB(40, 40, 45),
	BadgeBorder = Color3.fromRGB(80, 80, 90),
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

-- CREATE / FIND GUI
-- Try to find existing BoatSpawnUI; if missing, build from scratch.
debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] Looking for BoatSpawnUI in PlayerGui...")
local screenGui = PlayerGui:FindFirstChild("BoatSpawnUI")
if not screenGui then
    -- Wait a short time in case StarterGui hasn't replicated yet
    screenGui = PlayerGui:WaitForChild("BoatSpawnUI", 5)
end
if not screenGui then
 debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] BoatSpawnUI NOT found - creating programmatically")
    screenGui = Instance.new("ScreenGui")
    screenGui.Name = "BoatSpawnUI"
    screenGui.ResetOnSpawn = false
    screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
    screenGui.DisplayOrder = 10
    screenGui.Parent = PlayerGui
else
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] BoatSpawnUI found in PlayerGui")
end
screenGui.Enabled = true

-- Helper: find or create child
local function findOrCreate(parent, className, name, props)
    local child = parent:FindFirstChild(name)
    if not child then
        child = Instance.new(className)
        child.Name = name
        if props then
            for k, v in pairs(props) do
                child[k] = v
            end
        end
        child.Parent = parent
    end
    return child
end

-- MainPanel (Monster Showcase style)
local mainPanel = findOrCreate(screenGui, "Frame", "MainPanel", {
    Size = UDim2.new(0, 560, 0, 500),
    Position = UDim2.new(0.5, 0, 0.5, 0),
    AnchorPoint = Vector2.new(0.5, 0.5),
    BackgroundColor3 = COLORS.Panel,
    BorderSizePixel = 0,
    Visible = false,
})
findOrCreate(mainPanel, "UICorner", "UICorner", { CornerRadius = UDim.new(0, 16) })
findOrCreate(mainPanel, "UIStroke", "UIStroke", {
    Thickness = 1.5,
    Color = COLORS.Border,
    ApplyStrokeMode = Enum.ApplyStrokeMode.Border,
})

-- Header (taller, with icon + title + subtitle)
local header = findOrCreate(mainPanel, "Frame", "Header", {
    Size = UDim2.new(1, 0, 0, 65),
    BackgroundColor3 = COLORS.Header,
    BorderSizePixel = 0,
})
findOrCreate(header, "UICorner", "UICorner", { CornerRadius = UDim.new(0, 16) })

-- Header Icon (circle placeholder)
local headerIcon = findOrCreate(header, "Frame", "HeaderIcon", {
    Size = UDim2.new(0, 40, 0, 40),
    Position = UDim2.new(0, 15, 0.5, 0),
    AnchorPoint = Vector2.new(0, 0.5),
    BackgroundColor3 = Color3.fromRGB(45, 45, 50),
    BorderSizePixel = 0,
})
findOrCreate(headerIcon, "UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) })
local headerIconLabel = findOrCreate(headerIcon, "TextLabel", "IconEmoji", {
    Size = UDim2.new(1, 0, 1, 0),
    BackgroundTransparency = 1,
    Text = "⛵",
    TextSize = 20,
    Font = Enum.Font.GothamBold,
    TextColor3 = COLORS.Text,
})

-- Title
local titleLabel = findOrCreate(header, "TextLabel", "TitleLabel", {
    Size = UDim2.new(1, -120, 0, 22),
    Position = UDim2.new(0, 65, 0, 10),
    BackgroundTransparency = 1,
    Text = "MY BOATS",
    TextColor3 = COLORS.Text,
    TextSize = 18,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
})

-- Subtitle
local subtitleLabel = findOrCreate(header, "TextLabel", "SubtitleLabel", {
    Size = UDim2.new(1, -120, 0, 16),
    Position = UDim2.new(0, 65, 0, 34),
    BackgroundTransparency = 1,
    Text = "Spawn and manage your owned boats",
    TextColor3 = COLORS.Subtitle,
    TextSize = 13,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
})

-- Close Button (circular red X, like Monster Showcase)
local closeBtn = findOrCreate(header, "TextButton", "CloseBtn", {
    Size = UDim2.new(0, 36, 0, 36),
    Position = UDim2.new(1, -15, 0, -10),
    AnchorPoint = Vector2.new(1, 0),
    BackgroundColor3 = COLORS.Danger,
    Text = "✕",
    TextColor3 = COLORS.Text,
    TextSize = 20,
    Font = Enum.Font.GothamBold,
    BorderSizePixel = 0,
})
findOrCreate(closeBtn, "UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) })

-- Slots Badge (centered pill, like "Monster Slots: 1/5")
local slotsBadge = findOrCreate(mainPanel, "TextLabel", "SlotsBadge", {
    Size = UDim2.new(0, 180, 0, 32),
    Position = UDim2.new(0.5, 0, 0, 72),
    AnchorPoint = Vector2.new(0.5, 0),
    BackgroundColor3 = COLORS.BadgeBg,
    BorderSizePixel = 0,
    Text = "Boats: 0/0",
    TextColor3 = COLORS.Text,
    TextSize = 14,
    Font = Enum.Font.GothamSemibold,
})
findOrCreate(slotsBadge, "UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) })
findOrCreate(slotsBadge, "UIStroke", "UIStroke", {
    Thickness = 1,
    Color = COLORS.BadgeBorder,
})

-- Despawn Button (below header, styled as danger pill)
local despawnBtn = findOrCreate(mainPanel, "TextButton", "DespawnBtn", {
    Size = UDim2.new(0, 110, 0, 32),
    Position = UDim2.new(1, -20, 0, 72),
    AnchorPoint = Vector2.new(1, 0),
    BackgroundColor3 = COLORS.Danger,
    Text = "Despawn All",
    TextColor3 = COLORS.Text,
    TextSize = 13,
    Font = Enum.Font.GothamSemibold,
    BorderSizePixel = 0,
})
findOrCreate(despawnBtn, "UICorner", "UICorner", { CornerRadius = UDim.new(1, 0) })

-- ScrollList
local scrollList = findOrCreate(mainPanel, "ScrollingFrame", "ScrollList", {
    Size = UDim2.new(1, -24, 1, -120),
    Position = UDim2.new(0, 12, 0, 110),
    BackgroundTransparency = 1,
    BorderSizePixel = 0,
    ScrollBarThickness = 4,
    ScrollBarImageColor3 = COLORS.Accent,
})
findOrCreate(scrollList, "UIListLayout", "UIListLayout", {
    Padding = UDim.new(0, 8),
    SortOrder = Enum.SortOrder.LayoutOrder,
})
findOrCreate(scrollList, "UIPadding", "UIPadding", {
    PaddingLeft = UDim.new(0, 4),
    PaddingRight = UDim.new(0, 4),
    PaddingTop = UDim.new(0, 4),
    PaddingBottom = UDim.new(0, 4),
})

-- ItemTemplate (hidden, Monster Showcase card style)
local template = findOrCreate(scrollList, "Frame", "ItemTemplate", {
    Size = UDim2.new(1, -8, 0, 72),
    BackgroundColor3 = COLORS.Button,
    BorderSizePixel = 0,
    Visible = false,
})
findOrCreate(template, "UICorner", "UICorner", { CornerRadius = UDim.new(0, 10) })
findOrCreate(template, "UIStroke", "UIStroke", {
    Thickness = 1,
    Color = COLORS.Border,
})
findOrCreate(template, "ImageLabel", "Thumbnail", {
    Size = UDim2.new(0, 54, 0, 54),
    Position = UDim2.new(0, 10, 0.5, 0),
    AnchorPoint = Vector2.new(0, 0.5),
    BackgroundColor3 = Color3.fromRGB(20, 10, 10),
    BorderSizePixel = 0,
    ScaleType = Enum.ScaleType.Fit,
})
findOrCreate(template:FindFirstChild("Thumbnail") or template, "UICorner", "ThumbCorner", { CornerRadius = UDim.new(0, 6) })
findOrCreate(template, "TextLabel", "NameLabel", {
    Size = UDim2.new(0, 200, 0, 22),
    Position = UDim2.new(0, 74, 0, 12),
    BackgroundTransparency = 1,
    TextColor3 = COLORS.Text,
    TextSize = 15,
    Font = Enum.Font.GothamBold,
    TextXAlignment = Enum.TextXAlignment.Left,
})
findOrCreate(template, "TextLabel", "PriceLabel", {
    Size = UDim2.new(0, 200, 0, 16),
    Position = UDim2.new(0, 74, 0, 36),
    BackgroundTransparency = 1,
    TextColor3 = COLORS.TextSecondary,
    TextSize = 12,
    Font = Enum.Font.Gotham,
    TextXAlignment = Enum.TextXAlignment.Left,
})
local templateActionBtn = findOrCreate(template, "TextButton", "ActionBtn", {
    Size = UDim2.new(0, 90, 0, 34),
    Position = UDim2.new(1, -100, 0.5, 0),
    AnchorPoint = Vector2.new(0, 0.5),
    BackgroundColor3 = COLORS.Success,
    TextColor3 = COLORS.Text,
    TextSize = 13,
    Font = Enum.Font.GothamBold,
    Text = "Spawn",
    BorderSizePixel = 0,
})
findOrCreate(templateActionBtn, "UICorner", "UICorner", { CornerRadius = UDim.new(0, 8) })

debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] UI elements ready")

local RefreshBoatList -- Forward declaration

closeBtn.MouseButton1Click:Connect(function()
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] CloseBtn clicked")
	mainPanel.Visible = false
end)

-- CREATE ITEMS
RefreshBoatList = function()
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] RefreshBoatList: entering")
    -- Clear List
    for _, child in ipairs(scrollList:GetChildren()) do
        if child:IsA("Frame") and child.Name ~= "ItemTemplate" then child:Destroy() end
    end

    -- Fetch Data
    if not getBoatDataFunc then
        debugWarn("[ERROR (BoatSpawnClient) " .. tick() .. "] getBoatDataFunc is nil!")
        return
    end
    
    local ok, playerData = pcall(function()
        return getBoatDataFunc:InvokeServer()
    end)
    if not ok or not playerData then
        debugWarn("[ERROR (BoatSpawnClient) " .. tick() .. "] Failed to get boat data: " .. tostring(playerData))
        return
    end
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] RefreshBoatList: got data, OwnedBoats=" .. tostring(#(playerData.OwnedBoats or {})))

    local owned = playerData.OwnedBoats or {}
    local activeId = playerData.ActiveBoatId

    -- slots badge
    local totalBoats = #BoatConfig.Boats
    local ownedCount = #owned
    slotsBadge.Text = "Boats: " .. ownedCount .. "/" .. totalBoats

    -- Only show OWNED boats (no buy option)
    for _, boatData in ipairs(BoatConfig.Boats) do
        local isOwned = table.find(owned, boatData.Id) ~= nil
        if not isOwned then continue end -- Skip unowned boats

        local isActive = activeId == boatData.Id

        local itemFrame = template:Clone()
        itemFrame.Name = "Boat_" .. boatData.Id
        itemFrame.Visible = true
        itemFrame.Parent = scrollList

        local thumb = itemFrame:FindFirstChild("Thumbnail")
        if thumb then
            thumb.Image = boatData.Thumbnail or ""
        end

        local nameLabel = itemFrame:FindFirstChild("NameLabel")
        if nameLabel then
            nameLabel.Text = boatData.Name
        end

        -- Show speed info instead of price
        local speedStr = "Speed: " .. tostring(boatData.Speed or "?")
        local speedColor = COLORS.TextSecondary

        -- thumbnail stroke with reddish accent
        local thumbObj = itemFrame:FindFirstChild("Thumbnail")
        if thumbObj then
            local thumbStroke = thumbObj:FindFirstChildOfClass("UIStroke")
            if not thumbStroke then
                thumbStroke = Instance.new("UIStroke")
                thumbStroke.Parent = thumbObj
            end
            thumbStroke.Color = COLORS.Accent
            thumbStroke.Thickness = 1.5
        end

        local priceLabel = itemFrame:FindFirstChild("PriceLabel")
        if priceLabel then
            priceLabel.Text = speedStr
            priceLabel.TextColor3 = speedColor
        end

        local actionBtn = itemFrame:FindFirstChild("ActionBtn")
        if actionBtn then
            if isActive then
                actionBtn.BackgroundColor3 = COLORS.Danger
                actionBtn.Text = "Despawn"
            else
                actionBtn.BackgroundColor3 = COLORS.Success
                actionBtn.Text = "Spawn"
            end

            actionBtn.MouseButton1Click:Connect(function()
                if isActive then
                    despawnBoatEvent:FireServer()
                    task.wait(0.2)
                    RefreshBoatList()
                else
                    spawnBoatEvent:FireServer(boatData.Id)
                    mainPanel.Visible = false
                end
            end)
        end
    end
    task.wait()
    local layout = scrollList:FindFirstChild("UIListLayout")
    if layout then
        scrollList.CanvasSize = UDim2.new(0, 0, 0, layout.AbsoluteContentSize.Y + 20)
    end
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] RefreshBoatList: done, items displayed")
end

despawnBtn.MouseButton1Click:Connect(function()
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] DespawnBtn clicked")
    despawnBoatEvent:FireServer()
    mainPanel.Visible = false
end)

-- OPEN BOAT UI FUNCTION
local function openBoatUI()
    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] openBoatUI: opening window")
    screenGui.Enabled = true
    mainPanel.Visible = true
    RefreshBoatList()
end

-- SERVER REMOTE LISTENER
if openUIEvent then
    openUIEvent.OnClientEvent:Connect(function()
        debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] OnClientEvent: OpenBoatSpawnUI received from server")
        openBoatUI()
    end)
end

-- CLIENT-SIDE PROMPT MONITORING
-- Watch for BoatSpawnPrompts in workspace and handle Triggered locally.
-- This ensures the UI opens even if server Triggered -> FireClient chain fails.
local connectedPrompts = {}

local function tryConnectPrompt(obj)
    if not obj:IsA("ProximityPrompt") then return end
    if obj.Name ~= "BoatSpawnPrompt" then return end
    if connectedPrompts[obj] then return end
    connectedPrompts[obj] = true

    debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] Connected to BoatSpawnPrompt: " .. obj:GetFullName())

    obj.Triggered:Connect(function(triggeringPlayer)
        debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] BoatSpawnPrompt.Triggered fired, player=" .. tostring(triggeringPlayer) .. " localPlayer=" .. tostring(player))
        if triggeringPlayer == player then
            openBoatUI()
        end
    end)

    obj.AncestryChanged:Connect(function()
        if not obj:IsDescendantOf(workspace) then
            connectedPrompts[obj] = nil
        end
    end)
end

-- Scan immediately + watch for new prompts
for _, desc in ipairs(workspace:GetDescendants()) do
    tryConnectPrompt(desc)
end
workspace.DescendantAdded:Connect(tryConnectPrompt)

debugPrint("[DEBUG (BoatSpawnClient) " .. tick() .. "] Prompt scan done, connected=" .. tostring(#connectedPrompts == 0 and "0 (will connect on DescendantAdded)" or "some"))
print("[BOAT SPAWN CLIENT] Started")
end

function BoatSpawnController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[BoatSpawnController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function BoatSpawnController:KnitStart()
    startUiBlock("BoatSpawnLegacy", runBoatSpawnLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[BOATSPAWNCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function BoatSpawnController:Destroy() self._trove:Destroy() end
return BoatSpawnController
