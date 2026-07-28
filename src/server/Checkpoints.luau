local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")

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

local Checkpoints = {}

function Checkpoints.GetRespawnCFrame(player)
	local data = playerData[player]
	if data and data.cframe then
		return data.cframe
	end
	return nil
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

local checkpoints = getOrderedCheckpoints()
local total = #checkpoints
for _, entry in checkpoints do
	entry.part.Touched:Connect(function(hit)
		onCheckpointTouched(entry.index, entry.part, total, hit)
	end)
end

Players.PlayerRemoving:Connect(function(player)
	playerData[player] = nil
end)

return Checkpoints
