#!/usr/bin/env bash
set -euo pipefail
# Official Godot 4.8 release assets. Cache archives only and verify on every run.
base=https://github.com/godotengine/godot-builds/releases/download/4.8-stable
cache="${RUNNER_TEMP:?}/godot-downloads"
templates="$HOME/.local/share/godot/export_templates/4.8.stable"
mkdir -p "$cache"
cd "$cache"
fetch() {
    if [[ ! -f $1 ]]; then
        curl -fLsS --retry 4 --retry-all-errors "$base/Godot_v4.8-stable_$1" -o "$1"
    fi
    echo "$2  $1" | sha256sum -c -
}
fetch linux.x86_64.zip df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893
unzip -oq linux.x86_64.zip -d "$RUNNER_TEMP"
mv "$RUNNER_TEMP/Godot_v4.8-stable_linux.x86_64" "$RUNNER_TEMP/godot"
chmod +x "$RUNNER_TEMP/godot"
echo "$RUNNER_TEMP" >> "$GITHUB_PATH"
if [[ ${1:-} == --editor-only ]]; then exit 0; fi
mkdir -p "$templates"
fetch export_templates.tpz b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78
unzip -ojq export_templates.tpz templates/{macos.zip,linux_release.x86_64} -d "$templates"
