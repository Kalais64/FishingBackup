--[[ PROXY: BossFishConfig - Auto-detects Server/Client context ]]
local RunService = game:GetService("RunService")
if RunService:IsServer() then
    return require(game:GetService("ServerScriptService"):WaitForChild("Configs"):WaitForChild("BossFishConfig"))
end

-- CLIENT PATH
local ConfigCache = require(script.Parent:WaitForChild("ConfigCache"))
local data = ConfigCache.Get("BossFishConfig")

local BossFishConfig = {}
for k, v in pairs(data) do BossFishConfig[k] = v end

-- Rebuild utility functions
function BossFishConfig.GetBossConfig(bossName)
    local boss = BossFishConfig.Bosses[bossName]
    if not boss then return nil end
    return {
        Name            = boss.Name,
        DisplayName     = boss.DisplayName,
        Description     = boss.Description,
        Icon            = boss.Icon,
        Health          = boss.Health,
        Strength        = boss.Strength,
        Difficulty      = boss.Difficulty,
        MinPlayers      = boss.MinPlayers or BossFishConfig.MinPlayers,
        PullTime        = boss.PullTime   or BossFishConfig.PullTime,
        Color           = boss.Color,
        AccentColor     = boss.AccentColor,
        ModelFolder     = boss.ModelFolder,
        ModelScale      = boss.ModelScale  or 1.0,
        ModelOffset     = boss.ModelOffset or Vector3.new(0, -10, 0),
        AttackInterval  = boss.AttackInterval or {Min = 5, Max = 8},
        Animations      = boss.Animations  or {},
        Rewards         = boss.Rewards,
        RageModeChance  = boss.RageModeChance or BossFishConfig.RageModeChance,
        VfxName         = boss.VfxName or "",
    }
end

function BossFishConfig.GetBossNames()
    local names = {}
    for name, _ in pairs(BossFishConfig.Bosses) do
        table.insert(names, name)
    end
    table.sort(names, function(a, b)
        local da = BossFishConfig.Bosses[a].Difficulty or 0
        local db = BossFishConfig.Bosses[b].Difficulty or 0
        return da < db
    end)
    return names
end

function BossFishConfig.GetRandomAnimation(bossName)
    local boss = BossFishConfig.Bosses[bossName]
    if not boss or not boss.Animations or #boss.Animations == 0 then return nil end
    return boss.Animations[math.random(1, #boss.Animations)]
end

return BossFishConfig
