#!/usr/bin/env python3
"""
Draw a classic pipeline diagram from a per-cycle simulation trace.

usage: plot_pipeline.py trace.csv program.dis out.png [--window N]

Each row is one dynamic instruction, each column one clock cycle. Picks a window
that contains both a load-use stall and a taken-branch flush.
"""
import csv
import re
import sys

import matplotlib

matplotlib.use("Agg")
import matplotlib.pyplot as plt
from matplotlib.patches import Rectangle

COLORS = {"IF": "#d9e6f5", "ID": "#b7d3ee", "EX": "#ffd9a8", "MEM": "#c9e8c4", "WB": "#e3d3f0",
          "stall": "#f4a6a6", "flush": "#bbbbbb"}


def load_dis(path):
    asm = {}
    for line in open(path):
        m = re.match(r"\s*([0-9a-f]+):\s+[0-9a-f]{8}\s+(.*)", line)
        if m:
            text = re.sub(r"\s+", " ", m.group(2).split("#")[0].split("<")[0]).strip()
            asm[int(m.group(1), 16)] = text
    return asm


def main():
    trace_path, dis_path, out = sys.argv[1:4]
    window = int(sys.argv[sys.argv.index("--window") + 1]) if "--window" in sys.argv else 22
    rows = list(csv.DictReader(open(trace_path)))
    for r in rows:
        for k in r:
            r[k] = int(r[k]) if r[k].lstrip("-").isdigit() else 0
    asm = load_dis(dis_path)

    # find a window with a stall followed closely by a flush
    start = 0
    for i, r in enumerate(rows):
        if r["stall"] and any(rows[j]["flush"] for j in range(i, min(i + 8, len(rows)))):
            start = max(0, i - 4)
            break
    seg = rows[start:start + window]
    c0 = seg[0]["cycle"]

    # rebuild dynamic instruction instances from ID-stage occupancy
    inst = []
    prev = None
    for r in seg:
        if not r["id_valid"]:
            prev = None
            continue
        if prev is not None and prev["stall"] and prev["id_pc"] == r["id_pc"]:
            inst[-1]["id"].append(r["cycle"])
        else:
            inst.append({"pc": r["id_pc"], "id": [r["cycle"]], "flushed": False})
        if r["flush"]:
            inst[-1]["flushed"] = True
        prev = r

    inst = inst[:14]
    fig, ax = plt.subplots(figsize=(15, 0.48 * len(inst) + 1.6))
    for y, ins in enumerate(inst):
        cells = [(ins["id"][0] - 1, "IF")]
        for k, c in enumerate(ins["id"]):
            cells.append((c, "stall" if k < len(ins["id"]) - 1 else "ID"))
        if ins["flushed"]:
            cells[-1] = (cells[-1][0], "ID")
            cells.append((ins["id"][-1] + 1, "flush"))
        else:
            last = ins["id"][-1]
            cells += [(last + 1, "EX"), (last + 2, "MEM"), (last + 3, "WB")]
        for c, st in cells:
            x = c - c0
            if x < -1 or x > window:
                continue
            ax.add_patch(Rectangle((x, -y - 0.42), 0.96, 0.84, fc=COLORS[st], ec="#555", lw=0.6))
            label = {"stall": "ID\nstall", "flush": "squash"}.get(st, st)
            ax.text(x + 0.48, -y, label, ha="center", va="center", fontsize=7.5,
                    color="#7a1010" if st == "stall" else "black")
        text = asm.get(ins["pc"], "?")
        ax.text(-1.4, -y, f"{ins['pc']:04x}: {text}", ha="right", va="center", fontsize=8.5, family="monospace",
                color="#888" if ins["flushed"] else "black")
    ax.set_xlim(-12.5, window + 0.5)
    ax.set_ylim(-len(inst) + 0.3, 1.2)
    ax.set_xticks([x + 0.48 for x in range(window)])
    ax.set_xticklabels([str(c0 + x) for x in range(window)], fontsize=7)
    ax.set_yticks([])
    ax.set_xlabel("clock cycle")
    for s in ("left", "right", "top"):
        ax.spines[s].set_visible(False)
    ax.set_title("Pulsar RV32I pipeline, captured from simulation of the benchmark program", loc="left",
                 fontweight="bold")
    handles = [Rectangle((0, 0), 1, 1, fc=COLORS[k], ec="#555") for k in ["IF", "ID", "EX", "MEM", "WB", "stall", "flush"]]
    ax.legend(handles, ["fetch", "decode", "execute", "memory", "write-back", "load-use stall",
                        "squashed by taken branch"], ncol=7, loc="upper left", bbox_to_anchor=(0.12, 1.0),
              fontsize=8, frameon=False)
    fig.tight_layout()
    fig.savefig(out, dpi=150)
    print("wrote", out, "cycles", c0, "to", c0 + window)


if __name__ == "__main__":
    main()
