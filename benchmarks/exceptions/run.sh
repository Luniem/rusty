#!/usr/bin/env bash
# Builds and runs the exception benchmarks, with and without the hint that marks the exception
# branch as unlikely. Both variants go through the same clang, so they differ only in the hint.
#
#   ./run.sh build    build into $OUT and write the function sizes
#   ./run.sh run      run the binaries in $OUT
#   ./run.sh          both
#
# Environment: PLC (compiler), CLANG (compiles the IR), CC (compiles and links the driver),
# TARGET (target triple for cross builds), OUT (output folder), CPU (core to pin the run to),
# ROUNDS (how often each binary runs; the rounds alternate, and the summary keeps the best values),
# ALIGN (log2 of the function alignment, default 6 for 64 bytes; empty for the compiler default).
set -euo pipefail

here="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PLC="${PLC:-$here/../../target/debug/plc}"
CLANG="${CLANG:-clang}"
CC="${CC:-cc}"
OUT="${OUT:-$here/out}"
CPU="${CPU:-2}"
ROUNDS="${ROUNDS:-5}"
ALIGN="${ALIGN-6}"
align_args=()
[[ -n "$ALIGN" ]] && align_args=(-mllvm "-align-all-functions=$ALIGN")
target_args=()
[[ -n "${TARGET:-}" ]] && target_args=(--target "$TARGET")
clang_target=()
[[ -n "${TARGET:-}" ]] && clang_target=(--target="$TARGET")

build() {
    mkdir -p "$OUT"
    "$PLC" --ir -O default "${target_args[@]}" "$here/bench.st" -o "$OUT/hint.ll"
    sed -E 's/, !prof ![0-9]+//' "$OUT/hint.ll" > "$OUT/nohint.ll"

    for variant in hint nohint; do
        "$CLANG" -O2 "${clang_target[@]}" "${align_args[@]}" -c "$OUT/$variant.ll" -o "$OUT/$variant.o"
        "$CC" -O2 "$here/driver.c" "$OUT/$variant.o" -o "$OUT/bench_$variant"
    done

    # Code size of each function, in bytes
    for variant in hint nohint; do
        echo "== $variant"
        nm --size-sort -S -t d "$OUT/$variant.o" | awk '$3 ~ /[Tt]/ { printf "%-24s %6d\n", $4, $2 }'
    done | tee "$OUT/sizes.txt"
}

run() {
    local pin=()
    command -v taskset > /dev/null && pin=(taskset -c "$CPU")
    for round in $(seq "$ROUNDS"); do
        for variant in hint nohint; do
            "${pin[@]}" "$OUT/bench_$variant" | awk -v variant="$variant" -v round="$round" \
                'NR > 1 { print variant, round, $0 }'
        done
    done > "$OUT/results.txt"
    summarize < "$OUT/results.txt" | tee "$OUT/summary.txt"
}

# Per case: the lowest median and the lowest minimum over all rounds, for both variants
summarize() {
    awk '
        {
            key = $3 " " $4
            if (!(key in order)) { order[key] = ++count; keys[count] = key }
            m = $1 "|" key
            if (!(m in median) || $5 < median[m]) median[m] = $5
            if (!(m in minimum) || $6 < minimum[m]) minimum[m] = $6
        }
        END {
            printf "%-14s %6s %12s %12s %12s %12s\n", "case", "depth", "hint_median", "hint_min", "nohint_median", "nohint_min"
            for (i = 1; i <= count; i++) {
                split(keys[i], k, " ")
                printf "%-14s %6s %12.2f %12.2f %12.2f %12.2f\n", k[1], k[2], median["hint|" keys[i]], minimum["hint|" keys[i]], median["nohint|" keys[i]], minimum["nohint|" keys[i]]
            }
        }'
}

case "${1:-all}" in
    build) build ;;
    run) run ;;
    all) build && run ;;
    *) echo "usage: $0 [build|run|all]" >&2; exit 2 ;;
esac
