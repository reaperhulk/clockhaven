#!/usr/bin/env bash
set -euo pipefail
# Official Godot 4.6.3 release assets. Cache archives only and verify on every run.
base=https://github.com/godotengine/godot-builds/releases/download/4.6.3-stable
cache="${RUNNER_TEMP:?}/godot-downloads"
templates="$HOME/.local/share/godot/export_templates/4.6.3.stable"
mkdir -p "$cache"
cd "$cache"
fetch() {
    if [[ ! -f $1 ]]; then
        curl -fLsS --retry 4 --retry-all-errors "$base/Godot_v4.6.3-stable_$1" -o "$1"
    fi
    echo "$2  $1" | sha256sum -c -
}
fetch linux.x86_64.zip d0bc2113065e481c9c2c2b2c37daa4e8be3fe9e27f0ab9ab0b6096e9a37907f3
unzip -oq linux.x86_64.zip -d "$RUNNER_TEMP"
mv "$RUNNER_TEMP/Godot_v4.6.3-stable_linux.x86_64" "$RUNNER_TEMP/godot"
chmod +x "$RUNNER_TEMP/godot"
echo "$RUNNER_TEMP" >> "$GITHUB_PATH"
if [[ ${1:-} == --editor-only ]]; then exit 0; fi
mkdir -p "$templates"
fetch export_templates.tpz 3fbe2c0e2dec9d537ab9ec97bcf8da91dcf23357fc51f67092dd068d839290a8
unzip -ojq export_templates.tpz templates/{macos.zip,linux_release.x86_64} -d "$templates"
