--[[ PROXY: TitleConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("TitleConfig"))
end

-- CLIENT PATH
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("TitleConfig")

local TitleConfig = {}
for k, v in pairs(data) do TitleConfig[k] = v end

-- Rebuild utility functions (client stubs for admin checks - always false)
function TitleConfig.IsPrimaryAdmin(_userId)
    return false
end

function TitleConfig.IsSecondaryAdmin(_userId)
    return false
end

function TitleConfig.IsAdmin(_userId)
    return false
end

function TitleConfig.GetFishermanTitle(totalFishCaught)
    local bestTitle = TitleConfig.FishermanTitles[1]
    for _, title in ipairs(TitleConfig.FishermanTitles) do
        if totalFishCaught >= title.MinFishCaught then
            bestTitle = title
        end
    end
    return bestTitle
end

return TitleConfig
