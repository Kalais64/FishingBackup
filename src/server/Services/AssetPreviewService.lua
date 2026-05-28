-- ASSET PREVIEW SERVICE
-- Dynamically replicates 3D models from ServerStorage to ReplicatedStorage on-demand for client ViewportFrames.

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerStorage = game:GetService("ServerStorage")
local Players = game:GetService("Players")

local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 10)
local BossFishConfig = modulesFolder and require(modulesFolder:WaitForChild("BossFishConfig"))

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

local AssetPreviewService = Knit.CreateService({
	Name = "AssetPreviewService",
	Client = {},
	_trove = Janitor.new(),
})

local ServerAssets = ServerStorage:WaitForChild("ServerAssets")
local ActiveSpawns = ReplicatedStorage:FindFirstChild("ActiveSpawns")
if not ActiveSpawns then
	ActiveSpawns = Instance.new("Folder")
	ActiveSpawns.Name = "ActiveSpawns"
	ActiveSpawns.Parent = ReplicatedStorage
end

local PreviewsFolder = ActiveSpawns:FindFirstChild("Previews")
if not PreviewsFolder then
	PreviewsFolder = Instance.new("Folder")
	PreviewsFolder.Name = "Previews"
	PreviewsFolder.Parent = ActiveSpawns
end

local FloatersFolder = ActiveSpawns:FindFirstChild("Floaters")
if not FloatersFolder then
	FloatersFolder = Instance.new("Folder")
	FloatersFolder.Name = "Floaters"
	FloatersFolder.Parent = ActiveSpawns
end

-- Active previews list tracking: { [userId] = { [assetId] = { model = Instance, timestamp = number } } }
local activePreviews = {}
local MAX_PREVIEW_LIFETIME = 300 -- 5 minutes max lifetime fallback

-- Active floater replication tracking
local activeFloaters = {} -- { [floaterId] = { refCount = number, model = Instance } }
local playerActiveFloater = {} -- { [player] = floaterId }

-- Helper: Find asset inside ServerAssets folder or fallback folders
local function findAssetInServerAssets(assetType, assetId)
	if BossFishConfig and BossFishConfig.Bosses then
		for _, bossData in pairs(BossFishConfig.Bosses) do
			if (bossData.Rewards and bossData.Rewards.FishId == assetId) or bossData.Name == assetId then
				if bossData.ModelFolder then
					assetId = bossData.ModelFolder
					break
				end
			end
		end
	end

	local possibleFolders = {}

	-- 1. Search in ServerStorage.ServerAssets
	if ServerAssets then
		local current = ServerAssets
		for part in string.gmatch(assetType, "[^/]+") do
			current = current and current:FindFirstChild(part)
		end
		if current then table.insert(possibleFolders, current) end
	end

	-- 2. Search in ReplicatedStorage.FishingRods
	local replicatedRodsFolder = ReplicatedStorage:FindFirstChild("FishingRods")
	if replicatedRodsFolder then
		local current = replicatedRodsFolder
		for part in string.gmatch(assetType, "[^/]+") do
			current = current and current:FindFirstChild(part)
		end
		if current then table.insert(possibleFolders, current) end
	end

	-- 3. Search in ReplicatedStorage.Assets.FishingRods
	local replicatedAssets = ReplicatedStorage:FindFirstChild("Assets")
	if replicatedAssets then
		local replicatedRodsFolder2 = replicatedAssets:FindFirstChild("FishingRods")
		if replicatedRodsFolder2 then
			local current = replicatedRodsFolder2
			for part in string.gmatch(assetType, "[^/]+") do
				current = current and current:FindFirstChild(part)
			end
			if current then table.insert(possibleFolders, current) end
		end
	end

	-- 4. Search in workspace.FishingRods
	local wsRodsFolder = workspace:FindFirstChild("FishingRods")
	if wsRodsFolder then
		local current = wsRodsFolder
		for part in string.gmatch(assetType, "[^/]+") do
			current = current and current:FindFirstChild(part)
		end
		if current then table.insert(possibleFolders, current) end
	end

	-- 5. If assetType is Rods, also check fallback ServerAssets.Asset.Rod_Use...
	if assetType == "Rods" and ServerAssets then
		local assetRodFolder = ServerAssets:FindFirstChild("Asset")
			and ServerAssets.Asset:FindFirstChild("Rod_Use")
			and ServerAssets.Asset.Rod_Use:FindFirstChild("Fishing_Rod")
			and ServerAssets.Asset.Rod_Use.Fishing_Rod:FindFirstChild("Rod")
		if assetRodFolder then
			table.insert(possibleFolders, assetRodFolder)
		end
	end

	if #possibleFolders == 0 then
		warn("[ASSET PREVIEW SERVICE] Category folder not found for:", assetType)
		return nil
	end

	local lowerId = assetId:lower():gsub("_", ""):gsub(" ", "")

	for _, folder in ipairs(possibleFolders) do
		-- 1. Direct search
		local direct = folder:FindFirstChild(assetId)
		if direct then return direct end

		-- 2. Case-insensitive / normalized search
		for _, child in ipairs(folder:GetChildren()) do
			local lowerChildName = child.Name:lower():gsub("_", ""):gsub(" ", "")
			if lowerChildName == lowerId or lowerChildName == lowerId .. "rod" or lowerChildName == lowerId .. "boat" then
				return child
			end
		end

		-- 3. Recursive search (for subfolders)
		for _, sub in ipairs(folder:GetChildren()) do
			if sub:IsA("Folder") or sub:IsA("Model") then
				local found = sub:FindFirstChild(assetId)
				if not found then
					-- Case-insensitive search inside subfolder
					for _, child in ipairs(sub:GetChildren()) do
						local lowerChildName = child.Name:lower():gsub("_", ""):gsub(" ", "")
						if lowerChildName == lowerId then
							found = child
							break
						end
					end
				end
				if found then return found end
			end
		end
	end

	return nil
end

-- Active Floater Methods
function AssetPreviewService:RegisterActiveFloater(player, floaterId)
	if type(floaterId) ~= "string" or floaterId == "" then return end

	local oldFloaterId = playerActiveFloater[player]
	if oldFloaterId == floaterId then
		return
	end

	if oldFloaterId then
		self:DeregisterActiveFloater(player)
	end

	playerActiveFloater[player] = floaterId

	if activeFloaters[floaterId] then
		activeFloaters[floaterId].refCount = activeFloaters[floaterId].refCount + 1
	else
		local template = findAssetInServerAssets("Floaters", floaterId)
		if template then
			local clone = template:Clone()
			clone.Name = floaterId
			clone.Parent = FloatersFolder
			activeFloaters[floaterId] = {
				refCount = 1,
				model = clone
			}
		else
			warn(string.format("[ASSET PREVIEW SERVICE] Floater template not found for Id: %s", floaterId))
		end
	end
end

function AssetPreviewService:DeregisterActiveFloater(player)
	local floaterId = playerActiveFloater[player]
	if not floaterId then return end

	playerActiveFloater[player] = nil

	local record = activeFloaters[floaterId]
	if record then
		record.refCount = record.refCount - 1
		if record.refCount <= 0 then
			if record.model and record.model.Parent then
				record.model:Destroy()
			end
			activeFloaters[floaterId] = nil
		end
	end
end

-- Helper: Get or create player preview folder
local function getPlayerPreviewFolder(player)
	local folderName = tostring(player.UserId)
	local folder = PreviewsFolder:FindFirstChild(folderName)
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = folderName
		folder.Parent = PreviewsFolder
	end
	return folder
end

-- Request 3D model for client preview
function AssetPreviewService.Client:RequestPreview(player, assetType, assetId)
	if type(assetType) ~= "string" or type(assetId) ~= "string" then
		return nil
	end

	local userId = player.UserId
	activePreviews[userId] = activePreviews[userId] or {}

	-- If preview already exists for this player and assetId, return it directly
	local existing = activePreviews[userId][assetId]
	if existing and existing.model and existing.model.Parent then
		existing.timestamp = os.time()
		return existing.model
	end

	-- Find the template model in server storage
	local template = findAssetInServerAssets(assetType, assetId)
	if not template then
		warn(string.format("[ASSET PREVIEW SERVICE] Asset template not found for Type: %s, Id: %s", assetType, assetId))
		return nil
	end

	-- Clone the template
	local clone = template:Clone()
	clone.Name = assetId

	-- Clean scripts and animation instances from preview clones to save client computational power and memory
	for _, desc in ipairs(clone:GetDescendants()) do
		if desc:IsA("LuaSourceContainer") or desc:IsA("Animation") or desc:IsA("Script") or desc:IsA("LocalScript") then
			desc:Destroy()
		end
	end

	-- Anchor and turn off colliders to ensure no physics interference
	if clone:IsA("Model") then
		for _, part in ipairs(clone:GetDescendants()) do
			if part:IsA("BasePart") then
				part.Anchored = true
				part.CanCollide = false
				part.CanQuery = false
				part.CanTouch = false
			end
		end
	elseif clone:IsA("BasePart") then
		clone.Anchored = true
		clone.CanCollide = false
		clone.CanQuery = false
		clone.CanTouch = false
	end

	-- Put it in player's preview folder in ReplicatedStorage
	local playerFolder = getPlayerPreviewFolder(player)
	clone.Parent = playerFolder

	-- Track active preview
	activePreviews[userId][assetId] = {
		model = clone,
		timestamp = os.time()
	}

	return clone
end

-- Release preview model when no longer needed
function AssetPreviewService.Client:ReleasePreview(player, assetId)
	if type(assetId) ~= "string" then return end
	local userId = player.UserId
	if not activePreviews[userId] then return end

	local record = activePreviews[userId][assetId]
	if record then
		if record.model and record.model.Parent then
			record.model:Destroy()
		end
		activePreviews[userId][assetId] = nil
	end
end

-- Clear all previews for player
function AssetPreviewService.Client:ClearPreviews(player)
	local userId = player.UserId
	if activePreviews[userId] then
		for assetId, record in pairs(activePreviews[userId]) do
			if record.model and record.model.Parent then
				record.model:Destroy()
			end
		end
		activePreviews[userId] = nil
	end

	local folderName = tostring(userId)
	local folder = PreviewsFolder:FindFirstChild(folderName)
	if folder then
		folder:Destroy()
	end
end

-- Service Lifecycle Methods
function AssetPreviewService:KnitInit()
	-- Periodic cleanup of expired previews
	task.spawn(function()
		while true do
			task.wait(60)
			local now = os.time()
			for userId, previews in pairs(activePreviews) do
				local player = Players:GetPlayerByUserId(userId)
				for assetId, record in pairs(previews) do
					if now - record.timestamp > MAX_PREVIEW_LIFETIME then
						if record.model and record.model.Parent then
							record.model:Destroy()
						end
						previews[assetId] = nil
						warn(string.format("[ASSET PREVIEW SERVICE] Cleaned up expired preview for player %s, Asset ID: %s", player and player.Name or tostring(userId), assetId))
					end
				end
			end
		end
	end)
end

function AssetPreviewService:KnitStart()
	-- Handle player leaving
	Players.PlayerRemoving:Connect(function(player)
		-- Clean up active floater registration
		self:DeregisterActiveFloater(player)

		local userId = player.UserId
		if activePreviews[userId] then
			for _, record in pairs(activePreviews[userId]) do
				if record.model and record.model.Parent then
					record.model:Destroy()
				end
			end
			activePreviews[userId] = nil
		end

		local folderName = tostring(userId)
		local folder = PreviewsFolder:FindFirstChild(folderName)
		if folder then
			folder:Destroy()
		end
	end)

	print("[ASSET PREVIEW SERVICE] Started successfully")
end

function AssetPreviewService:Destroy()
	self._trove:Destroy()
end

return AssetPreviewService
