local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Checkpoints = require(ServerScriptService.Server.Checkpoints)

local CATCH_RADIUS = 6
local CATCH_COOLDOWN = 2
local TRAVEL_SPEED = 12 -- studs per second

local badGuy = Workspace:FindFirstChild("BadGuy")
local waypointFolder = Workspace:FindFirstChild("BadGuyWaypoints")

if not badGuy or not waypointFolder then
	warn(
		"BadGuy setup skipped: add a 'BadGuy' Part/Model and a 'BadGuyWaypoints' folder (with parts named Waypoint1, Waypoint2, ...) to Workspace."
	)
	return true
end

local function getPivot()
	if badGuy:IsA("Model") then
		return badGuy:GetPivot()
	end
	return badGuy.CFrame
end

local function setPivot(cframe)
	if badGuy:IsA("Model") then
		badGuy:PivotTo(cframe)
	else
		badGuy.CFrame = cframe
	end
end

local function getOrderedWaypoints()
	local points = {}
	for _, child in waypointFolder:GetChildren() do
		local n = tonumber(child.Name:match("^Waypoint(%d+)$"))
		if n then
			table.insert(points, { index = n, part = child })
		end
	end
	table.sort(points, function(a, b)
		return a.index < b.index
	end)
	return points
end

local function tweenTo(targetPosition, duration)
	local proxy = Instance.new("CFrameValue")
	proxy.Value = getPivot()
	local connection = proxy.Changed:Connect(setPivot)

	local tween = TweenService:Create(proxy, TweenInfo.new(duration, Enum.EasingStyle.Linear), {
		Value = CFrame.new(targetPosition),
	})
	tween:Play()
	tween.Completed:Wait()

	connection:Disconnect()
	proxy:Destroy()
end

local function patrol()
	local waypoints = getOrderedWaypoints()
	if #waypoints < 2 then
		warn("BadGuyWaypoints needs at least 2 parts named Waypoint1, Waypoint2, ...")
		return
	end

	local i = 1
	while true do
		local target = waypoints[i].part.Position
		local distance = (getPivot().Position - target).Magnitude
		local duration = math.max(distance / TRAVEL_SPEED, 0.1)

		tweenTo(target, duration)

		i = (i % #waypoints) + 1
	end
end

local cooldowns = {} -- [player] = os.clock() when catchable again

RunService.Heartbeat:Connect(function()
	local badGuyPosition = getPivot().Position

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local onCooldown = cooldowns[player] and os.clock() < cooldowns[player]
			if not onCooldown then
				local distance = (root.Position - badGuyPosition).Magnitude
				if distance <= CATCH_RADIUS then
					cooldowns[player] = os.clock() + CATCH_COOLDOWN
					Checkpoints.RegisterCatch(player)

					local respawnCFrame = Checkpoints.GetRespawnCFrame(player)
					if respawnCFrame then
						character:PivotTo(respawnCFrame)
					else
						local humanoid = character:FindFirstChildOfClass("Humanoid")
						if humanoid then
							humanoid.Health = 0 -- no checkpoint touched yet: fall back to normal respawn
						end
					end
				end
			end
		end
	end
end)

task.spawn(patrol)

return true
