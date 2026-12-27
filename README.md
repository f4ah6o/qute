# qute

qute is an experimental ahead-of-time compiler project for QuickJS in the [emoon ecosystem](https://github.com/f4ah6o/emoon). Its first integration target is [node.mbt](https://github.com/f4ah6o/node.mbt).

**Status** — P0 schema/profile tooling and P1 MoonBit verifier + C11 generator are implemented and tested on Linux x86-64 CI. `node.mbt` bytecode extraction, runtime guard integration (P2+), and real-application P0 profiling (`semver`, `acorn`, `marked`, `tsc`, `prettier`) remain `NOT_RUN` pending coordination with `node.mbt` after `node.mbt-R011`.

## How it works

1. `node.mbt` exports normalized `qute.ir.v1` JSON from its pinned QuickJS build (`docs/node-mbt-contract.md`; qute does not implement an independent `.bc` binary parser).
2. `qute`, written in MoonBit (`src/ir`, `src/verifier`, `src/codegen`, `src/profile`, `src/cmd`), validates `qute.ir.v1`, fails closed on unsupported/unsafe functions, and emits deterministic UB-free C11 (`qute_fn_0`, `qute_fn_1`, ...).
3. `node.mbt` keeps original JavaScript functions and bytecode; only guarded calls enter native bodies, and all others fall back to the QuickJS interpreter.

See the [v0.1 design and evaluation plan](docs/design-v0.1.ja.md) (Japanese) and the [`node.mbt` contract](docs/node-mbt-contract.md).

## Verification suites

### 1. Hand-written C11 integer semantics baseline (`tests/mix/`)

```sh
sh tests/mix/run.sh
```

Compares JavaScript integer addition/rotation against a **hand-written** C11 translation over 2,744 boundary cases and 100,000 deterministic samples under UBSan.

### 2. MoonBit P0/P1 verifier + C11 generator suite (`moon test` + `tests/p1/`)

```sh
moon check --target native
moon test --target native
moon build --target native --release
sh tests/p1/run.sh
```

Verifies `qute.ir.v1` strict rejection, fail-closed P1 verification (`U32`, untruncated `add`/`sub`/`neg`, negative zero, unknown opcodes, `>4` args, `>64` instructions), C identifier injection resistance, 2x clean-build byte-for-byte determinism, and 102,744-case UBSan differential execution of **MoonBit-generated** C11 (`generated.c`).

## Project boundaries

| Repository | Responsibility |
| --- | --- |
| [qute](https://github.com/f4ah6o/qute) | `qute.ir.v1` schema, verifier, C11 generator, profile aggregation, and differential tests |
| [node.mbt](https://github.com/f4ah6o/node.mbt) | QuickJS internals, bytecode extraction, runtime guards and linking |
| [emoon](https://github.com/f4ah6o/emoon) | Packaging and application-level evaluation of a future AOT-enabled runtime |

qute is optional. Current emoon builds and the locked MoonBit workspace remain unchanged.
