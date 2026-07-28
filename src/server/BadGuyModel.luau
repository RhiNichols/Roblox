-- Builds the ghost captain out of primitives, so it needs no imported assets.
-- He has no legs: the coat frays into wisps, which sells "ghost" and also means
-- there is no walk cycle to animate while he glides along his patrol.
--
-- Every part records its own base transparency as an attribute. BadGuy.luau fades him
-- with distance and must preserve the relative layering -- the wisps stay fainter than
-- the coat, and the eyes stay solid -- rather than flattening everything to one value.

local COAT_DARK = Color3.fromRGB(34, 38, 52)
local COAT_TRIM = Color3.fromRGB(96, 78, 44)
local HAT_DARK = Color3.fromRGB(22, 25, 34)
local SKIN_PALE = Color3.fromRGB(150, 168, 155)
local EYE_GLOW = Color3.fromRGB(130, 232, 255)

local model = Instance.new("Model")
model.Name = "BadGuy"

local function piece(name, size, offset, color, options)
	options = options or {}

	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.CanCollide = false
	p.CanQuery = false
	p.Size = size
	p.CFrame = CFrame.new(offset)
	p.Color = color
	p.Material = options.material or Enum.Material.SmoothPlastic
	p.Transparency = options.transparency or 0
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth

	if options.shape then
		p.Shape = options.shape
	end
	if options.orientation then
		p.Orientation = options.orientation
	end

	p:SetAttribute("BaseTransparency", p.Transparency)
	p.Parent = model
	return p
end

-- Torso is the pivot: everything else is positioned relative to it.
local torso = piece("Torso", Vector3.new(2.6, 3.4, 1.6), Vector3.new(0, 0, 0), COAT_DARK)
piece("CoatFlare", Vector3.new(3.2, 1.3, 2.1), Vector3.new(0, -2.1, 0), COAT_DARK)
piece("Sash", Vector3.new(2.8, 0.5, 1.8), Vector3.new(0, 0.7, 0), COAT_TRIM)

-- The coat frays away instead of ending in legs.
piece("Wisp1", Vector3.new(2.5, 1.2, 1.7), Vector3.new(0, -3.1, 0), COAT_DARK, { transparency = 0.4 })
piece("Wisp2", Vector3.new(1.7, 1.1, 1.2), Vector3.new(0, -4.0, 0), COAT_DARK, { transparency = 0.68 })
piece("Wisp3", Vector3.new(0.9, 0.9, 0.7), Vector3.new(0, -4.7, 0), COAT_DARK, { transparency = 0.85 })

piece("Head", Vector3.new(1.5, 1.5, 1.5), Vector3.new(0, 2.35, 0), SKIN_PALE, { shape = Enum.PartType.Ball })

-- A cylinder's flat faces sit on its X axis, so lay the brim flat with a 90 degree Z roll.
piece("HatBrim", Vector3.new(0.25, 3.1, 3.1), Vector3.new(0, 3.05, 0), HAT_DARK, {
	shape = Enum.PartType.Cylinder,
	orientation = Vector3.new(0, 0, 90),
})
piece("HatCrown", Vector3.new(1.5, 1.0, 1.5), Vector3.new(0, 3.6, 0), HAT_DARK)

for _, side in { -1, 1 } do
	piece("Eye", Vector3.new(0.32, 0.32, 0.32), Vector3.new(side * 0.34, 2.45, 0.62), EYE_GLOW, {
		shape = Enum.PartType.Ball,
		material = Enum.Material.Neon,
	})
end

-- Faint mist so he reads as a presence rather than a floating mannequin.
local mist = Instance.new("ParticleEmitter")
mist.Rate = 14
mist.Lifetime = NumberRange.new(1.2, 2.2)
mist.Speed = NumberRange.new(0.4, 1.2)
mist.SpreadAngle = Vector2.new(35, 35)
mist.Size = NumberSequence.new(2.4)
mist.Transparency = NumberSequence.new({
	NumberSequenceKeypoint.new(0, 1),
	NumberSequenceKeypoint.new(0.4, 0.82),
	NumberSequenceKeypoint.new(1, 1),
})
mist.Color = ColorSequence.new(Color3.fromRGB(150, 175, 195))
mist.Acceleration = Vector3.new(0, 1.2, 0)
mist.Parent = torso

model.PrimaryPart = torso

return model
