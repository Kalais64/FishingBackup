--[[
	PROFILESTORE DATASTORE ADAPTER
	Provides a small DataStore-like API for global non-player records that should
	also use ProfileStore session locking.
]]

local RunService = game:GetService("RunService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ProfileStore = require(ServerScriptService:WaitForChild("ServerPackages"):WaitForChild("ProfileStore"))

local ProfileStoreDataStoreAdapter = {}

local function getDataStoreConfig()
	local modules = ReplicatedStorage:FindFirstChild("Modules") or ReplicatedStorage:WaitForChild("Modules", 5)
	if not modules then
		return nil
	end

	local configModule = modules:FindFirstChild("DataStoreConfig") or modules:WaitForChild("DataStoreConfig", 5)
	if not configModule then
		return nil
	end

	local ok, config = pcall(require, configModule)
	if ok then
		return config
	end

	return nil
end

local DATASTORE_CONFIG = getDataStoreConfig()
local USE_MOCK_DATASTORE_IN_STUDIO = DATASTORE_CONFIG and DATASTORE_CONFIG.UseMockDataStoreInStudio == true

local CONFIG = {
	UseMockInStudio = USE_MOCK_DATASTORE_IN_STUDIO,
	SessionTimeout = 30,
	EndSessionWaitTimeout = 30,
}

local stores = {}

local function cloneValue(value, seen)
	if type(value) ~= "table" then
		return value
	end

	seen = seen or {}
	if seen[value] then
		return seen[value]
	end

	local copy = {}
	seen[value] = copy
	for key, child in pairs(value) do
		copy[cloneValue(key, seen)] = cloneValue(child, seen)
	end
	return copy
end

local function endSessionAndWait(profile)
	if not profile or profile:IsActive() ~= true then
		return true
	end

	local ended = false
	local connection = profile.OnSessionEnd:Connect(function()
		ended = true
	end)

	profile:EndSession()

	local deadline = os.clock() + CONFIG.EndSessionWaitTimeout
	while not ended and os.clock() < deadline do
		task.wait(0.1)
	end

	connection:Disconnect()
	return ended
end

local function getUnderlyingStore(storeName)
	local store = stores[storeName]
	if store then
		return store
	end

	store = ProfileStore.New(storeName, {
		HasValue = false,
	})

	if RunService:IsStudio() and CONFIG.UseMockInStudio then
		store = store.Mock
	end

	stores[storeName] = store
	return store
end

function ProfileStoreDataStoreAdapter:GetStore(storeName)
	local store = getUnderlyingStore(storeName)
	local wrapper = {}

	function wrapper:GetAsync(key)
		local profile = store:GetAsync(tostring(key))
		if not profile or type(profile.Data) ~= "table" or profile.Data.HasValue ~= true then
			return nil
		end
		return cloneValue(profile.Data.Value)
	end

	function wrapper:UpdateAsync(key, transform)
		if type(transform) ~= "function" then
			error("UpdateAsync transform must be a function")
		end

		local deadline = os.clock() + CONFIG.SessionTimeout
		local profile = store:StartSessionAsync(tostring(key), {
			Cancel = function()
				return os.clock() >= deadline
			end,
		})

		if not profile then
			error("ProfileStore session could not start for key " .. tostring(key))
		end

		local data = profile.Data
		if type(data) ~= "table" then
			profile.Data = { HasValue = false }
			data = profile.Data
		end

		local oldValue = data.HasValue == true and cloneValue(data.Value) or nil
		local newValue = transform(oldValue)
		local result = nil

		if newValue ~= nil then
			data.HasValue = true
			data.Value = cloneValue(newValue)
			result = cloneValue(newValue)
		end

		local ended = endSessionAndWait(profile)
		if not ended then
			error("ProfileStore session did not close for key " .. tostring(key))
		end

		return result
	end

	function wrapper:SetAsync(key, value)
		return self:UpdateAsync(key, function()
			return value
		end)
	end

	function wrapper:RemoveAsync(key)
		return store:RemoveAsync(tostring(key))
	end

	return wrapper
end

return ProfileStoreDataStoreAdapter