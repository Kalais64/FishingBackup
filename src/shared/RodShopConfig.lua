--[[ PROXY: RodShopConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("RodShopConfig"))
end

-- CLIENT PATH
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("RodShopConfig")

local RodShopConfig = {}
for k, v in pairs(data) do RodShopConfig[k] = v end

-- Load FishingRodConfig proxy for defaults
local FishingRodConfig = require(script.Parent:WaitForChild("FishingRod.config"))

-- Rebuild utility functions
function RodShopConfig.GetRodById(rodId)
    for _, rod in ipairs(RodShopConfig.Rods) do
        if rod.RodId == rodId then return rod end
    end
    return nil
end

function RodShopConfig.GetFloaterById(floaterId)
    for _, floater in ipairs(RodShopConfig.Floaters) do
        if floater.FloaterId == floaterId then return floater end
    end
    return nil
end

function RodShopConfig.GetDefaultRodId()
    return FishingRodConfig.DefaultRod or "WoodRod"
end

function RodShopConfig.GetDefaultFloaterId()
    return FishingRodConfig.DefaultFloater or "Floater_Doll"
end

-- SMART SEARCH: Find rod in folder by rodId (handles legacy format, space, underscores, Tool vs Model, recursive search)
function RodShopConfig.FindRodInFolder(rodsFolder, rodId)
	if not rodsFolder then return nil end

	local function isValidAsset(child)
		return child and (child:IsA("Tool") or child:IsA("Model"))
	end

	local function searchRecursive(folder)
		-- 1. Try direct match first
		local rod = folder:FindFirstChild(rodId)
		if isValidAsset(rod) then
			return rod
		end

		-- 2. Build base names to test
		local baseNames = { rodId }
		
		local cleanId = rodId:gsub("^FishingRod_", ""):gsub("Rod$", ""):gsub("rod$", "")
		if cleanId ~= rodId and cleanId ~= "" then
			table.insert(baseNames, cleanId)
		end

		local rodConfig = RodShopConfig.GetRodById(rodId)
		if rodConfig and rodConfig.DisplayName then
			local displayName = rodConfig.DisplayName
			table.insert(baseNames, displayName)
			
			local cleanDisplay = displayName:gsub("Rod$", ""):gsub("rod$", ""):gsub("%s+$", "")
			if cleanDisplay ~= displayName and cleanDisplay ~= "" then
				table.insert(baseNames, cleanDisplay)
			end
		end

		-- 3. Generate all name permutations
		local nameMap = {}
		local possibleNames = {}

		local function addName(name)
			if not name or name == "" then return end
			if not nameMap[name] then
				nameMap[name] = true
				table.insert(possibleNames, name)
			end
		end

		for _, base in ipairs(baseNames) do
			addName(base)
			addName(base .. "Rod")
			addName(base .. " Rod")
			addName(base .. "_Rod")
			addName("FishingRod_" .. base)
			addName("FishingRod_" .. base .. "Rod")
			addName("FishingRod_" .. base .. " Rod")
			addName("FishingRod_" .. base .. "_Rod")
			
			-- Support new "_FishingRod" / "FishingRod" suffix/prefix formats
			addName(base .. "_FishingRod")
			addName(base .. "FishingRod")
			addName(base .. " FishingRod")
			addName("FishingRod_" .. base)
			addName("FishingRod" .. base)
			addName("FishingRod " .. base)

			-- Support plural 's' for models named like "Wings_FishingRod"
			local plural = base .. "s"
			addName(plural)
			addName(plural .. "Rod")
			addName(plural .. " Rod")
			addName(plural .. "_Rod")
			addName(plural .. "_FishingRod")
			addName(plural .. "FishingRod")
			addName(plural .. " FishingRod")
			addName("FishingRod_" .. plural)
			addName("FishingRod" .. plural)
			addName("FishingRod " .. plural)

			local compressed = base:gsub("%s+", "")
			addName(compressed)
			addName("FishingRod_" .. compressed)
			
			local underscored = base:gsub("%s+", "_")
			addName(underscored)
			addName("FishingRod_" .. underscored)
		end

		-- 4. Try each possible name in order of generation
		for _, name in ipairs(possibleNames) do
			rod = folder:FindFirstChild(name)
			if isValidAsset(rod) then
				return rod
			end
		end

		-- 5. Case-insensitive exact or substring match in the folder's children as a final fallback
		local lowerFid = rodId:lower():gsub("_", ""):gsub(" ", ""):gsub("rod$", "")
		
		-- Tier 1: Exact cleaned match (e.g., "candle" == "candle" or "wings" == "wing" + "s")
		for _, child in ipairs(folder:GetChildren()) do
			if isValidAsset(child) then
				local lowerChildName = child.Name:lower():gsub("_", ""):gsub(" ", ""):gsub("rod$", "")
				lowerChildName = lowerChildName:gsub("fishing$", "")
				
				if lowerChildName == lowerFid 
					or lowerChildName == lowerFid .. "s"
					or lowerFid == lowerChildName .. "s"
				then
					return child
				end
			end
		end

		-- Tier 2: Substring/Fuzzy match (as a last resort)
		for _, child in ipairs(folder:GetChildren()) do
			if isValidAsset(child) then
				local lowerChildName = child.Name:lower():gsub("_", ""):gsub(" ", ""):gsub("rod$", "")
				lowerChildName = lowerChildName:gsub("fishing$", "")
				
				if lowerChildName:find(lowerFid, 1, true) or lowerFid:find(lowerChildName, 1, true) then
					return child
				end
			end
		end

		-- 6. Recurse into subfolders
		for _, child in ipairs(folder:GetChildren()) do
			if child:IsA("Folder") or child:IsA("Model") then
				local found = searchRecursive(child)
				if found then
					return found
				end
			end
		end

		return nil
	end

	return searchRecursive(rodsFolder)
end

return RodShopConfig
