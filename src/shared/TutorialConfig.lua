local TutorialConfig = {}

TutorialConfig.DoneStep = 10
TutorialConfig.TotalSteps = 9
TutorialConfig.CatchGoalAfterAquarium = 3

TutorialConfig.TargetDistance = {
	Dock = 45,
	Base = 28,
	ShopTeleport = 95,
	FishermanShop = 24,
	RodShop = 24,
}

TutorialConfig.Steps = {
	[1] = {
		Name = "EquipRod",
		Text = "Equip your fishing rod from hotbar slot 1.",
	},
	[2] = {
		Name = "CatchFirstFish",
		Text = "Go to the Dock, cast your line into the water, and catch your first fish.",
	},
	[3] = {
		Name = "GoToBase",
		Text = "Go back to base. Follow the beam to the Base Proximity Prompt.",
	},
	[4] = {
		Name = "OpenAquarium",
		Text = "Press E at the base prompt to open your Fish Aquarium.",
	},
	[5] = {
		Name = "PlaceFishInAquarium",
		Text = "Press the '+ Add' button to place fish from your inventory into the aquarium.",
	},
	[6] = {
		Name = "CatchThreeFish",
		Text = "Catch 3 more fish at the Dock.",
	},
	[7] = {
		Name = "TeleportToShop",
		Text = "Press the 'Shop' button on the HUD to teleport to the Shop area.",
	},
	[8] = {
		Name = "SellFish",
		Text = "Follow the beam to the Fish Shop, open 'Sell Fish', and sell at least 1 fish.",
	},
	[9] = {
		Name = "BuyNewRod",
		Text = "Now go to the Equipment Shop (Rod Shop), press E, and buy a new rod.",
	},
}

return TutorialConfig
