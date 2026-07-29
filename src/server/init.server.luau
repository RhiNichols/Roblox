local ServerScriptService = game:GetService("ServerScriptService")

-- Order matters at the top: the course builds the checkpoint pads and salvage spawns that
-- almost everything else looks up, and profiles must be loading before any feature reads
-- one. Drowning goes last because it depends on run state being registered first.
require(ServerScriptService.Server.PlayerProfile)
require(ServerScriptService.Server.Course)
require(ServerScriptService.Server.RunState)
require(ServerScriptService.Server.Checkpoints)
require(ServerScriptService.Server.Salvage)
require(ServerScriptService.Server.Leaderstats)
require(ServerScriptService.Server.Wreck)
require(ServerScriptService.Server.RisingWater)
require(ServerScriptService.Server.Weather)
require(ServerScriptService.Server.BadGuy)
require(ServerScriptService.Server.PlayerShip)
require(ServerScriptService.Server.Transit)
require(ServerScriptService.Server.Decor)
require(ServerScriptService.Server.Drowning)

return nil
