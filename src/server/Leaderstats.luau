local Players = game:GetService("Players")
local ServerScriptService = game:GetService("ServerScriptService")

local PlayerProfile = require(ServerScriptService.Server.PlayerProfile)

-- Salvage is the headline stat now: it is what the run earns and what the ship costs.
-- Best Time stays as a secondary bragging metric for people who race the course.
local function onPlayerAdded(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local salvage = Instance.new("IntValue")
	salvage.Name = "Salvage"
	salvage.Parent = leaderstats

	local bestTime = Instance.new("IntValue")
	bestTime.Name = "Best Time"
	bestTime.Value = -1 -- -1 = no clean run yet
	bestTime.Parent = leaderstats

	local profile = PlayerProfile.WaitFor(player)
	if profile then
		salvage.Value = profile.salvage
	end

	-- Mirror the profile total onto the leaderboard whenever it changes.
	local state = player:WaitForChild("SalvageState", 15)
	if state then
		local banked = state:WaitForChild("Banked", 5)
		if banked then
			salvage.Value = banked.Value
            banked.Changed:Connect(function(value)
				salvage.Value = value
			end)
		end
	end
end

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerAdded:Connect(function(player)
	task.spawn(onPlayerAdded, player)
end)

return true
