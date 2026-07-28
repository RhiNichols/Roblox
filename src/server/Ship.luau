-- Builds the ship the obby sits on: deck, hull, railings and masts.
-- This wraps the existing course (roughly x = -4..80, z = -4..4) without moving any
-- checkpoint, ramp or waypoint, so gameplay coordinates stay exactly as tested.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Checkpoints = require(ServerScriptService.Server.Checkpoints)

local WATER_RESPAWN_COOLDOWN = 1.5

local DECK_MIN_X = -20
local DECK_MAX_X = 92
local DECK_HALF_Z = 12
local DECK_TOP_Y = 0

local HULL_DEPTH = 10
local RAIL_HEIGHT = 3.5
local RAIL_THICKNESS = 1

local WOOD_DARK = Color3.fromRGB(70, 48, 32)
local WOOD_MID = Color3.fromRGB(104, 74, 48)
local WOOD_LIGHT = Color3.fromRGB(133, 98, 66)

-- Masts sit in pairs either side of the walking line, at x values clear of both the
-- course platforms and the bad guy's patrol waypoints (x = 20, 30, 40 at z = ±10).
local MAST_POSITIONS = { 8, 68 }
local MAST_OFFSET_Z = 9
local MAST_HEIGHT = 34

local deckLength = DECK_MAX_X - DECK_MIN_X
local deckCenterX = (DECK_MIN_X + DECK_MAX_X) / 2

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

-- Deck players land on when they fall off the course.
part(
	"Deck",
	Vector3.new(deckLength, 1, DECK_HALF_Z * 2),
	Vector3.new(deckCenterX, DECK_TOP_Y - 0.5, 0),
	WOOD_MID,
	Enum.Material.WoodPlanks
)

-- Hull below the deck.
part(
	"Hull",
	Vector3.new(deckLength - 4, HULL_DEPTH, DECK_HALF_Z * 2 - 2),
	Vector3.new(deckCenterX, DECK_TOP_Y - 1 - HULL_DEPTH / 2, 0),
	WOOD_DARK
)

-- Side railings keep players aboard; bow/stern rails close the ends.
for _, z in { -DECK_HALF_Z + RAIL_THICKNESS / 2, DECK_HALF_Z - RAIL_THICKNESS / 2 } do
	part(
		"Railing",
		Vector3.new(deckLength, RAIL_HEIGHT, RAIL_THICKNESS),
		Vector3.new(deckCenterX, DECK_TOP_Y + RAIL_HEIGHT / 2, z),
		WOOD_LIGHT
	)
end

for _, x in { DECK_MIN_X + RAIL_THICKNESS / 2, DECK_MAX_X - RAIL_THICKNESS / 2 } do
	part(
		"EndRailing",
		Vector3.new(RAIL_THICKNESS, RAIL_HEIGHT, DECK_HALF_Z * 2),
		Vector3.new(x, DECK_TOP_Y + RAIL_HEIGHT / 2, 0),
		WOOD_LIGHT
	)
end

-- Masts, set off to the side so they never block the run.
for index, x in MAST_POSITIONS do
	for _, z in { MAST_OFFSET_Z, -MAST_OFFSET_Z } do
		-- A cylinder's flat faces sit on its X axis, so size it along X and stand it
		-- upright with a 90° roll about Z.
		local mast = part(
			"Mast" .. index,
			Vector3.new(MAST_HEIGHT, 2, 2),
			Vector3.new(x, DECK_TOP_Y + MAST_HEIGHT / 2, z),
			WOOD_DARK
		)
		mast.Shape = Enum.PartType.Cylinder
		mast.Orientation = Vector3.new(0, 0, 90)

		part(
			"Spar" .. index,
			Vector3.new(1, 1, 10),
			Vector3.new(x, DECK_TOP_Y + MAST_HEIGHT - 6, z),
			WOOD_LIGHT
		)
	end
end

ship.Parent = Workspace

-- Going under returns you to your last checkpoint rather than stranding you on an
-- infinite ocean. This is a per-frame height comparison rather than a Touched handler
-- because the ocean is an anchored part moved by tween, and Touched fires unreliably
-- for those -- the rising water would sometimes sweep straight through a player.
local ocean = Workspace:FindFirstChild("Ocean")
if ocean then
	local lastRespawn = {} -- [player] = os.clock() when they may be respawned again

	RunService.Heartbeat:Connect(function()
		local surfaceY = ocean.Position.Y + ocean.Size.Y / 2
		local now = os.clock()

		for _, player in Players:GetPlayers() do
			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root.Position.Y < surfaceY then
				if not lastRespawn[player] or now >= lastRespawn[player] then
					lastRespawn[player] = now + WATER_RESPAWN_COOLDOWN

					local respawnCFrame = Checkpoints.GetRespawnCFrameAboveWater(player, surfaceY)
					if respawnCFrame then
						character:PivotTo(respawnCFrame)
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
