-- What happened at the end of a run.
--
-- Presentation rule, and it is the whole point: lead with what you KEPT, in large text,
-- with any loss small and secondary. Same arithmetic either way, opposite feeling. The
-- persistent "SAFE" line matters just as much -- the hard rule that banked salvage can
-- never be lost only helps retention if the player can actually see that it is true.

local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local TweenService = game:GetService("TweenService")

local runFeedback = ReplicatedStorage:WaitForChild("RunFeedback", 15)
if not runFeedback then
	warn("RunFeedback: remote missing — end-of-run feedback disabled.")
	return true
end

local player = Players.LocalPlayer

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "RunFeedbackGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local frame = Instance.new("Frame")
frame.AnchorPoint = Vector2.new(0.5, 0.5)
frame.Position = UDim2.fromScale(0.5, 0.34)
frame.Size = UDim2.fromOffset(340, 150)
frame.BackgroundColor3 = Color3.fromRGB(16, 20, 26)
frame.BackgroundTransparency = 1
frame.Visible = false
frame.Parent = screenGui

local corner = Instance.new("UICorner")
corner.CornerRadius = UDim.new(0, 10)
corner.Parent = frame

local function label(y, height, size, font, colour)
	local l = Instance.new("TextLabel")
	l.Size = UDim2.new(1, -20, 0, height)
	l.Position = UDim2.fromOffset(10, y)
	l.BackgroundTransparency = 1
	l.Font = font
	l.TextSize = size
	l.TextColor3 = colour
	l.TextTransparency = 1
	l.Parent = frame
	return l
end

local headline = label(14, 26, 18, Enum.Font.GothamBold, Color3.fromRGB(190, 210, 230))
local keptLabel = label(40, 52, 46, Enum.Font.GothamBold, Color3.fromRGB(255, 214, 130))
local lostLabel = label(94, 18, 13, Enum.Font.Gotham, Color3.fromRGB(150, 150, 155))
local safeLabel = label(116, 20, 14, Enum.Font.GothamBold, Color3.fromRGB(150, 215, 255))

local shown = 0

local function show(info)
	shown += 1
	local mine = shown

	if info.kind == "escaped" then
		headline.Text = "ESCAPED THE WRECK"
		keptLabel.Text = "+" .. tostring(info.kept or 0)
		lostLabel.Text = string.format("hold %d  ·  escape bonus included", info.hold or 0)
	else
		headline.Text = info.kind == "quit" and "RUN ABANDONED" or "YOU WERE CAUGHT"
		keptLabel.Text = "KEPT " .. tostring(info.kept or 0)
		lostLabel.Text = "spilled " .. tostring(info.lost or 0)
	end

	safeLabel.Text = string.format("SALVAGE %d  ·  SAFE", info.banked or 0)

	frame.Visible = true
	local fadeIn = TweenInfo.new(0.25)
	TweenService:Create(frame, fadeIn, { BackgroundTransparency = 0.15 }):Play()
	for _, l in { headline, keptLabel, lostLabel, safeLabel } do
		TweenService:Create(l, fadeIn, { TextTransparency = 0 }):Play()
	end

	task.delay(3.2, function()
		if mine ~= shown then
			return -- a newer result replaced this one
		end
		local fadeOut = TweenInfo.new(0.4)
		TweenService:Create(frame, fadeOut, { BackgroundTransparency = 1 }):Play()
		for _, l in { headline, keptLabel, lostLabel, safeLabel } do
			TweenService:Create(l, fadeOut, { TextTransparency = 1 }):Play()
		end
		task.wait(0.4)
		if mine == shown then
			frame.Visible = false
		end
	end)
end

runFeedback.OnClientEvent:Connect(show)

return true
