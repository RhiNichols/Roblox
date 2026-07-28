-- Shows the two numbers the loop runs on: what you are carrying (at risk) and what you
-- have banked (safe). The split is the whole tension of a run, so it has to be legible
-- at a glance while being chased.

local Players = game:GetService("Players")

local player = Players.LocalPlayer

local state = player:WaitForChild("SalvageState", 20)
if not state then
	warn("SalvageHUD: SalvageState never replicated — is Salvage.luau running?")
	return true
end

local hold = state:WaitForChild("Hold")
local banked = state:WaitForChild("Banked")

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "SalvageHUD"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0, 0)
frame.Position = UDim2.fromOffset(14, 14)
frame.Size = UDim2.fromOffset(170, 58)
frame.BackgroundColor3 = Color3.fromRGB(18, 22, 28)
frame.BackgroundTransparency = 0.25
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 6)
corner.Parent = frame

local function row(y, labelText, color)
	local label = Instance.new("TextLabel")
	label.Size = UDim2.new(1, -16, 0, 22)
	label.Position = UDim2.fromOffset(10, y)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 14
	label.TextColor3 = color
	label.TextXAlignment = Enum.TextXAlignment.Left
	label.Text = labelText
	label.Parent = frame
	return label
end

local holdLabel = row(6, "", Color3.fromRGB(255, 205, 120))
local bankedLabel = row(30, "", Color3.fromRGB(160, 220, 255))

local function refresh()
	-- "At risk" is the important word: it is why banking a run matters.
	holdLabel.Text = hold.Value > 0 and string.format("HOLD  %d  (at risk)", hold.Value)
		or "HOLD  0"
	bankedLabel.Text = string.format("SALVAGE  %d", banked.Value)
end

hold.Changed:Connect(refresh)
banked.Changed:Connect(refresh)
refresh()

return true
