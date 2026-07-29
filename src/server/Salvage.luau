-- The earning loop. Crates sit along the run; grabbing one puts it in your HOLD, which is
-- at risk. Reaching the escape pad BANKS the hold into permanent salvage you spend on your
-- own ship. Getting caught or drowning spills part of the hold back out.
--
-- The risk lives in carrying, not in dying: a bad run still banks something, so a death is
-- never wasted time. That matters more here than in most obbies -- obby is the worst
-- retaining genre on Roblox, and "you got nothing for that" is the reason players leave.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local Course = require(ServerScriptService.Server.Course)
local PlayerProfile = require(ServerScriptService.Server.PlayerProfile)

local CRATE_VALUE = 4
local CRATE_RESPAWN = 25 -- seconds before a taken crate returns
local QUIT_BANK_SHARE = 0.5 -- share of the hold banked if they leave mid-run
local CATCH_LOSS = 0.4 -- share of the hold spilled when the ghost catches you
local DROWN_LOSS = 0.25 -- drowning costs less: the flood is the timer, not the punishment
local ESCAPE_BONUS = 6 -- flat reward for completing a run, so finishing always beats farming

local held = {} -- [player] = salvage carried but not yet banked

local Salvage = {}

-- Replicated so the client HUD can show hold and banked totals without extra remotes.
local function stateFolder(player)
	local folder = player:FindFirstChild("SalvageState")
	if not folder then
		folder = Instance.new("Folder")
		folder.Name = "SalvageState"

		local hold = Instance.new("IntValue")
		hold.Name = "Hold"
		hold.Parent = folder

		local banked = Instance.new("IntValue")
		banked.Name = "Banked"
		banked.Parent = folder

		folder.Parent = player
	end
	return folder
end

local function syncBanked(player)
	local profile = PlayerProfile.Get(player)
	if profile then
		stateFolder(player).Banked.Value = profile.salvage
	end
end

local function setHold(player, amount)
	held[player] = math.max(0, math.floor(amount))
	stateFolder(player).Hold.Value = held[player]
end

function Salvage.GetHold(player)
	return held[player] or 0
end

function Salvage.GetBanked(player)
	local profile = PlayerProfile.Get(player)
	return profile and profile.salvage or 0
end

-- `reason` is whitelisted on purpose. Every loss path in the game operates on the
-- in-memory `held` table; this is the only function that can decrease the banked ledger,
-- and adding a new reason is a visible, deliberate act rather than something a failure
-- path can drift into. That is what makes "banked salvage is never lost" structural
-- rather than a convention.
local SPEND_REASONS = { decor = true, tier = true }

function Salvage.Spend(player, amount, reason)
	assert(SPEND_REASONS[reason], "Salvage.Spend needs a whitelisted reason, got: " .. tostring(reason))

	local profile = PlayerProfile.Get(player)
	if not profile or amount <= 0 or profile.salvage < amount then
		return false
	end
	profile.salvage -= amount
	PlayerProfile.MarkDirty(player)
	syncBanked(player)
	return true
end

function Salvage.Refund(player, amount)
	local profile = PlayerProfile.Get(player)
	if not profile or amount <= 0 then
		return
	end
	profile.salvage += amount
	PlayerProfile.MarkDirty(player)
	syncBanked(player)
end

function Salvage.Bank(player)
	local profile = PlayerProfile.Get(player)
	if not profile then
		return 0
	end

	-- Paid even on an empty hold: the escape pad advertises the bonus, and completing the
	-- run is the behaviour worth rewarding regardless of what was collected on the way.
	local carrying = held[player] or 0
	local total = carrying + ESCAPE_BONUS
	profile.salvage += total
	PlayerProfile.MarkDirty(player)

	setHold(player, 0)
	syncBanked(player)
	return total
end

local runFeedback = ReplicatedStorage:WaitForChild("RunFeedback")

local function spill(player, fraction, kind)
	local carrying = held[player] or 0
	local kept = math.floor(carrying * (1 - fraction))
	setHold(player, kept)

	runFeedback:FireClient(player, {
		kind = kind,
		kept = kept,
		lost = carrying - kept,
		banked = Salvage.GetBanked(player),
	})
end

function Salvage.DropOnCatch(player)
	spill(player, CATCH_LOSS, "caught")
end

function Salvage.DropOnDrown(player)
	spill(player, DROWN_LOSS, "drowned")
end

-- --- crates -----------------------------------------------------------------

local function makeCrate(spawnMarker)
	local crate = Instance.new("Part")
	crate.Name = "SalvageCrate"
	crate.Anchored = true
	crate.CanCollide = false
	crate.Size = Vector3.new(2.2, 2.2, 2.2)
	crate.Position = spawnMarker.Position
	crate.Color = Color3.fromRGB(156, 118, 62)
	crate.Material = Enum.Material.WoodPlanks
	crate.Parent = Workspace

	local glow = Instance.new("PointLight")
	glow.Color = Color3.fromRGB(255, 205, 120)
	glow.Range = 12
	glow.Brightness = 1.4
	glow.Parent = crate

	-- Spin so it reads as a pickup rather than scenery, in a storm where it is easy to miss.
	task.spawn(function()
		local angle = 0
		while crate.Parent do
			angle += 0.03
			crate.CFrame = CFrame.new(spawnMarker.Position) * CFrame.Angles(0, angle, 0.35)
			task.wait(0.03)
		end
	end)

	local taken = false
	crate.Touched:Connect(function(hit)
		if taken then
			return
		end
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player then
			return
		end

		taken = true
		setHold(player, (held[player] or 0) + CRATE_VALUE)
		crate:Destroy()

		task.delay(CRATE_RESPAWN, function()
			if spawnMarker.Parent then
				makeCrate(spawnMarker)
			end
		end)
	end)

	return crate
end

for _, marker in Course.SalvageSpawns:GetChildren() do
	if marker.Name == "SalvageSpawn" then
		makeCrate(marker)
	end
end

-- --- escape pad -------------------------------------------------------------

if Course.EscapePad then
	local banking = {}
	Course.EscapePad.Touched:Connect(function(hit)
		local player = Players:GetPlayerFromCharacter(hit.Parent)
		if not player or banking[player] then
			return
		end

		banking[player] = true
		task.delay(1, function()
			banking[player] = nil
		end)

		Salvage.Bank(player)
	end)
end

-- Created on join rather than lazily on first crate pickup. It used to be built by the
-- first setHold call, which meant a player who did not reach a crate within 15 seconds hit
-- the WaitForChild timeout in Leaderstats and their leaderboard Salvage silently stopped
-- updating for the rest of the session.
local function onPlayerAdded(player)
	PlayerProfile.WaitFor(player)
	if not player.Parent then
		return
	end
	stateFolder(player)
	setHold(player, 0)
	syncBanked(player)
end

for _, player in Players:GetPlayers() do
	task.spawn(onPlayerAdded, player)
end
Players.PlayerAdded:Connect(function(player)
	task.spawn(onPlayerAdded, player)
end)

Players.PlayerRemoving:Connect(function(player)
	held[player] = nil
end)

-- Leaving mid-run banks half the hold rather than losing all of it. A crash and a
-- deliberate quit are indistinguishable to the player, and "I crashed and lost everything"
-- is the kind of thing that earns one-star reviews. No escape bonus: they did not escape.
function Salvage.BankOnQuit(player)
	local profile = PlayerProfile.Get(player)
	local carrying = held[player] or 0
	if not profile or carrying <= 0 then
		return 0
	end

	local rescued = math.floor(carrying * QUIT_BANK_SHARE)
	if rescued > 0 then
		profile.salvage += rescued
		PlayerProfile.MarkDirty(player)
	end
	held[player] = 0
	return rescued
end

Salvage.SyncBanked = syncBanked
Salvage.ResetHold = function(player)
	setHold(player, 0)
end

return Salvage
