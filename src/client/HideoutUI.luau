local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local UserInputService = game:GetService("UserInputService")
local GuiService = game:GetService("GuiService")
local Workspace = game:GetService("Workspace")

local HideoutItems = require(ReplicatedStorage.Shared.HideoutItems)

local remotes = ReplicatedStorage:WaitForChild("HideoutRemotes", 10)
if not remotes then
	warn("HideoutUI: 'HideoutRemotes' not found in ReplicatedStorage after 10s — is the project fully synced?")
	return true
end

local placeEvent = remotes:WaitForChild("PlaceItem", 10)
local removeEvent = remotes:WaitForChild("RemoveItem", 10)
if not placeEvent or not removeEvent then
	warn("HideoutUI: PlaceItem/RemoveItem RemoteEvents missing from HideoutRemotes")
	return true
end

local player = Players.LocalPlayer
local camera = Workspace.CurrentCamera

local ROW_HEIGHT = 36

local screenGui = Instance.new("ScreenGui")
screenGui.Name = "HideoutGui"
screenGui.ResetOnSpawn = false
screenGui.Parent = player:WaitForChild("PlayerGui")

local toggleButton = Instance.new("TextButton")
toggleButton.Name = "DecorateToggle"
toggleButton.Size = UDim2.fromOffset(140, 40)
toggleButton.Position = UDim2.new(1, -160, 1, -60)
toggleButton.Text = "Decorate"
toggleButton.Font = Enum.Font.GothamBold
toggleButton.TextSize = 18
toggleButton.BackgroundColor3 = Color3.fromRGB(50, 90, 130)
toggleButton.TextColor3 = Color3.new(1, 1, 1)
toggleButton.Parent = screenGui

local catalogFrame = Instance.new("Frame")
catalogFrame.Name = "Catalog"
catalogFrame.AnchorPoint = Vector2.new(0, 1)
catalogFrame.AutomaticSize = Enum.AutomaticSize.Y
catalogFrame.Size = UDim2.fromOffset(160, 0)
catalogFrame.Position = UDim2.new(1, -180, 1, -80)
catalogFrame.BackgroundColor3 = Color3.fromRGB(30, 30, 35)
catalogFrame.BackgroundTransparency = 0.2
catalogFrame.Visible = false
catalogFrame.Parent = screenGui

local layout = Instance.new("UIListLayout")
layout.Padding = UDim.new(0, 4)
layout.Parent = catalogFrame

local padding = Instance.new("UIPadding")
padding.PaddingTop = UDim.new(0, 5)
padding.PaddingBottom = UDim.new(0, 5)
padding.PaddingLeft = UDim.new(0, 5)
padding.PaddingRight = UDim.new(0, 5)
padding.Parent = catalogFrame

local selectedItem = nil
local removeMode = false
local rotation = 0
local ghostPart = nil

local function clearGhost()
	if ghostPart then
		ghostPart:Destroy()
		ghostPart = nil
	end
end

local function clearSelection()
	selectedItem = nil
	removeMode = false
	rotation = 0
	clearGhost()
end

local function selectItem(itemDef)
	clearSelection()
	selectedItem = itemDef
	ghostPart = Instance.new("Part")
	ghostPart.Name = "PlacementGhost"
	ghostPart.Anchored = true
	ghostPart.CanCollide = false
	ghostPart.CanQuery = false
	ghostPart.Size = itemDef.size
	ghostPart.Color = itemDef.color
	ghostPart.Transparency = 0.5
	ghostPart.Parent = Workspace
end

for _, itemDef in HideoutItems.All do
	local button = Instance.new("TextButton")
	button.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
	button.Text = string.format("%s  ·  %d", itemDef.name, itemDef.cost or 0)
	button.Font = Enum.Font.Gotham
	button.TextSize = 16
	button.BackgroundColor3 = Color3.fromRGB(55, 55, 65)
	button.TextColor3 = Color3.new(1, 1, 1)
	button.Parent = catalogFrame
	button.MouseButton1Click:Connect(function()
		selectItem(itemDef)
	end)
end

local removeButton = Instance.new("TextButton")
removeButton.Size = UDim2.new(1, 0, 0, ROW_HEIGHT)
removeButton.Text = "Remove Item"
removeButton.Font = Enum.Font.Gotham
removeButton.TextSize = 16
removeButton.BackgroundColor3 = Color3.fromRGB(110, 50, 50)
removeButton.TextColor3 = Color3.new(1, 1, 1)
removeButton.Parent = catalogFrame
removeButton.MouseButton1Click:Connect(function()
	clearSelection()
	removeMode = true
end)

toggleButton.MouseButton1Click:Connect(function()
	catalogFrame.Visible = not catalogFrame.Visible
	if not catalogFrame.Visible then
		clearSelection()
	end
end)

local function findOwnShip()
	return Workspace:FindFirstChild(player.Name .. "_Ship")
end

-- Walkable deck plates across every built tier. Only folders named "Deck" count, which is
-- what keeps hull, masts and the ghosted next-tier preview from being placeable surfaces.
local function deckParts()
	local ship = findOwnShip()
	if not ship then
		return {}
	end
	local parts = {}
	for _, tierFolder in ship:GetChildren() do
		local deck = tierFolder:IsA("Folder") and tierFolder:FindFirstChild("Deck")
		if deck then
			for _, plate in deck:GetChildren() do
				table.insert(parts, plate)
			end
		end
	end
	return parts
end

-- GetMouseLocation() excludes the top-bar GUI inset, so add it back before converting to a viewport ray.
local function mouseRay()
	local mouseLocation = UserInputService:GetMouseLocation()
	local inset = GuiService:GetGuiInset()
	return camera:ViewportPointToRay(mouseLocation.X + inset.X, mouseLocation.Y + inset.Y)
end

local function raycastInclude(instances)
	local unitRay = mouseRay()
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Include
	params.FilterDescendantsInstances = instances
	return Workspace:Raycast(unitRay.Origin, unitRay.Direction * 500, params)
end

local function raycastFloor()
	local parts = deckParts()
	if #parts == 0 then
		return nil
	end
	return raycastInclude(parts)
end

local function raycastPlacedItem()
	local ship = findOwnShip()
	local decor = ship and ship:FindFirstChild("Decor")
	if not decor then
		return nil
	end
	local result = raycastInclude(decor:GetChildren())
	if result and result.Instance:GetAttribute("PlacementIndex") then
		return result.Instance
	end
	return nil
end

local function updateGhost()
	if not selectedItem or not ghostPart then
		return
	end
	local result = raycastFloor()
	if result then
		-- result.Position is the deck's top surface, which is the ship-local origin plane --
		-- the same plane the server seats items on, so preview and result agree.
		local position = result.Position + Vector3.new(0, selectedItem.size.Y / 2, 0)
		ghostPart.CFrame = CFrame.new(position) * CFrame.Angles(0, math.rad(rotation), 0)
	end
end

UserInputService.InputChanged:Connect(function(input)
	if input.UserInputType == Enum.UserInputType.MouseMovement then
		updateGhost()
	end
end)

UserInputService.InputBegan:Connect(function(input, processed)
	if processed then
		return
	end

	if selectedItem and input.KeyCode == Enum.KeyCode.R then
		rotation = (rotation + 90) % 360
		updateGhost()
		return
	end

	if input.UserInputType ~= Enum.UserInputType.MouseButton1 then
		return
	end

	if selectedItem then
		local result = raycastFloor()
		if result then
			placeEvent:FireServer(selectedItem.id, result.Position.X, result.Position.Z, rotation)
		end
	elseif removeMode then
		local target = raycastPlacedItem()
		if target then
			removeEvent:FireServer(target)
		end
	end
end)

return true
