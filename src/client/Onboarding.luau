local Players = game:GetService("Players")
local TweenService = game:GetService("TweenService")

local DISPLAY_DURATION = 10
local FADE_DURATION = 0.4

local player = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "OnboardingGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.Size = UDim2.fromOffset(420, 130)
frame.Position = UDim2.new(0.5, -210, 0, 20)
frame.BackgroundColor3 = Color3.fromRGB(20, 20, 25)
frame.BackgroundTransparency = 0.25
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 8)
corner.Parent = frame

local title = Instance.new("TextLabel")
title.Size = UDim2.new(1, -20, 0, 30)
title.Position = UDim2.fromOffset(10, 8)
title.BackgroundTransparency = 1
title.Text = "Sinking Ship Escape"
title.Font = Enum.Font.GothamBold
title.TextSize = 20
title.TextColor3 = Color3.new(1, 1, 1)
title.TextXAlignment = Enum.TextXAlignment.Left
title.Parent = frame

local body = Instance.new("TextLabel")
body.Size = UDim2.new(1, -20, 1, -46)
body.Position = UDim2.fromOffset(10, 38)
body.BackgroundTransparency = 1
body.Text = "Grab salvage crates as you cross the wreck, then reach the gold pad to bank them. "
	.. "Something hunts you through the storm — being caught spills what you carry. "
	.. "Spend banked salvage rebuilding your own ship through the blue portal."
body.Font = Enum.Font.Gotham
body.TextSize = 15
body.TextWrapped = true
body.TextColor3 = Color3.fromRGB(230, 230, 230)
body.TextXAlignment = Enum.TextXAlignment.Left
body.TextYAlignment = Enum.TextYAlignment.Top
body.Parent = frame

local closeButton = Instance.new("TextButton")
closeButton.Size = UDim2.fromOffset(24, 24)
closeButton.Position = UDim2.new(1, -30, 0, 6)
closeButton.BackgroundTransparency = 1
closeButton.Text = "X"
closeButton.Font = Enum.Font.GothamBold
closeButton.TextSize = 16
closeButton.TextColor3 = Color3.new(1, 1, 1)
closeButton.Parent = frame

local dismissed = false

local function dismiss()
	if dismissed then
		return
	end
	dismissed = true

	TweenService:Create(frame, TweenInfo.new(FADE_DURATION), { BackgroundTransparency = 1 }):Play()
	for _, child in frame:GetDescendants() do
		if child:IsA("TextLabel") or child:IsA("TextButton") then
			TweenService:Create(child, TweenInfo.new(FADE_DURATION), { TextTransparency = 1 }):Play()
		end
	end

	task.wait(FADE_DURATION)
	screenGui:Destroy()
end

closeButton.MouseButton1Click:Connect(dismiss)

task.delay(DISPLAY_DURATION, dismiss)

return true
