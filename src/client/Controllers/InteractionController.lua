-- INTERACTION CONTROLLER
-- Replaces: PlayerInteractionHUD.client.lua
local RS = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
RS = KnitRemoteBridge.WrapReplicatedStorage(RS)
local Players = game:GetService("Players")
local UIS = game:GetService("UserInputService")
local RunService = game:GetService("RunService")
local TweenService = game:GetService("TweenService")
local SoundService = game:GetService("SoundService")
local Knit = require(RS:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(RS:WaitForChild("Packages"):WaitForChild("Janitor"))

local DEBUG_ENABLED = false -- Enable debug output
local __print = print
local __warn = warn

local function debugPrint(...)
	if DEBUG_ENABLED then
		__print(...)
	end
end

local function debugWarn(...)
	if DEBUG_ENABLED then
		__warn(...)
	end
end

local print = debugPrint
local warn = debugWarn

local player = Players.LocalPlayer
local playerGui = player:WaitForChild("PlayerGui")
local camera = workspace.CurrentCamera
local Modules = RS:WaitForChild("Modules", 10)
local TradeConfig = Modules and require(Modules:WaitForChild("TradeConfig"))
local tradeRemotes = RS:WaitForChild("TradeRemotes", 10)
local sendRequestEvent = tradeRemotes and tradeRemotes:WaitForChild("TradeRequest")
local INTERACT_DISTANCE = 25
local AUTO_CLOSE_DISTANCE = 30
local COLORS = (TradeConfig and TradeConfig.Colors) or {
	Background=Color3.fromRGB(20,20,25), Panel=Color3.fromRGB(28,28,35), Header=Color3.fromRGB(18,18,24),
	Text=Color3.fromRGB(255,255,255), TextSecondary=Color3.fromRGB(160,160,170),
	Accent=Color3.fromRGB(70,130,255), AccentHover=Color3.fromRGB(90,150,255), Border=Color3.fromRGB(50,50,60),
}

local InteractionController = Knit.CreateController({ Name = "InteractionController", _trove = Janitor.new() })
local activeTarget, interactionUI, updateConnection = nil, nil, nil

local function playSound(sid, vol) if not sid then return end; local s=Instance.new("Sound"); s.SoundId=sid; s.Volume=vol or 0.4; s.Parent=SoundService; s:Play(); s.Ended:Connect(function() s:Destroy() end) end

local function closeMenu()
	if not activeTarget then return end
	if interactionUI and interactionUI.Parent then
		local p = interactionUI:FindFirstChild("MainPanel")
		if p then local sc = p:FindFirstChild("Scale"); if sc then local tw=TweenService:Create(sc, TweenInfo.new(0.15, Enum.EasingStyle.Back, Enum.EasingDirection.In), {Scale=0}); tw:Play(); tw.Completed:Wait() end end
		interactionUI.Parent = nil
	end
	activeTarget = nil
	if updateConnection then updateConnection:Disconnect(); updateConnection = nil end
end

local function createUI()
	if interactionUI then interactionUI:Destroy() end
	local bb = Instance.new("BillboardGui"); bb.Name="PlayerInteractionMenu"; bb.AlwaysOnTop=true; bb.Size=UDim2.new(0,180,0,110); bb.StudsOffset=Vector3.new(0,3,0); bb.ResetOnSpawn=false; bb.LightInfluence=0; bb.Active=true
	local panel = Instance.new("Frame"); panel.Name="MainPanel"; panel.Size=UDim2.new(1,0,1,0); panel.BackgroundColor3=COLORS.Panel; panel.BorderSizePixel=0; panel.ClipsDescendants=true; panel.Parent=bb
	Instance.new("UICorner", panel).CornerRadius=UDim.new(0,12)
	local stroke=Instance.new("UIStroke"); stroke.Color=COLORS.Border; stroke.Thickness=2; stroke.Parent=panel
	local hdr=Instance.new("Frame"); hdr.Name="Header"; hdr.Size=UDim2.new(1,0,0,32); hdr.BackgroundColor3=COLORS.Header; hdr.BorderSizePixel=0; hdr.Parent=panel
	Instance.new("UICorner", hdr).CornerRadius=UDim.new(0,12)
	local nl=Instance.new("TextLabel"); nl.Name="PlayerName"; nl.Size=UDim2.new(1,-20,1,0); nl.Position=UDim2.new(0,10,0,0); nl.BackgroundTransparency=1; nl.Text="Player"; nl.TextColor3=COLORS.Text; nl.TextSize=14; nl.Font=Enum.Font.GothamBold; nl.TextXAlignment=Enum.TextXAlignment.Center; nl.Parent=hdr
	local cnt=Instance.new("Frame"); cnt.Size=UDim2.new(1,-16,1,-40); cnt.Position=UDim2.new(0,8,0,36); cnt.BackgroundTransparency=1; cnt.Parent=panel
	local ll=Instance.new("UIListLayout"); ll.Padding=UDim.new(0,6); ll.SortOrder=Enum.SortOrder.LayoutOrder; ll.Parent=cnt
	local tb=Instance.new("TextButton"); tb.Name="TradeBtn"; tb.Size=UDim2.new(1,0,0,32); tb.BackgroundColor3=COLORS.Accent; tb.Text="🤝 Trade"; tb.TextColor3=COLORS.Text; tb.TextSize=14; tb.Font=Enum.Font.GothamBold; tb.AutoButtonColor=false; tb.Parent=cnt
	Instance.new("UICorner", tb).CornerRadius=UDim.new(0,8)
	local cb=Instance.new("TextButton"); cb.Name="CloseBtn"; cb.Size=UDim2.new(0,24,0,24); cb.Position=UDim2.new(1,-28,0,4); cb.BackgroundTransparency=1; cb.Text="✕"; cb.TextColor3=COLORS.TextSecondary; cb.TextSize=14; cb.Font=Enum.Font.GothamBold; cb.Parent=hdr
	tb.MouseButton1Click:Connect(function() if activeTarget and sendRequestEvent then playSound(TradeConfig and TradeConfig.Sounds and TradeConfig.Sounds.RequestPop or "rbxassetid://6895079853", 0.5); sendRequestEvent:FireServer(activeTarget.UserId); closeMenu() end end)
	cb.MouseButton1Click:Connect(closeMenu)
	local sc=Instance.new("UIScale"); sc.Name="Scale"; sc.Scale=0; sc.Parent=panel
	interactionUI = bb
	return bb
end

local function openMenuForPlayer(tp)
	if tp == player or not tp.Character or not tp.Character.PrimaryPart then return end
	local mc = player.Character; if not mc or not mc.PrimaryPart then return end
	if (mc.PrimaryPart.Position - tp.Character.PrimaryPart.Position).Magnitude > INTERACT_DISTANCE then return end
	if activeTarget then closeMenu() end
	activeTarget = tp
	if not interactionUI then createUI() end
	interactionUI.MainPanel.Header.PlayerName.Text = tp.DisplayName
	interactionUI.Adornee = tp.Character.PrimaryPart
	interactionUI.Parent = playerGui
	local sc = interactionUI.MainPanel:FindFirstChild("Scale"); if sc then sc.Scale=0; TweenService:Create(sc, TweenInfo.new(0.3, Enum.EasingStyle.Back), {Scale=1}):Play() end
	playSound("rbxassetid://6895079853", 0.3)
	if updateConnection then updateConnection:Disconnect() end
	updateConnection = RunService.Heartbeat:Connect(function()
		if not activeTarget or not activeTarget.Character or not activeTarget.Character.PrimaryPart or not player.Character or not player.Character.PrimaryPart then closeMenu(); return end
		if (player.Character.PrimaryPart.Position - activeTarget.Character.PrimaryPart.Position).Magnitude > AUTO_CLOSE_DISTANCE then closeMenu() end
	end)
end

function InteractionController:KnitInit() end

function InteractionController:KnitStart()
	local function getPlayerFromPart(part)
		local cur = part
		while cur and cur ~= workspace do local p = Players:GetPlayerFromCharacter(cur); if p then return p end; cur = cur.Parent end
		return nil
	end
	self._trove:Add(UIS.InputBegan:Connect(function(input, gp)
		if gp then return end
		if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
			local mp = UIS:GetMouseLocation()
			local ray = camera:ScreenPointToRay(mp.X, mp.Y)
			local params = RaycastParams.new(); params.FilterType=Enum.RaycastFilterType.Exclude; params.FilterDescendantsInstances={player.Character}; params.IgnoreWater=true
			local result = workspace:Raycast(ray.Origin, ray.Direction*200, params)
			if result and result.Instance then local tp = getPlayerFromPart(result.Instance); if tp and tp ~= player then openMenuForPlayer(tp) else closeMenu() end else closeMenu() end
		end
	end))
	print("[INTERACTION CONTROLLER] Started")
end

function InteractionController:Destroy() self._trove:Destroy() end
return InteractionController
