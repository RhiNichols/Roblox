local Players = game:GetService("Players")

local function onPlayerAdded(player)
	local leaderstats = Instance.new("Folder")
	leaderstats.Name = "leaderstats"
	leaderstats.Parent = player

	local bestTime = Instance.new("IntValue")
	bestTime.Name = "Best Time"
	bestTime.Value = -1 -- -1 = no clean run yet
	bestTime.Parent = leaderstats

	local catches = Instance.new("IntValue")
	catches.Name = "Catches"
	catches.Value = 0
	catches.Parent = leaderstats
end

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)

return true
