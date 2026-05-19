--[[ PROXY: FishWeightConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("FishWeightConfig"))
end

-- CLIENT PATH
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("FishWeightConfig")

local FishWeightConfig = {}
for k, v in pairs(data) do FishWeightConfig[k] = v end

-- Internal data from server (exported as _OVERRIDES, _BASE_BY_RARITY)
local OVERRIDES = data._OVERRIDES or {}
local BASE_BY_RARITY = data._BASE_BY_RARITY or {}

-- Rebuild utility functions

function FishWeightConfig.GetStandardWeight(fishId, fishData)
    if OVERRIDES[fishId] then
        return OVERRIDES[fishId]
    end

    if not fishData then
        local FishConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("FishConfig"))
        fishData = FishConfig.Fish[fishId]
    end

    if not fishData then return 1 end

    local base = BASE_BY_RARITY[fishData.Rarity] or 1
    local power = fishData.FishPower or 1
    local standard = base * (1 + power / 50)
    return math.max(FishWeightConfig.MIN_WEIGHT, standard)
end

function FishWeightConfig.RollRandomWeight(fishId, fishData)
    local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
    local r = math.random()
    local lo, hi

    if r < 0.60 then
        lo, hi = 0.70, 1.40
    elseif r < 0.78 then
        lo, hi = 0.25, 0.70
    elseif r < 0.90 then
        lo, hi = 1.40, 3.00
    elseif r < 0.96 then
        lo, hi = 0.08, 0.25
    elseif r < 0.99 then
        lo, hi = 3.00, 10.0
    else
        lo, hi = 10.0, 50.0
    end

    local factor = lo + math.random() * (hi - lo)
    local weight = standard * factor

    if weight < FishWeightConfig.MIN_WEIGHT then weight = FishWeightConfig.MIN_WEIGHT end
    if weight > FishWeightConfig.MAX_WEIGHT then weight = FishWeightConfig.MAX_WEIGHT end

    weight = math.floor(weight * 10 + 0.5) / 10
    if weight < FishWeightConfig.MIN_WEIGHT then weight = FishWeightConfig.MIN_WEIGHT end
    return weight
end

function FishWeightConfig.GetSizeScale(fishId, weight, fishData)
    if type(weight) ~= "number" or weight <= 0 then return 1 end
    local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
    if standard <= 0 then return 1 end
    local scale = weight / standard
    if scale < FishWeightConfig.MIN_SCALE then scale = FishWeightConfig.MIN_SCALE end
    if scale > FishWeightConfig.MAX_SCALE then scale = FishWeightConfig.MAX_SCALE end
    return scale
end

function FishWeightConfig.FormatWeight(weight)
    if type(weight) ~= "number" then return "? kg" end
    if weight < 1 then
        return string.format("%.2f kg", weight)
    elseif weight < 1000 then
        return string.format("%.1f kg", weight)
    else
        local ton = weight / 1000
        if ton < 10 then
            return string.format("%.2f t", ton)
        elseif ton < 100 then
            return string.format("%.1f t", ton)
        else
            return string.format("%d t", math.floor(ton + 0.5))
        end
    end
end

function FishWeightConfig.GetWeightTier(fishId, weight, fishData)
    local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
    if standard <= 0 then return "normal" end
    local ratio = weight / standard
    if ratio >= 10 then return "mega"
    elseif ratio >= 3 then return "trophy"
    elseif ratio >= 1.4 then return "large"
    elseif ratio >= 0.7 then return "normal"
    elseif ratio >= 0.25 then return "small"
    else return "mini"
    end
end

function FishWeightConfig.PushWeight(list, weight)
    if type(list) ~= "table" then return end
    if type(weight) ~= "number" then return end
    table.insert(list, weight)
end

function FishWeightConfig.PopHeaviest(list, n)
    local removed = {}
    if type(list) ~= "table" or #list == 0 then return removed end
    n = math.min(n or 1, #list)
    table.sort(list, function(a, b) return a > b end)
    for _ = 1, n do
        local w = table.remove(list, 1)
        if w then table.insert(removed, w) end
    end
    return removed
end

function FishWeightConfig.PopLightest(list, n)
    local removed = {}
    if type(list) ~= "table" or #list == 0 then return removed end
    n = math.min(n or 1, #list)
    table.sort(list, function(a, b) return a < b end)
    for _ = 1, n do
        local w = table.remove(list, 1)
        if w then table.insert(removed, w) end
    end
    return removed
end

function FishWeightConfig.StatsOf(list)
    if type(list) ~= "table" or #list == 0 then
        return { count = 0, min = 0, max = 0, avg = 0, total = 0 }
    end
    local min, max, total = math.huge, -math.huge, 0
    for _, w in ipairs(list) do
        if w < min then min = w end
        if w > max then max = w end
        total = total + w
    end
    return { count = #list, min = min, max = max, avg = total / #list, total = total }
end

function FishWeightConfig.SyncWeightList(list, count, fishId, fishData)
    list = type(list) == "table" and list or {}
    count = math.max(0, math.floor(count or 0))
    local clean = {}
    for _, w in ipairs(list) do
        if type(w) == "number" and w > 0 then
            w = math.floor(w * 10 + 0.5) / 10
            table.insert(clean, w)
        end
    end
    list = clean
    if #list < count then
        local standard = FishWeightConfig.GetStandardWeight(fishId, fishData)
        standard = math.floor(standard * 10 + 0.5) / 10
        for _ = 1, count - #list do
            table.insert(list, standard)
        end
    elseif #list > count then
        table.sort(list, function(a, b) return a > b end)
        while #list > count do
            table.remove(list)
        end
    end
    return list
end

return FishWeightConfig
