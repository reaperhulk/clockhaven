# Clockhaven

A miniature clockwork kingdom built with Godot 4.6.3. Restore the four landmarks, ring the Great Bell and rewind for a permanent production boost.

## Play

On an Apple silicon Mac, unzip the build and open Clockhaven.app. Development builds are ad hoc signed and have no Apple notarization. If macOS blocks a build you trust, try opening it once, then go to **System Settings → Privacy & Security → Open Anyway**. See [Apple’s instructions](https://support.apple.com/en-us/102445).

On Linux x86-64, unzip and run `./Clockhaven.x86_64`. To play from source, import `project.godot` in Godot and press F5.

- Click the front gear, use the Wind button or press Space. Six winds earn your first Gearmill.
- Buy a highlighted restoration or click its plot marker. Upgrade workshops to increase passive production and winding power.
- Switch to Drive to double passive production and halve each wind. Switch back to Hand whenever you like.
- Press **T** or select **Tour** for a close-up of the gear train and the rising city. The tour reflects your current restorations. Production continues during the flyover. Click or press any key to return.
- Drag to orbit, scroll or pinch to zoom, and press R to recenter.
- Once you have the Great Bell, choose Rewind and confirm to reset brass and buildings. Each rewind adds 0.5 to the permanent multiplier.

The game saves every five seconds and after purchases. It grants up to eight hours of offline earnings. The save is `user://kingdom.cfg`, normally under `~/Library/Application Support/Godot/app_userdata/Clockhaven/` on macOS or `~/.local/share/godot/app_userdata/Clockhaven/` on Linux.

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
```

Look for the PASS line. The checks cover winding, purchase order, automation, persistence, the offline cap, playback and interruption of the tour, and rewind.

## Credits

[Godot Engine](https://godotengine.org/license/) and [third-party notices](https://github.com/godotengine/godot/blob/4.6.3-stable/COPYRIGHT.txt). Liberation Serif is distributed under the [SIL Open Font License](fonts/LICENSE.txt).
