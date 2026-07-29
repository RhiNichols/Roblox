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

local PROFILE_VERSION = 2

local PlayerProfile = {}

local function blankProfile()
	return {
		version = PROFILE_VERSION,
		salvage = 0,
		placements = {},
		tier = 1, -- index into ShipTiers; 1 is the starting raft
		firstRunDone = false,
		stats = {},
		daily = {},
	}
end

-- Rebuilt field by field rather than by copying the stored table, so a value that somehow
-- got saved with the wrong type cannot poison the live profile.
--
-- EVERY field in blankProfile() must be read here. A field added to blankProfile() but not
-- to this function comes back nil for every existing player, and the first arithmetic on it
-- throws. This is the highest-risk function in the codebase.
local function coerce(raw)
	if type(raw) ~= "table" then
		return blankProfile()
	end

	local profile = blankProfile()
	profile.salvage = tonumber(raw.salvage) or 0
	profile.placements = type(raw.placements) == "table" and raw.placements or {}
	profile.tier = tonumber(raw.tier) or 1
	profile.stats = type(raw.stats) == "table" and raw.stats or {}
	profile.daily = type(raw.daily) == "table" and raw.daily or {}

	if type(raw.firstRunDone) == "boolean" then
		profile.firstRunDone = raw.firstRunDone
	else
		-- v1 had no such flag. Anyone holding banked salvage escaped at least once under v1,
		-- so they have earned their ship and should not be sent through first-run handling.
		profile.firstRunDone = profile.salvage > 0
	end

	profile.version = PROFILE_VERSION
	return profile
end

-- The DataStore name never changes; the version lives inside the value. Bumping the store
-- name would orphan every profile already saved.
function PlayerProfile.Migrate(raw)
	return coerce(raw)
end

function PlayerProfile.Load(player)
	local success, result = pcall(function()
		return store:GetAsync("Player_" .. player.UserId)
	end)

	if not success then
		warn("PlayerProfile: load failed for " .. player.Name .. ": " .. tostring(result))
		-- Deliberately NOT a blank profile marked dirty: saving over a failed read would
		-- wipe real progress. A blank profile is served, but nothing marks it dirty here,
		-- so an untouched session cannot overwrite what is stored.
		profiles[player] = blankProfile()
		return profiles[player]
	end

	profiles[player] = PlayerProfile.Migrate(result)
	return profiles[player]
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

-- Hooks that must run while the profile is still alive.
--
-- A sibling PlayerRemoving handler cannot be used for this. Release is itself bound to
-- PlayerRemoving and nils the profile, and handlers fire in connect order -- which is
-- require order -- so anything registered later would write into a nil profile and fail
-- silently. Running them inside Release removes the ordering question entirely.
local beforeRelease = {}

function PlayerProfile.OnBeforeRelease(fn)
	table.insert(beforeRelease, fn)
end

function PlayerProfile.Release(player)
	if profiles[player] then
		for _, fn in beforeRelease do
			local ok, err = pcall(fn, player)
			if not ok then
				warn("PlayerProfile: before-release hook failed for " .. player.Name .. ": " .. tostring(err))
			end
		end
	end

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
