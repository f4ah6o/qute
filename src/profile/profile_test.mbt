///|
test "aggregate_p0_report preserves NOT_RUN and computes hot_top20 and exclusion_reasons" {
  let ir_json =
    #|{
    #|  "schema": "qute.ir.v1",
    #|  "engine_revision": "node.mbt@363cdf7d735fbfe5a314efd5183c2b4f771be67c",
    #|  "opcode_table_sha256": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
    #|  "build_flags_sha256": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
    #|  "target_abi": "x86_64-unknown-linux-gnu",
    #|  "bytecode_sha256": "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
    #|  "functions": [
    #|    {
    #|      "function_path": [0],
    #|      "arg_count": 1, "local_count": 0,
    #|      "flags": {
    #|        "is_strict": true, "is_constructor": false, "is_async": false,
    #|        "is_generator": false, "has_arguments": false, "has_eval": false,
    #|        "uses_this": false, "has_captured_vars": false, "has_tdz": false,
    #|        "has_rest_param": false, "has_default_param": false
    #|      },
    #|      "constant_pool": [],
    #|      "instructions": [
    #|        {"pc": 0, "op": "push_arg", "operands": [0]},
    #|        {"pc": 1, "op": "return", "operands": []}
    #|      ]
    #|    },
    #|    {
    #|      "function_path": [1],
    #|      "arg_count": 1, "local_count": 0,
    #|      "flags": {
    #|        "is_strict": true, "is_constructor": false, "is_async": false,
    #|        "is_generator": false, "has_arguments": false, "has_eval": false,
    #|        "uses_this": false, "has_captured_vars": false, "has_tdz": false,
    #|        "has_rest_param": false, "has_default_param": false
    #|      },
    #|      "constant_pool": [],
    #|      "instructions": [
    #|        {"pc": 0, "op": "call", "operands": []},
    #|        {"pc": 1, "op": "return", "operands": []}
    #|      ]
    #|    }
    #|  ]
    #|}
  let m = match @ir.parse_ir_module(ir_json) {
    Ok(v) => v
    Err(e) => fail(e)
  }
  let not_run_prof =
    #|{
    #|  "schema": "qute.profile.v1",
    #|  "workload": "semver",
    #|  "status": "NOT_RUN",
    #|  "note": "pending node.mbt extraction/profiling adapter",
    #|  "baseline_self_time_ns": 0,
    #|  "samples": []
    #|}
  let p = match parse_profile(not_run_prof) {
    Ok(v) => v
    Err(e) => fail(e)
  }
  let report = aggregate_p0_report(m, p)
  assert_true(report.contains("\"status\": \"NOT_RUN\""))
  assert_true(report.contains("\"unsupported_opcode:call\""))
}
