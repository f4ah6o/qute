# qute

qute is an experimental ahead-of-time compiler project for QuickJS in the [emoon ecosystem](https://github.com/f4ah6o/emoon). Its first integration target is [node.mbt](https://github.com/f4ah6o/node.mbt).

**Status** — Design and a runnable integer semantics test. The compiler and runtime integration are still planned.

## How it will work

1. node.mbt exports normalized instructions from its pinned QuickJS build and measures where applications spend time.
2. qute, written in MoonBit, selects eligible functions and emits C11. The system C compiler produces native code at build time.
3. node.mbt keeps the original JavaScript functions and bytecode. Calls that pass the entry checks use the native body. Other calls follow the interpreter path.

The first milestone is to measure how much real application time the initial integer subset can cover. See the [v0.1 design and evaluation plan](docs/design-v0.1.ja.md) (Japanese).

## Run the integer semantics test

From the repository root on Linux, with Node.js and GCC with UBSan installed, run

```sh
sh tests/mix/run.sh
```

The test compares JavaScript addition and rotation with a hand-written C translation over 2,744 boundary cases and 100,000 deterministic samples. It checks one proposed lowering rule. Compiler output, QuickJS integration and performance remain untested.

## Project boundaries

| Repository | Responsibility |
| --- | --- |
| [qute](https://github.com/f4ah6o/qute) | Instruction validation, function selection, C generation and differential tests |
| [node.mbt](https://github.com/f4ah6o/node.mbt) | QuickJS internals, bytecode extraction, runtime guards and linking |
| [emoon](https://github.com/f4ah6o/emoon) | Packaging and application-level evaluation of a future AOT-enabled runtime |

qute is optional. Current emoon builds and the locked MoonBit workspace remain unchanged.
