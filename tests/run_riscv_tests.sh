#!/usr/bin/env bash
# Run the official RISC-V compliance-style ISA tests (riscv-tests, rv32ui) on the Pulsar SoC.
# Skipped: fence_i (needs writable instruction memory) and ma_data (misaligned access, optional).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UP="$ROOT/tests/upstream"
OUT="$ROOT/build/riscv-tests"
CC="${CROSS:-riscv64-unknown-elf-}gcc"
mkdir -p "$OUT"
REV=d11abcf43810c3f3abcb3e033d4b7de165cd07e7     # pinned so results are reproducible
if [ ! -d "$UP/isa" ]; then
    git init -q "$UP"
    git -C "$UP" fetch -q --depth 1 https://github.com/riscv-software-src/riscv-tests.git "$REV"
    git -C "$UP" checkout -q FETCH_HEAD
fi

iverilog -g2012 -o "$OUT/tb.vvp" "$ROOT/sim/tb_soc.v" "$ROOT"/rtl/pulsar_soc.v "$ROOT"/rtl/pulsar_core.v "$ROOT"/rtl/uart_tx.v

pass=0; fail=0; failed=""
printf "%-10s %-6s %s\n" TEST RESULT CYCLES > "$OUT/summary.txt"
for src in "$UP"/isa/rv32ui/*.S; do
    t=$(basename "$src" .S)
    case "$t" in fence_i|ma_data) continue ;; esac
    "$CC" -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -static \
        -I"$ROOT/tests/env" -I"$UP/isa/macros/scalar" \
        -T "$ROOT/sw/common/link.ld" "$src" -o "$OUT/$t.elf"
    python3 "$ROOT/tools/elf2hex.py" "$OUT/$t.elf" "$OUT/$t.imem.hex" "$OUT/$t.dmem.hex"
    res=$(vvp -n "$OUT/tb.vvp" +imem="$OUT/$t.imem.hex" +dmem="$OUT/$t.dmem.hex" +max_cycles=100000 | grep -E "PASS|FAIL|TIMEOUT" | tail -1)
    cyc=$(echo "$res" | sed -n 's/.*cycles=\([0-9]*\).*/\1/p')
    if echo "$res" | grep -q PASS; then
        pass=$((pass+1)); printf "%-10s %-6s %s\n" "$t" PASS "$cyc" | tee -a "$OUT/summary.txt"
    else
        fail=$((fail+1)); failed="$failed $t"; printf "%-10s %-6s %s\n" "$t" FAIL "$res" | tee -a "$OUT/summary.txt"
    fi
done
echo "rv32ui: $pass passed, $fail failed$failed" | tee -a "$OUT/summary.txt"
[ "$fail" -eq 0 ]
