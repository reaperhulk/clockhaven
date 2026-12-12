"""Prepare Godot's official universal template for arm64-only export before signing."""
from pathlib import Path
from struct import unpack_from
from zipfile import ZipFile
import sys

ARM64 = 0x0100000C


def arm_slice(data):
    magic, count = unpack_from(">II", data)
    if magic != 0xCAFEBABE:
        raise ValueError("Expected a universal Mach-O file")
    for index in range(count):
        cpu, _, offset, size, _ = unpack_from(">5I", data, 8 + index * 20)
        if cpu == ARM64:
            binary = data[offset:offset + size]
            if unpack_from("<II", binary) == (0xFEEDFACF, ARM64):
                return binary
    raise ValueError("No valid arm64 executable")


if __name__ == "__main__":
    Path("builds").mkdir(exist_ok=True)
    with ZipFile(sys.argv[1]) as source, ZipFile("builds/mac-arm.zip", "w") as out:
        for entry in source.infolist():
            data = source.read(entry)
            if entry.filename.endswith(".universal"):
                data = arm_slice(data)
                entry.filename = entry.filename.removesuffix(".universal") + ".arm64"
            out.writestr(entry, data)
