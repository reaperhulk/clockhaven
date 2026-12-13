"""Fail CI on silent Godot errors, hung assertions, or a missing success marker."""
import argparse
import re
import subprocess
import sys

parser = argparse.ArgumentParser()
parser.add_argument("--expect")
parser.add_argument("command", nargs=argparse.REMAINDER)
args = parser.parse_args()
try:
    result = subprocess.run(args.command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                            text=True, timeout=240 if not args.expect else 150)
except subprocess.TimeoutExpired as error:
    # An assertion can leave SceneTree running. Keep the failing probe and backtrace.
    if error.stdout:
        print(error.stdout.decode(errors="replace"), flush=True)
    sys.exit(str(error))
print(result.stdout, flush=True)
if result.returncode or re.search(r"(?:SCRIPT |SHADER )?ERROR:", result.stdout):
    sys.exit("Godot command failed")
if args.expect and args.expect not in result.stdout:
    sys.exit(f"Missing success marker: {args.expect}")
