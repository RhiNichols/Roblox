local Players = game:GetService("Players")
local Workspace = game:GetService("Workspace")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ServerScriptService = game:GetService("ServerScriptService")

local HideoutItems = require(ReplicatedStorage.Shared.HideoutItems)
local PlayerProfile = require(ServerScriptService.Server.PlayerProfile)
local Salvage = require(ServerScriptService.Server.Salvage)
local Checkpoints = require(ServerScriptService.Server.Checkpoints)
local Course = require(ServerScriptService.Server.Course)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)

local ROOM_SIZE = Vector3.new(24, 0, 24) -- X/Z footprint; Y unused for bounds checks
local ROOM_SPACING = 60
local ROOM_ORIGIN_X = -500
-- Rooms sit well above the ship so the rising water never floods someone mid-decorating.
local ROOM_ORIGIN_Y = 300
local DEFAULT_SPAWN_CFRAME = CFrame.new(0, 5, 0)

local hideoutPortal = nil -- built below, at the end of the run
local remotes = ReplicatedStorage:WaitForChild("HideoutRemotes")
local placeEvent = remotes:WaitForChild("PlaceItem")
local removeEvent = remotes:WaitForChild("RemoveItem")

local rooms = {} -- [player] = { origin, folder, placements }
local nextSlot = 0

local function buildRoomGeometry(origin)
	local folder = Instance.new("Folder")

	local floor = Instance.new("Part")
	floor.Name = "Floor"
	floor.Anchored = true
	floor.Size = Vector3.new(ROOM_SIZE.X, 1, ROOM_SIZE.Z)
	floor.Position = origin
	floor.Color = Color3.fromRGB(90, 70, 50)
	floor.Parent = folder

	-- Low walls so stepping off the edge doesn't drop the player into the ocean mid-decorating.
	-- Named "Wall" rather than "Floor" so the client's placement raycast ignores them.
	local WALL_HEIGHT = 6
	local WALL_THICKNESS = 1
	local halfX, halfZ = ROOM_SIZE.X / 2, ROOM_SIZE.Z / 2
	local walls = {
		{ size = Vector3.new(ROOM_SIZE.X, WALL_HEIGHT, WALL_THICKNESS), offset = Vector3.new(0, 0, halfZ) },
		{ size = Vector3.new(ROOM_SIZE.X, WALL_HEIGHT, WALL_THICKNESS), offset = Vector3.new(0, 0, -halfZ) },
		{ size = Vector3.new(WALL_THICKNESS, WALL_HEIGHT, ROOM_SIZE.Z), offset = Vector3.new(halfX, 0, 0) },
		{ size = Vector3.new(WALL_THICKNESS, WALL_HEIGHT, ROOM_SIZE.Z), offset = Vector3.new(-halfX, 0, 0) },
	}
	for _, wall in walls do
		local p = Instance.new("Part")
		p.Name = "Wall"
		p.Anchored = true
		p.Size = wall.size
		p.Position = origin + wall.offset + Vector3.new(0, WALL_HEIGHT / 2, 0)
		p.Color = Color3.fromRGB(70, 55, 40)
		p.Parent = folder
	end

	local returnPad = Instance.new("Part")
	returnPad.Name = "ReturnPortal"
	returnPad.Anchored = true
	returnPad.CanCollide = false
	returnPad.Color = Color3.fromRGB(80, 160, 220)
	returnPad.Transparency = 0.5
	returnPad.Size = Vector3.new(6, 1, 6)
	returnPad.Position = origin + Vector3.new(0, 1, -ROOM_SIZE.Z / 2 + 3)
	returnPad.Parent = folder

	folder.Parent = Workspace
	return folder, floor, returnPad
end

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
	local position = origin + Vector3.new(placement.x, placement.itemHeight / 2 + 0.5, placement.z)
	return CFrame.new(position) * CFrame.Angles(0, math.rad(placement.rotation or 0), 0)
end

local function withinRoom(localX, localZ)
	return math.abs(localX) <= ROOM_SIZE.X / 2 - 1 and math.abs(localZ) <= ROOM_SIZE.Z / 2 - 1
end

local function onPlayerAdded(player)
	local origin = Vector3.new(ROOM_ORIGIN_X - nextSlot * ROOM_SPACING, ROOM_ORIGIN_Y, 0)
	nextSlot += 1

	local folder, _floor, returnPad = buildRoomGeometry(origin)
	folder.Name = player.Name .. "_Hideout"

	local profile = PlayerProfile.WaitFor(player)
	local placements = profile.placements
	local room = { origin = origin, folder = folder, placements = placements }
	rooms[player] = room

	for index, placement in placements do
		local itemDef = HideoutItems.Get(placement.itemId)
		if itemDef then
			local part = itemInstance(itemDef, placementCFrame(origin, placement))
			part:SetAttribute("PlacementIndex", index)
			part.Parent = folder
		end
	end

	returnPad.Touched:Connect(function(hit)
		local character = hit.Parent
		if Players:GetPlayerFromCharacter(character) == player then
			CharacterTeleport.To(character, Checkpoints.GetRespawnCFrame(player) or DEFAULT_SPAWN_CFRAME)
		end
	end)
end

local function onPlayerRemoving(player)
	local room = rooms[player]
	if not room then
		return
	end
	room.folder:Destroy()
	rooms[player] = nil
end

hideoutPortal = Instance.new("Part")
hideoutPortal.Name = "HideoutPortal"
hideoutPortal.Anchored = true
hideoutPortal.CanCollide = false
hideoutPortal.Size = Vector3.new(8, 1, 10)
hideoutPortal.Position = Course.EscapePad.Position + Vector3.new(9, 0, 0)
hideoutPortal.Color = Color3.fromRGB(80, 160, 220)
hideoutPortal.Transparency = 0.45
hideoutPortal.Material = Enum.Material.Neon
hideoutPortal.Parent = Workspace

if hideoutPortal then
	hideoutPortal.Touched:Connect(function(hit)
		local character = hit.Parent
		local player = Players:GetPlayerFromCharacter(character)
		local room = player and rooms[player]
		if room then
			local entry = room.origin + Vector3.new(0, 3, ROOM_SIZE.Z / 2 - 3)
			CharacterTeleport.To(character, CFrame.new(entry))
		end
	end)
else
	warn("Hideout setup skipped: add a 'HideoutPortal' Part to Workspace to let players reach their hideout.")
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
	if not withinRoom(localX, localZ) then
		return
	end

	rotation = (type(rotation) == "number") and (math.floor(rotation / 90) * 90 % 360) or 0

	-- Decor is what salvage is FOR: charge before placing, and bail if they cannot afford it.
	if not Salvage.Spend(player, itemDef.cost or 0) then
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

	-- Only placed decor carries a PlacementIndex; without this guard a client could ask the
	-- server to delete the room's own floor or walls.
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

for _, player in Players:GetPlayers() do
	onPlayerAdded(player)
end
Players.PlayerAdded:Connect(onPlayerAdded)
Players.PlayerRemoving:Connect(onPlayerRemoving)

return true
