local Catalog = {
	{ id = "Crate", name = "Crate", color = Color3.fromRGB(120, 85, 45), size = Vector3.new(3, 3, 3) },
	{ id = "Barrel", name = "Barrel", color = Color3.fromRGB(90, 60, 30), size = Vector3.new(2, 3, 2) },
	{ id = "Lantern", name = "Lantern", color = Color3.fromRGB(230, 190, 90), size = Vector3.new(1, 2, 1) },
	{ id = "Rug", name = "Rug", color = Color3.fromRGB(160, 40, 40), size = Vector3.new(6, 0.2, 4) },
	{ id = "Chair", name = "Chair", color = Color3.fromRGB(90, 60, 40), size = Vector3.new(2, 3, 2) },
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
