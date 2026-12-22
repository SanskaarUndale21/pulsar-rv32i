#!/usr/bin/env python3
"""
Render a VCD file from simulation as a digital timing diagram (PNG).

usage: plot_wave.py wave.vcd out.png [t_start_ns t_end_ns | trace.csv]

Minimal VCD parser + matplotlib drawing: 1-bit signals as square waves,
buses as labelled hexagon segments, like GTKWave but reproducible in CI.
"""
import csv
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

SIGNALS = [  # (vcd name, label, display format)
    ("clk", "clk", "bit"),
    ("dbg_pc_id", "PC in ID", "hex"),
    ("dbg_pc_ex", "PC in EX", "hex"),
    ("dbg_pc_mem", "PC in MEM", "hex"),
    ("dbg_pc_wb", "PC in WB", "hex"),
    ("dbg_stall", "load-use stall", "bit"),
    ("dbg_flush", "branch flush", "bit"),
    ("dbg_fwd_a", "forward A (2=MEM,1=WB)", "dec"),
    ("dbg_fwd_b", "forward B (2=MEM,1=WB)", "dec"),
    ("alu_y", "ALU result", "hex"),
    ("retire", "retire", "bit"),
]
CMD_NAMES = {0: "", 1: "WR_A", 2: "WR_B", 3: "CFG", 4: "START", 5: "READ", 6: "RST", 7: "MODE"}


def parse_vcd(path):
    ids, changes, t = {}, {}, 0
    scope = []
    scale_ps = 1
    with open(path) as f:
        tokens = f.read().split("\n")
    in_defs = True
    for line in tokens:
        line = line.strip()
        if not line:
            continue
        if in_defs:
            if line.startswith("$timescale"):
                if "ps" in line:
                    scale_ps = 1
                elif "ns" in line:
                    scale_ps = 1000
            if line.startswith("$scope"):
                scope.append(line.split()[2])
            if line.startswith("$upscope"):
                scope.pop()
            if line.startswith("$var"):
                parts = line.split()
                code, name = parts[3], parts[4]
                # keep only the core's signals (and the clock) so names are unique
                if scope and (scope[-1] == "core" or name == "clk") and name not in changes:
                    ids.setdefault(code, name)
                    changes.setdefault(name, [])
            if line.startswith("$enddefinitions"):
                in_defs = False
            continue
        if line[0] == "#":
            t = int(line[1:]) * scale_ps / 1000.0          # ns
        elif line[0] in "01xz":
            code = line[1:]
            if code in ids:
                changes[ids[code]].append((t, line[0]))
        elif line[0] == "b":
            parts = line[1:].split()
            if len(parts) != 2:         # zero-width value (some Icarus versions emit these)
                continue
            val, code = parts
            if code in ids:
                changes[ids[code]].append((t, val))
    return changes


def to_int(v):
    try:
        return int(v, 2)
    except ValueError:
        return None


def draw(changes, out, t0, t1):
    rows = [s for s in SIGNALS if s[0] in changes]
    fig, ax = plt.subplots(figsize=(17, 0.55 * len(rows) + 1.2))
    h = 0.32
    for r, (name, label, fmt) in enumerate(rows):
        y = len(rows) - 1 - r
        ch = changes[name]
        # value at t0
        segs = []
        cur = None
        for t, v in ch:
            if t <= t0:
                cur = v
            else:
                break
        last_t = t0
        for t, v in ch:
            if t <= t0:
                continue
            if t >= t1:
                break
            segs.append((last_t, t, cur))
            last_t, cur = t, v
        segs.append((last_t, t1, cur))
        ax.text(t0 - (t1 - t0) * 0.005, y, label, ha="right", va="center", fontsize=9, family="monospace")
        if fmt == "bit":
            xs, ys = [], []
            for a, b, v in segs:
                lvl = y + (h if v == "1" else -h)
                xs += [a, b]
                ys += [lvl, lvl]
            ax.plot(xs, ys, color="#1f5aa6" if name != "clk" else "#333", lw=1.3,
                    drawstyle="default")
            for (a, _, v), (_, _, v2) in zip(segs, segs[1:]):
                pass
        else:
            for a, b, v in segs:
                iv = to_int(v) if v else None
                if iv is None:
                    continue
                d = min(0.6, (b - a) * 0.2)
                poly_x = [a, a + d, b - d, b, b - d, a + d, a]
                poly_y = [y, y + h, y + h, y, y - h, y - h, y]
                active = iv != 0
                ax.fill(poly_x, poly_y, color="#dceaf7" if active else "#f4f4f4",
                        edgecolor="#1f5aa6" if active else "#aaaaaa", lw=1)
                text = CMD_NAMES.get(iv, str(iv)) if fmt == "cmd" else (f"{iv:x}" if fmt == "hex" else str(iv))
                if active and (b - a) > len(text) * 2.2:
                    ax.text((a + b) / 2, y, text, ha="center", va="center", fontsize=8)
    ax.set_xlim(t0 - (t1 - t0) * 0.09, t1)
    ax.set_ylim(-0.8, len(rows) - 0.3)
    ax.set_yticks([])
    ax.set_xlabel("time (ns)   [50 MHz clock, 20 ns period]")
    for s in ("left", "right", "top"):
        ax.spines[s].set_visible(False)
    ax.grid(axis="x", color="#e8e8e8", lw=0.6)
    ax.set_title("Pulsar RV32I core signals during the benchmark (Icarus Verilog VCD)",
                 loc="left", fontweight="bold")
    fig.tight_layout()
    fig.savefig(out, dpi=150)


def window_from_trace(path):
    """start time (ns) of the first load-use stall that is followed closely by a flush"""
    rows = list(csv.DictReader(open(path)))
    for i, r in enumerate(rows):
        if r["stall"] == "1" and any(x["flush"] == "1" for x in rows[i:i + 8]):
            return int(rows[max(0, i - 4)]["cycle"]) * 20.0
    return 0.0


if __name__ == "__main__":
    ch = parse_vcd(sys.argv[1])
    if len(sys.argv) > 3 and sys.argv[3].endswith(".csv"):
        t0 = window_from_trace(sys.argv[3])
        t1 = t0 + 470
    else:
        t0 = float(sys.argv[3]) if len(sys.argv) > 3 else 0.0
        t1 = float(sys.argv[4]) if len(sys.argv) > 4 else max(t for v in ch.values() for t, _ in v)
    draw(ch, sys.argv[2], t0, t1)
    print("wrote", sys.argv[2])
