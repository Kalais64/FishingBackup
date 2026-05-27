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

function RodShopConfig.FindRodInFolder(rodsFolder, rodId)
    if not rodsFolder then return nil end

    -- Normalize search target
    local lowerId = rodId:lower():gsub("_", ""):gsub(" ", "")
    
    -- Helper to check if a child is a valid template (can be Tool or Model)
    local function isValidTemplate(child)
        return child and (child:IsA("Tool") or child:IsA("Model"))
    end

    -- 1. Try direct match first (exact)
    local rod = rodsFolder:FindFirstChild(rodId)
    if rod and isValidTemplate(rod) then
        return rod
    end

    -- 2. Try display name direct match
    local rodConfig = RodShopConfig.GetRodById(rodId)
    if rodConfig and rodConfig.DisplayName then
        rod = rodsFolder:FindFirstChild(rodConfig.DisplayName)
        if rod and isValidTemplate(rod) then
            return rod
        end
    end

    -- 3. Case-insensitive / normalized search of all children
    for _, child in ipairs(rodsFolder:GetChildren()) do
        if isValidTemplate(child) then
            local lowerChildName = child.Name:lower():gsub("_", ""):gsub(" ", "")
            
            -- Generate variations for target lowerId
            -- If rodId contains "FishingRod_" or similar, check clean base name
            local cleanLowerId = lowerId
            if lowerId:find("^fishingrod") then
                cleanLowerId = lowerId:gsub("^fishingrod", ""):gsub("^[^%w]+", "")
            end
            
            -- Clean up the child name from prefix
            local cleanLowerChildName = lowerChildName
            if lowerChildName:find("^fishingrod") then
                cleanLowerChildName = lowerChildName:gsub("^fishingrod", ""):gsub("^[^%w]+", "")
            end

            -- Strip "rod" suffix from both for a base comparison
            local baseLowerId = cleanLowerId
            if cleanLowerId:match("rod$") then
                baseLowerId = cleanLowerId:gsub("rod$", "")
            end

            local baseLowerChildName = cleanLowerChildName
            if cleanLowerChildName:match("rod$") then
                baseLowerChildName = cleanLowerChildName:gsub("rod$", "")
            end

            if cleanLowerChildName == cleanLowerId 
                or cleanLowerChildName == cleanLowerId .. "rod"
                or cleanLowerChildName .. "rod" == cleanLowerId
                or baseLowerChildName == baseLowerId
                or lowerChildName == lowerId
            then
                return child
            end
        end
    end

    return nil
end

return RodShopConfig
