-- Drowning: the rising water sweeping a player off the wreck.
--
-- Split out of the wreck geometry so it can be gated on RunState. Without that gate, the
-- check iterates every player unconditionally -- fine while everyone is in the hold, fatal
-- once player ships sit on the ocean, because someone standing on their own deck below the
-- waterline would be "drowned" repeatedly while decorating.

local Workspace = game:GetService("Workspace")
local Players = game:GetService("Players")
local RunService = game:GetService("RunService")
local ServerScriptService = game:GetService("ServerScriptService")

local Checkpoints = require(ServerScriptService.Server.Checkpoints)
local Salvage = require(ServerScriptService.Server.Salvage)
local CharacterTeleport = require(ServerScriptService.Server.CharacterTeleport)
local RunState = require(ServerScriptService.Server.RunState)

local WATER_RESPAWN_COOLDOWN = 1.5

-- Going under returns you to your last checkpoint. This is a per-frame height comparison
-- rather than a Touched handler because the ocean is an anchored part moved by tween, and
-- Touched fires unreliably for those -- rising water could sweep straight through a player.
local ocean = Workspace:FindFirstChild("Ocean")
if ocean then
	local lastRespawn = {}

	RunService.Heartbeat:Connect(function()
		local surfaceY = ocean.Position.Y + ocean.Size.Y / 2
		local now = os.clock()

		for _, player in Players:GetPlayers() do
			if not RunState.IsInWreck(player) then
				continue
			end

			local character = player.Character
			local root = character and character:FindFirstChild("HumanoidRootPart")
			if root and root.Position.Y < surfaceY then
				if not lastRespawn[player] or now >= lastRespawn[player] then
					lastRespawn[player] = now + WATER_RESPAWN_COOLDOWN

					Salvage.DropOnDrown(player)

					local respawnCFrame = Checkpoints.GetRespawnCFrameAboveWater(player, surfaceY)
					if respawnCFrame then
						CharacterTeleport.To(character, respawnCFrame)
					else
						local humanoid = character:FindFirstChildOfClass("Humanoid")
						if humanoid then
							humanoid.Health = 0 -- nowhere dry left: fall back to a normal respawn
						end
					end
				end
			end
		end
	end)

	Players.PlayerRemoving:Connect(function(player)
		lastRespawn[player] = nil
		RunState.Release(player)
	end)
else
	warn("Drowning: no 'Ocean' part in Workspace — drowning disabled.")
end

return true
