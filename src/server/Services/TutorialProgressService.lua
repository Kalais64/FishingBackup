-- TUTORIAL PROGRESS SERVICE
-- Layer 2 (Application) - Orchestrates tutorial progress tracking
-- Replaces: TutorialProgressServer.server.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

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
local TutorialConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TutorialConfig"))

local STEP_FIELD = "FishingTutorialStep"
local DONE_STEP = TutorialConfig.DoneStep or 10

local TutorialProgressService = Knit.CreateService({
	Name = "TutorialProgressService",
	Client = {},
	_trove = Janitor.new(),
})

-- PRIVATE METHODS

local function waitForData(player)
	for _ = 1, 80 do
		local data = DataHandler:GetData(player)
		if data then return data end
		task.wait(0.25)
	end
	return nil
end

local function publishStep(player, step)
	player:SetAttribute(STEP_FIELD, step)
	player:SetAttribute("FishingTutorialCompleted", step >= DONE_STEP)
end

local function getSavedStep(player)
	local data = waitForData(player)
	if not data then return 1, false end

	if RunService:IsStudio() then
		publishStep(player, 1)
		return 1, true
	end

	local step = data[STEP_FIELD]
	if type(step) ~= "number" then
		step = 1
		DataHandler:Set(player, STEP_FIELD, step)
	end

	step = math.clamp(math.floor(step), 1, DONE_STEP)
	publishStep(player, step)
	return step, true
end

-- CLIENT-FACING METHODS

-- Replaces the legacy tutorial state request endpoint
function TutorialProgressService.Client:GetTutorialState(player)
	local step, ready = getSavedStep(player)
	return {
		Ready = ready,
		Step = step,
		DoneStep = DONE_STEP,
		Completed = step >= DONE_STEP,
	}
end

-- Replaces the legacy tutorial step update endpoint
function TutorialProgressService.Client:SetTutorialStep(player, requestedStep)
	if type(requestedStep) ~= "number" then return end

	local nextStep = math.clamp(math.floor(requestedStep), 1, DONE_STEP)

	if RunService:IsStudio() then
		publishStep(player, nextStep)
		return
	end

	local data = DataHandler:GetData(player)
	if not data then return end

	local currentStep = data[STEP_FIELD]
	if type(currentStep) ~= "number" then currentStep = 1 end

	-- SECURITY: hanya izinkan maju tepat +1 langkah (cegah lompat tutorial)
	if nextStep ~= currentStep + 1 then
		publishStep(player, currentStep)
		return
	end

	-- Pastikan nextStep tidak melebihi batas
	if nextStep > DONE_STEP then
		publishStep(player, currentStep)
		return
	end

	DataHandler:Set(player, STEP_FIELD, nextStep)
	DataHandler:SavePlayer(player)
	publishStep(player, nextStep)
end

-- LIFECYCLE

function TutorialProgressService:KnitInit()
	print("[TUTORIAL PROGRESS SERVICE] Initialized")
end

function TutorialProgressService:KnitStart()
	-- Initialize existing players
	for _, player in ipairs(Players:GetPlayers()) do
		task.spawn(function()
			getSavedStep(player)
		end)
	end

	-- Initialize new players
	self._trove:Add(Players.PlayerAdded:Connect(function(player)
		task.spawn(function()
			getSavedStep(player)
		end)
	end))

	print("[TUTORIAL PROGRESS SERVICE] Started")
end

function TutorialProgressService:Destroy()
	self._trove:Destroy()
end

return TutorialProgressService
