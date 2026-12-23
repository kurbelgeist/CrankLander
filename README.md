# CrankLander

A crank-powered lunar landing game for [Playdate](https://play.date). Turn the
crank to rotate your tiny craft, hold A to fire the engine, and bring every
footpad down inside the lights without spending the fuel you need to get there.
Sixteen hand-authored descents in two tours, from the wide calm of First Light to
the last lit shelf on Peary's rim. Every medal threshold is proven reachable by a replayed route.

**[Get it on itch.io →](https://kurbelgeist.itch.io/cranklander)**

## Controls

| Input | Action |
| --- | --- |
| Crank | Rotate the lander — one-to-one, no gearing |
| D-pad Left/Right | Rotate (alternative, 90°/s) |
| A | Fire the engine / confirm |
| B | Retry / go back on menus |

## Building

Requires the [Playdate SDK](https://play.date/dev/) (`pdc` on your PATH).

```sh
python3 build_levels.py
pdc source CrankLander.pdx
open CrankLander.pdx   # launches the Simulator on macOS
```

`generate_cards.py` (Python 3 + Pillow) regenerates the launcher art and the
marketing exports from the illustrations in `art/source/`. Canonical masters
live in `art/`; Playdate-ready copies are written to `source/images/`.

## Tests

```sh
python3 tests/test_levels.py
python3 tests/test_artwork.py
lua tests/test_physics.lua
lua tests/test_campaign_playability.lua
```

`test_campaign_playability.lua` flies every mission through the production
collision model with binary thrust and rate-limited rotation, so a level that
cannot be landed fails the build. The generated `source/levels.lua` must not be
edited by hand.

## Design notes

- **Levels are authored, not generated.** They live as plain-text terrain
  profiles in `levels/*.txt` and are compiled by `build_levels.py`, which
  rejects any level whose pad is not an exact horizontal terrain segment, whose
  terrain does not span the full 400px, or whose difficulty metrics regress
  against the mission before it.
- **Physics is deterministic and fixed-step** (`source/physics.lua`): two
  substeps per frame, swept segment-crossing collision against eight points on
  the hull, and a speed ceiling that exists purely to prevent tunneling. The
  same file is loaded unmodified by the stock-Lua tests.
- **The safe envelope is visible, not hidden.** Horizontal speed, vertical
  speed and attitude sit in the telemetry strip all flight, each with an
  over-limit marker, so a crash is always something you could see coming.

## Credits

An original game by Kai Kunze, made as an homage to the long lineage of lunar
landing games — from Jim Storer's 1969 mainframe simulation to Atari's vector
arcade cabinet *Lunar Lander* (Atari, 1979). Where the cabinet gave you a
throttle lever, the crank gives you continuous one-to-one control of which way
the ship is pointing. All code, levels, sound and artwork are original.

## License

[MIT](LICENSE)
