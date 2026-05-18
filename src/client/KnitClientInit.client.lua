-- KNIT CLIENT BOOTSTRAP
-- Entry point for ALL Knit Controllers (FULL MODE)
-- All legacy .client.lua scripts have been disabled
-- All client logic now runs through KnitControllers

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local PACKAGE_TIMEOUT = 30

local Packages = ReplicatedStorage:WaitForChild("Packages", PACKAGE_TIMEOUT)
if not Packages then
	error("[KNIT] ReplicatedStorage.Packages not available after " .. PACKAGE_TIMEOUT .. " seconds")
end

local function waitForPackage(packageName)
	local packageModule = Packages:WaitForChild(packageName, PACKAGE_TIMEOUT)
	if not packageModule then
		error(string.format("[KNIT] Package '%s' not available after %d seconds", packageName, PACKAGE_TIMEOUT))
	end
	return packageModule
end

waitForPackage("Janitor")
waitForPackage("Promise")

local Knit = require(waitForPackage("Knit"))

local DEBUG_ENABLED = false -- Set to true to enable debug output

if _G.UI_DEBUG_ENABLED == nil then
	_G.UI_DEBUG_ENABLED = false -- Set to true to enable duplicated legacy UI startup logs
end

local PlayerScripts = Players.LocalPlayer:WaitForChild("PlayerScripts")

-- REGISTER ALL CONTROLLERS
local controllersFolder = PlayerScripts:WaitForChild("Controllers", PACKAGE_TIMEOUT)
local loadedCount = 0

if controllersFolder then
	for _, module in ipairs(controllersFolder:GetChildren()) do
		if module:IsA("ModuleScript") then
			local ok, err = pcall(function()
				require(module)
			end)
			if ok then
				loadedCount += 1
				if DEBUG_ENABLED then print("[KNIT] Loaded controller: ".. module.Name) end
			else
				warn("[KNIT] Failed to load ".. module.Name .. ": ".. tostring(err))
			end
		end
	end
end

-- START KNIT
Knit.Start({ ServicePromises = false }):andThen(function()
	if DEBUG_ENABLED then print("[KNIT] Client Started (Full Mode - ".. loadedCount .. " controllers)") end
end):catch(function(err)
	warn("[KNIT] Client Failed:", err)
end)
