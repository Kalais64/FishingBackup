-- HOTBARCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local HotbarController = Knit.CreateController({ Name = "HotbarController", _trove = Janitor.new() })

local function runHotbarLegacyUI()
--[[
    HOTBAR CLIENT (v2)
    Place in StarterPlayerScripts

    Layout:
        Slot 1       : Rod
                        - Tap / key "1"   : equip / unequip rod in hand
                        - Long-press      : open Equipment window on Rods tab
        Slot 2 .. 9  : Fish (8 customizable fish slots)
                        - Tap / key "2..9": equip / unequip fish tool in hand
                        - Long-press      : open Fish Inventory popup
                                            (drag/drop fish inventory-hotbar)

    Fish slot assignments persist only for the current session (in-memory).
    Player can freely rearrange by dragging fish icons from the inventory grid
    onto any of the 8 hotbar fish slots, or drag a hotbar fish back into the grid
    to unassign it.
]]

local Players            = game:GetService("Players")
local ActualReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedStorage  = KnitRemoteBridge.WrapReplicatedStorage(ActualReplicatedStorage)
local UserInputService   = game:GetService("UserInputService")
local TweenService       = game:GetService("TweenService")

local player    = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")

local DEBUG_ENABLED = false -- Enable debug output
local __print = print
local __warn = warn

local function gatedPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function gatedWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = gatedPrint
local warn = gatedWarn

-- CONFIG / REMOTES
local modulesFolder = ReplicatedStorage:WaitForChild("Modules", 10)
local RodShopConfig = require(modulesFolder:WaitForChild("RodShopConfig"))
local FishConfig    = require(modulesFolder:WaitForChild("FishConfig"))
local FishInventorySerializer = require(modulesFolder:WaitForChild("FishInventorySerializer"))

local rodShopRemotes   = ReplicatedStorage:WaitForChild("RodShopRemotes", 15)
local inventoryRemotes = ReplicatedStorage:FindFirstChild("InventoryRemotes")

local getOwnedItemsFunc     = rodShopRemotes and rodShopRemotes:WaitForChild("GetOwnedItems", 5)
local equipRodEvent         = rodShopRemotes and rodShopRemotes:WaitForChild("EquipRod", 5)
local equipmentChangedEvent = rodShopRemotes and rodShopRemotes:FindFirstChild("EquipmentChanged")

-- Prefer FishInventory remote with weights.
local getFishInventoryFunc = nil
local fishSoldEvent        = nil
local shopRemotes = ReplicatedStorage:WaitForChild("FishermanShopRemotes", 15)
if shopRemotes then
	getFishInventoryFunc = shopRemotes:FindFirstChild("GetFishInventory")
	fishSoldEvent        = shopRemotes:FindFirstChild("FishSold")
end
if not getFishInventoryFunc then
	for _, folder in ipairs({ inventoryRemotes, ReplicatedStorage }) do
		if folder then
			local f = folder:FindFirstChild("GetFishInventory")
			if f and f:IsA("RemoteFunction") then getFishInventoryFunc = f; break end
		end
	end
end

local fishCaughtEvent       = ReplicatedStorage:FindFirstChild("FishCaughtEvent")
local inventoryUpdatedEvent = inventoryRemotes and inventoryRemotes:FindFirstChild("InventoryUpdated")

-- STYLE
local COLORS = {
	SlotBg        = Color3.fromRGB(22, 22, 26),
	SlotBgHover   = Color3.fromRGB(32, 32, 38),
	Border        = Color3.fromRGB(55, 55, 62),
	Held          = Color3.fromRGB(85, 205, 125),
	RodAccent     = Color3.fromRGB(70, 140, 255),
	FishAccent    = Color3.fromRGB(90, 200, 160),
	PanelBg       = Color3.fromRGB(18, 18, 22),
	HeaderBg      = Color3.fromRGB(26, 26, 32),
	Text          = Color3.fromRGB(240, 240, 240),
	SubText       = Color3.fromRGB(170, 170, 180),
	Empty         = Color3.fromRGB(140, 140, 150),
	Accent        = Color3.fromRGB(70, 130, 255),
	Danger        = Color3.fromRGB(237, 66, 69),
	Common        = Color3.fromRGB(200, 200, 200),
	Uncommon      = Color3.fromRGB(100, 255, 100),
	Rare          = Color3.fromRGB(80, 150, 255),
	Epic          = Color3.fromRGB(200, 100, 255),
	Legendary     = Color3.fromRGB(255, 170, 0),
	Mythic        = Color3.fromRGB(255, 50, 100),
	Secret        = Color3.fromRGB(255, 230, 50),
	Monster       = Color3.fromRGB(255, 70, 70),
}

local LONG_PRESS_TIME = 0.35
local SLOT_COUNT      = 9
local FISH_SLOT_START = 2
local rarityRank = {
	Common = 1, Uncommon = 2, Rare = 3, Epic = 4,
	Legendary = 5, Mythic = 6, Secret = 7, Monster = 8,
}

-- STATE
local equipmentData = { OwnedRods = {}, OwnedFloaters = {}, EquippedRod = nil, EquippedFloater = nil }
local fishInventory = {} -- fishId] = { fishId, count, name, rarity, image, price }
local fishInventoryEntries = {} -- { entryKey, fishId, instanceId, weight, ... }
local fishInventoryEntryMap = {} -- entryKey] = entry
local hotbarFish    = {} -- slotIdx] = entryKey
local slots         = {}
local fishPanelRefs = nil
local dragState     = nil

-- FISH EQUIP ANIMATION
local FISH_EQUIP_ANIM_ID = "rbxassetid://110798711740536"
local currentFishAnimTrack = nil
local hookedFishTools      = {} -- tool instance -> true (to avoid double-hooking)

local function stopFishEquipAnim()
	if currentFishAnimTrack and currentFishAnimTrack.IsPlaying then
		currentFishAnimTrack:Stop()
	end
	currentFishAnimTrack = nil
end

local function playFishEquipAnim()
	local c = player.Character
	if not c then return end
	local hum = c:FindFirstChildOfClass("Humanoid")
	if not hum then return end
	local animator = hum:FindFirstChildOfClass("Animator")
		or Instance.new("Animator", hum)
	stopFishEquipAnim()
	local anim = Instance.new("Animation")
	anim.AnimationId = FISH_EQUIP_ANIM_ID
	local track = animator:LoadAnimation(anim)
	track:Play()
	currentFishAnimTrack = track
	anim:Destroy()
end

local function hookFishToolAnim(tool)
	if hookedFishTools[tool] then return end
	if not tool:GetAttribute("IsFishTool") then return end
	hookedFishTools[tool] = true
	tool.Equipped:Connect(function()
		playFishEquipAnim()
	end)
	tool.Unequipped:Connect(function()
		stopFishEquipAnim()
	end)
	tool.AncestryChanged:Connect(function()
		if not tool:IsDescendantOf(game) then
			hookedFishTools[tool] = nil
		end
	end)
end

-- HELPERS
local function rarityColor(r) return (r and COLORS[r]) or COLORS.Common end
local function getHumanoid()
	local c = player.Character
	return c and c:FindFirstChildOfClass("Humanoid")
end
local function getFishImage(fishId)
	if FishConfig.GetFishImage then return FishConfig.GetFishImage(fishId) end
	local fd = FishConfig.Fish[fishId]
	return fd and fd.ImageID or ""
end

local function compactWeightText(weightFormatted, weight)
	if type(weightFormatted) == "string" and weightFormatted ~= "" then
		return weightFormatted:gsub("%s+", "")
	end

	local numericWeight = tonumber(weight)
	if not numericWeight or numericWeight <= 0 then
		return ""
	end

	if numericWeight >= 1000 then
		return string.format("%.1ft", numericWeight / 1000)
	end

	return string.format("%.1fkg", numericWeight)
end

local function makeFishInventoryEntry(record, fallbackIndex)
	if type(record) ~= "table" or not record.FishId then
		return nil
	end

	return {
		entryKey = tostring(record.InstanceId or (record.FishId .. ":" .. tostring(fallbackIndex))),
		fishId = record.FishId,
		instanceId = record.InstanceId,
		count = tonumber(record.Count) or 1,
		name = record.Name or record.FishId,
		rarity = record.Rarity or "Common",
		image = (record.ImageID and record.ImageID ~= "") and record.ImageID or getFishImage(record.FishId),
		price = record.Price or 0,
		weight = tonumber(record.Weight or record.MaxWeight) or 0,
		weightFormatted = record.WeightFormatted or record.MaxWeightFormatted,
		weightTier = record.WeightTier,
	}
end

local function getFishInventoryEntry(entryKey)
	if type(entryKey) ~= "string" then
		return nil
	end
	return fishInventoryEntryMap[entryKey]
end

-- 3D VIEWPORT FOR FISH
local fishModelsFolder = ReplicatedStorage:FindFirstChild("FishModels")
local fishMonsterFolder = ReplicatedStorage:FindFirstChild("Fish_Monster")

local function findFishModel(fishId)
	-- 1. Try finding in Fish_Monster folder first (for Boss Event / Monster Fish rewards)
	if fishMonsterFolder then
		local direct = fishMonsterFolder:FindFirstChild(fishId)
		if direct then return direct end

		-- Check for alternative names / Crocodile_Monster mapping
		local fishData = FishConfig and FishConfig.Fish and FishConfig.Fish[fishId]
		local fishName = fishData and fishData.Name or fishId
		local altName = fishName:gsub("Monster", ""):gsub(" ", "")
		local altDirect = fishMonsterFolder:FindFirstChild(fishName) or fishMonsterFolder:FindFirstChild(altName)
		if altDirect then return altDirect end
		
		-- Specific hardcoded mapping for Crocodile_Monster
		if fishId == "Crocodile_Monster" then
			local croc = fishMonsterFolder:FindFirstChild("Crocodile")
			if croc then return croc end
		end
	end

	-- 2. Try standard FishModels folder
	if fishModelsFolder then
		for _, rarityFolder in ipairs(fishModelsFolder:GetChildren()) do
			local model = rarityFolder:FindFirstChild(fishId)
			if model then return model end
			
			local fishData = FishConfig and FishConfig.Fish and FishConfig.Fish[fishId]
			local fishName = fishData and fishData.Name or fishId
			if fishName ~= fishId then
				local altModel = rarityFolder:FindFirstChild(fishName)
				if altModel then return altModel end
			end
		end
	end
	return nil
end

local function hasTrueImage(fishId)
	local fd = FishConfig.Fish[fishId]
	return fd and fd.ImageID and fd.ImageID ~= ""
end

local function setupSlotViewport(slot, fishId)
	-- Remove any old viewport
	local old = slot.button:FindFirstChild("FishViewport")
	if old then old:Destroy() end

	if not fishId then return false end
	local model = findFishModel(fishId)
	if not model then return false end

	local viewport = Instance.new("ViewportFrame")
	viewport.Name = "FishViewport"
	viewport.AnchorPoint = Vector2.new(0.5, 0.5)
	viewport.Position = UDim2.new(0.5, 0, 0.5, 0)
	viewport.Size = UDim2.new(1, -6, 1, -12)
	viewport.BackgroundTransparency = 1
	viewport.ZIndex = 2
	viewport.Parent = slot.button

	local fishClone = model:Clone()
	local cf, size = fishClone:GetBoundingBox()
	local maxDim = math.max(size.X, size.Y, size.Z)

	local cam = Instance.new("Camera")
	cam.CameraType = Enum.CameraType.Scriptable
	local dist = maxDim * 1.4
	cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, maxDim * 0.15, dist), cf.Position)
	cam.Parent = viewport
	viewport.CurrentCamera = cam

	fishClone.Parent = viewport

	local light = Instance.new("PointLight")
	light.Brightness = 1
	light.Range = maxDim * 4
	light.Parent = cam

	return true
end

local function findRodTool()
	local c = player.Character
	if c then
		for _, t in ipairs(c:GetChildren()) do
			if t:IsA("Tool") and not t:GetAttribute("IsFishTool") then return t, true end
		end
	end
	local bp = player:FindFirstChildOfClass("Backpack")
	if bp then
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and not t:GetAttribute("IsFishTool") then return t, false end
		end
	end
	return nil, false
end


local function findFishTool(entry)
	if type(entry) ~= "table" then
		return nil, false
	end
	local fishId = entry.fishId
	local instanceId = entry.instanceId
	local function scan(parent)
		if not parent then return nil, false end
		for _, t in ipairs(parent:GetChildren()) do
			if t:IsA("Tool") and t:GetAttribute("IsFishTool") and t:GetAttribute("FishId") == fishId then
				if type(instanceId) == "string" and instanceId ~= "" and t:GetAttribute("FishInstanceId") ~= instanceId then
					continue
				end
				return t, parent == player.Character
			end
		end
		return nil, false
	end
	local t, held = scan(player.Character)
	if t then return t, held end
	return scan(player:FindFirstChildOfClass("Backpack"))
end

-- HOTBAR UI
local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HotbarGUI"
screenGui.ResetOnSpawn = false
screenGui.IgnoreGuiInset = true
screenGui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
screenGui.DisplayOrder = 10
screenGui.Parent = playerGui

local hotbarFrame = Instance.new("Frame")
hotbarFrame.Name = "HotbarContainer"
hotbarFrame.AnchorPoint = Vector2.new(0.5, 1)
hotbarFrame.Position = UDim2.new(0.5, 0, 1, -18)
hotbarFrame.Size = UDim2.new(0, 540, 0, 62)
hotbarFrame.BackgroundColor3 = Color3.fromRGB(14, 14, 17)
hotbarFrame.BackgroundTransparency = 1
hotbarFrame.BorderSizePixel = 0
hotbarFrame.Parent = screenGui

do
	local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 10) corner.Parent = hotbarFrame
	local pad = Instance.new("UIPadding")
	pad.PaddingTop    = UDim.new(0, 5)
	pad.PaddingBottom = UDim.new(0, 5)
	pad.PaddingLeft   = UDim.new(0, 6)
	pad.PaddingRight  = UDim.new(0, 6)
	pad.Parent = hotbarFrame
	local sc = Instance.new("UISizeConstraint")
	sc.MinSize = Vector2.new(340, 46)
	sc.MaxSize = Vector2.new(600, 72)
	sc.Parent = hotbarFrame
	local lay = Instance.new("UIListLayout")
	lay.FillDirection = Enum.FillDirection.Horizontal
	lay.HorizontalAlignment = Enum.HorizontalAlignment.Center
	lay.VerticalAlignment   = Enum.VerticalAlignment.Center
	lay.Padding = UDim.new(0, 4)
	lay.SortOrder = Enum.SortOrder.LayoutOrder
	lay.Parent = hotbarFrame
end

local function makeSlot(index, accentColor, defaultLabel)
	local frame = Instance.new("Frame")
	frame.Name = "Slot" .. index
	frame.LayoutOrder = index
	frame.Size = UDim2.new(0, 52, 1, 0)
	frame.BackgroundColor3 = COLORS.SlotBg
	frame.BorderSizePixel = 0
	frame.Parent = hotbarFrame

	local ratio = Instance.new("UIAspectRatioConstraint")
	ratio.AspectRatio = 1
	ratio.Parent = frame
	local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 8) corner.Parent = frame
	local stroke = Instance.new("UIStroke") stroke.Color = COLORS.Border stroke.Thickness = 1.5 stroke.Parent = frame

	local button = Instance.new("ImageButton")
	button.Name = "Button"
	button.Size = UDim2.new(1, 0, 1, 0)
	button.BackgroundTransparency = 1
	button.Image = ""
	button.AutoButtonColor = false
	button.Parent = frame

	local icon = Instance.new("ImageLabel")
	icon.Name = "Icon"
	icon.AnchorPoint = Vector2.new(0.5, 0.5)
	icon.Position = UDim2.new(0.5, 0, 0.5, 0)
	icon.Size = UDim2.new(1, -10, 1, -16)
	icon.BackgroundTransparency = 1
	icon.ScaleType = Enum.ScaleType.Fit
	icon.Image = ""
	icon.Parent = button

	local placeholder = Instance.new("TextLabel")
	placeholder.AnchorPoint = Vector2.new(0.5, 0.5)
	placeholder.Position = UDim2.new(0.5, 0, 0.5, 0)
	placeholder.Size = UDim2.new(1, -8, 0, 14)
	placeholder.BackgroundTransparency = 1
	placeholder.Font = Enum.Font.GothamBold
	placeholder.TextSize = 11
	placeholder.TextColor3 = COLORS.Empty
	placeholder.Text = defaultLabel or "—"
	placeholder.Parent = button

	local numLabel = Instance.new("TextLabel")
	numLabel.AnchorPoint = Vector2.new(0, 0)
	numLabel.Position = UDim2.new(0, 3, 0, 2)
	numLabel.Size = UDim2.new(0, 14, 0, 12)
	numLabel.BackgroundTransparency = 1
	numLabel.Font = Enum.Font.GothamBold
	numLabel.TextSize = 10
	numLabel.TextColor3 = accentColor
	numLabel.TextXAlignment = Enum.TextXAlignment.Left
	numLabel.Text = tostring(index)
	numLabel.ZIndex = 3
	numLabel.Parent = button

	local countLabel = Instance.new("TextLabel")
	countLabel.AnchorPoint = Vector2.new(1, 1)
	countLabel.Position = UDim2.new(1, -3, 1, -2)
	countLabel.Size = UDim2.new(0, 28, 0, 12)
	countLabel.BackgroundTransparency = 1
	countLabel.Font = Enum.Font.GothamBold
	countLabel.TextSize = 11
	countLabel.TextColor3 = COLORS.Text
	countLabel.TextStrokeTransparency = 0.4
	countLabel.TextXAlignment = Enum.TextXAlignment.Right
	countLabel.Text = ""
	countLabel.ZIndex = 3
	countLabel.Parent = button

	button.MouseEnter:Connect(function()
		TweenService:Create(frame, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.SlotBgHover }):Play()
	end)
	button.MouseLeave:Connect(function()
		TweenService:Create(frame, TweenInfo.new(0.12), { BackgroundColor3 = COLORS.SlotBg }):Play()
	end)

	slots[index] = {
		index = index, frame = frame, button = button, icon = icon,
		placeholder = placeholder, countLabel = countLabel, stroke = stroke, accent = accentColor,
	}
	return slots[index]
end

makeSlot(1, COLORS.RodAccent, "ROD")
for i = FISH_SLOT_START, SLOT_COUNT do
	makeSlot(i, COLORS.FishAccent, "—")
end

-- SLOT VISUAL
local function setSlotVisual(slot, opts)
	if opts.image and opts.image ~= "" then
		-- Explicit 2D image provided - clean up any stale viewport
		local oldVp = slot.button:FindFirstChild("FishViewport")
		if oldVp then oldVp:Destroy() end
		slot.icon.Image = opts.image
		slot.icon.Visible = true
		slot.placeholder.Visible = false
	elseif opts.fishId and setupSlotViewport(slot, opts.fishId) then
		-- 3D model viewport set up (setupSlotViewport cleans up old viewport internally)
		slot.icon.Image = ""
		slot.icon.Visible = false
		slot.placeholder.Visible = false
	else
		-- No real image and no 3D model - clean up any stale viewport
		local oldVp = slot.button:FindFirstChild("FishViewport")
		if oldVp then oldVp:Destroy() end
		-- Final fallback: DefaultImageID placeholder for identified fish, text for empty slots
		local fallbackImg = (opts.fishId and FishConfig and FishConfig.DefaultImageID) or ""
		if fallbackImg ~= "" then
			slot.icon.Image = fallbackImg
			slot.icon.Visible = true
			slot.placeholder.Visible = false
		else
			slot.icon.Image = ""
			slot.icon.Visible = false
			slot.placeholder.Visible = true
			if opts.placeholder then slot.placeholder.Text = opts.placeholder end
		end
	end
	slot.countLabel.Text = opts.countText or ""
	if opts.held then
		slot.stroke.Color = COLORS.Held
		slot.stroke.Thickness = 2.5
	elseif opts.strokeColor then
		slot.stroke.Color = opts.strokeColor
		slot.stroke.Thickness = 2
	else
		slot.stroke.Color = COLORS.Border
		slot.stroke.Thickness = 1.5
	end
end

local function resolveRodConfig(rodId)
	if not rodId then return nil end
	if RodShopConfig.GetRodById then
		local cfg = RodShopConfig.GetRodById(rodId)
		if cfg then return cfg end
	end
	for _, r in ipairs(RodShopConfig.Rods or {}) do
		if r.RodId == rodId or r.DisplayName == rodId or r.Name == rodId then return r end
	end
	return nil
end

local function updateRodSlot()
	local rodTool, isHeld = findRodTool()
	local rodId = rodTool and rodTool.Name or equipmentData.EquippedRod
	local cfg = resolveRodConfig(rodId)
	setSlotVisual(slots[1], {
		image = cfg and cfg.Thumbnail or "",
		strokeColor = cfg and rarityColor(cfg.Rarity) or COLORS.RodAccent,
		held = isHeld,
		placeholder = "ROD",
	})
end

local function updateFishSlot(index)
	local slot = slots[index]
	local entryKey = hotbarFish[index]
	local info = getFishInventoryEntry(entryKey)
	if info then
		local _, isHeld = findFishTool(info)
		local img = hasTrueImage(info.fishId) and getFishImage(info.fishId) or ""
		setSlotVisual(slot, {
			image = img,
			fishId = info.fishId,
			strokeColor = rarityColor(info.rarity),
			held = isHeld,
			countText = compactWeightText(info.weightFormatted, info.weight),
			placeholder = info.name or info.fishId,
		})
	else
		if entryKey and not getFishInventoryEntry(entryKey) then hotbarFish[index] = nil end
		setSlotVisual(slot, { image = "", strokeColor = COLORS.Border, held = false, placeholder = "—" })
	end
end

local function updateAllFishSlots()
	for i = FISH_SLOT_START, SLOT_COUNT do updateFishSlot(i) end
end

local function updateAll()
	updateRodSlot()
	updateAllFishSlots()
	if fishPanelRefs and fishPanelRefs.panel.Visible then fishPanelRefs.rebuildGrid() end
end

-- DATA FETCH
local function fetchEquipmentData()
	if not getOwnedItemsFunc then return end
	local ok, data = pcall(function() return getOwnedItemsFunc:InvokeServer() end)
	if ok and data then equipmentData = data end
end

local function fetchFishInventory()
	if not getFishInventoryFunc then return end
	local ok, data = pcall(function() return getFishInventoryFunc:InvokeServer() end)
	if not ok or type(data) ~= "table" then return end

	local normalized = {}
	local entries = {}
	local entryMap = {}
	if type(data.FishList) == "table" then
		for index, rec in ipairs(FishInventorySerializer.ExpandFishList(data.FishList)) do
			local info = makeFishInventoryEntry(rec, index)
			if info and info.count > 0 then
				table.insert(entries, info)
				entryMap[info.entryKey] = info
				local existing = normalized[info.fishId]
				if existing then
					existing.count += info.count
					if info.weight > (existing.weight or 0) then
						existing.weight = info.weight
						existing.weightFormatted = info.weightFormatted
						existing.weightTier = info.weightTier
					end
				else
					normalized[info.fishId] = {
						fishId = info.fishId,
						count = info.count,
						name = info.name,
						rarity = info.rarity,
						image = info.image,
						price = info.price,
						weight = info.weight,
						weightFormatted = info.weightFormatted,
						weightTier = info.weightTier,
					}
				end
			end
		end
	else
		for k, v in pairs(data) do
			local count
			if type(v) == "number" then count = v
			elseif type(v) == "table" then count = v.Count or v.Quantity or 1 end
			if count and count > 0 then
				local fd = FishConfig.Fish[k]
				normalized[k] = {
					fishId = k, count = count,
					name = fd and fd.Name or k,
					rarity = fd and fd.Rarity or "Common",
					image = getFishImage(k),
					price = fd and fd.Price or 0,
				}
				table.insert(entries, {
					entryKey = tostring(k),
					fishId = k,
					count = count,
					name = fd and fd.Name or k,
					rarity = fd and fd.Rarity or "Common",
					image = getFishImage(k),
					price = fd and fd.Price or 0,
				})
				entryMap[tostring(k)] = entries[#entries]
			end
		end
	end
	fishInventory = normalized
	fishInventoryEntries = entries
	fishInventoryEntryMap = entryMap

	-- Drop stale assignments
	local assigned = {}
	for i = FISH_SLOT_START, SLOT_COUNT do
		local entryKey = hotbarFish[i]
		if entryKey and not fishInventoryEntryMap[entryKey] then hotbarFish[i] = nil
		elseif entryKey then assigned[entryKey] = true end
	end

	-- Auto-fill empty slots with unassigned fish, sorted by rarity
	local unassigned = {}
	for _, info in ipairs(fishInventoryEntries) do
		if not assigned[info.entryKey] then table.insert(unassigned, info) end
	end
	table.sort(unassigned, function(a, b)
		local ra = rarityRank[a.rarity] or 0
		local rb = rarityRank[b.rarity] or 0
		if ra ~= rb then return ra > rb end
		local wa = tonumber(a.weight) or 0
		local wb = tonumber(b.weight) or 0
		if wa ~= wb then return wa > wb end
		return a.name < b.name
	end)
	for _, info in ipairs(unassigned) do
		for i = FISH_SLOT_START, SLOT_COUNT do
			if not hotbarFish[i] then hotbarFish[i] = info.entryKey; break end
		end
	end
end

local function refreshAll()
	fetchEquipmentData()
	fetchFishInventory()
	updateAll()
end

-- SLOT ACTIONS
local function toggleRod()
	local rodTool, isHeld = findRodTool()
	local hum = getHumanoid()
	if not hum then return end
	if isHeld then
		hum:UnequipTools()
	elseif rodTool then
		hum:EquipTool(rodTool)
	else
		if equipmentData.EquippedRod and equipRodEvent then
			equipRodEvent:FireServer(equipmentData.EquippedRod)
		end
	end
	task.delay(0.05, updateRodSlot)
end

local function toggleFishSlot(index)
	local info = getFishInventoryEntry(hotbarFish[index])
	if not info then return end
	local hum = getHumanoid()
	if not hum then return end
	local tool, isHeld = findFishTool(info)
	if isHeld then
		hum:UnequipTools()
	elseif tool then
		hum:EquipTool(tool)
	end
	task.delay(0.05, updateAllFishSlots)
end

local openFishInventoryPanel -- forward
local function onSlotShortPress(index)
	if index == 1 then toggleRod() else toggleFishSlot(index) end
end
local function onSlotLongPress(index)
	if index == 1 then
		if _G.OpenEquipmentUI then _G.OpenEquipmentUI("Rods") end
	else
		openFishInventoryPanel()
	end
end

-- DRAG & DROP
local function slotAtPoint(x, y)
	for i = FISH_SLOT_START, SLOT_COUNT do
		local s = slots[i]
		local pos, sz = s.frame.AbsolutePosition, s.frame.AbsoluteSize
		if x >= pos.X and x <= pos.X + sz.X and y >= pos.Y and y <= pos.Y + sz.Y then
			return i
		end
	end
	return nil
end

local function isPointInGrid(x, y)
	if not fishPanelRefs then return false end
	local g = fishPanelRefs.grid
	local pos, sz = g.AbsolutePosition, g.AbsoluteSize
	return x >= pos.X and x <= pos.X + sz.X and y >= pos.Y and y <= pos.Y + sz.Y
end

local function clearDragGhost()
	if dragState and dragState.ghost then dragState.ghost:Destroy() end
	dragState = nil
end

local function assignFishToSlot(entryKey, slotIndex)
	if slotIndex < FISH_SLOT_START or slotIndex > SLOT_COUNT then return end
	local prevSlotOfFish
	for i = FISH_SLOT_START, SLOT_COUNT do
		if hotbarFish[i] == entryKey then prevSlotOfFish = i; break end
	end
	local prevFishInTarget = hotbarFish[slotIndex]
	hotbarFish[slotIndex] = entryKey
	if prevSlotOfFish and prevSlotOfFish ~= slotIndex then
		hotbarFish[prevSlotOfFish] = prevFishInTarget
	end
	updateAllFishSlots()
end

local function startDrag(entryKey, originSlot, pointerPos)
	local info = getFishInventoryEntry(entryKey)
	if not info then return end
	clearDragGhost()

	local ghost = Instance.new("Frame")
	ghost.Name = "DragGhost"
	ghost.AnchorPoint = Vector2.new(0.5, 0.5)
	ghost.Size = UDim2.new(0, 56, 0, 56)
	ghost.BackgroundColor3 = COLORS.SlotBg
	ghost.BackgroundTransparency = 0.15
	ghost.BorderSizePixel = 0
	ghost.ZIndex = 30
	ghost.Position = UDim2.fromOffset(pointerPos.X, pointerPos.Y)
	ghost.Parent = screenGui
	local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 8) corner.Parent = ghost
	local stroke = Instance.new("UIStroke")
	stroke.Color = rarityColor(info.rarity)
	stroke.Thickness = 2
	stroke.Parent = ghost
	local icon = Instance.new("ImageLabel")
	icon.BackgroundTransparency = 1
	icon.Size = UDim2.new(1, -8, 1, -8)
	icon.Position = UDim2.new(0, 4, 0, 4)
	icon.ScaleType = Enum.ScaleType.Fit
	icon.ZIndex = 31
	icon.Parent = ghost

	if hasTrueImage(info.fishId) then
		icon.Image = getFishImage(info.fishId)
	else
		local model = findFishModel(info.fishId)
		if model then
			icon.Image = ""
			icon.Visible = false
			local vp = Instance.new("ViewportFrame")
			vp.Name = "FishViewport"
			vp.BackgroundTransparency = 1
			vp.Size = UDim2.new(1, -8, 1, -8)
			vp.Position = UDim2.new(0, 4, 0, 4)
			vp.ZIndex = 31
			vp.Parent = ghost
			local fishClone = model:Clone()
			local cf, sz = fishClone:GetBoundingBox()
			local maxDim = math.max(sz.X, sz.Y, sz.Z)
			local cam = Instance.new("Camera")
			cam.CameraType = Enum.CameraType.Scriptable
			cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, maxDim * 0.15, maxDim * 1.4), cf.Position)
			cam.Parent = vp
			vp.CurrentCamera = cam
			fishClone.Parent = vp
			local light = Instance.new("PointLight")
			light.Brightness = 1
			light.Range = maxDim * 4
			light.Parent = cam
		else
			-- No 3D model: use DefaultImageID as fallback icon
			local fallbackImg = FishConfig.DefaultImageID or ""
			icon.Image = fallbackImg
			icon.Visible = fallbackImg ~= ""
		end
	end

	dragState = { entryKey = entryKey, originSlot = originSlot, ghost = ghost, moved = false, startPos = pointerPos }
end

local function updateDragPosition(x, y)
	if not dragState then return end
	-- Avoid treating drags as clicks
	local dx = x - dragState.startPos.X
	local dy = y - dragState.startPos.Y
	if dx * dx + dy * dy > 36 then dragState.moved = true end
	dragState.ghost.Position = UDim2.fromOffset(x, y)
end

local function finishDrag(x, y)
	if not dragState then return end
	local entryKey = dragState.entryKey
	local origin = dragState.originSlot
	local moved  = dragState.moved
	clearDragGhost()
	if not moved then return end -- treat as a click; no drop action

	local target = slotAtPoint(x, y)
	if target then
		assignFishToSlot(entryKey, target)
	elseif origin and isPointInGrid(x, y) then
		hotbarFish[origin] = nil
		updateAllFishSlots()
	end
	if fishPanelRefs and fishPanelRefs.panel.Visible then
		fishPanelRefs.rebuildGrid()
	end
end

UserInputService.InputChanged:Connect(function(input)
	if not dragState then return end
	if input.UserInputType == Enum.UserInputType.MouseMovement
		or input.UserInputType == Enum.UserInputType.Touch then
		updateDragPosition(input.Position.X, input.Position.Y)
	end
end)
UserInputService.InputEnded:Connect(function(input)
	if not dragState then return end
	if input.UserInputType == Enum.UserInputType.MouseButton1
		or input.UserInputType == Enum.UserInputType.Touch then
		finishDrag(input.Position.X, input.Position.Y)
	end
end)

-- INPUT: SHORT vs LONG PRESS
local function wireSlotInput(index)
	local slot = slots[index]
	local pressStart
	local longFired
	local longThread

	slot.button.InputBegan:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then

			-- Drag fish slots when inventory is open.
			if index >= FISH_SLOT_START and fishPanelRefs and fishPanelRefs.panel.Visible then
				local entryKey = hotbarFish[index]
				if entryKey then
					startDrag(entryKey, index, Vector2.new(input.Position.X, input.Position.Y))
				end
				return
			end

			pressStart = os.clock()
			longFired  = false
			if longThread then task.cancel(longThread) end
			longThread = task.delay(LONG_PRESS_TIME, function()
				if pressStart then
					longFired = true
					onSlotLongPress(index)
				end
			end)
			TweenService:Create(slot.frame, TweenInfo.new(0.08),
				{ BackgroundColor3 = COLORS.SlotBgHover }):Play()
		end
	end)

	slot.button.InputEnded:Connect(function(input)
		if input.UserInputType == Enum.UserInputType.MouseButton1
			or input.UserInputType == Enum.UserInputType.Touch then
			if pressStart and not longFired then
				onSlotShortPress(index)
			end
			pressStart = nil
			if longThread then task.cancel(longThread); longThread = nil end
			TweenService:Create(slot.frame, TweenInfo.new(0.12),
				{ BackgroundColor3 = COLORS.SlotBg }):Play()
		end
	end)
	slot.button.MouseLeave:Connect(function()
		if pressStart then
			pressStart = nil
			if longThread then task.cancel(longThread); longThread = nil end
		end
	end)
end

for i = 1, SLOT_COUNT do wireSlotInput(i) end

-- Keyboard 1..9
local KEY_TO_SLOT = {
	[Enum.KeyCode.One]=1, [Enum.KeyCode.Two]=2, [Enum.KeyCode.Three]=3,
	[Enum.KeyCode.Four]=4, [Enum.KeyCode.Five]=5, [Enum.KeyCode.Six]=6,
	[Enum.KeyCode.Seven]=7, [Enum.KeyCode.Eight]=8, [Enum.KeyCode.Nine]=9,
}
local keyStart, keyLong = {}, {}
UserInputService.InputBegan:Connect(function(input, gp)
	if gp then return end
	local s = KEY_TO_SLOT[input.KeyCode]; if not s then return end
	keyStart[s] = os.clock()
	if keyLong[s] then task.cancel(keyLong[s]) end
	keyLong[s] = task.delay(LONG_PRESS_TIME, function()
		if keyStart[s] then keyStart[s] = "long"; onSlotLongPress(s) end
	end)
end)
UserInputService.InputEnded:Connect(function(input, gp)
	local s = KEY_TO_SLOT[input.KeyCode]; if not s then return end
	local st = keyStart[s]
	keyStart[s] = nil
	if keyLong[s] then task.cancel(keyLong[s]); keyLong[s] = nil end
	if st and st ~= "long" and not gp then onSlotShortPress(s) end
end)

-- FISH INVENTORY PANEL
local function buildFishPanel()
	if fishPanelRefs then return fishPanelRefs end

	local panel = Instance.new("Frame")
	panel.Name = "FishInventoryPanel"
	panel.AnchorPoint = Vector2.new(0.5, 0.5)
	panel.Position = UDim2.new(0.5, 0, 0.5, 0)
	panel.Size = UDim2.new(0, 520, 0, 420)
	panel.BackgroundColor3 = COLORS.PanelBg
	panel.BackgroundTransparency = 0.05
	panel.BorderSizePixel = 0
	panel.Visible = false
	panel.ZIndex = 20
	panel.Parent = screenGui

	local sizeC = Instance.new("UISizeConstraint")
	sizeC.MinSize = Vector2.new(360, 300)
	sizeC.MaxSize = Vector2.new(620, 520)
	sizeC.Parent = panel
	local corner = Instance.new("UICorner") corner.CornerRadius = UDim.new(0, 12) corner.Parent = panel
	local stroke = Instance.new("UIStroke") stroke.Color = COLORS.Border stroke.Thickness = 1 stroke.Parent = panel

	local header = Instance.new("Frame")
	header.Size = UDim2.new(1, 0, 0, 42)
	header.BackgroundColor3 = COLORS.HeaderBg
	header.BorderSizePixel = 0
	header.ZIndex = 21
	header.Parent = panel
	local hc = Instance.new("UICorner") hc.CornerRadius = UDim.new(0, 12) hc.Parent = header

	local title = Instance.new("TextLabel")
	title.BackgroundTransparency = 1
	title.Position = UDim2.new(0, 14, 0, 0)
	title.Size = UDim2.new(1, -60, 1, 0)
	title.Font = Enum.Font.GothamBold
	title.TextSize = 16
	title.TextColor3 = COLORS.Text
	title.TextXAlignment = Enum.TextXAlignment.Left
	title.Text = "🐟 Fish Inventory — drag to hotbar"
	title.ZIndex = 22
	title.Parent = header

	local closeBtn = Instance.new("TextButton")
	closeBtn.AnchorPoint = Vector2.new(1, 0.5)
	closeBtn.Position = UDim2.new(1, -8, 0.5, 0)
	closeBtn.Size = UDim2.new(0, 30, 0, 30)
	closeBtn.BackgroundColor3 = COLORS.Danger
	closeBtn.Text = "✕"
	closeBtn.Font = Enum.Font.GothamBold
	closeBtn.TextSize = 14
	closeBtn.TextColor3 = COLORS.Text
	closeBtn.ZIndex = 22
	closeBtn.Parent = header
	local cbc = Instance.new("UICorner") cbc.CornerRadius = UDim.new(0, 6) cbc.Parent = closeBtn

	local subtitle = Instance.new("TextLabel")
	subtitle.BackgroundTransparency = 1
	subtitle.Position = UDim2.new(0, 14, 0, 42)
	subtitle.Size = UDim2.new(1, -28, 0, 18)
	subtitle.Font = Enum.Font.Gotham
	subtitle.TextSize = 12
	subtitle.TextColor3 = COLORS.SubText
	subtitle.TextXAlignment = Enum.TextXAlignment.Left
	subtitle.Text = "Drag fish onto a hotbar slot (2–9). Drag a hotbar fish back into the grid to remove it."
	subtitle.ZIndex = 22
	subtitle.Parent = panel

	local scroll = Instance.new("ScrollingFrame")
	scroll.Name = "Grid"
	scroll.Position = UDim2.new(0, 10, 0, 64)
	scroll.Size = UDim2.new(1, -20, 1, -74)
	scroll.BackgroundColor3 = Color3.fromRGB(12, 12, 16)
	scroll.BorderSizePixel = 0
	scroll.ScrollBarThickness = 4
	scroll.ScrollingDirection = Enum.ScrollingDirection.Y
	scroll.CanvasSize = UDim2.new(0, 0, 0, 0)
	scroll.AutomaticCanvasSize = Enum.AutomaticSize.Y
	scroll.ZIndex = 21
	scroll.Parent = panel
	local sc2 = Instance.new("UICorner") sc2.CornerRadius = UDim.new(0, 8) sc2.Parent = scroll
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 8) pad.PaddingBottom = UDim.new(0, 8)
	pad.PaddingLeft = UDim.new(0, 8) pad.PaddingRight = UDim.new(0, 8)
	pad.Parent = scroll
	local grid = Instance.new("UIGridLayout")
	grid.CellSize = UDim2.new(0, 82, 0, 96)
	grid.CellPadding = UDim2.new(0, 6, 0, 6)
	grid.SortOrder = Enum.SortOrder.LayoutOrder
	grid.Parent = scroll

	local function rebuildGrid()
		for _, c in ipairs(scroll:GetChildren()) do
			if c:IsA("Frame") then c:Destroy() end
		end
		local ordered = {}
		for _, info in ipairs(fishInventoryEntries) do table.insert(ordered, info) end
		table.sort(ordered, function(a, b)
			local ra = rarityRank[a.rarity] or 0
			local rb = rarityRank[b.rarity] or 0
			if ra ~= rb then return ra > rb end
			local wa = tonumber(a.weight) or 0
			local wb = tonumber(b.weight) or 0
			if wa ~= wb then return wa > wb end
			return a.name < b.name
		end)

		if #ordered == 0 then
			local empty = Instance.new("TextLabel")
			empty.Name = "EmptyLabel" -- Frame check above skips it, add as Frame container to be safe
			empty.Size = UDim2.new(1, -20, 0, 40)
			empty.BackgroundTransparency = 1
			empty.Font = Enum.Font.Gotham
			empty.TextSize = 13
			empty.TextColor3 = COLORS.SubText
			empty.Text = "No fish yet — catch some to fill your inventory!"
			empty.ZIndex = 22
			empty.Parent = scroll
			return
		end

		for i, info in ipairs(ordered) do
			local cell = Instance.new("Frame")
			cell.LayoutOrder = i
			cell.BackgroundColor3 = COLORS.SlotBg
			cell.BorderSizePixel = 0
			cell.ZIndex = 22
			cell.Parent = scroll
			local cc = Instance.new("UICorner") cc.CornerRadius = UDim.new(0, 8) cc.Parent = cell
			local cs = Instance.new("UIStroke")
			cs.Color = rarityColor(info.rarity)
			cs.Thickness = 1.5
			cs.Parent = cell

			local onHotbar = false
			for s = FISH_SLOT_START, SLOT_COUNT do
				if hotbarFish[s] == info.entryKey then onHotbar = true; break end
			end
			if onHotbar then cs.Color = COLORS.Accent; cs.Thickness = 2.5 end

			local img = Instance.new("ImageLabel")
			img.Name = "FishImage"
			img.BackgroundTransparency = 1
			img.Size = UDim2.new(1, -10, 0, 56)
			img.Position = UDim2.new(0, 5, 0, 5)
			img.ScaleType = Enum.ScaleType.Fit
			img.ZIndex = 23
			img.Parent = cell

			-- Use real 2D image if available, otherwise 3D viewport
			if hasTrueImage(info.fishId) then
				img.Image = getFishImage(info.fishId)
			else
				img.Image = ""
				img.Visible = false
				-- Create inline viewport for this grid cell
				local model = findFishModel(info.fishId)
				if model then
					local vp = Instance.new("ViewportFrame")
					vp.Name = "FishViewport"
					vp.BackgroundTransparency = 1
					vp.Size = UDim2.new(1, -10, 0, 56)
					vp.Position = UDim2.new(0, 5, 0, 5)
					vp.ZIndex = 23
					vp.Parent = cell
					local fishClone = model:Clone()
					local cf, sz = fishClone:GetBoundingBox()
					local maxDim = math.max(sz.X, sz.Y, sz.Z)
					local cam = Instance.new("Camera")
					cam.CameraType = Enum.CameraType.Scriptable
					cam.CFrame = CFrame.new(cf.Position + Vector3.new(0, maxDim * 0.15, maxDim * 1.4), cf.Position)
					cam.Parent = vp
					vp.CurrentCamera = cam
					fishClone.Parent = vp
					local light = Instance.new("PointLight")
					light.Brightness = 1
					light.Range = maxDim * 4
					light.Parent = cam
				end
			end

			local countLbl = Instance.new("TextLabel")
			countLbl.BackgroundTransparency = 1
			countLbl.AnchorPoint = Vector2.new(1, 0)
			countLbl.Position = UDim2.new(1, -4, 0, 4)
			countLbl.Size = UDim2.new(0, 40, 0, 14)
			countLbl.Font = Enum.Font.GothamBold
			countLbl.TextSize = 11
			countLbl.TextColor3 = COLORS.Text
			countLbl.TextStrokeTransparency = 0.4
			countLbl.TextXAlignment = Enum.TextXAlignment.Right
			countLbl.Text = (info.count and info.count > 1) and ("x" .. info.count) or ""
			countLbl.ZIndex = 24
			countLbl.Parent = cell

			local nameLbl = Instance.new("TextLabel")
			nameLbl.BackgroundTransparency = 1
			nameLbl.Position = UDim2.new(0, 3, 1, -36)
			nameLbl.Size = UDim2.new(1, -6, 0, 14)
			nameLbl.Font = Enum.Font.GothamBold
			nameLbl.TextSize = 11
			nameLbl.TextColor3 = rarityColor(info.rarity)
			nameLbl.Text = info.name or info.fishId
			nameLbl.TextTruncate = Enum.TextTruncate.AtEnd
			nameLbl.TextXAlignment = Enum.TextXAlignment.Left
			nameLbl.ZIndex = 23
			nameLbl.Parent = cell

			local rarityLbl = Instance.new("TextLabel")
			rarityLbl.BackgroundTransparency = 1
			rarityLbl.Position = UDim2.new(0, 3, 1, -20)
			rarityLbl.Size = UDim2.new(1, -6, 0, 12)
			rarityLbl.Font = Enum.Font.Gotham
			rarityLbl.TextSize = 10
			rarityLbl.TextColor3 = COLORS.SubText
			local infoText = info.weightFormatted or compactWeightText(nil, info.weight)
			rarityLbl.Text = (infoText ~= "" and infoText) or (info.rarity or "?"):upper()
			rarityLbl.TextXAlignment = Enum.TextXAlignment.Left
			rarityLbl.ZIndex = 23
			rarityLbl.Parent = cell

			local btn = Instance.new("ImageButton")
			btn.BackgroundTransparency = 1
			btn.Size = UDim2.new(1, 0, 1, 0)
			btn.Image = ""
			btn.AutoButtonColor = false
			btn.ZIndex = 25
			btn.Parent = cell

			btn.InputBegan:Connect(function(input)
				if input.UserInputType == Enum.UserInputType.MouseButton1
					or input.UserInputType == Enum.UserInputType.Touch then
					startDrag(info.entryKey, nil, Vector2.new(input.Position.X, input.Position.Y))
				end
			end)
		end
	end

	closeBtn.MouseButton1Click:Connect(function()
		panel.Visible = false
		clearDragGhost()
	end)

	fishPanelRefs = { panel = panel, grid = scroll, rebuildGrid = rebuildGrid }
	return fishPanelRefs
end

openFishInventoryPanel = function()
	buildFishPanel()
	fetchFishInventory()
	updateAll()
	fishPanelRefs.rebuildGrid()
	fishPanelRefs.panel.Visible = true
end

-- LIVE HOOKS
if equipmentChangedEvent then
	equipmentChangedEvent.OnClientEvent:Connect(function()
		fetchEquipmentData()
		updateRodSlot()
	end)
end
if fishSoldEvent then
	fishSoldEvent.OnClientEvent:Connect(function()
		fetchFishInventory()
		updateAllFishSlots()
		if fishPanelRefs and fishPanelRefs.panel.Visible then fishPanelRefs.rebuildGrid() end
	end)
end
if fishCaughtEvent then
	fishCaughtEvent.OnClientEvent:Connect(function()
		task.delay(0.15, function()
			fetchFishInventory()
			updateAllFishSlots()
			if fishPanelRefs and fishPanelRefs.panel.Visible then fishPanelRefs.rebuildGrid() end
		end)
	end)
end
if inventoryUpdatedEvent then
	inventoryUpdatedEvent.OnClientEvent:Connect(function()
		fetchFishInventory()
		updateAllFishSlots()
	end)
end

local function hookContainer(c)
	if not c then return end
	-- Hook any fish tools already present
	for _, child in ipairs(c:GetChildren()) do
		if child:IsA("Tool") then hookFishToolAnim(child) end
	end
	c.ChildAdded:Connect(function(child)
		if child:IsA("Tool") then
			hookFishToolAnim(child)
			task.delay(0.05, updateAll)
		end
	end)
	c.ChildRemoved:Connect(function(child)
		if child:IsA("Tool") then task.delay(0.05, updateAll) end
	end)
end

local function onCharacter(character)
	hookContainer(character)
	hookContainer(player:FindFirstChildOfClass("Backpack"))
	task.delay(0.4, refreshAll)
end
player.CharacterAdded:Connect(onCharacter)
if player.Character then onCharacter(player.Character) end
player.ChildAdded:Connect(function(c) if c:IsA("Backpack") then hookContainer(c) end end)
if player:FindFirstChildOfClass("Backpack") then hookContainer(player:FindFirstChildOfClass("Backpack")) end

-- INIT
task.spawn(function()
	task.wait(1)
	refreshAll()
end)
task.spawn(function()
	while true do
		task.wait(6)
		refreshAll()
	end
end)

print("[HOTBAR v2] Loaded (Rod + 8 Fish slots, long-press = inventory drag-drop)")
end

function HotbarController:KnitInit() end

local function startUiBlock(label, runner)
    task.spawn(function()
        local ok, err = pcall(runner)
        if not ok then
            warn("[HotbarController] UI duplicate error (" .. label .. "): " .. tostring(err))
        end
    end)
end

function HotbarController:KnitStart()
    startUiBlock("HotbarLegacy", runHotbarLegacyUI)
    if _G.UI_DEBUG_ENABLED then
        print("[HOTBARCONTROLLER] Started (UI duplicated from legacy)")
    end
end

function HotbarController:Destroy() self._trove:Destroy() end
return HotbarController
