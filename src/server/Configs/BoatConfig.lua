--[[
    BOAT CONFIGURATION
    Place in ReplicatedStorage/Modules
]]

local BoatConfig = {}

-- Id is the stable save/UI key. ModelName is the actual Model name under Workspace.Boats.
BoatConfig.Boats = {
	{
		Id = "Perahu",
		ModelName = "Boat_Basic2",
		Name = "Boat 1",
		Price = 0,
		Speed = 35,
		Acceleration = 0.3,
		TurnSpeed = 0.05,
		Thumbnail = "rbxassetid://128032358749393",
		IsAvailable = true
	},
	{
		Id = "Boat_Basic",
		ModelName = "Boat_Basic",
		Name = "Boat 2",
		Price = 500,
		Speed = 70,
		Acceleration = 0.3,
		TurnSpeed = 0.05,
		Thumbnail = "rbxassetid://137956275330116",
		IsAvailable = true
	},
	{
		Id = "Perahu3",
		ModelName = "Perahu3",
		Name = "Boat 3",
		Price = 1000,
		Speed = 80,
		Acceleration = 0.3,
		TurnSpeed = 0.055,
		Thumbnail = "rbxassetid://113734792013655",
		IsAvailable = true
	},
	{
		Id = "Perahu4",
		ModelName = "Perahu4",
		Name = "Boat 4",
		Price = 1500,
		Speed = 85,
		Acceleration = 0.3,
		TurnSpeed = 0.055,
		Thumbnail = "rbxassetid://126271349780338",
		IsAvailable = true
	},
	{
		Id = "Boat5",
		ModelName = "Boat5",
		Name = "Boat 5",
		Price = 2000,
		Speed = 90,
		Acceleration = 0.35,
		TurnSpeed = 0.06,
		Thumbnail = "rbxassetid://126175785990759",
		IsAvailable = true
	},
	{
		Id = "Boat_Basic",
		ModelName = "Boat_Basic",
		Name = "Boat_Basic",
		Price = 2500,
		Speed = 95,
		Acceleration = 0.35,
		TurnSpeed = 0.06,
		Thumbnail = "rbxassetid://134029962417967",
		IsAvailable = true
	},
	{
		Id = "Boat_Dragon",
		ModelName = "Boat_Dragon",
		Name = "Boat_Dragon",
		Price = 4000,
		Speed = 100,
		Acceleration = 0.4,
		TurnSpeed = 0.065,
		Thumbnail = "rbxassetid://106911702735206",
		IsAvailable = true
	},
	{
		Id = "Boat_Pirates",
		ModelName = "Boat_Pirates",
		Name = "Boat_Pirates",
		Price = 6000,
		Speed = 100,
		Acceleration = 0.4,
		TurnSpeed = 0.065,
		Thumbnail = "rbxassetid://89743829850727",
		IsAvailable = true
	},
	{
		Id = "Boat_Space",
		ModelName = "Boat_Space",
		Name = "Boat_Space",
		Price = 8000,
		Speed = 100,
		Acceleration = 0.4,
		TurnSpeed = 0.07,
		Thumbnail = "rbxassetid://120187651147178",
		IsAvailable = true
	},
	{
		Id = "Boat_Tent",
		ModelName = "Boat_Tent",
		Name = "Boat_Tent",
		Price = 10000,
		Speed = 100,
		Acceleration = 0.41,
		TurnSpeed = 0.07,
		Thumbnail = "rbxassetid://94241584582488",
		IsAvailable = true
	},
	{
		Id = "Boat_Tires",
		ModelName = "Boat_Tires",
		Name = "Boat_Tires",
		Price = 12500,
		Speed = 120,
		Acceleration = 0.42,
		TurnSpeed = 0.075,
		Thumbnail = "rbxassetid://133166294246178",
		IsAvailable = true
	},
	{
		Id = "Boat_Tribes",
		ModelName = "Boat_Tribes",
		Name = "Boat_Tribes",
		Price = 15000,
		Speed = 125,
		Acceleration = 0.44,
		TurnSpeed = 0.08,
		Thumbnail = "rbxassetid://93194584078771",
		IsAvailable = true
	}
}

return BoatConfig
