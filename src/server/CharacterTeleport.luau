-- Teleport a character without carrying its momentum along.
--
-- PivotTo moves a character but leaves its assembly velocity untouched, so a player
-- teleported mid-sprint arrives at the destination still running at full speed and
-- immediately charges off the edge. That fed a death loop: caught by the ghost -> teleported
-- to a checkpoint -> instantly run off it -> land in the water -> teleported again, with the
-- player unable to steer out of it.
--
-- Every character teleport in the game goes through here.

local CharacterTeleport = {}

function CharacterTeleport.To(character, cframe)
	if not character or not cframe then
		return
	end

	character:PivotTo(cframe)

	local root = character:FindFirstChild("HumanoidRootPart")
	if root then
		root.AssemblyLinearVelocity = Vector3.zero
		root.AssemblyAngularVelocity = Vector3.zero
	end
end

return CharacterTeleport
