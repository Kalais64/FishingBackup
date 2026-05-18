-- KNIT SERVER BOOTSTRAP
-- Entry point for ALL Knit Services (FULL MODE)
-- All legacy .server.lua scripts have been disabled
-- All game logic now runs through KnitServices

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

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

-- REGISTER ALL SERVICES
local servicesFolder = ServerScriptService:WaitForChild("Services", PACKAGE_TIMEOUT)
local loadedCount = 0

if servicesFolder then
	for _, module in ipairs(servicesFolder:GetChildren()) do
		if module:IsA("ModuleScript") then
			local ok, err = pcall(function()
				require(module)
			end)
			if ok then
				loadedCount += 1
				if DEBUG_ENABLED then print("[KNIT] Loaded service: ".. module.Name) end
			else
				warn("[KNIT] Failed to load ".. module.Name .. ": ".. tostring(err))
			end
		end
	end
end

-- START KNIT
Knit.Start():andThen(function()
	if DEBUG_ENABLED then print("[KNIT] Server Started (Full Mode - ".. loadedCount .. " services)") end
end):catch(function(err)
	warn("[KNIT] Server Failed:", err)
end)
