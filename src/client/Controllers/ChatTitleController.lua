-- CHAT TITLE CONTROLLER
-- Layer 2 (Application) - Orchestrates chat title display on client
-- Replaces: ChatTitleClient.client.lua

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local KnitRemoteBridge = require(script.Parent.Parent:WaitForChild("KnitRemoteBridge"))
ReplicatedStorage = KnitRemoteBridge.WrapReplicatedStorage(ReplicatedStorage)
local TextChatService = game:GetService("TextChatService")
local Players = game:GetService("Players")

local Knit = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Knit"))
local Janitor = require(ReplicatedStorage:WaitForChild("Packages"):WaitForChild("Janitor"))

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

local TitleConfig = require(ReplicatedStorage:WaitForChild("Modules"):WaitForChild("TitleConfig"))

local ChatTitleController = Knit.CreateController({
	Name = "ChatTitleController",
	_trove = Janitor.new(),
})

-- STATE
local playerTitles = {}

-- PRIVATE METHODS

local function gradientText(text, colors)
	local result = ""
	local length = #text

	if length == 0 then return "" end

	if #colors < 2 then
		local color = colors[1] or Color3.fromRGB(255, 255, 255)
		return string.format("<font color='rgb(%d,%d,%d)'>%s</font>",
			math.floor(color.R * 255),
			math.floor(color.G * 255),
			math.floor(color.B * 255),
			text)
	end

	for i = 1, length do
		local ratio = (i - 1) / math.max(length - 1, 1)
		local colorIndex = math.floor(ratio * (#colors - 1)) + 1
		local nextIndex = math.min(colorIndex + 1, #colors)
		local c1, c2 = colors[colorIndex], colors[nextIndex]
		local t = (ratio * (#colors - 1)) % 1

		local r = math.floor(c1.R * 255 * (1 - t) + c2.R * 255 * t)
		local g = math.floor(c1.G * 255 * (1 - t) + c2.G * 255 * t)
		local b = math.floor(c1.B * 255 * (1 - t) + c2.B * 255 * t)

		local char = text:sub(i, i)
		result ..= string.format("<font color='rgb(%d,%d,%d)'>%s</font>", r, g, b, char)
	end

	return result
end

-- LIFECYCLE

function ChatTitleController:KnitInit()
	print("[CHAT TITLE CONTROLLER] Initialized")
end

function ChatTitleController:KnitStart()
	local ChatTitleService = Knit.GetService("ChatTitleService")

	-- Listen for title updates via Knit Signal
	self._trove:Add(ChatTitleService.ChatTitleUpdated:Connect(function(userId, titleName)
		playerTitles[userId] = titleName
	end))

	-- Also listen to legacy BroadcastTitle for backward compatibility
	local titleRemotes = ReplicatedStorage:FindFirstChild("TitleRemotes")
	if titleRemotes then
		local broadcastTitle = titleRemotes:FindFirstChild("BroadcastTitle")
		if broadcastTitle then
			self._trove:Add(broadcastTitle.OnClientEvent:Connect(function(userId, titleName)
				playerTitles[userId] = titleName
			end), "Disconnect")
		end
	end

	-- Setup TextChatService
	task.wait(2)

	local textChannels = TextChatService:WaitForChild("TextChannels", 10)
	if not textChannels then
		warn("[CHAT TITLE CONTROLLER] TextChannels not found")
		return
	end

	local rbxGeneral = textChannels:WaitForChild("RBXGeneral", 10)
	if not rbxGeneral then
		warn("[CHAT TITLE CONTROLLER] RBXGeneral not found")
		return
	end

	-- Set OnIncomingMessage
	TextChatService.OnIncomingMessage = function(message: TextChatMessage)
		local properties = Instance.new("TextChatMessageProperties")

		if not message.TextSource then
			return properties
		end

		local userId = message.TextSource.UserId
		local titleName = playerTitles[userId]

		if not titleName then
			return properties
		end

		local titleData = nil

		if TitleConfig.SpecialTitles[titleName] then
			titleData = TitleConfig.SpecialTitles[titleName]
		else
			for _, fishermanTitle in ipairs(TitleConfig.FishermanTitles or {}) do
				if fishermanTitle.Name == titleName then
					titleData = fishermanTitle
					break
				end
			end
		end

		if titleData then
			local displayName = titleData.DisplayName or titleName
			local iconText = titleData.Icon or ""
			local colors = titleData.Colors or {titleData.Color or Color3.fromRGB(255, 255, 255)}

			local tagText = displayName
			if iconText and iconText ~= "" then
				tagText = iconText .. " " .. displayName
			end
			tagText = "[" .. tagText .. "]"

			local gradientTag = gradientText(tagText, colors)
			properties.PrefixText = gradientTag .. " " .. message.PrefixText
		end

		return properties
	end

	print("[CHAT TITLE CONTROLLER] Started")
end

function ChatTitleController:Destroy()
	self._trove:Destroy()
end

return ChatTitleController
