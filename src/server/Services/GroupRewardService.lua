local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

local DataHandler = require(script.Parent.Parent:WaitForChild("DataHandler"))
local NotificationService = require(script.Parent.Parent:WaitForChild("NotificationServer"))
local GroupRewardConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("GroupRewardConfig"))

local GroupRewardService = Knit.CreateService({
    Name = "GroupRewardService",
    Client = {},
    _trove = Janitor.new(),
})

function GroupRewardService.Client:ClaimReward(player)
    return self.Server:ClaimReward(player)
end

function GroupRewardService:ClaimReward(player)
    local data = DataHandler:GetData(player)
    if not data then return false, "Data not loaded" end
    
    if data.ClaimedGroupReward then
        return false, GroupRewardConfig.UI.AlreadyClaimedMessage
    end
    
    local inGroup = false
    local success, err = pcall(function()
        inGroup = player:IsInGroup(GroupRewardConfig.GroupId)
    end)
    
    if not success then
        warn("[GroupRewardService] Failed to check group status for " .. player.Name .. ": " .. tostring(err))
        return false, "Failed to connect to Roblox Group Services. Try again later."
    end
    
    if not inGroup then
        return false, GroupRewardConfig.UI.ErrorMessage
    end
    
    -- Give reward
    data.ClaimedGroupReward = true
    if GroupRewardConfig.Reward.Money > 0 then
        data.Money = (data.Money or 0) + GroupRewardConfig.Reward.Money
        -- Update leaderstats
        local leaderstats = player:FindFirstChild("leaderstats")
        if leaderstats then
            local moneyStat = leaderstats:FindFirstChild("Money")
            if moneyStat then
                moneyStat.Value = data.Money
            end
        end
    end
    if GroupRewardConfig.Reward.Gems > 0 then
        data.Gems = (data.Gems or 0) + GroupRewardConfig.Reward.Gems
    end
    
    DataHandler:SavePlayer(player)
    
    NotificationService:Send(player, {
        Title = "Reward Claimed!",
        Message = string.format(GroupRewardConfig.UI.SuccessMessage, GroupRewardConfig.Reward.Money),
        Type = "success",
        Duration = 5,
    })
    
    return true, "Success"
end

function GroupRewardService:KnitStart()
    print("[GroupRewardService] Started")
end

function GroupRewardService:Destroy()
    self._trove:Destroy()
end

return GroupRewardService
