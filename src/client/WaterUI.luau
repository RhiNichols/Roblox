-- Shows how close the sea is to swallowing the ship, so the flood reads as a
-- countdown the player can race rather than an unexplained death.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

-- Keep in step with the matching constants in RisingWater.luau.
local WATER_LOW_Y = -1
local WATER_HIGH_Y = 4

local waterLevel = ReplicatedStorage:WaitForChild("WaterLevel", 10)
local waterRising = ReplicatedStorage:WaitForChild("WaterRising", 10)
if not waterLevel or not waterRising then
	warn("WaterUI: WaterLevel/WaterRising not found in ReplicatedStorage — is RisingWater running?")
	return true
end

local player = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "WaterGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 0)
frame.Position = UDim2.new(0.5, 0, 0, 12)
frame.Size = UDim2.fromOffset(260, 46)
frame.BackgroundColor3 = Color3.fromRGB(15, 20, 28)
frame.BackgroundTransparency = 0.25
frame.Visible = false
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = frame

local label = Instance.new("TextLabel")
label.Size = UDim2.new(1, -16, 0, 20)
label.Position = UDim2.fromOffset(8, 4)
label.BackgroundTransparency = 1
label.Text = "WATER RISING"
label.Font = Enum.Font.GothamBold
label.TextSize = 14
label.TextColor3 = Color3.fromRGB(120, 200, 255)
label.Parent = frame

local barBack = Instance.new("Frame")
barBack.Size = UDim2.new(1, -16, 0, 10)
barBack.Position = UDim2.fromOffset(8, 28)
barBack.BackgroundColor3 = Color3.fromRGB(40, 50, 62)
barBack.BorderSizePixel = 0
barBack.Parent = frame

local barFill = Instance.new("Frame")
barFill.Size = UDim2.new(0, 0, 1, 0)
barFill.BackgroundColor3 = Color3.fromRGB(70, 150, 230)
barFill.BorderSizePixel = 0
barFill.Parent = barBack

local function refresh()
	frame.Visible = waterRising.Value

	local alpha = math.clamp((waterLevel.Value - WATER_LOW_Y) / (WATER_HIGH_Y - WATER_LOW_Y), 0, 1)
	barFill.Size = UDim2.new(alpha, 0, 1, 0)

	-- Shift toward a warning colour as the deck goes under.
	barFill.BackgroundColor3 = Color3.fromRGB(70, 150, 230):Lerp(Color3.fromRGB(230, 90, 70), alpha)
	label.Text = alpha > 0.75 and "DECK FLOODING — GET HIGH" or "WATER RISING"
end

waterLevel.Changed:Connect(refresh)
waterRising.Changed:Connect(refresh)
refresh()

return true
