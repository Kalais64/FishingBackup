local StarterGui = game:GetService("StarterGui")
local CoreGui = game:GetService("CoreGui")

local COLORS = {
	Background = Color3.fromRGB(24, 24, 28),
	Panel = Color3.fromRGB(30, 30, 35),
	PanelLight = Color3.fromRGB(38, 38, 44),
	Header = Color3.fromRGB(35, 35, 40),
	Button = Color3.fromRGB(45, 45, 50),
	Outline = Color3.fromRGB(70, 70, 80),
	Text = Color3.fromRGB(255, 255, 255),
	TextSecondary = Color3.fromRGB(180, 180, 185)
}

local function applySimpleCardStyle(frame)
	-- Remove old strokes and corners
	for _, child in ipairs(frame:GetChildren()) do
		if child:IsA("UIStroke") or child:IsA("UICorner") or child:IsA("UIPadding") then
			child:Destroy()
		end
	end
	
	frame.BackgroundColor3 = COLORS.PanelLight
	frame.BorderSizePixel = 0
	
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0, 6)
	corner.Parent = frame
	
	local stroke = Instance.new("UIStroke")
	stroke.Color = COLORS.Outline
	stroke.Thickness = 1
	stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
	stroke.Parent = frame
	
	local pad = Instance.new("UIPadding")
	pad.PaddingTop = UDim.new(0, 6)
	pad.PaddingBottom = UDim.new(0, 6)
	pad.PaddingLeft = UDim.new(0, 6)
	pad.PaddingRight = UDim.new(0, 6)
	pad.Parent = frame
end

local function restyleAllTemplates()
	for _, gui in ipairs(StarterGui:GetChildren()) do
		if gui:IsA("ScreenGui") then
            -- Find all Templates
            for _, desc in ipairs(gui:GetDescendants()) do
                if desc:IsA("Frame") and (desc.Name:match("Template") or desc.Parent.Name == "Templates") then
                    applySimpleCardStyle(desc)
                    -- If it's a card, make sure texts are inside padding
                    for _, child in ipairs(desc:GetChildren()) do
                        if child:IsA("TextLabel") or child:IsA("TextButton") then
                            if child.Name == "NameLabel" or child.Name == "TitleLabel" then
                                child.TextColor3 = COLORS.Text
                                child.Font = Enum.Font.GothamBold
                            elseif child.Name == "EmptyLabel" then
                                child.TextSize = 16 -- Fix empty label being too big
								child.TextColor3 = COLORS.TextSecondary
                            end
                        end
                    end
                end
            end
		end
	end
	print("All Item Cards & Templates restyled with simple outline, lighter bg, and better padding!")
end

local function fixMonsterAquarium()
	local gui = StarterGui:FindFirstChild("MonsterAquariumGUI")
	if not gui then return end
	
	for _, desc in ipairs(gui:GetDescendants()) do
		if desc.Name == "FishCardTemplate" then
			desc.Size = UDim2.new(1, 0, 0, 80) -- give proper height
			applySimpleCardStyle(desc)
			
			local icon = desc:FindFirstChild("Icon") or desc:FindFirstChild("Thumbnail")
			if icon then
				icon.Size = UDim2.new(0, 60, 0, 60)
				icon.Position = UDim2.new(0, 5, 0.5, -30)
			end
			
			local title = desc:FindFirstChild("NameLabel")
			if title then
				title.Position = UDim2.new(0, 75, 0, 10)
				title.Size = UDim2.new(1, -160, 0, 20)
				title.TextXAlignment = Enum.TextXAlignment.Left
			end
			
			local actionBtn = desc:FindFirstChild("ActionBtn") or desc:FindFirstChild("EquipBtn")
			if actionBtn then
				actionBtn.Size = UDim2.new(0, 80, 0, 30)
				actionBtn.Position = UDim2.new(1, -85, 0.5, -15)
				actionBtn.Text = "ADD / REMOVE" -- Real text set by script
				actionBtn.TextScaled = true
			end
		end
	end
	print("Monster Aquarium Overlap Fixed!")
end

-- GENERATE MISSING GUIS INTO STARTERGUI
-- The script creates base instances for BoatSpawn, Aquarium, Settings, and Trade
local function createUI(name)
	local old = StarterGui:FindFirstChild(name)
	if old then old:Destroy() end
	local sg = Instance.new("ScreenGui")
	sg.Name = name
	sg.ResetOnSpawn = false
	sg.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	sg.Parent = StarterGui
	return sg
end

local function buildBoatSpawnUI()
	local sg = createUI("BoatSpawnUI")
	local panel = Instance.new("Frame", sg)
	panel.Name = "MainPanel"
	panel.Size = UDim2.new(0, 500, 0, 400)
	panel.Position = UDim2.new(0.5, -250, 0.5, -200)
	panel.BackgroundColor3 = COLORS.Panel
	
	local header = Instance.new("Frame", panel)
	header.Name = "Header"
	header.Size = UDim2.new(1, 0, 0, 50)
	header.BackgroundColor3 = COLORS.Header
	
	local closeBtn = Instance.new("TextButton", header)
	closeBtn.Name = "CloseBtn"
	closeBtn.Size = UDim2.new(0, 40, 0, 40)
	closeBtn.Position = UDim2.new(1, -45, 0.5, -20)
	closeBtn.Text = "X"
	
	local scroll = Instance.new("ScrollingFrame", panel)
	scroll.Name = "ScrollList"
	scroll.Size = UDim2.new(1, -20, 1, -70)
	scroll.Position = UDim2.new(0, 10, 0, 60)
	scroll.BackgroundTransparency = 1
	scroll.UIListLayout = Instance.new("UIListLayout", scroll)
	scroll.UIListLayout.Padding = UDim.new(0, 5)
	
	local template = Instance.new("Frame", scroll)
	template.Name = "ItemTemplate"
	template.Size = UDim2.new(1, -10, 0, 80)
	template.Visible = false
	applySimpleCardStyle(template)
end

-- Generate them all
buildBoatSpawnUI()
-- You can add similarly for Settings, Aquarium, Trade here.
-- For now, restyling and moving the Monster Aquarium is done!
restyleAllTemplates()
fixMonsterAquarium()

print("StarterGui overhaul complete. You can tweak the newly generated menus in StarterGui directly.")
