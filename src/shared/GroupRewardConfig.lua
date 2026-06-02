local GroupRewardConfig = {
    -- ID of the Roblox Group you want players to join
    GroupId = 0, -- GANTI INI DENGAN ID GROUP-MU

    -- Reward configuration
    Reward = {
        Money = 1500, -- Amount of Money to give
        Gems = 0,     -- Amount of Gems to give (if any)
    },

    -- UI Text configuration
    UI = {
        Title = "Join Our Community!",
        Description = "Join our Roblox Group to get an exclusive one-time reward!\nMake sure you have joined the group before clicking verify.",
        ButtonText = "Verify & Claim",
        SuccessMessage = "Thank you for joining! You received %d Money.",
        ErrorMessage = "You are not in the group yet! Please join and try again.",
        AlreadyClaimedMessage = "You have already claimed this reward!",
    }
}

return GroupRewardConfig
