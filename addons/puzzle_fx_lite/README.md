# Puzzle FX Lite for Godot 4

Free taster of the [Puzzle FX Pack](https://mariosaba9.itch.io/puzzle-fx-pack-for-godot-4):
sparks, explosions, shockwave, floating score, confetti, screen shake, squash-and-stretch pop and a
"wrong move" wobble for puzzle and casual games. Pure GDScript, no shaders, no image files (every texture
is drawn in code). Works with the Compatibility renderer (Android, iOS, Web, desktop). Godot 4.3+, tested on 4.7.2.

MIT licence: use it in any game, free or commercial.

## Install

1. Copy `addons/puzzle_fx_lite` into your project.
2. Project → Project Settings → Plugins → enable **Puzzle FX Lite**. This adds the `PuzzleFXLite` autoload.
3. Call effects from anywhere:

```gdscript
func _on_tile_matched(tile: Sprite2D) -> void:
	PuzzleFXLite.explode(tile.global_position, tile.modulate, 96.0)
	PuzzleFXLite.score_pop(tile.global_position, 120)
	PuzzleFXLite.shake($Camera2D, 12.0, 0.3)
	tile.queue_free()
```

Open the project and press F5 to try the demo: a small "tap the same colours" board plus one button per effect.

## Effects in Lite

| Call | What it does |
| --- | --- |
| `burst(pos, color, strength)` | Coloured sparks (pooled) |
| `shatter(pos, color, size, dir)` | Broken pieces (pooled) |
| `explode(pos, color, size)` | Sparks + pieces + glow + shockwave |
| `shockwave(pos, color, radius)` | Expanding ring of light |
| `float_text(pos, text, color, font_size)` | Text that pops, rises and fades |
| `score_pop(pos, points)` | "+120", bigger for bigger scores |
| `confetti(rect)` | Level complete |
| `shake(node, strength, duration)` | Shake a Camera2D, Node2D or Control |
| `pop(node, amount, duration)` | Squash and stretch bounce |
| `wobble(node, degrees, duration)` | "Wrong move" wiggle |

Positions are in canvas coordinates: pass `node.global_position` (for a Control: `global_position + size / 2`).

## Settings and accessibility

Project Settings → `puzzle_fx/effects/*` (or set the same properties at run time):

- `reduced`: fewer particles, no flashes, no screen shake. Connect it to a "Reduced effects" switch.
- `particle_scale`: 0.5 for weak phones, 2.0 for more fireworks.
- `max_flashes_per_second`: limit for shockwaves and other flashes (default 3, photosensitivity safety).

## What the full Puzzle FX Pack adds

Beams, lightning, full-screen flash, tile shine and dissolve shaders, pulsing glow, fireworks and
ambient sparkles, combo counter with praise words, coins flying to a HUD counter, animated score
counter and hit stop. See the [Puzzle FX Pack page](https://mariosaba9.itch.io/puzzle-fx-pack-for-godot-4).

## Tests

```
godot --headless --path . -s tools/test_fx.gd
```

By [Hollie Lab](https://unico-game.com/).
