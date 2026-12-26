"""Fail CI on silent Godot errors, hung assertions, or a missing success marker."""
import argparse
import re
import subprocess
import sys
import time

def watch(command, timeout, idle):
    """Keep a hard deadline even if a stuck probe prints repeatedly."""
    with subprocess.Popen(command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT) as child:
        deadline = time.monotonic() + timeout
        last = time.monotonic()
        size = 0
        try:
            while True:
                now = time.monotonic()
                wait = min(2, deadline-now, last+idle-now)
                if wait <= 0:
                    reason = f"no output for {idle}s" if now < deadline else f"exceeded {timeout}s"
                    child.kill()
                    data, _ = child.communicate()
                    print(data.decode(errors="replace"), flush=True)
                    sys.exit(f"Godot replay stopped ({reason})")
                try:
                    data, _ = child.communicate(timeout=wait)
                except subprocess.TimeoutExpired as error:
                    # communicate retains all output between retries.
                    if error.stdout and len(error.stdout) > size:
                        # A failed script can leave SceneTree alive indefinitely.
                        # Include the previous tail in case the marker was split.
                        if error.stdout.find(b"ERROR:", max(0, size - 5)) >= 0:
                            child.kill()
                            data, _ = child.communicate()
                            return subprocess.CompletedProcess(command, child.returncode,
                                                               data.decode(errors="replace"))
                        size = len(error.stdout)
                        last = time.monotonic()
                    continue
                return subprocess.CompletedProcess(command, child.returncode,
                                                   data.decode(errors="replace"))
        finally:
            if child.poll() is None:
                child.kill()


parser = argparse.ArgumentParser()
parser.add_argument("--expect")
parser.add_argument("--timeout", type=int, help="Allow extra time for frame-by-frame recordings")
parser.add_argument("--idle-timeout", type=int, help="Stop a replay that stops producing output")
parser.add_argument("command", nargs=argparse.REMAINDER)
args = parser.parse_args()
started = time.monotonic()
timeout = args.timeout or (150 if args.expect else 240)
try:
    if args.idle_timeout or "--script" in args.command:
        result = watch(args.command, timeout, args.idle_timeout or timeout)
    else:
        result = subprocess.run(args.command, stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                                text=True, timeout=timeout)
except subprocess.TimeoutExpired as error:
    # An assertion can leave SceneTree running. Keep the failing probe and backtrace.
    if error.stdout:
        print(error.stdout.decode(errors="replace"), flush=True)
    sys.exit(str(error))
print(result.stdout, flush=True)
if "--script" in args.command:
    script = args.command[args.command.index("--script") + 1]
    print(f"Duration {time.monotonic() - started:.2f}s | {script}", flush=True)
if result.returncode or re.search(r"(?:SCRIPT |SHADER )?ERROR:", result.stdout):
    sys.exit("Godot command failed")
if args.expect and args.expect not in result.stdout:
    sys.exit(f"Missing success marker: {args.expect}")
