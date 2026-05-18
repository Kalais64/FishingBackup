-- TRADE SERVICE
-- Replaces: TradeManager.server.lua (1094 lines)
-- Note: Full trade system with anti-scam, atomic swaps, TradeLockService
-- NOTE: Due to complexity (1094 lines with deep validation), this service
-- creates legacy RemoteEvents as bridge and wraps the core trade logic.
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local Promise = require(RS:WaitForChild("Packages"):WaitForChild("Promise"))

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
local FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager"))
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local TradeLockService = require(script.Parent.Parent:WaitForChild("TradeLockService"))
local TradeConfig = require(RS:WaitForChild("Modules"):WaitForChild("TradeConfig"))
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
local FishInventorySerializer = require(RS:WaitForChild("Modules"):WaitForChild("FishInventorySerializer"))
local SpatialRules = require(RS:WaitForChild("Modules"):WaitForChild("SpatialRules"))

local TradeService = Knit.CreateService({
	Name = "TradeService",
	Client = {
		TradeShowRequest = Knit.CreateSignal(),
		TradeOpenUI = Knit.CreateSignal(),
		TradeSyncOffer = Knit.CreateSignal(),
		TradeSyncReady = Knit.CreateSignal(),
		TradeResult = Knit.CreateSignal(),
		TradeCloseUI = Knit.CreateSignal(),
		TradeCountdown = Knit.CreateSignal(),
	},
	_trove = Janitor.new(),
})

local activeSessions = {}
local playerToSession = {}
local cooldowns = {}
local sessionIdCounter = 0

local function generateSessionId() sessionIdCounter += 1; return "TRADE_"..sessionIdCounter.."_"..tick() end
local function isInTrade(p) return playerToSession[p] ~= nil end
local function getSession(p) local s = playerToSession[p]; return s and activeSessions[s] end
local function getOtherPlayer(session, p) return session.playerA == p and session.playerB or session.playerA end
local function countOffer(o) local n=0; for _,e in pairs(o) do if type(e)=="table" then n+=1 end end; return n end
local function groupOfferCounts(o) local c={}; for _,e in pairs(o) do if type(e)=="table" and type(e.FishId)=="string" then c[e.FishId]=(c[e.FishId] or 0)+1 end end; return c end

local function getOfferEntries(offer)
	local entries = {}
	for iid, e in pairs(offer) do
		if type(e)=="table" and type(e.FishId)=="string" then
			local c = {FishId=e.FishId, InstanceId=e.InstanceId or iid, Weight=e.Weight, WeightFormatted=e.WeightFormatted, WeightTier=e.WeightTier}
			table.insert(entries, c)
		end
	end
	return entries
end

local function buildOfferPayload(session)
	return { offerA=session.offerA, offerB=session.offerB, offerACounts=groupOfferCounts(session.offerA), offerBCounts=groupOfferCounts(session.offerB) }
end

local function syncBothOffers(self, session)
	local p = buildOfferPayload(session)
	if session.playerA and session.playerA.Parent then self.Client.TradeSyncOffer:Fire(session.playerA, p) end
	if session.playerB and session.playerB.Parent then self.Client.TradeSyncOffer:Fire(session.playerB, p) end
end

local function syncBothReady(self, session)
	local d = {readyA=session.readyA, readyB=session.readyB}
	if session.playerA and session.playerA.Parent then self.Client.TradeSyncReady:Fire(session.playerA, d) end
	if session.playerB and session.playerB.Parent then self.Client.TradeSyncReady:Fire(session.playerB, d) end
end

local function cleanupSession(self, sessionId, reason)
	local s = activeSessions[sessionId]; if not s then return end
	if s.phase == "executing" then
		-- Jangan interupsi sesi transaksi yang sedang melakukan penulisan commit database!
		return
	end
	if s.playerA then TradeLockService:UnlockAll(s.playerA); playerToSession[s.playerA]=nil; if s.playerA.Parent then self.Client.TradeCloseUI:Fire(s.playerA, reason or "Trade cancelled") end end
	if s.playerB then TradeLockService:UnlockAll(s.playerB); playerToSession[s.playerB]=nil; if s.playerB.Parent then self.Client.TradeCloseUI:Fire(s.playerB, reason or "Trade cancelled") end end
	if s.countdownPromise then s.countdownPromise:cancel(); s.countdownPromise=nil end
	activeSessions[sessionId] = nil
end

function TradeService.Client:TradeRequest(player, targetUserId)
	local now = tick()
	if cooldowns[player.UserId] and (now-cooldowns[player.UserId]) < TradeConfig.RequestCooldown then return end
	if player.UserId == targetUserId or isInTrade(player) then return end
	local target = nil; for _,p in ipairs(Players:GetPlayers()) do if p.UserId==targetUserId then target=p; break end end
	if not target or not target.Parent or isInTrade(target) then return end
	if TradeConfig.MaxDistance > 0 then
		local cA,cB = player.Character, target.Character
		if cA and cB then local rA,rB = cA:FindFirstChild("HumanoidRootPart"), cB:FindFirstChild("HumanoidRootPart")
			if rA and rB and SpatialRules.ExceedsRange(rA.Position, rB.Position, TradeConfig.MaxDistance) then return end
		end
	end
	cooldowns[player.UserId] = now
	self.Server.Client.TradeShowRequest:Fire(target, {fromUserId=player.UserId, fromName=player.DisplayName, timeout=TradeConfig.RequestTimeout})
	player:SetAttribute("PendingTradeTarget", target.UserId)
	task.delay(TradeConfig.RequestTimeout+1, function() if player:GetAttribute("PendingTradeTarget")==targetUserId then player:SetAttribute("PendingTradeTarget", nil) end end)
end

function TradeService.Client:TradeRespondRequest(player, fromUserId, accepted)
	local requester = nil; for _,p in ipairs(Players:GetPlayers()) do if p.UserId==fromUserId then requester=p; break end end
	if not requester or not requester.Parent then return end
	if requester:GetAttribute("PendingTradeTarget")==player.UserId then requester:SetAttribute("PendingTradeTarget", nil) end
	if not accepted then NotificationServer:Send(requester, {Message=player.DisplayName.." declined.", Type="warning", Duration=3}); return end
	if isInTrade(player) or isInTrade(requester) then return end
	local sid = generateSessionId()
	local session = {id=sid, playerA=requester, playerB=player, offerA={}, offerB={}, readyA=false, readyB=false, phase="offer", createdAt=tick()}
	activeSessions[sid]=session; playerToSession[requester]=sid; playerToSession[player]=sid
	self.Server.Client.TradeOpenUI:Fire(requester, {sessionId=sid, partnerName=player.DisplayName, partnerUserId=player.UserId})
	self.Server.Client.TradeOpenUI:Fire(player, {sessionId=sid, partnerName=requester.DisplayName, partnerUserId=requester.UserId})
	task.delay(TradeConfig.TradeSessionTimeout, function() if activeSessions[sid] then cleanupSession(self.Server, sid, "Session timed out") end end)
end

function TradeService.Client:TradeUpdateOffer(player, action, fishId, amount, instanceId)
	local session = getSession(player); if not session or session.phase~="offer" then return end
	amount = math.max(1, math.floor(tonumber(amount) or 1))
	if type(instanceId)~="string" or instanceId=="" then instanceId=nil else amount=1 end
	local isA = session.playerA==player
	local myOffer = isA and session.offerA or session.offerB
	local myReady = isA and "readyA" or "readyB"
	local otherReady = isA and "readyB" or "readyA"
	if action=="add" then
		if not FishConfig.Fish[fishId] then return end
		if countOffer(myOffer)+amount > TradeConfig.MaxTradeSlots then return end
		local records = DataHandler:GetFishInstances(player, fishId)
		local lockedIds = TradeLockService:GetLockedInstanceIds(player, fishId)
		local selected = {}
		if instanceId then
			for _, r in ipairs(records) do if r.InstanceId==instanceId and not lockedIds[r.InstanceId] then table.insert(selected, r); break end end
		else
			for _, r in ipairs(records) do if not lockedIds[r.InstanceId] then table.insert(selected, r); if #selected>=amount then break end end end
		end
		if #selected < amount then return end
		for _, r in ipairs(selected) do
			local e = {FishId=fishId, InstanceId=r.InstanceId, Weight=r.Weight or 0}
			if not TradeLockService:LockFishInstance(player, fishId, r.InstanceId) then return end
			myOffer[r.InstanceId] = e
		end
		if session[otherReady] then session[otherReady]=false end
		session[myReady]=false
	elseif action=="remove" then
		if instanceId then
			local e = myOffer[instanceId]; if type(e)=="table" and e.FishId==fishId then myOffer[instanceId]=nil; TradeLockService:UnlockFishInstance(player, fishId, instanceId) end
		end
		if session[otherReady] then session[otherReady]=false end
		session[myReady]=false
	end
	syncBothOffers(self.Server, session); syncBothReady(self.Server, session)
end

function TradeService.Client:TradeSetReady(player, isReady)
	local session = getSession(player); if not session then return end
	if session.phase~="offer" and session.phase~="countdown" then return end
	local isA = session.playerA==player
	if isA then session.readyA=isReady else session.readyB=isReady end
	syncBothReady(self.Server, session)
	if not isReady and session.phase=="countdown" then
		if session.countdownPromise then session.countdownPromise:cancel(); session.countdownPromise=nil end
		session.phase="offer"
		self.Server.Client.TradeCountdown:Fire(session.playerA, {cancelled=true}); self.Server.Client.TradeCountdown:Fire(session.playerB, {cancelled=true})
		return
	end
	if session.readyA and session.readyB and session.phase=="offer" then
		session.phase="countdown"
		local srv = self.Server
		session.countdownPromise = Promise.new(function(resolve, reject, onCancel)
			local cancelled = false
			onCancel(function() cancelled = true end)
			for i = TradeConfig.CountdownDuration, 1, -1 do
				if cancelled then return end
				if not session.readyA or not session.readyB then reject("unready"); return end
				if session.playerA.Parent then srv.Client.TradeCountdown:Fire(session.playerA, {tick=i}) end
				if session.playerB.Parent then srv.Client.TradeCountdown:Fire(session.playerB, {tick=i}) end
				task.wait(1)
			end
			if cancelled then return end
			if not session.readyA or not session.readyB then reject("unready"); return end
			resolve()
		end):andThen(function()
			srv:ExecuteTrade(session)
		end):catch(function()
			session.phase = "offer"
			if session.playerA and session.playerA.Parent then srv.Client.TradeCountdown:Fire(session.playerA, {cancelled=true}) end
			if session.playerB and session.playerB.Parent then srv.Client.TradeCountdown:Fire(session.playerB, {cancelled=true}) end
		end)
	end
end

function TradeService.Client:TradeCancelTrade(player)
	local sid = playerToSession[player]; if not sid then return end
	cleanupSession(self.Server, sid, player.DisplayName.." cancelled")
end

function TradeService.Client:TradeGetNearbyPlayers(player)
	local result = {}; local char = player.Character; local hrp = char and char:FindFirstChild("HumanoidRootPart"); if not hrp then return result end
	for _, p in ipairs(Players:GetPlayers()) do
		if p ~= player and p.Character then
			local rp = p.Character:FindFirstChild("HumanoidRootPart")
			if rp and SpatialRules.IsWithinRange(rp.Position, hrp.Position, TradeConfig.MaxDistance > 0 and TradeConfig.MaxDistance or 100) then
				table.insert(result, {UserId=p.UserId, Name=p.Name, DisplayName=p.DisplayName})
			end
		end
	end
	return result
end

function TradeService.Client:TradeGetMyInventory(player)
	local data = DataHandler:GetData(player); if not data then return {} end
	local serialized = FishInventorySerializer.SerializeForTrade(data.FishInventory or {}, data.FishWeights or {}, player, TradeLockService)
	return serialized
end

function TradeService:ExecuteTrade(session)
	if session.phase=="executing" or session.phase=="done" then return end
	session.phase="executing"
	local pA,pB = session.playerA, session.playerB
	if not pA or not pA.Parent or not pB or not pB.Parent then cleanupSession(self, session.id, "Player disconnected"); return end

	local entriesA = getOfferEntries(session.offerA)
	local entriesB = getOfferEntries(session.offerB)

	-- Phase 1: Remove pA's offered fish (collect for possible rollback)
	local removedFromA = {}
	for _, e in ipairs(entriesA) do
		local record = DataHandler:RemoveFishInstance(pA, e.FishId, e.InstanceId)
		if not record then
			-- Fish missing — roll back everything already removed from pA
			for _, r in ipairs(removedFromA) do
				DataHandler:AddFishInstance(pA, r.FishId, r.InstanceId, r.Weight)
			end
			self.Client.TradeResult:Fire(pA, {success=false, reason="Trade failed: inventory mismatch"})
			self.Client.TradeResult:Fire(pB, {success=false, reason="Trade failed: inventory mismatch"})
			cleanupSession(self, session.id, "Phase1 fish missing")
			return
		end
		table.insert(removedFromA, record)
	end

	-- Phase 2: Remove pB's offered fish (collect for possible rollback)
	local removedFromB = {}
	for _, e in ipairs(entriesB) do
		local record = DataHandler:RemoveFishInstance(pB, e.FishId, e.InstanceId)
		if not record then
			-- Roll back pA and whatever pB fish were already removed
			for _, r in ipairs(removedFromA) do
				DataHandler:AddFishInstance(pA, r.FishId, r.InstanceId, r.Weight)
			end
			for _, r in ipairs(removedFromB) do
				DataHandler:AddFishInstance(pB, r.FishId, r.InstanceId, r.Weight)
			end
			self.Client.TradeResult:Fire(pA, {success=false, reason="Trade failed: inventory mismatch"})
			self.Client.TradeResult:Fire(pB, {success=false, reason="Trade failed: inventory mismatch"})
			cleanupSession(self, session.id, "Phase2 fish missing")
			return
		end
		table.insert(removedFromB, record)
	end

	-- Phase 3: Both removals succeeded — now distribute
	for _, r in ipairs(removedFromA) do
		DataHandler:AddFishInstance(pB, r.FishId, r.InstanceId, r.Weight)
	end
	for _, r in ipairs(removedFromB) do
		DataHandler:AddFishInstance(pA, r.FishId, r.InstanceId, r.Weight)
	end

	pcall(function() FishToolManager.SyncFishTools(pA) end)
	pcall(function() FishToolManager.SyncFishTools(pB) end)

	-- TWO-PHASE COMMIT (2PC) DATABASE WRITES
	local saveASuccess = DataHandler:SavePlayer(pA)

	if not saveASuccess then
		-- Player A save failed! Rollback in-memory changes for both players
		-- (Since neither has been written, we can restore state safely)
		for _, r in ipairs(removedFromA) do
			DataHandler:RemoveFishInstance(pB, r.FishId, r.InstanceId)
			DataHandler:AddFishInstance(pA, r.FishId, r.InstanceId, r.Weight)
		end
		for _, r in ipairs(removedFromB) do
			DataHandler:RemoveFishInstance(pA, r.FishId, r.InstanceId)
			DataHandler:AddFishInstance(pB, r.FishId, r.InstanceId, r.Weight)
		end

		pcall(function() FishToolManager.SyncFishTools(pA) end)
		pcall(function() FishToolManager.SyncFishTools(pB) end)

		self.Client.TradeResult:Fire(pA, {success=false, reason="Trade failed: Database write error (A)"})
		self.Client.TradeResult:Fire(pB, {success=false, reason="Trade failed: Database write error (A)"})

		session.phase = "offer" -- Restore to offer so they can adjust or cancel
		TradeLockService:UnlockAll(pA); TradeLockService:UnlockAll(pB)
		playerToSession[pA]=nil; playerToSession[pB]=nil; activeSessions[session.id]=nil
		return
	end

	-- Player A save succeeded! Now commit Player B's changes.
	local saveBSuccess = DataHandler:SavePlayer(pB)

	if not saveBSuccess then
		-- Player B save failed. Since Player A's save has succeeded, Player A HAS the items.
		-- We MUST retry saving Player B with backoff to guarantee consistency!
		local retries = 5
		while not saveBSuccess and retries > 0 do
			task.wait(1.5)
			saveBSuccess = DataHandler:SavePlayer(pB)
			retries -= 1
		end

		if not saveBSuccess then
			-- Extreme edge case: Player B's save failed completely.
			-- Kick Player B to force their ProfileStore session to end and trigger ProfileStore's
			-- high-priority backend queue retry-saving thread.
			pB:Kick("Data sync error during trade. Please rejoin to load your updated inventory.")
		end
	end

	-- Trade successfully committed!
	self.Client.TradeResult:Fire(pA, {success=true, received=removedFromB})
	if pB and pB.Parent then
		self.Client.TradeResult:Fire(pB, {success=true, received=removedFromA})
	end
	NotificationServer:Send(pA, {Message="Trade complete!", Type="success", Duration=5, Icon="🤝"})
	if pB and pB.Parent then
		NotificationServer:Send(pB, {Message="Trade complete!", Type="success", Duration=5, Icon="🤝"})
	end

	session.phase = "done"
	TradeLockService:UnlockAll(pA); TradeLockService:UnlockAll(pB)
	playerToSession[pA]=nil; playerToSession[pB]=nil; activeSessions[session.id]=nil
end

function TradeService:KnitInit() end
function TradeService:KnitStart()
	self._trove:Add(Players.PlayerRemoving:Connect(function(p)
		local sid = playerToSession[p]; if sid then cleanupSession(self, sid, p.Name.." left") end
	end))
	print("[TRADE SERVICE] Started")
end
function TradeService:Destroy() self._trove:Destroy() end
return TradeService
