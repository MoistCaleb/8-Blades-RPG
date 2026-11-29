# 8 Blades

Mobile 2D RPG built in Godot 4.4 (`game/`). Every push to `main` exports a web build to GitHub Pages, playable in Safari on iPhone (Share → Add to Home Screen for full screen).

## Battle prototype
- **Training:** first launch starts a 5-step tutorial vs a Training Dummy (can't lose; Skip anytime): tap on the beat, 4-hit chain, blade switch combo, swipe-dodge, parry. Replay via "Training" on the title screen.
- **Overworld & story:** the game opens on the prologue (Java chase → river → homestead → forest clearing) across several maps (`world.gd`). D-pad to walk, A to talk, hold B to run. Maps, scenes, NPCs and dialogue live in `game/story.json`; talking to someone or stepping on a trigger runs a scene that can move characters, show `!` bubbles, and start a battle, then continue afterwards. Text boxes show a face portrait. Drop art into `game/art/` (see its README) to replace placeholders.
- **Rhythm lane + shared ring:** one timing circle around Arthur. Notes slide in along a lane from both sides and touch the circle on their beat; the very next one also gets a closing ring. Round notes = your hits, red diamonds = enemy strikes, hollow orange = feints, outlined big diamonds = unblockable.
- **Your turn:** tap when the ring lands (Perfect / Good / Miss). Rings land on the music's beat (the kick drum), one per beat; the circle thumps on each beat. Rings follow the beat as heard (output latency compensated); "Sync audio" (gear icon in the overworld → Settings; offered once on first launch) has two steps like rhythm games: tap to the kick (sound + touch delay, used for judging) then nudge the picture with Before/After kick buttons until the ring closes on the kick. Up to 4 hits; the 4th is heavy.
- **Switch blades** by tapping the blade bar. A switched hit (+30%) fires an element combo: Firestorm (fire+wind, extra shield chip), Solar Flare (fire+light, heal 6), Radiant Gale (light+wind, +2 combo).
- **Weakness shifts:** each enemy is weak to one element (x2 damage), and it changes after every enemy turn.
- **Blade perks on defense** (the blade held during the enemy turn): Excalibur parries for x2, Kusanagi widens dodge windows, Shamshir's parries burn (5 per turn for 3 turns).
- **Heat:** each hit heats that blade and cools the others; a full heat bar = dull blade (half damage).
- **Break:** hits with a blade the enemy is weak to chip its shield (Perfect = 2). At 0 the enemy is stunned and takes x2 damage for two of your turns.
- **Blade throw:** swipe UP on the ring instead of tapping. +30% damage, chips 1 shield, and the blade sticks in the enemy (unusable). Swipe on a later ring to rip it back out for another +30% pierce hit.
- **Enemy turn:** strikes land on the beat. Their notes slide in only from the side the attack comes from, the enemy winds up toward that side, and the slash sweeps in from it; the arrow points at it. **Swipe toward the attack** as the red ring lands to dodge (wrong way = hit). Or gamble: tap right on the beat to **Parry** for counter damage (an off-beat tap gets you hit). Acting early locks you out of that strike.
  - **Feint:** hollow note that pulls back before the beat; tapping it gets you "Fooled!" on the real strike right after.
  - **Flurry:** 3 strikes on half-beats, zig-zagging directions.
  - **Unblockable:** red aura, hits hard, can't be parried. Swipe toward it.
  - **Pincer:** purple notes from both sides. Tap to block (on the beat = parry); swiping gets you hit.
  - **Delayed:** the note runs ahead, then stalls before landing. Trust the beat.
  - **Ghost:** the note vanishes halfway in. Count it.
  - **Hold:** press on the beat and hold until the blue bar ends (counter-hit).
  - **Parry chain:** parry every real strike in a turn (2+) for a 20-damage counter and the enemy loses its next turn.
- **Foes:** Black Shuck → Twin Fang → Green Knight (mini-boss). Each has its own attack mix. Only bosses and mini-bosses **enrage** below 30% HP: faster, denser attacks.
- **Combo:** each Perfect or Parry adds +1 (miss, early tap or getting hit resets). +5% damage and +3% battle speed per combo, up to x10.
- **Juice:** hit-stop, flashes, sparks, procedural SFX, and a procedural soundtrack whose tempo follows your combo and shifts with the battle (tense pulse on wind-ups, lead arpeggio at x5+ or Break).
