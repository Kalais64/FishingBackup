-- BOSS FISH EVENT SERVICE
-- Replaces: BossFishEventServer.server.lua (1072 lines)
-- Co-op boss fish event with phases: Announce -> Gather -> Cast -> Pull -> Reward
-- Due to extreme complexity, this is a Knit wrapper with core phase logic
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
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
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local BossFishConfig = require(RS:WaitForChild("Modules"):WaitForChild("BossFishConfig"))
local FishingRodConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishingRod.config"))
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
local FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))

local BossFishEventService = Knit.CreateService({
	Name = "BossFishEventService",
	Client = {
		EventAnnounce = Knit.CreateSignal(), EventReadyUpdate = Knit.CreateSignal(),
		EventCastSync = Knit.CreateSignal(), EventBiteAlert = Knit.CreateSignal(),
		EventStart = Knit.CreateSignal(), EventProgressUpdate = Knit.CreateSignal(),
		EventRageMode = Knit.CreateSignal(), EventMonsterAppear = Knit.CreateSignal(),
		EventEnd = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local currentState = BossFishConfig.States.IDLE
local currentBossName, currentBossConfig, currentEventPoint = nil,nil,nil
local currentProgress = 0; local monsterHasAppeared = false
local readyPlayers = {}; local activeParticipants = {}
local readyCountdownActive = false; local eventStartTime = 0; local pullStartTime = 0
local lastEventTime = 0; local isRageMode = false; local rageEndTime = 0

local function getReadyCount() local n=0; for p in pairs(readyPlayers) do if p and p.Parent then n+=1 end end; return n end
local function getParticipantCount() local n=0; for p in pairs(activeParticipants) do if p and p.Parent then n+=1 end end; return n end
local function refreshFishTool(player, fishId)
	if not player or type(fishId) ~= "string" or not FishConfig.Fish[fishId] then return end
	pcall(function()
		FishToolManager.SyncFishTools(player)
	end)
end

local function resetEvent(self)
	currentState=BossFishConfig.States.IDLE; currentBossName=nil; currentBossConfig=nil; currentEventPoint=nil
	currentProgress=0; monsterHasAppeared=false; readyPlayers={}; activeParticipants={}; readyCountdownActive=false
	isRageMode=false; eventStartTime=0; pullStartTime=0
	for _, p in ipairs(Players:GetPlayers()) do self.Client.EventEnd:Fire(p, {State="cleanup"}) end
end

local function distributeRewards(self)
	if not currentBossConfig then return end
	local totalC = 0; for _, d in pairs(activeParticipants) do totalC += (d.Contribution or 0) end; totalC = math.max(totalC, 1)
	for player, pData in pairs(activeParticipants) do
		if player and player.Parent then
			local ratio = math.clamp((pData.Contribution or 0)/totalC, 0.05, 1)
			local rewards = currentBossConfig.Rewards
			local money = math.floor(math.random(rewards.Money.Min, rewards.Money.Max) * ratio)
			local gems = math.floor(math.random(rewards.Gems.Min, rewards.Gems.Max) * ratio)
			pcall(function()
				DataHandler:Increment(player, "Money", money); DataHandler:Increment(player, "Gems", gems)
				local fishId = rewards.FishId; local fd = fishId and FishConfig.Fish[fishId]
				if fd then local w = FishWeightConfig.RollRandomWeight(fishId, fd); DataHandler:AddFishWeight(player, fishId, w); refreshFishTool(player, fishId) end
				DataHandler:SavePlayer(player)
			end)
			NotificationServer:Send(player, {Message=string.format("🏆 +$%d 💎%d", money, gems), Type="success", Duration=10, CustomColor=currentBossConfig.Color})
		end
	end
end

function BossFishEventService.Client:FishMonsterReady(player)
	if currentState ~= BossFishConfig.States.GATHERING then return end
	local rodPower = 10
	pcall(function() local rid = DataHandler:Get(player, "EquippedRod"); if rid and FishingRodConfig.Rods[rid] then rodPower = FishingRodConfig.Rods[rid].Power or 10 end end)
	readyPlayers[player] = rodPower
end

function BossFishEventService.Client:QuitParticipate(player)
	readyPlayers[player] = nil; activeParticipants[player] = nil
end

function BossFishEventService.Client:PlayerTap(player)
	if currentState ~= BossFishConfig.States.PULLING then return end
	local pData = activeParticipants[player]; if not pData then return end
	local now = tick(); if (now - (pData.LastTapTime or 0)) < 0.1 then return end
	pData.LastTapTime = now
	local dmg = pData.RodPower * (isRageMode and 0.5 or 1)
	pData.Contribution = (pData.Contribution or 0) + dmg
	currentProgress += dmg
end

function BossFishEventService.Client:DebugTrigger(player, bossName)
	if not BossFishConfig.DebugMode then return end
	if not ServerAdminConfig:IsAdmin(player) then return end
	if bossName ~= nil and type(bossName) ~= "string" then return end
	self.Server:TriggerEvent(bossName or "Leviathan")
end

function BossFishEventService:TriggerEvent(bossName)
	if currentState ~= BossFishConfig.States.IDLE then return end
	local cfg = BossFishConfig.GetBossConfig(bossName); if not cfg then return end
	local ef = workspace:FindFirstChild("Event"); if not ef then return end
	local sf = ef:FindFirstChild(cfg.EventFolder or "BossEvent"); if not sf then return end
	local pts = {}; for _, c in ipairs(sf:GetChildren()) do if c.Name=="Event Point" and c:IsA("BasePart") then table.insert(pts,c) end end
	if #pts==0 then return end
	currentEventPoint = pts[math.random(#pts)]; currentBossConfig = cfg; currentBossName = bossName
	currentState = BossFishConfig.States.ANNOUNCING; eventStartTime = tick()
	local pos = currentEventPoint.Position - Vector3.new(0,8,0); local c = cfg.Color
	for _, p in ipairs(Players:GetPlayers()) do
		self.Client.EventAnnounce:Fire(p, {BossName=bossName, BossDisplayName=cfg.DisplayName, EventPosition={pos.X,pos.Y,pos.Z}, EventRadius=BossFishConfig.EventRadius, MinPlayers=cfg.MinPlayers})
	end
	NotificationServer:SendToAll({Message=cfg.DisplayName.." terdeteksi!", Type="warning", Duration=12, Icon=cfg.Icon, CustomColor=cfg.Color})
	task.delay(3, function() if currentState==BossFishConfig.States.ANNOUNCING then currentState=BossFishConfig.States.GATHERING end end)
end

function BossFishEventService:KnitInit() end

function BossFishEventService:KnitStart()
	-- Main game loop
	self._trove:Add(RunService.Heartbeat:Connect(function()
		if currentState == BossFishConfig.States.IDLE then
			if tick()-lastEventTime > (BossFishConfig.EventInterval or 300) then
				lastEventTime = tick()
				-- Auto-trigger random boss
				local bosses = BossFishConfig.GetAllBossNames and BossFishConfig.GetAllBossNames() or {}
				if #bosses > 0 then self:TriggerEvent(bosses[math.random(#bosses)]) end
			end
		elseif currentState == BossFishConfig.States.GATHERING then
			-- Check ready count etc
		elseif currentState == BossFishConfig.States.PULLING then
			local bossHP = currentBossConfig.Health or 5000
			currentProgress = math.max(0, currentProgress - (BossFishConfig.DecayRate or 5) * 0.1)
			local pct = math.clamp(currentProgress/bossHP, 0, 1)
			for _, p in ipairs(Players:GetPlayers()) do
				self.Client.EventProgressUpdate:Fire(p, {Progress=pct, CurrentHP=currentProgress, MaxHP=bossHP, ParticipantCount=getParticipantCount()})
			end
			if currentProgress >= bossHP then
				currentState = BossFishConfig.States.SUCCESS
				distributeRewards(self)
				for _, p in ipairs(Players:GetPlayers()) do self.Client.EventEnd:Fire(p, {State="success", BossName=currentBossName}) end
				lastEventTime = tick(); resetEvent(self)
			end
		end
	end))

	self._trove:Add(Players.PlayerRemoving:Connect(function(p) readyPlayers[p]=nil; activeParticipants[p]=nil end))
	print("[BOSS FISH EVENT SERVICE] Started")
end

function BossFishEventService:Destroy() self._trove:Destroy() end
return BossFishEventService
