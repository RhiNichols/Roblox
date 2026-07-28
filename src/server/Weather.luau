local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FOG_COLOR = Color3.fromRGB(96, 106, 122)
local FOG_START = 30
local FOG_END = 190
-- Base speed is 20 (set on StarterPlayer) so the storm penalty lands on 16, the engine
-- default. Jump distance is linear in WalkSpeed, so the old 16 -> 12.8 quietly cut every
-- jump by 20% and made normal-looking gaps unclearable. Flood Escape 2 raises speed to 20
-- for the same reason.
local STORM_WALK_SPEED = 16

local RAIN_CENTER = Vector3.new(30, 40, 0) -- roughly above the checkpoint run
local RAIN_AREA_SIZE = Vector3.new(100, 1, 100)
local RAIN_RATE = 250
local RAIN_LIFETIME = NumberRange.new(1.5, 2)
local RAIN_SPEED = NumberRange.new(60, 70)

local LIGHTNING_MIN_INTERVAL = 15
local LIGHTNING_MAX_INTERVAL = 30
local LIGHTNING_FLASH_BRIGHTNESS = 7 -- must clearly out-punch the new base brightness
local LIGHTNING_FLASH_DURATION = 0.15

local function setupLighting()
	Lighting.FogColor = FOG_COLOR
	Lighting.FogStart = FOG_START
	Lighting.FogEnd = FOG_END
	-- Storm dusk: dark and threatening, but not the midnight that made the deck
	-- unreadable. The water is lit by its own glowing surface line, not by the sky,
	-- so the flood stays visible no matter how dark this gets.
	Lighting.Ambient = Color3.fromRGB(72, 78, 90)
	Lighting.OutdoorAmbient = Color3.fromRGB(88, 95, 110)
	Lighting.Brightness = 1.5
	Lighting.ClockTime = 17.5
end

local function setupRain()
	local rainPart = Instance.new("Part")
	rainPart.Name = "RainEmitter"
	rainPart.Anchored = true
	rainPart.CanCollide = false
	rainPart.Transparency = 1
	rainPart.Size = RAIN_AREA_SIZE
	rainPart.Position = RAIN_CENTER
	rainPart.Parent = Workspace

	local emitter = Instance.new("ParticleEmitter")
	emitter.EmissionDirection = Enum.NormalId.Bottom
	emitter.Rate = RAIN_RATE
	emitter.Lifetime = RAIN_LIFETIME
	emitter.Speed = RAIN_SPEED
	emitter.SpreadAngle = Vector2.new(2, 2)
	emitter.Size = NumberSequence.new(0.3)
	emitter.Transparency = NumberSequence.new({
		NumberSequenceKeypoint.new(0, 0.3),
		NumberSequenceKeypoint.new(1, 0.7),
	})
	emitter.VelocityInheritance = 0
	emitter.Acceleration = Vector3.new(0, -40, 0)
	emitter.Parent = rainPart
end

-- Published so BadGuy.luau can reveal itself in step with the flash. The bad guy's own
-- visibility rules live there; this module only owns the storm.
local function setupLightning()
	local flashing = Instance.new("BoolValue")
	flashing.Name = "LightningFlash"
	flashing.Value = false
	flashing.Parent = ReplicatedStorage

	task.spawn(function()
		while true do
			task.wait(math.random(LIGHTNING_MIN_INTERVAL, LIGHTNING_MAX_INTERVAL))

			local originalBrightness = Lighting.Brightness
			Lighting.Brightness = LIGHTNING_FLASH_BRIGHTNESS
			flashing.Value = true

			task.wait(LIGHTNING_FLASH_DURATION)

			Lighting.Brightness = originalBrightness
			flashing.Value = false
		end
	end)
end

local function onCharacterAdded(character)
	local humanoid = character:WaitForChild("Humanoid")
	-- Absolute, not a multiplier: a multiply compounds if this ever runs twice on the
	-- same humanoid (16 -> 12.8 -> 10.24) and silently wrecks the jump budget.
	humanoid.WalkSpeed = STORM_WALK_SPEED
end

local function onPlayerAdded(player)
	player.CharacterAdded:Connect(onCharacterAdded)
	if player.Character then
		onCharacterAdded(player.Character)
	end
end

setupLighting()
setupRain()
setupLightning()

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)

return true
