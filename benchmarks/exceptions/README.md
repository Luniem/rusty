# Exception benchmarks

These benchmarks measure the runtime cost of exceptions in generated code. They compare three ways
to report a failure through a chain of calls:

- `plain`: no failure handling, the baseline.
- `throw`: the leaf can `THROW`, so every call is followed by a check of the exception flag.
- `status`: the leaf sets a status code (`VAR_IN_OUT`), and each level checks it by hand.

| Case | What it measures |
|---|---|
| `plain`, `throw`, `status` | The normal path: a chain of `depth` recursive calls that does not fail. |
| `catch_throw`, `catch_status` | The failure path: the leaf fails, and the entry point handles it after `depth` levels. |
| `try_none`, `try_catch`, `try_finally` | The cost to enter a `TRY` statement whose `CATCH` and `FINALLY` clauses do not run. |

The chains recurse, so the optimizer keeps one real call per level. Every case runs in a loop that
the driver calibrates to at least 20 ms; it reports the median and the minimum time per call of 21
samples.

## Hint

The check after a call marks the branch to the exception path as unlikely (`!prof` branch
weights). `run.sh` builds two binaries from the same IR: `hint` keeps the weights, `nohint` removes
them. Both use the same `clang -O2`, so they differ only in the hint. `out/sizes.txt` lists the code
size of each function in both variants.

## Alignment

`run.sh` aligns every ST function to 64 bytes (`ALIGN=6`). Without it, a hot path that happens to
cross a 64-byte boundary can be slower than the same instructions elsewhere. For example,
`try_finally` and `try_none` have the same machine code, but `try_finally` measured about 0.4 ns
slower until the functions were aligned. Set `ALIGN=` (empty) for the default alignment of the
compiler.

## Running

Build the compiler first (`cargo build` in the repository root). Then:

```bash
./run.sh            # build into out/, then run
./run.sh build      # build only
./run.sh run        # run only
```

The run pins the process to one core with `taskset` (`CPU`, default 2) and runs both binaries
`ROUNDS` times (default 5) in turns. `out/results.txt` has every round. `out/summary.txt` keeps the
lowest median and the lowest minimum of each case over all rounds, which is the value that is least
affected by other load.

For target hardware, build on the host with a cross toolchain and run the binaries on the target:

```bash
TARGET=aarch64-unknown-linux-gnu CC=aarch64-linux-gnu-gcc ./run.sh build
scp out/bench_hint out/bench_nohint run.sh target:bench/
ssh target 'cd bench && OUT=. ./run.sh run'
```

`run.sh run` needs only the two binaries, `awk`, and optionally `taskset`. On a target without
`bash`, run the binaries directly; each prints one table.

For stable numbers, keep the machine otherwise idle, fix the CPU frequency if possible (for example,
the `performance` governor), and do not use a virtual machine.
