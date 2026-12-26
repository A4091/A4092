#!/bin/sh
# Full A4092/A4770 RTL testbench suite (Icarus Verilog).
set -eu
cd "$(dirname "$0")"
out=$(mktemp -d "${TMPDIR:-/tmp}/a4092-sim.XXXXXXXX")
trap 'rm -rf "$out"' EXIT
pass=0
fail=0

run() {
    bench=$1
    shift
    echo "=== $bench $1 ==="
    if iverilog -g2012 -I. -s "$bench" -o "$out/test.vvp" "$@" "$bench.v" &&
       (cd "$out" && timeout 150 vvp -n test.vvp) >"$out/log" 2>&1 &&
       grep -Eq "^($bench|RESULT): PASS([ (]|$)" "$out/log" &&
       ! grep -Eq 'FAIL|VIOLATION|TIMEOUT|FATAL:|ERROR:' "$out/log"; then
        grep -E 'PASS|burst:|skew' "$out/log"
        pass=$((pass + 1))
    else
        if [ -f "$out/log" ]; then cat "$out/log"; fi
        echo "$bench failed or did not report success" >&2
        fail=$((fail + 1))
    fi
    rm -f "$out/log"
}

for module in sidregister buffercontrol parallelrom interrupthandling \
              autoconfig scsiaccess dmamaster dmaarbiter spirom; do
    run "tb_$module" "../$module.v"
done
for variant in A4092c A4770; do
    run tb_a4092_zorro3 "-D$variant" ../*.v
    run tb_a4092_dma "-D$variant" ../*.v
done
run tb_u6_contention ../buffercontrol.v

echo "SUITE TOTAL: $pass passed, $fail failed"
test "$fail" -eq 0
