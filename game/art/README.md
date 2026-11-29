# Art drop-in folder

Drop PNGs here and they replace the placeholders automatically (no code changes).
Transparent background, actual size (1x, not scaled up). One shared palette for the whole game.

- `faces/<id>_<face>.png` – dialogue portrait, 48x48. Faces: neutral, happy, angry, sad, shock.
  e.g. `faces/player_happy.png`, `faces/elder_sad.png`, `faces/shuck_angry.png`
- `world/<id>.png` – overworld sheet: 3 columns (stand, step A, step B) x 4 rows (down, left, right, up).
  Frame 16x24 (or 16x32), so the sheet is 48x96. e.g. `world/player.png`

Ids come from `story.json` (`player`, `elder`, `shuck`, ...).
