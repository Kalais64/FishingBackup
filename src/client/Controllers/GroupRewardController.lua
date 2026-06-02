local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

local GroupRewardUIBuilder = require(script.Parent.Parent:WaitForChild("Presentation"):WaitForChild("GroupRewardUIBuilder"))

local GroupRewardController = Knit.CreateController({
    Name = "GroupRewardController",
    _trove = Janitor.new(),
})

local function setupProximityPrompt(part)
    if not part:IsA("BasePart") then return end
    
    local existingPrompt = part:FindFirstChildOfClass("ProximityPrompt")
    if existingPrompt and existingPrompt.Name == "GroupRewardPrompt" then
        return
    end
    
    local prompt = Instance.new("ProximityPrompt")
    prompt.Name = "GroupRewardPrompt"
    prompt.ActionText = "Join Community"
    prompt.ObjectText = "Group Reward"
    prompt.KeyboardKeyCode = Enum.KeyCode.E
    prompt.RequiresLineOfSight = false
    prompt.MaxActivationDistance = 10
    prompt.Parent = part
    
    prompt.Triggered:Connect(function(player)
        if player == Players.LocalPlayer then
            if GroupRewardController._openUIFunc then
                GroupRewardController._openUIFunc()
            end
        end
    end)
end

function GroupRewardController:KnitStart()
    local GroupRewardService = Knit.GetService("GroupRewardService")
    
    -- Setup UI
    local function onClaimClicked()
        local success, msg = GroupRewardService:ClaimReward()
        -- Handle Knit Promise if applicable
        if type(success) == "table" and success.await then
            local ok, s, m = pcall(function() return success:await() end)
            if ok then
                return s, m
            else
                return false, "Network error."
            end
        end
        return success, msg
    end
    
    local _, openUI = GroupRewardUIBuilder.Build(Players.LocalPlayer, onClaimClicked)
    self._openUIFunc = openUI
    
    -- Find existing GpReward parts
    for _, obj in ipairs(workspace:GetDescendants()) do
        if obj.Name == "GpReward" then
            setupProximityPrompt(obj)
        end
    end
    
    -- Listen for new GpReward parts
    self._trove:Add(workspace.DescendantAdded:Connect(function(obj)
        if obj.Name == "GpReward" then
            setupProximityPrompt(obj)
        end
    end))
    
    print("[GroupRewardController] Started")
end

function GroupRewardController:Destroy()
    self._trove:Destroy()
end

return GroupRewardController
