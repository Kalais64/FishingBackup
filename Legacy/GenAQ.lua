--[[
    [FISHING VILLAGE] AQUARIUM SYSTEM CLIENT (UI + ProximityPrompt + 3D Fish Visualizer)
    Place in StarterPlayerScripts

    Khusus Fishing Village.
        Di place lain script langsung keluar.

    Handles:
    - ProximityPrompt on each Base's aquarium
    - Split-view UI: Aquarium fish (left) + Player inventory (right)
    - Upgrade button
    - 3D fish rendering inside aquarium with swimming animation
    - View-only mode for other players' aquariums
    
    MULTIPLAYER-SAFE:
    - Server fish models are HIDDEN (not destroyed) so all clients can see them
    - Each client creates its own local clones for animation
    - Proper debounce & error handling prevents race conditions
]]

-- PLACE GUARD
-- Hanya aktif di Fishing Village. Cek folder "Base" di Workspace sebagai penanda.
local _baseFolderCheck = workspace:FindFirstChild("Base")
if not _baseFolderCheck then
    -- Bukan Fishing Village (mungkin Sea), keluar tanpa error
 print("[AQUARIUM CLIENT] Bukan Fishing Village - script dinonaktifkan.")
    return
end

warn("[AQUARIUM SYSTEM] Client script starting...")

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")

local StarterGui = game:GetService("StarterGui")

-- LOGGING

local function log(msg)
	print("[AQUARIUM CLIENT] ".. msg)
end

local function logErr(msg)
	warn("[AQUARIUM CLIENT] ".. msg)
end

-- MODULE REQUIRES

log("Loading modules...")

local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 10)
if not modulesFolder then
	logErr("ReplicatedStorage.Modules not found!")
	return
end

local FishConfig = require(modulesFolder:WaitForChild("FishConfig"))
log("FishConfig loaded")

local AquariumConfig = require(modulesFolder:WaitForChild("AquariumConfig"))
log("AquariumConfig loaded")

local FishSwimController = require(modulesFolder:WaitForChild("FishSwimController"))
FishSwimController.Init(AquariumConfig)
log("FishSwimController loaded")

-- STATE

local isOpen = false
local isViewOnly = false
local currentPlotId = nil
local cachedAquariumData = nil

-- COLORS

local COLORS = AquariumConfig.Colors

-- UI HELPERS

local function createCorner(radius)
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, radius or 8)
	return corner
end

local function createStroke(color, thickness)
	local stroke = Instance.new("UIStroke")
	stroke.Color = color or COLORS.Border
	stroke.Thickness = thickness or 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	return stroke
end

local function getRarityColor(rarity)
	return COLORS[rarity] or COLORS.Common
end

-- CREATE SCREEN GUI

log("Creating ScreenGui...")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "AquariumSystemGUI"
screenGui.ResetOnSpawn = false
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.Parent = StarterGui

-- WAIT FOR REMOTES

log("Waiting for remotes...")

