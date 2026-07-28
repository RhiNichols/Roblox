-- Builds the geometry for one ship tier, in ship-local space around the origin.
--
-- Returns a Folder the caller positions; nothing here knows where a ship lives. Walkable
-- surfaces go in a child folder named "Deck", which is what the placement raycast includes
-- and what keeps tier structure (hulls, masts, rails) from being mistaken for a floor.
--
-- BuildGhost runs the same builders with different materials, so the priced preview of the
-- next tier is guaranteed to match what buying it actually produces.

local ShipTiers = require(game:GetService("ReplicatedStorage").Shared.ShipTiers)

local HULL_DARK = Color3.fromRGB(64, 46, 32)
local HULL_MID = Color3.fromRGB(104, 76, 50)
local PLANK = Color3.fromRGB(132, 100, 68)
local TRIM = Color3.fromRGB(150, 118, 78)
local SAIL = Color3.fromRGB(206, 198, 178)

local GHOST_TRANSPARENCY = 0.72

local ShipBuilder = {}

local function part(parent, name, size, offset, color, options)
	options = options or {}
	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = options.canCollide ~= false
	p.Size = size
	p.CFrame = CFrame.new(offset)
	p.Color = color
	p.Material = options.material or Enum.Material.WoodPlanks
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	if options.shape then
		p.Shape = options.shape
	end
	if options.orientation then
		p.Orientation = options.orientation
	end
	p.Parent = parent
	return p
end

-- Deck slabs come straight from the tier's own deckRects, so the walkable surface and the
-- placement validation can never disagree about where the deck is.
local function buildDeck(deckFolder, rects, fromIndex)
	for _, rect in rects do
		local cx, cz, sx, sz = rect[1], rect[2], rect[3], rect[4]
		part(
			deckFolder,
			"DeckPlate",
			Vector3.new(sx, 1, sz),
			Vector3.new(cx, -0.5, cz),
			fromIndex == 1 and PLANK or HULL_MID
		)
	end
end

local function buildRaft(root, deckFolder)
	buildDeck(deckFolder, ShipTiers.Get(1).deckRects, 1)

	-- Log bundle under the planks, so the raft reads as lashed-together salvage.
	for i = -3, 3 do
		local log = part(root, "Log", Vector3.new(30, 1.6, 1.6), Vector3.new(0, -1.6, i * 4), HULL_DARK, {
			shape = Enum.PartType.Cylinder,
			canCollide = false,
		})
		log.Orientation = Vector3.new(0, 0, 0)
	end

	part(root, "Bitt", Vector3.new(1.2, 2.4, 1.2), Vector3.new(-12, 1.2, -12), TRIM)
	part(root, "Bitt", Vector3.new(1.2, 2.4, 1.2), Vector3.new(-12, 1.2, 12), TRIM)
end

local function buildPatchedHull(root, deckFolder)
	buildDeck(deckFolder, { { 20, 0, 12, 20 } }, 2)

	-- Gunwales around the original raft footprint: the visible "now it's a boat" moment.
	for _, z in { -14, 14 } do
		part(root, "Gunwale", Vector3.new(28, 3, 1), Vector3.new(0, 1.5, z), HULL_MID)
	end
	part(root, "Bow", Vector3.new(1, 3, 20), Vector3.new(26, 1.5, 0), HULL_MID)
	part(root, "Stern", Vector3.new(1, 3, 28), Vector3.new(-14, 1.5, 0), HULL_MID)
	for _, z in { -10, 10 } do
		part(root, "BowRail", Vector3.new(12, 3, 1), Vector3.new(20, 1.5, z), HULL_MID)
	end
end

local function buildMastRigging(root, _deckFolder)
	-- A cylinder's flat faces sit on its X axis, so size along X and stand it upright.
	local mast = part(root, "Mast", Vector3.new(34, 2.2, 2.2), Vector3.new(0, 17, 0), HULL_DARK, {
		shape = Enum.PartType.Cylinder,
		canCollide = false,
	})
	mast.Orientation = Vector3.new(0, 0, 90)

	part(root, "Yard", Vector3.new(1.2, 1.2, 20), Vector3.new(0, 26, 0), TRIM, { canCollide = false })
	part(root, "Sail", Vector3.new(0.4, 12, 18), Vector3.new(0, 19, 0), SAIL, {
		canCollide = false,
		material = Enum.Material.Fabric,
	})
	part(root, "CrowsNest", Vector3.new(4, 1, 4), Vector3.new(0, 30, 0), TRIM, { canCollide = false })
end

local function buildCabin(root, deckFolder)
	buildDeck(deckFolder, { { -18, 0, 14, 22 } }, 4)

	part(root, "CabinWall", Vector3.new(14, 8, 1), Vector3.new(-18, 4, -11), HULL_MID)
	part(root, "CabinWall", Vector3.new(14, 8, 1), Vector3.new(-18, 4, 11), HULL_MID)
	part(root, "CabinWall", Vector3.new(1, 8, 22), Vector3.new(-25, 4, 0), HULL_MID)
	part(root, "CabinRoof", Vector3.new(15, 1, 23), Vector3.new(-18, 8.5, 0), HULL_DARK, { canCollide = false })
	part(root, "CabinLamp", Vector3.new(1.2, 1.2, 1.2), Vector3.new(-11, 6.5, 0), Color3.fromRGB(255, 210, 130), {
		canCollide = false,
		material = Enum.Material.Neon,
	})
end

local BUILDERS = {
	buildRaft,
	buildPatchedHull,
	buildMastRigging,
	buildCabin,
}

-- Builds ONLY the increment for `index`, not the tiers below it. Callers stack folders.
function ShipBuilder.BuildTier(index)
	local tier = ShipTiers.Get(index)
	local builder = BUILDERS[index]
	if not tier or not builder then
		return nil
	end

	local root = Instance.new("Folder")
	root.Name = "Tier" .. index .. "_" .. tier.id

	local deckFolder = Instance.new("Folder")
	deckFolder.Name = "Deck"
	deckFolder.Parent = root

	builder(root, deckFolder)
	return root
end

-- The same geometry, made insubstantial: the priced preview of what buying the next tier
-- gives you, standing on your deck so the goal is always visible.
function ShipBuilder.BuildGhost(index)
	local root = ShipBuilder.BuildTier(index)
	if not root then
		return nil
	end
	root.Name = "GhostTier" .. index

	for _, descendant in root:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Transparency = GHOST_TRANSPARENCY
			descendant.Material = Enum.Material.Neon
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
		end
	end

	-- The preview must never be walkable or placeable-on, so its deck folder is renamed out
	-- of the way; the placement raycast only ever includes folders named "Deck".
	local deck = root:FindFirstChild("Deck")
	if deck then
		deck.Name = "GhostDeck"
	end

	return root
end

function ShipBuilder.HasGeometry(index)
	return BUILDERS[index] ~= nil
end

return ShipBuilder
