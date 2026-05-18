--[[
    TRADE CONTROLLER (CLIENT)
    Place in StarterPlayerScripts/TradeController
    
    Handles all client-side trade UI interactions, animations, and remote events.
    All logic decisions are delegated to the server. This script only renders state.
]]

local Players           = game:GetService("Players")
local TweenService      = game:GetService("TweenService")
local SoundService      = game:GetService("SoundService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService  = game:GetService("UserInputService")

local playerGui = player:WaitForChild("PlayerGui")

-- Modules
local Modules     = ReplicatedStorage:WaitForChild("Modules")
local TradeConfig = require(Modules:WaitForChild("TradeConfig"))
local FishConfig  = require(Modules:WaitForChild("FishConfig"))
local Builder     = require(Modules:WaitForChild("TradeUIBuilder"))

local C = TradeConfig.Colors

-- Remotes
