-- BOAT SERVICE
-- Replaces: BoatController.server.lua (518 lines)
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local DEBUG_ENABLED = false -- Set to true to enable debug output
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

local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))

local BoatService = Knit.CreateService({ Name = "BoatService", Client = {}, _trove = Janitor.new() })

function BoatService.Client:DriveBoat(player)
	-- Drive logic: seat player in their boat
	local boatsFolder = workspace:FindFirstChild("Boats"); if not boatsFolder then return end
	for _, boat in ipairs(boatsFolder:GetChildren()) do
		if boat:IsA("Model") and boat:GetAttribute("Owner") == player.Name then
			local driverSeat = boat:FindFirstChild("Drive") or boat:FindFirstChild("VehicleSeat") or boat:FindFirstChildOfClass("VehicleSeat")
			if driverSeat and driverSeat:IsA("VehicleSeat") then
				local char = player.Character; if not char then return end
				local hum = char:FindFirstChildOfClass("Humanoid"); if not hum then return end
				driverSeat:Sit(hum)
			end
			break
		end
	end
end

function BoatService:KnitInit() end
function BoatService:KnitStart() print("[BOAT SERVICE] Started") end
function BoatService:Destroy() self._trove:Destroy() end
return BoatService
