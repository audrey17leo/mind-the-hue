# Mind the Hue: paint the UCL Portico with your hands

Two parts run side by side.

- **hand_tracker/**: a small Python program that watches the webcam, finds your hands with MediaPipe and sends them to Godot.
- **godot/**: a Godot 4.4+ project. It opens on the UCL Portico, all grey. Paint it back to colour.

## How to play

Two players, one mage, one webcam. Stand side by side: whoever is on the **left half** of the camera is Player 1, the **right half** is Player 2.

- **The pilot** flies the Paint Mage with WASD (Shift for faster, Space for her flying loop) and turns the view by pinching and dragging.
- **The painter** points at a part of the Portico (a column, the pediment, a wing, a hedge) and pinches. A wash of their colour blooms over that part like wet watercolour. They can only reach parts close to the mage, so the pilot has to fly them there.
- **Each player has their own colours.** Player 1 has sunflower, poppy and sage. Player 2 has sky, violet and teal. Pick one by pinching it in the palette (bottom left) or pressing 1 to 3. Washes are transparent, so colours mix where you layer them: sunflower over sky makes green.
- **Swap roles** with Tab or the Swap button. You have to: a part only wakes up from a pale wash to full colour once you have **both** painted it.
- The paving, steps, lawns, lamps and benches keep their own colour. R clears all the paint.

With no webcam, the mouse works: left click paints, right drag turns the view, Tab swaps who is painting.

## Running it on a UCL cluster PC

1. **Godot**: download the Godot 4 Windows zip from godotengine.org. It runs straight from the folder, so no install or admin is needed. Open `godot/project.godot` and press Play. The first open takes a minute while it imports the models.
2. **Python**: open a terminal in `hand_tracker` and run
   ```
   py -m pip install --user -r requirements.txt
   py hand_tracker.py
   ```
   (`--user` installs without admin rights. If `py` isn't found, try `python`.) The first run downloads MediaPipe's hand model (about 7 MB).
3. **The Accuratus webcam**: plug it in before starting the tracker. If the preview shows the PC's own camera, run `py hand_tracker.py --camera 1`. Slide the privacy cover open.
4. Godot's top-left corner says `webcam hands: 2` when both hands are tracked.

If the cluster blocks Python packages, `py hand_tracker.py --fake` won't help with real hands, but the mouse fallback still lets you test the painting.

## What's in the Godot folder

- `portico.glb`: the Portico model, 28 paintable parts, with your four watercolour sheets embedded
- `textures/`: the flattened, seamless watercolour sheets (stone speckle A and B, sand blocks, green wash, grey wash) and `stone_atlas.png`, 19 painted stones cut from the blocks photo
- `pigeon.glb`: a soft, rounded pigeon painted gouache-style (broad brush strokes, warm light and cool shadow painted in), in the style of the tanuki reference
- `paint_mage.glb`: the Paint Mage, hovering by the steps
- `hand_tracking/`:
  - `hand_tracking.gd` (autoload): reads the webcam hands, with all the feel settings at the top
  - `watercolour_paintable.gd`: makes one mesh paintable
  - `paint_all.gd`: makes every mesh in a model paintable, and sets how big each watercolour sheet appears
  - `hand_painter.gd`: brush size (in metres) and colours
  - `model_rotator.gd`: left hand turns a model, or orbits a camera pivot
  - `brush_cursor.gd`: the on-screen brush
  - `pigeon_idle.gd`: makes a pigeon peck and shuffle round every few seconds
  - `portico_scene.tscn`: the main scene
  - `test_scene.tscn`: a small test building

## The source folder

- `build_portico.py` and `portico.blend`: the Portico, quad, lawns, trees and props
- `flatten_tex.py`: how your watercolour photos were flattened and made seamless
- `pigeon/`: `build_pigeon3.py` builds the soft painted pigeon and bakes its texture. `build_pigeon2.py` is the earlier faceted watercolour one. The older paper pigeon (`build_pigeon.py`, the Higgsfield sheets and atlas) is kept in case you want it back
- `stones/`: the stone atlas and `stone_rects.json`, which tells the builder where each painted stone sits

## Adding your own buildings

Export from Blender as .glb, with UVs unwrapped (Smart UV Project is fine) and the object origins at the bottom of each part. Drop the model into a scene, add a node with `paint_all.gd`, and point its Target at the model. Material names decide which watercolour sheet scale is used. See the list in `paint_all.gd`.

## Tuning the feel

At the top of `hand_tracking.gd`:

- `pinch_on` and `pinch_off` set how closed the pinch must be to paint and to stop.
- `smooth_min_cutoff` and `smooth_beta` control steadiness versus lag.
- `frame_margin` sets how far you reach for the screen edges.
- `rotate_gain` sets camera speed.
- `brush_side` sets which hand paints.

Brush size is on the HandPainter node. Watercolour strength is `stamp_strength` in `watercolour_paintable.gd`.
