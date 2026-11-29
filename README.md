# 8 Blades

Mobile 2D RPG built in Godot 4.4 (`game/`). Every push to `main` exports a web build to GitHub Pages, playable in Safari on iPhone (Share → Add to Home Screen for full screen).

## Battle prototype
- **Rhythm lane + shared ring:** one timing circle around Arthur. Notes slide in along a lane from both sides and touch the circle on their beat; the very next one also gets a closing ring. Round notes = your hits, red diamonds = enemy strikes, hollow orange = feints, outlined big diamonds = unblockable.
- **Your turn:** tap when the ring lands (Perfect / Good / Miss). Rings land on the music's beat (the kick drum), one per beat; the circle thumps on each beat. Rings follow the beat as heard (output latency compensated); "Sync audio" on the title screen calibrates the offset for your device. Up to 4 hits; the 4th is heavy.
- **Switch blades** by tapping the blade bar between hits (+20% on a switched hit).
- **Break:** hits with a blade the enemy is weak to chip its shield (Perfect = 2). At 0 the enemy is stunned and takes x2 damage for two of your turns.
- **Blade throw:** swipe UP on the ring instead of tapping. +30% damage, chips 1 shield, and the blade sticks in the enemy (unusable). Swipe on a later ring to rip it back out for another +30% pierce hit.
- **Enemy turn:** strikes land on the beat. Their notes slide in only from the side the attack comes from, the enemy winds up toward that side, and the slash sweeps in from it; the arrow points away (your dodge). **Swipe the arrow's way** as the red ring lands to dodge (wrong way = hit). Or gamble: tap right on the beat to **Parry** for counter damage (an off-beat tap gets you hit). Acting early locks you out of that strike.
  - **Feint:** hollow note that pulls back before the beat; tapping it gets you "Fooled!" on the real strike right after.
  - **Flurry:** 3 strikes on half-beats, zig-zagging directions.
  - **Unblockable:** red aura, hits hard, can't be parried. Swipe the arrow's way.
- **Combo:** each Perfect or Parry adds +1 (miss, early tap or getting hit resets). +5% damage and +3% battle speed per combo, up to x10.
- **Juice:** hit-stop, flashes, sparks, procedural SFX, and a procedural soundtrack whose tempo follows your combo and shifts with the battle (tense pulse on wind-ups, lead arpeggio at x5+ or Break).
