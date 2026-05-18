-- REDEEM SERVICE
-- Replaces: RedeemServer.server.lua (572 lines)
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
local NotificationServer = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local TitleServer = require(script.Parent.Parent.Parent:WaitForChild("ServerScriptService"):WaitForChild("TitleServer"))
local TitleConfig = require(RS:WaitForChild("Modules"):WaitForChild("TitleConfig"))
local ServerAdminConfig = require(script.Parent.Parent:WaitForChild("ServerAdminConfig"))
local ShopConfig = require(RS:WaitForChild("Modules"):WaitForChild("ShopConfig"))
local DataStoreConfig = require(RS:WaitForChild("Modules"):WaitForChild("DataStoreConfig"))
local ProfileStoreDataStoreAdapter = require(script.Parent.Parent:WaitForChild("ProfileStoreDataStoreAdapter"))
local RedeemCodesStore = ProfileStoreDataStoreAdapter:GetStore(DataStoreConfig.RedeemCodes)

local function withRetry(fn)
	return Promise.retry(function() return Promise.try(fn) end, 3)
end

local RedeemService = Knit.CreateService({ Name = "RedeemService", Client = {}, _trove = Janitor.new() })

local redeemCooldowns = {} -- { [userId] = lastTime }
local getAllCodesCooldowns = {} -- { [userId] = lastTime }
local REDEEM_COOLDOWN = 10
local GET_ALL_CODES_COOLDOWN = 15
local MAX_CODE_LENGTH = 40

local function isAdmin(player)
	return ServerAdminConfig:IsAdmin(player)
end

local function getCodeData(codeId) local ok, r = pcall(function() return RedeemCodesStore:GetAsync(codeId) end); return ok and r or nil end

local function createCodeData(codeId, data)
	local created = false
	pcall(function() RedeemCodesStore:UpdateAsync(codeId, function(e) if e ~= nil then return e end; created=true; return data end) end)
	return created
end

local function trackCode(cs)
	pcall(function() RedeemCodesStore:UpdateAsync("RedeemCodes_Tracking", function(e) local l = type(e)=="table" and e or {}; if not table.find(l,cs) then table.insert(l,cs) end; return l end) end)
end

local function claimCodeUse(codeId, userId)
	local uk = tostring(userId)
	return withRetry(function()
		return RedeemCodesStore:UpdateAsync(codeId, function(e)
			if type(e) ~= "table" then return e end
			e.CurrentUses = tonumber(e.CurrentUses) or 0; e.MaxUses = math.max(tonumber(e.MaxUses) or 1, 1)
			e.RedeemedUsers = type(e.RedeemedUsers) == "table" and e.RedeemedUsers or {}
			if e.RedeemedUsers[uk] then return e end
			if e.CurrentUses >= e.MaxUses then return e end
			e.CurrentUses += 1; e.RedeemedUsers[uk] = os.time(); return e
		end)
	end):andThen(function(r)
		if type(r) ~= "table" then return "invalid", nil end
		if type(r.RedeemedUsers) == "table" and r.RedeemedUsers[uk] then return "claimed", r end
		if (r.CurrentUses or 0) >= (r.MaxUses or 1) then return "full", r end
		return "invalid", r
	end)
end

function RedeemService.Client:CheckAdmin(player) return isAdmin(player) end

function RedeemService.Client:CreateCode(player, codeString, rewardType, rewardValue, maxUses)
	if not isAdmin(player) then return end
	if not codeString or codeString == "" or not rewardType or not rewardValue then return end
	maxUses = math.max(math.floor(tonumber(maxUses) or 1), 1)
	return withRetry(function()
		return RedeemCodesStore:GetAsync(codeString)
	end):andThen(function(existing)
		if existing then
			NotificationServer:Send(player, {Message="Code already exists!", Type="error", Duration=3})
			return
		end
		return withRetry(function()
			local created = false
			RedeemCodesStore:UpdateAsync(codeString, function(e)
				if e ~= nil then return e end
				created = true
				return {CodeId=codeString, RewardType=rewardType, RewardValue=rewardValue, MaxUses=maxUses, CurrentUses=0, RedeemedUsers={}, CreatedBy=player.UserId, CreatedAt=os.time()}
			end)
			return created
		end):andThen(function(created)
			if not created then return end
			Promise.try(function()
				RedeemCodesStore:UpdateAsync("RedeemCodes_Tracking", function(e)
					local l = type(e)=="table" and e or {}
					if not table.find(l, codeString) then table.insert(l, codeString) end
					return l
				end)
			end)
			NotificationServer:Send(player, {Message=string.format("Code '%s' created!", codeString), Type="success", Duration=5, Icon="🎁"})
		end)
	end):catch(function(err)
		warn("[REDEEM] CreateCode gagal:", tostring(err))
		NotificationServer:Send(player, {Message="Server error while creating the code.", Type="error", Duration=3})
	end)
end

function RedeemService.Client:RedeemCode(player, codeString)
	if type(codeString) ~= "string" or codeString == "" or #codeString > MAX_CODE_LENGTH then return end
	local now = os.clock()
	if redeemCooldowns[player.UserId] and (now - redeemCooldowns[player.UserId]) < REDEEM_COOLDOWN then
		NotificationServer:Send(player, {Message="Please wait before redeeming again.", Type="warning", Duration=3})
		return
	end
	redeemCooldowns[player.UserId] = now
	return withRetry(function()
		return RedeemCodesStore:GetAsync(codeString)
	end):andThen(function(cd)
		if not cd then return Promise.reject("invalid_code") end
		if DataHandler:ArrayContains(player, "RedeemedCodes", codeString) then return Promise.reject("already_redeemed") end
		return claimCodeUse(codeString, player.UserId):andThen(function(status, claimed)
			if status == "invalid" then return Promise.reject("invalid_code") end
			if status == "full" then return Promise.reject("code_full") end
			cd = claimed or cd; local rt, rv = cd.RewardType, cd.RewardValue; local msg = ""
			if rt == "Title" then
				if not DataHandler:ArrayContains(player, "UnlockedTitles", rv) then DataHandler:AddToArray(player, "UnlockedTitles", rv) end
				DataHandler:Set(player, "EquippedTitle", rv); msg = "Title: "..rv
				task.spawn(function() task.wait(0.5); TitleServer:BroadcastTitle(player, rv) end)
			elseif rt == "Aura" then if not DataHandler:ArrayContains(player, "OwnedAuras", rv) then DataHandler:AddToArray(player, "OwnedAuras", rv) end; msg = "Aura: "..rv
			elseif rt == "Tool" then if not DataHandler:ArrayContains(player, "OwnedTools", rv) then DataHandler:AddToArray(player, "OwnedTools", rv) end; msg = "Tool: "..rv
			elseif rt == "Money" then DataHandler:Increment(player, "Money", rv); msg = "$"..rv end
			DataHandler:AddToArray(player, "RedeemedCodes", codeString); DataHandler:SavePlayer(player)
			NotificationServer:Send(player, {Message="Code redeemed! You received: "..msg, Type="success", Duration=5, Icon="🎁"})
		end)
	end):catch(function(reason)
		local msgs = {
			invalid_code = "Invalid code!",
			already_redeemed = "Already redeemed!",
			code_full = "Code fully redeemed!",
		}
		NotificationServer:Send(player, {Message=msgs[tostring(reason)] or "Server error!", Type="error", Duration=3})
	end)
end

function RedeemService.Client:GetRewardOptions(player, rewardType)
	if not isAdmin(player) then return {} end
	if rewardType == "Title" then
		local t = {}
		if TitleConfig.FishermanTitles then for _, ti in ipairs(TitleConfig.FishermanTitles) do table.insert(t, {Id=ti.Name, Name=ti.DisplayName, Color=ti.Color}) end end
		if TitleConfig.SpecialTitles then for tid, td in pairs(TitleConfig.SpecialTitles) do if tid ~= "Admin" then table.insert(t, {Id=tid, Name=td.DisplayName, Color=td.Color}) end end end
		return t
	elseif rewardType == "Aura" then
		local a = {}; if ShopConfig.Auras then for _, au in ipairs(ShopConfig.Auras) do table.insert(a, {Id=au.AuraId, Name=au.Title.." - $"..au.Price}) end end; return a
	elseif rewardType == "Tool" then
		local tl = {}; if ShopConfig.Tools then for _, to in ipairs(ShopConfig.Tools) do table.insert(tl, {Id=to.ToolId, Name=to.Title.." - $"..to.Price}) end end; return tl
	elseif rewardType == "Money" then
		local RC = require(RS:WaitForChild("Modules"):WaitForChild("RedeemConfig"))
		local m = {}; for _, amt in ipairs(RC.MoneyOptions) do table.insert(m, {Id=tostring(amt), Name="$"..amt, Value=amt}) end; return m
	end
	return {}
end

function RedeemService.Client:GetAllCodes(player)
	if not isAdmin(player) then return {} end
	local now = os.clock()
	if getAllCodesCooldowns[player.UserId] and (now - getAllCodesCooldowns[player.UserId]) < GET_ALL_CODES_COOLDOWN then
		return {}
	end
	getAllCodesCooldowns[player.UserId] = now
	local ok, cl = pcall(function() return RedeemCodesStore:GetAsync("RedeemCodes_Tracking") or {} end)
	if not ok then return {} end
	local all = {}
	for _, cs in ipairs(cl) do local cd = getCodeData(cs); if cd then table.insert(all, {Code=cs, Type=cd.RewardType, Reward=cd.RewardValue, CurrentUses=cd.CurrentUses, MaxUses=cd.MaxUses, Remaining=cd.MaxUses-cd.CurrentUses}) end end
	return all
end

function RedeemService:KnitInit() end
function RedeemService:KnitStart()
	self._trove:Add(Players.PlayerRemoving:Connect(function(player)
		redeemCooldowns[player.UserId] = nil
		getAllCodesCooldowns[player.UserId] = nil
	end))
	print("[REDEEM SERVICE] Started")
end
function RedeemService:Destroy() self._trove:Destroy() end
return RedeemService
