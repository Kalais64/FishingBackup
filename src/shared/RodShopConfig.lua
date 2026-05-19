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

    local rod = rodsFolder:FindFirstChild(rodId)
    if rod and rod:IsA("Tool") then return rod end

    local possibleNames = {}
    if rodId:find("FishingRod_") then
        local baseName = rodId:gsub("FishingRod_", "")
        table.insert(possibleNames, baseName)
        table.insert(possibleNames, baseName .. " Rod")
        table.insert(possibleNames, baseName .. "Rod")
    end

    for _, name in ipairs(possibleNames) do
        rod = rodsFolder:FindFirstChild(name)
        if rod and rod:IsA("Tool") then return rod end
    end

    local rodConfig = RodShopConfig.GetRodById(rodId)
    if rodConfig and rodConfig.DisplayName then
        rod = rodsFolder:FindFirstChild(rodConfig.DisplayName)
        if rod and rod:IsA("Tool") then return rod end
    end

    return nil
end

return RodShopConfig
