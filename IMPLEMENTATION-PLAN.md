# Hub Conversion — Implementation Plan

*Generated 2026-07-28 from a first-principles design pass (fable) + a 3-agent opus planning
workflow. This is the working plan for the next stretch of build. See `roblox-game-income.md`
for the concept and the evidence behind the salvage-and-rebuild direction.*

**One-line summary:** the player's ship becomes the hub — spawn there, bank there, dive from
there — with structural tiers as the progression spine. 8 steps; steps 0–5 are the pass and
deliver the whole thesis; realistic estimate two calendar weeks.

---

# HUB CONVERSION — SEQUENCED IMPLEMENTATION PLAN

**The short version:** 8 steps. Steps 0–5 are the pass (~6–8 working days, call it 1.5 weeks honestly). Step 6 is a separate week. Step 7 is optional forever. Every step ends with a game you can playtest.

**Biggest scope cut up front:** the two analyses propose ~13 new files and ~25 file changes. This plan uses **6 new files and 2 renames**. Wreck depths, per-player crates, spilled crates, likes, haul feed, daily 2x, storm surge, golden crates, and ProfileService are all cut from this pass. Reasons in §Cut List.

---

## Ordering at a glance

| # | Step | Size | Ships alone? |
|---|---|---|---|
| 0 | Profile versioning + migration + `SalvageState` join fix | 3–4 hrs | yes (invisible) |
| 1 | `Ship`→`Wreck`, extract `Drowning`, add `RunState` | 3–4 hrs | yes (invisible) |
| 2 | Real ship hull on the ocean (replaces the Y=300 room) | 1.5–2 days | **YES — big visual win** |
| 3 | Structural tiers + ghosted next-tier silhouette | 1 day | **YES — fixes the economy** |
| 4 | Traversal inversion: dive portal + escape-to-your-deck + spawn routing | 1.5–2 days | **YES — the thesis** |
| 5 | Disconnect auto-bank + failure screens that lead with KEPT | 0.5 day | yes |
| 6 | Ghost state machine (`GhostState` + `BadGuy` rewrite) | 3–4 days | separate week |
| 7 | Optional polish: spilled crates, haul crate-dump | — | skip if tired |

**What genuinely blocks what:**
- 0 blocks 3 (tier must persist) — and isolating it means a data-loss bug shows up with nothing else changing.
- 1 blocks 2 and 4 (`RunState.IsInWreck` is the gate that makes standing on an ocean-level deck safe; `Wreck`/`Drowning` split removes the require cycle that otherwise appears).
- 2 blocks 3 and 4 (nothing to dive from, nothing to upgrade).
- 3 and 4 are independent of each other given 2.
- 6 blocks nothing. It only *feels* urgent. See §Ghost.

---

## Step 0 — Profile versioning + migration + the join-race bug

**Files:** `src/server/PlayerProfile.luau`, `src/server/Salvage.luau`

**Do first, before you write any migration code:** join the game with the *current* build, place 3–4 decor items, bank some salvage, leave. You now have a real v1 profile to test against. (Studio needs Game Settings → Security → Enable Studio Access to API Services.) You cannot test a migration without a pre-migration save.

**Changes:**
1. Add `PlayerProfile.Migrate(raw)` with a version ladder. New v2 shape:
   ```
   version = 2, salvage, placements, tier = 1, firstRunDone, stats {}, daily {}
   ```
   `firstRunDone = (salvage or 0) > 0` — anyone with banked salvage escaped at least once under v1, so they've earned the ship.
2. **Extend the load whitelist at lines 33–43.** This is the single highest-risk line-range in the repo. It builds `profile = { salvage = ..., placements = ... }` by hand; every new field you add to `blankProfile()` but *not* here comes back `nil` for every existing player, and the first `profile.tier + 1` throws.
3. Fix the live `SalvageState` bug: create the state folder in a `Players.PlayerAdded` handler in `Salvage` (after `PlayerProfile.WaitFor`, inside `task.spawn`). Right now `Leaderstats.luau:28` `WaitForChild("SalvageState", 15)` times out for anyone who doesn't touch a crate in 15s, and their leaderboard Salvage stat silently stops updating for the whole session.

**Do NOT:**
- Rename the DataStore. It stays `PlayerProfile_v1`. Version lives *inside* the value. Bumping the store name orphans every existing player.
- Switch `SetAsync` → `UpdateAsync` in this step. See §What Not To Do.
- Put any `Vector3`/`CFrame`/Instance into the profile. `SetAsync` writes the live table by reference and a single non-serializable value fails the *entire* save silently.

**Risk / fastest check:** join with the v1 profile you made. Decor still there, salvage number unchanged. Leave, rejoin, still there. Then check the save round-trips a second time (v2→v2, migration skipped).

**Verifiable at end:** game plays exactly as before. Nothing visible changed. That's the point.

---

## Step 1 — `Ship`→`Wreck`, extract `Drowning`, add `RunState`

**Files:** rename `src/server/Ship.luau` → `Wreck.luau`; new `src/server/Drowning.luau`; new `src/server/RunState.luau`; `init.server.luau`

**Why here:** `Ship.luau` is misnamed — it's the *wreck* — and it also owns a per-frame drown check that iterates *every player unconditionally*. The moment a ship deck sits on the ocean instead of at Y=300, that loop fires for people standing on their own deck. This is a hard blocker for step 2, not polish. Doing the rename now also stops `Ship.luau` colliding with the new hub concept and making the codebase unreadable.

**Changes:**
1. Rename to `Wreck.luau`. Keep geometry (lines 1–114) verbatim. It becomes a leaf with zero requires.
2. Move the Heartbeat drown check (lines 121–157) into `Drowning.luau`, gated: `if not RunState.IsInWreck(player) then continue end`.
3. `RunState.luau` — ~60 lines, **zero Roblox API**, requires nothing:
   ```
   RunState.Begin(player, opts) / Get / IsInWreck / End(player, reason)
   ```
   **Critical:** in this step, `IsInWreck` must return **true by default** for every player, because today everyone *is* in the wreck. Step 4 flips the default. Get this backwards and either nobody drowns (the 150s water cycle silently becomes decoration — you've killed the heartbeat) or everyone does.
4. New `init.server.luau` order:
   `PlayerProfile, Course, RunState, Checkpoints, Salvage, Leaderstats, Wreck, RisingWater, Weather, BadGuy, Hideout, Drowning`

**Protected systems at risk:** the tween-safe height-comparison drown check and its `WATER_RESPAWN_COOLDOWN = 1.5` / `Health = 0` fallback. Move it, don't rewrite it. It is a `Heartbeat` height compare rather than `Touched` for a documented reason (tweened parts fire `Touched` unreliably; rising water swept straight through players).

**Risk / fastest check:** stand in the open hold, let the water rise a full cycle. You should get returned to your last checkpoint, not killed, not ignored. Then check `rojo build` is clean and no file still says `require(...Server.Ship)`.

**Verifiable at end:** identical playtest to step 0.

---

## Step 2 — The ship becomes a real ship (geometry only)

**Files:** new `src/shared/ShipTiers.luau`, new `src/server/ShipBuilder.luau`, new `src/server/PlayerShip.luau`; rename `src/server/Hideout.luau` → `Decor.luau` (geometry deleted); `src/client/HideoutUI.luau`

**Why here:** this is the largest felt improvement per hour spent, and steps 3 and 4 both need `PlayerShip` to exist. Do geometry and traversal as *separate* steps — both are playable, and debugging a new hull while also debugging teleport routing is how a week becomes three.

**Deliberate constraint: keep the existing traversal untouched in this step.** The portal at the escape pad and the return pad still work. You are changing *where the ship is and what it looks like*, nothing else.

**Changes:**
1. `ShipTiers.luau` — pure data. `{ index, id, name, cost, deckRects }`. Costs: 0 / 100 / 300 / 800 / 2000 / 5000.
2. `ShipBuilder.BuildTier(index) -> Folder` — parts in **ship-local space around (0,0,0)**. Walkable parts go in a child folder named `Deck`. Mirror `BadGuyModel.luau`'s style exactly (a local `part(name, size, offset, color)` helper + a flat sequence) — it's already in the codebase, so it'll read familiar.
3. **Tiers are additive folders, not swapped models.** Tier N = tier N−1 *plus* a new folder. Never rebuild, never replace. This is not a coin flip — it buys you: upgrading needs no teleport and no decor re-seating (a player standing on deck watches the mast rise around them), deck area only ever grows so a valid placement stays valid forever, and the ghost silhouette in step 3 is literally the same builder with different materials so it can't drift out of sync.
4. `PlayerShip.luau` — slot allocation, world CFrame, `IsPlaceable(player, localX, localZ)`, `ToLocal`/`ToWorld`, `GetSpawnCFrame`.
5. `Decor.luau` = `Hideout.luau` minus geometry. Keep **verbatim**: `itemInstance`, `placementCFrame`, the spend-before-place ordering, the `PlacementIndex` guard, the full refund on remove, the sibling renumber. Only `withinRoom()` → `PlayerShip.IsPlaceable()`.
6. `HideoutUI.luau`: `raycastFloor()` currently requires a child literally named `Floor`. Replace with `raycastInclude(deckFolder:GetDescendants())`.

**Three numbers that must be exactly right:**

| Thing | Value | Why |
|---|---|---|
| Raft deck rect | **≥ 26×26, centred on ship-local (0,0)** | v1 placements live in a 24×24 room, coords in ±11. A ≥26×26 deck centred at origin makes every saved placement land validly with **zero coordinate math**. Get this wrong and everyone's decor spawns in the sea on first launch. |
| Deck Y | **8** | `RisingWater.WATER_HIGH_Y = 4` is the *surface* Y. 4 studs clearance means ships never flood, and the shared tide visibly laps the hull every 150s. |
| Fleet X | **x < −600** | See risk below. |

**The `x < −600` rule is load-bearing and free.** `BadGuy.pickTarget()` (line 107) chases whoever has the **greatest world X**. The old hideout at x=−500 was accidentally safe because it was the *lowest* X. Put your fleet at x=−700 and it stays accidentally safe — which is exactly what lets you defer the entire ghost rewrite to step 6. Put it at higher X and the ghost will hunt someone mid-decorating on their own deck.

**Also fix here:** slot allocation must use a **free-list**, not `nextSlot += 1`. The current code leaks a slot per join forever; at the 9th join of a server's life the ship sits outside the Ocean plane (2048 wide, centred at 0 ⇒ x ∈ [−1024, 1024]). Harmless today, fatal once ships are the hub.

**Risk / fastest check:**
- **Decor lands in the sea** → check the deck rect is ≥26 and centred. Test with the v1 profile from step 0, not a fresh one.
- **Placement silently stops working, no error** → the client raycast returned nil. `HideoutUI` fails silently by design here; if the ghost item won't move, the raycast is the first suspect.
- **A client can delete your hull** → tier geometry must **never** carry a `PlacementIndex` attribute. That attribute is the only thing stopping `RemoveItem` from destroying structural parts.
- After migration, run every loaded placement through `IsPlaceable` and **`Salvage.Refund` any that fail** rather than deleting silently. Silent deletion of paid-for items is a support nightmare.

**Verifiable at end:** you portal from the escape pad (unchanged) onto a real hull sitting on the water. Your old decor is exactly where you left it. Water laps the hull every 150s and never floods it.

---

## Step 3 — Tiers + the ghosted next-tier silhouette

**Files:** `src/server/PlayerShip.luau`, `src/server/ShipBuilder.luau`, `src/client/HideoutUI.luau`, `default.project.json`

**Why before step 4:** the progression hole is real and urgent — the whole decor catalogue is 258 salvage and a run banks ~30, so it's exhausted in under an hour. And this is the same set of files you had open in step 2. If you run out of energy after this step, you have a strictly better game than today. If you'd done traversal instead, you'd have a beautiful hub with nothing to buy.

**Changes:**
1. `ShipBuilder.BuildGhost(index)` — same internal builders, then Transparency 0.72 / Neon / `CanCollide=false` / `CanQuery=false`, plus a `BuildAnchor` part carrying a BillboardGui and a **ProximityPrompt** (`HoldDuration = 1.2`, `ActionText = "Build (" .. cost .. ")"`).
2. Ghost colour drives off the already-replicated `player.SalvageState.Banked` — green when affordable, dull red when not. Free affordability feedback, no new remote.
3. `PlayerShip.TryUpgrade(player)` — **re-validate cost server-side**. Never trust the prompt.
4. `Salvage.Spend(player, amount, reason)` gains a whitelisted `reason` (`"decor"` / `"tier"`) with an `assert`. This is the cheap structural enforcement of "banked salvage is never touchable by any failure" — every loss path operates on the in-memory `held[player]` table and physically cannot reach the ledger without someone adding a whitelist entry, which is a visible act.

**Scope call — build 4 tiers of geometry, define 6.** Author `Raft / Patched Hull (100) / Mast & Rigging (300) / Cabin (800)` as real geometry now. Define `Full Sails (2000)` and `Gilded Galleon (5000)` in the data table with real costs but build their geometry later. Nobody reaches 2000 salvage in week one — that's ~60 successful runs. Six *definitions* (not four) because 100→5000 across four rungs leaves a dead zone around 1500 where nothing is buyable for many sessions.

Make tiers 3 and 5 add **no deck area** — pure silhouette (masts, sails). Alternating "more space to decorate" with "taller status symbol" makes each purchase feel like a different kind of win.

**Risk / fastest check:** use a ProximityPrompt, not a Touched pad — a build is expensive and irreversible and you cannot afford to trigger it by walking. Test: buy a tier, confirm salvage drops, confirm the ghost re-prices to the *next* tier, leave, rejoin, confirm the tier persisted. Then confirm you can still place and remove decor on the newly-added deck area.

**Verifiable at end:** you stand on your unfinished ship with the next tier glowing around you at a visible price, and buying it makes the ship grow while you're standing on it.

---

## Step 4 — Traversal inversion (the thesis)

**Files:** new `src/server/Transit.luau`; `src/server/Salvage.luau`, `src/server/Checkpoints.luau`, `src/server/BadGuy.luau`, `src/server/Decor.luau`, `default.project.json`

This is the step the whole directive is about. It is also the step with the most ways to silently break.

**Changes:**
1. **Dive portal** on your deck → `RunState.Begin(player)` → `Checkpoints.Reset(player)` → teleport to the wreck start.
2. **Escape pad** handler moves out of `Salvage.luau` (lines 182–197) into `Transit.luau`:
   ```
   hold   = Salvage.GetHold(player)
   report = Salvage.Bank(player)              <-- LEDGER FIRST, ALWAYS
   RunState.End(player, "escaped")
   profile.firstRunDone = true
   CharacterTeleport.To(char, PlayerShip.GetLandingCFrame(player))
   fire the count-up + "+6 ESCAPE" to the client   <-- purely a replay of a fact
   ```
   **The ordering is not stylistic.** If the ceremony banked at its end, a disconnect during the animation eats the whole run — the exact 1-star this is meant to kill.
3. Fix `Salvage.Bank`: it returns 0 when `carrying <= 0`, so the **+6 escape bonus is not paid on an empty-hold escape**. The directive calls the +6 out on the pad. Pay it.
4. **Delete** the hideout portal and the return pad from `Decor.luau`.
5. Spawn/respawn routing, in `Transit.luau`:
   - Keep the existing spawn-then-teleport pattern from `Checkpoints.onCharacterAdded` (lines 144–171). **Do not set `CharacterAutoLoads = false`** — see §What Not To Do.
   - Rewrite that handler to branch on `RunState.IsInWreck`: in-wreck → last checkpoint (existing logic, unchanged); not in wreck → `PlayerShip.GetSpawnCFrame`.
   - First-timers (`not profile.firstRunDone`) get `RunState.Begin` at join, so their session opens **already mid-run at the wreck**. Action before ownership, falling out of the same branch rather than needing a separate code path.
6. **One-line ghost fix** (not the FSM): in `pickTarget`, skip any player where `not RunState.IsInWreck(player)`. Without this, once everyone's on their ship the ghost picks the x=−700 player and walks over to catch them mid-decorating.

**Four traps, all of which fail silently:**

| Trap | Symptom | Fix |
|---|---|---|
| `Checkpoints.onCharacterAdded` yanks anyone with a stored `data.cframe` back to the wreck, after a `task.wait()` | player appears on their deck for one frame, then snaps to the wreck | clear `data.cframe` on bank/escape, **and** branch the handler on `IsInWreck` |
| `data.index` not reset on dive | player returns to the wreck with `index` still at 8; the strict in-order rule at line 47 means **no checkpoint ever registers again** for the rest of the session | `Checkpoints.Reset(player)` on dive |
| Escape pad *is* `Checkpoint8`; `checkpointIndex == totalCheckpoints` closes the run, records Best Time, resets index | Best Time silently stops recording | keep the checkpoint-8 handler; `Transit` adds banking alongside it, doesn't replace it |
| Every new teleport bypassing `CharacterTeleport.To` | the documented death loop returns | route dive, escape-to-deck, and respawn all through `CharacterTeleport.To`, never `PivotTo` |

**Also:** if you raise WalkSpeed anywhere for hub comfort, `Weather` must restore it to **exactly 16** on dive. Every gap in `Course` is budgeted at WalkSpeed 16 with a hard `MAX_SAFE_GAP = 8` ceiling. Raise it and the course becomes unclearable in a way that only shows up during playtest, on one stage, sometimes.

**Fastest check:** dive → grab crates → escape → confirm you land on your own deck with the count-up and the +6, and your banked number went up by hold+6. Then die on your deck and confirm you respawn on your deck, not at the wreck. Then dive again and confirm Checkpoint 1 registers.

**Verifiable at end:** the loop is a loop. Spawn on ship → dive → run → escape → land on deck → build → dive.

---

## Step 5 — Disconnect banking + failure screens

**Files:** `src/server/PlayerProfile.luau`, `src/server/Salvage.luau`, new `src/client/RunFeedback.luau`, `src/client/init.client.luau`

Cheap, high-retention, and it's where the "I crashed and lost everything" 1-star dies.

**The ordering problem IS the feature.** `PlayerProfile.Release` is bound directly to `PlayerRemoving` (line 129) and nils the profile. A *sibling* `PlayerRemoving` handler that banks fires in connect order — i.e. `init.server.luau` require order — and `PlayerProfile` is required first, so it wins and your auto-bank writes into a nil profile. **It fails silently.**

Fix: add a `PlayerProfile.OnBeforeRelease(fn)` hook that runs *inside* `Release`, before the flush. Then `Salvage` registers: if `RunState.IsInWreck`, bank 50% of hold (no escape bonus) and `RunState.End(player, "quit")`. `BindToClose` must run the same path — a server shutdown is indistinguishable from a crash to the player, and shutdowns happen constantly during your own iteration.

**Failure screens:** one remote, `{ kind, kept, lost, banked }`. Client renders `kept` at 48pt, `lost` at 13pt greyed, and — on **every** failure, not just escapes — a persistent line `SALVAGE 340 · SAFE`. That reassurance line is the entire emotional point of the hard rule; if the player can't see it, the rule doesn't exist as far as retention goes.

**Fastest check:** grab crates, then close Studio mid-run. Rejoin. Half your hold should be banked.

**Verifiable at end:** you cannot lose banked salvage by any means, and you can see that fact on every failure screen.

---

## → **This is the natural ship point.** Steps 0–5 deliver the directive's thesis. Play it for a week before touching step 6.

---

## Step 6 — Ghost state machine (a separate week)

**Files:** new `src/server/GhostState.luau`, `src/server/BadGuy.luau`

**Why last:** it blocks nothing. It's the highest tuning cost in the project — you will iterate on the numbers twenty times — and it's the one piece where shipping it half-tuned is *worse* than not shipping it, because flat-but-tuned pressure beats spiky-and-wrong.

**Structure:** `GhostState.luau` has **zero Roblox API**. `Machine:Update(dt, ctx) -> Command`. This matters disproportionately for someone new to Lua: all the tuning lives in a file you can run in a plain interpreter with a fake context table instead of by rejoining a playtest.

Phases: `DORMANT` (stages 1–3, absent, audio only) → `STALK` (perch, 5–10s, can't catch) → `CHASE1` (30–45s hard cap) → `BREAK` (12s flee, retargeting allowed here) → `CHASE2`.

**Keep verbatim:** the `FAR_BAND=90 / NEAR_BAND=35 / 1.15 / 1.00 / 0.95` bands, and especially the mercy floor as an **early return**:
```lua
if distance <= NEAR_BAND then
    return SPEED_NEAR   -- never multiplied by anything, in any phase
end
```
Apply CHASE2 escalation only to the far/mid bands, so it reels you in harder from a distance but the close-range escape window is byte-identical to today's. Also keep verbatim: the per-part `BaseTransparency` fade (lines 60–74 — that code is well-written), the `LightningFlash` highlight hook, `CATCH_RADIUS`, and the catch setback.

**Targeting:** one ghost, one target at a time, retarget only at phase boundaries (`DORMANT` and `BREAK`). At realistic CCU most servers have 1–3 people in the wreck, and with one player this **degenerates exactly into** the per-player FSM the directive describes. You get the correct single-player experience for free. Round-robin with a 90s hunt cooldown, tie-broken by furthest-along. Fire `"HE'S HUNTING YOU"` to the new target, clear it on the old.

**First-timer safety** replaces the deleted tutorial: one boolean, `gentle`, doing exactly two things — `canCatch = false` for the first 20s of CHASE1, and `BREAK → DORMANT` instead of CHASE2. No parallel code path.

**Trap:** a scripted break-off that teleports the ghost will double up with the existing `RESPAWN_SETBACK` (applied as `−X` from the *respawn* position, line 167) and can place him **behind** the player's respawn point. Sequence the break-off through the same setback code rather than adding a parallel reposition.

---

## Step 7 — Optional, skip without guilt

Spilled crates on catch (needs a `Collisions` module so physics crates pass through players — a crate that can shove someone off a 3-stud rotten beam is a rage-quit generator), and the physical crate-dump haul animation. Both are polish on systems that already work correctly. Neither moves D1.

---

## Migration safety — exactly how

1. **Store name never changes.** `PlayerProfile_v1`. Version goes inside the value.
2. **Save a v1 profile before writing any migration code.** You cannot test what you don't have.
3. **Extend the load whitelist (`PlayerProfile.luau:33–43`) for every single new field.** Missing one = `nil` for all existing players = a throw on first read.
4. **Raft deck ≥ 26×26 centred on ship-local (0,0)** so v1 placements (coords in ±11) are all valid with no coordinate math.
5. **Refund, don't delete.** Any placement failing `IsPlaceable` after migration gets `Salvage.Refund`'d, not silently dropped.
6. **Nothing non-serializable in the profile, ever.** One `Vector3` fails the entire `SetAsync` silently.
7. **Migration is rollback-safe by construction:** reverting the code makes the whitelist ignore the new fields. Salvage and placements survive a revert.

---

## Cut list — what gets deleted and when

| Deleted | Step | Confirmed no references |
|---|---|---|
| `src/shared/Hello.luau` | 0 | zero `require`s repo-wide |
| `Ship.luau` (renamed `Wreck.luau`) | 1 | only `init.server.luau` required it |
| `buildRoomGeometry`, `ROOM_SIZE/SPACING/ORIGIN_X/ORIGIN_Y`, `withinRoom` | 2 | all file-local to `Hideout.luau` |
| The four `"Wall"` parts and the `Floor` naming trick | 2 | replaced by include-by-`Deck`-folder in `HideoutUI` |
| `returnPad` + its handler | 4 | file-local; its `Checkpoints`/`Course`/`CharacterTeleport` requires go with it |
| `hideoutPortal` + its handler | 4 | file-local |
| `src/client/Onboarding.luau` | 4 | only `init.client.luau` requires it — **remove that line in the same commit** |
| `Salvage.luau` escape-pad block (182–197) | 4 | moves to `Transit`; nothing else references `Course.EscapePad` in Salvage |
| Dead exports `GetBanked`, `SyncBanked`, `ResetHold` | 4 | zero callers repo-wide (keep `GetHold` — `Transit` needs it) |

`HideoutRemotes` keeps its name. Renaming it means touching `default.project.json` + client + server for zero benefit.

---

## Stopping points

| After step | Is it a coherent shippable game? |
|---|---|
| 0 | Yes — identical game, one live bug fixed |
| 1 | Yes — identical game |
| **2** | **Yes — best value-per-hour stop. Real ship on the water, decor intact.** |
| **3** | **Yes — strongest "half-done" stop. Ship + tiers fixes the economy dead end.** |
| **5** | **Yes — the directive's thesis, fully delivered. Stop here and play it.** |
| 6 | Yes, but only if fully tuned. Half-tuned is worse than not shipping it. |

If you have exactly one work block left after step 2, do step 3, not step 4.

---

## What NOT to do

**Don't set `Players.CharacterAutoLoads = false`.** One analysis recommends it; I disagree for your situation. It kills a real race (ship not built when the character loads), but it makes you own respawn for the entire game forever, and any code path that misses `LoadCharacter()` leaves the player as a bodiless spectator — a total-blocker bug class you'd be introducing while new to Lua. Spawn-then-teleport's worst case is a visible snap. Take the snap. Revisit later if it bothers you.

**Don't switch `SetAsync` → `UpdateAsync` in this pass.** It's only ~6 lines, but the risk isn't size — `UpdateAsync`'s transform function can be retried and must be pure, and getting that subtly wrong is silent data loss on the one system that can destroy player progress. Changing the schema *and* the save mechanism in the same pass doubles the blast radius. Do it as its own isolated change before you turn on monetization, when a rollback becomes a refund request instead of a shrug.

**Don't add ProfileService.** Right long-term answer, wrong week.

**Don't build wreck depths (Cargo Hold, Captain's Quarters).** They also contain a direct contradiction: the directive wants both "server-shared 150s water cycle is the heartbeat" *and* "Cargo Hold: water 120s". There is exactly one `Ocean` part, tweened by one loop, read by two modules. You cannot have both. If you ever do build depths, share the 150s cycle and differ by geometry and crate count only.

**Don't extract a `Crates` module or build per-player crate instances.** Global crates are fine at 0–3 CCU. This is a problem to solve when you have players, and solving it wrong either double-pays or makes the wreck feel dead.

**Don't touch `Course.luau`'s gap values, `MAX_SAFE_GAP`, or the staircase ramp.** Not one number.

**Don't touch `RisingWater`'s `WATER_HIGH_Y = 4` / `RISE_DURATION = 150`.** Additive changes only.

**Don't add a ninth stage.** Eight is enough forever.

**Don't build likes, ship visiting, trading, PvP, or a haul feed.** Likes specifically need a cross-player write path that does not exist — `PlayerProfile.Get`/`MarkDirty` only touch *online* players' in-memory tables, so a visitor liking an offline owner has nowhere to write, and `SetAsync`ing another player's profile from your session will clobber them on next join.

**Don't add monetization.** Not until D1 clears ~10%.

**Don't let tier geometry carry a `PlacementIndex` attribute.** It's the only guard stopping a client from asking the server to delete your hull.

---

## Honest scope note

The directive estimates ~1 week. Steps 0–5 as scoped here is **6–8 working days** for someone new to Roblox/Lua, and step 2's geometry will take longer than you expect because geometry iteration is slow and unskippable. Two calendar weeks is the realistic number. That's fine — steps 2 and 3 are individually shippable, so you're never sitting on broken work.

The odds remain what they are: 85% of Roblox devs earn under $100/month, and this pass improves the game without changing that base rate. What it does change is that you'll have a coherent loop to iterate on weekly, which is the only thing that has ever moved those numbers.
