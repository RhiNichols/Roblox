-- Decor catalogue. `cost` is in salvage, the currency earned by completing runs.
--
-- Pricing is deliberately shallow: a full run banks roughly 30 salvage, so the cheap items
-- are affordable after a single successful escape and the showpieces take a handful of
-- runs. Nothing here is purchasable with Robux and nothing affects gameplay -- the ship is
-- status and self-expression, which is what keeps it from reading as pay-to-win.

local Catalog = {
	{ id = "Crate", name = "Crate", cost = 5, color = Color3.fromRGB(120, 85, 45), size = Vector3.new(3, 3, 3) },
	{ id = "Barrel", name = "Barrel", cost = 8, color = Color3.fromRGB(90, 60, 30), size = Vector3.new(2, 3, 2) },
	{ id = "Rug", name = "Rug", cost = 15, color = Color3.fromRGB(160, 40, 40), size = Vector3.new(6, 0.2, 4) },
	{ id = "Chair", name = "Chair", cost = 20, color = Color3.fromRGB(90, 60, 40), size = Vector3.new(2, 3, 2) },
	{ id = "Lantern", name = "Lantern", cost = 30, color = Color3.fromRGB(230, 190, 90), size = Vector3.new(1, 2, 1) },
	{ id = "Chest", name = "Treasure Chest", cost = 60, color = Color3.fromRGB(190, 150, 60), size = Vector3.new(3, 2, 2) },
	{ id = "Figurehead", name = "Figurehead", cost = 120, color = Color3.fromRGB(210, 200, 175), size = Vector3.new(2, 4, 2) },
}

local byId = {}
for _, item in Catalog do
	byId[item.id] = item
end

local HideoutItems = {}
HideoutItems.All = Catalog

function HideoutItems.Get(id)
	return byId[id]
end

return HideoutItems
