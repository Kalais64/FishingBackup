-- BOATSPAWNCONTROLLER
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local BoatSpawnController = Knit.CreateController({ Name = "BoatSpawnController", _trove = Janitor.new() })

local function runBoatSpawnLegacyUI()
--[[
    [FISHING VILLAGE] BOAT SPAWN CLIENT (PHYSICAL GUI VERSION)
    Place in StarterPlayerScripts

    Handles spawning, despawning, and active state management of player boats.
    References the physical BoatSpawnUI ScreenGui inside StarterGui.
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
local remoteFolder = ReplicatedStorage:WaitForChild("BoatRemotes", 15)
if not remoteFolder then
    debugWarn("[ERROR (BoatSpawnClient) " .. tick() .. "] BoatRemotes folder not found! Aborting.")
    return
end
local openUIEvent = remoteFolder:WaitForChild("OpenBoatSpawnUI", 10)
local purchaseBoatEvent = remoteFolder:WaitForChild("PurchaseBoat", 10)
local spawnBoatEvent = remoteFolder:WaitForChild("SpawnBoat", 10)
local despawnBoatEvent = remoteFolder:WaitForChild("DespawnBoat", 10)
local getBoatDataFunc = remoteFolder:WaitForChild("GetBoatData", 10)

local COLORS = {
	Background = Color3.fromRGB(20, 20, 23),
	Panel = Color3.fromRGB(25, 25, 28),
	Header = Color3.fromRGB(30, 30, 33),
	Button = Color3.fromRGB(35, 35, 38),
	Accent = Color3.fromRGB(70, 130, 255),
	Text = Color3.fromRGB(255, 255, 255),
	Success = Color3.fromRGB(15, 140, 120),
	Danger = Color3.fromRGB(185, 35, 45),
}

-- REFERENCE PHYSICAL GUI
local screenGui = PlayerGui:WaitForChild("BoatSpawnUI")
screenGui.Enabled = true

local mainPanel = screenGui:WaitForChild("MainPanel")
local header = mainPanel:WaitForChild("Header")
local titleLabel = header:WaitForChild("TitleLabel")
local closeBtn = header:WaitForChild("CloseButton")

local spawnControls = mainPanel:WaitForChild("SpawnControls")
local slotsBadge = spawnControls:WaitForChild("SlotsBadge")
local despawnBtn = spawnControls:WaitForChild("DespawnBtn")

local contentFrame = mainPanel:WaitForChild("ContentFrame")

-- Helper function to hide the "Equipped: Loading..." text label
local function hideEquippedLoading()
	for _, child in ipairs(mainPanel:GetChildren()) do
		if child:IsA("TextLabel") and (string.find(child.Text:lower(), "equipped") or string.find(child.Text:lower(), "loading")) then
			child.Visible = false
		end
	end
	for _, child in ipairs(spawnControls:GetChildren()) do
		if child:IsA("TextLabel") and (string.find(child.Text:lower(), "equipped") or string.find(child.Text:lower(), "loading")) then
			child.Visible = false
		end
	end
end

-- Call immediately
hideEquippedLoading()

-- Ensure any dynamically loaded/replicated children are also hidden
mainPanel.ChildAdded:Connect(hideEquippedLoading)
spawnControls.ChildAdded:Connect(hideEquippedLoading)

local templatesFolder = screenGui:WaitForChild("Templates")
local boatCardTemplate = templatesFolder:WaitForChild("BoatCardTemplate")

local RefreshBoatList -- Forward declaration

closeBtn.MouseButton1Click:Connect(function()
	mainPanel.Visible = false
end)

-- CREATE ITEMS
RefreshBoatList = function()
    -- Clear content list
    for _, child in ipairs(contentFrame:GetChildren()) do
        if child:IsA("Frame") then child:Destroy() end
    end

    hideEquippedLoading()

    -- Fetch Data
    if not getBoatDataFunc then return end
    
    local ok, playerData = pcall(function()
        return getBoatDataFunc:InvokeServer()
    end)
    if not ok or not playerData then
        warn("[ERROR (BoatSpawnClient)] Failed to get boat data: " .. tostring(playerData))
        return
    end

    local owned = playerData.OwnedBoats or {}
    local activeId = playerData.ActiveBoatId

    -- slots badge
    local totalBoats = #BoatConfig.Boats
    local ownedCount = 0
    for _, id in ipairs(owned) do
        for _, b in ipairs(BoatConfig.Boats) do
            if b.Id == id then
                ownedCount += 1
                break
            end
        end
    end
    slotsBadge.Text = "Owned Boats: " .. ownedCount .. " / " .. totalBoats

    -- Display owned boats
    for idx, boatData in ipairs(BoatConfig.Boats) do
        local isOwned = table.find(owned, boatData.Id) ~= nil
        if not isOwned then continue end

        local isActive = activeId == boatData.Id

        local card = boatCardTemplate:Clone()
        card.Name = "BoatCard_" .. boatData.Id
        card.Visible = true
        card.LayoutOrder = idx
        card.Parent = contentFrame

        local imgContainer = card:FindFirstChild("ImageContainer")
        local bottom = card:FindFirstChild("BottomContainer")

        -- Thumbnail
        local thumbnail = imgContainer and imgContainer:FindFirstChild("Thumbnail")
        if thumbnail then
            thumbnail.Visible = true
            thumbnail.Image = boatData.Thumbnail or ""
        end

        -- Name
        local nameLabel = (imgContainer and imgContainer:FindFirstChild("NameLabel")) or card:FindFirstChild("NameLabel")
        if nameLabel then
            nameLabel.Text = boatData.Name
        end

        -- Speed Display (in RarityLabel slot)
        local rarityLabel = (imgContainer and imgContainer:FindFirstChild("RarityLabel")) or card:FindFirstChild("RarityLabel")
        if rarityLabel then
            rarityLabel.Text = "⚡ SPEED: " .. tostring(boatData.Speed or "?")
            rarityLabel.TextColor3 = COLORS.Accent
        end

        -- Action Button setup
        local actionBtn = bottom and bottom:FindFirstChild("ActionButton")
        if actionBtn then
            local abLabel = actionBtn:FindFirstChild("ButtonLabel") or actionBtn:FindFirstChild("TextLabel") or actionBtn
            local btnBg = isActive and COLORS.Danger or COLORS.Success
            local btnTxt = isActive and "Despawn" or "Spawn Boat"

            actionBtn.BackgroundColor3 = btnBg
            if abLabel:IsA("TextLabel") then
                abLabel.Text = btnTxt
            elseif actionBtn:IsA("TextButton") then
                actionBtn.Text = btnTxt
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
end

despawnBtn.MouseButton1Click:Connect(function()
    despawnBoatEvent:FireServer()
    mainPanel.Visible = false
end)

-- OPEN BOAT UI FUNCTION
local function openBoatUI()
    mainPanel.Visible = true
    hideEquippedLoading()
    RefreshBoatList()
end

-- SERVER REMOTE LISTENER
if openUIEvent then
    openUIEvent.OnClientEvent:Connect(function()
        openBoatUI()
    end)
end

-- CLIENT-SIDE PROMPT MONITORING
local connectedPrompts = {}

local function tryConnectPrompt(obj)
    if not obj:IsA("ProximityPrompt") then return end
    if obj.Name ~= "BoatSpawnPrompt" then return end
    if connectedPrompts[obj] then return end
    connectedPrompts[obj] = true

    obj.Triggered:Connect(function(triggeringPlayer)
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

print("[BOAT SPAWN CLIENT] Started (Physical GUI Loaded)")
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
