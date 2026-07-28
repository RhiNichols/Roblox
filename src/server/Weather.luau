local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FOG_COLOR = Color3.fromRGB(150, 160, 172)
local FOG_START = 40
local FOG_END = 260
local WALK_SPEED_MULTIPLIER = 0.8 -- storm slows everyone by 20%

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
	-- Overcast storm daylight, not night: dark enough to feel threatening, bright
	-- enough to actually read the platforms and the water line.
	Lighting.Ambient = Color3.fromRGB(105, 110, 120)
	Lighting.OutdoorAmbient = Color3.fromRGB(120, 128, 140)
	Lighting.Brightness = 2
	Lighting.ClockTime = 15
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
	humanoid.WalkSpeed *= WALK_SPEED_MULTIPLIER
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
