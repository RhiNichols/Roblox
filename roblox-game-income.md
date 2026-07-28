# Roblox Game — Income Research

Solo project, coding experience but new to Roblox Studio/Lua. Goal: real household income after Dec 2025 layoff.

## The honest numbers
- DevEx payout: **$0.0038 per Robux**, $114 minimum cashout (30,000 Robux)
- **85% of developers who publish anything earn under $100/month** — many earn $0
- Median *actual earner* income: **~$1,575/year**
- Top 1,000 devs average $980k/year; top 10 average $38.5M — extreme power-law, most of the money goes to a tiny number of hits
- **Bottom line: treat as a long-shot side hustle for the first 6-12 months, not reliable income.**

## Genre — pick one
- **Obby (obstacle course)** — cheapest/fastest to build, proven monetization via checkpoints/skips/cosmetics. Best for shipping fast. Some solo devs report $20-27k/mo at the high end, but that's the exception.
- **Simulator (grind/upgrade/collect loop)** — most consistently profitable genre on the platform, a bit more scripting, still beginner-reachable.
- **Avoid:** RPGs, FPS, anything needing custom combat/AI — needs a team, burns out solo beginners before shipping.

## Learning path
Since you already code, this should go faster than the "2-4 weeks" a true beginner needs — you're learning Lua syntax + Roblox Studio's tools, not "how to program."
- Roblox's own official Studio tutorials (free)
- Codédex free Lua course
- BloxLord free Lua course

## Shortcut: use the free templates
Roblox Studio ships **official free templates** (obby, tycoon, capture-the-flag, combat) right on the Studio landing page. Legally usable in monetized/commercial games, no attribution required. Start from one, reskin/modify — don't build from a blank canvas.

## What separates winners from the 85% who earn nothing
Not luck — **update cadence + marketing.** Successful small devs ship a minimal version fast, iterate weekly based on player data, and actively promote (YouTube/TikTok clips, Discord communities) instead of publish-and-hope.

## The plan
1. Open Roblox Studio, look at the free **Obby template**
2. Reskin/modify it into something with your own identity — don't build from scratch, don't over-polish before shipping
3. Learn Lua alongside building (resources above)
4. Publish fast, imperfect is fine
5. Commit to **weekly updates + posting gameplay clips** for 2-3 months before judging whether it's working

---

## Top-grossing games right now (for context)
- **Rivals** — FPS, ~$8-15M/mo, weapon skins + battle pass
- **Brookhaven** — RPG/roleplay, converts engaged players to payers
- **Pet Simulator X/99** — item scarcity + gacha crates + trading economy
- **Adopt Me!** — ~$5-10M, pet trading + limited-time eggs

## Successful obbies, specifically
- **Tower of Hell** — 20B+ visits, most popular obby on Roblox. Zero checkpoints, one slip = back to the floor. Tower randomly regenerates each round + hard time limit = tension + replay.
- **Flood Escape 2** — 780M visits. Rising water forces fast decisions across 36+ maps.
- **Obby Squads** — 175M visits. Forces 4-player co-op — social pressure drives retention.
- **Really Easy Obby** — succeeds on the opposite end: zero-frustration, casual, huge relaxed audience.
- **Escape Prison Obby** — narrative wrapper (escaping as an inmate) over standard obby stages — reskin, not new mechanics.

## What actually works (pattern across all of them)
1. One sharp gimmick (not generic platforming)
2. Time pressure or randomization to force replay
3. Skip-stage Robux purchases at checkpoints — proven monetization
4. Cosmetics + VIP pass (small perks, never pay-to-win — tanks reviews)
5. Leaderboards (fastest time / most stages) — competitive replay hook
6. Rebirth systems once players finish — extends sessions
7. Social/co-op forcing (Obby Squads-style) — retention via multiplayer pressure

## 6 concrete obby concepts

1. **"One Slip" Tower** — Tower of Hell's no-checkpoint tension + randomized tower per run + global leaderboard. *Medium complexity* (procedural generation).
2. **Rising Lava Escape** — Flood Escape formula, lava speeds up when anyone on the server dies (shared stakes). *Medium.*
3. **"Escape the [Theme]" Obby** — standard stages, strong narrative wrapper (haunted school / sinking ship / collapsing mine). *Easy — best first project.*
4. **Only One Jump Remix** — fixed jump-height gimmick + rebirth loop unlocking new jump modifiers. *Easy-Medium.*
5. **Co-op Chain Obby** — 2-4 players tethered/alternating, shared fail state. *Medium-Hard* (networking/sync is the hard part).
6. **Chill Obby + Cosmetic Grind** — zero-frustration platforming, heavy cosmetic unlocks + leaderboard. *Easy — low-risk first ship, monetizes on cosmetics + VIP.*

**Recommendation: #3 or #6.** Both Easy complexity — your Lua time goes to checkpoints/skip-purchases/leaderboards, not fighting procedural generation or multiplayer sync.

---

## 🚢 Current concept — Salvage the Wreck (re-weighted 2026-07-28)

**The pivot:** originally this was an escape obby with a hideout bolted on. That was backwards.
The obby part is *not* differentiated — rising water is Flood Escape 2's, the chase is
DOORS/Piggy's, and both are done better by teams with years of content. The unusual thing
was always the hideout. So the emphasis flipped.

- **Core loop:** run the sinking wreck → grab salvage → escape with it → spend salvage
  rebuilding and decorating your *own* ship → repeat for better hauls
- **The obby is the earning minigame**, not the game. ~8 tight stages, ~2.5 min a run.
- **Your ship is the game** — the progression, the status symbol, and the reason to come back
- **Theme:** storm at sea. Rain/fog cut visibility; rising water is the run timer; a ghost
  captain hunts you; lightning flashes reveal his position
- **Failure still pays.** A bad run banks a smaller haul rather than nothing — this is the
  single biggest retention fix available, because dying is never wasted time
- **Monetization:** cosmetic decor + VIP perks only. Never pay-to-win. The build-your-ship
  loop monetizes organically, which is exactly the design philosophy already committed to.

**Why this direction (evidence, 2026-07-28 research):**
- Obby is the **worst-retaining genre on Roblox** — plan for **8–12% D1**, not the 20–40%
  that uncited SEO blogs claim
- Only **~4–5% of players ever finish** an obby, regardless of its length
- Session length **13–24 min** is where both retention *and* revenue peak (InvestGame 2025
  Roblox Benchmark Report) — a 2.5 min run means 5–10 runs per visit, which is the shape we want
- **Escape Running Head** — a chase-escape game with only **12 stages** — has 2.96B visits.
  Stage count is not the lever; per-stage quality is.
- This repo's own earlier research already flagged **simulator/grind-upgrade-collect as the
  most consistently profitable genre**, and listed "Chill Obby + Cosmetic Grind" as a candidate

**Status:** systems built and working — checkpoints, ghost captain chase, storm, rising water,
hideout with DataStore persistence. **The course itself is still placeholder** (4 flat
platforms) and the salvage economy is not built yet. Those are the next two jobs.

## 💡 Backlog ideas (later, not now)
- **Gravity-flip obby** (upside-down platforming) — genuinely fun genre, but hard to execute well. Watched Oliver play one and it didn't hold his attention — likely culprit is camera/control confusion when gravity flips (disorienting camera spins, or controls that feel broken). If built later: keep gravity-flip bursts short (a few seconds), keep controls relative to the player's view, not the world. Needs real physics/camera work — a notch harder than the ship game, so it's a "someday" project, not a first or second ship.
  - **Possible angle to revisit:** rather than (or in addition to) a standalone gravity obby, consider it as a mechanic *within* a chase game — flipping gravity throws off the bad guy's tracking/detection, giving players a tactical reason to use it (evasion tool) rather than just a disorientation gimmick. Could live as a small section/power-up in a future chase obby, or its own game later. Revisit when we get here — not now.

*Researched 2026-07-28.*
