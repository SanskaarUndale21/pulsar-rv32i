#!/usr/bin/env python3
"""Split an ELF into imem.hex / dmem.hex word images for $readmemh (16 KB each)."""
import struct
import subprocess
import sys

elf, imem_out, dmem_out = sys.argv[1:4]
OBJCOPY = "riscv64-unknown-elf-objcopy"
WORDS = 4096


def dump(sections, base, path):
    import os
    import tempfile
    with tempfile.TemporaryDirectory() as td:
        binf = os.path.join(td, "out.bin")
        args = [OBJCOPY, "-O", "binary"]
        for s in sections:
            args += ["-j", s]
        subprocess.run(args + [elf, binf], check=True)
        data = open(binf, "rb").read()
    # objcopy -O binary starts at the lowest selected section address; find it
    out = subprocess.run(["riscv64-unknown-elf-objdump", "-h", elf], capture_output=True, text=True).stdout
    starts = []
    for line in out.splitlines():
        p = line.split()
        if len(p) >= 4 and p[1] in sections and int(p[2], 16) > 0:
            starts.append(int(p[3], 16))
    start = min(starts) if starts else base
    data = b"\0" * (start - base) + data
    data += b"\0" * (-len(data) % 4)
    words = [struct.unpack("<I", data[i:i + 4])[0] for i in range(0, len(data), 4)]
    if len(words) > WORDS:
        sys.exit(f"{path}: image too large ({len(words)} words)")
    words += [0] * (WORDS - len(words))
    with open(path, "w") as f:
        f.write("\n".join(f"{w:08x}" for w in words) + "\n")
    if path.endswith("dmem.hex"):                   # byte-lane images for FPGA synthesis
        for lane in range(4):
            with open(path[:-4] + f"_b{lane}.hex", "w") as f:
                f.write("\n".join(f"{(w >> (8 * lane)) & 0xFF:02x}" for w in words) + "\n")


dump([".text"], 0x0, imem_out)
dump([".rodata", ".data"], 0x10000, dmem_out)
