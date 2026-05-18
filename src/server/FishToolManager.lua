--[[
    FISH TOOL MANAGER (SERVER)
    Centralized module for creating and managing fish tools.
    Used by FishingRewardServer, ToolGiver, and AquariumSystemServer.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 10)
if not modulesFolder then
	warn("[FISH TOOL MANAGER] Modules folder not found!")
end
local FishConfig = modulesFolder and require(modulesFolder:WaitForChild("FishConfig", 10))
local FishWeightConfig = modulesFolder and require(modulesFolder:WaitForChild("FishWeightConfig", 10))
local DataHandler = require(script.Parent:WaitForChild("DataHandler"))

local FishToolManager = {}

-- Helper: Search multiple locations for FishModels folder
local function findFishModelsFolder()
	local locations = {
		ReplicatedStorage:FindFirstChild("FishModels"),
		ReplicatedStorage:FindFirstChild("Models") and ReplicatedStorage.Models:FindFirstChild("Fish"),
		ReplicatedStorage:FindFirstChild("Assets") and ReplicatedStorage.Assets:FindFirstChild("FishModels"),
		ReplicatedStorage:FindFirstChild("FishingRods") and ReplicatedStorage.FishingRods:FindFirstChild("FishModels"),
		workspace:FindFirstChild("FishModels"),
	}
	
	for _, folder in ipairs(locations) do
		if folder then
			return folder
		end
	end
	
	return nil
end

local FishModelsFolder = findFishModelsFolder()

-- Helper: Search model in folder AND rarity sub-folders
local function findFishModelRecursive(folder, fid)
	if not folder then return nil end
	local direct = folder:FindFirstChild(fid)
	if direct then return direct end
	
	-- Check for name with spaces if it's the ID
	local fishData = FishConfig and FishConfig.Fish and FishConfig.Fish[fid]
	local fishName = fishData and fishData.Name or fid
	if fishName ~= fid then
		direct = folder:FindFirstChild(fishName)
		if direct then return direct end
	end
	
	for _, sub in ipairs(folder:GetChildren()) do
		if sub:IsA("Folder") or sub:IsA("Model") then
			local found = sub:FindFirstChild(fid) or sub:FindFirstChild(fishName) or sub:FindFirstChild(fishName:gsub(" ", "_"))
			if found then return found end
		end
	end
	return nil
end

local function fishToolWeightMatches(tool, targetWeight)
	local current = tool:GetAttribute("FishWeight")
	if type(current) ~= "number" then return false end
	if type(targetWeight) ~= "number" then return true end
	local diff = math.abs(current - targetWeight)
	return diff <= math.max(0.0001, targetWeight * 0.01)
end

local function fishToolMatches(tool, fishId, instanceId, targetWeight)
	if not tool or not tool:IsA("Tool") then
		return false
	end
	if tool:GetAttribute("IsFishTool") ~= true then
		return false
	end
	if fishId and tool:GetAttribute("FishId") ~= fishId then
		return false
	end
	if instanceId ~= nil then
		if tool:GetAttribute("FishInstanceId") ~= instanceId then
			return false
		end
	end
	return fishToolWeightMatches(tool, targetWeight)
end

local function destroyTool(tool)
	if tool and tool.Parent then
		tool:Destroy()
	end
end

local function collectExistingFishTools(player)
	local byInstanceId = {}
	local legacyTools = {}
	for _, container in ipairs({ player.Character, player:FindFirstChild("Backpack") }) do
		if container then
			for _, tool in ipairs(container:GetChildren()) do
				if tool:IsA("Tool") and tool:GetAttribute("IsFishTool") then
					local instanceId = tool:GetAttribute("FishInstanceId")
					if type(instanceId) == "string" and instanceId ~= "" then
						byInstanceId[instanceId] = byInstanceId[instanceId] or {}
						table.insert(byInstanceId[instanceId], tool)
					else
						table.insert(legacyTools, tool)
					end
				end
			end
		end
	end
	return byInstanceId, legacyTools
end

local function buildDesiredFishToolState(player)
	local desiredByInstanceId = {}
	local desiredOrder = {}
	local data = DataHandler:GetData(player)
	if not data or type(data.FishInventory) ~= "table" then
		return desiredByInstanceId, desiredOrder
	end

	for fishId, count in pairs(data.FishInventory) do
		if (tonumber(count) or 0) > 0 and FishConfig and FishConfig.Fish and FishConfig.Fish[fishId] then
			for _, record in ipairs(DataHandler:GetFishInstances(player, fishId)) do
				local instanceId = record.InstanceId
				if type(instanceId) == "string" and instanceId ~= "" then
					local fishData = FishConfig.Fish[fishId]
					local weight = tonumber(record.Weight) or 0
					if weight <= 0 and FishWeightConfig then
						weight = FishWeightConfig.GetStandardWeight(fishId, fishData)
					end
					desiredByInstanceId[instanceId] = {
						FishId = fishId,
						InstanceId = instanceId,
						Weight = weight,
						FishData = fishData,
					}
					table.insert(desiredOrder, instanceId)
				end
			end
		end
	end

	table.sort(desiredOrder, function(a, b)
		local left = desiredByInstanceId[a]
		local right = desiredByInstanceId[b]
		if not left or not right then
			return tostring(a) < tostring(b)
		end
		if left.FishId ~= right.FishId then
			return left.FishId < right.FishId
		end
		if left.Weight ~= right.Weight then
			return left.Weight > right.Weight
		end
		return tostring(left.InstanceId) < tostring(right.InstanceId)
	end)

	return desiredByInstanceId, desiredOrder
end

function FishToolManager.CreateFishTool(player, fishId, fishData, weight, instanceId)
	if not FishConfig then
		warn("[FISH TOOL MANAGER] FishConfig module not loaded yet, cannot create tool for:", fishId)
		return nil
	end
	
	if not fishData then 
		fishData = FishConfig.Fish[fishId]
	end
	if not fishData then 
		warn("[FISH TOOL MANAGER] Fish data not found for ID:", fishId)
		return nil
	end

	-- Scale model selalu 1 (berat tidak mempengaruhi ukuran 3D).
	local effectiveWeight = weight
	if FishWeightConfig and (type(weight) ~= "number" or weight <= 0) then
		effectiveWeight = FishWeightConfig.GetStandardWeight(fishId, fishData)
	end
	
	local fishTool = Instance.new("Tool")
	fishTool.Name = fishData.Name
	fishTool.CanBeDropped = false
	fishTool.RequiresHandle = true
	-- Grip akan di-set setelah model di-clone, supaya bisa hitung offset dari bounding box.
	-- Default grip sementara (akan di-override di bawah).
	fishTool.Grip = CFrame.new(0, 0, 0)
	
	local handle = nil
	local fishBoundsSize = Vector3.new(1, 0.5, 1) -- fallback jika tidak ada model
	local modelsFolder = FishModelsFolder or findFishModelsFolder()
	
	if modelsFolder then
		local fishModel = findFishModelRecursive(modelsFolder, fishId)
		if fishModel then
			local clonedAsset = fishModel:Clone()
			
			-- Remove any scripts or animations from the original asset
			for _, descendant in ipairs(clonedAsset:GetDescendants()) do
				if descendant:IsA("LuaSourceContainer") or descendant:IsA("Animation") then
					descendant:Destroy()
				end
			end
			
			-- Create invisible handle
			handle = Instance.new("Part")
			handle.Name = "Handle"
			handle.Size = Vector3.new(0.5, 0.4, 1.2)
			handle.Transparency = 1
			handle.CanCollide = false
			handle.Anchored = false
			handle.Massless = true
			handle.CanQuery = false
			handle.CanTouch = false
			handle.CFrame = CFrame.new(0, 0, 0)
			
			if clonedAsset:IsA("Model") then
				-- Ukur bounding box SEBELUM pivot, simpan ukurannya
				local modelCF, modelSize = clonedAsset:GetBoundingBox()
				fishBoundsSize = modelSize

				-- Pivot model ke origin (0,0,0) - center bounding box tepat di handle
				clonedAsset:PivotTo(CFrame.new(0, 0, 0))
				
				-- Collect parts and weld
				for _, part in ipairs(clonedAsset:GetDescendants()) do
					if part:IsA("BasePart") then
						part.CanCollide = false
						part.Anchored = false
						part.Massless = true
						
						local weld = Instance.new("WeldConstraint")
						weld.Part0 = handle
						weld.Part1 = part
						weld.Parent = part
						
						part.Parent = fishTool -- Parent to tool, not handle, for flat hierarchy
					end
				end
				clonedAsset:Destroy()
			else
				-- Single part asset - ukur ukurannya
				fishBoundsSize = clonedAsset.Size

				clonedAsset.Name = "FishMesh"
				clonedAsset.CanCollide = false
				clonedAsset.Anchored = false
				clonedAsset.Massless = true
				
				local weld = Instance.new("WeldConstraint")
				weld.Part0 = handle
				weld.Part1 = clonedAsset
				weld.Parent = clonedAsset
				
				clonedAsset.CFrame = handle.CFrame
				clonedAsset.Parent = fishTool
			end
		end
	end
	
	-- Fallback: create placeholder
	if not handle then
		handle = Instance.new("Part")
		handle.Name = "Handle"
		handle.Shape = Enum.PartType.Block
		handle.Size = Vector3.new(0.6, 0.3, 1)
		handle.Material = Enum.Material.SmoothPlastic
		
		local rarityColors = {
			Common = Color3.fromRGB(180, 180, 180),
			Uncommon = Color3.fromRGB(100, 200, 100),
			Rare = Color3.fromRGB(80, 150, 255),
			Epic = Color3.fromRGB(180, 80, 220),
			Legendary = Color3.fromRGB(255, 170, 30),
			Mythic = Color3.fromRGB(255, 50, 100),
			Secret = Color3.fromRGB(255, 230, 50),
		}
		handle.Color = rarityColors[fishData.Rarity] or Color3.fromRGB(200, 200, 200)
	end
	
	if not handle then
		warn("[FISH TOOL MANAGER] Failed to create handle for fish:", fishId)
		return nil
	end
	
	-- Ensure consistent properties
	handle.CanCollide = false
	handle.Anchored = false
	handle.Massless = true
	handle.Parent = fishTool

	-- === GRIP: posisikan ikan centered tepat di atas kepala player ===
	-- Tool handle attach ke RightArm (sekitar Y ~1 stud dari torso center).
	-- Kita perlu offset Y negatif agar naik ke atas kepala.
	-- Jarak dari right-hand ke atas kepala 3.0 stud.
	-- Lalu tambah setengah tinggi bounding box ikan supaya bagian bawah ikan
	-- tepat di atas kepala, bukan center-nya yang menancap di kepala.
	local halfFishHeight = fishBoundsSize.Y * 0.5
	local headOffset = 3.0 -- jarak tangan kanan ke atas kepala
	local gripY = -(headOffset + halfFishHeight)
	-- X=0 -> centered kiri-kanan, Z kecil agar sedikit ke depan
	-- Tidak ada rotasi -> ikan tegak/datar sesuai orientasi asli model
	fishTool.Grip = CFrame.new(0, gripY, 0.2)
	
	fishTool:SetAttribute("IsFishTool", true)
	fishTool:SetAttribute("FishId", fishId)
	if type(instanceId) == "string" and instanceId ~= "" then
		fishTool:SetAttribute("FishInstanceId", instanceId)
	end
	if effectiveWeight then
		fishTool:SetAttribute("FishWeight", effectiveWeight)
	end

	for _, part in pairs(fishTool:GetDescendants()) do
		if part:IsA("BasePart") then
			part.CanCollide = false
			part.CanQuery = false
			part.CanTouch = false
			part.Massless = true
		end
	end
	
	return fishTool
end

function FishToolManager.SyncFishTools(player)
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return false end
	if not FishConfig then
		warn("[FISH TOOL MANAGER] FishConfig module not loaded, cannot sync tools")
		return false
	end

	local desiredByInstanceId, desiredOrder = buildDesiredFishToolState(player)
	local existingByInstanceId, legacyTools = collectExistingFishTools(player)

	for _, legacyTool in ipairs(legacyTools) do
		destroyTool(legacyTool)
	end

	for instanceId, tools in pairs(existingByInstanceId) do
		if not desiredByInstanceId[instanceId] then
			for _, tool in ipairs(tools) do
				destroyTool(tool)
			end
		end
	end

	for _, instanceId in ipairs(desiredOrder) do
		local desired = desiredByInstanceId[instanceId]
		local existingTools = existingByInstanceId[instanceId] or {}
		local matchingTool = nil
		for _, tool in ipairs(existingTools) do
			if not matchingTool and fishToolMatches(tool, desired.FishId, desired.InstanceId, desired.Weight) then
				matchingTool = tool
				tool:SetAttribute("IsFishTool", true)
				tool:SetAttribute("FishId", desired.FishId)
				tool:SetAttribute("FishInstanceId", desired.InstanceId)
				tool:SetAttribute("FishWeight", desired.Weight)
			else
				destroyTool(tool)
			end
		end

		if not matchingTool then
			local newTool = FishToolManager.CreateFishTool(player, desired.FishId, desired.FishData, desired.Weight, desired.InstanceId)
			if newTool then
				newTool.Parent = backpack
			end
		end
	end

	return true
end

function FishToolManager.GiveFishTool(player, fishId, weight, instanceId)
	local backpack = player:FindFirstChild("Backpack")
	if not backpack then return nil end

	-- Check if player already has this fish tool
	if not FishConfig then
		warn("[FISH TOOL MANAGER] FishConfig module not loaded, cannot give tool for:", fishId)
		return nil
	end
	
	local fishData = FishConfig.Fish[fishId]
	if not fishData then 
		warn("[FISH TOOL MANAGER] Fish data not found for ID:", fishId)
		return nil
	end

	-- Target weight = yang dikirim, atau Standard kalau tidak ada.
	local targetWeight = weight
	if (type(targetWeight) ~= "number" or targetWeight <= 0) and FishWeightConfig then
		targetWeight = FishWeightConfig.GetStandardWeight(fishId, fishData)
	end

	for _, container in ipairs({ player.Character, backpack }) do
		if container then
			for _, existingTool in ipairs(container:GetChildren()) do
				if fishToolMatches(existingTool, fishId, instanceId, targetWeight) then
					existingTool:SetAttribute("IsFishTool", true)
					existingTool:SetAttribute("FishId", fishId)
					if type(instanceId) == "string" and instanceId ~= "" then
						existingTool:SetAttribute("FishInstanceId", instanceId)
					end
					return existingTool
				end
			end
		end
	end
	
	-- Create and parent
	local tool = FishToolManager.CreateFishTool(player, fishId, fishData, targetWeight, instanceId)
	if tool then
		tool.Parent = backpack
	end
	return tool
end

return FishToolManager
