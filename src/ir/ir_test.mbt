///|
fn sample_valid_ir() -> String {
  #|{
  #|  "schema": "qute.ir.v1",
  #|  "engine_revision": "node.mbt@363cdf7d735fbfe5a314efd5183c2b4f771be67c/quickjs@2026-06-04",
  #|  "opcode_table_sha256": "aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
  #|  "build_flags_sha256": "bbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbbb",
  #|  "target_abi": "x86_64-unknown-linux-gnu",
  #|  "bytecode_sha256": "cccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccccc",
  #|  "functions": [
  #|    {
  #|      "function_path": [0, 1],
  #|      "arg_count": 3,
  #|      "local_count": 1,
  #|      "flags": {
  #|        "is_strict": true,
  #|        "is_constructor": false,
  #|        "is_async": false,
  #|        "is_generator": false,
  #|        "has_arguments": false,
  #|        "has_eval": false,
  #|        "uses_this": false,
  #|        "has_captured_vars": false,
  #|        "has_tdz": false,
  #|        "has_rest_param": false,
  #|        "has_default_param": false
  #|      },
  #|      "constant_pool": [{"type": "i32", "value": 0}],
  #|      "instructions": [
  #|        {"pc": 0, "op": "push_arg", "operands": [0]},
  #|        {"pc": 1, "op": "return", "operands": []}
  #|      ]
  #|    }
  #|  ]
  #|}
}

///|
test "parse_ir_module accepts valid qute.ir.v1 and emits deterministically" {
  let parsed = match parse_ir_module(sample_valid_ir()) {
    Ok(m) => m
    Err(e) => fail(e)
  }
  assert_eq(parsed.schema, "qute.ir.v1")
  assert_eq(parsed.functions.length(), 1)
  let out1 = emit_ir_module_json(parsed)
  let reparsed = match parse_ir_module(out1) {
    Ok(m) => m
    Err(e) => fail(e)
  }
  let out2 = emit_ir_module_json(reparsed)
  assert_eq(out1, out2)
}

///|
test "parse_ir_module rejects bad schema, bad sha256, non-monotonic pc, malformed json" {
  assert_true(parse_ir_module("{not json") is Err(_))
  assert_true(
    parse_ir_module(sample_valid_ir().replace(old="qute.ir.v1", new="qute.ir.v2"))
    is Err(_),
  )
  assert_true(
    parse_ir_module(
      sample_valid_ir().replace(
        old="aaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaaa",
        new="ZZZZ",
      ),
    )
    is Err(_),
  )
  assert_true(
    parse_ir_module(
      sample_valid_ir().replace(old="\"pc\": 1", new="\"pc\": 0"),
    )
    is Err(_),
  )
}
