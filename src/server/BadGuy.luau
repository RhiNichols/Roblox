-- The ghost captain: the game's central threat, so he pursues rather than patrols.
--
-- Speed is banded by distance instead of being constant. The important band is the mercy
-- floor: inside 35 studs he is slightly SLOWER than the player, which guarantees that
-- someone executing well can always pull away. That is what makes a catch feel earned
-- rather than arbitrary. Far away he is slightly faster, so he reels in a dawdling player
-- from off-screen without ever being visibly rubber-banded.
--
-- Chase games tune the pursuer's speed to how much counterplay the player has: Dead by
-- Daylight's killer is +15% because survivors have pallets and loops, while Piggy's bot is
-- -12% because the player can only run. An escape obby gives almost no counterplay, so
-- parity-or-below is correct.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local Checkpoints = require(ServerScriptService.Server.Checkpoints)
local Course = require(ServerScriptService.Server.Course)
local Salvage = require(ServerScriptService.Server.Salvage)
local RunState = require(ServerScriptService.Server.RunState)

local PLAYER_SPEED = 16 -- must match Weather.STORM_WALK_SPEED

local FAR_BAND = 90 -- beyond this he closes faster than the player
local NEAR_BAND = 35 -- inside this he is slower, so good play always escapes
local SPEED_FAR = PLAYER_SPEED * 1.15
local SPEED_MID = PLAYER_SPEED * 1.00
local SPEED_NEAR = PLAYER_SPEED * 0.95

local HOVER_HEIGHT = 4 -- he floats above the platform the player is standing on
local CATCH_RADIUS = 5.5
local CATCH_COOLDOWN = 2
local RESPAWN_SETBACK = 90 -- how far he is pushed back after a catch
local SPAWN_GRACE = 2.5 -- invulnerability after a catch or a respawn

-- Visibility: he hides in the storm rather than in darkness, so the course itself can stay
-- lit. Beyond FADE_FAR he is all but invisible; by FADE_NEAR he is fully readable, so a
-- catch always carries warning. Lightning overrides both and reveals him outright.
local FADE_FAR = 80
local FADE_NEAR = 18
local HIDE_FAR = 0.94

local badGuy = require(ServerScriptService.Server.BadGuyModel)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)
badGuy.Parent = Workspace

local function getPivot()
	return badGuy:GetPivot()
end

local function setPivot(cframe)
	badGuy:PivotTo(cframe)
end

-- `hide` is how far to fade him out: 0 present, 1 gone. Each part fades from its own base
-- transparency so the model keeps its layering -- wisps stay fainter than the coat, and the
-- eyes are the last thing to disappear. Writes below a visible threshold are skipped since
-- this runs every frame and each change replicates to every client.
local lastHide = nil
local function setHidden(hide)
	if lastHide and math.abs(hide - lastHide) < 0.02 then
		return
	end
	lastHide = hide

	for _, descendant in badGuy:GetDescendants() do
		if descendant:IsA("BasePart") then
			local base = descendant:GetAttribute("BaseTransparency") or 0
			descendant.Transparency = base + (1 - base) * hide
		end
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

local START_CFRAME = CFrame.new(Course.StartX - 40, 8, 0)
setPivot(START_CFRAME)

local grace = {} -- [player] = os.clock() until which they cannot be caught

-- Chase whoever is furthest along the run: the leader sets the pace, and it stops him
-- fixating on a player who has given up and is standing on the side walkway.
local function pickTarget()
	local best, bestX = nil, -math.huge
	for _, player in Players:GetPlayers() do
		local character = player.Character
		local root = character and character:FindFirstChild("HumanoidRootPart")
		local humanoid = character and character:FindFirstChildOfClass("Humanoid")
		-- Only players actually out on the wreck are valid prey. Without this he picks
		-- whoever is furthest along in world X -- which, once ships sit far out on the
		-- ocean, means gliding off to catch someone mid-decorating at home.
		if root and humanoid and humanoid.Health > 0 and RunState.IsInWreck(player) and root.Position.X > bestX then
			best, bestX = player, root.Position.X
		end
	end
	return best
end

local function speedFor(distance)
	if distance > FAR_BAND then
		return SPEED_FAR
	elseif distance > NEAR_BAND then
		return SPEED_MID
	end
	return SPEED_NEAR
end

RunService.Heartbeat:Connect(function(deltaTime)
	local now = os.clock()
	local target = pickTarget()

	if not target then
		setHidden(HIDE_FAR)
		return
	end

	local root = target.Character and target.Character:FindFirstChild("HumanoidRootPart")
	if not root then
		return
	end

	local here = getPivot().Position
	local goal = root.Position + Vector3.new(0, HOVER_HEIGHT, 0)
	local toGoal = goal - here
	local distance = toGoal.Magnitude

	if distance > 0.5 then
		local step = math.min(speedFor(distance) * deltaTime, distance)
		local nextPosition = here + toGoal.Unit * step
		-- Face the player, so the model reads as hunting rather than drifting.
		setPivot(CFrame.lookAt(nextPosition, Vector3.new(goal.X, nextPosition.Y, goal.Z)))
	end

	if distance <= CATCH_RADIUS and (not grace[target] or now >= grace[target]) then
		grace[target] = now + math.max(CATCH_COOLDOWN, SPAWN_GRACE)

		Checkpoints.RegisterCatch(target)
		Salvage.DropOnCatch(target)

		local respawnCFrame = Checkpoints.GetRespawnCFrame(target)
		if respawnCFrame then
			CharacterTeleport.To(target.Character, respawnCFrame)
		else
			local humanoid = target.Character:FindFirstChildOfClass("Humanoid")
			if humanoid then
				humanoid.Health = 0
			end
		end

		-- Push him back off the respawn point. Without this he keeps hovering over the
		-- checkpoint and re-catches the player the instant their grace period ends.
		local reset = (respawnCFrame and respawnCFrame.Position or here) - Vector3.new(RESPAWN_SETBACK, 0, 0)
		setPivot(CFrame.new(reset + Vector3.new(0, HOVER_HEIGHT, 0)))
	end

	if lightningFlash and lightningFlash.Value then
		setHidden(0)
	else
		local alpha = math.clamp((distance - FADE_NEAR) / (FADE_FAR - FADE_NEAR), 0, 1)
		setHidden(HIDE_FAR * alpha)
	end
end)

Players.PlayerRemoving:Connect(function(player)
	grace[player] = nil
end)

return true
