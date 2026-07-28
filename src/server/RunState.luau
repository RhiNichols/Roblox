-- Whether a player is currently out on the wreck, as opposed to at home on their ship.
--
-- Pure bookkeeping: no Roblox API, no requires, no side effects. It exists because several
-- systems need to know "is this player in danger right now" and the answer must not be
-- inferred from position. Once ships sit on the ocean at deck height rather than in a room
-- at Y=300, a height check cannot tell a player standing safely on their own deck from one
-- sinking in the hold.

local RunState = {}

local runs = {} -- [player] = { startedAt, reason }

-- Default is TRUE while traversal still starts everyone at the wreck. Step 4 inverts this,
-- once players spawn on their ship and dive deliberately. Getting this backwards is silent
-- and severe in both directions: default false and nobody ever drowns, so the water cycle
-- quietly becomes scenery; default true after the inversion and players drown on their own
-- deck while decorating.
local DEFAULT_IN_WRECK = true

function RunState.Begin(player)
	runs[player] = { startedAt = os.clock() }
end

function RunState.End(player, reason)
	local run = runs[player]
	runs[player] = nil
	return run and { startedAt = run.startedAt, reason = reason } or nil
end

function RunState.IsInWreck(player)
	if runs[player] then
		return true
	end
	return DEFAULT_IN_WRECK
end

function RunState.Elapsed(player)
	local run = runs[player]
	return run and (os.clock() - run.startedAt) or 0
end

function RunState.Release(player)
	runs[player] = nil
end

return RunState
