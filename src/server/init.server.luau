local ServerScriptService = game:GetService("ServerScriptService")

-- Order matters at the top: the course builds the checkpoint pads and salvage spawns that
-- almost everything else looks up, and profiles must be loading before any feature reads
-- one. Modules below that require each other directly, so the rest is just registration.
require(ServerScriptService.Server.PlayerProfile)
require(ServerScriptService.Server.Course)
require(ServerScriptService.Server.Checkpoints)
require(ServerScriptService.Server.Salvage)
require(ServerScriptService.Server.Leaderstats)
require(ServerScriptService.Server.Ship)
require(ServerScriptService.Server.RisingWater)
require(ServerScriptService.Server.Weather)
require(ServerScriptService.Server.BadGuy)
require(ServerScriptService.Server.Hideout)

return nil
