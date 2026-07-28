-- The wreck itself: hull, side walkways, railings and masts.
--
-- The centre of the ship is an OPEN CARGO HOLD with no floor -- the course crosses it on
-- platforms, and the sea shows through underneath. That is deliberate: an earlier version
-- had a solid deck running the full width, which meant falling off a platform just dropped
-- you harmlessly onto it. With the hold open, a miss costs you a checkpoint, and the rising
-- water fills the hold rather than sloshing over a floor.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Checkpoints = require(ServerScriptService.Server.Checkpoints)
local Salvage = require(ServerScriptService.Server.Salvage)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)

local WATER_RESPAWN_COOLDOWN = 1.5

local SHIP_MIN_X = -34
local SHIP_MAX_X = 262 -- must stay clear of Course.EndX; the run ends at x ~249
local HOLD_HALF_Z = 13 -- inner face of the hold walls
local DECK_TOP_Y = 0
local HULL_BOTTOM_Y = -14
-- Hold walls run high on purpose. An earlier version had waist-high railings on top of
-- walkable side decks, which let players simply stroll the length of the ship and skip the
-- whole course. Max jump apex is ~6.4 studs, and the highest platform is y=10, so a wall
-- top at 20 cannot be reached from anywhere on the run.
local HOLD_WALL_TOP_Y = 20
local MAST_HEIGHT = 38
local MAST_POSITIONS = { -10, 70, 150, 220 }

local WOOD_DARK = Color3.fromRGB(58, 42, 30)
local WOOD_MID = Color3.fromRGB(96, 70, 46)
local WOOD_LIGHT = Color3.fromRGB(128, 96, 66)

local shipLength = SHIP_MAX_X - SHIP_MIN_X
local shipCenterX = (SHIP_MIN_X + SHIP_MAX_X) / 2

local ship = Instance.new("Folder")
ship.Name = "Ship"

local function part(name, size, position, color, material)
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = size
	p.Position = position
	p.Color = color
	p.Material = material or Enum.Material.Wood
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = ship
	return p
end

for _, sign in { 1, -1 } do
	-- One continuous wall from the keel to well above the run. There is deliberately no
	-- ledge at deck height: the course platforms are the only footing across the hold.
	part(
		"HoldWall",
		Vector3.new(shipLength, HOLD_WALL_TOP_Y - HULL_BOTTOM_Y, 1.5),
		Vector3.new(shipCenterX, (HOLD_WALL_TOP_Y + HULL_BOTTOM_Y) / 2, sign * HOLD_HALF_Z),
		WOOD_DARK
	)
end

for _, x in { SHIP_MIN_X, SHIP_MAX_X } do
	part(
		"HullCap",
		Vector3.new(1.5, HOLD_WALL_TOP_Y - HULL_BOTTOM_Y, HOLD_HALF_Z * 2),
		Vector3.new(x, (HOLD_WALL_TOP_Y + HULL_BOTTOM_Y) / 2, 0),
		WOOD_DARK
	)
end

for index, x in MAST_POSITIONS do
	for _, sign in { 1, -1 } do
		-- A cylinder's flat faces sit on its X axis: size along X, then stand it upright.
		local mast = part(
			"Mast" .. index,
			Vector3.new(MAST_HEIGHT, 2, 2),
			Vector3.new(x, DECK_TOP_Y + MAST_HEIGHT / 2, sign * (HOLD_HALF_Z - 2)),
			WOOD_DARK
		)
		mast.Shape = Enum.PartType.Cylinder
		mast.Orientation = Vector3.new(0, 0, 90)

		part(
			"Spar" .. index,
			Vector3.new(1, 1, 9),
			Vector3.new(x, DECK_TOP_Y + MAST_HEIGHT - 7, sign * (HOLD_HALF_Z - 2)),
			WOOD_LIGHT
		)
	end
end

-- Raised forecastle at the bow: the run starts here. Its surface sits above the flood
-- ceiling so a player with no dry checkpoint behind them always has somewhere to return to.
part(
	"Forecastle",
	Vector3.new(18, 1, HOLD_HALF_Z * 2 - 3),
	Vector3.new(-24, 6, 0),
	WOOD_MID,
	Enum.Material.WoodPlanks
)
-- Single step bridging the forecastle down onto Checkpoint 1.
part(
	"ForecastleStep",
	Vector3.new(4, 1, 10),
	Vector3.new(-12, 4, 0),
	WOOD_MID,
	Enum.Material.WoodPlanks
)

ship.Parent = Workspace

-- Going under returns you to your last checkpoint. This is a per-frame height comparison
-- rather than a Touched handler because the ocean is an anchored part moved by tween, and
-- Touched fires unreliably for those -- rising water could sweep straight through a player.
local ocean = Workspace:FindFirstChild("Ocean")
if ocean then
	local lastRespawn = {}

	RunService.Heartbeat:Connect(function()
		local surfaceY = ocean.Position.Y + ocean.Size.Y / 2
		local now = os.clock()

		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root.Position.Y < surfaceY then
				if not lastRespawn[player] or now >= lastRespawn[player] then
					lastRespawn[player] = now + WATER_RESPAWN_COOLDOWN

					Salvage.DropOnDrown(player)

					local respawnCFrame = Checkpoints.GetRespawnCFrameAboveWater(player, surfaceY)
					if respawnCFrame then
						CharacterTeleport.To(character, respawnCFrame)
					else
						local humanoid = character:FindFirstChildOfClass("Humanoid")
						if humanoid then
							humanoid.Health = 0 -- nowhere dry left: fall back to a normal respawn
						end
					end
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastRespawn[player] = nil
	end)
else
	warn("Ship: no 'Ocean' part in Workspace — water respawn disabled.")
end

return true
