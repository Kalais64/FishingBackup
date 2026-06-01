--[[
    BOAT CONFIGURATION
    Place in ReplicatedStorage/Modules
]]

local BoatConfig = {}

-- Id is the stable save/UI key. ModelName is the actual Model name under Workspace.Boats.
BoatConfig.Boats = {
	{
		Id = "Boat_Basic",
		ModelName = "Boat_Basic",
		Name = "Boat Basic",
		Price = 300,
		Speed = 70,
		Acceleration = 300,
		TurnSpeed = 0.05,
		Thumbnail = "rbxassetid://83403493302252",
		IsAvailable = true,
		Rarity = "Common",
		UnlockLevel = 1,
		AcquireMethod = "Coins / Pier NPC"
	},
	{
		Id = "Boat_Dragon",
		ModelName = "Boat_Dragon",
		Name = "Boat Dragon",
		Price = 1200000,
		Speed = 100,
		Acceleration = 400,
		TurnSpeed = 0.065,
		Thumbnail = "rbxassetid://109792554098018",
		IsAvailable = true,
		Rarity = "Mythic",
		UnlockLevel = 75,
		AcquireMethod = "Coins / late island NPC"
	},
	{
		Id = "Boat_Pirates",
		ModelName = "Boat_Pirates",
		Name = "Boat Pirates",
		Price = 70000,
		Speed = 100,
		Acceleration = 400,
		TurnSpeed = 0.065,
		Thumbnail = "rbxassetid://123883833987443",
		IsAvailable = true,
		Rarity = "Rare",
		UnlockLevel = 25,
		AcquireMethod = "Coins / pier NPC"
	},
	{
		Id = "Boat_Space",
		ModelName = "Boat_Space",
		Name = "Boat Space",
		Price = 999,
		Speed = 100,
		Acceleration = 400,
		TurnSpeed = 0.07,
		Thumbnail = "rbxassetid://104882616417431",
		IsAvailable = true,
		Rarity = "Exclusive",
		UnlockLevel = 0,
		AcquireMethod = "Gamepass / premium"
	},
	{
		Id = "Boat_Tent",
		ModelName = "Boat_Tent",
		Name = "Boat Tent",
		Price = 1100,
		Speed = 100,
		Acceleration = 410,
		TurnSpeed = 0.07,
		Thumbnail = "rbxassetid://82805048726043",
		IsAvailable = true,
		Rarity = "Common",
		UnlockLevel = 5,
		AcquireMethod = "Coins / pier NPC"
	},
	{
		Id = "Boat_Tires",
		ModelName = "Boat_Tires",
		Name = "Boat Tires",
		Price = 180000,
		Speed = 120,
		Acceleration = 420,
		TurnSpeed = 0.075,
		Thumbnail = "rbxassetid://136957973899685",
		IsAvailable = true,
		Rarity = "Epic",
		UnlockLevel = 45,
		AcquireMethod = "Coins / island NPC"
	},
	{
		Id = "Boat_Tribes",
		ModelName = "Boat_Tribes",
		Name = "Boat Tribes",
		Price = 25000,
		Speed = 125,
		Acceleration = 440,
		TurnSpeed = 0.08,
		Thumbnail = "rbxassetid://13793134873533",
		IsAvailable = true,
		Rarity = "Uncommon",
		UnlockLevel = 15,
		AcquireMethod = "Coins / island NPC"
	}
}

return BoatConfig
