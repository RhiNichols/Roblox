-- Each player's own ship: where they live, build, and (from step 4) launch and return.
--
-- Ships sit out on the open ocean well away from the wreck, spaced so no two players can
-- see or reach each other's. They float at deck height rather than being hidden at Y=300,
-- which is why drowning had to be gated on RunState first -- otherwise standing on your own
-- deck below the waterline would read as sinking.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local ShipTiers = require(ReplicatedStorage.Shared.ShipTiers)
local ShipBuilder = require(ServerScriptService.Server.ShipBuilder)
local PlayerProfile = require(ServerScriptService.Server.PlayerProfile)
local Salvage = require(ServerScriptService.Server.Salvage)

-- Far from the wreck (which spans x -34..262) and spaced generously in Z.
local FLEET_ORIGIN = Vector3.new(-900, 8, 0)
local SLOT_SPACING = 260

local PlayerShip = {}

local ships = {} -- [player] = { origin, root, tierFolders = {}, ghost, tier }
local nextSlot = 0

local function originForSlot(slot)
	return FLEET_ORIGIN + Vector3.new(0, 0, slot * SLOT_SPACING)
end

-- Tier geometry is built in ship-local space, so positioning is a single pivot of the
-- whole folder rather than per-part arithmetic.
local function placeFolder(folder, origin)
	for _, descendant in folder:GetDescendants() do
		if descendant:IsA("BasePart") then
			descendant.Position = descendant.Position + origin
		end
	end
end

local function clearGhost(ship)
	if ship.ghost then
		ship.ghost:Destroy()
		ship.ghost = nil
	end
end

-- Shows the next tier as an insubstantial, priced preview standing on the deck, so the
-- player is always physically inside their own unfinished goal.
local function refreshGhost(player, ship)
	clearGhost(ship)

	local nextTier = ShipTiers.Next(ship.tier)
	if not nextTier or not ShipBuilder.HasGeometry(nextTier.index) then
		return -- fully built, or a tier defined for the curve but not yet modelled
	end

	local ghost = ShipBuilder.BuildGhost(nextTier.index)
	if not ghost then
		return
	end
	placeFolder(ghost, ship.origin)
	ghost.Parent = ship.root
	ship.ghost = ghost

	local anchor = Instance.new("Part")
	anchor.Name = "BuildAnchor"
	anchor.Anchored = true
	anchor.CanCollide = false
	anchor.CanQuery = false
	anchor.Transparency = 1
	anchor.Size = Vector3.new(4, 4, 4)
	anchor.Position = ship.origin + Vector3.new(0, 5, 0)
	anchor.Parent = ghost

	local billboard = Instance.new("BillboardGui")
	billboard.Name = "TierLabel"
	billboard.Size = UDim2.fromOffset(230, 56)
	billboard.StudsOffset = Vector3.new(0, 4, 0)
	billboard.AlwaysOnTop = true
	billboard.Parent = anchor

	local label = Instance.new("TextLabel")
	label.Size = UDim2.fromScale(1, 1)
	label.BackgroundTransparency = 1
	label.Font = Enum.Font.GothamBold
	label.TextSize = 18
	label.TextColor3 = Color3.new(1, 1, 1)
	label.TextStrokeTransparency = 0.4
	label.Text = string.format("%s\n%d salvage", nextTier.name, nextTier.cost)
	label.Parent = billboard

	local prompt = Instance.new("ProximityPrompt")
	prompt.Name = "BuildPrompt"
	-- A hold, not a tap, and deliberately not a Touched pad: a tier purchase is expensive
	-- and irreversible, and must never fire from walking past it.
	prompt.ActionText = "Build"
	prompt.ObjectText = nextTier.name
	prompt.HoldDuration = 1.2
	prompt.MaxActivationDistance = 14
	prompt.RequiresLineOfSight = false
	prompt.Parent = anchor

	-- Affordability colour drives off the already-replicated Banked value, so this needs no
	-- new remote and updates itself as salvage changes.
	local state = player:FindFirstChild("SalvageState")
	local banked = state and state:FindFirstChild("Banked")
	local function tint()
		local affordable = banked and banked.Value >= nextTier.cost
		local colour = affordable and Color3.fromRGB(120, 235, 140) or Color3.fromRGB(210, 120, 110)
		for _, descendant in ghost:GetDescendants() do
			if descendant:IsA("BasePart") and descendant ~= anchor then
				descendant.Color = colour
			end
		end
		label.TextColor3 = colour
	end
	if banked then
		tint()
		local connection = banked.Changed:Connect(tint)
		ghost.Destroying:Connect(function()
			connection:Disconnect()
		end)
	end

	prompt.Triggered:Connect(function(triggeringPlayer)
		if triggeringPlayer == player then
			PlayerShip.TryUpgrade(player)
		end
	end)
end

local function addTier(ship, index)
	local folder = ShipBuilder.BuildTier(index)
	if not folder then
		return
	end
	placeFolder(folder, ship.origin)
	folder.Parent = ship.root
	table.insert(ship.tierFolders, folder)
end

function PlayerShip.Build(player)
	local profile = PlayerProfile.WaitFor(player)
	if not player.Parent then
		return nil
	end

	local origin = originForSlot(nextSlot)
	nextSlot += 1

	local root = Instance.new("Folder")
	root.Name = player.Name .. "_Ship"

	local ship = { origin = origin, root = root, tierFolders = {}, tier = profile.tier or 1 }
	ships[player] = ship

	for index = 1, ship.tier do
		addTier(ship, index)
	end

	root.Parent = Workspace
	refreshGhost(player, ship)
	return ship
end

function PlayerShip.Get(player)
	return ships[player]
end

function PlayerShip.GetOrigin(player)
	local ship = ships[player]
	return ship and ship.origin
end

-- Where a player lands when arriving home: on the deck, clear of the ghost preview.
function PlayerShip.GetSpawnCFrame(player)
	local ship = ships[player]
	if not ship then
		return nil
	end
	return CFrame.new(ship.origin + Vector3.new(-6, 4, 0))
end

function PlayerShip.GetTier(player)
	local ship = ships[player]
	return ship and ship.tier or 1
end

-- Deck folders across every built tier; the client's placement raycast includes these.
function PlayerShip.GetDeckParts(player)
	local ship = ships[player]
	if not ship then
		return {}
	end
	local parts = {}
	for _, folder in ship.tierFolders do
		local deck = folder:FindFirstChild("Deck")
		if deck then
			for _, child in deck:GetChildren() do
				table.insert(parts, child)
			end
		end
	end
	return parts
end

-- Buying the next tier. The cost is re-validated here rather than trusted from the prompt:
-- a ProximityPrompt is client-triggered and a client can fire one whenever it likes.
function PlayerShip.TryUpgrade(player)
	local ship = ships[player]
	local profile = PlayerProfile.Get(player)
	if not ship or not profile then
		return false
	end

	local nextTier = ShipTiers.Next(ship.tier)
	if not nextTier or not ShipBuilder.HasGeometry(nextTier.index) then
		return false
	end

	if not Salvage.Spend(player, nextTier.cost, "tier") then
		return false
	end

	ship.tier = nextTier.index
	profile.tier = nextTier.index
	PlayerProfile.MarkDirty(player)

	-- Additive: the new structure rises around a player standing on deck. Nothing is
	-- rebuilt, so their decor is never re-seated and never re-validated.
	addTier(ship, nextTier.index)
	refreshGhost(player, ship)
	return true
end

function PlayerShip.Release(player)
	local ship = ships[player]
	if not ship then
		return
	end
	ship.root:Destroy()
	ships[player] = nil
end

Players.PlayerRemoving:Connect(PlayerShip.Release)

return PlayerShip
