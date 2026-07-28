local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Checkpoints = require(ServerScriptService.Server.Checkpoints)

local CATCH_RADIUS = 6
local CATCH_COOLDOWN = 2
local TRAVEL_SPEED = 12 -- studs per second

-- He hides in the storm rather than in darkness, so the course itself can stay lit.
-- Beyond FADE_FAR he is all but invisible; inside FADE_NEAR he is clearly readable, so
-- a catch always comes with warning. Lightning overrides both and reveals him outright.
local FADE_FAR = 70
local FADE_NEAR = 16
local HIDE_FAR = 0.94
local HIDE_NEAR = 0.25

local waypointFolder = Workspace:FindFirstChild("BadGuyWaypoints")
if not waypointFolder then
	warn("BadGuy setup skipped: no 'BadGuyWaypoints' folder (parts named Waypoint1, Waypoint2, ...) in Workspace.")
	return true
end

local badGuy = require(ServerScriptService.Server.BadGuyModel)
badGuy.Parent = Workspace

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

-- `hide` is how far to fade him out, 0 = fully present, 1 = gone. Each part fades from
-- its own base transparency so the model keeps its layering: the coat wisps stay fainter
-- than the coat, and the eyes stay the last thing to disappear.
-- Writes below a visible threshold are skipped: this runs every Heartbeat and each
-- change replicates to every client.
local lastHide = nil
local function setHidden(hide)
	if lastHide and math.abs(hide - lastHide) < 0.02 then
		return
	end
	lastHide = hide

	if badGuy:IsA("Model") then
		for _, descendant in badGuy:GetDescendants() do
			if descendant:IsA("BasePart") then
				local base = descendant:GetAttribute("BaseTransparency") or 0
				descendant.Transparency = base + (1 - base) * hide
			end
		end
	else
		badGuy.Transparency = hide
	end
end

local highlight = Instance.new("Highlight")
highlight.Name = "LightningReveal"
highlight.FillColor = Color3.fromRGB(255, 230, 150)
highlight.OutlineColor = Color3.fromRGB(255, 255, 255)
highlight.FillTransparency = 0.4
highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
highlight.Enabled = false
highlight.Parent = badGuy

local lightningFlash = ReplicatedStorage:WaitForChild("LightningFlash", 10)
if lightningFlash then
	lightningFlash.Changed:Connect(function(isFlashing)
		highlight.Enabled = isFlashing
	end)
else
	warn("BadGuy: LightningFlash flag missing — the lightning reveal will not fire.")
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

	-- Start on the first waypoint. The model is built around the origin, which sits
	-- inside Checkpoint 1, so without this he would begin the round on top of a player
	-- and drift across the course on his first move.
	setPivot(CFrame.new(waypoints[1].part.Position))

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
	local nearest = math.huge

	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		if root then
			local distance = (root.Position - badGuyPosition).Magnitude
			if distance < nearest then
				nearest = distance
			end

			local onCooldown = cooldowns[player] and os.clock() < cooldowns[player]
			if not onCooldown then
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

	-- Fade him in as the closest player approaches; lightning reveals him outright.
	if lightningFlash and lightningFlash.Value then
		setHidden(0)
	else
		local alpha = math.clamp((nearest - FADE_NEAR) / (FADE_FAR - FADE_NEAR), 0, 1)
		setHidden(HIDE_NEAR + (HIDE_FAR - HIDE_NEAR) * alpha)
	end
end)

task.spawn(patrol)

return true
