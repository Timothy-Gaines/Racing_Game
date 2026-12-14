# APEX · Series IV

A single-player circuit racer built in Godot. Drive the turbocharged **Kaisei K34** or the **Solis V10**, tune the chassis, and chase your best lap across three original circuits.

![Two cars racing through Red Mesa](docs/previews/iv-duel.jpg)

## Run the game

Use **Godot 4.6.3 Standard** with a Forward+ capable GPU. Windows x64 is the tested platform. The car models, tracks, audio and shaders are included.

1. [Download Godot](https://godotengine.org/download/archive/4.6.3-stable/) and clone the repository.
2. In the Godot project manager, import [native/project.godot](native/project.godot).
3. Let Godot finish importing the assets, then press **F5**.

Or run these commands with Godot on your PATH.

~~~sh
git clone https://github.com/Timothy-Gaines/Racing_Game.git
cd Racing_Game
godot --headless --path native --import
godot --path native
~~~

## Your first lap

Press **B** for Time Trial, pick **Alpine Ring** in dry daylight, and start with the **Track** setup. Press **L** to see the racing line. Brake hard while the car is straight, ease off as you turn in, then feed in power as you unwind the steering. On lap two, use **G** to see where you gain time against your ghost.

| Circuit | What to try |
| --- | --- |
| Alpine Ring | Link the mountain switchbacks without losing speed over the crest. |
| Shiosai Bay | Fit rain tires and follow the harbor lights through the wet tunnel approach. |
| Red Mesa | Run a six-car race at sunset and watch the replay through the sandstone arch. |

## Keyboard controls

| Keys | Action |
| --- | --- |
| W / S | Accelerate / brake. Hold S at a stop to reverse. |
| A / D | Steer |
| Space | Handbrake |
| Q / E | Downshift / upshift in manual mode |
| T | Open tuning |
| B / J | Events / quick race |
| C / Shift | Cycle cameras / look back |
| L / G / V | Racing line / ghost / telemetry |
| R / F | Restart / recover and invalidate the lap |
| O / F12 | Photo mode / take a picture |
| Esc | Pause and open settings |

## Under the hood

The [vehicle simulation](native/simulation.gd) runs at 120 Hz. Each tire shares its available grip between braking, acceleration and turning. Dry slicks deliberately gain grip with speed. The cars are fictional and tuned for fast, accessible racing.

Change steering lock, tire pressures, suspension, brake bias, gearing and aero in the [garage](native/setup.gd). Compare acceleration and braking runs before taking a setup back on track. Try changing just one setting at a time and checking the effect on sector times.

![Garage tuning screen](docs/previews/iv-tuning.jpg)

## Verify and build

After importing the project, run the handling and regression checks from the repository root.

~~~sh
godot --headless --path native --script res://tests/turn_in.gd
godot --headless --path native --script res://tests/regression.gd
~~~

For a Windows build, install the matching Godot export templates, create a build directory and export the Windows Desktop preset. Keep the executable and its PCK together.

~~~sh
mkdir build
godot --headless --path native --export-release "Windows Desktop" ../build/APEX.exe
~~~

## Other versions

- **Unreal Engine 5.9** · [Compare the Red Mesa renders](Unreal/Compare.html) by opening the HTML file locally after cloning. Drag the divider to inspect the lighting on either car. The [experimental renderer](Unreal/Content/Python/vista.py) receives camera and wheel poses from [Godot](Unreal/bridge.gd) over localhost. The repository includes research scripts and comparison stills. Generated Unreal assets and the engine installation are excluded, so this version requires a separate asset build.
- **Browser prototype** · Run `npm ci` and `npm run dev` from the repository root for the earlier Three.js version. The full game lives in `native/`.

## Credits

See [credits and asset provenance](CREDITS.md) and [third-party license notices](licenses/). The repository contains source and game assets. Local saves, captured sessions, editor caches and compiled distributions stay outside version control.
