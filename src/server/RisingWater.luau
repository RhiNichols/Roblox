-- The Flood Escape-style escape mechanic: the sea slowly claims the ship over a round,
-- then drains and starts again. Touching the water is already handled by Ship.luau, which
-- returns the player to their last checkpoint.
--
-- Tuning lives entirely in the constants below -- RISE_DURATION is the main difficulty dial.

local Workspace = game:GetService("Workspace")
local TweenService = game:GetService("TweenService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local WATER_LOW_Y = -1 -- surface height between rounds (just below the deck)
-- Stops below Checkpoint 3 (surface y = 5.5) so that platform stays dry high ground.
-- Raise this above 5.5 only alongside a plan for where a flooded-out player goes.
local WATER_HIGH_Y = 4
local RISE_DURATION = 150 -- seconds for a full flood
local FLOOD_HOLD = 6 -- pause at full flood before draining
local DRAIN_DURATION = 5
local CALM_HOLD = 8 -- breathing room before the next round starts

local ocean = Workspace:FindFirstChild("Ocean")
if not ocean then
	warn("RisingWater: no 'Ocean' part in Workspace — rising water disabled.")
	return true
end

-- Clients read this to show the water warning UI.
local waterLevel = Instance.new("NumberValue")
waterLevel.Name = "WaterLevel"
waterLevel.Value = WATER_LOW_Y
waterLevel.Parent = ReplicatedStorage

local risingState = Instance.new("BoolValue")
risingState.Name = "WaterRising"
risingState.Value = false
risingState.Parent = ReplicatedStorage

local halfHeight = ocean.Size.Y / 2

-- A faintly glowing skin sitting on the surface. The storm is deliberately dark, so the
-- waterline has to light itself rather than rely on the sky to be readable.
local surfaceGlow = Instance.new("Part")
surfaceGlow.Name = "WaterSurfaceGlow"
surfaceGlow.Anchored = true
surfaceGlow.CanCollide = false
surfaceGlow.CanQuery = false
surfaceGlow.CanTouch = false
surfaceGlow.Locked = true
surfaceGlow.Size = Vector3.new(ocean.Size.X, 0.4, ocean.Size.Z)
surfaceGlow.Material = Enum.Material.Neon
surfaceGlow.Color = Color3.fromRGB(120, 190, 215)
surfaceGlow.Transparency = 0.55
surfaceGlow.Parent = Workspace

local function surfaceToPosition(surfaceY)
	return Vector3.new(ocean.Position.X, surfaceY - halfHeight, ocean.Position.Z)
end

local function moveSurfaceTo(surfaceY, duration, easing)
	local info = TweenInfo.new(duration, easing or Enum.EasingStyle.Linear)
	local tween = TweenService:Create(ocean, info, { Position = surfaceToPosition(surfaceY) })

	TweenService
		:Create(surfaceGlow, info, {
			Position = Vector3.new(surfaceGlow.Position.X, surfaceY, surfaceGlow.Position.Z),
		})
		:Play()

	tween:Play()

	-- Keep the replicated level roughly in step with the tween so client UI can track it.
	task.spawn(function()
		local startY = waterLevel.Value
		local elapsed = 0
		while elapsed < duration and tween.PlaybackState == Enum.PlaybackState.Playing do
			elapsed += task.wait(0.2)
			local alpha = math.clamp(elapsed / duration, 0, 1)
			waterLevel.Value = startY + (surfaceY - startY) * alpha
		end
		waterLevel.Value = surfaceY
	end)

	tween.Completed:Wait()
end

ocean.Position = surfaceToPosition(WATER_LOW_Y)
surfaceGlow.Position = Vector3.new(surfaceGlow.Position.X, WATER_LOW_Y, surfaceGlow.Position.Z)

task.spawn(function()
	while true do
		task.wait(CALM_HOLD)

		risingState.Value = true
		moveSurfaceTo(WATER_HIGH_Y, RISE_DURATION)

		task.wait(FLOOD_HOLD)

		risingState.Value = false
		moveSurfaceTo(WATER_LOW_Y, DRAIN_DURATION, Enum.EasingStyle.Quad)
	end
end)

return true
