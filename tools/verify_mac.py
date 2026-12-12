"""Check the architecture, packaging, and ad hoc page hashes on Linux."""
import hashlib
import plistlib
import struct
import sys
import zipfile

with zipfile.ZipFile(sys.argv[1]) as bundle:
    root = "Clockhaven.app/Contents/"
    name = root + "MacOS/Clockhaven"
    assert bundle.getinfo(name).external_attr >> 16 & 0o111
    assert bundle.read(root + "Resources/Clockhaven.pck").startswith(b"GDPC")
    info = bundle.read(root + "Info.plist")
    assert plistlib.loads(info)["CFBundleExecutable"] == "Clockhaven"
    resources = bundle.read(root + "_CodeSignature/CodeResources")
    binary = bundle.read(name)

assert struct.unpack_from("<II", binary) == (0xFEEDFACF, 0x0100000C)
offset = 32
for _ in range(struct.unpack_from("<I", binary, 16)[0]):
    cmd, length = struct.unpack_from("<II", binary, offset)
    if cmd == 0x1D:  # LC_CODE_SIGNATURE
        start, size = struct.unpack_from("<II", binary, offset + 8)
        break
    offset += length
else:
    raise ValueError("No code signature")

sig = binary[start:start + size]
assert struct.unpack_from(">I", sig)[0] == 0xFADE0CC0
slot, index = struct.unpack_from(">II", sig, 12)
assert slot == 0
directory = sig[index:]
magic, _, _, flags, hashes, _, _, count, limit = struct.unpack_from(">9I", directory)
assert magic == 0xFADE0C02 and flags & 2 and limit == start
assert directory[36:38] == bytes([32, 2])
page = 1 << directory[39]
assert count == (limit + page - 1) // page
for i in range(count):
    chunk = binary[i*page:min((i+1)*page, limit)]
    assert hashlib.sha256(chunk).digest() == directory[hashes+i*32:hashes+(i+1)*32]
for slot, data in [(1, info), (3, resources)]:
    loc = hashes - slot*32
    assert hashlib.sha256(data).digest() == directory[loc:loc+32]
print("arm64 only, packaged data present, ad hoc signature hashes verified")
