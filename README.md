# Clockhaven

[![CI](https://github.com/reaperhulk/clockhaven/actions/workflows/ci.yml/badge.svg?branch=main)](https://github.com/reaperhulk/clockhaven/actions/workflows/ci.yml?query=branch%3Amain)

A miniature clockwork kingdom built with Godot 4.6.3. Restore the four landmarks, ring the Great Bell and rewind for a permanent production boost.

## Download a build

Sign in to GitHub, open [CI runs on main](https://github.com/reaperhulk/clockhaven/actions/workflows/ci.yml?query=branch%3Amain), choose a successful run for the commit you want, and scroll to **Artifacts**. Downloads expire after 30 days.

- **Clockhaven-macOS-arm64.zip** contains the Apple silicon app.
- **Clockhaven-Linux-x86_64.zip** contains the standalone Linux executable.
- **macOS-render-results** contains screenshots of both stages, runner information and timings in `render.json`.

CI runs on pushes, pull requests and manual dispatch. The Linux job tests gameplay and mechanics, launches the Linux export under Xvfb and checks the Mac bundle. An Apple silicon runner downloads that same bundle, verifies it with `codesign` and `lipo`, and launches the release executable. The run summary compares median and p95 frame times, draw calls and primitive counts for the starting and fully upgraded kingdoms. Timing changes are informational because hosted runner hardware and contention vary.

## Play

On an Apple silicon Mac, unzip the build and open Clockhaven.app. Development builds are ad hoc signed and have no Apple notarization. If macOS blocks a build you trust, try opening it once, then go to **System Settings → Privacy & Security → Open Anyway**. See [Apple’s instructions](https://support.apple.com/en-us/102445).

On Linux x86-64, unzip and run `./Clockhaven.x86_64`. To play from source, import `project.godot` in Godot and press F5.

- Click the front gear, use the Wind button or press Space. Six winds earn your first Gearmill.
- Buy a highlighted restoration or click its plot marker. Upgrade workshops to increase passive production and winding power.
- Press **G** to inspect the gearbox. Try **Speed** with the first Gearmill and **Torque** under heavy load. Compare the predicted steady rates on the two buttons. RPM, torque and brass per second above them reflect the moving shafts.
- Each wind gives brass and an impulse to the flywheel. Speed halves the immediate winding payout. Look at the signed production change before upgrading. A heavier workshop can make the fast ratio less effective.
- Press **T** or select **Tour** for a close-up of the gear train and the rising city. The tour reflects your current restorations. Production continues during the flyover. Click or press any key to return.
- Drag to orbit, scroll or pinch to zoom, and press R to recenter.
- Once you have the Great Bell, choose Rewind and confirm to reset brass and buildings. Each rewind adds 0.5 to the permanent multiplier.

The game saves every five seconds and after purchases. It grants up to eight hours of offline earnings. The save is `user://kingdom.cfg`, normally under `~/Library/Application Support/Godot/app_userdata/Clockhaven/` on macOS or `~/.local/share/godot/app_userdata/Clockhaven/` on Linux.

## Live frame times

Press **F3** or **P** during play or a tour to toggle the performance overlay. If macOS uses F3 for Mission Control, try **Fn + F3** or **P**.

The overlay updates five times per second using up to 240 completed frame intervals. It shows the latest interval, average FPS, median and p95 frame times, VSync status, draw calls and primitive count. The graph runs from oldest to newest with guides at 8.33 ms (120 Hz) and 16.67 ms (60 Hz). Live measurements include presentation waits. The standalone benchmark requests VSync off. Hiding the overlay stops sampling.

## Sky districts

Sunwheel Foundry rises when the Gearmill reaches level 3 or the Skyport opens. Starwatch rises when the Brassworks reaches level 3 or the Great Bell opens. At Skyport level 3, trading vessels join the outer sky lanes. These are visual milestones. Rewind resets them with the workshops.

## How the gearbox works

A 28-tooth winding wheel drives a 14-tooth pinion. Its shaft carries an interchangeable 18-to-18 or 24-to-12 pair. Both sets use a 0.08-unit module and 1.44-unit shaft spacing. Each external mesh reverses rotation. The rendered driving teeth use sampled involute profiles with a 25° pressure angle and a small clearance.

The model uses ideal gears and a lumped flywheel. The selected output-to-input speed ratio is `r`. Output speed scales by `r` and available torque by `1/r`. The clutch matches shaft speeds when shifting. The Gearmill sets stall torque. Workshops add viscous drag. Reflected drag and inertia both scale with `r²`. The integrator solves the linear torque-speed equation analytically between inputs and pays brass per output revolution, including during offline time. The UI shows torque delivered to the load. Decorative mechanisms take their timing from the simulation. They do not each contribute an independent mechanical load.

## Export from Linux

Install Godot 4.6.3, its matching official export templates, and Python 3.9 or newer. From the repository root run

```sh
python3 tools/mac_template.py "$HOME/.local/share/godot/export_templates/4.6.3.stable/macos.zip"
godot --headless --import
godot --headless --export-release macOS
python3 tools/verify_mac.py builds/Clockhaven.zip
godot --headless --export-release Linux
```

The helper extracts arm64 from the universal template into a separate archive before Godot signs the app. The verifier checks the Mach-O architecture, executable permission, pack header and ad hoc signature hashes. Run the app on a Mac to test native launch and Gatekeeper behavior.

Run the gameplay checks on Linux with a temporary save location

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --headless --script tests/play.gd
godot --headless --script tests/drive.gd
```

Look for the PASS line. The checks cover winding, purchase order, automation, persistence, the offline cap, playback and interruption of the tour, and rewind.

To compare rendering on the same Linux host, run the following with a graphical display. The harness warms up for eight frames, samples 20 more at each stage, and reports median elapsed time, draw calls and primitive count. Set `CAPTURE_DIR` to an existing directory for screenshots. Use the same resolution, renderer and display settings for each run.

```sh
XDG_DATA_HOME="$(mktemp -d)" godot --audio-driver Dummy --script tests/render.gd
```

To reproduce the longer CI benchmark from a downloaded Mac build, run these commands from the folder containing the app. This mode bypasses your save, disables VSync where supported, warms up for 30 frames and samples 120 frames at each stage.

```sh
mkdir -p measurements
CAPTURE_DIR="$PWD/measurements" ./Clockhaven.app/Contents/MacOS/Clockhaven --audio-driver Dummy -- --benchmark
```

## Credits

[Godot Engine](https://godotengine.org/license/) and [third-party notices](https://github.com/godotengine/godot/blob/4.6.3-stable/COPYRIGHT.txt). Liberation Serif is distributed under the [SIL Open Font License](fonts/LICENSE.txt).
