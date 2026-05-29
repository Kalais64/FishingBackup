-- HOTBARCONTROLLER
-- UI functions duplicated from legacy modules; legacy files are kept as reference only.
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local HotbarController = Knit.CreateController({ Name = "HotbarController", _trove = Janitor.new() })

local currentBackRodModel = nil
local function cleanupBackRod()
	if currentBackRodModel then
		currentBackRodModel:Destroy()
		currentBackRodModel = nil
	end
end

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
local FishingRodConfig = require(modulesFolder:WaitForChild("FishingRod.config"))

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
local function findFishModel(fishId)
	local AssetPreviewService = Knit.GetService("AssetPreviewService")
	if not AssetPreviewService then return nil end

	local previewModel = AssetPreviewService:RequestPreview("FishModels", fishId)
	if not previewModel then
		previewModel = AssetPreviewService:RequestPreview("Fish_Monster", fishId)
	end

	-- Release the preview model on the server immediately since we will clone it locally for the viewport
	if previewModel then
		task.spawn(function()
			AssetPreviewService:ReleasePreview(fishId)
		end)
	end

	return previewModel
end

local function hasTrueImage(fishId)
	local fd = FishConfig.Fish[fishId]
	return fd and fd.ImageID and fd.ImageID ~= ""
end



local resolveRodConfig -- Forward declaration

local function findRodTool()
	local targetRodId = equipmentData and equipmentData.EquippedRod
	local c = player.Character
	local bp = player:FindFirstChildOfClass("Backpack")

	if targetRodId and targetRodId ~= "" then
		local cfg = resolveRodConfig(targetRodId)
		local rodName = cfg and (cfg.DisplayName or cfg.RodId) or targetRodId
		
		if c then
			for _, t in ipairs(c:GetChildren()) do
				if t:IsA("Tool") and not t:GetAttribute("IsFishTool") then
					if t.Name == targetRodId or t.Name == rodName or t:GetAttribute("RodId") == targetRodId then
						return t, true
					end
				end
			end
		end
		if bp then
			for _, t in ipairs(bp:GetChildren()) do
				if t:IsA("Tool") and not t:GetAttribute("IsFishTool") then
					if t.Name == targetRodId or t.Name == rodName or t:GetAttribute("RodId") == targetRodId then
						return t, false
					end
				end
			end
		end
	end

	-- Fallback to first non-fish tool if no exact match is found
	if c then
		for _, t in ipairs(c:GetChildren()) do
			if t:IsA("Tool") and not t:GetAttribute("IsFishTool") then return t, true end
		end
	end
	if bp then
		for _, t in ipairs(bp:GetChildren()) do
			if t:IsA("Tool") and not t:GetAttribute("IsFishTool") then return t, false end
		end
	end
	return nil, false
end

local function createBackRod(character, rodTool)
	cleanupBackRod()

	if not character or not rodTool then return end
	local torso = character:FindFirstChild("UpperTorso") or character:FindFirstChild("Torso")
	if not torso then return end

	local backModel = Instance.new("Model")
	backModel.Name = "BackRod"
	backModel:SetAttribute("RodName", rodTool.Name)

	local clonedParts = {}
	local originalHandle = rodTool:FindFirstChild("Handle")
	local clonedHandle = nil

	-- Clone all visual parts
	for _, child in ipairs(rodTool:GetDescendants()) do
		if child:IsA("BasePart") then
			local clone = child:Clone()
			clone.CanCollide = false
			clone.CanTouch = false
			clone.CanQuery = false
			clone.Massless = true
			-- Remove scripts and local interactions to be safe
			for _, item in ipairs(clone:GetDescendants()) do
				if item:IsA("LuaSourceContainer") or item:IsA("TouchTransmitter") then
					item:Destroy()
				end
			end
			clone.Parent = backModel
			clonedParts[child] = clone
			if child == originalHandle or child.Name == "Handle" then
				clonedHandle = clone
			end
		end
	end

	-- Fallback to first cloned part if no Handle exists
	if not clonedHandle then
		for _, clone in pairs(clonedParts) do
			clonedHandle = clone
			break
		end
	end

	if not clonedHandle then
		backModel:Destroy()
		return
	end

	-- Clone all weld/joints connecting the parts
	for _, child in ipairs(rodTool:GetDescendants()) do
		if child:IsA("JointInstance") or child:IsA("WeldConstraint") then
			local p0 = child.Part0
			local p1 = child.Part1
			if p0 and p1 and clonedParts[p0] and clonedParts[p1] then
				local wClone = child:Clone()
				wClone.Part0 = clonedParts[p0]
				wClone.Part1 = clonedParts[p1]
				wClone.Parent = clonedParts[p0]
			end
		end
	end

	-- Ensure all parts are welded together
	for originalPart, clonedPart in pairs(clonedParts) do
		if clonedPart ~= clonedHandle then
			local hasWeld = false
			for _, item in ipairs(backModel:GetDescendants()) do
				if (item:IsA("JointInstance") or item:IsA("WeldConstraint")) and (item.Part0 == clonedPart or item.Part1 == clonedPart) then
					hasWeld = true
					break
				end
			end
			if not hasWeld then
				local w = Instance.new("WeldConstraint")
				w.Part0 = clonedHandle
				w.Part1 = clonedPart
				w.Parent = clonedHandle
			end
		end
	end

	backModel.Parent = character

	-- Determine CFrame C0 offset from config or fallback to default
	local backC0 = CFrame.new(0.25, -0.2, 0.55) * CFrame.Angles(math.rad(-15), math.rad(15), math.rad(35))
	local rodCfg = FishingRodConfig and FishingRodConfig.Rods and FishingRodConfig.Rods[rodTool.Name]
	if rodCfg then
		if rodCfg.BackWeldC0 then
			backC0 = rodCfg.BackWeldC0
		elseif rodCfg.BackWeldOffset then
			local p = rodCfg.BackWeldOffset.Position
			local r = rodCfg.BackWeldOffset.Rotation
			local pos
			if typeof(p) == "Vector3" then
				pos = p
			elseif typeof(p) == "table" then
				pos = Vector3.new(p[1] or 1, p[2] or -1.5, p[3] or 0.55)
			else
				pos = Vector3.new(1, -1.5, 0.55)
			end
			
			local rot
			if typeof(r) == "Vector3" then
				rot = r
			elseif typeof(r) == "table" then
				rot = Vector3.new(r[1] or -15, r[2] or 0, r[3] or 35)
			else
				rot = Vector3.new(-15, 0, 35)
			end
			
			backC0 = CFrame.new(pos) * CFrame.Angles(math.rad(rot.X), math.rad(rot.Y), math.rad(rot.Z))
		end
	end

	-- Weld to torso
	local backWeld = Instance.new("Weld")
	backWeld.Name = "BackRodWeld"
	backWeld.Part0 = torso
	backWeld.Part1 = clonedHandle
	backWeld.C0 = backC0
	backWeld.Parent = clonedHandle

	currentBackRodModel = backModel
end

local function updateBackRod()
	local c = player.Character
	if not c then
		cleanupBackRod()
		return
	end

	local rodTool, isHeld = findRodTool()
	if not rodTool or isHeld then
		cleanupBackRod()
		return
	end

	-- Skip recreation if model exists and matches
	if currentBackRodModel and currentBackRodModel.Parent == c and currentBackRodModel:GetAttribute("RodName") == rodTool.Name then
		return
	end

	createBackRod(c, rodTool)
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
local screenGui = playerGui:WaitForChild("HotbarGUI")
screenGui.Enabled = true
local fishInventoryPanel = screenGui:FindFirstChild("FishInventoryPanel")
if fishInventoryPanel then
	fishInventoryPanel.Visible = false
end

local hotbarFrame = screenGui:WaitForChild("HotbarContainer")

local function makeSlot(index, accentColor, defaultLabel)
	local frame = hotbarFrame:WaitForChild("Slot" .. index)
	local button = frame:WaitForChild("Button")
	local icon = button:WaitForChild("Icon")
	local placeholder = button:WaitForChild("Placeholder")
	local numLabel = button:WaitForChild("NumLabel")
	local countLabel = button:WaitForChild("CountLabel")
	local stroke = frame:WaitForChild("UIStroke")

	if numLabel then
		numLabel.Text = tostring(index)
	end

	slots[index] = {
		index = index, frame = frame, button = button, icon = icon,
		placeholder = placeholder, countLabel = countLabel, stroke = stroke, accent = accentColor,
		numLabel = numLabel,
	}
	return slots[index]
end

makeSlot(1, COLORS.RodAccent, "ROD")
for i = FISH_SLOT_START, SLOT_COUNT do
	makeSlot(i, COLORS.FishAccent, "—")
end

local function setupRodViewport(container, rodId)
	local thumbnail = container:FindFirstChild("Thumbnail") or container:FindFirstChild("Icon") or container:FindFirstChild("FishImage")
	if thumbnail then
		thumbnail.Visible = false
	end

	local oldVpf = container:FindFirstChild("RodViewport")
	if oldVpf then
		oldVpf:Destroy()
	end

	local vpf = Instance.new("ViewportFrame")
	vpf.Name = "RodViewport"
	vpf.Size = UDim2.new(1, 0, 1, 0)
	vpf.Position = UDim2.new(0, 0, 0, 0)
	vpf.BackgroundTransparency = 1
	vpf.ZIndex = (thumbnail and thumbnail.ZIndex) or 10
	vpf.Parent = container

	local AssetPreviewService = Knit.GetService("AssetPreviewService")
	if not AssetPreviewService then return end

	local previewModel = AssetPreviewService:RequestPreview("Rods", rodId)
	if not previewModel then return end

	local modelClone = previewModel:Clone()
	
	task.spawn(function()
		AssetPreviewService:ReleasePreview(rodId)
	end)

	for _, part in ipairs(modelClone:GetDescendants()) do
		if part:IsA("BasePart") then
			part.Anchored = true
			part.CanCollide = false
			part.CanTouch = false
			part.CanQuery = false
		end
	end

	local tiltRotation = CFrame.Angles(math.rad(15), math.rad(-45), math.rad(45))
	
	local currentCF, size = modelClone:GetBoundingBox()
	modelClone:PivotTo(tiltRotation * (currentCF - currentCF.Position))
	
	local newCF, newSize = modelClone:GetBoundingBox()
	local maxDim = math.max(newSize.X, newSize.Y, newSize.Z)

	local camera = Instance.new("Camera")
	camera.CameraType = Enum.CameraType.Scriptable
	camera.FieldOfView = 35
	
	local fov = camera.FieldOfView
	local distance = (maxDim / 2) / math.tan(math.rad(fov / 2))
	
	camera.CFrame = CFrame.new(newCF.Position + Vector3.new(0, 0, distance * 1.15), newCF.Position)
	camera.Parent = vpf
	vpf.CurrentCamera = camera
	
	modelClone.Parent = vpf

	local lightPart = Instance.new("Part")
	lightPart.Size = Vector3.new(0.1, 0.1, 0.1)
	lightPart.Transparency = 1
	lightPart.CanCollide = false
	lightPart.CanTouch = false
	lightPart.CanQuery = false
	lightPart.Anchored = true
	lightPart.CFrame = camera.CFrame * CFrame.new(maxDim, maxDim, 0)
	lightPart.Parent = vpf

	local light = Instance.new("PointLight")
	light.Color = Color3.fromRGB(255, 255, 255)
	light.Brightness = 2.8
	light.Range = maxDim * 5
	light.Parent = lightPart

	local fillLightPart = Instance.new("Part")
	fillLightPart.Size = Vector3.new(0.1, 0.1, 0.1)
	fillLightPart.Transparency = 1
	fillLightPart.CanCollide = false
	fillLightPart.CanTouch = false
	fillLightPart.CanQuery = false
	fillLightPart.Anchored = true
	fillLightPart.CFrame = camera.CFrame * CFrame.new(-maxDim, -maxDim, 0)
	fillLightPart.Parent = vpf

	local fillLight = Instance.new("PointLight")
	fillLight.Color = Color3.fromRGB(150, 200, 255)
	fillLight.Brightness = 1.2
	fillLight.Range = maxDim * 5
	fillLight.Parent = fillLightPart

	vpf.Ambient = Color3.fromRGB(140, 140, 140)
end

-- SLOT VISUAL
local function setSlotVisual(slot, opts)
	-- Clean up any stale ViewportFrame
	local oldVp = slot.button:FindFirstChild("FishViewport")
	if oldVp then oldVp:Destroy() end

	local oldVp2 = slot.button:FindFirstChild("RodViewport")
	if oldVp2 then oldVp2:Destroy() end

	local imgUrl = opts.image
	if opts.fishId and (not imgUrl or imgUrl == "") then
		imgUrl = FishConfig.GetFishImage(opts.fishId)
	end

	if imgUrl and imgUrl ~= "" then
		slot.icon.Image = imgUrl
		slot.icon.Visible = true
		slot.placeholder.Visible = false
	else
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
end

resolveRodConfig = function(rodId)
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

	local button = slots[1].button
	local oldVp = button:FindFirstChild("RodViewport")
	if oldVp then oldVp:Destroy() end

	local hasImage = false
	if rodId and rodId ~= "" then
		local rawRodCfg = FishingRodConfig.Rods[rodId]
		hasImage = rawRodCfg and rawRodCfg.ImageID and rawRodCfg.ImageID ~= ""
	end

	if rodId and rodId ~= "" and not hasImage then
		setSlotVisual(slots[1], {
			image = "",
			strokeColor = cfg and rarityColor(cfg.Rarity) or COLORS.RodAccent,
			held = isHeld,
			placeholder = "ROD",
		})
		setupRodViewport(button, rodId)
	else
		setSlotVisual(slots[1], {
			image = cfg and cfg.Thumbnail or "",
			strokeColor = cfg and rarityColor(cfg.Rarity) or COLORS.RodAccent,
			held = isHeld,
			placeholder = "ROD",
		})
	end
	updateBackRod()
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

	local panel = screenGui:WaitForChild("FishInventoryPanel")
	local scroll = panel:WaitForChild("Grid")
	local header = panel:WaitForChild("Header")
	local closeBtn = header:WaitForChild("CloseBtn")

	local templates = screenGui:WaitForChild("Templates", 5)
	local gridItemTemplate = templates and templates:WaitForChild("GridItemTemplate", 5)

	local function rebuildGrid()
		for _, c in ipairs(scroll:GetChildren()) do
			-- Destroy previous grid cells (skip layout or labels)
			if c:IsA("Frame") and c.Name ~= "EmptyLabel" then c:Destroy() end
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
			local empty = scroll:FindFirstChild("EmptyLabel")
			if not empty then
				empty = Instance.new("TextLabel")
				empty.Name = "EmptyLabel"
				empty.Size = UDim2.new(1, -20, 0, 40)
				empty.BackgroundTransparency = 1
				empty.Font = Enum.Font.Gotham
				empty.TextSize = 13
				empty.TextColor3 = COLORS.SubText
				empty.Text = "No fish yet — catch some to fill your inventory!"
				empty.ZIndex = 22
				empty.Parent = scroll
			end
			empty.Visible = true
			return
		else
			local empty = scroll:FindFirstChild("EmptyLabel")
			if empty then empty.Visible = false end
		end

		for i, info in ipairs(ordered) do
			local cell = gridItemTemplate:Clone()
			cell.LayoutOrder = i
			cell.Visible = true
			cell.ZIndex = 22
			cell.Parent = scroll

			-- Fill template image (FishImage) directly with 2D icon
			local img = cell:FindFirstChild("FishImage")
			if img and img:IsA("ImageLabel") then
				local oldVp = cell:FindFirstChild("FishViewport") or img:FindFirstChild("FishViewport")
				if oldVp then oldVp:Destroy() end
				img.Image = FishConfig.GetFishImage(info.fishId)
				img.Visible = true
			end

			-- CountLabel
			local countLbl = cell:FindFirstChild("CountLabel")
			if countLbl and countLbl:IsA("TextLabel") then
				countLbl.Text = (info.count and info.count > 1) and ("x" .. info.count) or ""
			end

			-- NameLabel
			local nameLbl = cell:FindFirstChild("NameLabel")
			if nameLbl and nameLbl:IsA("TextLabel") then
				nameLbl.Text = info.name or info.fishId
			end

			-- RarityLabel
			local rarityLbl = cell:FindFirstChild("RarityLabel") or cell:FindFirstChild("RarityLbl")
			if rarityLbl and rarityLbl:IsA("TextLabel") then
				local infoText = info.weightFormatted or compactWeightText(nil, info.weight)
				rarityLbl.Text = (infoText ~= "" and infoText) or (info.rarity or "?"):upper()
			end

			-- Button
			local btn = cell:FindFirstChild("Button")
			if btn and btn:IsA("ImageButton") then
				btn.InputBegan:Connect(function(input)
					if input.UserInputType == Enum.UserInputType.MouseButton1
						or input.UserInputType == Enum.UserInputType.Touch then
						startDrag(info.entryKey, nil, Vector2.new(input.Position.X, input.Position.Y))
					end
				end)
			end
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
	cleanupBackRod()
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

function HotbarController:Destroy()
	cleanupBackRod()
	self._trove:Destroy()
end
return HotbarController
