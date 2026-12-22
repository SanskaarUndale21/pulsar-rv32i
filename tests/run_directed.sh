#!/usr/bin/env bash
# Directed pipeline tests: hazards and precise halt.
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/directed"
CC="${CROSS:-riscv64-unknown-elf-}gcc"
RTL="$ROOT/rtl/pulsar_soc.v $ROOT/rtl/pulsar_core.v $ROOT/rtl/uart_tx.v"
mkdir -p "$OUT"
iverilog -g2012 -s tb_soc  -o "$OUT/soc.vvp"  "$ROOT/sim/tb_soc.v"  $RTL
iverilog -g2012 -s tb_halt -o "$OUT/halt.vvp" "$ROOT/sim/tb_halt.v" $RTL
rc=0
for t in hazards halt_precise; do
    "$CC" -march=rv32i -mabi=ilp32 -nostdlib -nostartfiles -static -T "$ROOT/sw/common/link.ld" \
        "$ROOT/tests/directed/$t.S" -o "$OUT/$t.elf"
    python3 "$ROOT/tools/elf2hex.py" "$OUT/$t.elf" "$OUT/$t.imem.hex" "$OUT/$t.dmem.hex"
    tb=soc; [ "$t" = halt_precise ] && tb=halt
    res=$(vvp -n "$OUT/$tb.vvp" +imem="$OUT/$t.imem.hex" +dmem="$OUT/$t.dmem.hex" +max_cycles=10000 | grep -E "PASS|FAIL|TIMEOUT")
    printf "%-14s %s\n" "$t" "$res"
    echo "$res" | grep -q PASS || rc=1
done
exit $rc
