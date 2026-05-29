--[[
    ROD SHOP CONFIG
    Place in ReplicatedStorage/Modules
    
    AUTOMATICALLY reads from FishingRod.config.lua
    RodId = nama yang dipakai di folder ReplicatedStorage/FishingRods/Rods
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RodShopConfig = {}

-- Load FishingRod config
local FishingRodConfig = require(script.Parent:WaitForChild("FishingRod.config"))

local DEBUG_ENABLED = false -- Set to true to enable debug output
local __print = print

local function debugPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local print = debugPrint

-- Rarity colors (dari FishingRod.config)
RodShopConfig.RarityColors = FishingRodConfig.RarityColors or {
	Basic = Color3.fromRGB(200, 200, 200),
	Advance = Color3.fromRGB(100, 255, 100),
	Epic = Color3.fromRGB(200, 100, 255),
	Legend = Color3.fromRGB(255, 170, 0),
	Mythic = Color3.fromRGB(255, 50, 100),
}

-- Map rarity to category for UI (MUST match rarity names in FishingRod.config)
local rarityToCategory = {
	Basic = "Basic",
	Advance = "Advance",
	Epic = "Epic",
	Legend = "Legend",
	Mythic = "Mythic",
}

-- AUTO-GENERATE RODS FROM FISHINGROD.CONFIG
-- RodId SAMA dengan nama rod di folder FishingRods/Rods

RodShopConfig.Rods = {}

-- Auto-generate from FishingRod.config
for rodId, rodData in pairs(FishingRodConfig.Rods) do
	local imageId = rodData.ImageID
	if not imageId or imageId == "" then
		imageId = "rbxassetid://7733764811" -- Default rod thumbnail
	end
	table.insert(RodShopConfig.Rods, {
		RodId = rodId, -- Nama yang SAMA dengan folder
		DisplayName = rodData.Name or rodId,
		Name = rodData.Name or rodId, -- Alias for systems that use Name directly
		Price = rodData.Price or 0,
		Description = rodData.Description or string.format("%s fishing rod", rodData.Rarity or "Basic"),
		Category = rarityToCategory[rodData.Rarity] or "Basic",
		Thumbnail = imageId,
		ImageID = imageId, -- Alias for systems that use ImageID directly
		Rarity = rodData.Rarity or "Basic",
		Power = rodData.Power or 1,
		
		-- User-friendly rod stats & legacy support
		Luck = rodData.Luck or rodData.LuckBonus or (rodData.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[rodData.Rarity]) or 0,
		LuckBonus = rodData.Luck or rodData.LuckBonus or (rodData.Rarity and FishingRodConfig.RodLuckByRarity and FishingRodConfig.RodLuckByRarity[rodData.Rarity]) or 0,
		
		MaxKg = rodData.MaxKg or rodData.WeightCapacity or 5,
		WeightCapacity = rodData.MaxKg or rodData.WeightCapacity or 5,
		
		LureSpeed = rodData.LureSpeed or rodData.BobSpeed or 1.0,
		BobSpeed = rodData.LureSpeed or rodData.BobSpeed or 2.5,
		
		ReelSpeed = rodData.ReelSpeed or 1.0,
		UnlockLevel = rodData.UnlockLevel or 1,
		
		IsPremium = rodData.IsPremium or false,
		ProductId = rodData.ProductId,
		AcquisitionType = rodData.AcquisitionType,
	})
end

-- Sort by price
table.sort(RodShopConfig.Rods, function(a, b)
	return a.Price < b.Price
end)

print(string.format("[ROD SHOP CONFIG] Auto-loaded %d rods from FishingRod.config", #RodShopConfig.Rods))

-- FLOATERS
-- FloaterId HARUS SAMA dengan nama model di ReplicatedStorage/FishingRods/Floaters
RodShopConfig.Floaters = {
	-- Basic Floaters
	{
		FloaterId = "Floater_Doll",
		DisplayName = "Doll Floater",
		Price = 0, -- Free starter
		Description = "Cute doll floater. Perfect for beginners!",
		Category = "Basic",
		Thumbnail = "rbxassetid://101995554238092",
		Rarity = "Basic",
		LuckBonus = 0,
		IsPremium = false
	},
	{
		FloaterId = "Floater_Cooper",
		DisplayName = "Copper Floater",
		Price = 5000,
		Description = "Durable copper floater that shines in the water.",
		Category = "Basic",
		Thumbnail = "rbxassetid://113363242364149",
		Rarity = "Basic",
		LuckBonus = 10,
		IsPremium = false
	},

	-- Themed Floaters
	{
		FloaterId = "Floater_Candy",
		DisplayName = "Candy Floater",
		Price = 15000,
		Description = "Sweet candy-shaped floater that fish love!",
		Category = "Advance",
		Thumbnail = "rbxassetid://104091626446906",
		Rarity = "Advance",
		LuckBonus = 15,
		IsPremium = false
	},
	{
		FloaterId = "Floater_skeleton",
		DisplayName = "Skeleton Floater",
		Price = 25000,
		Description = "Spooky skeleton floater for Halloween fishing!",
		Category = "Advance",
		Thumbnail = "rbxassetid://75473305695209",
		Rarity = "Advance",
		LuckBonus = 20,
		IsPremium = false
	},
	{
		FloaterId = "Floater_Fish_Bone",
		DisplayName = "Fish Bone Floater",
		Price = 50000,
		Description = "Ironic fish bone floater. Fish find it intimidating!",
		Category = "Epic",
		Thumbnail = "rbxassetid://93283771956618",
		Rarity = "Epic",
		LuckBonus = 25,
		IsPremium = false
	},
	{
		FloaterId = "Floater_Pinguin",
		DisplayName = "Penguin Floater",
		Price = 75000,
		Description = "Adorable penguin floater for arctic waters!",
		Category = "Epic",
		Thumbnail = "rbxassetid://112807830811767",
		Rarity = "Epic",
		LuckBonus = 30,
		IsPremium = false
	},

	-- Advanced Floaters
	{
		FloaterId = "Floater_Fantasy",
		DisplayName = "Fantasy Floater",
		Price = 150000,
		Description = "Magical fantasy floater with mystical properties.",
		Category = "Legend",
		Thumbnail = "rbxassetid://138286804047564",
		Rarity = "Legend",
		LuckBonus = 40,
		IsPremium = false
	},
	{
		FloaterId = "Floater_Scorpio",
		DisplayName = "Scorpio Floater",
		Price = 250000,
		Description = "Zodiac-powered scorpion floater!",
		Category = "Legend",
		Thumbnail = "rbxassetid://80659528796969",
		Rarity = "Legend",
		LuckBonus = 50,
		IsPremium = false
	},

	-- Legendary Floaters
	{
		FloaterId = "Floater_Space",
		DisplayName = "Space Floater",
		Price = 500000,
		Description = "Cosmic space floater from another galaxy!",
		Category = "Mythic",
		Thumbnail = "rbxassetid://136728903780258",
		Rarity = "Mythic",
		LuckBonus = 75,
		IsPremium = false
	},
	{
		FloaterId = "Floater_Shark",
		DisplayName = "Shark Floater",
		Price = 1000000,
		Description = "Fierce shark floater that attracts big fish!",
		Category = "Mythic",
		Thumbnail = "rbxassetid://123995298839928",
		Rarity = "Mythic",
		LuckBonus = 100,
		IsPremium = false
	},
}

-- Post-process floaters to ensure both Luck and LuckBonus exist
for _, floater in ipairs(RodShopConfig.Floaters or {}) do
	floater.Luck = floater.Luck or floater.LuckBonus or 0
	floater.LuckBonus = floater.Luck or floater.LuckBonus or 0
end

-- HELPER FUNCTIONS

function RodShopConfig.GetRodById(rodId)
	for _, rod in ipairs(RodShopConfig.Rods) do
		if rod.RodId == rodId then
			return rod
		end
	end
	return nil
end

function RodShopConfig.GetFloaterById(floaterId)
	for _, floater in ipairs(RodShopConfig.Floaters) do
		if floater.FloaterId == floaterId then
			return floater
		end
	end
	return nil
end

function RodShopConfig.GetAllRodIds()
	local ids = {}
	for _, rod in ipairs(RodShopConfig.Rods) do
		table.insert(ids, rod.RodId)
	end
	return ids
end

-- Get default rod ID (starter rod)
function RodShopConfig.GetDefaultRodId()
	return FishingRodConfig.DefaultRod or "WoodRod"
end

-- Get default floater ID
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
