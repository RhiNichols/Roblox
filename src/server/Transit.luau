-- Moving players between their ship and the wreck, and owning what a "run" means.
--
-- This is the inversion the whole design turns on: the ship is the hub, so a run STARTS by
-- diving from your own deck and ENDS by arriving back on it with your haul banked. The
-- wreck is somewhere you go, not where you live.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ServerScriptService = game:GetService("ServerScriptService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local RunState = require(ServerScriptService.Server.RunState)
local Checkpoints = require(ServerScriptService.Server.Checkpoints)
local Salvage = require(ServerScriptService.Server.Salvage)
local PlayerShip = require(ServerScriptService.Server.PlayerShip)
local PlayerProfile = require(ServerScriptService.Server.PlayerProfile)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)
local Course = require(ServerScriptService.Server.Course)

local WRECK_START_CFRAME = CFrame.new(-24, 8, 0) -- the forecastle

local runFeedback = ReplicatedStorage:WaitForChild("RunFeedback")

local Transit = {}

function Transit.SendToWreck(player)
	local character = player.Character
	if not character then
		return
	end

	Checkpoints.Reset(player)
	Salvage.ResetHold(player)
	RunState.Begin(player)
	CharacterTeleport.To(character, WRECK_START_CFRAME)
end

function Transit.SendHome(player)
	local character = player.Character
	local destination = PlayerShip.GetSpawnCFrame(player)
	if not character or not destination then
		return
	end

	RunState.End(player, "home")
	-- Cleared so the respawn handler cannot yank a player at home back to the wreck.
	Checkpoints.Reset(player)
	CharacterTeleport.To(character, destination)
end

-- Completing a run. The ORDER here is load-bearing, not stylistic: the ledger is written
-- before any presentation happens, so a disconnect during the celebration cannot eat the
-- run. The client animation is a replay of a fact that is already saved.
function Transit.Escape(player)
	local hold = Salvage.GetHold(player)
	local banked = Salvage.Bank(player)

	local profile = PlayerProfile.Get(player)
	if profile and not profile.firstRunDone then
		profile.firstRunDone = true
		PlayerProfile.MarkDirty(player)
	end

	Transit.SendHome(player)

	runFeedback:FireClient(player, {
		kind = "escaped",
		kept = banked,
		hold = hold,
		lost = 0,
		banked = Salvage.GetBanked(player),
	})
end

-- The escape pad is also Checkpoint 8, so the checkpoint handler still runs and still
-- records Best Time. This adds banking alongside it rather than replacing it.
if Course.EscapePad then
	local debounce = {}
	Course.EscapePad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player or debounce[player] then
			return
		end
		if not RunState.IsInWreck(player) then
			return -- already home; the pad should not re-fire
		end

		debounce[player] = true
		task.delay(2, function()
			debounce[player] = nil
		end)

		Transit.Escape(player)
	end)
end

-- Dive pad on each player's own deck.
function Transit.BuildDivePad(player)
	local ship = PlayerShip.Get(player)
	if not ship then
		return
	end

	local pad = Instance.new("Part")
	pad.Name = "DivePad"
	pad.Anchored = true
	pad.CanCollide = false
	pad.Size = Vector3.new(7, 1, 7)
	pad.Position = ship.origin + Vector3.new(11, 0.6, 0)
	pad.Color = Color3.fromRGB(90, 190, 235)
	pad.Transparency = 0.35
	pad.Material = Enum.Material.Neon
	pad.Parent = ship.root

	local billboard = Instance.new("BillboardGui")
	billboard.Size = UDim2.fromOffset(180, 40)
	billboard.StudsOffset = Vector3.new(0, 3, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = pad

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.fromRGB(190, 235, 255)
	label.TextStrokeTransparency = 0.4
	label.Text = "DIVE TO THE WRECK"
	label.Parent = billboard

	local debounce = false
	pad.Touched:Connect(function(hit)
		if debounce then
			return
		end
		if Players:GetPlayerFromCharacter(hit.Parent) ~= player then
			return
		end
		debounce = true
		task.delay(2, function()
			debounce = false
		end)
		Transit.SendToWreck(player)
	end)
end

-- Runs inside PlayerProfile.Release, while the profile is still alive, so the rescued
-- salvage is included in the same final flush rather than racing it.
PlayerProfile.OnBeforeRelease(function(player)
	if RunState.IsInWreck(player) then
		Salvage.BankOnQuit(player)
		RunState.End(player, "quit")
	end
end)

-- A server shutdown is indistinguishable from a crash to the player, and shutdowns happen
-- constantly during development, so it takes the same path.
game:BindToClose(function()
	for _, player in Players:GetPlayers() do
		if RunState.IsInWreck(player) then
			Salvage.BankOnQuit(player)
		end
	end
end)

return Transit
