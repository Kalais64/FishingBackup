-- BOSS FISH EVENT SERVICE
-- Replaces: BossFishEventServer.server.lua (1072 lines)
-- Co-op boss fish event with phases: Announce -> Gather -> Cast -> Pull -> Reward
-- Due to extreme complexity, this is a Knit wrapper with core phase logic
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RS = ReplicatedStorage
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

local function broadcastReadyStatus(self)
	if not currentBossConfig then return end
	local minP = currentBossConfig.MinPlayers or 3
	local readyCount = getReadyCount()
	if BossFishConfig.DebugMode and readyCount > 0 then
		readyCount = math.max(readyCount, minP)
	end
	local data = {
		ReadyCount = readyCount,
		MinPlayers = minP,
		MaxPlayers = BossFishConfig.MaxPlayers or 10,
		BossName = currentBossName,
	}
	for _, p in ipairs(Players:GetPlayers()) do
		self.Client.EventReadyUpdate:Fire(p, data)
	end
end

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
	pcall(function()
		local activeSpawns = ReplicatedStorage:FindFirstChild("ActiveSpawns")
		local fishMonsterFolder = activeSpawns and activeSpawns:FindFirstChild("Fish_Monster")
		if fishMonsterFolder then
			fishMonsterFolder:ClearAllChildren()
		end
	end)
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
	broadcastReadyStatus(self.Server)
end

function BossFishEventService.Client:QuitParticipate(player)
	readyPlayers[player] = nil; activeParticipants[player] = nil
	broadcastReadyStatus(self.Server)
end

function BossFishEventService.Client:PlayerTap(player)
	if currentState ~= BossFishConfig.States.PULLING then return end
	local pData = activeParticipants[player]; if not pData then return end

	-- Verifikasi jarak pemain saat menekan/tapping untuk mencegah eksploitasi dari jauh
	if currentEventPoint then
		local char = player.Character
		local hrp = char and char:FindFirstChild("HumanoidRootPart")
		if not hrp or (hrp.Position - currentEventPoint.Position).Magnitude > BossFishConfig.EventRadius then
			activeParticipants[player] = nil
			self.Server.Client.EventEnd:Fire(player, {State = "cleanup"})
			NotificationServer:Send(player, {Message = "You are too far from the Boss Event!", Type = "error", Duration = 5})
			return
		end
	end

	local now = tick(); if (now - (pData.LastTapTime or 0)) < 0.1 then return end
	pData.LastTapTime = now
	local dmg = pData.RodPower * (isRageMode and 0.5 or 1)
	if BossFishConfig.DebugMode then
		local bossHealth = currentBossConfig.Health or 5000
		dmg = bossHealth * 0.018
	end
	pData.Contribution = (pData.Contribution or 0) + dmg
	currentProgress += dmg
end

function BossFishEventService.Client:DebugTrigger(player, bossName)
	if not BossFishConfig.DebugMode then return end
	if not ServerAdminConfig:IsAdmin(player) then return end
	if bossName ~= nil and type(bossName) ~= "string" then return end

	if currentState ~= BossFishConfig.States.IDLE then
		resetEvent(self.Server)
		task.wait(0.05) -- Jeda singkat agar pembersihan tereplikasi dengan baik ke client
	end

	if not bossName then
		local bosses = BossFishConfig.GetBossNames()
		if #bosses > 0 then
			bossName = bosses[math.random(#bosses)]
		end
	end

	self.Server:TriggerEvent(bossName or "Limadon")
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
	local pos = currentEventPoint.Position - Vector3.new(0,8,0)
	local c = cfg.Color
	local ac = cfg.AccentColor or Color3.fromRGB(255, 255, 255)
	for _, p in ipairs(Players:GetPlayers()) do
		self.Client.EventAnnounce:Fire(p, {
			BossName = bossName,
			BossDisplayName = cfg.DisplayName,
			BossDescription = cfg.Description or "",
			BossIcon = cfg.Icon or "👾",
			BossDifficulty = cfg.Difficulty or 1,
			BossColor = {c.R, c.G, c.B},
			BossAccentColor = {ac.R, ac.G, ac.B},
			EventPosition = {pos.X, pos.Y, pos.Z},
			EventRadius = BossFishConfig.EventRadius,
			GatherTime = BossFishConfig.GatherTime or 120,
			MinPlayers = cfg.MinPlayers or 3,
		})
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
			local readyCount = getReadyCount()
			local minP = currentBossConfig.MinPlayers or 3
			if BossFishConfig.DebugMode and readyCount > 0 then
				readyCount = math.max(readyCount, minP)
			end
			if readyCount >= minP then
				if not readyCountdownActive then
					readyCountdownActive = true
					readyCountdownEnd = tick() + (BossFishConfig.ReadyCountdown or 5)
				elseif tick() >= readyCountdownEnd then
					readyCountdownActive = false
					currentState = BossFishConfig.States.WAITING_BITE
					local pos = currentEventPoint.Position
					for player, rodPower in pairs(readyPlayers) do
						if player and player.Parent then
							activeParticipants[player] = {
								RodPower = rodPower,
								Contribution = 0,
								LastTapTime = 0,
							}
							self.Client.EventCastSync:Fire(player, {
								TargetPosition = {pos.X, pos.Y, pos.Z},
								BossName = currentBossName,
							})
						end
					end
					-- Bite wait (brief delay before pull)
					task.delay(2, function()
						if currentState == BossFishConfig.States.WAITING_BITE then
							currentState = BossFishConfig.States.PULLING
							currentProgress = 0
							pullStartTime = tick()
							local bossHP = currentBossConfig.Health or 5000
							local pullTime = currentBossConfig.PullTime or 30
							local c = currentBossConfig.Color
							for _, p in ipairs(Players:GetPlayers()) do
								self.Client.EventBiteAlert:Fire(p, { BossName = currentBossName })
							end
							task.wait(0.5)
							for _, p in ipairs(Players:GetPlayers()) do
								self.Client.EventStart:Fire(p, {
									BossName = currentBossName,
									BossHealth = bossHP,
									PullTime = pullTime,
									ParticipantCount = getParticipantCount(),
									BossColor = {c.R, c.G, c.B},
									BossIcon = currentBossConfig.Icon or "👾",
									EventPosition = {pos.X, pos.Y, pos.Z},
								})
							end
						end
					end)
				end
			end
		elseif currentState == BossFishConfig.States.PULLING then
			-- Pengecekan jarak berkala untuk semua partisipan aktif
			for participant, pData in pairs(activeParticipants) do
				if participant and participant.Parent then
					local char = participant.Character
					local hrp = char and char:FindFirstChild("HumanoidRootPart")
					local tooFar = true
					if hrp and currentEventPoint then
						local dist = (hrp.Position - currentEventPoint.Position).Magnitude
						if dist <= BossFishConfig.EventRadius then
							tooFar = false
						end
					end
					if tooFar then
						activeParticipants[participant] = nil
						self.Client.EventEnd:Fire(participant, {State = "cleanup"})
						NotificationServer:Send(participant, {Message = "You moved too far from the Boss Event!", Type = "error", Duration = 5})
					end
				else
					activeParticipants[participant] = nil
				end
			end

			local bossHP = currentBossConfig.Health or 5000
			local pullTime = currentBossConfig.PullTime or 30
			local elapsed = tick() - pullStartTime

			-- Time expired fail condition
			if elapsed >= pullTime then
				currentState = BossFishConfig.States.FAILED
				for _, p in ipairs(Players:GetPlayers()) do
					self.Client.EventEnd:Fire(p, {State="failed", Reason="time_expired", BossName=currentBossName})
				end
				lastEventTime = tick()
				resetEvent(self)
				return
			end

			-- Apply decay rate
			local decayRate = BossFishConfig.DecayRate or 15
			if BossFishConfig.DebugMode then
				decayRate = 0 -- No decay leak during debug mode
			end
			currentProgress = math.max(0, currentProgress - (decayRate * 0.1))

			local pct = math.clamp(currentProgress/bossHP, 0, 1)

			-- Trigger 3D Monster Appearance
			if not monsterHasAppeared and pct >= (BossFishConfig.MonsterAppearProgress or 0.01) then
				monsterHasAppeared = true
				local pos = currentEventPoint.Position
				
				-- Replicate the model to ActiveSpawns.Fish_Monster for client access
				local success, err = pcall(function()
					local ServerStorage = game:GetService("ServerStorage")
					local ServerAssets = ServerStorage:FindFirstChild("ServerAssets")
					local sourceFolder = ServerAssets and (ServerAssets:FindFirstChild("Fish_Monster") or ServerAssets:FindFirstChild("FishModels"))
					local bossTemplate = sourceFolder and sourceFolder:FindFirstChild(currentBossConfig.ModelFolder)
					if bossTemplate then
						local activeSpawns = ReplicatedStorage:FindFirstChild("ActiveSpawns")
						if not activeSpawns then
							activeSpawns = Instance.new("Folder")
							activeSpawns.Name = "ActiveSpawns"
							activeSpawns.Parent = ReplicatedStorage
						end
						local fishMonsterFolder = activeSpawns:FindFirstChild("Fish_Monster")
						if not fishMonsterFolder then
							fishMonsterFolder = Instance.new("Folder")
							fishMonsterFolder.Name = "Fish_Monster"
							fishMonsterFolder.Parent = activeSpawns
						end
						-- Remove existing if any
						local old = fishMonsterFolder:FindFirstChild(currentBossConfig.ModelFolder)
						if old then old:Destroy() end
						local clone = bossTemplate:Clone()
						clone.Parent = fishMonsterFolder
					else
						__warn("[BOSS FISH EVENT SERVICE] Source folder or boss template not found for: " .. tostring(currentBossConfig.ModelFolder))
					end
				end)
				if not success then
					__warn("[BOSS FISH EVENT SERVICE] Error replicating boss model to ReplicatedStorage: " .. tostring(err))
				end

				for _, p in ipairs(Players:GetPlayers()) do
					self.Client.EventMonsterAppear:Fire(p, {
						BossName = currentBossName,
						ModelFolder = currentBossConfig.ModelFolder,
						ModelScale = currentBossConfig.ModelScale or 1,
						ModelOffset = {
							currentBossConfig.ModelOffset.X,
							currentBossConfig.ModelOffset.Y,
							currentBossConfig.ModelOffset.Z
						},
						Animations = currentBossConfig.Animations or {},
						AttackInterval = currentBossConfig.AttackInterval or {Min=5, Max=8},
						VfxName = currentBossConfig.VfxName or "",
						EventPosition = {pos.X, pos.Y, pos.Z},
					})
				end
			end

			for _, p in ipairs(Players:GetPlayers()) do
				self.Client.EventProgressUpdate:Fire(p, {
					Progress = pct,
					CurrentHP = currentProgress,
					MaxHP = bossHP,
					TimeRemaining = math.max(0, pullTime - elapsed),
					ParticipantCount = getParticipantCount()
				})
			end

			-- Win condition
			if currentProgress >= bossHP then
				currentState = BossFishConfig.States.SUCCESS
				distributeRewards(self)
				local stats = {}
				for player, pData in pairs(activeParticipants) do
					if player and player.Parent then
						table.insert(stats, {
							Name = player.Name,
							UserId = player.UserId,
							Contribution = math.floor(pData.Contribution or 0)
						})
					end
				end
				table.sort(stats, function(a,b) return a.Contribution > b.Contribution end)
				for _, p in ipairs(Players:GetPlayers()) do
					self.Client.EventEnd:Fire(p, {
						State = "success",
						BossName = currentBossName,
						BossDisplayName = currentBossConfig.DisplayName,
						BossColor = {currentBossConfig.Color.R, currentBossConfig.Color.G, currentBossConfig.Color.B},
						Stats = stats,
						TotalContrib = math.floor(currentProgress)
					})
				end
				lastEventTime = tick()
				resetEvent(self)
			end
		end
	end))

	self._trove:Add(Players.PlayerRemoving:Connect(function(p) readyPlayers[p]=nil; activeParticipants[p]=nil end))
	print("[BOSS FISH EVENT SERVICE] Started")
end

function BossFishEventService:Destroy() self._trove:Destroy() end
return BossFishEventService
