-- FISHING REPLICATION SERVICE
-- Replaces: FishingReplicationServer.server.lua
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local ServerStorage = game:GetService("ServerStorage")
local HttpService = game:GetService("HttpService")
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
local FishingRodConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishingRod.config"))
local SpatialRules = require(RS:WaitForChild("Modules"):WaitForChild("SpatialRules"))

-- Lazy-load AntiCheatService (dimuat setelah Knit.Start)
local _antiCheat = nil
local function getAntiCheat()
	if _antiCheat then return _antiCheat end
	local ok, svc = pcall(function() return Knit.GetService("AntiCheatService") end)
	if ok and svc then _antiCheat = svc end
	return _antiCheat
end

local THROW_COOLDOWN = 0.5
local MAX_START_DISTANCE = 20
local CAST_DISTANCE_BUFFER = 1.35
local throwLastTime = {}
local PlayerFishingStates = {}

local serverCastMarkers = ServerStorage:FindFirstChild("FishingCastMarkers")
if not serverCastMarkers then
	serverCastMarkers = Instance.new("Folder"); serverCastMarkers.Name = "FishingCastMarkers"; serverCastMarkers.Parent = ServerStorage
end

local FishingReplicationService = Knit.CreateService({
	Name = "FishingReplicationService",
	Client = {
		PlayerStartedFishing = Knit.CreateSignal(),
		PlayerThrewFloater = Knit.CreateSignal(),
		PlayerStartedPulling = Knit.CreateSignal(),
		PlayerStoppedFishing = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local function getPlayerState(player)
	if not PlayerFishingStates[player] then
		PlayerFishingStates[player] = { IsFishing=false, IsFloating=false, IsPulling=false, FloaterTargetPos=nil, RodId=nil, FloaterId=nil }
	end
	return PlayerFishingStates[player]
end

local function getOrCreateCastMarker(player)
	local mn = "CastMarker_"..tostring(player.UserId)
	local m = serverCastMarkers:FindFirstChild(mn)
	if m and m:IsA("BasePart") then return m end
	m = Instance.new("Part"); m.Name=mn; m.Size=Vector3.new(0.4,0.4,0.4); m.Anchored=true; m.CanCollide=false; m.CanQuery=false; m.CanTouch=false; m.Transparency=1; m.Parent=serverCastMarkers
	return m
end

local function clearCastState(player)
	local m = serverCastMarkers:FindFirstChild("CastMarker_"..tostring(player.UserId)); if m then m:Destroy() end
	player:SetAttribute("FishingCastActive", false); player:SetAttribute("FishingCastId", nil)
	player:SetAttribute("FishingCastState", nil); player:SetAttribute("FishingCastTargetPos", nil)
	player:SetAttribute("FishingCastStartedAt", nil); player:SetAttribute("FishingCastRodId", nil); player:SetAttribute("FishingCastFloaterId", nil)
end

local function getEquippedFishingState(player, fallbackRod, fallbackFloater)
	local data = DataHandler:GetData(player)
	local rodId = (data and data.EquippedRod) or fallbackRod or FishingRodConfig.DefaultRod
	local floaterId = (data and data.EquippedFloater) or fallbackFloater or FishingRodConfig.DefaultFloater
	local rodConfig = FishingRodConfig.Rods and FishingRodConfig.Rods[rodId]
	return rodId, floaterId, rodConfig
end

local function broadcastToOthers(self, src, signalName, data)
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= src then self.Client[signalName]:Fire(p, src, data) end
	end
end

function FishingReplicationService.Client:StartFishing(player, rodId, floaterId)
	local char = player.Character
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then return end

	local rr, rf = getEquippedFishingState(player, rodId, floaterId)
	if type(rr) ~= "string" or rr == "" then return end
	local state = getPlayerState(player)
	state.IsFishing=true; state.IsFloating=false; state.IsPulling=false; state.FloaterTargetPos=nil; state.RodId=rr; state.FloaterId=rf
	clearCastState(player); player:SetAttribute("FishingCastState", "ready")
	broadcastToOthers(self.Server, player, "PlayerStartedFishing", {RodId=rr, FloaterId=rf})
end

function FishingReplicationService.Client:ThrowFloater(player, startPos, targetPos, rodId, floaterId, lineStyle, throwHeight)
	if typeof(startPos) ~= "Vector3" or typeof(targetPos) ~= "Vector3" then return end
	local char = player.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); if not hrp then return end
	local hum = char and char:FindFirstChildOfClass("Humanoid")
	if hum and hum:GetState() == Enum.HumanoidStateType.Swimming then return end
	local tool = char:FindFirstChildOfClass("Tool")
	if not tool or not (FishingRodConfig.Rods and FishingRodConfig.Rods[tool.Name]) then return end
	-- Anti-cheat: blokir jika player di-flag
	local ac = getAntiCheat()
	if ac and ac:IsPlayerFlagged(player) then return end
	local now = os.clock()
	if now - (throwLastTime[player.UserId] or 0) < THROW_COOLDOWN then return end
	throwLastTime[player.UserId] = now
	if SpatialRules.ExceedsRange(startPos, hrp.Position, MAX_START_DISTANCE) then return end
	local rr, rf, rc = getEquippedFishingState(player, tool.Name, floaterId)
	local maxDist = ((rc and rc.MaxThrowDistance) or 35) * CAST_DISTANCE_BUFFER
	if SpatialRules.ExceedsHorizontalRange(targetPos, hrp.Position, maxDist) then return end
	local state = getPlayerState(player)
	state.IsFishing=true; state.IsFloating=true; state.IsPulling=false; state.FloaterTargetPos=targetPos; state.RodId=rr; state.FloaterId=rf; state.ThrowHeight=throwHeight or 8
	local castId = HttpService:GenerateGUID(false)
	local cm = getOrCreateCastMarker(player); cm.CFrame = CFrame.new(targetPos)
	cm:SetAttribute("CastId", castId); cm:SetAttribute("OwnerUserId", player.UserId); cm:SetAttribute("RodId", rr); cm:SetAttribute("FloaterId", rf); cm:SetAttribute("CastState", "floating")
	player:SetAttribute("FishingCastActive", true); player:SetAttribute("FishingCastId", castId); player:SetAttribute("FishingCastState", "floating")
	player:SetAttribute("FishingCastTargetPos", targetPos); player:SetAttribute("FishingCastStartedAt", os.clock()); player:SetAttribute("FishingCastRodId", rr); player:SetAttribute("FishingCastFloaterId", rf)
	broadcastToOthers(self.Server, player, "PlayerThrewFloater", {StartPos=startPos, TargetPos=targetPos, RodId=rr, FloaterId=rf, LineStyle=lineStyle, ThrowHeight=throwHeight or 8})
end

function FishingReplicationService.Client:StartPulling(player)
	local state = getPlayerState(player); if not state.IsFishing then return end
	state.IsPulling=true; state.IsFloating=false
	local m = serverCastMarkers:FindFirstChild("CastMarker_"..tostring(player.UserId)); if m then m:SetAttribute("CastState","pulling") end
	if player:GetAttribute("FishingCastActive") then player:SetAttribute("FishingCastState","pulling") end
	broadcastToOthers(self.Server, player, "PlayerStartedPulling", {})
end

function FishingReplicationService.Client:StopFishing(player)
	local state = getPlayerState(player)
	state.IsFishing=false; state.IsFloating=false; state.IsPulling=false; state.FloaterTargetPos=nil
	clearCastState(player)
	broadcastToOthers(self.Server, player, "PlayerStoppedFishing", {})
end

function FishingReplicationService:KnitInit() end

function FishingReplicationService:KnitStart()
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		broadcastToOthers(self, player, "PlayerStoppedFishing", {})
		clearCastState(player); PlayerFishingStates[player] = nil; throwLastTime[player.UserId] = nil
	end))

	self._trove:Add(Players.PlayerAdded:Connect(function(newPlayer)
		task.wait(3)
		for player, state in pairs(PlayerFishingStates) do
			if player ~= newPlayer and state.IsFishing and state.FloaterTargetPos then
				local char = player.Character
				local startPos = char and char:FindFirstChild("HumanoidRootPart") and char.HumanoidRootPart.Position or state.FloaterTargetPos
				self.Client.PlayerThrewFloater:Fire(newPlayer, player, {
					StartPos = startPos,
					TargetPos = state.FloaterTargetPos,
					RodId = state.RodId,
					FloaterId = state.FloaterId,
					ThrowHeight = state.ThrowHeight or 8
				})
				if state.IsPulling then task.wait(0.1); self.Client.PlayerStartedPulling:Fire(newPlayer, player, {}) end
			end
		end
	end))

	print("[FISHING REPLICATION SERVICE] Started")
end

function FishingReplicationService:Destroy() self._trove:Destroy() end
return FishingReplicationService
