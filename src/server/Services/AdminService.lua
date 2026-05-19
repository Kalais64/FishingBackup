-- ADMIN SERVICE
-- Replaces: AdminServer.server.lua (1469 lines) + AdminLogInit.server.lua (21 lines)
-- Note: Admin commands, ban system, leaderboard management, title control
local RS = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))
local Promise = require(RS:WaitForChild("Packages"):WaitForChild("Promise"))
local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))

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

local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local TitleServer = require(script.Parent.Parent:WaitForChild("TitleServer"))
local AdminLogServer = require(script.Parent.Parent:WaitForChild("AdminLogService"))
local TitleConfig = require(RS:WaitForChild("Modules"):WaitForChild("TitleConfig"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))
local DataStoreConfig = require(RS:WaitForChild("Modules"):WaitForChild("DataStoreConfig"))
local FishConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishConfig"))
local FishWeightConfig = require(RS:WaitForChild("Modules"):WaitForChild("FishWeightConfig"))
local TutorialConfig = require(RS:WaitForChild("Modules"):WaitForChild("TutorialConfig"))
local FishToolManager = require(script.Parent.Parent:WaitForChild("FishToolManager"))
local ProfileStoreDataStoreAdapter = require(script.Parent.Parent:WaitForChild("ProfileStoreDataStoreAdapter"))

local AdminService = Knit.CreateService({
	Name = "AdminService",
	Client = {},
	_trove = Janitor.new(),
})

local BanDataStore = ProfileStoreDataStoreAdapter:GetStore(DataStoreConfig.BanList)
local BannedUsersCache = {}; local frozenPlayers = {}
local TUTORIAL_STEP_FIELD = "FishingTutorialStep"
local TUTORIAL_DONE_STEP = TutorialConfig.DoneStep or 10

local function isAdmin(uid) return ServerAdminConfig:IsAdmin(uid) end
local function isPrimaryAdmin(uid) return ServerAdminConfig:IsPrimaryAdmin(uid) end

local function applyAdminAttributes(player)
	local isPrimary = ServerAdminConfig:IsPrimaryAdmin(player)
	local isSecondary = ServerAdminConfig:IsSecondaryAdmin(player)
	local isAdminVal = isPrimary or isSecondary or ServerAdminConfig:IsAdmin(player)

	player:SetAttribute("IsAdmin", isAdminVal)
	player:SetAttribute("IsPrimaryAdmin", isPrimary)
	player:SetAttribute("AdminAccess", isPrimary and "Primary" or (isSecondary and "Secondary" or ""))

	return {
		IsAdmin = isAdminVal,
		IsPrimaryAdmin = isPrimary,
	}
end

local function withRetry(fn)
	return Promise.retry(function() return Promise.try(fn) end, 3)
end

local function refreshFishTool(player, fishId)
	if not player or type(fishId) ~= "string" or not FishConfig.Fish[fishId] then return end
	pcall(function()
		FishToolManager.SyncFishTools(player)
	end)
end
local function isPlayerBanned(uid)
	if BannedUsersCache[uid] ~= nil then return BannedUsersCache[uid] end
	local ok,r = pcall(function() return BanDataStore:GetAsync(tostring(uid)) end)
	if ok and r then BannedUsersCache[uid]=true; return true end; BannedUsersCache[uid]=false; return false
end
local function banPlayer(uid, by, reason)
	return withRetry(function()
		BanDataStore:SetAsync(tostring(uid), {BannedAt=os.time(), BannedBy=by, Reason=reason or ""})
	end):andThen(function()
		BannedUsersCache[uid] = true
		return true
	end):catch(function(err)
		warn("[ADMIN] Ban DataStore gagal untuk", uid, ":", tostring(err))
		return false
	end)
end
local function unbanPlayer(uid)
	return withRetry(function()
		BanDataStore:RemoveAsync(tostring(uid))
	end):andThen(function()
		BannedUsersCache[uid] = false
		return true
	end):catch(function(err)
		warn("[ADMIN] Unban DataStore gagal untuk", uid, ":", tostring(err))
		return false
	end)
end

-- Client Methods
function AdminService.Client:KickPlayer(admin, targetUserId)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t then return end
	local n=t.Name; t:Kick("Kicked by administrator")
	AdminLogServer:Log(admin.UserId, admin.Name, "kick", {UserId=targetUserId, Name=n}, "")
end

function AdminService.Client:BanPlayer(admin, targetUserId)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); local n = t and t.Name or "Unknown"
	banPlayer(targetUserId, admin.Name, "Banned by admin"):andThen(function(success)
		if success then
			if t and t.Parent then t:Kick("Permanently banned.") end
			AdminLogServer:Log(admin.UserId, admin.Name, "ban", {UserId=targetUserId, Name=n}, "Permanent")
		end
	end)
end

function AdminService.Client:UnbanPlayer(admin, targetUserId)
	if not isAdmin(admin.UserId) then return end
	unbanPlayer(targetUserId):andThen(function()
		AdminLogServer:Log(admin.UserId, admin.Name, "unban", {UserId=targetUserId}, "")
	end)
end

function AdminService.Client:TeleportHere(admin, targetUserId)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t or not t.Character or not admin.Character then return end
	local tr,ar = t.Character:FindFirstChild("HumanoidRootPart"), admin.Character:FindFirstChild("HumanoidRootPart")
	if tr and ar then tr.CFrame = ar.CFrame * CFrame.new(0,0,-5) end
end

function AdminService.Client:TeleportTo(admin, targetUserId)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t or not t.Character or not admin.Character then return end
	local tr,ar = t.Character:FindFirstChild("HumanoidRootPart"), admin.Character:FindFirstChild("HumanoidRootPart")
	if tr and ar then ar.CFrame = tr.CFrame * CFrame.new(0,0,5) end
end

function AdminService.Client:FreezePlayer(admin, targetUserId, shouldFreeze)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t or not t.Character then return end
	local hum = t.Character:FindFirstChild("Humanoid"); if not hum then return end
	if shouldFreeze then
		frozenPlayers[targetUserId] = {ws=hum.WalkSpeed, jp=hum.JumpPower}; hum.WalkSpeed=0; hum.JumpPower=0
		task.delay(180, function() if frozenPlayers[targetUserId] and t.Character then local h=t.Character:FindFirstChild("Humanoid"); if h then h.WalkSpeed=frozenPlayers[targetUserId].ws; h.JumpPower=frozenPlayers[targetUserId].jp; frozenPlayers[targetUserId]=nil end end end)
	elseif frozenPlayers[targetUserId] then
		hum.WalkSpeed=frozenPlayers[targetUserId].ws; hum.JumpPower=frozenPlayers[targetUserId].jp; frozenPlayers[targetUserId]=nil
	end
end

function AdminService.Client:KillPlayer(admin, targetUserId)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t or not t.Character then return end
	local h = t.Character:FindFirstChild("Humanoid"); if h then h.Health = 0 end
end

function AdminService.Client:SetSpeed(admin, targetUserId, mult)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t or not t.Character then return end
	local h = t.Character:FindFirstChild("Humanoid"); if h then h.WalkSpeed = 16*mult end
end

function AdminService.Client:SetGravity(admin, targetUserId, gravityValue)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t or not t.Character then return end
	local root = t.Character:FindFirstChild("HumanoidRootPart")
	if root then root:SetAttribute("AdminGravity", tonumber(gravityValue) or workspace.Gravity) end
end

function AdminService.Client:SetPlayerTitle(admin, targetUserId, titleName)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t then return end
	TitleServer:SetTitle(t, titleName, "admin", true)
	AdminLogServer:Log(admin.UserId, admin.Name, "set_title", {UserId=targetUserId, Name=t.Name}, "Title: "..titleName)
end

function AdminService.Client:GiveTitle(admin, targetUserId, titleName)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t then return end
	local td = TitleConfig.SpecialTitles[titleName]; if not td or td.Givable == false then return end
	if TitleServer.UnlockTitle then TitleServer:UnlockTitle(t, titleName, "admin")
	else TitleServer:SetTitle(t, titleName, "admin", true) end
	AdminLogServer:Log(admin.UserId, admin.Name, "give_title", {UserId=targetUserId, Name=t.Name}, "Title: "..titleName)
end

function AdminService.Client:GiveItems(admin, targetUserId, itemType, amount, moneyAmount)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t then return end
	if type(itemType) == "table" or type(amount) == "table" then
		local auras = type(itemType) == "table" and itemType or {}
		local tools = type(amount) == "table" and amount or {}
		local money = tonumber(moneyAmount) or 0
		for _, auraId in ipairs(auras) do
			if type(auraId) == "string" and not DataHandler:ArrayContains(t, "OwnedAuras", auraId) then
				DataHandler:AddToArray(t, "OwnedAuras", auraId)
			end
		end
		for _, toolId in ipairs(tools) do
			if type(toolId) == "string" and not DataHandler:ArrayContains(t, "OwnedTools", toolId) then
				DataHandler:AddToArray(t, "OwnedTools", toolId)
			end
		end
		if money > 0 then DataHandler:Increment(t, "Money", money) end
		DataHandler:SavePlayer(t)
		AdminLogServer:Log(admin.UserId, admin.Name, "give_items", {UserId=targetUserId, Name=t.Name}, string.format("Auras:%d Tools:%d Money:%d", #auras, #tools, money))
		return true
	end
	amount = tonumber(amount) or 0; if amount <= 0 then return end
	DataHandler:Increment(t, itemType, amount); DataHandler:SavePlayer(t)
	NotificationServer:Send(t, {Message=string.format("Admin gave you %d %s!", amount, itemType), Type="admin", Duration=5, Icon="admin"})
	AdminLogServer:Log(admin.UserId, admin.Name, "give_items", {UserId=targetUserId, Name=t.Name}, string.format("%s +%d", itemType, amount))
end

function AdminService.Client:GiveFish(admin, targetUserId, fishId, amount)
	if not isAdmin(admin.UserId) then return end
	local t = Players:GetPlayerByUserId(targetUserId); if not t then return end
	if type(fishId) == "table" then
		local addedFishIds = {}
		for _, fishEntry in ipairs(fishId) do
			local entryFishId = type(fishEntry) == "table" and fishEntry.id
			local entryAmount = type(fishEntry) == "table" and fishEntry.quantity or 1
			if type(entryFishId) == "string" and FishConfig.Fish[entryFishId] then
				entryAmount = math.clamp(tonumber(entryAmount) or 1, 1, 100)
				for _=1, entryAmount do
					local w = FishWeightConfig.RollRandomWeight(entryFishId, FishConfig.Fish[entryFishId])
					DataHandler:AddFishWeight(t, entryFishId, w)
				end
				addedFishIds[entryFishId] = true
			end
		end
		DataHandler:SavePlayer(t)
		for addedFishId in pairs(addedFishIds) do refreshFishTool(t, addedFishId) end
		AdminLogServer:Log(admin.UserId, admin.Name, "give_fish", {UserId=targetUserId, Name=t.Name}, "Multiple fish")
		return true
	end
	if not FishConfig.Fish[fishId] then return end
	amount = math.clamp(tonumber(amount) or 1, 1, 100)
	for _=1, amount do
		local w = FishWeightConfig.RollRandomWeight(fishId, FishConfig.Fish[fishId])
		DataHandler:AddFishWeight(t, fishId, w)
	end
	DataHandler:SavePlayer(t)
	refreshFishTool(t, fishId)
	AdminLogServer:Log(admin.UserId, admin.Name, "give_fish", {UserId=targetUserId, Name=t.Name}, string.format("%s x%d", fishId, amount))
end

function AdminService.Client:SendGlobalNotification(admin, targetTypeOrMessage, message)
	if not isAdmin(admin.UserId) then return end
	local msg = message or targetTypeOrMessage
	NotificationServer:SendToAll({Message=msg, Type="info", Duration=10, Icon="📢"})
	AdminLogServer:Log(admin.UserId, admin.Name, "global_notification", {}, msg)
end

function AdminService.Client:AdminEventControl(admin, action, data)
	if not isAdmin(admin.UserId) then return end
	-- Forward to BossFishEventService if needed
	local bfe = Knit.GetService("BossFishEventService")
	if bfe and action == "trigger" then bfe:TriggerEvent(data and data.BossName or "Leviathan") end
end

function AdminService.Client:GetOwnTutorialState(admin)
	if not isAdmin(admin.UserId) then return {Success=false} end
	local data = DataHandler:GetData(admin); local step = data and data[TUTORIAL_STEP_FIELD] or 1
	return {Success=true, Step=step, DoneStep=TUTORIAL_DONE_STEP, Completed=step>=TUTORIAL_DONE_STEP}
end

function AdminService.Client:ResetOwnTutorial(admin)
	if not isAdmin(admin.UserId) then return {Success=false} end
	DataHandler:Set(admin, TUTORIAL_STEP_FIELD, 1); DataHandler:SavePlayer(admin)
	admin:SetAttribute(TUTORIAL_STEP_FIELD, 1)
	return {Success=true, Step=1}
end

function AdminService.Client:GetAdminLogs(admin, filter, adminFilter)
	if not isPrimaryAdmin(admin.UserId) then return { success = false, message = "Access denied" } end
	return AdminLogServer:GetLogs(admin, filter, adminFilter)
end

function AdminService.Client:GetAdminList(admin)
	if not isPrimaryAdmin(admin.UserId) then return { success = false, message = "Access denied" } end
	return AdminLogServer:GetAdminList(admin)
end

function AdminService.Client:GetLeaderboard(admin, leaderboardType, limit)
	if not isAdmin(admin.UserId) then return {} end
	local ok, service = pcall(function() return Knit.GetService("LeaderboardService") end)
	if ok and service and service.Client and type(service.Client.GetLeaderboard) == "function" then
		return service.Client:GetLeaderboard(admin, leaderboardType, limit)
	end
	return {}
end

function AdminService.Client:SearchLeaderboard(admin, username)
	if not isAdmin(admin.UserId) then return {} end
	return { Success = false, Results = {}, Message = "Leaderboard search is not available" }
end

function AdminService.Client:DeleteLeaderboard(admin, targetUserId, leaderboardType)
	if not isPrimaryAdmin(admin.UserId) then return false end
	AdminLogServer:Log(admin.UserId, admin.Name, "delete_leaderboard", { UserId = targetUserId }, tostring(leaderboardType or ""))
	return true
end

-- Check admin status from client
function AdminService.Client:CheckAdmin(player)
	return applyAdminAttributes(player)
end

function AdminService:KnitInit() end
function AdminService:KnitStart()
	local function onPlayerAdded(p)
		applyAdminAttributes(p)

		withRetry(function()
			return BanDataStore:GetAsync(tostring(p.UserId))
		end):andThen(function(r)
			if r then
				BannedUsersCache[p.UserId] = true
				if p.Parent then p:Kick("Permanently banned.") end
			else
				BannedUsersCache[p.UserId] = false
			end
		end):catch(function()
			BannedUsersCache[p.UserId] = false
		end)
	end

	self._trove:Add(Players.PlayerAdded:Connect(onPlayerAdded))
	for _, p in ipairs(Players:GetPlayers()) do
		task.spawn(onPlayerAdded, p)
	end

	self._trove:Add(Players.PlayerRemoving:Connect(function(p) frozenPlayers[p.UserId]=nil end))
	print("[ADMIN SERVICE] Started")
end
function AdminService:Destroy() self._trove:Destroy() end
return AdminService
