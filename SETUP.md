# Mind the Hue: bring the colour back to London

Two parts run side by side.

- **hand_tracker/**: a small Python program that watches the webcam, finds your hands with MediaPipe and sends them to Godot.
- **godot/**: a Godot 4.4+ project. It opens in Trafalgar Square, in a London that has lost its colour.

## How to play

The whole city starts in lighter, washed-out versions of its colours. Only painting changes that: when you paint something, everything around it floods back to full colour.

Two players, one mage, one webcam. Stand side by side: whoever is on the **left half** of the camera is Player 1, the **right half** is Player 2. Both hands paint at the same time.

- **Fly** with WASD. Shift is faster, Space does a loop.
- **Talk to people.** Somebody runs up shouting for help. Press E when it shows over them, or click or pinch them. Go on with a click, a pinch, E or Space. Then follow them. To change what they say, their name or their colour, edit `godot/dialogue/characters.json`. They're a plain circle for now: give `model` in `dialogue/talker.gd` a scene to swap in a real character.
- **Pinch and drag to paint.** Paint goes down where your hand goes, bleeds outwards and mixes with whatever is next to it. Hold still and it keeps soaking in. Nothing dries up or disappears.
- **It takes both of you.** The Portico is seven big sections: dome, columns, pediment, front wall, two wings and the garden. When about half of a section is covered and both players have put colour on it, the rest fills itself in and the colour floods out. If it's only waiting for one of you, that player's colours bounce.
- **The camera looks down on the world** while you explore. Near the Portico it swings down and turns to face it.
- **Pinch anywhere else and drag** to look around, up and down included.
- **Colours**: Player 1's are bottom left, Player 2's bottom right. Pinch one to pick it.
- **Where to paint**: the stone bowls in Trafalgar Square, Westminster, the City and the South Bank each wake their district. In Bloomsbury it's the Portico itself.

Looking around: two-finger swipe on a trackpad, right drag with a mouse, or the arrow keys. Pinch the trackpad or roll the wheel to zoom. C puts the view back.

**Hand tracking**: press H in the game, or click the little hand in the top right corner. It opens the hand tracker, which sets itself up the first time (a few minutes, needs internet and Python 3.9 to 3.12). The hand turns yellow when the webcam is on and green when it can see your hands.

With no webcam, the mouse works: hold left click and drag to paint. One person can play both sides: click any of the six colours (or press 1 to 6) and the mouse picks up that player's brush. R clears the paint on what you've painted. If it runs slowly, lower the 3D anti-aliasing in Project Settings > Rendering > Anti Aliasing first.

## Running it on a UCL cluster PC

1. **Godot**: download the Godot 4 Windows zip from godotengine.org. It runs straight from the folder, so no install or admin is needed. Open `godot/project.godot` and press Play. The first open takes a minute while it imports the models.
2. **Python**: open a terminal in `hand_tracker` and run
   ```
   py -m pip install --user -r requirements.txt
   py hand_tracker.py
   ```
   (`--user` installs without admin rights. If `py` isn't found, try `python`.) The first run downloads MediaPipe's hand model (about 7 MB).
3. **The Accuratus webcam**: plug it in before starting the tracker. If the preview shows the PC's own camera, run `py hand_tracker.py --camera 1`. Slide the privacy cover open.
4. When both hands are tracked you see two brushes on screen, one per player.

If the cluster blocks Python packages, `py hand_tracker.py --fake` won't help with real hands, but the mouse fallback still lets you test the painting.

## What's in the Godot folder

- `portico.glb`: the Portico model. Its stone, steps, paving and windows are drawn by `hand_tracking/watercolour_paint.gdshader` from the hand-painted stone, and `finish_by_material` in `paint_all.gd` says which part is built of what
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
  - `duet_painter.gd`: the two-player painting. Section names, drying time and palettes are at the top
  - `duet_mode.gd`: what waking a section does to the city
  - `portico_scene.tscn`: the earlier version, just the Portico
  - `test_scene.tscn`: a small test building

- `environment/`: the open world
  - `world.tscn`: the main scene
  - `colour_life.gd` and `life.gdshaderinc`: where colour has come back, and what desaturated looks like
  - `moods.gd`: each district's sky, light, haze and weather
  - `wonders.gd`: the big set pieces, the boathouse in the river, chimney smoke and the fireflies
  - `../hand_tracking/paint_water.gd` and `.gdshader`: the wet paint, running and mixing in a box of cells round each landmark. The edges use the same idea as Ramotion's Aquarelle library: look the paint up slightly to one side, pushed about by two sizes of noise
  - `diorama_camera.gd`: the high view, and the swing down at the Portico
  - `smoke.gdshader`: the boathouse smoke, as wet blots of paint
  - `ground.gdshader`, `water.gdshader`, `paper.gdshader`, `card.gdshader`: how the ground, water, plants and the painted-card boathouse are drawn
  - `env_scatter.gd` and `scatter.json`: every tree, plant and lamp
  - `assets/`: the models. `paint/`: the textures. Most are grown from six hand-painted watercolour squares: snow, summer grass, spring grass, autumn, sand and water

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
