local DataStoreService = game:GetService("DataStoreService")

local hideoutStore = DataStoreService:GetDataStore("HideoutData_v1")

local HideoutData = {}

function HideoutData.Load(player)
	local success, result = pcall(function()
		return hideoutStore:GetAsync("Player_" .. player.UserId)
	end)
	if success then
		return result or {}
	end
	warn("HideoutData: failed to load for " .. player.Name .. ": " .. tostring(result))
	return {}
end

function HideoutData.Save(player, placements)
	local success, err = pcall(function()
		hideoutStore:SetAsync("Player_" .. player.UserId, placements)
	end)
	if not success then
		warn("HideoutData: failed to save for " .. player.Name .. ": " .. tostring(err))
	end
	return success
end

return HideoutData
