-- The progression spine: what the player is actually working toward.
--
-- Tiers are ADDITIVE. Tier N is tier N-1 plus a new folder, never a swap or a rebuild.
-- That choice buys three things:
--   * upgrading needs no teleport and no re-seating of decor -- a player standing on deck
--     watches the new structure rise around them
--   * deck area only ever grows, so a placement that was valid stays valid forever
--   * the "next tier" preview is the same builder with different materials, so the preview
--     cannot drift out of sync with what actually gets built
--
-- Six tiers are DEFINED but only the first four have geometry. Nobody reaches 2000 salvage
-- in week one -- that is roughly sixty successful runs -- and defining the top rungs now
-- keeps the curve from dead-ending around 1500 with nothing left to buy.
--
-- Tiers alternate between adding deck area and adding pure silhouette, so consecutive
-- purchases feel like different kinds of win rather than the same one twice.

local ShipTiers = {}

ShipTiers.List = {
	{
		index = 1,
		id = "Raft",
		name = "Raft",
		cost = 0,
		blurb = "Barely afloat.",
		-- Deck rectangles in ship-local space: { centreX, centreZ, sizeX, sizeZ }.
		-- The raft is deliberately >= 26x26 so every placement saved under the old 24x24
		-- room (coordinates within +/-11) stays inside a valid deck with no coordinate math.
		deckRects = { { 0, 0, 28, 28 } },
	},
	{
		index = 2,
		id = "PatchedHull",
		name = "Patched Hull",
		cost = 100,
		blurb = "Watertight, at last.",
		deckRects = { { 0, 0, 28, 28 }, { 20, 0, 12, 20 } },
	},
	{
		index = 3,
		id = "MastRigging",
		name = "Mast & Rigging",
		cost = 300,
		blurb = "Something to be seen from a distance.",
		deckRects = { { 0, 0, 28, 28 }, { 20, 0, 12, 20 } }, -- silhouette only, no new deck
	},
	{
		index = 4,
		id = "Cabin",
		name = "Cabin",
		cost = 800,
		blurb = "A dry place to keep things.",
		deckRects = { { 0, 0, 28, 28 }, { 20, 0, 12, 20 }, { -18, 0, 14, 22 } },
	},
	{
		index = 5,
		id = "FullSails",
		name = "Full Sails",
		cost = 2000,
		blurb = "Fast enough to outrun the storm.",
		deckRects = { { 0, 0, 28, 28 }, { 20, 0, 12, 20 }, { -18, 0, 14, 22 } },
		unbuilt = true, -- defined for the curve; geometry comes later
	},
	{
		index = 6,
		id = "GildedGalleon",
		name = "Gilded Galleon",
		cost = 5000,
		blurb = "Absurd. Magnificent.",
		deckRects = { { 0, 0, 28, 28 }, { 20, 0, 12, 20 }, { -18, 0, 14, 22 } },
		unbuilt = true,
	},
}

ShipTiers.Max = #ShipTiers.List

function ShipTiers.Get(index)
	return ShipTiers.List[index]
end

function ShipTiers.Next(index)
	return ShipTiers.List[index + 1]
end

-- True when a ship-local point sits on any deck rectangle up to and including `tierIndex`.
-- Used server-side to validate decor placement; margin keeps items off the very edge.
function ShipTiers.IsOnDeck(tierIndex, localX, localZ, margin)
	margin = margin or 1
	for i = 1, math.min(tierIndex, ShipTiers.Max) do
		for _, rect in ShipTiers.List[i].deckRects do
			local cx, cz, sx, sz = rect[1], rect[2], rect[3], rect[4]
			if
				math.abs(localX - cx) <= sx / 2 - margin
				and math.abs(localZ - cz) <= sz / 2 - margin
			then
				return true
			end
		end
	end
	return false
end

return ShipTiers
