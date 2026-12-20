# Groan Tubes for Garmin watches

A Connect IQ watch app: your forearm is the groan tube. Raise your hand and the weight
slides toward your elbow with a rising groan; lower it and it slides back with a sagging
one. Each end lands with a knock on your wrist.

> **Status:** compiles with `monkeyc` at the strictest type check (`-l 3`) and runs in the
> Connect IQ simulator on the Venu 4 (41 and 45 mm): the screen, sound switching, the buzz
> toggle, the groan count and its saving, tone planning and end-cap thunks all work there
> with simulated sensor data. The other watches in `manifest.xml` haven't been built yet
> (their device files aren't downloaded), and nothing has run on a real watch. See
> [Check on a real watch](#check-on-a-real-watch).

## Controls

| Button | What it does |
| --- | --- |
| START (or tap) | Next sound: Groan, Big tube, Moo |
| MENU (hold UP), or hold a finger on the screen | Buzz on/off: vibrate along with the groan |
| BACK | Exit (saves the groan count) |

## How it sounds

Watches can't synthesize audio the way the web app does. They can only play a list of
tones through a beeper or speaker. So when the weight starts to slide, the app works out
the rest of the slide (assuming your arm holds still) and plays it as a pitch glide. It
plans again whenever the weight turns around, the tilt changes or the plan runs out. A
pure tone has no timbre to sweep, so the pitch glide is bigger than in the web app.

- Tones follow the watch's own setting (Settings > System > Sound and Vibe, or Alert
  Tones). With tones off, or on a watch with no speaker or beeper (vivoactive, Venu 2),
  the app buzzes the groan on your wrist instead.
- Watches with a speaker (Venu 2 Plus, Venu 3, Venu 4) sound better than ones with a piezo
  beeper (Forerunner, fēnix, Instinct), which are quiet at low pitches.

## Build and run

1. Install [Visual Studio Code](https://code.visualstudio.com/) and the
   [Monkey C extension](https://marketplace.visualstudio.com/items?itemName=garmin.monkey-c).
2. Install the [Connect IQ SDK](https://developer.garmin.com/connect-iq/sdk/) with its SDK
   Manager, and download the devices you want in it.
3. In VS Code, run **Monkey C: Generate a Developer Key** (once), then **Monkey C:
   Verify Installation**.
4. Open the `garmin/` folder and press F5 to run it in the simulator.
5. To put it on a watch, run **Monkey C: Build for Device**, plug the watch in over USB
   and copy the `.prg` file into its `GARMIN/APPS` folder. It shows up in the watch's app
   list.

From a terminal, with the SDK's `bin` on your `PATH`:

```sh
cd garmin
monkeyc -f monkey.jungle -d venu445mm -o bin/GroanTubes.prg -y /path/to/developer_key.der -l 3
monkeydo bin/GroanTubes.prg venu445mm   # runs it in the simulator (start the simulator first)
```

In the simulator, Simulation > Activity Data and its play button feed the app accelerometer
readings. They aren't a real wrist, so they only show that the weight, the groan count and
the tone planning work. On touch watches, click for a tap and hold the mouse button for a
long press.

The watches it builds for are listed in `manifest.xml` (any with Connect IQ 3.1 or later
can run it). Add yours with **Monkey C: Edit Products**.

## Files

| Path | What's there |
| --- | --- |
| `source/Slider.mc` | The sliding weight, ported from `src/physics.ts`. Keep them in step |
| `source/GroanTube.mc` | Accelerometer, main loop, tone planning, vibration, groan count |
| `source/GroanTubeView.mc` | The screen (tube across the face) and the buttons |
| `source/GroanTubesApp.mc` | App entry point |
| `manifest.xml` | App id, supported watches, permissions |

## Check on a real watch

These couldn't be tried without a watch. Check them the first time it runs:

- **Which way is down.** Point your hand at the floor: the weight should slide to the
  hand end of the tube (3 o'clock on the left wrist). The sign comes from Garmin's
  AccelMag sample, not a measurement. If it goes the other way, flip `GRAVITY_SIGN` in
  `source/GroanTube.mc`.
- **Accelerometer rate.** The app polls `Sensor.getInfo().accel` every 50 ms. If the
  weight moves in jerks about once a second, that watch updates it too slowly.
- **Replanned groans.** A new `Attention.playTone` call should cut off the one that's
  playing. If groans stack up or keep going after the weight stops, that's not the case.
- **Pitches.** Tune `pitch` and `glide` per sound in `GroanTube.initialize()` by ear.
