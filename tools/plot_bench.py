#!/usr/bin/env python3
"""
CPI per benchmark kernel, and where the lost cycles go.

usage: plot_bench.py trace.csv bench.log out.png

Per-kernel numbers come from the hardware counters printed by the program.
The loss breakdown counts stall and flush cycles in the pipeline trace of the
whole run (including the UART printing code).
"""
import csv
import re
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt

trace, log, out = sys.argv[1:4]

names, cpis = [], []
for line in open(log, errors="replace"):
    m = re.match(r"(\S.*?)\s{2,}[0-9a-f]{8}\s+(\d+)\s+(\d+)\s+[\d.]+\s*$", line)
    if m:
        names.append(m.group(1).strip())
        cpis.append(int(m.group(2)) / int(m.group(3)))

cycles = retired = stalls = flushes = 0
for r in csv.DictReader(open(trace)):
    cycles += 1
    retired += r["wb_valid"] == "1"
    stalls += r["stall"] == "1"
    flushes += r["flush"] == "1"
other = cycles - retired - stalls - flushes

fig, (a, b) = plt.subplots(1, 2, figsize=(13, 4.6), gridspec_kw={"width_ratios": [1.5, 1]})
bars = a.barh(names, cpis, color="#4C72B0")
a.axvline(1.0, color="black", ls="--", lw=1)
a.text(1.0, -0.72, "ideal = 1.0", ha="center", fontsize=9)
for bar, v in zip(bars, cpis):
    a.text(v + 0.01, bar.get_y() + bar.get_height() / 2, f"{v:.2f}", va="center")
a.invert_yaxis()
a.set_xlim(0, max(cpis) * 1.15)
a.set_xlabel("cycles per instruction (lower is better)")
a.set_title("CPI per kernel (hardware counters)", loc="left", fontweight="bold")

parts = [("useful", retired, "#55A868"), ("load-use stalls", stalls, "#C44E52"),
         ("taken branch / jump", flushes, "#DD8452")]
labels = [p[0] for p in parts]
pct = [100 * p[1] / cycles for p in parts]
bars = b.bar(labels, pct, color=[p[2] for p in parts])
for bar, v in zip(bars, pct):
    b.text(bar.get_x() + bar.get_width() / 2, v + 1, f"{v:.1f}%", ha="center")
b.set_ylim(0, 100)
b.set_ylabel("share of all clock cycles")
b.tick_params(axis="x", labelsize=8)
b.set_title("Where the cycles go (whole run)", loc="left", fontweight="bold")
for ax in (a, b):
    ax.spines[["top", "right"]].set_visible(False)
fig.tight_layout()
fig.savefig(out, dpi=150)
print(f"cycles={cycles} retired={retired} stalls={stalls} flushes={flushes} other={other}")
