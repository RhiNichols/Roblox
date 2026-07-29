local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

-- The course generates the checkpoint pads, so it has to exist before we look for them.
require(ServerScriptService.Server.Course)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)
local RunState = require(ServerScriptService.Server.RunState)
local PlayerShip = require(ServerScriptService.Server.PlayerShip)

local playerData = {} -- [player] = {index, cframe, runStart, catchesThisRun}

local function getOrderedCheckpoints()
	local folder = Workspace:FindFirstChild("Checkpoints")
	if not folder then
		warn("No 'Checkpoints' folder in Workspace yet — add parts named Checkpoint1, Checkpoint2, ...")
		return {}
	end

	local parts = {}
	for _, child in folder:GetChildren() do
		local n = tonumber(child.Name:match("^Checkpoint(%d+)$"))
		if n then
			table.insert(parts, { index = n, part = child })
		end
	end
	table.sort(parts, function(a, b)
		return a.index < b.index
	end)
	return parts
end

local function ensurePlayerData(player)
	if not playerData[player] then
		playerData[player] = { index = 0, cframe = nil, runStart = nil, catchesThisRun = 0 }
	end
	return playerData[player]
end

local function onCheckpointTouched(checkpointIndex, checkpointPart, totalCheckpoints, hit)
	local character = hit.Parent
	local player = Players:GetPlayerFromCharacter(character)
	if not player then
		return
	end

	local data = ensurePlayerData(player)

	if checkpointIndex ~= data.index + 1 then
		return -- must hit checkpoints in order, no skipping
	end

	data.index = checkpointIndex
	data.cframe = checkpointPart.CFrame + Vector3.new(0, 5, 0)
	data.surfaceY = checkpointPart.Position.Y + checkpointPart.Size.Y / 2

	if checkpointIndex == 1 then
		data.runStart = os.clock()
		data.catchesThisRun = 0
	end

	if checkpointIndex == totalCheckpoints and data.runStart then
		local elapsed = os.clock() - data.runStart

		if data.catchesThisRun == 0 then
			local leaderstats = player:FindFirstChild("leaderstats")
			local bestTime = leaderstats and leaderstats:FindFirstChild("Best Time")
			if bestTime then
				local elapsedRounded = math.floor(elapsed * 10 + 0.5) -- tenths of a second
				if bestTime.Value == -1 or elapsedRounded < bestTime.Value then
					bestTime.Value = elapsedRounded
				end
			end
		end

		data.index = 0
		data.runStart = nil
	end
end

local checkpoints = getOrderedCheckpoints()
local total = #checkpoints

local Checkpoints = {}

function Checkpoints.GetRespawnCFrame(player)
	local data = playerData[player]
	if data and data.cframe then
		return data.cframe
	end
	return nil
end

-- Respawn point for a player pulled under by the rising water.
--
-- Only checkpoints AT OR BEHIND the player's own progress are considered. Picking the
-- highest dry checkpoint outright would mean drowning on stage 1 teleports you to stage 5,
-- i.e. failure advances the run. If everything they have reached is submerged, this returns
-- nil and the caller falls back to a normal respawn at the raised start platform.
function Checkpoints.GetRespawnCFrameAboveWater(player, waterSurfaceY)
	local clearance = 1
	local data = playerData[player]
	local reached = data and data.index or 0

	if data and data.cframe and data.surfaceY and data.surfaceY > waterSurfaceY + clearance then
		return data.cframe
	end

	local best, bestY = nil, nil
	for _, entry in checkpoints do
		local surfaceY = entry.part.Position.Y + entry.part.Size.Y / 2
		if entry.index <= reached and surfaceY > waterSurfaceY + clearance then
			if not bestY or surfaceY > bestY then
				best, bestY = entry.part, surfaceY
			end
		end
	end

	if best then
		return best.CFrame + Vector3.new(0, 5, 0)
	end
	return nil
end

-- Clears run progress so the next dive starts from Checkpoint 1.
--
-- Without this, a player returning to the wreck keeps data.index from their last run. The
-- in-order guard then rejects Checkpoint 1 (1 ~= 8 + 1) and every checkpoint after it, so
-- they would run the whole course with no checkpoints registering and no way to notice why.
function Checkpoints.Reset(player)
	local data = ensurePlayerData(player)
	data.index = 0
	data.cframe = nil
	data.surfaceY = nil
	data.runStart = nil
	data.catchesThisRun = 0
end

function Checkpoints.RegisterCatch(player)
	local data = ensurePlayerData(player)
	data.catchesThisRun += 1

	local leaderstats = player:FindFirstChild("leaderstats")
	local catches = leaderstats and leaderstats:FindFirstChild("Catches")
	if catches then
		catches.Value += 1
	end
end

for _, entry in checkpoints do
	entry.part.Touched:Connect(function(hit)
		onCheckpointTouched(entry.index, entry.part, total, hit)
	end)
end

-- Roblox respawns a dead character at the SpawnLocation and knows nothing about our
-- checkpoints, so without this every death -- not just a catch or a drowning -- silently
-- sent the player back to the start of the run. Restoring the checkpoint here covers every
-- cause of death at once rather than patching each one.
local function onCharacterAdded(player, character)
	-- Dying at home must return you home. Without this branch the stored checkpoint would
	-- drag a player who is safely on their own deck back out to the wreck.
	if not RunState.IsInWreck(player) then
		if not character:FindFirstChild("HumanoidRootPart") then
			character:WaitForChild("HumanoidRootPart", 5)
		end
		task.wait()
		local home = PlayerShip.GetSpawnCFrame(player)
		if home and character.Parent then
			CharacterTeleport.To(character, home)
		end
		return
	end

	local data = playerData[player]
	if not data or not data.cframe then
		return -- never reached a checkpoint: the default spawn is correct
	end

	if not character:FindFirstChild("HumanoidRootPart") then
		character:WaitForChild("HumanoidRootPart", 5)
	end
	task.wait() -- let Roblox finish placing them at the spawn before overriding it

	if not character.Parent then
		return
	end

	-- If the flood has already claimed their checkpoint, restoring it would drop them
	-- straight back into the water and start the death loop over.
	local ocean = Workspace:FindFirstChild("Ocean")
	local surfaceY = ocean and (ocean.Position.Y + ocean.Size.Y / 2) or -math.huge
	local destination = data.cframe
	if data.surfaceY and data.surfaceY <= surfaceY + 1 then
		destination = Checkpoints.GetRespawnCFrameAboveWater(player, surfaceY)
	end

	if destination then
		CharacterTeleport.To(character, destination)
	end
end

local function watchRespawns(player)
	player.CharacterAdded:Connect(function(character)
		task.spawn(onCharacterAdded, player, character)
	end)
end

for _, player in Players:GetPlayers() do
	watchRespawns(player)
end
Players.PlayerAdded:Connect(watchRespawns)

Players.PlayerRemoving:Connect(function(player)
	playerData[player] = nil
end)

return Checkpoints
