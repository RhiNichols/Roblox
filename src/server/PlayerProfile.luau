-- One saved profile per player, holding everything persistent: banked salvage and the
-- decor they've placed on their ship. Kept in a single store so joining costs one
-- GetAsync rather than one per feature.
--
-- Saves are debounced a few seconds after a change rather than written immediately.
-- Studio tears a playtest server down fast enough that shutdown-only saves never land,
-- which is why an earlier autosave-plus-BindToClose approach silently persisted nothing.

local DataStoreService = game:GetService("DataStoreService")
local Players = game:GetService("Players")

local store = DataStoreService:GetDataStore("PlayerProfile_v1")

local SAVE_DEBOUNCE = 4
local AUTOSAVE_INTERVAL = 60

local profiles = {} -- [player] = profile table
local dirty = {}
local saveQueued = {}

local PlayerProfile = {}

local function blankProfile()
	return { salvage = 0, placements = {} }
end

function PlayerProfile.Load(player)
	local success, result = pcall(function()
		return store:GetAsync("Player_" .. player.UserId)
	end)

	local profile
	if success and type(result) == "table" then
		profile = {
			salvage = tonumber(result.salvage) or 0,
			placements = type(result.placements) == "table" and result.placements or {},
		}
	else
		if not success then
			warn("PlayerProfile: load failed for " .. player.Name .. ": " .. tostring(result))
		end
		profile = blankProfile()
	end

	profiles[player] = profile
	return profile
end

function PlayerProfile.Get(player)
	return profiles[player]
end

function PlayerProfile.Flush(player)
	local profile = profiles[player]
	if not profile or not dirty[player] then
		return
	end

	local success, err = pcall(function()
		store:SetAsync("Player_" .. player.UserId, profile)
	end)

	if success then
		dirty[player] = nil -- only cleared on success, so a failed write retries later
	else
		warn("PlayerProfile: save failed for " .. player.Name .. ": " .. tostring(err))
	end
end

function PlayerProfile.MarkDirty(player)
	if not profiles[player] then
		return
	end
	dirty[player] = true

	if saveQueued[player] then
		return
	end
	saveQueued[player] = true
	task.delay(SAVE_DEBOUNCE, function()
		saveQueued[player] = nil
		PlayerProfile.Flush(player)
	end)
end

function PlayerProfile.Release(player)
	PlayerProfile.Flush(player)
	profiles[player] = nil
	dirty[player] = nil
	saveQueued[player] = nil
end

-- Backstop for writes that failed and left the dirty flag set.
task.spawn(function()
	while true do
		task.wait(AUTOSAVE_INTERVAL)
		for player in profiles do
			PlayerProfile.Flush(player)
		end
	end
end)

game:BindToClose(function()
	for player in profiles do
		PlayerProfile.Flush(player)
	end
end)

-- Loading happens here rather than in each feature, so nothing can read a profile that
-- has not arrived yet. Features call WaitFor instead of racing the DataStore.
function PlayerProfile.WaitFor(player, timeout)
	local deadline = os.clock() + (timeout or 12)
	while not profiles[player] and player.Parent and os.clock() < deadline do
		task.wait(0.1)
	end
	if not profiles[player] and player.Parent then
		warn("PlayerProfile: timed out loading " .. player.Name .. "; using an empty profile.")
		profiles[player] = blankProfile()
	end
	return profiles[player]
end

for _, player in Players:GetPlayers() do
	task.spawn(PlayerProfile.Load, player)
end
Players.PlayerAdded:Connect(function(player)
	PlayerProfile.Load(player)
end)
Players.PlayerRemoving:Connect(PlayerProfile.Release)

return PlayerProfile
