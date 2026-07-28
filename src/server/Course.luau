-- The eight-stage run across the open hold.
--
-- Platforms are placed by GAP rather than by absolute position: each entry says how far
-- its leading edge sits from the previous platform's trailing edge, and the module walks a
-- cursor along the ship. Hand-placing absolute x values made it far too easy to write an
-- unclearable jump or an accidental overlap, and neither is visible until playtest.
--
-- The budget: base WalkSpeed is 20 and the storm penalty lands on 16, giving 0.51s of
-- airtime and ~8.2 studs of horizontal reach, so a practical edge-to-edge max is ~9.
-- Everything is designed at 55-70% of that:
--
--   trivial 3.0-3.5 | standard 5.0-6.0 | hard 6.5-7.0 | never above 8
--
-- Chase-specific constraints -- this is a chase game first, an obby second:
--   * landing platforms are >= 6 studs deep, because players are looking backwards
--   * no jump needs a stationary run-up; stopping to line up means being caught
--   * no mid-air direction change is ever required
--   * consecutive platforms overlap in z, so lateral shifts never add to the jump distance
--
-- Difficulty ramps as a staircase, not a slope: stages 1-3 near-unfailable, 4-6 moderate,
-- 7-8 hard, with a breather immediately after each spike. Roughly a quarter of players are
-- lost per stage even in forgiving obbies, and the losses concentrate early.

local Workspace = game:GetService("Workspace")

local PLANK = Color3.fromRGB(112, 82, 54)
local PLANK_WORN = Color3.fromRGB(88, 66, 44)
local ROTTEN = Color3.fromRGB(74, 78, 58)
local CHECKPOINT_COLOR = Color3.fromRGB(70, 190, 95)
local FINAL_COLOR = Color3.fromRGB(240, 200, 70)

local THICKNESS = 1
local MAX_SAFE_GAP = 8 -- hard ceiling; anything at or above this is a coin flip at speed 16

local course = Instance.new("Folder")
course.Name = "Course"

local checkpointFolder = Instance.new("Folder")
checkpointFolder.Name = "Checkpoints"

local salvageFolder = Instance.new("Folder")
salvageFolder.Name = "SalvageSpawns"

local cursorX = -8 -- trailing edge of the last placed platform
local checkpointCount = 0
local placements = {} -- kept for the build-time sanity check below

-- gap: studs of empty air before this platform. length/width: its x/z size.
local function place(spec)
	local length = spec.length or 7
	local width = spec.width or 8
	local x = cursorX + spec.gap + length / 2
	local z = spec.z or 0

	local isCheckpoint = spec.checkpoint or spec.final
	local name
	if isCheckpoint then
		checkpointCount += 1
		name = "Checkpoint" .. checkpointCount
	else
		name = spec.name or "Plank"
	end

	local p = Instance.new("Part")
	p.Name = name
	p.Anchored = true
	p.Size = Vector3.new(length, THICKNESS, width)
	p.Position = Vector3.new(x, spec.y, z)
	p.Color = spec.final and FINAL_COLOR or (isCheckpoint and CHECKPOINT_COLOR or spec.color or PLANK)
	p.Material = isCheckpoint and Enum.Material.SmoothPlastic or Enum.Material.WoodPlanks
	p.TopSurface = Enum.SurfaceType.Smooth
	p.BottomSurface = Enum.SurfaceType.Smooth
	p.Parent = isCheckpoint and checkpointFolder or course

	table.insert(placements, { name = name, gap = spec.gap, x = x, y = spec.y, z = z, width = width })
	cursorX = x + length / 2

	if spec.salvage then
		local marker = Instance.new("Part")
		marker.Name = "SalvageSpawn"
		marker.Anchored = true
		marker.CanCollide = false
		marker.CanQuery = false
		marker.Transparency = 1
		marker.Size = Vector3.new(1, 1, 1)
		marker.Position = Vector3.new(x, spec.y + 2.5, z)
		marker.Parent = salvageFolder
	end

	return p
end

-- Stage 1 -- teaching. Trivial gaps, full-width footing. Should be near-unfailable.
place({ checkpoint = true, gap = 0, y = 2, width = 10 })
place({ name = "S1a", gap = 3, y = 2, width = 10 })
place({ name = "S1b", gap = 3, y = 2, width = 10, salvage = true })

-- Stage 2 -- adds height. Steps of 1-2 studs are walked, not jumped, so this teaches
-- vertical change without adding difficulty.
place({ checkpoint = true, gap = 3, y = 2, width = 10 })
place({ name = "S2a", gap = 3.5, y = 3 })
place({ name = "S2b", gap = 3.5, y = 4, salvage = true })

-- Stage 3 -- adds lateral movement. Platforms still overlap in z, so the jump stays a
-- straight-ahead hop rather than a diagonal one. Last of the easy tier.
place({ checkpoint = true, gap = 3.5, y = 4, width = 10 })
place({ name = "S3a", gap = 4, y = 4, z = -3, width = 7 })
place({ name = "S3b", gap = 4, y = 4, z = 3, width = 7, salvage = true })

-- Stage 4 -- first moderate stage: standard gaps, 6-deep landings.
place({ checkpoint = true, gap = 4, y = 4, width = 10 })
place({ name = "S4a", gap = 5, y = 5, width = 6, color = PLANK_WORN })
place({ name = "S4b", gap = 5.5, y = 5, z = -4, width = 6, color = PLANK_WORN, salvage = true })

-- Stage 5 -- rotten planks. The test is beam WIDTH, not gap: 3 studs is tense but stays
-- above the ~2-stud floor where Roblox collision stops being trustworthy. Gaps stay small
-- because narrow footing and long jumps together is where chase platforming turns unfair.
place({ checkpoint = true, gap = 4, y = 5, width = 10 })
place({ name = "S5beam1", gap = 2.5, length = 10, y = 5, width = 3, color = ROTTEN })
place({ name = "S5rest", gap = 2.5, y = 5, width = 6, color = PLANK_WORN, salvage = true })
place({ name = "S5beam2", gap = 2.5, length = 10, y = 5, width = 3, color = ROTTEN })

-- Stage 6 -- breather after the beams, then a climb. Wide, forgiving, deliberately calm.
place({ checkpoint = true, gap = 3, y = 5, width = 10 })
place({ name = "S6a", gap = 4.5, y = 6, width = 8 })
place({ name = "S6b", gap = 4.5, y = 8, width = 8, salvage = true })

-- Stage 7 -- hard tier. The longest gaps in the run, but still a stud under the ceiling.
place({ checkpoint = true, gap = 4, y = 8, width = 10 })
place({ name = "S7a", gap = 6.5, y = 9, z = 3, width = 6, color = PLANK_WORN })
place({ name = "S7b", gap = 7, y = 10, z = -3, width = 6, color = PLANK_WORN, salvage = true })

-- Stage 8 -- the escape point. Reaching this banks the run's salvage.
local escapePad = place({ final = true, gap = 4, length = 10, y = 10, width = 12 })

course.Parent = Workspace
checkpointFolder.Parent = Workspace
salvageFolder.Parent = Workspace

-- Build-time guard: a gap over the ceiling is unclearable and would only show up as an
-- unwinnable stage during playtest.
for _, entry in placements do
	if entry.gap >= MAX_SAFE_GAP then
		warn(
			string.format(
				"Course: '%s' has a %.1f stud gap, at or beyond the %.1f stud ceiling for WalkSpeed 16.",
				entry.name,
				entry.gap,
				MAX_SAFE_GAP
			)
		)
	end
end

local Course = {}
Course.CheckpointCount = checkpointCount
Course.SalvageSpawns = salvageFolder
Course.EscapePad = escapePad
Course.StartX = -8
Course.EndX = cursorX

return Course
