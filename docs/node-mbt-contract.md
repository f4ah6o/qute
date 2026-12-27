# `node.mbt` Integration Contract & Coordination Backlog

- **Pinned `node.mbt` baseline**: `363cdf7d735fbfe5a314efd5183c2b4f771be67c` (`justjavac/quickjs 0.2.4` / `QuickJS 2026-06-04` patched)
- **Active independent work**: `node.mbt-R011` (PR #36, PR #37) is owned independently. `qute` does **not** edit, cherry-pick, merge, or re-pin `node.mbt` in this round.
- **No independent `.bc` parser**: `qute` consumes only normalized `qute.ir.v1` JSON exported by `node.mbt`'s own compiled QuickJS objects (`native/qjs_compile.c` + `scripts/quickjs.py`).

## Extraction Adapter Contract (`qute.ir.v1`)

1. `node.mbt` exports `qute.ir.v1` (validated against `schemas/qute.ir.v1.schema.json`) from trusted `.bc` reloaded by the same QuickJS build without executing top-level app code.
2. Required provenance digests: `engine_revision`, `opcode_table_sha256`, `build_flags_sha256`, `target_abi`, `bytecode_sha256`.
3. Functions are addressed solely by constant-pool index path (`function_path: int[]`), never by function name or runtime atom ID.
4. `qute` produces deterministic `generated.c`, `selection.json`, and `manifest.json` with sequential symbols (`qute_fn_0`, `qute_fn_1`, ...).

## Deferred `node.mbt` Backlog (Post `node.mbt-R011`)

- [ ] Add opt-in `--dump-qute-ir` mode to `native/qjs_compile.c` (default OFF; `NM_AOT=off`) emitting `qute.ir.v1`.
- [ ] Add `NM_AOT=profile` self-time & type-guard profiler emitting `qute.profile.v1` for `semver`, `acorn`, `marked` (and optional `tsc`, `prettier`).
- [ ] Coordinate P2 runtime dispatch hook in `scripts/quickjs_aot.py` + `native/aot_runtime.c`: pre-execution guard only, original JS function/bytecode preserved, zero double-execution on fallback, frame/interrupt/GC contracts intact, default OFF.
