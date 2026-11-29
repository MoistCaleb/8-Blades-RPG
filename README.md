# 8 Blades

Mobile 2D RPG built in Godot 4.4 (`game/`). Every push to `main` exports a web build to GitHub Pages, playable in Safari on iPhone (Share → Add to Home Screen for full screen).

## Battle prototype
- **Your turn:** tap when the shrinking ring meets the circle (Perfect / Good / Miss). Up to 4 hits; the 4th is heavy.
- **Switch blades** by tapping the blade bar between hits (+20% on a switched hit).
- **Break:** hits with a blade the enemy is weak to chip its shield (Perfect = 2). At 0 the enemy is stunned and takes x2 damage for two of your turns.
- **Blade throw:** swipe UP on the ring instead of tapping. +30% damage, chips 1 shield, and the blade sticks in the enemy (unusable). Swipe on a later ring to rip it back out for another +30% pierce hit.
- **Enemy turn:** tap when **!** appears to dodge; tap instantly (first 0.1s) to **Parry** for counter damage. Tapping early locks you out.
  - **Feint:** a fake lunge with no **!**. Don't bite.
  - **Flurry:** 3 fast strikes, dodge each.
  - **Unblockable:** red aura, hits hard. Swipe sideways when it strikes; taps do nothing.
