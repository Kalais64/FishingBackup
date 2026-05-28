--[[
	FishInventorySerializer
	Builds single-entry fish inventory payloads for server/client UI contracts.
]]

local FishInventorySerializer = {}

local function normalizeCount(value)
	local count = math.floor(tonumber(value) or 0)
	if count < 0 then
		return 0
	end
	return count
end

local function copyArray(list)
	local result = {}
	if type(list) ~= "table" then
		return result
	end

	for index, value in ipairs(list) do
		result[index] = value
	end

	return result
end

local function getStats(list, fishWeightConfig)
	if fishWeightConfig and fishWeightConfig.StatsOf then
		return fishWeightConfig.StatsOf(list)
	end

	if type(list) ~= "table" or #list == 0 then
		return { count = 0, min = 0, max = 0, avg = 0, total = 0 }
	end

	local minWeight = math.huge
	local maxWeight = -math.huge
	local totalWeight = 0
	for _, weight in ipairs(list) do
		if type(weight) == "number" then
			if weight < minWeight then minWeight = weight end
			if weight > maxWeight then maxWeight = weight end
			totalWeight += weight
		end
	end

	if maxWeight == -math.huge then
		return { count = 0, min = 0, max = 0, avg = 0, total = 0 }
	end

	return {
		count = #list,
		min = minWeight,
		max = maxWeight,
		avg = totalWeight / #list,
		total = totalWeight,
	}
end

local function formatWeight(fishWeightConfig, weight)
	if fishWeightConfig and fishWeightConfig.FormatWeight then
		return fishWeightConfig.FormatWeight(weight or 0)
	end
	return tostring(weight or 0) .. " kg"
end

local function copyInstanceIds(instanceIds, fishId)
	if type(instanceIds) ~= "table" or type(instanceIds[fishId]) ~= "table" then
		return {}
	end

	return copyArray(instanceIds[fishId])
end

local function cloneEntry(entry)
	local result = {}
	if type(entry) ~= "table" then
		return result
	end

	for key, value in pairs(entry) do
		if type(value) == "table" then
			result[key] = copyArray(value)
		else
			result[key] = value
		end
	end

	return result
end

function FishInventorySerializer.BuildFishList(fishInventory, fishWeights, fishConfig, fishWeightConfig, options)
	options = options or {}
	fishInventory = type(fishInventory) == "table" and fishInventory or {}
	fishWeights = type(fishWeights) == "table" and fishWeights or {}
	local instanceIds = type(options.InstanceIds) == "table" and options.InstanceIds or {}

	local fishList = {}
	local totalValue = 0

	for fishId, rawCount in pairs(fishInventory) do
		local count = normalizeCount(rawCount)
		local fishData = fishConfig and fishConfig.Fish and fishConfig.Fish[fishId]
		local includedRarity = options.IncludeRarity
		local excludedRarity = options.ExcludeRarity

		if fishData and count > 0
			and (not includedRarity or fishData.Rarity == includedRarity)
			and (not excludedRarity or fishData.Rarity ~= excludedRarity) then
			local rawWeights = copyArray(fishWeights[fishId])
			local rawInstanceIds = copyInstanceIds(instanceIds, fishId)
			local syncedWeights = rawWeights
			if fishWeightConfig and fishWeightConfig.SyncWeightList then
				syncedWeights = fishWeightConfig.SyncWeightList(rawWeights, count, fishId, fishData)
			end

			local stats = getStats(syncedWeights, fishWeightConfig)
			local standardWeight = 0
			if fishWeightConfig and fishWeightConfig.GetStandardWeight then
				standardWeight = fishWeightConfig.GetStandardWeight(fishId, fishData)
			end

			local maxWeight = stats.max or 0
			local minWeight = stats.min or 0
			local avgWeight = stats.avg or 0
			if count > 0 and maxWeight <= 0 and standardWeight > 0 then
				maxWeight = standardWeight
				minWeight = standardWeight
				avgWeight = standardWeight
			end

			local basePrice = fishData.Price or 0
			local pricePerKg = fishData.PricePerKg
			local sumPrice = 0
			local weightsPrices = {}
			for i = 1, count do
				local w = syncedWeights[i] or standardWeight
				local scaledPrice
				if pricePerKg then
					scaledPrice = math.floor(w * pricePerKg + 0.5)
				else
					local scale = (standardWeight > 0) and (w / standardWeight) or 1
					scaledPrice = math.floor(basePrice * scale + 0.5)
				end
				sumPrice = sumPrice + scaledPrice
				weightsPrices[i] = scaledPrice
			end

			local entry = {
				FishId = fishId,
				Count = count,
				Name = fishData.Name,
				Rarity = fishData.Rarity,
				Price = basePrice,
				TotalValue = sumPrice,
				ImageID = fishData.ImageID,
				ModelId = fishData.ModelId,
				FishPower = fishData.FishPower or 0,
				MaxWeight = maxWeight,
				MinWeight = minWeight,
				AvgWeight = avgWeight,
				MaxWeightFormatted = formatWeight(fishWeightConfig, maxWeight),
				MinWeightFormatted = formatWeight(fishWeightConfig, minWeight),
				AvgWeightFormatted = formatWeight(fishWeightConfig, avgWeight),
				StandardWeight = standardWeight,

				-- Backward-compatible aliases. These now represent the best grouped weight,
				-- not an individual fish row.
				Weight = maxWeight,
				WeightFormatted = formatWeight(fishWeightConfig, maxWeight),
			}

			if fishWeightConfig and fishWeightConfig.GetWeightTier then
				entry.WeightTier = fishWeightConfig.GetWeightTier(fishId, maxWeight, fishData)
			end

			if options.IncludeWeights == true then
				entry.Weights = syncedWeights
			end

			if options.IncludeInstances == true then
				entry.Instances = {}
				for index = 1, count do
					local instanceId = rawInstanceIds[index]
					local weight = syncedWeights[index]
					if type(instanceId) == "string" and instanceId ~= "" and type(weight) == "number" then
						local instance = {
							FishId = fishId,
							InstanceId = instanceId,
							Index = index,
							Weight = weight,
							WeightFormatted = formatWeight(fishWeightConfig, weight),
							Name = fishData.Name,
							Rarity = fishData.Rarity,
							Price = weightsPrices[index] or basePrice,
							ImageID = fishData.ImageID,
							ModelId = fishData.ModelId,
							FishPower = fishData.FishPower or 0,
						}

						if fishWeightConfig and fishWeightConfig.GetWeightTier then
							instance.WeightTier = fishWeightConfig.GetWeightTier(fishId, weight, fishData)
						end

						table.insert(entry.Instances, instance)
					end
				end

				table.sort(entry.Instances, function(a, b)
					if a.Weight == b.Weight then
						return a.InstanceId < b.InstanceId
					end
					return a.Weight > b.Weight
				end)
			end

			table.insert(fishList, entry)
			totalValue += entry.TotalValue
		end
	end

	return fishList, totalValue
end

function FishInventorySerializer.ExpandFishList(sourceList)
	local expandedList = {}
	if type(sourceList) ~= "table" then
		return expandedList
	end

	for _, entry in ipairs(sourceList) do
		if type(entry) == "table" and entry.FishId then
			if type(entry.Instances) == "table" and #entry.Instances > 0 then
				for _, instance in ipairs(entry.Instances) do
					if type(instance) == "table" then
						local expanded = cloneEntry(entry)
						expanded.Instances = nil
						expanded.Weights = nil
						for key, value in pairs(instance) do
							expanded[key] = value
						end
						expanded.Count = tonumber(instance.Count) or 1
						expanded.TotalValue = expanded.Price or 0
						if expanded.MaxWeight == nil and expanded.Weight ~= nil then
							expanded.MaxWeight = expanded.Weight
						end
						if expanded.MaxWeightFormatted == nil and expanded.WeightFormatted ~= nil then
							expanded.MaxWeightFormatted = expanded.WeightFormatted
						end
						table.insert(expandedList, expanded)
					end
				end
			else
				table.insert(expandedList, cloneEntry(entry))
			end
		end
	end

	return expandedList
end

return FishInventorySerializer