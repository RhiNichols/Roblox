-- Placing and removing decor on the player's own ship.
--
-- The placement, persistence and catalogue logic here is unchanged and working; what moved
-- is WHERE it operates. It used to own a 24x24 walled room floating at Y=300 and treat that
-- as the player's space. The room is gone: decor now sits on the real ship deck built by
-- PlayerShip, validated against the tier's own deck rectangles so the walkable surface and
-- the placeable surface can never disagree.

local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local HideoutItems = require(ReplicatedStorage.Shared.HideoutItems)
local ShipTiers = require(ReplicatedStorage.Shared.ShipTiers)
local PlayerProfile = require(ServerScriptService.Server.PlayerProfile)
local Salvage = require(ServerScriptService.Server.Salvage)
local PlayerShip = require(ServerScriptService.Server.PlayerShip)
local Transit = require(ServerScriptService.Server.Transit)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)

local remotes = ReplicatedStorage:WaitForChild("HideoutRemotes")
local placeEvent = remotes:WaitForChild("PlaceItem")
local removeEvent = remotes:WaitForChild("RemoveItem")

local rooms = {} -- [player] = { origin, folder, placements }

local function itemInstance(itemDef, cframe)
	local part = Instance.new("Part")
	part.Name = itemDef.id
	part.Anchored = true
	part.CanCollide = false
	part.Size = itemDef.size
	part.Color = itemDef.color
	part.CFrame = cframe
	part:SetAttribute("ItemId", itemDef.id)
	return part
end

local function placementCFrame(origin, placement)
	local position = origin + Vector3.new(placement.x, placement.itemHeight / 2, placement.z)
	return CFrame.new(position) * CFrame.Angles(0, math.rad(placement.rotation or 0), 0)
end

local function onPlayerAdded(player)
	local ship = PlayerShip.Build(player)
	if not ship then
		return
	end

	local profile = PlayerProfile.Get(player)
	local placements = profile.placements

	local folder = Instance.new("Folder")
	folder.Name = "Decor"
	folder.Parent = ship.root

	local room = { origin = ship.origin, folder = folder, placements = placements }
	rooms[player] = room

	-- Decor saved under the old room used coordinates within +/-11, and the raft deck is
    -- deliberately 28x28, so every previously-valid placement is still on deck. Anything
    -- that somehow falls outside is refunded rather than silently dropped.
	local kept = {}
	for _, placement in placements do
		local itemDef = HideoutItems.Get(placement.itemId)
		if itemDef and ShipTiers.IsOnDeck(ship.tier, placement.x, placement.z) then
			table.insert(kept, placement)
		elseif itemDef then
			Salvage.Refund(player, itemDef.cost or 0)
			PlayerProfile.MarkDirty(player)
		end
	end
	profile.placements = kept
	room.placements = kept

	for index, placement in kept do
		local itemDef = HideoutItems.Get(placement.itemId)
		local part = itemInstance(itemDef, placementCFrame(ship.origin, placement))
		part:SetAttribute("PlacementIndex", index)
		part.Parent = folder
	end
end

local function onPlayerRemoving(player)
	rooms[player] = nil
end

placeEvent.OnServerEvent:Connect(function(player, itemId, worldX, worldZ, rotation)
	local room = rooms[player]
	local itemDef = HideoutItems.Get(itemId)
	if not room or not itemDef then
		return
	end
	if type(worldX) ~= "number" or type(worldZ) ~= "number" then
		return
	end

	local localX = worldX - room.origin.X
	local localZ = worldZ - room.origin.Z
	if not ShipTiers.IsOnDeck(PlayerShip.GetTier(player), localX, localZ) then
		return
	end

	rotation = (type(rotation) == "number") and (math.floor(rotation / 90) * 90 % 360) or 0

	-- Decor is what salvage is FOR: charge before placing, and bail if they cannot afford it.
	if not Salvage.Spend(player, itemDef.cost or 0, "decor") then
		return
	end

	local placement = { itemId = itemId, x = localX, z = localZ, rotation = rotation, itemHeight = itemDef.size.Y }
	table.insert(room.placements, placement)
	PlayerProfile.MarkDirty(player)

	local part = itemInstance(itemDef, placementCFrame(room.origin, placement))
	part:SetAttribute("PlacementIndex", #room.placements)
	part.Parent = room.folder
end)

removeEvent.OnServerEvent:Connect(function(player, targetPart)
	local room = rooms[player]
	if not room or typeof(targetPart) ~= "Instance" or not targetPart:IsDescendantOf(room.folder) then
		return
	end

	-- Only placed decor carries a PlacementIndex. Without this guard a client could ask the
	-- server to delete the ship's own hull, which lives in sibling folders.
	local index = targetPart:GetAttribute("PlacementIndex")
	if not index or not room.placements[index] then
		return
	end

	local removed = room.placements[index]
	local refundDef = removed and HideoutItems.Get(removed.itemId)
	table.remove(room.placements, index)
	PlayerProfile.MarkDirty(player)

	-- Full refund: rearranging your ship should be free, or players stop decorating.
	if refundDef then
		Salvage.Refund(player, refundDef.cost or 0)
	end

	for _, child in room.folder:GetChildren() do
		local childIndex = child:GetAttribute("PlacementIndex")
		if childIndex and childIndex > index then
			child:SetAttribute("PlacementIndex", childIndex - 1)
		end
	end

	targetPart:Destroy()
end)

-- Builds the player's ship, its dive pad, and routes them to wherever they belong.
--
-- First-timers open at the wreck mid-run: action before ownership, so their first minute is
-- the chase rather than an empty deck they have no reason to care about yet. Returning
-- players arrive home, standing inside their own unfinished ship.
local function setUpPlayer(player)
	onPlayerAdded(player)
	Transit.BuildDivePad(player)

	local profile = PlayerProfile.Get(player)
	if not profile then
		return
	end

	local character = player.Character or player.CharacterAdded:Wait()
	if not character:FindFirstChild("HumanoidRootPart") then
		character:WaitForChild("HumanoidRootPart", 5)
	end
	task.wait()
	if not character.Parent then
		return
	end

	if profile.firstRunDone then
		local home = PlayerShip.GetSpawnCFrame(player)
		if home then
			CharacterTeleport.To(character, home)
		end
	else
		Transit.SendToWreck(player)
	end
end

for _, player in Players:GetPlayers() do
	task.spawn(setUpPlayer, player)
end
Players.PlayerAdded:Connect(function(player)
	task.spawn(setUpPlayer, player)
end)
Players.PlayerRemoving:Connect(onPlayerRemoving)

return true
